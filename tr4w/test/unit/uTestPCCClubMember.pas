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

(* THE CLUB MEMBER'S MARK IS A FIELD OF ITS OWN -- log schema 17 (NY4I,
  2026-12-16), ContestExchange.RcvdIsClubMember, the PCC its first reader.

  What is pinned here:
    * the PCC's scoring from the flag, against sponsor rule 7
      (docs/ContestRules/PCCRules.txt: 1 own country, 2 another; 2 bonus to a
      non-member for a QSO with a member, 6 to a member for a QSO between
      members);
    * AN OLDER ROW RESCORES THE SAME. Before schema 17 the mark lived in
      QTHString -- 001M (typed 001M or 599 001M) or M alone (typed 001/M or
      001 M, whose serial the old QTH parse read as the RST; measured in the
      frozen PCC.matrix and D7's ProcessRSTAndDomesticQTHExchange). Each
      shape is written to a real log, read back (the flag is NULL, False) and
      scored: the points are D7's arm's, worked out here by hand, not asked
      of the class;
    * the older row's Cabrillo column is unchanged ('599 001M', the D7
      helper's '%-3s %-3s' of RST and QTH), and a schema-17 member row writes
      the same text from its serial and flag;
    * the flag round-trips through the log, and through ADIF as
      APP_TR4W_RCVD_IS_CLUB_MEMBER. *)
unit uTestPCCClubMember;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TPCCClubMemberTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      FDir: string;
      function TempLogName(const aLeaf: string): string;
      procedure Scrub(const aFileName: string);
      procedure Test_TheFlagScoresTheSponsorsBonus;
      procedure Test_AnOlderRowRescoresTheSame;
      procedure Test_TheCabrilloColumnOfOldAndNewRows;
      procedure Test_TheFlagCrossesADIF;
      procedure Test_LiveEntryThroughTheEngine;
   end;

implementation

uses
   (* Settings.CallWindow -- FIRST, so VC's names win, as in uContestBase. *)
   uSettingsModel,
   SysUtils,
   VC,
   uContestBase,
   uContestRegistry,
   uContestPCC,
   uLogSchema,
   uLogDatabase,
   uLogRepository,
   uADIF,
   uCabrilloExchange,
   uTestContestObjects,
   (* DowngradeTestLog -- a schema-16 fixture of the rows. *)
   uTestLatestContest,
   (* SExchangeCallOrExchange -- the call-or-exchange question. *)
   uAppStrings,
   (* ExchangeErrorMessage -- live entry's refusal. *)
   LogStuff,
   (* Enter, SetUpSession, RestoreSession, LoadCountryFile -- LAST, as its
      header asks. *)
   uTestEngineEntry;

function TPCCClubMemberTests.TempLogName(const aLeaf: string): string;
begin
   if FDir = '' then
      begin
      FDir := IncludeTrailingPathDelimiter(GetTempDir) +
              'tr4w_pccmember_' + IntToStr(GetProcessID);
      ForceDirectories(FDir);
      end;
   Result := IncludeTrailingPathDelimiter(FDir) + aLeaf;
end;

procedure TPCCClubMemberTests.Scrub(const aFileName: string);
begin
   if FileExists(aFileName) then
      begin
      DeleteFile(aFileName);
      end;
   if FileExists(aFileName + '-wal') then
      begin
      DeleteFile(aFileName + '-wal');
      end;
   if FileExists(aFileName + '-shm') then
      begin
      DeleteFile(aFileName + '-shm');
      end;
end;

(* A PCC QSO with aCountry's station: 20 m CW, RST 599. *)
function PCCQso(const aCountry: string): ContestExchange;
begin
   Result := Default(ContestExchange);
   Result.ceContest := ContestHandleOf(PCC);
   Result.ceRecordKind := rkQSO;
   Result.Callsign := 'DL1ABC';
   Result.QTH.CountryID := ShortString(aCountry);
   Result.Band := Band20;
   Result.Mode := CW;
   Result.ExtMode := eCW;
   Result.Frequency := 14025000;
   Result.RSTSent := 599;
   Result.RSTReceived := 599;
   Result.NumberSent := 7;
end;

(* The entrant: in PY; a member when aMemberNumber is all digits (the
   session's SentState, which Station.MyState carries). *)
function PCCStation(const aMemberNumber: string): TStationContext;
begin
   Result := NoStation;
   Result.MyCountry := 'PY';
   Result.MyState := aMemberNumber;
end;

function PointsOf(const aMemberNumber: string; aQso: ContestExchange): integer;
var
   c: TContestBase;
begin
   c := Make(PCC, PCCStation(aMemberNumber));
   try
      c.ScoreQSO(aQso);
      Result := aQso.QSOPoints;
   finally
      c.Free;
   end;
end;

procedure TPCCClubMemberTests.Test_TheFlagScoresTheSponsorsBonus;
var
   qso: ContestExchange;
begin
   BeginTest('Test_TheFlagScoresTheSponsorsBonus');
   qso := PCCQso('DL');
   qso.NumberReceived := 12;
   CheckEquals(2, PointsOf('', qso), 'another country, no member: 2');
   CheckEquals(2, PointsOf('014', qso), 'another country, we are a member, they are not: 2');
   qso.RcvdIsClubMember := True;
   CheckEquals(4, PointsOf('', qso), 'a non-member working a member: 2 + 2 bonus');
   CheckEquals(8, PointsOf('014', qso), 'a member working a member: 2 + 6 bonus');
   qso := PCCQso('PY');
   qso.NumberReceived := 12;
   CheckEquals(1, PointsOf('', qso), 'our own country: 1');
   qso.RcvdIsClubMember := True;
   CheckEquals(3, PointsOf('', qso), 'our own country, a member: 1 + 2');
   CheckEquals(7, PointsOf('014', qso), 'our own country, both members: 1 + 6');
end;

(* D7's arm, by hand: base 2 (DL is not PY), +6 for a member entrant or +2
   otherwise when QTHString ends in 'M'. *)
procedure TPCCClubMemberTests.Test_AnOlderRowRescoresTheSame;
const
   SHAPES: array[0..3] of string = ('001M', 'M', '', 'GR');
   (* points as a non-member entrant, then as a member entrant *)
   NON_MEMBER: array[0..3] of integer = (4, 4, 2, 2);
   MEMBER: array[0..3] of integer = (8, 8, 2, 2);
var
   db: TLogDatabase;
   repo: TLogRepository;
   fn: string;
   i: integer;
   rec, back: ContestExchange;
   rowIds: array[0..3] of Int64;
   isMember: boolean;
   serial: integer;
begin
   BeginTest('Test_AnOlderRowRescoresTheSame');
   fn := TempLogName('pcc_old_rows.db');
   Scrub(fn);
   (* THE ROWS, WRITTEN AS THE OLD PARSE LEFT THEM, then the file made a
      schema-16 log (no rcvd_is_club_member), so the open below runs the real
      migration. *)
   db := TLogDatabase.Create;
   try
      db.CreateNew(fn);
      repo := TLogRepository.Create(db);
      try
         for i := Low(SHAPES) to High(SHAPES) do
            begin
            rec := PCCQso('DL');
            rec.id := ShortString('pcc-old-' + IntToStr(i));
            rec.ceQSOID1 := 3000 + i;
            rec.ceQSOID2 := 4000 + i;
            rec.ceComputerID := 'A';
            rec.tSysTime.qtYear := 25;
            rec.tSysTime.qtMonth := 12;
            rec.tSysTime.qtDay := 6;
            rec.tSysTime.qtHour := 16;
            rec.tSysTime.qtMinute := 10 + i;
            (* AS THE OLD PARSE LEFT IT: the mark in QTHString, no serial in
               NumberReceived, no flag. *)
            rec.QTHString := ShortString(SHAPES[i]);
            rec.DomesticQTH := ShortString(SHAPES[i]);
            rec.NumberReceived := 0;
            rowIds[i] := repo.SaveQSO(rec);
            repo.Commit;
            end;
      finally
         repo.Free;
      end;
   finally
      db.Free;
   end;
   DowngradeTestLog(fn, 16, Low(LOG_V3_QSO_COLUMNS));

   db := TLogDatabase.Create;
   try
      db.Open(fn);
      CheckEquals(LOG_SCHEMA_VERSION, db.SchemaVersion, 'the schema-16 log opened and was migrated');
      repo := TLogRepository.Create(db);
      try
         for i := Low(SHAPES) to High(SHAPES) do
            begin
            back := Default(ContestExchange);
            CheckTrue(repo.LoadQSO(rowIds[i], back), SHAPES[i] + ': the older row reads');
            CheckFalse(back.RcvdIsClubMember, SHAPES[i] + ': an older row holds no flag');
            CheckEquals(SHAPES[i], string(back.QTHString), SHAPES[i] + ': its QTH as stored');
            CheckEquals(NON_MEMBER[i], PointsOf('', back),
                        '''' + SHAPES[i] + ''': a non-member entrant rescores as D7 scored it');
            CheckEquals(MEMBER[i], PointsOf('014', back),
                        '''' + SHAPES[i] + ''': a member entrant rescores as D7 scored it');
            end;
      finally
         repo.Free;
      end;
   finally
      db.Free;
      Scrub(fn);
   end;

   (* THE ONE READER: the serial before the mark, where there is one. *)
   rec := PCCQso('DL');
   rec.QTHString := '001M';
   TContestPCC.PCCReceivedMember(rec, isMember, serial);
   CheckTrue(isMember, '001M: a member');
   CheckEquals(1, serial, '001M: serial 1');
   rec.QTHString := 'M';
   rec.NumberReceived := 0;
   TContestPCC.PCCReceivedMember(rec, isMember, serial);
   CheckTrue(isMember, 'M: a member');
   CheckEquals(0, serial, 'M: no serial is recovered (the old parse read it as the RST)');
   rec := PCCQso('DL');
   rec.NumberReceived := 45;
   rec.RcvdIsClubMember := True;
   TContestPCC.PCCReceivedMember(rec, isMember, serial);
   CheckTrue(isMember, 'the flag: a member');
   CheckEquals(45, serial, 'the flag: the serial is NumberReceived');
end;

procedure TPCCClubMemberTests.Test_TheCabrilloColumnOfOldAndNewRows;
var
   c: TContestBase;
   qso: ContestExchange;
   my: TMyStationExchange;
   ctx: TCabrilloQSOContext;
begin
   BeginTest('Test_TheCabrilloColumnOfOldAndNewRows');
   my := Default(TMyStationExchange);
   ctx := Default(TCabrilloQSOContext);
   ctx.RSTSent := '599';
   ctx.RSTReceived := '599';
   ctx.RecordNumber := 1;
   c := Make(PCC, PCCStation(''));
   try
      (* THE OLDER ROW: D7's helper, '%-3s %-3s' of RST and QTH. *)
      qso := PCCQso('DL');
      qso.QTHString := '001M';
      ctx.HisQTH := '001M';
      CheckEquals('599 001M', c.FormatCabrilloReceivedExchange(my, qso, ctx),
                  'an older member row writes what it wrote');

      (* SCHEMA 17: the serial and the mark, the sponsor's "599 001M". *)
      qso := PCCQso('DL');
      qso.NumberReceived := 1;
      qso.RcvdIsClubMember := True;
      ctx.HisQTH := '';
      CheckEquals('599 001M', c.FormatCabrilloReceivedExchange(my, qso, ctx),
                  'a member row: the serial, then M');
      qso.RcvdIsClubMember := False;
      CheckEquals('599 001', c.FormatCabrilloReceivedExchange(my, qso, ctx),
                  'a non-member row: the serial alone');
   finally
      c.Free;
   end;
end;

procedure TPCCClubMemberTests.Test_TheFlagCrossesADIF;
var
   qso, back: ContestExchange;
   temps: TADIFRecordTemps;
   fields: TADIFFieldList;
   text: string;
begin
   BeginTest('Test_TheFlagCrossesADIF');
   qso := PCCQso('DL');
   qso.Callsign := 'K1ABC';
   qso.tSysTime.qtYear := 26;
   qso.tSysTime.qtMonth := 1;
   qso.tSysTime.qtDay := 15;
   qso.tSysTime.qtHour := 12;
   qso.tSysTime.qtMinute := 1;
   qso.NumberReceived := 12;
   qso.RcvdIsClubMember := True;
   text := EmitADIFRecord(qso) + '<EOR>';
   CheckTrue(Pos('<APP_TR4W_RCVD_IS_CLUB_MEMBER:1>Y', text) > 0, 'the flag is written');
   CheckTrue(Pos('<QTH:', text) = 0, 'the PCC writes no QTH');
   CheckTrue(ParseADIFFieldsList(text, fields), 'the record lexes');
   InitContestExchangeForParse(back);
   InitADIFRecordTemps(temps);
   CheckTrue(ApplyADIFFieldsToExchange(fields, back, temps), 'the record maps');
   InterpretADIFRecord(temps, NeutralADIFImportSession, back);
   CheckTrue(back.RcvdIsClubMember, 'the flag comes back');
   CheckEquals(12, back.NumberReceived, 'the serial comes back');

   (* A record with no flag writes no tag and reads none. *)
   qso.RcvdIsClubMember := False;
   text := EmitADIFRecord(qso) + '<EOR>';
   CheckTrue(Pos('APP_TR4W_RCVD_IS_CLUB_MEMBER', text) = 0, 'no flag, no tag');
end;

(* LIVE ENTRY THROUGH THE REAL ENGINE (2026-12-16), CALLSIGN UPDATE ENABLE on
   -- MainUnit.ParametersOkay, whose call correction
   (LOGSTUFF.GetCorrectedCallFromExchangeString) runs before the parse:
     * the member's mark in each form the sponsor's rule 7 allows (001/M,
       001 M, 001M) reaches the parse intact -- none is call-shaped, so
       LooksLikeACallSign never takes one as the call. A SEPARATE "/M" word
       (599 001 /M) is NOT supported: LogWind.LookForOnDeckCall removes any
       word that starts with '/' as an on-deck call before the class sees
       it, in every contest. Only the sponsor's own forms, the glued 001/M
       and 001 M, are supported (2026-12-16: chosen on the agent's
       recommendation, not yet ruled on by NY4I);
     * cut numbers (5NN, TT7) are taken, through the engine's own parser;
     * a cut serial with the mark glued on (TT7M: letter, digit, letter) is
       call-shaped, so the entry is refused and the operator asked
       (TContestPCC.RefusesCallFromExchangeWord), never logged with the
       serial lost. *)
procedure TPCCClubMemberTests.Test_LiveEntryThroughTheEngine;
var
   rx: ContestExchange;
   savedCallsignUpdate: boolean;

   procedure CheckTaken(const aExch: string; aSerial: integer; aMember: boolean);
   begin
      CheckTrue(Enter('DL1ABC', aExch, rx),
                '"' + aExch + '" is taken: ' + string(ExchangeErrorMessage));
      CheckEquals('DL1ABC', string(rx.Callsign), '"' + aExch + '": the call is kept');
      CheckEquals(599, integer(rx.RSTReceived), '"' + aExch + '": the RST');
      CheckEquals(aSerial, rx.NumberReceived, '"' + aExch + '": the serial');
      CheckTrue(aMember = rx.RcvdIsClubMember, '"' + aExch + '": the member''s mark');
   end;

begin
   BeginTest('Test_LiveEntryThroughTheEngine');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   SetUpSession(PCC, [], '');
   savedCallsignUpdate := Settings.CallWindow.CallsignUpdateEnable;
   try
      Settings.CallWindow.CallsignUpdateEnable := True;

      CheckTaken('599 001/M', 1, True);
      CheckTaken('599 001 M', 1, True);
      CheckTaken('599 12/M', 12, True);
      CheckTaken('599 001M', 1, True);
      CheckTaken('599 001', 1, False);
      CheckTaken('5NN TT7', 7, False);
      CheckTaken('5NN TT7 M', 7, True);

      CheckFalse(Enter('DL1ABC', '5NN TT7M', rx), '"5NN TT7M" is refused, not logged');
      CheckEquals(UnicodeFormat(SExchangeCallOrExchange, ['TT7M', 'TT7 M']),
                  string(ExchangeErrorMessage), '"5NN TT7M": the operator is asked');
   finally
      Settings.CallWindow.CallsignUpdateEnable := savedCallsignUpdate;
      RestoreSession;
   end;
end;

procedure TPCCClubMemberTests.RunAllTests;
begin
   Test_TheFlagScoresTheSponsorsBonus;
   Test_AnOlderRowRescoresTheSame;
   Test_TheCabrilloColumnOfOldAndNewRows;
   Test_TheFlagCrossesADIF;
   Test_LiveEntryThroughTheEngine;
end;

end.
