unit uMainWindowProc;
{$I tr4w.inc}
{
  THE MAIN WINDOW'S WINDOW PROCEDURE.

  Lifted out of tr4w.lpr on 2026-08-17, at the start of Phase 3 of the
  Win32-to-LCL migration.  BEHAVIOUR-NEUTRAL: the body below is the one that was
  in the program file, moved and not rewritten.

  WHY IT HAD TO MOVE.  Phase 3a makes tr4whandle a TForm's handle, and a form is
  a class in a unit -- it cannot reach a function declared in the .dpr.  So the
  window procedure had to become referenceable before the form could exist.  It
  is also 350 lines of message dispatch that had no business in a program file
  whose job is startup order.

  WHAT IT STILL IS: a raw Win32 WNDPROC, registered on tr4w_WinClass and called
  by Windows.  Phase 3a keeps it exactly that -- the TForm will delegate to it --
  and only later phases move individual messages onto LCL controls, where most
  of them stop needing a hand-written proc at all.
}

interface

uses
  (* LCLIntf and LCLType, NOT Windows. The LCL declares GetKeyState itself, in
    its cross-platform WinAPI compatibility layer (winapih.inc), and every
    widget set implements it -- the LCL's own controls.pp and forms.pp build
    their TShiftState from it. VK_CONTROL and the two shift codes come from
    LCLType, which declares them for every platform. *)
  LCLIntf,
  LCLType,
  Classes,   // TShiftState, TObject -- the LCL event signatures
  uCallHistoryDownload, // TCallHistoryDownloadResult -- the background event's parameter
  uTRMasterDownloadResult, // TTRMasterDownloadResult -- likewise
  uTR4WStrings;

type
   { WHICH entry field a handler belongs to. Passed EXPLICITLY from a named
     handler rather than derived from Sender: branching on Sender is banned
     here, and it is also what makes the shared body below safe to share. }
   TTR4WEntryField = (efCall, efExchange);

   { THE CALLSIGN AND EXCHANGE FIELDS' KEYBOARD BEHAVIOUR, as LCL events.

     Phase 3c. These arms lived in the hand-rolled GetMessage loop in tr4w.lpr
     and dispatched by comparing Msg.HWND against wh[mweCall] / wh[mweExchange].
     That comparison existed only because there were no control objects to hang
     events on; the fields became LCL TEdits in Phase 3b, so the arms are not
     relocated so much as given the home they always wanted.

     It matters beyond tidiness: HWND is Win32-only, and a raw handle comparison
     in the input path is one of the things that cannot follow this program to
     macOS or Linux.

     What was genuinely GLOBAL went to LCL application handlers when the loop
     was deleted (uAppInputHooks): the numeric-keypad CW memories and, since
     issue #3, the Ctrl/Alt function-key bank. }
   { ON AnsiChar: this tree compiles with char = WideChar, but the LCL's
     TKeyPressEvent is `var Key: char` compiled in the LCL's own mode, where
     char is AnsiChar.  Writing `char` here produced "got (TObject;var
     WideChar) expected (TObject;var Char)" -- so the type is stated
     explicitly, for the same reason the house rule says to name the ...A
     variant of a generic Win32 call rather than let the binding be inferred. }
   TTR4WEntryEvents = class
   private
      procedure EntryKeyPress(var Key: AnsiChar; const aField: TTR4WEntryField);
      procedure EntryKeyDown(var Key: word; const aField: TTR4WEntryField);
   public
      procedure CallKeyPress(Sender: TObject; var Key: AnsiChar);
      procedure CallKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
      procedure CallKeyUp(Sender: TObject; var Key: word; Shift: TShiftState);
      procedure ExchangeKeyPress(Sender: TObject; var Key: AnsiChar);
      procedure ExchangeKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);

      { THE NOTIFICATION ARMS -- Phase 3d, the same move Phase 3c made for the
        keyboard.  These were EN_UPDATE, EN_CHANGE, EN_SETFOCUS and EN_KILLFOCUS
        arriving as WM_COMMAND and dispatched by comparing lParam against
        wh[mweCall] / wh[mweExchange].  A named handler per field, wired at
        creation: nothing branches on Sender, and one field's handler cannot be
        reached by the other. }
      procedure CallChange(Sender: TObject);
      procedure CallEnter(Sender: TObject);
      procedure CallExit(Sender: TObject);
      procedure ExchangeChange(Sender: TObject);
      procedure ExchangeEnter(Sender: TObject);
      (* The caret moved without a change: the park it stands at now. *)
      procedure ExchangeKeyUp(Sender: TObject; var Key: word; Shift: TShiftState);
      procedure ExchangeClick(Sender: TObject);
      (* The name of the park the mouse is on, as a hint (issue 515). *)
      procedure ExchangeMouseMove(Sender: TObject; Shift: TShiftState; X, Y: integer);
   end;

var
   { Created on first use by EntryEvents. One instance serves both fields. }
   TR4WEntryEvents: TTR4WEntryEvents = nil;

function EntryEvents: TTR4WEntryEvents;

(* RESULTS ARRIVING FROM BACKGROUND THREADS. Passed to the async starters by
  whoever starts them; run on the main thread by uMainThread. *)

type
   { RESULTS ARRIVING FROM BACKGROUND THREADS.

     METHODS, not plain procedures, because that is what an Object Pascal event
     is -- `of object` -- and these are assigned to the OnDone / OnParsed /
     OnChecked events the download and parse threads publish. NY4I, 2026-09-03:
     "does fpc not use onevent declarations in classes so the threads can raise
     an event the main program handles? Callback seems like it is still native
     fpc/laz". He is right, and the first version of this was a bare procedure
     pointer -- the C shape, not the Pascal one.

     THE SAME SHAPE AS TTR4WEntryEvents above: one instance, created on first
     use, holding handler methods for a unit that is otherwise procedural. }
   TTR4WBackgroundEvents = class
      (* THE FILE THE TRMASTER DOWNLOAD IS WRITING, set by the menu arm that
        starts it; TRMasterDownloadFinished loads that file into SCP. *)
      TRMasterTarget: string;
      procedure PotaDownloadFinished(Sender: TObject; aSucceeded: boolean);
      procedure PotaParksParsed(Sender: TObject; aParks: TStringList);
      procedure TRMasterDownloadFinished(Sender: TObject;
                                         aResult: TTRMasterDownloadResult);
      procedure CallHistoryDownloadFinished(Sender: TObject;
                                            aResult: TCallHistoryDownloadResult);
      procedure CTYVersionChecked(Sender: TObject; aLatestDate: integer);
      procedure CTYDownloadFinished(Sender: TObject; aSucceeded: boolean);
   end;

{ The instance the async starters are handed. }
function BackgroundEvents: TTR4WBackgroundEvents;

(* RUN ONE COMMAND ID -- a menu row, an accelerator, a plugin.

  ONE DEFINITION OF WHICH RANGE MEANS WHAT. This lived inside the WM_COMMAND
  arm, so the only way to run a command was to post that message to the main
  window -- which is what the accelerator handler did, and why a keystroke had
  to become a Win32 message before anything happened. *)
procedure DispatchCommandId(aId: PtrInt);

implementation

{ MINIMAL, and measured rather than inherited.  Lifting this out of tr4w.lpr
  brought the program's whole 300-unit uses clause with it; the list below is
  what the compiler actually demanded, arrived at by stripping to four units and
  reading the missing identifiers.  A window procedure that pulls in everything
  is a window procedure nothing can be moved out of. }
uses
  StdCtrls,           (* TEdit -- the exchange box *)
  uLCLFormHelpers,    (* TextWidthInFont *)
  uPOTAParkChoice,    (* TypedWords, TypedParkAt *)
  uParkHint,          (* ParkHintText, ShowParkHint *)
  uMainForm,          (* TR4WExchangeEdit, EntryText *)
  SysUtils,
  uCrashLog,          // LogCaughtException -- see the guard on WindowProc
  (* Messages stood here and had NOTHING left to declare (2026-09-08). Every
    WM_ / HDN_ / LVSCW_ name in this file is now inside a COMMENT describing
    what the window procedure USED to do -- the procedure itself went in
    744b1ab0 -- and the WM_USER_* ids the live code still posts are declared
    by the units that own them. It was the first thing standing between
    MainUnit and a Linux compile, and it was not standing on anything. *)
  VC,                 // tr4whandle, wh[], the mwe* elements, tr4wColors
  TF,
  MainUnit, uAppLogger,
  LogWind,            // QuickDisplay
  uGetServerLog,      // WM_USER_HEADLESS_SYNC_REPLACE + the headless-sync state
  uPOTAParks,        // WM_POTA_DOWNLOAD_DONE / _LOAD_DONE and the loaders
  uTRMasterUpdate,    // InstallWaitingTRMaster, DiscardWaitingTRMaster
  (* LogSCP and LogDupe MUST STAY AFTER MainUnit. LogSCP and LOGSTUFF form a
    uses cycle, and FPC initializes the cycle in the order it first enters
    it; entered through LogSCP, LOGSTUFF initializes first and finds
    CD.CellBuffer nil (the unit tests died at startup, 2026-11-20). Both
    uses below are qualified. *)
  LogSCP,             // CD -- the TRMASTER reload
  LogDupe,            // LoadCallHistoryFile -- the call history reload
  uAppStrings,       // SCallHistoryOtherFile
  uCallHistory,      // CallHistoryFilePath -- which file CALL HISTORY FILENAME means
  uCTYUpdate,        // WM_CTY_DOWNLOAD_DONE / WM_CTY_VERSION_CHECKED
  uTCIServer,         // WM_TCI_APPLY
  uMMTTY,             // the MMTTY window message
  LOGSUBS2,           // ExitProgram, on WM_CLOSE
  uCTYDAT,            // ctyLoadInCountryFile, after a CTY.DAT download
  utils_text,         // CharBufferText/SetCharBuffer -- the file name is a NUL-terminated buffer
  uAppPaths,          // DownloadedDataFilePath -- where the download landed
  LOGSTUFF,           // CallWindowKeyDownProc, ProcessTAB, SpaceBarProc2, ...
  tree,               // KeyboardCallsignChar
  LOGK1EA,
  LOGRADIO,           // RITBumpUp/Down, VFOBumpUp/Down
  LogCW,              // RepeatLastCWMessage
  uSettingsModel,     // Settings.Message.QuickQslKey*, Settings.Cw.StartSendingNowKey
  PostUnit,           // Contest -- the open contest, for the call history download
  uContestRegistry;   // ContestIdentity -- whether that download switches the file on
                      //
                      // uMenu IS GONE FROM HERE (2026-09-26) with the PgUp and
                      // PgDn arms of EntryKeyDown -- see the note at the arms'
                      // former site below. It was the only thing this unit
                      // wanted from that unit.
                      //
                      // (The uCTYDAT line above is ctyLoadInCountryFile, NOT
                      // cty.pas -- that one is the DLL import and takes a
                      // PWideChar, which is not what this call site passes.)

// Column-double-click padding (Issue #750 follow-up).
//
// Windows' default ListView/Header response to a double-click on a
// column divider is to auto-fit the column to its widest content.
// The auto-fit chooses the header-divider position, which is a few
// pixels narrower than the cell-content area because the ListView's
// cell layout adds an internal left/right margin.  At the just-fits
// threshold the saved value triggers ellipsis on the very content
// that fit visually pre-save.
//
// Fix: intercept HDN_DIVIDERDBLCLICK directly -- run the auto-fit
// ourselves with LVSCW_AUTOSIZE_USEHEADER, add COLUMN_DOUBLECLICK_PAD_PX
// for breathing room, apply that width, and save.  We must do all
// the work inside HDN_DIVIDERDBLCLICK and suppress the default OS
// behaviour: HDN_ENDTRACK only fires for end-of-drag, not for
// double-click auto-fit, so a "set a flag in HDN_DIVIDERDBLCLICK
// and add padding in HDN_ENDTRACK" approach silently drops the
// save on double-click.  Manual drag is handled in HDN_ENDTRACK
// without padding -- the dragged width is the operator's explicit
// choice.
const
  COLUMN_DOUBLECLICK_PAD_PX = 12;

function EntryEvents: TTR4WEntryEvents;
begin
   if TR4WEntryEvents = nil then
      begin
      TR4WEntryEvents := TTR4WEntryEvents.Create;
      end;
   Result := TR4WEntryEvents;
end;

{ The two fields' OnKeyPress bodies differ by one call, so they share one and
  the caller says which field it is. Setting Key to #0 is the LCL's "consume",
  and it replaces the loop's `goto NoTransMess`. }
procedure TTR4WEntryEvents.CallChange(Sender: TObject);
begin
   { WAS EN_UPDATE, IS NOW OnChange, AND THAT IS A REAL IF SMALL DIFFERENCE.
     EN_UPDATE fires BEFORE the control repaints; the LCL's OnChange is
     EN_CHANGE, which fires after.  The old code even carried the doubt in a
     comment: EN_UPDATE, with EN_CHANGE beside it in braces.  There is no LCL
     event for EN_UPDATE,
     and inventing one by subclassing to catch a Win32 notification would put
     back exactly what this phase removes.  What can be observed is a repaint of
     the raw text before CallWindowChange has processed it. }
   CallWindowChange;
end;

procedure TTR4WEntryEvents.CallEnter(Sender: TObject);
begin
   // The caret is the TEdit's own -- see the note that was on the exchange arm.
   ActiveMainWindow := awCallWindow;
end;

procedure TTR4WEntryEvents.CallExit(Sender: TObject);
begin
   CheckQuestionMark;
end;

procedure TTR4WEntryEvents.ExchangeChange(Sender: TObject);
begin
   ExchangeWindowChange;
end;

procedure TTR4WEntryEvents.ExchangeKeyUp(Sender: TObject; var Key: word;
                                         Shift: TShiftState);
begin
   if (Key = VK_LEFT) or (Key = VK_RIGHT) or
      (Key = VK_HOME) or (Key = VK_END) then
      begin
      ShowParkAtCaret;
      end;
end;

procedure TTR4WEntryEvents.ExchangeClick(Sender: TObject);
begin
   ShowParkAtCaret;
end;

(* WHERE A CHARACTER STANDS IS MEASURED, because the LCL has no way to ask a box
  which one the mouse is on. That holds while the whole text fits the box;
  longer, the box is scrolled by an amount nobody tells, and the hint lists
  every park, one a line. *)
procedure TTR4WEntryEvents.ExchangeMouseMove(Sender: TObject; Shift: TShiftState;
                                             X, Y: integer);
var
   edit: TEdit;
   text, found, line, hint: string;
   words: TTypedWords;
   complete, whole: boolean;
   i, left: integer;
begin
   edit := TR4WExchangeEdit;
   hint := '';
   if (edit <> nil) and POTAParksLoaded and
      ContestIdentity(Contest).OffersParkTools then
      begin
      text  := EntryText(edit);
      whole := TextWidthInFont(edit.Font, edit.Text) <= edit.ClientWidth;
      words := TypedWords(text);
      for i := 0 to High(words) do
         begin
         found := TypedParkAt(text, words[i].Start, OwnParkPrefix, complete);
         left  := TextWidthInFont(edit.Font, UTF8Encode(Copy(text, 1, words[i].Start - 1)));
         if (found <> '') and
            ((not whole) or
             ((X >= left) and
              (X <= left + TextWidthInFont(edit.Font, UTF8Encode(words[i].Text))))) then
            begin
            line := ParkHintText(found);
            if hint <> '' then
               begin
               hint := hint + LineEnding;
               end;
            hint := hint + line;
            end;
         end;
      end;
   if edit <> nil then
      begin
      ShowParkHint(edit, hint, X, Y);
      end;
end;

procedure TTR4WEntryEvents.ExchangeEnter(Sender: TObject);
begin
   { NO ChangeCaret, AND NO DestroyCaret ON THE WAY OUT.  TR4W drew its own
     block caret from cursor.bmp into whichever entry field had focus.  The
     fields are LCL TEdits since Phase 3b and a TEdit maintains its own caret,
     so both ran: NY4I saw two cursors side by side, 2026-08-18.  241b408c
     sequenced them and made the symptom go away without removing either
     system; the removal came later.  NY4I chose the LCL caret over
     re-expressing the block shape as control painting, on the grounds that D7
     showed a plain underline anyway.  The CUSTOM CARET command is retired to
     csRem in uCFG.pas rather than deleted, so an existing .cfg still loads. }
   ActiveMainWindow := awExchangeWindow;
end;

procedure TTR4WEntryEvents.EntryKeyPress(var Key: AnsiChar; const aField: TTR4WEntryField);
var
   vk: wParam;
begin
   // QUICK QSL.  This was the WM_CHAR arm at the top of the message loop, where
   // it fired whatever had focus.  There is no application-wide KeyPress hook in
   // the LCL -- AddOnKeyDownBeforeHandler carries a virtual key, not a character,
   // and QUICK QSL KEY 1 / 2 are characters an operator chooses (default '\' and
   // '=').  Mapping one to a virtual key means VkKeyScan and the current keyboard
   // layout, which is a Win32 call and a locale question, to answer something
   // this field already knows.
   //
   // It belongs here anyway: QuickQSLProcedure returns immediately unless
   // CallWindowString is non-empty, so it has never done anything except while
   // the operator was part-way through a callsign.
   //
   // THE NARROWING, stated rather than hidden: it no longer fires while a TOOL
   // WINDOW has focus.  Typing a call, clicking into the band map and then
   // pressing '\' used to QSL; now it does not.  Bench queue section 30.
   if (Key = Settings.Message.QuickQslKey1) or (Key = Settings.Message.QuickQslKey2) then
      begin
      QuickQSLProcedure(Key);
      end;

   if aField = efCall then
      begin
      CallWindowKeyDownProc(Ord(Key));
      if CallWindowCharConsumed then
         begin
         CallWindowCharConsumed := False;
         Key := #0;
         Exit;
         end;
      end
   else
      begin
      ExchangeWindowKeyDownProc(Ord(Key));    // 4.102.7, ny4i Issue 87
      end;

   // KeyboardCallsignChar TAKES ITS KEY BY var AND CAN REPLACE IT -- it maps
   // QuestionMarkChar to '?' and SlashMarkChar to '/' (tree.pas:5152). The loop
   // passed Msg.wParam and then dispatched the mutated message, so the
   // substitution reached the field. Passing Ord(Key) here would have compiled
   // if the parameter were by value, silently dropped the substitution, and
   // left the operator's ? and / keys inserting the wrong character.
   //
   // The compiler caught it -- "call by var for arg no. 1 has to match exactly"
   // -- which is the only reason it is handled rather than lost.
   vk := Ord(Key);
   if KeyboardCallsignChar(vk, boolean(ActiveMainWindow)) = False then
      begin
      Key := #0;
      end
   else
      begin
      Key := AnsiChar(Byte(vk));
      end;
end;

procedure TTR4WEntryEvents.CallKeyPress(Sender: TObject; var Key: AnsiChar);
begin
   EntryKeyPress(Key, efCall);
end;

procedure TTR4WEntryEvents.ExchangeKeyPress(Sender: TObject; var Key: AnsiChar);
begin
   EntryKeyPress(Key, efExchange);
end;

{ Key := 0 consumes (the loop's `goto NoTransMess`); a bare Exit lets the key
  through untouched (the loop's `goto TransMess`). }
procedure TTR4WEntryEvents.EntryKeyDown(var Key: word; const aField: TTR4WEntryField);
begin
   (* `GetKeyState(...) < 0` RATHER THAN `and $8000 <> 0`, at all three sites
     below. It is what the LCL itself writes, and it is not merely style: the
     mask assumes the result is a 16-bit value whose sign bit lands exactly at
     $8000. Windows returns SHORT so that holds here, but a widget set free to
     return a plain negative Integer -- say -128 -- would give `and $8000` = 0,
     and the key would silently read as UP. The sign test is correct for both. *)
   // Ctrl+= : repeat the exact characters last sent on CW. '=' alone is QUICK
   // QSL KEY 2, so a bare key collides; the Ctrl combo avoids that.
   if (Key = 187 {VK_OEM_PLUS '='}) and (ActiveMode in [CW, Digital]) and
      (GetKeyState(VK_CONTROL) < 0) then
      begin
      RepeatLastCWMessage;
      Key := 0;
      Exit;
      end;

   (* TAKEN, NOT PASSED ON. gtk2 offers a key to the window and then to the
     field, and the LCL recognizes the second offer only among the last ten key
     events. A message that opens a window ({ALT-D}) lets the operator type more
     than that, and the key ran again when the window closed: a second, empty
     Alt-D window, which threw away the call (issue 584). *)
   if Key in [VK_F1..VK_F12] then
      begin
      ProcessFuntionKeys(Key);
      Key := 0;
      Exit;
      end;

   if Key > 40 then
      begin
      Exit;
      end;

   if (Key = VK_RIGHT {39}) and (aField = efExchange) then
      begin
      TryPutSpaceinExchangeWindow;
      end;

   (* THE PGUP AND PGDN ARMS ARE DELETED (2026-09-26), AND THE MENU ITEM IS THE
     SINGLE OWNER OF THOSE KEYSTROKES.

     They read:

       if Key = VK_PRIOR then ProcessMenu(menu_cwspeedup);
       if Key = VK_NEXT  then ProcessMenu(menu_cwspeeddown);

     NY4I gave 10503 and 10504 real TMenuItem.ShortCuts, so the widget set draws
     them right-aligned in the shortcut column like every other row. Leaving
     these arms in place would have fired each command TWICE, and that is worth
     being precise about because the LCL's method name suggests otherwise:
     DoKeyDownBeforeInterface calls the focused control's OnKeyDown FIRST
     (wincontrol.inc:5881) and tests the shortcuts AFTER it (:5887). Neither arm
     set Key := 0, so the keystroke survived this handler and would have reached
     the menu as well -- CW speed up twice per press.

     WHAT CHANGES FOR THE OPERATOR: the keys now work from every modeless
     window, not only while a call or exchange field has focus. What keeps that
     safe is uEditingKeys, which hands PgUp and PgDn to a focused grid, list
     box, memo, combo or tree view so the band map and the cluster console keep
     paging. The main window is exempt there, which is what preserves the
     behaviour this arm used to provide.

     NO OTHER ARM OF THIS HANDLER IS AFFECTED. Pause (19) has no arm at all and
     Ins (45) cannot reach one -- the `Key > 40 then Exit` test above sees to
     that -- so the two other keystrokes that joined the column the same day
     were never answered here. *)

   if (Key = VK_SPACE {32}) and (aField = efCall) then
      begin
      SpaceBarProc2;
      Key := 0;
      Exit;
      end;

   if (Key = VK_UP)                                              and
      (ActiveMainWindow = awCallWindow {tr4w_CallWindowActive})  and
      (CallWindowString = '')                                    then
      begin
      if tLogIndex <> 0 then
         begin
         tAltE;
         end;
      end;

   if (Key = VK_UP {38}) or (Key = VK_DOWN {40}) then
      begin
      ProcessTAB(0);
      Key := 0;
      end;

   (* Ctrl and Alt switch the function-key labels in uAppInputHooks.KeyDownBefore
     now, which every control reaches -- not only these two fields (issue #3). *)

   if Key = VK_SHIFT then
      begin
      // In S&P the shift key tunes the VFO with RIT/XIT on but RIT/XIT do not
      // change; in RUN mode it tunes the RIT, and the VFO DISPLAY must change
      // to show the RX frequency.  4.105.6 / 4.97.3.
      //
      // LEFT vs RIGHT SHIFT IS ASKED OF THE KEYBOARD, NOT OF THE MESSAGE.  The
      // loop read the scan code out of lParam -- 42 left, 54 right -- and an
      // LCL OnKeyDown has no lParam to read: it is handed a virtual key and a
      // TShiftState, and the win32 widgetset does not split VK_SHIFT into
      // VK_LSHIFT / VK_RSHIFT (there is no VK_LSHIFT anywhere under
      // lcl\interfaces\win32).
      //
      // GetKeyState is therefore the substitute, and it is the ONE genuinely
      // Windows-only line in this class.  Better named here than buried in a
      // scan-code test: no LCL cross-platform API distinguishes the two shift
      // keys, so this behaviour needs a per-platform answer whenever a Mac or
      // Linux build is attempted.
      if Settings.Operating.ShiftKeyEnable then
         begin
         if GetKeyState(VK_LSHIFT) < 0 then
            begin
            if OpMode = CQOpMode then
               begin
               RITBumpDown;
               end
            else
               begin
               VFOBumpDown;
               end;
            end;

         if GetKeyState(VK_RSHIFT) < 0 then
            begin
            if OpMode = CQOpMode then
               begin
               RITBumpUp;
               end
            else
               begin
               VFOBumpUP;
               end;
            end;
         end;
      end;
end;

(* ON macOS, CONTROL+UP AND CONTROL+DOWN (WITH OR WITHOUT OPTION) ARE CW
  SPEED KEYS (uAccelerators), AND THE ENTRY FIELDS MUST LEAVE THEM
  ALONE. The LCL runs a control's OnKeyDown BEFORE it tests the menu shortcuts
  (wincontrol.inc, TWinControl.DoKeyDownBeforeInterface), and EntryKeyDown
  answers any VK_UP / VK_DOWN -- whatever the modifiers -- by switching fields
  and zeroing the key, so without this the keystroke could be taken as a
  field switch. Windows and Linux bind no arrow, and keep the
  arms as they were. *)
function ArrowIsACWSpeedKey(const aKey: word; const aShift: TShiftState): boolean;
begin
   Result := False;
{$IFDEF DARWIN}
   Result := ((aKey = VK_UP) or (aKey = VK_DOWN)) and (ssCtrl in aShift);
{$ENDIF}
end;

procedure TTR4WEntryEvents.CallKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
begin
   if ArrowIsACWSpeedKey(Key, Shift) then
      begin
      Exit;
      end;
   EntryKeyDown(Key, efCall);
end;

procedure TTR4WEntryEvents.ExchangeKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
begin
   if ArrowIsACWSpeedKey(Key, Shift) then
      begin
      Exit;
      end;
   EntryKeyDown(Key, efExchange);
end;

(* RELEASING Ctrl OR Alt NO LONGER RESTORES THE BANK HERE (issue #3). This
  field's OnKeyUp, and an ExchangeKeyUp that did nothing else, only fired while
  one of the two fields had focus, so released anywhere else the labels stayed
  on the Ctrl or Alt bank. The function-key window follows the keyboard itself
  now -- uFunctionKeys.ShowFunctionKeyBank. *)
procedure TTR4WEntryEvents.CallKeyUp(Sender: TObject; var Key: word; Shift: TShiftState);
begin
   if Key = 222 {apostrophe} then
      begin
      if Settings.Cw.StartSendingNowKey = '''' then
         begin
         StartSendingNow(True);
         end;
      Key := 0;
      end;
end;

(* THE MAIN WINDOWS WIN32 PROCEDURE IS GONE.

  WindowProcBody answered nine messages for a procedure subclassed in front
  of the LCL forms; WindowProc was the try/except wrapper around it, because
  an exception leaving a kernel callback kills the process outright. Every
  one of the nine is an LCL event or an LCL message handler on TTR4WMainForm
  now -- the list is in uMainForm, where the subclass used to be installed --
  so there is nothing left for a window procedure to answer, nothing installs
  one, and the guard guards nothing.

  DispatchCommandId below is the useful half of what stood here: it turns a
  command id into an action, and is reached from a menu items OnClick and
  from the accelerator hook rather than from LoWord(wParam). *)

(* ============================ RESULTS ARRIVING FROM BACKGROUND THREADS ====

  Each of these runs ON THE MAIN THREAD: they are assigned to TThread.OnTerminate
  events, which the RTL raises through Synchronize. They were arms of
  WindowProc; the bodies are unchanged apart from taking typed parameters
  instead of digging values out of wParam/lParam.

  They are assigned to events the threads publish, by the code that starts
  them -- see MainUnit and uProgramMain -- so a background unit no longer
  needs a window handle, and this unit no longer needs to know the
  operation exists. *)

procedure DispatchCommandId(aId: PtrInt);
begin
   if (aId >= 10000) and (aId <= 10700) then
      begin
      ProcessMenu(aId);
      end;

   (* THE 10700..10750 ARM WAS THE PLUG-IN RANGE, deleted 2026-09-16 with the
     subsystem. Nothing dispatches those ids now, and nothing creates a menu
     row carrying one. *)
end;

var
   { Created on first use by BackgroundEvents. }
   TR4WBackgroundEvents: TTR4WBackgroundEvents = nil;

function BackgroundEvents: TTR4WBackgroundEvents;
begin
   if TR4WBackgroundEvents = nil then
      begin
      TR4WBackgroundEvents := TTR4WBackgroundEvents.Create;
      end;
   Result := TR4WBackgroundEvents;
end;

procedure TTR4WBackgroundEvents.PotaDownloadFinished(Sender: TObject;
                                                     aSucceeded: boolean);
begin
   if aSucceeded then
      begin
      if LoadPOTAParks(POTAParksFilePath) > 0 then
         begin
         QuickDisplay(TC_POTAPARKSLOADED);
         end
      else
         begin
         QuickDisplay(TC_POTAPARKSFILECOULDLOADED);
         end;
      end
   else
      begin
      QuickDisplay(TC_POTAPARKSDOWNLOADFAILED);
      end;
end;

(* ApplyLoadedParks takes ownership of aParks. *)
procedure TTR4WBackgroundEvents.PotaParksParsed(Sender: TObject;
                                                aParks: TStringList);
begin
   ApplyLoadedParks(aParks);
end;

(* 
  THE TRMASTER.DTA DOWNLOAD HAS FINISHED -- on the main thread. THE NEW FILE IS
  IN USE AT ONCE, with no restart (2026-11-20).

  It used to say "restart TR4W", because LOGSCP loaded the file lazily into a
  heap index behind three flags (TRMasterFileOpen, IndexArrayAllocated,
  MasterFileExists) plus a cached OperatorNameSet, and its only close routine
  also disabled SCP -- a partial reload could have left stale names or SCP off
  in the middle of a contest. LOGSCP now holds the whole file as ONE snapshot
  built privately: CD.ReplaceTRMasterFile loads and checks the new file, builds
  the name set from it, and puts all of it in service in one step. A file that
  does not load changes nothing, and the operator is told so. Everything that
  reads SCP runs on this thread, so no lookup can be half way through. *)
procedure TTR4WBackgroundEvents.TRMasterDownloadFinished(Sender: TObject;
                                                         aResult: TTRMasterDownloadResult);

   function DateText(const aDate: string): string;
   begin
      if aDate = '' then
         begin
         Result := STRMasterNoDate;
         end
      else
         begin
         Result := Copy(aDate, 1, 4) + '-' + Copy(aDate, 5, 2) + '-' + Copy(aDate, 7, 2);
         end;
   end;

var
   why: string;
   installed: boolean;
begin
   installed := aResult.Outcome = tmdInstalled;
   if aResult.Outcome = tmdOlder then
      begin
      (* NOTHING WAS REPLACED YET. YesOrNo answers No by default. *)
      if YesOrNo(UnicodeFormat(STRMasterOlder,
                               [DateText(aResult.NewDate), DateText(aResult.InUseDate)])) <> IDYES then
         begin
         DiscardWaitingTRMaster(aResult.WaitingFile);
         QuickDisplay(STRMasterKept);
         Exit;
         end;
      installed := InstallWaitingTRMaster(aResult.WaitingFile, TRMasterTarget);
      end;
   if not installed then
      begin
      QuickDisplay(TC_TRMASTERDTADOWNLOADFAILED);
      Exit;
      end;
   if LogSCP.CD.ReplaceTRMasterFile(TRMasterTarget, why) then
      begin
      QuickDisplay(TC_TRMASTERDTADOWNLOADEDINUSE);
      end
   else
      begin
      QuickDisplay(TC_TRMASTERDTADOWNLOADEDNOTLOADED);
      end;
end;

(* THE CALL HISTORY DOWNLOAD HAS FINISHED -- on the main thread, the result
  valid only during this call. One line to the operator. A NEW FILE IS READ AT
  ONCE (2026-11-20; it used to wait for the next contest open): LOGDUPE's
  LoadCallHistoryFile builds the file privately and replaces the list's call
  history layer in one step, the log's own entries untouched. If CALL HISTORY
  FILENAME names a file other than the one just written, the message says
  THAT, because the download then changes nothing the program reads. *)
procedure TTR4WBackgroundEvents.CallHistoryDownloadFinished(Sender: TObject;
                                                            aResult: TCallHistoryDownloadResult);
var
   text: string;
   named: string;
   inUse: string;
   written: string;
   same: boolean;
   reload: boolean;
   stored: integer;
begin
   text  := aResult.MessageText;
   named := Trim(Settings.Contest.CallHistoryFilename);
   reload := aResult.Outcome = chdUpdated;
   if (aResult.Outcome in [chdUpdated, chdCurrent]) and (named <> '') then
      begin
      (* THE FILE THE SETTING RESOLVES TO, as the loader resolves it (a bare name
        through the CallHistoryFiles folders), against the file just written. *)
      inUse   := ExpandFileName(CallHistoryFilePath(named));
      written := ExpandFileName(aResult.TargetFile);
      if FileNameCaseSensitive then
         begin
         same := inUse = written;
         end
      else
         begin
         same := UnicodeSameText(inUse, written);
         end;
      if not same then
         begin
         text := text + '. ' + UnicodeFormat(SCallHistoryOtherFile, [named]);
         reload := False;
         end;
      end
   else
      begin
      same := True;
      end;

   (* ASK, WHEN THE SETTING IS OFF (NY4I, 2026-12-17): a file nobody reads is
     no use, and a contest that stays quiet about it leaves the operator to
     find the setting. Every contest, the same question; the answer is the
     operator's. TrySetByCommand marks the value STATED, which is what gets it
     saved with the contest, and the setting's own effect (uSettingsEffects)
     reads the file, so no restart is needed. YesOrNo answers No by default. *)
   if (aResult.Outcome in [chdUpdated, chdCurrent])     and
      same                                              and
      (not Settings.Contest.UseCallHistoryFile)         and
      (YesOrNo(SCallHistoryUseIt) = IDYES) then
      begin
      if Settings.TrySetByCommand('USE CALL HISTORY FILE', 'TRUE') then
         begin
         logger.Info('[CallHistory] USE CALL HISTORY FILE switched on after the download, at the operator''s word');
         reload := True;
         end;
      end;
   if reload then
      begin
      stored := LogDupe.LoadCallHistoryFile;
      if stored > 0 then
         begin
         text := text + '; ' + UnicodeFormat(SCallHistoryInUse, [stored]);
         end
      else
         begin
         text := text + '; ' + SCallHistoryNotApplied;
         end;
      end;
   QuickDisplay(text);
end;

(* aLatestDate is the date of the CTY.DAT on country-files.com, or 0 when
  there is nothing newer. *)
procedure TTR4WBackgroundEvents.CTYVersionChecked(Sender: TObject;
                                                  aLatestDate: integer);
begin
   if aLatestDate = 0 then
      begin
      Exit;
      end;

   (* A silent startup notice -- no MessageBox, nothing that blocks. *)
   QuickDisplay(SysUtils.Format(
      'Newer CTY.DAT available (dated %d). Press Alt-O to download.',
      [aLatestDate]));
end;

procedure TTR4WBackgroundEvents.CTYDownloadFinished(Sender: TObject;
                                                    aSucceeded: boolean);
var
   downloaded: string;
begin
   if aSucceeded then
      begin
      QuickDisplay(TC_CTYDATDOWNLOADEDRELOADING);

      (* LOAD THE FILE THAT WAS JUST WRITTEN, NOT THE ONE THAT WAS READ AT
        STARTUP.

        This reloaded TR4W_CTY_FILENAME, which is whatever SetUpFileNames
        resolved when the program started -- on a fresh install, the SHIPPED
        copy.  On Windows the download happened to land on that same file, so
        it worked by coincidence; anywhere the two differ it reported
        "reloaded successfully" having reloaded the OLD data.  That is what
        NY4I's macOS log shows on 2026-09-23: downloaded, reloading, reloaded
        successfully, and nothing changed, because the write went to a
        writable directory and the read came out of the .app bundle.

        Repointing TR4W_CTY_FILENAME as well as loading it keeps the rest of
        the program -- the version check, any later reload -- looking at the
        file now in force. *)
      downloaded := DownloadedDataFilePath('CTY.DAT');
      if SysUtils.FileExists(downloaded) then
         begin
         SetCharBuffer(TR4W_CTY_FILENAME, downloaded);
         end;

      (* RELOADED ON THE MAIN THREAD. The CTY tables have no locking, so a
        background reload would race with callsign lookups; arriving here is a
        safe quiescent point. *)
      (* A RELOAD, so the table is REPLACED rather than appended to --
        this is the path a CTY.DAT download takes. *)
      ctyLoadInCountryFile(CharBufferText(TR4W_CTY_FILENAME), False, True,
                           {ReplaceTable} True);
      QuickDisplay(TC_CTYDATRELOADEDSUCCESSFULLY);
      end
   else
      begin
      QuickDisplay(TC_CTYDATDOWNLOADFAILED);
      end;
end;

end.
