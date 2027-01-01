unit uMainForm;
{$I ..\..\tr4w.inc}
{
  THE MAIN WINDOW, AS AN LCL FORM.  Phase 3a of the Win32-to-LCL migration.

  BEHAVIOUR-NEUTRAL BY CONSTRUCTION, and that is the whole design of this step.
  tr4whandle stops being the result of CreateWindowExW on TR4W's own registered
  class and becomes a TForm's Handle.  EVERYTHING ELSE IS UNCHANGED: the 43
  child elements are still created by the same placement loop from the same
  TWindows table, still parented to tr4whandle, still painted the same way; the
  hand-rolled GetMessage loop is still running; the accelerator table is still
  applied by TranslateAccelerator.

  Later steps -- not this one -- move the four input-bearing controls onto LCL
  controls (3b) and replace the loop with Application.Run (3c).

  WHY A FORM AT ALL, THIS EARLY.  A raw Win32 child parented to a TForm receives
  Windows messages but generates NO LCL key events, so TForm.KeyPreview and
  Application.AddOnKeyDownBeforeHandler cannot route it.  The input-bearing
  controls therefore have to become LCL controls in the same step that retires
  the loop -- and they cannot become LCL controls until there is a form to put
  them on.  This is that form.

  NOT A DESIGNED .lfm, deliberately.  The main window's layout is a TABLE TIMES
  A RUNTIME SCALE FACTOR: every element is placed at TWindows[e].mweiX * ws,
  where ws derives from the operator's font-size setting.  A designed form
  would freeze 50 positions at one font size.  So the form is created with
  CreateNew and the placement loop is kept.  (Superseded: the form IS designed
  now, see TTR4WMainForm, and since plan stage e5 its controls live in three
  band panels, each placed in its band's own coordinates.)

  THE ONE OBSERVABLE CHANGE: the window's Win32 CLASS name.  It was 'TR4W'; an
  LCL form's class is 'Window', hardcoded at win32int.pp:240 and used for forms
  at win32wsforms.pp:212 -- LCL's TCreateParams has no WinClassName, so unlike
  the VCL there is no override.  The window's TITLE is unaffected (DisplayContestTitle
  sets it with SetWindowTextA), as are the taskbar entry and everything an
  operator sees.  Only FindWindow('TR4W', nil) from another process would notice.
  NY4I confirmed 2026-08-17 that nothing third-party depends on it.
}

interface

uses
   uQsoRecording,   (* TRecordingKind *)
{$IFDEF WINDOWS}
  (* GATED WITH WHAT USES IT (2026-09-08). Both remaining Windows calls in this
    unit are already inside {$IFDEF WINDOWS} -- ShowWindow on the MMTTY engine's
    window, and SetWindowLong to give an entry field a control id for the
    AutoIt-driven UI tests -- but the uses clause was not, so the unit could
    never have compiled off Windows however well its code was gated. That is
    the trap TF's clause already documents: a unit whose CODE is behind
    {$IFDEF WINDOWS} but whose USES clause is not fails on the clause and never
    reaches the code. *)
  Windows,
{$ENDIF}
  Classes, Forms, Controls, Graphics, StdCtrls, ExtCtrls, ComCtrls,
  Grids,             // TDrawGrid, TGridDrawState -- the possible-call strip
  LCLType,
  LMessages,
  uElementPanel,     // TElementPanel -- the 43 status readouts
  utils_text,          // LclText -- a grid cell holds UTF-8
  uLogGrid,          // TLogGrid -- the editable log is one
  VC,                // TMainWindowElement -- the main window's own elements
  uEntryStatus,      // TEntryStatusKind -- ShowEntryStatus's state
  uMainWindowProc;   // TTR4WEntryField, EntryEvents -- the fields' key handlers

type
  { DESIGNED, from uMainForm.lfm.  NY4I, 2026-08-22: forms come from an editor
    file so a person can open them in the designer and change them without
    reading Pascal.

    WHAT THE .lfm OWNS: the form itself -- border, icons, colour, taskbar
    button -- and, from here on, any control added to the main window.

    WHAT IT DOES NOT OWN: the positions of the 50 legacy elements.  Those are
    placed at TWindows[e].mweiX * ws, where ws comes from the operator's
    font-size setting, in the coordinates of the band each one is a child of.
    Freezing them into a designed layout would be a regression.
    A designed control is still REPOSITIONED by that loop; being in the .lfm
    gives it an editable identity, not a fixed geometry. }
  TTR4WMainForm = class(TForm)
    (* POLLS FOR WHAT WINDOWS USED TO SEND WM_DISPLAYCHANGE ABOUT.

      It had no cross-platform equivalent, and catching it (with WM_TIMECHANGE)
      is why a window procedure was subclassed in front of this form at all.
      NY4I, 2026-09-06: "unless there is an alternative cross platform way, a
      timer to check both time and screen info?" The clock half went with
      issue 413: the one-second tick reads the clock on every call. *)
    tmrSystemWatch: TTimer;

    (* THE NOTICE TIMER -- A ONE-SHOT WIPE FOR pnlQuickCommand.

      A NOTICE IS AN EVENT ANNOUNCEMENT: "142 QSOs imported", "AUTO QSL
      INTERVAL = 4", an invalid domestic QTH.  It is not a condition, so it has
      nothing to be cleared BY -- which is why it keeps a timer while a status
      never gets one.  NY4I, 2026-09-26: "it could be a considerable amount of
      time between when I import QSOs and there's some other event that needs to
      use quick display... that seems like after some amount of time, it should
      go away."

      A FORM-OWNED TTimer ON THE MAIN THREAD, and that is the whole fix.  The
      30 s wipe used to be armed with StartAppTimer(atQuickDisplayClear, ...) --
      a TTimer too, but armed from WHATEVER THREAD called QuickDisplay.
      TWin32WidgetSet.CreateTimer is SetTimer(0, 0, ...), so WM_TIMER is posted
      to the CALLING thread's queue: armed from a radio polling thread it could
      never fire, which is the same trap that hid the Icom transport's six dead
      timers.  The bug was never TTimer.

      RESTARTED, NOT STACKED, on each new notice -- see ShowQuickCommandNotice. *)
    tmrQuickCommandNotice: TTimer;

    (* THE STATUS STRIP: ONE PANEL PER OWNER.

      NEW SPACE AT THE BOTTOM OF THE WINDOW, not a re-use of any: the form grew
      by this control's height so nothing an operator has muscle memory for
      moved.  See MainStatusBarHeight for the runtime half of that, and
      tools/gen_main_elements.py for the design-time half.

      IT IS OUTSIDE THE TMainWindowElement COLOUR SYSTEM ON PURPOSE.  The 110
      element panels take their colours from tr4wColors and the contest scheme;
      this follows the SYSTEM THEME, because it is chrome rather than contest
      data.  NY4I has been told and accepts it.  Do not wire it into
      tr4wColors. *)
    sbStatus: TStatusBar;

    (* THE THREE BANDS EVERY CONTROL LIVES IN (plan stage e5, 2026-11-21).

      pnlTopBand is alTop and holds the seven rows above the log; pnlNeedsBlock
      is alRight inside it and holds the need headers, Beam Heading and the
      need strips, so they follow the window's right edge; pnlBottomBand is
      alBottom, above sbStatus, and holds everything below the log. The log is
      alClient between them.

      THEY REPLACE ANCHORS CAPTURED FROM ABSOLUTE POSITIONS. A child's
      position is in its band's own coordinates, and the band is placed by
      Align, so a taller or wider window needs no code. Their sizes follow ws,
      and are PlaceMainBands' to set. Generated, with their children, by
      tools/gen_main_elements.py. *)
    pnlTopBand: TPanel;
    pnlNeedsBlock: TPanel;
    pnlBottomBand: TPanel;

    { PUBLISHED so the streaming loader finds it in uMainForm.lfm, and so
      Lint-FormFields can check the two agree.  Declared in the designer, in
      pnlBottomBand, alBottom; its height and cell size are set at run time --
      see SetPossibleCallSize. }
    lstPossibleCall: TStringGrid;

    (* THE ENTRY AREA'S LOG STATUS -- "QSO not saved" / "Log read-only" and the
      store's reason (uEntryStatus, 2026-11-22). Designed in pnlBottomBand at
      uMainLayout.EntryStatusRect, hidden; ShowEntryStatus is its only
      writer. *)
    pnlEntryStatus: TPanel;

    (* THE EXCHANGE THE OPERATOR IS ABOUT TO SEND (issue 355). Designed in
      pnlBottomBand at uMainLayout.SentExchangeRect, above the call field,
      hidden until there is a text; ShowSentExchange is its only writer. A
      TElementPanel for its caption fitting: six columns is narrow. *)
    pnlSentExchange: TElementPanel;

    { BEGIN GENERATED MAIN-WINDOW ELEMENT FIELDS -- tools/gen_main_elements.py }
    { DESIGNED, in uMainForm.lfm, so pressing F12 in Lazarus shows them.
      REPOSITIONED at run time from TWindows[] -- see CreateMainElement.

      PUBLISHED so the streaming loader binds each one, and so
      Lint-FormFields can check the .lfm and this list agree. }
    pnlAutoSendCount: TElementPanel;
    pnlBandMode: TElementPanel;
    pnlBeamHeading: TElementPanel;
    pnlClock: TElementPanel;
    pnlCodeSpeed: TElementPanel;
    pnlComputerID: TElementPanel;
    pnlContestTimeLeft: TElementPanel;
    pnlCountryName: TElementPanel;
    pnlCQQSOCounter: TElementPanel;
    pnlCQTotal: TElementPanel;
    pnlCurrentOperator: TElementPanel;
    pnlDate: TElementPanel;
    pnlDupeInfoCall: TElementPanel;
    pnlFootSwitch: TElementPanel;
    pnlFullTime: TElementPanel;
    pnlLocator: TElementPanel;
    pnlHourRate: TElementPanel;
    pnlInsert: TElementPanel;
    pnlLastQSOTime: TElementPanel;
    pnlLocalTime: TElementPanel;
    pnlMasterStatus: TElementPanel;
    pnlNewMultStatus: TElementPanel;
    pnlMultNeedsHeader: TElementPanel;
    pnlName: TElementPanel;
    pnlOnAirTimeCounter: TElementPanel;
    pnlOpMode: TElementPanel;
    pnlPaddle: TElementPanel;
    pnlParkReminder: TElementPanel;
    pnlQSOsWithThisStation: TElementPanel;
    pnlPTTStatus: TElementPanel;
    pnlQSOB4Status: TElementPanel;
    pnlQSONeedsHeader: TElementPanel;
    pnlQSONumber: TElementPanel;
    pnlQuickCommand: TElementPanel;
    pnlRadioOneFreq: TElementPanel;
    pnlRadioOne: TElementPanel;
    pnlRadioTwoFreq: TElementPanel;
    pnlRadioTwo: TElementPanel;
    pnlRate: TElementPanel;
    pnlRover: TElementPanel;
    pnlSPQSOCounter: TElementPanel;
    pnlTenMinuts: TElementPanel;
    pnlTotalScore: TElementPanel;
    pnlUserInfo: TElementPanel;
    pnlWinKey: TElementPanel;
    pnlWSJTX: TElementPanel;
    { END GENERATED MAIN-WINDOW ELEMENT FIELDS }

    { THE EVENT IS THE FORM'S, and is wired in uMainForm.lfm so it is visible in
      the designer.  It delegates to PossibleCallDrawProc, which MainUnit sets:
      the drawing reads PossibleCallList and the colour table, and this unit has
      no business knowing about either.

      Declaring it here also keeps the LCL's own types in the one unit that
      already speaks them.  MainUnit uses both Windows and the LCL, so a method
      signature written there has to name which TRect and which TOwnerDrawState
      it means -- and getting that wrong produces a type error that reads as if
      the signatures were identical, because printed out they are. }
    procedure lstPossibleCallPrepareCanvas(Sender: TObject;
                                           aCol, aRow: integer;
                                           aState: TGridDrawState);
    procedure lstPossibleCallDrawCell(Sender: TObject; aCol, aRow: integer;
                                      aRect: TRect; aState: TGridDrawState);
    procedure lstPossibleCallResize(Sender: TObject);
    (* WIRED IN uMainForm.lfm, so they live in the IMPLICIT PUBLISHED REGION --
      everything above the first visibility keyword. The streaming loader
      resolves a handler by NAME through RTTI, and method RTTI exists only for
      published members. The handlers further down are `public` and work
      because they are ASSIGNED IN CODE; nothing looks them up. *)

    (* THE MAIN WINDOW WAS GIVEN FOCUS -- put it in the right entry field.

      Was the WM_SETFOCUS arm of TR4W's own window procedure. OnActivate is the
      LCL's event for it, and is kept correct by the LCL's own focus handling
      in a way WM_SETFOCUS on the form is not: the form's native window and the
      focused CONTROL are different questions. *)
    procedure SystemWatchTick(Sender: TObject);

    (* WIRED IN uMainForm.lfm.  One shot: it disables itself and wipes the
      notice.  A status is never wiped from here -- it has its own panel. *)
    procedure QuickCommandNoticeExpired(Sender: TObject);

    procedure MainFormActivate(Sender: TObject);

    (* The keyboard to the call or exchange field, whichever had it last; the
      call field after a click in the log. *)
    procedure FocusLastEntryField;

    (* PAUSE (issue 1): this window above the tool windows, and the keyboard in
      the entry field, whatever was clicked last. *)
    procedure ReturnToEntry;

    (* THE OPERATOR ASKED TO CLOSE THE PROGRAM.

      Was the WM_CLOSE arm, which called ExitProgram(True) and then zeroed Msg
      so DefWindowProc would not destroy the window underneath it. CanClose
      says that to the LCL. *)
    procedure MainFormCloseQuery(Sender: TObject; var CanClose: boolean);

    (* DRAG THE WINDOW BY ITS BODY -- three handlers, and no Win32 at all.

      THE REASON WRITTEN HERE UNTIL 2026-09-07 WAS WRONG, and it was wrong in
      the way that is hardest to catch: it named a real setting that really
      removes a title bar, and that setting does not apply to THIS window.

      `NO CAPTION` is applied in MainUnit.OpenTR4WWindow, so it reaches the
      TOOL windows -- band map, function keys, and the rest. The main form's
      BorderStyle is bsSizeable in the .lfm and nothing overrides it at run
      time, so the main window keeps its caption whatever that setting says.
      (Preferences labelled it "Main window has no title bar" until
      2026-11-21, which was wrong too; it reads "Tool windows have no title
      bar" now. docs/BENCH_QUEUE.md records that the setting has almost
      certainly never worked at all.)

      WHAT THIS IS, THEN: pre-existing behaviour with no surviving rationale.
      The main window's own Win32 procedure carried `WM_LBUTTONDOWN:
      DragWindow(TRHWND)` right up until it was deleted, and D7 had the same
      arm in DefTR4WProc -- which was the shared procedure for its CAPTIONLESS
      TOOL windows, where it made obvious sense. It looks like it was copied
      onto the main window along with the rest of that procedure.

      It is kept because it is what the program does today and no operator has
      been asked, not because a reason for it has been found. Removing it is a
      decision for NY4I, not a cleanup.

      WAS TF.DragWindow, WHICH POSTED WM_SYSCOMMAND / SC_MOVE. That handed the
      drag to the system's own move loop -- a Win32 idiom inherited from the
      original program, not how an LCL application moves a window (NY4I,
      2026-09-07: "is that the way this is typically done in an LCL
      application?"). It is not; this is.

      Three consequences beyond portability:

        THE SNAP CAME WITH IT. Edge snapping used to be reachable only from
        WMWindowPosChanging, because only the system move loop generated the
        message it hangs on. Both drags now call the same uWindowSnap routine.

        IT CAN BE TESTED. SC_MOVE takes over the mouse, so a body drag could
        not be driven from outside the process at all -- Test-MainWindowEvents
        says so in its own header. Posted mouse messages drive these handlers.

        MOUSE POSITION IS TRACKED IN SCREEN COORDINATES, VIA ClientToScreen
        ON THE EVENT'S OWN X,Y. Two things had to be true at once and only
        this satisfies both.

        SCREEN space, because client space breaks the moment a snap fires:
        the window jumps to the edge, the next MouseMove arrives relative to
        the MOVED window, and the drag walks away from the pointer.

        From the EVENT, not from Mouse.CursorPos, because CursorPos reads the
        physical pointer -- so a drag driven by posted messages would not move
        the window at all, and the harness could only test this by seizing the
        real mouse. ClientToScreen converts using the form's position at the
        instant of the event, which is what makes the result absolute. *)
    procedure MainFormMouseDown(Sender: TObject; Button: TMouseButton;
                                Shift: TShiftState; X, Y: integer);
    procedure MainFormMouseMove(Sender: TObject; Shift: TShiftState;
                                X, Y: integer);
    procedure MainFormMouseUp(Sender: TObject; Button: TMouseButton;
                              Shift: TShiftState; X, Y: integer);

    (* MINIMISED OR RESTORED -- take MMTTY with us.

      Was the WM_SIZE arm, which decoded wParam for SIZE_MINIMIZED and
      SIZE_RESTORED. That is the window STATE, not its size, and WindowState
      says it without decoding anything. *)
    procedure MainFormWindowStateChange(Sender: TObject);

    (* THE STRIP CHANGED WIDTH -- SHARE IT OUT AGAIN.  See LayOutStatusPanels.

      ON THE STATUS BAR'S OWN OnResize, NOT THE FORM'S.  sbStatus is Align =
      alBottom, so the LCL resizes it whenever the form's client width changes
      and raises this; the control that has to be laid out is the one that
      reports the change, and nothing has to remember to call anything. *)
    procedure StatusBarResize(Sender: TObject);
  private
    { Body-drag state. PRIVATE, not published: Lint-FormFields requires every
      published field to have a component behind it, and these are not
      controls. }
    FDragging:       boolean;
    FDragMouseOrigin: TPoint;   // screen position of the pointer when it went down
    FDragFormOrigin:  TPoint;   // Left/Top of the form at that same moment

    (* THE SCALE FOLLOWS THE WIDTH (plan stage e4) only once this is True.
      ArmScaling sets it after the window is shown and settled: gtk2 reports
      transient client sizes during the show, and the client is exactly
      46 * ws at startup, so one transient would step the scale down. A form
      field, so it dies with the form and a test that never arms is never
      rescaled. *)
    FScaleArmed: boolean;
    (* SET WHILE A RESCALE RUNS. LayOutMainWindow and the constraints raise
      Resize again partway through; "ws did not change" is not a guard in
      that state. *)
    FRescaling:  boolean;
    (* THE CLIENT WIDTH AND ws THE BOTTOM BAND WAS LAST STRETCHED TO, so a
      height-only resize does not re-place it. 0 until the first stretch. *)
    FStretchedWidth: integer;
    FStretchedWs:    integer;
    (* A resize that kept ws: stretch the bottom band to the new width, bounds
      only. See RescaleToClient. *)
    procedure RestretchBottomBand;
    (* macOS ONLY, wired in Loaded: the status strip's text, bold and inset
      from the window's rounded corner. See STATUS_STRIP_LEFT_INSET_96. *)
    procedure StatusBarDrawPanel(StatusBar: TStatusBar; Panel: TStatusPanel;
                                 const Rect: TRect);
  protected
    (* After streaming: the status strip gets its fitted font here, so a
      form that is only streamed -- as the unit tests do -- carries it too.
      See ApplyStatusStripFont. *)
    procedure Loaded; override;
    procedure SetElementHints;
    procedure DrawnColorsChanged(Sender: TObject);

    (* THE WINDOW CHANGED SIZE: if the client now holds another scale, lay
      the window out at it. See RescaleToClient. *)
    procedure Resize; override;
  public
    (* The CQ or S&P box's tooltip: the mode in words. SetOpMode calls it. *)
    procedure ShowOpModeHint(const aMode: OpModeType);

    (* START FOLLOWING THE WIDTH (plan stage e4): MinWidth drops to the
      layout at WS_MIN, and the client is judged once at once -- which is
      also what gives a layout saved without a scale the one its restored
      width holds. MainUnit.RestoreToolWindows calls it, last. *)
    procedure ArmScaling;

    (* THE SCALE THE CLIENT HOLDS, APPLIED: uMainLayout.ScaleForClient on
      the current client, and when it differs from ws, LayOutMainWindow at
      it, the floors, the status strip's font and the scale observers. True
      when the scale changed. Does nothing until ArmScaling, or while a
      rescale runs. *)
    function RescaleToClient: boolean;

    property ScaleArmed: boolean read FScaleArmed;
  public
    (* The editable log's row supply and its double-click. See uLogGrid. *)
    procedure MainLogFetchRows(Sender: TObject; const aFirstIndex: Int64;
                               var aRows: array of TLogGridRow);
    procedure BuildLogGrid;
    procedure BuildDupesGrid;
    procedure DupesFetchRows(Sender: TObject; const aFirstIndex: Int64;
                             var aRows: array of TLogGridRow);
    (* EVERY MENU ITEM'S OnClick.

      Was the WM_COMMAND arm of TR4W's own window procedure -- the last reason
      that procedure was subclassed in front of this form. Each item carries
      its command id in Tag, so one handler serves the whole menu.

      PUBLIC, NOT PUBLISHED: BuildTR4WMainMenu assigns it to 140 items in code,
      so nothing looks it up by name and Lint-FormEvents would report a
      published handler no .lfm wires. *)
    (* EDGE SNAPPING, THROUGH THE LCL'S OWN MESSAGE MAP.

      Was the WM_WINDOWPOSCHANGING arm of a hand-installed window procedure.
      The win32 widgetset already translates that message into
      LM_WINDOWPOSCHANGING carrying the same PWindowPos and delivers it here
      (win32callback.inc), so nothing needs subclassing -- and on a widget set
      that never sends it, this simply never runs. *)
    procedure WMWindowPosChanging(var aMsg: TLMWindowPosMsg);
      message LM_WINDOWPOSCHANGING;

    procedure MenuItemClick(Sender: TObject);

    (* A MENU SHORTCUT THE FOCUSED CONTROL NEEDS MORE THAN THE MENU DOES.

      TCustomForm.IsShortcut is virtual (forms.pp:721), and EVERY dispatch route
      to the main menu ends at THIS form's copy of it, because this form owns the
      TMainMenu: the parent-chain walk for a control on the main window
      (wincontrol.inc:5820), and TApplication.IsShortcut's fall back to the main
      form for a modeless tool window (application.inc:2158). A modal dialog
      never reaches it at all (application.inc:2146).

      So returning False WITHOUT calling inherited is a decline: the menu is
      never asked, DoKeyDownBeforeInterface returns False (wincontrol.inc:5876),
      and the native edit control gets the key and does its own Copy, Paste or
      Select-All. That is what lets Ctrl+A, Ctrl+C and Ctrl+V be real
      TMenuItem.ShortCuts -- drawn right-aligned in the shortcut column by the
      widget set -- instead of a caption reading "Send Keyboard Input (Ctrl+A)".

      THE RULE ITSELF IS NOT HERE. It is uEditingKeys, shared with the input
      hook that used to own it, so the two cannot come to disagree. *)
    function IsShortcut(var Message: TLMKey): boolean; override;

    { Builds the main menu from T_MENU_ARRAY and adopts it. A METHOD, so
      the handler below is named without a qualifier -- see the note there. }
    procedure InstallMenu;

    procedure MainLogDblClick(Sender: TObject);
    procedure PlayRecordingClick(Sender: TObject; const aKind: TRecordingKind);
    function  LogOffersOriginalRecording(Sender: TObject): boolean;

    (* A CLICK ON THE OPERATOR PANEL OPENS THE LOGIN PROMPT (issue 508),
      through the same command id as the menu item, OPON and Ctrl+Alt+I.
      Wired in Loaded, not in the .lfm: the panel's block is
      tools/gen_main_elements.py's, which writes no event. *)
    procedure CurrentOperatorClick(Sender: TObject);
    procedure MainLogKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
    procedure MainLogEnter(Sender: TObject);
  end;

(* THE OWNER-DRAW SEAM IS GONE (2026-09-10).

  TPossibleCallDrawProc and PossibleCallDrawProc were how MainUnit painted
  this strip: a procedure variable, a TCanvas, an item index and a
  TOwnerDrawState, because the Win32 original answered WM_DRAWITEM.

  NY4I: "if you touch a piece of code, validate if the code is doing things as
  a native LCL app would do it. If not, change it to such. The way the program
  did it before is immaterial."

  A TStringGrid draws its own Cells. The only thing left that is genuinely
  ours is WHICH COLOURS a cell takes, and the LCL has a hook for exactly that
  -- OnPrepareCanvas, called with the cell and its state, before the text is
  drawn. So there is no painting code, no canvas passed between units, and no
  procedure variable. *)

{ Creates the callsign or exchange entry field as an LCL TEdit and returns its
  HANDLE, which the caller stores in wh[mweCall] / wh[mweExchange] exactly as
  before.

  RETURNING A HANDLE, NOT THE CONTROL, is what makes this step safe on its own.
  Everything in TR4W addresses these fields through wh[] -- SetWindowText,
  focus, the caret, the colour handler -- and the message loop routes keystrokes
  by comparing Msg.HWND against wh[mweCall]. A TEdit's Handle IS that HWND, so
  every one of those paths keeps working unchanged while the control underneath
  becomes an LCL object.

  That is the point of doing it now: the loop still runs, the routing is
  untouched, and the only thing that changed is what kind of object owns the
  window. Phase 3c then moves the keyboard onto this control's own events and
  DELETES the Msg.HWND comparisons -- which it can only do once the control is
  an LCL control able to raise them. }
procedure CreateTR4WEntryField(const aId: integer;
                               const aBorder: boolean;
                               const aField: TTR4WEntryField;
                               const aFontName: string = '';
                               const aFontHeight: integer = 0;
                               const aFontBold: boolean = False);

(* WHERE AN ENTRY FIELD SITS, AND ITS FONT HEIGHT. MainUnit.LayOutMainWindow
  owns both; CreateTR4WEntryField only creates (2026-11-21). The font is
  assigned only when the height differs, because assigning a TEdit's font
  recreates its window -- see CreateTR4WEntryField -- and the dialog id is
  given back when it does. *)
procedure SetEntryFieldBounds(const aField: TTR4WEntryField;
                              const aLeft, aTop, aWidth, aHeight: integer;
                              const aFontHeight: integer);

(* THE ENTRY AREA'S LOG STATUS PANEL (uEntryStatus). SetEntryStatusBounds is
  LayOutMainWindow's, as for every control of the band; ShowEntryStatus is
  MainUnit.RefreshEntryStatus's, on the main thread only.

  ShowEntryStatus: eskNone hides the panel. Any other state shows aCaption
  -- two short lines at most (uEntryStatus.EntryStatusCaption) -- and aHint,
  which adds the store's whole reason: a sentence wrapped out of the
  narrow panel and was clipped (issue 311). The
  fill is the operator's ALERT COLOR (COLOR_ROLES_DESIGN's RoleAlert) with
  black or white text, whichever reads; the TEXT carries the meaning, so
  it reads in monochrome and when ALERT COLOR is the same red as radio
  one's TX. *)
procedure SetEntryStatusBounds(const aLeft, aTop, aWidth, aHeight: integer;
                               const aFontHeight: integer);
procedure ShowEntryStatus(const aKind: TEntryStatusKind; const aCaption, aHint: string);

(* THE EXCHANGE ABOUT TO BE SENT (issue 355). SetSentExchangeBounds is
  LayOutMainWindow's; ShowSentExchange is MainUnit.RefreshSentExchange's, on
  the main thread only. An empty aText hides the panel; any other shows it,
  with the whole text as the Hint for when the fitted font still clips. *)
procedure SetSentExchangeBounds(const aLeft, aTop, aWidth, aHeight: integer;
                                const aFontHeight: integer);
procedure ShowSentExchange(const aText: string);

{ Creates the main form and returns its handle, which becomes tr4whandle.
  aMenu is TR4W's own menu, built by CreateTR4WMenu -- CreateWindowExW used to
  take it as a parameter, so it is attached here instead. }
{ Tell the LCL the main window is on screen.

  TR4W SHOWS ITS MAIN WINDOW WITH A RAW SetWindowPos(..., SWP_SHOWWINDOW)
  (OpenOtherWindows), which the LCL cannot see.  A form whose Visible property
  is still False does not show its CHILD CONTROLS -- so the callsign and
  exchange fields were created, sized and positioned correctly and never
  appeared.  NY4I found that on the bench, 2026-08-18; every automated check
  here passed, because a control that exists with the right id at the right
  geometry looks identical to a working one unless something reads its
  Visible flag.  Dump-WindowTree now does.

  Called beside the SetWindowPos rather than replacing it: the raw call still
  does the positioning and z-order the program wants, and this only reconciles
  the LCL's own state with what already happened. }
procedure ShowTR4WMainForm;

(* THE MAIN WINDOW TAKES THE KEYBOARD ONCE START-UP HAS FINISHED -- macOS only,
  and the reason is the global menu bar.

  NY4I, 2026-09-21, running the signed 5.0.17 bundle from /Applications: "when
  I first run the mac app, I do not see a menu. But if I click where the menu
  is, then it appears." The bar carried no TR4W menus at all until the window
  was clicked.

  WHERE THE MENU BAR ACTUALLY COMES FROM. On Cocoa the LCL installs the
  application's NSMenu in exactly ONE place: TLCLWindowCallback.Activate, in
  lcl/interfaces/cocoa/cocoawsforms.pas, reached from
  TCocoaWindow.windowDidBecomeKey. So the menu bar is not a consequence of a
  form HAVING a menu -- it is a consequence of that form's window BECOMING KEY.
  A window that never becomes key never puts its menu up, and a window that
  becomes key with no Menu assigned calls SetMainMenu(0, nil) and can take the
  menu back down.

  WHY TR4W MEETS THAT AND A HELLO-WORLD DOES NOT. Everything this program does
  at start-up happens BEFORE Application.Run: the main form is shown, and then
  the saved layout restores and shows every tool window that was open last time
  (NY4I's log for this run: "restoring the Telnet window took 249 ms"). Each of
  those makes itself key as it shows -- TCocoaWSCustomForm.ShowHide calls
  makeKeyWindow explicitly -- so the window holding key when the run loop
  finally starts is the LAST tool window restored, not the main form. None of
  the tool windows has a Menu.

  SO THE FIX IS TO PROMOTE THE MAIN WINDOW TO KEY, ONCE, AFTER THE RUN LOOP IS
  GOING. That is precisely what the operator's click did by hand. It is QUEUED
  rather than done at the call site because the whole of start-up runs before
  NSApp.run(), and an activation asked for before the application has finished
  launching is not reliably honoured; from inside the loop it is.

  AND THAT WAS NOT THE DEFECT. 5.0.19 shipped the promotion above and NY4I
  reported no change: "the mac still has the issue that until I mouse over the
  menu, it does not appear right away when starting the program."

  THE PROGRAM WAS THEN INSTRUMENTED AND RUN, rather than read. Three findings,
  each from a log line produced on mac-ci with the app launched through
  LaunchServices:

    1. THE MAIN FORM IS ALREADY THE KEY WINDOW when the promotion runs --
       "form.Active=True ... win key=True main=True". His start-up restores NO
       tool window at all, so the account above of a tool window holding the
       keyboard, true as a mechanism, was never what happened on his machine.
       BringToFront therefore had nothing to change, produced no
       windowDidBecomeKey edge, and could not install anything.

    2. THE MENU IS INSTALLED ANYWAY, and fully: "mainMenu items=10
       titles=|File|Settings|Windows|Alt-|Ctrl-|Commands|Tools|Net|Help|",
       with NSApp.active=True, 300 ms into the run and long before any mouse
       moved.

    3. A HOVER CANNOT INSTALL A MENU. Nothing in this program is reached by
       the pointer entering the system menu bar.

  So the bar was installed and UNDRAWN, and the hover made the system draw
  what was already there -- which is also why it never goes away again once it
  has appeared. The fix is a redraw, not an install: see uMacMenuBar, which
  holds the one raw AppKit call this needs and the reason the LCL has no
  equivalent.

  WHAT IS STILL UNVERIFIED, stated plainly because two fixes have now been
  reported as done and were not: the state above was MEASURED, and the
  conclusion follows from it, but nobody has seen the bar draw. The screen on
  mac-ci cannot be captured over ssh -- screencapture is refused without
  Screen Recording permission -- so an operator has to look.

  THE START-UP PROMOTION IS macOS ONLY, inside {$IFDEF DARWIN}. Windows has no
  global menu bar and gtk2's is per-window, so neither platform has that
  defect, and raising the main window over the restored tool windows AT
  START-UP would be a behaviour change on both.

  THE RAISE ON ACTIVATION IS NO LONGER ARMED HERE (issue 219, 2026-11-05).
  It was, from 2026-11-01, and this call runs BEFORE the tool windows are
  restored -- that restore is queued and runs inside Application.Run -- so an
  activation from start-up could raise every window a second time while the
  operator watched. ArmActivationRaiser below is called by the restore, last. *)
procedure ScheduleMainWindowActivation;

(* ARM THE RAISE ON ACTIVATION -- see TR4WWindowsShouldRaise below. Called
  ONCE, by MainUnit.RestoreToolWindows after it has shown every tool window
  and focused the call window; a second call does nothing. The raise is
  stamped as just done, because the restore ended with one: an activation
  still queued from start-up (the LCL delivers WM_ACTIVATEAPP through
  QueueAsyncCall) falls inside the echo window and is not a second raise.
  Only the real program restores windows, so a unit test that streams the
  form is never left holding an application handler. *)
procedure ArmActivationRaiser;

(* The tick (GetTickCount64) of the last raise, which arming counts as one;
  0 while the raiser is not armed. For tests, which pin that arming makes a
  start-up activation an echo. *)
function ActivationRaiserLastRaiseMs: QWord;

(* Remove the handler, then free the raiser. Finalization, and a test that
  armed one. *)
procedure DisarmActivationRaiser;

(* THE OS ASKING TR4W TO QUIT -- Dock > Quit or a system logout -- NEVER
  REACHED ExitProgram (NY4I, bench, 2026-12-18): a digital program TR4W
  started (fldigi) stayed running after every one of these, because none of
  them is the main window's close box, the only thing MainFormCloseQuery
  answers. The Cocoa widgetset's own quit handling
  (TAppDelegate.handleQuitAppEvent_withReplyEvent, cocoaapplication.pas) calls
  Application.IntfQueryEndSession -- Application.OnQueryEndSession, cross-
  platform, the SAME hook Windows session logoff asks -- then
  Application.Terminate regardless, which runs NO TR4W cleanup: no ordered
  radio disconnect, no digital-program stop, nothing ExitProgram does.
  Settings still saved because a unit's own `finalization` section is a
  backstop for exactly this (see uLogStore's, at its own initialization/
  finalization block) -- but that is a backstop, not the real shutdown.

  ArmQueryEndSessionHandler wires Application.OnQueryEndSession to run
  ExitProgram instead, so the OS's own quit request is just another entry to
  the one shutdown path.

  Cmd-Q AND THE MENU'S "Quit TR4W" ARE NOT THAT REQUEST (issue 498). This note
  said they were, and they went on ending the program without ExitProgram: they
  are an LCL menu item with a handler of its own. RouteQuitMenuItem
  (uMacMenuBar) points it here -- at arming, and again when TR4W becomes
  active, because the menu is not on the bar until a window has been. What
  still slips past is caught after RunLCLApplication returns. Armed once, by MainUnit.RestoreToolWindows, beside
  ArmActivationRaiser -- the real program only; a unit test that streams a
  form must not pick up an Application-level handler it never asked for. *)
procedure ArmQueryEndSessionHandler;

(* Remove the handler. Finalization, and a test that armed one. *)
procedure DisarmQueryEndSessionHandler;

(* COMING BACK TO TR4W FROM ANOTHER PROGRAM PUTS EVERY TR4W WINDOW IN FRONT,
  AND THE MAIN WINDOW ON TOP OF THEM (NY4I, bench, 2026-11-01).

  WHY IT DID NOT, read from the LCL source rather than guessed:

    * THE MAIN FORM IS UNOWNED. ShowInTaskBar = stAlways, and
      TWin32WSCustomForm.CreateHandle (win32wsforms.pp) only nominates an owner
      for stDefault and stNever, so its owner is 0.
    * EVERY TOOL WINDOW IS OWNED BY THE HIDDEN APPLICATION WINDOW. They are
      stDefault, MainFormOnTaskBar is False, so the same routine gives them
      Win32WidgetSet.AppHandle. LeaveFormUnowned (issue #1) removes the owner
      FORM; this owner is the widgetset's and remains.
    * Windows raises an owned window together with its owner's other owned
      windows, so clicking any tool window brings all of them forward as one
      group. The main window is not in that group and keeps its old place,
      behind whichever tool window covered it.
    * Nothing in the LCL corrects that: the WM_ACTIVATEAPP arm calls
      RestorePopups only when MainFormOnTaskBar is set (win32callback.inc), and
      no form here is fsStayOnTop.

  THE FIX IS THE LCL'S OWN ACTIVATE EVENT. Application.OnActivate fires once
  per switch INTO the program -- TApplication.Activate returns at once while
  AppActive is set -- so a click from one TR4W window to another never
  reaches it. The handler queues the raise, so it runs after the windowing
  system's own raise and the click have been processed (the LCL already
  delivers the activation through QueueAsyncCall; this queues once more).

  THE RAISE: every TR4W window that is showing, bottom first in the LCL's own
  activation order (Screen.CustomFormsZOrdered, lower index on top), then the
  main window last. BringToFront is SetForegroundWindow, which puts each one
  above EVERY window on the desktop, so other programs' windows end up behind
  all of TR4W's, and the tool windows keep their order among themselves.
  Raising the main window last activates it, and its OnActivate
  (MainFormActivate) puts the caret back in the call or exchange field.

  NOTHING RUNS WHILE A MODAL IS UP -- the modal is the window that must be in
  front, and TCustomForm.SetZOrder would refuse the raise anyway
  (customform.inc). Nothing runs if the operator switched away again before
  the queued call ran, or if the main window is hidden or minimised.

  THE COST, for the bench: a tool window the operator clicked to come back
  loses the keyboard to the entry field, and the main window covers it where
  the two overlap. That is the behaviour NY4I asked for. *)
function TR4WWindowsShouldRaise(const aAppActive, aMainShowing,
                                aMainMinimized, aModalUp,
                                aTerminated: boolean): boolean;

(* AN ACTIVATION THAT ARRIVES THIS SOON AFTER A RAISE IS ITS ECHO, NOT THE
  OPERATOR, and is ignored -- so the raise can never feed itself.

  Windows and Cocoa report activation for the APPLICATION (WM_ACTIVATEAPP on
  the hidden window; applicationDidBecomeActive), and raising TR4W's own
  windows produces neither. gtk2 DERIVES it from per-window focus: a focus-out
  with no focus-in within 50 ms deactivates the application
  (TGtk2WidgetSet.StartFocusTimer) and the next focus-in activates it again.
  A window manager slow to hand focus between the windows being raised would
  therefore re-arm the raise, and each raise would re-arm the next. aLastRaise
  = 0 means no raise has run yet. *)
function IsActivationEcho(const aNowMs, aLastRaiseMs: QWord): boolean;

const
   ACTIVATION_ECHO_MS = 1000;

(* Call when the auto-send arrow moved, showed or hid. *)
procedure KeepSentExchangeRightOfArrow;

(* WHICH WINDOWS GO UP WITH THE MAIN ONE: a showing, top-level, non-minimised
  form that is not the main window and not a hint. *)
function RaisedWithTheMainWindow(const aIsMain, aShowing, aMinimized,
                                 aHasParent, aIsHint: boolean): boolean;

(* THE WINDOW THAT WAITS FOR AN ANSWER OVER aWindow, a message box; 0 when there is
  none, and always 0 off Windows. *)
function DialogOver(const aWindow: LCLType.HWND): LCLType.HWND;

(* MINIMISING THE MAIN WINDOW HIDES TR4W's OTHER WINDOWS, AND RESTORING IT
  SHOWS THOSE AGAIN (issue 422). The tool windows are unowned on purpose
  (issue 1), so the window system does not do this for us. A window hidden
  here is still OPEN: every layout save asks WindowIsOpen, not Visible, or a
  quit while minimised would record every one of them as closed. Closing one
  while it is hidden calls ForgetHiddenWindow, so restore does not bring it
  back. *)
procedure HideWindowsWithTheMainWindow;
procedure ShowWindowsHiddenWithTheMainWindow;
function IsHiddenWithTheMainWindow(const aForm: TCustomForm): boolean;
function WindowIsOpen(const aForm: TCustomForm): boolean;
procedure ForgetHiddenWindow(const aForm: TCustomForm);

(* THE POSSIBLE-CALL STRIP: its colours, once.

  DESIGNED IN uMainForm.lfm (a TStringGrid that holds its callsigns) and
  configured here. It replaced an owner-drawn Win32 LISTBOX.

  ITS GEOMETRY IS NOT APPLIED HERE: it is alBottom in pnlBottomBand (the
  .lfm), and its height and cell size follow the runtime scale, so they are
  MainUnit.LayOutMainWindow's, through SetPossibleCallSize. Designed identity,
  runtime size -- the two are not in conflict (NY4I, 2026-08-22). Each cell's
  own colours come from the strip's OnPrepareCanvas. *)
procedure CreateTR4WPossibleCallList;

(* THE STRIP'S HEIGHT, ROW HEIGHT AND COLUMN WIDTH -- MainUnit.LayOutMainWindow's
  to decide. Its place and width are its band's: it is alBottom there. *)
procedure SetPossibleCallSize(const aHeight, aItemHeight, aColumnWidth: integer);


(* THE EDITABLE LOG -- the contest log on the main window.

  A TLogGrid: an LCL-drawn grid holding no rows, which asks for the record it
  is painting. See uLogGrid.

  IT RETURNS NOTHING. It used to return an HWND, and roughly thirty call sites
  reached the control through wh[mweEditableLog] to set a colour, read the
  header, ask which row was selected or set a column width. Every one of those
  is a routine below now. The handle was not an implementation detail worth
  keeping: one of those sites replaced the control's window style wholesale and
  left the log blank for three sessions. *)
procedure CreateTR4WEditableLog(const aLeft, aTop, aWidth, aHeight: integer);

(* THE ROW COUNT, TAKEN FROM THE LOG ITSELF.

  ONE DEFINITION, because there were two and they could disagree. LoadinLog set
  the grid from LogSourceRecordCount while the logging path set it from
  tRestartInfo.riTotalRecordsInLog -- a counter maintained by hand, in two
  units, and reset to zero by a third. Two numbers for "how many records are in
  the log" is how a freshly logged QSO can shrink the grid instead of growing
  it.

  It also opens the source if something has closed it, so the count and the
  rows come from the same place in the same state. *)
procedure TR4WEditableLogRefreshCount;

(* How many log records exist. Setting it is what makes the log appear. *)
procedure TR4WEditableLogSetCount(const aCount: Int64);

(* Forget cached rows -- after an edit, a rescore or a reload. *)
procedure TR4WEditableLogRefresh;

(* Colours from TWindows[mweEditableLog], and the gridlines setting. *)
procedure TR4WEditableLogApplyColors;
procedure TR4WEditableLogSetGridLines(const aOn: boolean);

(* Put the newest QSO in view, which is where an operator looks. *)
procedure TR4WEditableLogScrollToEnd;

(* The selected row as a LOG RECORD index, or -1. The one definition of that
  mapping; the double-click mismatch came from having had two. *)
function  TR4WEditableLogSelectedRecord: Int64;
procedure TR4WEditableLogSelectRecord(const aIndex: Int64);

procedure TR4WEditableLogFocus;
function  TR4WEditableLogVisible: boolean;
procedure TR4WEditableLogShow(const aVisible: boolean);

(* The callsign in one row, read from the log. *)
function  TR4WEditableLogCallsignAt(const aIndex: Int64): string;

(* PREVIOUS QSOs WITH THE STATION BEING WORKED -- the "B4" list.

  IT SHARES THE EDITABLE LOG'S RECTANGLE and the two swap: showing one hides
  the other. That is what the Win32 version intended.

  IT NEVER WORKED. tPreviousDupeQSOsWndHandle was declared and used and NEVER
  ASSIGNED -- always 0 -- so ListView_DeleteAllItems, tAddContestExchangeToLog
  and ShowWindow were all no-ops on a null handle, and the only thing that did
  happen was the editable log being hidden to make room for a window that did
  not exist. With AUTO DISPLAY DUPE QSO on, working a dupe blanked the log area
  and showed nothing. Found 2026-09-04 while converting it.

  The records are held here rather than re-read: the caller has them in hand
  from its scan, and a handful of dupes is not worth a second pass. *)
procedure TR4WPreviousDupesSet(const aQsos: array of ContestExchange);
procedure TR4WPreviousDupesShow(const aVisible: boolean);

(* THE MAIN WINDOW FONT AND aRowHeight ON BOTH LOG GRIDS -- the editable log
  and, once it exists, the B4 list. Both follow the main window's scale. *)
procedure ScaleMainLogGrids(const aRowHeight: integer);

(* Builds the main window. It RETURNED ITS HWND until 2026-09-07, for the one
  caller that assigned tr4whandle -- and that global is gone, so the result had
  no reader and the signature was the last thing making this an HWND-shaped
  operation. *)
procedure CreateTR4WMainForm;

var
  { The form itself.  Exposed because Phase 3b parents LCL controls onto it and
    Phase 3c hands it to Application.Run.  Nothing else should need it: the rest
    of the program continues to work in tr4whandle. }
  TR4WMainForm: TTR4WMainForm = nil;
  TR4WCallEdit: TEdit = nil;
  TR4WEditableLog: TLogGrid = nil;

  { The B4 list -- see TR4WPreviousDupesSet.  Created on first use, because a
    contest may never show one. }
  TR4WPreviousDupes: TLogGrid = nil;
  TR4WExchangeEdit: TEdit = nil;

{ THE ENTRY FIELDS.

  Ordinary LCL property access, guarded once rather than per call site.  Two
  hazards make the guard necessary and both are compiler-invisible: these
  objects are NIL on the headless /EXPORT path, and reaching them off the main
  thread is now a crash where the Win32 they replaced was a harmless no-op.
  The full history, and what licensed the conversion, is on the implementation
  side. }
function  EntryText(const aEdit: TEdit): string;
procedure SetEntryText(const aEdit: TEdit; const aText: string);
procedure SetEntrySel(const aEdit: TEdit; const aStart, aLength: integer);
function  EntrySelStart(const aEdit: TEdit): integer;
function  EntrySelLength(const aEdit: TEdit): integer;
procedure FocusEntry(const aEdit: TEdit;
                     const aBringForward: boolean = False);
procedure SetEntryColors(const aEdit: TEdit; const aBack, aText: TColor);


{ ---------------------------------------------------------------------------
  THE MAIN WINDOW'S OWN ELEMENTS.

  Forty-two of the fifty TMainWindowElement entries were raw Win32 STATIC
  controls, created by one loop in CreateMainWindow from the metadata in
  TWindows[] and painted by TR4W's WM_CTLCOLORSTATIC handler.  They are LCL
  TPanels now, held here, one per element.

  A TPanel RATHER THAN A TLabel, because a Win32 static in this program is not
  just text: defStyle is SS_CENTER or SS_SUNKEN, and DefStyleDis adds
  WS_DISABLED.  A panel has all three -- Alignment, BevelOuter and Enabled --
  where a label would need a container for the border.

  STILL CREATED IN CODE, NOT IN THE .lfm, and deliberately: their positions come
  from TWindows[] in character cells scaled by `ws`, which changes with the
  font.  A designed layout would have to duplicate that table, and the table is
  what the rest of the program reads.  See the note on the form class above. }
(* Binds the designed panels to their elements. Called once, by
  CreateTR4WMainForm. *)
procedure BindMainElements;

(* Gives an element's panel its style -- bevel, alignment, enabled, visible --
  and an empty caption. WHERE it sits and its font are
  MainUnit.LayOutMainWindow's (the panel's SetBounds, SetElementFont). *)
procedure CreateMainElement(const aElement: TMainWindowElement;
                            const aStyle: cardinal);
function  MainElement(const aElement: TMainWindowElement): TPanel;
procedure SetElementText(const aElement: TMainWindowElement; const aText: string);
procedure SetElementColors(const aElement: TMainWindowElement;
                           const aBack, aText: TColor);
procedure ShowElement(const aElement: TMainWindowElement; const aVisible: boolean);
procedure EnableElement(const aElement: TMainWindowElement; const aEnabled: boolean);

(* ------------------------------------------------------------------------
  THE TWO CHANNELS THE MAIN WINDOW HAS FOR TELLING THE OPERATOR SOMETHING.

  They were ONE -- pnlQuickCommand's caption, written from ~120 call sites --
  and mixing them is what let a dead radio error outlive the radio.

    STATUS   a projection of a CONDITION.  Its own panel, one per owner, and
             it stays until the owner clears it.  NEVER on a timer.
    NOTICE   an EVENT announcement.  pnlQuickCommand, wiped after 30 s,
             restarted by the next notice.

  Both are MAIN-THREAD-SAFE FROM ANY THREAD, by different routes: the text
  goes through SetElementText / the status bar on the main thread, and an
  off-thread caller is deferred and REPORTED rather than tolerated.
  ------------------------------------------------------------------------ *)

(* THE HEIGHT THE STRIP TAKES, ASKED OF THE CONTROL.

  MainUnit adds it to the client height it hands MakeMainWindowResizeable, so
  the strip is space the window GAINED: the bottom band sits on top of it,
  both alBottom (plan stage e5), and nothing above it moved when it was added.

  ASKED, NOT STATED, because a status bar's height is the widget set's
  business and differs between Windows, gtk2 and Cocoa. *)
function  MainStatusBarHeight: integer;

(* SET (OR CLEAR, WITH '') ONE OWNER'S STATUS PANEL.  MAIN THREAD.

  Off the main thread, go through uPanelUpdate.PostStatusText -- which is what
  every radio caller does, because it also coalesces. *)
procedure SetStatusText(const aOwner: TStatusOwner; const aText: string);

(* WHAT THAT PANEL IS SHOWING.  MAIN THREAD.  The panel IS the state, so this
  is how a test -- or anything else -- asks; there is no shadow flag. *)
function  StatusText(const aOwner: TStatusOwner): string;

(* FREE AN OBJECT THAT Application.QueueAsyncCall MAY STILL HOLD A CALL FOR --
  unqueue its calls first, then free it.  For a unit's finalization: the LCL
  drains the async queue AFTER unit finalization, so a queued call against a
  freed target runs on freed memory.  The body says more.  Public since
  2026-10-26: uStateBridge's GBridge is its second caller. *)
procedure FreeDeferralTarget(var aTarget: TObject);

(* UNQUEUE EVERY Application.QueueAsyncCall FOR aTarget, IF THERE IS STILL A
  QUEUE TO TAKE IT FROM -- the guard FreeDeferralTarget uses, named once so a
  destructor can use it too (uSetupWizardForm). A nil Application, or one that
  has stopped its queue, is skipped: nothing queued can run any more. *)
procedure UnqueueAsyncCalls(const aTarget: TObject);

(* SHARE THE STRIP'S WIDTH OUT BETWEEN ITS PANELS.

  A TStatusBar PANEL HAS A FIXED WIDTH AND DOES NOT FOLLOW ITS PARENT.  The
  .lfm's four widths -- 200, 200, 200, 206 -- sum to exactly the design-time
  ClientWidth of 806, which looks correct in the designer and is wrong at run
  time in both directions: MakeMainWindowResizeable sets the client width from
  the LAYOUT (ws * 46, which is a font measurement and is not 806), so the
  panels either fall short of the right edge or run past it, and the last one
  clips.

  EQUAL SHARES, WITH THE REMAINDER ON THE LAST PANEL, so integer division cannot
  leave a gap: three panels of Width div 4 and the fourth taking whatever is
  left.  Public because the test asks for the widths after a resize, and because
  MakeMainWindowResizeable calls it once when the real client width is known. *)
procedure LayOutStatusPanels;

(* GIVE THE STRIP ONE FONT THAT HOLDS ITS LONGEST STATUS (issue #142).

  The panels are a quarter of a strip that is 46 * ws wide, a number that
  knows nothing of the system UI font -- and the strip painted in that font.
  On Windows (Segoe UI 9) "** DISCONNECTED from DX Cluster" was 187 px against
  187 px of room at ws = 17; on the gtk2 runner (DejaVu Sans 14 px) it was 246
  and clipped, with three others.

  SO THE STRIP CARRIES AN EXPLICIT FONT: the main window's face at regular
  weight, starting at 9 pt -- today's Windows size, never larger -- and one
  pixel smaller at a time until the widest of the four connection prefixes,
  for both subsystems, fits the narrowest panel of a strip aWidth wide.
  Measured, not tabled, because which face a font name resolves to is the
  platform's business (Arial is Liberation Sans or DejaVu on Linux).
  Measured on Windows at ws = 17, 2026-11-01: Arial at 12 px makes that
  status 200 px, so the strip is Arial 11 px and it is 167.

  A TStatusPanel has no font of its own, so the strip's font is the only
  native lever. Called when the form streams (with MainWindowLayoutWidth) and
  from MakeMainWindowResizeable with the real width; logged once each time. *)
procedure ApplyStatusStripFont(const aBar: TStatusBar; const aStripWidth: integer);

(* PUT A NOTICE UP AND RESTART ITS 30 S WIPE.  Any thread.

  An EMPTY notice clears the panel and STOPS the timer rather than arming one:
  there is nothing to wipe.  That is what QuickDisplay('') has always meant. *)
procedure ShowQuickCommandNotice(const aText: string);

(* THE NOTICE aText IS NO LONGER TRUE: clear it if it is still the one showing.
  Any newer notice stays. Any thread. *)
procedure WithdrawQuickCommandNotice(const aText: string);

(* Is the wipe armed?  For the tests, which pin that a notice arms it and a
  status does not. *)
function  QuickCommandNoticeArmed: boolean;

procedure SetElementLeft(const aElement: TMainWindowElement; const aLeft: integer);
{ The fonts are built with tCreateFont and handed round as HFONTs; an LCL
  control paints its caption from its own TFont, so the SHAPE is passed rather
  than the handle. }
procedure SetElementFont(const aElement: TMainWindowElement;
                         const aName: string; const aHeight: integer;
                         const aBold: boolean);

(* Put the main window back where -- and at what size -- it was left.
  Reads the rect FindAndSaveRectOfAllWindows wrote. A rect with no size (a
  first run) keeps the laid-out size, plus aUnsavedExtraHeight in height. A
  saved width narrower than the window's MinWidth is widened to it. *)
procedure RestoreMainWindowBounds(const aSaved: TRect;
                                  const aUnsavedExtraHeight: integer);

(* Size the main window and set what the operator may resize it to: never
  narrower than aClientWidth (the layout width) until ArmScaling lowers that
  to the layout at WS_MIN (plan stage e4), never shorter than
  aMinClientHeight, and otherwise free in both axes (plan stage e3). The
  constraints are released before the client is sized, so a call at a
  smaller scale can shrink the window.

  ALL THREE FIGURES ARE CLIENT SIZES. The width was an OUTER size until
  2026-09-09; see the body for what that cost. *)
procedure MakeMainWindowResizeable(const aClientWidth, aClientHeight,
                                   aMinClientHeight: integer);

(* THE FLOORS, GIVEN AS CLIENT SIZES: Constraints.MinWidth and MinHeight are
  OUTER sizes, so each gets what this form measures between its outer and
  client size. One place for that arithmetic: MakeMainWindowResizeable and
  the rescale both call it. No MaxWidth or MaxHeight. *)
procedure SetMainWindowFloors(const aMinClientWidth, aMinClientHeight: integer);

(* WHO IS TOLD THAT THE MAIN WINDOW'S SCALE CHANGED (plan stage e4, NY4I:
  the tool windows that use the main window's scale follow it live). A
  window adds its handler when it is created and removes it in its
  destructor, as the Network window does with uNetLink.NetLinkObservers. The
  handler runs on the main thread, after the main window is laid out at the
  new ws; Sender is the main form. *)
procedure AddMainScaleObserver(const aObserver: TNotifyEvent);
procedure RemoveMainScaleObserver(const aObserver: TNotifyEvent);

(* After the main window is shown and settled: the scale follows the width
  from here on. See TTR4WMainForm.ArmScaling. *)
procedure ArmMainWindowScaling;

(* THE THREE BANDS' SIZES AT THE CURRENT CLIENT SIZE: the top band
  aTopHeight tall, its needs block aNeedsWidth wide at the right edge, the
  bottom band aBottomHeight tall above the status strip. MainUnit.
  LayOutMainWindow's, from uMainLayout. See the body for why each band is
  given its whole rectangle and not only the dimension that follows ws. *)
procedure PlaceMainBands(const aTopHeight, aNeedsWidth, aBottomHeight: integer);

(* THE WIDTH THE BOTTOM BAND SPANS: the form's client width, 0 before the form
  exists (which uMainLayout.StretchX treats as "do not stretch").

  THE FORM'S, NOT pnlBottomBand.Width: PlaceMainBands gives the band exactly
  this, and inside the form's Resize the band may not have been realigned yet,
  so its own Width can still be the old one. ScaleForClient reads the same
  number, so the scale and the stretch agree. *)
function MainClientWidth: integer;

(* ONE REPORT OF WHERE THE LAYOUT LANDED: every control past its parent's
  client area at Warn, and every control's bounds at Debug. CreateMainWindow
  calls it once the window is sized and laid out. *)
procedure ReportMainWindowLayout;

(* WHAT THE DISPLAY IS, at Info, so a report of a clipped row or a window
  opened off the screen (issues 482 and 483) can be answered from tr4w.log:
  the screen size, how many monitors, each one's bounds and work area, and the
  display scaling (PixelsPerInch / 96). Called at start-up and when the layout
  changes. aWhy says which. *)
procedure LogDisplayFacts(const aWhy: string);

(* DOES THE TEXT FIT ITS ROW (issue 482): for the possible-calls strip and the
  quick-command (warnings) row, the scale, the font height the layout asked
  for, the height the control's font really has, the text height measured in
  that font, and the height the row gives it. One Info line each, at the end
  of every MainUnit.LayOutMainWindow (start-up and each scale step); Warn when
  the measured text is taller than the room. aRequestedHeight is the
  character height LayOutMainWindow passed (ElementFontHeight). *)
procedure ReportMainRowFit(const aWS, aFontSize, aRequestedHeight: integer);

(* THE TWO PROGRESS BARS (last hour, rate), AND THE MINITOUR ROW.

  Designed TProgressBars now, where they were msctls_progress32 windows driven
  by PBM_* messages from LOGWIND. Every message had a property:

     PBM_SETPOS       -> Position          PBM_SETRANGE   -> Max
     PBM_SETSTEP      -> Step              PBM_SETMARQUEE -> Style pbstMarquee

  THE TWO THAT DID NOT ARE PBM_SETBARCOLOR AND PBM_SETBKCOLOR. This note used
  to say they "were already doing nothing" and had not been on screen "for as
  long as the manifest has". TRUE OF 5.x ONLY, and the reasoning hid what D7
  looked like (issue 484): D7's W11.manifest declares NO Common-Controls
  dependency, so D7 ran comctl32 version 5, which HONOURS both messages -- its
  tour bar was yellow on black, in NY4I's 4.150 screenshot. This tree's
  W11.manifest asks for version 6, under which the themed control ignores
  both. And the LCL offers nothing to ask with: TCustomProgressBar has no bar
  colour, and the win32 widget set never sends either message (Lazarus 4.8,
  comctrls.pp and win32wscomctrls.pp, read 2026-12-16). Neither does gtk2 or
  Cocoa paint a progress bar in a colour the program chooses.

  SO THE TOUR BAR IS NOT A TProgressBar ANY MORE (issue 484): a black TPanel
  holding a yellow TShape, two stock controls that draw themselves in the
  colours they are given on every widget set, with the shape's width set from
  uMinitour.MinitourFillWidth. Its marquee at a tour's start is the shape
  sweeping across the panel on an app timer (atTourMarquee).

  ALSO GONE: a SetWindowLong(GWL_STYLE) pair that switched the tour bar in and
  out of marquee mode by rewriting its window style wholesale. That is the same
  move that blanked the log grid for three sessions -- see uLogGrid. *)
type
   TMainProgressBar = (mpbLastHour, mpbRate);

procedure SetProgressBounds(const aBar: TMainProgressBar;
                            const aLeft, aTop, aWidth, aHeight: integer);
(* SetProgressMax, SetProgressMarquee and ShowProgressBar went with the tour
  bar (issue 484): it was their only caller. *)
procedure SetProgressPosition(const aBar: TMainProgressBar; const aValue: integer);

(* THE MINITOUR ROW: the tour bar (pnlTourBar holding shpTourFill) and the
  readout beside it (pnlTourDuration). MAIN THREAD.

  NO HANDLE IS ASKED FOR, AND THAT IS ISSUE 484's DEFECT. Both controls are
  hidden in the .lfm, the LCL makes a window only for a VISIBLE child
  (TWinControl.CreateWnd), and these used ControlUsable -- which demands
  HandleAllocated -- so every call, the show included, did nothing: the row
  never appeared, while the quick-command panel beside it was still narrowed.
  Visible, bounds, a caption and a width are properties the LCL stores without
  a window, so these test only that the control exists.

  ShowTourRow shows or hides both and stops the marquee when hiding.
  ShowTourProgress fills the bar to aPosition of aDuration (D7's rule), or runs
  the marquee instead while aMarquee. Re-filled on every SetTourBarBounds, so a
  resize keeps the fraction. *)
procedure SetTourBarBounds(const aLeft, aTop, aWidth, aHeight: integer);
procedure SetTourDurationBounds(const aLeft, aTop, aWidth, aHeight: integer);
procedure SetTourDurationText(const aText: TCaption);
procedure ShowTourRow(const aVisible: boolean);
procedure ShowTourProgress(const aPosition, aDuration: integer; const aMarquee: boolean);

{ THREE THINGS THAT USED TO BE INJECTED KEYSTROKES.

  Each was a PostMessage into an entry field's window -- a space, the
  start-sending key, a paste -- and the POST was doing real work: it deferred
  the action until the message being handled had finished.  Calling the same
  code directly instead would run it INSIDE the current key or click, which is a
  reentrancy change, not a syntax one.

  So the deferral is kept, through Application.QueueAsyncCall, which is what
  this program already uses to hand work to the main loop (see uPanelUpdate).
  What goes away is the pretence that a synthetic keystroke is being typed. }
{ Put a call into the call field FROM ANY THREAD, caret at the end.
  MainUnit.PutCallToCallWindow uses this when it is not on the main thread. }
procedure QueuePutCallToCallField(const aCall: string);

{ Clear both entry fields and return focus to the call field, FROM ANY THREAD.
  The "ready for the next QSO" gesture; uWSJTX's two copies of it call this. }
procedure QueueClearCallAndFocus;

{ Clear the exchange field FROM ANY THREAD. MainUnit.tCleareExchangeWindow uses
  this when it is not on the main thread. }
procedure QueueClearExchangeField;

procedure QueueAppendSpaceToExchange;
procedure QueueStartSendingKey(const aKey: AnsiChar);
procedure QueuePasteIntoCallField;

{ The possible-call strip -- a TStringGrid, and it HOLDS THE CALLSIGNS.

  It was an owner-drawn listbox holding N empty strings, with the text living
  in a global the paint handler indexed by item position. See the
  implementation for what that cost. }
procedure ClearPossibleCalls;
{ Appends one candidate and returns its index, or -1 when there is no strip.
  The CALLSIGN goes in; the control holds it. }
function  AddPossibleCall(const aCall: string;
                          const aDupe: boolean): integer;
function  PossibleCallCount: integer;
function  SelectedPossibleCall: integer;
procedure SelectPossibleCall(const aIndex: integer);
procedure OutlineSelectedCall(const aCanvas: TCanvas; const aRect: TRect;
                              const aThickness: integer);
procedure PossibleCallsUpdated;
{ The list draws its own items, so it paints from its own TFont -- tWM_SETFONT
  on the handle would be ignored.  Same three numbers tCreateFont was given. }
procedure SetPossibleCallFont(const aName: string; const aHeight: integer;
                              const aBold: boolean);

implementation

{$R *.lfm}

uses
   // IMPLEMENTATION-section, so these are not imposed on anything that uses
   // this unit and a cycle back to here is legal.
   //
   (* FIRST, so every unit after them still wins a name they share: these two
     were added for three identifiers (2026-11-22) and must not shadow
     anything the units below already answered. Used QUALIFIED. *)
   uRemMultWorkState,  // ReadableTextOn -- the entry status panel's text colour
   uAppStrings,        // SEntryFieldCallName -- the entry fields' accessible names
   LOGSUBS2,           // ExitProgram -- the close path, see MainFormCloseQuery
   uLCLApplication,        // ApplyStartupTaskBarBehavior -- the button, at the show
   uWindowSnap,       // SnapWindowToEdges -- shared by both drag paths
   uFunctionKeys,      // ShowFMessages -- the F-key strip, on activate
   uMMTTY,             // MMTTY.MMTTYEngine -- see MainFormWindowStateChange
   Menus,              // TMenuItem -- the menu is a TMainMenu now
   uMenu,              // BuildTR4WMainMenu -- the menu from T_MENU_ARRAY
   uEditingKeys,       // KeystrokeBelongsToTheFocusedControl -- see IsShortcut
   uSystemWatch,       // the display-layout poll -- see SystemWatchTick
   uGetServerLog,      // the headless-sync state
   uContestRegistry,   // StoredQSOIsXQSO -- a grid row greys an X-QSO (Q98 S1)
   SysUtils,           // UpperCase
   Math,               // Max -- a restored width is never below MinWidth
   uCrashLog,        // OnMainThread / ReportOffMainThread / LogCaughtException
   uMacMenuBar,        // ForceMenuBarRedraw -- the macOS bar, see ScheduleMainWindowActivation
   (* Grids moved to the INTERFACE clause -- lstPossibleCall is a TDrawGrid
      and a published field's type has to be visible there. It was here
      for TGridOptions (TR4WEditableLogSetGridLines). *)
   uMainThreadWork,    // RequestMainThreadJob -- the colour sweep, coalesced
   uLogSource,         // the virtual log list reads through the seam
   uLogDatabase,       // SQLiteIsBusy -- TR4WEditableLogRefreshCount on a busy log
   uConfigValues,      // Config.ShowGridLines
   uMainGrids,         (* RefreshMainGridColors *)
   uFlowGrid,          (* HideFocusRect *)
   uDrawingDark,       (* WatchDrawingDark *)
   uDrawnColors,       (* DrawnElement, RoleColor -- light or dark, issue 408 *)
   uSettingsModel,     // Settings.Font.Face -- the strip's face, ApplyStatusStripFont
   uTR4WStrings,       // TC_CONNECTINGTO and siblings -- what the strip must hold
   uPanelUpdate,       // StatusSubsystemName -- the name each status ends with
   uMainLayout,        // LogRowHeight -- the log grids' row height at a scale
   LazMethodList,      // TMethodList -- the main scale's observers
   uLCLFormHelpers,    // ShowWithoutTakingFocus -- restoring after a minimise
   uMinitour,          // MinitourFillWidth -- the tour bar (issue 484)
   uAppTimers,         // atTourMarquee -- the tour bar's marquee
   uPlayRecording,     // PlayRecordingOfRecord -- the log's right-click menu
   uPrefsForm,         // BringPreferencesToFront -- the activation raiser
   {$IFDEF WINDOWS}
   InterfaceBase,      // WidgetSet.AppHandle -- RaiseNativeDialogs
   {$ENDIF}
   MainUnit, uAppLogger;           // LogRowTextFor, Config -- see CreateTR4WEditableLog

const
   (* The name the B4 list keeps its column widths under, in the 'columns'
     section of settings\tr4w.json (issue 234). On disk, so never renamed.
     The main log has none: its widths are the contest's (WidthsPerContest). *)
   PREVIOUS_DUPES_COLUMNS_NAME = 'PreviousDupes';

(* WHY THIS FORM'S MESSAGE HANDLERS ARE KEYED ON LM_, NOT WM_.

  TR4W used to put its own window procedure in front of the LCL's on this
  form's HWND, so it could answer nine raw Win32 messages. The subclass is
  gone -- all nine are ordinary LCL events or an LCL message handler, and the
  list of where each one went is beside the routines they replaced, further
  down. The REASON the subclass existed is kept, because it is why the
  replacement is shaped the way it is.

  THE LCL RENAMES MESSAGES BEFORE ANY FORM SEES THEM. The first attempt at
  this overrode TWinControl.WndProc and matched TLMessage.msg against the
  Win32 numbers:

    WM_CLOSE   arrives as LM_CLOSEQUERY                (win32callback.inc:2094)
    WM_COMMAND arrives as CN_COMMAND via Perform, for a raw HMENU        (:2205)

  and WM_DRAWITEM, WM_MEASUREITEM, WM_CTLCOLOR* and WM_LBUTTONDOWN are
  consumed by the widgetset's own handlers on the way past. A test keyed on
  the Win32 numbers therefore never matched: TR4W's menu did nothing, the
  program could not be closed and had to be killed, and owner-drawn parts of
  the main window were drawn by the wrong code.

  Found on the bench by NY4I, 2026-08-18. No gate caught it -- the smoke
  runner asserts only that the process SURVIVED a command, which a program
  that refuses to exit does very well indeed.

  So WMWindowPosChanging below is declared `message LM_WINDOWPOSCHANGING`,
  which is the name the widgetset actually delivers. Everything else is a
  published event, which cannot be got wrong this way at all. *)
type
   { AN ELEMENT OPERATION THAT ARRIVED ON THE WRONG THREAD.  See the note on
     ElementOnMainThread for why this exists. }
   TElementOp = (eoText, eoShow, eoEnable, eoColors);

   PElementWork = ^TElementWork;
   TElementWork = record
      Op: TElementOp;
      Element: TMainWindowElement;
      Text: string;
      Flag: boolean;
      Back, Fore: TColor;   // eoColors only
   end;

function ControlUsable(const aCtrl: TWinControl): boolean; forward;

{ Defined with the deferred actions further down, because that is where the
  queue it uses lives.  Called by the three element accessors above it. }
function ElementOnMainThread(const aOp: TElementOp;
                             const aElement: TMainWindowElement;
                             const aText: string; const aFlag: boolean;
                             const aCaller: CodePointer): boolean; forward;

{ The colour accessor's arm of the same guard.  Separate because colours are two
  TColors rather than a string and a flag, and widening the shared signature to
  carry four payload arguments for the sake of one caller reads worse than this. }
function ElementOnMainThreadColors(const aElement: TMainWindowElement;
                                   const aBack, aFore: TColor;
                                   const aCaller: CodePointer): boolean; forward;

{ ---------------------------------------------------------------------------
  THE ELEMENT CONTROLS.
  --------------------------------------------------------------------------- }

var
   { BEGIN GENERATED MAIN-WINDOW ELEMENT MAP -- tools/gen_main_elements.py }
   { Each element and the component that shows it.  Generated from the same
     table as the .lfm, so a row added to TWindows[] cannot reach one and
     miss the other. }
   ELEMENT_COMPONENTS: array[0 .. 45] of
      record
         Element: TMainWindowElement;
         Name:    string;
      end = (
      (Element: mweAutoSendCount; Name: 'pnlAutoSendCount'),
      (Element: mweBandMode; Name: 'pnlBandMode'),
      (Element: mweBeamHeading; Name: 'pnlBeamHeading'),
      (Element: mweClock; Name: 'pnlClock'),
      (Element: mweCodeSpeed; Name: 'pnlCodeSpeed'),
      (Element: mweComputerID; Name: 'pnlComputerID'),
      (Element: mweContestTimeLeft; Name: 'pnlContestTimeLeft'),
      (Element: mweCountryName; Name: 'pnlCountryName'),
      (Element: mweCQQSOCounter; Name: 'pnlCQQSOCounter'),
      (Element: mweCQTotal; Name: 'pnlCQTotal'),
      (Element: mweCurrentOperator; Name: 'pnlCurrentOperator'),
      (Element: mweDate; Name: 'pnlDate'),
      (Element: mweDupeInfoCall; Name: 'pnlDupeInfoCall'),
      (Element: mweFootSwitch; Name: 'pnlFootSwitch'),
      (Element: mweFullTime; Name: 'pnlFullTime'),
      (Element: mweLocator; Name: 'pnlLocator'),
      (Element: mweHourRate; Name: 'pnlHourRate'),
      (Element: mweInsert; Name: 'pnlInsert'),
      (Element: mweLastQSOTime; Name: 'pnlLastQSOTime'),
      (Element: mweLocalTime; Name: 'pnlLocalTime'),
      (Element: mweMasterStatus; Name: 'pnlMasterStatus'),
      (Element: mweNewMultStatus; Name: 'pnlNewMultStatus'),
      (Element: mweMultNeedsHeader; Name: 'pnlMultNeedsHeader'),
      (Element: mweName; Name: 'pnlName'),
      (Element: mweOnAirTimeCounter; Name: 'pnlOnAirTimeCounter'),
      (Element: mweOpMode; Name: 'pnlOpMode'),
      (Element: mwePaddle; Name: 'pnlPaddle'),
      (Element: mweParkReminder; Name: 'pnlParkReminder'),
      (Element: mweQSOsWithThisStation; Name: 'pnlQSOsWithThisStation'),
      (Element: mwePTTStatus; Name: 'pnlPTTStatus'),
      (Element: mweQSOB4Status; Name: 'pnlQSOB4Status'),
      (Element: mweQSONeedsHeader; Name: 'pnlQSONeedsHeader'),
      (Element: mweQSONumber; Name: 'pnlQSONumber'),
      (Element: mweQuickCommand; Name: 'pnlQuickCommand'),
      (Element: mweRadioOneFreq; Name: 'pnlRadioOneFreq'),
      (Element: mweRadioOne; Name: 'pnlRadioOne'),
      (Element: mweRadioTwoFreq; Name: 'pnlRadioTwoFreq'),
      (Element: mweRadioTwo; Name: 'pnlRadioTwo'),
      (Element: mweRate; Name: 'pnlRate'),
      (Element: mweRover; Name: 'pnlRover'),
      (Element: mweSPQSOCounter; Name: 'pnlSPQSOCounter'),
      (Element: mweTenMinuts; Name: 'pnlTenMinuts'),
      (Element: mweTotalScore; Name: 'pnlTotalScore'),
      (Element: mweUserInfo; Name: 'pnlUserInfo'),
      (Element: mweWinKey; Name: 'pnlWinKey'),
      (Element: mweWSJTX; Name: 'pnlWSJTX')
      );
   { END GENERATED MAIN-WINDOW ELEMENT MAP }

   GElements: array[TMainWindowElement] of TElementPanel;

   { Bound by BindMainElements from uMainForm.lfm, alongside the elements. }
   GProgressBars: array[TMainProgressBar] of TProgressBar;
   GTourDurationText: TElementPanel;

   (* THE TOUR BAR (issue 484): the black panel and the yellow shape in it.
     The panel cannot hold "4 of 10" the way a progress bar holds Position, so
     the last fraction shown is kept beside it -- GTourPosition of
     GTourDuration -- and re-applied when the panel is resized. The marquee's
     step count is the timer's. *)
   GTourBar: TPanel;
   GTourFill: TShape;
   GTourPosition: integer = 0;
   GTourDuration: integer = 0;
   GTourMarqueeTick: integer = 0;


function MainElement(const aElement: TMainWindowElement): TPanel;
begin
   Result := GElements[aElement];
end;

function ElementUsable(const aElement: TMainWindowElement): boolean;
begin
   Result := ControlUsable(GElements[aElement]);
end;

(* THE ELEMENT'S PANEL -- FOUND, NOT CREATED.

  IT USED TO BUILD ONE HERE. Every status readout on the main window was a
  TPanel constructed at run time, which is why opening tr4w.lpi and pressing
  F12 showed an empty form: there was nothing in the .lfm to show. NY4I,
  2026-09-04: "I should be able to open Lazarus and hit F12 to see the main
  form. Then I will see each item as a LCL control that I could change
  something if I so desired."

  They are designed components now -- 43 of them, generated into uMainForm.lfm
  from the same TWindows[] table this routine reads, by
  tools/gen_main_elements.py. BindMainElements matches each one to its element
  once, and this applies the style and the bounds exactly as before.

  NOTHING ABOUT THE RUNTIME LAYOUT CHANGES. The .lfm carries those positions
  computed at the default scale, purely so the designer shows something
  recognisable; the real placement is still TWindows[e].mweiX * ws with ws
  following the operator's font size. That is what keeps CLAUDE.md's note --
  "freezing them into a designed layout would be a regression" -- true: nothing
  is frozen. *)
(* NO HANDLE IS RETURNED, AND NONE IS CREATED.

  This used to end `Result := p.Handle`, which the caller stored in wh[]. That
  array is written for every element and READ BY NOTHING -- measured 2026-09-05,
  its only live readers are the server log's list view (CreateListView and
  LOGWIND.SetListViewColor), which fills its own entries.

  Touching Handle is not a read, it is a CONSTRUCTION: it forces the window into
  existence there and then. Doing that for 110 panels at startup, to populate an
  array nobody consults, is work the operator pays for on every launch. The LCL
  creates each handle when the form is shown, which is when it is needed. *)
procedure CreateMainElement(const aElement: TMainWindowElement;
                           const aStyle: cardinal);
var
   (* TElementPanel, not TPanel: SetSunken is this class's own, and the array
     it comes out of has always held the narrower type. *)
   p: TElementPanel;
begin
   if TR4WMainForm = nil then
      begin
      Exit;
      end;

   p := GElements[aElement];
   if p = nil then
      begin
      (* A ROW IN TWindows[] WITH NO COMPONENT. Regenerating the .lfm fixes it;
        saying so is better than silently drawing nothing, which is what the
        Win32 version did for the previous-dupe window for years. *)
      if logger <> nil then
         begin
         logger.Error('[MainWindow] element %d has no designed component -- ' +
                      'run tools/gen_main_elements.py', [Ord(aElement)]);
         end;
      Exit;
      end;

   (* THE WIN32 STYLE BITS, ONE AT A TIME. Every one of them has a property,
     which is the whole reason this control is not painted by a
     WM_CTLCOLORSTATIC handler.

       SS_SUNKEN    -> SetSunken, which is a BevelOuter everywhere and, on
                       Cocoa, a differently DRAWN one -- see
                       TElementPanel.ApplyBevel for what that widget set
                       makes of a bevel it is left to draw itself
       SS_CENTER    -> Alignment taCenter, SS_LEFT -> taLeftJustify
       WS_VISIBLE   -> Visible (uVisStyle omits it; those elements start hidden)
       WS_DISABLED  -> Enabled False (DefStyleDis)
       SS_NOPREFIX  -> no counterpart needed: a TPanel caption is not an
                       accelerator string, so there is no '&' to suppress. *)
   p.SetSunken((aStyle and SS_SUNKEN) <> 0);

   if (aStyle and SS_CENTER) <> 0 then
      begin
      p.Alignment := taCenter;
      end
   else
      begin
      p.Alignment := taLeftJustify;
      end;

   p.Caption := '';
   p.ParentColor := False;
   p.ParentFont := False;

   (* AutoSize OFF BEFORE ANY SetBounds. LCL controls autosize by default and a
     streamed or assigned size is silently overridden; this tree has paid for
     that once already (see CreateTR4WEntryField). The bounds themselves are
     MainUnit.LayOutMainWindow's, which runs after this. *)
   p.AutoSize := False;

   p.Enabled := (aStyle and WS_DISABLED) = 0;
   p.Visible := (aStyle and WS_VISIBLE) <> 0;
end;

(* MATCH EVERY DESIGNED PANEL TO ITS ELEMENT, ONCE.

  By NAME, from the generated table, because a component streamed from a .lfm
  is reached through FindComponent -- the published field is assigned by the
  loader, but the ELEMENT it belongs to is knowledge only TWindows[] has.

  Reported rather than assumed: a missing component means the .lfm and the
  table have diverged, and the next thing that happens is a status readout
  that never updates and nothing to say why. *)
(* THE FIVE LIVE COLOUR RULES, RE-EVALUATED AFTER A CAPTION CHANGE.

  ALWAYS AS A JOB, never called straight through, and that is an improvement on
  what WriteMainWindowText did rather than a copy of it. Jobs COALESCE: the
  element-initialisation loop writes forty-three captions and gets ONE colour
  sweep out of it, where the old path ran forty-three. It is also the answer
  for a write that arrives off the main thread, which the old path had to test
  for separately. *)
procedure RequestElementColourRefresh;
begin
   RequestMainThreadJob(mtMainWindowElementColors);
end;

(* uCrashLog's reporter, in the shape uElementPanel asks for. *)
procedure ReportElementOffThread(const aSite: string; const aCaller: CodePointer);
begin
   ReportOffMainThread(aSite, aCaller);
end;

(* A PANEL WHOSE CAPTION WILL NOT FIT AT ANY READABLE SIZE.

  Names the panel, what it holds, the font actually in use, and the two widths
  -- because "text is touching the border" is a symptom and "needs 214px, has
  180px, font Liberation Sans" is a diagnosis.

  THE FONT NAME IS THE INTERESTING PART. TR4W asks for 'Arial' (VC.pas), which
  a typical Linux box does not have, so fontconfig substitutes something whose
  metrics differ from every width this program computed on Windows. If the
  reports name a substituted font, that is where to look first. *)
(* ONCE PER PANEL AND FONT, NOT ONCE PER REPAINT.

  THE DIAGNOSTIC WAS RIGHT AND THE FREQUENCY WAS NOT. Every panel that
  overflows reports on EVERY repaint, and the panels that overflow are the
  clock, the date and the code speed -- the ones whose caption changes
  constantly. NY4I's log, 2026-09-11: five of these per millisecond, the same
  five lines over and over.

  That is not a cosmetic problem with the log. A warning that repeats
  thousands of times per second is one nobody reads, and it buries the entries
  that matter in the file this program asks operators to send in.

  KEYED ON PANEL AND FONT, DELIBERATELY NOT ON THE TEXT. Keying on the caption
  would defeat the whole thing -- "08:59 Fri" becomes "09:00 Fri" a minute
  later and reports again. What an operator needs to know is that a given
  panel is too narrow in a given font, and that is true once.

  THE SHORTFALL STILL ESCALATES. A panel already reported at two pixels short
  reports again if it later needs twenty, because those are different
  problems: a couple of pixels of padding fixes the first and nothing fixes
  the second. So the worst case always reaches the log, and only the
  repetition is dropped. *)
var
   GOverflowReported: TStringList = nil;

procedure ReportElementOverflow(const aPanel, aCaption, aFont: string;
                                const aWanted, aAvailable: integer);
var
   key: string;
   shortfall: integer;
   worst: integer;
begin
   shortfall := aWanted - aAvailable;
   if shortfall <= 0 then
      begin
      Exit;
      end;

   if GOverflowReported = nil then
      begin
      GOverflowReported := TStringList.Create;
      GOverflowReported.CaseSensitive := False;
      end;

   (* EXPLICIT AT THE TStringList BOUNDARY. Classes is compiled with String =
     AnsiString and this unit is UnicodeString, so both crossings convert; the
     build counts implicit ones and is right to. Nothing here can lose a
     character -- a panel name is a Pascal identifier and a font name is
     ASCII -- but saying so in a cast is what keeps the count meaningful. *)
   key := aPanel + '|' + aFont;
   (* NOT string(...) AROUND THE LOOKUP. Values returns an AnsiString and
     StrToIntDef takes one, so widening it here only to have the call narrow
     it straight back is two conversions where the right answer is none. *)
   worst := StrToIntDef(GOverflowReported.Values[AnsiString(key)], 0);
   if shortfall <= worst then
      begin
      Exit;
      end;
   GOverflowReported.Values[AnsiString(key)] := AnsiString(IntToStr(shortfall));

   (* THE TWO NUMBERS ARE THE DIAGNOSIS. "needs 61px, has 30px" says the cell
     is half the width its text requires, which no font substitution and no
     shrinking will fix -- and it distinguishes that from "needs 32, has 30",
     which a couple of pixels of padding would solve. *)
   logger.Warn('[Layout] %s had to shrink to fit: wants %dpx at full size, '
               + 'has %dpx, font "%s", text "%s"',
               [aPanel, aWanted, aAvailable, aFont, aCaption]);
end;

procedure BindMainElements;
var
   i: integer;
   c: TComponent;
   e: TMainWindowElement;
   b: TMainProgressBar;
begin
   if TR4WMainForm = nil then
      begin
      (* NO FORM MEANS BOUND TO NOTHING -- it used to mean "leave whatever was
        bound before", which is only safe while the main window outlives the
        process.  A stale pointer to a freed form passes ControlUsable's
        `aCtrl <> nil` and then reads HandleAllocated off released memory.
        Nothing in the running program frees the main window, so this changes no
        behaviour there; it is the difference between a routine that is correct
        and one that is correct because of a fact stated somewhere else. *)
      for e := Low(GElements) to High(GElements) do
         begin
         GElements[e] := nil;
         end;
      for b := Low(GProgressBars) to High(GProgressBars) do
         begin
         GProgressBars[b] := nil;
         end;
      GTourDurationText := nil;
      GTourBar := nil;
      GTourFill := nil;
      Exit;
      end;

   for i := Low(ELEMENT_COMPONENTS) to High(ELEMENT_COMPONENTS) do
      begin
      c := TR4WMainForm.FindComponent(ELEMENT_COMPONENTS[i].Name);

      if c is TElementPanel then
         begin
         GElements[ELEMENT_COMPONENTS[i].Element] := TElementPanel(c);
         end
      else
         begin
         GElements[ELEMENT_COMPONENTS[i].Element] := nil;
         if logger <> nil then
            begin
            logger.Error('[MainWindow] uMainForm.lfm has no TElementPanel named %s -- ' +
                         'run tools/gen_main_elements.py',
                         [ELEMENT_COMPONENTS[i].Name]);
            end;
         end;
      end;

   GProgressBars[mpbLastHour] := TProgressBar(TR4WMainForm.FindComponent('pbLastHour'));
   GProgressBars[mpbRate] := TProgressBar(TR4WMainForm.FindComponent('pbRate'));
   GTourDurationText :=
      TElementPanel(TR4WMainForm.FindComponent('pnlTourDuration'));

   (* CHECKED, NOT CAST: a renamed or re-typed component in the .lfm leaves
     the row absent (and says so) rather than writing through a wrong type. *)
   c := TR4WMainForm.FindComponent('pnlTourBar');
   if c is TPanel then
      begin
      GTourBar := TPanel(c);
      end
   else
      begin
      GTourBar := nil;
      end;
   c := TR4WMainForm.FindComponent('shpTourFill');
   if c is TShape then
      begin
      GTourFill := TShape(c);
      end
   else
      begin
      GTourFill := nil;
      end;
   if ((GTourBar = nil) or (GTourFill = nil)) and (logger <> nil) then
      begin
      logger.Error('[MainWindow] uMainForm.lfm has no pnlTourBar TPanel holding a ' +
                   'shpTourFill TShape -- the minitour bar cannot be shown');
      end;
end;

function ProgressBarOf(const aBar: TMainProgressBar): TProgressBar;
begin
   Result := GProgressBars[aBar];
   if not ControlUsable(Result) then
      begin
      Result := nil;
      end;
end;

procedure SetProgressBounds(const aBar: TMainProgressBar;
                            const aLeft, aTop, aWidth, aHeight: integer);
var
   p: TProgressBar;
begin
   p := ProgressBarOf(aBar);
   if p <> nil then
      begin
      p.SetBounds(aLeft, aTop, aWidth, aHeight);
      end;
end;

procedure SetProgressPosition(const aBar: TMainProgressBar; const aValue: integer);
var
   p: TProgressBar;
begin
   p := ProgressBarOf(aBar);
   if p = nil then
      begin
      Exit;
      end;

   (* CLAMPED, because PBM_SETPOS was. The common control silently pinned a
     value outside its range; TProgressBar.Position raises nothing either, but
     the LCL stores what it is given and a later Max change would show it. The
     callers pass live rates and hour counts, which do exceed the range. *)
   if aValue < p.Min then
      begin
      p.Position := p.Min;
      end
   else if aValue > p.Max then
      begin
      p.Position := p.Max;
      end
   else
      begin
      p.Position := aValue;
      end;
end;


procedure RestoreMainWindowBounds(const aSaved: TRect;
                                  const aUnsavedExtraHeight: integer);
var
   r: TRect;
begin
   if TR4WMainForm = nil then
      begin
      Exit;
      end;

   r := TR4WMainForm.BoundsRect;

   (* A SAVED RECT WITH NO SIZE IS A FIRST RUN, or a file written before the
     window could be resized -- keep the laid-out height in that case rather
     than collapsing the window to nothing.

     PLUS aUnsavedExtraHeight, since ROW COUNT was retired (2026-11-21): the
     layout is built at the log's MINIMUM height, which is also the window's
     MinHeight, and a first run opens taller than that (MainUnit's
     MAIN_LOG_FIRST_RUN_ROWS). The log is alClient between the bands, so the
     extra goes to it. *)
   r.Left := aSaved.Left;
   r.Top := aSaved.Top;

   if (aSaved.Bottom - aSaved.Top) > 0 then
      begin
      r.Bottom := r.Top + (aSaved.Bottom - aSaved.Top);
      end
   else
      begin
      r.Bottom := r.Top + TR4WMainForm.Height;
      if aUnsavedExtraHeight > 0 then
         begin
         r.Bottom := r.Bottom + aUnsavedExtraHeight;
         end;
      end;

   (* THE WIDTH IS THE FILE'S SINCE PLAN STAGE e3, never below MinWidth.

     It was the layout's, never the file's, while Constraints pinned it. A
     file written then holds exactly that pinned Width, so an upgrade restores
     the window it had. A saved width narrower than MinWidth -- a starting
     scale wider than the saved width -- is widened here rather than handed to the
     LCL to refuse, so this rect and the window agree. *)
   if (aSaved.Right - aSaved.Left) > 0 then
      begin
      r.Right := r.Left + Max(aSaved.Right - aSaved.Left,
                              TR4WMainForm.Constraints.MinWidth);
      end
   else
      begin
      r.Right := r.Left + TR4WMainForm.Width;
      end;

   TR4WMainForm.BoundsRect := r;
end;

(* EVERY CHILD THAT STICKS OUT OF THE CLIENT AREA, NAMED AND MEASURED.

  TWO SYMPTOMS ON NY4I'S MINT BOX POINT AT THE SAME QUESTION and neither can be
  answered from a screenshot: content running into the window border, and a
  horizontal scroll bar appearing "for no apparent reason". A form with
  AutoScroll on grows one the moment a child extends past the client area, so
  the scroll bar is not a separate defect to chase -- it is the layout
  reporting an overhang in the only way a widget set can.

  WHICH CHILD, AND BY HOW MANY PIXELS, is the thing nobody knows. This walks
  every control on the form once, after the layout is built, and names any
  whose right or bottom edge is outside its PARENT'S client rectangle -- the
  form's for a band, the band's for everything in it (plan stage e5), since
  a band clips what it holds.

  ONE LINE PER OFFENDER AND A COUNT, so a clean window costs a single line.
  Written as a diagnostic on purpose: what the fix is -- a wider window,
  narrower content, or a font that measures like the one this program was
  designed against -- depends on which controls report and by how much. *)
(* Last reported state, so the report above fires on a CHANGE rather than
  every two seconds. *)
var
   GLastHorzScroll: boolean = False;

procedure ReportMainWindowOverhang;
var
   found:   integer;
   checked: integer;

   procedure Walk(const aParent: TWinControl);
   var
      i:      integer;
      c:      TControl;
      cw, ch: integer;
   begin
      cw := aParent.ClientWidth;
      ch := aParent.ClientHeight;
      for i := 0 to aParent.ControlCount - 1 do
         begin
         c := aParent.Controls[i];

         if not c.Visible then
            begin
            Continue;
            end;

         Inc(checked);
         if ((c.Left + c.Width) > cw) or ((c.Top + c.Height) > ch) then
            begin
            Inc(found);
            logger.Warn('[Layout] %s "%s" is outside %s''s client area: ' +
                        'right %d of %d, bottom %d of %d',
                        [c.ClassName, c.Name, aParent.Name,
                         c.Left + c.Width, cw,
                         c.Top + c.Height, ch]);
            end;

         if c is TWinControl then
            begin
            Walk(TWinControl(c));
            end;
         end;
   end;

begin
   if (TR4WMainForm = nil) or (logger = nil) then
      begin
      Exit;
      end;

   found := 0;
   checked := 0;
   Walk(TR4WMainForm);

   logger.Info('[Layout] %d of %d control(s) extend past their parent''s ' +
               'client area (window client %dx%d)',
               [found, checked, TR4WMainForm.ClientWidth, TR4WMainForm.ClientHeight]);
end;

(* EVERY VISIBLE CHILD, WITH ITS CLASS AND ITS BOUNDS, ONCE.

  BECAUSE A SCREENSHOT GIVES A POSITION AND NOTHING ELSE. NY4I has pointed at
  the same artifact five times -- a scroll-bar-shaped band directly under the
  editable log -- and I have now named the wrong control for it TWICE,
  including one he had already corrected: "That is absolutely not. The
  possible calls are under the exchange window. That is the second time you
  have made that assumption in so many days."

  He is right, and the arithmetic says so: the possible-call strip is
  placed six rows down the band below the log (uMainLayout.PossibleCallRect), which is six rows BELOW the bottom of
  the log, down among the status panels. Nothing about it is under the log.

  SO STOP READING GEOMETRY OUT OF THE SOURCE AND ASK THE RUNNING PROGRAM. One
  line per control, at DEBUG so it costs nothing in a contest, listing exactly
  what a screenshot can be measured against: class, name, left, top, width,
  height. Whatever is sitting at the log's bottom edge will be in this list
  with a Top that matches, and there will be no interpretation involved. *)
procedure DumpMainWindowChildren;

   (* EVERY CONTROL, WITH ITS PARENT AND ITS POSITION IN THE WINDOW as well
     as in its parent: since plan stage e5 a control's own Left and Top are
     in its band's coordinates, and a screenshot is measured in the window's. *)
   procedure Walk(const aParent: TWinControl; const aOriginX, aOriginY: integer);
   var
      i: integer;
      c: TControl;
   begin
      for i := 0 to aParent.ControlCount - 1 do
         begin
         c := aParent.Controls[i];

         logger.Debug('[Layout]   %-18s %-22s in %-14s L=%4d T=%4d W=%4d H=%4d ' +
                      '(window %d,%d) vis=%s',
                      [c.ClassName, c.Name, aParent.Name, c.Left, c.Top,
                       c.Width, c.Height, aOriginX + c.Left, aOriginY + c.Top,
                       BoolToStr(c.Visible, True)]);

         if (c is TPanel) and (TPanel(c).ControlCount > 0) then
            begin
            Walk(TPanel(c), aOriginX + c.Left, aOriginY + c.Top);
            end;
         end;
   end;

begin
   if (TR4WMainForm = nil) or (logger = nil) then
      begin
      Exit;
      end;

   if not logger.IsDebugEnabled then
      begin
      Exit;
      end;

   logger.Debug('[Layout] --- main window children, client %dx%d ---',
                [TR4WMainForm.ClientWidth, TR4WMainForm.ClientHeight]);

   Walk(TR4WMainForm, 0, 0);

   (* AND THE LOG GRID'S INTERNALS, because the band NY4I is pointing at is
     INSIDE it: the grid bottom and the status-panel row below meet exactly,
     at y=244 on his machine, so there is no gap between them to show. A grid
     whose client height is not a whole number of rows has dead space at the
     bottom, and that is the only place left for it to be. *)
   if TR4WEditableLog <> nil then
      begin
      logger.Debug('[Layout]   editable log: H=%d client=%d rowH=%d rows=%d ' +
                   'fixed=%d -> content=%d, leftover=%d',
                   [TR4WEditableLog.Height, TR4WEditableLog.ClientHeight,
                    TR4WEditableLog.DefaultRowHeight,
                    TR4WEditableLog.RowCount, TR4WEditableLog.FixedRows,
                    TR4WEditableLog.RowCount * TR4WEditableLog.DefaultRowHeight,
                    TR4WEditableLog.ClientHeight -
                      (TR4WEditableLog.RowCount * TR4WEditableLog.DefaultRowHeight)]);
      end;

   logger.Debug('[Layout] --- end children ---');
end;

(* WHERE IS THE HORIZONTAL SCROLL BAR COMING FROM.

  NY4I has reported one four times -- "still have a horizontal scroll bar for
  no reason" -- and I have now been wrong about it twice, which is why this is
  a probe rather than another change.

  WHAT HAS ALREADY BEEN RULED OUT, so nobody re-checks it:

    * A child hanging off the client area. ReportMainWindowOverhang says 0 of
      118, measured on the Mint box.
    * The editable log and the B4 list. Both are TLogGrid with ssAutoVertical,
      and TCustomGrid.GetSBVisibility (grids.pas:5329) can only raise a
      horizontal bar when FScrollBars is ssHorizontal, ssBoth or ssAutoBoth.
    * The possible-call strip. It was a TListBox and is now a TDrawGrid with
      ScrollBars = ssNone.

  SO ASK THE FORM ITSELF, EVERY TICK, AND REPORT ONLY WHEN THE ANSWER CHANGES.
  A TForm with AutoScroll on grows a bar when its content is wider than its
  client, and that content can arrive LONG after the layout ran -- a control
  created on first use, or one moved by a later resize -- which is exactly the
  window ReportMainWindowOverhang, running once at startup, cannot see.

  The widest child is named, because "there is a scroll bar" is not a
  diagnosis and "pnlWhatever ends at 812 in a 782 client" is. *)
procedure ReportHorizontalScroll;
var
   i:       integer;
   c:       TControl;
   right:   integer;
   widest:  integer;
   name_:   string;
   visible: boolean;
begin
   if (TR4WMainForm = nil) or (logger = nil) then
      begin
      Exit;
      end;

   (* IsScrollBarVisible IS A WIN32 AND QT ANSWER ONLY, AND THIS PROBE WAS
     BLIND FOR IT.

     It asks the widget set through GetScrollbarVisible, and the base
     implementation is

         function TWidgetSet.GetScrollbarVisible(...): boolean;
         begin
           Result := false;
         end;

     -- intfbaselcl.inc:430. win32, qt, qt5, qt6 and customdrawn override it.
     GTK DOES NOT. So on gtk2 this returned False whatever was on screen, and a
     probe written to answer "is there a scroll bar" answered "no" six times
     while NY4I was looking at one. The LCL knows the call is trouble there:
     grids.pas:3529 says "Don't use GetScrollbarvisible from the widgetset --
     it sends WM_PAINT message (Gtk2). Issue #30160".

     THE LCL-SIDE VALUES ARE READABLE EVERYWHERE, so ask those instead: Visible
     is the switch, and a non-zero Range wider than the Page is what raises a
     bar. That is the state the program controls and can be held to. *)
   visible := TR4WMainForm.HorzScrollBar.Visible and
              (TR4WMainForm.HorzScrollBar.Range >
               TR4WMainForm.HorzScrollBar.Page);

   if visible = GLastHorzScroll then
      begin
      Exit;
      end;
   GLastHorzScroll := visible;

   if not visible then
      begin
      logger.Info('[Layout] the main window''s horizontal scroll bar is gone.');
      Exit;
      end;

   widest := 0;
   name_  := '(none)';

   for i := 0 to TR4WMainForm.ControlCount - 1 do
      begin
      c := TR4WMainForm.Controls[i];
      if not c.Visible then
         begin
         Continue;
         end;

      right := c.Left + c.Width;
      if right > widest then
         begin
         widest := right;
         name_  := c.ClassName + ' "' + c.Name + '"';
         end;
      end;

   logger.Warn('[Layout] the main window WANTS A HORIZONTAL SCROLL BAR: ' +
               'visible=%s range %d, page %d, client %d. Widest child is %s, ' +
               'ending at %d. AutoScroll=%s',
               [BoolToStr(TR4WMainForm.HorzScrollBar.Visible, True),
                TR4WMainForm.HorzScrollBar.Range,
                TR4WMainForm.HorzScrollBar.Page,
                TR4WMainForm.ClientWidth,
                name_, widest,
                BoolToStr(TR4WMainForm.AutoScroll, True)]);
end;

procedure MakeMainWindowResizeable(const aClientWidth, aClientHeight,
                                   aMinClientHeight: integer);
begin
   if TR4WMainForm = nil then
      begin
      Exit;
      end;

   (* THE OLD CONSTRAINTS GO FIRST. They are in force while the client is
     sized below, so a call at a smaller scale than the last one would be
     clamped back to the old minimum. *)
   TR4WMainForm.Constraints.MinWidth := 0;
   TR4WMainForm.Constraints.MinHeight := 0;
   TR4WMainForm.Constraints.MaxWidth := 0;

   (* THE BORDER STYLE IS SET IN THE .lfm, NOT HERE, AND THAT IS THE WHOLE
     POINT OF THIS ROUTINE'S SHAPE.

     Assigning BorderStyle at run time calls RecreateWnd -- confirmed in
     lcl/interfaces/win32/win32wsforms.pp, TWin32WSCustomForm.SetFormBorderStyle
     is literally `RecreateWnd(AForm)`. The main window CANNOT survive that:

       * tr4whandle is captured once, in CreateTR4WMainForm, and every
         Windows.* call in the program uses it. A recreated form has a new
         HWND, so the old one is dead and every call against it does nothing.
         That is why the contest name stopped appearing in the title -- LOGWIND
         sets it with SetWindowTextA(tr4whandle, ...).
       * The GWL_WNDPROC subclass is installed on that handle. Recreating drops
         it, so WM_CLOSE never reached ExitProgram: closing the main window left
         the program running with Radio 1, Radio 2 and the DX cluster still up.
       * SetMenu was called on that handle too.
       * A sizeable frame is thicker than a fixed one, so the client area
         shrank under a layout already computed for the old frame -- the
         "compressed" bottom.

     Four symptoms, one line. It is a design-time property now.

     SIZED BY ITS CLIENT AREA, not its outer size, for the same reason: the
     caller knows how much room the controls need, and how thick the frame is
     is the widget set's business. The old code set an OUTER height of
     `6 + MainWindowCaptionAndHeader + EditableLogHeight + ws * 14` where
     MainWindowCaptionAndHeader is SM_CYMENU + SM_CYCAPTION -- so the 6 was a
     frame allowance for bsSingle specifically, and the client height it
     actually wanted is what is passed here. Same geometry as before, and it
     stays right whatever the border is.

     THE WIDTH IS A CLIENT WIDTH TOO, SINCE 2026-09-09. It was an OUTER width,
     and the note that stood here defended it: "that is what the original did,
     and changing it to a client width would make the window about sixteen
     pixels wider than every previous version".

     THAT REASONING PRESERVED A WIN32 MEASUREMENT AND BROKE THE LAYOUT. Every
     control on this window is placed in CLIENT coordinates spanning
     0 .. MainWindowChildsWidth, and the caller passes exactly that number --
     ws * 46. Handing it to Width makes the CLIENT that much narrower than the
     controls it has to hold, by however thick the frame is. The rightmost
     column loses its last few pixels: on Windows a bsSingle frame is thin
     enough that nobody looked twice; on gtk2 it is not.

     NY4I, Linux Mint 2026-09-09, with a screenshot: the QSO/multiplier need
     strips -- which are anchored to the RIGHT edge, so they take the whole
     error -- ran into the window border, and so did the text in the top right.

     IT WAS NEVER RIGHT ON WINDOWS EITHER, only invisible. The same reasoning
     already appears three paragraphs above for the HEIGHT: "the caller knows
     how much room the controls need, and how thick the frame is is the widget
     set's business". The width was the half that did not get the argument
     applied to it.

     Matching an older release's outer size is a cosmetic goal; holding the
     controls the layout computed is a correctness one. *)
   TR4WMainForm.ClientWidth := aClientWidth;
   TR4WMainForm.ClientHeight := aClientHeight;

   (* THIS FORM SCROLLS NOTHING, SO IT GETS NO SCROLL BARS.

     NY4I asked the right question after six reports of a horizontal bar I
     could not find: "setting HorzScrollBar Visible to false -- default is true
     according to the Laz documentation -- would not force it to not appear?"
     It would, and it does.

     TScrollingWinControl publishes both bars with Visible defaulting TRUE.
     That is the correct default for a TScrollBox and wrong for this window:
     every control on it is positioned from ws, nothing here scrolls
     or ever has, and the vertical resize moves the log's rows rather than a
     viewport. A bar that appears on this form is always spurious.

     AutoScroll is already False (the LCL's own default for this class), which
     stops the RANGE being computed from the children -- but Visible is a
     separate switch and a range set from anywhere else still raises a bar.

     BOTH, NOT JUST THE HORIZONTAL ONE. Only the horizontal was reported, and
     the vertical would be exactly as wrong for exactly the same reason;
     leaving it armed would be waiting for the same bug to be found again from
     the other axis. *)
   TR4WMainForm.HorzScrollBar.Visible := False;
   TR4WMainForm.VertScrollBar.Visible := False;

   (* MEASURED AND REPORTED, because this is the number a screenshot cannot
     give you. A client narrower than what the layout asked for means the right
     edge is being clipped, and until this line the only evidence was text
     touching a border in a photograph. *)
   if logger <> nil then
      begin
      logger.Info('[Layout] main window: client %dx%d, outer %dx%d, layout ' +
                  'asked for %d wide',
                  [TR4WMainForm.ClientWidth, TR4WMainForm.ClientHeight,
                   TR4WMainForm.Width, TR4WMainForm.Height, aClientWidth]);
      end;

   (* THE FLOORS, IN Width / Height UNITS, which is what Constraints are: the
     client figures plus what this form measures between its outer size and
     its client size (the menu, on the widget sets that count it).

     NO MaxWidth (plan stage e3). The width was pinned while the controls sat
     at absolute positions across a fixed 46 * ws; in their bands, extra width
     goes to the log, the possible-call strip and the status strip, and the
     needs block follows the right edge. MinWidth stays the layout width, so
     nothing is ever clipped, until ArmScaling lets the scale follow the
     width (plan stage e4) and lowers it to the layout at WS_MIN. *)
   SetMainWindowFloors(TR4WMainForm.ClientWidth, aMinClientHeight);

   (* EXPLICITLY, NOT ONLY OFF OnResize.  Assigning ClientWidth above does raise
     the status bar's OnResize when it changes the width -- but if the layout's
     width happens to equal the designed one it does not change, no event fires,
     and the panels keep the .lfm's four hand-typed widths.  A layout step that
     only runs when a number happened to differ is a layout step that is wrong
     on one machine in four. *)
   ApplyStatusStripFont(TR4WMainForm.sbStatus, aClientWidth);
   LayOutStatusPanels;
end;

procedure SetMainWindowFloors(const aMinClientWidth, aMinClientHeight: integer);
begin
   if TR4WMainForm = nil then
      begin
      Exit;
      end;
   TR4WMainForm.Constraints.MinWidth :=
      aMinClientWidth + (TR4WMainForm.Width - TR4WMainForm.ClientWidth);
   TR4WMainForm.Constraints.MinHeight :=
      aMinClientHeight + (TR4WMainForm.Height - TR4WMainForm.ClientHeight);
end;

(* THE OBSERVERS. Created on first use and freed in finalization; a
  TMethodList holds methods, not objects, so a window that forgets to
  remove itself leaves a dangling method -- which is why each one removes
  itself in its destructor. Main thread only, like everything that lays the
  window out. *)
var
   GMainScaleObservers: TMethodList = nil;

procedure AddMainScaleObserver(const aObserver: TNotifyEvent);
begin
   if GMainScaleObservers = nil then
      begin
      GMainScaleObservers := TMethodList.Create;
      end;
   GMainScaleObservers.Add(TMethod(aObserver));
end;

procedure RemoveMainScaleObserver(const aObserver: TNotifyEvent);
begin
   if GMainScaleObservers <> nil then
      begin
      GMainScaleObservers.Remove(TMethod(aObserver));
      end;
end;

procedure ArmMainWindowScaling;
begin
   if TR4WMainForm <> nil then
      begin
      TR4WMainForm.ArmScaling;
      end;
end;

procedure TTR4WMainForm.ArmScaling;
begin
   FScaleArmed := True;
   (* THE OPERATOR MAY SHRINK THE WINDOW TO THE SMALLEST SCALE; the height
     floor stays the current scale's, so the log keeps its rows. *)
   SetMainWindowFloors(LayoutWidth(WS_MIN), MinClientHeight(ws) + MainStatusBarHeight);
   if logger <> nil then
      begin
      logger.Info('[Layout] the scale follows the width from here; ws %d, client %dx%d',
                  [ws, ClientWidth, ClientHeight]);
      end;
   RescaleToClient;
end;

procedure TTR4WMainForm.Resize;
begin
   inherited Resize;
   RescaleToClient;
end;

function TTR4WMainForm.RescaleToClient: boolean;
var
   statusHeight: integer;
   oldWs:        integer;
   newWs:        integer;
   started:      QWord;
begin
   Result := False;
   if (not FScaleArmed) or FRescaling then
      begin
      Exit;
      end;

   statusHeight := MainStatusBarHeight;
   oldWs := ws;
   newWs := ScaleForClient(ClientWidth, ClientHeight - statusHeight, oldWs);
   if newWs = oldWs then
      begin
      (* THE SCALE HOLDS, BUT THE WIDTH MAY NOT: ws moves in whole steps of
        46 px, so the bottom band is stretched to what is between them. *)
      RestretchBottomBand;
      Exit;
      end;

   FRescaling := True;
   started := SysUtils.GetTickCount64;
   try
      (* ONE ALIGNMENT PASS for the hundred-odd bounds and font changes. *)
      DisableAutoSizing;
      try
         LayOutMainWindow(newWs);
         SetMainWindowFloors(LayoutWidth(WS_MIN), MinClientHeight(newWs) + statusHeight);
      finally
         EnableAutoSizing;
      end;
      (* LayOutMainWindow stretched the bottom band to this width. *)
      FStretchedWidth := ClientWidth;
      FStretchedWs := newWs;
      (* THE NARROWEST STRIP THIS SCALE ALLOWS, not the client: the font is
        fitted to the narrowest panel, and the client can narrow to
        LayoutWidth(newWs) without another step -- fitted to a wider client,
        the longest status would clip there (issue #142). *)
      ApplyStatusStripFont(sbStatus, LayoutWidth(newWs));
      LayOutStatusPanels;
      if GMainScaleObservers <> nil then
         begin
         GMainScaleObservers.CallNotifyEvents(Self);
         end;
   finally
      FRescaling := False;
   end;
   Result := True;

   if logger <> nil then
      begin
      logger.Debug('[Layout] scale %d -> %d in %d ms',
                   [oldWs, newWs, integer(SysUtils.GetTickCount64 - started)]);
      end;
end;

(* BOUNDS ONLY, NO FONT: MainUnit.PlaceBottomBand, the same routine
  LayOutMainWindow ends with, so the two cannot place the band differently.
  Skipped when neither the width nor ws moved (a height-only drag). FRescaling
  is held so the Resize the new bounds may raise does not come back in. *)
procedure TTR4WMainForm.RestretchBottomBand;
begin
   if (ClientWidth = FStretchedWidth) and (ws = FStretchedWs) then
      begin
      Exit;
      end;

   FRescaling := True;
   try
      DisableAutoSizing;
      try
         PlaceBottomBand(ws, ClientWidth);
      finally
         EnableAutoSizing;
      end;
      FStretchedWidth := ClientWidth;
      FStretchedWs := ws;
   finally
      FRescaling := False;
   end;
end;

(* THE BANDS ARE GIVEN THEIR WHOLE RECTANGLES, NOT ONLY THE DIMENSION THAT
  FOLLOWS ws, AND THE STATUS STRIP IS GIVEN ITS OWN.

  THE ANCHORS THIS REPLACES (AnchorMainWindowControls, deleted 2026-11-21,
  plan stage e5) captured each control's distance from an edge out of its
  absolute position, so they were right only if the window was sized first
  and anchored second, and the one designed control in the band below the log
  needed UpdateBaseBounds because its captured base was the .lfm's. A child
  of a band is placed in the band's coordinates; the band is placed by Align.

  TWO FACTS ABOUT Align DECIDE THE SHAPE OF THIS ROUTINE (lcl/include/
  wincontrol.inc, read for this):

  - TWO alBottom SIBLINGS ARE ORDERED BY WHERE THEY ARE NOW. The one whose
    bottom edge is lower goes to the bottom (CreateControlAlignList,
    InsertBefore). Grow the bottom band's Height without moving its Top and
    its bottom can pass the status strip's, which would then sit ABOVE the
    band. So the band is given the Top that puts its bottom on the strip.
  - A FORM THAT IS NOT SHOWN DOES NOT ALIGN (TControl.AutoSizeDelayed: an
    invisible control delays). CreateMainWindow sizes the window before it is
    shown, so the strip still sits at its .lfm Top then; it is placed at the
    bottom of the CURRENT client here, which is where alignment will put it,
    so the order above holds when the window is shown.

  Inside DisableAlign / EnableAlign, so the form aligns once, after all four.
  On a shown form the result is exactly what Align would have produced; on a
  hidden one it is what Align will produce. *)
procedure PlaceMainBands(const aTopHeight, aNeedsWidth, aBottomHeight: integer);
var
   cw, ch, sh: integer;
begin
   if TR4WMainForm = nil then
      begin
      Exit;
      end;

   cw := TR4WMainForm.ClientWidth;
   ch := TR4WMainForm.ClientHeight;
   (* THE HEIGHT AUTOSIZE WILL GIVE IT, not the .lfm's: see MainStatusBarHeight.
     Placed with the .lfm's on a hidden form, the band would be restacked onto
     the shorter strip at the show and every control below the log would
     move. *)
   sh := MainStatusBarHeight;

   TR4WMainForm.DisableAlign;
   try
      TR4WMainForm.sbStatus.SetBounds(0, ch - sh, cw, sh);
      TR4WMainForm.pnlBottomBand.SetBounds(0, ch - sh - aBottomHeight, cw, aBottomHeight);
      TR4WMainForm.pnlTopBand.SetBounds(0, 0, cw, aTopHeight);
      TR4WMainForm.pnlNeedsBlock.SetBounds(cw - aNeedsWidth, 0, aNeedsWidth, aTopHeight);
   finally
      TR4WMainForm.EnableAlign;
   end;
end;

function MainClientWidth: integer;
begin
   if TR4WMainForm = nil then
      begin
      Result := 0;
      Exit;
      end;
   Result := TR4WMainForm.ClientWidth;
end;

procedure LogDisplayFacts(const aWhy: string);
var
   i: integer;
   mon: TMonitor;
   primaryText: string;
begin
   if logger = nil then
      begin
      Exit;
      end;
   logger.Info('[Display] %s: screen %dx%d, %d monitor(s), %d%% scaling (%d PPI)',
               [aWhy, Screen.Width, Screen.Height, Screen.MonitorCount,
                (Screen.PixelsPerInch * 100) div 96, Screen.PixelsPerInch]);
   for i := 0 to Screen.MonitorCount - 1 do
      begin
      mon := Screen.Monitors[i];
      primaryText := '';
      if mon.Primary then
         begin
         primaryText := ' (primary)';
         end;
      logger.Info('[Display]   monitor %d%s: bounds (%d,%d,%d,%d) work area ' +
                  '(%d,%d,%d,%d), %d%% scaling',
                  [i, primaryText,
                   mon.BoundsRect.Left, mon.BoundsRect.Top,
                   mon.BoundsRect.Right, mon.BoundsRect.Bottom,
                   mon.WorkareaRect.Left, mon.WorkareaRect.Top,
                   mon.WorkareaRect.Right, mon.WorkareaRect.Bottom,
                   (mon.PixelsPerInch * 100) div 96]);
      end;
end;

(* THE ROOM INSIDE A PANEL'S FRAME: what its bevels and border leave of its
  height. TCustomPanel draws the caption inside them, so this, not Height, is
  what the text has. *)
function PanelTextRoom(const aPanel: TPanel): integer;
var
   frame: integer;
begin
   frame := aPanel.BorderWidth;
   if aPanel.BevelOuter <> bvNone then
      begin
      frame := frame + aPanel.BevelWidth;
      end;
   if aPanel.BevelInner <> bvNone then
      begin
      frame := frame + aPanel.BevelWidth;
      end;
   Result := aPanel.Height - 2 * frame;
end;

(* An ascender and descenders. TextHeight answers the font's cell height on
  every widget set whatever the string; the probe only makes the intent
  plain. *)
const
   ROW_FIT_PROBE = 'Agjpqy';

procedure LogRowFit(const aWhat: string; const aWS, aFontSize, aRequestedHeight: integer;
                    const aFont: TFont; const aRowHeight, aRoom: integer;
                    const aDetail: string);
var
   textHeight: integer;
   verdict: string;
   line: string;
begin
   textHeight := TextHeightInFont(aFont, ROW_FIT_PROBE);
   if textHeight > aRoom then
      begin
      verdict := Format('CLIPPED by %d px', [textHeight - aRoom]);
      end
   else
      begin
      verdict := Format('fits with %d px to spare', [aRoom - textHeight]);
      end;
   (* Screen.PixelsPerInch is repeated here although LogDisplayFacts has it,
     so each line answers on its own after a scale step mid-session. On
     Windows it reads 96 at any display scaling: the manifest declares no DPI
     awareness, so Windows stretches the window as a bitmap. *)
   line := Format('[Layout] row fit, %s: ws %d, FONT SIZE %d, %d PPI; font "%s" %s, ' +
                  'asked -%d, has %d -> text %d px; row %d px, room %d px%s -- %s',
                  [aWhat, aWS, aFontSize, Screen.PixelsPerInch, aFont.Name,
                   BoolToStr(fsBold in aFont.Style, 'bold', 'regular'),
                   aRequestedHeight, aFont.Height, textHeight, aRowHeight, aRoom,
                   aDetail, verdict]);
   if textHeight > aRoom then
      begin
      logger.Warn(line);
      end
   else
      begin
      logger.Info(line);
      end;
end;

procedure ReportMainRowFit(const aWS, aFontSize, aRequestedHeight: integer);
var
   grid: TStringGrid;
   panel: TPanel;
begin
   if (logger = nil) or (TR4WMainForm = nil) then
      begin
      Exit;
      end;

   (* THE POSSIBLE-CALLS STRIP: a grid, so its text sits in a row of
     DefaultRowHeight inside the grid's client area. *)
   grid := TR4WMainForm.lstPossibleCall;
   if grid <> nil then
      begin
      LogRowFit('possible calls', aWS, aFontSize, aRequestedHeight, grid.Font,
                grid.DefaultRowHeight,
                Min(grid.DefaultRowHeight - grid.GridLineWidth, grid.ClientHeight),
                Format(' (strip H=%d client=%d, grid line %d)',
                       [grid.Height, grid.ClientHeight, grid.GridLineWidth]));
      end;

   (* THE WARNINGS ROW: the quick-command panel, where every notice
     (QuickDisplay -> ShowQuickCommandNotice) is written. *)
   panel := GElements[mweQuickCommand];
   if panel <> nil then
      begin
      LogRowFit('quick command (warnings)', aWS, aFontSize, aRequestedHeight,
                panel.Font, panel.Height, PanelTextRoom(panel),
                Format(' (bevel outer %d inner %d width %d, border %d)',
                       [Ord(panel.BevelOuter), Ord(panel.BevelInner),
                        panel.BevelWidth, panel.BorderWidth]));
      end;
end;

type
   (* WHERE EVERY FORM LANDS WHEN IT IS SHOWN: one handler on the screen, so
     no dialog has to remember to log itself. A form whose edges lie outside
     its monitor's work area is logged at Warn -- the title bar above the top
     is what issue 483 reports. The position read is the one at the moment
     the form became visible. *)
   TFramePlacementLog = class
      procedure FormVisibleChanged(Sender: TObject; aForm: TCustomForm);
   end;

var
   GFramePlacementLog: TFramePlacementLog = nil;

procedure TFramePlacementLog.FormVisibleChanged(Sender: TObject; aForm: TCustomForm);
var
   work: TRect;
   outside: boolean;
begin
   if (logger = nil) or (aForm = nil) or (not aForm.Visible) then
      begin
      Exit;
      end;
   work := aForm.Monitor.WorkareaRect;
   outside := (aForm.Left < work.Left) or (aForm.Top < work.Top) or
              (aForm.Left + aForm.Width > work.Right) or
              (aForm.Top + aForm.Height > work.Bottom);
   if outside then
      begin
      logger.Warn('[Display] %s "%s" shown at (%d,%d) %dx%d, OUTSIDE the work ' +
                  '(%d,%d,%d,%d) of monitor %d',
                  [aForm.ClassName, aForm.Caption, aForm.Left, aForm.Top,
                   aForm.Width, aForm.Height, work.Left, work.Top, work.Right,
                   work.Bottom, aForm.Monitor.MonitorNum]);
      end
   else
      begin
      logger.Info('[Display] %s "%s" shown at (%d,%d) %dx%d, inside the work ' +
                  'area of monitor %d',
                  [aForm.ClassName, aForm.Caption, aForm.Left, aForm.Top,
                   aForm.Width, aForm.Height, aForm.Monitor.MonitorNum]);
      end;
end;

procedure ReportMainWindowLayout;
begin
   ReportMainWindowOverhang;
   DumpMainWindowChildren;
   (* ONCE, at start-up: the display's facts, and the handler that records
     where each form lands as it is shown. *)
   LogDisplayFacts('start-up');
   if GFramePlacementLog = nil then
      begin
      GFramePlacementLog := TFramePlacementLog.Create;
      Screen.AddHandlerFormVisibleChanged(GFramePlacementLog.FormVisibleChanged, True);
      end;
end;

(* THE TOUR BAR'S FILL, from what is kept: the marquee's block while it runs,
  else the fraction. Called after every change of either and of the bar's
  size. *)
procedure ApplyTourFill;
var
   barWidth, barHeight: integer;
begin
   if (GTourBar = nil) or (GTourFill = nil) then
      begin
      Exit;
      end;

   barWidth := GTourBar.ClientWidth;
   barHeight := GTourBar.ClientHeight;
   if AppTimerRunning(atTourMarquee) then
      begin
      GTourFill.SetBounds(MinitourMarqueeLeft(GTourMarqueeTick, barWidth), 0,
                          MinitourMarqueeBlockWidth(barWidth), barHeight);
      GTourFill.Visible := True;
      end
   else
      begin
      GTourFill.SetBounds(0, 0,
                          MinitourFillWidth(barWidth, GTourPosition, GTourDuration),
                          barHeight);
      GTourFill.Visible := GTourFill.Width > 0;
      end;
end;

(* ONE MARQUEE STEP. A plain procedure, because uAppTimers calls plain
  procedures; the timer runs only while the marquee is on. *)
procedure TourMarqueeTick;
begin
   inc(GTourMarqueeTick);
   ApplyTourFill;
end;

const
   (* TEN STEPS A SECOND, and only for a tour's first minute. *)
   TOUR_MARQUEE_INTERVAL_MS = 100;

procedure SetTourBarBounds(const aLeft, aTop, aWidth, aHeight: integer);
begin
   if not OnMainThread then
      begin
      ReportOffMainThread('tour bar bounds', get_caller_addr(get_frame));
      Exit;
      end;
   if GTourBar = nil then
      begin
      Exit;
      end;
   GTourBar.SetBounds(aLeft, aTop, aWidth, aHeight);
   ApplyTourFill;
end;

procedure SetTourDurationBounds(const aLeft, aTop, aWidth, aHeight: integer);
begin
   if not OnMainThread then
      begin
      ReportOffMainThread('tour readout bounds', get_caller_addr(get_frame));
      Exit;
      end;
   if GTourDurationText <> nil then
      begin
      GTourDurationText.SetBounds(aLeft, aTop, aWidth, aHeight);
      end;
end;

procedure SetTourDurationText(const aText: TCaption);
begin
   if not OnMainThread then
      begin
      ReportOffMainThread('tour readout text', get_caller_addr(get_frame));
      Exit;
      end;
   if (GTourDurationText <> nil) and (GTourDurationText.Caption <> aText) then
      begin
      GTourDurationText.Caption := aText;
      end;
end;

procedure ShowTourRow(const aVisible: boolean);
begin
   if not OnMainThread then
      begin
      ReportOffMainThread('tour row', get_caller_addr(get_frame));
      Exit;
      end;
   if not aVisible then
      begin
      StopAppTimer(atTourMarquee);
      end;
   if GTourBar <> nil then
      begin
      GTourBar.Visible := aVisible;
      end;
   if GTourDurationText <> nil then
      begin
      GTourDurationText.Visible := aVisible;
      end;
end;

procedure ShowTourProgress(const aPosition, aDuration: integer; const aMarquee: boolean);
begin
   if not OnMainThread then
      begin
      ReportOffMainThread('tour progress', get_caller_addr(get_frame));
      Exit;
      end;
   GTourPosition := aPosition;
   GTourDuration := aDuration;

   if aMarquee and (aDuration > 0) then
      begin
      if not AppTimerRunning(atTourMarquee) then
         begin
         GTourMarqueeTick := 0;
         StartAppTimer(atTourMarquee, TOUR_MARQUEE_INTERVAL_MS, @TourMarqueeTick);
         end;
      end
   else
      begin
      StopAppTimer(atTourMarquee);
      end;

   ApplyTourFill;
end;

procedure SetElementText(const aElement: TMainWindowElement; const aText: string);
begin
   if not ElementOnMainThread(eoText, aElement, aText, False,
                            get_caller_addr(get_frame)) then
      begin
      Exit;
      end;
   if not ElementUsable(aElement) then
      begin
      Exit;
      end;
   if GElements[aElement].Caption <> aText then
      begin
      (* THE PANEL FITS ITS OWN CAPTION and reports an off-thread write --
        see TElementPanel. Both used to happen here and in SetMainWindowText,
        which is why a direct `pnlRadioOne.Caption := s` could not have been
        safe before. *)
      GElements[aElement].Caption := aText;
      end;
end;

(* ---------------------------------------------------------------------------
  STATUS AND NOTICE.  See the interface for the split.
  --------------------------------------------------------------------------- *)

(* THE HEIGHT IT WILL HAVE, NOT THE HEIGHT IT HAS YET.

  The strip is AutoSize (the TStatusBar default), so its height is the widget
  set's preferred one -- PreferredStatusBarHeight on win32, a system value --
  but that is applied by the first AUTOSIZE, and a form that has not been
  shown does not autosize. Until then Height is the .lfm's 23. Measured on
  Windows (2026-11-21, uTestMainLayout): the shown strip is 1 px shorter than
  that, and since the bottom band sits ON the strip (alBottom, plan stage e5)
  everything below the log, and the log's bottom edge, came out 1 px lower
  than the layout put them. Asking the preferred size answers what the
  autosize will give, before the show as after it. *)
function MainStatusBarHeight: integer;
var
   bar: TStatusBar;
   w, h: integer;
begin
   Result := 0;
   if TR4WMainForm = nil then
      begin
      Exit;
      end;
   bar := TR4WMainForm.sbStatus;
   if bar = nil then
      begin
      Exit;
      end;

   Result := bar.Height;
   if bar.AutoSize then
      begin
      w := 0;
      h := 0;
      bar.GetPreferredSize(w, h);
      if h > 0 then
         begin
         Result := h;
         end;
      end;
end;

procedure LayOutStatusPanels;
var
   bar: TStatusBar;
   i: integer;
   share: integer;
   used: integer;
begin
   if TR4WMainForm = nil then
      begin
      Exit;
      end;

   bar := TR4WMainForm.sbStatus;
   if (bar = nil) or (bar.Panels.Count = 0) or (bar.Width <= 0) then
      begin
      Exit;
      end;

   share := bar.Width div bar.Panels.Count;
   used := 0;

   for i := 0 to bar.Panels.Count - 2 do
      begin
      bar.Panels[i].Width := share;
      used := used + share;
      end;

   (* THE REMAINDER, NOT ANOTHER SHARE.  Width div Count loses up to Count-1
     pixels, and those pixels are a gap at the right edge that no amount of
     rounding in the loop removes. *)
   bar.Panels[bar.Panels.Count - 1].Width := bar.Width - used;
end;

var
   (* The pixel size ApplyStatusStripFont last chose; 0 before the first. *)
   GLastStatusStripPx: integer = 0;

const
   (* THE macOS STATUS STRIP IS BOLD AND STARTS CLEAR OF THE WINDOW'S ROUNDED
     BOTTOM-LEFT CORNER (NY4I, 2026-12-03: the corner hid the first letters).

     WHY THE PANELS ARE OWNER-DRAWN THERE, AND ONLY THERE. The cocoa widget set
     draws a TStatusBar panel through one NSButtonCell whose font it fixes at
     creation -- NSFont.systemFontOfSize(smallSystemFontSize),
     TCocoaWSStatusBar.CreateHandle (cocoawscomctrls.pas, Lazarus 4.8) -- and
     starts each panel's text at the panel's own left edge
     (TCocoaStatusBar.drawRect, cocoastatusbar.pas). So neither the control's
     Font.Style nor any property reaches the text on the Mac: the native levers
     do not exist. psOwnerDraw and the control's own OnDrawPanel are the LCL's
     route for that; the text stays in Panels[].Text, so nothing that reads or
     writes the strip changes. Windows and Linux keep the widget set's drawing. *)
   STATUS_STRIP_LEFT_INSET_96 = {$IFDEF DARWIN}12{$ELSE}0{$ENDIF};
   (* The left pad of every other panel, as the cell gave it. *)
   STATUS_PANEL_TEXT_PAD_96 = 4;
   STATUS_STRIP_FONT_STYLE: TFontStyles = {$IFDEF DARWIN}[fsBold]{$ELSE}[]{$ENDIF};

procedure ApplyStatusStripFont(const aBar: TStatusBar; const aStripWidth: integer);
const
   (* Today's Windows strip: Segoe UI 9 pt, 12 px at 96 DPI. Set in POINTS
     so it scales with the screen the way the system font did. *)
   (* macOS: 11, the size the cocoa cell drew the strip in before it was
     owner-drawn (NSFont.smallSystemFontSize); cocoa reports 72 ppi, so 9 pt
     would be 9 px there and SMALLER than the text it replaces. *)
   START_POINTS = {$IFDEF DARWIN}11{$ELSE}9{$ENDIF};
   (* Below this the text stops being worth showing; at the floor a long
     status clips rather than turning to dots. *)
   FLOOR_PX = 8;
   (* The panel's own inset, both sides. The widget set owns the real figure;
     8 is the allowance uTestStatusAndNotice uses, an under-estimate of the
     room, so this errs towards a smaller font. *)
   PANEL_TEXT_INSET = 8;
var
   probe:    TBitmap;
   room:     integer;
   px:       integer;
   widest:   string;
   widestPx: integer;
   face:     string;

   (* The widest connection status either subsystem panel can be given, at
     the probe's current font -- the same four prefixes uTelnet and uNet
     write, each followed by StatusSubsystemName. *)
   procedure MeasureWidest;
   var
      owner:  TStatusOwner;
      i:      integer;
      prefix: string;
      text:   string;
      w:      integer;
   begin
      widest := '';
      widestPx := 0;
      for owner := stoCluster to stoNetwork do
         begin
         for i := 0 to 3 do
            begin
            case i of
               0:
                  begin
                  prefix := TC_CONNECTINGTO;
                  end;
               1:
                  begin
                  prefix := TC_CONNECTEDTO;
                  end;
               2:
                  begin
                  prefix := TC_FAILEDTOCONNECTTO;
                  end;
               else
                  begin
                  prefix := TC_DISCONNECTEDFROM;
                  end;
               end;
            text := prefix + StatusSubsystemName(owner);
            w := probe.Canvas.TextWidth(LclText(text));
            if w > widestPx then
               begin
               widestPx := w;
               widest := text;
               end;
            end;
         end;
   end;

begin
   if (aBar = nil) or (aBar.Panels.Count = 0) or (aStripWidth <= 0) then
      begin
      Exit;
      end;

   (* The NARROWEST panel: LayOutStatusPanels gives every panel but the last
     Width div Count, and the last the remainder, which is never less. *)
   room := aStripWidth div aBar.Panels.Count - PANEL_TEXT_INSET
           - aBar.Scale96ToForm(STATUS_STRIP_LEFT_INSET_96);

   face := Settings.Font.Face;
   if face <> '' then
      begin
      aBar.Font.Name := LclText(face);
      end;
   (* Bold on macOS, so the fit below measures the text as it is drawn. *)
   aBar.Font.Style := STATUS_STRIP_FONT_STYLE;
   aBar.Font.Size := START_POINTS;

   probe := TBitmap.Create;
   try
      probe.Canvas.Font.Assign(aBar.Font);
      px := Abs(probe.Canvas.Font.Height);
      MeasureWidest;

      while (widestPx > room) and (px > FLOOR_PX) do
         begin
         px := px - 1;
         probe.Canvas.Font.Height := -px;
         MeasureWidest;
         end;

      aBar.Font.Height := -px;
   finally
      probe.Free;
   end;

   (* AT INFO ONLY WHEN THE SIZE CHANGES: since the scale follows the width
     (plan stage e4) this runs on every scale step of a drag, and a line per
     step would fill tr4w.log with the same answer. *)
   if logger <> nil then
      begin
      if px <> GLastStatusStripPx then
         begin
         logger.Info('[Layout] status strip font: %s %d px for a %d px strip; ' +
                     'widest status "%s" is %d px, panel room %d px',
                     [string(aBar.Font.Name), px, aStripWidth, widest, widestPx,
                      room]);
         end
      else
         begin
         logger.Debug('[Layout] status strip font unchanged: %d px for a %d px strip',
                      [px, aStripWidth]);
         end;
      end;
   GLastStatusStripPx := px;
end;

procedure TTR4WMainForm.Loaded;
{$IFDEF DARWIN}
var
   i: integer;
{$ENDIF}
begin
   inherited Loaded;
{$IFDEF DARWIN}
   (* See STATUS_STRIP_LEFT_INSET_96 for why the Mac strip is owner-drawn. *)
   for i := 0 to sbStatus.Panels.Count - 1 do
      begin
      sbStatus.Panels[i].Style := psOwnerDraw;
      end;
   sbStatus.OnDrawPanel := StatusBarDrawPanel;
{$ENDIF}
   ApplyStatusStripFont(sbStatus, MainWindowLayoutWidth);
   HideFocusRect(lstPossibleCall);
   pnlCurrentOperator.OnClick := CurrentOperatorClick;
   pnlCurrentOperator.Cursor := crHandPoint;
   SetElementHints;
   WatchDrawingDark(Self, DrawnColorsChanged);
end;

procedure SetPanelHint(const aPanel: TElementPanel; const aHint: string);
begin
   aPanel.Hint := LclText(aHint);
   aPanel.ShowHint := True;
end;

(* WHAT EACH BOX IS (issue 549). In code, not in the .lfm: the panels' blocks
  belong to tools/gen_main_elements.py, which does not keep a ShowHint. The LCL
  shows no tooltip for a disabled control, so a CW method that cannot key has none. *)
procedure TTR4WMainForm.SetElementHints;
begin
   SetPanelHint(pnlPTTStatus, uAppStrings.SHintTransmit);
   SetPanelHint(pnlWinKey, uAppStrings.SHintCWMethod);
   SetPanelHint(pnlWSJTX, uAppStrings.SHintWSJTX);
   SetPanelHint(pnlSentExchange, uAppStrings.SHintSentExchange);
   SetPanelHint(pnlCodeSpeed, uTR4WStrings.RC_CWSPEED);
   SetPanelHint(pnlInsert, uTR4WStrings.RC_TOGGLEINSERT);
   SetPanelHint(pnlCurrentOperator, uAppStrings.SHintCurrentOperator);
   SetPanelHint(pnlComputerID, uAppStrings.SHintComputerID);
   SetPanelHint(pnlQSONumber, uTR4WStrings.RC_AI_QSONUMBER);
   SetPanelHint(pnlLocator, uAppStrings.SEditQSOMyGrid);
   SetPanelHint(pnlCQQSOCounter, uAppStrings.SHintCQQSOs);
   SetPanelHint(pnlSPQSOCounter, uAppStrings.SHintSPQSOs);
   SetPanelHint(pnlRate, uAppStrings.SHintRate);
   SetPanelHint(pnlOnAirTimeCounter, uAppStrings.SHintSinceFirstEntry);
   SetPanelHint(pnlLastQSOTime, uAppStrings.SHintSinceLastQSO);
   SetPanelHint(pnlLocalTime, uAppStrings.SHintLocalTime);
   SetPanelHint(pnlQSOsWithThisStation, uAppStrings.SHintQSOsWithStation);
   SetPanelHint(pnlMasterStatus, uAppStrings.SHintMaster);
   SetPanelHint(pnlNewMultStatus, uAppStrings.SHintNewMult);
   SetPanelHint(pnlQSOB4Status, uAppStrings.SHintWorkedBefore);
   ShowOpModeHint(CQOpMode);      (* as the designed caption, until SetOpMode *)
end;

procedure TTR4WMainForm.ShowOpModeHint(const aMode: OpModeType);
var
   words: string;
begin
   if aMode = CQOpMode then
      begin
      words := uTR4WStrings.RC_CQMODE;
      end
   else
      begin
      words := uTR4WStrings.RC_SEARCHPOUNCE;
      end;
   (* Menu texts: && is how a menu writes one &. A tooltip shows both. *)
   SetPanelHint(pnlOpMode, UnicodeStringReplace(words, '&&', '&', [rfReplaceAll]));
end;

(* LIGHT OR DARK (issue 408): now, as the form is loaded, and when it changes.
  The log grids and the tool windows watch for themselves. *)
procedure TTR4WMainForm.DrawnColorsChanged(Sender: TObject);
begin
   (* THE PANELS THAT SAY NOTHING LOOK LIKE THIS, so it goes first. On macOS the
     designed clBtnFace is white; crMainWindow is the window's own surface. *)
   Color := RoleColor(crMainWindow);
   if pnlSentExchange.Font.Color <> RoleColor(crPlainText) then
      begin
      pnlSentExchange.Font.Color := RoleColor(crPlainText);
      end;

   if TR4WMainForm <> Self then
      begin
      Exit;   (* being created: each element gets its colors as it is made *)
      end;
   RefreshMainGridColors;
   CreateTR4WPossibleCallList;
   RefreshEntryFieldColors;
   RefreshMainWindowElementColors;
   RefreshEntryStatus;
   Invalidate;
end;

procedure TTR4WMainForm.StatusBarDrawPanel(StatusBar: TStatusBar;
                                           Panel: TStatusPanel;
                                           const Rect: TRect);
var
   r:     TRect;
   style: TTextStyle;
begin
   r := Rect;
   if Panel.Index = 0 then
      begin
      r.Left := r.Left + Scale96ToForm(STATUS_STRIP_LEFT_INSET_96);
      end
   else
      begin
      r.Left := r.Left + Scale96ToForm(STATUS_PANEL_TEXT_PAD_96);
      end;

   (* The strip's own Font, which ApplyStatusStripFont fitted (bold here). *)
   StatusBar.Canvas.Font := StatusBar.Font;
   StatusBar.Canvas.Brush.Style := bsClear;

   style := StatusBar.Canvas.TextStyle;
   style.Layout     := tlCenter;
   style.SingleLine := True;
   style.Clipping   := True;
   style.Opaque     := False;
   StatusBar.Canvas.TextRect(r, r.Left, r.Top, Panel.Text, style);
end;

procedure TTR4WMainForm.StatusBarResize(Sender: TObject);
begin
   LayOutStatusPanels;
end;

(* THE OWNER *IS* THE PANEL INDEX, and deliberately so: the enum's order is the
  strip's order, left to right, so there is no table to keep in step and no way
  to address the wrong panel.  A strip with too few panels is a designer
  mistake, so it reports rather than writing over a neighbour. *)
function StatusPanelFor(const aOwner: TStatusOwner): TStatusPanel;
begin
   Result := nil;
   if (TR4WMainForm = nil) or (TR4WMainForm.sbStatus = nil) then
      begin
      Exit;
      end;

   if Ord(aOwner) >= TR4WMainForm.sbStatus.Panels.Count then
      begin
      if logger <> nil then
         begin
         logger.Error('[Status] sbStatus has %d panel(s); owner %d has nowhere '
                      + 'to write -- uMainForm.lfm needs one panel per '
                      + 'TStatusOwner',
                      [TR4WMainForm.sbStatus.Panels.Count, Ord(aOwner)]);
         end;
      Exit;
      end;

   Result := TR4WMainForm.sbStatus.Panels[Ord(aOwner)];
end;

procedure SetStatusText(const aOwner: TStatusOwner; const aText: string);
var
   pnl: TStatusPanel;
begin
   (* NOT SILENT.  Every other accessor in this unit reports an off-thread write
     and defers it; this one reports and DROPS, because the marshalled route
     already exists and is the one callers are meant to use
     (uPanelUpdate.PostStatusText).  A second deferral here would be a second
     way to do it, and the two would coalesce differently. *)
   if not OnMainThread then
      begin
      ReportOffMainThread('status panel', get_caller_addr(get_frame));
      Exit;
      end;

   pnl := StatusPanelFor(aOwner);
   if pnl = nil then
      begin
      Exit;
      end;

   if pnl.Text <> aText then
      begin
      pnl.Text := aText;
      end;
end;

function StatusText(const aOwner: TStatusOwner): string;
var
   pnl: TStatusPanel;
begin
   Result := '';
   pnl := StatusPanelFor(aOwner);
   if pnl <> nil then
      begin
      Result := pnl.Text;
      end;
end;

function QuickCommandNoticeArmed: boolean;
begin
   Result := (TR4WMainForm <> nil) and
             (TR4WMainForm.tmrQuickCommandNotice <> nil) and
             TR4WMainForm.tmrQuickCommandNotice.Enabled;
end;

(* RESTARTED, NOT STACKED.  Enabled := False then True is what resets a TTimer's
  countdown; assigning True to an already-enabled timer does nothing, which
  would have made the SECOND notice in a 30 s window inherit the first one's
  remaining time. *)
procedure ArmQuickCommandNotice(const aOn: boolean);
begin
   if (TR4WMainForm = nil) or (TR4WMainForm.tmrQuickCommandNotice = nil) then
      begin
      Exit;
      end;

   TR4WMainForm.tmrQuickCommandNotice.Enabled := False;
   if aOn then
      begin
      TR4WMainForm.tmrQuickCommandNotice.Enabled := True;
      end;
end;

type
   (* ONE OBJECT SO QueueAsyncCall HAS A METHOD TO CALL.  Same shape as
     TEntryDeferrer further down, and for the same reason. *)
   (* THE NOTICE A WORKER THREAD ASKED FOR, HELD UNTIL THE MAIN THREAD SHOWS IT
     (issue #108).  LATEST WINS: each notice replaces the caption and restarts
     the wipe, so showing only the newest of several that arrived between two
     turns of the main loop leaves the screen exactly as showing them in order
     would.  Holding the text here rather than in a queued payload also means
     a call dropped at shutdown (FreeDeferralTarget) leaks nothing. *)
   TNoticeArmer = class(TObject)
   private
      FLock: TRTLCriticalSection;
      FText: string;
      FQueued: boolean;
      FWithdrawn: array of string;
   public
      constructor Create;
      destructor Destroy; override;
      (* True when the caller must queue Show; False when one is already
        queued and will pick this text up. *)
      function Hold(const aText: string): boolean;
      (* Under FLock, both. *)
      procedure DropWithdrawal(const aText: string);
      function IsWithdrawn(const aText: string): boolean;
      procedure Forget;
      procedure Show(Data: PtrInt);
      procedure HoldWithdrawal(const aText: string);
      procedure Withdraw(Data: PtrInt);
   end;

var
   GNoticeArmer: TNoticeArmer = nil;
   (* The notice on screen, '' for none. Main thread only. *)
   GNoticeShown: string = '';

constructor TNoticeArmer.Create;
begin
   inherited Create;
   InitCriticalSection(FLock);
   FText := '';
   FQueued := False;
end;

destructor TNoticeArmer.Destroy;
begin
   DoneCriticalSection(FLock);
   inherited Destroy;
end;

procedure TNoticeArmer.DropWithdrawal(const aText: string);
var
   i: integer;
begin
   for i := 0 to High(FWithdrawn) do
      begin
      if FWithdrawn[i] = aText then
         begin
         FWithdrawn[i] := '';
         end;
      end;
end;

function TNoticeArmer.IsWithdrawn(const aText: string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := 0 to High(FWithdrawn) do
      begin
      if (aText <> '') and (FWithdrawn[i] = aText) then
         begin
         Result := True;
         end;
      end;
end;

procedure TNoticeArmer.HoldWithdrawal(const aText: string);
begin
   EnterCriticalSection(FLock);
   try
      SetLength(FWithdrawn, Length(FWithdrawn) + 1);
      FWithdrawn[High(FWithdrawn)] := aText;
   finally
      LeaveCriticalSection(FLock);
   end;
end;

(* Queued AFTER the Show of the notice it takes back, and the queue keeps its
  order, so a notice withdrawn before it was drawn is cleared too. *)
procedure TNoticeArmer.Withdraw(Data: PtrInt);
var
   shownIsWithdrawn: boolean;
begin
   EnterCriticalSection(FLock);
   try
      shownIsWithdrawn := IsWithdrawn(GNoticeShown);
      SetLength(FWithdrawn, 0);
   finally
      LeaveCriticalSection(FLock);
   end;
   if shownIsWithdrawn then
      begin
      ShowQuickCommandNotice('');
      end;
end;

function TNoticeArmer.Hold(const aText: string): boolean;
begin
   EnterCriticalSection(FLock);
   try
      FText := aText;
      DropWithdrawal(aText);   (* true again *)
      Result := not FQueued;
      FQueued := True;
   finally
      LeaveCriticalSection(FLock);
   end;
end;

procedure TNoticeArmer.Forget;
begin
   EnterCriticalSection(FLock);
   try
      FQueued := False;
   finally
      LeaveCriticalSection(FLock);
   end;
end;

procedure TNoticeArmer.Show(Data: PtrInt);
var
   text: string;
begin
   (* Taken and released BEFORE it is shown, so a notice arriving while this
     runs queues another pass rather than being lost. *)
   EnterCriticalSection(FLock);
   try
      text := FText;
      FQueued := False;
   finally
      LeaveCriticalSection(FLock);
   end;
   ShowQuickCommandNotice(text);
end;

procedure ShowQuickCommandNotice(const aText: string);
begin
   (* OFF THE MAIN THREAD THE WHOLE NOTICE IS HANDED OVER -- caption AND timer
     (issue #108).  The caption used to be written through SetElementText,
     which defers it but REPORTS the caller, so every notice from a worker
     thread (the radio poller's link-failure remedy among them) was logged as
     a stray control write although this routine is the marshalling seam for
     it.  One hop also keeps the order the old two had: the 30 s wipe starts
     when the text appears. *)
   if not OnMainThread then
      begin
      if (Application = nil) or Application.Terminated then
         begin
         Exit;      (* shutting down: nothing will draw it *)
         end;

      (* CREATED IN THIS UNIT'S INITIALIZATION, not here (issue #132): two
        worker threads creating it lazily at once could each make one, and
        one would leak with its text.  nil only after finalization. *)
      if GNoticeArmer = nil then
         begin
         Exit;
         end;

      if GNoticeArmer.Hold(aText) then
         begin
         try
            Application.QueueAsyncCall(GNoticeArmer.Show, 0);
         except
            on E: TObject do
               begin
               (* The async queue raises once it is shut down -- an ordinary
                 exit, as uMainThreadWork records.  Nothing is queued, so the
                 next notice must try again. *)
               GNoticeArmer.Forget;
               LogCaughtException('ShowQuickCommandNotice', E);
               end;
         end;
         end;
      Exit;
      end;

   GNoticeShown := aText;
   SetElementText(mweQuickCommand, aText);
   ArmQuickCommandNotice(aText <> '');
end;

procedure WithdrawQuickCommandNotice(const aText: string);
begin
   if (GNoticeArmer = nil) or (Application = nil) or Application.Terminated then
      begin
      Exit;
      end;
   GNoticeArmer.HoldWithdrawal(aText);
   if OnMainThread then
      begin
      GNoticeArmer.Withdraw(0);
      Exit;
      end;
   try
      Application.QueueAsyncCall(GNoticeArmer.Withdraw, 0);
   except
      (* The queue raises once it is shut down: an ordinary exit. *)
      on E: TObject do
         begin
         LogCaughtException('WithdrawQuickCommandNotice', E);
         end;
   end;
end;

procedure TTR4WMainForm.QuickCommandNoticeExpired(Sender: TObject);
begin
   tmrQuickCommandNotice.Enabled := False;      (* one shot *)
   GNoticeShown := '';
   SetElementText(mweQuickCommand, '');
end;

procedure SetElementColors(const aElement: TMainWindowElement;
                           const aBack, aText: TColor);
begin
   { THIS WAS THE ONE ACCESSOR OF THE FOUR WITHOUT A THREAD GUARD, and there is
     no reason for that beyond the order they were written in.  Its known
     off-thread caller is safe by a DIFFERENT mechanism -- uRadioPolling
     registers RefreshMainWindowElementColors as a main-thread job -- which is
     precisely the fragile kind of safety this exercise removes: it holds only
     while that one registration keeps holding.  A colour write is also not a
     hypothetical: the WSJT-X indicator's colour is what five separate defects
     were about. }
   if not ElementOnMainThreadColors(aElement, aBack, aText,
                                  get_caller_addr(get_frame)) then
      begin
      Exit;
      end;
   if not ElementUsable(aElement) then
      begin
      Exit;
      end;
   if GElements[aElement].Color <> aBack then
      begin
      GElements[aElement].Color := aBack;
      end;
   if GElements[aElement].Font.Color <> aText then
      begin
      GElements[aElement].Font.Color := aText;
      end;
end;

procedure ShowElement(const aElement: TMainWindowElement; const aVisible: boolean);
begin
   if not ElementOnMainThread(eoShow, aElement, '', aVisible,
                            get_caller_addr(get_frame)) then
      begin
      Exit;
      end;
   if not ElementUsable(aElement) then
      begin
      Exit;
      end;
   GElements[aElement].Visible := aVisible;
end;

procedure EnableElement(const aElement: TMainWindowElement; const aEnabled: boolean);
begin
   if not ElementOnMainThread(eoEnable, aElement, '', aEnabled,
                            get_caller_addr(get_frame)) then
      begin
      Exit;
      end;
   if not ElementUsable(aElement) then
      begin
      Exit;
      end;
   GElements[aElement].Enabled := aEnabled;
end;

procedure SetElementLeft(const aElement: TMainWindowElement; const aLeft: integer);
begin
   if not ElementUsable(aElement) then
      begin
      Exit;
      end;
   GElements[aElement].Left := aLeft;
end;

procedure SetElementFont(const aElement: TMainWindowElement;
                         const aName: string; const aHeight: integer;
                         const aBold: boolean);
begin
   if not ElementUsable(aElement) then
      begin
      Exit;
      end;

   GElements[aElement].Font.Name := aName;
   if aBold then
      begin
      GElements[aElement].Font.Style := [fsBold];
      end
   else
      begin
      GElements[aElement].Font.Style := [];
      end;

   (* NEGATIVE HEIGHT is the same convention tCreateFont passes to CreateFont:
     the CHARACTER height, not the cell height. Passing it positive here would
     give visibly larger text than the Win32 original.

     THROUGH SetFittedFontHeight, AND LAST, so the caption is fitted in the
     face and weight just set (2026-11-21, LayOutMainWindow). This set
     Font.Height and BaseFontHeight and fitted nothing; that was right only
     while the caption was always written AFTER the font, which a layout run
     a second time, at another scale, does not do. *)
   GElements[aElement].SetFittedFontHeight(-aHeight);
end;

{ ---------------------------------------------------------------------------
  THE DEFERRED ACTIONS.  One runner, because QueueAsyncCall wants a method.
  --------------------------------------------------------------------------- }
type
   TDeferredAction = (daAppendSpace, daStartSending, daPasteCall,
                      daPutCall, daClearCallAndFocus, daClearExchange);


   TEntryDeferrer = class(TObject)
   public
      procedure Run(Data: PtrInt);
      procedure RunElement(Data: PtrInt);
   end;

var
   GDeferrer: TEntryDeferrer = nil;
   { The key daStartSending carries.  One pending value is enough: the foot
     switch cannot produce two before the queue drains.

     AnsiChar, not char: this unit compiles with the UnicodeStrings mode
     switch, so a bare `char` is a WideChar -- and TKeyPressEvent's Key is
     passed BY VAR, so the types have to match exactly rather than convert. }
   GStartSendingKey: AnsiChar = #0;

   { The call daPutCall carries, under GPendingLock because the WSJT-X UDP
     listener writes it while the main thread reads it -- unlike
     GStartSendingKey, whose one producer is the foot switch.

     LAST ONE WINS, and that is correct rather than merely convenient: this is
     "the station the operator should be looking at", so a newer answer
     supersedes an older one. Queueing a growing list of calls to type into one
     field and then erase would be the wrong shape. }
   GPendingCall: string = '';
   GPendingLock: TRTLCriticalSection;

procedure Queue(const aAction: TDeferredAction);
begin
   (* Created in this unit's initialization (issue #132) -- lazily, two
     threads could each create one.  nil only after finalization. *)
   if GDeferrer = nil then
      begin
      Exit;
      end;

   // Application can be gone on the way out, and QueueAsyncCall RAISES on a
   // shut-down queue rather than returning False -- the same trap uPanelUpdate
   // documents.
   if (Application = nil) or Application.Terminated then
      begin
      Exit;
      end;
   Application.QueueAsyncCall(GDeferrer.Run, PtrInt(aAction));
end;

{ THE ELEMENT ACCESSORS ARE CALLED FROM WORKER THREADS, AND THE WIN32 THEY
  REPLACED MADE THAT SAFE BY ACCIDENT.

  SetWindowTextW, ShowWindow and EnableWindow are kernel calls: Windows marshals
  them to the window's own thread, so uWSJTX could write the WSJT-X indicator
  straight from an Indy UDP listener thread and it simply worked.  Assigning an
  LCL Caption, Visible or Enabled does no such thing.

  NY4I asked how a WSJT-X datagram turns that indicator green; tracing the
  answer is what found this.  TWSJTXServer.OnServerRead runs on the listener
  thread -- uWSJTX sets ThreadedEvent := True explicitly -- and uWinKey and
  LOGK1EA write elements from their own threads too.

  THE GUARD GOES HERE, NOT AT THE CALL SITES.  There are seventy-five callers of
  SetMainWindowText alone, spread across the program, and asking each to know
  which thread it is on is exactly the kind of rule that is right for a year and
  then quietly wrong.  One funnel cannot be forgotten.

  This is a SAFETY NET, not the hot path.  A radio polled every 10 ms goes
  through uPanelUpdate.PostElementText, which coalesces; this queues one async
  call per operation and is for the cold callers -- a heartbeat, a WinKey state
  change, a foot switch. }
function ElementOnMainThread(const aOp: TElementOp;
                             const aElement: TMainWindowElement;
                             const aText: string; const aFlag: boolean;
                             const aCaller: CodePointer): boolean;
var
   work: PElementWork;
begin
   Result := True;
   if OnMainThread then
      begin
      Exit;
      end;

   { IT DEFERRED SILENTLY UNTIL NOW, AND THAT WAS THE GAP.

     Its sibling guard eight hundred lines up -- ControlUsable, for the entry
     fields -- has always called ReportOffMainThread, and that report is what
     licensed the entry-field conversion: "EntryUsable names every distinct
     off-main-thread caller, and a full bench session with a K4 produced none."
     THE PROGRAM SAID SO, RATHER THAN ME.

     The element guard made the same claim unaskable.  It quietly did the right
     thing and told nobody, so "does any thread still write a main-window
     element" had no answer short of a hand call-graph walk -- the exact form of
     evidence that has been wrong three times in this tree.

     DISPLAY_STATE_MODEL_PLAN.md sets the finish line as "the guard stays as a
     backstop; it should simply stop having anything to catch."  That is not a
     checkable condition while the backstop is mute.  Now a bench session
     answers it, and the remaining step -- making these accessors internal to
     src/ui -- can be justified by evidence instead of by inspection.

     Deduped by caller address inside ReportOffMainThread, so a per-frame writer
     costs one line in the log, not thousands. }
   { aCaller, NOT get_caller_addr(get_frame).  THE DIFFERENCE IS THE WHOLE
     VALUE OF THE REPORT.  Taken here, the frame above is SetElementText --
     always, for every caller in the program -- and ReportOffMainThread dedups
     by address, so the accessor would name ITSELF once and then go quiet
     forever.  Measured 2026-08-29: exactly two lines in a full session, which
     says off-thread writes happen and nothing about WHERE.

     Each accessor now takes its own caller's address and passes it down, so
     the log names the code that actually wrote the element.  That list is the
     scope of step 4. }
   ReportOffMainThread('main window element accessor', aCaller);

   Result := False;
   if (Application = nil) or Application.Terminated then
      begin
      Exit;      // shutting down; dropping it is what the old no-op did
      end;

   if GDeferrer = nil then
      begin
      Exit;      (* created in initialization; nil only after finalization *)
      end;

   New(work);
   work^.Op := aOp;
   work^.Element := aElement;
   work^.Text := aText;
   work^.Flag := aFlag;
   Application.QueueAsyncCall(GDeferrer.RunElement, PtrInt(work));
end;

function ElementOnMainThreadColors(const aElement: TMainWindowElement;
                                   const aBack, aFore: TColor;
                                   const aCaller: CodePointer): boolean;
var
   work: PElementWork;
begin
   Result := True;
   if OnMainThread then
      begin
      Exit;
      end;

   ReportOffMainThread('main window element colours', aCaller);

   Result := False;
   if (Application = nil) or Application.Terminated then
      begin
      Exit;
      end;

   if GDeferrer = nil then
      begin
      Exit;      (* created in initialization; nil only after finalization *)
      end;

   New(work);
   work^.Op := eoColors;
   work^.Element := aElement;
   work^.Text := '';
   work^.Flag := False;
   work^.Back := aBack;
   work^.Fore := aFore;
   Application.QueueAsyncCall(GDeferrer.RunElement, PtrInt(work));
end;

procedure TEntryDeferrer.RunElement(Data: PtrInt);
var
   work: PElementWork;
begin
   work := PElementWork(Data);
   if work = nil then
      begin
      Exit;
      end;
   try
      case work^.Op of
        eoText:   SetElementText(work^.Element, work^.Text);
        eoShow:   ShowElement(work^.Element, work^.Flag);
        eoEnable: EnableElement(work^.Element, work^.Flag);
        eoColors: SetElementColors(work^.Element, work^.Back, work^.Fore);
      end;
   finally
      Dispose(work);
   end;
end;

procedure TEntryDeferrer.Run(Data: PtrInt);
begin
   case TDeferredAction(Data) of

     daAppendSpace:
        begin
        // Was PostMessage(wh[mweExchange], WM_KEYDOWN, 32, 0): a synthetic
        // space, which TranslateMessage turned into a WM_CHAR the edit
        // appended.  The caller has already checked that the caret is at the
        // end and the last character is not a space.
        if ControlUsable(TR4WExchangeEdit) then
           begin
           TR4WExchangeEdit.Text := TR4WExchangeEdit.Text + ' ';
           TR4WExchangeEdit.SelStart := Length(TR4WExchangeEdit.Text);
           end;
        end;

     daStartSending:
        begin
        // Was PostMessage(wh[mweCall], WM_CHAR, StartSendingNowKey, 0) from the
        // foot switch.  The point was never to put a character in the field --
        // it was to reach the field's key handler, which is now callable.
        if (GStartSendingKey <> #0) and Assigned(EntryEvents) then
           begin
           EntryEvents.CallKeyPress(nil, GStartSendingKey);
           GStartSendingKey := #0;
           end;
        end;

     daPutCall:
        begin
        { The field write half of MainUnit.PutCallToCallWindow, which keeps the
          decision half (the callsign check). Text and selection move TOGETHER
          and that is the whole reason this is one deferred operation rather
          than two deferred accessors: the caret goes to the END of the text,
          so the selection has to be computed AFTER the write lands. Deferring
          SetEntryText and SetEntrySel separately would read the length of the
          text the write had not yet made. }
        { Through the accessors rather than at the control, so the
          HandleAllocated guard and the ShortString narrowing are handled in the
          one place that already handles them.  We are on the main thread here
          by construction, so their thread check is free. }
        EnterCriticalSection(GPendingLock);
        try
           SetEntryText(TR4WCallEdit, GPendingCall);
        finally
           LeaveCriticalSection(GPendingLock);
        end;
        SetEntrySel(TR4WCallEdit, Length(EntryText(TR4WCallEdit)), 0);
        end;

     daClearCallAndFocus:
        begin
        { Both fields cleared and focus returned to the call field -- the
          "ready for the next QSO" gesture. ONE action, not three, because the
          focus must land after both clears; three separate hops could
          interleave with a fourth thing the operator did in between. }
        SetEntryText(TR4WCallEdit, '');
        SetEntryText(TR4WExchangeEdit, '');
        FocusEntry(TR4WCallEdit);
        end;

     daClearExchange:
        begin
        (* The exchange field alone: a call arriving from another program
           (DXLab PathFinder, issue 48) starts a fresh entry. *)
        SetEntryText(TR4WExchangeEdit, '');
        end;

     daPasteCall:
        begin
        // Was WM_PASTE followed by WM_SETFOCUS, both posted.  THE SECOND ONE
        // NEVER DID ANYTHING: posting WM_SETFOCUS tells a window it has gained
        // focus, it does not give it focus.  FocusEntry actually moves it.
        if ControlUsable(TR4WCallEdit) then
           begin
           TR4WCallEdit.PasteFromClipboard;
           end;
        FocusEntry(TR4WCallEdit);
        end;
   end;
end;

procedure QueueAppendSpaceToExchange;
begin
   Queue(daAppendSpace);
end;

procedure QueueStartSendingKey(const aKey: AnsiChar);
begin
   GStartSendingKey := aKey;
   Queue(daStartSending);
end;

procedure QueuePasteIntoCallField;
begin
   Queue(daPasteCall);
end;

procedure QueuePutCallToCallField(const aCall: string);
begin
   EnterCriticalSection(GPendingLock);
   try
      GPendingCall := aCall;
   finally
      LeaveCriticalSection(GPendingLock);
   end;
   Queue(daPutCall);
end;

procedure QueueClearCallAndFocus;
begin
   Queue(daClearCallAndFocus);
end;

procedure QueueClearExchangeField;
begin
   Queue(daClearExchange);
end;

(* THE WINDOW PROCEDURE IS GONE -- THIS IS AN ORDINARY LCL FORM NOW.

  TR4W installed its own procedure in front of the LCL's with
  SetWindowLongPtr(GWL_WNDPROC) so it could answer nine raw Win32 messages.
  All nine are LCL events or an LCL message handler:

    WM_CLOSE              OnCloseQuery
    WM_COMMAND            TMenuItem.OnClick   (the menu is a TMainMenu)
    WM_SETFOCUS           OnActivate
    WM_SIZE               OnWindowStateChange
    WM_LBUTTONDOWN        OnMouseDown
    WM_TIMECHANGE         nothing: the one-second tick reads the clock (issue 413)
    WM_DISPLAYCHANGE      a poll -- uSystemWatch
    WM_WINDOWPOSCHANGING  WMWindowPosChanging, via LM_WINDOWPOSCHANGING
    WM_USER_HEADLESS_...  uMainThread.RunOnMainThread

  WHAT WENT WITH IT is worth naming, because each was a hazard of having a
  window procedure at all: an allow-list of message ids that had to be kept
  in step with the case labels by hand and silently dropped anything missing
  from it -- three of its eight literals were wrong once, and every failure
  was invisible; a try/except wrapper, because an exception leaving a kernel
  callback is undefined behaviour; and the rule that TR4W got first refusal
  on every message, which is what made the LCL deaf to its own controls. *)

(* THE DUPE FLAG PER CANDIDATE -- the view's own render state.

  ITS LENGTH IS THE COUNT, so there is no separate counter to disagree with
  the control. The callsigns live in the grid's Cells; this is the one thing
  a cell needs that a cell cannot hold, and it is set by the same call that
  sets the text, so the two cannot drift.

  NOT Objects[], which is where the Win32 version put it (LB_SETITEMDATA) and
  where an integer cast to TObject would put it again. CLAUDE.md names that
  shape as a defect in its own right. *)
var
   GPossibleDupe: array of boolean;

(* A CALL IS SHOWN WHOLE: W1AW/4SC and W1AW/4NC were both "W1AW/4..." (issue
  576). The layout's column width is the least a call gets, so a strip of
  ordinary calls looks as it did. Measured in bold, which the selected call is.
  A call past the right edge is scrolled into view when it is selected. *)
procedure FitPossibleCallColumn(const aIndex: integer);
const
   CELL_CHROME_96 = 8;   (* the grid's own padding on both sides, and a pixel each *)
var
   lb:   TStringGrid;
   bold: TFont;
begin
   lb := TR4WMainForm.lstPossibleCall;
   bold := TFont.Create;
   try
      bold.Assign(lb.Font);
      bold.Style := bold.Style + [fsBold];
      lb.ColWidths[aIndex] := Max(lb.DefaultColWidth,
                                  TextWidthInFont(bold, lb.Cells[aIndex, 0]) +
                                  TR4WMainForm.Scale96ToForm(CELL_CHROME_96));
   finally
      bold.Free;
   end;
end;

(* THE SELECTED CALL STAYS IN VIEW when the columns or the strip change width.
  The grid scrolls only when the selection MOVES, so wider columns could push
  the selected call past the right edge and leave it there (issue 576, found
  in Codex's review). A call wider than the strip starts at its left edge. *)
procedure KeepSelectedPossibleCallInView;
var
   lb:    TStringGrid;
   first: integer;
   used:  integer;
begin
   lb := TR4WMainForm.lstPossibleCall;
   if Length(GPossibleDupe) = 0 then
      begin
      Exit;
      end;

   (* The leftmost column that still leaves the whole selected call showing. *)
   first := lb.Col;
   used := lb.ColWidths[first];
   while (first > 0) and
         (used + lb.ColWidths[first - 1] <= lb.ClientWidth) do
      begin
      Dec(first);
      used := used + lb.ColWidths[first];
      end;

   if lb.LeftCol < first then
      begin
      lb.LeftCol := first;
      end
   else if lb.LeftCol > lb.Col then
      begin
      lb.LeftCol := lb.Col;
      end;
end;

procedure TTR4WMainForm.lstPossibleCallResize(Sender: TObject);
begin
   (* It is sized while the form is still loading, before the global is set. *)
   if TR4WMainForm = nil then
      begin
      Exit;
      end;
   KeepSelectedPossibleCallInView;
end;

(* After the font or the least width changed, which also puts every column back
  to the least. *)
procedure FitPossibleCallColumns;
var
   i: integer;
begin
   for i := 0 to High(GPossibleDupe) do
      begin
      FitPossibleCallColumn(i);
      end;
   KeepSelectedPossibleCallInView;
end;

(* DECLARED HERE, ABOVE ITS FIRST USE, and that is not a style choice: the
  paint hook below runs long before the accessors that maintain it appear in
  this file, and Pascal resolves in order. *)

(* THE COLOURS OF ONE CANDIDATE, AND NOTHING ELSE.

  A TStringGrid DRAWS ITS OWN CELLS. This is called just before it draws one,
  with the cell and its state, and everything set on the canvas here is what
  the grid then uses -- brush, font, and the text style that decides
  alignment. That is the whole of the custom drawing in this control now.

  WHAT IT REPLACED, because the difference is the point. The strip was an
  owner-drawn listbox holding N EMPTY STRINGS, with the callsigns in a global
  that a paint handler in another unit indexed by item position. Everything
  that went wrong with it followed from the control holding no data:

    * N empty strings are identical to N empty strings, so the control could
      not tell its content had changed and the repaint had to be forced by
      hand (NY4I, 2026-08-24: "scp updated the first time but subsequent calls
      did not change from the prior values").
    * Its item count could not be trusted, so a separate counter was kept
      beside it.
    * Every pixel was ours, so DefaultDrawing had to be off.
    * Hiding it when empty took its window handle away, and the accessors that
      guarded on that handle stopped working -- which broke the feature
      outright for one build.

  Cells[i, 0] holds the callsign now. ColCount is the count. Setting a cell
  invalidates it. None of the four can recur.

  TWO SIGNALS, KEPT INDEPENDENT. A dupe is a red cell with white text, which
  is what it has always been. The selected call is bold and has a BLACK OUTLINE
  (lstPossibleCallDrawCell), which shows on red and on the window color alike,
  so its own colors stay (NY4I, 2026-12-26, issue 576). The grid's focus line
  is red and shows only with the focus, so it is off in the .lfm.

  taCenter through TextStyle, not through a Columns collection: the grid gains
  and loses columns on every keystroke, and a collection would have to be
  rebuilt each time to say one thing that never varies. *)
procedure TTR4WMainForm.lstPossibleCallPrepareCanvas(Sender: TObject;
                                                     aCol, aRow: integer;
                                                     aState: TGridDrawState);
var
   style: TTextStyle;
   back: TColor;
   fore: TColor;
begin
   if (aCol < Low(GPossibleDupe)) or (aCol > High(GPossibleDupe)) then
      begin
      Exit;
      end;

   if GPossibleDupe[aCol] then
      begin
      lstPossibleCall.Canvas.Brush.Color := RoleColor(crDupeFill);
      lstPossibleCall.Canvas.Font.Color  := RoleColor(crDupeText);
      end
   else
      begin
      DrawnElement(mwePossibleCall, back, fore);
      lstPossibleCall.Canvas.Brush.Color := back;
      lstPossibleCall.Canvas.Font.Color := fore;
      end;

   if aCol = lstPossibleCall.Col then
      begin
      lstPossibleCall.Canvas.Font.Style :=
         lstPossibleCall.Canvas.Font.Style + [fsBold];
      end;

   style := lstPossibleCall.Canvas.TextStyle;
   style.Alignment   := taCenter;
   style.Layout      := tlCenter;
   style.SingleLine  := True;
   style.EndEllipsis := True;
   lstPossibleCall.Canvas.TextStyle := style;
end;

(* A black line just inside the edge of aRect. *)
procedure OutlineSelectedCall(const aCanvas: TCanvas; const aRect: TRect;
                              const aThickness: integer);
var
   edge: TRect;
   i:    integer;
begin
   edge := aRect;
   aCanvas.Brush.Style := bsSolid;
   aCanvas.Brush.Color := clBlack;
   for i := 1 to aThickness do
      begin
      aCanvas.FrameRect(edge);
      edge.Inflate(-1, -1);
      end;
end;

(* The grid has drawn the cell already (DefaultDrawing); this only adds the
  outline to the selected call. *)
procedure TTR4WMainForm.lstPossibleCallDrawCell(Sender: TObject;
                                                aCol, aRow: integer;
                                                aRect: TRect;
                                                aState: TGridDrawState);
const
   OUTLINE_96 = 2;
begin
   if (aCol = lstPossibleCall.Col) and (aCol < Length(GPossibleDupe)) then
      begin
      OutlineSelectedCall(lstPossibleCall.Canvas, aRect, Scale96ToForm(OUTLINE_96));
      end;
end;

var
   (* The QSOs the B4 list is showing. Held rather than re-read: the caller
     found them by scanning the log and there are only ever a handful. *)
   GDupeQsos: array of ContestExchange;

(* THE EDITABLE LOG.

  A TLogGrid -- see uLogGrid for why it is a grid the LCL draws rather than a
  list view, which on Windows is the comctl32 control and was reconfigurable
  behind the LCL's back by anything holding its handle.

  THE ROWS ARE NOT HELD ANYWHERE. The grid asks MainLogFetchRow for the record
  it is about to paint and caches the answer itself, so this unit keeps no
  cache of its own -- the two that used to live here and in uLogEditForm are
  one, inside the control. *)

procedure TR4WEditableLogRefresh;
begin
   if TR4WEditableLog <> nil then
      begin
      TR4WEditableLog.Reload;
      end;
end;

(* ONE RECORD, FOR THE GRID TO PAINT.

  LogSourceReadAtIndex is independent of any sequential read in progress, which
  is what makes it safe to call from a paint while LoadinLog is walking the
  same log. LogRowTextFor turns the record into the fourteen strings a row
  shows and is the same routine the log file's own export uses, so what is on
  screen and what is written out cannot disagree. *)
procedure TTR4WMainForm.MainLogFetchRows(Sender: TObject;
                                         const aFirstIndex: Int64;
                                         var aRows: array of TLogGridRow);
var
   qsos: array of ContestExchange;
   got:  integer;
   i:    integer;
begin
   (* OPENED ONCE, NOT PER BATCH. LogSourceOpen ensures the one connection
     exists; it is not reopened per fetch. *)
   if not LogSourceIsOpen then
      begin
      if not LogSourceOpen then
         begin
         Exit;
         end;
      end;

   SetLength(qsos, Length(aRows));
   got := LogSourceReadRange(aFirstIndex, qsos);

   for i := 0 to got - 1 do
      begin
      (* LogRowTextFor is the same routine the export uses, so what is on
        screen and what is written out cannot disagree. *)
      LogRowTextFor(qsos[i], aRows[Low(aRows) + i].Text);
      aRows[Low(aRows) + i].Deleted := qsos[i].ceQSO_Deleted;
      aRows[Low(aRows) + i].XQSO    := StoredQSOIsXQSO(qsos[i]);
      aRows[Low(aRows) + i].IsNote  := qsos[i].ceRecordKind = rkNote;
      aRows[Low(aRows) + i].Valid   := True;
      end;
end;

(* A DOUBLE-CLICK OPENS THE QSO UNDER THE POINTER.

  The grid has already moved its own selection to that row by the time this
  runs, so the record is SelectedRecord and there is no separate hit test --
  which is where the row/record mismatch came from when there was one. *)
(* THE FORM BUILDS AND WIRES ITS OWN CONTROL.

  A METHOD, NOT THE UNIT-LEVEL PROCEDURE, and the reason is a lint rather than
  taste. Wiring from outside reads TR4WEditableLog.OnEnter :=
  TR4WMainForm.MainLogEnter -- a DOTTED name, which Lint-FormEvents
  deliberately does not count as wiring, because a dotted name is also how an
  implementation header is spelled and counting those would make every
  unwired handler look wired. The lint caught two of these the first time it
  ran over this form. Inside the class the names are unqualified and the
  wiring is visible to it. *)
procedure TTR4WMainForm.BuildLogGrid;
begin
   TR4WEditableLog := TLogGrid.Create(Self);
   TR4WEditableLog.Parent        := Self;

   (* alClient, BETWEEN THE BANDS (plan stage e5): whatever height and width
     the window has beyond the two bands is the log's, with no code. *)
   TR4WEditableLog.Align         := alClient;
   TR4WEditableLog.OnFetchRows   := MainLogFetchRows;
   TR4WEditableLog.OnDblClick    := MainLogDblClick;
   TR4WEditableLog.OnKeyDown     := MainLogKeyDown;
   TR4WEditableLog.OnEnter       := MainLogEnter;
   TR4WEditableLog.OnPlayRecording := PlayRecordingClick;
   TR4WEditableLog.OnOffersOriginalRecording := LogOffersOriginalRecording;

   (* ITS COLUMN WIDTHS ARE THE CONTEST'S, NOT THE USER'S (NY4I, 2026-11-06):
     the columns it shows depend on the contest, so the widths live in the
     contest database (uLogStore) and never in settings\tr4w.json. The one
     log grid that does this; the grid records a drag itself
     (TLogGrid.HeaderSized). *)
   TR4WEditableLog.WidthsPerContest := True;

   (* FITTED TO THE CONTENTS AND STRETCHED TO THE WINDOW, like the two dialog
     grids -- NY4I, 2026-09-04.

     THE DECLARED WIDTHS CLIPPED. ColumnsArray[].Width is a DOS-era count of
     CHARACTERS multiplied by ws, which for a proportional font is arbitrary:
     Freq had four of them and showed "21300...." for a frequency that needs
     eight. The Win32 list view did exactly the same thing, so this is not a
     regression being fixed -- it is the original being improved on, and the
     cost is that the layout is no longer pixel-identical to it.

     A COLUMN THE OPERATOR HAS DRAGGED STILL WINS. SizeColumnsToFit keeps an
     overridden width and leaves it out of the surplus, so a hand-sized column
     stays where it was put. *)
   TR4WEditableLog.Sizing := lgsFitAndFill;
end;

function TTR4WMainForm.IsShortcut(var Message: TLMKey): boolean;
begin
   (* NOT inherited FIRST AND THEN UNDONE -- inherited CLICKS the item, and a
     command that has already run cannot be taken back. The question has to be
     asked before the menu is. *)
   if KeystrokeBelongsToTheFocusedControl(Message) then
      begin
      Result := False;
      end
   else
      begin
      Result := inherited IsShortcut(Message);
      end;
end;

procedure TTR4WMainForm.InstallMenu;
begin
   (* MenuItemClick UNQUALIFIED, and that is not style.

     Lint-FormEvents treats a DOTTED name as the implementation header
     rather than a reference, so TR4WMainForm.MenuItemClick read as "declared
     but never wired" -- a handler assigned to 140 menu items. Inside a
     method of the same class the bare name is the method reference, and
     the form building its own menu is where this belongs anyway. *)
   Menu := BuildTR4WMainMenu(Self, MenuItemClick);
end;

procedure TTR4WMainForm.MainFormCloseQuery(Sender: TObject;
                                           var CanClose: boolean);
begin
   (* ExitProgram OWNS THE SHUTDOWN, as it did from the WM_CLOSE arm -- it
     asks the operator, saves and closes down in order. CanClose stays False
     because the arm's `Msg := 0` said exactly that: do not let the framework
     destroy this window on its own. *)
   CanClose := False;
   ExitProgram(True);
end;

procedure TTR4WMainForm.MainFormMouseDown(Sender: TObject; Button: TMouseButton;
                                          Shift: TShiftState; X, Y: integer);
begin
   if Button <> mbLeft then
      begin
      Exit;
      end;

   (* X AND Y ARE THE SENDER'S, which since plan stage e5 is usually a band
     (pnlTopBand, pnlNeedsBlock, pnlBottomBand -- the .lfm wires all three
     here): the bands cover the window's client area, so the background an
     operator drags by is theirs. Converted through the SENDER, or the window
     would jump by the band's offset on the first move. *)
   FDragging        := True;
   FDragMouseOrigin := (Sender as TControl).ClientToScreen(Point(X, Y));
   FDragFormOrigin  := Point(Left, Top);

   (* CAPTURE, because a drag routinely leaves the window behind. Without it
     the pointer crosses onto another control or off the form and the moves
     stop arriving here, so the window sticks mid-drag and only catches up if
     the pointer wanders back. The system move loop did this implicitly. On
     the control that was pressed, so the moves keep arriving there. *)
   SetCaptureControl(Sender as TControl);
end;

procedure TTR4WMainForm.MainFormMouseMove(Sender: TObject; Shift: TShiftState;
                                          X, Y: integer);
var
   here: TPoint;
   work: TRect;
   newL: integer;
   newT: integer;
begin
   if not FDragging then
      begin
      Exit;
      end;

   here := (Sender as TControl).ClientToScreen(Point(X, Y));
   newL := FDragFormOrigin.X + (here.X - FDragMouseOrigin.X);
   newT := FDragFormOrigin.Y + (here.Y - FDragMouseOrigin.Y);

   (* THE SIZE PASSED HERE IS THE LCL'S, AND THAT IS THE RIGHT ONE FOR THIS
     PATH. Width and Height are what Left and Top are measured against, so the
     window lands flush with its VISIBLE edge against the work area.

     WMWindowPosChanging passes a different number for the same window, and
     the difference is real rather than an inconsistency to iron out: the
     message carries the OUTER size, which on Windows includes the invisible
     resize border -- 1028 where the LCL says 1012, measured 2026-09-07. Each
     path snaps in the coordinate space its own numbers are expressed in. *)
   work := Screen.WorkAreaRect;
   SnapWindowToEdges(newL, newT, Width, Height,
                     work.Left, work.Top, work.Right, work.Bottom);

   if (newL <> Left) or (newT <> Top) then
      begin
      SetBounds(newL, newT, Width, Height);
      end;
end;

procedure TTR4WMainForm.MainFormMouseUp(Sender: TObject; Button: TMouseButton;
                                        Shift: TShiftState; X, Y: integer);
begin
   if not FDragging then
      begin
      Exit;
      end;

   FDragging := False;
   SetCaptureControl(nil);
end;

(* SNAP TO THE SCREEN EDGES while the window is being moved.

  Within 20 pixels of the left or top edge, or of the work area's right or
  bottom, the window goes flush. Unchanged from the WM_WINDOWPOSCHANGING arm
  except for where the work area comes from: tWorkingAreaRect was filled once
  at start-up by SystemParametersInfo(SPI_GETWORKAREA), and Screen.WorkAreaRect
  is the LCL's own, read when it is used -- so this now follows a taskbar that
  moves. *)
procedure TTR4WMainForm.WMWindowPosChanging(var aMsg: TLMWindowPosMsg);
var
   p:    PWindowPos;
   work: TRect;
begin
   inherited;

   p := aMsg.WindowPos;
   if p = nil then
      begin
      Exit;
      end;

   (* THE FAR-EDGE ARMS USE THE SIZE THE MESSAGE CARRIES, AND ONLY THAT.

     A drag fills cx and cy with the window's outer size, which is the case
     these two arms are for. A programmatic SetWindowPos(..., SWP_NOSIZE) does
     not: cx and cy are documented as ignored and are whatever the caller left
     in the structure, usually zero, so the distance comes out a screen width
     wrong and nothing snaps. That is the RIGHT outcome -- a saved window
     position being restored at start-up should land where it was saved, not be
     pulled to an edge -- but it is worth knowing before treating a programmatic
     move as a test of these arms.

     Taking the size from Width/Height instead was tried and is wrong: LCL
     reports 1012 for a window Windows measures at 1028, the difference being
     the invisible resize border, so the snap target lands 16 px past the edge
     (measured 2026-09-07). Test-MainWindowEvents therefore drives these arms
     the way a drag does, with a real size in the message. *)
   work := Screen.WorkAreaRect;
   SnapWindowToEdges(p^.X, p^.Y, p^.cx, p^.cy,
                     work.Left, work.Top, work.Right, work.Bottom);
end;

procedure TTR4WMainForm.MenuItemClick(Sender: TObject);
begin
   (* NO `if lParam = 0` GUARD, because the ambiguity is gone rather than
     handled. WM_COMMAND carried three different things and Windows told them
     apart by lParam -- 0 for a menu item, 0 for an accelerator, the control's
     HWND for a notification -- and reading only LoWord(wParam) is what turned
     an edit control's EN_UPDATE into "plugin number 34" and crashed TR4W
     (2026-09-03). An OnClick can only be a menu click. *)
   DispatchCommandId(TMenuItem(Sender).Tag);
end;

procedure TTR4WMainForm.SystemWatchTick(Sender: TObject);
begin
   (* Cheap: two property reads unless the answer has changed. *)
   ReportHorizontalScroll;

   (* THE WM_TIMECHANGE ARM IS GONE (issue 413). The one-second tick paints the
     clock from a fresh reading every time, so a changed system clock shows on
     the next tick with nothing to detect. The arm also overwrote the hand-log
     time with the system clock on Windows; hand-log time now stays the
     operator's. *)
   if DisplayLayoutChanged then
      begin
      (* WAS THE WM_DISPLAYCHANGE ARM. Issue #1060: a monitor was added or
        removed, or the resolution changed -- pull any now-off-screen TR4W
        window back onto an active monitor. *)
      (* COLOUR DEPTH HAS NO LCL EQUIVALENT and only uGradient reads it, to
        collapse a gradient to a flat fill on an 8-bit display. RefreshColourDepth
        gates itself, so this call needs no conditional. *)
      RefreshColourDepth;
      RevalidateOpenWindowsOnScreen;
      LogDisplayFacts('display layout changed');
      if logger <> nil then
         begin
         logger.Info('[SystemWatch] the display layout changed -- windows revalidated');
         end;
      end;
end;

procedure TTR4WMainForm.ReturnToEntry;
begin
   if not CanFocus then
      begin
      Exit;
      end;
   BringToFront;
   FocusLastEntryField;
end;

procedure TTR4WMainForm.MainFormActivate(Sender: TObject);
begin
   FocusLastEntryField;
   ShowFMessages(0);
end;

procedure TTR4WMainForm.FocusLastEntryField;
begin
   if ActiveMainWindow = awExchangeWindow then
      begin
      tExchangeWindowSetFocus;
      end
   else
      begin
      tCallWindowSetFocus;
      end;
end;

procedure TTR4WMainForm.MainFormWindowStateChange(Sender: TObject);
begin
   if WindowState = wsMinimized then
      begin
      HideWindowsWithTheMainWindow;
      end
   else
      begin
      ShowWindowsHiddenWithTheMainWindow;
      end;

   (* ShowWindow ON ANOTHER PROGRAM'S WINDOW, AND WINDOWS-ONLY.

     MMTTY is a separate EXE -- WinExec'd, not a DLL -- and MMTTYEngine is its
     top-level HWND, found by window class. TR4W minimises and restores it
     alongside itself so the RTTY window does not sit on the desktop after the
     logger is minimised. The LCL has no vocabulary for a window it does not
     own; ShowWindow is the interface another process exposes.

     GATED because MMTTY IS a Windows program -- there is nothing to minimise
     on macOS or Linux, so this is not a call to be ported but a feature that
     does not exist there (NY4I, 2026-09-06). *)
   {$IFDEF WINDOWS}
   if MMTTY.MMTTYEngine = 0 then
      begin
      Exit;
      end;

   case WindowState of
     wsMinimized: Windows.ShowWindow(MMTTY.MMTTYEngine, SW_SHOWMINNOACTIVE);
     wsNormal:    Windows.ShowWindow(MMTTY.MMTTYEngine, SW_RESTORE);
   end;
   {$ENDIF}
end;

procedure TTR4WMainForm.MainLogDblClick(Sender: TObject);
begin
   EditableLogWindowDblClick;
end;

procedure TTR4WMainForm.PlayRecordingClick(Sender: TObject; const aKind: TRecordingKind);
begin
   PlayRecordingOfRecord(TR4WEditableLog.SelectedRecord, aKind, nil);
end;

function TTR4WMainForm.LogOffersOriginalRecording(Sender: TObject): boolean;
begin
   Result := OffersOriginalRecording(TR4WEditableLog.SelectedRecord);
end;

procedure TTR4WMainForm.CurrentOperatorClick(Sender: TObject);
begin
   DispatchCommandId(menu_login);
end;

(* THE B4 LIST, BUILT LIKE THE LOG AND SHOWING THE SAME COLUMNS.

  Hidden until something asks for it, and sharing the editable log's bounds --
  see TR4WPreviousDupesShow. *)
procedure TTR4WMainForm.BuildDupesGrid;
begin
   TR4WPreviousDupes := TLogGrid.Create(Self);
   TR4WPreviousDupes.Parent     := Self;

   (* alClient like the log, whose place it takes: only one of the two is
     visible at a time, and an invisible control is not aligned. *)
   TR4WPreviousDupes.Align      := alClient;
   TR4WPreviousDupes.OnFetchRows := DupesFetchRows;

   (* The same sizing as the log it stands in for, or the B4 list would lay its
     columns out differently from the window it replaces. *)
   TR4WPreviousDupes.Sizing := lgsFitAndFill;
   TR4WPreviousDupes.Visible    := False;

   (* ITS OWN COLUMN WIDTHS, NOT THE LOG'S (issue 234). It shows the same
     columns in the same place, but it is a separate grid an operator can drag
     while it is up, and each grid keeps what was dragged on it. *)
   TR4WPreviousDupes.LayoutName := PREVIOUS_DUPES_COLUMNS_NAME;

   ApplyMainFontTo(TR4WPreviousDupes.Font);
   TR4WPreviousDupes.DefaultRowHeight := LogRowHeight(ws);
   TR4WPreviousDupes.UseElementColors(mweEditableLog);
   TR4WPreviousDupes.BuildColumns;

   (* THE LOG'S RECTANGLE, for a form that has not been shown and so has not
     aligned either grid yet; once shown, Align gives both the same one. *)
   if TR4WEditableLog <> nil then
      begin
      TR4WPreviousDupes.BoundsRect := TR4WEditableLog.BoundsRect;
      end;
end;

(* THE RECORDS ARE ALREADY IN MEMORY -- the caller scanned the log to find
  them, so painting costs no database work. aFirstIndex indexes THOSE, not the
  log. *)
procedure TTR4WMainForm.DupesFetchRows(Sender: TObject; const aFirstIndex: Int64;
                                       var aRows: array of TLogGridRow);
var
   i: integer;
   m: Int64;
begin
   for i := Low(aRows) to High(aRows) do
      begin
      m := aFirstIndex + (i - Low(aRows));
      if (m < 0) or (m >= Length(GDupeQsos)) then
         begin
         Break;
         end;

      LogRowTextFor(GDupeQsos[m], aRows[i].Text);
      aRows[i].Deleted := GDupeQsos[m].ceQSO_Deleted;
      aRows[i].XQSO    := StoredQSOIsXQSO(GDupeQsos[m]);
      aRows[i].Valid   := True;
      end;
end;

(* ARROW-DOWN OFF THE LAST ROW RETURNS FOCUS TO THE CALL WINDOW.

  The whole log is reachable now, so "the last row" is the last RECORD rather
  than the bottom of a five-row window -- which is what it meant when the list
  held a tail of the log and is why this used to fire in the middle of a
  contest.

  Traced like every other key path here, and for a reason beyond consistency: a
  focus transition is invisible to any test that is not the operator's eyes,
  because a cross-process focus read reports nothing while the program is not
  in the foreground. The log is the only observable this behaviour has. *)
procedure TTR4WMainForm.MainLogKeyDown(Sender: TObject; var Key: word;
                                       Shift: TShiftState);
begin
   if Key <> VK_DOWN then
      begin
      Exit;
      end;

   if TR4WEditableLog = nil then
      begin
      Exit;
      end;

   if TR4WEditableLog.SelectedRecord = TR4WEditableLog.RecordCount - 1 then
      begin
      if logger <> nil then
         begin
         logger.Trace('[EditableLog] VK_DOWN on the last row -> focus to the call window');
         end;
      Key := 0;
      tCallWindowSetFocus;
      end;
end;

procedure TTR4WMainForm.MainLogEnter(Sender: TObject);
begin
   ActiveMainWindow := awEditableLog;
end;


procedure CreateTR4WEditableLog(const aLeft, aTop, aWidth, aHeight: integer);
begin
   if TR4WMainForm = nil then
      begin
      Exit;
      end;

   if TR4WEditableLog = nil then
      begin
      TR4WMainForm.BuildLogGrid;
      end;

   TR4WEditableLog.SetBounds(aLeft, aTop, aWidth, aHeight);

   (* THE OPERATOR'S OWN FONT, and the row height that goes with it. Without
     this the grid drew in the LCL default and looked like a different program
     from the window around it (NY4I, 2026-09-04). MainUnit.LayOutMainWindow
     applies them again, through ScaleMainLogGrids, whenever the scale is laid
     out; they are set here as well so the columns below are built in the font
     they will be shown in. *)
   ApplyMainFontTo(TR4WEditableLog.Font);
   TR4WEditableLog.DefaultRowHeight := LogRowHeight(ws);

   TR4WEditableLogApplyColors;
   TR4WEditableLog.BuildColumns;
   TR4WEditableLog.Visible := True;
   TR4WEditableLogRefresh;
end;

procedure TR4WPreviousDupesSet(const aQsos: array of ContestExchange);
var
   i: integer;
begin
   if TR4WMainForm = nil then
      begin
      Exit;
      end;

   if TR4WPreviousDupes = nil then
      begin
      TR4WMainForm.BuildDupesGrid;
      end;

   SetLength(GDupeQsos, Length(aQsos));
   for i := Low(aQsos) to High(aQsos) do
      begin
      GDupeQsos[i - Low(aQsos)] := aQsos[i];
      end;

   TR4WPreviousDupes.Reload;
   TR4WPreviousDupes.RecordCount := Length(GDupeQsos);
end;

procedure TR4WPreviousDupesShow(const aVisible: boolean);
begin
   if (TR4WPreviousDupes = nil) and aVisible and (TR4WMainForm <> nil) then
      begin
      TR4WMainForm.BuildDupesGrid;
      end;

   if TR4WPreviousDupes <> nil then
      begin
      TR4WPreviousDupes.Visible := aVisible;
      end;

   (* THE TWO SHARE ONE RECTANGLE, so showing either hides the other. *)
   TR4WEditableLogShow(not aVisible);
end;

procedure ScaleMainLogGrids(const aRowHeight: integer);
begin
   (* ApplyMainFontTo writes the same name, height and style when nothing has
     changed, and TFont ignores a write of its own value, so a second call at
     the same scale repaints nothing. *)
   (* AND THE COLUMNS ARE RE-MEASURED IN THE NEW FONT. The grid sizes its
     columns on a resize and when it gets a window, never on a font change, so
     a scale step that did not also resize the grid (the height cap lowering
     ws, or an alignment pass that ran before this) left the columns measured
     in the old font. SizeColumns declines without a window. *)
   (* ApplyRowHeight also keeps a log that was showing its newest QSO showing
     it whole: a new row height moves the true bottom (2026-12-19). *)
   if TR4WEditableLog <> nil then
      begin
      ApplyMainFontTo(TR4WEditableLog.Font);
      TR4WEditableLog.ApplyRowHeight(aRowHeight);
      end;
   if TR4WPreviousDupes <> nil then
      begin
      ApplyMainFontTo(TR4WPreviousDupes.Font);
      TR4WPreviousDupes.ApplyRowHeight(aRowHeight);
      end;
end;

procedure TR4WEditableLogApplyColors;
begin
   if TR4WEditableLog = nil then
      begin
      Exit;
      end;

   TR4WEditableLog.UseElementColors(mweEditableLog);
end;

procedure TR4WEditableLogSetGridLines(const aOn: boolean);
begin
   if TR4WEditableLog = nil then
      begin
      Exit;
      end;

   if aOn then
      begin
      TR4WEditableLog.Options := TR4WEditableLog.Options + [goVertLine, goHorzLine];
      end
   else
      begin
      TR4WEditableLog.Options := TR4WEditableLog.Options - [goVertLine, goHorzLine];
      end;
end;

procedure TR4WEditableLogRefreshCount;
var
   n: Int64;
begin
   if TR4WEditableLog = nil then
      begin
      Exit;
      end;

   if not LogSourceIsOpen then
      begin
      if not LogSourceOpen then
         begin
         TR4WEditableLog.RecordCount := 0;
         Exit;
         end;
      end;

   (* A LOG THAT CANNOT BE READ JUST NOW LEAVES THE GRID AS IT WAS
     (2026-10-31). In WAL mode a read is not blocked by another connection's
     write, but SQLite can still answer busy (a WAL recovery, a checkpoint
     restart), and an unhandled exception here takes the program down. The
     count stays what the grid had; the next refresh -- the next QSO or
     repaint -- asks again. *)
   try
      n := LogSourceRecordCount;
   except
      on E: Exception do
         begin
         if not SQLiteIsBusy(E) then
            begin
            raise;
            end;
         if logger <> nil then
            begin
            logger.Warn('[EditableLog] the log could not be counted just now (%s -- %s); ' +
                        'the grid keeps %d row(s) until the next refresh',
                        [E.ClassName, E.Message, TR4WEditableLog.RecordCount]);
            end;
         Exit;
         end;
   end;

   (* WHAT THE LOG SAYS versus what the grid is showing, every time a QSO is
     logged. One line, because "the contact did not appear" has three
     completely different causes -- the count did not move, the count moved and
     the rows did not, or this was never called -- and they are indistinguishable
     from the screen. *)
   if logger <> nil then
      begin
      logger.Debug('[EditableLog] refresh: log has %d record(s), grid had %d',
                   [n, TR4WEditableLog.RecordCount]);
      end;

   TR4WEditableLog.RecordCount := n;
end;

procedure TR4WEditableLogSetCount(const aCount: Int64);
begin
   if TR4WEditableLog = nil then
      begin
      Exit;
      end;
   TR4WEditableLog.RecordCount := aCount;
end;

(* SnapEditableLogToWholeRows IS DELETED, AND IT WAS THE WRONG LAYER.

  It rounded the grid's height down to a whole number of rows, which removed
  the dead strip at creation and did nothing at all in the case that mattered:
  TR4WEditableLog was anchored [akLeft, akTop, akRight, akBottom] (alClient
  since plan stage e5), so when the form is restored to its saved height the
  LCL STRETCHES the grid, never going near a setter. The leftover came
  straight back, at an arbitrary size, and no amount of snapping at creation
  could reach it.

  THAT IS ALSO WHY IT LOOKED FIXED FROM HERE. A headless run has no saved
  window position to restore, so the grid kept its snapped height and the band
  was genuinely gone -- on a machine whose window was the wrong size to show
  the defect. NY4I's was not.

  IT ALSO ARGUED WITH A DECISION ALREADY RECORDED. CheckEditableWindowHeight
  said, of the loop that used to make whole rows fit: "THE QUESTION ITSELF IS
  RETIRED. The list scrolls now, so there is no reason to make a whole number
  of rows fit." That is right. The grid is allowed a fractional height; what it
  is not allowed to do is leave the remainder unpainted.

  THE BAND NY4I had been pointing at since 2026-09-09: a grid draws whole rows
  and leaves whatever is over. Measured on his Mint box, the grid was 125
  pixels of client with a row height of 19, so six rows filled 114 and ELEVEN
  PIXELS AT THE BOTTOM belonged to no row. gtk2 paints that strip in the
  theme's own background rather than the grid's colour, so a grey band ran the
  full width of the window immediately below the last QSO -- indistinguishable
  from a scroll-bar trough, which is exactly what it was reported as, five
  times.

  TLogGrid.Paint fills it now -- see there. One mechanism, at the layer that
  cannot be bypassed.

  TR4WEditableLogSetBounds, which stood below this note, is deleted with the
  anchors (2026-11-21): the log is alClient, so nothing sets its bounds after
  CreateTR4WEditableLog. *)

procedure TR4WEditableLogScrollToEnd;
begin
   if TR4WEditableLog = nil then
      begin
      Exit;
      end;

   TR4WEditableLog.ScrollToEnd;

   (* WHERE THE VIEW ACTUALLY ENDED UP. "The grid did not update" and "the new
     row is below the bottom edge" look identical on screen and have nothing in
     common as causes. *)
   if logger <> nil then
      begin
      logger.Debug('[EditableLog] scrolled: rows=%d selected=%d topRow=%d visible=%d',
                   [TR4WEditableLog.RowCount, TR4WEditableLog.Row,
                    TR4WEditableLog.TopRow, TR4WEditableLog.VisibleRowCount]);
      end;
end;

function TR4WEditableLogSelectedRecord: Int64;
begin
   Result := -1;
   if TR4WEditableLog <> nil then
      begin
      Result := TR4WEditableLog.SelectedRecord;
      end;
end;

procedure TR4WEditableLogSelectRecord(const aIndex: Int64);
begin
   if TR4WEditableLog <> nil then
      begin
      TR4WEditableLog.SelectedRecord := aIndex;
      end;
end;

procedure TR4WEditableLogFocus;
begin
   if (TR4WEditableLog <> nil) and TR4WEditableLog.CanFocus then
      begin
      TR4WEditableLog.SetFocus;
      end;
end;

function TR4WEditableLogVisible: boolean;
begin
   Result := (TR4WEditableLog <> nil) and TR4WEditableLog.Visible;
end;

procedure TR4WEditableLogShow(const aVisible: boolean);
begin
   if TR4WEditableLog <> nil then
      begin
      TR4WEditableLog.Visible := aVisible;
      end;
end;

(* THE CALLSIGN IN ONE ROW, read from the log rather than from the display.

  LOGEDIT asked the list view for the text it had already painted
  (ListView_GetItemText). A grid that holds no rows cannot answer that, and it
  was the wrong question anyway -- the answer it wanted is in the log. *)
function TR4WEditableLogCallsignAt(const aIndex: Int64): string;
var
   rows: array[0 .. 0] of TLogGridRow;
begin
   Result := '';
   if TR4WMainForm = nil then
      begin
      Exit;
      end;

   rows[0].Valid := False;
   TR4WMainForm.MainLogFetchRows(nil, aIndex, rows);
   if rows[0].Valid then
      begin
      Result := rows[0].Text[logColCallsign];
      end;
end;

procedure CreateTR4WPossibleCallList;
var
   back: TColor;
   fore: TColor;
begin
   if TR4WMainForm = nil then
      begin
      Exit;
      end;

   DrawnElement(mwePossibleCall, back, fore);

   with TR4WMainForm.lstPossibleCall do
      begin
      (* THE COLOURS, which RefreshMainWindowElementColors does not apply:
         its loop skips anything with mweiStyle <= 2 and this element has 0.
         Without them the LCL would answer WM_CTLCOLORLISTBOX from the form
         default rather than from the table, which is the regression that
         forwarding the message would otherwise introduce. *)
      Color      := back;
      Font.Color := fore;

      // NO ITEM TEXT is set anywhere, and that is faithful rather than lazy.
      // The Win32 control was created WITHOUT LBS_HASSTRINGS: LB_ADDSTRING's
      // lParam was item DATA, not a string, and the owner-draw never read it
      // either -- it indexes PossibleCallList by the item's ORDINAL.  This
      // list's whole job is to have the right NUMBER of items.  Giving them
      // captions would invent a second source of truth for what each row says.
      end;
end;

procedure SetPossibleCallSize(const aHeight, aItemHeight, aColumnWidth: integer);
begin
   if TR4WMainForm = nil then
      begin
      Exit;
      end;

   with TR4WMainForm.lstPossibleCall do
      begin
      // WM_MEASUREITEM, which the main window proc used to answer with
      // `itemHeight := ws` for this one control id.  A property, and that arm is
      // deleted.
      DefaultRowHeight := aItemHeight;

      (* LB_SETCOLUMNWIDTH IS BACK, LITERALLY.

        This briefly went through TListBox.Columns -- "the LCL says how MANY
        columns and divides the client width" -- which was a faithful reading
        of the LCL documentation and worked on exactly one widget set.
        TWin32WSCustomListBox implements SetColumnCount; gtk2 does not declare
        it, gtk3 declares it with an EMPTY body, and Qt declares it with the
        body commented out under a {$note implement} pragma. Only Win32 has
        ever laid a TListBox out in columns.

        A TDrawGrid takes the column width directly, which is what the Win32
        message did, so the arithmetic is gone rather than reproduced. *)
      if aColumnWidth > 0 then
         begin
         DefaultColWidth := aColumnWidth;
         end;

      (* THE HEIGHT ONLY. The strip is alBottom in pnlBottomBand, with
        BOTTOM_BAND_MARGIN below it (both in the .lfm), so the band gives it
        its place and its width, and a wider window gives it more width.

        UpdateBaseBounds, which stood here, is deleted with the anchors (plan
        stage e5). It re-captured the anchor base the streamer had taken
        against the .lfm's ClientHeight -- measured on the bench 2026-09-08,
        that stale base put the strip 88 px below the client area at every
        size. An aligned control has no captured base to go stale. *)
      Height := aHeight;
      end;
   FitPossibleCallColumns;
end;

(* THE DIALOG ID THE UI HARNESSES FIND AN ENTRY FIELD BY -- see the long note
  at the end of CreateTR4WEntryField for why this raw call stays and what
  retires it. Reading Handle forces the window, which CreateTR4WEntryField
  relies on. *)
procedure TagEntryFieldForHarness(const aEdit: TEdit; const aId: integer);
begin
   {$IFDEF WINDOWS}
   Windows.SetWindowLong(aEdit.Handle, GWL_ID, aId);
   {$ENDIF}
end;

procedure CreateTR4WEntryField(const aId: integer;
                               const aBorder: boolean;
                               const aField: TTR4WEntryField;
                               const aFontName: string = '';
                               const aFontHeight: integer = 0;
                               const aFontBold: boolean = False);
var
   edit: TEdit;
begin
   edit := TEdit.Create(TR4WMainForm);

   (* IN THE BAND BELOW THE LOG (plan stage e5), placed in its coordinates by
     SetEntryFieldBounds. Still OWNED by the form, as every control on it is. *)
   edit.Parent := TR4WMainForm.pnlBottomBand;

   // The style bits CreateWindowExW used to pass, one by one:
   //   ES_UPPERCASE   -> CharCase
   //   WS_TABSTOP     -> TabStop
   //   ES_AUTOHSCROLL -> AutoSize False + no word wrap; a single-line TEdit
   //                     scrolls horizontally by default
   //   ES_NOHIDESEL   -> HideSelection False, so the selection stays visible
   //                     when focus moves. Contest logging depends on it: the
   //                     operator must see what is selected while the caret is
   //                     in the other field.
   //   WS_EX_STATICEDGE, conditional on NOT Config.NoBorder -> BorderStyle
   edit.CharCase := ecUpperCase;
   edit.TabStop := True;
   edit.HideSelection := False;

   // AutoSelect OFF.  This is an LCL behaviour with no Win32 counterpart, not a
   // style bit being translated: TCustomEdit.Create sets FAutoSelect := True
   // (customedit.inc:81) and then SelectAll's on DoEnter and on the first left
   // click after focus (:632, :526).  A raw Win32 edit never did that outside a
   // dialog, and TR4W is not a dialog -- it owns its own caret placement
   // (PlaceCaretToTheEnd, and the EM_SETSEL calls in MainUnit around 5380 /
   // 5385 / 5511) and decides for itself whether an exchange is selected for
   // overtype or appended to.
   //
   // Left True it selects the exchange the operator has already typed, and
   // ES_NOHIDESEL -- which IS faithful, VC.pas:2197 -- then keeps that block
   // painted after focus leaves.  NY4I on the bench, 2026-08-18: the exchange
   // field showed "20" reverse-video where D7 shows plain text and a caret.
   // The next character typed would have replaced the exchange instead of
   // extending it, so this was a data defect, not a colour one.
   edit.AutoSelect := False;

   edit.AutoSize := False;
   if aBorder then
      begin
      edit.BorderStyle := bsSingle;
      end
   else
      begin
      edit.BorderStyle := bsNone;
      end;

   (* AutoSize False BEFORE ANY SetBounds. LCL controls autosize by default and
     FMX ones do not, so a streamed or assigned Height is silently overridden --
     this tree has paid for that once already. The bounds are
     SetEntryFieldBounds', called by MainUnit.LayOutMainWindow after both
     fields exist. *)

   // The control id is what test/ui/Test-Typing.ps1 and every other instrument
   // finds these fields by, and what the dialog-item helpers use. A TEdit does
   // not set one, so it is applied to the handle directly.
   // THE KEYBOARD ARMS, ATTACHED TO THE CONTROL -- Phase 3c.  These behaviours
   // lived in the GetMessage loop and dispatched by comparing Msg.HWND against
   // wh[mweCall] / wh[mweExchange].  A named handler per field, chosen HERE at
   // creation from an explicit parameter: nothing branches on Sender, and the
   // handler for a field cannot be reached by the other one.
   if aField = efCall then
      begin
      edit.OnKeyPress := EntryEvents.CallKeyPress;
      edit.OnKeyDown  := EntryEvents.CallKeyDown;
      edit.OnKeyUp    := EntryEvents.CallKeyUp;
      edit.OnChange   := EntryEvents.CallChange;
      edit.OnEnter    := EntryEvents.CallEnter;
      edit.OnExit     := EntryEvents.CallExit;
      TR4WCallEdit := edit;
      end
   else
      begin
      edit.OnKeyPress := EntryEvents.ExchangeKeyPress;
      edit.OnKeyDown  := EntryEvents.ExchangeKeyDown;
      edit.OnChange   := EntryEvents.ExchangeChange;
      edit.OnEnter    := EntryEvents.ExchangeEnter;
      edit.OnKeyUp    := EntryEvents.ExchangeKeyUp;
      edit.OnClick    := EntryEvents.ExchangeClick;
      edit.OnMouseMove := EntryEvents.ExchangeMouseMove;
      TR4WExchangeEdit := edit;
      end;

   // THE OBJECT IS KEPT, not only its handle.  Nothing reads these two yet;
   // they exist because Phase 7 cannot write TR4WMainForm.edtCall.Text while
   // the only thing this function returns is an HWND.
   { THE FONT BEFORE THE HANDLE, and the ordering is the whole point.

     Assigning Font to a TEdit RECREATES its handle. Doing it after the line
     below would discard the GWL_ID applied there and leave the HWND this
     function returned pointing at a destroyed window -- Test-Typing.ps1 caught
     exactly that: "no control with id 73 (the callsign window)". }
   if aFontName <> '' then
      begin
      edit.Font.Name   := aFontName;
      edit.Font.Height := -aFontHeight;
      if aFontBold then
         begin
         edit.Font.Style := [fsBold];
         end;
      end;

   (* THE DIALOG CONTROL ID IS FOR THE UI TEST HARNESSES, and it is the reason
     this raw call stays.

     An LCL control has no dialog id -- nothing in TR4W asks for one, and the
     last GetDlgItem against this window went with the Win32 children. But two
     harnesses drive the real binary and find these fields the only way an
     outside process can, by walking EnumChildWindows and reading
     GetDlgCtrlID: tr4w/test/ui/Test-Typing.ps1 and Test-CountyLineEntry.ps1,
     both looking for 73 (callsign) and 88 (exchange), the ids VC.pas declares.

     Delete this line and both tests fail with "no control with id 73" -- which
     is exactly how it was found the first time, when assigning Font after this
     line recreated the handle and threw the id away. There is no LCL property
     for it; the id is a Win32 window attribute and the harness is a Win32
     client.

     GATED, because the harnesses are Windows too -- Test-Typing.ps1 is
     PowerShell calling user32. On macOS or Linux there is neither a dialog id
     nor a script asking for one.

     AUTOIT CAN ADDRESS THESE FIELDS WITHOUT THIS LINE, so it is a real option
     and not a dead end. NY4I is trialling it (2026-09-06) and demonstrated it
     against a running v5.0.2.

     Half of that is worth stating carefully, because an earlier version of this
     comment got it wrong in both directions. AutoIt's ControlID *is*
     GetDlgCtrlID, so its id-based targeting does die with this line. But its
     OTHER way of naming a control, ClassNameNN, does not -- a TEdit is a NATIVE
     Win32 EDIT control under the win32 widgetset, so AutoIt sees class 'Edit'
     and can take the callsign field as instance 2 of it. The claim that "every
     LCL control reports the class Window" was an over-generalisation from the
     FORM's class and is false for this control.

     MEASURED on the running program, 2026-09-06, by attaching
     test\ui\Dump-WindowTree.ps1 to it -- 167 windows in the process:

       Window  140     (the form and every TElementPanel)
       Button    8
       Edit      4     id 1001, 1001 on the DX Cluster window
                       id   88 (exchange), 73 (callsign) on the main window

     WHAT THE ID BUYS IS THE FAILURE MODE, NOT THE ACCESS. An instance number is
     ENUMERATION ORDER, and enumeration order here is not creation order: this
     unit is asked for the callsign field first (MainUnit calls for mweCall
     before mweExchange) and the callsign field enumerates SECOND. The number is
     a z-order artifact.

     That matters because of the trap documented forty lines above -- assigning
     Font after this line RECREATES the handle. A recreated handle moves in the
     z-order, so the same event that produced "no control with id 73 (the
     callsign window)" and pointed straight at the cause would instead silently
     renumber the instances. Keystrokes would land in the exchange field,
     ExchangeWindowKeyDownProc does not emit the trace Test-Typing.ps1 asserts
     on, and the test would fail as "the keyboard is not routed" -- true-looking,
     loud, and aimed at the wrong subsystem.

     So this is a trade, not an impossibility: an id fails truthfully, an
     instance fails misleadingly, and the id costs one gated line.

     WHAT DOES RETIRE THIS LINE is an in-process channel, because the id is
     only half of what ties the harness to Windows. The other half is
     PostMessage(WM_CHAR), which has no macOS or Linux equivalent at all --
     gating the id alone buys no portability, it only makes a Windows-only
     dependency compile cleanly elsewhere.

     /FIELDCHECK is the shape to copy (uProgramMain.pas -> RunEditQSOFieldCheck
     in uEditQSOForm): it puts values through LCL controls directly, reports
     through an exit code and a text file, and touches no window handle, so it
     would run unchanged on any platform. uWebSocketServer -- transport only,
     no TCI knowledge -- is the intended carrier for the same idea driven from
     outside. When Test-Typing.ps1 and Test-CountyLineEntry.ps1 stop walking
     child windows this goes entirely rather than staying behind a gate. *)
   (* edit.Handle READ HERE, inside the gate, rather than into a Result the
     caller never wanted. This used to be `Result := edit.Handle` forty lines
     up, which made every caller hold an HWND so that this one Windows-only
     line could have one -- and the only place any of them went was wh[], which
     nothing read. Reading it here still forces handle creation at the same
     point in the sequence, so the font-before-handle ordering above is
     unaffected.

     IN ONE HELPER since 2026-11-21, because SetEntryFieldBounds gives the id
     back after a font change recreates the window. *)
   TagEntryFieldForHarness(edit, aId);

   (* THE NAMES ASSISTIVE TECHNOLOGY READS (UI refresh proposal, 2026-11-22).
     On win32, gtk2 and cocoa today RegisterLazAccessibleObject is a stub, so
     these reach nothing yet (lcl-ui.md, issue 278); they are the LCL's own
     place for the name and cost nothing. The visible "Call" / "Exchange"
     captions were NOT added: no cell beside either field is free -- see
     uMainLayout.EntryStatusRect. *)
   if aField = efCall then
      begin
      edit.AccessibleName := uAppStrings.SEntryFieldCallName;
      end
   else
      begin
      edit.AccessibleName := uAppStrings.SEntryFieldExchangeName;
      end;
end;

procedure SetEntryFieldBounds(const aField: TTR4WEntryField;
                              const aLeft, aTop, aWidth, aHeight: integer;
                              const aFontHeight: integer);
var
   edit: TEdit;
   id: integer;
begin
   if aField = efCall then
      begin
      edit := TR4WCallEdit;
      id := CALLSIGNWINDOWID;
      end
   else
      begin
      edit := TR4WExchangeEdit;
      id := EXCHANGEWINDOWID;
      end;

   (* NIL-GUARDED ONLY, like CreateMainElement: a position needs no window,
     and the headless /EXPORT path builds this form without showing it. *)
   if edit = nil then
      begin
      Exit;
      end;

   edit.SetBounds(aLeft, aTop, aWidth, aHeight);

   (* THE FONT ONLY WHEN IT CHANGES. CreateTR4WEntryField set it before the
     window existed; assigning it again recreates the window, which drops the
     dialog id the UI harnesses look for, so the id goes back on with it. *)
   if (aFontHeight > 0) and (edit.Font.Height <> -aFontHeight) then
      begin
      edit.Font.Height := -aFontHeight;
      if edit.HandleAllocated then
         begin
         TagEntryFieldForHarness(edit, id);
         end;
      end;
end;

(* EVERY LINE OF THE CAPTION INSIDE THE PANEL, MEASURED (issue 311, NY4I
  2026-12-22: the second bold line still ran off the bottom). The layout's
  font -- three pixels under ws -- is where it starts; a rendered line is
  taller than the font's height by its leading, so it gives up a pixel at a
  time until the lines fit the panel's height and the widest fits its width.
  The next layout sets the font back to the layout's. The panel must have a
  handle: the canvas measures with the real font. *)
procedure FitEntryStatusFont(aPanel: TPanel; const aCaption: TCaption);
const
   (* uMainLayout's floor for this panel: below it the text stops reading. *)
   MIN_FONT_HEIGHT = 8;
var
   lines: TStringList;

   function Fits: boolean;
   var
      j: integer;
   begin
      aPanel.Canvas.Font.Assign(aPanel.Font);
      Result := lines.Count * aPanel.Canvas.TextHeight('Ag') <= aPanel.ClientHeight;
      j := 0;
      while Result and (j < lines.Count) do
         begin
         Result := aPanel.Canvas.TextWidth(lines[j]) <= aPanel.ClientWidth;
         Inc(j);
         end;
   end;

begin
   if not aPanel.HandleAllocated then
      begin
      Exit;
      end;
   lines := TStringList.Create;
   try
      lines.Text := aCaption;
      if lines.Count = 0 then
         begin
         Exit;
         end;
      while (not Fits) and (Abs(aPanel.Font.Height) > MIN_FONT_HEIGHT) do
         begin
         aPanel.Font.Height := -(Abs(aPanel.Font.Height) - 1);
         end;
   finally
      lines.Free;
   end;
end;

procedure SetEntryStatusBounds(const aLeft, aTop, aWidth, aHeight: integer;
                               const aFontHeight: integer);
var
   panel: TPanel;
begin
   if TR4WMainForm = nil then
      begin
      Exit;
      end;
   panel := TR4WMainForm.pnlEntryStatus;
   if panel = nil then
      begin
      Exit;
      end;
   panel.SetBounds(aLeft, aTop, aWidth, aHeight);
   if aFontHeight > 0 then
      begin
      panel.Font.Height := -aFontHeight;
      end;
   (* EVERY LAYOUT PASS REFITS A SHOWN CAPTION (NY4I, 2026-12-22): the
     line above puts the layout's font back when the main window is
     resized, and that font is what clipped the second line. *)
   if panel.Visible then
      begin
      FitEntryStatusFont(panel, panel.Caption);
      end;
end;

procedure ShowEntryStatus(const aKind: TEntryStatusKind; const aCaption, aHint: string);
var
   panel: TPanel;
   back: TColor;
begin
   if TR4WMainForm = nil then
      begin
      Exit;
      end;
   panel := TR4WMainForm.pnlEntryStatus;
   if panel = nil then
      begin
      Exit;
      end;

   if aKind = eskNone then
      begin
      panel.Visible := False;
      panel.Caption := '';
      panel.Hint := '';
      Exit;
      end;

   (* THE OPERATOR'S ALERT COLOR, read at every show so a change in
     Preferences reaches the next one. ColorToRGB first: ReadableTextOn
     takes a resolved colour, and a system colour is an index. *)
   back := DrawnAlertFill;
   panel.Color := back;
   panel.Font.Color := TColor(uRemMultWorkState.ReadableTextOn(ColorToRGB(back)));
   panel.Font.Style := [fsBold];
   panel.Caption := LclText(aCaption);
   panel.Hint := LclText(aHint);
   panel.Visible := True;
   FitEntryStatusFont(panel, panel.Caption);
end;

var
   (* What the layout gave the sent exchange. *)
   GSentExchangeCells: TRect = (Left: 0; Top: 0; Right: 0; Bottom: 0);
   GSentExchangeFontHeight: integer = 0;

procedure SetSentExchangeBounds(const aLeft, aTop, aWidth, aHeight: integer;
                                const aFontHeight: integer);
var
   panel: TElementPanel;
begin
   if TR4WMainForm = nil then
      begin
      Exit;
      end;
   panel := TR4WMainForm.pnlSentExchange;
   if panel = nil then
      begin
      Exit;
      end;
   GSentExchangeCells := Bounds(aLeft, aTop, aWidth, aHeight);
   GSentExchangeFontHeight := aFontHeight;
   panel.SendToBack;
   KeepSentExchangeRightOfArrow;
end;

(* THE AUTO-SEND ARROW TRAVELS ALONG THIS ROW with the character count, and from 3 on
  it stood on the first letters of the exchange (NY4I, 2026-12-25). The exchange
  begins right of it while it shows, and has all its cells when it does not. *)
procedure KeepSentExchangeRightOfArrow;
var
   panel: TElementPanel;
   left: integer;
   arrow: TControl;
begin
   if (TR4WMainForm = nil) or (TR4WMainForm.pnlSentExchange = nil) then
      begin
      Exit;
      end;
   panel := TR4WMainForm.pnlSentExchange;
   left := GSentExchangeCells.Left;
   if ElementUsable(mweAutoSendCount) then
      begin
      arrow := GElements[mweAutoSendCount];
      if arrow.Visible and (arrow.Left + arrow.Width > left) then
         begin
         left := arrow.Left + arrow.Width;
         end;
      end;
   panel.SetBounds(left, GSentExchangeCells.Top, GSentExchangeCells.Right - left,
                   GSentExchangeCells.Bottom - GSentExchangeCells.Top);
   if GSentExchangeFontHeight > 0 then
      begin
      (* The fitted font: the panel shrinks it until the caption fits. *)
      panel.SetFittedFontHeight(-GSentExchangeFontHeight);
      end;
end;

procedure ShowSentExchange(const aText: string);
var
   panel: TElementPanel;
begin
   if TR4WMainForm = nil then
      begin
      Exit;
      end;
   panel := TR4WMainForm.pnlSentExchange;
   if panel = nil then
      begin
      Exit;
      end;

   if Trim(aText) = '' then
      begin
      panel.Visible := False;
      panel.Caption := '';
      Exit;
      end;

   panel.Caption := LclText(aText);
   panel.Visible := True;
end;

procedure ShowTR4WMainForm;
var
   want: TRect;   { the bounds the program asked for, in the form's own units }
begin
   if not Assigned(TR4WMainForm) then
      begin
      Exit;
      end;

   (* ASK THE FORM WHAT THE PROGRAM WANTS, NOT THE WINDOW.

     This used to begin with

       Windows.GetWindowRect(TR4WMainForm.Handle, r);
       TR4WMainForm.SetBounds(r.Left, r.Top, ...);

     and that line is what stopped the main window coming back where the
     operator left it. MEASURED, from NY4I's log (2026-09-06):

       [MainPos] RESTORE asked for (2201,270,3213,734); form is at (0,30,1012,494)
       [MainPos] SHOWN     at      (0,30,1028,553);  form BoundsRect=(0,30,1012,494)

     A HIDDEN LCL FORM DOES NOT REALIZE ITS BOUNDS IMMEDIATELY. Assigning
     BoundsRect updates the form; the HWND is moved when the form is shown.
     RestoreMainWindowBounds had just set 2201,270 and this ran BEFORE the show
     -- so GetWindowRect answered for a window still at the designed 0,30, and
     SetBounds wrote that back INTO the form. The restore was overwritten by a
     measurement of the thing it had not yet been applied to, and the
     SetWindowPos below pinned the window there so nothing could recover it.

     It was wrong in its units as well: 1028x553 is the OUTER rect, and the
     form's own bounds for the same window are 1012x494. Feeding an outer size
     to SetBounds is what grew the function-key window by its frame on every
     restart -- see the note in LclFormFor -- and this was that mistake on the
     main window.

     AND ITS PREMISE HAD EXPIRED. It said the LCL's bounds were "still the
     placeholder CreateNew was given", because CreateMainWindow,
     CheckEditableWindowHeight and SetWindowSize all sized this window with a
     raw SetWindowPos on tr4whandle. None of them does now: the form is built
     with Create and its .lfm, MakeMainWindowResizeable sizes it through
     Width / ClientHeight / Constraints, CheckEditableWindowHeight sizes the LOG
     control, and SetWindowSize only computes metrics. The log says so too --
     the form's bounds before the restore were the real 1012x464, not the .lfm's
     806x370.

     So the geometry the program wants is what the FORM holds. Read it, show,
     and put it back if the framework adjusted it -- through BoundsRect, in the
     form's own units, which is the one thing the old code was right about:
     showing the form makes the LCL apply menu height and border metrics of its
     own, and TR4W's layout is computed from the font-size setting and is not a
     number the framework can improve on. *)
   want := TR4WMainForm.BoundsRect;

   (* THE BUTTON PASSES TO THE MAIN WINDOW (see uLCLApplication's note on
     StartupTaskBarBehavior). BEFORE Visible := True, because that assignment
     is what runs Application.UpdateVisible, which hides the Application
     window's button under tbDefault; TaskBarBehavior's own setter does not. *)
   ApplyStartupTaskBarBehavior(True);

   TR4WMainForm.Visible := True;

   (* FIELD BY FIELD, not EqualRect: `Windows` is first in this unit's uses
     clause, so an unqualified EqualRect binds to the user32 entry point rather
     than to the RTL's -- a Win32 call for four integer comparisons, and the
     kind that only shows up when someone counts them. *)
   if (TR4WMainForm.BoundsRect.Left   <> want.Left)  or
      (TR4WMainForm.BoundsRect.Top    <> want.Top)   or
      (TR4WMainForm.BoundsRect.Right  <> want.Right) or
      (TR4WMainForm.BoundsRect.Bottom <> want.Bottom) then
      begin
      TR4WMainForm.BoundsRect := want;
      end;
end;


{ ---------------------------------------------------------------------------
  THE START-UP ACTIVATION.  macOS only -- see ScheduleMainWindowActivation in
  the interface for what it is for and why it cannot be done any earlier.
  --------------------------------------------------------------------------- }
{$IFDEF DARWIN}
type
   (* A CLASS, because both LCL hooks this needs take a METHOD:
     TApplication.QueueAsyncCall wants a TDataEvent and AddOnActivateHandler a
     TNotifyEvent. Deliberately NOT a method on TTR4WMainForm -- none of this
     is about the form's content, and the designed-form lints read that class.

     Modelled on TEntryDeferrer above, which exists for the same reason. *)
   TStartupActivator = class(TObject)
   private
      FDone:  boolean;
      FRedraw: TTimer;
      procedure Promote;
      procedure RedrawTheMenuBar(Sender: TObject);
   public
      procedure RunFromQueue(Data: PtrInt);
      procedure ApplicationActivated(Sender: TObject);
   end;

var
   (* NEVER FREED, and that is the safe choice rather than an oversight: while
     it is armed, Application holds a method pointer into this object, and
     finalisation order between this unit and Forms is not ours to decide. TR4W
     leaves through ExitProcess in any case (tr4w_ShutDown), so a finalisation
     section here is not a reliable place to release anything. One small object
     for the life of the process. *)
   GStartupActivator: TStartupActivator = nil;

procedure TStartupActivator.Promote;
begin
   if FDone or (not Assigned(TR4WMainForm)) then
      begin
      Exit;
      end;

   FDone := True;

   (* BringToFront, NOT a raw Cocoa call. TCustomForm.SetZOrder reaches
     TCocoaWidgetSet.SetForegroundWindow, which does both halves of what is
     wanted here -- activateIgnoringOtherApps, then makeKeyAndOrderFront on
     this window -- and it is the LCL's own way of saying "this window". It
     also declines while a modal form is up, which is the behaviour we want.

     IT IS NOT WHAT PUTS THE MENU BAR UP, and 5.0.19 proved that on the bench:
     with no tool window restored the main form is ALREADY the key window by
     the time this runs, so makeKeyAndOrderFront changes nothing, no
     windowDidBecomeKey edge is produced, and a fix that depended on one was a
     no-op. It is kept because it is still right for the case it was written
     for -- a restored tool window holding the keyboard. *)
   TR4WMainForm.BringToFront;

   (* AND THEN THE BAR IS REDRAWN, ONCE, SHORTLY AFTER.

     A TIMER RATHER THAN A SECOND QUEUED CALL, because the thing being ruled
     out is running too early: this queued call is the first turn of the run
     loop, and the application has only just finished launching. A quarter of
     a second puts the redraw unambiguously after that, and start-up already
     took three seconds -- nobody can see the difference.

     Owned by this object, which is never freed, and disabled by its own
     handler so it fires exactly once. *)
   FRedraw          := TTimer.Create(nil);
   FRedraw.Interval := 250;
   FRedraw.OnTimer  := RedrawTheMenuBar;
   FRedraw.Enabled  := True;
end;

procedure TStartupActivator.RedrawTheMenuBar(Sender: TObject);
begin
   FRedraw.Enabled := False;

   (* WHAT THE BAR HELD BEFORE WE TOUCHED IT. Logged at Info on purpose: this
     defect cost two bench rounds because no line in the log could say whether
     the menu was missing or merely undrawn, and a report from an operator's
     machine is the only place the answer exists. *)
   logger.Info('[MacMenu] start-up redraw, bar before: %s', [MenuBarDescription]);
   ForceMenuBarRedraw;

   (* AND AFTER, because the one way this fix could do harm is by taking the
     bar down: it removes the menu before putting it back. If these two lines
     ever disagree, that is the defect and the log says so. *)
   logger.Info('[MacMenu] start-up redraw, bar after:  %s', [MenuBarDescription]);
end;

procedure TStartupActivator.RunFromQueue(Data: PtrInt);
begin
   (* ONLY IF TR4W IS ALREADY THE ACTIVE APPLICATION.

     An operator who switched away while this long start-up ran must not have
     the keyboard yanked back from whatever he moved to; stealing focus is a
     defect of its own. In the launch case -- the one reported -- the
     application IS active, and all this does is choose which of OUR OWN
     windows holds the keyboard.

     If it is not active, the promotion is armed instead, so the menu bar is
     right the first time he comes back to TR4W rather than after a click. *)
   if Application.Active then
      begin
      Promote;
      end
   else
      begin
      Application.AddOnActivateHandler(ApplicationActivated);
      end;
end;

procedure TStartupActivator.ApplicationActivated(Sender: TObject);
begin
   (* ONE SHOT. The handler is removed before the promotion, so this cannot
     fight the operator for the key window every time he switches back to
     TR4W: it fires for the first activation after start-up and never again. *)
   Application.RemoveOnActivateHandler(ApplicationActivated);
   Promote;
end;
{$ENDIF}


{ ---------------------------------------------------------------------------
  THE RAISE ON ACTIVATION.  Every platform -- see TR4WWindowsShouldRaise in
  the interface for why it exists and what it does.
  --------------------------------------------------------------------------- }
type
   (* A CLASS for the same reason as TStartupActivator: AddOnActivateHandler
     wants a TNotifyEvent and QueueAsyncCall a TDataEvent. Not a method on
     TTR4WMainForm, whose class the designed-form lints read.

     ON macOS BOTH HANDLERS RUN on the first activation after a start-up spent
     in another program: TStartupActivator promotes the main window once, and
     this raises everything with it. Both end in TR4WMainForm.BringToFront, so
     they agree; neither depends on the other running first. *)
   TActivationRaiser = class(TObject)
   private
      FPending:     boolean;
      FLastRaiseMs: QWord;
   public
      procedure ApplicationActivated(Sender: TObject);
      procedure RaiseFromQueue(Data: PtrInt);
   end;

var
   (* Freed in finalization through FreeDeferralTarget, after the handler is
     removed, so neither the activate list nor the async queue can call into a
     freed object at shutdown. *)
   GActivationRaiser: TActivationRaiser = nil;

function TR4WWindowsShouldRaise(const aAppActive, aMainShowing,
                                aMainMinimized, aModalUp,
                                aTerminated: boolean): boolean;
begin
   Result := aAppActive          and
             aMainShowing        and
             (not aMainMinimized) and
             (not aModalUp)      and
             (not aTerminated);
end;

function IsActivationEcho(const aNowMs, aLastRaiseMs: QWord): boolean;
begin
   Result := (aLastRaiseMs <> 0)      and
             (aNowMs >= aLastRaiseMs) and
             (aNowMs - aLastRaiseMs < ACTIVATION_ECHO_MS);
end;

function RaisedWithTheMainWindow(const aIsMain, aShowing, aMinimized,
                                 aHasParent, aIsHint: boolean): boolean;
begin
   Result := (not aIsMain)    and
             aShowing         and
             (not aMinimized) and
             (not aHasParent) and
             (not aIsHint);
end;

var
   (* Bottom-most first, so showing them in order rebuilds the stacking.
     A pointer here is only ever compared until Screen confirms it still
     exists. *)
   GHiddenWithMain: array of TCustomForm;

function IsHiddenWithTheMainWindow(const aForm: TCustomForm): boolean;
var
   i: integer;
begin
   Result := False;
   for i := 0 to High(GHiddenWithMain) do
      begin
      if (aForm <> nil) and (GHiddenWithMain[i] = aForm) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

function WindowIsOpen(const aForm: TCustomForm): boolean;
begin
   Result := (aForm <> nil) and
             (aForm.Visible or IsHiddenWithTheMainWindow(aForm));
end;

procedure ForgetHiddenWindow(const aForm: TCustomForm);
var
   i: integer;
begin
   for i := 0 to High(GHiddenWithMain) do
      begin
      if GHiddenWithMain[i] = aForm then
         begin
         GHiddenWithMain[i] := nil;
         end;
      end;
end;

procedure HideWindowsWithTheMainWindow;
var
   i: integer;
   f: TCustomForm;
begin
   (* A second minimise notification must not empty the list. *)
   if Length(GHiddenWithMain) > 0 then
      begin
      Exit;
      end;

   (* A dialog inside ShowModal must not be hidden under itself (Show Desktop
     can minimise with one up). *)
   if Screen.GetCurrentModalForm <> nil then
      begin
      Exit;
      end;

   for i := Screen.CustomFormZOrderCount - 1 downto 0 do
      begin
      f := Screen.CustomFormsZOrdered[i];
      (* Minimised is passed as False: a tool window the operator minimised
        goes too, and comes back minimised. *)
      if RaisedWithTheMainWindow(f = TR4WMainForm, f.Visible, False,
                                 f.Parent <> nil, f is THintWindow) then
         begin
         SetLength(GHiddenWithMain, Length(GHiddenWithMain) + 1);
         GHiddenWithMain[High(GHiddenWithMain)] := f;
         end;
      end;

   (* Hidden after the list is complete: hiding reorders the Z list. *)
   for i := 0 to High(GHiddenWithMain) do
      begin
      GHiddenWithMain[i].Visible := False;
      end;
end;

procedure ShowWindowsHiddenWithTheMainWindow;
var
   i, j: integer;
begin
   for i := 0 to High(GHiddenWithMain) do
      begin
      for j := 0 to Screen.CustomFormCount - 1 do
         begin
         if Screen.CustomForms[j] = GHiddenWithMain[i] then
            begin
            ShowWithoutTakingFocus(Screen.CustomForms[j]);
            Break;
            end;
         end;
      end;
   SetLength(GHiddenWithMain, 0);
end;

(* A NATIVE MESSAGE BOX MUST NOT BE LEFT BEHIND ANOTHER WINDOW (NY4I,
  2026-12-17 and 2026-12-25: "a modal messagebox should always get focus when
  returning to the program"). ShowMessage and MessageDlg are the widget set's own
  message box, not a TForm, so Screen.GetCurrentModalForm does not see one. Every
  other window is disabled until it is answered, so a covered box cannot be
  reached at all.

  GetLastActivePopup, asked here until 2026-12-25, answers for a window that has no
  owner and for no other: every form but the main window is owned by the LCL's
  hidden Application window, so a box over the keyer editor was never found.

  WHY A RAW CALL: the LCL gives no handle, list or event for these boxes. Windows
  only; the other widget sets own their dialogs' stacking. *)
function DialogOver(const aWindow: LCLType.HWND): LCLType.HWND;
{$IFDEF WINDOWS}
const
   GW_ENABLEDPOPUP = 6;   (* winuser.h; FPC 3.2.2 has not got it *)
{$ENDIF}
begin
   Result := 0;
   {$IFDEF WINDOWS}
   Result := Windows.GetWindow(aWindow, GW_ENABLEDPOPUP);
   if (Result = aWindow) or (not Windows.IsWindowVisible(Result)) then
      begin
      Result := 0;
      end;
   {$ENDIF}
end;

procedure RaiseNativeDialogs;
{$IFDEF WINDOWS}
var
   i:   integer;
   box: LCLType.HWND;
{$ENDIF}
begin
   {$IFDEF WINDOWS}
   (* A box disables every form. With the main window enabled there is none. *)
   if Windows.IsWindowEnabled(TR4WMainForm.Handle) then
      begin
      Exit;
      end;
   (* The Application window owns a box that opened with no form active. *)
   box := DialogOver(WidgetSet.AppHandle);
   for i := 0 to Screen.CustomFormCount - 1 do
      begin
      if (box = 0) and Screen.CustomForms[i].HandleAllocated then
         begin
         box := DialogOver(Screen.CustomForms[i].Handle);
         end;
      end;
   if box <> 0 then
      begin
      Windows.SetForegroundWindow(box);
      end;
   {$ENDIF}
end;

procedure TActivationRaiser.ApplicationActivated(Sender: TObject);
begin
   (* ONE QUEUED RAISE AT A TIME. QueueAsyncCall RAISES on a shut-down queue
     rather than returning False -- the trap Queue() above documents. *)
   if FPending or (Application = nil) or Application.Terminated then
      begin
      Exit;
      end;

   // SysUtils', named: Windows is first in this unit's uses clause.
   if IsActivationEcho(SysUtils.GetTickCount64, FLastRaiseMs) then
      begin
      Exit;
      end;

   FPending := True;
   Application.QueueAsyncCall(RaiseFromQueue, 0);
end;

procedure TActivationRaiser.RaiseFromQueue(Data: PtrInt);
var
   toRaise: array of TCustomForm;
   f:       TCustomForm;
   i:       integer;
   n:       integer;
   sinceMs: QWord;
begin
   FPending := False;

   if TR4WMainForm = nil then
      begin
      Exit;
      end;

   if not TR4WWindowsShouldRaise(Application.Active,
                                 TR4WMainForm.Showing,
                                 TR4WMainForm.WindowState = wsMinimized,
                                 Screen.GetCurrentModalForm <> nil,
                                 Application.Terminated) then
      begin
      (* WHICH GUARD SAID NO -- so the bench can tell "the raise declined"
        from "no activation arrived" (issue 219). *)
      if (logger <> nil) and logger.IsDebugEnabled then
         begin
         logger.Debug('[Windows] activation raise declined: appActive=%s ' +
                      'mainShowing=%s mainMinimized=%s modalUp=%s terminated=%s',
                      [BoolToStr(Application.Active, True),
                       BoolToStr(TR4WMainForm.Showing, True),
                       BoolToStr(TR4WMainForm.WindowState = wsMinimized, True),
                       BoolToStr(Screen.GetCurrentModalForm <> nil, True),
                       BoolToStr(Application.Terminated, True)]);
         end;
      (* The modal window itself, and a message box that may be over it. *)
      if Application.Active and (Screen.GetCurrentModalForm <> nil) and
         (not Application.Terminated) then
         begin
         Screen.GetCurrentModalForm.BringToFront;
         RaiseNativeDialogs;
         FLastRaiseMs := SysUtils.GetTickCount64;
         end;
      Exit;
      end;

   (* A SNAPSHOT FIRST: BringToFront reorders Screen.CustomFormsZOrdered
     (MoveFormToZFront), so raising while walking it would visit forms twice
     or not at all. Collected bottom first, so the window that was on top is
     raised last and stays on top of the tool windows. *)
   n := 0;
   SetLength(toRaise, Screen.CustomFormCount);
   for i := Screen.CustomFormCount - 1 downto 0 do
      begin
      f := Screen.CustomFormsZOrdered[i];
      if RaisedWithTheMainWindow(f = TR4WMainForm,
                                 f.Showing,
                                 f.WindowState = wsMinimized,
                                 f.Parent <> nil,
                                 f is THintWindow) then
         begin
         toRaise[n] := f;
         Inc(n);
         end;
      end;

   for i := 0 to n - 1 do
      begin
      toRaise[i].BringToFront;
      end;

   (* LAST, so it is above all of them. Its activation runs MainFormActivate,
     which puts the caret in the call or exchange field. *)
   TR4WMainForm.BringToFront;

   (* UNLESS PREFERENCES IS OPEN (NY4I, 2026-12-18): an operator who had
     Settings on top when they switched away wants it on top again, not
     covered by the main window. Preferences was already in toRaise above
     (it is a showing, non-main, non-hint, unparented form, same as any
     other tool window), so this only changes which one ends up LAST. *)
   BringPreferencesToFront;

   (* AND ANY MESSAGE BOX ABOVE THE LOT -- it would otherwise sit behind. *)
   RaiseNativeDialogs;

   (* WHY IT FIRED AND HOW MUCH IT DID (issue 219). Every raise is one
     BringToFront -- one activation -- per window, so the count is the number
     of title bars the operator saw change. The gap since the last raise (or
     since arming, which counts as one) separates a real switch back to TR4W
     from start-up traffic. Taken before the stamp below. *)
   if (logger <> nil) and logger.IsDebugEnabled then
      begin
      sinceMs := SysUtils.GetTickCount64 - FLastRaiseMs;
      logger.Debug('[Windows] activation raise: TR4W became the active ' +
                   'application; raised %d tool window(s) and the main window, ' +
                   '%d ms after the previous raise', [n, Int64(sinceMs)]);
      end;

   // Stamped AFTER the raise, so its own focus traffic falls inside the echo.
   FLastRaiseMs := SysUtils.GetTickCount64;
end;

procedure ArmActivationRaiser;
begin
   if (GActivationRaiser <> nil) or (Application = nil) then
      begin
      Exit;
      end;

   GActivationRaiser := TActivationRaiser.Create;
   (* THE RESTORE THAT CALLS THIS JUST RAISED THE MAIN WINDOW, so it counts as
     the last raise: a start-up activation still in the async queue is its
     echo. *)
   GActivationRaiser.FLastRaiseMs := SysUtils.GetTickCount64;
   Application.AddOnActivateHandler(GActivationRaiser.ApplicationActivated);

   if logger <> nil then
      begin
      logger.Debug('[Windows] activation raise armed, after the tool-window restore');
      end;
end;

function ActivationRaiserLastRaiseMs: QWord;
begin
   Result := 0;
   if GActivationRaiser <> nil then
      begin
      Result := GActivationRaiser.FLastRaiseMs;
      end;
end;

procedure DisarmActivationRaiser;
begin
   if (GActivationRaiser <> nil) and (Application <> nil) then
      begin
      Application.RemoveOnActivateHandler(GActivationRaiser.ApplicationActivated);
      end;
   FreeDeferralTarget(TObject(GActivationRaiser));
end;

type
   (* TQueryEndSessionEvent is "of object" -- a bound method, not a bare
     procedure -- so this one-method object is the handler, the same shape
     TActivationRaiser is above. *)
   TQuitSessionHandler = class
      procedure OSRequestedQuit(var Cancel: boolean);
      procedure ApplicationActivated(Sender: TObject);
   end;

var
   GQuitSessionHandler: TQuitSessionHandler = nil;

(* The application menu's Quit item and Cmd-Q, on macOS. *)
procedure QuitMenuItemSelected;
begin
   if logger <> nil then
      begin
      logger.Info('[Shutdown] Quit chosen in the application menu -- running ExitProgram');
      end;
   ExitProgram(True);
end;

procedure TQuitSessionHandler.OSRequestedQuit(var Cancel: boolean);
begin
   (* ExitProgram NEVER RETURNS if it actually exits -- Halt (off Windows) or
     ExitProcess, at tr4w_ShutDown's own end. Reaching the line after this
     call therefore means it did not: the operator declined its own "really
     exit?" prompt, so the OS must not quit TR4W out from under that answer. *)
   if logger <> nil then
      begin
      logger.Info('[Shutdown] the OS asked TR4W to quit (OnQueryEndSession) -- running ExitProgram');
      end;
   ExitProgram(True);
   Cancel := True;
end;

procedure TQuitSessionHandler.ApplicationActivated(Sender: TObject);
begin
   RouteQuitMenuItem(@QuitMenuItemSelected);
end;

procedure ArmQueryEndSessionHandler;
begin
   if (GQuitSessionHandler <> nil) or (Application = nil) then
      begin
      Exit;
      end;

   GQuitSessionHandler := TQuitSessionHandler.Create;
   Application.AddOnQueryEndSessionHandler(GQuitSessionHandler.OSRequestedQuit);
{$IFDEF DARWIN}
   RouteQuitMenuItem(@QuitMenuItemSelected);
   Application.AddOnActivateHandler(GQuitSessionHandler.ApplicationActivated);
{$ENDIF}

   if logger <> nil then
      begin
      logger.Debug('[Windows] OS quit-request handler armed, after the tool-window restore');
      end;
end;

procedure DisarmQueryEndSessionHandler;
begin
   if (GQuitSessionHandler <> nil) and (Application <> nil) then
      begin
      Application.RemoveOnQueryEndSessionHandler(GQuitSessionHandler.OSRequestedQuit);
{$IFDEF DARWIN}
      Application.RemoveOnActivateHandler(GQuitSessionHandler.ApplicationActivated);
{$ENDIF}
      end;
   FreeDeferralTarget(TObject(GQuitSessionHandler));
end;

procedure ScheduleMainWindowActivation;
begin
{$IFDEF DARWIN}
   if GStartupActivator = nil then
      begin
      GStartupActivator := TStartupActivator.Create;
      end;

   (* QueueAsyncCall RAISES on a shut-down queue rather than returning False --
     the same trap Queue() above documents. *)
   if (Application = nil) or Application.Terminated then
      begin
      Exit;
      end;

   Application.QueueAsyncCall(GStartupActivator.RunFromQueue, 0);
{$ENDIF}
end;


procedure CreateTR4WMainForm;
begin
   // Create, NOT CreateNew.  CreateNew deliberately does not load a .lfm, and
   // that is what made this form unopenable in the designer.
   //
   // Everything that used to be assigned here is now IN uMainForm.lfm, which is
   // the point of the change rather than a side effect:
   //   BorderStyle bsSingle + BorderIcons [biSystemMenu, biMinimize]
   //       -- the style bits CreateWindowExW passed (WS_SYSMENU or
   //          WS_MINIMIZEBOX, no WS_THICKFRAME or WS_MAXIMIZEBOX).  The
   //          operator could never resize this window by dragging and still
   //          cannot.
   //   Color clBtnFace
   //       -- matches the class brush the registered window class carried,
   //          tr4wBrushArray[TWindows[mweWholeScreen].mweBackG].  A form paints
   //          its own background and would otherwise take the LCL default.
   //   ShowInTaskBar stAlways
   //       -- the Win32 window got a taskbar button for free as a plain unowned
   //          top-level window.  An LCL form is owned by the hidden Application
   //          window, and an owned window is not a taskbar candidate unless it
   //          says so.  stDefault would only work for Application.MainForm, and
   //          TR4W has none: Application.CreateForm is never called (the main
   //          form is built here, and Application.Run is told not to show one).
   //          Until this form shows, the Application window carries the button
   //          instead -- uLCLApplication.StartupTaskBarBehavior.
   //   Position poDesigned and the bounds
   //       -- placeholders.  CreateMainWindow calls SetWindowPos immediately
   //          afterwards with the real geometry, which it can only compute once
   //          the editable-log ListView exists and has been measured.
   TR4WMainForm := TTR4WMainForm.Create(nil);

   (* THE WINDOW SURFACE, WHICH THE .lfm CANNOT SAY DIFFERENTLY PER PLATFORM,
     is set as the form is loaded (DrawnColorsChanged, crMainWindow).

     The designed Color is clBtnFace, correct on Windows where that IS the
     window grey. On macOS the LCL resolves it to white (measured: $FFFFFF),
     which left the white entry fields invisible and gave the panel bevels
     nothing to sit on. clForm is $ECECEC there -- the real window surface.

     The panels follow through TElementPanel.SetColor, and the two have to
     agree: a grey window with white panels is worse than either. *)

   (* THE DESIGNED PANELS ARE NOW MATCHED TO THEIR ELEMENTS. Before anything
     asks for one -- CreateMainElement, SetMainWindowText, the colour pass --
     because every one of those looks the element up in GElements. *)
   BindMainElements;

   (* THE DETECTOR THE SetMainWindowText FUNNEL USED TO BE is injected in this
     unit's initialization now, not here (issue #108): wired only by this
     routine, it was blind to every panel created any other way -- the unit
     tests stream this form themselves, and a test proving the radio poller
     writes no panel passed against the code that did. *)
   ElementCaptionChanged  := @RequestElementColourRefresh;
   ElementOverflowReport  := @ReportElementOverflow;

   (* FORCE THE WINDOW INTO EXISTENCE, and say so.

     This read `Result := TR4WMainForm.Handle` under the comment "Touching
     Handle is what forces the window to exist" -- the RESULT was incidental and
     the SIDE EFFECT was the point, which is exactly what HandleNeeded is for.
     Nothing wants the handle any more.

     A note about installing TR4W's window procedure in front of the LCL's used
     to follow. There is no subclass. *)
   TR4WMainForm.HandleNeeded;

   (* THE MENU IS THE FORM'S, built from T_MENU_ARRAY as a TMainMenu.

     Was SetMenu(Result, aMenu) with an HMENU built by CreateTR4WMenu and
     handed in. A native menu reports a click as WM_COMMAND to its owner
     window, which is why this form had a window procedure in front of it;
     a TMenuItem raises OnClick. *)
   TR4WMainForm.InstallMenu;
end;


{ ---------------------------------------------------------------------------
  THE ENTRY FIELDS.  Ordinary LCL property access, as of round 2.

  THEY WERE WIN32 UNTIL NOW, AND THE REASON IS WORTH KEEPING.  Round 1 named the
  controls at nineteen call sites but had to reach them through their HANDLES,
  because the radio polling thread did UI work directly:

         pFactoryRadio -> UpdateStatus -> ProcessFilteredStatus
                       -> SetOpMode(SearchAndPounceOpMode)  [uRadioPolling:881]
                          -> tCallWindowSetFocus ...

  Every Win32 original was SAFE BY ACCIDENT from a worker thread -- InvalidateRect
  posts, a cross-thread SetFocus fails harmlessly, a cross-thread SendMessage
  blocks but works -- and every LCL equivalent is unsafe there.  TR4W crashed at
  contest-open three times before that was found, and found nothing in the log
  each time.

  WHAT MADE THE FLIP SAFE, in order, because no single step would have:

    1. uMainThreadWork -- the polling thread now REQUESTS its UI work and the
       main thread performs it.
    2. The worker-thread guard -- tCreateThread routes through BeginThread and
       reports faults, so a mistake here is a log line rather than a vanished
       process.
    3. THE PROGRAM SAID SO, RATHER THAN ME.  EntryUsable names every distinct
       off-main-thread caller, and a full bench session with a K4 produced none
       (NY4I, 2026-08-23).  That is what licensed this change: "I traced the
       callers" is precisely the claim that was wrong three times.

  THE THREAD CHECK STAYS, and is not scaffolding left behind.  A clean session
  proves the paths that ran, not the paths that exist -- an untried contest mode
  or an unplugged radio family can still reach these, and now that they are LCL
  the consequence is a crash instead of a harmless no-op.  It costs one thread-id
  compare on a path already doing string work, and it reports each caller once.

  THE NIL GUARD ALSO STAYS, and it is the more dangerous of the two.  A headless
  /EXPORT boots the contest, writes the files and halts before any GUI, so these
  objects are NIL there.  The Win32 calls were silent no-ops on handle 0; direct
  property access took the golden corpus from 22/0/4 to 0/26 in one step, dying
  so early that not even the startup breadcrumbs ran.
  --------------------------------------------------------------------------- }

{ The single funnel: both guards, in one place, for every accessor below.
  TWinControl rather than TEdit so the possible-call list shares it -- a second
  copy would be a second place for the HandleAllocated half to get lost, which
  is exactly how the 2026-08-23 startup crash happened. }
function ControlUsable(const aCtrl: TWinControl): boolean;
begin
   if not OnMainThread then
      begin
      // LOGS, does not raise: an exception on a worker thread is the failure
      // mode being removed, not a way to report it.  Deduped by caller.
      ReportOffMainThread('entry field accessor', get_caller_addr(get_frame));
      end;

   // HandleAllocated, NOT just non-nil, AND THIS WAS A REGRESSION.
   //
   // The handle-based EntryHandle this replaced tested BOTH, and dropping the
   // second half while "simplifying" the guard is how TR4W crashed on startup
   // on 2026-08-23 (NY4I: "we seem to have a fragility issue here").  A TEdit
   // exists from the moment it is constructed, but its WINDOW does not: the LCL
   // creates that lazily.  .Text is happy either way, which is what made the
   // omission look harmless -- but SelStart, SelLength and SetFocus are not,
   // and those are reached from CallWindowChange, i.e. from INSIDE A WINDOW
   // PROCEDURE, where a raised exception is a fatal process kill (see the guard
   // on WindowProc).  The Win32 originals were no-ops on handle 0.
   Result := (aCtrl <> nil) and aCtrl.HandleAllocated;
end;

function EntryText(const aEdit: TEdit): string;
begin
   Result := '';
   if not ControlUsable(aEdit) then
      begin
      Exit;
      end;
   Result := aEdit.Text;
end;

procedure SetEntryText(const aEdit: TEdit; const aText: string);
begin
   if not ControlUsable(aEdit) then
      begin
      Exit;
      end;
   aEdit.Text := aText;
end;

{ aLength < 0 selects to the end, which is what EM_SETSEL with -1 meant. }
procedure SetEntrySel(const aEdit: TEdit; const aStart, aLength: integer);
begin
   if not ControlUsable(aEdit) then
      begin
      Exit;
      end;

   aEdit.SelStart := aStart;
   if aLength < 0 then
      begin
      aEdit.SelLength := Length(aEdit.Text) - aStart;
      end
   else
      begin
      aEdit.SelLength := aLength;
      end;
end;

function EntrySelStart(const aEdit: TEdit): integer;
begin
   Result := 0;
   if not ControlUsable(aEdit) then
      begin
      Exit;
      end;
   Result := aEdit.SelStart;
end;

function EntrySelLength(const aEdit: TEdit): integer;
begin
   Result := 0;
   if not ControlUsable(aEdit) then
      begin
      Exit;
      end;
   Result := aEdit.SelLength;
end;

procedure FocusEntry(const aEdit: TEdit;
                     const aBringForward: boolean = False);
var
   frm: TCustomForm;
begin
   if not ControlUsable(aEdit) then
      begin
      Exit;
      end;

   { CanFocus ALONE WAS NOT ENOUGH, and NY4I's CW session proved it: eighteen
     times, the window-procedure guard caught

         EInvalidOperation: [TCustomForm.SetFocus] TR4WMainForm Can not focus
           FOCUSENTRY -> TCALLWINDOWSETFOCUS -> WINDOWPROCBODY msg $7

     -- WM_SETFOCUS on the main window, whose handler pushes focus into the call
     field.  CanFocus asks about the CONTROL; TWinControl.SetFocus then walks up
     and focuses the FORM, and TCustomForm.SetFocus raises when the form is
     neither active nor visible-and-enabled (customform.inc:395).  Read there,
     not guessed: that is the startup and hidden-window case, which is exactly
     when a WM_SETFOCUS arrives.

     SO ASK THE FORM, AND WHEN IT CANNOT TAKE FOCUS, RECORD THE INTENT INSTEAD
     OF DEMANDING IT.  ActiveControl is the LCL's own mechanism for "focus this
     when you can", and SetActiveControl only validates while the form is
     visible (customform.inc:1859), so assigning it to a form that has not been
     shown is both safe and exactly right.  The Win32 SetFocus this replaced
     failed silently in the same situation -- this restores that behaviour
     without restoring the silence. }
   frm := GetParentForm(aEdit);
   if frm = nil then
      begin
      Exit;
      end;

   if not frm.IsVisible then
      begin
      frm.ActiveControl := aEdit;
      Exit;
      end;

   if (frm.Active or (frm.IsControlVisible and frm.Enabled)) and
      aEdit.CanFocus                                          then
      begin
      aEdit.SetFocus;
      end;

   { ISSUE 131 (NY4I), CARRIED ACROSS RATHER THAN DROPPED.

     tExchangeWindowSetFocus found that SetFocus returned ACCESS DENIED under
     CW-by-CAT and added SetForegroundWindow as a fallback -- a real bug fixed
     against real symptoms, so it is not discarded just because the conversion
     would be tidier without it.  BringToFront is the LCL's SetForegroundWindow.

     OPT-IN, because only the exchange path ever had it.  Giving it to every
     caller would mean TR4W could pull itself to the foreground while the
     operator is in another application -- a new behaviour, on a path that never
     asked for it.

     Focused is asked AFTER the attempt above, so the fallback costs nothing on
     the normal path. }
   if aBringForward and (not aEdit.Focused) then
      begin
      frm.BringToFront;
      if aEdit.CanFocus then
         begin
         aEdit.SetFocus;
         end;
      end;
end;

{ THE ENTRY FIELDS' COLOURS ARE PROPERTIES NOW, NOT A WM_CTLCOLOR ARM.

  Assigning Color also clears ParentColor, which is what we want: these two
  fields are coloured from TWindows[] and from the operating mode, not from
  whatever the form is painted with.  Assign only on a CHANGE -- a TColor
  setter invalidates, and SetOpMode runs on every mode toggle. }
procedure SetEntryColors(const aEdit: TEdit; const aBack, aText: TColor);
begin
   if not ControlUsable(aEdit) then
      begin
      Exit;
      end;

   if aEdit.Color <> aBack then
      begin
      aEdit.Color := aBack;
      end;

   if aEdit.Font.Color <> aText then
      begin
      aEdit.Font.Color := aText;
      end;
end;


{ ---------------------------------------------------------------------------
  THE POSSIBLE-CALL LIST.

  lstPossibleCall is an LCL TListBox and has been since Phase 3b -- it is
  declared in uMainForm.lfm and drawn by the form's own OnDrawItem.  What was
  still Win32 was every OPERATION on it: LB_RESETCONTENT, LB_ADDSTRING,
  LB_SETCURSEL, LB_GETCURSEL and LB_GETCOUNT, sent to wh[mwePossibleCall] from
  three different units.

  THE ITEMS CARRY NO DATA, AND THAT IS NOT AN OVERSIGHT.  The list is
  owner-drawn and PossibleCallsDrawItem indexes PossibleCallList.List[] by the
  item's POSITION, so the lParam the old LB_ADDSTRING passed was never read.
  The model is PossibleCallList; the listbox only has to agree with it on how
  many rows there are and which one is current.  Adding an empty string is
  therefore the faithful translation, not a shortcut.
  --------------------------------------------------------------------------- }

(* HOW MANY CALLS THE STRIP IS SHOWING.

  A GRID HAS NO Items.Count, and its ColCount cannot answer this: a TDrawGrid
  has a minimum of one column whether or not anything is in it, so an empty
  strip and a strip holding one call are indistinguishable from the control.
  The listbox could answer because zero items is a legal state for it.

  Kept beside the accessors that maintain it rather than derived, because the
  alternative -- asking PossibleCallList.NumberPossibleCalls -- would make the
  control and the model agree by ACCIDENT. They are filled by two different
  routines and the whole point of AddPossibleCall's return value is that the
  caller is told where its row landed. *)

(* NIL IS THE ONLY THING THAT DISQUALIFIES THIS CONTROL -- NOT ControlUsable.

  AND THAT DISTINCTION BROKE THE FEATURE FOR ONE BUILD. ControlUsable tests
  HandleAllocated, and the LCL creates a control's window LAZILY AND ONLY FOR
  A VISIBLE CONTROL. The moment the strip learned to hide itself when empty,
  every accessor that guarded with ControlUsable started returning early on a
  hidden strip -- so AddPossibleCall never added a column, and the possible
  calls stopped appearing at all. NY4I, 2026-09-10: "regression. Now the
  possible calls do not work. They worked before this change."

  ControlUsable IS RIGHT WHERE IT IS USED, and its own comment says why: the
  entry fields need a real window for SelStart, SelLength and SetFocus, and
  dropping the handle test there crashed TR4W on startup once already.

  NOTHING THIS STRIP DOES NEEDS A WINDOW. ColCount, Col, Visible, Font and
  Invalidate are all LCL-side properties that work on a control that has never
  been shown -- and Visible is the one that CREATES the handle, so demanding a
  handle before setting it is backwards. *)
function PossibleCallListBox: TStringGrid;
begin
   Result := nil;
   if TR4WMainForm = nil then
      begin
      Exit;
      end;
   Result := TR4WMainForm.lstPossibleCall;
end;

procedure ClearPossibleCalls;
var
   lb: TStringGrid;
begin
   SetLength(GPossibleDupe, 0);

   lb := PossibleCallListBox;
   if lb = nil then
      begin
      Exit;
      end;

   (* ONE COLUMN, NOT ZERO -- the grid will not accept zero. It is empty and
     hidden, so nothing is drawn from it. *)
   lb.ColCount := 1;
   lb.Cells[0, 0] := '';

   (* AND HIDDEN, WHICH IS THE FIX FOR "a horizontal scroll bar for no
     reason".

     NOTHING HAS EVER HIDDEN THIS STRIP. It sat on the main window at all
     times, empty for all but a few hundred milliseconds per callsign, and an
     empty control still paints itself: as a TListBox that was a sunken
     rectangle the width of the strip, which NY4I reported four times as a
     horizontal scroll bar, and after the grid conversion it was a bordered
     cell in the same place. Same defect wearing two widgets.

     WHY WINDOWS NEVER SHOWED IT. There the empty listbox drew in the form's
     own colour with no visible frame, so it was invisible rather than absent.
     GTK draws a themed, recessed widget whether or not it has content.

     THE PROBE THAT FOUND IT RULED THE OBVIOUS ANSWER OUT FIRST:
     TR4WMainForm.HorzScrollBar.IsScrollBarVisible never became True, and no
     child ever extended past the client area -- 0 of 118 on every tick. It
     was never a scroll bar at all. *)
   lb.Visible := False;
   lb.Invalidate;
end;

(* ONE CANDIDATE, TEXT AND ALL.

  IT TAKES THE CALLSIGN NOW. It used to take nothing and add an empty string,
  leaving the text in a global for a paint handler to find -- see
  lstPossibleCallPrepareCanvas for the four defects that followed from a
  control holding no data. *)
function AddPossibleCall(const aCall: string;
                         const aDupe: boolean): integer;
var
   lb: TStringGrid;
begin
   Result := -1;
   lb := PossibleCallListBox;
   if lb = nil then
      begin
      Exit;
      end;

   Result := Length(GPossibleDupe);
   SetLength(GPossibleDupe, Result + 1);
   GPossibleDupe[Result] := aDupe;

   lb.ColCount := Length(GPossibleDupe);
   (* LclText, NOT a plain assignment. A grid cell is the LCL's AnsiString
     holding UTF-8 and this unit's string is UTF-16, so the assignment would
     narrow silently -- which is what the narrowing ceiling exists to keep
     visible. UTF-16 to UTF-8 loses nothing; saying so here is the point. *)
   lb.Cells[Result, 0] := AnsiString(LclText(aCall));
   FitPossibleCallColumn(Result);

   (* SHOWN ONLY WHEN IT HAS SOMETHING TO SHOW -- see ClearPossibleCalls. *)
   lb.Visible := True;
end;

function PossibleCallCount: integer;
begin
   Result := Length(GPossibleDupe);
end;

{ -1 when nothing is selected -- the same value LB_GETCURSEL returned as
  LB_ERR, so callers that test for it are unchanged. }
function SelectedPossibleCall: integer;
var
   lb: TStringGrid;
begin
   Result := -1;
   lb := PossibleCallListBox;
   if (lb = nil) or (Length(GPossibleDupe) = 0) then
      begin
      Exit;
      end;

   (* THE GRID ALWAYS HAS A CURRENT COLUMN and a listbox did not always have a
     current item, so the empty case is answered above rather than by the
     control. Without that, an empty strip would report column 0 as selected
     and a caller would read a callsign out of a list that has none. *)
   Result := lb.Col;
end;

{ CALL THIS AFTER REBUILDING THE LIST, AND IT IS NOT OPTIONAL.

  The rows carry no text -- the model is PossibleCallList and the owner-draw
  reads it by ordinal -- so after a refresh the listbox's OWN content is
  byte-identical to what it held before: the same N empty strings.  Nothing in
  it changed, so nothing invalidates, so OnDrawItem is not called again and the
  operator keeps seeing the PREVIOUS callsigns.  NY4I, 2026-08-24: "scp updated
  the first time but subsequent calls did not change from the prior values."

  THE WIN32 VERSION GOT THIS BY ACCIDENT, which is why the conversion lost it.
  LB_ADDSTRING's lParam was the item DATA and every row got a different value,
  so the items genuinely differed and the control repainted itself.  The note
  on CreateTR4WPossibleCallList -- "the owner-draw never read it either" -- was
  true and beside the point: the DRAW handler ignored that data, but the
  CONTROL did not.

  A control whose data lives outside it has to be told when that data moves.
  One Invalidate per rebuild is cheaper than the item data ever was, and it
  keeps PossibleCallList as the single source of truth. }
procedure PossibleCallsUpdated;
var
   lb: TStringGrid;
begin
   lb := PossibleCallListBox;
   if lb = nil then
      begin
      Exit;
      end;
   lb.Invalidate;
end;

procedure SetPossibleCallFont(const aName: string; const aHeight: integer;
                              const aBold: boolean);
var
   lb: TStringGrid;
begin
   lb := PossibleCallListBox;
   if lb = nil then
      begin
      Exit;
      end;

   lb.ParentFont := False;
   lb.Font.Name := aName;
   lb.Font.Height := -aHeight;
   if aBold then
      begin
      lb.Font.Style := [fsBold];
      end
   else
      begin
      lb.Font.Style := [];
      end;
   FitPossibleCallColumns;
end;

procedure SelectPossibleCall(const aIndex: integer);
var
   lb: TStringGrid;
begin
   lb := PossibleCallListBox;
   if lb = nil then
      begin
      Exit;
      end;

   (* Out of range is not an error here: LB_SETCURSEL simply failed, and the
     arrow-key handlers walk off both ends of the list by design.

     -1 IS DROPPED, and that is a real difference from the listbox. It meant
     "nothing selected", which a grid cannot represent -- there is always a
     current cell. The strip is rebuilt and re-selected from index 0 on every
     keystroke, so the state -1 described never survives a repaint anyway. *)
   if (aIndex >= 0) and (aIndex < Length(GPossibleDupe)) then
      begin
      lb.Col := aIndex;
      end;
end;

(* FREE ONE OF THE DEFERRAL TARGETS (GNoticeArmer, GDeferrer -- created in the
   initialization since issue #132; they were lazy) AT UNIT
   FINALIZATION -- found 2026-10-22 as two unfreed 4-byte blocks in the checked
   unit run, the first time a test (the URC DX one) reached an off-main-thread
   element write.

   ITS QUEUED CALLS GO FIRST. TApplication.Destroy drains the async queue, and it
   runs AFTER this unit's finalization (Forms finalizes later), so a call still
   queued against a freed target would run on freed memory. RemoveAsyncCalls
   unqueues them; a write dropped at shutdown is what the shutting-down branches
   above already do. Once the LCL has stopped the queue (AppDoNotCallAsyncQueue)
   RemoveAsyncCalls raises, and nothing can run any more, so it is skipped. *)
procedure UnqueueAsyncCalls(const aTarget: TObject);
begin
   if (aTarget <> nil)        and
      (Application <> nil)    and
      not (AppDoNotCallAsyncQueue in Application.Flags) then
      begin
      Application.RemoveAsyncCalls(aTarget);
      end;
end;

procedure FreeDeferralTarget(var aTarget: TObject);
begin
   if aTarget = nil then
      begin
      Exit;
      end;
   UnqueueAsyncCalls(aTarget);
   FreeAndNil(aTarget);
end;

initialization
   (* THE SAME REGISTRATION uElementPanel MAKES, AND FOR THE SAME REASON.

     The streaming loader resolves a class by NAME, and it only knows the names
     it has been given: a component with a published field on the form class is
     found through that field's type, and one without has to be registered.
     None of the four controls added to this form in 2026-09 has a field.

     WITHOUT IT THE WHOLE FORM FAILS TO LOAD, at the first TProgressBar, with
     EClassNotFound -- which is how the golden corpus went from 24 passing to
     26 failing in one step. Not "the bars are missing": the main window never
     finishes streaming, so the headless export dies before writing anything. *)
   RegisterClass(TProgressBar);
   (* AND THE TOUR BAR'S FILL (issue 484), for the same reason: shpTourFill has
     no field. Its panel is a TPanel, which the bands' fields already name. *)
   RegisterClass(TShape);

   (* THE OFF-THREAD DETECTOR FOR EVERY TElementPanel, from the moment this unit
     is linked (issue #108).  Injected rather than referenced, so uElementPanel
     stays a leaf the lintlfm checker can link -- see TElementOffThreadReport.
     It used to be assigned in CreateTR4WMainForm, which left it unset for any
     panel streamed another way. *)
   ElementOffThreadReport := @ReportElementOffThread;

   InitCriticalSection(GPendingLock);

   (* THE TWO DEFERRAL TARGETS, CREATED HERE, ON THE MAIN THREAD (issue #132).
     They were created on the first off-main-thread write, with no lock: two
     worker threads arriving together could each create one, and the loser
     leaked -- and GNoticeArmer's held text and queued flag with it. *)
   GNoticeArmer := TNoticeArmer.Create;
   GDeferrer := TEntryDeferrer.Create;

finalization
   DoneCriticalSection(GPendingLock);
   // The overflow de-duplication list -- created on first use, so usually nil.
   FreeAndNil(GOverflowReported);
   // The two deferral targets -- created in the initialization above.
   FreeDeferralTarget(TObject(GNoticeArmer));
   FreeDeferralTarget(TObject(GDeferrer));
   // The activation raiser -- its handler goes before the object does.
   DisarmActivationRaiser;
   // The main scale's observers -- created on the first Add, main thread only.
   FreeAndNil(GMainScaleObservers);

end.
