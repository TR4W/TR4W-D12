unit uAppInputHooks;
{$I ..\..\tr4w.inc}

{
  WHAT THE HAND-ROLLED MESSAGE LOOP DID, AS LCL APPLICATION HANDLERS.

  Phase 3c.  tr4w.lpr owned a GetMessage / TranslateMessage / DispatchMessage
  loop for the life of the program, and four things lived inside it that had
  nowhere else to be: the accelerator table, the numeric-keypad CW memories, the
  F-key label refresh when a modifier is released, and a fault-recovery wrapper.
  Application.Run replaces the loop; this unit is where those four went.

  WHY NOT JUST TRANSLATE THE LOOP.  LCL's Win32 pump
  (TWin32WidgetSet.AppProcessMessages) has NO message-filter hook -- checked in
  the installed source, not assumed -- so TranslateAccelerator can never run
  under Application.Run.  The obvious conclusion is that the whole Win32 menu
  (~181 items) and its 101 accelerators must become a TMainMenu with LCL
  ShortCuts first.  They need not:

  TWinControl.DoKeyDownBeforeInterface calls Application.NotifyKeyDownBeforeHandler
  for EVERY TWinControl in the application, before the focused control and before
  any form's KeyPreview, and setting the key to VK_UNKNOWN swallows it.  So
  AddOnKeyDownBeforeHandler is a genuine application-wide key hook with a veto --
  which is exactly what an accelerator table is.  And ACCELERATORS already holds
  the virtual key and the modifier flags in the shape the handler receives them,
  so the SAME TABLE drives both, and the Win32 menu can convert on its own
  schedule.

  THE MENU HAS SINCE TAKEN MOST OF THE TABLE BACK (2026-09-25), which is the
  native shape rather than a retreat: a TMenuItem.ShortCut is rendered by the
  widget set in the shortcut column -- right-aligned on Win32, a key equivalent
  on the Cocoa menu bar -- and dispatched by it. MOST rows are a menu item's
  shortcut and this handler SKIPS them; what it still answers are the keystrokes
  no menu item may own. No count is written here -- ask
  uMenu.AcceleratorRowBelongsToTheMenu, which is where the rule deciding which
  side a row falls on is stated, and the unit test that pins the split.

  AND A MENU SHORTCUT CAN NOW BE DECLINED FOR ONE WINDOW, which this note used
  to say was impossible (2026-09-26). TCustomForm.IsShortcut is virtual, so
  TTR4WMainForm refuses the standard editing keys when the focused control needs
  them -- see uEditingKeys. That is what let Ctrl+A, Ctrl+C and Ctrl+V move to
  the menu and join the shortcut column. What is still here are the UNMODIFIED
  keystrokes: Tab, Esc, Ins, Pause, the spot key and Enter, where giving a menu
  item the shortcut would widen where the key fires rather than only change how
  it is drawn.

  WHAT IS DELIBERATELY NOT HERE.  QuickQSL.  It was a WM_CHAR arm in the loop,
  and there is no application-wide KeyPress hook -- but it also does nothing
  unless CallWindowString is non-empty, so it belongs to the callsign field and
  moved to TTR4WEntryEvents.EntryKeyPress.  That is a narrowing: it will no
  longer fire while a tool window has focus.  Recorded in the bench queue rather
  than smuggled in, because it IS a behaviour change.
}

interface

{ Call once, after Application.Initialize and before Application.Run. }
procedure InstallTR4WInputHooks;

implementation

uses
  Classes, SysUtils, StrUtils, Forms, Controls, LCLType, LMessages,
  LCLIntf,          { GetKeyState -- the LCL declares it for every widget set,
                      and each one answers for its own keyboard }
  uMainThread,      { RunOnMainThread -- the accelerator runs deferred }
  uMainWindowProc,  { DispatchCommandId -- the one command dispatch }
  uAccelerators,    { ACCELERATORS -- the one table }
  uMenu,            { AcceleratorRowBelongsToTheMenu -- which rows the menu
                      items answer, so this handler does not answer them too }
  uEditingKeys,     (* TelnetHasFocus -- and the editing-key rule this unit
                      used to own; see the note where the call went *)
  uSettingsModel,   { Settings.Cw.KeypadMemories }
  uCrashLog,        { LogCaughtException }
  uFunctionKeys,    { ShowFMessages -- the F-key labels }
  uMainForm,        { TR4WMainForm -- which form the accelerators belong to }
  uSettingHelpForm, (* ShowSettingHelp -- F1 in a settings window *)
  uPrefsForm,       (* TPrefsForm -- the one settings window two keys act in *)
  VC,
  MainUnit, uAppLogger;

const
  { A persistent fault must not become a silent spin.  Ten failures inside a
    minute and TR4W gives up rather than looping forever -- the same limit the
    hand-rolled loop enforced, and the count resets after a quiet minute so
    occasional unrelated faults over a long contest do not accumulate. }
  MAX_FAULTS_PER_MINUTE = 10;
  FAULT_WINDOW_MS       = 60000;

type
  { The LCL's handlers are `of object`, so they need an instance.  It holds the
    fault counters and the modifier state and nothing else. }
  TTR4WInputHooks = class
  private
    FFaults: integer;
    FLastFault: Int64;
    function  AcceleratorFor(const aKey: word; const aShift: TShiftState): word;
    function  RadioKeyInPreferences(const aKey: word; const aShift: TShiftState): word;
  public
    procedure KeyDownBefore(Sender: TObject; var Key: word; Shift: TShiftState);
    procedure AppException(Sender: TObject; E: Exception);
    procedure AppDeactivate(Sender: TObject);
    procedure SettingHelpAsked(Data: PtrInt);
  end;

var
  gHooks: TTR4WInputHooks = nil;

(* TelnetHasFocus AND EditingKeyBelongsToTheField MOVED TO uEditingKeys
  (2026-09-26), unchanged.

  A SECOND CALLER IS WHY: TTR4WMainForm.IsShortcut has to ask the same question,
  because Ctrl+A, Ctrl+C and Ctrl+V are TMenuItem shortcuts now and the menu --
  not this handler -- is what answers them. Two copies of the rule would be free
  to disagree about the one thing they exist to agree on. *)

function TTR4WInputHooks.AcceleratorFor(const aKey: word;
                                        const aShift: TShiftState): word;
var
  i: integer;
begin
  Result := 0;
  for i := Low(ACCELERATORS) to High(ACCELERATORS) do
     begin
     // acInstall False means DISPLAY ONLY -- the menu shows the keystroke but
     // something else answers it.  Binding those here would create the second
     // binding the flag exists to prevent.
     if not ACCELERATORS[i].acInstall then
        begin
        Continue;
        end;

     (* THE MENU ITEM OWNS THIS ONE.
       TMenuItem.ShortCut carries most of these keystrokes now: the widget set
       renders them in the shortcut column and dispatches them through the same
       DispatchCommandId this handler would have called. Skipping them here is
       what keeps ONE owner per keystroke, and the rule is stated once --
       uMenu.AcceleratorRowBelongsToTheMenu -- so the two sides cannot drift.
       The rows that remain are the ones the guards below must be able to
       decline: the standard editing keys, and every unmodified key. *)
     if AcceleratorRowBelongsToTheMenu(i) then
        begin
        Continue;
        end;

     if ACCELERATORS[i].acKey <> aKey then
        begin
        Continue;
        end;
     if ACCELERATORS[i].acCtrl <> (ssCtrl in aShift) then
        begin
        Continue;
        end;
     if ACCELERATORS[i].acAlt <> (ssAlt in aShift) then
        begin
        Continue;
        end;
     if ACCELERATORS[i].acShift <> (ssShift in aShift) then
        begin
        Continue;
        end;
     if AltGrTypesInstead(ACCELERATORS[i], GetKeyState(VK_RMENU) < 0) then
        begin
        Continue;
        end;
     Result := ACCELERATORS[i].acId;
     Exit;
     end;
end;

(* THE ONE EXCEPTION TO "PREFERENCES OWNS THE KEYBOARD" (NY4I, 2027-01-01):
  Ctrl-Alt-1 and Ctrl-Alt-2 open a radio's settings, which are in this very
  window, so they act here too -- but not while it holds unsaved changes. The
  command, or 0. *)
function TTR4WInputHooks.RadioKeyInPreferences(const aKey: word;
                                               const aShift: TShiftState): word;
begin
  Result := 0;
  if not (Screen.ActiveCustomForm is TPrefsForm) then
     begin
     Exit;
     end;
  Result := AcceleratorFor(aKey, aShift);
  if (Result <> menu_cat_radio_one) and (Result <> menu_cat_radio_two) then
     begin
     Result := 0;
     Exit;
     end;
  if PreferencesHasUnsavedWork then
     begin
     logger.Info('[Input] Ctrl-Alt-1/2 not answered: Preferences has unsaved changes');
     Result := 0;
     end;
end;

(* A dialog shown with ShowModal has taken the keyboard. Asked twice below: for
  the keypad's CW memories, and for every accelerator. *)
function AModalFormHasTheKeyboard: boolean;
begin
  Result := (Screen.ActiveCustomForm <> nil) and
            (fsModal in Screen.ActiveCustomForm.FormState);
end;

procedure TTR4WInputHooks.SettingHelpAsked(Data: PtrInt);
begin
  if (Screen.ActiveCustomForm <> nil) and
     FormClassOwnsTheKeyboard(Screen.ActiveCustomForm.ClassType) then
     begin
     ShowSettingHelp(Screen.ActiveCustomForm);
     end;
end;

procedure TTR4WInputHooks.KeyDownBefore(Sender: TObject; var Key: word;
                                        Shift: TShiftState);
var
  id: word;
begin
  (* Ctrl OR Alt SWITCHES THE FUNCTION-KEY LABELS, WHEREVER THE FOCUS IS
    (issue #3). This was the call and exchange fields' OnKeyDown, so in any
    other window the labels never moved while Alt-Fn and Ctrl-Fn still sent
    their banks. First, before any guard below can exit, and the key is NOT
    consumed: Alt still reaches the menu bar and Ctrl its shortcuts.

    The key itself counts as held: gtk2 reports the modifier state from
    before the event, so a Ctrl press arrives without ssCtrl there. *)
  if (Key = VK_CONTROL) or (Key = VK_MENU) then
     begin
     (* A press this program saw: the keyboard's report is fresh again after a
       switch away (uFunctionKeys.LiveFunctionKeyBank). *)
     NoteFunctionKeyModifierPressed;
     ShowFunctionKeyBank(BankForModifiers((ssCtrl in Shift) or (Key = VK_CONTROL),
                                          (ssAlt in Shift)  or (Key = VK_MENU)));
     end;

  (* PREFERENCES AND THE RADIO EDITOR OWN THE KEYBOARD (NY4I, 2026-12-17).
    Enter in the Preferences search box sent F1's CW message. The key goes to
    the focused control and no accelerator is dispatched -- see
    uEditingKeys.FormClassOwnsTheKeyboard. Placed after the function-key
    labels so those still follow Ctrl and Alt, and before every dispatch. *)
  if (Screen.ActiveCustomForm <> nil) and
     FormClassOwnsTheKeyboard(Screen.ActiveCustomForm.ClassType) then
     begin
     (* F1 IS HELP HERE, AND IT IS TAKEN WHETHER OR NOT THERE IS ANY: in the
       main window it sends a CW message (issue 568). Shown once this key has
       been delivered, because the help is modal. *)
     if (Key = VK_F1) and (Shift * [ssCtrl, ssAlt, ssShift] = []) then
        begin
        Key := VK_UNKNOWN;
        Application.QueueAsyncCall(SettingHelpAsked, 0);
        end;
     id := RadioKeyInPreferences(Key, Shift);
     if id <> 0 then
        begin
        Key := VK_UNKNOWN;
        RunOnMainThread(DispatchCommandId, id);
        end;
     Exit;
     end;

  // F10 IS SWALLOWED, as the loop swallowed it.  Windows treats it as "activate
  // the menu bar", which steals the keyboard from a contest operator mid-QSO.
  if Key = VK_F10 then
     begin
     Key := VK_UNKNOWN;
     Exit;
     end;

   // The keypad can send CW memories. A destination edit keeps the digits
   // when the focused-control rule gives the key to the rotator window.
   (* NEVER FROM A MODAL DIALOG (NY4I, 2026-12-25): a digit typed on the keypad
     in Edit QSO is a digit, not a CW memory. The modal guard further down is
     too late for this, because this block sends and exits first. *)
   if Settings.Cw.KeypadMemories and
      (not AModalFormHasTheKeyboard) and
      (Key >= VK_NUMPAD0) and (Key <= VK_NUMPAD9) then
      begin
      if KeystrokeBelongsToTheFocusedControl(Key, Shift) then
         begin
         Exit;
         end;
      (* The digit goes with the key, so an empty memory is reported
        (issue #429); keypad 1..9 send Ctrl-F1..Ctrl-F9, keypad 0 Ctrl-F10. *)
      ProcessFuntionKeys(KeypadFunctionKey(Key), Key - VK_NUMPAD0);
      Key := VK_UNKNOWN;
      Exit;
      end;

  if TelnetHasFocus then
     begin
     Exit;
     end;

  (* THE EDITING-KEY GUARD IS GONE FROM HERE BECAUSE THIS HANDLER IS NO LONGER
    ON THOSE KEYSTROKES' PATH (2026-09-26).

    Ctrl+A (10400), Ctrl+C (10424) and Ctrl+V (10426) are TMenuItem shortcuts
    now, so AcceleratorRowBelongsToTheMenu skips their rows below and this
    handler could not dispatch them even if it wanted to. Ctrl+X is bound by
    nothing at all. A guard that can never fire reads as the feature being
    implemented here, which it is not: the decline moved to
    TTR4WMainForm.IsShortcut, which is the only place that can refuse a menu
    shortcut for one window.

    TelnetHasFocus above STAYS, and is a different shape: it covers every key
    this handler still dispatches -- Tab, Esc, Enter, the spot key -- not just
    the four editing ones. *)

  { A MODAL DIALOG OWNS THE KEYBOARD, AND THIS HOOK DOES NOT.

    NotifyKeyDownBeforeHandler fires for EVERY TWinControl in the application --
    that is the whole reason it can serve as an accelerator table, and it is
    also why it reaches controls on a dialog that has nothing to do with the
    main window.

    ESC and TAB are both accelerators (uAccelerators.pas:170 -> menu_escape,
    :174 -> menu_spmode_ortab).  So on any modal form this hook matched them,
    posted WM_COMMAND to tr4whandle and set Key := VK_UNKNOWN -- the dialog
    never saw the keystroke AND the main window acted on it.  NY4I on the bench,
    2026-08-24: ESC did not close the dialog and the main window reacted; TAB
    turned the exchange field green, which is search-and-pounce.

    MODAL, NOT "NOT THE MAIN FORM".  The converted tool windows -- band map,
    stations, dupe sheets, SCP, remaining mults -- are separate forms too, and
    accelerators SHOULD work while one of them has focus; that is a capability
    the LCL conversion gained, because a raw Win32 dialog was never a
    TWinControl and never reached this hook at all.  What must be suppressed is
    the case where a form has deliberately taken the keyboard. }
  if AModalFormHasTheKeyboard then
     begin
     (* WHICH FORM, AND IS IT EVEN ON SCREEN?

       THIS GUARD SUPPRESSES EVERY ACCELERATOR, and Enter is one -- id 10651,
       the keystroke that logs a QSO. So a form that is modal when it should
       not be stops the operator logging, silently, for the rest of the
       session, while every other key still works because no other key comes
       through here.

       NY4I is chasing exactly that shape (2026-09-03): logging stopped after
       editing a QSO, Escape still clears the field, and nothing is reported.
       frmEditQSO is created once and never freed, so it stays in
       Screen.CustomForms for the life of the run; if fsModal survives the
       close -- and ShowEditQSO catches exceptions, which is one way it could --
       the guard fires forever afterwards.

       LOGGED, NOT GUESSED AT. Visible is included because a form that is
       hidden and still fsModal is the smoking gun rather than a normal state.
       At INFO, not DEBUG: this is rare and it explains a dead keyboard. *)
     if logger <> nil then
        begin
        logger.Info('[Input] accelerator suppressed: %s is modal ' +
                    '(visible=%s). Key=%d.',
                    [Screen.ActiveCustomForm.Name,
                     BoolToStr(Screen.ActiveCustomForm.Visible, True), Key]);
        end;
     Exit;
     end;

  { TAB AND ESCAPE BELONG TO WHATEVER FORM HAS THE KEYBOARD, NOT TO US.

    THE MODAL GUARD ABOVE IS NOT ENOUGH, and the radio editor is why. It is a
    DIALOG in every sense an operator cares about -- a Name field, a type
    combo, Save and Cancel -- and it is shown with Show, not ShowModal, so
    fsModal is never set and that guard never fires. Tab therefore matched
    menu_spmode_ortab, was posted to the main window, and was blanked here, so
    the dialog never saw it. NY4I, 2026-09-09: "When I hit tab in this name
    field, the form closes."

    fsModal ASKS THE WRONG QUESTION. It asks how a form was SHOWN, and what
    matters is whether the keystroke is one the focused control needs. A
    non-modal dialog needs Tab exactly as much as a modal one does; so does a
    tool window with more than one control on it.

    ONLY THESE TWO, AND ONLY UNMODIFIED. Tab is focus navigation and Escape is
    cancel -- on any form, in any toolkit, they belong to the thing that has
    focus. Every other accelerator still reaches the main window from a tool
    window, which is the capability the LCL conversion gained and which the
    note above is right to protect. Ctrl+Tab and Shift+Tab are untouched,
    because those are accelerators an operator pressed on purpose.

    ENTER IS DELIBERATELY NOT IN THIS LIST. It is id 10651, the keystroke that
    LOGS A QSO, and the guard above already records what happens when
    something stops it reaching the main window: logging dies silently for the
    rest of the session. Enter on a secondary form is a real question and it
    is not this defect; leaving it alone keeps a fix from becoming a
    regression. (Enter on a focused BUTTON was answered by issue 297 and is
    the focused control's -- see the uEditingKeys call below. Enter in a
    field of a modeless window is still the open question.) }
  if (Screen.ActiveCustomForm <> nil) and
     (Screen.ActiveCustomForm <> TCustomForm(TR4WMainForm)) and
     (Shift * [ssCtrl, ssAlt, ssShift] = []) and
     ((Key = VK_TAB) or (Key = VK_ESCAPE)) then
     begin
     if logger <> nil then
        begin
        logger.Trace('[InputHooks] %s left to %s -- navigation belongs to the '
                     + 'focused form',
                     [IfThen(Key = VK_TAB, 'Tab', 'Escape'),
                      Screen.ActiveCustomForm.Name]);
        end;
     Exit;
     end;

  (* THE FOCUSED CONTROL'S OWN KEYSTROKES ARE NOT ACCELERATORS -- the one rule
    TTR4WMainForm.IsShortcut also asks (uEditingKeys). Asked here for Enter on
    a button outside the main window (issue 297): this handler runs BEFORE
    the control and before TApplication.DoReturnKey, so dispatching 10651 and
    blanking the key stopped the focused button from ever being pressed. The
    rule's other arms answer keystrokes the menu owns, which this handler
    already skips, so asking it changes nothing for them. *)
  if KeystrokeBelongsToTheFocusedControl(Key, Shift) then
     begin
     Exit;
     end;

  id := AcceleratorFor(Key, Shift);

  { SAY WHAT THIS HOOK SAW, at TRACE.

    "The accelerator does nothing" has two completely different causes and
    no way to tell them apart from outside: either the keystroke reached
    this hook and matched no row, or WINDOWS TOOK IT FIRST and the program
    never saw it at all.  Ctrl+Shift+<digit> is a standard Windows
    keyboard-layout hotkey, so the second is a real possibility rather than
    a theoretical one -- NY4I reports Ctrl+Shift+0 (MP3 recorder) doing
    nothing while Ctrl+Shift+9 (Stations) works, and the two rows are
    identical in shape.

    A line here separates them in one run: if the key is not logged, it
    never arrived.  Only modified keys are logged -- an unmodified
    keystroke is ordinary typing and would bury the log during a contest. }
  if logger.IsTraceEnabled and (Shift * [ssCtrl, ssAlt, ssShift] <> []) then
     begin
     logger.Trace('[InputHooks] key $%.2x ctrl=%d alt=%d shift=%d -> %s',
                  [Key,
                   Ord(ssCtrl in Shift), Ord(ssAlt in Shift), Ord(ssShift in Shift),
                   IfThen(id = 0, 'no accelerator', SysUtils.Format('command %d', [id]))]);
     end;

  if id = 0 then
     begin
     Exit;
     end;

  // POSTED, NOT SENT -- exactly what TranslateAccelerator did.  The command runs
  // after this key has finished being delivered, so a handler that opens a
  // modal dialog does not do it from inside the LCL's key dispatch.
  (* WHAT WAS ACTUALLY DISPATCHED -- instrumentation, 2026-09-03.

    The trace above only fires for keys with a MODIFIER, so a bare Enter --
    accelerator 10651, the keystroke that logs a QSO -- produced no evidence
    at all of having been seen. That is the one key worth being certain about,
    so it is logged unconditionally at DEBUG. *)
  if (logger <> nil) and (Key = VK_RETURN) then
     begin
     logger.Debug('[Input] Enter -> accelerator %d dispatched', [id]);
     end;

  (* RUN IT, BUT NOT FROM INSIDE THE KEY DISPATCH.

    DEFERRED, WHICH IS WHAT THE POSTED MESSAGE WAS FOR. This was
    PostMessage(tr4whandle, WM_COMMAND, id, 0) -- the accelerator became a
    Win32 message so that the command ran after the keystroke had finished
    being delivered, which matters because a handler may open a modal dialog.
    RunOnMainThread gives exactly that and needs no window, no message id and
    nothing in a window procedure to answer it.

    DispatchCommandId is the same routine the menu goes through, so a command
    cannot behave differently depending on whether it was clicked or typed. *)
  RunOnMainThread(DispatchCommandId, id);
  Key := VK_UNKNOWN;
end;

(* THE MODIFIER RELEASE IS NOT AN APPLICATION HANDLER.

  An OnUserInput handler here once watched for Ctrl or Alt being released. It
  never ran: measured on NY4I's machine with TRACE on, 2026-08-28,
  KeyDownBefore logged every key while that handler produced nothing. The
  release then moved to the entry fields' OnKeyUp, which only fires while they
  have focus (issue #3). It is now the function-key window's own timer, which
  runs only while a Ctrl or Alt bank is shown -- see
  uFunctionKeys.ShowFunctionKeyBank. The press is KeyDownBefore above.

  LOSING THE APPLICATION PUTS THE PLAIN BANK BACK. A key released in another
  program never reaches this one, and on Win32 GetKeyState is this thread's
  view of the keyboard, so after Alt-Tab it can still read Alt as held. THE SEND
  AGREES (review M11): a held modifier is not believed again until this program
  sees it pressed, so a key or a click after the switch back sends the plain
  bank the labels show. *)
procedure TTR4WInputHooks.AppDeactivate(Sender: TObject);
begin
  NoteFunctionKeyModifiersStale;
  ShowFunctionKeyBank(FKEY_BANK_PLAIN);
end;

procedure TTR4WInputHooks.AppException(Sender: TObject; E: Exception);
begin
  if (Int64(GetTickCount64) - FLastFault) > FAULT_WINDOW_MS then
     begin
     FFaults := 0;
     end;
  FLastFault := Int64(GetTickCount64);
  Inc(FFaults);

  // THE BACKTRACE FIRST.  ExceptProc only fires for exceptions nobody handles,
  // so handling one here removes the [CRASH] record that says WHERE.  Surviving
  // a fault must not cost the ability to find it -- the first recovered run
  // under the old loop logged 'recovered from EAccessViolation' and nothing
  // else.
  LogCaughtException('AppException', E);
  logger.Error('[AppException] recovered from %s -- %s (failure %d). '
               + 'TR4W is still running; the [CRASH] lines above say where.',
               [E.ClassName, E.Message, FFaults]);

  if FFaults >= MAX_FAULTS_PER_MINUTE then
     begin
     logger.Fatal('[AppException] %d faults inside a minute -- giving up rather '
                  + 'than spinning.', [MAX_FAULTS_PER_MINUTE]);
     Application.Terminate;
     end;
end;

procedure InstallTR4WInputHooks;
begin
  if gHooks <> nil then
     begin
     Exit;
     end;
  gHooks := TTR4WInputHooks.Create;

  // AsFirst: the accelerators must be answered before anything else looks at
  // the key, which is what TranslateAccelerator's position in the loop meant.
  Application.AddOnKeyDownBeforeHandler(gHooks.KeyDownBefore, True);
  Application.AddOnExceptionHandler(gHooks.AppException, True);
  Application.AddOnDeactivateHandler(gHooks.AppDeactivate, False);

  logger.Info('[InputHooks] accelerators, keypad CW memories, the function-key '
              + 'bank and fault recovery are LCL application handlers now');
end;

initialization

finalization
  (* UNHOOKED BEFORE IT IS FREED. Forms finalizes after this unit, so the
    application outlives gHooks and could otherwise call a freed object --
    a deactivation while the last windows close is exactly such a call. *)
  if (gHooks <> nil) and (Application <> nil) then
     begin
     Application.RemoveAllHandlersOfObject(gHooks);
     end;
  FreeAndNil(gHooks);

end.
