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

(* PARKS OF THIS LOG -- issue 524. The park list and the "State you are in" row
  of New Contest, in a small window opened by the "..." button of the Park and
  the State row of Tools > This contest's values.

  IT SAVES NOTHING. OK hands the parks and the state back to the window that
  opened it, which asks its own confirmation when its own OK is pressed.

  NO RULE IS HERE. What a text means is uPOTAParkChoice's, the list is
  uParkListFrame's, the state row and what is a caution or a problem are
  uParkStateRow's, the refusals the contest's (NewContestValueRefusal), and the
  look of the note uAlertNote's -- each shared with New Contest. *)
unit uParkPickerForm;

{$I ..\..\tr4w.inc}

interface

uses
   Classes, Controls, Forms, StdCtrls, ExtCtrls,
   uContestBase,       (* TContestBase *)
   uSearchBox,         (* TSearchBox -- the states to choose from *)
   uParkStateRow,      (* TParkStateRow, TParkVerdict *)
   uParkListFrame;     (* TfraParkList *)

type
   TfrmParkPicker = class(TForm)
      pnlNote: TPanel;
      lblAlert: TLabel;
      lblNote: TLabel;
      lblNewOnly: TLabel;
      pnlButtons: TPanel;
      btnOK: TButton;
      btnCancel: TButton;
      procedure FormShow(Sender: TObject);
      procedure btnOKClick(Sender: TObject);
   private
      FContest: TContestBase;
      (* The contest's text for choosing parks: the note, with nothing wrong. *)
      FTip: string;
      FVerdict: TParkVerdict;
      fraParks: TfraParkList;
      (* IN THE LIST'S SLOT, under the chosen parks: a list of states or a box to
        type in, never both. *)
      lblState: TLabel;
      edtState: TEdit;
      cboState: TSearchBox;
      shpAlert: TShape;
      FState: TParkStateRow;
      procedure ParksChanged(Sender: TObject);
      procedure StateChanged(Sender: TObject);
      procedure Judge;
      procedure FitLayout;
   public
      constructor Create(aOwner: TComponent); override;
      destructor Destroy; override;

      (* THE PARKS AND THE STATE TO START FROM, as the opening window shows
        them. What is no park in aParks stands in the Add box, refused. *)
      procedure Prepare(aContest: TContestBase; const aParks, aState: string);

      (* 'US-1234,US-5678'; '' with no park, a hunter's log. *)
      function  Parks: string;
      function  State: string;
      (* The parks have a state to give. False leaves the caller's alone. *)
      function  StateAsked: boolean;

      property  Verdict: TParkVerdict read FVerdict;
      property  ParkList: TfraParkList read fraParks;
      property  StateEntry: TEdit read edtState;
      property  StateChoice: TSearchBox read cboState;
      property  AlertFrame: TShape read shpAlert;
   end;

implementation

{$R *.lfm}

uses
   SysUtils, Math,
   uAlertNote,         (* ShowNote, FrameTheBox, NoteTextHeight *)
   uLCLFormHelpers,    (* TextWidthInFont, WrappedTextHeight, FitFormToWorkArea *)
   uPOTAReference,     (* TPOTAParkArray *)
   uPOTAActivation,    (* psqNone *)
   uContestValues,     (* ParkPromptsOf *)
   uAppStrings;

const
   (* 96 DPI. *)
   MARGIN      = 12;
   GAP         = 8;
   SLOT_HEIGHT = 34;
   STATE_WIDTH = 180;
   (* What the list of matches needs under the search box: eight rows, as
     uSearchBox shows at most, and its note. *)
   MATCH_ROWS  = 8;
   MATCH_PAD   = 4;

type
   TPickerStateBox = class(TParkStateBox)
   private
      FForm: TfrmParkPicker;
      procedure ShowRow(aShown: boolean);
   public
      constructor Create(aForm: TfrmParkPicker);
      function  Text: string; override;
      procedure Hide; override;
      procedure ShowChoices(const aStates: TPOTAParkArray); override;
      procedure Choose(const aState: string); override;
      procedure ShowEntry; override;
      procedure SetText(const aState: string); override;
   end;

constructor TPickerStateBox.Create(aForm: TfrmParkPicker);
begin
   inherited Create;
   FForm := aForm;
end;

(* A box of its own Visible, not the slot's: the slot may be hidden still. *)
function TPickerStateBox.Text: string;
begin
   if FForm.cboState.Visible then
      begin
      Result := FForm.cboState.Value;
      end
   else
      begin
      Result := Trim(UTF8Decode(FForm.edtState.Text));
      end;
end;

procedure TPickerStateBox.ShowRow(aShown: boolean);
begin
   FForm.fraParks.ShowRowSlot(aShown, FForm.Scale96ToForm(SLOT_HEIGHT));
end;

procedure TPickerStateBox.Hide;
begin
   ShowEntry;
   ShowRow(False);
end;

procedure TPickerStateBox.ShowChoices(const aStates: TPOTAParkArray);
var
   i: integer;
begin
   FForm.edtState.Text := '';
   FForm.edtState.Visible := False;
   FForm.cboState.Clear;
   for i := 0 to High(aStates) do
      begin
      FForm.cboState.AddItem(UTF8Encode(aStates[i]), aStates[i]);
      end;
   FForm.cboState.Visible := True;
   ShowRow(True);
end;

procedure TPickerStateBox.Choose(const aState: string);
begin
   FForm.cboState.SelectValue(aState);
end;

procedure TPickerStateBox.ShowEntry;
begin
   FForm.cboState.Clear;
   FForm.cboState.Visible := False;
   FForm.edtState.Text := '';
   FForm.edtState.Visible := True;
   ShowRow(True);
end;

procedure TPickerStateBox.SetText(const aState: string);
begin
   FForm.edtState.Text := UTF8Encode(aState);
end;

(* ------------------------------------------------------------ the form -- *)

constructor TfrmParkPicker.Create(aOwner: TComponent);
begin
   inherited Create(aOwner);

   Caption := SParkPickerTitle;
   lblNewOnly.Caption := SParkPickerNewContactsOnly;
   btnOK.Caption := SContestValuesOK;
   btnCancel.Caption := SContestValuesCancel;

   fraParks := TfraParkList.Create(Self);
   fraParks.Parent := Self;
   fraParks.Top := pnlNote.Top + pnlNote.Height + 1;
   fraParks.BorderSpacing.Left  := Scale96ToForm(MARGIN);
   fraParks.BorderSpacing.Top   := Scale96ToForm(GAP);
   fraParks.BorderSpacing.Right := Scale96ToForm(MARGIN);
   fraParks.Align := alTop;
   fraParks.TabOrder := pnlNote.TabOrder + 1;
   fraParks.OnParksChanged := ParksChanged;

   lblState := TLabel.Create(Self);
   lblState.Parent := fraParks.pnlRowSlot;

   edtState := TEdit.Create(Self);
   edtState.Parent   := fraParks.pnlRowSlot;
   edtState.CharCase := ecUpperCase;
   edtState.ShowHint := True;
   edtState.OnChange := StateChanged;

   cboState := TSearchBox.Create(Self);
   cboState.Parent   := fraParks.pnlRowSlot;
   cboState.Visible  := False;
   cboState.ShowHint := True;
   cboState.Hint     := SParkStateChoose;
   cboState.OnChange := StateChanged;
   lblState.FocusControl := cboState;   (* what names it *)

   shpAlert := TShape.Create(Self);
   shpAlert.Visible := False;
   shpAlert.Parent  := Self;

   FState := TParkStateRow.Create(TPickerStateBox.Create(Self));
end;

destructor TfrmParkPicker.Destroy;
begin
   if fraParks <> nil then
      begin
      fraParks.OnParksChanged := nil;
      end;
   FreeAndNil(FState);
   inherited Destroy;
end;

procedure TfrmParkPicker.Prepare(aContest: TContestBase; const aParks, aState: string);
var
   parksPrompt, statePrompt: TNewContestPrompt;
begin
   FContest := aContest;
   ParkPromptsOf(aContest, parksPrompt, statePrompt);
   FTip := parksPrompt.Text;
   lblState.Caption := UTF8Encode(statePrompt.RowLabel);
   edtState.AccessibleName := lblState.Caption;
   edtState.Hint := UTF8Encode(statePrompt.Text);

   (* What stands in the box is kept where the parks allow it. *)
   edtState.Text := UTF8Encode(Trim(aState));
   if statePrompt.InputType = nitParkState then
      begin
      FState.Start(statePrompt.Text);
      end;
   fraParks.SetParkList(aParks, True);
   (* No park raises no change, and is still judged. *)
   ParksChanged(nil);
end;

function TfrmParkPicker.Parks: string;
begin
   Result := fraParks.ParkList;
end;

function TfrmParkPicker.StateAsked: boolean;
begin
   Result := FState.Active and (FState.Question <> psqNone);
end;

function TfrmParkPicker.State: string;
begin
   Result := '';
   if cboState.Visible then
      begin
      Result := cboState.Value;
      end
   else if StateAsked then
      begin
      Result := Trim(UTF8Decode(edtState.Text));
      end;
end;

procedure TfrmParkPicker.ParksChanged(Sender: TObject);
begin
   FState.ParksChanged(Parks);
   Judge;
end;

procedure TfrmParkPicker.StateChanged(Sender: TObject);
begin
   Judge;
end;

(* MAY THIS BE ACCEPTED, AND WHAT IS SAID ABOUT IT. No parks is a hunter's log
  and may. *)
procedure TfrmParkPicker.Judge;
var
   text: string;
   blocks: boolean;
   box: TControl;
begin
   blocks := False;
   text := '';
   if State <> '' then
      begin
      text := FContest.NewContestValueRefusal(ncfMyState, State);
      end;
   if text <> '' then
      begin
      blocks := True;
      FVerdict := pvProblem;
      end
   else
      begin
      FVerdict := FState.Judge(Parks, text, blocks);
      end;

   case FVerdict of
      pvProblem:
         begin
         ShowNote(pnlNote, lblAlert, lblNote, text, nkProblem);
         end;
      pvCaution:
         begin
         ShowNote(pnlNote, lblAlert, lblNote, text, nkCaution);
         end;
   else
      begin
      ShowNote(pnlNote, lblAlert, lblNote, FTip, nkTip);
      end;
   end;
   btnOK.Enabled := (not blocks) and (not FState.StillToGive);

   FitLayout;
   box := nil;
   if (FVerdict = pvProblem) and cboState.Visible then
      begin
      box := cboState;
      end
   else if FVerdict = pvProblem then
      begin
      box := edtState;
      end;
   FrameTheBox(shpAlert, box);
end;

(* THE WINDOW AS TALL AS ITS PARTS NEED IN THE RUNNING FONT, with room under the
  search box for the list of matches, which stands over the window and cannot
  leave it. It grows and does not shrink: the operator is reading it. *)
procedure TfrmParkPicker.FitLayout;
var
   inset, left, width, high, unused: integer;
   status, below, needed: integer;
begin
   pnlNote.Height := NoteTextHeight(lblNote, Scale96ToForm(40)) + Scale96ToForm(12);

   inset := Scale96ToForm(GAP - 3);
   (* 0 is no opinion: an edit with no window yet. *)
   ControlPreferredSize(edtState, unused, high);
   high  := Max(high, Scale96ToForm(23));
   left  := TextWidthInFont(lblState.Font, lblState.Caption) + Scale96ToForm(GAP);
   width := Scale96ToForm(STATE_WIDTH);
   lblState.SetBounds(0, inset + ((high - TextHeightInFont(Font, 'Wg')) div 2),
                      left, TextHeightInFont(Font, 'Wg'));
   edtState.SetBounds(left, inset, width, high);
   ControlPreferredSize(cboState, unused, high);
   high  := Max(high, Scale96ToForm(23));
   cboState.SetBounds(left, inset, width, high);

   fraParks.Height := fraParks.HeightNeeded;

   (* From the search box down: the frame's status line, this, the buttons. *)
   status := fraParks.pnlStatus.Height + Scale96ToForm(GAP) +
             WrappedTextHeight(Font, lblNewOnly.Caption,
                               ClientWidth - Scale96ToForm(2 * MARGIN)) +
             pnlButtons.Height;
   below  := Max(status, (MATCH_ROWS * (TextHeightInFont(Font, 'Wg') + Scale96ToForm(MATCH_PAD))) +
                         (2 * TextHeightInFont(Font, 'Wg')));
   needed := Scale96ToForm(MARGIN) + pnlNote.Height + Scale96ToForm(GAP) +
             fraParks.Height - fraParks.pnlStatus.Height + below;
   if ClientHeight < needed then
      begin
      ClientHeight := needed;
      if Showing then
         begin
         FitFormToWorkArea(Self);
         end;
      end;
end;

procedure TfrmParkPicker.FormShow(Sender: TObject);
begin
   (* The note and the boxes measure themselves only once they have windows. *)
   Judge;
   FitFormToWorkArea(Self);
   fraParks.FocusSearch;
end;

procedure TfrmParkPicker.btnOKClick(Sender: TObject);
begin
   (* A PARK TYPED AND NOT ADDED is added now, then judged, as in New Contest.
     When it cannot be, the list says why and the window stays. *)
   if not fraParks.CommitTyped then
      begin
      Exit;
      end;
   if not btnOK.Enabled then
      begin
      Exit;
      end;
   ModalResult := mrOk;
end;

end.
