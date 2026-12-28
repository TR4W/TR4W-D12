unit uDigitalForm;

{$I ..\..\tr4w.inc}

(* THE DIGITAL WINDOW (issue 460, stage 4): what the digital engine received
  and sent, as lines of words, with the calls marked and clickable.

  THE DATA IS IN A TDigitalTokenizer THE FORM OWNS, not in a control.  No LCL
  control holds a line of individually coloured, individually clickable words
  (a TListBox row is one string, a TMemo has one colour), so the pane is a
  plain TPaintBox that draws the tokenizer's lines.  The pbText.Invalidate in
  SyncView is therefore the control being told its source changed -- the one
  case the "no forced Invalidate" rule leaves -- and it is asked only when the
  tokenizer's Version moved.  The whole box is repainted (a TGraphicControl
  has no rectangle invalidate without its parent's handle); OnPaint draws only
  the rows inside the clip rectangle, so a repaint costs the visible rows.

  BINDING.  The engine has ONE text handler (uDigitalEngine.SetDigitalTextHandler,
  kept across an engine change).  It is bound on show and unbound on CLOSE and in
  the destructor -- never on hide, because OnHide fires on a minimise and the
  engine's text read while unbound is gone.  The tokenizer is not cleared on
  show (a show follows every restore).

  DRAWING.  A monospace font, so a token's column is its byte offset and a
  click is hit-tested by arithmetic.  A byte outside printable ASCII is drawn
  as '?' (the canvas reads UTF-8; a raw high byte is not); the token keeps its
  text.  Received lines draw clWindowText on clWindow, sent lines clInfoText on
  clInfoBk; a call is clHighlight and underlined.  A dupe call is drawn in the
  main window's dupe pair (mweQSOB4Status, back and fore) and a call that is
  a new multiplier in its new-multiplier pair (mweNewMultStatus) -- the pairs
  WSJT-X's decodes are coloured with -- still underlined, still clickable.

  THE CONTEST'S RECEIVED EXCHANGE (issue 460, NY4I).  A run of words that is
  the active contest's received exchange (uDigitalText.FindDigitalExchangeRuns
  over the contest's TExchangeShape; only the Field Days state one, so every
  other contest highlights nothing) is drawn in clBtnText on clBtnFace inside a
  clHighlight frame -- never bold, because the click is hit-tested by fixed
  columns.  A plain click on any word of a run takes the whole run
  (uDigitalClick.DigitalClickTakesRun) and REPLACES the exchange field with
  it, so an exchange sent twice is never taken twice; a single word still
  appends.  A right-click may be Enter (HandleTextContextPopup).  The runs are found again at each
  paint and each click, from the same routine, so the highlight and the click
  cannot disagree and nothing is cached.  The shape is read on every show; the
  contest only changes by a restart (File > Open Log), which makes a new
  window.  The QTH test is LOGDUPE.DomesticTableKnowsQTH, main thread only.

  SCROLLING.  The view follows the newest line until the operator scrolls up
  (scroll bar or wheel); scrolled to the bottom again, it follows again.  When
  the ring trims lines off the top while the operator is reading, the top line
  moves up by the number trimmed so the text under his eye stays put.

  DUPES AND NEW MULTIPLIERS.  OnClassifyCall asks LOGEDIT.ClassifyWorkingCall
  (shared with uWSJTX: a dupe wins, a dupe only where the contest marks dupes,
  a multiplier only where it counts any; no grid, so a grid multiplier is
  never found) on the active band and mode, ONCE, when the word becomes a
  call: a QSO logged later or a band change does not re-mark lines already
  drawn.

  Escape stops the engine's transmission (TDigitalEngine.Abort); it does not
  close this window. *)

interface

uses
   Classes, Controls, Forms, Graphics, StdCtrls, ExtCtrls, Menus,
   uDigitalText,
   uDigitalWindowRules,   (* TDigitalTrxState *)
   uExchangeShape;   (* TExchangeShape *)

type
   TfrmDigital = class(TForm)
      lblStatus: TLabel;
      sbLines: TScrollBar;
      pbText: TPaintBox;
      pmDigital: TPopupMenu;
      miRightClickEnter: TMenuItem;
      pnlSend: TPanel;
      btnTrx: TButton;
      btnClearRx: TButton;
      btnSend: TButton;
      edSend: TEdit;
      procedure HandleCreate(Sender: TObject);
      procedure HandleTrxClick(Sender: TObject);
      procedure HandleClearRxClick(Sender: TObject);
      procedure HandleSendClick(Sender: TObject);
      procedure HandleSendKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
      procedure HandleMenuPopup(Sender: TObject);
      procedure HandleSetupClick(Sender: TObject);
      procedure HandleStatusTick(Sender: TObject);
      procedure HandleRightClickEnterClick(Sender: TObject);
      procedure HandleTextContextPopup(Sender: TObject; MousePos: TPoint;
                                       var Handled: boolean);
      procedure HandleShow(Sender: TObject);
      procedure HandleClose(Sender: TObject; var CloseAction: TCloseAction);
      procedure HandleKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
      procedure HandleMouseWheel(Sender: TObject; Shift: TShiftState;
                                 WheelDelta: integer; MousePos: TPoint;
                                 var Handled: boolean);
      procedure HandleResize(Sender: TObject);
      procedure HandleScroll(Sender: TObject);
      procedure HandleTextMouseDown(Sender: TObject; Button: TMouseButton;
                                    Shift: TShiftState; X, Y: integer);
      procedure HandleTextPaint(Sender: TObject);
   private
      FTokens:       TDigitalTokenizer;
      FBound:        boolean;    (* our handler is the engine's text handler *)
      FTopLine:      integer;    (* the tokenizer line drawn in the first row *)
      FFollow:       boolean;    (* the view follows the newest line *)
      FSeenTrimmed:  integer;    (* TrimmedCount at the last SyncView *)
      FDrawnVersion: integer;    (* the tokenizer Version the box last drew *)
      FSettingBar:   boolean;    (* sbLines is being set by code, not dragged *)
      FShape:        TExchangeShape;   (* the active contest's received exchange *)
      FTrxState:     TDigitalTrxState; (* what the RX / TX button shows *)
      FAskToEnable:  boolean;          (* an operator open, not a layout restore *)
      FStatusTimer:  TTimer;           (* the engine's link status, once a second *)
      FSetupItem:    TMenuItem;        (* the program's setup window; engine-gated *)
      FLastLinkStatus: string;         (* what the status line last showed from the engine *)
      procedure ApplyFontScale;
      procedure ShowTrx;
      procedure SendTyped;
      procedure OfferToEnableDigitalMode(aData: PtrInt);
      procedure TellForeignMmtty(aData: PtrInt);
      procedure BindEngine;
      procedure ReadExchangeShape;
      procedure LineRuns(aLine: TDigitalLine; out aFirst, aLast: TDigitalRunBounds);
      procedure UnbindEngine;
      procedure HandleText(const aText: AnsiString; aIsTx: boolean);
      function  ClassifyCall(const aCall: AnsiString): TDigitalCallClass;
      procedure CallClassColors(aClass: TDigitalCallClass; out aBack, aFore: TColor);
      function  RowHeight: integer;
      function  CharWidth: integer;
      function  VisibleRows: integer;
      function  MaxTopLine: integer;
      procedure SyncView;
      procedure UpdateScrollBar;
      function  TokenAt(aX, aY: integer; out aLine: TDigitalLine;
                        out aIndex: integer): TDigitalToken;
   public
      destructor Destroy; override;
      (* The tokenizer the window draws.  For tests. *)
      property Tokens: TDigitalTokenizer read FTokens;
      (* The send line.  uEditingKeys keeps Enter for it. *)
      property SendEdit: TEdit read edSend;
      (* True when an operator opened the window (OpenTR4WWindow), so the
        enable-Digital-mode question may be asked; False for a restore at start-up. *)
      property AskToEnable: boolean read FAskToEnable write FAskToEnable;
   end;

var
   TR4WDigitalForm: TfrmDigital = nil;

procedure CreateTR4WDigitalWindow;

implementation

{$R *.lfm}

uses
   SysUtils, Math, LCLType,
   VC,                 (* tw_DIGITALWINDOW_INDEX, CallString *)
   uDrawnColors,       (* DrawnElement, DrawnInk -- light or dark, issue 408 *)
   MainUnit, uAppLogger,           (* CloseTR4WWindow, FrmSetFocus *)
   LogWind,            (* ActiveBand, ActiveMode *)
   LogEdit,            (* VisibleLog *)
   uAppStrings,
   uSettingsModel,     (* Settings.Digital.SelectedEngine *)
   uDigitalEngine,     (* SetDigitalTextHandler, ActiveDigitalEngine *)
   uDigitalProgram,    (* DigitalEngineIsFldigi *)
   uDigitalClick,      (* ApplyDigitalClick, DigitalCallForCallWindow *)
   uPlatformFonts,     (* MonospaceFontName *)
   PostUnit,           (* Contest -- the active contest's handle *)
   uContestFactory,    (* ActiveContest *)
   uContestBase,       (* ContestDescribeReceivedExchangeShape *)
   LOGDUPE,            (* DomesticTableKnowsQTH *)
   uMainThread,        (* RunOnMainThread *)
   uMainWindowProc,    (* DispatchCommandId -- the one command dispatch *)
   uRadioConfigApply,  (* ToggleAndStoreCommand -- a toggle here is SAVED *)
   Dialogs,            (* QuestionDlg *)
   utils_text,         (* LclText *)
   uFontScale,         (* ScaledFontSize -- the telnet window's rule *)
   uDigitalProgramLaunch, (* LaunchDigitalProgram, StopDigitalProgramIfOwned *)
   uLCLFormHelpers;    (* LeaveFormUnowned, TextHeightInFont, TextWidthInFont *)

const
   TEXT_LEFT_PAD = 2;
   (* THE FONT FOLLOWS THE WINDOW WIDTH, as the telnet window's does: the text is
     sized so DIGITAL_COLUMNS characters fill the pane, between the two limits. *)
   DIGITAL_DESIGN_FONT = 10;
   DIGITAL_COLUMNS     = 64;
   DIGITAL_MIN_FONT    = 8;
   DIGITAL_MAX_FONT    = 28;
   DIGITAL_STATUS_TICK_MS = 1000;
   (* The setting the question turns on, by command name. *)
   DIGITAL_MODE_ENABLE = 'DIGITAL MODE ENABLE';
   WHEEL_LINES   = 3;
   (* The setting's command name: the menu item toggles it by name. *)
   DIGITAL_RIGHT_CLICK_SENDS_ENTER = 'DIGITAL RIGHT CLICK SENDS ENTER';

(* The bytes as the canvas may draw them: printable ASCII kept, anything else
  '?'.  One byte in, one byte out, so the column arithmetic holds. *)
function PrintableText(const aText: AnsiString): AnsiString;
var
   i: integer;
begin
   Result := aText;
   for i := 1 to Length(Result) do
      begin
      if (Result[i] < #32) or (Result[i] > #126) then
         begin
         Result[i] := '?';
         end;
      end;
end;

destructor TfrmDigital.Destroy;
begin
   Application.RemoveAsyncCalls(Self);
   UnbindEngine;
   if TR4WDigitalForm = Self then
      begin
      TR4WDigitalForm := nil;
      end;
   FTokens.Free;
   FTokens := nil;
   FShape.Free;
   FShape := nil;
   inherited Destroy;
end;

procedure TfrmDigital.HandleCreate(Sender: TObject);
begin
   Caption := SDigitalWindowTitle;
   lblStatus.Caption := SDigitalClickHint;
   miRightClickEnter.Caption := SDigitalRightClickEnter;
   btnSend.Caption := SDigitalSendCaption;
   btnClearRx.Caption := SDigitalClearRxCaption;
   FTrxState := dtsRx;
   ShowTrx;
   pbText.Font.Name := MonospaceFontName;
   (* Made in code: the .lfm is left alone. *)
   FStatusTimer := TTimer.Create(Self);
   FStatusTimer.Enabled := False;
   FStatusTimer.Interval := DIGITAL_STATUS_TICK_MS;
   FStatusTimer.OnTimer := HandleStatusTick;
   FSetupItem := TMenuItem.Create(pmDigital);
   FSetupItem.Caption := SDigitalSetupCaption;
   FSetupItem.OnClick := HandleSetupClick;
   pmDigital.Items.Add(FSetupItem);
   FTokens := TDigitalTokenizer.Create;
   FTokens.OnClassifyCall := ClassifyCall;
   FShape := TExchangeShape.Create;
   FFollow := True;
   FTopLine := 0;
   FSeenTrimmed := 0;
   FDrawnVersion := -1;
end;

procedure TfrmDigital.HandleShow(Sender: TObject);
var
   launch: TDigitalLaunch;
begin
   (* MMTTY's text reaches this window too (uMmttyLink receives its window
     message, uMmttyEngine's text hook delivers it), so the status line no
     longer says "fldigi only" (SDigitalNotFldigi is unused now). *)
   lblStatus.Caption := SDigitalClickHint;
   FLastLinkStatus := '';
   ReadExchangeShape;
   BindEngine;
   ApplyFontScale;
   SyncView;

   (* THE DIGITAL PROGRAM, WHEN THE WINDOW OPENS (NY4I, 2026-12-14): started if
     it is not already running; stopped at close or exit only if TR4W started
     it (uDigitalProgramLaunch decides and logs).  No path set: say so here. *)
   launch := LaunchDigitalProgram;
   if Trim(Settings.Digital.ProgramPath) = '' then
      begin
      lblStatus.Caption := SDigitalNoProgramPath;
      end
   else if launch = dlForeignMmttyRunning then
      begin
      (* An MMTTY the operator started is up and cannot be linked: say so on the
        status line (the link timer stays off, it would only say 'waiting') and
        once in a message, from a queued call as the question below is. *)
      FStatusTimer.Enabled := False;
      lblStatus.Caption := SDigitalMmttyForeignRunning;
      Application.QueueAsyncCall(TellForeignMmtty, 0);
      end
   else
      begin
      (* The engine's own words about the link (not linked, sound lost, input
        too loud, bytes waiting), once a second, only for an engine that
        declares it. *)
      FStatusTimer.Enabled := True;
      end;

   (* ASKED FROM A QUEUED CALL, not inside OnShow: a modal question while the
     window is being shown would run inside the form's own show.  Only for an
     operator's open (AskToEnable), never a layout restore at start-up. *)
   if FAskToEnable then
      begin
      FAskToEnable := False;
      if DigitalEnablePromptNeeded(Settings.Contest.DigitalModeEnable) then
         begin
         Application.QueueAsyncCall(OfferToEnableDigitalMode, 0);
         end;
      end;
end;

procedure TfrmDigital.TellForeignMmtty(aData: PtrInt);
begin
   ShowMessage(LclText(SDigitalMmttyForeignRunning));
end;

procedure TfrmDigital.OfferToEnableDigitalMode(aData: PtrInt);
begin
   if not DigitalEnablePromptNeeded(Settings.Contest.DigitalModeEnable) then
      begin
      Exit;
      end;
   if QuestionDlg('TR4W', LclText(SDigitalEnableNowQuestion), mtConfirmation,
                  [mrYes, 'IsDefault', mrNo], 0) = mrYes then
      begin
      (* The settings door runs the setter and saves, as Preferences does. *)
      if ToggleAndStoreCommand(DIGITAL_MODE_ENABLE) then
         begin
         logger.Info('[Digital] DIGITAL MODE ENABLE turned on from the Digital window');
         end
      else
         begin
         logger.Warn('[Digital] DIGITAL MODE ENABLE could not be turned on from the Digital window');
         end;
      end
   else
      begin
      logger.Info('[Digital] the operator kept DIGITAL MODE ENABLE off');
      end;
end;

(* The text size that fills the pane with DIGITAL_COLUMNS characters, clamped
  (the telnet window's arithmetic: uFontScale.ScaledFontSize).  The row height,
  the character width and so the scroll bar follow because they all read
  pbText.Font. *)
procedure TfrmDigital.ApplyFontScale;
var
   avail:    integer;
   designed: integer;
   size:     integer;
begin
   avail := pbText.ClientWidth - 2 * TEXT_LEFT_PAD;
   if avail < 1 then
      begin
      Exit;
      end;
   pbText.Font.Size := DIGITAL_DESIGN_FONT;
   designed := TextWidthInFont(pbText.Font, StringOfChar('0', DIGITAL_COLUMNS));
   size := ScaledFontSize(DIGITAL_DESIGN_FONT, avail, designed,
                          DIGITAL_MIN_FONT, DIGITAL_MAX_FONT);
   if pbText.Font.Size <> size then
      begin
      pbText.Font.Size := size;
      end;
   (* No sideways scrolling: new text wraps at what the pane holds. *)
   if FTokens <> nil then
      begin
      FTokens.LineWrap := avail div CharWidth;
      end;
end;

(* The RX / TX button shows what the window last asked for, corrected by the
  direction of the text the engine delivers (HandleText) and reset by Escape. *)
procedure TfrmDigital.ShowTrx;
begin
   if FTrxState = dtsTx then
      begin
      btnTrx.Caption := SDigitalTxCaption;
      end
   else
      begin
      btnTrx.Caption := SDigitalRxCaption;
      end;
end;

procedure TfrmDigital.HandleTrxClick(Sender: TObject);
var
   engine: TDigitalEngine;
   wanted: TDigitalTrxState;
begin
   engine := ActiveDigitalEngine;
   wanted := DigitalTrxToggled(FTrxState);
   if (engine <> nil) and engine.RequestTransmit(wanted = dtsTx) then
      begin
      FTrxState := wanted;
      ShowTrx;
      lblStatus.Caption := SDigitalClickHint;
      end
   else
      begin
      lblStatus.Caption := SDigitalTrxRefused;
      end;
end;

procedure TfrmDigital.HandleClearRxClick(Sender: TObject);
begin
   FTokens.Clear;
   FTopLine := 0;
   FFollow := True;
   FSeenTrimmed := FTokens.TrimmedCount;   (* Clear leaves the trim counter alone *)
   FDrawnVersion := -1;
   SyncView;
   pbText.Invalidate;
end;

(* Enter in the send line sends it (uEditingKeys keeps Enter from the main
  window's logging command while this edit has the focus). *)
procedure TfrmDigital.HandleSendKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
begin
   if Key = VK_RETURN then
      begin
      Key := 0;
      SendTyped;
      end;
end;

procedure TfrmDigital.HandleSendClick(Sender: TObject);
begin
   SendTyped;
end;

(* A FREE-FORM LINE goes through the engine's own SendText / EndMessage -- the
  path the F-key digital messages use (LogCW) -- as typed (uDigitalWindowRules.
  DigitalFreeFormFrame).  Refused, with the reason on the status line, when
  Digital mode is not enabled or no engine is linked. *)
procedure TfrmDigital.SendTyped;
var
   engine: TDigitalEngine;
begin
   engine := ActiveDigitalEngine;
   case DigitalFreeFormRefusal(Settings.Contest.DigitalModeEnable,
                               (engine <> nil) and engine.IsLinked,
                               string(edSend.Text)) of
      dfrModeOff:
         begin
         lblStatus.Caption := SDigitalSendRefusedModeOff;
         Exit;
         end;
      dfrNoEngine:
         begin
         lblStatus.Caption := SDigitalSendRefusedNoEngine;
         Exit;
         end;
      dfrEmpty:
         begin
         Exit;
         end;
   end;
   engine.SendText(DigitalFreeFormFrame(string(edSend.Text)));
   engine.EndMessage;
   edSend.Clear;
   lblStatus.Caption := SDigitalClickHint;
end;

procedure TfrmDigital.ReadExchangeShape;
begin
   ContestDescribeReceivedExchangeShape(ActiveContest(Contest), FShape);
end;

procedure TfrmDigital.LineRuns(aLine: TDigitalLine; out aFirst, aLast: TDigitalRunBounds);
begin
   FindDigitalExchangeRuns(aLine, FShape, @DomesticTableKnowsQTH, FTokens.OpenWord,
                           aFirst, aLast);
end;

procedure TfrmDigital.HandleClose(Sender: TObject; var CloseAction: TCloseAction);
begin
   CloseAction := caHide;
   FStatusTimer.Enabled := False;
   UnbindEngine;
   CloseTR4WWindow(tw_DIGITALWINDOW_INDEX);
   (* The digital program comes down only if TR4W started it (politely first,
     then terminated after a short wait on an LCL timer -- never a sleep). *)
   StopDigitalProgramIfOwned(False);
end;

procedure TfrmDigital.HandleKeyDown(Sender: TObject; var Key: word; Shift: TShiftState);
var
   engine: TDigitalEngine;
begin
   if Key = VK_ESCAPE then
      begin
      Key := 0;
      engine := ActiveDigitalEngine;
      if engine <> nil then
         begin
         engine.Abort;
         end;
      FTrxState := dtsRx;
      ShowTrx;
      Exit;
      end;
   (* Ctrl+= resends the last Digital message, as in CW (issue #463): the main
     window's own routine, so the two cannot drift.  187 is VK_OEM_PLUS. *)
   if (Key = 187) and (ssCtrl in Shift) and (ActiveMode = Digital) then
      begin
      Key := 0;
      RepeatLastCWMessage;
      end;
end;

procedure TfrmDigital.HandleMouseWheel(Sender: TObject; Shift: TShiftState;
                                       WheelDelta: integer; MousePos: TPoint;
                                       var Handled: boolean);
var
   steps: integer;
begin
   Handled := True;
   steps := WheelDelta div 120;
   if steps = 0 then
      begin
      steps := Sign(WheelDelta);
      end;
   FTopLine := EnsureRange(FTopLine - steps * WHEEL_LINES, 0, MaxTopLine);
   FFollow := FTopLine >= MaxTopLine;
   UpdateScrollBar;
   pbText.Invalidate;
end;

procedure TfrmDigital.HandleResize(Sender: TObject);
begin
   if FTokens = nil then
      begin
      Exit;
      end;
   ApplyFontScale;
   SyncView;
end;

procedure TfrmDigital.HandleScroll(Sender: TObject);
begin
   if FSettingBar then
      begin
      Exit;
      end;
   FTopLine := EnsureRange(sbLines.Position, 0, MaxTopLine);
   FFollow := FTopLine >= MaxTopLine;
   pbText.Invalidate;
end;

procedure TfrmDigital.HandleTextMouseDown(Sender: TObject; Button: TMouseButton;
                                          Shift: TShiftState; X, Y: integer);
var
   token:   TDigitalToken;
   line:    TDigitalLine;
   index:   integer;
   first:   TDigitalRunBounds;
   last:    TDigitalRunBounds;
   runText: AnsiString;
begin
   if Button <> mbLeft then
      begin
      Exit;
      end;
   token := TokenAt(X, Y, line, index);
   runText := '';
   if token <> nil then
      begin
      LineRuns(line, first, last);
      if (index < Length(first)) and (first[index] >= 0) then
         begin
         runText := DigitalRunText(line, first[index], last[index]);
         end;
      end;
   if ApplyDigitalClick(token, ssCtrl in Shift, runText) <> dcaNone then
      begin
      (* The operator's next key belongs to the entry fields. *)
      FrmSetFocus;
      end;
end;

(* THE RIGHT-CLICK (issue 460, 2026-12-13).  pbText.PopupMenu is the window's
  menu, and the LCL raises OnContextPopup before it shows it.  With DIGITAL
  RIGHT CLICK SENDS ENTER on and neither Shift nor Ctrl held, the click is
  Enter instead: Handled stops the menu.  Shift or Ctrl always lets the menu
  open, because the menu is where the option is turned off again.  A
  keyboard-raised context menu (MousePos.X < 0) is never Enter.

  ENTER IS THE MAIN WINDOW'S OWN ENTER, NOT A COPY.  The keyboard path is
  uAppInputHooks.KeyDownBefore -> RunOnMainThread(DispatchCommandId,
  tr4w_accelerator_vkreturn) -> MainUnit.ProcessMenu -> ProcessReturn.  This
  hands the same id to the same dispatch, deferred the same way (a modal
  dialog that logging opens must not run inside the mouse event), after
  giving the main window the focus so the entry field the operator was in is
  the active control again.  ProcessReturn reads ActiveMainWindow, which the
  entry fields' OnEnter, the log grid's OnEnter and Ctrl+cursor-in-telnet set
  and which nothing resets when another window is activated, so the Digital
  window taking the click leaves it as it was; ProcessReturn also asks
  Screen.ActiveControl for the band map and the console. *)
procedure TfrmDigital.HandleTextContextPopup(Sender: TObject; MousePos: TPoint;
                                             var Handled: boolean);
begin
   if MousePos.X < 0 then
      begin
      Exit;
      end;
   if DigitalRightClickSendsEnter(Settings.Digital.RightClickSendsEnter,
                                  GetKeyShiftState) then
      begin
      Handled := True;
      FrmSetFocus;
      RunOnMainThread(DispatchCommandId, tr4w_accelerator_vkreturn);
      end;
end;

(* The tick shows the setting itself, read each time the menu opens. *)
procedure TfrmDigital.HandleMenuPopup(Sender: TObject);
var
   engine: TDigitalEngine;
begin
   miRightClickEnter.Checked := Settings.Digital.RightClickSendsEnter;
   (* The program's own setup window, only for an engine that declares one. *)
   engine := ActiveDigitalEngine;
   FSetupItem.Visible := (engine <> nil) and engine.HasCapability(decSetup);
end;

procedure TfrmDigital.HandleSetupClick(Sender: TObject);
var
   engine: TDigitalEngine;
begin
   engine := ActiveDigitalEngine;
   if (engine <> nil) and engine.HasCapability(decSetup) then
      begin
      if not engine.ShowSetup then
         begin
         lblStatus.Caption := SDigitalTrxRefused;
         end;
      end;
end;

(* What the engine says about its link, shown when it CHANGES -- a message the
  window put on the status line (a refusal) is not overwritten by the same
  words every second. *)
procedure TfrmDigital.HandleStatusTick(Sender: TObject);
var
   engine: TDigitalEngine;
   text: string;
begin
   engine := ActiveDigitalEngine;
   if (engine = nil) or not engine.HasCapability(decLinkStatus) then
      begin
      Exit;
      end;
   text := engine.LinkStatusText;
   if text = FLastLinkStatus then
      begin
      Exit;
      end;
   FLastLinkStatus := text;
   if text <> '' then
      begin
      lblStatus.Caption := LclText(text);
      end
   else
      begin
      lblStatus.Caption := SDigitalClickHint;
      end;
end;

(* Toggled through the settings door, so it is saved (tr4w.json). *)
procedure TfrmDigital.HandleRightClickEnterClick(Sender: TObject);
begin
   ToggleAndStoreCommand(DIGITAL_RIGHT_CLICK_SENDS_ENTER);
end;

procedure TfrmDigital.HandleTextPaint(Sender: TObject);
var
   cnv:       TCanvas;
   rowH:      integer;
   charW:     integer;
   row:       integer;
   lineIndex: integer;
   line:      TDigitalLine;
   token:     TDigitalToken;
   i:         integer;
   x:         integer;
   y:         integer;
   text:      AnsiString;
   back:      TColor;
   fore:      TColor;
   clip:      TRect;
   first:     TDigitalRunBounds;
   last:      TDigitalRunBounds;
   inRun:     boolean;
   runChars:  integer;
   k:         integer;
   callBack:  Graphics.TColor;   (* VC has its own tcolor *)
   callFore:  Graphics.TColor;
begin
   cnv := pbText.Canvas;
   cnv.Font := pbText.Font;
   rowH := RowHeight;
   charW := CharWidth;
   clip := cnv.ClipRect;

   cnv.Brush.Style := bsSolid;
   cnv.Brush.Color := clWindow;
   cnv.FillRect(clip);

   row := 0;
   lineIndex := FTopLine;
   while lineIndex < FTokens.LineCount do
      begin
      y := row * rowH;
      if y >= pbText.ClientHeight then
         begin
         Break;
         end;
      if (y + rowH > clip.Top) and (y < clip.Bottom) then
         begin
         line := FTokens.Line[lineIndex];
         if line.IsTx then
            begin
            back := clInfoBk;
            fore := clInfoText;
            cnv.Brush.Style := bsSolid;
            cnv.Brush.Color := back;
            cnv.FillRect(Rect(0, y, pbText.ClientWidth, y + rowH));
            end
         else
            begin
            fore := clWindowText;
            end;
         LineRuns(line, first, last);
         cnv.Brush.Style := bsClear;
         x := TEXT_LEFT_PAD;
         for i := 0 to line.TokenCount - 1 do
            begin
            token := line.Tokens[i];
            text := PrintableText(token.Text);
            inRun := first[i] >= 0;
            if inRun and (first[i] = i) then
               begin
               (* The run's box, behind its words: drawn at its first token,
                  as wide as its tokens (the spaces between included). *)
               runChars := 0;
               for k := i to last[i] do
                  begin
                  runChars := runChars + Length(line.Tokens[k].Text);
                  end;
               cnv.Brush.Style := bsSolid;
               cnv.Brush.Color := clBtnFace;
               cnv.Pen.Style := psSolid;
               cnv.Pen.Width := 1;
               cnv.Pen.Color := clHighlight;
               cnv.Rectangle(x - 1, y, x + runChars * charW + 1, y + rowH);
               cnv.Brush.Style := bsClear;
               end;
            if token.Kind = dtkCall then
               begin
               if token.CallClass = dccNone then
                  begin
                  cnv.Font.Color := DrawnInk(trHighlight);
                  end
               else
                  begin
                  (* The main window's own pair, back and fore together, so
                    the call reads on an RX, TX or run background alike. *)
                  CallClassColors(token.CallClass, callBack, callFore);
                  cnv.Brush.Style := bsSolid;
                  cnv.Brush.Color := callBack;
                  cnv.FillRect(Rect(x, y, x + Length(text) * charW, y + rowH));
                  cnv.Brush.Style := bsClear;
                  cnv.Font.Color := callFore;
                  end;
               (* Every call stays clickable, a dupe included (NY4I). *)
               cnv.Font.Style := [fsUnderline];
               end
            else
               begin
               if inRun then
                  begin
                  cnv.Font.Color := clBtnText;
                  end
               else
                  begin
                  cnv.Font.Color := fore;
                  end;
               cnv.Font.Style := [];
               end;
            if token.Kind <> dtkSpace then
               begin
               cnv.TextOut(x, y + 1, text);
               end;
            x := x + Length(text) * charW;
            end;
         end;
      Inc(row);
      Inc(lineIndex);
      end;
   FDrawnVersion := FTokens.Version;
end;

procedure TfrmDigital.BindEngine;
begin
   if not FBound then
      begin
      SetDigitalTextHandler(HandleText);
      FBound := True;
      end;
end;

procedure TfrmDigital.UnbindEngine;
begin
   if FBound then
      begin
      SetDigitalTextHandler(nil);
      FBound := False;
      end;
end;

procedure TfrmDigital.HandleText(const aText: AnsiString; aIsTx: boolean);
begin
   if FTokens = nil then
      begin
      Exit;
      end;
   FTokens.Feed(aText, aIsTx);
   (* Text tagged as transmitted or received tells what the program is doing,
     so the RX / TX button follows it (the engine reports, DigitalTrxShown). *)
   FTrxState := DigitalTrxShown(True, aIsTx, FTrxState);
   ShowTrx;
   SyncView;
end;

(* LOGEDIT.ClassifyWorkingCall, the WSJT-X decode colouring's own rule: a
  dupe wins, only where the contest marks dupes; else a new multiplier where
  the contest counts any.  No grid here, so a grid multiplier is never
  found.  Main thread: the engine fires its text handler there. *)
function TfrmDigital.ClassifyCall(const aCall: AnsiString): TDigitalCallClass;
var
   upper: AnsiString;
   call:  CallString;
begin
   Result := dccNone;
   if VisibleLog = nil then
      begin
      Exit;
      end;
   if not DigitalCallForCallWindow(aCall, upper) then
      begin
      Exit;
      end;
   (* Your own call is never a dupe or a multiplier (it also appears in every
     'W4TA de X' and on every sent line); WSJT-X only ever classifies the
     station calling CQ. *)
   if string(upper) = string(Settings.My.Call) then
      begin
      Exit;
      end;
   call := CallString(upper);
   case ClassifyWorkingCall(call, ActiveBand, ActiveMode, '') of
      cwcDupe:
         begin
         Result := dccDupe;
         end;
      cwcNewMult, cwcNewDomesticMult:
         begin
         Result := dccNewMult;
         end;
      else
         begin
         Result := dccNone;
         end;
   end;
end;

(* The main window's dupe and new-multiplier status pairs (mweQSOB4Status,
  mweNewMultStatus) -- the pairs uProgramMain hands WSJT-X for its decode
  colouring, read at each paint so a Preferences change shows at once. *)
procedure TfrmDigital.CallClassColors(aClass: TDigitalCallClass;
                                      out aBack, aFore: Graphics.TColor);
var
   element: TMainWindowElement;
begin
   if aClass = dccDupe then
      begin
      element := mweQSOB4Status;
      end
   else
      begin
      element := mweNewMultStatus;
      end;
   DrawnElement(element, aBack, aFore);
end;

function TfrmDigital.RowHeight: integer;
begin
   Result := Max(1, TextHeightInFont(pbText.Font, 'Wg') + 2);
end;

function TfrmDigital.CharWidth: integer;
begin
   Result := Max(1, TextWidthInFont(pbText.Font, 'W'));
end;

function TfrmDigital.VisibleRows: integer;
begin
   Result := Max(1, pbText.ClientHeight div RowHeight);
end;

function TfrmDigital.MaxTopLine: integer;
begin
   Result := Max(0, FTokens.LineCount - VisibleRows);
end;

(* Bring the view in line with the tokenizer: keep the reader's place across
  a trim, follow the newest line when following, and repaint when the text
  changed. *)
procedure TfrmDigital.SyncView;
var
   trimmed: integer;
begin
   trimmed := FTokens.TrimmedCount - FSeenTrimmed;
   FSeenTrimmed := FTokens.TrimmedCount;
   if FFollow then
      begin
      FTopLine := MaxTopLine;
      end
   else
      begin
      FTopLine := EnsureRange(FTopLine - trimmed, 0, MaxTopLine);
      end;
   UpdateScrollBar;
   if FTokens.Version <> FDrawnVersion then
      begin
      pbText.Invalidate;
      end;
end;

procedure TfrmDigital.UpdateScrollBar;
var
   rows: integer;
begin
   rows := VisibleRows;
   FSettingBar := True;
   try
      sbLines.Min := 0;
      sbLines.Max := Max(0, FTokens.LineCount - 1);
      sbLines.PageSize := Min(rows, sbLines.Max + 1);
      sbLines.LargeChange := Max(1, rows);
      sbLines.Position := FTopLine;
   finally
      FSettingBar := False;
   end;
end;

(* The token under (aX, aY), its line and its index in that line; nil, nil
  and -1 for none. *)
function TfrmDigital.TokenAt(aX, aY: integer; out aLine: TDigitalLine;
                             out aIndex: integer): TDigitalToken;
var
   lineIndex: integer;
   column:    integer;
   start:     integer;
   i:         integer;
   line:      TDigitalLine;
   token:     TDigitalToken;
begin
   Result := nil;
   aLine := nil;
   aIndex := -1;
   if (aX < TEXT_LEFT_PAD) or (aY < 0) then
      begin
      Exit;
      end;
   lineIndex := FTopLine + aY div RowHeight;
   if lineIndex >= FTokens.LineCount then
      begin
      Exit;
      end;
   column := (aX - TEXT_LEFT_PAD) div CharWidth;
   line := FTokens.Line[lineIndex];
   start := 0;
   for i := 0 to line.TokenCount - 1 do
      begin
      token := line.Tokens[i];
      if column < start + Length(token.Text) then
         begin
         Result := token;
         aLine := line;
         aIndex := i;
         Exit;
         end;
      start := start + Length(token.Text);
      end;
end;

procedure CreateTR4WDigitalWindow;
begin
   if TR4WDigitalForm = nil then
      begin
      TR4WDigitalForm := TfrmDigital.Create(Application);
      LeaveFormUnowned(TR4WDigitalForm);
      end;
end;

end.
