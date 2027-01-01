unit uTestPrefsPages;
{$I ..\..\src\tr4w.inc}

(*
  TWO PAGES OF THE REAL PREFERENCES FORM: the Station page without a park
  (issue 512), and the special calls list that follows a right-click on a spot.

  Both drive the real form against a settings folder of the test's own, so a
  Save writes there and nowhere else.
*)

interface

uses
   uTR4WTestFramework;

type
   TPrefsPagesTests = class(TTestCase)
   protected
      procedure Test_AStateIsSavedWhateverTheParks;
      procedure Test_TheStationPageHoldsItsFields;
      procedure Test_TheSpecialCallsListFollowsAChange;
      procedure Test_TheObserverIsAddedAndRemoved;
      procedure Test_OneClusterIsInUseWhileAnotherIsNamed;
      procedure Test_ASettingIsWrittenOnAChoiceOnly;
      procedure Test_TheN1MMListenerFollowsASave;
      procedure Test_ASaveRedrawsTheBandMap;
      procedure Test_AnEditWaitsForSave;
      procedure Test_NoControlReachesTheSettingsUnsaved;
      procedure Test_ChoosingAProfileKeepsOtherEdits;
      procedure Test_BothZonesAreTheStations;
      procedure Test_ARefusedEntryIsNamedOnEveryPage;
      procedure Test_AClearedCountryIsTheCallsigns;
      procedure Test_ASaveStatesNoContinent;
      procedure Test_ASaveSaysTheOpenLogKeepsItsExchange;
      procedure Test_WhichContestsKeepAnExchange;
      procedure Test_592_WhatIsRecordedIsWhatIsSent;
      procedure Test_TwoRadioModeIsTheProfilesInUse;
      procedure Test_AnUnpluggedKeyerCanBeEdited;
      procedure Test_AnOlderFileKeepsItsTwoRadioMode;
      procedure Test_AConvertedTwoRadioModeReachesTheProfile;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   TypInfo,
   uTR4WStrings,          (* TC_THESEENTRIES... *)
   uContestBase,          (* TContestBase, TSessionDefaults *)
   uContestFactory,       (* ActiveContest, CurrentStation *)
   uContestRegistry,      (* ContestHandleOf *)
   uContestSession,
   uOpenLogExchange,      (* RecordOpenLogExchange, TOpenLogExchangeWatch *)
   uLogStore,             (* LogStoreCurrentMyFacts *)
   uAppStrings,           (* SOpenLogKeepsExchange *)
   Tree,                  (* CodeSpeed; first, so the units below win a shared name *)
   LogStuff,              (* DupeInfoCall *)
   LogWind,               (* CWEnabled *)
   Log4D,
   MainUnit, uAppLogger,              (* logger *)
   LogRadio,              (* Radio1 *)
   uctydat,
   uCFG,                  (* ClearContestCFGCommands *)
   uContestValues,        (* StationDefaultText *)
   uSettingsEffects,
   uRadioConfigStore,
   uRadioConfigApply,     (* StateTwoRadioModeAtStartup *)
   uCWKeyerBase,          (* KeyerSelectionIsProfileDriven *)
   uSettingsConvert,      (* ConvertStationSettings *)
   uKeyerConfigStore,
   uUDPBroadcastConfig,
   uTCIServer,
   uTestMessageBoxes,     (* OnTestBox *)
   IdTCPClient,
   uN1MMLogListener,
   uSpots,                (* SpotsList *)
   uMainForm,             (* MainElement *)
   LogK1EA,               (* ActiveRadio *)
   LogSubs1,              (* SwapRadios *)
   uTestMainFormHarness,  (* EnsureTestMainForm -- the status line *)
   uTestWSJTXThreading,   (* FreeTcpPort, TwoFreePorts *)
   uSearchBox,
   uTestSearchBox,        (* TypeInSearchBox *)
   Classes,
   Types,                 (* IntersectRect *)
   SysUtils,
   Forms,
   Controls,
   StdCtrls,
   Grids,
   Graphics,
   LCLType,
   uLCLFormHelpers,       (* TNavNode *)
   uSettingsLegacy,       (* ActiveStoreProvider -- the form sets and clears it *)
   uSettingsModel,
   uSpecialCalls,
   uSpecialCallStatus,
   uTestPOTAParkChoice,   (* LoadTestParks *)
   uTestShowOffScreen,
   uTR4WConfigFile,
   uFileText,
   utils_text,
   uPrefsForm,
   uKeyerEditForm,
   PostUnit,              (* Contest *)
   VC;

type
   (* One Preferences form over its own settings folder, and everything a Save
     can change put back. *)
   TPrefsBench = class
   private
      FOldIni: string;
      FDir: string;
      FOldProvider: TActiveStoreProvider;
      FOldState: string;
      FOldCalls: string;
      FOldContest: TContestHandle;
      FRedirected: boolean;
   public
      Form: TPrefsForm;
      (* aProfiles: the settings file already holds two station profiles. *)
      constructor Create(const aCalls: string = ''; aProfiles: boolean = False);
      destructor Destroy; override;
      (* The tree's own way to a page; it raises OnChange from a timer. *)
      procedure ShowPage(aPage: TWinControl);
      function  Find(const aName: string; aRoot: TWinControl): TControl;
   end;

   TCounter = class
      Count: integer;
      procedure Changed(Sender: TObject);
   end;

procedure TCounter.Changed(Sender: TObject);
begin
   Inc(Count);
end;

var
   (* What the message boxes of a Save said. *)
   GBoxes: string = '';
   (* For the one setting still saved through the form's store (STEREO PIN HIGH):
     its provider looks for the program's own Preferences, not this bench's. *)
   GBenchStore: TRadioConfigStore = nil;

function BenchStore: TObject;
begin
   Result := GBenchStore;
end;

procedure WriteBoxDown(const aMessage: string);
begin
   GBoxes := GBoxes + aMessage + ' | ';
end;

const
   UNPLUGGED_PORT = 'COM249';

(* A settings file with the profiles ONE and TWO, ONE active. *)
procedure WriteTwoProfiles;
var
   store: TRadioConfigStore;
   keyers: TKeyerConfigStore;
   udp: TUDPBroadcastConfig;
   prof: TStationProfile;
   err: string;
begin
   store := TRadioConfigStore.Create;
   keyers := TKeyerConfigStore.Create;
   udp := TUDPBroadcastConfig.Create;
   try
      prof := TStationProfile.Create;
      prof.Name := 'ONE';
      store.AddProfile(prof, err);
      prof := TStationProfile.Create;
      prof.Name := 'TWO';
      store.AddProfile(prof, err);
      store.ActiveProfileName := 'ONE';
      (* On a port this machine does not have: a keyer that is unplugged. *)
      keyers.AddKeyer('Unplugged', kkWinKeyer).Port := UNPLUGGED_PORT;
      SaveConfig(TR4WConfigFileName, store, keyers, udp);
   finally
      udp.Free;
      keyers.Free;
      store.Free;
   end;
end;

constructor TPrefsBench.Create(const aCalls: string; aProfiles: boolean);
begin
   inherited Create;
   Application.Initialize;
   OnTestBox := WriteBoxDown;
   GBoxes := '';
   FOldIni      := CharBufferText(TR4W_INI_FILENAME);
   FOldProvider := uSettingsLegacy.ActiveStoreProvider;
   FOldState    := Settings.My.State;
   FOldCalls    := Settings.BandMap.SpecialCalls.Text;
   FOldContest  := Contest;

   FDir := CombinePath(TempDirectory, 'tr4wprefspages_' + TGUID.NewGuid.ToString);
   ForceDirectories(FDir);
   SetCharBuffer(TR4W_INI_FILENAME, CombinePath(FDir, 'tr4w.ini'));
   FRedirected := Pos(FDir, TR4WConfigFileName) = 1;
   if not FRedirected then
      begin
      (* Destroy runs, and puts everything back. *)
      raise Exception.Create('the settings file was not redirected ('
                             + TR4WConfigFileName + ')');
      end;

   (* No contest is open: a Save asks no question about one. *)
   Contest := NoContest;
   Settings.BandMap.SpecialCalls.Text := aCalls;
   if aProfiles then
      begin
      WriteTwoProfiles;
      end;
   Form := TPrefsForm.Create(nil);
   GBenchStore := TRadioConfigStore.Create;
   uSettingsLegacy.ActiveStoreProvider := BenchStore;
end;

destructor TPrefsBench.Destroy;
begin
   FreeAndNil(Form);
   FreeAndNil(GBenchStore);
   OnTestBox := nil;
   uSettingsLegacy.ActiveStoreProvider := FOldProvider;
   Contest := FOldContest;
   Settings.My.State := FOldState;
   Settings.My.ClearContestOverride(sfPark);
   Settings.BandMap.SpecialCalls.Text := FOldCalls;
   SetCharBuffer(TR4W_INI_FILENAME, FOldIni);
   DeleteFileIfExists(CombinePath(FDir, 'tr4w.json'));
   RemoveDir(FDir);
   inherited Destroy;
end;

procedure TPrefsBench.ShowPage(aPage: TWinControl);
var
   i: integer;
begin
   for i := 0 to Form.tvNav.Items.Count - 1 do
      begin
      if TNavNode(Form.tvNav.Items[i]).Tag = aPage.Tag then
         begin
         Form.tvNav.Items[i].Selected := True;
         Break;
         end;
      end;
   for i := 1 to 200 do
      begin
      Application.ProcessMessages;
      if aPage.IsVisible then
         begin
         Break;
         end;
      Sleep(5);
      end;
   Application.ProcessMessages;
end;

function TPrefsBench.Find(const aName: string; aRoot: TWinControl): TControl;
var
   i: integer;
begin
   Result := nil;
   for i := 0 to aRoot.ControlCount - 1 do
      begin
      if SameText(string(aRoot.Controls[i].Name), aName) then
         begin
         Result := aRoot.Controls[i];
         Exit;
         end;
      if aRoot.Controls[i] is TWinControl then
         begin
         Result := Find(aName, TWinControl(aRoot.Controls[i]));
         if Result <> nil then
            begin
            Exit;
            end;
         end;
      end;
end;

(* What a right-click on a spot does; True when the call is listed after it. *)
function Toggle(const aCall: string): boolean;
var
   saved: boolean;
begin
   if ToggleSpecialCall(aCall, Result, saved) <> scpNone then
      begin
      raise Exception.Create('the call was refused: ' + aCall);
      end;
end;

(* NY4I, 2026-12-22: with parks in two states, saving Preferences in Winter
  Field Day was refused whatever MY STATE said. The page has no park now, and
  neither a park given to the station nor one a log states refuses a state. *)
procedure TPrefsPagesTests.Test_AStateIsSavedWhateverTheParks;
var
   bench: TPrefsBench;
   saved: string;
begin
   BeginTest('Test_AStateIsSavedWhateverTheParks');
   LoadTestParks;
   bench := TPrefsBench.Create;
   try
      (* A Florida park and a Tennessee one: no state suits both. *)
      Settings.My.Park := 'US-1234,US-0100';
      CheckTrue(Settings.TryOverrideForContest('MY PARK', 'US-1234,US-0100'),
                'and a log that states them too');

      bench.Form.edtMyState.Text := 'GA';
      bench.Form.btnApply.Click;
      CheckEquals('GA', Settings.My.State, 'the state is saved');
      CheckFalse(bench.Form.HasEdits, 'the page is clean');
      CheckEquals('', string(bench.Form.lblStationProblem.Caption), 'and nothing is refused');

      saved := ReadAllTextUTF8(TR4WConfigFileName);
      CheckTrue(Pos('"GA"', saved) > 0, 'the file holds the state');
      CheckEquals(0, Pos('US-1234', saved), 'and no park');
      CheckEquals(0, Pos('"Park"', saved), 'nor a place for one');
   finally
      bench.Free;
   end;
end;

procedure TPrefsPagesTests.Test_TheStationPageHoldsItsFields;
var
   bench: TPrefsBench;
   page: TWinControl;
   i, j: integer;
   a, b: TControl;
   overlap: TRect;

begin
   BeginTest('Test_TheStationPageHoldsItsFields');
   bench := TPrefsBench.Create;
   try
      ShowOffScreen(bench.Form);
      bench.ShowPage(bench.Form.layStation);
      page := bench.Form.PageHost(bench.Form.layStation);
      for i := 0 to page.ControlCount - 1 do
         begin
         a := page.Controls[i];
         if not a.Visible then
            begin
            Continue;
            end;
         CheckTrue(a.Left + a.Width <= page.ClientWidth,
                   Format('%s ends inside the page (%d of %d)',
                          [string(a.Name), a.Left + a.Width, page.ClientWidth]));
         for j := i + 1 to page.ControlCount - 1 do
            begin
            b := page.Controls[j];
            if b.Visible then
               begin
               CheckFalse(IntersectRect(overlap, a.BoundsRect, b.BoundsRect),
                          Format('%s (%d,%d %dx%d) and %s (%d,%d %dx%d) do not overlap',
                                 [string(a.Name), a.Left, a.Top, a.Width, a.Height,
                                  string(b.Name), b.Left, b.Top, b.Width, b.Height]));
               end;
            end;
         end;

      (* The reason for a refused save is on screen as the page opens. *)
      CheckTrue(bench.Form.lblStationProblem.Top + bench.Form.lblStationProblem.Height
                <= page.ClientHeight,
                Format('the reason ends at %d, the page shows %d',
                       [bench.Form.lblStationProblem.Top + bench.Form.lblStationProblem.Height,
                        page.ClientHeight]));

      (* A long reason, in the room it has. *)
      bench.Form.edtMySection.Text := 'some other text';
      bench.Form.btnApply.Click;
      CheckTrue(bench.Form.lblStationProblem.Caption <> '', 'the save is refused');
      i := WrappedTextHeight(bench.Form.lblStationProblem.Font,
                             bench.Form.lblStationProblem.Caption,
                             bench.Form.lblStationProblem.Width);
      CheckTrue(i <= bench.Form.lblStationProblem.Height,
                Format('the reason needs %d px and has %d: %s',
                       [i, bench.Form.lblStationProblem.Height,
                        string(bench.Form.lblStationProblem.Caption)]));
   finally
      bench.Free;
   end;
end;

procedure TPrefsPagesTests.Test_TheSpecialCallsListFollowsAChange;
var
   bench: TPrefsBench;
   grid: TStringGrid;
   callBox, noteBox: TCustomEdit;
   before: integer;
begin
   BeginTest('Test_TheSpecialCallsListFollowsAChange');
   bench := TPrefsBench.Create('K1ABC club friend' + LineEnding + 'W9XYZ' + LineEnding);
   try
      grid    := TStringGrid(bench.Find('gen_specialCalls', bench.Form));
      callBox := TCustomEdit(bench.Find('edtSpecialCall', bench.Form));
      noteBox := TCustomEdit(bench.Find('edtSpecialNote', bench.Form));
      CheckEquals(3, grid.RowCount, 'the heading and two calls');

      (* What a right-click on a spot does. *)
      CheckTrue(Toggle('N4AF'), 'N4AF is added');
      CheckEquals(4, grid.RowCount, 'and is in the open list');
      CheckTrue(grid.Cols[0].IndexOf('N4AF') > 0, 'by its call');

      (* Typed text is the operator's. *)
      callBox.Text := 'G0DVJ';
      noteBox.Text := 'half typed';
      CheckFalse(Toggle('N4AF'), 'N4AF is removed');
      CheckEquals(3, grid.RowCount, 'and is out of the open list');
      CheckEquals('G0DVJ', string(callBox.Text), 'the typed call is kept');
      CheckEquals('half typed', string(noteBox.Text), 'and the typed note');
      callBox.Text := '';
      noteBox.Text := '';

      (* A row only looked at. *)
      grid.Row := grid.Cols[0].IndexOf('K1ABC');
      grid.OnClick(grid);
      CheckEquals('K1ABC', string(callBox.Text), 'the row is in the boxes');
      CheckFalse(Toggle('W9XYZ'), 'another call is removed');
      CheckEquals('K1ABC', string(callBox.Text), 'the boxes still show their row');
      CheckEquals('club friend', string(noteBox.Text), 'with its note');
      CheckFalse(Toggle('K1ABC'), 'now that one is removed');
      CheckEquals('', string(callBox.Text), 'and the boxes are empty');
      CheckEquals('', string(noteBox.Text), 'both');
      CheckEquals(1, grid.RowCount, 'only the heading is left');
      CheckFalse(bench.Form.HasEdits, 'none of it is an edit of this form');
      CheckFalse(bench.Form.btnApply.Enabled, 'and there is nothing to save');
   finally
      bench.Free;
   end;

   (* THE FORM IS GONE: a change must not reach it. *)
   before := SpecialCallsObserverCount;
   bench := TPrefsBench.Create;
   try
      CheckEquals(before + 1, SpecialCallsObserverCount, 'the form listens, once');
      FreeAndNil(bench.Form);
      CheckEquals(before, SpecialCallsObserverCount, 'freed, it does not');
      CheckTrue(Toggle('N4AF'), 'added with no form to tell');
   finally
      bench.Free;
   end;
end;

procedure TPrefsPagesTests.Test_TheObserverIsAddedAndRemoved;
var
   bench: TPrefsBench;
   counter: TCounter;
   call: string;
   saved: boolean;
begin
   BeginTest('Test_TheObserverIsAddedAndRemoved');
   counter := TCounter.Create;
   bench := TPrefsBench.Create;
   try
      AddSpecialCallsObserver(counter.Changed);
      Toggle('K1ABC');
      CheckEquals(1, counter.Count, 'a toggle tells once');
      CheckTrue(PutSpecialCall('K1ABC a note', call, saved) = scpNone, 'a note is put');
      CheckEquals(2, counter.Count, 'a new note tells once');
      RemoveSpecialCall('K1ABC', saved);
      CheckEquals(3, counter.Count, 'a removal tells once');
      CheckTrue(PutSpecialCall('', call, saved) <> scpNone, 'an empty entry is refused');
      CheckEquals(3, counter.Count, 'and tells nobody');
      RemoveSpecialCallsObserver(counter.Changed);
      Toggle('K1ABC');
      CheckEquals(3, counter.Count, 'taken off, it hears nothing');
   finally
      RemoveSpecialCallsObserver(counter.Changed);
      bench.Free;
      counter.Free;
   end;
end;

(* Issue 514, NY4I's steps: add a second cluster and type a name over the one it
  was given. Two rows carried the mark, and the setting had followed the name. *)
procedure TPrefsPagesTests.Test_OneClusterIsInUseWhileAnotherIsNamed;
var
   bench: TPrefsBench;

   function Marked: string;
   var
      i: integer;
   begin
      Result := '';
      for i := 0 to bench.Form.lstClusters.Items.Count - 1 do
         begin
         if Pos(#$2713, UTF8Decode(bench.Form.lstClusters.Items[i])) = 1 then
            begin
            Result := Result + IntToStr(i);
            end;
         end;
   end;

begin
   BeginTest('Test_OneClusterIsInUseWhileAnotherIsNamed');
   bench := TPrefsBench.Create;
   try
      bench.Form.btnAddCluster.Click;
      bench.Form.edtClusterName.Text := 'Cluster';
      bench.Form.cbxClusterServer.Text := 'a.example.com:7300';
      bench.Form.cbxClusterServer.OnChange(bench.Form.cbxClusterServer);
      CheckEquals('0', Marked, 'the first one is in use');
      CheckTrue(Pos('a.example.com:7300', bench.Form.lblActiveCluster.Caption) > 0,
                'and the line has the server just typed');

      bench.Form.btnAddCluster.Click;
      bench.Form.edtClusterName.Text := 'Cluster';
      CheckEquals('0', Marked, 'a second one of that name is not');
      CheckTrue(bench.Form.lblClusterNameNote.Caption <> '', 'it is refused in words');
      CheckEquals('Cluster', string(bench.Form.edtClusterName.Text), 'what was typed stays');
      bench.Form.btnApply.Click;
      CheckTrue(bench.Form.HasEdits, 'and is not saved');

      bench.Form.edtClusterName.Text := 'NG7M';
      CheckEquals('', string(bench.Form.lblClusterNameNote.Caption), 'another name is taken');
      CheckEquals('0', Marked, 'the choice has not moved');
      bench.Form.btnUseCluster.Click;
      CheckEquals('1', Marked, 'until Use this, and then one row has the mark');
   finally
      bench.Free;
   end;
end;

(* Issue 519: the drop-downs are searchable, and a half-typed search is not a
  value -- not for a bound setting, not for one read by hand, and not when Save
  is pressed in the middle of it. *)
procedure TPrefsPagesTests.Test_ASettingIsWrittenOnAChoiceOnly;
var
   bench: TPrefsBench;
   color, level: TSearchBox;
   oldColor: string;
   shown: integer;
begin
   BeginTest('Test_ASettingIsWrittenOnAChoiceOnly');
   oldColor := Settings.MainWindow.AlertColor;
   bench := TPrefsBench.Create;
   try
      color := bench.Find('gen_appearance_alertColor', bench.Form) as TSearchBox;
      CheckTrue(color <> nil, 'ALERT COLOR is a searchable drop-down');
      level := bench.Form.cbxLogLevel;
      shown := level.ItemIndex;

      TypeInSearchBox(color, 'blu');
      TypeInSearchBox(level, 'tra');
      CheckFalse(bench.Form.HasEdits, 'a search is no edit');
      bench.Form.edtMyState.Text := 'GA';
      bench.Form.btnApply.Click;
      CheckEquals(oldColor, Settings.MainWindow.AlertColor, 'nor is it saved');
      CheckEquals(shown, level.ItemIndex, 'the log level is the one chosen before');
      LeaveSearchBox(color);
      LeaveSearchBox(level);
      CheckFalse(bench.Form.HasEdits, 'left without a choice, nothing changed');

      TypeInSearchBox(color, 'yellow');
      CheckTrue(PressInSearchBox(color, VK_RETURN), 'Enter chooses');
      CheckTrue(bench.Form.HasEdits, 'a choice is an edit');
      bench.Form.btnApply.Click;
      CheckEquals(string(color.Text), Settings.MainWindow.AlertColor, 'and is saved');
      CheckTrue(Settings.MainWindow.AlertColor <> oldColor, 'as the new value');
   finally
      bench.Free;
      Settings.MainWindow.AlertColor := oldColor;
   end;
end;

type
   (* Takes the listener's records, so none is logged. *)
   TRecordCounter = class
      procedure Take(const aAdif: string);
   end;

procedure TRecordCounter.Take(const aAdif: string);
begin
end;

(* ISSUE 528, through the real form: the box and the address are the operator's,
  the Save button applies them, and the listener's sockets are the consumer.
  Loopback, on ports the system gave out; never 2333 or 52001. *)
procedure TPrefsPagesTests.Test_TheN1MMListenerFollowsASave;
const
   ADIF = '<Call:5>K1ABC<EOR>';
   (* TEST-NET-1: no computer has it, so nothing can be opened on it. *)
   NOT_OURS = '192.0.2.1';
var
   bench: TPrefsBench;
   listener: TN1MMLogListener;
   sink: TRecordCounter;
   client: TIdTCPClient;
   enabled: TCheckBox;
   address: TEdit;
   oldEnabled: boolean;
   oldAddress: string;
   udp, spare, waited: integer;

   procedure SaveWith(const aState: string);
   begin
      (* Another edit, so there is always something to save. *)
      bench.Form.edtMyState.Text := aState;
      bench.Form.btnApply.Click;
   end;

begin
   BeginTest('Test_TheN1MMListenerFollowsASave');
   oldEnabled := Settings.Wsjtx.N1mmListenerEnabled;
   oldAddress := Settings.Wsjtx.N1mmListenAddress;
   Settings.Wsjtx.N1mmListenerEnabled := False;
   Settings.Wsjtx.N1mmListenAddress := '127.0.0.1';
   bench := nil;
   client := nil;
   sink := TRecordCounter.Create;
   try
      EnsureTestMainForm;
      N1MMLogListenerStartup;
      listener := ProgramN1MMLogListener;
      TwoFreePorts(udp, spare);
      listener.UdpPort := udp;
      listener.TcpPort := FreeTcpPort;
      listener.RecordHook := sink.Take;
      CheckFalse(listener.Running, 'off at start-up');

      bench := TPrefsBench.Create;
      enabled := bench.Find('gen_wsjtx_n1mmListenerEnabled', bench.Form) as TCheckBox;
      address := bench.Find('gen_wsjtx_n1mmListenAddress', bench.Form) as TEdit;
      CheckTrue((enabled <> nil) and (address <> nil), 'the page has both controls');

      enabled.Checked := True;
      CheckFalse(listener.Running, 'ticked, not saved: nothing is opened');
      SaveWith('GA');
      CheckTrue(listener.Running, 'saved: it listens, with no restart');

      if listener.Running then
         begin
         client := TIdTCPClient.Create(nil);
         client.ConnectTimeout := 3000;
         client.Connect('127.0.0.1', listener.TcpPort);

         address.Text := '127.0.0.';
         CheckEquals('127.0.0.1', listener.BoundAddress, 'a half-typed address is not opened');
         address.Text := '127.0.0.1';
         SaveWith('FL');
         client.IOHandler.Write(AnsiString('<command:3>Log<parameters:'
                                + IntToStr(Length(ADIF)) + '>' + ADIF));
         waited := 0;
         while (listener.Received = 0) and (waited < 3000) do
            begin
            Sleep(20);
            Inc(waited, 20);
            end;
         CheckEquals(1, listener.Received,
                     'a connected sender is still heard after an unrelated Save');
         client.Disconnect;
         end;

      address.Text := NOT_OURS;
      SaveWith('GA');
      CheckFalse(listener.Running, 'an address that is not this computer''s: nothing listens');
      CheckTrue(Pos(NOT_OURS, string(MainElement(mweQuickCommand).Caption)) > 0,
                'and the status line names it: "'
                + string(MainElement(mweQuickCommand).Caption) + '"');

      address.Text := '';
      SaveWith('FL');
      CheckTrue(listener.Running, 'blank is this computer: it listens again');
      CheckEquals('127.0.0.1', listener.BoundAddress, 'on the loopback');

      enabled.Checked := False;
      SaveWith('GA');
      CheckFalse(listener.Running, 'unticked and saved: it stops');
   finally
      client.Free;
      bench.Free;
      N1MMLogListenerShutdown;
      sink.Free;
      ReleaseTestMainForm;
      Settings.Wsjtx.N1mmListenerEnabled := oldEnabled;
      Settings.Wsjtx.N1mmListenAddress := oldAddress;
   end;
end;

(* The band map's colours, decay time and cell sizes raise no change; what
  shows them is a redraw, and the map draws only when it is asked to. *)
procedure TPrefsPagesTests.Test_ASaveRedrawsTheBandMap;
var
   bench: TPrefsBench;
begin
   BeginTest('Test_ASaveRedrawsTheBandMap');
   bench := TPrefsBench.Create;
   try
      bench.Form.edtMyState.Text := 'GA';
      SpotsList.MarkPainted;
      CheckFalse(SpotsList.NeedsRepaint, 'the map is up to date');
      bench.Form.btnApply.Click;
      CheckTrue(SpotsList.NeedsRepaint, 'a Save asks for it to be drawn again');
   finally
      bench.Free;
   end;
end;

(* ------------------------------------------------------------ ISSUE 529 ---

  "Why would we send anything until we save" (NY4I). Nothing in Preferences may
  reach the running program before Save, and Cancel leaves it as it was. *)

type
   (* Every simple setting of the live object, and the logging switches kept
     outside it, as text -- and the way back. *)
   TLiveSnapshot = class
   private
      FValues: TStringList;
      FLevel: TLogLevel;
      FTelnet, FHamLib, FHamLibTrace, FHamLibAsync, FTCI: boolean;
      FZone: string;
      FZoneStated: boolean;
      FCountry: string;
      FCountryStated: boolean;
      procedure Read(aInto: TStringList);
   public
      constructor Create;
      destructor Destroy; override;
      (* '' when nothing has moved, else the settings that did. *)
      function  Moved: string;
      procedure Restore;
   end;

const
   SIMPLE_KINDS = [tkBool, tkInteger, tkEnumeration, tkChar, tkWChar, tkUChar,
                   tkFloat, tkString, tkLString, tkAString, tkUString, tkWString];

procedure TLiveSnapshot.Read(aInto: TStringList);
var
   groups, props: PPropList;
   g, p, groupCount, propCount: integer;
   group: TObject;
   text: string;
begin
   aInto.Clear;
   groupCount := GetPropList(Settings.ClassInfo, groups);
   try
      for g := 0 to groupCount - 1 do
         begin
         if groups^[g]^.PropType^.Kind <> tkClass then
            begin
            Continue;
            end;
         group := GetObjectProp(Settings, groups^[g]);
         if group = nil then
            begin
            Continue;
            end;
         propCount := GetPropList(group.ClassInfo, props);
         try
            for p := 0 to propCount - 1 do
               begin
               if not (props^[p]^.PropType^.Kind in SIMPLE_KINDS) then
                  begin
                  Continue;
                  end;
               case props^[p]^.PropType^.Kind of
                  tkFloat:
                     begin
                     text := FloatToStr(GetFloatProp(group, props^[p]));
                     end;
                  tkString, tkLString, tkAString, tkUString, tkWString:
                     begin
                     text := GetUnicodeStrProp(group, props^[p]);
                     end;
                  else
                     begin
                     text := IntToStr(GetOrdProp(group, props^[p]));
                     end;
               end;
               aInto.Add(UTF8Encode(string(groups^[g]^.Name) + '.' +
                                    string(props^[p]^.Name) + '=' + text));
               end;
         finally
            FreeMem(props);
         end;
         end;
   finally
      FreeMem(groups);
   end;
   aInto.Add(AnsiString('telnet debug=' + BoolToStr(TR4W_TELNET_DEBUG, True)));
   aInto.Add(AnsiString('HamLib debug=' + BoolToStr(TR4W_HAMLIB_DEBUG, True)));
   aInto.Add(AnsiString('TCI debug=' + BoolToStr(TR4W_TCI_DEBUG, True)));
end;

constructor TLiveSnapshot.Create;
begin
   inherited Create;
   FValues := TStringList.Create;
   Read(FValues);
   FLevel := logger.Level;
   FTelnet := TR4W_TELNET_DEBUG;
   FHamLib := TR4W_HAMLIB_DEBUG;
   FHamLibTrace := TR4W_HAMLIB_TRACE;
   FHamLibAsync := TR4W_HAMLIB_ASYNC_ONLY;
   FTCI := TR4W_TCI_DEBUG;
   FZone := Settings.My.Zone;
   FZoneStated := Settings.My.ZoneWasSet;
   FCountry := Settings.My.Country;
   FCountryStated := Settings.My.CountryWasSet;
end;

destructor TLiveSnapshot.Destroy;
begin
   FValues.Free;
   inherited Destroy;
end;

function TLiveSnapshot.Moved: string;
var
   now: TStringList;
   i: integer;
begin
   Result := '';
   now := TStringList.Create;
   try
      Read(now);
      for i := 0 to FValues.Count - 1 do
         begin
         if now[i] <> FValues[i] then
            begin
            Result := Result + UTF8Decode(FValues[i]) + ' -> ' + UTF8Decode(now[i]) + '; ';
            end;
         end;
   finally
      now.Free;
   end;
end;

procedure TLiveSnapshot.Restore;
var
   groups, props: PPropList;
   g, p, i, groupCount, propCount: integer;
   group: TObject;
   text: string;
begin
   i := 0;
   groupCount := GetPropList(Settings.ClassInfo, groups);
   try
      for g := 0 to groupCount - 1 do
         begin
         if groups^[g]^.PropType^.Kind <> tkClass then
            begin
            Continue;
            end;
         group := GetObjectProp(Settings, groups^[g]);
         if group = nil then
            begin
            Continue;
            end;
         propCount := GetPropList(group.ClassInfo, props);
         try
            for p := 0 to propCount - 1 do
               begin
               if not (props^[p]^.PropType^.Kind in SIMPLE_KINDS) then
                  begin
                  Continue;
                  end;
               text := UTF8Decode(FValues.ValueFromIndex[i]);
               Inc(i);
               if props^[p]^.SetProc = nil then
                  begin
                  Continue;
                  end;
               case props^[p]^.PropType^.Kind of
                  tkFloat:
                     begin
                     SetFloatProp(group, props^[p], StrToFloat(text));
                     end;
                  tkString, tkLString, tkAString, tkUString, tkWString:
                     begin
                     if GetUnicodeStrProp(group, props^[p]) <> text then
                        begin
                        SetUnicodeStrProp(group, props^[p], text);
                        end;
                     end;
                  else
                     begin
                     SetOrdProp(group, props^[p], StrToInt(text));
                     end;
               end;
               end;
         finally
            FreeMem(props);
         end;
         end;
   finally
      FreeMem(groups);
   end;
   logger.Level := FLevel;
   TR4W_TELNET_DEBUG := FTelnet;
   TR4W_HAMLIB_DEBUG := FHamLib;
   TR4W_HAMLIB_TRACE := FHamLibTrace;
   TR4W_HAMLIB_ASYNC_ONLY := FHamLibAsync;
   TR4W_TCI_DEBUG := FTCI;
   if not FZoneStated then
      begin
      (* Written back above as if somebody had stated it. *)
      Settings.My.Zone := '';
      Settings.My.DeriveZone(FZone);
      end;
   if not FCountryStated then
      begin
      Settings.My.Country := '';
      Settings.My.DeriveCountry(FCountry);
      end;
end;

(* A tick in Station Profile, which is what carries the other pages' edits
  along: it runs CaptureProfileFields. *)
procedure TouchTheProfile(aForm: TPrefsForm);
begin
   aForm.chkSO2R.Checked := not aForm.chkSO2R.Checked;
end;

procedure TPrefsPagesTests.Test_AnEditWaitsForSave;
var
   bench: TPrefsBench;
   live: TLiveSnapshot;
   speed: TEdit;
   oldChanged: TSettingChanged;
   oldSpeed: integer;
   oldSync, oldEnabled: boolean;
   shown: string;

   (* One edit on every page that is saved by a routine of its own, and a bound
     number and check box. *)
   procedure EditEveryPage;
   begin
      speed.Text := '3';
      speed.Text := '35';
      bench.Form.chkCWEnable.Checked      := not bench.Form.chkCWEnable.Checked;
      bench.Form.edtMyName.Text           := 'NEWNAME';
      bench.Form.chkWSJTXEnabled.Checked  := not bench.Form.chkWSJTXEnabled.Checked;
      bench.Form.chkYCCCSO2R.Checked      := not bench.Form.chkYCCCSO2R.Checked;
      bench.Form.chkBandMapDupes.Checked  := not bench.Form.chkBandMapDupes.Checked;
      bench.Form.edtNetAddress.Text       := '192.0.2.7';
      bench.Form.chkTelnetDebug.Checked   := not bench.Form.chkTelnetDebug.Checked;
   end;

begin
   BeginTest('Test_AnEditWaitsForSave');
   live := TLiveSnapshot.Create;
   oldChanged := Settings.OnChanged;
   oldSpeed := CodeSpeed;
   oldEnabled := CWEnabled;
   oldSync := Radio1.CWSpeedSync;
   bench := nil;
   try
      Radio1.CWSpeedSync := False;
      Settings.Cw.CodeSpeed := 22;
      Settings.My.Name := 'OLDNAME';
      live.Free;
      live := TLiveSnapshot.Create;
      (* The effects as in the running program: a changed CODE SPEED is what the
        keyer sends at. *)
      InstallSettingsEffects;
      bench := TPrefsBench.Create;
      speed := bench.Find('gen_cw_ctrlj_codeSpeed', bench.Form) as TEdit;
      CheckTrue(speed <> nil, 'CODE SPEED has its box');
      shown := string(speed.Text);
      CheckEquals('22', shown, 'showing the setting');

      speed.Text := '3';
      speed.Text := '35';
      CheckEquals('', live.Moved, 'typed: no setting moved');
      CheckEquals(22, CodeSpeed, 'and the keyer still sends at 22');

      EditEveryPage;
      CheckEquals('', live.Moved, 'every page edited: no setting moved');
      TouchTheProfile(bench.Form);
      CheckEquals('', live.Moved, 'then a tick in Station Profile: still none');
      CheckEquals(22, CodeSpeed, 'and the keyer still sends at 22');

      bench.Form.DiscardChanges;
      CheckEquals('', live.Moved, 'canceled: every setting is as it was');
      speed := bench.Find('gen_cw_ctrlj_codeSpeed', bench.Form) as TEdit;
      CheckEquals('22', string(speed.Text), 'the box shows the old speed again');
      CheckEquals('OLDNAME', string(bench.Form.edtMyName.Text), 'and the old name');
      CheckFalse(bench.Form.HasEdits, 'with nothing to save');

      EditEveryPage;
      TouchTheProfile(bench.Form);
      bench.Form.btnApply.Click;
      CheckEquals(35, Settings.Cw.CodeSpeed, 'saved: the speed');
      CheckEquals(35, CodeSpeed, 'and the keyer sends at it');
      CheckEquals('NEWNAME', Settings.My.Name, 'the Station page');
      CheckEquals('192.0.2.7', Settings.Server.Address, 'the Network page');
      CheckTrue(Pos('Wsjtx.Enabled', live.Moved) > 0, 'the WSJT-X page');
      CheckTrue(Pos('BandMap.DupeDisplay', live.Moved) > 0, 'the band map page');
      CheckTrue(Pos('telnet debug', live.Moved) > 0, 'the Logging page');
      CheckTrue(Pos('Cw.Enable', live.Moved) > 0, 'and a check box');
      CheckFalse(bench.Form.HasEdits, 'with nothing left to save');
   finally
      InstallTokenEffects;
      Settings.OnChanged := oldChanged;
      bench.Free;
      live.Restore;
      live.Free;
      CodeSpeed := oldSpeed;
      CWEnabled := oldEnabled;
      Radio1.CWSpeedSync := oldSync;
   end;
end;

(* THE GUARD: every control of every page, whatever is added later. *)
procedure TPrefsPagesTests.Test_NoControlReachesTheSettingsUnsaved;
var
   bench: TPrefsBench;
   live: TLiveSnapshot;
   edited: integer;

   function IsStationText(aEdit: TEdit): boolean;
   begin
      (* Tested by name above: a wrong callsign asks a question. *)
      Result := (Copy(string(aEdit.Name), 1, 5) = 'edtMy') or (aEdit = bench.Form.edtMainCallsign);
   end;

   procedure EditAll(aRoot: TWinControl; aOnlyBoxes: boolean);
   var
      i: integer;
      c: TControl;
      box: TSearchBox;
   begin
      for i := 0 to aRoot.ControlCount - 1 do
         begin
         c := aRoot.Controls[i];
         if c is TCheckBox then
            begin
            TCheckBox(c).Checked := not TCheckBox(c).Checked;
            if Assigned(TCheckBox(c).OnChange) then
               begin
               TCheckBox(c).OnChange(c);
               end;
            Inc(edited);
            end
         else if aOnlyBoxes then
            begin
            end
         else if (c is TSearchBox) and (TSearchBox(c).Items.Count > 1) and
                 (not TSearchBox(c).FreeText) then
            begin
            box := TSearchBox(c);
            box.ItemIndex := (box.ItemIndex + 1) mod box.Items.Count;
            if Assigned(box.OnChange) then
               begin
               box.OnChange(box);
               end;
            Inc(edited);
            end
         else if (c is TEdit) and (c <> bench.Form.edtSearch) and
                 (not TEdit(c).ReadOnly) and (not IsStationText(TEdit(c))) then
            begin
            if TEdit(c).Text = '1' then
               begin
               TEdit(c).Text := '2';
               end
            else
               begin
               TEdit(c).Text := '1';
               end;
            Inc(edited);
            end;
         if c is TWinControl then
            begin
            EditAll(TWinControl(c), aOnlyBoxes);
            end;
         end;
   end;

begin
   BeginTest('Test_NoControlReachesTheSettingsUnsaved');
   live := TLiveSnapshot.Create;
   bench := TPrefsBench.Create;
   try
      edited := 0;
      EditAll(bench.Form, False);
      TouchTheProfile(bench.Form);
      CheckTrue(edited > 200, 'the controls were edited: ' + IntToStr(edited));
      CheckEquals('', live.Moved, 'every control edited, not saved: no live setting moved');

      bench.Form.DiscardChanges;
      CheckEquals('', live.Moved, 'nor when it is canceled');

      edited := 0;
      EditAll(bench.Form, True);
      bench.Form.btnApply.Click;
      CheckEquals('', GBoxes, 'and nothing is complained of');
      CheckTrue(live.Moved <> '', 'saved: they moved');
      CheckTrue(Pos('Cw.Enable', live.Moved) > 0, 'CW ENABLE among them');
   finally
      bench.Free;
      live.Restore;
      live.Free;
   end;
end;

(* A PROFILE IS ONE PAGE. Choosing another one reloaded all of them, and with
  them went whatever had been typed elsewhere. *)
procedure TPrefsPagesTests.Test_ChoosingAProfileKeepsOtherEdits;
var
   bench: TPrefsBench;
   speed: TEdit;
begin
   BeginTest('Test_ChoosingAProfileKeepsOtherEdits');
   bench := TPrefsBench.Create('', True);
   try
      CheckEquals(2, bench.Form.cbxProfile.Items.Count, 'two profiles');
      speed := bench.Find('gen_cw_ctrlj_codeSpeed', bench.Form) as TEdit;
      speed.Text := '41';
      bench.Form.edtNetAddress.Text := '192.0.2.8';
      bench.Form.cbxProfile.ItemIndex := 1 - bench.Form.cbxProfile.ItemIndex;
      bench.Form.cbxProfile.OnChange(bench.Form.cbxProfile);
      speed := bench.Find('gen_cw_ctrlj_codeSpeed', bench.Form) as TEdit;
      CheckEquals('41', string(speed.Text), 'the speed typed is still there');
      CheckEquals('192.0.2.8', string(bench.Form.edtNetAddress.Text), 'and the address');
      CheckTrue(bench.Form.HasEdits, 'waiting for Save');
   finally
      bench.Free;
   end;
end;

(* ISSUE 530. An open contest leaves two things behind: the country table's zone
  mode, and MY ZONE worked out in it while the operator has stated none. NY4I
  is CQ 5 and ITU 8, DL1AAA CQ 14 and ITU 28. *)
procedure TPrefsPagesTests.Test_BothZonesAreTheStations;
var
   bench: TPrefsBench;
   my: TMySettings;
   live: TLiveSnapshot;
   oldMode, mode: ZoneModeType;
   who: string;

   procedure CheckBoxes(const aCQ, aITU, aWhen: string);
   begin
      CheckEquals(aCQ, string(bench.Form.edtMyZone.Text), who + aWhen + ': the CQ zone');
      CheckEquals(aITU, string(bench.Form.edtMyITUZone.Text), who + aWhen + ': the ITU zone');
   end;

   procedure CheckNotStated(const aWhen: string);
   begin
      CheckFalse(my.ZoneWasSet, who + aWhen + ': no CQ zone is taken for the operator''s');
      CheckEquals(0, my.ItuZone, who + aWhen + ': nor an ITU zone');
   end;

   procedure SaveWithName(const aName: string);
   begin
      bench.Form.edtMyName.Text := aName;
      bench.Form.btnApply.Click;
      CheckFalse(bench.Form.HasEdits, who + 'saved');
   end;

begin
   BeginTest('Test_BothZonesAreTheStations');
   CheckTrue(ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
             PathDelim + 'target' + PathDelim + 'cty.dat', False, False, True),
             'the country file loads');
   my := Settings.My;
   (* No contest holds the callsign: a save then changes the live one. *)
   ClearContestCFGCommands;
   live := TLiveSnapshot.Create;
   oldMode := CTY.ctyZoneMode;
   try
      for mode in [CQZoneMode, ITUZoneMode] do
         begin
         who := 'zone mode ' + IntToStr(Ord(mode)) + ', ';
         CTY.ctyZoneMode := mode;
         my.Zone := '';
         my.ItuZone := 0;
         my.Call := 'NY4I';
         my.DeriveZone(IntToStr(ctyGetZone('NY4I')));
         CheckEquals('5 (from MY CALL)', StationDefaultText(Settings, sfZone),
                     who + 'This contest''s values: the CQ zone');
         CheckEquals('8 (from MY CALL)', StationDefaultText(Settings, sfItuZone),
                     who + 'This contest''s values: the ITU zone');

         bench := TPrefsBench.Create;
         try
            CheckBoxes('5', '8', 'opened');
            CheckEquals('', string(bench.Form.lblStationProblem.Caption), who + 'no complaint');
            SaveWithName('ONE');
            CheckNotStated('another field saved');
            CheckBoxes('5', '8', 'after that save');

            bench.Form.edtMyCall.Text := 'DL1AAA';
            CheckBoxes('14', '28', 'another callsign typed');
            SaveWithName('TWO');
            CheckEquals('DL1AAA', my.Call, who + 'the callsign is saved');
            CheckNotStated('the callsign saved');

            bench.Form.edtMyZone.Text := '4';
            SaveWithName('THREE');
            CheckTrue(my.ZoneWasSet, who + 'a typed zone is the operator''s');
            CheckEquals('4', my.Zone, who + 'as typed');
            CheckEquals('4', StationDefaultText(Settings, sfZone), who + 'and says so elsewhere');
            bench.Form.edtMyCall.Text := 'NY4I';
            CheckBoxes('4', '8', 'the callsign changed under a typed zone');

            bench.Form.edtMyZone.Text := '';
            bench.Form.edtMyZone.OnExit(bench.Form.edtMyZone);
            CheckBoxes('5', '8', 'the typed zone cleared');
            SaveWithName('FOUR');
            CheckNotStated('cleared and saved');

            bench.Form.edtMyITUZone.Text := '7';
            SaveWithName('FIVE');
            CheckEquals(7, my.ItuZone, who + 'a typed ITU zone is saved');
            CheckFalse(my.ZoneWasSet, who + 'and the CQ zone is not touched by it');
            bench.Form.edtMyITUZone.Text := '';
            SaveWithName('SIX');
            CheckNotStated('the ITU zone cleared, saved from inside the box');
            CheckBoxes('5', '8', 'and both show again');
         finally
            bench.Free;
         end;
         end;
   finally
      CTY.ctyZoneMode := oldMode;
      live.Restore;
      live.Free;
   end;
end;

(* ISSUE 532. The pages saved by a routine of their own dropped a refused value
  and said nothing; the generated rows always named it. *)
procedure TPrefsPagesTests.Test_ARefusedEntryIsNamedOnEveryPage;
var
   bench: TPrefsBench;
   live: TLiveSnapshot;

   (* aBad in aBox of page aPage, with a good edit on another page. *)
   procedure Refused(const aCommand: string; aPage: TWinControl; aBox: TEdit;
                     const aBad, aGoodName: string);
   var
      good: string;
   begin
      good := string(aBox.Text);
      GBoxes := '';
      aBox.Text := UTF8Encode(aBad);
      bench.Form.edtMyName.Text := UTF8Encode(aGoodName);
      bench.Form.btnApply.Click;
      CheckEquals(TC_THESEENTRIESWEREACCEPTEDBEENSAVED + sLineBreak + sLineBreak +
                  aCommand + ' does not accept "' + aBad + '"' + sLineBreak + ' | ',
                  GBoxes, aCommand + ': named once, with its value');
      CheckTrue(bench.Form.HasEdits, aCommand + ': there is still something to save');
      CheckEquals(aBad, string(aBox.Text), aCommand + ': the value stays to be corrected');
      CheckEquals(aGoodName, Settings.My.Name, aCommand + ': the other page is saved');
      CheckTrue((bench.Form.tvNav.Selected <> nil) and
                (TNavNode(bench.Form.tvNav.Selected).Tag = aPage.Tag),
                aCommand + ': its page is chosen');

      GBoxes := '';
      aBox.Text := UTF8Encode(good);
      bench.Form.btnApply.Click;
      CheckEquals('', GBoxes, aCommand + ': corrected, nothing is said');
      CheckFalse(bench.Form.HasEdits, aCommand + ': and all is saved');
   end;

begin
   BeginTest('Test_ARefusedEntryIsNamedOnEveryPage');
   ClearContestCFGCommands;
   live := TLiveSnapshot.Create;
   bench := TPrefsBench.Create;
   try
      Refused('SERVER PORT', bench.Form.layNetwork, bench.Form.edtNetPort, 'abc', 'ONE');
      Refused('COMPUTER ID', bench.Form.layNetwork, bench.Form.edtNetComputerID, '7', 'TWO');
      Refused('WSJT-X BROADCAST PORT', bench.Form.layWSJTX, bench.Form.edtWSJTXPort,
              'abc', 'THREE');
      Refused('BAND MAP DISPLAY LIMIT', bench.Form.layBandMap, bench.Form.edtBandMapLimit,
              '5', 'FOUR');
      Refused('BAND MAP DECAY TIME', bench.Form.layBandMap, bench.Form.edtBandMapDecay,
              'abc', 'FIVE');
      Refused('BACKUP LOG FREQUENCY', bench.Form.layBackup, bench.Form.edtBackupEvery,
              'often', 'SIX');

      (* A hand-wired page and a generated row refused together: one box. *)
      GBoxes := '';
      bench.Form.edtNetPort.Text := 'abc';
      (bench.Find('gen_cw_ctrlj_codeSpeed', bench.Form) as TEdit).Text := 'fast';
      bench.Form.btnApply.Click;
      CheckTrue(Pos('SERVER PORT does not accept "abc"', GBoxes) > 0, 'both: the page''s');
      CheckTrue(Pos('CODE SPEED does not accept "fast"', GBoxes) > 0, 'both: the row''s');
      CheckEquals(Pos(' | ', GBoxes), Length(GBoxes) - 2, 'in one box: ' + GBoxes);

      (* Given up: nothing refused is left behind to be complained of. *)
      bench.Form.DiscardChanges;
      GBoxes := '';
      bench.Form.edtMyName.Text := 'SEVEN';
      bench.Form.btnApply.Click;
      CheckEquals('', GBoxes, 'canceled, then another edit saved: nothing is said');

      (* The untouched boxes are not written over a value changed meanwhile. *)
      Settings.Server.Address := '192.0.2.99';
      bench.Form.edtMyName.Text := 'EIGHT';
      bench.Form.btnApply.Click;
      CheckEquals('192.0.2.99', Settings.Server.Address, 'a box nobody edited writes nothing');
   finally
      bench.Free;
      live.Restore;
      live.Free;
   end;
end;

(* ISSUE 533, with the ARRL 160 open: it asks the station's country both at its
  set-up (which exchange) and at every QSO (does a DX country count). The
  running program's effects are on, as they are when Preferences is used. *)
procedure TPrefsPagesTests.Test_AClearedCountryIsTheCallsigns;
var
   bench: TPrefsBench;
   live: TLiveSnapshot;
   my: TMySettings;
   oldChanged: TSettingChanged;
   oldExchange: ExchangeType;
   oldContinent: ContinentType;
   oldSpeed: integer;
   oldEnabled: boolean;

   procedure SaveCountry(const aText: string);
   begin
      bench.Form.edtMyCountry.Text := UTF8Encode(aText);
      bench.Form.btnApply.Click;
      CheckEquals('', string(bench.Form.lblStationProblem.Caption), aText + ': no complaint');
      CheckFalse(bench.Form.HasEdits, aText + ': saved');
   end;

   (* What the contest would be set up with if TR4W started now. *)
   function ExchangeAtStart: ExchangeType;
   var
      session: TSessionDefaults;
   begin
      session := TSessionDefaults.Create;
      try
         ActiveContest(Contest).DescribeSession(CurrentStation, session);
         Result := session.Exchange;
      finally
         session.Free;
      end;
   end;

   procedure CheckContest(const aWhen: string; aCountsDX: boolean; aAtStart: ExchangeType);
   begin
      CheckTrue(ActiveContest(Contest).HasDXMultiplier = aCountsDX,
                aWhen + ': what counts follows the country at the next QSO');
      CheckEquals(Ord(aAtStart), Ord(ExchangeAtStart), aWhen + ': the exchange of the next start');
      CheckEquals(Ord(RSTDomesticOrDXQTHExchange), Ord(ContestSession.Exchange),
                  aWhen + ': the open log keeps the exchange it was set up with');
   end;

begin
   BeginTest('Test_AClearedCountryIsTheCallsigns');
   (* No exchange is on record here, so nothing is held (issue 535): what is
     tested is the station a contest is handed. *)
   ForgetOpenLogExchange;
   CheckTrue(ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
             PathDelim + 'target' + PathDelim + 'cty.dat', False, False, True),
             'the country file loads');
   my := Settings.My;
   ClearContestCFGCommands;
   live := TLiveSnapshot.Create;
   oldChanged := Settings.OnChanged;
   oldExchange := ContestSession.Exchange;
   oldContinent := MyContinent;
   oldSpeed := CodeSpeed;
   oldEnabled := CWEnabled;
   bench := nil;
   try
      InstallSettingsEffects;
      my.Call := 'NY4I';
      my.Country := '';
      bench := TPrefsBench.Create;
      Contest := ContestHandleOf(ARRL160);
      ContestSession.WriteExchange(RSTDomesticOrDXQTHExchange);
      ReleaseActiveContest;

      CheckEquals('K', my.Country, 'the callsign''s country');
      CheckFalse(my.CountryWasSet, 'not stated');
      CheckContest('from the callsign', True, RSTDomesticOrDXQTHExchange);

      SaveCountry('DL');
      CheckEquals('DL', my.Country, 'typed: in force');
      CheckTrue(my.CountryWasSet, 'and stated');
      CheckEquals(Ord(Europe), Ord(MyContinent), 'with its continent');
      CheckContest('typed', False, RSTDomesticQTHExchange);

      SaveCountry('');
      CheckEquals('K', my.Country, 'cleared: the callsign''s again, at once');
      CheckFalse(my.CountryWasSet, 'not stated');
      CheckEquals(Ord(NorthAmerica), Ord(MyContinent), 'and its continent');
      CheckContest('cleared', True, RSTDomesticOrDXQTHExchange);
      CheckEquals('K', string(bench.Form.edtMyCountry.Text), 'and the box shows it');
      CheckEquals(0, Pos('"Country" : "K"', ReadAllTextUTF8(TR4WConfigFileName)),
                  'the file does not hold it as stated');

      (* Shown, not stated: the next Save must not make it the operator's. *)
      bench.Form.edtMyCall.Text := 'DL1AAA';
      bench.Form.btnApply.Click;
      CheckEquals('DL', my.Country, 'another callsign saved: its country');
      CheckFalse(my.CountryWasSet, 'still not stated');
      CheckEquals('DL', string(bench.Form.edtMyCountry.Text), 'and the box follows');

      (* A country the open contest states is the contest's; the box is the
        station's. *)
      CheckTrue(ApplyContestStatement('MY COUNTRY', 'I'), 'the contest states one');
      bench.Form.DiscardChanges;
      SaveCountry('VE');
      SaveCountry('');
      CheckEquals('I', my.Country, 'the contest''s own country is not touched');
      CheckTrue(my.CountryWasSet, 'and is still stated');
   finally
      InstallTokenEffects;
      Settings.OnChanged := oldChanged;
      bench.Free;
      ClearContestCFGCommands;
      live.Restore;
      live.Free;
      ContestSession.WriteExchange(oldExchange);
      MyContinent := oldContinent;
      CodeSpeed := oldSpeed;
      CWEnabled := oldEnabled;
      ReleaseActiveContest;
   end;
end;

(* ISSUE 604. Every Save wrote the Station page's continent, changed or not, as the
  open log's own; a log under a callsign of another continent then kept it. *)
procedure TPrefsPagesTests.Test_ASaveStatesNoContinent;
var
   bench: TPrefsBench;
   live: TLiveSnapshot;
begin
   BeginTest('Test_ASaveStatesNoContinent');
   ClearContestCFGCommands;
   live := TLiveSnapshot.Create;
   bench := nil;
   try
      Settings.SetCommandStated('MY CONTINENT', False);
      CheckTrue(Settings.TrySetUnstated('MY CONTINENT', 'NA'), 'the station''s continent');
      bench := TPrefsBench.Create;
      CheckEquals('NA', string(bench.Form.cbxMyContinent.Text), 'on the page');
      bench.Form.edtMyName.Text := 'FOUR';
      bench.Form.btnApply.Click;
      CheckEquals('FOUR', Settings.My.Name, 'another edit is saved');
      CheckFalse(Settings.CommandIsStated('MY CONTINENT'), 'the log states no continent');
   finally
      bench.Free;
      Settings.SetCommandStated('MY CONTINENT', False);
      live.Restore;
      live.Free;
   end;
end;

(* ISSUE 535. The open log keeps the exchange it was set up with; Save says so
  when, and only when, the next start would choose another. *)
procedure TPrefsPagesTests.Test_ASaveSaysTheOpenLogKeepsItsExchange;
var
   bench: TPrefsBench;
   live: TLiveSnapshot;
   my: TMySettings;
   oldChanged: TSettingChanged;
   oldContinent: ContinentType;
   oldSpeed: integer;
   oldEnabled: boolean;

   function Expected(const aNames: string): string;
   begin
      Result := UnicodeFormat(SOpenLogKeepsExchange,
                              [aNames, ContestIdentity(ARRL160).DisplayName]) + ' | ';
   end;

   procedure SaveAndSee(const aExpected, aWhen: string);
   begin
      GBoxes := '';
      bench.Form.btnApply.Click;
      CheckFalse(bench.Form.HasEdits, aWhen + ': saved');
      CheckEquals(aExpected, GBoxes, aWhen);
   end;

   (* THE CONTEST'S RULE AT THE NEXT QSO: a US station takes DX countries, a DX
     station does not. It followed a new callsign at once, so a German station's
     '599 DL' was refused straight after a Save that promised otherwise. *)
   procedure Rules(aAsUS: boolean; const aWhen: string);
   begin
      CheckTrue(ActiveContest(Contest).HasDXMultiplier = aAsUS, aWhen);
   end;

begin
   BeginTest('Test_ASaveSaysTheOpenLogKeepsItsExchange');
   CheckTrue(ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
             PathDelim + 'target' + PathDelim + 'cty.dat', False, False, True),
             'the country file loads');
   my := Settings.My;
   ClearContestCFGCommands;
   live := TLiveSnapshot.Create;
   oldChanged := Settings.OnChanged;
   oldContinent := MyContinent;
   oldSpeed := CodeSpeed;
   oldEnabled := CWEnabled;
   bench := nil;
   try
      InstallSettingsEffects;
      my.Country := '';
      my.Zone := '';
      my.Call := 'NY4I';
      bench := TPrefsBench.Create;

      (* No log open. *)
      RecordOpenLogExchange;
      bench.Form.edtMyCall.Text := 'DL1AAA';
      SaveAndSee('', 'no log open');
      bench.Form.edtMyCall.Text := 'NY4I';
      SaveAndSee('', 'no log open, and back');

      Contest := ContestHandleOf(ARRL160);
      ReleaseActiveContest;
      RecordOpenLogExchange;
      Rules(True, 'opened by a US station');

      bench.Form.edtMyName.Text := 'ONE';
      SaveAndSee('', 'a name the contest does not use');
      bench.Form.edtMyCall.Text := 'K1ABC';
      SaveAndSee('', 'another US callsign: the same exchange');
      CheckEquals('K1ABC', CurrentStation.MyCall, 'the rules have the new callsign');

      bench.Form.edtMyCall.Text := 'DL1AAA';
      SaveAndSee(Expected('Callsign'), 'a DX callsign');
      Rules(True, 'and the log takes what it took');
      CheckEquals('DL', my.Country, 'the station itself has moved');
      CheckEquals('DL', string(AnsiString(LogStoreCurrentMyFacts.Country)), 'and a QSO records that');
      bench.Form.edtMyName.Text := 'TWO';
      SaveAndSee('', 'said once: the next Save changed nothing of it');
      bench.Form.edtMyCall.Text := 'G3ABC';
      SaveAndSee('', 'another DX callsign: the next start is as it was');
      bench.Form.edtMyCall.Text := 'NY4I';
      SaveAndSee('', 'back to the station the log was opened with');
      Rules(True, 'back');
      CheckEquals('NY4I', CurrentStation.MyCall, 'nothing is held');

      bench.Form.edtMyCountry.Text := 'DL';
      SaveAndSee(Expected('Country'), 'a typed country');

      Rules(True, 'a typed country: the log takes what it took');

      (* Started again on this log: the DX exchange is in force. *)
      ForgetOpenLogExchange;
      CheckEquals('DL', string(CurrentStation.MyCountry), 'a contest is set up for the station as it is');
      RecordOpenLogExchange;
      Rules(False, 'opened by a DX station');
      bench.Form.edtMyCountry.Text := '';
      SaveAndSee(Expected('Country'), 'the other way: DX to US');
      Rules(False, 'and it goes on taking a DX station''s exchange');
      bench.Form.edtMyCountry.Text := 'DL';
      SaveAndSee('', 'and back');

      (* A Save another page refuses says that; the one that goes through says
        this. One box each time. *)
      GBoxes := '';
      bench.Form.edtMyCountry.Text := '';
      bench.Form.edtNetPort.Text := 'abc';
      bench.Form.btnApply.Click;
      CheckEquals(0, Pos(Expected('Country'), GBoxes), 'refused: not said yet');
      CheckTrue(Pos('SERVER PORT', GBoxes) > 0, 'refused: the entry is');
      bench.Form.edtNetPort.Text := UTF8Encode(IntToStr(Settings.Server.Port));
      SaveAndSee(Expected('Country'), 'corrected: said now');
   finally
      InstallTokenEffects;
      Settings.OnChanged := oldChanged;
      bench.Free;
      ForgetOpenLogExchange;
      ClearContestCFGCommands;
      live.Restore;
      live.Free;
      MyContinent := oldContinent;
      CodeSpeed := oldSpeed;
      CWEnabled := oldEnabled;
      ReleaseActiveContest;
   end;
end;

(* EVERY REGISTERED CONTEST, asked by its own class what it would choose. The
  lists are printed: they say who can meet the notice. *)
procedure TPrefsPagesTests.Test_WhichContestsKeepAnExchange;
var
   live: TLiveSnapshot;
   my: TMySettings;
   oldChanged: TSettingChanged;
   oldContest: TContestHandle;
   oldContinent: ContinentType;
   oldMode: ZoneModeType;
   oldSpeed: integer;
   oldEnabled: boolean;
   byCountry, byCall, byState, noStateNeeded: string;
   countryCount, callCount, stateCount, total: integer;
   obj: TContestBase;
   handle: TContestHandle;

   procedure Home;
   begin
      my.Country := '';
      my.Zone := '';
      my.Call := 'NY4I';
      my.State := 'FL';
   end;

   (* The station changed by one value: is it said, and is nothing said when it
     is put back? *)
   function Said(const aCall, aState: string): boolean;
   var
      watch: TOpenLogExchangeWatch;
   begin
      Home;
      RecordOpenLogExchange;
      watch := TOpenLogExchangeWatch.Create;
      try
         CheckEquals('', watch.Notice, obj.DisplayName + ': nothing changed');
         my.Call := aCall;
         my.State := aState;
         Result := watch.Notice <> '';
      finally
         watch.Free;
      end;
      watch := TOpenLogExchangeWatch.Create;
      try
         Home;
         CheckEquals('', watch.Notice, obj.DisplayName + ': put back');
      finally
         watch.Free;
      end;
   end;

   procedure Note(aSaid: boolean; var aList: string; var aCount: integer);
   begin
      if aSaid then
         begin
         Inc(aCount);
         aList := aList + ' ' + ContestId(Contest) + ';';
         end;
   end;

begin
   BeginTest('Test_WhichContestsKeepAnExchange');
   CheckTrue(ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
             PathDelim + 'target' + PathDelim + 'cty.dat', False, False, True),
             'the country file loads');
   my := Settings.My;
   ClearContestCFGCommands;
   live := TLiveSnapshot.Create;
   oldChanged := Settings.OnChanged;
   oldContest := Contest;
   oldContinent := MyContinent;
   oldMode := CTY.ctyZoneMode;
   oldSpeed := CodeSpeed;
   oldEnabled := CWEnabled;
   countryCount := 0;
   callCount := 0;
   stateCount := 0;
   total := 0;
   try
      InstallSettingsEffects;
      my.Name := 'TOM';
      my.Section := 'WCF';
      my.Grid := 'EL88PA';
      my.FdClass := '3A';
      my.Prec := 'A';
      my.Check := '80';
      for handle in KnownContests do
         begin
         if ContestClassFor(handle) = nil then
            begin
            Continue;
            end;
         obj := ContestIdentity(handle);
         Contest := handle;
         ReleaseActiveContest;
         CTY.ctyZoneMode := obj.ZoneMode;
         Inc(total);
         Note(Said('DL1AAA', 'FL'), byCountry, countryCount);
         Note(Said('N4AAA', 'FL'), byCall, callCount);
         Note(Said('NY4I', 'GA'), byState, stateCount);
         (* A DX entrant, with no state and with the DX that New Contest takes:
           every contest answers. The Texas QSO Party raised an abstract method
           error here, and TR4W could not create that log. *)
         Said('DL1AAA', '');
         Said('DL1AAA', 'DX');

         (* AND IS IT TOLD THAT MY STATE IS EMPTY (issue 559)? *)
         ForgetOpenLogExchange;
         Home;
         my.State := '';
         CheckFalse(DXEntrantSendsNoState, obj.DisplayName + ': a US entrant needs its state');
         my.Call := 'DL1AAA';
         if DXEntrantSendsNoState then
            begin
            noStateNeeded := noStateNeeded + ' ' + ContestId(Contest) + ';';
            (* Outside the parties: one that asks a DX entrant for no state. *)
            CheckTrue(obj.IsUSQSOParty or (ContestId(Contest) = 'NEWEQP') or
                      (ContestId(Contest) = 'ARRL-160') or (ContestId(Contest) = 'TOEC') or
                      (ContestId(Contest) = 'ALRS-UA1DZ-CUP') or (ContestId(Contest) = 'DARC-XMAS') or
                      (not ContestExchangeCarriesDomesticQTH(obj)),
                      obj.DisplayName + ': asks a DX entrant for a state');
            end;
         end;
      WriteLn('   535 US to DX: ', countryCount, ' of ', total, ':', byCountry);
      WriteLn('   535 US to US: ', callCount, ' of ', total, ':', byCall);
      WriteLn('   535 FL to GA: ', stateCount, ' of ', total, ':', byState);
      WriteLn('   559 a DX entrant sends no state:', noStateNeeded);
      CheckTrue(Pos(' NEWEQP;', noStateNeeded) > 0, 'New England: DX');
      CheckTrue(Pos(' TEXAS QSO PARTY;', noStateNeeded) > 0, 'Texas: the prefix');
      CheckTrue(Pos(' VAQP;', noStateNeeded) > 0, 'Virginia: a number and DX');
      CheckTrue(Pos(' 7QP;', noStateNeeded) > 0, 'the 7QP: DX');
      CheckEquals(0, Pos(' CQMM;', noStateNeeded), 'the CQMM asks for a continent in MY STATE');

      CheckTrue(Pos(' ' + ContestId(ContestHandleOf(ARRL160)) + ';', byCountry) > 0,
                'the ARRL 160 chooses by country');
      CheckTrue(Pos(' ' + ContestId(ContestHandleOf(CQWWCW)) + ';', byCountry) > 0,
                'CQ WW CW: the zone in its messages');
      CheckEquals(0, Pos(' ' + ContestId(ContestHandleOf(CQWWSSB)) + ';', byCountry),
                  'CQ WW SSB: nothing it sends or asks for moves');
      CheckTrue(Pos(' NAQP-CW;', byState) > 0,
                'the NAQP CW: the state in its messages');
      CheckEquals(0, Pos(' NAQP-SSB;', byState),
                  'the NAQP SSB sends no message');
      CheckEquals(0, Pos(' ' + ContestId(ContestHandleOf(ARRL160)) + ';', byCall),
                  'the ARRL 160: another US callsign is the same exchange');
      CheckTrue(callCount < countryCount, 'a callsign alone is not enough for most');
   finally
      Contest := oldContest;
      CTY.ctyZoneMode := oldMode;
      InstallTokenEffects;
      Settings.OnChanged := oldChanged;
      ReleaseActiveContest;
      ForgetOpenLogExchange;
      live.Restore;
      live.Free;
      MyContinent := oldContinent;
      CodeSpeed := oldSpeed;
      CWEnabled := oldEnabled;
   end;
end;

(* ISSUE 592. A station value changed with the log open: while the messages are the
  ones set up with the old value, the log records the old value too. Every contest,
  every value, one at a time. *)
procedure TPrefsPagesTests.Test_592_WhatIsRecordedIsWhatIsSent;
const
   BEFORE: array[TStationFact] of string = (
      'FL', 'WCF', '5', '8', 'EL88PA', 'TOM', '3A', '80', 'A', '', 'NA-001',
      '33701', '1234', '1980', '10', 'H', '27', '27');
   AFTER: array[TStationFact] of string = (
      'GA', 'GA', '4', '7', 'EM73AA', 'BOB', '2B', '81', 'B', '', 'NA-002',
      '30301', '4321', '1981', '11', 'M', '9', '09');
var
   live: TLiveSnapshot;
   my: TMySettings;
   oldChanged: TSettingChanged;
   oldContest: TContestHandle;
   oldContinent: ContinentType;
   oldMode: ZoneModeType;
   oldSpeed: integer;
   oldEnabled: boolean;
   handle: TContestHandle;
   obj: TContestBase;
   fact: TStationFact;
   atStart, sentBefore, name: string;
   heldText: array[TStationFact] of string;
   heldCount: array[TStationFact] of integer;

   procedure SetFact(aFact: TStationFact; const aValue: string);
   begin
      CheckTrue(Settings.TrySetByCommand(StationFactCommand(aFact), aValue),
                StationFactCommand(aFact) + ' = ' + aValue);
   end;

   (* What a QSO logged now says we sent, and the zones it records. *)
   function SentNow: string;
   begin
      Result := SessionSentExchangeDisplayText(CW, Band20) + ' / ' +
                IntToStr(LogStoreCurrentMyFacts.CQZone) + ' ' +
                IntToStr(LogStoreCurrentMyFacts.ITUZone);
   end;

begin
   BeginTest('Test_592_WhatIsRecordedIsWhatIsSent');
   CheckTrue(ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
             PathDelim + 'target' + PathDelim + 'cty.dat', False, False, True),
             'the country file loads');
   my := Settings.My;
   ClearContestCFGCommands;
   live := TLiveSnapshot.Create;
   oldChanged := Settings.OnChanged;
   oldContest := Contest;
   oldContinent := MyContinent;
   oldMode := CTY.ctyZoneMode;
   oldSpeed := CodeSpeed;
   oldEnabled := CWEnabled;
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      heldText[fact] := '';
      heldCount[fact] := 0;
      end;
   try
      InstallSettingsEffects;
      ForgetOpenLogExchange;
      my.Country := '';
      my.Call := 'NY4I';
      for fact := Low(TStationFact) to High(TStationFact) do
         begin
         SetFact(fact, BEFORE[fact]);
         end;
      for handle in KnownContests do
         begin
         if ContestClassFor(handle) = nil then
            begin
            Continue;
            end;
         obj := ContestIdentity(handle);
         Contest := handle;
         ReleaseActiveContest;
         CTY.ctyZoneMode := obj.ZoneMode;
         RecordOpenLogExchange;
         atStart := ExchangeChoiceInForce;
         sentBefore := SentNow;
         for fact := Low(TStationFact) to High(TStationFact) do
            begin
            name := obj.DisplayName + ', ' + StationFactCommand(fact);
            SetFact(fact, AFTER[fact]);
            CheckEquals(atStart, ExchangeChoiceInForce, name + ': the contest goes on as it was');
            CheckEquals(AFTER[fact], my.ResolvedAtNextStart(fact), name + ': the setting is changed');
            if ExchangeChoiceNow <> atStart then
               begin
               CheckTrue(my.IsHeldForOpenLog(fact), name + ': held');
               CheckEquals(sentBefore, SentNow, name + ': recorded as it is sent');
               Inc(heldCount[fact]);
               if heldCount[fact] <= 8 then
                  begin
                  heldText[fact] := heldText[fact] + ' ' + ContestId(Contest) + ';';
                  end;
               end
            else
               begin
               CheckFalse(my.IsHeldForOpenLog(fact), name + ': no part of the exchange, not held');
               end;
            SetFact(fact, BEFORE[fact]);
            CheckFalse(my.IsHeldForOpenLog(fact), name + ': put back, not held');
            end;
         end;
      for fact := Low(TStationFact) to High(TStationFact) do
         begin
         WriteLn('   592 ', StationFactCommand(fact), ': ', heldCount[fact], heldText[fact]);
         end;
      CheckTrue(Pos(' ' + ContestId(ContestHandleOf(NZFIELDDAY)) + ';', heldText[sfBranchNumber]) > 0,
                'the Jock White branch number');

      (* The case it was found with, and two values at once: one sent, one not. *)
      Contest := ContestHandleOf(NZFIELDDAY);
      ReleaseActiveContest;
      RecordOpenLogExchange;
      SetFact(sfBranchNumber, '09');
      SetFact(sfGrid, 'EM73AA');
      CheckEquals('27', my.ResolvedBranchNumber, 'the branch the log was opened with');
      CheckEquals('EM73AA', my.ResolvedGrid, 'a grid it does not send is in force');
      CheckEquals('EM73AA', string(AnsiString(LogStoreCurrentMyFacts.Grid)), 'and recorded');

      (* The contest's own value, changed or taken away, is held just the same. *)
      CheckTrue(Settings.TryOverrideForContest('MY BRANCH NUMBER', '11'), 'the contest states one');
      CheckEquals('27', my.ResolvedBranchNumber, 'still the first');
      CheckEquals('11', my.ResolvedAtNextStart(sfBranchNumber), 'the next start: the contest''s');
      RecordOpenLogExchange;
      CheckEquals('11', my.ResolvedBranchNumber, 'started again');
      my.ClearContestOverride(sfBranchNumber);
      CheckEquals('11', my.ResolvedBranchNumber, 'taken away: held');
      CheckTrue(my.ResolvedIsContests(sfBranchNumber), 'as the contest''s');
      CheckFalse(my.HasContestOverride(sfBranchNumber), 'though it states none now');
      RecordOpenLogExchange;
      CheckEquals('09', my.ResolvedBranchNumber, 'started again: the station''s');

      (* A callsign in another country: the zone that is sent is the old call's. *)
      Contest := ContestHandleOf(CQWWCW);
      ReleaseActiveContest;
      CTY.ctyZoneMode := ContestIdentity(Contest).ZoneMode;
      my.Zone := '';
      RecordOpenLogExchange;
      CheckEquals('5', my.ResolvedZone, 'CQ WW from Florida');
      my.Call := 'DL1AAA';
      CheckEquals('14', my.Zone, 'the station has moved');
      CheckEquals('5', my.ResolvedZone, 'the log sends the zone in its messages');
      CheckEquals(5, LogStoreCurrentMyFacts.CQZone, 'and records it');
   finally
      Contest := oldContest;
      CTY.ctyZoneMode := oldMode;
      InstallTokenEffects;
      Settings.OnChanged := oldChanged;
      ReleaseActiveContest;
      ForgetOpenLogExchange;
      ClearContestCFGCommands;
      live.Restore;
      live.Free;
      MyContinent := oldContinent;
      CodeSpeed := oldSpeed;
      CWEnabled := oldEnabled;
   end;
end;

(* What the bench's file says of one profile's two radio mode: TRUE, FALSE, or
  '' when the profile states none. *)
function ProfileModeInFile(const aProfile: string): string;
var
   store: TRadioConfigStore;
   err: string;
   prof: TStationProfile;
begin
   Result := '(no profile)';
   store := TRadioConfigStore.Create;
   try
      if not LoadConfig(TR4WConfigFileName, store, nil, err) then
         begin
         Result := err;
         Exit;
         end;
      prof := store.FindProfile(aProfile);
      if prof <> nil then
         begin
         Result := '';
         if prof.TwoRadioModeStated then
            begin
            Result := string(BA[prof.TwoRadioMode]);
            end;
         end;
   finally
      store.Free;
   end;
end;

(* ISSUE 538. "SO2R enabled" of the profile in use and "Two radio mode" are one
  value, and nothing of it reaches the program before Save. *)
procedure TPrefsPagesTests.Test_TwoRadioModeIsTheProfilesInUse;
var
   bench: TPrefsBench;
   savedMode, savedDriven: boolean;
   oldChanged: TSettingChanged;

   procedure Boxes(aProfileBox, aModeBox: boolean; const aWhat: string);
   begin
      CheckTrue(bench.Form.chkSO2R.Checked = aProfileBox, aWhat + ': the profile''s box');
      CheckTrue(bench.Form.chkTwoRadioMode.Checked = aModeBox, aWhat + ': the page''s box');
      CheckTrue(bench.Form.chkAltDBuffer.Enabled = aModeBox, aWhat + ': the options under it');
   end;

   procedure ShowProfile(const aName: string);
   begin
      bench.Form.cbxProfile.ItemIndex := bench.Form.cbxProfile.Items.IndexOf(AnsiString(aName));
      bench.Form.cbxProfile.OnChange(bench.Form.cbxProfile);
   end;

begin
   BeginTest('Test_TwoRadioModeIsTheProfilesInUse');
   savedMode   := Settings.So2r.TwoRadioMode;
   savedDriven := KeyerSelectionIsProfileDriven;
   Settings.So2r.TwoRadioMode := False;
   (* Activate writes the radios' names on the main window. *)
   EnsureTestMainForm;
   oldChanged := Settings.OnChanged;
   InstallSettingsEffects;
   bench := TPrefsBench.Create('', True);
   try
      Boxes(False, False, 'as the station is');

      bench.Form.chkSO2R.Checked := True;
      Boxes(True, True, 'ticked on the profile');
      CheckTrue(bench.Form.HasEdits, 'waiting for Save');
      bench.Form.chkTwoRadioMode.Checked := False;
      Boxes(False, False, 'cleared on the page');
      bench.Form.chkTwoRadioMode.Checked := True;
      Boxes(True, True, 'ticked on the page');
      CheckFalse(Settings.So2r.TwoRadioMode, 'nothing is in force before Save');

      ShowProfile('TWO');
      Boxes(False, True, 'the other profile has its own');
      bench.Form.chkSO2R.Checked := True;
      bench.Form.chkTwoRadioMode.Checked := False;
      Boxes(True, False, 'and neither follows the other');
      ShowProfile('ONE');
      Boxes(False, False, 'the page''s box was the profile in use');

      bench.Form.DiscardChanges;
      Boxes(False, False, 'canceled');
      CheckFalse(Settings.So2r.TwoRadioMode, 'canceled: the mode is as it was');
      CheckFalse(bench.Form.HasEdits, 'canceled: nothing to save');
      ShowProfile('TWO');
      Boxes(False, False, 'canceled for the other profile too');

      (* SAVE. ApplyProfile, which closes and reopens the radios, is what sets
        KeyerSelectionIsProfileDriven: it stays False when it did not run. *)
      ShowProfile('ONE');
      bench.Form.chkSO2R.Checked := True;
      KeyerSelectionIsProfileDriven := False;
      bench.Form.btnApply.Click;
      CheckTrue(Settings.So2r.TwoRadioMode, 'saved: two radio mode is on');
      CheckFalse(KeyerSelectionIsProfileDriven, 'and the radios were not restarted');
      CheckEquals('TRUE', ProfileModeInFile('ONE'), 'the file: the profile in use');
      CheckEquals('FALSE', ProfileModeInFile('TWO'), 'the file: the other one');

      (* AN INACTIVE PROFILE'S BOX, saved. *)
      ShowProfile('TWO');
      bench.Form.chkSO2R.Checked := False;
      bench.Form.chkSO2R.Checked := True;
      bench.Form.chkSO2R.Checked := False;
      bench.Form.btnApply.Click;
      CheckTrue(Settings.So2r.TwoRadioMode, 'the other profile''s box is not the mode');

      (* A FUNCTION KEY (BOOLSWAP) or another position. *)
      CheckTrue(SetCFGCommandValue('TWO RADIO MODE', 'FALSE'), 'the command is taken');
      CheckEquals('FALSE', ProfileModeInFile('ONE'), 'and the profile in use records it');
      bench.Form.FormShow(nil);
      ShowProfile('ONE');
      Boxes(False, False, 'and the window shows it when it is opened again');
      SetCFGCommandValue('TWO RADIO MODE', 'TRUE');
      bench.Form.edtNetAddress.Text := '192.0.2.9';
      bench.Form.btnApply.Click;
      CheckTrue(Settings.So2r.TwoRadioMode, 'a Save of something else keeps it');
      CheckEquals('TRUE', ProfileModeInFile('ONE'), 'in the profile too');

      (* ACTIVATE. *)
      ShowProfile('TWO');
      bench.Form.btnActivate.Click;
      CheckTrue(KeyerSelectionIsProfileDriven, 'the profile was applied');
      CheckFalse(Settings.So2r.TwoRadioMode, 'TWO in use: off');
      Boxes(False, False, 'TWO in use');
      CheckEquals('TRUE', ProfileModeInFile('ONE'), 'ONE keeps its own');
      CheckEquals('FALSE', ProfileModeInFile('TWO'), 'and so does TWO');
      ShowProfile('ONE');
      bench.Form.btnActivate.Click;
      CheckTrue(Settings.So2r.TwoRadioMode, 'ONE in use again: on');
      Boxes(True, True, 'ONE in use');

      (* ON RADIO 2, an empty slot here, when the mode goes off: Alt-R would be
        refused from there, so radio 1 is active again. *)
      SwapRadios;
      CheckTrue(ActiveRadio = RadioTwo, 'swapped to a slot with no radio');
      ShowProfile('TWO');
      bench.Form.btnActivate.Click;
      CheckTrue(ActiveRadio = RadioOne, 'TWO in use: back on radio 1');
      SwapRadios;
      CheckTrue(ActiveRadio = RadioOne, 'and Alt-R is refused');
      ShowProfile('ONE');
      bench.Form.btnActivate.Click;

      (* AND BY SAVE, from either box, with no radio restarted. *)
      SwapRadios;
      CheckTrue(ActiveRadio = RadioTwo, 'on radio 2 again');
      KeyerSelectionIsProfileDriven := False;
      bench.Form.edtNetAddress.Text := '192.0.2.11';
      bench.Form.btnApply.Click;
      CheckTrue(ActiveRadio = RadioTwo, 'a Save that leaves the mode on stays on radio 2');
      bench.Form.chkTwoRadioMode.Checked := False;
      CheckTrue(ActiveRadio = RadioTwo, 'nothing before Save');
      bench.Form.btnApply.Click;
      CheckFalse(Settings.So2r.TwoRadioMode, 'saved: off');
      CheckTrue(ActiveRadio = RadioOne, 'and back on radio 1');
      bench.Form.chkSO2R.Checked := True;
      bench.Form.btnApply.Click;
      CheckTrue(ActiveRadio = RadioOne, 'the mode going on moves nothing');
      SwapRadios;
      CheckTrue(ActiveRadio = RadioTwo, 'on radio 2');
      bench.Form.chkSO2R.Checked := False;
      bench.Form.btnApply.Click;
      CheckTrue(ActiveRadio = RadioOne, 'the profile''s box does the same');
      CheckFalse(KeyerSelectionIsProfileDriven, 'and no radio was restarted');

      (* A FUNCTION KEY, and another position's message. *)
      SetCFGCommandValue('TWO RADIO MODE', 'TRUE');
      DupeInfoCall := 'W1AW';
      DupeInfoCallWindowState := diNotDupe;
      TR4WMainForm.pnlDupeInfoCall.Caption := 'W1AW OK!!';
      SetCFGCommandValue('TWO RADIO MODE', 'FALSE');
      CheckTrue(ActiveRadio = RadioOne, 'off while on radio 1: it stays there');
      CheckEquals('', string(DupeInfoCall), 'the call for the other radio is gone');
      CheckTrue(DupeInfoCallWindowState = diNone, 'and its color');
      CheckEquals('', string(TR4WMainForm.pnlDupeInfoCall.Caption), 'and its box');
      SetCFGCommandValue('TWO RADIO MODE', 'TRUE');
      SwapRadios;
      SetCFGCommandValue('TWO RADIO MODE', 'FALSE');
      CheckTrue(ActiveRadio = RadioOne, 'a function key on radio 2');
      SetCFGCommandValue('TWO RADIO MODE', 'TRUE');
      SwapRadios;
      ApplyPeerCommand('TWO RADIO MODE', 'FALSE');
      CheckTrue(ActiveRadio = RadioOne, 'another position, on radio 2');

      (* START-UP AND A LOG'S VALUES come before the effects are live. *)
      SetCFGCommandValue('TWO RADIO MODE', 'TRUE');
      SwapRadios;
      InstallTokenEffects;
      Settings.So2r.TwoRadioMode := False;
      CheckTrue(ActiveRadio = RadioTwo, 'not live: nothing is swapped');
      Settings.So2r.TwoRadioMode := True;
      InstallSettingsEffects;
      SwapRadios;
      CheckTrue(ActiveRadio = RadioOne, 'on radio 1 for the rest');
      bench.Form.FormShow(nil);

      (* A CONTEST THAT STATES IT keeps it to itself. *)
      CheckTrue(ApplyContestStatement('TWO RADIO MODE', 'FALSE'), 'the contest''s own');
      SaveSettings(TR4WConfigFileName, Settings);
      CheckFalse(Settings.So2r.TwoRadioMode, 'the contest has it off');
      CheckEquals('TRUE', ProfileModeInFile('ONE'), 'the profile is not rewritten');
      bench.Form.edtNetAddress.Text := '192.0.2.10';
      bench.Form.btnApply.Click;
      CheckEquals('TRUE', ProfileModeInFile('ONE'), 'nor by a Save in Preferences');
      CheckFalse(Settings.So2r.TwoRadioMode, 'and the contest still has it off');
   finally
      InstallTokenEffects;
      Settings.OnChanged := oldChanged;
      ClearContestCFGCommands;
      if ActiveRadio = RadioTwo then
         begin
         Settings.So2r.TwoRadioMode := True;
         SwapRadios;
         end;
      bench.Free;
      ReleaseTestMainForm;
      Settings.So2r.TwoRadioMode := savedMode;
      Settings.Server.Address := '';
      KeyerSelectionIsProfileDriven := savedDriven;
   end;
end;

(* THE FIRST START after the box began to work: files of every kind an earlier
  version wrote, each taken through the start-up steps. *)
(* NY4I, 2026-12-24: with the keyer unplugged, Edit did nothing. No row was
  selected. The window must open for a keyer that is not there. *)
procedure TPrefsPagesTests.Test_AnUnpluggedKeyerCanBeEdited;
var
   bench: TPrefsBench;
   editor: TfrmKeyerEdit;
   i: integer;
begin
   BeginTest('Test_AnUnpluggedKeyerCanBeEdited');
   bench := TPrefsBench.Create('', True);
   try
      CheckEquals(1, bench.Form.lstKeyers.Items.Count, 'the keyer is listed');
      CheckEquals(0, bench.Form.lstKeyers.ItemIndex, 'and selected, though nobody chose it');
      bench.Form.btnEditKeyer.OnClick(bench.Form.btnEditKeyer);
      editor := nil;
      for i := 0 to Screen.CustomFormCount - 1 do
         begin
         if (Screen.CustomForms[i] is TfrmKeyerEdit) and Screen.CustomForms[i].Visible then
            begin
            editor := TfrmKeyerEdit(Screen.CustomForms[i]);
            end;
         end;
      CheckTrue(editor <> nil, 'Edit opens its window');
      if editor <> nil then
         begin
         CheckEquals('Unplugged', string(editor.edtName.Text), 'for that keyer');
         CheckEquals(UNPLUGGED_PORT, SelectedTag(editor.cbxPort), 'its port is kept');
         CheckEquals(SKeyerOwnSidetone, string(editor.cbxWKSidetone.Text), 'none chosen');
         CheckEquals('', SelectedTag(editor.cbxWKSidetone), 'and none is saved');
         CheckTrue(editor.chkWKSidetoneEnable.Checked, 'a new keyer is heard');
         CheckFalse(editor.IsModified, 'looking at it changes nothing');
         editor.Close;
         end;
   finally
      bench.Free;
   end;
end;

procedure TPrefsPagesTests.Test_AnOlderFileKeepsItsTwoRadioMode;
var
   bench: TPrefsBench;
   savedMode: boolean;
   box, mode, radios: integer;

   procedure WriteFile(const aBox: string; aMode: boolean; const aRadio2, aActive: string);
   var
      profiles, on_: string;
   begin
      on_ := LowerCase(string(BA[aMode]));
      profiles := '[]';
      if aActive <> '' then
         begin
         profiles := '[{"name":"HOME","radio1":"A","radio2":"' + aRadio2 + '"' + aBox + '},' +
                     ' {"name":"AWAY","radio1":"A","radio2":""' + aBox + '}]';
         end;
      WriteAllTextUTF8(TR4WConfigFileName,
         '{"version":1,"general":{"activeProfile":"' + aActive + '"},' +
         ' "radios":[{"name":"A","registryId":"K3"},{"name":"B","registryId":"K3"}],' +
         ' "profiles":' + profiles + ',' +
         ' "settings":{"So2r":{"TwoRadioMode":' + on_ + '}}}');
   end;

   (* What uProgramMain and ApplyActiveProfileToConfigAtStartup do about it. *)
   procedure StartUp;
   var
      store: TRadioConfigStore;
      err: string;
   begin
      Settings.So2r.TwoRadioMode := False;
      LoadSettingsSection(TR4WConfigFileName, Settings);
      store := TRadioConfigStore.Create;
      try
         CheckTrue(LoadConfig(TR4WConfigFileName, store, nil, err), 'read: ' + err);
         StateTwoRadioModeAtStartup(store, nil);
      finally
         store.Free;
      end;
   end;

const
   BOXES: array[0..2] of string = ('', ',"so2rEnabled":false', ',"so2rEnabled":true');
   RADIO2: array[0..1] of string = ('', 'B');
var
   what, before, text: string;
begin
   BeginTest('Test_AnOlderFileKeepsItsTwoRadioMode');
   savedMode := Settings.So2r.TwoRadioMode;
   bench := TPrefsBench.Create;
   try
      for box := 0 to 2 do
         begin
         for mode := 0 to 1 do
            begin
            for radios := 0 to 1 do
               begin
               what := 'box "' + BOXES[box] + '", mode ' + string(BA[mode = 1]) +
                       ', ' + IntToStr(radios + 1) + ' radio(s)';
               WriteFile(BOXES[box], mode = 1, RADIO2[radios], 'HOME');
               StartUp;
               CheckTrue(Settings.So2r.TwoRadioMode = (mode = 1), what + ': unchanged');
               CheckEquals(string(BA[mode = 1]), ProfileModeInFile('HOME'), what + ': in use');
               CheckEquals(string(BA[mode = 1]), ProfileModeInFile('AWAY'), what + ': inactive');

               (* And again, from what was just written. *)
               before := ReadAllTextUTF8(TR4WConfigFileName);
               StartUp;
               CheckTrue(Settings.So2r.TwoRadioMode = (mode = 1), what + ': second start');
               CheckEquals(before, ReadAllTextUTF8(TR4WConfigFileName), what + ': not written again');
               end;
            end;
         end;

      (* NO PROFILE: the setting alone, and the file is not touched. *)
      for mode := 0 to 1 do
         begin
         WriteFile('', mode = 1, '', '');
         before := ReadAllTextUTF8(TR4WConfigFileName);
         StartUp;
         CheckTrue(Settings.So2r.TwoRadioMode = (mode = 1), 'no profile: unchanged');
         CheckEquals(before, ReadAllTextUTF8(TR4WConfigFileName), 'no profile: file as it was');
         end;

      (* A STATED PROFILE LEADS: the file names HOME, whose value differs from
        the settings section -- a program ended just after Activate. *)
      WriteFile(',"twoRadioMode":true', False, 'B', 'HOME');
      StartUp;
      CheckTrue(Settings.So2r.TwoRadioMode, 'the profile in use says on');

      (* AN OLDER TR4W OPENED THE FILE, where the operator turned it off: it
        writes the profiles without the key. *)
      text := ReadAllTextUTF8(TR4WConfigFileName);
      text := StringReplace(text, 'twoRadioMode', 'so2rEnabled', [rfReplaceAll]);
      WriteAllTextUTF8(TR4WConfigFileName, text);
      Settings.So2r.TwoRadioMode := False;
      SaveSettings(TR4WConfigFileName, Settings);
      CheckEquals('', ProfileModeInFile('HOME'), 'no value is written for it meanwhile');
      StartUp;
      CheckFalse(Settings.So2r.TwoRadioMode, 'and the present value wins again');
      CheckEquals('FALSE', ProfileModeInFile('HOME'), 'into the profile');
   finally
      bench.Free;
      Settings.So2r.TwoRadioMode := savedMode;
   end;
end;

(* tr4wconvert, run on a station that has profiles: an old ini's TWO RADIO MODE
  reaches the profile in use, or the next start would undo it. *)
procedure TPrefsPagesTests.Test_AConvertedTwoRadioModeReachesTheProfile;
var
   bench: TPrefsBench;
   fresh: TR4WSettings;
   report: TConvertReport;
   ini, err: string;
begin
   BeginTest('Test_AConvertedTwoRadioModeReachesTheProfile');
   bench := TPrefsBench.Create;
   fresh := TR4WSettings.Create;
   ini := TR4WConfigFileName + '.old.ini';
   try
      WriteAllTextUTF8(TR4WConfigFileName,
         '{"general":{"activeProfile":"HOME"},' +
         ' "profiles":[{"name":"HOME","twoRadioMode":false},' +
         '             {"name":"AWAY","twoRadioMode":false}],' +
         ' "settings":{"So2r":{"TwoRadioMode":false}}}');
      WriteAllTextUTF8(ini, '[COMMANDS]' + sLineBreak + 'TWO RADIO MODE=TRUE' + sLineBreak);
      CheckTrue(ConvertStationSettings(TR4WConfigFileName, ini, True, fresh, report, err),
                'converted: ' + err);
      CheckEquals('TRUE', ProfileModeInFile('HOME'), 'the profile in use');
      CheckEquals('FALSE', ProfileModeInFile('AWAY'), 'and only that one');
   finally
      DeleteFileIfExists(ini);
      fresh.Free;
      bench.Free;
   end;
end;

procedure TPrefsPagesTests.RunAllTests;
begin
   Test_AStateIsSavedWhateverTheParks;
   Test_TheStationPageHoldsItsFields;
   Test_TheSpecialCallsListFollowsAChange;
   Test_TheObserverIsAddedAndRemoved;
   Test_OneClusterIsInUseWhileAnotherIsNamed;
   Test_ASettingIsWrittenOnAChoiceOnly;
   Test_TheN1MMListenerFollowsASave;
   Test_ASaveRedrawsTheBandMap;
   Test_AnEditWaitsForSave;
   Test_NoControlReachesTheSettingsUnsaved;
   Test_ChoosingAProfileKeepsOtherEdits;
   Test_BothZonesAreTheStations;
   Test_ARefusedEntryIsNamedOnEveryPage;
   Test_AClearedCountryIsTheCallsigns;
   Test_ASaveStatesNoContinent;
   Test_ASaveSaysTheOpenLogKeepsItsExchange;
   Test_WhichContestsKeepAnExchange;
   Test_592_WhatIsRecordedIsWhatIsSent;
   Test_TwoRadioModeIsTheProfilesInUse;
   Test_AnUnpluggedKeyerCanBeEdited;
   Test_AnOlderFileKeepsItsTwoRadioMode;
   Test_AConvertedTwoRadioModeReachesTheProfile;
end;

end.
