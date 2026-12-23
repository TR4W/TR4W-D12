unit uTestSetupWizardForm;

(* THE SETUP WIZARD'S WINDOW, STREAMED FROM ITS .lfm AND DRIVEN.

  uTestSetupWizard pins the rules; this pins that the window follows them --
  that the .lfm wires the checklist and Next, that the plan the checklist
  makes is the order the pages appear in, and that the button reads "Create
  configuration" exactly on the page before the result.

  NEVER PRESSES "Create configuration": that writes the settings file.  And
  never leaves a page that would ask a question in a modal box (an empty
  callsign, a ticked radio with nothing set up) -- a modal in a test run is
  a hang. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework,
   uSetupWizardForm;

type
   TSetupWizardFormTests = class(TTestCase)
   private
      function NewForm: TfrmSetupWizard;
   protected
      procedure TestStartsOnStation;
      procedure TestNothingTickedCommitsFromTheChecklist;
      procedure TestTickedPagesFollowTheCanonicalOrder;
      procedure TestUntickingRemovesThePage;
      procedure TestShowsOffScreen;
      procedure TestACallbookReplyFillsOnlyTheStationPage;
      (* Issue 334. *)
      procedure TestNewItemsAreUntickedAndInOrder;
      procedure TestLoggerPageHostsTheEditor;
      procedure TestShownLoggerPageFitsItsNote;
      procedure TestRotatorPageAsksTheDriver;
      procedure TestWSJTXPageShowsWhatIsStored;
      procedure TestShownWSJTXPageFitsItsNotes;
      procedure TestCloseDecision;
      procedure TestCloseAsksOnlyAfterAChange;
      procedure TestTheCQZoneIsNotTheContests;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uSearchBox,
   SysUtils,
   Controls,             (* TControl *)
   Forms,
   ExtCtrls,             (* TPanel -- the hosted editor's content *)
   uCallbookBase,        (* TCallbookRecord -- a reply, handed in by hand *)
   uAppStrings,
   uSettingsModel,       (* Settings.Wsjtx -- what the WSJT-X page must show *)
   uRotatorRegistry,     (* RegisteredCount *)
   uLCLFormHelpers,      (* SelectByTag *)
   uExternalLoggersForm, (* TExternalLoggersForm -- the editor the page hosts *)
   uctydat,              (* CTY.ctyZoneMode, the shipped country file *)
   VC,                   (* ZoneModeType *)
   uTestShowOffScreen;   (* ShowOffScreen *)

function TSetupWizardFormTests.NewForm: TfrmSetupWizard;
begin
   (* The widget set must be initialised before a control needs a window --
     the New Contest form tests' rule. *)
   if Application <> nil then
      begin
      Application.Initialize;
      end;
   Result := TfrmSetupWizard.Create(nil);
   Result.edtCall.Text := 'W1AW';
end;

var
   GAsked: integer = 0;
   GAnswerDiscard: boolean = False;

function StubDiscard(const aTitle: TCaption): boolean;
begin
   Inc(GAsked);
   Result := GAnswerDiscard;
end;

procedure TSetupWizardFormTests.TestCloseDecision;
begin
   BeginTest('TestCloseDecision');
   GAsked := 0;
   GAnswerDiscard := False;
   CheckTrue(SetupWizardMayClose(False, False, False, False, 'x'), 'untouched closes');
   CheckTrue(SetupWizardMayClose(False, True, True, False, 'x'), 'created closes');
   CheckTrue(SetupWizardMayClose(False, False, True, True, 'x'), 'nobody to ask closes');
   CheckFalse(SetupWizardMayClose(True, False, False, False, 'x'), 'a download keeps it open');
   CheckEquals(0, GAsked, 'none of those asked');
   CheckFalse(SetupWizardMayClose(False, False, True, False, 'x'), 'Keep going stays');
   GAnswerDiscard := True;
   CheckTrue(SetupWizardMayClose(False, False, True, False, 'x'), 'Discard closes');
   CheckEquals(2, GAsked, 'asked each time');
end;

procedure TSetupWizardFormTests.TestCloseAsksOnlyAfterAChange;
var
   frm: TfrmSetupWizard;
   canClose: boolean;
begin
   BeginTest('TestCloseAsksOnlyAfterAChange');
   if Application <> nil then
      begin
      Application.Initialize;
      end;
   GAnswerDiscard := False;
   frm := TfrmSetupWizard.Create(nil);
   try
      GAsked := 0;
      canClose := False;
      frm.OnCloseQuery(frm, canClose);
      CheckTrue(canClose, 'an untouched wizard closes');
      CheckEquals(0, GAsked, 'without a question');
      frm.edtCall.Text := 'ZZ9ZZ';
      frm.OnCloseQuery(frm, canClose);
      CheckFalse(canClose, 'a typed callsign is asked about');
      CheckEquals(1, GAsked, 'once');
   finally
      frm.Free;
   end;
end;

procedure TSetupWizardFormTests.TestStartsOnStation;
var
   frm: TfrmSetupWizard;
begin
   BeginTest('TestStartsOnStation');
   frm := NewForm;
   try
      Check(frm.pgPages.ActivePage = frm.tsStation, 'opens on the Station page');
      CheckFalse(frm.btnBack.Enabled, 'nothing to go back to');
      CheckEquals(string(SWizNext), string(frm.btnNext.Caption), 'Next, not Create');
      CheckEquals('Step 1 of 3', string(frm.lblStep.Caption),
                  'Station, checklist and the result');
      CheckFalse(frm.pgPages.ShowTabs, 'the page control shows no tabs');
   finally
      frm.Free;
   end;
end;

procedure TSetupWizardFormTests.TestNothingTickedCommitsFromTheChecklist;
var
   frm: TfrmSetupWizard;
begin
   BeginTest('TestNothingTickedCommitsFromTheChecklist');
   frm := NewForm;
   try
      frm.btnNextClick(frm.btnNext);
      Check(frm.pgPages.ActivePage = frm.tsChecklist, 'Next goes to the checklist');
      CheckTrue(frm.btnBack.Enabled, 'Back is available');
      CheckEquals(string(SWizCreate), string(frm.btnNext.Caption),
                  'with nothing ticked, the checklist is the commit page');

      frm.btnBackClick(frm.btnBack);
      Check(frm.pgPages.ActivePage = frm.tsStation, 'Back returns to Station');
      CheckEquals('W1AW', string(frm.edtCall.Text), 'Back keeps what was typed');
   finally
      frm.Free;
   end;
end;

procedure TSetupWizardFormTests.TestTickedPagesFollowTheCanonicalOrder;
var
   frm: TfrmSetupWizard;
begin
   BeginTest('TestTickedPagesFollowTheCanonicalOrder');
   frm := NewForm;
   try
      frm.btnNextClick(frm.btnNext);

      (* Ticked cluster FIRST, radio second -- the radio page still comes
        first.  Checked raises OnChange, so this also fails if the .lfm stops
        wiring the checklist. *)
      frm.chkCluster.Checked := True;
      frm.chkRadio.Checked := True;
      CheckEquals('Step 2 of 5', string(frm.lblStep.Caption),
                  'two pages added to the plan');
      CheckEquals(string(SWizNext), string(frm.btnNext.Caption),
                  'the checklist no longer commits');

      frm.btnNextClick(frm.btnNext);
      Check(frm.pgPages.ActivePage = frm.tsRadio,
            'radio before cluster, whatever the click order');
      (* The hosted editor's panel, and the wizard's own two CW choices under
        it (hidden until a radio that offers them is chosen). *)
      CheckEquals(3, frm.tsRadio.ControlCount,
                  'the radio editor is the page itself, not a button to one');
   finally
      frm.Free;
   end;
end;

procedure TSetupWizardFormTests.TestUntickingRemovesThePage;
var
   frm: TfrmSetupWizard;
begin
   BeginTest('TestUntickingRemovesThePage');
   frm := NewForm;
   try
      frm.btnNextClick(frm.btnNext);
      frm.chkRadio.Checked := True;
      frm.chkCluster.Checked := True;
      frm.chkRadio.Checked := False;
      CheckEquals('Step 2 of 4', string(frm.lblStep.Caption),
                  'unticking takes the radio page out of the plan');

      frm.btnNextClick(frm.btnNext);
      Check(frm.pgPages.ActivePage = frm.tsCluster, 'straight to the cluster page');
      CheckEquals(string(SWizCreate), string(frm.btnNext.Caption),
                  'the last ticked page commits');
   finally
      frm.Free;
   end;
end;

(* SHOWN, NOT ONLY STREAMED: OnShow runs, the window gets a handle and the
  cluster page reads the public directory -- the show-time paths a streamed
  form never takes.  Off screen, and Hide rather than Close, which frees. *)
procedure TSetupWizardFormTests.TestShowsOffScreen;
var
   frm: TfrmSetupWizard;
begin
   BeginTest('TestShowsOffScreen');
   frm := NewForm;
   try
      ShowOffScreen(frm);
      CheckTrue(frm.Visible, 'the wizard shows');
      Check(frm.pgPages.ActivePage = frm.tsStation, 'on the Station page');

      frm.btnNextClick(frm.btnNext);
      frm.chkCluster.Checked := True;
      frm.btnNextClick(frm.btnNext);
      Application.ProcessMessages;
      Check(frm.pgPages.ActivePage = frm.tsCluster, 'the cluster page shows');
      CheckEquals('W1AW', string(frm.edtLogin.TextHint),
                  'a blank login is shown to mean the station callsign');
      frm.Hide;
   finally
      frm.Free;
   end;
end;

(* A LATE CALLBOOK REPLY (review M15). The reply can arrive many seconds after
  the question; if the operator has gone on, the boxes it would fill are on a
  page they have left, and Create would save them unseen. ApplyCallbook is the
  main-thread end of the real lookup -- the relay calls exactly this -- so a
  reply is handed to it directly, with no network. *)
procedure TSetupWizardFormTests.TestACallbookReplyFillsOnlyTheStationPage;
var
   frm: TfrmSetupWizard;
   rec: TCallbookRecord;
begin
   BeginTest('TestACallbookReplyFillsOnlyTheStationPage');
   rec := TCallbookRecord.Create;
   frm := NewForm;
   try
      rec.Found     := True;
      rec.Call      := 'W1AW';
      rec.FirstName := 'HIRAM';
      rec.Grid      := 'FN31pr';

      frm.edtName.Text := '';
      frm.edtGrid.Text := '';
      frm.btnNextClick(frm.btnNext);
      Check(frm.pgPages.ActivePage = frm.tsChecklist, 'gone on to the checklist');
      frm.ApplyCallbook(rec);
      CheckEquals('', string(frm.edtName.Text),
                  'a reply after the Station page is left fills nothing');
      CheckEquals('', string(frm.edtGrid.Text), 'nor the grid');

      frm.btnBackClick(frm.btnBack);
      Check(frm.pgPages.ActivePage = frm.tsStation, 'back on the Station page');
      frm.ApplyCallbook(rec);
      CheckEquals('Hiram', string(frm.edtName.Text),
                  'on the Station page the empty name is filled');
      CheckEquals('FN31pr', string(frm.edtGrid.Text), 'and the grid');
   finally
      frm.Free;
      rec.Free;
   end;
end;

procedure TSetupWizardFormTests.TestNewItemsAreUntickedAndInOrder;
var
   frm: TfrmSetupWizard;
begin
   BeginTest('TestNewItemsAreUntickedAndInOrder');
   frm := NewForm;
   try
      CheckFalse(frm.chkLogger.Checked, 'the external logger starts unticked');
      CheckFalse(frm.chkRotator.Checked, 'the rotator starts unticked');
      CheckFalse(frm.chkWSJTX.Checked, 'WSJT-X starts unticked');
      CheckEquals(string(SWizItemLogger), string(frm.chkLogger.Caption),
                  'the caption is the catalogue''s, not the .lfm placeholder');

      frm.btnNextClick(frm.btnNext);
      (* Ticked last-first: the pages still come in canonical order. *)
      frm.chkWSJTX.Checked := True;
      frm.chkRotator.Checked := True;
      frm.chkCluster.Checked := True;
      CheckEquals('Step 2 of 6', string(frm.lblStep.Caption), 'three pages added');
      frm.btnNextClick(frm.btnNext);
      Check(frm.pgPages.ActivePage = frm.tsCluster, 'the cluster first');
      frm.chkCluster.Checked := False;   // its page would ask for a server
      frm.btnBackClick(frm.btnBack);
      frm.btnNextClick(frm.btnNext);
      Check(frm.pgPages.ActivePage = frm.tsRotator, 'then the rotator');
   finally
      frm.Free;
   end;
end;

(* THE EXTERNAL LOGGER PAGE IS THE EDITOR ITSELF: its content panel is the
  page's one child, owned by a TExternalLoggersForm, and nothing has been
  written -- Create is never pressed here. *)
procedure TSetupWizardFormTests.TestLoggerPageHostsTheEditor;
var
   frm: TfrmSetupWizard;
   hosted: TControl;
begin
   BeginTest('TestLoggerPageHostsTheEditor');
   frm := NewForm;
   try
      frm.btnNextClick(frm.btnNext);
      frm.chkLogger.Checked := True;
      CheckEquals('Step 2 of 4', string(frm.lblStep.Caption), 'one page added');
      frm.btnNextClick(frm.btnNext);
      Check(frm.pgPages.ActivePage = frm.tsLogger, 'the logger page shows');
      CheckEquals(1, frm.tsLogger.ControlCount, 'one child: the editor''s panel');
      hosted := frm.tsLogger.Controls[0];
      CheckTrue(hosted is TPanel, 'a panel');
      CheckTrue(hosted.Owner is TExternalLoggersForm,
                'owned by the external logger editor -- the editor, not a copy of it');
      CheckEquals('pnlContent', hosted.Name, 'its content panel');
      CheckTrue(TExternalLoggersForm(hosted.Owner).chkActive.Checked,
                'switched on: ticking the item was the choice to send');
      CheckTrue(frm.ClientWidth >= hosted.Width, 'the window is wide enough for it');
      CheckEquals(string(SWizCreate), string(frm.btnNext.Caption),
                  'the only ticked page commits');

      (* Unticking destroys the editor; re-ticking starts a new one. *)
      frm.btnBackClick(frm.btnBack);
      frm.chkLogger.Checked := False;
      CheckEquals(0, frm.tsLogger.ControlCount, 'the editor went with the tick');
   finally
      frm.Free;
   end;
end;

(* SHOWN, the hosted editor's long note is laid out at its WRAPPED height:
  a wrapped label measures only once its parent has a window, which a
  streamed form never gives it.  The note ends above the status line, and the
  panel lies inside its page. *)
procedure TSetupWizardFormTests.TestShownLoggerPageFitsItsNote;
var
   frm: TfrmSetupWizard;
   editor: TExternalLoggersForm;
   pw, ph: integer;
begin
   BeginTest('TestShownLoggerPageFitsItsNote');
   frm := NewForm;
   try
      ShowOffScreen(frm);
      frm.btnNextClick(frm.btnNext);
      frm.chkLogger.Checked := True;
      frm.btnNextClick(frm.btnNext);
      Application.ProcessMessages;
      Check(frm.pgPages.ActivePage = frm.tsLogger, 'the logger page shows');
      editor := TExternalLoggersForm(frm.tsLogger.Controls[0].Owner);
      ControlPreferredSize(editor.lblNote, pw, ph);
      CheckTrue(editor.lblNote.Height >= ph,
                'the note is as tall as it wraps: ' + IntToStr(editor.lblNote.Height)
                + ' < ' + IntToStr(ph));
      CheckTrue(editor.lblNote.Top + editor.lblNote.Height <= editor.lblStatus.Top,
                'the note ends above the status line');
      CheckTrue(editor.pnlContent.Top + editor.pnlContent.Height <= frm.tsLogger.ClientHeight,
                'the panel lies inside its page: ' + IntToStr(editor.pnlContent.Height)
                + ' in ' + IntToStr(frm.tsLogger.ClientHeight));
      CheckTrue(editor.pnlContent.Left + editor.pnlContent.Width <= frm.tsLogger.ClientWidth,
                'and is not cut off on the right');
      frm.Hide;
   finally
      frm.Free;
   end;
end;

(* SERIAL OR NETWORK IS THE DRIVER'S ANSWER: the port for a serial rotator,
  the address and UDP port for PstRotator -- the rule Preferences follows. *)
procedure TSetupWizardFormTests.TestRotatorPageAsksTheDriver;
var
   frm: TfrmSetupWizard;
begin
   BeginTest('TestRotatorPageAsksTheDriver');
   frm := NewForm;
   try
      frm.btnNextClick(frm.btnNext);
      frm.chkRotator.Checked := True;
      frm.btnNextClick(frm.btnNext);
      Check(frm.pgPages.ActivePage = frm.tsRotator, 'the rotator page shows');
      CheckEquals(RegisteredCount, frm.cbxRotatorType.Items.Count,
                  'every registered rotator type, from the registry');
      CheckEquals(-1, frm.cbxRotatorType.ItemIndex, 'none chosen for the operator');
      CheckTrue(frm.cbxRotatorPort.Items.Count >= 1, 'the port list is filled');

      SelectByTag(frm.cbxRotatorType, 'PSTROTATOR');
      frm.RotatorTypeChange(frm.cbxRotatorType);
      CheckFalse(frm.cbxRotatorPort.Enabled, 'PstRotator has no serial port');
      CheckTrue(frm.edtRotatorIP.Enabled and frm.edtRotatorUDP.Enabled,
                'it has an address and a UDP port');

      SelectByTag(frm.cbxRotatorType, 'YAESU');
      frm.RotatorTypeChange(frm.cbxRotatorType);
      CheckTrue(frm.cbxRotatorPort.Enabled, 'a Yaesu is on a serial port');
      CheckFalse(frm.edtRotatorIP.Enabled, 'and has no address');

      (* Unticking forgets the choice. *)
      frm.btnBackClick(frm.btnBack);
      frm.chkRotator.Checked := False;
      CheckEquals(-1, frm.cbxRotatorType.ItemIndex, 'a re-ticked rotator starts blank');
   finally
      frm.Free;
   end;
end;

(* THE WSJT-X PAGE SHOWS THE STORED SETTINGS -- on a new install the model's
  default, which is ON -- and unticking the item puts back what is stored. *)
procedure TSetupWizardFormTests.TestWSJTXPageShowsWhatIsStored;
var
   frm: TfrmSetupWizard;
begin
   BeginTest('TestWSJTXPageShowsWhatIsStored');
   frm := NewForm;
   try
      frm.btnNextClick(frm.btnNext);
      frm.chkWSJTX.Checked := True;
      frm.btnNextClick(frm.btnNext);
      Check(frm.pgPages.ActivePage = frm.tsWSJTX, 'the WSJT-X page shows');
      (* TICKING THE ITEM SWITCHES THE PAGE ON (NY4I, 2026-11-25), whatever
        is stored; the rest shows what is stored. *)
      CheckTrue(frm.chkWSJTXEnable.Checked,
                'a ticked WSJT-X item opens the page switched on');
      CheckTrue(frm.chkWSJTXHighlights.Enabled,
                'and the rest of the page can be edited');
      CheckEquals(IntToStr(Settings.Wsjtx.BroadcastPort), string(frm.edtWSJTXPort.Text),
                  'the box shows the stored port');

      (* NY4I's bench (issue 334): the page offers every Settings.Wsjtx
        setting Preferences does, on the page itself. *)
      CheckTrue(frm.chkWSJTXHighlights.Parent = frm.tsWSJTX, 'highlights is on the WSJT-X page');
      CheckTrue(frm.chkWSJTXRadioControl.Parent = frm.tsWSJTX, 'radio control is on the WSJT-X page');
      CheckTrue(frm.edtWSJTXMulticast.Parent = frm.tsWSJTX, 'the multicast group is on the WSJT-X page');
      CheckTrue(frm.lblWSJTXRadioControlHint.Parent = frm.tsWSJTX, 'and the radio control note');
      CheckTrue(Settings.Wsjtx.SendHighlights = frm.chkWSJTXHighlights.Checked,
                'the box shows the stored highlights switch');
      CheckTrue(Settings.Wsjtx.RadioControlEnabled = frm.chkWSJTXRadioControl.Checked,
                'the box shows the stored radio control switch');
      CheckEquals(Settings.Wsjtx.MulticastGroup, string(frm.edtWSJTXMulticast.Text),
                  'the box shows the stored multicast group');
      CheckEquals(string(SWizWSJTXRadioControl), string(frm.chkWSJTXRadioControl.Caption),
                  'the caption is the catalogue''s, not the .lfm placeholder');
      (* The literal on purpose: the note must state 52002.  The caption reads
        COMMANDER_DEFAULT_PORT, so this fails if that constant moves; it
        CANNOT see uWSJTX's listener, which binds its own unlinked literal
        52002 (TWSJTXServer.Create) -- that copy is the integrations agent's
        to fold onto the constant. *)
      CheckTrue(Pos('52002', string(frm.lblWSJTXRadioControlHint.Caption)) > 0,
                'the note names the DX Commander interface''s port');

      (* Switched off, the rest is greyed -- it would not be written. *)
      frm.chkWSJTXEnable.Checked := True;
      CheckTrue(frm.chkWSJTXRadioControl.Enabled and frm.edtWSJTXMulticast.Enabled,
                'switched on: the rest can be edited');
      frm.chkWSJTXEnable.Checked := False;
      CheckFalse(frm.chkWSJTXRadioControl.Enabled, 'switched off: radio control is greyed');
      CheckFalse(frm.chkWSJTXHighlights.Enabled, 'and highlights');
      CheckFalse(frm.edtWSJTXPort.Enabled, 'and the port');
      CheckFalse(frm.edtWSJTXMulticast.Enabled, 'and the multicast group');

      frm.chkWSJTXEnable.Checked := not Settings.Wsjtx.Enabled;
      frm.edtWSJTXPort.Text := '9999';
      frm.chkWSJTXHighlights.Checked := not Settings.Wsjtx.SendHighlights;
      frm.chkWSJTXRadioControl.Checked := not Settings.Wsjtx.RadioControlEnabled;
      frm.edtWSJTXMulticast.Text := '224.0.0.99';
      frm.btnBackClick(frm.btnBack);
      frm.chkWSJTX.Checked := False;
      CheckTrue(Settings.Wsjtx.Enabled = frm.chkWSJTXEnable.Checked,
                'unticked: back to what is stored');
      CheckEquals(IntToStr(Settings.Wsjtx.BroadcastPort), string(frm.edtWSJTXPort.Text),
                  'the port too');
      CheckTrue(Settings.Wsjtx.SendHighlights = frm.chkWSJTXHighlights.Checked,
                'highlights too');
      CheckTrue(Settings.Wsjtx.RadioControlEnabled = frm.chkWSJTXRadioControl.Checked,
                'radio control too');
      CheckEquals(Settings.Wsjtx.MulticastGroup, string(frm.edtWSJTXMulticast.Text),
                  'the multicast group too');
      CheckTrue(frm.chkWSJTXRadioControl.Enabled = Settings.Wsjtx.Enabled,
                'and the greying follows the stored switch');
   finally
      frm.Free;
   end;
end;

(* SHOWN, THE WSJT-X PAGE'S NOTES WRAP AND PUSH THE ROWS BELOW THEM DOWN.
  The rows hang from the row above (AnchorSideTop) and the notes are
  auto-sized labels anchored on both sides, so the widget set measures the
  wrap; nothing places a pixel by hand.  This is the Linux layout trap's test:
  only a shown form lays out, and gtk2 does it in two passes. *)
procedure TSetupWizardFormTests.TestShownWSJTXPageFitsItsNotes;
var
   frm: TfrmSetupWizard;

   procedure CheckNote(const aNote: TControl; const aAbove, aBelow: TControl;
                       const aWhat: string);
   var
      pw, ph: integer;
   begin
      ControlPreferredSize(aNote, pw, ph);
      CheckTrue(aNote.Height >= ph,
                aWhat + ' is as tall as it wraps: ' + IntToStr(aNote.Height)
                + ' < ' + IntToStr(ph));
      CheckTrue(aNote.Top >= aAbove.Top + aAbove.Height,
                aWhat + ' starts below the row above it');
      CheckTrue(aNote.Left + aNote.Width <= frm.tsWSJTX.ClientWidth,
                aWhat + ' is not cut off on the right');
      if aBelow <> nil then
         begin
         CheckTrue(aNote.Top + aNote.Height <= aBelow.Top,
                   aWhat + ' ends above the row below it');
         end;
   end;

begin
   BeginTest('TestShownWSJTXPageFitsItsNotes');
   frm := NewForm;
   try
      ShowOffScreen(frm);
      frm.btnNextClick(frm.btnNext);
      frm.chkWSJTX.Checked := True;
      frm.btnNextClick(frm.btnNext);
      Application.ProcessMessages;
      Check(frm.pgPages.ActivePage = frm.tsWSJTX, 'the WSJT-X page shows');

      CheckTrue(frm.chkWSJTXHighlights.Top >= frm.edtWSJTXPort.Top + frm.edtWSJTXPort.Height,
                'highlights is below the port');
      CheckNote(frm.lblWSJTXHighlightsHint, frm.chkWSJTXHighlights,
                frm.chkWSJTXRadioControl, 'the highlights note');
      CheckNote(frm.lblWSJTXRadioControlHint, frm.chkWSJTXRadioControl,
                frm.edtWSJTXMulticast, 'the radio control note');
      CheckNote(frm.lblWSJTXMulticastHint, frm.edtWSJTXMulticast, nil,
                'the multicast note');
      CheckTrue(frm.lblWSJTXMulticastHint.Top + frm.lblWSJTXMulticastHint.Height
                <= frm.tsWSJTX.ClientHeight,
                'the last row lies inside the page: '
                + IntToStr(frm.lblWSJTXMulticastHint.Top + frm.lblWSJTXMulticastHint.Height)
                + ' in ' + IntToStr(frm.tsWSJTX.ClientHeight));
      CheckTrue(Abs((frm.lblWSJTXMulticast.Top + frm.lblWSJTXMulticast.Height div 2)
                    - (frm.edtWSJTXMulticast.Top + frm.edtWSJTXMulticast.Height div 2)) <= 2,
                'the multicast caption sits beside its box');
      frm.Hide;
   finally
      frm.Free;
   end;
end;

(* THE CQ ZONE BOX HOLDS THE CQ ZONE, whichever zones the open contest counts
  (issue 525).  An open contest leaves two things behind: the country table's
  zone mode, and MY ZONE worked out in that mode while the operator has stated
  none.  NY4I is CQ 5 and ITU 8. *)
procedure TSetupWizardFormTests.TestTheCQZoneIsNotTheContests;
var
   frm: TfrmSetupWizard;
   path, oldCall, oldZone: string;
   oldMode, mode: ZoneModeType;
   my: TMySettings;
begin
   BeginTest('TestTheCQZoneIsNotTheContests');
   path := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' + PathDelim +
           'target' + PathDelim + 'cty.dat';
   CheckTrue(ctyLoadInCountryFile(path, False, False, True), 'the country file loads');
   Application.Initialize;
   oldMode := CTY.ctyZoneMode;
   my := Settings.My;
   oldCall := my.Call;
   oldZone := my.Zone;
   try
      for mode in [CQZoneMode, ITUZoneMode] do
         begin
         CTY.ctyZoneMode := mode;

         (* The station has a callsign and no zone of its own: the contest's
           derivation is what MY ZONE holds. *)
         my.Call := 'NY4I';
         my.DeriveZone(IntToStr(ctyGetZone('NY4I')));
         frm := TfrmSetupWizard.Create(nil);
         try
            CheckEquals('5', string(frm.edtZone.Text),
                        'opened, zone mode ' + IntToStr(Ord(mode)) + ': the CQ zone');
            CheckEquals('8', string(frm.edtITUZone.Text),
                        'opened, zone mode ' + IntToStr(Ord(mode)) + ': the ITU zone');

            (* Another callsign typed. These four filled, so no callbook is
              asked: the lookup would go out on the network. *)
            frm.edtName.Text   := 'Tom';
            frm.edtGrid.Text   := 'EL88';
            frm.edtState.Text  := 'FL';
            frm.edtPostal.Text := '33333';
            frm.edtCall.Text   := 'DL1AAA';
            frm.tmrLookup.OnTimer(frm.tmrLookup);
            CheckEquals('14', string(frm.edtZone.Text),
                        'typed, zone mode ' + IntToStr(Ord(mode)) + ': the CQ zone');
            CheckEquals('28', string(frm.edtITUZone.Text),
                        'typed, zone mode ' + IntToStr(Ord(mode)) + ': the ITU zone');
         finally
            frm.Free;
         end;

         (* No callsign: nothing to work a zone out from, so nothing shown. *)
         my.Call := '';
         my.DeriveZone('8');
         frm := TfrmSetupWizard.Create(nil);
         try
            CheckEquals('', string(frm.edtZone.Text),
                        'no callsign, zone mode ' + IntToStr(Ord(mode)) + ': no CQ zone');
         finally
            frm.Free;
         end;
         end;
   finally
      CTY.ctyZoneMode := oldMode;
      my.Call := oldCall;
      my.DeriveZone(oldZone);
   end;
end;

procedure TSetupWizardFormTests.RunAllTests;
begin
   TestTheCQZoneIsNotTheContests;
   TestNewItemsAreUntickedAndInOrder;
   TestLoggerPageHostsTheEditor;
   TestShownLoggerPageFitsItsNote;
   TestRotatorPageAsksTheDriver;
   TestWSJTXPageShowsWhatIsStored;
   TestShownWSJTXPageFitsItsNotes;
   TestStartsOnStation;
   TestNothingTickedCommitsFromTheChecklist;
   TestTickedPagesFollowTheCanonicalOrder;
   TestUntickingRemovesThePage;
   TestShowsOffScreen;
   TestACallbookReplyFillsOnlyTheStationPage;
   TestCloseDecision;
   TestCloseAsksOnlyAfterAChange;
end;

initialization
   (* NO REAL QUESTION IN THE TEST BINARY. *)
   DiscardSetupQuestion := StubDiscard;

end.
