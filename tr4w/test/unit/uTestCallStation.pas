unit uTestCallStation;

(* A LOG UNDER A CALLSIGN OF ANOTHER COUNTRY (issue 604, uCallStation).

  Test_EveryCombination walks the station's stated values x the log's callsign x
  how the log comes to be x four families of point rules. THE EXPECTED ANSWERS
  ARE WRITTEN BY HAND -- the places from the callsigns, the points from the
  sponsors' rules -- and never asked of the code under test:

    CQ WW     own country 0; North America to North America 2; same continent,
              another country 1; another continent 3.
    CQ WPX    (20 m) own country 1; within North America 2; same continent 1;
              another continent 3.
    IARU HF   own ITU zone 1; same continent, another zone 3; another continent 5.
    ARRL DX   W/VE with the rest of the world 3, else 0. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TCallStationTests = class(TTestCase)
   private
      procedure Test_TheRule;
      procedure Test_EveryCountryCanBeStated;
      procedure Test_NoneIsNotAContinent;
      procedure Test_TheStationsContinentIsNotTheLogs;
      procedure Test_ValuesTypedInNewContestWin;
      procedure Test_TheZoneStaysAZone;
      procedure Test_TheFilesCallsign;
      procedure Test_EveryCombination;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   fpjson,
   VC,
   uctydat,
   uCallStation,
   uSettingsModel,
   uSettingsEffects,
   uNewContestCommands,
   uCFG,
   uADIF,
   uADIFRecords,
   uContestFactory,
   uContestRegistry,
   uContestBase,
   uQsoMyFacts,
   uRadioConfigStore,
   uRadioConfigApply,
   uLogRepository,
   uLogStore,
   uTestContestValues,   (* TScratchLog *)
   FCONTEST,
   PostUnit,             (* Contest *)
   LogWind;              (* MyContinent *)

const
   STATION_GRID = 'EL98';

type
   TPlace = (pUS, pCanada, pGermany, pFrance, pMorocco, pNone);
   TStated = (stAll, stNone, stContinentOnly, stGermany);
   TOrigin = (orCreated, orReopened, orOlder, orCorrected);
   TWorked = (wUS, wCanada, wGermany, wFrance, wCanary, wMorocco);

   TPlaceFacts = record
      Country: string;
      CQZone: integer;
      ITUZone: integer;
      Continent: ContinentType;
   end;

const
   PLACES: array[TPlace] of TPlaceFacts = (
      (Country: 'K';  CQZone: 5;  ITUZone: 8;  Continent: NorthAmerica),
      (Country: 'VE'; CQZone: 4;  ITUZone: 4;  Continent: NorthAmerica),
      (Country: 'DL'; CQZone: 14; ITUZone: 28; Continent: Europe),
      (Country: 'F';  CQZone: 14; ITUZone: 27; Continent: Europe),
      (Country: 'CN'; CQZone: 33; ITUZone: 37; Continent: Africa),
      (Country: '';   CQZone: 0;  ITUZone: 0;  Continent: UnknownContinent));

   WORKED: array[TWorked] of record
      Call, Country: string;
      ITUZone: integer;
      Continent: ContinentType;
   end = (
      (Call: 'W4AA';  Country: 'K';   ITUZone: 8;  Continent: NorthAmerica),
      (Call: 'VE3AA'; Country: 'VE';  ITUZone: 4;  Continent: NorthAmerica),
      (Call: 'DL5AA'; Country: 'DL';  ITUZone: 28; Continent: Europe),
      (Call: 'F5BB';  Country: 'F';   ITUZone: 27; Continent: Europe),
      (Call: 'EA8AA'; Country: 'EA8'; ITUZone: 36; Continent: Africa),
      (Call: 'CN8XX'; Country: 'CN';  ITUZone: 37; Continent: Africa));

   FAMILIES: array[0..3] of ContestType = (CQWWCW, CQWPXCW, IARU, ARRLDXCW);
   FAMILY_NAMES: array[0..3] of string = ('CQ WW', 'CQ WPX', 'IARU', 'ARRL DX');
   IARU_FAMILY = 2;

   (* By family, by where WE are, by where THEY are: US, Canada, Germany, France,
     Canary Islands, Morocco. *)
   POINTS: array[0..3, pUS..pMorocco, TWorked] of integer = (
      ((0, 2, 3, 3, 3, 3), (2, 0, 3, 3, 3, 3), (3, 3, 0, 1, 3, 3),
       (3, 3, 1, 0, 3, 3), (3, 3, 3, 3, 1, 0)),
      ((1, 2, 3, 3, 3, 3), (2, 1, 3, 3, 3, 3), (3, 3, 1, 1, 3, 3),
       (3, 3, 1, 1, 3, 3), (3, 3, 3, 3, 1, 1)),
      ((1, 3, 5, 5, 5, 5), (3, 1, 5, 5, 5, 5), (5, 5, 1, 3, 5, 5),
       (5, 5, 3, 1, 5, 5), (5, 5, 5, 5, 3, 1)),
      ((0, 0, 3, 3, 3, 3), (0, 0, 3, 3, 3, 3), (3, 3, 0, 0, 0, 0),
       (3, 3, 0, 0, 0, 0), (3, 3, 0, 0, 0, 0)));

   STATED_NAMES: array[TStated] of string =
      ('all stated (US)', 'nothing stated', 'only the continent', 'all stated (Germany)');
   ORIGIN_NAMES: array[TOrigin] of string =
      ('created', 'reopened', 'an older log, as it was', 'an older log, corrected');

   CALL_KINDS = 7;
   (* The US station's callsigns, and the German one's: own, another of the same
     country, another country of the continent, another continent, portable,
     maritime mobile, unknown to CTY.DAT. *)
   CALLS: array[boolean, 0..CALL_KINDS - 1] of string = (
      ('W1AW', 'K1ABC', 'VE3ABC', 'CN8ZZ', 'CN/NY4I', 'W1AW/MM', 'QQ1AAA'),
      ('DL1AAA', 'DL2BBB', 'F5AAA', 'CN8ZZ', 'CN/NY4I', 'DL1AAA/MM', 'QQ1AAA'));
   CALL_PLACES: array[boolean, 0..CALL_KINDS - 1] of TPlace = (
      (pUS, pUS, pCanada, pMorocco, pMorocco, pNone, pNone),
      (pGermany, pGermany, pFrance, pMorocco, pMorocco, pNone, pNone));

var
   GTokenEffects: TSettingChanged = nil;
   GSetUps: integer = 0;

(* The derivation of contest set-up, without the contest engine. *)
procedure DeriveAsSetUpDoes;
begin
   Inc(GSetUps);
   RecalculateMyCountryContinentAndZoneNew(CallString(AnsiString(Settings.My.Call)));
end;

procedure BenchChanged(const aPath: string);
begin
   if UnicodeSameText(aPath, 'Contest.ContestToken') then
      begin
      if Settings.Contest.ContestToken <> '' then
         begin
         DeriveAsSetUpDoes;
         end;
      end
   else
      begin
      GTokenEffects(aPath);
      end;
end;

function SetUpOfReopenedLog(const aContest: ShortString): boolean;
begin
   DeriveAsSetUpDoes;
   Result := True;
end;

type
   (* THE PROGRAM'S SETTINGS FOR THE LIFE OF A TEST, and back after it. *)
   TBench = class
   private
      FChanged: TSettingChanged;
      FCall, FMain, FSection, FGrid, FState, FToken: string;
      FContinentSetting: string;
      FContinent: ContinentType;
      FContinentSet: boolean;
      FCountry, FZone: string;
      FCountrySet, FZoneSet: boolean;
      FItuZone: integer;
      FOldContest: TContestHandle;
      procedure NoContest;
   public
      constructor Create;
      destructor Destroy; override;
      (* A start of the program: the station's file read, no contest yet. *)
      procedure Start(aStated: TStated);
      (* New Contest's OK, as far as the log. *)
      procedure NewContest(const aCall: string; const aTypedState: string = '');
   end;

constructor TBench.Create;
begin
   inherited Create;
   ctyLoadInCountryFile(ExtractFilePath(ParamStr(0)) + '..\..\target\cty.dat',
                        False, False, True);
   FChanged := Settings.OnChanged;
   FCall := Settings.My.Call;
   FMain := Settings.My.MainCallsign;
   FSection := Settings.My.Section;
   FGrid := Settings.My.Grid;
   FState := Settings.My.State;
   FToken := Settings.Contest.ContestToken;
   FContinentSetting := Settings.Contest.MyContinent;
   FContinent := MyContinent;
   FContinentSet := MyContinentIsSet;
   FCountry := Settings.My.Country;
   FZone := Settings.My.Zone;
   FCountrySet := Settings.My.CountryWasSet;
   FZoneSet := Settings.My.ZoneWasSet;
   FItuZone := Settings.My.ItuZone;
   FOldContest := Contest;
   ClearContestCFGCommands;
   InstallTokenEffects;
   GTokenEffects := Settings.OnChanged;
   Settings.OnChanged := @BenchChanged;
end;

destructor TBench.Destroy;
begin
   NoContest;
   ClearNewContestChoices;
   InstallTokenEffects;
   Settings.OnChanged := FChanged;
   Settings.My.Call := FCall;
   Settings.My.MainCallsign := FMain;
   Settings.My.Section := FSection;
   Settings.My.Grid := FGrid;
   Settings.My.State := FState;
   Settings.My.ItuZone := FItuZone;
   Settings.My.Country := '';
   Settings.My.Zone := '';
   if FCountrySet then
      begin
      Settings.My.Country := FCountry;
      end
   else
      begin
      Settings.My.DeriveCountry(FCountry);
      end;
   if FZoneSet then
      begin
      Settings.My.Zone := FZone;
      end
   else
      begin
      Settings.My.DeriveZone(FZone);
      end;
   Settings.Contest.MyContinent := FContinentSetting;
   Settings.Contest.ContestToken := FToken;
   MyContinent := FContinent;
   MyContinentIsSet := FContinentSet;
   Contest := FOldContest;
   inherited Destroy;
end;

procedure TBench.NoContest;
begin
   ClearContestCFGCommands;
   Settings.Contest.ContestToken := '';
   Settings.Contest.MyContinent := 'NONE';
   Settings.SetCommandStated('MY CONTINENT', False);
   MyContinentIsSet := False;
   MyContinent := UnknownContinent;
end;

procedure TBench.Start(aStated: TStated);
begin
   NoContest;
   Settings.My.Country := '';
   Settings.My.Zone := '';
   Settings.My.ItuZone := 0;
   Settings.My.State := 'FL';
   Settings.My.Section := 'WCF';
   Settings.My.Grid := STATION_GRID;
   Settings.My.MainCallsign := CALLS[aStated = stGermany, 0];
   Settings.My.Call := CALLS[aStated = stGermany, 0];
   case aStated of
      stAll:
         begin
         Settings.My.Country := 'K';
         Settings.My.Zone := '5';
         Settings.TrySetUnstated('MY CONTINENT', 'NA');
         end;
      stContinentOnly:
         begin
         Settings.TrySetUnstated('MY CONTINENT', 'NA');
         end;
      stGermany:
         begin
         Settings.My.Country := 'DL';
         Settings.My.Zone := '14';
         Settings.TrySetUnstated('MY CONTINENT', 'EU');
         end;
   end;
end;

procedure TBench.NewContest(const aCall: string; const aTypedState: string);
begin
   ClearNewContestChoices;
   QueueNewContestCommand('MY CALL', aCall);
   if aTypedState <> '' then
      begin
      QueueNewContestCommand('MY STATE', aTypedState);
      end;
   QueueNewContestCommand('CONTEST', 'CQ-WW-CW');
   ApplyNewContestChoices('');
end;

function StationSection: string;
var
   json: TJSONObject;
begin
   json := Settings.ToJSON;
   try
      Result := UTF8ToString(json.Objects['My'].AsJSON);
   finally
      json.Free;
   end;
end;

procedure TCallStationTests.Test_TheRule;

   procedure Is_(const aCall, aOwn, aCountry: string; aAway: boolean; const aWhat: string);
   var
      call: TCallStation;
   begin
      call := TCallStation.Create(aCall);
      try
         CheckTrue(CallIsAwayFromStation(call, aOwn, aCountry) = aAway,
                   aCall + ', own ' + aOwn + ', country ' + aCountry + ': ' + aWhat);
      finally
         call.Free;
      end;
   end;

var
   bench: TBench;
   call: TCallStation;
begin
   BeginTest('issue 604: which callsigns are away from the station');
   bench := TBench.Create;
   try
      Is_('CN8ZZ', 'W1AW', 'K', True, 'another country');
      Is_('CN8ZZ', 'W1AW', '', True, 'the station''s is its callsign''s');
      Is_('cn/ny4i', 'NY4I', 'K', True, 'portable, in lower case');
      Is_('K1ABC', 'W1AW', 'K', False, 'the same country');
      Is_('CN8ZZ', 'CN8ZZ', 'K', False, 'the station''s own call, whatever is stated');
      Is_('KH6ABC', 'W1AW', 'K', True, 'Hawaii is another country');
      Is_('W1AW/MM', 'DL1AAA', 'DL', False, 'maritime mobile is nowhere');
      Is_('QQ1AAA', 'W1AW', 'K', False, 'unknown');
      Is_('', 'W1AW', 'K', False, 'no callsign');
      Is_('CN8ZZ', '', '', False, 'nothing known about the station');
      CheckEquals('NY4I', OwnCallsign(' ny4i ', 'W1AW'), 'MAIN CALLSIGN is the station''s own');
      CheckEquals('W1AW', OwnCallsign('', 'W1AW'), 'else MY CALL');

      call := TCallStation.Create('CN8ZZ');
      try
         CheckEquals('Morocco', call.CountryName, 'the name New Contest shows');
         CheckFalse(call.DiffersFrom('CN', Africa, 33, 37, False, False), 'the same: quiet');
         CheckTrue(call.DiffersFrom('K', Africa, 33, 37, False, False), 'the country');
         CheckTrue(call.DiffersFrom('CN', NorthAmerica, 33, 37, False, False), 'the continent');
         CheckTrue(call.DiffersFrom('CN', Africa, 5, 37, False, False), 'the CQ zone');
         CheckTrue(call.DiffersFrom('CN', Africa, 33, 8, False, False), 'the ITU zone');
         CheckFalse(call.DiffersFrom('CN', Africa, 5, 8, True, True), 'zones this contest states');
      finally
         call.Free;
      end;
   finally
      bench.Free;
   end;
end;

(* MY COUNTRY refuses a prefix it does not know, so each CTY.DAT names must pass. *)
procedure TCallStationTests.Test_EveryCountryCanBeStated;
var
   bench: TBench;
   i: integer;
   refused: string;
begin
   BeginTest('issue 604: every country of CTY.DAT can be stated');
   bench := TBench.Create;
   try
      bench.Start(stAll);
      refused := '';
      for i := 0 to ctyGetTotalCountries - 1 do
         begin
         if not ApplyContestStatement('MY COUNTRY', ctyGetCountryIdByIndex(i)) then
            begin
            refused := refused + ' ' + ctyGetCountryIdByIndex(i);
            end;
         end;
      CheckEquals('', refused, 'none is refused');
   finally
      bench.Free;
   end;
end;

procedure TCallStationTests.Test_NoneIsNotAContinent;
var
   bench: TBench;
begin
   BeginTest('issue 604: NONE is not a stated continent');
   bench := TBench.Create;
   try
      bench.Start(stNone);
      CheckTrue(ApplyContestStatement('MY CONTINENT', 'NONE'), 'NONE is taken');
      CheckFalse(MyContinentIsSet, 'and states nothing');
      Settings.Contest.MyContinent := 'AF';
      CheckTrue(MyContinentIsSet and (MyContinent = Africa), 'AF does');
      Settings.Contest.MyContinent := 'NONE';
      CheckFalse(MyContinentIsSet, 'given back');
      Settings.My.Call := 'W1AW';
      DeriveAsSetUpDoes;
      CheckTrue(MyContinent = NorthAmerica, 'the callsign''s again');
   finally
      bench.Free;
   end;
end;

(* A Save of Preferences made the station's continent this log's own. *)
procedure TCallStationTests.Test_TheStationsContinentIsNotTheLogs;
var
   bench: TBench;
   store: TRadioConfigStore;
begin
   BeginTest('issue 604: the continent of the Station page is not the log''s statement');
   bench := TBench.Create;
   store := TRadioConfigStore.Create;
   try
      bench.Start(stNone);
      CheckTrue(ApplyAndStoreCommand(store, 'MY CONTINENT', 'NA'), 'taken');
      CheckFalse(Settings.CommandIsStated('MY CONTINENT'), 'the log states nothing');
      CheckEquals('NA', Settings.Contest.MyContinent, 'in force');
      CheckEquals('NA', StationCommandValue(store, 'MY CONTINENT'), 'and the station''s');

      bench.NewContest('CN8ZZ');
      CheckTrue(Settings.CommandIsStated('MY CONTINENT'), 'this log states its own');
      CheckTrue(ApplyAndStoreCommand(store, 'MY CONTINENT', 'EU'), 'the station''s is changed');
      CheckEquals('AF', Settings.Contest.MyContinent, 'the log''s is not');
      CheckEquals('EU', StationCommandValue(store, 'MY CONTINENT'), 'the page shows the station''s');
      CheckEquals('NONE', StationCommandValue(TRadioConfigStore(nil), 'MY CONTINENT'),
                  'never the log''s');
   finally
      store.Free;
      bench.Free;
   end;
end;

procedure TCallStationTests.Test_ValuesTypedInNewContestWin;
var
   bench: TBench;
begin
   BeginTest('issue 604: a value typed in New Contest stays');
   bench := TBench.Create;
   try
      bench.Start(stAll);
      bench.NewContest('CN8ZZ', '100');
      CheckEquals('100', Settings.My.ResolvedState, 'ARRL DX''s power, typed in the state''s row');
      CheckEquals('', Settings.My.ResolvedSection, 'the section is blank');
      CheckEquals('', Settings.My.ResolvedGrid, 'and so is the grid');
      CheckEquals(STATION_GRID, Settings.My.Grid, 'the station keeps its own');
      bench.Start(stAll);
      bench.NewContest('K1ABC');
      CheckEquals('FL', Settings.My.ResolvedState, 'the same country: the station''s state');
      CheckEquals(STATION_GRID, Settings.My.ResolvedGrid, 'and grid');
      CheckFalse(Settings.CommandIsStated('MY CONTINENT'), 'nothing is stated');
   finally
      bench.Free;
   end;
end;

(* Old logs kept a license year in MY ZONE; a zone of 33 was taken for one. *)
procedure TCallStationTests.Test_TheZoneStaysAZone;
const
   YEAR_KINDS: array[0..2] of TReceivedYearKind =
      (rykTwoDigitYear, rykFourDigitYear, rykYearsLicensed);
var
   bench: TBench;
   one: TReceivedYearKind;
begin
   BeginTest('issue 604: the zone of such a log is not moved to the license year');
   bench := TBench.Create;
   try
      for one in YEAR_KINDS do
         begin
         bench.Start(stAll);
         bench.NewContest('CN8ZZ');
         AdoptLegacyLicenseYear(one);
         CheckFalse(Settings.My.HasContestOverride(sfLicenseYear), 'no year is stated');
         CheckEquals('33', Settings.My.ResolvedZone, 'the zone is');
         end;
   finally
      bench.Free;
   end;
end;

procedure TCallStationTests.Test_TheFilesCallsign;
const
   ONE = '<CALL:4>W1AW<STATION_CALLSIGN:5>cn8zz<EOR>';
   NONE = '<CALL:4>W1AW<EOR>';
   OTHER = '<CALL:4>W1AW<STATION_CALLSIGN:4>NY4I<EOR>';

   function CallOf(const aText: string): string;
   var
      incomplete: integer;
      first: string;
   begin
      Result := StationCallsignOfADIF(SplitADIFRecords(aText, incomplete, first));
   end;

begin
   BeginTest('issue 604: the one callsign an ADIF file is from');
   CheckEquals('CN8ZZ', CallOf(ONE + ONE), 'all the same');
   CheckEquals('CN8ZZ', CallOf(NONE + ONE), 'a record that names none');
   CheckEquals('', CallOf(NONE), 'none names one');
   CheckEquals('', CallOf(ONE + OTHER + ONE), 'several');
end;

procedure TCallStationTests.Test_EveryCombination;
var
   bench: TBench;
   log: TScratchLog;
   stated: TStated;
   kind: integer;
   origin: TOrigin;
   german, away: boolean;
   place: TPlace;
   callText, what, before: string;
   (* An older log here holds another country, continent or zone. *)
   wrong: boolean;

   function LogAQSO(aStamped: boolean): boolean;
   var
      qso: ContestExchange;
      appends: TLogQsoAppends;
      facts: TQsoMyFacts;
      failedAt: integer;
      failure: string;
   begin
      qso := Default(ContestExchange);
      qso.ceRecordKind := rkQSO;
      qso.Callsign := 'F5BB';
      qso.Band := Band20;
      qso.Mode := CW;
      qso.ceContest := Contest;
      qso.tSysTime.qtYear := 26;
      qso.tSysTime.qtMonth := 11;
      qso.tSysTime.qtDay := 28;
      facts := LogStoreCurrentMyFacts;
      if aStamped then
         begin
         facts.Source := mfsStamped;
         end;
      appends := TLogQsoAppends.Create;
      try
         appends.Add(qso, facts);
         Result := LogStoreAppendQSOs(appends, failedAt, failure);
      finally
         appends.Free;
      end;
   end;

   procedure Reopen;
   begin
      LogStoreClose;
      bench.Start(stated);
      GSetUps := 0;
      LogStoreApplyContestConfigWith(@SetUpOfReopenedLog);
      CheckTrue(GSetUps > 0, what + ': the contest was set up');
   end;

   (* As the program made it before issue 604: the station's values, and the
     continent a Save of Preferences had put into the log. *)
   procedure MakeAnOlderLog;
   begin
      ApplyContestStatement('MY CALL', callText);
      if stated <> stNone then
         begin
         ApplyContestStatement('MY CONTINENT', ContinentTypeSA[MyContinent]);
         end;
      Settings.Contest.ContestToken := 'CQ-WW-CW';
      CheckTrue(LogAQSO(True), what + ': a QSO in the older log');
   end;

   procedure CheckPlace(const aFacts: TPlaceFacts; aITUKnown: boolean);
   begin
      CheckEquals(aFacts.Country, Settings.My.Country, what + ': country');
      CheckEquals(ContinentTypeSA[aFacts.Continent], ContinentTypeSA[MyContinent],
                  what + ': continent');
      CheckEquals(aFacts.CQZone, SessionMyCQZone(nil), what + ': CQ zone');
      if aITUKnown then
         begin
         CheckEquals(aFacts.ITUZone, SessionMyITUZone, what + ': ITU zone');
         end;
   end;

   procedure CheckPoints(aPlace: TPlace; aITUKnown: boolean);
   var
      family: integer;
      station: TWorked;
      qso: ContestExchange;
      oldContest: TContestHandle;
   begin
      oldContest := Contest;
      try
         for family := Low(FAMILIES) to High(FAMILIES) do
            begin
            (* No ITU zone of ours: IARU's points have no meaning. *)
            if (family = IARU_FAMILY) and (not aITUKnown) then
               begin
               Continue;
               end;
            Contest := ContestHandleOf(FAMILIES[family]);
            for station := Low(TWorked) to High(TWorked) do
               begin
               qso := Default(ContestExchange);
               qso.ceRecordKind := rkQSO;
               qso.ceContest := Contest;
               qso.Callsign := CallString(AnsiString(WORKED[station].Call));
               qso.Band := Band20;
               qso.Mode := CW;
               qso.QTH.CountryID := CallString(AnsiString(WORKED[station].Country));
               qso.QTH.Continent := WORKED[station].Continent;
               qso.Zone := WORKED[station].ITUZone;
               ActiveContest(Contest).ScoreQSO(qso);
               CheckEquals(POINTS[family, aPlace, station], qso.QSOPoints,
                           what + ': ' + FAMILY_NAMES[family] + ', ' + WORKED[station].Call);
               end;
            end;
      finally
         Contest := oldContest;
      end;
   end;

   procedure CheckCorrected;
   var
      call: TCallStation;
      changed: integer;
      reason, backups: string;
      facts: TQsoMyFacts;
      found: TSearchRec;
   begin
      call := TCallStation.Create(callText);
      backups := IncludeTrailingPathDelimiter(UniqueTempFileName('tr4w_604_backups'));
      ForceDirectories(backups);
      try
         CheckTrue(CallIsAwayFromStation(call, StationsOwnCallsign(Settings),
                                         StationsStatedCountry(Settings)), what + ': away');
         CheckTrue(OpenContestDiffersFrom(call) = wrong, what + ': is it asked');
         if wrong then
            begin
            CheckTrue(LogStoreCorrectStationOfCall(call, backups, changed, reason),
                      what + ': corrected ' + reason);
            CheckEquals(1, changed, what + ': the QSO too');
            CheckTrue(LogStoreReadMyFactsAtIndex(0, facts), what + ': read back');
            CheckEquals(PLACES[place].Country, string(facts.Country), what + ': its country');
            CheckEquals(ContinentTypeSA[PLACES[place].Continent], string(facts.Continent),
                        what + ': its continent');
            CheckEquals(PLACES[place].CQZone, facts.CQZone, what + ': its CQ zone');
            CheckEquals(PLACES[place].ITUZone, facts.ITUZone, what + ': its ITU zone');
            CheckEquals('', string(facts.State), what + ': its state');
            CheckEquals('', string(facts.Grid), what + ': its grid');
            CheckFalse(OpenContestDiffersFrom(call), what + ': and it is not asked again');
            CheckPlace(PLACES[place], True);
            Reopen;
            end;
      finally
         call.Free;
         if FindFirst(backups + '*', faAnyFile and (not faDirectory), found) = 0 then
            begin
            repeat
               SysUtils.DeleteFile(backups + string(found.Name));
            until FindNext(found) <> 0;
            SysUtils.FindClose(found);
            end;
         RemoveDir(backups);
      end;
   end;

begin
   BeginTest('issue 604: every station, callsign, origin and family of rules');
   bench := TBench.Create;
   try
      for stated := Low(TStated) to High(TStated) do
         begin
         german := stated = stGermany;
         for kind := 0 to CALL_KINDS - 1 do
            begin
            callText := CALLS[german, kind];
            place := CALL_PLACES[german, kind];
            away := kind in [2, 3, 4];
            wrong := away and ((stated in [stAll, stGermany]) or
                               ((stated = stContinentOnly) and (place = pMorocco)));
            for origin := Low(TOrigin) to High(TOrigin) do
               begin
               (* An older log under a callsign at home has nothing to correct. *)
               if (origin in [orOlder, orCorrected]) and (not away) then
                  begin
                  Continue;
                  end;
               what := STATED_NAMES[stated] + ', ' + callText + ', ' + ORIGIN_NAMES[origin];
               bench.Start(stated);
               before := StationSection;
               log := TScratchLog.Create(CQWWCW);
               try
                  Settings.My.State := 'FL';
                  if origin in [orCreated, orReopened] then
                     begin
                     bench.NewContest(callText);
                     CheckTrue(LogAQSO(False), what + ': a QSO');
                     end
                  else
                     begin
                     MakeAnOlderLog;
                     end;
                  if origin <> orCreated then
                     begin
                     Reopen;
                     end;
                  if origin = orCorrected then
                     begin
                     CheckCorrected;
                     end;

                  if origin = orOlder then
                     begin
                     (* NOT CHANGED BY BEING OPENED: what the station states. *)
                     if stated = stGermany then
                        begin
                        CheckPlace(PLACES[pGermany], False);
                        end
                     else if stated = stAll then
                        begin
                        CheckPlace(PLACES[pUS], False);
                        end
                     else if stated = stContinentOnly then
                        begin
                        CheckEquals(PLACES[place].Country, Settings.My.Country, what + ': country');
                        CheckTrue(MyContinent = NorthAmerica, what + ': the log''s continent');
                        end
                     else
                        begin
                        CheckPlace(PLACES[place], True);
                        CheckPoints(place, True);
                        end;
                     end
                  else if place <> pNone then
                     begin
                     CheckPlace(PLACES[place], True);
                     CheckPoints(place, True);
                     end
                  else if stated = stGermany then
                     begin
                     (* NOWHERE, OR UNKNOWN: what the station states, and no ITU
                       zone. *)
                     CheckPlace(PLACES[pGermany], False);
                     CheckPoints(pGermany, False);
                     end
                  else if stated = stAll then
                     begin
                     CheckPlace(PLACES[pUS], False);
                     CheckPoints(pUS, False);
                     end
                  else
                     begin
                     (* No country can be known: no zone and no points to expect. *)
                     CheckEquals('', Settings.My.Country, what + ': country');
                     if stated = stContinentOnly then
                        begin
                        CheckTrue(MyContinent = NorthAmerica, what + ': the station''s continent');
                        end;
                     end;

                  if away and ((origin in [orCreated, orReopened]) or
                               ((origin = orCorrected) and wrong)) then
                     begin
                     CheckEquals('', Settings.My.ResolvedState, what + ': no state');
                     CheckEquals('', Settings.My.ResolvedSection, what + ': no section');
                     CheckEquals('', Settings.My.ResolvedGrid, what + ': no grid');
                     end;
                  CheckEquals(before, StationSection, what + ': the station''s saved values');
               finally
                  LogStoreForgetFailureForTests;
                  log.Free;
               end;
               end;
            end;
         end;
   finally
      bench.Free;
   end;
end;

procedure TCallStationTests.RunAllTests;
begin
   Test_TheRule;
   Test_EveryCountryCanBeStated;
   Test_NoneIsNotAContinent;
   Test_TheStationsContinentIsNotTheLogs;
   Test_ValuesTypedInNewContestWin;
   Test_TheZoneStaysAZone;
   Test_TheFilesCallsign;
   Test_EveryCombination;
end;

end.
