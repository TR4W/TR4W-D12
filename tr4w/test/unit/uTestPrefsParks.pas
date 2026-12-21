unit uTestPrefsParks;
{$I ..\..\src\tr4w.inc}

(*
  THE PARK LIST ON THE STATION PAGE (issue 398), and the special calls list
  that follows a right-click on a spot.

  Both drive the real Preferences form against a settings folder of the test's
  own, so a Save writes there and nowhere else. The rules of a typed park are
  uTestPOTAParkChoice's and the control's own behavior uTestParkListFrame's;
  here it is what Preferences makes of them: what is an edit, what Save keeps
  and refuses, and that it all fits the page.
*)

interface

uses
   uTR4WTestFramework;

type
   TPrefsParksTests = class(TTestCase)
   protected
      procedure Test_TheStoredListIsShownAndIsNoEdit;
      procedure Test_AddingAndRemovingAreEditsAndAreSaved;
      procedure Test_ATypedParkIsAddedBySave;
      procedure Test_ATypedTextThatIsNoParkRefusesTheSave;
      procedure Test_AStoredValueThatIsNoParkStaysToBeCorrected;
      procedure Test_AStoredPieceIsNeverTakenForAName;
      procedure Test_AnUntouchedValueIsNotRewritten;
      procedure Test_ReopeningShowsTheStoredList;
      procedure Test_EnterAddsAndStopsThere;
      procedure Test_ThePageHoldsTheList;
      procedure Test_TheSpecialCallsListFollowsAChange;
      procedure Test_TheObserverIsAddedAndRemoved;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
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
   uParkListFrame,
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
      FOldPark: string;
      FOldIota: string;
      FOldCalls: string;
      FOldContest: TContestHandle;
      FRedirected: boolean;
   public
      Form: TPrefsForm;
      constructor Create(const aPark: string; const aCalls: string = '');
      destructor Destroy; override;
      function  Parks: TfraParkList;
      procedure TypePark(const aText: string);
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

constructor TPrefsBench.Create(const aPark, aCalls: string);
begin
   inherited Create;
   Application.Initialize;
   FOldIni      := CharBufferText(TR4W_INI_FILENAME);
   FOldProvider := uSettingsLegacy.ActiveStoreProvider;
   FOldPark     := Settings.My.Park;
   FOldIota     := Settings.My.Iota;
   FOldCalls    := Settings.BandMap.SpecialCalls.Text;
   FOldContest  := Contest;

   FDir := CombinePath(TempDirectory, 'tr4wprefsparks_' + TGUID.NewGuid.ToString);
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
   Settings.My.Park := aPark;
   Settings.BandMap.SpecialCalls.Text := aCalls;
   Form := TPrefsForm.Create(nil);
end;

destructor TPrefsBench.Destroy;
begin
   FreeAndNil(Form);
   uSettingsLegacy.ActiveStoreProvider := FOldProvider;
   Contest := FOldContest;
   Settings.My.Park := FOldPark;
   Settings.My.Iota := FOldIota;
   Settings.BandMap.SpecialCalls.Text := FOldCalls;
   SetCharBuffer(TR4W_INI_FILENAME, FOldIni);
   DeleteFileIfExists(CombinePath(FDir, 'tr4w.json'));
   RemoveDir(FDir);
   inherited Destroy;
end;

function TPrefsBench.Parks: TfraParkList;
begin
   Result := Form.fraMyParks;
end;

procedure TPrefsBench.TypePark(const aText: string);
begin
   Parks.edtPark.Text := UTF8Encode(aText);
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

procedure TPrefsParksTests.Test_TheStoredListIsShownAndIsNoEdit;
var
   bench: TPrefsBench;
begin
   BeginTest('Test_TheStoredListIsShownAndIsNoEdit');
   bench := TPrefsBench.Create('US-1234,US-3432');
   try
      CheckEquals('US-1234,US-3432', bench.Parks.ParkList, 'the stored parks are the list');
      CheckEquals(2, bench.Parks.lstParks.Items.Count, 'one row each');
      CheckFalse(bench.Form.HasEdits, 'filling the page is no edit');
      CheckFalse(bench.Form.btnApply.Enabled, 'and there is nothing to save');

      (* The names arrive later, on their own: the rows change, the value does
        not. *)
      LoadTestParks;
      CheckTrue(Pos('Lake Louisa', string(bench.Parks.lstParks.Items[0])) > 0,
                'the park''s name is shown once it is known');
      CheckFalse(bench.Form.HasEdits, 'the names arriving is no edit');
      CheckFalse(bench.Form.btnApply.Enabled, 'and still nothing to save');
   finally
      bench.Free;
   end;
end;

procedure TPrefsParksTests.Test_AddingAndRemovingAreEditsAndAreSaved;
var
   bench: TPrefsBench;
begin
   BeginTest('Test_AddingAndRemovingAreEditsAndAreSaved');
   LoadTestParks;
   bench := TPrefsBench.Create('US-1234');
   try
      bench.TypePark('US-0100');
      bench.Parks.btnAdd.Click;
      CheckTrue(bench.Form.HasEdits, 'a park added is an edit');
      CheckTrue(bench.Form.btnApply.Enabled, 'which Save is offered for');
      CheckEquals('US-1234', Settings.My.Park, 'nothing is stored before Save');

      bench.Form.btnApply.Click;
      CheckEquals('US-1234,US-0100', Settings.My.Park, 'Save stores the comma list');
      CheckFalse(bench.Form.HasEdits, 'and the page is clean');
      CheckFalse(bench.Form.btnApply.Enabled, 'with nothing left to save');

      bench.Parks.lstParks.ItemIndex := 0;
      bench.Parks.btnRemove.Click;
      CheckTrue(bench.Form.HasEdits, 'a park removed is an edit');
      bench.Parks.lstParks.ItemIndex := 0;
      bench.Parks.btnRemove.Click;
      bench.Form.btnApply.Click;
      CheckEquals('', Settings.My.Park, 'the last park removed leaves no park');
   finally
      bench.Free;
   end;
end;

procedure TPrefsParksTests.Test_ATypedParkIsAddedBySave;
var
   bench: TPrefsBench;
begin
   BeginTest('Test_ATypedParkIsAddedBySave');
   LoadTestParks;
   bench := TPrefsBench.Create('US-1234');
   try
      bench.TypePark('US-0014, us-0100');
      CheckTrue(bench.Form.btnApply.Enabled, 'typed and not added: Save is offered');
      CheckFalse(bench.Form.HasEdits, 'though the value has not changed');
      bench.TypePark('');
      CheckFalse(bench.Form.btnApply.Enabled, 'a search given up is nothing to save');

      bench.TypePark('US-0014, us-0100');
      bench.Form.btnApply.Click;
      CheckEquals('US-1234,US-0014,US-0100', Settings.My.Park, 'Save adds them');
      CheckEquals('', string(bench.Parks.edtPark.Text), 'and empties the box');
      CheckFalse(bench.Form.btnApply.Enabled, 'nothing is left to save');
   finally
      bench.Free;
   end;
end;

procedure TPrefsParksTests.Test_ATypedTextThatIsNoParkRefusesTheSave;
var
   bench: TPrefsBench;
begin
   BeginTest('Test_ATypedTextThatIsNoParkRefusesTheSave');
   LoadTestParks;
   bench := TPrefsBench.Create('US-1234');
   try
      bench.Form.edtMyIOTA.Text := 'NA-001';
      bench.TypePark('nowhere at all');
      bench.Form.btnApply.Click;
      CheckEquals('US-1234', Settings.My.Park, 'nothing is stored');
      CheckTrue(bench.Form.HasEdits, 'the page keeps its edits');
      CheckEquals('nowhere at all', string(bench.Parks.edtPark.Text), 'the text stays');
      CheckTrue(bench.Parks.edtPark.Font.Color = clRed, 'marked');
      CheckTrue(Pos('nowhere at all', string(bench.Form.lblStationProblem.Caption)) > 0,
                'and the page says why: ' + string(bench.Form.lblStationProblem.Caption));

      bench.TypePark('');
      CheckTrue(bench.Parks.edtPark.Font.Color <> clRed, 'cleared, the mark goes');
      CheckEquals('', string(bench.Form.lblStationProblem.Caption), 'and the reason');
      bench.Form.btnApply.Click;
      CheckFalse(bench.Form.HasEdits, 'and Save saves');
   finally
      bench.Free;
   end;
end;

procedure TPrefsParksTests.Test_AStoredValueThatIsNoParkStaysToBeCorrected;
var
   bench: TPrefsBench;
begin
   BeginTest('Test_AStoredValueThatIsNoParkStaysToBeCorrected');
   LoadTestParks;
   bench := TPrefsBench.Create('US-1234,abcdedf');
   try
      CheckEquals('US-1234', bench.Parks.ParkList, 'the good one is listed');
      CheckEquals('abcdedf', string(bench.Parks.edtPark.Text), 'the other is in the box');
      CheckEquals('US-1234,abcdedf', bench.Parks.ValueToStore, 'the value is untouched');
      CheckFalse(bench.Form.HasEdits, 'showing it is no edit');
      CheckFalse(bench.Form.btnApply.Enabled, 'and nothing was typed');
      CheckTrue(bench.Form.lblStationProblem.Caption <> '', 'it is named as loaded');

      bench.TypePark('');
      CheckTrue(bench.Form.HasEdits, 'deleting it is an edit');
      bench.Form.btnApply.Click;
      CheckEquals('US-1234', Settings.My.Park, 'and Save stores what is left');
   finally
      bench.Free;
   end;
end;

(* 'louisa' finds exactly one park by its name. Stored, it is a bad value to be
  shown; typed and not chosen, it is a search. A save makes neither a park. *)
procedure TPrefsParksTests.Test_AStoredPieceIsNeverTakenForAName;
var
   bench: TPrefsBench;
begin
   BeginTest('Test_AStoredPieceIsNeverTakenForAName');
   LoadTestParks;
   bench := TPrefsBench.Create('US-0100,louisa');
   try
      CheckEquals(1, bench.Parks.lstMatches.Items.Count, 'the text finds one park');
      bench.Form.edtMyIOTA.Text := 'NA-001';
      bench.Form.btnApply.Click;
      CheckEquals('US-0100,louisa', Settings.My.Park, 'the stored value is not changed');
      CheckEquals('US-0100', bench.Parks.ParkList, 'no park was added');
      CheckTrue(bench.Form.HasEdits, 'the save is refused');
      CheckTrue(bench.Form.lblStationProblem.Caption <> '', 'and the page says why');
      CheckTrue(bench.Parks.edtPark.Font.Color = clRed, 'with the text marked');

      bench.TypePark('lake louisa');
      bench.Form.btnApply.Click;
      CheckEquals('US-0100', bench.Parks.ParkList, 'a name typed and not chosen is not added');
      CheckEquals('US-0100,louisa', Settings.My.Park, 'nor stored');

      bench.Parks.btnAdd.Click;
      bench.Form.btnApply.Click;
      CheckEquals('US-0100,US-1234', Settings.My.Park, 'chosen with Add, it is');
   finally
      bench.Free;
   end;
end;

procedure TPrefsParksTests.Test_AnUntouchedValueIsNotRewritten;
var
   bench: TPrefsBench;
begin
   BeginTest('Test_AnUntouchedValueIsNotRewritten');
   LoadTestParks;
   bench := TPrefsBench.Create('us-1234, us-0100');
   try
      CheckEquals('US-1234,US-0100', bench.Parks.ParkList, 'shown the list''s way');
      bench.Form.edtMyIOTA.Text := 'NA-001';
      bench.Form.btnApply.Click;
      CheckFalse(bench.Form.HasEdits, 'saved');
      CheckEquals('us-1234, us-0100', Settings.My.Park,
                  'a save of another field leaves the stored text alone');
   finally
      bench.Free;
   end;
end;

procedure TPrefsParksTests.Test_ReopeningShowsTheStoredList;
var
   bench: TPrefsBench;
begin
   BeginTest('Test_ReopeningShowsTheStoredList');
   LoadTestParks;
   bench := TPrefsBench.Create('US-1234');
   try
      ShowOffScreen(bench.Form);
      bench.TypePark('nowhere at all');
      bench.Parks.btnAdd.Click;
      (* Hidden, as OK and the X leave this cached form; opened again. *)
      bench.Form.Hide;
      Settings.My.Park := 'US-0014';
      bench.Form.Show;
      Application.ProcessMessages;
      CheckEquals('US-0014', bench.Parks.ParkList, 'the value in force now');
      CheckEquals('', string(bench.Parks.edtPark.Text), 'no text from last time');
      CheckEquals('', string(bench.Parks.lblStatus.Caption), 'and no message');
      CheckFalse(bench.Form.btnApply.Enabled, 'nothing to save');
   finally
      bench.Free;
   end;
end;

procedure TPrefsParksTests.Test_EnterAddsAndStopsThere;
var
   bench: TPrefsBench;
   key: Word;
begin
   BeginTest('Test_EnterAddsAndStopsThere');
   LoadTestParks;
   bench := TPrefsBench.Create('');
   try
      bench.TypePark('US-0014');
      key := VK_RETURN;
      bench.Parks.edtPark.OnKeyDown(bench.Parks.edtPark, key, []);
      CheckEquals('US-0014', bench.Parks.ParkList, 'Enter adds the park');
      CheckEquals(0, integer(key), 'and is used up: Save and close is not pressed');

      key := VK_RETURN;
      bench.Parks.edtPark.OnKeyDown(bench.Parks.edtPark, key, []);
      CheckEquals(integer(VK_RETURN), integer(key), 'in an empty box it goes on to the window');
   finally
      bench.Free;
   end;
end;

procedure TPrefsParksTests.Test_ThePageHoldsTheList;
var
   bench: TPrefsBench;
   page: TWinControl;
   i, j: integer;
   a, b: TControl;
   overlap: TRect;

   procedure CheckInside(aControl: TControl);
   begin
      CheckTrue((aControl.Left >= 0) and (aControl.Top >= 0) and
                (aControl.Left + aControl.Width <= aControl.Parent.ClientWidth) and
                (aControl.Top + aControl.Height <= aControl.Parent.ClientHeight),
                Format('%s (%d,%d %dx%d) is inside its panel (%dx%d)',
                       [string(aControl.Name), aControl.Left, aControl.Top,
                        aControl.Width, aControl.Height,
                        aControl.Parent.ClientWidth, aControl.Parent.ClientHeight]));
   end;

begin
   BeginTest('Test_ThePageHoldsTheList');
   LoadTestParks;
   bench := TPrefsBench.Create('US-1234,US-0014');
   try
      ShowOffScreen(bench.Form);
      bench.ShowPage(bench.Form.layStation);
      page := bench.Form.PageHost(bench.Form.layStation);
      CheckTrue(bench.Parks.IsVisible, 'the list is on the Station page');

      CheckInside(bench.Parks.pnlStatus);
      CheckInside(bench.Parks.lstMatches);
      CheckInside(bench.Parks.pnlAdd);
      CheckInside(bench.Parks.btnAdd);
      CheckInside(bench.Parks.btnRemove);
      CheckTrue(bench.Parks.lstMatches.Height >=
                2 * bench.Parks.lstMatches.ItemHeight,
                Format('the matches have rows to show (%d px, a row %d)',
                       [bench.Parks.lstMatches.Height, bench.Parks.lstMatches.ItemHeight]));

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

      (* The reason for a refused save is on screen as the page opens, and so
        is the whole list. *)
      CheckTrue(bench.Form.pnlMyParks.Top + bench.Form.pnlMyParks.Height <= page.ClientHeight,
                Format('the list ends at %d, the page shows %d',
                       [bench.Form.pnlMyParks.Top + bench.Form.pnlMyParks.Height,
                        page.ClientHeight]));
      CheckTrue(bench.Form.lblStationProblem.Top + bench.Form.lblStationProblem.Height
                <= page.ClientHeight,
                Format('the reason ends at %d, the page shows %d',
                       [bench.Form.lblStationProblem.Top + bench.Form.lblStationProblem.Height,
                        page.ClientHeight]));

      (* The longest reason, in the room it has. *)
      bench.TypePark('US-, XX-12, some other text');
      bench.Form.btnApply.Click;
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

procedure TPrefsParksTests.Test_TheSpecialCallsListFollowsAChange;
var
   bench: TPrefsBench;
   grid: TStringGrid;
   callBox, noteBox: TCustomEdit;
   before: integer;
begin
   BeginTest('Test_TheSpecialCallsListFollowsAChange');
   bench := TPrefsBench.Create('', 'K1ABC club friend' + LineEnding + 'W9XYZ' + LineEnding);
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
   bench := TPrefsBench.Create('', '');
   try
      CheckEquals(before + 1, SpecialCallsObserverCount, 'the form listens, once');
      FreeAndNil(bench.Form);
      CheckEquals(before, SpecialCallsObserverCount, 'freed, it does not');
      CheckTrue(Toggle('N4AF'), 'added with no form to tell');
   finally
      bench.Free;
   end;
end;

procedure TPrefsParksTests.Test_TheObserverIsAddedAndRemoved;
var
   bench: TPrefsBench;
   counter: TCounter;
   call: string;
   saved: boolean;
begin
   BeginTest('Test_TheObserverIsAddedAndRemoved');
   counter := TCounter.Create;
   bench := TPrefsBench.Create('', '');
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

procedure TPrefsParksTests.RunAllTests;
begin
   Test_TheStoredListIsShownAndIsNoEdit;
   Test_AddingAndRemovingAreEditsAndAreSaved;
   Test_ATypedParkIsAddedBySave;
   Test_ATypedTextThatIsNoParkRefusesTheSave;
   Test_AStoredValueThatIsNoParkStaysToBeCorrected;
   Test_AStoredPieceIsNeverTakenForAName;
   Test_AnUntouchedValueIsNotRewritten;
   Test_ReopeningShowsTheStoredList;
   Test_EnterAddsAndStopsThere;
   Test_ThePageHoldsTheList;
   Test_TheSpecialCallsListFollowsAChange;
   Test_TheObserverIsAddedAndRemoved;
end;

end.
