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

(* TOOLS > SENT EXCHANGE: what this log sends from now on -- issue 594 (NY4I,
  2026-12-31: This contest's values corrects contacts as well, and its questions
  "seem disconnected from the goal" of changing {EXCHANGE}).

  ONE BOX FOR EACH VALUE THAT CHANGES THE EXCHANGE of the open contest
  (uMessagePreview.FactsOfTheExchange asks the contest; there is no list here),
  and the exchange as it goes out, written anew at every key. OK states the values
  for this log only. The station's own and the contacts already logged are left as
  they are, and nothing is asked.

  A BOX HOLDS WHAT IS SENT. An emptied box sends none where the contest lets the
  value be left out (TContestBase.FactsSentAsNone); elsewhere the station's value
  comes back as the box is left, because a blank follows the station (ruling Q4).

  Main thread. Modal. *)
unit uSentExchangeForm;

{$I tr4w.inc}

interface

uses
   Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls,
   uSettingsModel;      (* TStationFact *)

type
   (* One value: the box, and which value it is. *)
   TSentValueEdit = class(TEdit)
   public
      Fact: TStationFact;
      (* As the window opened. *)
      ShownText: string;
      FollowedAtOpen: boolean;
      (* The station's value, and not one this log states. *)
      Follows: boolean;
      function Value: string;
      function Changed: boolean;
      procedure ShowStationValue;
   end;

   TfrmSentExchange = class(TForm)
      pnlRows: TPanel;
      pnlBottom: TPanel;
      lblProblem: TLabel;
      lblExchange: TLabel;
      btnStation: TButton;
      btnOK: TButton;
      btnCancel: TButton;
      procedure btnStationClick(Sender: TObject);
      procedure btnOKClick(Sender: TObject);
      procedure FormCloseQuery(Sender: TObject; var CanClose: boolean);
   private
      FFilling: boolean;
      procedure AddCaption(const aText: string; aInput: TWinControl);
      procedure AddRow(aFact: TStationFact);
      procedure ValueChange(Sender: TObject);
      procedure ValueExit(Sender: TObject);
      function FirstProblem: string;
      procedure ShowLines;
      function SaveForClose: boolean;
   public
      (* The rows and the captions. Public so a test can drive the form. *)
      procedure Prepare;
      (* The box of a value, nil where the exchange has none. *)
      function BoxOf(aFact: TStationFact): TSentValueEdit;
      (* State what was changed for this log; the notice of a change that waits for
        the next start, or ''. *)
      function Apply: string;
   end;

(* Open the window. Refused with a message while the log takes no change. *)
procedure OpenSentExchangeWindow;

implementation

{$R *.lfm}

uses
   Dialogs,
   uDrawnColors,        (* RoleColor *)
   utils_text,          (* LclText, UnicodeFormat *)
   uAppStrings,
   uContestRegistry,    (* ContestIdentity *)
   uContestValues,      (* ContestValueProblem, ContestValueToState *)
   uContestValuesForm,  (* LogTakesContestValues, StateContestValue *)
   uInputCaption,       (* TInputCaption *)
   uLCLFormHelpers,     (* OwnFormByMainWindow, MayCloseWithChanges *)
   uMessagePreview,     (* FactsOfTheExchange, ExchangeSendsText *)
   uOpenLogExchange,    (* TOpenLogExchangeWatch *)
   uPOTAActivation,     (* ParkStateConflict *)
   uPrefsForm,          (* ReloadPreferencesStationPage *)
   uStationFactChange,  (* ContestValueSource *)
   uStationFactRecord,  (* StationFactCaption *)
   LogWind,             (* ActiveMode *)
   PostUnit;            (* Contest *)

const
   VALUE_BOX_WIDTH = 170;   (* at 96 dpi *)

function MayBeLeftOut(aFact: TStationFact): boolean;
begin
   Result := aFact in ContestIdentity(Contest).FactsSentAsNone;
end;

function TSentValueEdit.Value: string;
begin
   Result := Trim(UTF8Decode(Text));
end;

function TSentValueEdit.Changed: boolean;
begin
   Result := (Value <> Trim(ShownText)) or (Follows <> FollowedAtOpen);
end;

procedure TSentValueEdit.ShowStationValue;
begin
   Text := LclText(Settings.My.StationValue(Fact));
   Follows := True;
end;

procedure OpenSentExchangeWindow;
var
   f: TfrmSentExchange;
begin
   if not LogTakesContestValues then
      begin
      Exit;
      end;
   f := TfrmSentExchange.Create(nil);
   try
      OwnFormByMainWindow(f);
      f.Prepare;
      f.ShowModal;
   finally
      f.Free;
   end;
end;

(* After its input: uInputCaption says why. *)
procedure TfrmSentExchange.AddCaption(const aText: string; aInput: TWinControl);
var
   caption: TInputCaption;
begin
   caption := TInputCaption.Create(Self);
   caption.ShowAccelChar := False;
   caption.Caption := LclText(aText);
   caption.FocusControl := aInput;
   caption.Parent := pnlRows;
   caption.AnchorSideTop.Control := aInput;
   caption.AnchorSideTop.Side := asrCenter;
   caption.Left := Scale96ToForm(12);
end;

procedure TfrmSentExchange.AddRow(aFact: TStationFact);
var
   box: TSentValueEdit;
   station: TLabel;
   rowTop: integer;
begin
   rowTop := Scale96ToForm(12);
   if pnlRows.ControlCount > 0 then
      begin
      rowTop := pnlRows.Height;
      end;

   box := TSentValueEdit.Create(Self);
   box.Fact := aFact;
   box.FollowedAtOpen := ContestValueSource(Settings, aFact) = cvsFollowsStation;
   box.ShownText := Settings.My.ResolvedAtNextStart(aFact);
   box.Parent := pnlRows;
   box.SetBounds(Scale96ToForm(130), rowTop, Scale96ToForm(VALUE_BOX_WIDTH), box.Height);
   box.Text := LclText(box.ShownText);
   box.Follows := box.FollowedAtOpen;
   box.OnChange := ValueChange;
   box.OnExit := ValueExit;
   AddCaption(StationFactCaption(aFact), box);

   station := TLabel.Create(Self);
   station.ShowAccelChar := False;
   station.Caption := LclText(UnicodeFormat(SSentExchangeStation,
                                            [StationDefaultText(Settings, aFact)]));
   station.Parent := pnlRows;
   station.AnchorSideTop.Control := box;
   station.AnchorSideTop.Side := asrCenter;
   station.Left := box.Left + box.Width + Scale96ToForm(12);

   pnlRows.Height := rowTop + box.Height + Scale96ToForm(8);
end;

procedure TfrmSentExchange.Prepare;
var
   fact: TStationFact;
   facts: TStationFacts;
   none: TLabel;
begin
   Caption := LclText(SSentExchangeTitle);
   btnStation.Caption := LclText(SSentExchangeUseStation);
   btnOK.Caption := LclText(SContestValuesOK);
   btnCancel.Caption := LclText(SContestValuesCancel);

   FFilling := True;
   facts := FactsOfTheExchange(ActiveMode);
   for fact in facts do
      begin
      AddRow(fact);
      end;
   FFilling := False;
   if facts = [] then
      begin
      none := TLabel.Create(Self);
      none.Caption := LclText(SSentExchangeNothing);
      none.Parent := pnlRows;
      none.Left := Scale96ToForm(12);
      none.Top := Scale96ToForm(12);
      pnlRows.Height := Scale96ToForm(40);
      btnStation.Visible := False;
      end;
   ClientHeight := pnlRows.Height + pnlBottom.Height;
   ShowLines;
end;

function TfrmSentExchange.BoxOf(aFact: TStationFact): TSentValueEdit;
var
   i: integer;
begin
   Result := nil;
   for i := 0 to pnlRows.ControlCount - 1 do
      begin
      if (pnlRows.Controls[i] is TSentValueEdit) and
         (TSentValueEdit(pnlRows.Controls[i]).Fact = aFact) then
         begin
         Result := TSentValueEdit(pnlRows.Controls[i]);
         end;
      end;
end;

procedure TfrmSentExchange.ValueChange(Sender: TObject);
var
   box: TSentValueEdit;
begin
   if FFilling then
      begin
      Exit;
      end;
   (* Typing a value states it; typing the old one back changes nothing. *)
   box := Sender as TSentValueEdit;
   box.Follows := box.FollowedAtOpen and (box.Value = Trim(box.ShownText));
   if (box.Value = '') and not MayBeLeftOut(box.Fact) then
      begin
      box.Follows := True;
      end;
   ShowLines;
end;

procedure TfrmSentExchange.ValueExit(Sender: TObject);
var
   box: TSentValueEdit;
begin
   box := Sender as TSentValueEdit;
   if (box.Value = '') and box.Follows then
      begin
      FFilling := True;
      box.ShowStationValue;
      FFilling := False;
      ShowLines;
      end;
end;

function TfrmSentExchange.FirstProblem: string;
var
   fact: TStationFact;
   box: TSentValueEdit;
   state: string;
begin
   Result := '';
   state := Settings.My.ResolvedAtNextStart(sfState);
   if BoxOf(sfState) <> nil then
      begin
      state := BoxOf(sfState).Value;
      end;
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      box := BoxOf(fact);
      if (Result = '') and (box <> nil) and not box.Follows then
         begin
         Result := ContestValueProblem(ContestIdentity(Contest), fact, box.Value);
         if (Result = '') and (fact = sfPark) then
            begin
            Result := ParkStateConflict(box.Value, state);
            end;
         if Result <> '' then
            begin
            Result := UnicodeFormat(SContestValuesProblem, [StationFactCaption(fact), Result]);
            end;
         end;
      end;
end;

(* What stands under the boxes: the first refusal, and the exchange. *)
procedure TfrmSentExchange.ShowLines;
var
   fact: TStationFact;
   box: TSentValueEdit;
begin
   lblProblem.Font.Color := RoleColor(crErrorText);
   lblProblem.Caption := LclText(FirstProblem);
   (* For the next start, so past what the open log holds. *)
   Settings.My.BeginLookingPastHolds;
   try
      for fact := Low(TStationFact) to High(TStationFact) do
         begin
         box := BoxOf(fact);
         if box = nil then
            begin
            Continue;
            end;
         if box.Follows then
            begin
            Settings.My.TryOut(fact, Settings.My.StationValue(fact), False);
            end
         else
            begin
            Settings.My.TryOut(fact, ContestValueToState(fact, box.Value), True);
            end;
         end;
      lblExchange.Caption := LclText(ExchangeSendsText(ActiveMode));
   finally
      Settings.My.EndTryingOut;
      Settings.My.EndLookingPastHolds;
   end;
end;

procedure TfrmSentExchange.btnStationClick(Sender: TObject);
var
   fact: TStationFact;
begin
   FFilling := True;
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      if BoxOf(fact) <> nil then
         begin
         BoxOf(fact).ShowStationValue;
         end;
      end;
   FFilling := False;
   ShowLines;
end;

function TfrmSentExchange.Apply: string;
var
   fact: TStationFact;
   box: TSentValueEdit;
   watch: TOpenLogExchangeWatch;
begin
   watch := TOpenLogExchangeWatch.Create;
   try
      for fact := Low(TStationFact) to High(TStationFact) do
         begin
         box := BoxOf(fact);
         if (box <> nil) and box.Changed then
            begin
            StateContestValue(fact, box.Follows, box.Value);
            end;
         end;
      Result := watch.Notice;
   finally
      watch.Free;
   end;
   ReloadPreferencesStationPage;
end;

procedure TfrmSentExchange.btnOKClick(Sender: TObject);
var
   notice: string;
begin
   if FirstProblem <> '' then
      begin
      ShowLines;
      ShowMessage(LclText(SContestValuesFixFirst));
      Exit;
      end;
   notice := Apply;
   if notice <> '' then
      begin
      ShowMessage(LclText(notice));
      end;
   ModalResult := mrOk;
end;

function TfrmSentExchange.SaveForClose: boolean;
begin
   ModalResult := mrNone;
   btnOKClick(nil);
   Result := ModalResult = mrOk;
end;

(* Escape, Cancel and the X ask when a value was edited, as every window does
  (NY4I, 2026-12-04). *)
procedure TfrmSentExchange.FormCloseQuery(Sender: TObject; var CanClose: boolean);
var
   fact: TStationFact;
   edited: boolean;
begin
   CanClose := True;
   if ModalResult = mrOk then
      begin
      Exit;
      end;
   edited := False;
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      if (BoxOf(fact) <> nil) and BoxOf(fact).Changed then
         begin
         edited := True;
         end;
      end;
   CanClose := MayCloseWithChanges(edited, Caption, SaveForClose, nil);
end;

end.
