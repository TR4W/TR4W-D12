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
unit uTestMissingSubmode;
{$I ..\..\src\tr4w.inc}

(* A CONTACT WHOSE SUBMODE NOBODY STATED (issue 582): the rule
  (uMissingSubmode), asked of every registered contest, and the list that an
  export asks the operator about (uUnknownSubmodes, LogStoreSetSubmodes), over
  a real log. Not covered: the window itself. *)

interface

uses
   uTR4WTestFramework;

type
   TMissingSubmodeTests = class(TTestCase)
   private
      procedure Test_TheRadioOrWSJTXWins;
      procedure Test_CWPhoneAndFMHaveOneAnswer;
      procedure Test_TheOneDigitalModeAContestTakes;
      procedure Test_ARadioCannotSayPSK63;
      procedure Test_NoContestChangesItsVerdictOrItsCabrillo;
      procedure Test_WhatTheOperatorIsAsked;
      procedure Test_EveryOfferIsADigitalMode;
      procedure Test_TheLogsContactsAreFoundAndSaved;
      procedure Test_ALogThatChangedMeanwhile;
      procedure Test_TheRadiosSubmodeWhenItFits;
      procedure Test_TheWindow;
      procedure Test_OnlyWhatWasSavedIsAnnounced;
      procedure Test_ARefusedRowLeavesEveryRow;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   VC,
   MainUnit,            (* GetModeFromExtendedMode *)
   uADIF,               (* IsGenericDataMode *)
   uAppStrings,
   uContestBase,
   uContestRegistry,
   uContestBARTGPSK63,  (* BARTG_PSK63_CONTEST_ID *)
   uLogRepository,      (* TLogRepository, LogStoreRepository's type *)
   uLogStore,
   PostUnit,            (* Contest *)
   uMissingSubmode,
   uTestContestValues,  (* TScratchLog *)
   uLogDatabase,        (* TLogDatabase *)
   uTestKeptBroadcasts,
   uTestMainFormHarness,
   uUnknownSubmodesForm,
   uUnknownSubmodes;

function Rules(aContest: ContestType): TContestBase;
begin
   Result := ContestIdentity(ContestHandleOf(aContest));
end;

function QSO(aMode: ModeType; aExt: ExtendedModeType): ContestExchange;
begin
   Result.Clear;
   Result.Callsign := 'W1AW';
   Result.Band := Band20;
   Result.Mode := aMode;
   Result.ExtMode := aExt;
end;

procedure TMissingSubmodeTests.Test_TheRadioOrWSJTXWins;
var
   rec: ContestExchange;
begin
   BeginTest('Test_TheRadioOrWSJTXWins');
   rec := QSO(Digital, eFT8);
   FillMissingSubmode(Rules(ARRL_RTTY_ROUNDUP), rec);
   CheckTrue(rec.ExtMode = eFT8, 'a stated FT8 is kept, in an RTTY contest too');
   rec := QSO(Phone, eLSB);
   FillMissingSubmode(Rules(ARRLFIELDDAY), rec);
   CheckTrue(rec.ExtMode = eLSB, 'the radio said LSB');
   rec := QSO(Digital, eData);
   FillMissingSubmode(Rules(ARRL_RTTY_ROUNDUP), rec);
   CheckTrue(rec.ExtMode = eData, 'a radio in DATA is not called RTTY (NY4I, 2026-12-16)');
end;

procedure TMissingSubmodeTests.Test_CWPhoneAndFMHaveOneAnswer;
var
   rec: ContestExchange;
begin
   BeginTest('Test_CWPhoneAndFMHaveOneAnswer');
   (* The routine this replaced took the record BY VALUE and filled a copy. *)
   rec := QSO(CW, eNoMode);
   FillMissingSubmode(Rules(ARRLFIELDDAY), rec);
   CheckTrue(rec.ExtMode = eCW, 'CW, in the caller''s own record');
   rec := QSO(Phone, eNoMode);
   FillMissingSubmode(Rules(ARRLFIELDDAY), rec);
   CheckTrue(rec.ExtMode = eSSB, 'phone is SSB');
   rec := QSO(FM, eNoMode);
   FillMissingSubmode(Rules(ARRLFIELDDAY), rec);
   CheckTrue(rec.ExtMode = eFM, 'FM');
end;

function PSK63Contest: TContestHandle;
begin
   if not FindContestById(BARTG_PSK63_CONTEST_ID, Result) then
      begin
      raise Exception.Create('the BARTG Sprint PSK63 is not registered');
      end;
end;

procedure TMissingSubmodeTests.Test_TheOneDigitalModeAContestTakes;
var
   all: TContestIdentityList;
   i: integer;
   others: string;
begin
   BeginTest('Test_TheOneDigitalModeAContestTakes');
   CheckTrue(OnlyDigitalSubmode(Rules(ARRL_RTTY_ROUNDUP)) = eRTTY, 'the RTTY Roundup');
   CheckTrue(OnlyDigitalSubmode(Rules(CQWWRTTY)) = eRTTY, 'CQ WW RTTY');
   CheckTrue(OnlyDigitalSubmode(ContestIdentity(PSK63Contest)) = ePSK63, 'the BARTG Sprint PSK63');
   CheckTrue(OnlyDigitalSubmode(Rules(ARRLFIELDDAY)) = eNoMode, 'Field Day takes any digital mode');
   CheckTrue(OnlyDigitalSubmode(Rules(CQWWCW)) = eNoMode, 'a CW contest takes none');
   CheckTrue(SubmodeForMode(ContestIdentity(PSK63Contest), Digital) = ePSK63, 'PSK63 is stored');
   CheckTrue(SubmodeForMode(Rules(ARRL_RTTY_ROUNDUP), Digital) = eRTTY, 'RTTY is stored');
   CheckTrue(SubmodeForMode(Rules(ARRLFIELDDAY), Digital) = eNoMode, 'and otherwise nothing is');

   (* EVERY CONTEST WHOSE ONE DIGITAL MODE IS NOT RTTY, by name: a contact with
      no submode takes that mode there without a question. *)
   all := RegisteredContests;
   others := '';
   for i := 0 to High(all) do
      begin
      if not (OnlyDigitalSubmode(all[i]) in [eNoMode, eRTTY]) then
         begin
         others := others + all[i].DisplayName + ' = ' +
                   ExtendedModeStringArray[OnlyDigitalSubmode(all[i])] + '; ';
         end;
      end;
   CheckEquals('BARTG Sprint PSK63 Contest = PSK63; ', others, 'the contests of one digital mode other than RTTY');
end;

(* A radio says PSK (eData or ePSK31 to TR4W) when it is sending PSK63. Only a
   contest that takes nothing but PSK63 may read it so. *)
procedure TMissingSubmodeTests.Test_ARadioCannotSayPSK63;
var
   saved: TContestHandle;
   rec: ContestExchange;
   m: ExtendedModeType;
begin
   BeginTest('Test_ARadioCannotSayPSK63');
   saved := Contest;
   try
      Contest := PSK63Contest;
      for m in [eData, eData_R, ePSK31, ePSK_R, ePSK63, eNoMode] do
         begin
         rec := QSO(Digital, eNoMode);
         StateSubmode(rec, m);
         CheckTrue(rec.ExtMode = ePSK63, 'the radio says ' + ExtendedModeStringArray[m]);
         end;
      rec := QSO(Digital, eNoMode);
      StateSubmode(rec, eRTTY);
      CheckTrue(rec.ExtMode = eRTTY, 'a radio in RTTY is in RTTY: no points');
      rec := QSO(Digital, eFT8);
      StateSubmode(rec, eData);
      CheckTrue(rec.ExtMode = eFT8, 'WSJT-X stated it');

      Contest := ContestHandleOf(ARRL_RTTY_ROUNDUP);
      rec := QSO(Digital, eNoMode);
      StateSubmode(rec, eData);
      CheckTrue(rec.ExtMode = eData, 'DATA in an RTTY contest stays DATA');
   finally
      Contest := saved;
   end;
end;

procedure TMissingSubmodeTests.Test_NoContestChangesItsVerdictOrItsCabrillo;
var
   all: TContestIdentityList;
   i: integer;
   mode: ModeType;
   filled: ExtendedModeType;
   who: string;
begin
   BeginTest('Test_NoContestChangesItsVerdictOrItsCabrillo');
   all := RegisteredContests;
   CheckTrue(Length(all) > 0, 'there are contests to ask');
   for i := 0 to High(all) do
      begin
      for mode in [CW, Digital, Phone, FM] do
         begin
         filled := SubmodeForMode(all[i], mode);
         who := all[i].DisplayName + ', mode ' + IntToStr(Ord(mode));
         CheckTrue(all[i].UsesMode(mode, filled) = all[i].UsesMode(mode, eNoMode),
                   who + ': credited or refused as before');
         CheckEquals(all[i].CabrilloModeString(mode, eNoMode),
                     all[i].CabrilloModeString(mode, filled),
                     who + ': the same Cabrillo mode');
         end;
      end;
end;

procedure TMissingSubmodeTests.Test_WhatTheOperatorIsAsked;
begin
   BeginTest('Test_WhatTheOperatorIsAsked');
   CheckTrue(SubmodeIsUnknown(Rules(ARRLFIELDDAY), QSO(Digital, eNoMode)), 'no submode');
   CheckTrue(SubmodeIsUnknown(Rules(ARRLFIELDDAY), QSO(Digital, eData)), 'the radio said DATA');
   CheckTrue(SubmodeIsUnknown(Rules(ARRL_RTTY_ROUNDUP), QSO(Digital, eData_R)),
             'DATA-R in an RTTY contest');
   CheckFalse(SubmodeIsUnknown(Rules(ARRL_RTTY_ROUNDUP), QSO(Digital, eNoMode)),
              'an old RTTY contest record is RTTY, and nobody is asked');
   CheckFalse(SubmodeIsUnknown(Rules(ARRLFIELDDAY), QSO(Digital, eFT8)), 'FT8 is known');
   CheckFalse(SubmodeIsUnknown(Rules(ARRLFIELDDAY), QSO(CW, eNoMode)), 'CW is never asked');
   CheckFalse(SubmodeIsUnknown(Rules(ARRLFIELDDAY), QSO(Phone, eNoMode)), 'nor is phone');
end;

procedure TMissingSubmodeTests.Test_EveryOfferIsADigitalMode;
var
   i: integer;
   m: ExtendedModeType;
begin
   BeginTest('Test_EveryOfferIsADigitalMode');
   for i := Low(OFFERED_SUBMODES) to High(OFFERED_SUBMODES) do
      begin
      m := OFFERED_SUBMODES[i];
      CheckTrue(m <> eNoMode, 'an offer is an answer');
      CheckTrue(GetModeFromExtendedMode(m) = Digital, ExtendedModeStringArray[m] + ' is digital');
      CheckFalse(IsGenericDataMode(m), ExtendedModeStringArray[m] + ' is not just DATA');
      end;
end;

procedure TMissingSubmodeTests.Test_TheLogsContactsAreFoundAndSaved;
var
   log: TScratchLog;
   list: TUnknownSubmodeList;
   rec: ContestExchange;
   reason: string;
   tmp: string;
   written: array[0..0] of boolean;

   procedure Append(const aCall: CallString; aMode: ModeType; aExt: ExtendedModeType);
   begin
      rec := QSO(aMode, aExt);
      rec.Callsign := aCall;
      rec.ceRecordKind := rkQSO;
      rec.ceContest := ContestHandleOf(ARRLFIELDDAY);
      rec.tSysTime.qtYear := 26;
      rec.tSysTime.qtMonth := 12;
      rec.tSysTime.qtDay := 28;
      CheckTrue(LogStoreAppendQSO(rec), 'logged ' + string(aCall));
   end;

begin
   BeginTest('Test_TheLogsContactsAreFoundAndSaved');
   tmp := GetTempDir;
   log := TScratchLog.Create(ARRLFIELDDAY);
   list := TUnknownSubmodeList.Create;
   try
      Append('W1AW', CW, eCW);
      Append('K1TTT', Digital, eNoMode);
      Append('K2TTT', Digital, eFT8);
      Append('K3TTT', Digital, eData);

      CheckTrue(list.ReadLog, 'the log is read');
      CheckEquals(2, list.Count, 'the two that nobody can name');
      if list.Count = 2 then
         begin
         CheckEquals('K1TTT', string(list[0].Qso.Callsign), 'the first');
         CheckEquals(1, integer(list[0].RecordIndex), 'its place in the log');
         CheckEquals(3, integer(list[1].RecordIndex), 'and the second''s');
         CheckEquals(0, list.ChosenCount, 'nothing is chosen for the operator');

         (* A backup that cannot be made means no change. *)
         CheckFalse(LogStoreSetSubmodes([list[0].RowId], [eRTTY],
                                        tmp + 'no' + #1 + 'such', written, reason),
                    'no backup, no change');
         CheckTrue(reason <> '', 'and the reason is given');
         CheckTrue(LogStoreRepository.LoadQSO(list[0].RowId, rec), 'read back');
         CheckTrue(rec.ExtMode = eNoMode, 'as it was');
         CheckFalse(written[0], 'and not said to be written');

         list[0].Chosen := eRTTY;
         list[1].Chosen := ePSK31;
         CheckTrue(list.WriteAnswers(tmp, reason), 'saved: ' + reason);
         CheckTrue(list[0].Written and list[1].Written, 'both are written');
         CheckTrue(LogStoreRepository.LoadQSO(list[0].RowId, rec), 'read back');
         CheckTrue(rec.ExtMode = eRTTY, 'RTTY');
         CheckTrue(rec.ceNeedSendToServerAE, 'and owed to the multi-op server');
         CheckTrue(LogStoreRepository.LoadQSO(list[1].RowId, rec), 'read back');
         CheckTrue(rec.ExtMode = ePSK31, 'PSK31');

         list[0].Chosen := eFT4;
         CheckFalse(list.WriteAnswers(tmp, reason), 'all have a submode now: no change');
         CheckEquals(SStationCorrectionNothing, reason, 'and it says so');
         CheckFalse(list[0].Written or list[1].Written, 'nothing to announce');
         CheckTrue(LogStoreRepository.LoadQSO(list[0].RowId, rec), 'read back');
         CheckTrue(rec.ExtMode = eRTTY, 'a submode set since the question is not replaced');
         end;
   finally
      list.Free;
      log.Free;
   end;
end;

(* The window is open while the log changes under it: other stations' edits and
   deletes arrive (Codex, issue 582). *)
procedure TMissingSubmodeTests.Test_ALogThatChangedMeanwhile;
const
   CALLS: array[0..3] of CallString = ('K1TTT', 'K2TTT', 'K3TTT', 'K4TTT');
var
   log: TScratchLog;
   list: TUnknownSubmodeList;
   rec: ContestExchange;
   reason: string;
   i: integer;
begin
   BeginTest('Test_ALogThatChangedMeanwhile');
   log := TScratchLog.Create(ARRLFIELDDAY);
   list := TUnknownSubmodeList.Create;
   try
      for i := 0 to High(CALLS) do
         begin
         rec := QSO(Digital, eNoMode);
         rec.Callsign := CALLS[i];
         rec.ceRecordKind := rkQSO;
         rec.ceContest := ContestHandleOf(ARRLFIELDDAY);
         rec.tSysTime.qtYear := 26;
         rec.tSysTime.qtMonth := 12;
         rec.tSysTime.qtDay := 28;
         CheckTrue(LogStoreAppendQSO(rec), 'logged ' + string(CALLS[i]));
         end;
      CheckTrue(list.ReadLog, 'the log is read');
      CheckEquals(4, list.Count, 'all four are asked about');
      if list.Count = 4 then
         begin
         for i := 0 to 3 do
            begin
            list[i].Chosen := eFT8;
            end;

         rec := list[0].Qso;              (* it was CW after all *)
         rec.Mode := CW;
         rec.ExtMode := eCW;
         CheckTrue(LogStoreUpdateQSOAtIndex(list[0].RecordIndex, rec), 'changed to CW');
         rec := list[1].Qso;
         rec.ceQSO_Deleted := True;
         CheckTrue(LogStoreUpdateQSOAtIndex(list[1].RecordIndex, rec), 'deleted');
         rec := list[2].Qso;
         rec.ExtMode := eRTTY;
         CheckTrue(LogStoreUpdateQSOAtIndex(list[2].RecordIndex, rec), 'given a submode');

         CheckTrue(list.WriteAnswers(GetTempDir, reason), 'the fourth is saved: ' + reason);
         CheckFalse(list[0].Written, 'the CW contact is not announced');
         CheckFalse(list[1].Written, 'nor the deleted one');
         CheckFalse(list[2].Written, 'nor the answered one');
         CheckTrue(list[3].Written, 'the fourth is');

         CheckTrue(LogStoreRepository.LoadQSO(list[0].RowId, rec), 'read back');
         CheckTrue((rec.Mode = CW) and (rec.ExtMode = eCW), 'still CW');
         CheckTrue(LogStoreRepository.LoadQSO(list[1].RowId, rec), 'read back');
         CheckTrue(rec.ceQSO_Deleted and (rec.ExtMode = eNoMode), 'still deleted, untouched');
         CheckTrue(LogStoreRepository.LoadQSO(list[2].RowId, rec), 'read back');
         CheckTrue(rec.ExtMode = eRTTY, 'still RTTY');
         CheckTrue(LogStoreRepository.LoadQSO(list[3].RowId, rec), 'read back');
         CheckTrue(rec.ExtMode = eFT8, 'FT8');
         end;
   finally
      list.Free;
      log.Free;
   end;
end;

(* The radio's submode is taken only when it is one of the contact's mode: a
   radio that has gone keeps its last one. *)
procedure TMissingSubmodeTests.Test_TheRadiosSubmodeWhenItFits;

   function Stated(aMode: ModeType; aHas, aRadio: ExtendedModeType): ExtendedModeType;
   var
      rec: ContestExchange;
   begin
      rec := QSO(aMode, aHas);
      StateSubmode(rec, aRadio);
      Result := rec.ExtMode;
   end;

var
   saved: TContestHandle;
begin
   BeginTest('Test_TheRadiosSubmodeWhenItFits');
   saved := Contest;
   try
      Contest := ContestHandleOf(ARRLFIELDDAY);
      CheckTrue(Stated(Phone, eNoMode, eUSB) = eUSB, 'the radio is in USB');
      CheckTrue(Stated(Digital, eNoMode, eRTTY) = eRTTY, 'the radio is in RTTY');
      CheckTrue(Stated(Digital, eNoMode, eData) = eData, 'the radio says only DATA');
      CheckTrue(Stated(Phone, eNoMode, eFM) = eFM, 'phone and FM are both voice');
      CheckTrue(Stated(CW, eNoMode, eUSB) = eCW, 'CW set by hand after the radio went');
      CheckTrue(Stated(Digital, eNoMode, eUSB) = eNoMode, 'digital set by hand: ask');
      CheckTrue(Stated(CW, eNoMode, eNoMode) = eCW, 'no radio');
      CheckTrue(Stated(Digital, eFT8, eUSB) = eFT8, 'WSJT-X stated it');
   finally
      Contest := saved;
   end;
end;

(* Field Day contacts in DATA, one a call. *)
procedure LogDataContacts(const aCalls: array of CallString);
var
   rec: ContestExchange;
   call: CallString;
begin
   for call in aCalls do
      begin
      rec := QSO(Digital, eNoMode);
      rec.Callsign := call;
      rec.ceRecordKind := rkQSO;
      rec.ceContest := ContestHandleOf(ARRLFIELDDAY);
      rec.tSysTime.qtYear := 26;
      rec.tSysTime.qtMonth := 12;
      rec.tSysTime.qtDay := 28;
      if not LogStoreAppendQSO(rec) then
         begin
         raise Exception.Create('not logged: ' + string(call));
         end;
      end;
end;

procedure TMissingSubmodeTests.Test_TheWindow;
const
   COL_MODE = 3;
var
   log: TScratchLog;
   list: TUnknownSubmodeList;
   form: TfrmUnknownSubmodes;
   rtty: integer;
begin
   BeginTest('Test_TheWindow');
   log := TScratchLog.Create(ARRLFIELDDAY);
   list := TUnknownSubmodeList.Create;
   form := TfrmUnknownSubmodes.Create(nil);
   try
      LogDataContacts(['K1TTT', 'K2TTT', 'K3TTT']);
      CheckTrue(list.ReadLog, 'the log is read');
      form.Fill(list);
      CheckEquals(4, form.grdContacts.RowCount, 'a heading and three contacts');
      CheckEquals('K1TTT', form.grdContacts.Cells[0, 1], 'the first');
      CheckEquals(Length(OFFERED_SUBMODES), form.cboSubmode.Items.Count, 'every submode is offered');
      CheckFalse(form.btnSetAll.Enabled, 'nothing to set yet');
      CheckFalse(form.btnSetSelected.Enabled, 'nor for the chosen row');
      CheckFalse(form.btnSave.Enabled, 'and nothing to save');

      rtty := form.cboSubmode.Items.IndexOf(ExtendedModeStringArray[eRTTY]);
      form.cboSubmode.ItemIndex := rtty;
      form.cboSubmodeChange(nil);
      CheckTrue(form.btnSetSelected.Enabled, 'a submode is chosen');
      CheckFalse(form.btnSave.Enabled, 'which answers for no contact yet');

      form.grdContacts.Row := 2;
      form.btnSetSelectedClick(nil);
      CheckEquals(1, list.ChosenCount, 'one row');
      CheckTrue(list[1].Chosen = eRTTY, 'the one that was selected');
      CheckEquals('', form.grdContacts.Cells[COL_MODE, 1], 'the row above shows none');
      CheckEquals(ExtendedModeStringArray[eRTTY], form.grdContacts.Cells[COL_MODE, 2], 'it shows RTTY');
      CheckTrue(form.btnSave.Enabled, 'it can be saved');

      form.btnSetAllClick(nil);
      CheckEquals(3, list.ChosenCount, 'all of them');
      CheckTrue(list[0].Chosen = eRTTY, 'the first too');
   finally
      form.Free;
      list.Free;
      log.Free;
   end;
end;

(* A contact that changed under the window keeps its place in the list and is told to
   nobody. *)
procedure TMissingSubmodeTests.Test_OnlyWhatWasSavedIsAnnounced;
var
   log: TScratchLog;
   list: TUnknownSubmodeList;
   kept: TKeptBroadcasts;
   rec: ContestExchange;
   reason: string;
begin
   BeginTest('Test_OnlyWhatWasSavedIsAnnounced');
   log := TScratchLog.Create(ARRLFIELDDAY);
   list := TUnknownSubmodeList.Create;
   kept := TKeptBroadcasts.Create;
   EnsureTestMainForm;   (* the rescore draws the totals *)
   try
      LogDataContacts(['K1TTT', 'K2TTT', 'K3TTT']);
      CheckTrue(list.ReadLog, 'the log is read');
      list[0].Chosen := eRTTY;
      list[1].Chosen := eRTTY;
      rec := list[0].Qso;
      rec.ceQSO_Deleted := True;
      CheckTrue(LogStoreUpdateQSOAtIndex(list[0].RecordIndex, rec), 'the first is deleted meanwhile');
      GBroadcasts := 0;
      CheckTrue(list.Save(GetTempDir, reason), 'saved: ' + reason);
      CheckEquals(1, GBroadcasts, 'one of the three is announced');
      CheckTrue(Pos('<call>K2TTT</call>', GBroadcast) > 0, 'the one that was saved');
      CheckTrue(Pos('RTTY', GBroadcast) > 0, 'with its submode');

      GBroadcasts := 0;
      CheckFalse(list.Save(GetTempDir, reason), 'again: nothing to save');
      CheckEquals(0, GBroadcasts, 'and nothing to announce');
   finally
      ReleaseTestMainForm;
      kept.Free;
      list.Free;
      log.Free;
   end;
end;

(* The second row is refused by the database: the first goes back too. *)
procedure TMissingSubmodeTests.Test_ARefusedRowLeavesEveryRow;
var
   log: TScratchLog;
   list: TUnknownSubmodeList;
   kept: TKeptBroadcasts;
   db: TLogDatabase;
   rec: ContestExchange;
   reason, path: string;
   i: integer;
begin
   BeginTest('Test_ARefusedRowLeavesEveryRow');
   log := TScratchLog.Create(ARRLFIELDDAY);
   list := TUnknownSubmodeList.Create;
   kept := TKeptBroadcasts.Create;
   EnsureTestMainForm;   (* the rescore draws the totals *)
   try
      LogDataContacts(['K1TTT', 'K2TTT']);
      path := LogStoreFileName;
      LogStoreClose;
      db := TLogDatabase.Create;
      try
         db.Open(path);
         db.Connection.ExecuteDirect('CREATE TRIGGER refuse BEFORE UPDATE ON qso ' +
            'WHEN NEW.callsign = ''K2TTT'' BEGIN SELECT RAISE(ABORT, ''refused''); END');
         db.Transaction.Commit;
      finally
         db.Free;
      end;
      CheckTrue(LogStoreEnsureOpen, 'opened again');
      CheckTrue(list.ReadLog, 'the log is read');
      CheckEquals(2, list.Count, 'both are asked about');
      list[0].Chosen := eFT8;
      list[1].Chosen := eFT8;
      GBroadcasts := 0;
      CheckFalse(list.Save(GetTempDir, reason), 'not saved');
      CheckTrue(reason <> '', 'and the reason is given');
      CheckFalse(list[0].Written or list[1].Written, 'neither is said to be written');
      CheckEquals(0, GBroadcasts, 'nobody is told');
      LogStoreForgetFailureForTests;
      LogStoreClose;
      CheckTrue(LogStoreEnsureOpen, 'opened again');
      for i := 0 to 1 do
         begin
         CheckTrue(LogStoreRepository.LoadQSO(list[i].RowId, rec), 'read back');
         CheckTrue(rec.ExtMode = eNoMode, string(rec.Callsign) + ' is as it was');
         end;
   finally
      LogStoreForgetFailureForTests;
      ReleaseTestMainForm;
      kept.Free;
      list.Free;
      log.Free;
   end;
end;

procedure TMissingSubmodeTests.RunAllTests;
begin
   Test_TheWindow;
   Test_OnlyWhatWasSavedIsAnnounced;
   Test_ARefusedRowLeavesEveryRow;
   Test_TheRadioOrWSJTXWins;
   Test_CWPhoneAndFMHaveOneAnswer;
   Test_TheOneDigitalModeAContestTakes;
   Test_ARadioCannotSayPSK63;
   Test_NoContestChangesItsVerdictOrItsCabrillo;
   Test_WhatTheOperatorIsAsked;
   Test_EveryOfferIsADigitalMode;
   Test_TheLogsContactsAreFoundAndSaved;
   Test_ALogThatChangedMeanwhile;
   Test_TheRadiosSubmodeWhenItFits;
end;

end.
