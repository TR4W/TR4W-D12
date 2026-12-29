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
unit uUnknownSubmodes;
{$I tr4w.inc}

(*
  THE LOGGED CONTACTS WHOSE SUBMODE IS NOT KNOWN -- issue 582: found in the
  log, reported by Tools > Run Verification Checks, and saved with what the
  operator says they were (uUnknownSubmodesForm asks, before an ADIF or a
  Cabrillo export). The rule is uMissingSubmode's; the write is uLogStore's.
*)

interface

uses
   VC;

type
   (* One contact, and the operator's answer: eNoMode until there is one. *)
   TUnknownSubmode = class
   public
      RowId: Int64;
      RecordIndex: Int64;   (* its place in the log, notes and deleted counted *)
      Qso: ContestExchange;
      Chosen: ExtendedModeType;
      Written: boolean;     (* the answer is in the log *)
   end;

   (* Owns its contacts. *)
   TUnknownSubmodeList = class
   private
      FItems: array of TUnknownSubmode;
      function GetItem(aIndex: integer): TUnknownSubmode;
   public
      destructor Destroy; override;
      (* Reads the log. False when it could not be read. *)
      function ReadLog: boolean;
      function Count: integer;
      function ChosenCount: integer;
      (* The first few, each a call and a UTC date and time. *)
      function Sample: string;
      (* Writes the answers to the log, and marks each contact that took its
        answer. One that was deleted, or changed, since the question was asked
        does not. False, with the reason, when nothing changed. *)
      function WriteAnswers(const aBackupDir: string; out aReason: string): boolean;
      (* WriteAnswers, then rescores and tells the server and the other programs
        about the contacts that changed. *)
      function Save(const aBackupDir: string; out aReason: string): boolean;
      property Items[aIndex: integer]: TUnknownSubmode read GetItem; default;
   end;

(* A contact's UTC date and time, as a list shows them. *)
function QsoTimeText(const aQso: ContestExchange): string;

(* The verification check. Reads only. *)
function CheckSubmodesKnown(out aDetail: string): boolean;

implementation

uses
   SysUtils,
   DateUtils,
   uAppStrings,
   uContestRegistry,  (* ContestIdentity *)
   uEditQSO,          (* AnnounceStationCorrection *)
   uLogBinaryFile,    (* QSOTimeToUnixUTC *)
   uLogSource,
   uLogStore,
   uMissingSubmode,
   utils_text;        (* UnicodeFormat *)

destructor TUnknownSubmodeList.Destroy;
var
   i: integer;
begin
   for i := 0 to High(FItems) do
      begin
      FItems[i].Free;
      end;
   inherited Destroy;
end;

function TUnknownSubmodeList.GetItem(aIndex: integer): TUnknownSubmode;
begin
   Result := FItems[aIndex];
end;

function TUnknownSubmodeList.Count: integer;
begin
   Result := Length(FItems);
end;

function TUnknownSubmodeList.ChosenCount: integer;
var
   i: integer;
begin
   Result := 0;
   for i := 0 to High(FItems) do
      begin
      if FItems[i].Chosen <> eNoMode then
         begin
         Inc(Result);
         end;
      end;
end;

function TUnknownSubmodeList.ReadLog: boolean;
var
   rowId: Int64;
   index: Int64;
   qso: ContestExchange;
   item: TUnknownSubmode;
begin
   Result := False;
   if not LogSourceOpen then
      begin
      Exit;
      end;
   try
      LogSourceRewind;
      index := 0;
      while LogSourceNextWithRowId(rowId, qso) do
         begin
         if SubmodeIsUnknown(ContestIdentity(qso.ceContest), qso) then
            begin
            item := TUnknownSubmode.Create;
            item.RowId := rowId;
            item.RecordIndex := index;
            item.Qso := qso;
            item.Chosen := eNoMode;
            SetLength(FItems, Length(FItems) + 1);
            FItems[High(FItems)] := item;
            end;
         Inc(index);
         end;
      Result := True;
   finally
      LogSourceClose;
   end;
end;

function QsoTimeText(const aQso: ContestExchange): string;
begin
   Result := string(FormatDateTime('yyyy-mm-dd hh:nn',
                                   UnixToDateTime(QSOTimeToUnixUTC(aQso.tSysTime))));
end;

function TUnknownSubmodeList.Sample: string;
const
   SAMPLE_SIZE = 5;   (* enough to find them, not a listing *)
var
   i: integer;
begin
   Result := '';
   for i := 0 to High(FItems) do
      begin
      if i = SAMPLE_SIZE then
         begin
         Exit;
         end;
      if Result <> '' then
         begin
         Result := Result + ', ';
         end;
      Result := Result + string(FItems[i].Qso.Callsign) + ' ' +
                QsoTimeText(FItems[i].Qso);
      end;
end;

function TUnknownSubmodeList.WriteAnswers(const aBackupDir: string;
                                          out aReason: string): boolean;
var
   i, n: integer;
   rowIds: array of Int64;
   submodes: array of ExtendedModeType;
   written: array of boolean;
begin
   SetLength(rowIds, ChosenCount);
   SetLength(submodes, Length(rowIds));
   SetLength(written, Length(rowIds));
   n := 0;
   for i := 0 to High(FItems) do
      begin
      if FItems[i].Chosen <> eNoMode then
         begin
         rowIds[n] := FItems[i].RowId;
         submodes[n] := FItems[i].Chosen;
         Inc(n);
         end;
      end;

   Result := LogStoreSetSubmodes(rowIds, submodes, aBackupDir, written, aReason);

   n := 0;
   for i := 0 to High(FItems) do
      begin
      FItems[i].Written := False;
      if FItems[i].Chosen <> eNoMode then
         begin
         FItems[i].Written := written[n];
         Inc(n);
         end;
      end;
end;

function TUnknownSubmodeList.Save(const aBackupDir: string;
                                  out aReason: string): boolean;
var
   i, n: integer;
   rowIds, indexes: array of Int64;
   peers: array of boolean;
begin
   Result := WriteAnswers(aBackupDir, aReason);
   if not Result then
      begin
      Exit;
      end;

   n := 0;
   SetLength(rowIds, Length(FItems));
   SetLength(indexes, Length(FItems));
   for i := 0 to High(FItems) do
      begin
      if FItems[i].Written then
         begin
         rowIds[n] := FItems[i].RowId;
         indexes[n] := FItems[i].RecordIndex;
         Inc(n);
         end;
      end;
   SetLength(rowIds, n);
   SetLength(indexes, n);
   SetLength(peers, n);
   for i := 0 to High(peers) do
      begin
      (* The operator's own edit, whichever station logged the contact -- as it
        is in Edit QSO. *)
      peers[i] := False;
      end;
   (* The submode decides whether the contest credits the contact, so the
     rescore comes first, and then the edits are announced. *)
   AnnounceStationCorrection(rowIds, indexes, peers, True);
end;

function CheckSubmodesKnown(out aDetail: string): boolean;
var
   list: TUnknownSubmodeList;
begin
   Result := False;
   list := TUnknownSubmodeList.Create;
   try
      if not list.ReadLog then
         begin
         aDetail := SLogCheckNotOpen;
         Exit;
         end;
      if list.Count = 0 then
         begin
         aDetail := SCheckSubmodesAllKnown;
         Result := True;
         Exit;
         end;
      aDetail := UnicodeFormat(SCheckSubmodesUnknown, [list.Count, list.Sample]);
   finally
      list.Free;
   end;
end;

end.
