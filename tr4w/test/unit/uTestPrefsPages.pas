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
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   IdTCPClient,
   uN1MMLogListener,
   uSpots,                (* SpotsList *)
   uMainForm,             (* MainElement *)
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
      constructor Create(const aCalls: string = '');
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

constructor TPrefsBench.Create(const aCalls: string);
begin
   inherited Create;
   Application.Initialize;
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
   Form := TPrefsForm.Create(nil);
end;

destructor TPrefsBench.Destroy;
begin
   FreeAndNil(Form);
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
end;

end.
