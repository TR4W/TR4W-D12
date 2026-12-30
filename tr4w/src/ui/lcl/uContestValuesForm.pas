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
unit uContestValuesForm;
{$I ..\..\tr4w.inc}

(*
  TOOLS > THIS CONTEST'S VALUES (plan docs/CONTEST_VALUES_WINDOW_PLAN.md 2.1,
  2.4, 2.5; issues 241, 300, 401, 418). Also opened by Tools > Correct
  Station Facts (on its correction step), by the Preferences Station page's
  button, and by Edit QSO's right-click on Operator (on the Operator row).

  ONE GRID, THE DATA IN ITS CELLS. A row is a station fact the contest asked
  for or states (uStationFactChange.ContestValueRows), plus Operator. The
  only typed field beside the cells is each row's identity and what it
  showed when the window opened (FRows): what changed is judged against that.
  "Sends from the next contact" is the editable column -- a drop-down where
  the choices are known (uContestValues.StationFactChoices, through the
  grid's own pick-list editor in OnSelectEditor), else typed. "Follow the
  station" is a checkbox column: ticked, the contest withdraws its statement
  (ClearContestValue; the log row becomes 'station', ruling Q1). A refused
  value is drawn red by OnPrepareCanvas and named under the grid, no modal.

  THE PARK AND STATE ROWS OF A LOG WHOSE CONTEST ASKS FOR PARKS have a "..."
  button at the end of that cell (issue 524), which opens "Parks of this log"
  (uParkPickerForm). It writes to the cells and applies nothing.

  OK (NY4I's ruling, 2026-12-02): one confirmation listing every edited
  row, old and new; then NEW CONTACTS -- each fact through
  TR4WSettings.TryOverrideForContest or ClearContestValue, followed by
  uLogStore.LogStoreRecordContestStatement (every name of the fact), Operator
  through MainUnit.ApplyOperatorLogin (Login's own steps); then ONE question,
  default No: "Also correct contacts already logged?". Yes shows the second
  step in the same window: one row per correctable value, the edited ones
  ticked, each narrowed by "Only contacts holding" (default: the value this
  contest sent before the edit, ruling Q7; "every contact" is a choice for a
  fact, never for Operator, ruling Q8) and "From log record". That runs
  uLogStore.LogStorePlanLoggedValues, a confirmation with the plan's counts,
  LogStoreCorrectLoggedValues (one backup, one transaction) and
  uEditQSO.AnnounceStationCorrection (rescore when a value scores).

  Every rule is uContestValues' (unit tested); this unit renders and calls.
  MODAL: it is a short task, and a modal form never reaches the main
  window's shortcuts. Every caption is assigned here from uAppStrings; the
  .lfm says '(assigned at run time)'.
*)

interface

uses
   Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, Grids, Graphics,
   uSettingsModel,      (* TStationFact *)
   uStationFactRecord,  (* TLoggedValueKey, TLoggedValueCorrections *)
   uParkPickerForm,     (* TfrmParkPicker -- the parks and their state *)
   uLogRepository;      (* TLoggedValueTally *)

type
   (* Where the window opens: the values, the correction step (Tools >
     Correct Station Facts), or the values with the Operator row selected
     (Edit QSO's "Change in all records..."). *)
   TContestValuesOpening = (cvoValues, cvoCorrectLogged, cvoOperator);

   (* ONE ROW'S IDENTITY AND WHAT IT SHOWED AT OPENING -- the typed field the
     view owns beside its cells. A class, not a record (CLAUDE.md). *)
   TContestValueRow = class
   public
      Key: TLoggedValueKey;
      (* What the Sends cell held when the window opened, and its Follow. *)
      ShownText: string;
      FollowedAtOpen: boolean;
      (* What the contest sent before any edit (Resolved / CurrentOperator):
         the correction's default old value (Q7). *)
      SentBefore: string;
      (* Set by OK: this row was applied to new contacts. *)
      Edited: boolean;
      (* What the logged contacts hold; owned; nil when unreadable. *)
      Tally: TLoggedValueTally;
      destructor Destroy; override;
   end;

   TfrmContestValues = class(TForm)
      pnlValues: TPanel;
      lblIntro: TLabel;
      grdValues: TStringGrid;
      lblProblem: TLabel;
      lblMyCall: TLabel;
      lblCategories: TLabel;
      btnEditCabrillo: TButton;
      btnCorrect: TButton;
      btnOK: TButton;
      btnCancel: TButton;
      pnlCorrect: TPanel;
      lblCorrectIntro: TLabel;
      grdCorrect: TStringGrid;
      lblNotHere: TLabel;
      btnBack: TButton;
      btnApplyCorrect: TButton;
      btnCloseCorrect: TButton;
      procedure FormDestroy(Sender: TObject);
      procedure FormShow(Sender: TObject);
      procedure grdValuesSelectEditor(Sender: TObject; aCol, aRow: integer;
                                      var Editor: TWinControl);
      procedure grdValuesPrepareCanvas(Sender: TObject; aCol, aRow: integer;
                                       aState: TGridDrawState);
      (* AnsiString EXPLICITLY: TSetEditEvent is declared by the LCL, which is
        compiled with 8-bit strings, while `string` here is UnicodeString. *)
      procedure grdValuesSetEditText(Sender: TObject; aCol, aRow: integer;
                                     const aValue: AnsiString);
      procedure grdValuesCheckboxToggled(Sender: TObject; aCol, aRow: integer;
                                         aState: TCheckboxState);
      procedure grdValuesUserCheckboxBitmap(Sender: TObject; const aCol, aRow: integer;
         const aState: TCheckboxState; var aBitmap: TBitmap);
      procedure grdValuesButtonClick(Sender: TObject; aCol, aRow: integer);
      procedure grdValuesMoved(Sender: TObject);
      procedure grdCorrectSelectEditor(Sender: TObject; aCol, aRow: integer;
                                       var Editor: TWinControl);
      procedure btnEditCabrilloClick(Sender: TObject);
      procedure btnCorrectClick(Sender: TObject);
      procedure btnOKClick(Sender: TObject);
      procedure btnBackClick(Sender: TObject);
      procedure btnApplyCorrectClick(Sender: TObject);
      procedure FormCloseQuery(Sender: TObject; var CanClose: boolean);
   private
      FRows: TList;           (* of TContestValueRow, owned; grid row - 1 *)
      FCorrectRows: TList;    (* of TContestValueRow, NOT owned; grdCorrect row - 1 *)
      FCorrected: boolean;
      (* A picture of no size: "Follow the station" of the Park and Operator rows. *)
      FNoCheckBox: TBitmap;
      (* The "..." of the Park and the State row; nil where the contest asks for
        no parks. *)
      btnParkRow: TButton;
      btnStateRow: TButton;
      (* The close question's Save: OK's own path, which may ask more. *)
      function SaveForClose: boolean;
      procedure AssignCaptions;
      procedure LoadRows;
      procedure ShowStatedLines;
      function RowOf(aGridRow: integer): TContestValueRow;
      (* The grid row of a station fact, -1 for none. *)
      function RowOfFact(aFact: TStationFact): integer;
      procedure MakeParkButtons;
      function MakeParkButton(aGridRow: integer): TButton;
      procedure PlaceParkButtons;
      procedure PlaceParkButtonsAgain(Data: PtrInt);
      procedure ParkButtonClick(Sender: TObject);
      function CorrectRowOf(aGridRow: integer): TContestValueRow;
      function SendsText(aGridRow: integer): string;
      function Follows(aGridRow: integer): boolean;
      (* No station value behind this row: Operator, and the parks of a POTA
        log (issue 512). Its Follow cell stays empty. *)
      function NothingToFollow(aRow: TContestValueRow): boolean;
      (* The state this contest will use once OK is pressed, for the parks'
        check: the row's, or the station's where the row follows it. *)
      function StateAfterOK: string;
      function RowProblem(aGridRow: integer): string;
      function FirstProblem: string;
      (* The line under the grid: aProblem in red, else the parks that are not in
        the park list as a caution, which stops nothing (issue 516). *)
      procedure ShowProblemLine(const aProblem: string);
      function UnlistedParksText: string;
      function RowChanged(aGridRow: integer): boolean;
      function NewValueText(aGridRow: integer): string;
      procedure ApplyToNewContacts;
      procedure ShowCorrectStep;
      function FilterChoiceText(aRow: TContestValueRow; aIndex: integer): string;
      function FillFilterChoices(aRow: TContestValueRow; aList: TStrings): integer;
      function BuildCorrections(out aItems: TLoggedValueCorrections): boolean;
   public
      (* Rows, captions and cells, and the opening step. Public so a test
        can drive the streamed form. *)
      procedure Prepare(aOpening: TContestValuesOpening);
      (* The "Parks of this log" window, holding what the cells show; the
        caller frees it. An open cell is ended first, so what it holds counts.
        TakeParksFrom puts its answer in the cells. *)
      function NewParkPicker: TfrmParkPicker;
      procedure TakeParksFrom(aPicker: TfrmParkPicker);
      property ParkButton: TButton read btnParkRow;
      property StateButton: TButton read btnStateRow;
      (* Did the correction change logged contacts? *)
      property Corrected: boolean read FCorrected;
   end;

(* Open the window, modal. Refused with a message while the log is read-only
  or unusable. True when logged contacts were corrected; Edit QSO closes
  on that, because its QSO changed under it. Main thread. *)
function ShowContestValues(aOpening: TContestValuesOpening): boolean;

(* CORRECT LOGGED CONTACTS: the plan, ONE confirmation naming the counts and
  the backup (Cancel is the default and the Esc answer), then the backup,
  one transaction, and the announce with one rescore where a value scores.
  Each failure is said. True, with the rows changed in aChanged, only when
  something was committed. Shared by this window's correction step and View
  / Edit Log's Change Common Values (uCommonValuesForm), so the two cannot
  drift. Main thread. *)
function RunLoggedValueCorrections(const aItems: TLoggedValueCorrections;
                                   out aChanged: integer): boolean;

implementation

{$R *.lfm}

uses
   Dialogs,
   uDrawnColors,        (* RoleColor -- light or dark, issue 408 *)
   utils_text,          (* LclText, UnicodeFormat, ValChecked *)
   uAppStrings,
   uAppPaths,           (* BackupDir *)
   uContestBase,        (* TContestBase, ContestUsesStationFact *)
   uContestRegistry,    (* ContestIdentity *)
   uOpenLogExchange,    (* TOpenLogExchangeWatch *)
   uStationFactChange,  (* ContestValueRows, ContestValueSource, ClearContestValue *)
   uContestValues,      (* the rules *)
   uPOTAActivation,     (* ParkStateConflict -- the parks against the state (issue 502) *)
   uParkStateRow,       (* UnlistedParksNotice *)
   uPOTAListOffer,      (* OfferParkListDownloadOnce *)
   uPOTAParks,          (* RequestPOTAParkList *)
   uLogStore,           (* the statements, the tally, the correction *)
   uEditQSO,            (* AnnounceStationCorrection *)
   uLCLFormHelpers,     (* OwnFormByMainWindow *)
   uPrefsForm,          (* ReloadPreferencesStationPage *)
   VC,                  (* CurrentOperator *)
   PostUnit,            (* Contest *)
   MainUnit;            (* ApplyOperatorLogin, OpenStationInformationWindow *)

const
   COL_VALUE   = 0;
   COL_SENDS   = 1;
   COL_FOLLOW  = 2;
   COL_SOURCE  = 3;
   COL_STATION = 4;
   COL_LOGGED  = 5;
   COL_EFFECT  = 6;

   CCOL_TICK    = 0;
   CCOL_VALUE   = 1;
   CCOL_TO      = 2;
   CCOL_HOLDING = 3;
   CCOL_FROM    = 4;

   CHECKED   = '1';
   UNCHECKED = '0';

destructor TContestValueRow.Destroy;
begin
   Tally.Free;
   inherited Destroy;
end;

(* A message box, its text through LclText. *)
procedure Say(const aText: string);
begin
   ShowMessage(LclText(aText));
end;

function ShowContestValues(aOpening: TContestValuesOpening): boolean;
var
   f: TfrmContestValues;
begin
   Result := False;
   (* Asked before anything is shown: a read-only log takes no change. *)
   if LogStoreIsReadOnly then
      begin
      Say(SStationCorrectionReadOnly);
      Exit;
      end;
   if not LogStoreIsUsable then
      begin
      Say(SStationCorrectionFailed);
      Exit;
      end;
   f := TfrmContestValues.Create(nil);
   try
      OwnFormByMainWindow(f);
      f.Prepare(aOpening);
      f.ShowModal;
      Result := f.Corrected;
   finally
      f.Free;
   end;
end;

function KeyCaption(const aKey: TLoggedValueKey): string;
begin
   if aKey.IsOperator then
      begin
      Result := SContestValuesOperator;
      end
   else
      begin
      Result := StationFactCaption(aKey.Fact);
      end;
end;

procedure TfrmContestValues.FormDestroy(Sender: TObject);
var
   i: integer;
begin
   Application.RemoveAsyncCalls(Self);
   FreeAndNil(FNoCheckBox);
   if FRows <> nil then
      begin
      for i := 0 to FRows.Count - 1 do
         begin
         TContestValueRow(FRows[i]).Free;
         end;
      FRows.Free;
      FRows := nil;
      end;
   FCorrectRows.Free;
   FCorrectRows := nil;
end;

procedure TfrmContestValues.Prepare(aOpening: TContestValuesOpening);
var
   i: integer;
begin
   AssignCaptions;
   (* The list is what knows which state a park is in. Nothing when it is
     loaded already, which it is once the program has started. *)
   if ContestIdentity(Contest).OffersParkTools then
      begin
      RequestPOTAParkList;
      end;
   LoadRows;
   ShowProblemLine('');
   ShowStatedLines;
   pnlCorrect.Visible := False;
   pnlValues.Visible := True;
   if aOpening = cvoOperator then
      begin
      for i := 0 to FRows.Count - 1 do
         begin
         if TContestValueRow(FRows[i]).Key.IsOperator then
            begin
            grdValues.Row := grdValues.FixedRows + i;
            grdValues.Col := COL_SENDS;
            end;
         end;
      ActiveControl := grdValues;
      end
   else if aOpening = cvoCorrectLogged then
      begin
      ShowCorrectStep;
      end;
end;

procedure TfrmContestValues.AssignCaptions;
begin
   Caption := SContestValuesTitle;
   lblIntro.Caption := SContestValuesIntro;
   grdValues.Columns[COL_VALUE].Title.Caption   := SContestValuesColValue;
   grdValues.Columns[COL_SENDS].Title.Caption   := SContestValuesColSends;
   grdValues.Columns[COL_FOLLOW].Title.Caption  := SContestValuesColFollow;
   grdValues.Columns[COL_SOURCE].Title.Caption  := SContestValuesColSource;
   grdValues.Columns[COL_STATION].Title.Caption := SContestValuesColStation;
   grdValues.Columns[COL_LOGGED].Title.Caption  := SContestValuesColLogged;
   grdValues.Columns[COL_EFFECT].Title.Caption  := SContestValuesColEffect;
   lblProblem.Caption := '';
   btnEditCabrillo.Caption := SContestValuesEditCabrillo;
   btnCorrect.Caption := SContestValuesCorrectButton;
   btnOK.Caption := SContestValuesOK;
   btnCancel.Caption := SContestValuesCancel;
   lblCorrectIntro.Caption := SContestValuesCorrectIntro;
   grdCorrect.Columns[CCOL_TICK].Title.Caption    := SContestValuesColCorrect;
   grdCorrect.Columns[CCOL_VALUE].Title.Caption   := SContestValuesColValue;
   grdCorrect.Columns[CCOL_TO].Title.Caption      := SContestValuesColCorrectTo;
   grdCorrect.Columns[CCOL_HOLDING].Title.Caption := SContestValuesColOnlyHolding;
   grdCorrect.Columns[CCOL_FROM].Title.Caption    := SContestValuesColFromRecord;
   lblNotHere.Caption := '';
   btnBack.Caption := SContestValuesBack;
   btnApplyCorrect.Caption := SStationCorrectionChangeButton;
   btnCloseCorrect.Caption := SStationCorrectionCancelButton;
end;

procedure TfrmContestValues.LoadRows;
var
   openContest: TContestBase;
   facts: TStationFacts;
   fact: TStationFact;
   row: TContestValueRow;
   r: integer;
   op: string;
begin
   FRows := TList.Create;
   FCorrectRows := TList.Create;
   openContest := ContestIdentity(Contest);
   facts := ContestValueRows(Settings, openContest);

   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      if fact in facts then
         begin
         row := TContestValueRow.Create;
         row.Key.IsOperator := False;
         row.Key.Fact := fact;
         row.FollowedAtOpen := ContestValueSource(Settings, fact) = cvsFollowsStation;
         row.ShownText := Settings.My.ResolvedAtNextStart(fact);
         row.SentBefore := Settings.My.Resolved(fact);
         row.Tally := LogStoreTallyLoggedValues(row.Key);
         FRows.Add(row);
         end;
      end;
   (* Operator last: it is this position's, not the contest's (plan 2.5). *)
   op := CharBufferText(CurrentOperator);
   row := TContestValueRow.Create;
   row.Key.IsOperator := True;
   row.Key.Fact := Low(TStationFact);
   row.FollowedAtOpen := False;
   row.ShownText := op;
   row.SentBefore := op;
   row.Tally := LogStoreTallyLoggedValues(row.Key);
   FRows.Add(row);

   grdValues.BeginUpdate;
   try
      grdValues.RowCount := grdValues.FixedRows + FRows.Count;
      for r := 0 to FRows.Count - 1 do
         begin
         row := TContestValueRow(FRows[r]);
         grdValues.Cells[COL_VALUE, grdValues.FixedRows + r] := LclText(KeyCaption(row.Key));
         grdValues.Cells[COL_SENDS, grdValues.FixedRows + r] := LclText(row.ShownText);
         grdValues.Cells[COL_LOGGED, grdValues.FixedRows + r] := LclText(LoggedValuesText(row.Tally));
         if row.Key.IsOperator then
            begin
            (* Not a station fact: nothing to follow. Left empty, and a toggle
               is undone (grdValuesCheckboxToggled). *)
            grdValues.Cells[COL_FOLLOW, grdValues.FixedRows + r] := '';
            grdValues.Cells[COL_SOURCE, grdValues.FixedRows + r] := LclText(OperatorSourceText);
            grdValues.Cells[COL_STATION, grdValues.FixedRows + r] :=
               LclText(UnicodeFormat(SContestValuesMyCallFallback, [Settings.My.Call]));
            grdValues.Cells[COL_EFFECT, grdValues.FixedRows + r] := LclText(LivenessText(vlNextContact));
            end
         else
            begin
            if NothingToFollow(row) then
               begin
               grdValues.Cells[COL_FOLLOW, grdValues.FixedRows + r] := '';
               end
            else if row.FollowedAtOpen then
               begin
               grdValues.Cells[COL_FOLLOW, grdValues.FixedRows + r] := CHECKED;
               end
            else
               begin
               grdValues.Cells[COL_FOLLOW, grdValues.FixedRows + r] := UNCHECKED;
               end;
            grdValues.Cells[COL_SOURCE, grdValues.FixedRows + r] :=
               LclText(ContestValueSourceText(Settings, row.Key.Fact));
            grdValues.Cells[COL_STATION, grdValues.FixedRows + r] :=
               LclText(StationDefaultText(Settings, row.Key.Fact));
            grdValues.Cells[COL_EFFECT, grdValues.FixedRows + r] :=
               LclText(LivenessText(StationFactLiveness(
                  ContestUsesStationFact(openContest, row.Key.Fact), row.Key.Fact)));
            end;
         end;
   finally
      grdValues.EndUpdate;
   end;
   MakeParkButtons;
end;

function TfrmContestValues.RowOfFact(aFact: TStationFact): integer;
var
   r: integer;
   row: TContestValueRow;
begin
   Result := -1;
   for r := grdValues.FixedRows to grdValues.RowCount - 1 do
      begin
      row := RowOf(r);
      if (row <> nil) and (not row.Key.IsOperator) and
         (row.Key.Fact = aFact) then
         begin
         Result := r;
         Exit;
         end;
      end;
end;

(* ---------------------------------------------- the parks (issue 524) -- *)

(* THE CONTEST SAYS WHETHER IT ASKS FOR PARKS, by New Contest's own prompts. *)
procedure TfrmContestValues.MakeParkButtons;
var
   parks, state: TNewContestPrompt;
begin
   if (not ParkPromptsOf(ContestIdentity(Contest), parks, state)) or
      (RowOfFact(sfPark) < 0) then
      begin
      Exit;
      end;
   btnParkRow := MakeParkButton(RowOfFact(sfPark));
   if (state.InputType = nitParkState) and
      (RowOfFact(sfState) >= 0) then
      begin
      btnStateRow := MakeParkButton(RowOfFact(sfState));
      end;
end;

(* A REAL BUTTON OVER THE END OF THE CELL, not the grid's own cbsEllipsis: that
  one is there only while the cell is being edited, and nobody would find it.
  It stands on the panel, so scrolling the grid does not carry it along. *)
function TfrmContestValues.MakeParkButton(aGridRow: integer): TButton;
begin
   Result := TButton.Create(Self);
   Result.Visible  := False;
   Result.Parent   := pnlValues;
   Result.Caption  := '...';
   Result.Hint     := UTF8Encode(SParkPickerOpenHint);
   Result.ShowHint := True;
   Result.AccessibleName := grdValues.Cells[COL_VALUE, aGridRow];
   Result.OnClick  := ParkButtonClick;
   (* Tab goes from the grid to them. *)
   Result.TabOrder := btnEditCabrillo.TabOrder;
end;

(* AT THE END OF THEIR CELLS, or hidden while the cell is scrolled out of view.
  The grid scrolls by whole columns and rows (no goSmoothScroll in the .lfm),
  because it reports nothing while it scrolls within one. *)
procedure TfrmContestValues.PlaceParkButtons;

   procedure Place(aButton: TButton; aRow: integer);
   var
      cell: TRect;
      corner: TPoint;
      size: integer;
   begin
      if aButton = nil then
         begin
         Exit;
         end;
      cell := grdValues.CellRect(COL_SENDS, aRow);
      if (cell.Right <= cell.Left)             or
         (cell.Left < 0)                       or
         (cell.Top < 0)                        or
         (cell.Right > grdValues.ClientWidth)  or
         (cell.Bottom > grdValues.ClientHeight) then
         begin
         aButton.Visible := False;
         Exit;
         end;
      size   := cell.Bottom - cell.Top;
      corner := pnlValues.ScreenToClient(
                   grdValues.ClientToScreen(Point(cell.Right - size - 1, cell.Top)));
      aButton.SetBounds(corner.X, corner.Y, size, size - 1);
      aButton.Visible := True;
      aButton.BringToFront;
   end;

begin
   if (btnParkRow = nil) or (not grdValues.HandleAllocated) then
      begin
      Exit;
      end;
   Place(btnParkRow, RowOfFact(sfPark));
   Place(btnStateRow, RowOfFact(sfState));
end;

procedure TfrmContestValues.FormShow(Sender: TObject);
begin
   PlaceParkButtons;
   (* AND ONCE THE WINDOW IS UP. gtk2 lays the grid out after this event, and
     until then does not count the grid's border: the buttons stood two pixels
     high and to the left of their cells until something moved. *)
   Application.QueueAsyncCall(PlaceParkButtonsAgain, 0);
end;

procedure TfrmContestValues.PlaceParkButtonsAgain(Data: PtrInt);
begin
   PlaceParkButtons;
end;

procedure TfrmContestValues.grdValuesMoved(Sender: TObject);
begin
   PlaceParkButtons;
end;

procedure TfrmContestValues.grdValuesButtonClick(Sender: TObject; aCol, aRow: integer);
begin
   ParkButtonClick(Sender);
end;

procedure TfrmContestValues.ParkButtonClick(Sender: TObject);
var
   picker: TfrmParkPicker;
begin
   OfferParkListDownloadOnce;
   picker := NewParkPicker;
   try
      if picker.ShowModal = mrOk then
         begin
         TakeParksFrom(picker);
         end;
   finally
      picker.Free;
   end;
end;

function TfrmContestValues.NewParkPicker: TfrmParkPicker;
begin
   grdValues.EditorMode := False;
   Result := TfrmParkPicker.Create(Self);
   Result.PopupMode   := pmExplicit;
   Result.PopupParent := Self;
   Result.Prepare(ContestIdentity(Contest), SendsText(RowOfFact(sfPark)), StateAfterOK);
end;

(* INTO THE CELLS, AS IF TYPED THERE: nothing is applied before this window's own
  OK. A state that is the one this log would use anyway changes nothing, so a
  State row that follows the station goes on following it; another one is this
  contest's own, and its Follow is cleared (NY4I, 2026-12-23). *)
procedure TfrmContestValues.TakeParksFrom(aPicker: TfrmParkPicker);
var
   parks, state: integer;
begin
   parks := RowOfFact(sfPark);
   state := RowOfFact(sfState);
   if (state >= 0) and aPicker.StateAsked and
      (UpperCase(aPicker.State) <> UpperCase(Trim(StateAfterOK))) then
      begin
      grdValues.Cells[COL_SENDS, state]  := LclText(aPicker.State);
      grdValues.Cells[COL_FOLLOW, state] := UNCHECKED;
      end;
   (* The same parks written another way are not a change. *)
   if ContestValueToState(sfPark, SendsText(parks)) <> aPicker.Parks then
      begin
      grdValues.Cells[COL_SENDS, parks] := LclText(aPicker.Parks);
      end;
   ShowProblemLine(FirstProblem);
   grdValues.Invalidate;
end;

procedure TfrmContestValues.ShowStatedLines;
var
   categories: string;
begin
   (* MY CALL and the categories are read only here (ruling Q2); the
     categories' editor is Edit Cabrillo Summary. *)
   if (Trim(Settings.My.MainCallsign) <> '') and
      (UpperCase(Trim(Settings.My.MainCallsign)) <> UpperCase(Trim(Settings.My.Call))) then
      begin
      lblMyCall.Caption := LclText(UnicodeFormat(SContestValuesMyCallDiffers,
                                                 [Settings.My.Call, Settings.My.MainCallsign]));
      end
   else
      begin
      lblMyCall.Caption := LclText(UnicodeFormat(SContestValuesMyCall, [Settings.My.Call]));
      end;
   categories := StatedCategoriesText(Settings);
   if categories = '' then
      begin
      lblCategories.Caption := LclText(SContestValuesCategoriesNone);
      end
   else
      begin
      lblCategories.Caption := LclText(UnicodeFormat(SContestValuesCategories, [categories]));
      end;
end;

function TfrmContestValues.RowOf(aGridRow: integer): TContestValueRow;
var
   i: integer;
begin
   Result := nil;
   i := aGridRow - grdValues.FixedRows;
   if (FRows <> nil) and (i >= 0) and (i < FRows.Count) then
      begin
      Result := TContestValueRow(FRows[i]);
      end;
end;

function TfrmContestValues.CorrectRowOf(aGridRow: integer): TContestValueRow;
var
   i: integer;
begin
   Result := nil;
   i := aGridRow - grdCorrect.FixedRows;
   if (FCorrectRows <> nil) and (i >= 0) and (i < FCorrectRows.Count) then
      begin
      Result := TContestValueRow(FCorrectRows[i]);
      end;
end;

function TfrmContestValues.SendsText(aGridRow: integer): string;
begin
   Result := Trim(UTF8Decode(grdValues.Cells[COL_SENDS, aGridRow]));
end;

function TfrmContestValues.Follows(aGridRow: integer): boolean;
var
   row: TContestValueRow;
begin
   row := RowOf(aGridRow);
   Result := (row <> nil) and (not row.Key.IsOperator) and
             (grdValues.Cells[COL_FOLLOW, aGridRow] = CHECKED);
end;

function TfrmContestValues.NothingToFollow(aRow: TContestValueRow): boolean;
begin
   Result := aRow.Key.IsOperator or (not StationHoldsFact(aRow.Key.Fact));
end;

function TfrmContestValues.StateAfterOK: string;
var
   r: integer;
begin
   Result := Settings.My.ResolvedAtNextStart(sfState);
   r := RowOfFact(sfState);
   if r < 0 then
      begin
      Exit;
      end;
   (* A blank follows the station too (RowChanged). *)
   if Follows(r) or (SendsText(r) = '') then
      begin
      Result := Settings.My.StationValue(sfState);
      end
   else
      begin
      Result := SendsText(r);
      end;
end;

function TfrmContestValues.RowProblem(aGridRow: integer): string;
var
   row: TContestValueRow;
begin
   Result := '';
   row := RowOf(aGridRow);
   if row = nil then
      begin
      Exit;
      end;
   if row.Key.IsOperator then
      begin
      if SendsText(aGridRow) <> Trim(row.ShownText) then
         begin
         Result := OperatorCallProblem(SendsText(aGridRow));
         end;
      end
   else if not Follows(aGridRow) then
      begin
      Result := ContestValueProblem(ContestIdentity(Contest), row.Key.Fact,
                                    SendsText(aGridRow));
      (* A PARK THAT IS NOT IN THE STATE YOU ARE IN IS REFUSED, as New Contest
        refuses it (issue 502, NY4I: block). Marked on the parks; correcting
        the state clears it as well. *)
      if (Result = '') and (row.Key.Fact = sfPark) then
         begin
         Result := ParkStateConflict(SendsText(aGridRow), StateAfterOK);
         end;
      end;
end;

function TfrmContestValues.FirstProblem: string;
var
   r: integer;
   problem: string;
begin
   Result := '';
   for r := grdValues.FixedRows to grdValues.RowCount - 1 do
      begin
      problem := RowProblem(r);
      if problem <> '' then
         begin
         Result := UnicodeFormat(SContestValuesProblem, [KeyCaption(RowOf(r).Key), problem]);
         Exit;
         end;
      end;
end;

function TfrmContestValues.UnlistedParksText: string;
var
   r: integer;
begin
   Result := '';
   r := RowOfFact(sfPark);
   if r >= 0 then
      begin
      Result := UnlistedParksNotice(SendsText(r));
      end;
end;

procedure TfrmContestValues.ShowProblemLine(const aProblem: string);
var
   caution: string;
begin
   caution := '';
   if aProblem = '' then
      begin
      caution := UnlistedParksText;
      end;
   if caution = '' then
      begin
      lblProblem.Transparent := True;
      lblProblem.Font.Color  := RoleColor(crErrorText);
      lblProblem.Caption     := LclText(aProblem);
      end
   else
      begin
      (* New Contest's caution: the tip's color and the warning sign. *)
      lblProblem.Transparent := False;
      lblProblem.Color       := clInfoBk;
      lblProblem.Font.Color  := clInfoText;
      lblProblem.Caption     := LclText(' ' + WideChar($26A0) + ' ' + caution);
      end;
end;

function TfrmContestValues.RowChanged(aGridRow: integer): boolean;
var
   row: TContestValueRow;
begin
   Result := False;
   row := RowOf(aGridRow);
   if row = nil then
      begin
      Exit;
      end;
   if row.Key.IsOperator then
      begin
      Result := UpperCase(SendsText(aGridRow)) <> UpperCase(Trim(row.ShownText));
      end
   else if Follows(aGridRow) or (SendsText(aGridRow) = '') then
      begin
      (* A blank follows the station too (ruling Q4). *)
      Result := not row.FollowedAtOpen;
      end
   else
      begin
      Result := row.FollowedAtOpen or (SendsText(aGridRow) <> Trim(row.ShownText));
      end;
end;

function TfrmContestValues.NewValueText(aGridRow: integer): string;
var
   row: TContestValueRow;
begin
   row := RowOf(aGridRow);
   if (row <> nil) and NothingToFollow(row) and (SendsText(aGridRow) = '') then
      begin
      Result := SContestValuesValueNone;
      end
   else if (row <> nil) and (not row.Key.IsOperator) and
      (Follows(aGridRow) or (SendsText(aGridRow) = '')) then
      begin
      Result := UnicodeFormat(SContestValuesFollowText,
                              [Settings.My.StationValue(row.Key.Fact)]);
      end
   else
      begin
      Result := SendsText(aGridRow);
      end;
end;

procedure TfrmContestValues.grdValuesSelectEditor(Sender: TObject; aCol, aRow: integer;
                                                  var Editor: TWinControl);
var
   row: TContestValueRow;
   choices: TStringList;
   button: TButton;
   i: integer;
begin
   (* A drop-down where the choices are known: the grid's own pick-list
     editor, refilled for this row. Otherwise the grid's text editor. *)
   if aCol <> COL_SENDS then
      begin
      Exit;
      end;
   row := RowOf(aRow);
   if (row = nil) or row.Key.IsOperator then
      begin
      Exit;
      end;

   (* A row with a "..." is edited short of it: the grid's text editor with a
     button of its own, as wide, under ours. *)
   button := nil;
   if row.Key.Fact = sfPark then
      begin
      button := btnParkRow;
      end
   else if row.Key.Fact = sfState then
      begin
      button := btnStateRow;
      end;
   if button <> nil then
      begin
      Editor := grdValues.EditorByStyle(cbsEllipsis);
      for i := 0 to Editor.ControlCount - 1 do
         begin
         if Editor.Controls[i] is TButtonCellEditor then
            begin
            Editor.Controls[i].Width := button.Width;
            end;
         end;
      Exit;
      end;

   choices := TStringList.Create;
   try
      StationFactChoices(row.Key.Fact, choices);
      if choices.Count > 0 then
         begin
         Editor := grdValues.EditorByStyle(cbsPickList);
         if Editor is TCustomComboBox then
            begin
            TCustomComboBox(Editor).Items.Assign(choices);
            end;
         end;
   finally
      choices.Free;
   end;
end;

procedure TfrmContestValues.grdValuesPrepareCanvas(Sender: TObject; aCol, aRow: integer;
                                                   aState: TGridDrawState);
begin
   (* A refused value is drawn red where it is typed; the reason is below. *)
   if (aCol = COL_SENDS) and (aRow >= grdValues.FixedRows) and (RowProblem(aRow) <> '') then
      begin
      grdValues.Canvas.Font.Color := RoleColor(crErrorText);
      end;
end;

procedure TfrmContestValues.grdValuesSetEditText(Sender: TObject; aCol, aRow: integer;
                                                 const aValue: AnsiString);
var
   row: TContestValueRow;
begin
   (* Typing a value states it: the row no longer follows the station. *)
   row := RowOf(aRow);
   if (aCol = COL_SENDS) and (row <> nil) and (not NothingToFollow(row)) and
      (Trim(UTF8Decode(aValue)) <> '') then
      begin
      grdValues.Cells[COL_FOLLOW, aRow] := UNCHECKED;
      end;
   ShowProblemLine(FirstProblem);
   (* The state decides whether the PARKS row is red, and the grid redraws
     only the cell being typed in. *)
   grdValues.Invalidate;
end;

(* NO CHECK BOX WHERE THERE IS NO STATION DEFAULT TO FOLLOW (NY4I, 2026-12-23):
  the parks are the log's, the operator is this position's. A grid draws a grayed box, ticked, for
  a cell that holds neither of its two values. *)
procedure TfrmContestValues.grdValuesUserCheckboxBitmap(Sender: TObject;
   const aCol, aRow: integer; const aState: TCheckboxState; var aBitmap: TBitmap);
var
   row: TContestValueRow;
begin
   row := RowOf(aRow);
   if (aCol = COL_FOLLOW) and (row <> nil) and NothingToFollow(row) then
      begin
      if FNoCheckBox = nil then
         begin
         FNoCheckBox := TBitmap.Create;
         end;
      aBitmap := FNoCheckBox;
      end;
end;

procedure TfrmContestValues.grdValuesCheckboxToggled(Sender: TObject; aCol, aRow: integer;
                                                     aState: TCheckboxState);
var
   row: TContestValueRow;
begin
   row := RowOf(aRow);
   if (aCol <> COL_FOLLOW) or (row = nil) then
      begin
      Exit;
      end;
   if NothingToFollow(row) then
      begin
      (* No station default to follow. *)
      grdValues.Cells[COL_FOLLOW, aRow] := '';
      Exit;
      end;
   if aState = cbChecked then
      begin
      (* Following: the cell shows what will be sent, the station's value. *)
      grdValues.Cells[COL_SENDS, aRow] := LclText(Settings.My.StationValue(row.Key.Fact));
      end;
   ShowProblemLine(FirstProblem);
end;

procedure TfrmContestValues.btnEditCabrilloClick(Sender: TObject);
begin
   (* The categories' own editor, modal over this one; the line is reread. *)
   OpenStationInformationWindow(nil);
   ShowStatedLines;
end;

procedure TfrmContestValues.btnCorrectClick(Sender: TObject);
begin
   grdValues.EditorMode := False;
   ShowCorrectStep;
end;

procedure TfrmContestValues.btnOKClick(Sender: TObject);
var
   r: integer;
   lines: string;
   problem: string;
   anyCorrectable: boolean;
   row: TContestValueRow;
   answer: TModalResult;
   watch: TOpenLogExchangeWatch;
   notice: string;
begin
   (* OK IS THE DEFAULT BUTTON, so Enter typed in a cell editor arrives
     here too. There it only ends the edit: the operator is still typing. A
     mouse click moves the focus to the button first, which ends the edit, so
     this test does not stop it. *)
   if grdValues.EditorMode and (ActiveControl <> nil) and
      grdValues.IsParentOf(ActiveControl) then
      begin
      grdValues.EditorMode := False;
      Exit;
      end;
   grdValues.EditorMode := False;
   problem := FirstProblem;
   ShowProblemLine(problem);
   if problem <> '' then
      begin
      Say(SContestValuesFixFirst);
      Exit;
      end;

   lines := '';
   for r := grdValues.FixedRows to grdValues.RowCount - 1 do
      begin
      if RowChanged(r) then
         begin
         row := RowOf(r);
         if lines <> '' then
            begin
            lines := lines + sLineBreak;
            end;
         lines := lines + UnicodeFormat(SContestValuesConfirmLine,
                                        [KeyCaption(row.Key), row.ShownText, NewValueText(r)]);
         end;
      end;
   if lines = '' then
      begin
      ModalResult := mrOk;
      Exit;
      end;

   (* ONE CONFIRMATION listing every edited row. Cancel is the Esc answer;
     compared by modal result, never by position (GTK orders them the
     other way). *)
   answer := QuestionDlg(LclText(SContestValuesTitle),
                         LclText(UnicodeFormat(SContestValuesConfirm, [lines])),
                         mtConfirmation,
                         [mrOk,     LclText(SContestValuesApplyButton), 'IsDefault',
                          mrCancel, LclText(SContestValuesCancel), 'IsCancel'], 0);
   if answer <> mrOk then
      begin
      Exit;
      end;

   (* As Preferences: a value the exchange depends on is held until the next start,
     and that is said before anything is asked about the contacts (issue 592). *)
   watch := TOpenLogExchangeWatch.Create;
   try
      ApplyToNewContacts;
      notice := watch.Notice;
   finally
      watch.Free;
   end;
   if notice <> '' then
      begin
      ShowMessage(LclText(notice));
      end;

   (* THEN ONE QUESTION, DEFAULT NO (NY4I, 2026-12-02). *)
   anyCorrectable := False;
   for r := 0 to FRows.Count - 1 do
      begin
      row := TContestValueRow(FRows[r]);
      if row.Edited and RowIsCorrectable(row.Key) then
         begin
         anyCorrectable := True;
         end;
      end;
   if anyCorrectable then
      begin
      answer := QuestionDlg(LclText(SContestValuesTitle),
                            LclText(SContestValuesAskCorrect),
                            mtConfirmation,
                            [mrYes, LclText(SContestValuesAskYes),
                             mrNo,  LclText(SContestValuesAskNo), 'IsDefault', 'IsCancel'], 0);
      if answer = mrYes then
         begin
         ShowCorrectStep;
         Exit;
         end;
      end;
   ModalResult := mrOk;
end;

function TfrmContestValues.SaveForClose: boolean;
begin
   ModalResult := mrNone;
   btnOKClick(nil);
   Result := ModalResult = mrOk;
end;

(* ESCAPE, CANCEL AND THE X ASK when a value was edited on the values step
  (NY4I, 2026-12-04). OK closes with mrOk and is not asked about; the
  correction step changes nothing until its own button, and is not asked
  about either. An open cell is ended first, so what it holds counts. *)
procedure TfrmContestValues.FormCloseQuery(Sender: TObject; var CanClose: boolean);
var
   r: integer;
   changed: boolean;
begin
   CanClose := True;
   if (ModalResult = mrOk) or (not pnlValues.Visible) then
      begin
      Exit;
      end;
   grdValues.EditorMode := False;
   changed := False;
   for r := grdValues.FixedRows to grdValues.RowCount - 1 do
      begin
      if RowChanged(r) then
         begin
         changed := True;
         end;
      end;
   CanClose := MayCloseWithChanges(changed, Caption, SaveForClose, nil);
end;

procedure TfrmContestValues.ApplyToNewContacts;
var
   r: integer;
   row: TContestValueRow;
   command: string;
begin
   for r := grdValues.FixedRows to grdValues.RowCount - 1 do
      begin
      if not RowChanged(r) then
         begin
         Continue;
         end;
      row := RowOf(r);
      if row.Key.IsOperator then
         begin
         (* Login's own steps; the check already passed (RowProblem). *)
         row.Edited := ApplyOperatorLogin(SendsText(r));
         Continue;
         end;

      command := StationFactCommand(row.Key.Fact);
      if Follows(r) or (SendsText(r) = '') then
         begin
         row.Edited := ClearContestValue(Settings, row.Key.Fact);
         end
      else
         begin
         row.Edited := Settings.TryOverrideForContest(command,
                          ContestValueToState(row.Key.Fact, SendsText(r)));
         end;
      if row.Edited then
         begin
         (* Every name of the fact (Stage 1); in /EXPORT a no-op. *)
         LogStoreRecordContestStatement(command);
         end;
      end;

   (* The other editor of these values shows them again (plan risk 3). *)
   ReloadPreferencesStationPage;
end;

function TfrmContestValues.FilterChoiceText(aRow: TContestValueRow; aIndex: integer): string;
begin
   Result := '';
   if (aRow.Tally <> nil) and (aIndex >= 0) and (aIndex < aRow.Tally.Count) then
      begin
      Result := LoggedValueText(aRow.Tally.Values[aIndex]);
      end;
end;

function TfrmContestValues.FillFilterChoices(aRow: TContestValueRow; aList: TStrings): integer;
begin
   (* The rule is uContestValues' (shared with Change Common Values).
     Answers how many items precede the tally's values. *)
   LoggedValueFilterChoices(aRow.Key, aRow.Tally, aList);
   Result := 0;
   if not aRow.Key.IsOperator then
      begin
      Result := 1;
      end;
end;

procedure TfrmContestValues.ShowCorrectStep;
var
   r, gridRow, index: integer;
   row: TContestValueRow;
   newValue, holding, notHere: string;
begin
   (* One row per value that may be corrected and has a value to correct
     to; the rows applied by OK are ticked. *)
   FCorrectRows.Clear;
   notHere := '';
   for r := 0 to FRows.Count - 1 do
      begin
      row := TContestValueRow(FRows[r]);
      if row.Key.IsOperator then
         begin
         newValue := CharBufferText(CurrentOperator);
         end
      else
         begin
         newValue := Settings.My.ResolvedAtNextStart(row.Key.Fact);
         end;
      if not RowIsCorrectable(row.Key) then
         begin
         if row.Edited then
            begin
            if notHere <> '' then
               begin
               notHere := notHere + ', ';
               end;
            notHere := notHere + KeyCaption(row.Key);
            end;
         Continue;
         end;
      if CorrectionOffered(row.Key, newValue) then
         begin
         FCorrectRows.Add(row);
         end;
      end;

   grdCorrect.BeginUpdate;
   try
      grdCorrect.RowCount := grdCorrect.FixedRows + FCorrectRows.Count;
      for r := 0 to FCorrectRows.Count - 1 do
         begin
         row := TContestValueRow(FCorrectRows[r]);
         gridRow := grdCorrect.FixedRows + r;
         if row.Edited then
            begin
            grdCorrect.Cells[CCOL_TICK, gridRow] := CHECKED;
            end
         else
            begin
            grdCorrect.Cells[CCOL_TICK, gridRow] := UNCHECKED;
            end;
         grdCorrect.Cells[CCOL_VALUE, gridRow] := LclText(KeyCaption(row.Key));
         if row.Key.IsOperator then
            begin
            grdCorrect.Cells[CCOL_TO, gridRow] := LclText(CharBufferText(CurrentOperator));
            end
         else
            begin
            grdCorrect.Cells[CCOL_TO, gridRow] := LclText(Settings.My.ResolvedAtNextStart(row.Key.Fact));
            end;
         (* The default old value: what this contest sent before (Q7). *)
         index := DefaultOldFilterIndex(row.Tally, row.Key, row.SentBefore);
         if index >= 0 then
            begin
            holding := FilterChoiceText(row, index);
            end
         else if row.Key.IsOperator then
            begin
            holding := '';
            end
         else
            begin
            holding := SContestValuesEveryContact;
            end;
         grdCorrect.Cells[CCOL_HOLDING, gridRow] := LclText(holding);
         grdCorrect.Cells[CCOL_FROM, gridRow] := '1';
         end;
   finally
      grdCorrect.EndUpdate;
   end;

   if notHere <> '' then
      begin
      lblNotHere.Caption := LclText(UnicodeFormat(SContestValuesNotHere, [notHere]));
      end
   else
      begin
      lblNotHere.Caption := '';
      end;
   pnlValues.Visible := False;
   pnlCorrect.Visible := True;
   (* Escape and Enter belong to the step that is showing. This step has no
     default: its button changes logged contacts. *)
   btnOK.Default := False;
   btnCancel.Cancel := False;
   btnCloseCorrect.Cancel := True;
   ActiveControl := grdCorrect;
end;

procedure TfrmContestValues.grdCorrectSelectEditor(Sender: TObject; aCol, aRow: integer;
                                                   var Editor: TWinControl);
var
   row: TContestValueRow;
begin
   if aCol <> CCOL_HOLDING then
      begin
      Exit;
      end;
   row := CorrectRowOf(aRow);
   if row = nil then
      begin
      Exit;
      end;
   Editor := grdCorrect.EditorByStyle(cbsPickList);
   if Editor is TCustomComboBox then
      begin
      FillFilterChoices(row, TCustomComboBox(Editor).Items);
      end;
end;

procedure TfrmContestValues.btnBackClick(Sender: TObject);
begin
   grdCorrect.EditorMode := False;
   pnlCorrect.Visible := False;
   pnlValues.Visible := True;
   btnCloseCorrect.Cancel := False;
   btnCancel.Cancel := True;
   btnOK.Default := True;
   ActiveControl := grdValues;
end;

function TfrmContestValues.BuildCorrections(out aItems: TLoggedValueCorrections): boolean;
var
   r, i, gridRow: integer;
   row: TContestValueRow;
   holding: string;
   fromRecord: Longint;
   code: integer;
   item: TLoggedValueCorrection;
   matched: boolean;
begin
   Result := False;
   SetLength(aItems, 0);
   for r := 0 to FCorrectRows.Count - 1 do
      begin
      gridRow := grdCorrect.FixedRows + r;
      if grdCorrect.Cells[CCOL_TICK, gridRow] <> CHECKED then
         begin
         Continue;
         end;
      row := TContestValueRow(FCorrectRows[r]);
      item.Value := row.Key;
      item.NewText := UTF8Encode(Trim(UTF8Decode(grdCorrect.Cells[CCOL_TO, gridRow])));

      fromRecord := 0;
      ValChecked(Trim(UTF8Decode(grdCorrect.Cells[CCOL_FROM, gridRow])), fromRecord, code);
      if (code <> 0) or (fromRecord < 1) then
         begin
         Say(SStationCorrectionBadFrom);
         Exit;
         end;
      item.FromIndex := fromRecord - 1;

      (* The old-value filter: the chosen text names one of the tally's
         values, or "every contact" (a fact only). *)
      holding := Trim(UTF8Decode(grdCorrect.Cells[CCOL_HOLDING, gridRow]));
      matched := LoggedValueFilterOf(row.Key, row.Tally, holding,
                                     item.OldFilterOn, item.OldText);
      if not matched then
         begin
         Say(UnicodeFormat(SContestValuesProblem,
                           [KeyCaption(row.Key), SContestValuesColOnlyHolding]));
         Exit;
         end;

      SetLength(aItems, Length(aItems) + 1);
      aItems[High(aItems)] := item;
      end;
   Result := True;
end;

function PeerCount(aItem: TStationCorrectionResult): integer;
var
   i: integer;
begin
   Result := 0;
   for i := 0 to aItem.Plan.Count - 1 do
      begin
      if aItem.Plan.Peer[i] then
         begin
         Inc(Result);
         end;
      end;
end;

procedure TfrmContestValues.btnApplyCorrectClick(Sender: TObject);
var
   items: TLoggedValueCorrections;
   changed: integer;
begin
   grdCorrect.EditorMode := False;
   if not BuildCorrections(items) then
      begin
      Exit;
      end;
   if Length(items) = 0 then
      begin
      ModalResult := mrOk;
      Exit;
      end;
   if not RunLoggedValueCorrections(items, changed) then
      begin
      Exit;
      end;
   FCorrected := True;
   ModalResult := mrOk;
end;

function RunLoggedValueCorrections(const aItems: TLoggedValueCorrections;
                                   out aChanged: integer): boolean;
var
   plan, done: TLoggedValuesCorrectionResult;
   lines: string;
   i: integer;
   it: TStationCorrectionResult;
   answer: TModalResult;
begin
   Result := False;
   aChanged := 0;
   if Length(aItems) = 0 then
      begin
      Exit;
      end;

   (* WHAT WOULD CHANGE -- read only, so the question can name the counts. *)
   plan := LogStorePlanLoggedValues(aItems);
   try
      if not plan.Ok then
         begin
         Say(plan.Reason);
         Exit;
         end;
      if plan.RowsChanged = 0 then
         begin
         Say(SStationCorrectionNothing);
         Exit;
         end;
      lines := '';
      for i := 0 to High(plan.Items) do
         begin
         it := plan.Items[i];
         if lines <> '' then
            begin
            lines := lines + sLineBreak;
            end;
         lines := lines + UnicodeFormat(SContestValuesCorrectLine,
                     [it.FactCaption, it.NewValue, it.RowsChanged, it.OldValues,
                      it.Plan.Imported, it.Plan.NotCaptured, it.Plan.PerPlace,
                      it.Plan.OtherValue, it.Plan.NotOurs, PeerCount(it)]);
         end;
      answer := QuestionDlg(LclText(SStationCorrectionTitle),
                            LclText(UnicodeFormat(SContestValuesCorrectConfirm,
                                                  [plan.RowsChanged, lines])),
                            mtWarning,
                            [mrOk,     LclText(SStationCorrectionChangeButton),
                             mrCancel, LclText(SStationCorrectionCancelButton),
                             'IsDefault', 'IsCancel'], 0);
      if answer <> mrOk then
         begin
         Exit;
         end;
   finally
      plan.Free;
   end;

   (* THE CHANGE: one backup, one transaction, committed -- or nothing. *)
   done := LogStoreCorrectLoggedValues(aItems, BackupDir);
   try
      if not done.Ok then
         begin
         Say(done.Reason);
         Exit;
         end;
      if done.RowsChanged = 0 then
         begin
         Say(SStationCorrectionNothing);
         Exit;
         end;
      (* COMMITTED: only now is anyone told; one rescore when a value scores. *)
      AnnounceStationCorrection(done.RowIds, done.RecordIndexes, done.Peer,
                                done.NeedsRescore);
      aChanged := done.RowsChanged;
      Result := True;
      Say(UnicodeFormat(SContestValuesCorrectDone, [done.RowsChanged, done.BackupPath]));
   finally
      done.Free;
   end;
end;

end.
