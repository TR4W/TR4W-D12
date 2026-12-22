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

  A FRAME, because two windows want it: New Contest, and the Station page of
  Preferences (MY PARK). Neither has to know anything but SetParkList,
  ParkList or ValueToStore, CommitTyped, ChosenParks and the two events.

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
   uPOTAReference,     (* TPOTAParkArray, IsPOTAParkList *)
   uPOTAParkChoice;    (* TPOTAParkChoice -- the parks chosen, and the rules *)

type
   TfraParkList = class(TFrame)
      lblParks: TLabel;
      pnlParks: TPanel;
      lstParks: TListBox;
      btnRemove: TButton;
      (* A ROW OF THE OWNER'S, DIRECTLY UNDER THE CHOSEN PARKS (issue 501).
        Empty and hidden unless the owner puts one in it: New Contest puts
        the State you are in row there, beside the note that asks for it.
        The frame neither knows nor reads what is in it. *)
      pnlRowSlot: TPanel;
      lblAdd: TLabel;
      pnlAdd: TPanel;
      edtPark: TEdit;
      btnAdd: TButton;
      lstMatches: TListBox;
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
      procedure btnAddClick(Sender: TObject);
      procedure lstMatchesDblClick(Sender: TObject);
      procedure lstMatchesKeyDown(Sender: TObject; var Key: Word;
                                  Shift: TShiftState);
      procedure btnDownloadClick(Sender: TObject);
   private
      FChoice: TPOTAParkChoice;
      (* THE REFERENCE OF EACH ROW OF lstMatches, filled in the same pass as
        its Items -- never read back out of the row's text. *)
      FMatches: TPOTAParkArray;
      FOnParksChanged: TNotifyEvent;
      FOnBoxChanged: TNotifyEvent;
      (* WHAT SetParkList WAS GIVEN, the list it made of it, and the pieces it
        left in the box -- see ValueToStore. *)
      FStoredText: string;
      FStoredList: string;
      FStoredRefused: string;
      (* The box is being written by this unit, not typed into. *)
      FWritingBox: boolean;
      procedure ParkListArrived(Sender: TObject);
      procedure ParksChanged;
      procedure ShowParks(aSelect: integer);
      procedure ShowMatches;
      procedure ShowStatus(const aText: string);
      procedure ShowListState;
      procedure SetBoxText(const aText: string);
      function  BoxText: string;
      procedure BoxChanged;
      procedure AddText(const aText: string);
      function  AddWhatIsInTheBox(aClosing: boolean = False): boolean;
      function  AddTheChosenMatch: boolean;
      procedure RemoveTheSelectedPark;
      procedure SizeRows(aList: TListBox);
   public
      constructor Create(aOwner: TComponent); override;
      destructor Destroy; override;

      (* EMPTY, WITH NOTHING TYPED. Raises no event. *)
      procedure Clear;
      (* THE LIST FROM A STORED VALUE, 'US-1234,US-5678'. What is not a park
        in it is left out and named in the status line; with aKeepRefused it
        is left in the box too, to be corrected or deleted there. Raises
        OnParksChanged once, when the list is not what it was. *)
      procedure SetParkList(const aText: string; aKeepRefused: boolean = False);
      (* MY PARK's value: comma separated, no spaces; '' with no park. *)
      function  ParkList: string;
      (* WHAT A SETTINGS PAGE SAVES. The text SetParkList was given, letter for
        letter, while the operator has changed nothing: comparing a value typed
        as 'us-1234' with the list's own 'US-1234' would write, and ask about,
        a park nobody touched. A stored piece that is no park is still in it
        for as long as it stands in the box. A stored value whose parks are
        good and whose commas are not comes back as ParkList writes it. *)
      function  ValueToStore: string;
      (* Something typed stands in the box that is not in the list. A refused
        piece of the stored value, left as it was loaded, is not typed. *)
      function  HasTyped: boolean;
      (* The parks chosen, in the order added -- a copy. *)
      function  ChosenParks: TPOTAParkArray;
      (* WHAT IS TYPED AND NOT ADDED IS ADDED NOW, for a window about to be
        accepted. False when something is left in the box: it was refused, or
        it is a name with no park chosen for it. The status line says which. *)
      function  CommitTyped: boolean;
      procedure FocusSearch;

      (* THE HEIGHT THAT SHOWS EVERY PART IN THE RUNNING FONT, with
        aMatchRows rows of matches. Heights inside are set to match; the
        matches take whatever is left over or missing. *)
      function  HeightForMatchRows(aMatchRows: integer): integer;

      (* A PARK WAS ADDED OR REMOVED, or the park list arrived and what is
        known of the chosen parks changed (their names and states). *)
      property OnParksChanged: TNotifyEvent read FOnParksChanged write FOnParksChanged;
      (* The box's text changed, typed or written: HasTyped may have. *)
      property OnBoxChanged: TNotifyEvent read FOnBoxChanged write FOnBoxChanged;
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
   STATUS_ROWS = 3;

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
   ShowMatches;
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
   ShowMatches;
   BoxChanged;
end;

function TfraParkList.BoxText: string;
begin
   Result := Trim(UTF8Decode(edtPark.Text));
end;

procedure TfraParkList.BoxChanged;
begin
   if Assigned(FOnBoxChanged) then
      begin
      FOnBoxChanged(Self);
      end;
end;

procedure TfraParkList.Clear;
begin
   FStoredText    := '';
   FStoredList    := '';
   FStoredRefused := '';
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

   FStoredText    := Trim(aText);
   FStoredList    := FChoice.CommaList;
   FStoredRefused := '';
   if aKeepRefused then
      begin
      FStoredRefused := BoxText;
      end
   else
      begin
      (* A stored value that is no park is named, not left in the box: the
        operator did not type it here. *)
      FWritingBox := True;
      try
         edtPark.Text := '';
      finally
         FWritingBox := False;
      end;
      lstMatches.Items.Clear;
      SetLength(FMatches, 0);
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

function TfraParkList.ValueToStore: string;
var
   untouched: boolean;
begin
   Result := FChoice.CommaList;
   untouched := (Result = FStoredList) and
                ((FStoredRefused = '') or (BoxText = FStoredRefused));
   if untouched and
      ((FStoredRefused <> '') or IsPOTAParkList(FStoredText)) then
      begin
      Result := FStoredText;
      end;
end;

function TfraParkList.HasTyped: boolean;
begin
   Result := (BoxText <> '') and (BoxText <> FStoredRefused);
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

(* THE PARKS THE BOX'S TEXT FINDS, as it is typed. *)
procedure TfraParkList.ShowMatches;
var
   text: string;
   search: TPOTAParkSearch;
   rows: TStringList;
   isReferences: boolean;
   i: integer;
begin
   ShowListState;
   text := BoxText;
   isReferences := IsParkReferenceText(text);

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
               ShowStatus(UnicodeFormat(SParkListMoreMatches, [search.Count, search.Total]));
               end
            else if (search.Total = 0) and (not isReferences) then
               begin
               ShowStatus(UnicodeFormat(SParkListNoMatch, [text]));
               end;
         finally
            search.Free;
         end;
         end;
      lstMatches.Items.Assign(rows);
   finally
      rows.Free;
   end;
   lstMatches.ItemIndex := -1;
   SizeRows(lstMatches);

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
   unlisted: TPOTAParkArray;
   say: string;
   i: integer;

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

      SetLength(unlisted, 0);
      if POTAParksLoaded then
         begin
         for i := 0 to High(report.Added) do
            begin
            if GetPOTAParkName(report.Added[i]) = '' then
               begin
               SetLength(unlisted, Length(unlisted) + 1);
               unlisted[High(unlisted)] := report.Added[i];
               end;
            end;
         end;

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
      Tell(SParkListNotInList, unlisted);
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
   Result := (lstMatches.ItemIndex >= 0) and
             (lstMatches.ItemIndex <= High(FMatches));
   if Result then
      begin
      AddText(FMatches[lstMatches.ItemIndex]);
      FocusSearch;
      end;
end;

(* THE BOX'S CONTENT BECOMES PARKS: the row chosen below it, else the
  references typed, else the one park a name finds. False, and the operator
  told, when it is none of those or part of it was refused.

  aClosing: THE WINDOW IS ABOUT TO CLOSE, so a park found by its NAME and not
  chosen is not taken: nobody would see which one it was. It is offered
  instead, and the window stays. *)
function TfraParkList.AddWhatIsInTheBox(aClosing: boolean): boolean;
var
   text: string;
begin
   text := BoxText;
   if AddTheChosenMatch then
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
   (* A REFUSED PIECE OF THE STORED VALUE, STILL AS IT WAS LOADED, IS NOT TYPED:
     a stored 'XX' became the one park with XXIII in its name when some other
     setting was saved (GUI test, 2026-12-21). It stays, and whoever checks the
     value names it. *)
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

function TfraParkList.HeightForMatchRows(aMatchRows: integer): integer;
var
   line, frame, buttonHigh, boxHigh, slotHigh, unused: integer;
begin
   line  := TextHeightInFont(Font, 'Wg');
   frame := Scale96ToFont(6);

   ControlPreferredSize(btnAdd, unused, buttonHigh);
   ControlPreferredSize(edtPark, unused, boxHigh);

   pnlParks.Height  := PARK_ROWS * (line + Scale96ToFont(2)) + frame;
   pnlAdd.Height    := Max(pnlAdd.Constraints.MinHeight,
                           Max(Scale96ToFont(28), Max(buttonHigh, boxHigh)));
   pnlStatus.Height := STATUS_ROWS * line + Scale96ToFont(2);

   (* pnlRowSlot is hidden, and takes no room, unless the owner has put a
     row in it. *)
   slotHigh := 0;
   if pnlRowSlot.Visible then
      begin
      slotHigh := pnlRowSlot.Height;
      end;
   Result := 2 * line
             + pnlParks.Height + slotHigh + pnlAdd.Height + pnlStatus.Height
             + aMatchRows * (line + Scale96ToFont(2)) + frame
             (* The spacing between the parts, as the .lfm has it. *)
             + Scale96ToFont(14);
end;

(* EVENTS *)

procedure TfraParkList.edtParkChange(Sender: TObject);
begin
   if not FWritingBox then
      begin
      ShowMatches;
      BoxChanged;
      end;
end;

(* ENTER ADDS, and does not reach the window's OK button, which would create
  the contest: the key is consumed on the way down (see
  uNewContestForm.grdFilesKeyDown). With nothing typed it is left alone, so
  Enter in an empty box presses OK as everywhere else. DOWN goes to the
  matches. *)
procedure TfraParkList.edtParkKeyDown(Sender: TObject; var Key: Word;
                                      Shift: TShiftState);
begin
   if (Key = VK_RETURN) and (Trim(edtPark.Text) <> '') then
      begin
      Key := 0;
      AddWhatIsInTheBox;
      end
   else if (Key = VK_DOWN) and (lstMatches.Items.Count > 0) then
      begin
      Key := 0;
      if lstMatches.ItemIndex < 0 then
         begin
         lstMatches.ItemIndex := 0;
         end;
      if lstMatches.CanSetFocus then
         begin
         lstMatches.SetFocus;
         end;
      end;
end;

procedure TfraParkList.btnAddClick(Sender: TObject);
begin
   AddWhatIsInTheBox;
   FocusSearch;
end;

procedure TfraParkList.lstMatchesDblClick(Sender: TObject);
begin
   AddTheChosenMatch;
end;

procedure TfraParkList.lstMatchesKeyDown(Sender: TObject; var Key: Word;
                                         Shift: TShiftState);
begin
   if Key = VK_RETURN then
      begin
      if AddTheChosenMatch then
         begin
         Key := 0;
         end;
      end;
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
