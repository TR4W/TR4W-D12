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
      procedure Test_AChoiceWaitsForAdd;
      procedure Test_ChoosingInNewContestWaitsForAdd;
      procedure Test_SeveralReferencesAtOnce;
      procedure Test_ABadReferenceIsRefusedOnTheSpot;
      procedure Test_AnUnlistedParkIsAddedWithAWarning;
      procedure Test_RemovingRaisesTheChange;
      procedure Test_CommitTakesWhatIsTyped;
      procedure Test_NewContestShowsTheListForAnActivator;
      procedure Test_NewContestOKKeepsATypedPark;
      procedure Test_TheNextRowIsUnderTheList;
      procedure Test_TheStateOfTheParksIsAsked;
      procedure Test_AParkTypedAtOKAsksItsState;
   end;

implementation

uses
   SysUtils,
   Forms,
   Controls,
   Graphics,
   LCLType,
   VC,
   uContestBase,
   uContestRegistry,
   uNewContest,
   uPOTAParkChoice,       (* ParksForDisplay *)
   uPOTAActivation,       (* ParksNotInTheList *)
   uAppStrings,
   uTestContestObjects,   (* ShippedDomDir *)
   uTestPOTAParkChoice,   (* LoadTestParks *)
   uTestShowOffScreen;    (* ShowOffScreen *)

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
   form: TForm;
   frame: TfraParkList;
   key: Word;
begin
   BeginTest('Test_SearchThenPick');
   LoadTestParks;
   FChanges := 0;
   form := TForm.CreateNew(nil);
   frame := TfraParkList.Create(form);
   try
      frame.Parent := form;
      frame.OnParksChanged := CountChange;
      TypeIn(frame, 'cumberland');
      CheckEquals(2, Length(frame.Matches), 'two parks match');
      CheckTrue(frame.Popup.IsOpen, 'and are listed');
      CheckEquals(-1, frame.Popup.Row, 'none chosen for the operator');
      CheckTrue(PressEnter(frame), 'Enter is taken');
      CheckEquals('', frame.ParkList, 'but two matches are not chosen between');
      CheckTrue(frame.lblStatus.Caption <> '', 'and the operator is told');

      key := VK_DOWN;
      frame.edtPark.OnKeyDown(frame.edtPark, key, []);
      CheckEquals(0, integer(key), 'Down is the list''s');
      CheckTrue(PressEnter(frame), 'and Enter, which chooses');
      CheckEquals('', frame.ParkList, 'and adds nothing');
      CheckEquals(0, FChanges, 'nothing changed');
      CheckEquals('US-0014  Cumberland Gap National Historical Park',
                  string(frame.edtPark.Text), 'the park stands in the box');
      CheckFalse(frame.Popup.IsOpen, 'the list is closed by the choice');
      CheckTrue(PressEnter(frame), 'Enter with the list closed is taken, not OK''s');
      CheckEquals('US-0014', frame.ParkList, 'and adds the park picked');
      CheckEquals('US-0014  Cumberland Gap National Historical Park (US-KY, US-TN, US-VA)',
                  string(frame.lstParks.Items[0]), 'shown with its name and places');
      CheckEquals('', string(frame.edtPark.Text), 'the search is done with');
      CheckEquals(0, Length(frame.Matches), 'and its matches');
      CheckFalse(frame.Popup.IsOpen, 'the list is closed');
      CheckEquals(1, FChanges, 'one change told');
      CheckEquals(1, Length(frame.ChosenParks), 'the parks can be read');

      CheckFalse(PressEnter(frame), 'Enter in an empty box is left for OK');

      TypeIn(frame, 'cumberland');
      key := VK_ESCAPE;
      frame.edtPark.OnKeyDown(frame.edtPark, key, []);
      CheckEquals(0, integer(key), 'Escape closes the list, not the window');
      CheckFalse(frame.Popup.IsOpen, 'closed');
      CheckEquals('cumberland', string(frame.edtPark.Text), 'the text stays');
      key := VK_ESCAPE;
      frame.edtPark.OnKeyDown(frame.edtPark, key, []);
      CheckTrue(key = VK_ESCAPE, 'the next Escape is the window''s');
   finally
      form.Free;
   end;
end;

(* NY4I, 2026-12-23: "simply selecting the park is adding it ... It is not
  waiting for me to press Add." *)
procedure TParkListFrameTests.Test_AChoiceWaitsForAdd;
var
   form: TForm;
   frame: TfraParkList;
   key: Word;

   procedure ChooseFirst;
   begin
      TypeIn(frame, 'cumberland');
      frame.Popup.OnChoose(frame.Popup, 0);
   end;

begin
   BeginTest('Test_AChoiceWaitsForAdd');
   LoadTestParks;
   FChanges := 0;
   form := TForm.CreateNew(nil);
   frame := TfraParkList.Create(form);
   try
      frame.Parent := form;
      frame.OnParksChanged := CountChange;

      ChooseFirst;
      CheckEquals('', frame.ParkList, 'a click adds nothing');
      CheckEquals(0, FChanges, 'and tells no change');
      CheckEquals('US-0014  Cumberland Gap National Historical Park',
                  string(frame.edtPark.Text), 'reference and name are in the box');
      CheckFalse(frame.Popup.IsOpen, 'the list is closed');
      CheckEquals(SParkListPressAdd, UTF8Decode(frame.lblStatus.Caption), 'what to do is said');

      frame.btnAdd.OnClick(frame.btnAdd);
      CheckEquals('US-0014', frame.ParkList, 'Add adds that one park');
      CheckEquals(1, Length(frame.ChosenParks), 'and only it');
      CheckEquals('', string(frame.edtPark.Text), 'and clears the box');
      CheckEquals(1, FChanges, 'one change told');

      ChooseFirst;
      frame.btnAdd.OnClick(frame.btnAdd);
      CheckEquals('US-0014', frame.ParkList, 'the same one is not added twice');

      (* EDITED, IT IS TYPED TEXT AGAIN: the choice is not remembered. *)
      frame.SetParkList('');
      ChooseFirst;
      TypeIn(frame, 'US-0014  Cumberland Gap Nowhere');
      frame.btnAdd.OnClick(frame.btnAdd);
      CheckEquals('US-0014', frame.ParkList, 'the reference in it is taken');
      CheckTrue(Pos('Nowhere', string(frame.edtPark.Text)) > 0,
                'and the words, no references, stay to be corrected');
      frame.SetParkList('');
      ChooseFirst;
      TypeIn(frame, 'US-1234');
      frame.btnAdd.OnClick(frame.btnAdd);
      CheckEquals('US-1234', frame.ParkList, 'what is typed over it is what is added');

      (* TAB GOES ON TO THE ADD BUTTON WITH THE PARK IN THE BOX. *)
      frame.SetParkList('');
      TypeIn(frame, 'cumberland');
      key := VK_DOWN;
      frame.edtPark.OnKeyDown(frame.edtPark, key, []);
      key := VK_TAB;
      frame.edtPark.OnKeyDown(frame.edtPark, key, []);
      CheckTrue(key = VK_TAB, 'Tab still moves on');
      CheckEquals('', frame.ParkList, 'and adds nothing');
      frame.btnAdd.OnClick(frame.btnAdd);
      CheckEquals('US-0014', frame.ParkList, 'Add does');

      (* A WINDOW ACCEPTED WITH THE CHOICE STILL IN THE BOX TAKES IT. *)
      frame.SetParkList('');
      ChooseFirst;
      CheckTrue(frame.CommitTyped, 'a chosen park is as good as a typed reference');
      CheckEquals('US-0014', frame.ParkList, 'and is not lost');
   finally
      form.Free;
   end;
end;

(* The wrong-state check belongs to the list of parks: it runs when a park is
  added, not when one is chosen. *)
procedure TParkListFrameTests.Test_ChoosingInNewContestWaitsForAdd;
var
   form: TfrmNewContest;
   list: TfraParkList;
begin
   BeginTest('Test_ChoosingInNewContestWaitsForAdd');
   LoadTestParks;
   form := NewActivation;
   try
      list := form.ParkListShown;
      if list = nil then
         begin
         CheckTrue(False, 'the park list is up');
         Exit;
         end;
      list.SetParkList('US-1234');
      CheckTrue(form.btnOK.Enabled, 'one Florida park');
      TypeIn(list, 'cumberland');
      list.Popup.OnChoose(list.Popup, 0);
      CheckEquals('US-1234', form.RowText(1), 'chosen: not in the list');
      CheckEquals(clInfoBk, form.pnlComment.Color, 'so nothing is wrong yet');
      CheckTrue(PressEnter(list), 'Enter is taken');
      CheckEquals(Ord(mrNone), Ord(form.ModalResult), 'and does not press OK');
      CheckEquals('US-1234,US-0014', form.RowText(1), 'it adds');
      CheckFalse(form.btnOK.Enabled, 'no state in common');

      (* OK WITH A CHOSEN PARK STILL IN THE BOX: added first, then checked. *)
      list.SetParkList('US-1234');
      CheckTrue(form.btnOK.Enabled, 'OK can be pressed');
      TypeIn(list, 'cumberland');
      list.Popup.OnChoose(list.Popup, 0);
      form.btnOK.OnClick(form.btnOK);
      CheckEquals('US-1234,US-0014', form.RowText(1), 'not lost');
      CheckEquals(Ord(mrNone), Ord(form.ModalResult), 'and its state is checked: OK waits');
   finally
      FreeActivation(form);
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
      CheckEquals('US-9999', ParksForDisplay(ParksNotInTheList(frame.ParkList)), 'and known to be unlisted');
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
      CheckFalse(form.btnOK.Enabled, 'Florida and Cumberland Gap share no state');
      (* ISSUE 502 (NY4I, 2026-12-21: block). This said OK was legal once a
        state was typed; a station cannot be in Florida and at Cumberland Gap,
        so it is refused, and the park that is not there is named. *)
      form.SetRowText(2, 'FL');
      CheckFalse(form.btnOK.Enabled, 'FL, and Cumberland Gap is not in Florida: refused');
      CheckTrue(Pos('US-0014', UTF8Decode(form.lblComment.Caption)) > 0,
                'the line names the park that is not in FL: ' + UTF8Decode(form.lblComment.Caption));
      CheckEquals('', ContestIdentity(ContestHandleOf(POTA)).NewContestValueRefusal(
                         ncfMyPark, form.RowText(1)), 'the contest takes the park list');
      CheckTrue(ContestIdentity(ContestHandleOf(POTA)).NewContestValueRefusal(
                         ncfMyPark, 'US-1234 US-0014') <> '', 'and refuses the spaces');
      (* NY4I: THE PARK MAY HAVE BEEN ADDED BY MISTAKE. Taking it out lets OK
        go at once; the Florida park alone says its own state. *)
      (* Issue 517: why OK is disabled stands in the Alert Color, and the box
        to correct is marked. *)
      CheckEquals(tr4wColorsArray[AlertColor], form.pnlComment.Color, 'in the Alert Color');
      CheckTrue(form.lblAlert.Visible, 'with a warning sign');
      CheckEquals(clWhite, form.lblComment.Font.Color, 'in white on the default red');
      CheckEquals(2, form.ProblemRow, 'about the state');
      form.ParkListShown.SetParkList('US-1234');
      CheckEquals(clInfoBk, form.pnlComment.Color, 'corrected: a tip again');
      CheckFalse(form.lblAlert.Visible, 'with no sign');
      CheckEquals(0, form.ProblemRow, 'about no box');
      CheckTrue(form.btnOK.Enabled, 'Cumberland Gap removed: OK is legal');
      CheckEquals('FL', form.RowText(2), 'with the state the park gives');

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
      form.ParkListShown.SetParkList('US-0100');
      TypeIn(form.ParkListShown, 'US-00');
      form.btnOK.OnClick(form.btnOK);
      CheckEquals(Ord(mrNone), Ord(form.ModalResult), 'OK waits for a bad reference');
      TypeIn(form.ParkListShown, 'US-0014');
      form.btnOK.OnClick(form.btnOK);
      CheckEquals(Ord(mrOk), Ord(form.ModalResult), 'and goes on with a good one');
      CheckEquals('US-0100,US-0014', form.RowText(1), 'which was added');
   finally
      FreeActivation(form);
   end;
end;

(* THE STATE ROW ISSUE 400 ADDS stands IN the list, directly under the chosen
  parks and above the search (issue 501), and takes room there only while it
  is shown. The CATEGORY rows come after the whole list, inside the form. *)
procedure TParkListFrameTests.Test_TheNextRowIsUnderTheList;
var
   form: TfrmNewContest;
   plain: integer;
   tall: integer;
   bottom: integer;
   slot: TControl;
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
      (* A form never shown is never aligned: every Top below would be the
        .lfm's. That passed on Windows and Cocoa only because their list
        height happens to equal the .lfm's 58; on gtk2 it is 63, and the
        slot, still at the .lfm's 75, read as inside the list. *)
      ShowOffScreen(form);
      slot := form.ParkListShown.pnlRowSlot;

      form.EnableRow(2, 'NEXT');
      CheckTrue(slot.Visible and (slot.Height > 0), 'a shown row has its room');
      CheckTrue(slot.Top >= form.ParkListShown.pnlParks.Top + form.ParkListShown.pnlParks.Height,
                'the slot is under the chosen parks');
      CheckTrue(slot.Top + slot.Height <= form.ParkListShown.lblAdd.Top,
                'and above the search');
      CheckEquals('NEXT', form.RowCaption(2), 'the row is the one shown');
      bottom := form.ParkListShown.Top + form.ParkListShown.Height;
      CheckTrue(form.RowTop(4) >= bottom, 'the categories clear the whole list');
      CheckTrue(form.RowTop(4) <= bottom + 20, 'and are directly under it');

      form.HideRow(2);
      CheckFalse(slot.Visible, 'a hidden row leaves no gap');
      CheckTrue(form.RowTop(4) <= form.ParkListShown.Top + form.ParkListShown.Height + 20,
                'and the categories follow the list up');
      form.EnableRow(2, 'NEXT');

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

(* WHICH STATE THE ACTIVATION IS IN -- issue 400. US-0014 is in KY, TN and VA,
  US-0100 in TN alone, US-1234 in FL. *)
procedure TParkListFrameTests.Test_TheStateOfTheParksIsAsked;
var
   form: TfrmNewContest;

   procedure Choose(const aParks: string);
   begin
      form.ParkListShown.SetParkList(aParks);
   end;

begin
   BeginTest('Test_TheStateOfTheParksIsAsked');
   LoadTestParks;
   form := NewActivation;
   try
      if form.ParkListShown = nil then
         begin
         CheckTrue(False, 'the park list is up');
         Exit;
         end;
      Choose('');
      CheckEquals('', form.RowText(2), 'no park, no state');
      CheckFalse(form.RowIsPick(2), 'and nothing asked');

      Choose('US-1234');
      CheckEquals('FL', form.RowText(2), 'one state: filled in');
      CheckTrue(form.btnOK.Enabled, 'and OK is legal');

      Choose('US-0014');
      CheckTrue(form.RowIsPick(2), 'several: a list of them');
      CheckEquals('', form.RowText(2), 'none chosen for the operator');
      CheckFalse(form.btnOK.Enabled, 'OK waits');
      CheckEquals(SParkStateChooseOnePark, string(form.lblComment.Caption), 'and says why, of one park');
      CheckEquals(clInfoBk, form.pnlComment.Color, 'as a caution: nothing is wrong yet');
      CheckTrue(form.lblAlert.Visible, 'with the sign');
      CheckEquals(0, form.ProblemRow, 'and no frame');
      CheckFalse(form.PickRowValue(2, 'FL'), 'only the park''s own states');
      CheckTrue(form.PickRowValue(2, 'VA'), 'Virginia');
      CheckEquals('VA', form.RowText(2), 'chosen');
      CheckTrue(form.btnOK.Enabled, 'OK is legal');
      CheckEquals('MY STATE', QueuedCommandOfRow(2), 'and it is this log''s MY STATE');

      Choose('US-0014,US-0100');
      CheckEquals('TN', form.RowText(2), 'the one state both are in');
      CheckTrue(form.btnOK.Enabled, 'nothing to ask');

      Choose('US-0014,US-1234');
      CheckEquals(SParkStateNoneShared, string(form.lblComment.Caption), 'no state in common');
      CheckEquals(tr4wColorsArray[AlertColor], form.pnlComment.Color, 'a conflict: the Alert Color');
      CheckEquals(2, form.ProblemRow, 'and the state framed');
      CheckFalse(form.RowIsPick(2), 'typed: the list may be out of date');

      (* A LISTED PARK AND AN UNLISTED ONE. The state filled in for the first
        is not the operator's statement about both. *)
      Choose('US-1234');
      CheckEquals('FL', form.RowText(2), 'filled in for the one park');
      Choose('US-1234,US-9999');
      CheckEquals('', form.RowText(2), 'and taken back when an unlisted one joins it');
      CheckFalse(form.btnOK.Enabled, 'OK waits for the operator');
      CheckTrue(Pos('US-9999', UTF8Decode(form.lblComment.Caption)) > 0, 'the unlisted park is named');
      CheckFalse(Pos('US-1234', UTF8Decode(form.lblComment.Caption)) > 0, 'and not the listed one');
      CheckTrue(form.lblAlert.Visible, 'with the sign');
      form.SetRowText(2, 'FL');
      CheckTrue(form.btnOK.Enabled, 'who says Florida');
      CheckTrue(Pos('US-9999', UTF8Decode(form.lblComment.Caption)) > 0, 'still named once the state is given');
      CheckEquals(clInfoBk, form.pnlComment.Color, 'as a caution');
      CheckEquals(0, form.ProblemRow, 'with no frame');
      CheckEquals('MY STATE', QueuedCommandOfRow(2), 'for this log');

      Choose('US-1234');
      Choose('US-0014,US-1234');
      CheckEquals('', form.RowText(2), 'nor is it kept when the parks share none');

      Choose('US-9999');
      form.SetRowText(2, '');
      CheckFalse(form.btnOK.Enabled, 'a park not in the list: the state is typed');
      form.SetRowText(2, 'ZZ');
      CheckFalse(form.btnOK.Enabled, 'ZZ is no state');
      form.SetRowText(2, 'ga');
      CheckTrue(form.btnOK.Enabled, 'ga is');

      Choose('CA-0014');
      CheckEquals('NS', form.RowText(2), 'a province');

      Choose('DE-0001');
      CheckEquals('', form.RowText(2), 'a German park has no state here');
      CheckTrue(form.btnOK.Enabled, 'and OK does not wait for one');
   finally
      FreeActivation(form);
   end;
end;

procedure TParkListFrameTests.Test_AParkTypedAtOKAsksItsState;
var
   form: TfrmNewContest;
begin
   BeginTest('Test_AParkTypedAtOKAsksItsState');
   LoadTestParks;
   form := NewActivation;
   try
      if form.ParkListShown = nil then
         begin
         CheckTrue(False, 'the park list is up');
         Exit;
         end;
      form.ParkListShown.SetParkList('US-9999');
      form.SetRowText(2, 'FL');
      CheckTrue(form.btnOK.Enabled, 'OK can be pressed');
      TypeIn(form.ParkListShown, 'US-0014');
      form.btnOK.OnClick(form.btnOK);
      CheckEquals(Ord(mrNone), Ord(form.ModalResult), 'the added park is in several states');
      CheckTrue(form.PickRowValue(2, 'KY'), 'choose one');
      form.btnOK.OnClick(form.btnOK);
      CheckEquals(Ord(mrOk), Ord(form.ModalResult), 'and OK goes on');
   finally
      FreeActivation(form);
   end;
end;

procedure TParkListFrameTests.RunAllTests;
begin
   Application.Initialize;
   Test_SearchThenPick;
   Test_AChoiceWaitsForAdd;
   Test_ChoosingInNewContestWaitsForAdd;
   Test_SeveralReferencesAtOnce;
   Test_ABadReferenceIsRefusedOnTheSpot;
   Test_AnUnlistedParkIsAddedWithAWarning;
   Test_RemovingRaisesTheChange;
   Test_CommitTakesWhatIsTyped;
   Test_NewContestShowsTheListForAnActivator;
   Test_NewContestOKKeepsATypedPark;
   Test_TheNextRowIsUnderTheList;
   Test_TheStateOfTheParksIsAsked;
   Test_AParkTypedAtOKAsksItsState;
end;

end.
