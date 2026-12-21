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

(* THE UBA DX CONTEST, CW AND SSB -- added 2026-12-20, when both classes were
  brought to the sponsor's 2027 rules, docs/ContestRules/UBA/UBA-DX-Rules.txt.
  Each test quotes the rule it holds, and every one runs over BOTH classes:
  each is its own copy, so a rule changed in one must fail here.

  WHAT IS PINNED
    * the bands and the mode;
    * the points, for a Belgian and for any other entrant, Mount Athos
      (CTY.DAT's 'SV/a') among them;
    * the country list and the Russia and Belarus ids, against the shipped
      CTY.DAT, whose spelling is what the classes are handed;
    * who earns which kind of multiplier: a UBA section only from a Belgian
      station, never XXX, for every entrant;
    * Russia and Belarus: no points, no multiplier, an X-QSO, never listed;
    * the start dates;
    * through the REAL engine with uba.dom loaded: a Belgian entrant's
      sections once per band, XXX taken, a DX station with no section taken,
      an unknown section refused. *)
unit uTestContestUBA;

{$I ..\..\src\tr4w.inc}

interface

uses
   VC,
   uTR4WTestFramework;

type
   TContestUBATests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_UBABandsAndMode;
      procedure Test_UBAPoints;
      procedure Test_UBACountriesAreCtyDatIds;
      procedure Test_UBAMultiplierKinds;
      procedure Test_UBARussiaAndBelarusEarnNothing;
      procedure Test_UBASchedule;
      procedure Test_UBARealEngineBelgianEntrant;
      procedure Test_UBARealEngineOtherEntrant;
   private
      (* The two entrants' bodies, run by InUBASession. *)
      procedure EnterAsBelgian(aContest: ContestType);
      procedure EnterAsOther(aContest: ContestType);
   end;

implementation

uses
   Classes,
   SysUtils,
   DateUtils,
   uSettingsModel,
   uCallSignRoutines,
   uMults,
   uCTYDAT,
   uContestBase,
   uContestFactory,
   uContestRegistry,
   uContestSchedule,
   uTestContestObjects,
   LogDupe,
   LogDom,
   LogEdit,
   LogWind,
   LogStuff,
   PostUnit,
   MainUnit,
   (* SetUpSession, RestoreSession, LoadCountryFile -- the engine entry
      harness. LAST, so its names win. Its Enter is CW on 20 m; the tests
      here enter through their own. *)
   uTestEngineEntry;

const
   UBA_CONTESTS: array[0..1] of ContestType = (UBACW, UBASSB);

   (* Every CTY.DAT country of the Russian Federation, and Belarus. *)
   NO_CREDIT_COUNTRIES: array[0..4] of string = ('UA', 'UA2', 'UA9', 'R1FJ', 'EU');

(* ---------------------------------------------------------------------------
   HELPERS
   --------------------------------------------------------------------------- *)

(* The mode the running is held in. *)
function ModeOf(aContest: ContestType): ModeType;
begin
   if aContest = UBASSB then
      begin
      Result := Phone;
      end
   else
      begin
      Result := CW;
      end;
end;

function Who(aContest: ContestType): string;
begin
   if aContest = UBASSB then
      begin
      Result := 'SSB: ';
      end
   else
      begin
      Result := 'CW: ';
      end;
end;

(* The contest at an entrant in aMyCountry. The caller frees it. *)
function MakeUBA(aContest: ContestType; const aMyCountry: string): TContestBase;
var
   station: TStationContext;
begin
   station := NoStation;
   station.MyCountry := aMyCountry;
   Result := ContestClassFor(ContestHandleOf(aContest)).Create(ContestHandleOf(aContest));
   Result.SetStation(station);
end;

(* A logged QSO on aBand in the running's mode, with a station in aCountry
   that sent aQTH ('' for none). *)
function UBAQso(aContest: ContestType; aBand: BandType; const aCountry: string;
                const aQTH: string): ContestExchange;
begin
   Result := Default(ContestExchange);
   Result.ceRecordKind := rkQSO;
   Result.Callsign := 'X1TEST';
   Result.Band := aBand;
   Result.Mode := ModeOf(aContest);
   Result.QTH.CountryID := ShortString(aCountry);
   Result.QTH.Prefix := ShortString(aCountry + '1');
   Result.QTHString := ShortString(aQTH);
   Result.DomesticQTH := ShortString(aQTH);
   Result.DomMultQTH := ShortString(aQTH);
end;

function PointsFor(aContest: ContestType; const aMyCountry: string; aBand: BandType;
                   const aCountry: string): integer;
var
   contestObject: TContestBase;
   qso: ContestExchange;
begin
   contestObject := MakeUBA(aContest, aMyCountry);
   try
      qso := UBAQso(aContest, aBand, aCountry, '');
      qso.QSOPoints := 99;
      contestObject.ScoreQSO(qso);
      Result := qso.QSOPoints;
   finally
      contestObject.Free;
   end;
end;

(* The kinds aQso earns, with the DX and prefix keys filled from the class as
   the engine fills them. *)
function KindsFor(aContestObject: TContestBase; const aQso: ContestExchange): TMultiplierKinds;
var
   qso: ContestExchange;
   dxKey: DXMultiplierString;
   prefixKey: PrefixMultiplierString;
begin
   qso := aQso;
   if ContestDXMultiplierKey(aContestObject, qso, dxKey) then
      begin
      qso.DXQTH := dxKey;
      end;
   if ContestPrefixMultiplierKey(aContestObject, qso, prefixKey) then
      begin
      qso.Prefix := prefixKey;
      end;
   Result := MultiplierKindsCredited(aContestObject, qso);
end;

(* The primary id CTY.DAT gives the country named aName, '' when it lists no
   such country. A CTY.DAT header line is eight colon-separated fields, the
   name first and the id last. *)
function CtyDatId(aLines: TStringList; const aName: string): string;
var
   i: integer;
   fields: TStringList;
begin
   Result := '';
   fields := TStringList.Create;
   try
      fields.StrictDelimiter := True;
      fields.Delimiter := ':';
      for i := 0 to aLines.Count - 1 do
         begin
         if Pos(aName + ':', aLines[i]) = 1 then
            begin
            fields.DelimitedText := aLines[i];
            if fields.Count >= 8 then
               begin
               Result := Trim(fields[7]);
               end;
            Exit;
            end;
         end;
   finally
      fields.Free;
   end;
end;

(* ONE EXCHANGE, AS AN OPERATOR ENTERS IT, in the running's mode. *)
function EnterUBA(aContest: ContestType; const aCall: string; const aExch: string;
                  aBand: BandType; var aRX: ContestExchange): boolean;
begin
   aRX := Default(ContestExchange);
   ActiveMode := ModeOf(aContest);
   CallWindowString := CallString(aCall);
   ExchangeErrorMessage := '';
   Result := ParametersOkay(CallString(aCall), Str40(aExch), aBand, ModeOf(aContest),
                            14025000, aRX);
   aRX.ceRecordKind := rkQSO;
   aRX.ceContest := Contest;
end;

(* THE SAME, THEN MARKED ON THE SHEETS as LogContact and the loader do. *)
function LogUBA(aContest: ContestType; const aCall: string; const aExch: string;
                aBand: BandType; var aRX: ContestExchange): boolean;
begin
   Result := EnterUBA(aContest, aCall, aExch, aBand, aRX);
   if Result then
      begin
      Sheet.SetMultFlags(aRX);
      Sheet.AddQSOToSheets(@aRX, False);
      AddQSOToDupeSheets(aRX, False);
      end;
end;

(* ---------------------------------------------------------------------------
   BANDS, MODE, POINTS
   --------------------------------------------------------------------------- *)

(* Section 4: "Bands to be used: 80, 40, 20, 15 and 10 meters." Section 2:
   one weekend is CW, the other SSB. *)
procedure TContestUBATests.Test_UBABandsAndMode;
var
   i: integer;
   b: BandType;
   m: ModeType;
   identity: TContestBase;
   expected: boolean;
begin
   BeginTest('Test_UBABandsAndMode');
   for i := Low(UBA_CONTESTS) to High(UBA_CONTESTS) do
      begin
      identity := ContestIdentity(UBA_CONTESTS[i]);
      for b := Low(BandType) to High(BandType) do
         begin
         expected := b in [Band80, Band40, Band20, Band15, Band10];
         CheckTrue(identity.UsesBand(b) = expected,
                   Who(UBA_CONTESTS[i]) + 'band ' + IntToStr(Ord(b)) +
                   ' credited exactly when one of the five');
         end;
      for m := Low(ModeType) to High(ModeType) do
         begin
         CheckTrue(identity.UsesMode(m, eNoMode) = (m = ModeOf(UBA_CONTESTS[i])),
                   Who(UBA_CONTESTS[i]) + 'mode ' + IntToStr(Ord(m)) +
                   ' credited exactly when the running''s own');
         end;
      CheckEquals(0, PointsFor(UBA_CONTESTS[i], 'DL', Band160, 'ON'),
                  Who(UBA_CONTESTS[i]) + 'no points on 160 m');
      CheckEquals(0, PointsFor(UBA_CONTESTS[i], 'ON', Band30, 'K'),
                  Who(UBA_CONTESTS[i]) + 'no points on 30 m, a Belgian entrant');
      end;
end;

(* Section 6. A Belgian station: 1 point for a Belgian station, 2 for another
   EU station, 3 for the rest. Everyone else: 10 for a Belgian station, 3 for
   an EU station, 1 for the rest. *)
procedure TContestUBATests.Test_UBAPoints;
var
   i: integer;
   c: ContestType;
begin
   BeginTest('Test_UBAPoints');
   for i := Low(UBA_CONTESTS) to High(UBA_CONTESTS) do
      begin
      c := UBA_CONTESTS[i];
      CheckEquals(1, PointsFor(c, 'ON', Band20, 'ON'),   Who(c) + 'ON works ON');
      CheckEquals(2, PointsFor(c, 'ON', Band20, 'DL'),   Who(c) + 'ON works Germany');
      CheckEquals(3, PointsFor(c, 'ON', Band20, 'G'),    Who(c) + 'ON works England, not EU');
      CheckEquals(3, PointsFor(c, 'ON', Band20, 'K'),    Who(c) + 'ON works the USA');
      CheckEquals(2, PointsFor(c, 'ON', Band20, 'SV/a'), Who(c) + 'ON works Mount Athos, EU');

      CheckEquals(10, PointsFor(c, 'DL', Band20, 'ON'),  Who(c) + 'DL works ON');
      CheckEquals(3, PointsFor(c, 'DL', Band20, 'DL'),   Who(c) + 'DL works Germany');
      CheckEquals(3, PointsFor(c, 'K', Band20, 'SV/a'),  Who(c) + 'K works Mount Athos, EU');
      CheckEquals(1, PointsFor(c, 'DL', Band20, 'G'),    Who(c) + 'DL works England, not EU');
      CheckEquals(1, PointsFor(c, 'K', Band20, 'K'),     Who(c) + 'K works the USA');
      end;
end;

(* THE IDS ARE CTY.DAT'S -- UBACountry held 'SV/A' where the file says 'SV/a',
   so Mount Athos was never an EU country, and an 'SY' the file has never
   had. The names are read from the shipped file, so a country whose id a
   later file changes fails here. *)
procedure TContestUBATests.Test_UBACountriesAreCtyDatIds;
const
   EU_COUNTRIES: array[0..42] of string = (
      '5B', '9A', '9H', 'CT', 'CT3', 'CU', 'DL', 'EA', 'EA6', 'EA8', 'EI', 'ES',
      'F', 'FG', 'FM', 'FR', 'FY', 'HA', 'I', 'IS', 'LX', 'LY', 'LZ', 'OE', 'OH',
      'OH0', 'OJ0', 'OK', 'OM', 'OZ', 'PA', 'S5', 'SM', 'SP', 'SV', 'SV/A', 'SV5',
      'SV9', 'TK', 'YL', 'YO', 'SV/a', 'sv/a');
   RUSSIA_AND_BELARUS: array[0..4] of string = (
      'European Russia', 'Kaliningrad', 'Asiatic Russia', 'Franz Josef Land', 'Belarus');
var
   i: integer;
   path: string;
   lines: TStringList;
   id: string;
begin
   BeginTest('Test_UBACountriesAreCtyDatIds');
   for i := Low(EU_COUNTRIES) to High(EU_COUNTRIES) do
      begin
      CheckTrue(UBACountry(EU_COUNTRIES[i]), EU_COUNTRIES[i] + ' is an EU country of section 7');
      end;
   CheckFalse(UBACountry('ON'), 'Belgium is not on its own list');
   CheckFalse(UBACountry('SY'), 'SY is not on the list');
   CheckFalse(UBACountry(''), 'an unknown country is not on the list');

   path := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
           PathDelim + 'target' + PathDelim + 'cty.dat';
   lines := TStringList.Create;
   try
      lines.LoadFromFile(path);
      id := CtyDatId(lines, 'Mount Athos');
      CheckTrue(id <> '', 'cty.dat lists Mount Athos');
      CheckTrue(UBACountry(id), 'Mount Athos, as cty.dat spells it (' + id + '), is an EU country');
      for i := Low(RUSSIA_AND_BELARUS) to High(RUSSIA_AND_BELARUS) do
         begin
         id := CtyDatId(lines, RUSSIA_AND_BELARUS[i]);
         CheckTrue(id <> '', 'cty.dat lists ' + RUSSIA_AND_BELARUS[i]);
         CheckTrue(RussiaOrBelarusCountry(id),
                   RUSSIA_AND_BELARUS[i] + ' (' + id + ') is Russia or Belarus');
         CheckFalse(UBACountry(id), RUSSIA_AND_BELARUS[i] + ' is no EU country');
         end;
   finally
      lines.Free;
   end;
end;

(* ---------------------------------------------------------------------------
   MULTIPLIERS
   --------------------------------------------------------------------------- *)

(* Section 7, once on each band. A Belgian station: "All DXCC countries" and
   "All UBA sections". Everyone else: "All UBA sections", the Belgian prefixes
   and the EU countries. "XXX used by non-UBA members does NOT count as a
   multiplier"; section 5: only a station in Belgium sends a section. *)
procedure TContestUBATests.Test_UBAMultiplierKinds;
var
   i: integer;
   c: ContestType;
   belgian: TContestBase;
   other: TContestBase;
   qso: ContestExchange;
begin
   BeginTest('Test_UBAMultiplierKinds');
   for i := Low(UBA_CONTESTS) to High(UBA_CONTESTS) do
      begin
      c := UBA_CONTESTS[i];
      CheckTrue(ContestIdentity(c).MultByBand, Who(c) + 'multipliers count once on each band');
      belgian := MakeUBA(c, 'ON');
      other := MakeUBA(c, 'DL');
      try
         CheckTrue(ContestHasDomesticMultiplier(belgian), Who(c) + 'a Belgian entrant counts sections');
         CheckTrue(ContestHasDomesticMultiplier(other), Who(c) + 'any other entrant counts sections');

         qso := UBAQso(c, Band20, 'ON', 'ACC');
         CheckTrue(KindsFor(belgian, qso) = [rmDomestic, rmDX],
                   Who(c) + 'ON works ON/ACC: the section and Belgium');
         CheckTrue(KindsFor(other, qso) = [rmDomestic, rmPrefix],
                   Who(c) + 'DL works ON/ACC: the section and the prefix');

         qso := UBAQso(c, Band20, 'ON', 'XXX');
         CheckTrue(KindsFor(belgian, qso) = [rmDX], Who(c) + 'ON works ON/XXX: no section');
         CheckTrue(KindsFor(other, qso) = [rmPrefix], Who(c) + 'DL works ON/XXX: no section');
         qso := UBAQso(c, Band20, 'ON', 'xxx');
         CheckTrue(KindsFor(belgian, qso) = [rmDX], Who(c) + 'nor xxx, as an import may keep it');

         (* A STATION OUTSIDE BELGIUM HAS NO SECTION, whatever its QTH says. *)
         qso := UBAQso(c, Band20, 'K', 'CT');
         CheckTrue(KindsFor(belgian, qso) = [rmDX], Who(c) + 'ON works K/CT: the USA only');
         CheckTrue(KindsFor(other, qso) = [], Who(c) + 'DL works K/CT: nothing');
         qso := UBAQso(c, Band20, 'F', 'ACC');
         CheckTrue(KindsFor(belgian, qso) = [rmDX], Who(c) + 'ON works F/ACC: France only');
         CheckTrue(KindsFor(other, qso) = [rmDX], Who(c) + 'DL works F/ACC: France only');

         qso := UBAQso(c, Band20, 'SV/a', '');
         CheckTrue(KindsFor(belgian, qso) = [rmDX], Who(c) + 'ON works Mount Athos: a country');
         CheckTrue(KindsFor(other, qso) = [rmDX], Who(c) + 'DL works Mount Athos: an EU country');

         qso := UBAQso(c, Band160, 'ON', 'ACC');
         CheckTrue(KindsFor(belgian, qso) = [], Who(c) + 'nothing on 160 m, a Belgian entrant');
         CheckTrue(KindsFor(other, qso) = [], Who(c) + 'nothing on 160 m');
      finally
         other.Free;
         belgian.Free;
      end;
      end;
end;

(* "QSOs with the Russian Federation and Belarus therefore count for 0 QSO
   points and 0 points for multipliers" -- for every entrant. As in the SAC,
   the QSO is logged and judged an X-QSO. *)
procedure TContestUBATests.Test_UBARussiaAndBelarusEarnNothing;
const
   ENTRANTS: array[0..2] of string = ('ON', 'DL', 'K');
var
   i: integer;
   e: integer;
   k: integer;
   c: ContestType;
   contestObject: TContestBase;
   qso: ContestExchange;
   key: DXMultiplierString;
   what: string;
begin
   BeginTest('Test_UBARussiaAndBelarusEarnNothing');
   for i := Low(UBA_CONTESTS) to High(UBA_CONTESTS) do
      begin
      c := UBA_CONTESTS[i];
      for e := Low(ENTRANTS) to High(ENTRANTS) do
         begin
         contestObject := MakeUBA(c, ENTRANTS[e]);
         try
            for k := Low(NO_CREDIT_COUNTRIES) to High(NO_CREDIT_COUNTRIES) do
               begin
               what := Who(c) + ENTRANTS[e] + ' works ' + NO_CREDIT_COUNTRIES[k] + ': ';
               qso := UBAQso(c, Band20, NO_CREDIT_COUNTRIES[k], 'ACC');
               (* A key a stored row may still carry earns nothing either. *)
               qso.DXQTH := DXMultiplierString(NO_CREDIT_COUNTRIES[k]);
               CheckEquals(0, PointsFor(c, ENTRANTS[e], Band20, NO_CREDIT_COUNTRIES[k]),
                           what + 'no points');
               CheckTrue(KindsFor(contestObject, qso) = [], what + 'no multiplier of any kind');
               CheckTrue(QSOIsXQSO(contestObject, qso), what + 'an X-QSO');
               CheckFalse(ContestDXMultiplierKey(contestObject, qso, key), what + 'no key to hint');
               CheckFalse(ContestListsRemainingDXCountry(contestObject,
                             DXMultiplierString(NO_CREDIT_COUNTRIES[k]), Europe),
                          what + 'not on the remaining list');
               end;
            qso := UBAQso(c, Band20, 'UR', '');
            CheckFalse(QSOIsXQSO(contestObject, qso),
                       Who(c) + ENTRANTS[e] + ' works Ukraine: an ordinary QSO');
         finally
            contestObject.Free;
         end;
         end;
      end;
end;

(* ---------------------------------------------------------------------------
   SCHEDULE
   --------------------------------------------------------------------------- *)

(* Section 2: SSB on the last Saturday of January, CW on the last Saturday of
   February, 13:00 UTC to 13:00 UTC. February 2048 has five Saturdays, so the
   fourth is not the last. *)
procedure TContestUBATests.Test_UBASchedule;

   procedure CheckStart(aContest: ContestType; aYear, aMonth, aDay: Word);
   var
      schedule: TContestSchedule;
      parseError: string;
      startUTC: TDateTime;
      endUTC: TDateTime;
      expected: TDateTime;
   begin
      expected := EncodeDateTime(aYear, aMonth, aDay, 13, 0, 0, 0);
      CheckTrue(TryParseContestSchedule(ContestIdentity(aContest).Schedule, schedule, parseError),
                Who(aContest) + 'the schedule parses: ' + parseError);
      CheckEquals(1, Length(schedule.Clauses), Who(aContest) + 'one period');
      if Length(schedule.Clauses) <> 1 then
         begin
         Exit;
         end;
      CheckTrue(TryNextSchedulePeriod(schedule.Clauses[0], EncodeDateTime(aYear, 1, 1, 0, 0, 0, 0),
                                      startUTC, endUTC),
                Who(aContest) + 'a period in ' + IntToStr(aYear));
      CheckEquals(FormatDateTime('yyyy-mm-dd hh:nn', expected),
                  FormatDateTime('yyyy-mm-dd hh:nn', startUTC),
                  Who(aContest) + 'the start in ' + IntToStr(aYear));
      CheckEquals(FormatDateTime('yyyy-mm-dd hh:nn', IncHour(expected, 24)),
                  FormatDateTime('yyyy-mm-dd hh:nn', endUTC),
                  Who(aContest) + 'twenty-four hours in ' + IntToStr(aYear));
   end;

begin
   BeginTest('Test_UBASchedule');
   CheckStart(UBASSB, 2027, 1, 30);
   CheckStart(UBACW, 2027, 2, 27);
   CheckStart(UBACW, 2048, 2, 29);
end;

(* ---------------------------------------------------------------------------
   THROUGH THE REAL ENGINE
   --------------------------------------------------------------------------- *)

type
   TEntrantTest = procedure(aContest: ContestType) of object;

(* aBody in a session of aContest for an entrant in aMyCountry: uba.dom in
   the table, the contest's own once-per-band settings, an empty multiplier
   sheet. The UBA states no domestic country. *)
procedure InUBASession(aContest: ContestType; const aMyCountry: string; aBody: TEntrantTest);
var
   identity: TContestBase;
   savedQsoByBand: boolean;
   savedQsoByMode: boolean;
   savedMultByBand: boolean;
   savedMultByMode: boolean;
begin
   savedQsoByBand := Settings.Qso.ByBand;
   savedQsoByMode := Settings.Qso.ByMode;
   savedMultByBand := Settings.Mult.ByBand;
   savedMultByMode := Settings.Mult.ByMode;
   SetUpSession(aContest, [], 'uba.dom');
   try
      Settings.My.DeriveCountry(aMyCountry);
      ReleaseActiveContest;
      identity := ContestIdentity(aContest);
      Settings.Qso.ByBand := identity.QSOByBand;
      Settings.Qso.ByMode := identity.QSOByMode;
      Settings.Mult.ByBand := identity.MultByBand;
      Settings.Mult.ByMode := identity.MultByMode;
      mo.ClearAllMults;
      aBody(aContest);
   finally
      mo.ClearAllMults;
      Settings.Mult.ByMode := savedMultByMode;
      Settings.Mult.ByBand := savedMultByBand;
      Settings.Qso.ByMode := savedQsoByMode;
      Settings.Qso.ByBand := savedQsoByBand;
      RestoreSession;
   end;
end;

(* A BELGIAN ENTRANT. Until 2026-12-20 he counted no section, and any text
   was taken for one. *)
procedure TContestUBATests.EnterAsBelgian(aContest: ContestType);
var
   rx: ContestExchange;
   w: string;
begin
   w := Who(aContest) + 'ON entrant, ';
   CheckTrue(LogUBA(aContest, 'ON4ABC', '001 ACC', Band20, rx),
             w + '001 ACC is taken: ' + string(ExchangeErrorMessage));
   CheckEquals('ON', string(rx.QTH.CountryID), w + 'ON4ABC is in Belgium');
   CheckEquals(1, Integer(rx.QSOPoints), w + 'ON4ABC: one point');
   CheckTrue(rx.DomesticMult, w + 'ACC is a new section');
   CheckTrue(rx.DXMult, w + 'Belgium is a new country');

   CheckTrue(LogUBA(aContest, 'ON4DEF', '002 ACC', Band20, rx), w + 'ACC again is taken');
   CheckFalse(rx.DomesticMult, w + 'ACC again on 20 m is not new');
   CheckFalse(rx.DXMult, w + 'nor is Belgium');

   CheckTrue(LogUBA(aContest, 'ON4GHI', '003 TLS', Band20, rx), w + 'TLS is taken');
   CheckTrue(rx.DomesticMult, w + 'TLS is another section');

   CheckTrue(LogUBA(aContest, 'ON4ABC', '004 ACC', Band40, rx), w + 'ACC on 40 m is taken');
   CheckTrue(rx.DomesticMult, w + 'ACC on 40 m is new: once on each band');

   CheckTrue(LogUBA(aContest, 'ON5XYZ', '005 XXX', Band15, rx),
             w + 'XXX is taken: ' + string(ExchangeErrorMessage));
   CheckFalse(rx.DomesticMult, w + 'XXX is no section');
   CheckTrue(rx.DXMult, w + 'but Belgium is new on 15 m');
   CheckEquals(1, Integer(rx.QSOPoints), w + 'and the QSO scores');

   (* A STATION OUTSIDE BELGIUM SENDS REPORT AND NUMBER ALONE. *)
   CheckTrue(LogUBA(aContest, 'DL1ABC', '012', Band20, rx),
             w + 'a number alone is taken: ' + string(ExchangeErrorMessage));
   CheckEquals(2, Integer(rx.QSOPoints), w + 'Germany: two points');
   CheckTrue(rx.DXMult, w + 'Germany is a new country');
   CheckFalse(rx.DomesticMult, w + 'and no section');

   CheckFalse(EnterUBA(aContest, 'ON4ABC', '006 ZZQ', Band20, rx),
              w + 'an unknown section is refused');

   (* LOGGED, AND EARNS NOTHING. *)
   CheckTrue(EnterUBA(aContest, 'UA3ABC', '007', Band20, rx),
             w + 'a Russian station is taken: ' + string(ExchangeErrorMessage));
   Sheet.SetMultFlags(rx);
   CheckEquals(0, Integer(rx.QSOPoints), w + 'Russia: no points');
   CheckFalse(rx.DXMult or rx.DomesticMult or rx.PrefixMult or rx.ZoneMult,
              w + 'Russia: no multiplier');
end;

(* AN ENTRANT OUTSIDE BELGIUM. *)
procedure TContestUBATests.EnterAsOther(aContest: ContestType);
var
   rx: ContestExchange;
   w: string;
begin
   w := Who(aContest) + 'DL entrant, ';
   CheckTrue(LogUBA(aContest, 'ON4ABC', '001 ACC', Band20, rx),
             w + '001 ACC is taken: ' + string(ExchangeErrorMessage));
   CheckEquals(10, Integer(rx.QSOPoints), w + 'ON4ABC: ten points');
   CheckTrue(rx.DomesticMult, w + 'ACC is a new section');
   CheckTrue(rx.PrefixMult, w + 'and ON4 a new prefix');
   CheckFalse(rx.DXMult, w + 'Belgium is no EU country multiplier');

   (* A REAL SECTION TYPED AGAINST A STATION OUTSIDE BELGIUM is no
      multiplier. *)
   CheckTrue(LogUBA(aContest, 'F5ABC', '002 TLS', Band20, rx),
             w + 'F5ABC 002 TLS is taken: ' + string(ExchangeErrorMessage));
   CheckFalse(rx.DomesticMult, w + 'a section from France is none');
   CheckTrue(rx.DXMult, w + 'France is an EU country');

   CheckTrue(LogUBA(aContest, 'ON4DEF', '003 TLS', Band20, rx), w + 'ON4DEF 003 TLS is taken');
   CheckTrue(rx.DomesticMult, w + 'TLS from Belgium is still new');
end;

procedure TContestUBATests.Test_UBARealEngineBelgianEntrant;
var
   i: integer;
begin
   BeginTest('Test_UBARealEngineBelgianEntrant');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   for i := Low(UBA_CONTESTS) to High(UBA_CONTESTS) do
      begin
      InUBASession(UBA_CONTESTS[i], 'ON', EnterAsBelgian);
      end;
end;

procedure TContestUBATests.Test_UBARealEngineOtherEntrant;
var
   i: integer;
begin
   BeginTest('Test_UBARealEngineOtherEntrant');
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   for i := Low(UBA_CONTESTS) to High(UBA_CONTESTS) do
      begin
      InUBASession(UBA_CONTESTS[i], 'DL', EnterAsOther);
      end;
end;

procedure TContestUBATests.RunAllTests;
begin
   Test_UBABandsAndMode;
   Test_UBAPoints;
   Test_UBACountriesAreCtyDatIds;
   Test_UBAMultiplierKinds;
   Test_UBARussiaAndBelarusEarnNothing;
   Test_UBASchedule;
   Test_UBARealEngineBelgianEntrant;
   Test_UBARealEngineOtherEntrant;
end;

end.
