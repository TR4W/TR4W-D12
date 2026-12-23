(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.

 This file is part of TR4W  (SRC)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.

 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General
     Public License along with TR4W in  GPL_License.TXT.
If not, ref:
http://www.gnu.org/licenses/gpl-3.0.txt
 *)

(* THE PARKS OF AN ACTIVATION, AS A LIST -- issue 398, 2026-12-20.

  NY4I typed "US-1234 US-3432" into the one MY PARK box, was told nothing,
  and the value was refused somewhere else later. This is the list instead:
  the parks chosen, one a line with name and place, each removable; and a box
  that finds a park by part of its name or its reference, or takes several
  references at once. The operator never types the comma.

  A FRAME, so a window has to know nothing but SetParkList, ParkList,
  CommitTyped, ChosenParks and the event. New Contest shows it, and "Parks of this
  log" (uParkPickerForm, issue 524): parks are the contest log's alone.

  THE MATCHES ARE A POP-UP UNDER THE BOX (issue 516, uSearchBox.TSearchPopup),
  over what stands below, so they take no height of the window's. CHOOSING ONE
  PUTS IT IN THE BOX AND ADDS NOTHING (NY4I, 2026-12-23): Add, or Enter once the
  list is closed, adds it.

  THE RULES ARE NOT HERE. What a text means, adding, removing and the same
  park twice are uPOTAParkChoice's (unit tested); the search and the list
  itself are uPOTAParks'. This renders their answers.

  THE PARK LIST MAY ARRIVE LATE. At start-up New Contest runs before the main
  window, and so before the program reads the list; it may also never have
  been downloaded. The frame asks for it, watches it, and works by reference
  alone meanwhile. The watch is taken off in the destructor, so a window
  closed during a download is never called again. *)
unit uParkListFrame;

{$I tr4w.inc}

interface

uses
   Classes, Controls, Forms, StdCtrls, ExtCtrls,
   uSearchBox,         (* TSearchPopup -- the matches *)
   uPOTAReference,     (* TPOTAParkArray *)
   uPOTAParkChoice;    (* TPOTAParkChoice -- the parks chosen, and the rules *)

type
   TfraParkList = class(TFrame)
      lblParks: TLabel;
      pnlParks: TPanel;
      lstParks: TListBox;
      btnRemove: TButton;
      (* A ROW OF THE OWNER'S, DIRECTLY UNDER THE CHOSEN PARKS (issue 501).
        Empty and hidden unless the owner puts one in it: both windows put
        the State you are in row there, beside the note that asks for it.
        The frame neither knows nor reads what is in it. *)
      pnlRowSlot: TPanel;
      lblAdd: TLabel;
      pnlAdd: TPanel;
      edtPark: TEdit;
      btnAdd: TButton;

      pnlStatus: TPanel;
      lblStatus: TLabel;
      btnDownload: TButton;
      procedure lstParksKeyDown(Sender: TObject; var Key: Word;
                                Shift: TShiftState);
      procedure lstParksSelectionChange(Sender: TObject; User: boolean);
      procedure btnRemoveClick(Sender: TObject);
      procedure edtParkChange(Sender: TObject);
      procedure edtParkKeyDown(Sender: TObject; var Key: Word;
                               Shift: TShiftState);
      procedure edtParkExit(Sender: TObject);
      procedure btnAddClick(Sender: TObject);
      procedure btnDownloadClick(Sender: TObject);
   private
      FChoice: TPOTAParkChoice;
      FPopup: TSearchPopup;
      (* THE REFERENCE OF EACH ROW OF THE POP-UP, filled in the same pass as
        its rows -- never read back out of the row's text. *)
      FMatches: TPOTAParkArray;
      (* THE PARK PUT IN THE BOX BY A CHOICE, and the text it was shown as. It
        counts only while the box still holds that text (ParkInTheBox). *)
      FPicked: string;
      FPickedText: string;
      FOnParksChanged: TNotifyEvent;
      (* The box is being written by this unit, not typed into. *)
      FWritingBox: boolean;
      procedure ParkListArrived(Sender: TObject);
      procedure ParksChanged;
      procedure ShowParks(aSelect: integer);
      procedure ShowMatches(aOpen: boolean);
      procedure PopupChoose(aSender: TObject; aRow: integer);
      procedure ShowStatus(const aText: string);
      procedure ShowListState;
      procedure SetBoxText(const aText: string);
      function  BoxText: string;
      procedure AddText(const aText: string);
      function  AddWhatIsInTheBox(aClosing: boolean = False): boolean;
      function  AddTheChosenMatch: boolean;
      function  PutInTheBox(aRow: integer): boolean;
      function  ParkInTheBox: string;
      procedure EnterPressed;
      procedure RemoveTheSelectedPark;
      procedure SizeRows(aList: TListBox);
   public
      constructor Create(aOwner: TComponent); override;
      destructor Destroy; override;

      (* EMPTY, WITH NOTHING TYPED. Raises no event. *)
      procedure Clear;
      (* THE LIST FROM A STORED VALUE, 'US-1234,US-5678'. What is not a park
        in it is left out and named in the status line; aKeepRefused leaves it
        in the box as well, for a value the operator typed somewhere else.
        Raises OnParksChanged once, when the list is not what it was. *)
      procedure SetParkList(const aText: string; aKeepRefused: boolean = False);
      (* MY PARK's value: comma separated, no spaces; '' with no park. *)
      function  ParkList: string;
      (* Something typed stands in the box that is not in the list. *)
      function  HasTyped: boolean;
      (* The parks chosen, in the order added -- a copy. *)
      function  ChosenParks: TPOTAParkArray;
      (* WHAT IS TYPED AND NOT ADDED IS ADDED NOW, for a window about to be
        accepted. False when something is left in the box: it was refused, or
        it is a name with no park chosen for it. The status line says which. *)
      function  CommitTyped: boolean;
      procedure FocusSearch;

      (* THE SLOT UNDER THE CHOSEN PARKS, shown aHeight high or hidden. True when
        that changed it, so the owner lays its window out again. *)
      function  ShowRowSlot(aShown: boolean; aHeight: integer): boolean;

      (* THE HEIGHT THAT SHOWS EVERY PART IN THE RUNNING FONT. Heights inside
        are set to match. *)
      function  HeightNeeded: integer;
      (* The matches, open or not. *)
      property  Popup: TSearchPopup read FPopup;
      property  Matches: TPOTAParkArray read FMatches;

      (* A PARK WAS ADDED OR REMOVED, or the park list arrived and what is
        known of the chosen parks changed (their names and states). *)
      property OnParksChanged: TNotifyEvent read FOnParksChanged write FOnParksChanged;
   end;

implementation

{$R *.lfm}

uses
   uLCLFormHelpers,    (* WidestText, TextHeightInFont, ControlPreferredSize *)
   SysUtils,
   Math,
   LCLType,            (* VK_RETURN, VK_DOWN, VK_DELETE *)
   uAppStrings,        (* SParkList* *)
   uPOTAParks;         (* the list, its search and its download *)

const
   (* HOW MANY MATCHES ARE LISTED. More are counted and the operator is told;
     nobody reads a thousand rows to find one park. *)
   MATCH_LIMIT = 100;
   (* A one-letter text names a third of the world's parks. *)
   SHORTEST_SEARCH = 2;
   PARK_ROWS = 3;
   (* One more beside the Download button, which leaves the line narrower. *)
   STATUS_ROWS = 2;

constructor TfraParkList.Create(aOwner: TComponent);
begin
   FChoice := TPOTAParkChoice.Create;
   inherited Create(aOwner);

   lblParks.Caption     := SParkListChosen;
   btnRemove.Caption    := SParkListRemove;
   lblAdd.Caption       := SParkListAddLabel;
   edtPark.TextHint     := SParkListSearchHint;
   btnAdd.Caption       := SParkListAdd;
   btnDownload.Caption  := SParkListDownload;
   lblStatus.Caption    := '';

   FPopup := TSearchPopup.CreateFor(edtPark);
   FPopup.MayHaveNone := True;
   FPopup.OnChoose := PopupChoose;

   AddPOTAListObserver(ParkListArrived);
end;

destructor TfraParkList.Destroy;
begin
   RemovePOTAListObserver(ParkListArrived);
   inherited Destroy;
   FreeAndNil(FChoice);
end;

(* THE LIST'S STATE CHANGED: a download began or failed, or a list is loaded.
  The parks chosen are written again, because their names are known now. *)
procedure TfraParkList.ParkListArrived(Sender: TObject);
begin
   ShowParks(lstParks.ItemIndex);
   ShowMatches(edtPark.Focused);
   if (POTAListState = plsLoaded) and
      Assigned(FOnParksChanged) then
      begin
      FOnParksChanged(Self);
      end;
end;

procedure TfraParkList.ParksChanged;
begin
   if Assigned(FOnParksChanged) then
      begin
      FOnParksChanged(Self);
      end;
end;

procedure TfraParkList.SetBoxText(const aText: string);
begin
   FWritingBox := True;
   try
      edtPark.Text := UTF8Encode(aText);
   finally
      FWritingBox := False;
   end;
   ShowMatches(False);
end;

function TfraParkList.BoxText: string;
begin
   Result := Trim(UTF8Decode(edtPark.Text));
end;

procedure TfraParkList.Clear;
begin
   FChoice.Clear;
   ShowParks(-1);
   SetBoxText('');
end;

procedure TfraParkList.SetParkList(const aText: string; aKeepRefused: boolean);
var
   before: string;
   changed: TNotifyEvent;
begin
   RequestPOTAParkList;
   before := FChoice.CommaList;

   (* ONE EVENT, AND ONLY FOR A DIFFERENT LIST: AddText's own is held back,
     because it cannot say that a park of the old list is gone. *)
   changed := FOnParksChanged;
   FOnParksChanged := nil;
   try
      FChoice.Clear;
      ShowParks(-1);
      AddText(aText);
   finally
      FOnParksChanged := changed;
   end;

   (* A stored value that is no park is named, not left in the box: the
     operator did not type it here. *)
   if not aKeepRefused then
      begin
      SetBoxText('');
      end;

   if FChoice.CommaList <> before then
      begin
      ParksChanged;
      end;
end;

function TfraParkList.ParkList: string;
begin
   Result := FChoice.CommaList;
end;

function TfraParkList.HasTyped: boolean;
begin
   Result := BoxText <> '';
end;

function TfraParkList.ChosenParks: TPOTAParkArray;
begin
   Result := FChoice.Parks;
end;

procedure TfraParkList.FocusSearch;
begin
   if edtPark.CanSetFocus then
      begin
      edtPark.SetFocus;
      end;
end;

(* Hidden, not 0 high: gtk2 gives a shown widget at least 1 pixel, and that pixel
  made New Contest one taller each time the list came back. *)
function TfraParkList.ShowRowSlot(aShown: boolean; aHeight: integer): boolean;
begin
   Result := pnlRowSlot.Visible <> aShown;
   if not Result then
      begin
      Exit;
      end;
   if aShown then
      begin
      (* alTop places by Top: a hidden slot kept the Top it last had, which can
        be below "Add a park". Just under the TOP of the chosen parks, not their
        bottom: in a window not shown yet nothing is aligned, and the list may
        have grown past where "Add a park" still stands. *)
      pnlRowSlot.Top    := pnlParks.Top + 1;
      pnlRowSlot.Height := aHeight;
      end;
   pnlRowSlot.Visible := aShown;
end;

(* A list box scrolls sideways over its widest row rather than cutting it. *)
procedure TfraParkList.SizeRows(aList: TListBox);
begin
   aList.ScrollWidth := WidestText(aList.Font, aList.Items) + Scale96ToFont(8);
end;

procedure TfraParkList.ShowParks(aSelect: integer);
var
   rows: TStringList;
   dxcc: integer;
   places: string;
   i: integer;
begin
   rows := TStringList.Create;
   try
      for i := 0 to FChoice.Count - 1 do
         begin
         GetPOTAParkEntity(FChoice[i], dxcc, places);
         rows.Add(UTF8Encode(ParkLine(FChoice[i], GetPOTAParkName(FChoice[i]), places)));
         end;
      lstParks.Items.Assign(rows);
   finally
      rows.Free;
   end;
   SizeRows(lstParks);
   lstParks.ItemIndex := Min(aSelect, lstParks.Items.Count - 1);
   btnRemove.Enabled := lstParks.ItemIndex >= 0;
end;

procedure TfraParkList.ShowStatus(const aText: string);
begin
   lblStatus.Caption := UTF8Encode(aText);
   (* Whole, should it wrap to more lines than there are. *)
   lblStatus.Hint := lblStatus.Caption;
end;

(* WHAT THE OPERATOR SHOULD KNOW ABOUT THE LIST ITSELF; nothing once it is
  loaded. The button is offered only when a download can be started. *)
procedure TfraParkList.ShowListState;
begin
   case POTAListState of
      plsNone:
         begin
         ShowStatus(SParkListNoList);
         end;
      plsLoading:
         begin
         ShowStatus(SParkListReading);
         end;
      plsDownloading:
         begin
         ShowStatus(SParkListDownloading);
         end;
      plsDownloadFailed:
         begin
         ShowStatus(SParkListDownloadFailed);
         end;
   else
      begin
      ShowStatus('');
      end;
   end;
   btnDownload.Visible := POTAListState in [plsNone, plsDownloadFailed];
end;

(* THE PARKS THE BOX'S TEXT FINDS, as it is typed; listed when aOpen. *)
procedure TfraParkList.ShowMatches(aOpen: boolean);
var
   text: string;
   search: TPOTAParkSearch;
   rows: TStringList;
   more: string;
   isReferences: boolean;
   i: integer;
begin
   ShowListState;
   text := BoxText;
   if ParkInTheBox <> '' then
      begin
      (* Found and chosen. Its name is not a search. *)
      SetLength(FMatches, 0);
      FPopup.Close;
      FPopup.Row := -1;
      ShowStatus(SParkListPressAdd);
      Exit;
      end;
   isReferences := IsParkReferenceText(text);
   more := '';

   rows := TStringList.Create;
   try
      SetLength(FMatches, 0);
      if POTAParksLoaded and
         (Length(text) >= SHORTEST_SEARCH) then
         begin
         search := TPOTAParkSearch.Create(text, MATCH_LIMIT);
         try
            SetLength(FMatches, search.Count);
            for i := 0 to search.Count - 1 do
               begin
               FMatches[i] := search.Reference[i];
               rows.Add(UTF8Encode(ParkLine(search.Reference[i], search.Name[i],
                                            search.Locations[i])));
               end;
            if search.Total > search.Count then
               begin
               more := UnicodeFormat(SParkListMoreMatches, [search.Count, search.Total]);
               ShowStatus(more);
               end
            else if (search.Total = 0) and (not isReferences) then
               begin
               ShowStatus(UnicodeFormat(SParkListNoMatch, [text]));
               end;
         finally
            search.Free;
         end;
         end;
      if aOpen and (rows.Count > 0) then
         begin
         (* The list hides the status line, so it says it as well. *)
         FPopup.ShowRows(rows, UTF8Encode(more), -1);
         end
      else
         begin
         FPopup.Close;
         FPopup.Row := -1;
         end;
   finally
      rows.Free;
   end;

   (* References with no row to pick -- several at once, or one the list does
     not hold: say how they are added. *)
   if isReferences and POTAParksLoaded and
      (Length(FMatches) = 0) then
      begin
      ShowStatus(SParkListPressAdd);
      end;
end;

(* EVERY REFERENCE IN aText ADDED, and what became of the others said. The
  ones refused stay in the box, to be corrected there. *)
procedure TfraParkList.AddText(const aText: string);
var
   report: TParkAddReport;
   say: string;

   procedure Tell(const aSentence: string; const aParks: TPOTAParkArray);
   begin
      if Length(aParks) = 0 then
         begin
         Exit;
         end;
      if say <> '' then
         begin
         say := say + ' ';
         end;
      say := say + UnicodeFormat(aSentence, [ParksForDisplay(aParks)]);
   end;

begin
   report := TParkAddReport.Create;
   try
      FChoice.AddTyped(aText, report);

      if Length(report.Added) > 0 then
         begin
         ShowParks(-1);
         (* The park just added is the last row; with more parks than rows it
           was added out of sight. *)
         lstParks.TopIndex := lstParks.Items.Count - 1;
         end;
      SetBoxText(ParksForDisplay(report.Refused));

      say := '';
      Tell(SParkListRefused, report.Refused);
      Tell(SParkListAlreadyThere, report.AlreadyThere);
      (* A park added that the list does not hold is the window's to say, for
        as long as it is chosen (uParkStateRow.UnlistedParksNotice). *)
      if say <> '' then
         begin
         ShowStatus(say);
         end;

      if Length(report.Added) > 0 then
         begin
         ParksChanged;
         end;
   finally
      report.Free;
   end;
end;

function TfraParkList.AddTheChosenMatch: boolean;
begin
   Result := (FPopup.Row >= 0) and
             (FPopup.Row <= High(FMatches));
   if Result then
      begin
      AddText(FMatches[FPopup.Row]);
      end;
end;

(* A ROW CHOSEN: its reference and name stand in the box, selected so that
  typing starts another search, and the list closes. Nothing is added. *)
function TfraParkList.PutInTheBox(aRow: integer): boolean;
begin
   Result := (aRow >= 0) and
             (aRow <= High(FMatches));
   if Result then
      begin
      FPicked     := FMatches[aRow];
      FPickedText := Trim(ParkLine(FPicked, GetPOTAParkName(FPicked), ''));
      SetBoxText(FPickedText);
      edtPark.SelectAll;
      end;
end;

(* The park a choice put in the box; '' once the text was edited, which makes
  it ordinary typed text. The reference is kept, never read out of the text:
  a park's name may hold commas and digits. *)
function TfraParkList.ParkInTheBox: string;
begin
   Result := '';
   if (FPicked <> '') and
      (BoxText = FPickedText) then
      begin
      Result := FPicked;
      end;
end;

procedure TfraParkList.PopupChoose(aSender: TObject; aRow: integer);
begin
   PutInTheBox(aRow);
   FocusSearch;
end;

(* ENTER CHOOSES WHILE THE LIST IS OPEN AND ADDS WHEN IT IS NOT. With no row
  gone to, a name that finds one park chooses that one; references typed in
  full were not chosen from the list, and are added. *)
procedure TfraParkList.EnterPressed;
begin
   if FPopup.IsOpen and PutInTheBox(FPopup.Row) then
      begin
      Exit;
      end;
   if FPopup.IsOpen and
      (Length(FMatches) = 1) and
      (not IsParkReferenceText(BoxText)) then
      begin
      PutInTheBox(0);
      Exit;
      end;
   AddWhatIsInTheBox;
end;

(* THE BOX'S CONTENT BECOMES PARKS: the park chosen into it, else the row gone
  to below it, else the references typed, else the one park a name finds.
  False, and the operator told, when it is none of those or part of it was
  refused.

  aClosing: THE WINDOW IS ABOUT TO CLOSE, so a park found by its NAME and not
  chosen is not taken: nobody would see which one it was. It is offered
  instead, and the window stays. *)
function TfraParkList.AddWhatIsInTheBox(aClosing: boolean): boolean;
var
   text: string;
begin
   text := BoxText;
   if ParkInTheBox <> '' then
      begin
      AddText(ParkInTheBox);
      end
   else if AddTheChosenMatch then
      begin
      (* Added. *)
      end
   else if text = '' then
      begin
      Result := True;
      Exit;
      end
   else if IsParkReferenceText(text) then
      begin
      AddText(text);
      end
   else if (Length(FMatches) = 1) and aClosing then
      begin
      ShowStatus(SParkListPressAdd);
      end
   else if Length(FMatches) = 1 then
      begin
      AddText(FMatches[0]);
      end
   else if Length(FMatches) > 1 then
      begin
      ShowStatus(SParkListChooseOne);
      FPopup.Note := SParkListChooseOne;
      end
   else if POTAParksLoaded then
      begin
      ShowStatus(UnicodeFormat(SParkListNoMatch, [text]));
      end
   else
      begin
      ShowStatus(UnicodeFormat(SParkListRefused, [text]));
      end;
   Result := Trim(edtPark.Text) = '';
end;

function TfraParkList.CommitTyped: boolean;
begin
   if not HasTyped then
      begin
      Result := True;
      Exit;
      end;
   Result := AddWhatIsInTheBox(True);
   if not Result then
      begin
      FocusSearch;
      end;
end;

procedure TfraParkList.RemoveTheSelectedPark;
var
   row: integer;
begin
   row := lstParks.ItemIndex;
   if row < 0 then
      begin
      Exit;
      end;
   FChoice.Delete(row);
   ShowParks(row);
   ParksChanged;
end;

function TfraParkList.HeightNeeded: integer;
var
   line, frame, buttonHigh, boxHigh, slotHigh, statusRows, unused: integer;
begin
   line  := TextHeightInFont(Font, 'Wg');
   frame := Scale96ToFont(6);

   ControlPreferredSize(btnAdd, unused, buttonHigh);
   ControlPreferredSize(edtPark, unused, boxHigh);

   pnlParks.Height  := PARK_ROWS * (line + Scale96ToFont(2)) + frame;
   pnlAdd.Height    := Max(pnlAdd.Constraints.MinHeight,
                           Max(Scale96ToFont(28), Max(buttonHigh, boxHigh)));
   statusRows := STATUS_ROWS;
   if btnDownload.Visible then
      begin
      Inc(statusRows);
      end;
   pnlStatus.Height := statusRows * line + Scale96ToFont(2);

   (* pnlRowSlot is hidden, and takes no room, unless the owner has put a
     row in it. *)
   slotHigh := 0;
   if pnlRowSlot.Visible then
      begin
      slotHigh := pnlRowSlot.Height;
      end;
   Result := 2 * line
             + pnlParks.Height + slotHigh + pnlAdd.Height + pnlStatus.Height
             (* The spacing between the parts, as the .lfm has it. *)
             + Scale96ToFont(14);
end;

(* EVENTS *)

procedure TfraParkList.edtParkChange(Sender: TObject);
begin
   if not FWritingBox then
      begin
      ShowMatches(True);
      end;
end;

(* ENTER (EnterPressed) does not reach the window's OK button, which would
  create the contest: the key is consumed on the way down (see
  uNewContestForm.grdFilesKeyDown). With nothing typed it is left alone, so
  Enter in an empty box presses OK as everywhere else.

  THE ARROWS MOVE IN THE MATCHES while they are listed, and DOWN lists them
  again; the focus stays here. ESCAPE closes the list, not the window. TAB
  chooses the match the arrows went to, and goes on to Add. *)
procedure TfraParkList.edtParkKeyDown(Sender: TObject; var Key: Word;
                                      Shift: TShiftState);
begin
   if FPopup.MoveKey(Key, Shift) then
      begin
      Exit;
      end;
   if (Key = VK_RETURN) and (Trim(edtPark.Text) <> '') then
      begin
      Key := 0;
      EnterPressed;
      end
   else if (Key = VK_ESCAPE) and FPopup.IsOpen then
      begin
      Key := 0;
      FPopup.Close;
      FPopup.Row := -1;
      end
   else if (Key = VK_TAB) and FPopup.IsOpen then
      begin
      PutInTheBox(FPopup.Row);
      end
   else if (Key = VK_DOWN) and (Length(FMatches) > 0) then
      begin
      Key := 0;
      ShowMatches(True);
      FPopup.Row := 0;
      end;
end;

(* The row gone to is kept: the Add button takes it. *)
procedure TfraParkList.edtParkExit(Sender: TObject);
begin
   if not FPopup.HasFocus then
      begin
      FPopup.Close;
      end;
end;

procedure TfraParkList.btnAddClick(Sender: TObject);
begin
   AddWhatIsInTheBox;
   FocusSearch;
end;



procedure TfraParkList.lstParksSelectionChange(Sender: TObject; User: boolean);
begin
   btnRemove.Enabled := lstParks.ItemIndex >= 0;
end;

procedure TfraParkList.lstParksKeyDown(Sender: TObject; var Key: Word;
                                       Shift: TShiftState);
begin
   if Key = VK_DELETE then
      begin
      Key := 0;
      RemoveTheSelectedPark;
      end;
end;

procedure TfraParkList.btnRemoveClick(Sender: TObject);
begin
   RemoveTheSelectedPark;
end;

procedure TfraParkList.btnDownloadClick(Sender: TObject);
begin
   RequestPOTAParkDownload;
end;

end.
