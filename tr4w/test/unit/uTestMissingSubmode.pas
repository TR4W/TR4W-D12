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
      procedure Test_DigitalIsRTTYOnlyWhereTheContestSaysSo;
      procedure Test_NoContestChangesItsVerdictOrItsCabrillo;
      procedure Test_WhatTheOperatorIsAsked;
      procedure Test_EveryOfferIsADigitalMode;
      procedure Test_TheLogsContactsAreFoundAndSaved;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   VC,
   MainUnit,            (* GetModeFromExtendedMode *)
   uADIF,               (* IsGenericDataMode *)
   uContestBase,
   uContestRegistry,
   uLogRepository,      (* TLogRepository, LogStoreRepository's type *)
   uLogStore,
   uMissingSubmode,
   uTestContestValues,  (* TScratchLog *)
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

procedure TMissingSubmodeTests.Test_DigitalIsRTTYOnlyWhereTheContestSaysSo;
begin
   BeginTest('Test_DigitalIsRTTYOnlyWhereTheContestSaysSo');
   CheckTrue(DigitalIsRTTYOnly(Rules(ARRL_RTTY_ROUNDUP)), 'the RTTY Roundup');
   CheckTrue(DigitalIsRTTYOnly(Rules(CQWWRTTY)), 'CQ WW RTTY');
   CheckFalse(DigitalIsRTTYOnly(Rules(ARRLFIELDDAY)), 'Field Day takes any digital mode');
   CheckFalse(DigitalIsRTTYOnly(Rules(CQWWCW)), 'a CW contest takes no RTTY');
   CheckTrue(SubmodeForMode(Rules(ARRL_RTTY_ROUNDUP), Digital) = eRTTY, 'RTTY is stored');
   CheckTrue(SubmodeForMode(Rules(ARRLFIELDDAY), Digital) = eNoMode, 'and otherwise nothing is');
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
                                        tmp + 'no' + #1 + 'such', reason),
                    'no backup, no change');
         CheckTrue(reason <> '', 'and the reason is given');
         CheckTrue(LogStoreRepository.LoadQSO(list[0].RowId, rec), 'read back');
         CheckTrue(rec.ExtMode = eNoMode, 'as it was');

         CheckTrue(LogStoreSetSubmodes([list[0].RowId, list[1].RowId], [eRTTY, ePSK31],
                                       tmp, reason), 'saved: ' + reason);
         CheckTrue(LogStoreRepository.LoadQSO(list[0].RowId, rec), 'read back');
         CheckTrue(rec.ExtMode = eRTTY, 'RTTY');
         CheckTrue(rec.ceNeedSendToServerAE, 'and owed to the multi-op server');
         CheckTrue(LogStoreRepository.LoadQSO(list[1].RowId, rec), 'read back');
         CheckTrue(rec.ExtMode = ePSK31, 'PSK31');

         CheckTrue(LogStoreSetSubmodes([list[0].RowId], [eFT4], tmp, reason), 'asked again');
         CheckTrue(LogStoreRepository.LoadQSO(list[0].RowId, rec), 'read back');
         CheckTrue(rec.ExtMode = eRTTY, 'a submode set since the question is not replaced');
         end;
   finally
      list.Free;
      log.Free;
   end;
end;

procedure TMissingSubmodeTests.RunAllTests;
begin
   Test_TheRadioOrWSJTXWins;
   Test_CWPhoneAndFMHaveOneAnswer;
   Test_DigitalIsRTTYOnlyWhereTheContestSaysSo;
   Test_NoContestChangesItsVerdictOrItsCabrillo;
   Test_WhatTheOperatorIsAsked;
   Test_EveryOfferIsADigitalMode;
   Test_TheLogsContactsAreFoundAndSaved;
end;

end.
