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

(* THE CROATIAN DX CONTEST THROUGH THE REAL ENGINE -- NY4I, 2026-12-15.

  Sponsor: docs/ContestRules/9ADX-rules.txt (DXLog's 9ADX.txt agrees).
  International stations send RS(T) and their ITU zone; Croatian stations
  send RS(T) and a county abbreviation (croat.dom). The zone multiplier is
  the ITU zone.

  WHAT IS PINNED HERE, through MainUnit.ParametersOkay with croat.dom loaded
  and the shipped cty.dat, then the multiplier sheet as LogContact feeds it:

   * the contest's CTY zone mode is ITU, and a US call resolves to its ITU
     zone (N4AF: 8, where the CQ zone is 5);
   * 9A1AA "599 ZG" takes the county, leaves the zone blank (DUMMYZONE) and
     earns no zone multiplier -- it earns the county multiplier;
   * N4AF "599 8" takes ITU zone 8 and earns the zone multiplier;
   * the country is a multiplier for an entrant OUTSIDE 9A, per band and
     mode, on the DXCC and WAE lists: Sicily, "*IT9", is not Italy, "I", and its
     ADIF DXCC is still Italy's 248 (2026-12-20).

  AND ON THE CLASS (2026-12-20, the sponsor's rules): the points table for an
  entrant in 9A, Europe and North America on all six bands, the 2 night
  points at both edges of the window, and the bands and modes. *)
unit uTestContestCroatian;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestCroatianTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_RealEngineZonesAreITUAndA9AStationSendsNone;
      procedure Test_OnlyTheCroatianWithholdsAZoneFromACountry;
      procedure Test_InitialExchangeOffersNoZoneForA9ACall;
      procedure Test_PointsAreTheSponsorsTable;
      procedure Test_NightAddsTwoForEveryEntrant;
      procedure Test_BandsAndModes;
   end;

implementation

uses
   SysUtils,
   Classes,
   VC,
   uSettingsModel,
   (* ADIFWorkedStationDXCC. *)
   uADIF,
   uMults,
   uCallsigns,
   uCTYDAT,
   uContestBase,
   uContestFactory,
   uContestRegistry,
   uTestContestObjects,
   (* ContestsToWalk -- the registry walk. *)
   uTestRegisteredContests,
   uContestCroatian,
   uInitialExchangeSource,
   FCONTEST,
   (* DomesticCountries. *)
   ZoneCont,
   LogDupe,
   LogDom,
   LogEdit,
   LogWind,
   LogStuff,
   PostUnit,
   MainUnit;

procedure TContestCroatianTests.Test_RealEngineZonesAreITUAndA9AStationSendsNone;
var
   savedContest: TContestHandle;
   savedTable: TDomQTHTable;
   savedMyCountry: string;
   savedDomesticFilename: string;
   savedZoneMode: ZoneModeType;
   savedCountryMode: CountryModeType;
   savedMultByBand: boolean;
   savedMultByMode: boolean;
   savedActiveMode: ModeType;
   savedCallWindow: CallString;
   savedList: TCallsignsList;
   savedQualified: TQualifiedDupeSheet;
   ctyPath: string;
   rx: ContestExchange;
   accepted: boolean;
   savedCountDomestic: boolean;
   (* DomesticCountries -- the engine's domestic-country list. *)
   savedCountries: TStringList;
   i: integer;

   function Enter(const aCall: string; const aExch: string;
                  aBand: BandType; aMode: ModeType; aFrequency: integer;
                  var aRX: ContestExchange): boolean;
   begin
      aRX := Default(ContestExchange);
      ActiveMode := aMode;
      CallWindowString := CallString(aCall);
      ExchangeErrorMessage := '';
      Result := ParametersOkay(CallString(aCall), Str40(aExch), aBand, aMode,
                               aFrequency, aRX);
      aRX.ceRecordKind := rkQSO;
      aRX.ceContest := Contest;
      if Result then
         begin
         Sheet.SetMultFlags(aRX);
         Sheet.AddQSOToSheets(@aRX, False);
         AddQSOToDupeSheets(aRX, False);
         end;
   end;

begin
   BeginTest('Test_RealEngineZonesAreITUAndA9AStationSendsNone');
   ctyPath := ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
              PathDelim + 'target' + PathDelim + 'cty.dat';
   CheckTrue(ctyLoadInCountryFile(ctyPath, False, False, True), 'cty.dat loads');

   savedContest := Contest;
   savedTable := DomQTHTable;
   savedMyCountry := Settings.My.Country;
   savedDomesticFilename := Settings.Contest.DomesticFilename;
   savedZoneMode := CTY.ctyZoneMode;
   savedCountryMode := CTY.ctyCountryMode;
   savedMultByBand := Settings.Mult.ByBand;
   savedMultByMode := Settings.Mult.ByMode;
   savedActiveMode := ActiveMode;
   savedCallWindow := CallWindowString;
   savedList := CallsignsList;
   savedQualified := QualifiedDupes;
   savedCountDomestic := Settings.Contest.CountDomesticCountries;
   savedCountries := TStringList.Create;
   for i := 0 to DomesticCountries.Count - 1 do
      begin
      savedCountries.Add(DomesticCountries.IDs[i]);
      end;
   DomQTHTable := TDomQTHTable.Create;
   CallsignsList := TCallsignsList.Create;
   QualifiedDupes := TQualifiedDupeSheet.Create;
   try
      Settings.My.DeriveCountry('K');
      Settings.Contest.DomesticFilename := 'croat.dom';
      CheckTrue(DomQTHTable.LoadInDomQTHFile(ShippedDomDir + 'croat.dom'),
                'croat.dom loads');

      Contest := ContestHandleOf(CROATIAN);
      ReleaseActiveContest;
      (* WHAT THE CONTEST'S SET-UP TAKES FROM THE CLASS: the CTY zone mode, the
         CTY country list and the multiplier scope. *)
      CheckEquals(Ord(CQCountryMode), Ord(ContestIdentity(CROATIAN).CountryMode),
                  'CROATIAN counts the DXCC and WAE lists');
      ctySetCountryMode(ContestIdentity(CROATIAN).CountryMode);
      CheckEquals(Ord(ITUZoneMode), Ord(ContestIdentity(CROATIAN).ZoneMode),
                  'CROATIAN looks zones up in ITU zone mode');
      CTY.ctyZoneMode := ContestIdentity(CROATIAN).ZoneMode;
      Settings.Mult.ByBand := ContestIdentity(CROATIAN).MultByBand;
      Settings.Mult.ByMode := ContestIdentity(CROATIAN).MultByMode;
      (* IT STATES NO DOMESTIC COUNTRY, so GetDXQTH withholds none: a list an
         earlier test left would. *)
      Settings.Contest.CountDomesticCountries := ContestIdentity(CROATIAN).CountsDomesticCountries;
      DomesticCountries.Clear;
      DomesticCountries.RecordContestSetUp(False);
      mo.ClearAllMults;

      (* (b) A US CALL IS ITS ITU ZONE: N4AF, CQ 5, ITU 8. *)
      CheckEquals(8, Integer(ctyGetZone('N4AF')),
                  'N4AF is ITU zone 8 under the contest''s zone mode');

      (* (c) A CROATIAN STATION: the county, no zone, no zone multiplier. *)
      accepted := Enter('9A1AA', '599 ZG', Band20, CW, 14030000, rx);
      CheckTrue(accepted, '9A1AA 599 ZG is taken: ' + string(ExchangeErrorMessage));
      CheckEquals('9A', string(rx.QTH.CountryID), '9A1AA is Croatia');
      CheckEquals('ZG', UpperCase(string(rx.DomesticQTH)), 'the county');
      CheckEquals(Integer(DUMMYZONE), Integer(rx.Zone), '9A1AA: the zone is blank');
      CheckFalse(rx.ZoneMult, '9A1AA: no zone multiplier');
      CheckTrue(rx.DomesticMult, '9A1AA: ZG is a new county multiplier');
      CheckEquals('9A', string(rx.DXQTH), '9A1AA: Croatia is a country too');
      CheckTrue(rx.DXMult, '9A1AA: and a new country multiplier');

      (* (d) AN INTERNATIONAL STATION: its ITU zone, a zone multiplier. *)
      accepted := Enter('N4AF', '599 8', Band20, CW, 14030000, rx);
      CheckTrue(accepted, 'N4AF 599 8 is taken: ' + string(ExchangeErrorMessage));
      CheckEquals(8, Integer(rx.Zone), 'N4AF: zone 8');
      CheckTrue(rx.ZoneMult, 'N4AF: zone 8 is a new zone multiplier');
      CheckFalse(rx.DomesticMult, 'N4AF: no county');

      (* (d2) AN ITU ZONE ABOVE 40 IS TAKEN -- the D7 4.140.1 defect (N4AF,
         2026-12-20): KH6, ITU zone 61, was pre-filled and then refused at
         Enter, because the contest counted ITU zones in CQ zone mode. 75 is
         the highest zone the multiplier counts. *)
      accepted := Enter('KH6ABC', '599 61', Band20, CW, 14034000, rx);
      CheckTrue(accepted, 'KH6ABC 599 61 is taken: ' + string(ExchangeErrorMessage));
      CheckEquals(61, Integer(rx.Zone), 'KH6ABC: zone 61');
      CheckTrue(rx.ZoneMult, 'KH6ABC: zone 61 is a new zone multiplier');
      accepted := Enter('VK0ABC', '599 75', Band20, CW, 14035000, rx);
      CheckTrue(accepted, 'VK0ABC 599 75 is taken: ' + string(ExchangeErrorMessage));
      CheckEquals(75, Integer(rx.Zone), 'VK0ABC: zone 75');

      (* (e) COUNTRIES, FOR THIS K ENTRANT -- not only for a 9A one: once per
         band and mode. *)
      accepted := Enter('DL1ABC', '599 28', Band20, CW, 14030000, rx);
      CheckTrue(accepted, 'DL1ABC 599 28 is taken: ' + string(ExchangeErrorMessage));
      CheckEquals('DL', string(rx.DXQTH), 'DL1ABC: the key is Germany');
      CheckTrue(rx.DXMult, 'Germany is new on 20 m CW');
      accepted := Enter('DL2ABC', '599 28', Band20, CW, 14031000, rx);
      CheckTrue(accepted, 'DL2ABC 599 28 is taken: ' + string(ExchangeErrorMessage));
      CheckFalse(rx.DXMult, 'Germany is not earned twice on 20 m CW');
      accepted := Enter('DL2ABC', '59 28', Band20, Phone, 14200000, rx);
      CheckTrue(accepted, 'DL2ABC 59 28 is taken: ' + string(ExchangeErrorMessage));
      CheckTrue(rx.DXMult, 'Germany is new on 20 m SSB: per mode');
      accepted := Enter('DL2ABC', '599 28', Band40, CW, 7030000, rx);
      CheckTrue(accepted, 'DL2ABC on 40 m is taken: ' + string(ExchangeErrorMessage));
      CheckTrue(rx.DXMult, 'Germany is new on 40 m CW: per band');

      (* (f) THE WAE LIST: Sicily is a country of its own beside Italy, and
         its ADIF DXCC is Italy's, 248 -- there is no Sicily in DXCC. *)
      accepted := Enter('I2ABC', '599 28', Band20, CW, 14032000, rx);
      CheckTrue(accepted, 'I2ABC 599 28 is taken: ' + string(ExchangeErrorMessage));
      CheckEquals('I', string(rx.DXQTH), 'I2ABC: the key is Italy');
      CheckTrue(rx.DXMult, 'Italy is new');
      accepted := Enter('IT9ABC', '599 28', Band20, CW, 14033000, rx);
      CheckTrue(accepted, 'IT9ABC 599 28 is taken: ' + string(ExchangeErrorMessage));
      CheckEquals('*IT9', string(rx.DXQTH), 'IT9ABC: the key is Sicily');
      CheckTrue(rx.DXMult, 'Sicily is new after Italy');
      CheckEquals('248', ADIFWorkedStationDXCC(rx), 'IT9ABC: the ADIF DXCC is Italy');
   finally
      DomesticCountries.Clear;
      for i := 0 to savedCountries.Count - 1 do
         begin
         DomesticCountries.Add(CallString(savedCountries[i]));
         end;
      savedCountries.Free;
      Settings.Contest.CountDomesticCountries := savedCountDomestic;
      mo.ClearAllMults;
      QualifiedDupes.Free;
      QualifiedDupes := savedQualified;
      CallsignsList.Free;
      CallsignsList := savedList;
      DomQTHTable.Free;
      DomQTHTable := savedTable;
      CallWindowString := savedCallWindow;
      ActiveMode := savedActiveMode;
      Settings.Mult.ByMode := savedMultByMode;
      Settings.Mult.ByBand := savedMultByBand;
      ctySetCountryMode(savedCountryMode);
      CTY.ctyZoneMode := savedZoneMode;
      Settings.Contest.DomesticFilename := savedDomesticFilename;
      Settings.My.DeriveCountry(savedMyCountry);
      ExchangeErrorMessage := '';
      Contest := savedContest;
      ReleaseActiveContest;
   end;
end;

(* THE BASE'S "EVERY COUNTRY SENDS A ZONE" IS DELIBERATE, AND ONLY THE
   CROATIAN OVERRIDES IT -- the CLAUDE.md code-smell rule for a default:
   every registered contest is walked, and a contest that starts answering
   otherwise fails here by name. *)
procedure TContestCroatianTests.Test_OnlyTheCroatianWithholdsAZoneFromACountry;
var
   contests: TContestIdentityList;
   k: integer;
   isCroatian: boolean;
begin
   BeginTest('Test_OnlyTheCroatianWithholdsAZoneFromACountry');
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      isCroatian := contests[k] is TContestCroatian;
      CheckEquals(BoolToStr(not isCroatian, True),
                  BoolToStr(ContestReceivedExchangeCarriesZoneFrom(contests[k], '9A'), True),
                  ContestWho(contests[k]) + ': a 9A station sends a zone');
      CheckTrue(ContestReceivedExchangeCarriesZoneFrom(contests[k], 'K'),
                ContestWho(contests[k]) + ': a K station sends a zone');
      end;
   CheckTrue(ContestReceivedExchangeCarriesZoneFrom(nil, '9A'),
             'no contest: every station sends a zone');
end;

(* THE INITIAL EXCHANGE -- NY4I's bench, 2026-12-15: 9A4DS pre-filled '28'.
   Through LOGEDIT.InitialExchangeEntry, the session running the contest's
   zone initial exchange as FoundContest leaves it. The Croatian offers
   nothing for 9A4DS and N4AF's ITU zone; CQ WW CW still offers 9A4DS its CQ
   zone. The call history (TRMASTER) may or may not be loaded in the test
   binary; either source gives the same zone for these calls. *)
procedure TContestCroatianTests.Test_InitialExchangeOffersNoZoneForA9ACall;
var
   savedContest: TContestHandle;
   savedZoneMode: ZoneModeType;
   savedSource: string;
   savedList: TCallsignsList;
begin
   BeginTest('Test_InitialExchangeOffersNoZoneForA9ACall');
   CheckTrue(ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..' + PathDelim + '..' +
                                  PathDelim + 'target' + PathDelim + 'cty.dat',
                                  False, False, True),
             'cty.dat loads');
   savedContest := Contest;
   savedZoneMode := CTY.ctyZoneMode;
   savedSource := Settings.Contest.InitialExchangeSource;
   savedList := CallsignsList;
   CallsignsList := TCallsignsList.Create;
   try
      Settings.Contest.InitialExchangeSource := INITIAL_EXCHANGE_SOURCE_CONTEST_DEFAULT;

      Contest := ContestHandleOf(CROATIAN);
      ReleaseActiveContest;
      CTY.ctyZoneMode := ContestIdentity(CROATIAN).ZoneMode;
      WriteContestInitialExchange(ContestIdentity(CROATIAN).InitialExchangeKind);
      ApplyInitialExchangeSource;
      CheckEquals('', Trim(InitialExchangeEntry('9A4DS')),
                  'CROATIAN: 9A4DS sends a county, so no zone is offered');
      CheckEquals('8', Trim(InitialExchangeEntry('N4AF')),
                  'CROATIAN: N4AF is offered its ITU zone');

      Contest := ContestHandleOf(CQWWCW);
      ReleaseActiveContest;
      CTY.ctyZoneMode := ContestIdentity(CQWWCW).ZoneMode;
      WriteContestInitialExchange(ContestIdentity(CQWWCW).InitialExchangeKind);
      ApplyInitialExchangeSource;
      CheckEquals('15', Trim(InitialExchangeEntry('9A4DS')),
                  'CQWWCW: 9A4DS is still offered its CQ zone');
   finally
      CallsignsList.Free;
      CallsignsList := savedList;
      Settings.Contest.InitialExchangeSource := savedSource;
      CTY.ctyZoneMode := savedZoneMode;
      Contest := savedContest;
      ReleaseActiveContest;
      WriteContestInitialExchange(ContestIdentity(Contest).InitialExchangeKind);
      ApplyInitialExchangeSource;
   end;
end;

(* THE CROATIAN AS A STATION IN aCountry, ON aContinent, RUNS IT. Caller
   frees. *)
function CroatianRunBy(const aCountry: ShortString;
                       aContinent: ContinentType): TContestBase;
var
   station: TStationContext;
begin
   station := NoStation;
   station.MyCountry := aCountry;
   station.MyContinent := aContinent;
   Result := uTestContestObjects.Make(CROATIAN, station);
end;

(* THE SPONSOR'S POINTS TABLE, BY DAY, WHOLE (docs/ContestRules/9ADX-rules.txt,
   "Points"): every entrant kind, every kind of worked station, every band.
   Written from the rules, not from the program. The DL entrant's 9A row is
   the one the legacy arm got wrong: it paid 2 and 1. *)
procedure TContestCroatianTests.Test_PointsAreTheSponsorsTable;
type
   TPointsRow = record
      Entrant: string[4];
      EntrantContinent: ContinentType;
      Worked: string[4];
      WorkedContinent: ContinentType;
      (* 160, 80, 40, 20, 15 and 10 m. *)
      Points: array[0..5] of integer;
   end;
const
   BANDS: array[0..5] of BandType = (Band160, Band80, Band40, Band20, Band15, Band10);
   ROWS: array[0..11] of TPointsRow = (
      (* A 9A ENTRANT. *)
      (Entrant: '9A'; EntrantContinent: Europe; Worked: '9A'; WorkedContinent: Europe;
       Points: (1, 1, 1, 1, 1, 1)),
      (Entrant: '9A'; EntrantContinent: Europe; Worked: 'DL'; WorkedContinent: Europe;
       Points: (4, 4, 2, 2, 2, 2)),
      (Entrant: '9A'; EntrantContinent: Europe; Worked: 'K'; WorkedContinent: NorthAmerica;
       Points: (10, 10, 8, 6, 6, 6)),
      (* AN ENTRANT IN EUROPE, NOT 9A. *)
      (Entrant: 'DL'; EntrantContinent: Europe; Worked: '9A'; WorkedContinent: Europe;
       Points: (10, 10, 10, 6, 6, 6)),
      (Entrant: 'DL'; EntrantContinent: Europe; Worked: 'K'; WorkedContinent: NorthAmerica;
       Points: (6, 6, 6, 3, 3, 3)),
      (Entrant: 'DL'; EntrantContinent: Europe; Worked: 'F'; WorkedContinent: Europe;
       Points: (2, 2, 2, 1, 1, 1)),
      (* "including entrant's own country". *)
      (Entrant: 'DL'; EntrantContinent: Europe; Worked: 'DL'; WorkedContinent: Europe;
       Points: (2, 2, 2, 1, 1, 1)),
      (* AN ENTRANT IN NORTH AMERICA. *)
      (Entrant: 'K'; EntrantContinent: NorthAmerica; Worked: '9A'; WorkedContinent: Europe;
       Points: (10, 10, 10, 6, 6, 6)),
      (Entrant: 'K'; EntrantContinent: NorthAmerica; Worked: 'DL'; WorkedContinent: Europe;
       Points: (6, 6, 6, 3, 3, 3)),
      (Entrant: 'K'; EntrantContinent: NorthAmerica; Worked: 'JA'; WorkedContinent: Asia;
       Points: (6, 6, 6, 3, 3, 3)),
      (Entrant: 'K'; EntrantContinent: NorthAmerica; Worked: 'VE'; WorkedContinent: NorthAmerica;
       Points: (2, 2, 2, 1, 1, 1)),
      (Entrant: 'K'; EntrantContinent: NorthAmerica; Worked: 'K'; WorkedContinent: NorthAmerica;
       Points: (2, 2, 2, 1, 1, 1)));
var
   obj: TContestBase;
   i: integer;
   b: integer;
   who: string;
begin
   BeginTest('Test_PointsAreTheSponsorsTable');
   for i := Low(ROWS) to High(ROWS) do
      begin
      obj := CroatianRunBy(ROWS[i].Entrant, ROWS[i].EntrantContinent);
      try
         for b := Low(BANDS) to High(BANDS) do
            begin
            who := string(ROWS[i].Entrant) + ' working ' + string(ROWS[i].Worked) +
                   ' on band ' + IntToStr(Ord(BANDS[b]));
            CheckEquals(ROWS[i].Points[b],
                        PointsAtRecordedTime(obj, BANDS[b], ShortString(ROWS[i].Worked + '1AA'),
                                             ROWS[i].Worked, ROWS[i].WorkedContinent,
                                             15, 0),
                        who + ', by day');
            end;
         CheckEquals(0,
                     PointsAtRecordedTime(obj, Band30, ShortString(ROWS[i].Worked + '1AA'),
                                          ROWS[i].Worked, ROWS[i].WorkedContinent, 2, 0),
                     string(ROWS[i].Entrant) + ' working ' + string(ROWS[i].Worked) +
                     ' on 30 m at night: 0, and 0 gains nothing');
      finally
         obj.Free;
      end;
      end;
end;

(* 2 ADDED, 23:00 TO 04:59 UTC, FOR EVERY ENTRANT -- never a doubling, and a
   9A entrant and a 9A-9A QSO have it too. Each case is asked on both sides of
   both edges. *)
procedure TContestCroatianTests.Test_NightAddsTwoForEveryEntrant;

   procedure CheckNight(aContest: TContestBase; aBand: BandType;
                        const aCountry: ShortString; aContinent: ContinentType;
                        aDayPoints: integer; const aWho: string);

      function PointsAt(aHour, aMinute: byte): integer;
      begin
         Result := PointsAtRecordedTime(aContest, aBand, ShortString(aCountry + '1AA'),
                                        aCountry, aContinent, aHour, aMinute);
      end;

   begin
      CheckEquals(aDayPoints, PointsAt(22, 59), aWho + ' at 22:59');
      CheckEquals(aDayPoints + 2, PointsAt(23, 0), aWho + ' at 23:00');
      CheckEquals(aDayPoints + 2, PointsAt(0, 0), aWho + ' at 00:00');
      CheckEquals(aDayPoints + 2, PointsAt(4, 59), aWho + ' at 04:59');
      CheckEquals(aDayPoints, PointsAt(5, 0), aWho + ' at 05:00');
   end;

var
   obj: TContestBase;
begin
   BeginTest('Test_NightAddsTwoForEveryEntrant');

   obj := CroatianRunBy('9A', Europe);
   try
      CheckNight(obj, Band20, '9A', Europe, 1, '9A working 9A on 20 m');
      CheckNight(obj, Band80, 'DL', Europe, 4, '9A working Europe on 80 m');
      CheckNight(obj, Band160, 'K', NorthAmerica, 10, '9A working outside Europe on 160 m');
   finally
      obj.Free;
   end;

   obj := CroatianRunBy('DL', Europe);
   try
      CheckNight(obj, Band40, '9A', Europe, 10, 'DL working 9A on 40 m');
      CheckNight(obj, Band20, '9A', Europe, 6, 'DL working 9A on 20 m');
      CheckNight(obj, Band20, 'F', Europe, 1, 'DL working F on 20 m');
   finally
      obj.Free;
   end;

   obj := CroatianRunBy('K', NorthAmerica);
   try
      CheckNight(obj, Band80, '9A', Europe, 10, 'K working 9A on 80 m');
      CheckNight(obj, Band40, 'DL', Europe, 6, 'K working DL on 40 m');
      CheckNight(obj, Band80, 'K', NorthAmerica, 2, 'K working K on 80 m');
   finally
      obj.Free;
   end;
end;

(* "160, 80, 40, 20, 15 and 10 meters", "CW and SSB": anything else is not
   credited. Every band is walked, so one that starts to answer True fails by
   name. *)
procedure TContestCroatianTests.Test_BandsAndModes;
const
   CREDITED: set of BandType = [Band160, Band80, Band40, Band20, Band15, Band10];
var
   obj: TContestBase;
   band: BandType;
begin
   BeginTest('Test_BandsAndModes');
   obj := CroatianRunBy('K', NorthAmerica);
   try
      for band := Band160 to Band2 do
         begin
         CheckEquals(BoolToStr(band in CREDITED, True),
                     BoolToStr(obj.UsesBand(band), True),
                     'band ' + IntToStr(Ord(band)));
         end;
      CheckTrue(obj.UsesMode(CW, eCW), 'CW');
      CheckTrue(obj.UsesMode(Phone, eSSB), 'SSB');
      CheckTrue(obj.UsesMode(Phone, eUSB), 'USB');
      CheckTrue(obj.UsesMode(Phone, eNoMode), 'phone, submode not recorded');
      CheckFalse(obj.UsesMode(Phone, eFM), 'FM on phone');
      CheckFalse(obj.UsesMode(FM, eFM), 'FM');
      CheckFalse(obj.UsesMode(Digital, eRTTY), 'RTTY');
      CheckFalse(obj.UsesMode(Digital, eFT8), 'FT8');
   finally
      obj.Free;
   end;
end;

procedure TContestCroatianTests.RunAllTests;
begin
   Test_PointsAreTheSponsorsTable;
   Test_NightAddsTwoForEveryEntrant;
   Test_BandsAndModes;
   Test_RealEngineZonesAreITUAndA9AStationSendsNone;
   Test_OnlyTheCroatianWithholdsAZoneFromACountry;
   Test_InitialExchangeOffersNoZoneForA9ACall;
end;

end.
