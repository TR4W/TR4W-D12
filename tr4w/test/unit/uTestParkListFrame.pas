(*
  THE PARK LIST CONTROL, AND NEW CONTEST WITH IT (issue 398, 2026-12-20).

  The rules it renders are uTestPOTAParkChoice's. Here: the streamed frame's
  own wiring, driven through its events as an operator drives them, and New
  Contest's Activator box -- what the row answers, what is queued, what OK
  does, and where the rows after the list go.
*)
unit uTestParkListFrame;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework,
   uParkListFrame,
   uNewContestForm;

type
   TParkListFrameTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      FChanges: integer;
      procedure CountChange(Sender: TObject);
      procedure TypeIn(aFrame: TfraParkList; const aText: string);
      function  PressEnter(aFrame: TfraParkList): boolean;
      function  NewActivation: TfrmNewContest;
      procedure FreeActivation(aForm: TfrmNewContest);

      procedure Test_SearchThenPick;
      procedure Test_SeveralReferencesAtOnce;
      procedure Test_ABadReferenceIsRefusedOnTheSpot;
      procedure Test_AnUnlistedParkIsAddedWithAWarning;
      procedure Test_RemovingRaisesTheChange;
      procedure Test_CommitTakesWhatIsTyped;
      procedure Test_NewContestShowsTheListForAnActivator;
      procedure Test_NewContestOKKeepsATypedPark;
      procedure Test_TheNextRowIsUnderTheList;
   end;

implementation

uses
   SysUtils,
   Forms,
   Controls,
   LCLType,
   VC,
   uContestBase,
   uContestRegistry,
   uNewContest,
   uTestContestObjects,   (* ShippedDomDir *)
   uTestPOTAParkChoice;   (* LoadTestParks *)

procedure TParkListFrameTests.CountChange(Sender: TObject);
begin
   Inc(FChanges);
end;

(* Types aText, through the box's own event so a lost wiring fails here. *)
procedure TParkListFrameTests.TypeIn(aFrame: TfraParkList; const aText: string);
begin
   aFrame.edtPark.Text := UTF8Encode(aText);
   aFrame.edtPark.OnChange(aFrame.edtPark);
end;

(* Enter in the box; True when it was consumed, so OK is not pressed too. *)
function TParkListFrameTests.PressEnter(aFrame: TfraParkList): boolean;
var
   key: Word;
begin
   key := VK_RETURN;
   aFrame.edtPark.OnKeyDown(aFrame.edtPark, key, []);
   Result := key = 0;
end;

procedure TParkListFrameTests.Test_SearchThenPick;
var
   frame: TfraParkList;
begin
   BeginTest('Test_SearchThenPick');
   LoadTestParks;
   FChanges := 0;
   frame := TfraParkList.Create(nil);
   try
      frame.OnParksChanged := CountChange;
      TypeIn(frame, 'cumberland');
      CheckEquals(2, frame.lstMatches.Items.Count, 'two parks match');
      CheckTrue(PressEnter(frame), 'Enter is taken');
      CheckEquals('', frame.ParkList, 'but two matches are not chosen between');
      CheckTrue(frame.lblStatus.Caption <> '', 'and the operator is told');

      frame.lstMatches.ItemIndex := 0;
      frame.lstMatches.OnDblClick(frame.lstMatches);
      CheckEquals('US-0014', frame.ParkList, 'the park picked');
      CheckEquals('US-0014  Cumberland Gap National Historical Park (US-KY, US-TN, US-VA)',
                  string(frame.lstParks.Items[0]), 'shown with its name and places');
      CheckEquals('', string(frame.edtPark.Text), 'the search is done with');
      CheckEquals(0, frame.lstMatches.Items.Count, 'and its matches');
      CheckEquals(1, FChanges, 'one change told');
      CheckEquals(1, Length(frame.ChosenParks), 'the parks can be read');

      CheckFalse(PressEnter(frame), 'Enter in an empty box is left for OK');
   finally
      frame.Free;
   end;
end;

procedure TParkListFrameTests.Test_SeveralReferencesAtOnce;
var
   frame: TfraParkList;
begin
   BeginTest('Test_SeveralReferencesAtOnce');
   LoadTestParks;
   FChanges := 0;
   frame := TfraParkList.Create(nil);
   try
      frame.OnParksChanged := CountChange;
      TypeIn(frame, 'US-1234 us-0014, CA-0014');
      CheckTrue(PressEnter(frame), 'Enter is taken');
      CheckEquals('US-1234,US-0014,CA-0014', frame.ParkList, 'all three, with commas');
      CheckEquals(1, FChanges, 'one change for the lot');
      TypeIn(frame, 'us1234');
      frame.btnAdd.OnClick(frame.btnAdd);
      CheckEquals('US-1234,US-0014,CA-0014', frame.ParkList, 'not twice');
      CheckEquals(1, FChanges, 'and nothing changed');
   finally
      frame.Free;
   end;
end;

procedure TParkListFrameTests.Test_ABadReferenceIsRefusedOnTheSpot;
var
   frame: TfraParkList;
begin
   BeginTest('Test_ABadReferenceIsRefusedOnTheSpot');
   LoadTestParks;
   frame := TfraParkList.Create(nil);
   try
      TypeIn(frame, 'US-1234 US-12');
      PressEnter(frame);
      CheckEquals('US-1234', frame.ParkList, 'the good one');
      CheckEquals('US-12', string(frame.edtPark.Text), 'the bad one stays, to be corrected');
      CheckTrue(Pos('US-12', string(frame.lblStatus.Caption)) > 0, 'and is named');
   finally
      frame.Free;
   end;
end;

procedure TParkListFrameTests.Test_AnUnlistedParkIsAddedWithAWarning;
var
   frame: TfraParkList;
begin
   BeginTest('Test_AnUnlistedParkIsAddedWithAWarning');
   LoadTestParks;
   frame := TfraParkList.Create(nil);
   try
      TypeIn(frame, 'US-9999');
      PressEnter(frame);
      CheckEquals('US-9999', frame.ParkList, 'added');
      CheckTrue(Pos('US-9999', string(frame.lblStatus.Caption)) > 0, 'with a warning');
   finally
      frame.Free;
   end;
end;

procedure TParkListFrameTests.Test_RemovingRaisesTheChange;
var
   frame: TfraParkList;
begin
   BeginTest('Test_RemovingRaisesTheChange');
   LoadTestParks;
   frame := TfraParkList.Create(nil);
   try
      frame.SetParkList('US-1234,US-0014');
      CheckEquals('US-1234,US-0014', frame.ParkList, 'a stored value');
      frame.OnParksChanged := CountChange;
      FChanges := 0;
      frame.lstParks.ItemIndex := 0;
      frame.btnRemove.OnClick(frame.btnRemove);
      CheckEquals('US-0014', frame.ParkList, 'the selected one is gone');
      CheckEquals(1, FChanges, 'and the change is told');
      CheckEquals(1, frame.lstParks.Items.Count, 'and shown');
      frame.SetParkList('');
      CheckEquals(0, frame.lstParks.Items.Count, 'an empty value empties the list');
      CheckEquals(2, FChanges, 'and tells it');
      frame.SetParkList('');
      CheckEquals(2, FChanges, 'the same list is no change');
   finally
      frame.Free;
   end;
end;

procedure TParkListFrameTests.Test_CommitTakesWhatIsTyped;
var
   frame: TfraParkList;
begin
   BeginTest('Test_CommitTakesWhatIsTyped');
   LoadTestParks;
   frame := TfraParkList.Create(nil);
   try
      CheckTrue(frame.CommitTyped, 'nothing typed is nothing to do');
      TypeIn(frame, 'US-1234');
      CheckTrue(frame.CommitTyped, 'a reference is added');
      CheckEquals('US-1234', frame.ParkList, 'and is in the list');
      TypeIn(frame, 'US-12');
      CheckFalse(frame.CommitTyped, 'a bad one is not passed over');
      TypeIn(frame, 'cumberland');
      CheckFalse(frame.CommitTyped, 'nor a search with no park chosen');
   finally
      frame.Free;
   end;
end;

(* New Contest with POTA chosen and Activator ticked. *)
function TParkListFrameTests.NewActivation: TfrmNewContest;
var
   i: integer;
begin
   Application.Initialize;
   Result := TfrmNewContest.Create(nil);
   AttachNewContestForm(Result, ShippedDomDir);
   Result.SetMyCall('NY4I');
   Result.edtContestFilter.Text := ContestIdentity(ContestHandleOf(POTA)).DisplayName;
   Result.edtContestFilter.OnChange(Result.edtContestFilter);
   for i := 0 to Result.lstContests.Items.Count - 1 do
      begin
      Result.lstContests.ItemIndex := i;
      Result.lstContests.OnSelectionChange(Result.lstContests, True);
      if Result.SelectedContest = ContestHandleOf(POTA) then
         begin
         Break;
         end;
      end;
   Result.chkIAmIn.Checked := True;
   Result.chkIAmIn.OnChange(Result.chkIAmIn);
end;

procedure TParkListFrameTests.FreeActivation(aForm: TfrmNewContest);
begin
   DetachNewContestForm;
   aForm.Free;
end;

procedure TParkListFrameTests.Test_NewContestShowsTheListForAnActivator;
var
   form: TfrmNewContest;
begin
   BeginTest('Test_NewContestShowsTheListForAnActivator');
   LoadTestParks;
   form := NewActivation;
   try
      CheckTrue(form.ParkListShown <> nil, 'the park list is up');
      if form.ParkListShown = nil then
         begin
         Exit;
         end;
      (* Whatever this station's own MY PARK gave it. *)
      form.ParkListShown.SetParkList('');
      BeginNewContest;
      CheckFalse(form.btnOK.Enabled, 'no park, no OK');
      TypeIn(form.ParkListShown, 'US-1234 US-0014');
      PressEnter(form.ParkListShown);
      CheckEquals('US-1234,US-0014', form.RowText(1), 'the row answers the comma list');
      CheckTrue(form.btnOK.Enabled, 'and OK is legal as soon as it does');
      CheckEquals('', ContestIdentity(ContestHandleOf(POTA)).NewContestValueRefusal(
                         ncfMyPark, form.RowText(1)), 'the contest takes it');
      CheckTrue(ContestIdentity(ContestHandleOf(POTA)).NewContestValueRefusal(
                         ncfMyPark, 'US-1234 US-0014') <> '', 'and refuses the spaces');

      form.chkIAmIn.Checked := False;
      form.chkIAmIn.OnChange(form.chkIAmIn);
      CheckTrue(form.ParkListShown = nil, 'gone when the box is cleared');
      CheckEquals('', form.RowText(1), 'with its parks');
   finally
      FreeActivation(form);
   end;
end;

procedure TParkListFrameTests.Test_NewContestOKKeepsATypedPark;
var
   form: TfrmNewContest;
begin
   BeginTest('Test_NewContestOKKeepsATypedPark');
   LoadTestParks;
   form := NewActivation;
   try
      if form.ParkListShown = nil then
         begin
         CheckTrue(False, 'the park list is up');
         Exit;
         end;
      form.ParkListShown.SetParkList('US-1234');
      TypeIn(form.ParkListShown, 'US-00');
      form.btnOK.OnClick(form.btnOK);
      CheckEquals(Ord(mrNone), Ord(form.ModalResult), 'OK waits for a bad reference');
      TypeIn(form.ParkListShown, 'US-0014');
      form.btnOK.OnClick(form.btnOK);
      CheckEquals(Ord(mrOk), Ord(form.ModalResult), 'and goes on with a good one');
      CheckEquals('US-1234,US-0014', form.RowText(1), 'which was added');
   finally
      FreeActivation(form);
   end;
end;

(* THE ROW ISSUE 400 ADDS goes directly under the list, and the CATEGORY rows
  after it, all inside the form. *)
procedure TParkListFrameTests.Test_TheNextRowIsUnderTheList;
var
   form: TfrmNewContest;
   plain: integer;
   tall: integer;
   bottom: integer;
begin
   BeginTest('Test_TheNextRowIsUnderTheList');
   LoadTestParks;
   form := NewActivation;
   try
      if form.ParkListShown = nil then
         begin
         CheckTrue(False, 'the park list is up');
         Exit;
         end;
      bottom := form.ParkListShown.Top + form.ParkListShown.Height;
      form.EnableRow(2, 'NEXT');
      CheckTrue(form.RowTop(2) >= bottom, 'the next row clears the list');
      CheckTrue(form.RowTop(2) <= bottom + 20, 'and is directly under it');
      CheckTrue(form.RowTop(4) >= form.RowTop(2) + 20, 'the categories clear that row');

      tall := form.Height;
      form.chkIAmIn.Checked := False;
      form.chkIAmIn.OnChange(form.chkIAmIn);
      plain := form.Height;
      CheckTrue(plain < tall, 'the height goes back');
      form.chkIAmIn.Checked := True;
      form.chkIAmIn.OnChange(form.chkIAmIn);
      CheckEquals(tall, form.Height, 'the same growth the second time');
      form.chkIAmIn.Checked := False;
      form.chkIAmIn.OnChange(form.chkIAmIn);
      CheckEquals(plain, form.Height, 'and the same height without it');
   finally
      FreeActivation(form);
   end;
end;

procedure TParkListFrameTests.RunAllTests;
begin
   Application.Initialize;
   Test_SearchThenPick;
   Test_SeveralReferencesAtOnce;
   Test_ABadReferenceIsRefusedOnTheSpot;
   Test_AnUnlistedParkIsAddedWithAWarning;
   Test_RemovingRaisesTheChange;
   Test_CommitTakesWhatIsTyped;
   Test_NewContestShowsTheListForAnActivator;
   Test_NewContestOKKeepsATypedPark;
   Test_TheNextRowIsUnderTheList;
end;

end.
