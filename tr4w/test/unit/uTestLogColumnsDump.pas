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

(* THE LOG GRID COLUMNS AND CATEGORY-MODE EVERY CONTEST GOT BY DERIVATION,
  WRITTEN TO A FILE -- the seed of the stated pin (docs/LOG_COLUMNS_DESIGN.md;
  NY4I, 2026-12-15: "there are no defaults in the log grid except callsign
  and whatever the domestic multiplier is").

  TWO JOBS, ONE UNIT.

  1. THE SHARED FORMAT. The roster (TDumpStation, STATIONS, DumpStation) and
     the line format (ColumnSetText, CategoryModeName, AddContestPinLines)
     are used by this dump AND by uTestLogColumnsStated, which compares what
     every contest STATES to tr4w/test/unit/fixtures/log-columns-stated.txt.
     One definition, so the seed and the pin cannot disagree on format.

  2. THE REFERENCE DERIVATION. TContestBase no longer derives either answer
     -- each contest states both, and the base raises EContestNotStated.
     DerivedLogColumns and DerivedCategoryMode are the derivations that stood
     in the base until 2026-12-15, kept HERE ONLY, as the record of what the
     program showed before the statements, and to write
     log-columns-today.txt, from which the fixture was seeded once. They are
     not an oracle for the fixture: the fixture is the reviewed list, and it
     differs from the derivation where NY4I ruled (WRT, CWT and CW Open lose
     PX -- the stopgap ShowsPrefixColumn that dropped it is deleted, so this
     derivation shows PX for them again).

  WHAT IT WRITES. log-columns-today.txt beside the test exe (tr4w/test/unit,
  where every suite resolves its data from ParamStr(0)): one line per
  registered contest -- its id, then the column names in grid order
  (VC.ColumnCanonicalName, the language-neutral COLUMN WIDTH tokens). Where
  the answer differs between roster stations, one line per distinct set,
  labelled with the calls that give it. Then `MODE <id>: cmXXX`. The QTC
  column is never in a contest's set: it follows the operator's QTC ENABLE.

  THE STATIONS. A set may read the object's Station (ReceivedExchangeFields,
  HasPrefixMultiplier, HasDXMultiplier, or the private predicate a contest's
  statement uses), and no pin unit's roster reaches every station test those
  make, so this one is the union of theirs (uTestExchangeFields,
  uTestPrefixMultiplierKey, uTestDXMultiplierKey, uTestDomesticMultiplier).
  A roster is a SAMPLE: a station rule no roster call takes is not seen.

  NO SESSION. Each object is built with NewContestLike and a MatrixStation,
  and no engine state is touched. *)
unit uTestLogColumnsDump;

{$I ..\..\src\tr4w.inc}

interface

uses
   Classes,
   (* BEFORE VC, so VC's names win, as in the unit's first version. *)
   SysUtils,
   TypInfo,
   uTR4WTestFramework,
   (* tCategoryMode. BEFORE VC, so VC's names win, as in uContestBase. *)
   uSettingsModel,
   VC,
   uContestBase;

type
   TDumpStation = (dsUS, dsVE, dsDL, dsHost, dsKH6, dsPA, dsJA, dsSM, dsHB,
                   ds9A, dsYU, dsON, dsUA, dsUA1, dsUR, dsEI, dsOK, dsPY, dsYB);

   TDumpStationRow = record
      Call: string;
      Country: string;
      Continent: ContinentType;
      State: string;
      Section: string;
      InHostState: boolean;
   end;

   TColumnSetsByStation = array[TDumpStation] of TLogColumnSet;

const
   (* The union of the pin units' rosters. dsHost is a station INSIDE the
      host area of whichever party is asked (the pins' psHost). *)
   STATIONS: array[TDumpStation] of TDumpStationRow = (
      (Call: 'K0AAA';  Country: 'K';   Continent: NorthAmerica; State: 'KS'; Section: 'KS'; InHostState: False),
      (Call: 'VE3AAA'; Country: 'VE';  Continent: NorthAmerica; State: 'ON'; Section: 'ON'; InHostState: False),
      (Call: 'DL1AAA'; Country: 'DL';  Continent: Europe;       State: '';   Section: 'DX'; InHostState: False),
      (Call: 'K1AAA';  Country: 'K';   Continent: NorthAmerica; State: 'MA'; Section: 'EMA'; InHostState: True),
      (Call: 'KH6AAA'; Country: 'KH6'; Continent: Oceania;      State: '';   Section: 'PAC'; InHostState: False),
      (Call: 'PA3AAA'; Country: 'PA';  Continent: Europe;       State: '';   Section: 'DX'; InHostState: False),
      (Call: 'JA1AAA'; Country: 'JA';  Continent: Asia;         State: '';   Section: 'DX'; InHostState: False),
      (Call: 'SM5AAA'; Country: 'SM';  Continent: Europe;       State: '';   Section: 'DX'; InHostState: False),
      (Call: 'HB9AAA'; Country: 'HB';  Continent: Europe;       State: '';   Section: 'DX'; InHostState: False),
      (Call: '9A2AAA'; Country: '9A';  Continent: Europe;       State: '';   Section: 'DX'; InHostState: False),
      (Call: 'YU1AAA'; Country: 'YU';  Continent: Europe;       State: '';   Section: 'DX'; InHostState: False),
      (Call: 'ON4AAA'; Country: 'ON';  Continent: Europe;       State: '';   Section: 'DX'; InHostState: False),
      (Call: 'UA3AAA'; Country: 'UA';  Continent: Europe;       State: '';   Section: 'DX'; InHostState: False),
      (Call: 'UA1AAA'; Country: 'UA';  Continent: Europe;       State: '';   Section: 'DX'; InHostState: False),
      (Call: 'UR5AAA'; Country: 'UR';  Continent: Europe;       State: '';   Section: 'DX'; InHostState: False),
      (Call: 'EI2AAA'; Country: 'EI';  Continent: Europe;       State: '';   Section: 'DX'; InHostState: False),
      (Call: 'OK1AAA'; Country: 'OK';  Continent: Europe;       State: '';   Section: 'DX'; InHostState: False),
      (Call: 'PY1AAA'; Country: 'PY';  Continent: SouthAmerica; State: '';   Section: 'DX'; InHostState: False),
      (Call: 'YB1AAA'; Country: 'YB';  Continent: Oceania;      State: '';   Section: 'DX'; InHostState: False)
   );

   (* The label of the "no contest" line: what SetColumnsWidth gets when
      ActiveContest has no object (ContestLogColumns(nil)). *)
   NO_CONTEST_LABEL = '(no contest)';

(* The roster station aStation, for the contest aContest. *)
function DumpStation(aStation: TDumpStation; aContest: TContestHandle): TStationContext;

(* The set's column names in grid order, space-separated. *)
function ColumnSetText(const aSet: TLogColumnSet): string;

(* The enum name of aMode, as a MODE line writes it ('cmRTTY'). *)
function CategoryModeName(aMode: tCategoryMode): string;

(* ONE CONTEST'S PIN LINES: its column lines -- one when every station
  agrees, else one per distinct set, labelled ' @<calls>' -- then its
  'MODE <id>: <cmXXX>' line. The format of both log-columns-today.txt and
  fixtures/log-columns-stated.txt. *)
procedure AddContestPinLines(aLines: TStringList;
                             const aId: string;
                             const aSets: TColumnSetsByStation;
                             aMode: tCategoryMode);

(* THE REFERENCE DERIVATIONS -- see the header. Never an oracle for a
  contest's statement; the fixture is. *)
function DerivedLogColumns(aContest: TContestBase): TLogColumnSet;
function DerivedCategoryMode(aContest: TContestBase): tCategoryMode;

type
   TLogColumnsDumpTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_DumpEveryContestsDerivedLogColumns;
   end;

implementation

uses
   (* ExchangeFieldsShowPrecedenceColumn, ExchangeFieldsShowCheckColumn -- the
      Sweepstakes pair the derivation read. *)
   uExchangeFields,
   (* EContestNotStated -- the base's answer for a contest that states no
      mode, which SeedCategoryMode turns into the derivation. *)
   uContestNotStated,
   uContestRegistry,
   (* MatrixStation, SessionContestName -- the pin units' one way to build a
      station and its session name, by-id contests included. *)
   uTestContestKindPin,
   (* ContestsToWalk, NewContestLike, HandleOf -- the registry walk. *)
   uTestRegisteredContests;

const
   DUMP_FILE_NAME = 'log-columns-today.txt';

function DumpStation(aStation: TDumpStation; aContest: TContestHandle): TStationContext;
begin
   Result := MatrixStation(STATIONS[aStation].Call,
                           STATIONS[aStation].Country,
                           STATIONS[aStation].Continent,
                           STATIONS[aStation].State,
                           STATIONS[aStation].Section,
                           '',
                           STATIONS[aStation].InHostState,
                           SessionContestName(aContest, STATIONS[aStation].InHostState));
end;

function ColumnSetText(const aSet: TLogColumnSet): string;
var
   c: LogColumnsType;
begin
   Result := '';
   for c := Low(LogColumnsType) to High(LogColumnsType) do
      begin
      if c in aSet then
         begin
         if Result <> '' then
            begin
            Result := Result + ' ';
            end;
         Result := Result + ColumnCanonicalName[c];
         end;
      end;
end;

function CategoryModeName(aMode: tCategoryMode): string;
begin
   Result := GetEnumName(TypeInfo(tCategoryMode), Ord(aMode));
end;

procedure AddContestPinLines(aLines: TStringList;
                             const aId: string;
                             const aSets: TColumnSetsByStation;
                             aMode: tCategoryMode);
var
   s: TDumpStation;
   other: TDumpStation;
   done: array[TDumpStation] of boolean;
   calls: string;
   varies: boolean;
begin
   varies := False;
   for s := Low(TDumpStation) to High(TDumpStation) do
      begin
      done[s] := False;
      if aSets[s] <> aSets[Low(TDumpStation)] then
         begin
         varies := True;
         end;
      end;

   if not varies then
      begin
      aLines.Add(AnsiString(aId + ': ' + ColumnSetText(aSets[Low(TDumpStation)])));
      end
   else
      begin
      for s := Low(TDumpStation) to High(TDumpStation) do
         begin
         if done[s] then
            begin
            Continue;
            end;
         calls := '';
         for other := s to High(TDumpStation) do
            begin
            if (not done[other]) and
               (aSets[other] = aSets[s]) then
               begin
               done[other] := True;
               if calls <> '' then
                  begin
                  calls := calls + ',';
                  end;
               calls := calls + STATIONS[other].Call;
               end;
            end;
         aLines.Add(AnsiString(aId + ' @' + calls + ': ' + ColumnSetText(aSets[s])));
         end;
      end;

   aLines.Add(AnsiString('MODE ' + aId + ': ' + CategoryModeName(aMode)));
end;

(* MainUnit.SetColumnsWidth's body as phase A moved it onto the object
  (TContestBase.ComputedLogColumns, deleted 2026-12-15), less the stopgap
  ShowsPrefixColumn, which went with it. *)
function DerivedLogColumns(aContest: TContestBase): TLogColumnSet;
var
   fields: ExchangeInformationRecord;

   procedure ShowIf(aShow: boolean; aColumn: LogColumnsType);
   begin
      if aShow then
         begin
         Include(Result, aColumn);
         end;
   end;

begin
   Result := LOG_COLUMNS_ALWAYS_SHOWN;
   fields := aContest.ReceivedExchangeFields;

   ShowIf(ExchangeFieldsShowPrecedenceColumn(fields), logColPrecedence);
   ShowIf(ExchangeFieldsShowCheckColumn(fields), logColCheck);
   ShowIf(fields.Age, logColAge);
   ShowIf(fields.QTH, logColQTH);
   ShowIf(fields.ClassEI, logColClass);
   ShowIf(fields.Name, logColName);
   ShowIf(fields.Zone, logColZoneMult);

   if aContest.PowerFieldIsFOCNumber then
      begin
      ShowIf(fields.Power, logColFOC);
      end
   else
      begin
      ShowIf(fields.Power, logColPower);
      end;

   ShowIf(fields.Chapter, logColChapter);
   ShowIf(fields.QSONumber, logColNumberReceive);
   ShowIf(aContest.HasPrefixMultiplier, logColPrefixMult);
   ShowIf(aContest.HasDXMultiplier, logColDXMult);
   ShowIf(fields.Kids, logColKids);
end;

(* TContestBase.DefaultCategoryMode's body until 2026-12-15: the contest's
  own UsesMode, probed with real submodes only. One family -> that mode;
  digital only -> RTTY (only RTTY submodes) or DIGI (no RTTY submode); else
  cmUNSET. Its flaw, and the reason for the statements: a contest that
  states no modes answered blank even when its sponsor runs one mode. *)
function DerivedCategoryMode(aContest: TContestBase): tCategoryMode;
const
   DIGITAL_PROBES: TExtendedModeSet = [eRTTY, eRTTY_R, eFT8, eFT4, eFT2,
                                       eJT65, ePSK31, ePSK63, ePSK_R, eMFSK,
                                       eJS8, eFST4, eFST4W, eJTTY];
var
   creditsCW:           boolean;
   creditsSSB:          boolean;
   creditsFM:           boolean;
   creditsRTTY:         boolean;
   creditsOtherDigital: boolean;
   families:            integer;
   e:                   ExtendedModeType;
begin
   Result := cmUNSET;

   creditsCW  := aContest.UsesMode(CW, eCW);
   creditsSSB := aContest.UsesMode(Phone, eSSB);
   creditsFM  := aContest.UsesMode(FM, eFM) or aContest.UsesMode(Phone, eFM);

   creditsRTTY         := False;
   creditsOtherDigital := False;
   for e := Low(ExtendedModeType) to High(ExtendedModeType) do
      begin
      if (e in DIGITAL_PROBES) and aContest.UsesMode(Digital, e) then
         begin
         if e in RTTY_SUBMODES then
            begin
            creditsRTTY := True;
            end
         else
            begin
            creditsOtherDigital := True;
            end;
         end;
      end;

   families := 0;
   if creditsCW then
      begin
      Inc(families);
      end;
   if creditsSSB or creditsFM then
      begin
      Inc(families);
      end;
   if creditsRTTY or creditsOtherDigital then
      begin
      Inc(families);
      end;

   if families <> 1 then
      begin
      Exit;
      end;

   if creditsCW then
      begin
      Result := cmCW;
      end
   else if creditsSSB then
      begin
      Result := cmSSB;
      end
   else if creditsFM then
      begin
      Result := cmFM;
      end
   else if creditsRTTY and (not creditsOtherDigital) then
      begin
      Result := cmRTTY;
      end
   else if creditsOtherDigital and (not creditsRTTY) then
      begin
      Result := cmDIGITAL;
      end;
end;

(* THE MODE A CONTEST GOT BY DERIVATION. A contest that already OVERRIDES
  DefaultCategoryMode (the RTTY and FT contests that stated theirs on
  2026-12-14) answers its own statement, as the dump wrote it before; every
  other contest raises at the base now, so it gets the derivation. *)
function SeedCategoryMode(aContest: TContestBase): tCategoryMode;
begin
   try
      Result := aContest.DefaultCategoryMode;
   except
      on EContestNotStated do
         begin
         Result := DerivedCategoryMode(aContest);
         end;
   end;
end;

procedure TLogColumnsDumpTests.Test_DumpEveryContestsDerivedLogColumns;
var
   contests: TContestIdentityList;
   k: integer;
   s: TDumpStation;
   obj: TContestBase;
   sets: TColumnSetsByStation;
   lines: TStringList;
   path: string;
begin
   BeginTest('Test_DumpEveryContestsDerivedLogColumns');
   contests := ContestsToWalk;
   path := ExtractFilePath(ParamStr(0)) + DUMP_FILE_NAME;

   lines := TStringList.Create;
   try
      lines.Add('# The log grid columns and CATEGORY-MODE each contest got by DERIVATION');
      lines.Add('# (the reference in uTestLogColumnsDump) -- the seed of');
      lines.Add('# fixtures/log-columns-stated.txt. Generated by the unit tests; do not edit.');
      lines.Add('# QTC is never listed: it follows the operator''s QTC ENABLE.');
      lines.Add(AnsiString(NO_CONTEST_LABEL + ': ' + ColumnSetText(LOG_COLUMNS_ALWAYS_SHOWN)));

      for k := 0 to High(contests) do
         begin
         for s := Low(TDumpStation) to High(TDumpStation) do
            begin
            obj := NewContestLike(contests[k], DumpStation(s, HandleOf(contests[k])));
            try
               sets[s] := DerivedLogColumns(obj);
            finally
               obj.Free;
               end;
            end;
         AddContestPinLines(lines, ContestId(HandleOf(contests[k])), sets,
                            SeedCategoryMode(contests[k]));
         end;

      if FileExists(path) then
         begin
         DeleteFile(path);
         end;
      lines.SaveToFile(AnsiString(path));
   finally
      lines.Free;
      end;

   CheckTrue(Length(contests) > 0, 'the walk reached the registered contests');
   CheckTrue(FileExists(path), DUMP_FILE_NAME + ' was written beside the test exe');
end;

procedure TLogColumnsDumpTests.RunAllTests;
begin
   Test_DumpEveryContestsDerivedLogColumns;
end;

end.
