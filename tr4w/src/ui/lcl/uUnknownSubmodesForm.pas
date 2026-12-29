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
unit uUnknownSubmodesForm;
{$I ..\..\tr4w.inc}

(*
  "WHICH DIGITAL MODE WERE THESE?" -- issue 582, asked before an ADIF or a
  Cabrillo export about the contacts whose submode is not known. NY4I
  (2026-12-28): "Should the integrity checks ask the user to resolve the
  ambiguities and run it before ADIF or Cabrillo generation?"

  It never stops an export: declining writes the files as they always were.
  The answers live in the list (uUnknownSubmodes), which writes them; grid row
  i + 1 shows item i, and the grid is never sorted.
*)

interface

uses
   Forms, Controls, StdCtrls, Grids, Classes,
   VC,
   uSearchBox,
   uUnknownSubmodes;

type
   TfrmUnknownSubmodes = class(TForm)
      lblIntro: TLabel;
      grdContacts: TStringGrid;
      lblSubmode: TLabel;
      cboSubmode: TSearchBox;
      btnSetSelected: TButton;
      btnSetAll: TButton;
      btnSave: TButton;
      btnSkip: TButton;
      procedure btnSetSelectedClick(Sender: TObject);
      procedure btnSetAllClick(Sender: TObject);
      procedure cboSubmodeChange(Sender: TObject);
   private
      FContacts: TUnknownSubmodeList;   (* AskAboutUnknownSubmodes owns it *)
      procedure SetRows(aFirst, aLast: integer);
      procedure ShowWhatIsPossible;
   public
      procedure Fill(aContacts: TUnknownSubmodeList);
   end;

(* Asks, when there is anything to ask and somebody to ask it. The export goes
  on afterwards whatever the answer. *)
procedure AskAboutUnknownSubmodes;

implementation

{$R *.lfm}

uses
   SysUtils,
   Log4D,
   MainUnit, uAppLogger,          (* ShowMessage, logger *)
   uAppPaths,         (* BackupDir *)
   uAppStrings,
   uCrashLog,         (* LogCaughtException *)
   LogWind,           (* QuickDisplayError *)
   uTR4WStrings,      (* RC_CALLSIGN, RC_BAND, RC_MODE *)
   uLCLFormHelpers,
   uLogStore,         (* LogStoreIsReadOnly *)
   uMissingSubmode,
   utils_text;        (* LclText *)

const
   COL_CALL    = 0;
   COL_TIME    = 1;
   COL_BAND    = 2;
   COL_SUBMODE = 3;

procedure AskAboutUnknownSubmodes;
var
   contacts: TUnknownSubmodeList;
   f: TfrmUnknownSubmodes;
   reason: string;
begin
   (* A read-only log could not take the answer. *)
   if tSilentExport or WarningsHaveNoOperator or LogStoreIsReadOnly then
      begin
      Exit;
      end;

   contacts := TUnknownSubmodeList.Create;
   try
   try
      if (not contacts.ReadLog) or (contacts.Count = 0) then
         begin
         Exit;
         end;
      f := TfrmUnknownSubmodes.Create(nil);
      try
         f.Fill(contacts);
         (* Over whatever window is open: the Cabrillo export runs with the
           station information window still up. *)
         if ShowModalOverWin32Parent(f) <> mrOk then
            begin
            logger.Info('[UnknownSubmodes] %d digital contact(s) exported with no submode',
                        [contacts.Count]);
            Exit;
            end;
      finally
         f.Free;
      end;
      if not contacts.Save(BackupDir, reason) then
         begin
         ShowMessage(LclText(reason));
         end;
   except
      (* THE EXPORT GOES ON WHATEVER HAPPENS HERE. *)
      on E: Exception do
         begin
         LogCaughtException('AskAboutUnknownSubmodes', E);
         QuickDisplayError(SStationCorrectionFailed);
         end;
   end;
   finally
      contacts.Free;
   end;
end;

procedure TfrmUnknownSubmodes.Fill(aContacts: TUnknownSubmodeList);
var
   i: integer;
begin
   FContacts := aContacts;

   (* Every caption is set here: the .lfm's text is a placeholder. *)
   Caption                := LclText(SUnknownSubmodesTitle);
   lblIntro.Caption       := LclText(UnicodeFormat(SUnknownSubmodesIntro, [aContacts.Count]));
   lblSubmode.Caption     := LclText(SUnknownSubmodesChoose);
   btnSetSelected.Caption := LclText(SUnknownSubmodesSetSelected);
   btnSetAll.Caption      := LclText(SUnknownSubmodesSetAll);
   btnSave.Caption        := LclText(SUnknownSubmodesSave);
   btnSkip.Caption        := LclText(SUnknownSubmodesSkip);

   for i := Low(OFFERED_SUBMODES) to High(OFFERED_SUBMODES) do
      begin
      cboSubmode.Items.Add(LclText(ExtendedModeStringArray[OFFERED_SUBMODES[i]]));
      end;

   grdContacts.RowCount := 1 + aContacts.Count;
   grdContacts.Cells[COL_CALL, 0]    := LclText(RC_CALLSIGN);
   grdContacts.Cells[COL_TIME, 0]    := LclText(SUnknownSubmodesColTime);
   grdContacts.Cells[COL_BAND, 0]    := LclText(RC_BAND);
   grdContacts.Cells[COL_SUBMODE, 0] := LclText(RC_MODE);
   for i := 0 to aContacts.Count - 1 do
      begin
      grdContacts.Cells[COL_CALL, i + 1] := LclText(string(aContacts[i].Qso.Callsign));
      grdContacts.Cells[COL_TIME, i + 1] := LclText(QsoTimeText(aContacts[i].Qso));
      grdContacts.Cells[COL_BAND, i + 1] :=
         LclText(string(BandStringsArrayWithOutSpaces[aContacts[i].Qso.Band]));
      end;
   ShowWhatIsPossible;
end;

procedure TfrmUnknownSubmodes.ShowWhatIsPossible;
begin
   btnSetSelected.Enabled := cboSubmode.ItemIndex >= 0;
   btnSetAll.Enabled      := cboSubmode.ItemIndex >= 0;
   btnSave.Enabled        := FContacts.ChosenCount > 0;
end;

procedure TfrmUnknownSubmodes.SetRows(aFirst, aLast: integer);
var
   row: integer;
   submode: ExtendedModeType;
begin
   if cboSubmode.ItemIndex < 0 then
      begin
      Exit;
      end;
   submode := OFFERED_SUBMODES[cboSubmode.ItemIndex];
   for row := aFirst to aLast do
      begin
      FContacts[row - 1].Chosen := submode;
      grdContacts.Cells[COL_SUBMODE, row] := LclText(ExtendedModeStringArray[submode]);
      end;
   ShowWhatIsPossible;
end;

procedure TfrmUnknownSubmodes.btnSetSelectedClick(Sender: TObject);
begin
   SetRows(grdContacts.Selection.Top, grdContacts.Selection.Bottom);
end;

procedure TfrmUnknownSubmodes.btnSetAllClick(Sender: TObject);
begin
   SetRows(1, FContacts.Count);
end;

procedure TfrmUnknownSubmodes.cboSubmodeChange(Sender: TObject);
begin
   ShowWhatIsPossible;
end;

end.
