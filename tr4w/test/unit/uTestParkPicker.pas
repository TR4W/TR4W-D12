unit uTestParkPicker;
{$I ..\..\src\tr4w.inc}

(*
  "PARKS OF THIS LOG", issue 524: the "..." buttons of Tools > This contest's
  values and the window they open. The rows below are those of the design's
  tables. The list of parks itself is uTestParkListFrame's, and New Contest's
  use of the same rules too.
*)

interface

uses
   uTR4WTestFramework,
   uSettingsModel,       (* TStationFact *)
   uParkPickerForm,
   uParkListFrame,
   uContestValuesForm;

type
   TParkPickerTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      FValues: TfrmContestValues;
      FPicker: TfrmParkPicker;
      function  RowNamed(aFact: TStationFact): integer;
      function  Cell(aCol: integer; aFact: TStationFact): string;
      procedure TypeInCell(aFact: TStationFact; const aText: string);
      procedure TypePark(const aText: string);
      procedure OpenPicker;
      procedure ClosePicker(aTake: boolean);
      function  Note: string;

      procedure TheStateRow;
      procedure FollowAndSource;
      procedure WhatTheCellsHold;
      procedure RemovedAndCanceled;
      procedure WhatIsStillTypedAtOK;
      procedure WhereTheButtonsStand;
      procedure RoomForTheMatches;
      procedure Test_ThePickerOverAPOTALog;
      procedure Test_WithoutAParkList;
      procedure Test_OnlyALogWithParksHasTheButtons;
   end;

implementation

uses
   Classes,
   SysUtils,
   Types,
   Controls,
   StdCtrls,
   Graphics,
   Forms,
   Grids,
   LCLType,
   VC,                    (* POTA, tr4wColorsArray *)
   PostUnit,              (* Contest *)
   uContestBase,
   uContestRegistry,
   uContestValues,        (* ParkPromptsOf *)
   uStationFactRecord,    (* StationFactCaption *)
   uParkStateRow,         (* pvProblem *)
   uPOTAActivation,       (* ParkStateConflict *)
   uPOTAParks,            (* ApplyLoadedParks, POTAListState *)
   uAppStrings,
   uTestContestValues,    (* TScratchLog *)
   uTestPOTAParkChoice,   (* LoadTestParks *)
   uTestRegisteredContests, (* IdentitiesToWalk *)
   uTestShowOffScreen;

const
   COL_SENDS  = 1;
   COL_FOLLOW = 2;
   COL_SOURCE = 3;

function TParkPickerTests.RowNamed(aFact: TStationFact): integer;
var
   r: integer;
begin
   Result := -1;
   for r := FValues.grdValues.FixedRows to FValues.grdValues.RowCount - 1 do
      begin
      if UTF8Decode(FValues.grdValues.Cells[0, r]) = StationFactCaption(aFact) then
         begin
         Result := r;
         end;
      end;
end;

function TParkPickerTests.Cell(aCol: integer; aFact: TStationFact): string;
begin
   Result := UTF8Decode(FValues.grdValues.Cells[aCol, RowNamed(aFact)]);
end;

procedure TParkPickerTests.TypeInCell(aFact: TStationFact; const aText: string);
var
   r: integer;
begin
   r := RowNamed(aFact);
   FValues.grdValues.Cells[COL_SENDS, r] := UTF8Encode(aText);
   FValues.grdValues.OnSetEditText(FValues.grdValues, COL_SENDS, r, UTF8Encode(aText));
end;

procedure TParkPickerTests.TypePark(const aText: string);
begin
   FPicker.ParkList.edtPark.Text := UTF8Encode(aText);
   FPicker.ParkList.edtPark.OnChange(FPicker.ParkList.edtPark);
end;

procedure TParkPickerTests.OpenPicker;
begin
   FPicker := FValues.NewParkPicker;
end;

(* As the button does after ShowModal. *)
procedure TParkPickerTests.ClosePicker(aTake: boolean);
begin
   if aTake then
      begin
      FPicker.btnOK.OnClick(FPicker.btnOK);
      CheckEquals(Ord(mrOk), Ord(FPicker.ModalResult), 'OK closes it');
      if FPicker.ModalResult = mrOk then
         begin
         FValues.TakeParksFrom(FPicker);
         end;
      end;
   FreeAndNil(FPicker);
end;

function TParkPickerTests.Note: string;
begin
   Result := UTF8Decode(FPicker.lblNote.Caption);
end;

(* The table's State row, and the three looks of the note. *)
procedure TParkPickerTests.TheStateRow;
begin
   OpenPicker;
   CheckEquals('US-1234', FPicker.Parks, 'it opens with the log''s park');
   CheckEquals('FL', FPicker.State, 'and its state');
   CheckEquals(SParkListPrompt, Note, 'with New Contest''s tip');
   CheckEquals(clInfoBk, FPicker.pnlNote.Color, 'as a tip');
   CheckFalse(FPicker.lblAlert.Visible, 'and no sign');
   CheckTrue(FPicker.btnOK.Enabled, 'OK may be pressed');
   CheckTrue(FPicker.btnOK.Default, 'and answers Enter');
   CheckTrue(FPicker.btnCancel.Cancel, 'Escape cancels');

   FPicker.ParkList.SetParkList('US-0100');
   CheckEquals('TN', FPicker.State, 'one state: the park decides it');
   CheckTrue(FPicker.StateChoice.Visible, 'shown');

   FPicker.ParkList.SetParkList('US-0014');
   CheckTrue(FPicker.StateChoice.Visible, 'several: a list');
   CheckEquals(3, FPicker.StateChoice.Items.Count, 'of that park''s states');
   CheckEquals('TN', FPicker.State, 'the one it had is still possible, and kept');
   FPicker.ParkList.SetParkList('US-1234');
   FPicker.ParkList.SetParkList('US-0014');
   CheckEquals('', FPicker.State, 'Florida is not one of them');
   CheckFalse(FPicker.btnOK.Enabled, 'OK waits');
   CheckEquals(SParkStateChooseOnePark, Note, 'and why');
   CheckEquals(clInfoBk, FPicker.pnlNote.Color, 'a caution, not a mistake');
   CheckTrue(FPicker.lblAlert.Visible, 'with the sign');
   CheckFalse(FPicker.AlertFrame.Visible, 'and no frame');
   FPicker.StateChoice.OpenList(True);
   FPicker.StateChoice.ChooseRow(2);
   CheckEquals('VA', FPicker.State, 'chosen by the operator');
   CheckTrue(FPicker.btnOK.Enabled, 'and OK is free');

   FPicker.ParkList.SetParkList('US-1234');
   FPicker.ParkList.SetParkList('US-1234,IS-2710');
   CheckTrue(FPicker.StateEntry.Visible, 'the list cannot say: typed');
   CheckEquals('', FPicker.State, 'and TR4W''s own Florida is taken back');
   CheckTrue(Pos('IS-2710', Note) > 0, 'the unlisted park is named');
   CheckFalse(FPicker.btnOK.Enabled, 'the state is still to be given');
   FPicker.StateEntry.Text := 'ZZ';
   CheckFalse(FPicker.btnOK.Enabled, 'ZZ is no state');
   CheckEquals(Ord(pvProblem), Ord(FPicker.Verdict), 'which is a mistake');
   FPicker.StateEntry.Text := 'GA';
   CheckEquals(ParkStateConflict('US-1234', 'GA'), Note, 'nor is the park in Georgia');
   CheckEquals(tr4wColorsArray[AlertColor], FPicker.pnlNote.Color, 'in the Alert Color');
   CheckTrue(FPicker.AlertFrame.Visible, 'with the state framed');
   CheckFalse(FPicker.btnOK.Enabled, 'and OK blocked');
   FPicker.StateEntry.Text := 'fl';
   CheckTrue(FPicker.btnOK.Enabled, 'corrected');
   CheckEquals(clInfoBk, FPicker.pnlNote.Color, 'the unlisted park is a caution');
   CheckTrue(Pos('IS-2710', Note) > 0, 'that stands');
   CheckFalse(FPicker.AlertFrame.Visible, 'no frame');

   FPicker.ParkList.SetParkList('US-1234');
   FPicker.ParkList.SetParkList('US-1234,US-0100');
   CheckEquals(SParkStateNoneShared, Note, 'no state in common');
   CheckEquals(tr4wColorsArray[AlertColor], FPicker.pnlNote.Color, 'red');
   CheckFalse(FPicker.btnOK.Enabled, 'and blocks OK');
   FPicker.btnOK.OnClick(FPicker.btnOK);
   CheckEquals(Ord(mrNone), Ord(FPicker.ModalResult), 'even when it is called');
   ClosePicker(False);
end;

(* Follow the station, Source, and "nothing is saved". *)
procedure TParkPickerTests.FollowAndSource;
var
   parksSource, stateSource: string;
begin
   CheckEquals('1', Cell(COL_FOLLOW, sfState), 'the state follows the station, FL');
   parksSource := Cell(COL_SOURCE, sfPark);
   stateSource := Cell(COL_SOURCE, sfState);

   OpenPicker;
   FPicker.ParkList.SetParkList('US-1234,DE-0001');
   FPicker.StateEntry.Text := 'fl';
   ClosePicker(True);
   CheckEquals('US-1234,DE-0001', Cell(COL_SENDS, sfPark), 'the parks are in the cell');
   CheckEquals('FL', Cell(COL_SENDS, sfState), 'the state in force is left as it was');
   CheckEquals('1', Cell(COL_FOLLOW, sfState), 'still following');
   CheckEquals('', Cell(COL_FOLLOW, sfPark), 'the park row never followed');

   OpenPicker;
   FPicker.ParkList.SetParkList('US-0100');
   ClosePicker(True);
   CheckEquals('US-0100', Cell(COL_SENDS, sfPark), 'another park');
   CheckEquals('TN', Cell(COL_SENDS, sfState), 'and its state');
   CheckEquals('0', Cell(COL_FOLLOW, sfState), 'which no longer follows the station');
   CheckEquals('', Cell(COL_FOLLOW, sfPark), 'nothing to follow for the park');
   CheckEquals('', UTF8Decode(FValues.lblProblem.Caption), 'the two agree');

   CheckEquals(parksSource, Cell(COL_SOURCE, sfPark), 'Source tells what is in force now');
   CheckEquals(stateSource, Cell(COL_SOURCE, sfState), 'for both');
   CheckEquals('US-1234', Settings.My.Resolved(sfPark), 'and nothing is saved');
   CheckEquals('FL', Settings.My.Resolved(sfState), 'by either window');
end;

(* What the cells hold when the button is pressed. *)
procedure TParkPickerTests.WhatTheCellsHold;
begin
   TypeInCell(sfPark, 'US-1234 abc');
   OpenPicker;
   CheckEquals('US-1234', FPicker.Parks, 'the parks it understands');
   CheckEquals('abc', UTF8Decode(FPicker.ParkList.edtPark.Text), 'the rest stands in the box');
   CheckTrue(Pos('abc', UTF8Decode(FPicker.ParkList.lblStatus.Caption)) > 0, 'as refused');
   FPicker.btnOK.OnClick(FPicker.btnOK);
   CheckEquals(Ord(mrNone), Ord(FPicker.ModalResult), 'and OK does not pass over it');
   ClosePicker(False);
   CheckEquals('US-1234 abc', Cell(COL_SENDS, sfPark), 'the cell can still be typed in');

   (* A CELL BEING EDITED: what is on the screen is what counts. *)
   ShowOffScreen(FValues);
   TypeInCell(sfPark, 'US-1234');
   FValues.grdValues.Col := COL_SENDS;
   FValues.grdValues.Row := RowNamed(sfPark);
   FValues.grdValues.EditorMode := True;
   Application.ProcessMessages;
   CheckTrue(FValues.grdValues.Editor = FValues.grdValues.EditorByStyle(cbsEllipsis),
             'the row is typed in short of its button');
   TypeInCell(sfPark, 'US-0100');
   OpenPicker;
   CheckFalse(FValues.grdValues.EditorMode, 'the edit is ended');
   CheckEquals('US-0100', FPicker.Parks, 'and taken');
   ClosePicker(False);

   (* The same parks written another way are no change. *)
   TypeInCell(sfPark, 'us-0100');
   OpenPicker;
   ClosePicker(True);
   CheckEquals('us-0100', Cell(COL_SENDS, sfPark), 'left as typed');
end;

procedure TParkPickerTests.RemovedAndCanceled;
begin
   TypeInCell(sfPark, 'US-0100');
   TypeInCell(sfState, 'TN');
   OpenPicker;
   FPicker.ParkList.SetParkList('US-1234');
   ClosePicker(False);
   CheckEquals('US-0100', Cell(COL_SENDS, sfPark), 'Cancel changes nothing');
   CheckEquals('TN', Cell(COL_SENDS, sfState), 'in either cell');
   CheckEquals('0', Cell(COL_FOLLOW, sfState), 'nor the Follow box');

   OpenPicker;
   FPicker.ParkList.lstParks.ItemIndex := 0;
   FPicker.ParkList.btnRemove.OnClick(FPicker.ParkList.btnRemove);
   CheckFalse(FPicker.StateAsked, 'no park, no state asked');
   CheckFalse(FPicker.ParkList.pnlRowSlot.Visible, 'and its row is hidden');
   CheckTrue(FPicker.btnOK.Enabled, 'a hunter''s log is accepted');
   ClosePicker(True);
   CheckEquals('', Cell(COL_SENDS, sfPark), 'the park cell is empty');
   CheckEquals('TN', Cell(COL_SENDS, sfState), 'the state is left alone');
end;

(* ENTER AND OK WITH SOMETHING IN THE ADD BOX. *)
procedure TParkPickerTests.WhatIsStillTypedAtOK;
var
   key: Word;
begin
   TypeInCell(sfPark, 'US-0100');
   TypeInCell(sfState, 'TN');
   OpenPicker;
   TypePark('Lake Louisa');
   key := VK_RETURN;
   FPicker.ParkList.edtPark.OnKeyDown(FPicker.ParkList.edtPark, key, []);
   CheckEquals(0, integer(key), 'Enter is the list''s, not OK''s');
   CheckEquals('US-0100', FPicker.Parks, 'it chooses');
   key := VK_RETURN;
   FPicker.ParkList.edtPark.OnKeyDown(FPicker.ParkList.edtPark, key, []);
   CheckEquals(0, integer(key), 'and the next one');
   CheckEquals('US-0100,US-1234', FPicker.Parks, 'adds');
   CheckFalse(FPicker.btnOK.Enabled, 'Florida and Tennessee');
   ClosePicker(False);

   OpenPicker;
   TypePark('US-1234');
   FPicker.btnOK.OnClick(FPicker.btnOK);
   CheckEquals('US-0100,US-1234', FPicker.Parks, 'added first');
   CheckEquals(Ord(mrNone), Ord(FPicker.ModalResult), 'then checked: OK waits');
   ClosePicker(False);

   OpenPicker;
   TypePark('US-0014');
   ClosePicker(True);
   CheckEquals('US-0100,US-0014', Cell(COL_SENDS, sfPark), 'and one that fits goes with it');
end;

(* The buttons are at the end of their cells, and gone when the cell is. *)
procedure TParkPickerTests.WhereTheButtonsStand;

   procedure CheckOver(aButton: TButton; aFact: TStationFact);
   var
      cell, where: TRect;
   begin
      cell := FValues.grdValues.CellRect(COL_SENDS, RowNamed(aFact));
      (* The place it was given, asked of its parent. A Mac button's own corner is
        that of the frame macOS draws it in, 6 pixels left of the button and 5
        above it (TCocoaButton.lclGetFrameToLayoutDelta). *)
      where.TopLeft := FValues.grdValues.ScreenToClient(
                          aButton.Parent.ClientToScreen(Point(aButton.Left, aButton.Top)));
      where.Right  := where.Left + aButton.Width;
      where.Bottom := where.Top + aButton.Height;
      CheckTrue(aButton.Visible, StationFactCaption(aFact) + ': the button is there');
      CheckTrue((where.Left > (cell.Left + cell.Right) div 2) and (where.Right <= cell.Right) and
                (where.Top >= cell.Top) and (where.Bottom <= cell.Bottom),
                StationFactCaption(aFact) + ': at the end of its cell' +
                Format(' (the button %d,%d to %d,%d, the cell %d,%d to %d,%d)',
                       [where.Left, where.Top, where.Right, where.Bottom,
                        cell.Left, cell.Top, cell.Right, cell.Bottom]));
      CheckTrue(aButton.Hint <> '', 'and says what it is for');
      CheckTrue(aButton.TabOrder > FValues.grdValues.TabOrder, 'after the grid');
      CheckTrue(aButton.TabOrder < FValues.btnEditCabrillo.TabOrder, 'and before the next');
   end;

begin
   ShowOffScreen(FValues);
   if (FValues.ParkButton = nil) or (FValues.StateButton = nil) then
      begin
      CheckTrue(False, 'both rows have a button');
      Exit;
      end;
   CheckOver(FValues.ParkButton, sfPark);
   CheckOver(FValues.StateButton, sfState);
   CheckTrue(FValues.ParkButton.Top <> FValues.StateButton.Top, 'each its own');

   FValues.Width := FValues.Constraints.MinWidth;
   Application.ProcessMessages;
   FValues.grdValues.LeftCol := 2;
   Application.ProcessMessages;
   CheckFalse(FValues.ParkButton.Visible, 'scrolled away with its cell');
   FValues.grdValues.LeftCol := 0;
   Application.ProcessMessages;
   CheckOver(FValues.ParkButton, sfPark);
end;

(* The matches stand over the window and cannot leave it: eight rows fit under
  the search box, at the default font and a large one. *)
procedure TParkPickerTests.RoomForTheMatches;
var
   size: integer;
   box, list: integer;
begin
   for size in [0, 14] do
      begin
      OpenPicker;
      if size > 0 then
         begin
         (* Before it is shown, as the LCL scales a window: the chosen parks grow
           while nothing is aligned yet. *)
         FPicker.ParkList.SetParkList('');
         FPicker.Font.Size := size;
         FPicker.ParkList.SetParkList('US-0014');
         FPicker.ParkList.SetParkList('DE-0001');
         FPicker.ParkList.SetParkList('US-0014');
         end;
      ShowOffScreen(FPicker);
      CheckTrue((FPicker.ParkList.pnlRowSlot.Top >=
                    FPicker.ParkList.pnlParks.Top + FPicker.ParkList.pnlParks.Height) and
                (FPicker.ParkList.pnlRowSlot.Top + FPicker.ParkList.pnlRowSlot.Height <=
                    FPicker.ParkList.lblAdd.Top),
                'the state stands between the chosen parks and the search');
      TypePark('US-');
      TypePark('park');
      FPicker.ParkList.Popup.Note := SParkListChooseOne;
      if not FPicker.ParkList.Popup.IsOpen then
         begin
         CheckTrue(False, 'the matches are listed');
         ClosePicker(False);
         Continue;
         end;
      box := FPicker.ScreenToClient(FPicker.ParkList.edtPark.ClientToScreen(Point(0, 0))).Y;
      list := FPicker.ParkList.Popup.Panel.Top;
      CheckTrue(list > box, 'the list is under the box');
      CheckTrue(FPicker.ClientHeight - list >= 8 * FPicker.ParkList.Popup.Grid.DefaultRowHeight,
                Format('eight rows of %d fit in %d', [FPicker.ParkList.Popup.Grid.DefaultRowHeight,
                                                      FPicker.ClientHeight - list]));
      CheckTrue(FPicker.ParkList.Top + FPicker.ParkList.Height <= FPicker.lblNewOnly.Top,
                'the list of parks ends above the line under it');
      CheckTrue(FPicker.lblNewOnly.Top + FPicker.lblNewOnly.Height <= FPicker.pnlButtons.Top,
                'and that above the buttons');
      ClosePicker(False);
      end;
end;

procedure TParkPickerTests.Test_ThePickerOverAPOTALog;

   procedure Over(aStep: integer);
   var
      log: TScratchLog;
   begin
      log := TScratchLog.Create(POTA);
      try
         Settings.My.State := 'FL';
         Settings.TryOverrideForContest('MY PARK', 'US-1234');
         FValues := TfrmContestValues.Create(nil);
         FValues.OnCloseQuery := nil;
         FValues.Prepare(cvoValues);
         case aStep of
            1: TheStateRow;
            2: FollowAndSource;
            3: WhatTheCellsHold;
            4: RemovedAndCanceled;
            5: WhatIsStillTypedAtOK;
            6: WhereTheButtonsStand;
            7: RoomForTheMatches;
         end;
      finally
         FreeAndNil(FPicker);
         FreeAndNil(FValues);
         log.Free;
      end;
   end;

var
   step: integer;
begin
   BeginTest('Test_ThePickerOverAPOTALog');
   LoadTestParks;
   for step := 1 to 7 do
      begin
      Over(step);
      end;
end;

(* No list downloaded: by reference, and the download is offered. *)
procedure TParkPickerTests.Test_WithoutAParkList;
var
   picker: TfrmParkPicker;
begin
   BeginTest('Test_WithoutAParkList');
   ApplyLoadedParks(TStringList.Create);
   picker := TfrmParkPicker.Create(nil);
   try
      picker.Prepare(ContestIdentity(ContestHandleOf(POTA)), '', 'FL');
      picker.ParkList.edtPark.Text := 'US-1234';
      picker.ParkList.btnAdd.OnClick(picker.ParkList.btnAdd);
      CheckEquals('US-1234', picker.Parks, 'added by its reference');
      CheckEquals(UTF8Encode(SParkStateType), picker.lblNote.Caption, 'the state is asked for');
      CheckTrue(picker.StateEntry.Visible, 'to be typed');
      if POTAListState = plsNone then
         begin
         CheckTrue(picker.ParkList.btnDownload.Visible, 'the download is offered');
         end;
      picker.StateEntry.Text := 'GA';
      CheckTrue(picker.btnOK.Enabled, 'and nothing here can contradict it');
   finally
      picker.Free;
      LoadTestParks;
   end;
end;

(* THE CONTEST SAYS SO, by the prompts it gives New Contest. *)
procedure TParkPickerTests.Test_OnlyALogWithParksHasTheButtons;
var
   identities: TContestIdentityList;
   parks, state: TNewContestPrompt;
   log: TScratchLog;
   i: integer;
begin
   BeginTest('Test_OnlyALogWithParksHasTheButtons');
   CheckFalse(ParkPromptsOf(nil, parks, state), 'no contest, no parks');
   identities := IdentitiesToWalk;
   for i := 0 to High(identities) do
      begin
      CheckEquals(Ord(identities[i].OffersParkTools),
                  Ord(ParkPromptsOf(identities[i], parks, state)),
                  identities[i].DisplayName + ': asks for parks where it has the park tools');
      end;

   log := TScratchLog.Create(CQWWCW);
   try
      FValues := TfrmContestValues.Create(nil);
      FValues.Prepare(cvoValues);
      CheckTrue(FValues.ParkButton = nil, 'no park row, no button');
      CheckTrue(FValues.StateButton = nil, 'nor on a state row');
   finally
      FreeAndNil(FValues);
      log.Free;
   end;
end;

procedure TParkPickerTests.RunAllTests;
begin
   Application.Initialize;
   Test_ThePickerOverAPOTALog;
   Test_WithoutAParkList;
   Test_OnlyALogWithParksHasTheButtons;
end;

end.
