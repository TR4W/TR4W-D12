unit uTestContestFactory;
{$I ..\..\src\tr4w.inc}

(*
  THE CONTEST FACTORY HAD NO UNIT COVERAGE OF ANY KIND BEFORE THIS FILE.
  Twenty-odd classes, and not one uContest unit in tr4w_unit_tests.lpr -- so
  the only thing that had ever looked at a contest class was
  test-contest-factory.sh, which compares the factory against the legacy case
  and therefore cannot see anything the legacy case never did.

  THAT MATTERS MOST FOR THE ACCESSORS, because of the failure mode CLAUDE.md
  note 9 describes: a getter nobody overrode returns a legal empty string, and
  an empty ADIF STATE field is indistinguishable from a contest that has none.
  The exhaustive pins below are what make a forgotten override a test failure
  rather than a quiet blank.

  IT CONSTRUCTS CLASSES THROUGH uContestRegistry AND NOT uContestFactory, on
  purpose. uContestFactory reads the program's globals -- LOGWIND's MyContinent
  and the settings model -- which is exactly the dependency uContestBase was
  built to keep out of a contest class. Going through the registry proves that
  property still holds: every class here is constructed and interrogated with
  no part of TR4W running.
*)

interface

uses
   SysUtils,
   (* GetADIFStateForQSO -- the worked station's ADIF STATE, asked of the
      class (M10 S6; per QSO since Q76/Q89). FIRST, so every later unit wins
      a shared name. *)
   uADIF,
   (* cpHIGH / cpLOW / cpQRP -- the entrant's CATEGORY-POWER. Before VC, so
      VC's names win wherever the two overlap. *)
   uSettingsModel,
   uTR4WTestFramework, VC, uContestBase, uContestRegistry,
   uContestStateQSOPartyBase,
   (* THE FAMILY BASES -- the whole list, for
      Test_EveryClassSitsOnTheBaseOrAFamily. *)
   uContestARRLDXBase, uContestARRLSSBase, uContestCQWWBase, uContestCQWPXBase,
   uContestNRAUBalticBase,
   uContestBARTGSprintBase,
   uContestRSGBRoLoBase,
   uContestCQ160Base,
   (* M2's in-state detection: the shipped .dom path and the key reader. *)
   Classes, uAppPaths, uDomFileKeys,
   (* ShippedDomDir -- the test binary's view of target\dom. *)
   uTestContestObjects,
   (* ContestsToWalk, NewContestLike, ContestWho -- the registry walk every
      cross-contest invariant here uses (Q108 S1). *)
   uTestRegisteredContests,
   (* InSameFederalOkrug -- the CQ-M rule lifted out of LOGSTUFF at M7b. *)
   uCallSignRoutines,
   (* HostStateCodes, IsADIFHostStateCode -- a party's host, one reading. *)
   uTestQSOPartyRules;

const
   (* THE TEN "RAREST OF NC" COUNTIES, TRANSCRIBED A SECOND TIME ON PURPOSE.

      A test that read NCRareCounties out of the class would assert that the
      class agrees with itself. These are typed from the sponsor's list at
      https://ncqsoparty.org/rules/ and each was checked against
      target\dom\nc_cty.dom.

      GRAHAM IS 'GRM'. 'GRA' is a different county, also in that file, and is
      asserted NOT rare below. *)
   NCRareCountyCodes: array[0..9] of string =
      ('CAB', 'GRM', 'VAN', 'MAC', 'DAV', 'CUR', 'PAM', 'ALL', 'PER', 'CAS');

type
   TContestFactoryTests = class(TTestCase)
   private
      procedure CheckCountyLineMaximum(aContest: ContestType; const aWhat: string;
                                       aMax: integer);
   protected
      procedure Test_EveryRegisteredContestConstructs;
      procedure Test_EveryStatePartyNamesItsState;
      procedure Test_CountyLineAllowedIsDerivedEverywhere;
      procedure Test_HostStateDerivationIsTheOneTable;
      procedure Test_FloridaIsAStatePartyWithATwoCountyLimit;
      procedure Test_MichiganForbidsCountyLine;
      procedure Test_BothPartiesScoreOnePhoneTwoCW;
      procedure Test_CountyCountValidationByContest;
      procedure Test_CountyCountIsInertWhereNoLimitIsKnown;
      procedure Test_ArktikaSpringScoresOnTheDomesticMultiplierQTH;
      procedure Test_ArktikaSpringOwnsTheNarrowCabrilloLine;
      procedure Test_ARRLDigiScoresByGridDistance;
      procedure Test_ARRLDigiScoresNothingWithoutBothGrids;
      procedure Test_TenStatePartiesScoreTheirLegacyArms;
      procedure Test_TenStatePartiesCountyLineMaxima;
      procedure Test_FourBespokeArmsScoreTheirLegacyShape;
      procedure Test_VirginiaScoresMarineAndAirMobileAtThree;
      procedure Test_NorthCarolinaBonusIsTheCurrentRules;
      procedure Test_NorthCarolinaAllowsTwoCounties;
      procedure Test_FourBespokeArmsCountyLineMaxima;
      procedure Test_NewYorkTranscribesItsArm;
      procedure Test_SalmonRunScoresTheCurrentRules;
      procedure Test_IdahoOwnsItsRules;
      procedure Test_IdahoCreditsOnlyItsSixBands;
      procedure Test_IdahoQRPScoresFiveOnEveryMode;
      procedure Test_FixedPointContestsTranscribeTheirArms;
      procedure Test_EveryQSOPartySplitsARoverCallOnExport;
      procedure Test_RoverSplitAndCountyLineDisagreeOnlyForTheKnownSeven;
      procedure Test_DummyContestScoresOnlyTheOverrides;
      procedure Test_ADIFIdsResolveOldAndNew;
      procedure Test_AContestHandleIsItsLegacyNumber;
      procedure Test_NoADIFIdIsClaimedTwice;
      procedure Test_NRAUAndJockWhiteRowsAreNotShifted;
      procedure Test_IdentityIsWhatTheExportersWroteBeforeM1;
      procedure Test_EveryContestResolvesItsOwnADIFId;
      procedure Test_OnlyRSGBRoloSharesACurrentADIFId;
      procedure Test_ZoneModeIsCQOrITUForEveryContest;
      procedure Test_FieldDayHasNoDXMultiplier;
      procedure Test_EveryQSOPartyNamesBothDomesticFiles;
      procedure Test_EveryDomesticFileAContestCanLoadExists;
      procedure Test_TheContestsThatSendTheSectionSaySo;
      procedure Test_ShippedDomFilePathHasItsSeparator;
      procedure Test_DomFileKeysAreEnumDOM2sRule;
      procedure Test_AnInStateStationIsFoundInItsCountyFile;
      procedure Test_ScoreQSORunsBandThenOverridesThenTheRule;
      procedure Test_EveryContestMarksDupesButTheTwoThatIgnoreThem;
      procedure Test_EveryClassSitsOnTheBaseOrAFamily;
      procedure Test_NRAUBalticIsOneContestInTwoModes;
      procedure Test_SprintSSBIsItsOwnContest;
      procedure Test_LocustScoresItsLegacyArm;
      procedure Test_JockWhiteScoresItsLegacyArm;
      procedure Test_CroatianNightPointsReadTheQSOsRecordedHour;
      procedure Test_UKEIDoublesByTheQSOsRecordedHour;
      procedure Test_ARRL160AsksTheDomesticCountryService;
      procedure Test_M7bContestsAreSiblingsOnTheBase;
      procedure Test_CQMOkrugRuleIsTheLiftedHelper;
      procedure Test_M7bBatch2ContestsAreSiblingsOnTheBase;
      procedure Test_PortableStationIsTheLiftedHelper;
      procedure Test_RoPoCoRunningsAreToldApartByMode;
      procedure Test_M7bBatch2ScoringEdges;
      procedure Test_UA4WAsksForMyCQZone;
      procedure Test_RSGB18AsksTheSheetReadOnly;
      procedure Test_RSGB18CountsAStationOncePerMode;
   public
      procedure RunAllTests; override;
   end;

implementation

(* Builds the registered class for aContest, or nil. The caller frees it --
   these are plain objects, not the factory's cached singleton.

   ITS STATION IS EMPTY BUT FOR A DOMESTIC TABLE THAT KNOWS EVERY QTH (Q107,
   2026-10-16): the QSOs these tests score are host-area QSOs, so a QSO
   party's host-area rule (out of state, InHostState False) credits them.
   uTestHostAreaRule is the suite about that rule. *)
function MakeContest(aContest: ContestType): TContestBase;
var
   cls: TContestClass;
begin
   Result := nil;
   cls := ContestClassFor(aContest);
   if cls <> nil then
      begin
      Result := cls.Create(ContestHandleOf(aContest));
      Result.SetStation(WithHostAreaTable(NoStation));
      end;
end;

(* A QSO's points from aContest, through ScoreQSO -- the one public scoring
   entry point, so the band check and the station's overrides run exactly as
   they do for the engine (M3; the PointsOnBand helper that reproduced that
   order here is gone with the reason for it).

   aBand defaults to Band160, the band a FillChar'd record carries, which is
   what every caller that names no band has always scored on. The record
   arrives holding 99 so a path that forgot to write the points cannot pass
   as a zero. *)
function PointsFor(aContest: TContestBase; aMode: ModeType;
                   aBand: BandType = Band160): integer;
var
   qso: ContestExchange;
begin
   qso.Clear;
   qso.Band := aBand;
   qso.Mode := aMode;
   qso.QSOPoints := 99;
   aContest.ScoreQSO(qso);
   Result := qso.QSOPoints;
end;

(* EVERY CLASS IS BUILT, not a sample. An abstract method somebody forgot to
   override is a run-time abstract-call error, and this is the only place that
   would meet it before an operator did. *)
procedure TContestFactoryTests.Test_EveryRegisteredContestConstructs;
var
   contests: TContestIdentityList;
   k: integer;
   obj: TContestBase;
   c: ContestType;
   classes, n: integer;
begin
   BeginTest('Test_EveryRegisteredContestConstructs');
   (* THE REGISTRY'S CONTESTS (Q108 S1). ContestsToWalk raises below a floor,
      because a registry that silently emptied would pass every loop in this
      file -- CLAUDE.md: a guard that reports "0 found" and passes is not a
      guard. *)
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := NewContestLike(contests[k], WithHostAreaTable(NoStation));
      try
         CheckTrue(obj.DisplayName <> '', 'DisplayName is blank for ' + ContestWho(obj));
         CheckTrue(obj.CabrilloName <> '', 'CabrilloName is blank for ' + ContestWho(obj));
      finally
         obj.Free;
         end;
      end;

   (* THE REGISTRY AND THE ENUM AGREE -- every legacy contest but "no
      contest" has a class. A contest unit that stopped being linked, or lost
      its registration, fails HERE, by name; this is what the hand-kept count
      of registered contests used to stand for. *)
   classes := 0;
   for c := Low(ContestType) to High(ContestType) do
      begin
      if c = DUMMYCONTEST then
         begin
         CheckTrue(ContestClassFor(c) = nil, 'no contest has no class');
         Continue;
         end;
      CheckTrue(ContestClassFor(c) <> nil, string(ContestTypeSA[c]) + ' has a registered class');
      inc(classes);
      end;
   (* PLUS EVERY CONTEST REGISTERED BY ID, which no enum walk can count. *)
   for k := 0 to High(contests) do
      begin
      if not ContestLegacyNumber(HandleOf(contests[k]), n) then
         begin
         inc(classes);
         end;
      end;
   CheckEquals(classes, Length(contests), 'the registry walk visits every registered contest');
end;

(* THE NOTE-9 PIN. A state QSO party whose GetHostState was never overridden
   would answer '' and the ADIF exporter would emit no STATE -- a legal-looking
   blank. TContestStateQSOPartyBase makes the getter abstract so that cannot
   compile; this proves the answer is also the right SHAPE, for every party
   present, and that nothing OUTSIDE the hierarchy claims to be one.

   THE SHAPE, RESTATED 2026-11-18 (issue 117) AS THE PROPERTY IT PROTECTS:
   every code HostState names is a two-letter ADIF primary subdivision (the
   USA, Alaska, Hawaii or Canada), so the export has a STATE to write. One
   code for a single-state party; SEVERAL, blank-separated, only for a party
   whose host area is several provinces -- and those are a CLOSED LIST,
   MULTI_PROVINCE_PARTIES, checked both ways, so a party cannot drift into
   naming several by accident and the list cannot outlive its members. *)
procedure TContestFactoryTests.Test_EveryStatePartyNamesItsState;
const
   (* THE PARTIES WHOSE HOST AREA IS SEVERAL PROVINCES. Atlantic Canada
      (issue 116, AC-QSO-PARTY) joins it with its class. *)
   MULTI_PROVINCE_PARTIES: array[0..1] of string = ('CP-QSO-PARTY', 'AC-QSO-PARTY');
var
   contests: TContestIdentityList;
   k: integer;
   obj: TContestBase;
   parties: integer;
   codes: THostStateCodes;
   c: integer;
   listed: boolean;
   handle: TContestHandle;
begin
   BeginTest('Test_EveryStatePartyNamesItsState');
   parties := 0;
   (* EVERY REGISTERED CONTEST, BY THE REGISTRY -- an invariant, so a
      contest registered by its id is held to it too (Q108 S1). *)
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := NewContestLike(contests[k], WithHostAreaTable(NoStation));
      try
         if obj is TContestStateQSOPartyBase then
            begin
            inc(parties);
            CheckTrue(obj.IsUSQSOParty,
                      ContestWho(obj) + ' is a state party class but'
                      + ' does not say so');
            codes := HostStateCodes(obj.HostState);
            CheckTrue(Length(codes) >= 1,
                      ContestWho(obj) + ' names no host state');
            for c := 0 to High(codes) do
               begin
               CheckTrue(IsADIFHostStateCode(codes[c]),
                         ContestWho(obj) + ' HostState holds ' + codes[c] +
                         ', not a two-letter ADIF state or province: ' + obj.HostState);
               end;
            listed := False;
            for c := 0 to High(MULTI_PROVINCE_PARTIES) do
               begin
               if ContestId(HandleOf(obj)) = MULTI_PROVINCE_PARTIES[c] then
                  begin
                  listed := True;
                  end;
               end;
            CheckEquals(Ord(listed), Ord(Length(codes) > 1),
                        ContestWho(obj) + ': several host codes exactly for a' +
                        ' listed multi-province party: ' + obj.HostState);
            end
         else if IsLegacyContest(obj, SEVENQP) then
            begin
            (* THE ONE EXCEPTION, AND IT IS A MULTI-STATE PARTY (M7b,
               2026-10-02). 7QP's row indexed QSOParties (P: 10), so set-up
               has always run the party head for it -- the in-state test,
               the in-state file, K/VE/KH6/KL -- and its class states that
               to keep it. It is NOT on the single-state base, whose
               out-of-state refusal and county-line rule assume one host
               state; and it names none, because '7th area' is not one. *)
            CheckTrue(obj.IsUSQSOParty, '7QP is a party to set-up, by its row');
            CheckEquals('', obj.HostState, '7QP has no single host state');
            end
         else if IsLegacyContest(obj, IN7QPNE) then
            begin
            (* THE SECOND, 2026-10-14: the composite of four parties (design
               7.14, 8.2r). Its row indexed QSOParties (P: 18), so set-up runs
               the party head for it, as it always did; it spans fourteen
               states and names none. *)
            CheckTrue(obj.IsUSQSOParty, 'IN7QPNE is a party to set-up, by its row');
            CheckEquals('', obj.HostState, 'IN7QPNE has no single host state');
            end
         else
            begin
            CheckFalse(obj.IsUSQSOParty,
                       ContestWho(obj) + ' claims to be a US QSO'
                       + ' party without being on the state-party base');
            end;
      finally
         obj.Free;
         end;
      end;

   CheckTrue(parties >= 2,
             'expected at least Florida and Michigan, found '
             + IntToStr(parties));

   (* AND THE LIST OUTLIVES NO MEMBER: each is registered, on the base, and
      names several codes. *)
   for c := 0 to High(MULTI_PROVINCE_PARTIES) do
      begin
      CheckTrue(FindContestById(MULTI_PROVINCE_PARTIES[c], handle),
                MULTI_PROVINCE_PARTIES[c] + ' is registered');
      obj := ContestIdentity(handle);
      CheckTrue(obj is TContestStateQSOPartyBase,
                MULTI_PROVINCE_PARTIES[c] + ' is a state party');
      CheckTrue(Length(HostStateCodes(obj.HostState)) > 1,
                MULTI_PROVINCE_PARTIES[c] + ' names several host codes');
      end;
end;

(* THE INVARIANT NY4I ASKED FOR: one stored value, two readings. The boolean is
   non-virtual so this cannot be violated by an override -- which is precisely
   why it is worth asserting: if somebody makes it virtual again, this fails.

   IT WALKS THE STATE QSO PARTIES AND NOT EVERY CONTEST, since 2026-09-29. The
   two accessors moved off TContestBase onto TContestStateQSOPartyBase, so the
   loop below no longer COMPILES for a contest that is not a party -- which is
   the guard, not an inconvenience. NY4I: "Arktika Spring is clearly not a qso
   party so I am not sure why that would be in the conversation of two
   counties." *)
procedure TContestFactoryTests.Test_CountyLineAllowedIsDerivedEverywhere;
var
   contests: TContestIdentityList;
   k: integer;
   obj: TContestBase;
   party: TContestStateQSOPartyBase;
   checked: integer;
begin
   BeginTest('Test_CountyLineAllowedIsDerivedEverywhere');
   checked := 0;
   (* EVERY REGISTERED CONTEST, BY THE REGISTRY -- an invariant, so a
      contest registered by its id is held to it too (Q108 S1). *)
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := NewContestLike(contests[k], WithHostAreaTable(NoStation));
      try
         if not (obj is TContestStateQSOPartyBase) then
            begin
            Continue;
            end;
         party := TContestStateQSOPartyBase(obj);
         inc(checked);
         CheckTrue(party.CountyLineAllowed = (party.CountyLineCountiesMax > 0),
                   ContestWho(obj)
                   + ': CountyLineAllowed disagrees with the count');
      finally
         obj.Free;
         end;
      end;

   (* A FLOOR: a loop that checked nothing would pass silently. *)
   CheckTrue(checked >= 2,
             'expected at least Florida and Michigan, checked '
             + IntToStr(checked));
end;

(* PROVES THE DRIFT FIX. PostUnit and uADIF each carried a hand-typed 13-arm
   case mapping a QSO party to its state, and New York was in neither -- so its
   ADIF export emitted no STATE at all. The derivation read ContestsArray's P
   index (VC.USQSOPartyStateName) until M10 S6; since then each party states
   its HostState, and uADIF.GetStateForContest -- what export writes -- asks
   the class's QSOPartyArea and keeps it only when it is two letters, which is
   exactly what the table read answered.

   BRITISH COLUMBIA IS THE ONE PLACE THE TWO DIFFERED. The class states
   HostState 'BC'; its area, and the table's StateName, is 'VE7', so export
   wrote no STATE for BCQP until NY4I answered Q89 (2026-10-16). Since
   Q76/Q89 the STATE is the WORKED station's, through the class's
   ADIFWorkedStationState: a host county gives the host's state, BC's
   included, and BC writes no CNTY. *)

(* A QSO with a worked station in a host county -- a three-letter key, which
   no state or province key is, CountryID K. *)
function HostCountyQSO(aContest: ContestType): ContestExchange;
begin
   Result.Clear;
   Result.ceContest := ContestHandleOf(aContest);
   Result.Callsign := 'K1ABC';
   Result.QTHString := 'XYZ';
   Result.DomesticQTH := 'XYZ';
   Result.QTH.CountryID := 'K';
end;

procedure TContestFactoryTests.Test_HostStateDerivationIsTheOneTable;
begin
   BeginTest('Test_HostStateDerivationIsTheOneTable');
   CheckEquals('FL', ContestIdentity(FLORIDAQSOPARTY).HostState, 'Florida');
   CheckEquals('MI', ContestIdentity(MICHQSOPARTY).HostState, 'Michigan');
   CheckEquals('CA', ContestIdentity(CALQSOPARTY).HostState, 'California');

   (* Present in QSOParties, absent from BOTH hand-typed copies. *)
   CheckEquals('NY', ContestIdentity(NYQP).HostState,
               'New York -- the omission the derivation fixes');

   (* Not a state QSO party at all. *)
   CheckEquals('', ContestIdentity(CQWWCW).HostState, 'CQ WW CW has no host state');
   CheckEquals('', ContestIdentity(ARRLFIELDDAY).HostState, 'Field Day has none');

   (* WHAT ADIF EXPORT WRITES FOR A WORKED STATION IN A HOST COUNTY -- the
      worked station's state since Q76/Q89 (2026-10-16), which for a host
      county is the host's. The whole rule is pinned in
      uTestContestExport.Test_ADIFStateIsTheWorkedStations. *)
   CheckEquals('FL', GetADIFStateForQSO(HostCountyQSO(FLORIDAQSOPARTY)), 'export: Florida');
   CheckEquals('NY', GetADIFStateForQSO(HostCountyQSO(NYQP)), 'export: New York');
   CheckEquals('', GetADIFStateForQSO(HostCountyQSO(CQWWCW)), 'export: CQ WW CW writes no STATE');
   CheckEquals('', GetADIFStateForQSO(HostCountyQSO(SEVENQP)),
               'export: XYZ is not a 7QP county (its keys lead with the state)');
   CheckEquals('BC', ContestIdentity(BCQP).HostState, 'British Columbia states BC');
   CheckEquals('BC', GetADIFStateForQSO(HostCountyQSO(BCQP)),
               'export: BCQP writes STATE BC since Q89 (no CNTY)');
end;

procedure TContestFactoryTests.Test_FloridaIsAStatePartyWithATwoCountyLimit;
var
   obj: TContestBase;
begin
   BeginTest('Test_FloridaIsAStatePartyWithATwoCountyLimit');
   obj := MakeContest(FLORIDAQSOPARTY);
   CheckTrue(obj <> nil, 'Florida QSO Party has no registered class');
   try
      CheckTrue(obj is TContestStateQSOPartyBase,
                'Florida is not on the state-party base');
      CheckEquals('FL', obj.HostState, 'Florida host state');
      CheckEquals('Florida QSO Party', obj.DisplayName, 'Florida display name');
      CheckEquals('FCG-FQP', obj.CabrilloName, 'Florida Cabrillo name');
      CheckTrue(obj.IsUSQSOParty, 'Florida is a US QSO party');

      (* From the published rules: "Florida stations on a county line (maximum
         of two counties) may be claimed as a separate QSO and multiplier from
         each county."

         READ THROUGH THE PARTY BASE, because that is where the county-line
         accessors live -- a plain TContestBase reference cannot ask. *)
      CheckEquals(2, TContestStateQSOPartyBase(obj).CountyLineCountiesMax,
                  'Florida allows two counties');
      CheckTrue(TContestStateQSOPartyBase(obj).CountyLineAllowed,
                'Florida allows county-line operation');
   finally
      obj.Free;
      end;
end;

(* THE FIRST DEFECT THE FACTORY CAUGHT, PINNED IN BOTH DIRECTIONS.

   Michigan's rules: "No station may claim simultaneous operation in more than
   one county, state, or province." ContestsArray said CountyLineAllowed: True,
   which was wrong -- and the flag was not inert, because ADIF import used it
   to suppress dupe flagging when a call reappears on the same band and mode
   with a different QTH. Import asks the class since M10 S7.

   BOTH VALUES ARE ASSERTED ON PURPOSE. Michigan forbids a county line and
   still splits a rover's call on ADIF export: a rover is not a county line.
   The split was the deleted row's True until NY4I answered Q90 (2026-10-14);
   it is every QSO party's answer now, on TContestStateQSOPartyBase. *)
procedure TContestFactoryTests.Test_MichiganForbidsCountyLine;
var
   obj: TContestBase;
begin
   BeginTest('Test_MichiganForbidsCountyLine');
   CheckTrue(ContestSplitsRoverCallOnExport(ContestHandleOf(MICHQSOPARTY)),
             'Michigan splits a rover''s call on export -- every QSO party '
             + 'does since Q90');

   obj := MakeContest(MICHQSOPARTY);
   CheckTrue(obj <> nil, 'Michigan QSO Party has no registered class');
   try
      CheckTrue(obj is TContestStateQSOPartyBase,
                'Michigan is not on the state-party base');
      CheckEquals('MI', obj.HostState, 'Michigan host state');
      CheckEquals('Michigan QSO Party', obj.DisplayName, 'Michigan display name');
      CheckEquals('MI-QSO-PARTY', obj.CabrilloName, 'Michigan Cabrillo name');
      CheckEquals(0, TContestStateQSOPartyBase(obj).CountyLineCountiesMax,
                  'Michigan forbids simultaneous operation in two counties');
      CheckFalse(TContestStateQSOPartyBase(obj).CountyLineAllowed,
                 'the derived boolean must follow the count, not the array');
   finally
      obj.Free;
      end;
end;

(* THE THIRD NUMBER IS THE ONE THAT WOULD BE WRONG SILENTLY. The legacy arm is
   `if Mode = CW then 2 else 1`, so DIGITAL scores the PHONE value -- a
   CW-versus-not model reproduces nine arms and quietly breaks the tenth. *)
procedure TContestFactoryTests.Test_BothPartiesScoreOnePhoneTwoCW;
var
   obj: TContestBase;
begin
   BeginTest('Test_BothPartiesScoreOnePhoneTwoCW');
   (* FLORIDA LEFT THIS TEST AT #88 round 2 (2026-10-26): "No digital QSOs are
      allowed in the FQP" and "No 160 or 80 meters" -- its points are pinned
      in uTestContestFloridaQP. *)
   obj := MakeContest(MICHQSOPARTY);
   try
      (* 20 m: Michigan credits 80-10 m only ("CW and SSB on 80, 40, 20, 15
         and 10 meters"), and no digital mode, so digital scores nothing. *)
      CheckEquals(2, PointsFor(obj, CW, Band20), 'Michigan CW');
      CheckEquals(1, PointsFor(obj, Phone, Band20), 'Michigan phone');
      CheckEquals(0, PointsFor(obj, Digital, Band20),
                  'Michigan has no digital mode (CW and SSB only)');
      CheckEquals(0, PointsFor(obj, CW, Band160), 'Michigan has no 160 m');
   finally
      obj.Free;
      end;
end;

(* THE VALIDATOR TAKES A COUNT, NEVER A LIST. That is the design rule, and this
   is the test that would have to change first if anybody widened the seam.

   IT IS CALLED ValidateQTHCount NOW, on TContestBase, because LOGSTUFF asks it
   about every contest and most contests have no counties. Only a state QSO
   party overrides it, and only a state QSO party can refuse. *)
procedure TContestFactoryTests.Test_CountyCountValidationByContest;
var
   obj: TContestBase;
   msg: string;
begin
   BeginTest('Test_CountyCountValidationByContest');

   obj := MakeContest(FLORIDAQSOPARTY);
   try
      CheckTrue(obj.ValidateQTHCount(1, msg), 'Florida: one county');
      CheckEquals('', msg, 'Florida: no message when accepted');
      CheckTrue(obj.ValidateQTHCount(2, msg),
                'Florida: a county line is two');
      CheckFalse(obj.ValidateQTHCount(3, msg),
                 'Florida: three counties is too many');
      CheckTrue(msg <> '', 'Florida: a refusal must say why');
   finally
      obj.Free;
      end;

   obj := MakeContest(MICHQSOPARTY);
   try
      (* ZERO MEANS NO COUNTY LINE, NOT NO COUNTY. Every domestic exchange
         names one, so one must always pass even where the maximum is zero. *)
      CheckTrue(obj.ValidateQTHCount(1, msg),
                'Michigan: one county is the normal case');
      CheckFalse(obj.ValidateQTHCount(2, msg),
                 'Michigan: no simultaneous operation in two counties');
      CheckTrue(msg <> '', 'Michigan: a refusal must say why');
   finally
      obj.Free;
      end;
end;

(* THE REGRESSION THIS TEST NOW EXISTS TO PREVENT, AND IT IS NOT HYPOTHETICAL.

   While the county-line rule lived on TContestBase, the inherited maximum read
   ContestsArray's CountyLineAllowed boolean -- and a row without that field
   answered ZERO, which REFUSES a second QTH. So the moment a contest acquired a
   class of any kind, LOGSTUFF.ApplyFirstQTHAndQueueRest started rejecting a
   two-QTH exchange for it, for a contest that has nothing to do with counties.
   Arktika Spring hit exactly that on the day it was moved, and the comment at
   the LOGSTUFF call site claimed the opposite in terms.

   THE BASE NOW ALWAYS PASSES, so all three of these are the same answer:
   a contest with no class, a contest with a class that is not a QSO party, and
   TR4W before the factory existed.

   THIS ALSO USED TO ASSERT CALIFORNIA'S UNLIMITED COUNT THROUGH A PLAIN
   TContestBase, which no longer compiles -- the accessors are on the party
   base. That assertion moved to the party base's own default, exercised by
   Florida and Michigan above and by the unlimited-by-default rule they
   override. *)
procedure TContestFactoryTests.Test_CountyCountIsInertWhereNoLimitIsKnown;
var
   obj: TContestBase;
   msg: string;
begin
   BeginTest('Test_CountyCountIsInertWhereNoLimitIsKnown');

   (* A CONTEST WITH NO CLASS AT ALL -- what the program does for most of the
      table. TContestBase stands in for it here exactly as it does at run time.

      IT USED TO BE CALQSOPARTY AND CANNOT BE ANY MORE: California acquired a
      class on 2026-09-29, and a state party with a stated maximum is the one
      kind of contest that CAN refuse. The New York QSO Party is a genuine
      single-state party with no class yet, so it is what the program still
      does for the majority of the table. Its four-county assertion is the same
      one, made where it is still true. *)
   obj := TContestBase.Create(ContestHandleOf(NYQP));
   try
      CheckTrue(obj.ValidateQTHCount(3, msg), 'no class: three QTHs pass');
      CheckTrue(obj.ValidateQTHCount(4, msg),
                'no class: a four-county junction passes');
      CheckEquals('', msg, 'nothing is refused, so nothing is said');
   finally
      obj.Free;
      end;

   obj := TContestBase.Create(ContestHandleOf(CQWWCW));
   try
      CheckTrue(obj.ValidateQTHCount(1, msg), 'one QTH is always fine');
      CheckTrue(obj.ValidateQTHCount(2, msg),
                'CQ WW has no QTH-count rule, so it states none');
   finally
      obj.Free;
      end;

   (* AND THE TWO CONTESTS THE DEFECT WAS FOUND ON. Both have classes, neither
      is a QSO party, and both must accept what TR4W accepted before they were
      moved. *)
   obj := MakeContest(ARKTIKA_SPRING);
   CheckTrue(obj <> nil, 'Arktika Spring has no registered class');
   try
      CheckTrue(obj.ValidateQTHCount(2, msg),
                'Arktika Spring must still accept a two-QTH exchange');
      CheckEquals('', msg, 'Arktika Spring: nothing refused, nothing said');
      CheckFalse(obj is TContestStateQSOPartyBase,
                 'Arktika Spring is not a QSO party and must not be one');
   finally
      obj.Free;
      end;

   obj := MakeContest(ARRLDIGI);
   try
      CheckTrue(obj.ValidateQTHCount(2, msg),
                'ARRL Digital must still accept a two-QTH exchange');
      CheckFalse(obj is TContestStateQSOPartyBase,
                 'ARRL Digital is not a QSO party and must not be one');
   finally
      obj.Free;
      end;

   (* Field Day likewise -- it lost a county override in the same change. *)
   obj := MakeContest(ARRLFIELDDAY);
   try
      CheckTrue(obj.ValidateQTHCount(2, msg),
                'ARRL Field Day has no QTH-count rule either');
   finally
      obj.Free;
      end;
end;

(* ---------------------------------------------------------------------------
   ARKTIKA SPRING
   ------------------------------------------------------------------------ *)

(* THREE POINTS FOR A DOMESTIC MULTIPLIER QTH, ONE FOR EVERYTHING ELSE.

   THE FIELD IS DomMultQTH AND NOT DomesticQTH, and that is what this pins. The
   two are separate fields on ContestExchange and the legacy arm reads the
   multiplier one; a class that reached for the more familiar DomesticQTH would
   score every QSO of a log the same way as long as the two happened to agree,
   and nothing in the corpus would say otherwise. So the second case below sets
   DomesticQTH WITHOUT DomMultQTH and requires one point -- it is the assertion
   that fails if the wrong field is read. *)
procedure TContestFactoryTests.Test_ArktikaSpringScoresOnTheDomesticMultiplierQTH;
var
   obj: TContestBase;
   qso: ContestExchange;
begin
   BeginTest('Test_ArktikaSpringScoresOnTheDomesticMultiplierQTH');
   obj := MakeContest(ARKTIKA_SPRING);
   CheckTrue(obj <> nil, 'Arktika Spring has no registered class');
   try
      qso.Clear;
      qso.Mode := CW;
      qso.DomMultQTH := 'AR';
      obj.ScoreQSO(qso);
      CheckEquals(3, qso.QSOPoints, 'a domestic multiplier QTH is three points');

      qso.Clear;
      qso.Mode := CW;
      qso.DomesticQTH := 'AR';
      obj.ScoreQSO(qso);
      CheckEquals(1, qso.QSOPoints,
                  'the rule reads DomMultQTH, not DomesticQTH');

      qso.Clear;
      qso.Mode := Phone;
      obj.ScoreQSO(qso);
      CheckEquals(1, qso.QSOPoints, 'no domestic multiplier QTH is one point');

      (* MODE DOES NOT ENTER INTO IT, which is worth pinning because most of
         the arms around this one are mode-shaped. *)
      qso.Clear;
      qso.Mode := Digital;
      qso.DomMultQTH := 'AR';
      obj.ScoreQSO(qso);
      CheckEquals(3, qso.QSOPoints, 'digital scores the same three points');
   finally
      obj.Free;
      end;
end;

(* THE NARROWER CABRILLO QSO LINE, which used to be an `if Contest =
   ARKTIKA_SPRING` in PostUnit. Every other contest -- class or no class --
   must still get the default, so both halves are asserted: a base object
   standing in for a contest nobody has moved, and a moved contest that does
   not override. *)
procedure TContestFactoryTests.Test_ArktikaSpringOwnsTheNarrowCabrilloLine;
var
   obj: TContestBase;
begin
   BeginTest('Test_ArktikaSpringOwnsTheNarrowCabrilloLine');
   obj := MakeContest(ARKTIKA_SPRING);
   try
      CheckEquals('%s%-12s%-10s%-10s' + #13#10, obj.CabrilloQSOLineFormat,
                  'Arktika Spring uses the four-argument layout');
   finally
      obj.Free;
      end;

   obj := TContestBase.Create(ContestHandleOf(CQWWCW));
   try
      CheckEquals(CabrilloQSOLineFormatDefault, obj.CabrilloQSOLineFormat,
                  'the base answers the default layout');
   finally
      obj.Free;
      end;

   obj := MakeContest(FLORIDAQSOPARTY);
   try
      CheckEquals(CabrilloQSOLineFormatDefault, obj.CabrilloQSOLineFormat,
                  'a moved contest that does not override keeps the default');
   finally
      obj.Free;
      end;
end;

(* ---------------------------------------------------------------------------
   ARRL INTERNATIONAL DIGITAL
   ------------------------------------------------------------------------ *)

(* ONE POINT PER 500 KM BEGUN, PLUS ONE; TWO FOR THE SAME GRID.

   THE KNOWN DISTANCE IS TYPED SINCE 2026-12-14: the sponsor states the
   geometry (square centres) and the sphere is the one default sphere, so the
   points are pinned outright (the sponsor's own example is pinned in
   uTestGridDistanceScoring).

   THE SAME-GRID CASE IS THE ONE THE LEGACY ARM SPECIAL-CASES:
   the distance is 0 for two equal grids, so the general rule
   would give Ceil(0)+1 = 1, and the contest says 2. A class that dropped the
   special case would be wrong by exactly one point on every in-grid QSO and
   would still look arithmetically sane. *)
procedure TContestFactoryTests.Test_ARRLDigiScoresByGridDistance;
var
   obj: TContestBase;
   station: TStationContext;
   qso: ContestExchange;
begin
   BeginTest('Test_ARRLDigiScoresByGridDistance');
   obj := MakeContest(ARRLDIGI);
   CheckTrue(obj <> nil, 'ARRL Digital has no registered class');
   try
      FillChar(station, SizeOf(station), 0);
      station.MyGrid := 'EL88';
      obj.SetStation(station);

      qso.Clear;
      qso.Mode := Digital;
      qso.QTHString := 'EL88';
      qso.DomesticQTH := 'EL88';
      obj.ScoreQSO(qso);
      CheckEquals(2, qso.QSOPoints, 'a station in our own grid is two points');

      qso.Clear;
      qso.Mode := Digital;
      qso.QTHString := 'CM87';
      qso.DomesticQTH := 'CM87';
      obj.ScoreQSO(qso);
      (* EL88 to CM87 is 3831.45 km between the square centres on the
         default sphere (2026-12-14): 1 + Ceil(7.66) = 9. *)
      CheckEquals(9, qso.QSOPoints, 'one point per 500 km begun, plus one');

      (* A SHORT HOP IS THE OTHER END OF THE SAME RULE: under 500 km scores the
         plus-one alone, which is 2 -- the same number as the same-grid case
         and arrived at a different way. *)
      qso.Clear;
      qso.Mode := Digital;
      qso.QTHString := 'EL98';
      qso.DomesticQTH := 'EL98';
      obj.ScoreQSO(qso);
      (* EL88 to EL98 is 195.45 km between the centres. *)
      CheckEquals(2, qso.QSOPoints, 'under 500 km is the plus-one alone');
   finally
      obj.Free;
      end;
end;

(* THE GUARD, AND IT SCORES ZERO RATHER THAN FALLING THROUGH.

   The legacy arm has NO else: CalculateQSOPoints zeroes QSOPoints on entry and
   the arm simply does not run. That is easy to reproduce by accident and easy
   to break by accident -- a path that left the record alone would hand back
   whatever the caller had in it, which is why the record below arrives holding
   99. Since M3 ScoreQSO zeroes the points before it asks the class, exactly as
   the engine always did, so the 99 now pins that step of the entry point as
   well as the class's guard. Both guards are pinned: no grid of ours, and no
   domestic QTH of theirs. *)
procedure TContestFactoryTests.Test_ARRLDigiScoresNothingWithoutBothGrids;
var
   obj: TContestBase;
   station: TStationContext;
   qso: ContestExchange;
begin
   BeginTest('Test_ARRLDigiScoresNothingWithoutBothGrids');
   obj := MakeContest(ARRLDIGI);
   try
      (* OUR grid missing. *)
      FillChar(station, SizeOf(station), 0);
      station.MyGrid := '';
      obj.SetStation(station);

      qso.Clear;
      qso.Mode := Digital;
      qso.QTHString := 'CM87';
      qso.DomesticQTH := 'CM87';
      qso.QSOPoints := 99;
      obj.ScoreQSO(qso);
      CheckEquals(0, qso.QSOPoints, 'no grid of ours scores zero, not 99');

      (* THEIR domestic QTH missing, ours present. *)
      FillChar(station, SizeOf(station), 0);
      station.MyGrid := 'EL88';
      obj.SetStation(station);

      qso.Clear;
      qso.Mode := Digital;
      qso.QTHString := 'CM87';
      qso.QSOPoints := 99;
      obj.ScoreQSO(qso);
      CheckEquals(0, qso.QSOPoints,
                  'the guard is on DomesticQTH, and it scores zero');
   finally
      obj.Free;
      end;
end;

(* ---------------------------------------------------------------------------
   THE ROW, MOVED INTO THE CLASS
   ------------------------------------------------------------------------ *)

(* ---------------------------------------------------------------------------
   THE TEN STATE QSO PARTIES MOVED ON 2026-09-29
   ------------------------------------------------------------------------ *)

(* EVERY ONE OF THEM IS PINNED IN DIGITAL, AND THAT IS THE POINT OF THE TEST.

   All four point methods these ten use were written in LOGSTUFF as either a
   bare assignment or `if Mode = CW then X else Y`. The two-branch shape gives
   DIGITAL the PHONE value -- checked arm by arm in logstuff.pas, because some
   arms elsewhere in that case were written `if Mode = PHONE then X else Y` and
   hand digital the CW value instead. (The case was deleted at M10 S3; see git
   history or the D7 tree.) Nothing distinguishes the two by
   inspection of the class, so the digital case is asserted for all ten rather
   than for the ones that look interesting.

   THE FLAT METHODS ARE ASSERTED IN DIGITAL TOO. ThreePointsPerQSO and
   TwoPointsPerQSO cannot get it wrong today, and the assertion is what would
   catch somebody "tidying" three equal numbers into a mode test later. *)
procedure TContestFactoryTests.Test_TenStatePartiesScoreTheirLegacyArms;

   procedure CheckPoints(aContest: ContestType; const aWhat: string;
                         aCW, aPhone, aDigital: integer);
   var
      obj: TContestBase;
   begin
      obj := MakeContest(aContest);
      CheckTrue(obj <> nil, aWhat + ' has no registered class');
      if obj = nil then
         begin
         Exit;
         end;
      try
         CheckEquals(aCW, PointsFor(obj, CW), aWhat + ' CW');
         CheckEquals(aPhone, PointsFor(obj, Phone), aWhat + ' phone');
         CheckEquals(aDigital, PointsFor(obj, Digital),
                     aWhat + ' digital -- the third argument to FixedModePoints');
      finally
         obj.Free;
         end;
   end;

begin
   BeginTest('Test_TenStatePartiesScoreTheirLegacyArms');

   (* CALIFORNIA AND MISSOURI LEFT THIS LIST AT #88 (2026-10-26): their
      sponsors' 2026 points (California 3/3 with no digital, Missouri 2/1/2)
      are no longer the legacy arms, and are pinned in their own units,
      uTestContestCaliforniaQP and uTestContestMissouriQP. *)

   (* TwoPointsPerQSO: RXData.QSOPoints := 2, whatever the mode -- but
      Indiana credits no digital since NY4I's ruling of 2026-11-20 ("Digital
      not allowed"), so its digital QSO is an X-QSO and scores 0. *)
   CheckPoints(INQSOPARTY, 'Indiana', 2, 2, 0);
   (* COLORADO LEFT THIS LIST 2026-12-20: PointsFor's default band is 160 m,
      which its 2026 rules do not credit. Its points are pinned on credited
      bands in uTestContestColoradoQP. *)
   (* MINNESOTA LEFT THIS LIST AT #193 (2026-11-04): its sponsor's 2027
      points are CW 3, Phone 2, and digital is no mode of the contest.
      Pinned in uTestContestMinnesotaQP. *)

   (* OHIO LEFT THIS LIST at the 2026-11-20 audit: "CW and SSB" -- a digital
      QSO is no mode of the contest. Pinned in uTestContestOhioQP. *)
   (* ARIZONA LEFT THIS LIST at the 2026-11-20 audit: "MODES: CW, Phone" --
      a digital QSO is no mode of the contest. Pinned in
      uTestContestArizonaQP. *)

   (* WISCONSIN LEFT THIS LIST AT #88 round 2 (2026-10-26): its sponsor
      scores digital 2, not the phone value. Pinned in
      uTestContestWisconsinQP. *)

   (* THE 2026 RULES (2026-11-20 audit): Tennessee "3 points per QSO
      regardless of mode"; Texas "three (3) points per CW and other digital
      mode" and two per phone. Also pinned in their own test units. *)
   CheckPoints(TENNESSEEQSOPARTY, 'Tennessee', 3, 3, 3);
   CheckPoints(TEXASQSOPARTY, 'Texas', 3, 2, 3);
end;

(* THE COUNTY-LINE RULE FOR THE TEN, AND THE ASYMMETRY IS DELIBERATE.

   EXACTLY TWO OF THEM HAVE A NUMBER, because exactly two have been looked up
   in a sponsor's published rules: California four and Indiana two. The other
   eight inherit CountyLineCountiesUnlimited, which is what TR4W does today --
   nothing in the program has ever counted the queued counties.

   SO THE EIGHT ARE ASSERTED AS *UNCHANGED BEHAVIOUR*, not as a decision. A
   number must never be derived from ContestsArray's CountyLineAllowed boolean:
   it carries no limit, and reading its False arm as zero is the defect that
   made a contest start refusing a two-QTH exchange the moment it got a class.
   Arizona is the sharp case -- its row has no such field at all, so the flag
   reads False, and that means UNKNOWN rather than none. *)
procedure TContestFactoryTests.Test_TenStatePartiesCountyLineMaxima;
var
   party: TContestStateQSOPartyBase;
   msg: string;

   function PartyFor(aContest: ContestType;
                     const aWhat: string): TContestStateQSOPartyBase;
   var
      obj: TContestBase;
   begin
      Result := nil;
      obj := MakeContest(aContest);
      CheckTrue(obj <> nil, aWhat + ' has no registered class');
      if obj = nil then
         begin
         Exit;
         end;
      CheckTrue(obj is TContestStateQSOPartyBase,
                aWhat + ' is not on the state-party base');
      if not (obj is TContestStateQSOPartyBase) then
         begin
         obj.Free;
         Exit;
         end;
      Result := TContestStateQSOPartyBase(obj);
   end;

   (* The eight with no established number: unlimited, and a four-county
      junction must still be accepted exactly as it was before the move. *)
   procedure CheckUnlimited(aContest: ContestType; const aWhat: string);
   var
      party: TContestStateQSOPartyBase;
      msg: string;
   begin
      party := PartyFor(aContest, aWhat);
      if party = nil then
         begin
         Exit;
         end;
      try
         CheckEquals(CountyLineCountiesUnlimited, party.CountyLineCountiesMax,
                     aWhat + ' has no established maximum and must inherit'
                     + ' unlimited');
         CheckTrue(party.CountyLineAllowed,
                   aWhat + ': unlimited must read as allowed');
         CheckTrue(party.ValidateQTHCount(4, msg),
                   aWhat + ': a four-county junction must still pass');
         CheckEquals('', msg, aWhat + ': nothing refused, so nothing said');
      finally
         party.Free;
         end;
   end;

begin
   BeginTest('Test_TenStatePartiesCountyLineMaxima');

   (* CALIFORNIA -- FOUR. NY4I, 2026-09-29: "4 since that is the intersection
      of 4 counties with common 90 degree angle borders." *)
   party := PartyFor(CALQSOPARTY, 'California');
   if party <> nil then
      begin
      try
         CheckEquals(4, party.CountyLineCountiesMax, 'California allows four');
         CheckTrue(party.CountyLineAllowed, 'California allows a county line');
         CheckTrue(party.ValidateQTHCount(4, msg),
                   'California: a four-county junction is the rule');
         CheckEquals('', msg, 'California: four is accepted silently');
         CheckFalse(party.ValidateQTHCount(5, msg),
                    'California: five counties cannot meet at a point');
         CheckTrue(msg <> '', 'California: a refusal must say why');
      finally
         party.Free;
         end;
      end;

   (* INDIANA -- TWO. NY4I, 2026-09-29: "Indiana qso party allows 2 counties
      max at once." *)
   party := PartyFor(INQSOPARTY, 'Indiana');
   if party <> nil then
      begin
      try
         CheckEquals(2, party.CountyLineCountiesMax, 'Indiana allows two');
         CheckTrue(party.CountyLineAllowed, 'Indiana allows a county line');
         CheckTrue(party.ValidateQTHCount(2, msg),
                   'Indiana: two counties at once');
         CheckEquals('', msg, 'Indiana: two is accepted silently');
         CheckFalse(party.ValidateQTHCount(3, msg),
                    'Indiana: three counties is too many');
         CheckTrue(msg <> '', 'Indiana: a refusal must say why');
      finally
         party.Free;
         end;
      end;

   (* THE ONES WITH NO ESTABLISHED NUMBER -- all of them, not a sample, since
      each one is an independent opportunity to have invented a limit. *)
   CheckUnlimited(COLORADOQSOPARTY, 'Colorado');
   (* MINNESOTA LEFT THIS LIST AT #193: "Rovers may operate simultaneously
      from up to 2 counties" (2027) -- two, pinned in
      uTestContestMinnesotaQP. *)
   CheckUnlimited(MOQSOPARTY, 'Missouri');
   (* OHIO LEFT THIS LIST at the 2026-11-20 audit: "No station may claim
      simultaneous operation in more than one county" -- zero, pinned in
      uTestContestOhioQP. *)
   (* WISCONSIN LEFT THIS LIST AT #88 round 2: "Mobiles or portables may not
      sit on a county line" -- zero, pinned in uTestContestWisconsinQP. *)
   (* TENNESSEE LEFT THIS LIST (2026-11-20): "Three and four county lines may
      not be run simultaneously" -- two, pinned in uTestContestTennesseeQP. *)
   CheckUnlimited(TEXASQSOPARTY, 'Texas');
   CheckUnlimited(ArizonaQsoParty, 'Arizona');
end;

(* THE FOUR PARTIES WITH A POINT METHOD OF THEIR OWN, MOVED 2026-09-29.

   EVERY ONE OF THEM TESTS PHONE-VERSUS-NOT, WHICH IS THE INVERTED SHAPE. The
   ten parties moved before these mostly test CW-versus-not, so their digital
   QSOs score the PHONE number. Here digital scores the CW number -- 4 for
   British Columbia, 2 for Pennsylvania, 5 for North Carolina's own three-way
   split, 2 for Virginia.

   SO THE DIGITAL ASSERTION IS THE ONE THAT EARNS ITS KEEP. A class written
   from the habit of the previous batch reproduces the phone and CW arms
   perfectly and is silently wrong about every digital contact -- and no other
   gate in this tree would see it: the golden corpus is blind to scoring, and
   test-contest-factory.sh only rescores logs that happen to contain a digital
   QSO in one of these four contests. *)
procedure TContestFactoryTests.Test_FourBespokeArmsScoreTheirLegacyShape;

   procedure CheckPoints(aContest: ContestType; const aWhat: string;
                         aCW, aPhone, aDigital: integer);
   var
      obj: TContestBase;
   begin
      obj := MakeContest(aContest);
      CheckTrue(obj <> nil, aWhat + ' has no registered class');
      if obj = nil then
         begin
         Exit;
         end;
      try
         CheckEquals(aCW, PointsFor(obj, CW), aWhat + ' CW');
         CheckEquals(aPhone, PointsFor(obj, Phone), aWhat + ' phone');
         CheckEquals(aDigital, PointsFor(obj, Digital),
                     aWhat + ' digital -- takes the CW value, not the phone one');
      finally
         obj.Free;
         end;
   end;

begin
   BeginTest('Test_FourBespokeArmsScoreTheirLegacyShape');

   (* BRITISH COLUMBIA LEFT THIS LIST AT #88 (2026-10-26): "Contest modes:
      Phone and CW", so a digital QSO is an X-QSO, not 4 points. Its points
      are pinned in uTestContestBritishColumbiaQP. *)

   (* PAQSOPointMethod: if Mode = PHONE then 1 else 2. *)
   (* Digital scores 0 since the 2026-11-20 audit: the sponsor's rules name no digital mode (UsesMode). *)
   CheckPoints(PAQSOPARTY, 'Pennsylvania', 2, 1, 0);

   (* NCQSOPointMethod: phone 2, CW 3, digital 5 -- three distinct numbers,
      before any bonus. PointsFor zeroes the whole exchange, so the callsign
      and the DomesticQTH are blank and neither bonus fires. *)
   (* NORTH CAROLINA LEFT THIS CHECK at the 2026-11-20 audit: PointsFor's
      default band is 160 m, which the sponsor does not credit ("No 160").
      Its points are pinned on 20 m in Test_NorthCarolinaBonusIsTheCurrentRules
      and uTestContestNorthCarolinaQP. *)

   (* VAQSOPointMethod: phone 1, else marine/air mobile 3, else 2. A blank
      callsign is not marine, so this is the plain case. *)
   CheckPoints(VAQP, 'Virginia', 2, 1, 2);
end;

(* VIRGINIA'S THIRD ARM -- THE SPONSOR'S, SINCE 2026-11-20.

   D7's chain was `if PHONE then 1 else if MarineOrAirMobileStation then 3
   else 2`: /AM and /MM paid three on CW and digital. The sponsor's rules
   say "3 points per contact made with a Virginia Mobile, Expedition, or
   Rover" and nothing about air or maritime mobiles, and NY4I ruled "Check
   rules" -- so the arm is the sponsor's now: a station signing /M or /R
   whose credited QTH is a Virginia county or city scores three in ANY
   mode, phone included; /AM and /MM score by mode. This test pins both
   directions; uTestContestVirginiaQP drives the rule through the engine. *)
procedure TContestFactoryTests.Test_VirginiaScoresMarineAndAirMobileAtThree;
var
   obj: TContestBase;

   function PointsForCall(const aCall: string; aMode: ModeType;
                          const aQTH: string = ''): integer;
   var
      qso: ContestExchange;
   begin
      qso.Clear;
      qso.Mode := aMode;
      qso.Callsign := aCall;
      qso.QTHString := ShortString(aQTH);
      qso.DomesticQTH := ShortString(aQTH);
      obj.ScoreQSO(qso);
      Result := qso.QSOPoints;
   end;

begin
   BeginTest('Test_VirginiaScoresMarineAndAirMobileAtThree');
   obj := MakeContest(VAQP);
   CheckTrue(obj <> nil, 'Virginia QSO Party has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      (* D7'S ARM IS GONE: air and maritime mobiles score by mode. *)
      CheckEquals(2, PointsForCall('K4ABC/MM', CW, 'FAX'), 'maritime mobile on CW: 2');
      CheckEquals(2, PointsForCall('K4ABC/AM', CW, 'FAX'), 'air mobile on CW: 2');
      CheckEquals(2, PointsForCall('K4ABC/MM', Digital, 'FAX'), 'maritime mobile on digital: 2');
      CheckEquals(1, PointsForCall('K4ABC/MM', Phone, 'FAX'), 'maritime mobile on phone: 1');

      (* THE SPONSOR'S: a Virginia mobile or rover, three in any mode. *)
      CheckEquals(3, PointsForCall('K4ABC/M', CW, 'FAX'), 'a Virginia mobile on CW: 3');
      CheckEquals(3, PointsForCall('K4ABC/M', Phone, 'FAX'), 'and on phone: 3, not 1');
      CheckEquals(3, PointsForCall('K4ABC/R', Digital, 'FAX'), 'a Virginia rover on digital: 3');
      CheckEquals(3, PointsForCall('k4abc/m', CW, 'FAX'), 'the suffix test is case-blind');

      (* NOT A VIRGINIA STATION, OR NOT A MOBILE: by mode. *)
      CheckEquals(2, PointsForCall('K4ABC/M', CW), 'a /M with no Virginia QTH: 2');
      CheckEquals(2, PointsForCall('K4ABC/M', CW, 'NC'), 'a /M in North Carolina: 2');
      CheckEquals(2, PointsForCall('K4ABC', CW, 'FAX'), 'a fixed Virginia station on CW: 2');
      CheckEquals(1, PointsForCall('K4ABC', Phone, 'FAX'), 'and on phone: 1');
      CheckEquals(2, PointsForCall('K4ABC/P', CW, 'FAX'), 'portable is no mobile');
   finally
      obj.Free;
      end;
end;

(* NORTH CAROLINA'S CURRENT PUBLISHED SCORING -- AND THIS IS THE ONE CONTEST IN
   THE MIGRATION WHOSE SCORE DELIBERATELY CHANGED.

   NY4I, 2026-09-29: "the rules given are it. tarheel was back in 2020 so go
   with the current rules." So the 2020 TARHEEL callsign bonuses and the flat
   +50 for DomesticQTH in ('ALL','COL') are GONE, and https://ncqsoparty.org/rules/
   is implemented instead: base phone 2 / CW 3 / digital 5, multiplied by ten
   for a QSO with a station in one of ten "Rarest of NC" counties.

   THIS TEST IS THE ONLY THING THAT CAN SEE ANY OF IT. The golden corpus is
   blind to scoring; test-contest-factory.sh compares against TR4W's own former
   output and NO CORPUS LOG IS AN NC QSO PARTY LOG, so it cannot move either
   way. An approved scoring change with no assertion behind it is an unverified
   change.

   THE NEAR-MISS GUARD IS THE ASSERTION THAT MATTERS MOST. Graham is 'GRM';
   'GRA' is a DIFFERENT county and is also in nc_cty.dom, so a three-letter
   slip pays ten times the points to the wrong county and fails nothing. *)
procedure TContestFactoryTests.Test_NorthCarolinaBonusIsTheCurrentRules;
var
   obj: TContestBase;
   i: integer;

   function PointsForQSO(const aCall: string; const aQTH: string;
                         aMode: ModeType): integer;
   var
      qso: ContestExchange;
   begin
      qso.Clear;
      (* 20 m: the zeroed record's band is 160 m, which NC does not credit
         ("No 160, WARC, or above 2 meters"). *)
      qso.Band := Band20;
      qso.Mode := aMode;
      qso.Callsign := aCall;
      qso.DomesticQTH := aQTH;
      obj.ScoreQSO(qso);
      Result := qso.QSOPoints;
   end;

begin
   BeginTest('Test_NorthCarolinaBonusIsTheCurrentRules');
   obj := MakeContest(NCQSOPARTY);
   CheckTrue(obj <> nil, 'North Carolina QSO Party has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      (* BASE POINTS, on a county that is not rare. *)
      CheckEquals(3, PointsForQSO('K4ABC', 'WAK', CW), 'a plain CW QSO');
      CheckEquals(2, PointsForQSO('K4ABC', 'WAK', Phone), 'a plain phone QSO');
      CheckEquals(5, PointsForQSO('K4ABC', 'WAK', Digital),
                  'a plain digital QSO');

      (* TEN TIMES, on a rare one. The sponsor writes these three numbers out
         -- "Phone - 20 points each CW - 30 points each Digital - 50 points
         each" -- so they are asserted as literals here even though the class
         derives them, which is what makes the multiplier form provable. *)
      CheckEquals(30, PointsForQSO('K4ABC', 'CAB', CW), 'rare county, CW');
      CheckEquals(20, PointsForQSO('K4ABC', 'CAB', Phone), 'rare county, phone');
      CheckEquals(50, PointsForQSO('K4ABC', 'CAB', Digital),
                  'rare county, digital');

      (* ALL TEN, not a sample -- each abbreviation is an independent chance to
         have mistyped one, and a mistyped one is silent. *)
      for i := Low(NCRareCountyCodes) to High(NCRareCountyCodes) do
         begin
         CheckEquals(30, PointsForQSO('K4ABC', NCRareCountyCodes[i], CW),
                     'rare county ' + NCRareCountyCodes[i] + ' must pay 10x');
         end;

      (* THE NEAR MISS. Graham is GRM; GRA is a different county in the same
         file and must score base points. *)
      CheckEquals(3, PointsForQSO('K4ABC', 'GRA', CW),
                  'GRA is NOT Graham -- Graham is GRM');

      (* THE OLD FLAT +50 IS GONE. COL is Columbus, which the legacy arm paid
         and the current rules do not. *)
      CheckEquals(3, PointsForQSO('K4ABC', 'COL', CW),
                  'COL no longer carries a bonus');
      CheckEquals(2, PointsForQSO('K4ABC', 'COL', Phone),
                  'COL scores base points on phone too');

      (* AND ALL IS PAID ON ITS OWN MERITS NOW -- it is Alleghany, one of the
         ten, so it pays 10x rather than the old flat +50 (which would have
         been 3 + 50 = 53 on CW). *)
      CheckEquals(30, PointsForQSO('K4ABC', 'ALL', CW),
                  'ALL is Alleghany, a rare county -- 10x, not the old +50');

      (* THE TARHEEL CALLSIGN BONUSES ARE DELETED. *)
      CheckEquals(3, PointsForQSO('N4T', 'WAK', CW),
                  'N4T was a 2020 special-event station and gets nothing now');
      CheckEquals(30, PointsForQSO('N4T', 'CAB', CW),
                  'and the county rule is all that is left to pay it');
   finally
      obj.Free;
      end;
end;

(* NORTH CAROLINA ALLOWS TWO COUNTIES, AND THE NUMBER IS THE SPONSOR'S.

   https://ncqsoparty.org/rules/ : "A Mobile (while stationary,) Portable, or
   Expedition may operate on a county line and contacts can be used as credit
   for two counties. A maximum of two counties may be worked simultaneously
   under this provision."

   IT IS NOT DERIVED FROM ContestsArray's BOOLEAN, which says True and carries
   no limit. This is the third party whose number has been read out of a
   rulebook, after Florida's two and California's four. *)
(* A STATE PARTY WHOSE COUNTY-LINE MAXIMUM HAS BEEN READ OUT OF ITS RULES.

   ONE COPY OF THE ASSERTION, for every party with an established number. It
   was written inline for North Carolina and would have been copied for the
   Salmon Run and New York; copies of a check drift exactly as copies of the
   rule do.

   The maximum must be accepted silently and one more refused WITH a reason --
   the refusal is the half that proves the number is a limit and not merely a
   value the class happens to return. *)
procedure TContestFactoryTests.CheckCountyLineMaximum(aContest: ContestType;
                                                      const aWhat: string;
                                                      aMax: integer);
var
   obj: TContestBase;
   party: TContestStateQSOPartyBase;
   msg: string;
begin
   obj := MakeContest(aContest);
   CheckTrue(obj <> nil, aWhat + ' has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      CheckTrue(obj is TContestStateQSOPartyBase,
                aWhat + ' is not on the state-party base');
      if not (obj is TContestStateQSOPartyBase) then
         begin
         Exit;
         end;
      party := TContestStateQSOPartyBase(obj);
      CheckEquals(aMax, party.CountyLineCountiesMax,
                  aWhat + ' allows ' + IntToStr(aMax) + ' counties');
      CheckTrue(party.CountyLineAllowed,
                aWhat + ' allows county-line operation');
      msg := '';
      CheckTrue(party.ValidateQTHCount(aMax, msg),
                aWhat + ': ' + IntToStr(aMax) + ' counties at once');
      CheckEquals('', msg, aWhat + ': the maximum is accepted silently');
      CheckFalse(party.ValidateQTHCount(aMax + 1, msg),
                 aWhat + ': ' + IntToStr(aMax + 1) + ' counties is too many');
      CheckTrue(msg <> '', aWhat + ': a refusal must say why');
   finally
      obj.Free;
      end;
end;

procedure TContestFactoryTests.Test_NorthCarolinaAllowsTwoCounties;
begin
   BeginTest('Test_NorthCarolinaAllowsTwoCounties');
   CheckCountyLineMaximum(NCQSOPARTY, 'North Carolina', 2);
end;

(* THE OTHER THREE HAVE NO ESTABLISHED NUMBER, AND THAT IS THE UNCHANGED
   BEHAVIOUR ASSERTION.

   British Columbia and Virginia carry no CountyLineAllowed field in their rows
   at all, so the array boolean reads False -- which means UNKNOWN, not none.
   Pennsylvania carries True, which means "allowed, number unknown". All three
   answers are the same: inherit CountyLineCountiesUnlimited, and accept any
   count, because nothing in TR4W has ever counted the queued counties.

   FOUR QTHs IS THE ASSERTION BECAUSE FOUR IS THE MOST THAT CAN PHYSICALLY
   MEET. It is also the count that a wrongly-derived zero would refuse, which
   is the defect this pins against. *)
procedure TContestFactoryTests.Test_FourBespokeArmsCountyLineMaxima;

   procedure CheckUnlimited(aContest: ContestType; const aWhat: string);
   var
      obj: TContestBase;
      party: TContestStateQSOPartyBase;
      msg: string;
   begin
      obj := MakeContest(aContest);
      CheckTrue(obj <> nil, aWhat + ' has no registered class');
      if obj = nil then
         begin
         Exit;
         end;
      try
         CheckTrue(obj is TContestStateQSOPartyBase,
                   aWhat + ' is not on the state-party base');
         if not (obj is TContestStateQSOPartyBase) then
            begin
            Exit;
            end;
         party := TContestStateQSOPartyBase(obj);
         CheckEquals(CountyLineCountiesUnlimited, party.CountyLineCountiesMax,
                     aWhat + ' has no established maximum and must inherit'
                     + ' unlimited');
         CheckTrue(party.CountyLineAllowed,
                   aWhat + ': unlimited must read as allowed');
         CheckTrue(party.ValidateQTHCount(4, msg),
                   aWhat + ': a four-county junction must still pass');
         CheckEquals('', msg, aWhat + ': nothing refused, so nothing said');
      finally
         obj.Free;
         end;
   end;

begin
   BeginTest('Test_FourBespokeArmsCountyLineMaxima');
   CheckUnlimited(BCQP, 'British Columbia');
   CheckUnlimited(PAQSOPARTY, 'Pennsylvania');
   (* VIRGINIA LEFT THIS LIST (2026-11-20): a county-line station "counts as
      one QSO" -- no county line, pinned in uTestContestVirginiaQP. *)
end;

(* NEW YORK, MOVED 2026-09-29.

   OnePhoneTwoCW is `if Mode = CW then 2 else 1`, so digital takes the PHONE
   value -- the digital assertion is the one that would catch the inverted
   shape.

   TWO COUNTIES ON A COUNTY LINE -- NY4I, 2026-09-29: "NY allows up to 2
   counties on a county line." Its row carries no CountyLineAllowed field, so
   the number is the ruling's and not the boolean's; until then it inherited
   unlimited and accepted a four-county junction. *)
procedure TContestFactoryTests.Test_NewYorkTranscribesItsArm;
var
   obj: TContestBase;
begin
   BeginTest('Test_NewYorkTranscribesItsArm');
   obj := MakeContest(NYQP);
   CheckTrue(obj <> nil, 'New York has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      CheckEquals(2, PointsFor(obj, CW), 'New York CW');
      CheckEquals(1, PointsFor(obj, Phone), 'New York phone');
      CheckEquals(3, PointsFor(obj, Digital),
                  'New York digital -- 3 under the 2026 rules (#88; uTestContestNewYorkQP)');
      CheckEquals(1, PointsFor(obj, FM), 'New York FM is phone');

      CheckTrue(obj is TContestStateQSOPartyBase,
                'New York is not on the state-party base');
      if not (obj is TContestStateQSOPartyBase) then
         begin
         Exit;
         end;
      CheckEquals('NY', obj.HostState, 'New York host state');
      CheckTrue(obj.IsUSQSOParty, 'New York is a US QSO party');
   finally
      obj.Free;
      end;

   CheckCountyLineMaximum(NYQP, 'New York', 2);
end;

(* THE WASHINGTON STATE SALMON RUN SCORES ON ITS SPONSOR'S CURRENT RULES --
   NY4I, 2026-09-29. https://salmonrun.wwdxc.org/rules/ :

      "QSO POINTS  2 points for Phone  3 points for CW"
      "Contest Modes: Phone and CW. We cannot accept WJST modes (e.g.
       FT-8/FT-4) ..."

   THIS IS A DELIBERATE CHANGE OF SCORE. The legacy arm, identical in D7, was
   `if Mode = CW then 4 else 2`, so CW was 4 and digital 2; both assertions
   below would fail against it, and that is their job. Digital scores 0 on
   NY4I's ruling. FM scores as phone -- the class's reading of "Phone", noted
   in its header, and pinned here because FixedModePoints would have filed it
   with digital.

   TWO COUNTIES ON A COUNTY LINE: "only one county line consisting of two
   counties may be run at a time."

   THE SALMON RUN IS A STATE PARTY WITHOUT THE WORDS IN ITS NAME. It has its
   own QSOParties entry (WA), so it was already IsUSQSOParty before it had a
   class; the host-state assertion is what says it landed on the right base.

   NOT COVERED HERE, because nothing implements it: the W7DX bonus, 500 per
   mode added after multiplication. See the class header. *)
procedure TContestFactoryTests.Test_SalmonRunScoresTheCurrentRules;
var
   obj: TContestBase;
begin
   BeginTest('Test_SalmonRunScoresTheCurrentRules');
   obj := MakeContest(SALMONRUN);
   CheckTrue(obj <> nil, 'Salmon Run has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      CheckEquals(3, PointsFor(obj, CW), 'Salmon Run CW is 3 -- not the legacy 4');
      CheckEquals(2, PointsFor(obj, Phone), 'Salmon Run phone is 2');
      CheckEquals(2, PointsFor(obj, FM), 'Salmon Run FM is phone, 2');
      CheckEquals(0, PointsFor(obj, Digital),
                  'Salmon Run digital is 0 -- not the legacy 2');
      (* SINCE 2026-11-20 THE 0 IS A REFUSAL: NY4I, "Just CW and Phone" --
         digital is no Salmon Run mode, an automatic X-QSO (UsesMode), not
         a credited QSO scoring 0. FM stays phone. *)
      CheckFalse(obj.UsesMode(Digital, eRTTY), 'Salmon Run refuses RTTY');
      CheckFalse(obj.UsesMode(Digital, eFT8), 'Salmon Run refuses FT8');
      CheckTrue(obj.UsesMode(CW, eCW), 'Salmon Run credits CW');
      CheckTrue(obj.UsesMode(Phone, eSSB), 'Salmon Run credits phone');
      CheckTrue(obj.UsesMode(FM, eFM), 'Salmon Run credits FM as phone');

      CheckEquals('WA', obj.HostState, 'Salmon Run host state');
      CheckTrue(obj.IsUSQSOParty, 'Salmon Run is a US QSO party');
   finally
      obj.Free;
      end;

   CheckCountyLineMaximum(SALMONRUN, 'Salmon Run', 2);
end;

(* THE IDAHO QSO PARTY -- A NEW ContestType WITH ITS OWN CLASS, 2026-10-01.

   Until then it was a .cfg borrowing CONTEST = NEQP, whose
   QSO POINT METHOD = ONE PHONE TWO CW the rotated spelling table read as
   TwoPhoneFourCW -- 4 for CW, 2 for phone. The CW and phone assertions below
   are what would fail against that.

   NY4I, 2026-10-01: "1 point phone, 2 points CW or digital", county line at
   most 2. The sponsor (https://www.idahoqsoparty.org/rules.htm) agrees on
   both. FM is a phone mode -- the assertion that would catch FixedModePoints,
   which files FM with digital.

   THE NAMES ARE ADIF 3.1.7's AND WA7BNM's: ID-QSO-PARTY for both. And NO
   FORMER ADIF ID: Idaho logs were exported as NEQP and cannot be told apart
   from NEQP's, so 'NEQP' must keep resolving to NEQP. *)
procedure TContestFactoryTests.Test_IdahoOwnsItsRules;
var
   obj: TContestBase;
   c: TContestHandle;
begin
   BeginTest('Test_IdahoOwnsItsRules');
   obj := MakeContest(IDAHOQSOPARTY);
   CheckTrue(obj <> nil, 'Idaho QSO Party has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      CheckEquals(2, PointsFor(obj, CW), 'Idaho CW is 2 -- not TwoPhoneFourCW''s 4');
      CheckEquals(1, PointsFor(obj, Phone), 'Idaho phone is 1 -- not TwoPhoneFourCW''s 2');
      CheckEquals(2, PointsFor(obj, Digital), 'Idaho digital is 2, with CW');
      CheckEquals(1, PointsFor(obj, FM), 'Idaho FM is phone, 1');

      CheckTrue(obj is TContestStateQSOPartyBase,
                'Idaho is not on the state-party base');
      CheckEquals('ID', obj.HostState, 'Idaho host state');
      CheckTrue(obj.IsUSQSOParty, 'Idaho is a US QSO party');

      CheckEquals('Idaho QSO Party', obj.DisplayName, 'Idaho display name');
      CheckEquals('Idaho QSO Party', obj.FriendlyName, 'Idaho friendly name');
      CheckEquals('ID-QSO-PARTY', obj.CabrilloName, 'Idaho Cabrillo name');
      CheckEquals('ID-QSO-PARTY', obj.ADIFContestId, 'Idaho ADIF CONTEST_ID');
      CheckEquals(0, Length(obj.FormerADIFContestIds),
                  'Idaho claims no former ADIF id -- its old logs say NEQP');
      CheckEquals(305, obj.WA7BNMId, 'Idaho WA7BNM calendar id');
      CheckEquals('idaho_cty', obj.DomesticFileName, 'Idaho county file');
      CheckTrue(obj.UsesDomesticFile, 'Idaho domestic multiplier is the dom file');
      CheckTrue(obj.HasDomesticMultiplier, 'Idaho has a domestic multiplier');
      CheckTrue(obj.HasDXMultiplier, 'Idaho stations count DXCC countries');
      CheckEquals(Ord(RSTDomesticOrDXQTHExchange), Ord(obj.ExchangeKind),
                  'Idaho exchange is RST and a domestic or DX QTH');
   finally
      obj.Free;
      end;

   (* THE CLASS'S STATE IS WHAT EXPORT WRITES -- the class is the only source
      since M10 S8 deleted the QSOParties table its row indexed. *)
   CheckEquals('ID', ContestIdentity(IDAHOQSOPARTY).HostState,
               'Idaho states ID');
   CheckEquals('ID', GetADIFStateForQSO(HostCountyQSO(IDAHOQSOPARTY)),
               'Idaho''s ADIF STATE is ID');
   CheckEquals('IDAHO QSO PARTY', string(ContestTypeSA[IDAHOQSOPARTY]),
               'the spelling a .cfg names');

   CheckCountyLineMaximum(IDAHOQSOPARTY, 'Idaho', 2);

   CheckTrue(FindContestByADIFContestId('ID-QSO-PARTY', c),
             'ID-QSO-PARTY resolves');
   CheckEquals(Ord(IDAHOQSOPARTY), c.ToByte, 'ID-QSO-PARTY -> Idaho');
   (* 'NEQP' IS NEQP'S OWN ID SINCE M1 -- its ADIFName is blank, and the id is
      the enum spelling export writes. So it resolves, and to NEQP: never to
      Idaho, whose pre-2026-10-01 logs were exported under that spelling. *)
   CheckTrue(FindContestByADIFContestId('NEQP', c), 'NEQP resolves');
   CheckEquals(Ord(NEWENGLANDQSO), c.ToByte, 'NEQP -> NEWENGLANDQSO, never Idaho');
end;

(* IDAHO'S BANDS -- the sponsor's "160 - 80 - 40 - 20 - 15 - 10 meters", and
   NY4I's ruling of 2026-10-01: a QSO on any other band is logged, scores 0 and
   earns no multiplier.

   ContestCreditsBand IS THE QUESTION BOTH ENGINE SEAMS ASK -- LOGSTUFF for the
   points, LOGDUPE.SetMultFlags for the multipliers -- so asserting it False is
   asserting "no multiplier" in the only form a unit test can reach; the
   contest matrix shows the engine honouring it (IDAHOQSOPARTY's 2 m, 30 m and
   6 m QSOs). *)
procedure TContestFactoryTests.Test_IdahoCreditsOnlyItsSixBands;
var
   obj: TContestBase;
   b: BandType;
   inBand: boolean;
begin
   BeginTest('Test_IdahoCreditsOnlyItsSixBands');
   obj := MakeContest(IDAHOQSOPARTY);
   CheckTrue(obj <> nil, 'Idaho QSO Party has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      (* 20 m, every mode a contact is made in: the in-band rule. *)
      CheckEquals(2, PointsFor(obj, CW, Band20), 'Idaho 20 m CW is 2');
      CheckEquals(1, PointsFor(obj, Phone, Band20), 'Idaho 20 m phone is 1');
      CheckEquals(2, PointsFor(obj, Digital, Band20), 'Idaho 20 m digital is 2');
      CheckEquals(1, PointsFor(obj, FM, Band20), 'Idaho 20 m FM is phone, 1');

      (* THE WARC BANDS: zero points, and no multiplier credit. *)
      CheckEquals(0, PointsFor(obj, CW, Band30), 'Idaho 30 m CW scores 0');
      CheckEquals(0, PointsFor(obj, Phone, Band17), 'Idaho 17 m phone scores 0');
      CheckEquals(0, PointsFor(obj, Digital, Band12), 'Idaho 12 m digital scores 0');
      CheckFalse(ContestCreditsBand(obj, Band30), 'Idaho 30 m earns no multiplier');
      CheckFalse(ContestCreditsBand(obj, Band17), 'Idaho 17 m earns no multiplier');
      CheckFalse(ContestCreditsBand(obj, Band12), 'Idaho 12 m earns no multiplier');

      (* EVERY BAND, so a band added to BandType later is not credited by
         accident -- exactly the six the sponsor names, and nothing else. *)
      for b := Low(BandType) to High(BandType) do
         begin
         inBand := b in [Band160, Band80, Band40, Band20, Band15, Band10];
         CheckTrue(inBand = obj.UsesBand(b),
                   'Idaho UsesBand(' + IntToStr(Ord(b)) + ')');
         end;
   finally
      obj.Free;
      end;
end;

(* QRP IS THE ENTRANT'S CATEGORY-POWER -- NY4I, 2026-10-01: "qrp means our
   power". The sponsor: "ALL QRP QSO's count 5 points. voice, CW, digital".
   Off-band is still 0 for a QRP entrant: the band rule comes first. LOW and
   HIGH are the ordinary 2 / 1 / 2 / 1. *)
procedure TContestFactoryTests.Test_IdahoQRPScoresFiveOnEveryMode;
var
   obj: TContestBase;
   station: TStationContext;

   procedure CheckOrdinary(const aWhat: string);
   begin
      CheckEquals(2, PointsFor(obj, CW, Band20), aWhat + ' CW is 2');
      CheckEquals(1, PointsFor(obj, Phone, Band20), aWhat + ' phone is 1');
      CheckEquals(2, PointsFor(obj, Digital, Band20), aWhat + ' digital is 2');
      CheckEquals(1, PointsFor(obj, FM, Band20), aWhat + ' FM is 1');
   end;

begin
   BeginTest('Test_IdahoQRPScoresFiveOnEveryMode');
   obj := MakeContest(IDAHOQSOPARTY);
   CheckTrue(obj <> nil, 'Idaho QSO Party has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      FillChar(station, SizeOf(station), 0);
      station := WithHostAreaTable(station);
      station.MyPower := cpQRP;
      obj.SetStation(station);
      CheckEquals(5, PointsFor(obj, CW, Band20), 'Idaho QRP CW is 5');
      CheckEquals(5, PointsFor(obj, Phone, Band20), 'Idaho QRP phone is 5');
      CheckEquals(5, PointsFor(obj, Digital, Band20), 'Idaho QRP digital is 5');
      CheckEquals(5, PointsFor(obj, FM, Band20), 'Idaho QRP FM is 5');
      CheckEquals(5, PointsFor(obj, CW, Band160), 'Idaho QRP 160 m is 5');
      CheckEquals(0, PointsFor(obj, CW, Band30), 'Idaho QRP 30 m is still 0');
      CheckEquals(0, PointsFor(obj, Phone, Band17), 'Idaho QRP 17 m is still 0');
      CheckEquals(0, PointsFor(obj, Digital, Band12), 'Idaho QRP 12 m is still 0');
      CheckEquals(0, PointsFor(obj, NoMode, Band20),
                  'Idaho QRP NoMode is not a contact mode');

      station.MyPower := cpLOW;
      obj.SetStation(station);
      CheckOrdinary('Idaho LOW');

      station.MyPower := cpHIGH;
      obj.SetStation(station);
      CheckOrdinary('Idaho HIGH');
   finally
      obj.Free;
      end;
end;

(* THE FIXED-POINT CONTESTS, MOVED 2026-09-29 IN TWO SLICES.

   Contests whose scoring arm is a constant, or a constant chosen by mode, and
   which nothing outside their ContestsArray row names except SETUP -- FCONTEST,
   uNewContest's prompts, LOGCFG's CQ-exchange defaults. Each is its own class
   with no family: none is a state QSO party, and the three Minitest rows and
   the two QCWA rows follow the NA Sprint precedent of sibling classes with no
   base between them.

   THEY SIT ON TContestBase DIRECTLY SINCE M3 (2026-10-01). They were on
   TContestFixedPoints, a mechanism base that retired then
   (CONTEST_OWNERSHIP_DESIGN.md 1.5); each now states its own numbers in its
   own CalculateQSOPoints through the FixedModePoints helper. So the class
   assertion is now "the parent is TContestBase" -- a contest here that gained
   a base would have to come through Test_EveryClassSitsOnTheBaseOrAFamily.
   The NA Sprint CW and RTTY runnings and General QSO, which used the same
   base, are checked here too.

   The second slice is the six the first deferred only for the batch cap; each
   had setup references outside the row and none had a scoring branch.

   THE DIGITAL COLUMN IS THE ONE THAT CATCHES AN INVERTED SHAPE. Every
   two-branch arm is `if Mode = CW then X else Y`, so digital takes the PHONE
   value.

   THE TWO-QTH ASSERTION IS THE TRAP FIXED ONCE ALREADY. A non-party class
   must not start refusing a two-QTH exchange; TContestBase.ValidateQTHCount
   always passes, and County Hunter -- a log whose operators work county
   lines, and which is NOT a QSO party -- is where a regression would bite. *)
procedure TContestFactoryTests.Test_FixedPointContestsTranscribeTheirArms;

   procedure CheckFixed(aContest: ContestType; const aWhat: string;
                        aCW, aPhone, aDigital: integer);
   var
      obj: TContestBase;
      msg: string;
   begin
      obj := MakeContest(aContest);
      CheckTrue(obj <> nil, aWhat + ' has no registered class');
      if obj = nil then
         begin
         Exit;
         end;
      try
         CheckEquals(aCW, PointsFor(obj, CW), aWhat + ' CW');
         CheckEquals(aPhone, PointsFor(obj, Phone), aWhat + ' phone');
         CheckEquals(aDigital, PointsFor(obj, Digital), aWhat + ' digital');
         CheckEquals(aPhone, PointsFor(obj, FM),
                     aWhat + ' FM -- not folded into phone, takes the other value');

         CheckTrue(obj.ClassParent = TContestBase,
                   aWhat + ' sits on TContestBase directly');
         CheckFalse(obj is TContestStateQSOPartyBase,
                    aWhat + ' must not be on the state-party base');
         CheckFalse(obj.IsUSQSOParty, aWhat + ' is not a US QSO party');
         CheckEquals('', obj.HostState, aWhat + ' has no host state');

         msg := '';
         CheckTrue(obj.ValidateQTHCount(2, msg),
                   aWhat + ': a two-QTH exchange must still pass');
         CheckEquals('', msg, aWhat + ': nothing refused, so nothing said');
      finally
         obj.Free;
         end;
   end;

begin
   BeginTest('Test_FixedPointContestsTranscribeTheirArms');

   (* OnePhoneTwoCW: if Mode = CW then 2 else 1. *)
   CheckFixed(QCWA, 'QCWA', 2, 1, 1);
   CheckFixed(QCWAGOLDEN, 'QCWA Golden', 2, 1, 1);

   (* TwoPointsPerQSO. *)
   CheckFixed(XMAS, 'XMAS', 2, 2, 2);

   (* The row said AlwaysOnePointPerQSO -- scored as one point; its "ignores
      dupes" meaning is the class's MarksDupes (see
      Test_EveryContestMarksDupesButTheTwoThatIgnoreThem). *)
   CheckFixed(INTERNETSPRINT, 'Internet Sprint', 1, 1, 1);

   (* OnePointPerQSO. *)
   CheckFixed(COUNTYHUNTER, 'County Hunter', 1, 1, 1);
   CheckFixed(GRIDLOC, 'Grid Loc', 1, 1, 1);
   CheckFixed(MARCONIMEMORIAL, 'Marconi Memorial', 1, 1, 1);
   CheckFixed(SASPRINT, 'SA Sprint', 1, 1, 1);
   CheckFixed(ALLJA, 'All JA', 1, 1, 1);
   CheckFixed(APSPRINT, 'AP Sprint', 1, 1, 1);
   CheckFixed(JALONGPREFECT, 'JA Long Prefect', 1, 1, 1);
   CheckFixed(KIDSDAY, 'Kids Day', 1, 1, 1);
   CheckFixed(MINI40, 'Mini-Test 40', 1, 1, 1);
   CheckFixed(MINI80, 'Mini-Test 80', 1, 1, 1);
   CheckFixed(MINITEST, 'Minitest', 1, 1, 1);

   (* THE SECOND SLICE. *)

   (* KVP: one phone, two CW, on 80 m alone (rules III and V, issue 378), so it
      cannot be checked on the 160 m of CheckFixed. Rule IX: its example log. *)
   CheckEquals(2, PointsFor(ContestIdentity(KVP), CW, Band80), 'KVP CW');
   CheckEquals(1, PointsFor(ContestIdentity(KVP), Phone, Band80), 'KVP SSB');
   CheckEquals(0, PointsFor(ContestIdentity(KVP), Digital, Band80), 'KVP digital is no contest QSO');
   CheckEquals(0, PointsFor(ContestIdentity(KVP), CW, Band40), 'KVP on 40 m is no contest QSO');
   CheckTrue(ContestIdentity(KVP).UsesBand(Band80), 'KVP is on 80 m');
   CheckFalse(ContestIdentity(KVP).UsesBand(Band40), 'KVP is on no other band');
   CheckTrue(ContestIdentity(KVP).UsesMode(CW, eCW), 'KVP has CW');
   CheckTrue(ContestIdentity(KVP).UsesMode(Phone, eSSB), 'KVP has SSB');
   CheckFalse(ContestIdentity(KVP).UsesMode(Digital, eRTTY), 'KVP has no digital');
   CheckEquals('KV prvenstvo ZRS', ContestIdentity(KVP).CabrilloName, 'the name in the sponsor''s log');

   (* TwoPhoneThreeCW: if Mode = CW then 3 else 2 -- the only arm of this
      shape in either slice, so the only check that would notice 3 and 2
      transposed. *)
   CheckFixed(CQIR, 'CQIR', 3, 2, 2);

   (* The row said AlwaysOnePointPerQSO, as Internet Sprint above. *)
   CheckFixed(YOUTHCHAMPIONSHIPRF, 'SRR-JR', 1, 1, 1);

   (* OnePointPerQSO. *)
   CheckFixed(MST, 'MST', 1, 1, 1);
   CheckFixed(EUROPEANHFC, 'European HFC', 1, 1, 1);
   CheckFixed(DARCXMAS, 'DARC Xmas', 1, 1, 1);

   (* THE OTHER THREE THAT WERE ON TContestFixedPoints -- OnePointPerQSO.
      The two NA Sprint runnings are siblings, not a family (no NA Sprint base
      exists; see uContestNASprintCW's header). *)
   CheckFixed(NASPRINTCW, 'NA Sprint CW', 1, 1, 1);
   CheckFixed(NASPRINTRTTY, 'NA Sprint RTTY', 1, 1, 1);
   CheckFixed(GENERALQSO, 'General QSO', 1, 1, 1);
end;

(* THE DELETED ROW'S CountyLineAllowed: True -- fifteen parties. HISTORY,
   NOT A RULE.

   uADIF.ResolveRoverCall split a rover's call for exactly these until NY4I
   answered Q90 (2026-10-14), and M10 S8 transcribed them into the classes.
   THE LIST WAS TAKEN FROM THE TABLE WHILE IT EXISTED, two ways that agree: a
   program linking VC printed every ContestType whose row said True, and a
   text count of "CountyLineAllowed: True" in VC.pas at 9dc93f67 gave 15.
   Kept because the test below it pins how the class's county line departed
   from that row at S7. *)
const
   OLD_ROW_COUNTY_LINE_ALLOWED: set of ContestType = [
      CALQSOPARTY, COLORADOQSOPARTY, DELAWAREQSOPARTY, FLORIDAQSOPARTY,
      IDAHOQSOPARTY, INQSOPARTY, MICHQSOPARTY, MINNQSOPARTY, MOQSOPARTY,
      NCQSOPARTY, OHIOQSOPARTY, PAQSOPARTY, TENNESSEEQSOPARTY,
      TEXASQSOPARTY, WISCONSINQSOPARTY];

   (* CONTESTS ADDED AFTER THE ROW WAS DELETED (M10 S8) HAD NO ROW, so they
      have nothing to disagree with: the Nebraska QSO Party (2026-10-16). *)
   CONTESTS_BORN_WITHOUT_A_ROW: set of ContestType = [NEBRASKAQSO];

(* EVERY QSO PARTY SPLITS A ROVER'S CALL ON EXPORT, AND NOTHING ELSE DOES --
   NY4I's ruling on Q90 with Q94, 2026-10-14: "yes QSO parties allow it but
   in any contest NY4I/7 or VP9/NY4I is a valid call."

   uADIF.ResolveRoverCall writes KG1S/MON, whose suffix is the QSO's county,
   as the bare call plus APP_TR4W_ROVERCALL. Until the ruling it did that
   for OLD_ROW_COUNTY_LINE_ALLOWED; Arizona, British Columbia, Virginia, the
   Salmon Run and New York (state parties) and 7QP, NEQP and IN7QPNE
   (multi-state parties) STARTED. Twenty state parties on
   TContestStateQSOPartyBase, which states it once, and the three
   multi-state parties on their own classes.

   AND THE STRIP IS THE SAME SET, with one exception: County Hunter strips a
   /county live and does NOT split it on export (a recorded decision on Q94,
   not the ruling). Asserted for every contest, so the two answers cannot
   drift apart again the way S7 found them. *)
const
   ROVER_SPLIT_PARTIES: set of ContestType = [
      ArizonaQsoParty, BCQP, CALQSOPARTY, COLORADOQSOPARTY, DELAWAREQSOPARTY,
      FLORIDAQSOPARTY, IDAHOQSOPARTY, INQSOPARTY, MICHQSOPARTY, MINNQSOPARTY,
      MOQSOPARTY, NCQSOPARTY, NYQP, OHIOQSOPARTY, PAQSOPARTY,
      TENNESSEEQSOPARTY, TEXASQSOPARTY, VAQP, WISCONSINQSOPARTY, SALMONRUN,
      SEVENQP, NEWENGLANDQSO, IN7QPNE, NEBRASKAQSO];

procedure TContestFactoryTests.Test_EveryQSOPartySplitsARoverCallOnExport;
var
   c: ContestType;
   contests: TContestIdentityList;
   k: integer;
   obj: TContestBase;
   strips, splits: boolean;
begin
   BeginTest('Test_EveryQSOPartySplitsARoverCallOnExport');
   (* THE LEGACY CONTESTS, FROZEN: exactly ROVER_SPLIT_PARTIES split. A party
      that stops splitting, or a contest that starts, fails here by name --
      what the count of splitting parties beside the set used to restate. *)
   for c := Low(ContestType) to High(ContestType) do
      begin
      CheckTrue(ContestSplitsRoverCallOnExport(ContestHandleOf(c)) = (c in ROVER_SPLIT_PARTIES),
                string(ContestTypeSA[c]) + ': splits a rover''s call on export');
      end;

   (* THE RULE, FOR EVERY REGISTERED CONTEST (Q108 S1) -- so a contest
      registered by its id is held to it too. Neither answer reads the
      station, so the identity object is enough. *)
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := contests[k];
      splits := obj.SplitsRoverCallOnExport;
      strips := ContestStripsRoverCountyFromCall(obj);

      (* The live strip agrees with the export split, but for County Hunter,
         which strips and does not split -- a recorded decision on Q94. *)
      if IsLegacyContest(obj, COUNTYHUNTER) then
         begin
         CheckTrue(strips, 'County Hunter strips a rover''s county live');
         CheckFalse(splits, 'County Hunter does not split on export -- not a QSO party');
         end
      else
         begin
         CheckTrue(strips = splits,
                   ContestWho(obj) + ': strips live exactly where it splits on export');
         end;

      (* Every state party, by its base, whatever the literal says; and every
         contest set-up treats as a party. *)
      if obj is TContestStateQSOPartyBase then
         begin
         CheckTrue(splits, ContestWho(obj) + ': a state party splits');
         end;
      if obj.IsUSQSOParty then
         begin
         CheckTrue(splits, ContestWho(obj) + ': a contest set up as a QSO party splits');
         end;

      (* AND NOTHING ELSE DOES (NY4I on Q90/Q94: "in any contest NY4I/7 or
         VP9/NY4I is a valid call"). A splitter is a QSO party to set-up --
         but for New England, a multi-state party set-up has never run the
         party head for (its row's P was 0). That exception is frozen: a new
         contest may not join it. *)
      if splits and not IsLegacyContest(obj, NEWENGLANDQSO) then
         begin
         CheckTrue(obj.IsUSQSOParty,
                   ContestWho(obj) + ': splits a rover call, so it must be a QSO party');
         end;
      end;

   (* By name: Arizona started (Q90), and a slash call is the call in the
      ARRL DX. *)
   CheckTrue(ContestSplitsRoverCallOnExport(ContestHandleOf(ArizonaQsoParty)), 'Arizona splits (Q90)');
   CheckFalse(ContestSplitsRoverCallOnExport(ContestHandleOf(ARRLDXCW)), 'the ARRL DX does not');
   CheckFalse(ContestStripsRoverCountyFromCall(ContestIdentity(ARRLDXCW)),
              'the ARRL DX does not strip either (Q94)');
   CheckFalse(ContestIdentity(NEWENGLANDQSO).IsUSQSOParty,
              'New England is the one splitter set-up does not treat as a party');
end;

(* THE DELETED ROW AND THE CLASS'S COUNTY LINE DISAGREE FOR SEVEN CONTESTS --
   M10 S0 (plan finding F3, design 8.2s); restated at S8 and at Q90/Q94.

   The deleted row's CountyLineAllowed (OLD_ROW_COUNTY_LINE_ALLOWED) once
   decided both the rover split on export and the import's dupe bypass; the
   state-party class's CountyLineAllowed (a county-line maximum above zero)
   is what live entry obeys AND, since S7 (DECIDED 2026-10-14), what the
   importer asks through ContestAllowsCountyLineOnImport. THIS pins the seven
   places the row and the class differ, and that the import follows the
   class in every one of them:

     Michigan             the row said True, no county line (its sponsor allows none)
     Wisconsin            the same since #88 round 2 (2026-10-26): "Mobiles or
                          portables may not sit on a county line" -- the seventh
     Arizona, BC, VA,
     Salmon Run, NY       the row said False, county line allowed

   Every other contest agrees, and a contest that is not on the state-party
   base has neither. Michigan therefore STOPPED clearing the dupe flag on an
   imported county-line repeat at S7, and the other five STARTED. The rover
   split no longer follows the row at all since Q90 (2026-10-14) -- every QSO
   party splits; Test_EveryQSOPartySplitsARoverCallOnExport holds it. *)
procedure TContestFactoryTests.Test_RoverSplitAndCountyLineDisagreeOnlyForTheKnownSeven;
var
   contests: TContestIdentityList;
   k: integer;
   c: ContestType;
   obj: TContestBase;
   rowAllows: boolean;
   classAllows: boolean;
   disagreements: integer;
begin
   BeginTest('Test_RoverSplitAndCountyLineDisagreeOnlyForTheKnownSeven');
   disagreements := 0;
   for c := Low(ContestType) to High(ContestType) do
      begin
      if c = DUMMYCONTEST then
         begin
         Continue;
         end;
      obj := MakeContest(c);
      CheckTrue(obj <> nil, string(ContestTypeSA[c]) + ' has no registered class');
      if obj = nil then
         begin
         Continue;
         end;
      try
         classAllows := (obj is TContestStateQSOPartyBase) and
                        TContestStateQSOPartyBase(obj).CountyLineAllowed;
         if c in CONTESTS_BORN_WITHOUT_A_ROW then
            begin
            rowAllows := classAllows;
            end
         else
            begin
            rowAllows := c in OLD_ROW_COUNTY_LINE_ALLOWED;
            end;
         if rowAllows <> classAllows then
            begin
            Inc(disagreements);
            end;
         CheckTrue(ContestAllowsCountyLineOnImport(ContestHandleOf(c)) = classAllows,
                   string(ContestTypeSA[c]) + ': the import follows the class, not the row');
         case c of
            MICHQSOPARTY, WISCONSINQSOPARTY, OHIOQSOPARTY:
               begin
               (* OHIO since the 2026-11-20 audit: "No station may claim
                  simultaneous operation in more than one county". *)
               CheckTrue(rowAllows, string(ContestTypeSA[c]) + ': the old row said CountyLineAllowed');
               CheckFalse(classAllows, string(ContestTypeSA[c]) + ': the class allows none');
               CheckFalse(ContestAllowsCountyLineOnImport(ContestHandleOf(c)),
                          string(ContestTypeSA[c]) + ': an imported county-line repeat is a dupe again');
               end;
            ArizonaQsoParty, BCQP, SALMONRUN, NYQP:
               begin
               CheckFalse(rowAllows, string(ContestTypeSA[c]) + ': the old row said no county line');
               CheckTrue(classAllows, string(ContestTypeSA[c]) + ': the class allows one');
               CheckTrue(ContestAllowsCountyLineOnImport(ContestHandleOf(c)),
                         string(ContestTypeSA[c]) + ': an imported county-line repeat now clears the dupe flag');
               end;
         else
            begin
            CheckTrue(rowAllows = classAllows,
                      string(ContestTypeSA[c]) + ': the old row and the county line disagree');
            end;
         end;
      finally
         obj.Free;
         end;
      end;
   CheckEquals(7, disagreements, 'exactly seven contests where the old row and the county line disagree');

   (* THE IMPORT FOLLOWS THE CLASS FOR EVERY REGISTERED CONTEST -- by-id
      ones included (issue #135), which the frozen row comparison above
      cannot see. *)
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := contests[k];
      classAllows := (obj is TContestStateQSOPartyBase) and
                     TContestStateQSOPartyBase(obj).CountyLineAllowed;
      CheckTrue(ContestAllowsCountyLineOnImport(HandleOf(obj)) = classAllows,
                ContestWho(obj) + ': the import follows the class''s county line');
      end;
end;

(* DUMMYCONTEST -- "no contest" -- SCORES ONLY THE OVERRIDES, THEN ZERO.
   M10 S0 (plan section 3).

   It is the one ContestType with no class, so it is the one that reaches
   LOGSTUFF.CalculateQSOPoints' classless path. That path applied the four
   QSO POINTS ... overrides and then read ActiveQSOPointMethod -- a value
   FoundContest never resets for it (plan F6). M10 S3 deleted that read and
   left "the overrides, then 0", which is exactly what TContestBase.ScoreQSO
   does. This pins that answer on the object ContestIdentity hands out for
   DUMMYCONTEST, so S3's guard has a definition to be held to. The engine path
   itself is not linked into this binary; the matrix does not run
   DUMMYCONTEST. *)
procedure TContestFactoryTests.Test_DummyContestScoresOnlyTheOverrides;
var
   obj: TContestBase;
   station: TStationContext;
   band: BandType;

   function Score(aBand: BandType; aMode: ModeType;
                  const aDomesticQTH: string): integer;
   var
      rx: ContestExchange;
   begin
      rx.Clear;
      rx.Band := aBand;
      rx.Mode := aMode;
      rx.DomesticQTH := ShortString(aDomesticQTH);
      rx.QSOPoints := 99;
      obj.ScoreQSO(rx);
      Result := rx.QSOPoints;
   end;

begin
   BeginTest('Test_DummyContestScoresOnlyTheOverrides');
   CheckTrue(ContestClassFor(DUMMYCONTEST) = nil, 'DUMMYCONTEST has a registered class');
   CheckTrue(ContestIdentity(DUMMYCONTEST).ClassType = TContestBase,
             'DUMMYCONTEST''s identity is not a plain TContestBase');

   obj := TContestBase.Create(NoContest);
   try
      (* No override: zero, on every band and in every mode. *)
      FillChar(station, SizeOf(station), 0);
      obj.SetStation(station);
      for band := Low(BandType) to High(BandType) do
         begin
         CheckEquals(0, Score(band, CW, ''), 'no override: a CW QSO scores 0');
         CheckEquals(0, Score(band, Phone, 'ADA'), 'no override: a phone QSO scores 0');
         CheckEquals(0, Score(band, Digital, ''), 'no override: a digital QSO scores 0');
         end;

      (* Each of the four overrides scores what it states. *)
      station.PointOverrides.DomesticCW.Stated := True;
      station.PointOverrides.DomesticCW.Points := 7;
      station.PointOverrides.DXCW.Stated := True;
      station.PointOverrides.DXCW.Points := 9;
      station.PointOverrides.DomesticPhone.Stated := True;
      station.PointOverrides.DomesticPhone.Points := 4;
      station.PointOverrides.DXPhone.Stated := True;
      station.PointOverrides.DXPhone.Points := 6;
      obj.SetStation(station);
      CheckEquals(7, Score(Band20, CW, 'ADA'), 'domestic CW override');
      CheckEquals(9, Score(Band20, CW, ''), 'DX CW override');
      CheckEquals(4, Score(Band20, Phone, 'ADA'), 'domestic phone override');
      CheckEquals(6, Score(Band20, Phone, ''), 'DX phone override');

      (* A QSO no override matches falls through to zero -- never to a
         point method. *)
      CheckEquals(0, Score(Band20, Digital, 'ADA'), 'digital matches no override: 0');
   finally
      obj.Free;
      end;
end;

(* A CONTEST HANDLE IS ITS LEGACY NUMBER, AND THE REGISTRY HOLDS THE IDS --
   Q108 S2, 2026-10-16 (design 8.2u).

   THE ONE RULE THAT KEEPS EVERY PERSISTED BYTE CORRECT. ceContest, the
   global Contest and the log-compare packet's liContest hold a handle now;
   they held the enum before, and a .TRW record, a multi-op peer and the
   server's log all carry that byte. So for every legacy contest the handle's
   byte must be Ord(member), both ways, and its id must be the ContestTypeSA
   spelling the SQLite log and every .cfg store. A byte above the legacy
   range names no contest: no number, no id, and asking about it answers
   rather than indexing a table out of range. *)
procedure TContestFactoryTests.Test_AContestHandleIsItsLegacyNumber;
var
   c: ContestType;
   h, found: TContestHandle;
   n, k: integer;
   known: TContestHandleList;
   who: string;
begin
   BeginTest('Test_AContestHandleIsItsLegacyNumber');
   CheckEquals(1, SizeOf(TContestHandle), 'a handle is one byte');
   CheckTrue(ContestHandleOf(DUMMYCONTEST) = NoContest, 'NoContest is DUMMYCONTEST''s number');

   for c := Low(ContestType) to High(ContestType) do
      begin
      who := string(ContestTypeSA[c]);
      h := ContestHandleOf(c);
      CheckEquals(Ord(c), h.ToByte, who + ': the handle''s byte is the legacy number');
      CheckTrue(LegacyContestOf(h) = c, who + ': and reads back as the member');
      CheckTrue(ContestLegacyNumber(h, n), who + ': has a legacy number');
      CheckEquals(Ord(c), n, who + ': which is its ordinal');
      CheckEquals(who, ContestId(h), who + ': its id is its stored spelling');
      CheckTrue(IsKnownContest(h), who + ': is known');
      CheckEquals(Ord(c), ContestBroadcastNumber(h),
                  who + ': <contestnr> is the legacy number, as Ord(ceContest) wrote');
      CheckTrue(FindContestById(who, found) and (found = h), who + ': its id finds it');
      CheckTrue(FindContestById(LowerCase(who), found) and (found = h),
                who + ': whatever the case');
      CheckTrue(ContestClassFor(h) = ContestClassFor(c), who + ': one class, asked either way');
      CheckTrue(ContestIdentity(h) = ContestIdentity(c), who + ': one identity object');
      end;

   (* THE KNOWN CONTESTS BEGIN WITH EVERY LEGACY ONE, in handle order. A
      contest registered by id follows them (Q108 S3); uTestContestById
      walks that half. *)
   known := KnownContests;
   CheckTrue(Length(known) >= Ord(High(ContestType)) + 1,
             'the registry knows every legacy contest');
   for k := 0 to Ord(High(ContestType)) do
      begin
      if k > High(known) then
         begin
         Break;
         end;
      CheckEquals(k, known[k].ToByte, 'known contest ' + IntToStr(k) + ' in handle order');
      end;

   (* ABOVE THE LEGACY RANGE: no legacy number, ever -- and a handle no
      contest registered by id holds names nothing. *)
   for k := Ord(High(ContestType)) + 1 to 255 do
      begin
      h := TContestHandle.FromByte(k);
      CheckFalse(ContestLegacyNumber(h, n), 'byte ' + IntToStr(k) + ' has no legacy number');
      CheckEquals(0, n, 'byte ' + IntToStr(k) + ': and the number is zeroed');
      CheckTrue(LegacyContestOf(h) = DUMMYCONTEST, 'byte ' + IntToStr(k) + ': no member');
      if ContestClassFor(h) = nil then
         begin
         CheckEquals('', ContestId(h), 'byte ' + IntToStr(k) + ': no id');
         CheckFalse(IsKnownContest(h), 'byte ' + IntToStr(k) + ': not a known contest');
         end
      else
         begin
         CheckTrue(ContestId(h) <> '', 'byte ' + IntToStr(k) + ': a by-id contest has its id');
         CheckTrue(FindContestById(ContestId(h), found) and (found = h),
                   'byte ' + IntToStr(k) + ': and its id finds it');
         end;
      end;
   CheckFalse(FindContestById('', found), 'an empty id finds nothing');
   CheckTrue(found = NoContest, 'and answers NoContest');
   CheckFalse(FindContestById('NOT A CONTEST', found), 'nonsense finds nothing');
end;

(* WHICH CONTEST ANSWERS TO AN ADIF CONTEST_ID -- the rule itself, asked
   directly of uContestRegistry. uTestADIFRegression asks the same through
   ADIF import; this is where a failure names the lookup rather than the
   lexer.

   NY4I, 2026-09-29: "Yes support old spellings." So both the renamed ids and
   what TR4W wrote before the rename must land on the contest. *)
procedure TContestFactoryTests.Test_ADIFIdsResolveOldAndNew;

   procedure CheckFinds(const aId: string; aExpected: ContestType);
   var
      c: TContestHandle;
   begin
      CheckTrue(FindContestByADIFContestId(aId, c),
                '[' + aId + '] resolves to a contest');
      CheckEquals(Ord(aExpected), c.ToByte,
                  '[' + aId + '] -> ' + string(ContestTypeSA[aExpected]));
   end;

var
   c: TContestHandle;
begin
   BeginTest('Test_ADIFIdsResolveOldAndNew');

   CheckFinds('ICWC-MST', MST);
   CheckFinds('MST', MST);
   CheckFinds('EU-HF', EUROPEANHFC);
   CheckFinds('EUROPEAN HFC', EUROPEANHFC);
   CheckFinds('AP-SPRINT', APSPRINT);
   CheckFinds('WA-QSO-PARTY', SALMONRUN);
   CheckFinds('SALMON RUN', SALMONRUN);
   CheckFinds('MINITEST-40', MINI40);
   CheckFinds('MINITEST-40 ', MINI40);
   CheckFinds('MINITEST-80', MINI80);
   CheckFinds('MINITEST-80 ', MINI80);
   CheckFinds('NC-QSO-PARTY', NCQSOPARTY);
   CheckFinds('North Carolina QSO Party', NCQSOPARTY);
   CheckFinds('CA-QSO-PARTY', CALQSOPARTY);
   CheckFinds('CALIFORNIA QSO PARTY', CALQSOPARTY);
   CheckFinds('OH-QSO-PARTY', OHIOQSOPARTY);
   CheckFinds('OHIO QSO PARTY', OHIOQSOPARTY);
   CheckFinds('BC-QSO-PARTY', BCQP);
   CheckFinds('BCQP', BCQP);
   CheckFinds('NY-QSO-PARTY', NYQP);
   CheckFinds('ID-QSO-PARTY', IDAHOQSOPARTY);
   CheckFinds('DE-QSO-PARTY', DELAWAREQSOPARTY);

   (* THE JOCK WHITE FIELD DAY, renamed 2026-09-29 while it had NO class, so
      its old export spelling could not be carried then. It gained its class
      at M3 (2026-10-01) and carries it now. *)
   CheckFinds('JW-FD', NZFIELDDAY);
   CheckFinds('NZ FIELD DAY', NZFIELDDAY);

   (* THE ALL ASIAN PHONE RUNNING -- NY4I ruled ALL-ASIAN-DX-PHONE correct
      on 2026-10-01 and the row was corrected then, while the contest had no
      class to carry the spelling TR4W had exported until that day. Its class
      arrived at M7b and carries it. *)
   CheckFinds('ALL-ASIAN-DX-PHONE', ALLASIANSSB);
   CheckFinds('AL-ASIAN-DX-PHONE', ALLASIANSSB);
   CheckFinds('ALL-ASIAN-DX-CW', ALLASIANCW);

   (* Surrounding whitespace is not part of an id, on either side. *)
   CheckFinds('  ICWC-MST  ', MST);

   (* A BLANK IS NOT AN ID. The old lookup matched it against the first
      contest whose ADIFName was blank. *)
   CheckFalse(FindContestByADIFContestId('', c), 'an empty id matches nothing');
   CheckEquals(Ord(Low(ContestType)), c.ToByte, 'no match answers the first contest');
   CheckFalse(FindContestByADIFContestId('   ', c), 'an all-blank id matches nothing');
   CheckFalse(FindContestByADIFContestId('NOT-A-CONTEST', c),
              'an unknown id matches nothing');
end;

(* NO IDENTIFIER MAY NAME TWO CONTESTS THROUGH A FORMER ID.

   A former id that equalled some contest's CURRENT id would be silently
   ignored -- current ids win -- and one that equalled another contest's
   former id would resolve to whichever sits first in the enum. Both are the
   kind of mistake a rename makes without anyone noticing, so every former id
   is checked against every id in the program.

   AND EVERY CURRENT ID IS ALREADY TRIMMED. The lookup trims its input, so an
   id stored with a space could never be matched by anything -- which is what
   the Mini-Test rows were until 2026-09-29.

   CURRENT IDS ARE NOT REQUIRED TO BE UNIQUE, and that is recorded rather than
   hidden: RSGB-ROLO is the id of both the CW and the SSB running. Import
   resolves it to the first, as it always has. *)
procedure TContestFactoryTests.Test_NoADIFIdIsClaimedTwice;
var
   identities: TContestIdentityList;
   k, m: integer;
   a, b: TContestBase;
   former, other: TContestIdList;
   i, j: integer;
   formerCount: integer;
   who: string;
begin
   BeginTest('Test_NoADIFIdIsClaimedTwice');
   (* EVERY IDENTITY THE PROGRAM CAN ANSWER WITH, by the registry (Q108 S1):
      a contest registered by its id must not take another's ADIF id either.
      The shared identity objects -- the ADIF ids read no station. *)
   identities := IdentitiesToWalk;
   formerCount := 0;
   for k := 0 to High(identities) do
      begin
      a := identities[k];
      who := ContestWho(a);
      CheckEquals(Trim(a.ADIFContestId), a.ADIFContestId,
                  who + ': ADIF id carries whitespace');

      former := a.FormerADIFContestIds;
      for i := 0 to High(former) do
         begin
         inc(formerCount);
         CheckTrue(former[i] <> '', who + ': a blank former id');
         CheckEquals(Trim(former[i]), former[i],
                     who + ': former id carries whitespace');

         for m := 0 to High(identities) do
            begin
            b := identities[m];
            CheckTrue(former[i] <> b.ADIFContestId,
                      who + ': former id [' + former[i] +
                      '] is the current id of ' + ContestWho(b));
            if m <> k then
               begin
               other := b.FormerADIFContestIds;
               for j := 0 to High(other) do
                  begin
                  CheckTrue(former[i] <> other[j],
                            '[' + former[i] + '] is a former id of both ' +
                            who + ' and ' + ContestWho(b));
                  end;
               end;
            end;
         end;
      end;

   (* A FLOOR, so the loop cannot pass by finding nothing to check. Seven
      classes state a former id as of 2026-09-29 -- MST, European HFC, the
      Salmon Run, North Carolina, California, Ohio, British Columbia. *)
   CheckTrue(formerCount >= 7,
             'expected at least seven former ids, found ' + IntToStr(formerCount));
end;

(* THREE ROWS WERE SHIFTED BY ONE, SINCE D7.

   NRAU-BALTIC-CW had no friendly name, NRAU-BALTIC-SSB carried the CW one,
   and NZ FIELD DAY carried the SSB one -- and their WA7BNM calendar ids were
   shifted the same way, so the calendar menu on NZ Field Day opened the NRAU
   SSB page. Measured against contestcalendar.com on 2026-09-29: ref=220 is
   "NRAU-Baltic Contest, CW", ref=222 is "NRAU-Baltic Contest, SSB", and the
   Jock White Memorial Field Day is not listed at all, so it has no id -- 0,
   which disables the menu item rather than opening a wrong page.

   NZ FIELD DAY IS RENAMED, per NY4I: the event is the Jock White Memorial
   Field Day (https://www.nzart.org.nz/activities/contests/jwfd), ADIF and
   Cabrillo id JW-FD.

   These were asked of a plain TContestBase -- the ROW -- until M10 S6, when
   the base stopped reading the table. All three gained a class at M3
   (2026-10-01), and the class is what every reader asks, so the class is
   what is pinned here. The rows are deleted (M10 S8), so these literals are
   now the only record of what those rows held. *)
procedure TContestFactoryTests.Test_NRAUAndJockWhiteRowsAreNotShifted;

   procedure CheckRow(aContest: ContestType; const aFriendly: string;
                      aWA7BNM: integer; const aADIF, aCabrillo: string);
   var
      row: TContestBase;
      who: string;
   begin
      who := string(ContestTypeSA[aContest]);
      row := MakeContest(aContest);
      CheckTrue(row <> nil, who + ' has no registered class');
      if row = nil then
         begin
         Exit;
         end;
      try
         CheckEquals(aFriendly, row.FriendlyName, who + ' friendly name');
         CheckEquals(aWA7BNM, row.WA7BNMId, who + ' WA7BNM id');
         CheckEquals(aADIF, row.ADIFContestId, who + ' ADIF id');
         CheckEquals(aCabrillo, row.CabrilloName, who + ' Cabrillo name');
      finally
         row.Free;
         end;
   end;

begin
   BeginTest('Test_NRAUAndJockWhiteRowsAreNotShifted');
   (* The NRAU rows' ADIFName is blank, so their ADIF id is the enum's
      spelling -- what export writes (M1). Their Cabrillo names are WA7BNM's
      since Q15 (2026-10-16, docs/CONTEST_FACTORY_OPEN_QUESTIONS.md). *)
   CheckRow(NRAUBALTICCW, 'NRAU-Baltic Contest, CW', 220, 'NRAU-BALTIC-CW', 'NRAU-CW');
   CheckRow(NRAUBALTICSSB, 'NRAU-Baltic Contest, SSB', 222, 'NRAU-BALTIC-SSB', 'NRAU-SSB');
   CheckRow(NZFIELDDAY, 'Jock White Memorial Field Day', 0, 'JW-FD', 'JW-FD');
end;

(* M1 -- A CONTEST'S IDENTITY IS ASKED OF THE CONTEST, AND M1 CHANGED NO BYTE.

   Before M1 (2026-10-01) the exporters each spelled the rule themselves --
   "the row's ADIFName, else the enum's spelling" in four places (ADIF export,
   the UDP score broadcast, both score-posting clients), "CABName, else the
   spelling" in two, "FriendlyName, else the spelling" in one -- and read the
   calendar ids straight off the row. They all ask
   uContestRegistry.ContestIdentity now.

   THE ROW HALF IS GONE (M10 S8). Until then this compared every contest's
   getters with the ContestsArray row the exporters read before M1 -- the
   same comparison as the S0 pin, which S8 deleted with the table: the class
   is now the only source, and there is nothing left to compare it with.
   The Cabrillo CONTEST: line and the ADIF CONTEST_ID stay pinned where they
   are seen (the contest matrix records both for every contest, and
   Test_EveryContestResolvesItsOwnADIFId holds each id to its contest). The
   score-posting ids (WA7BNM, QRZ.RU), the e-mail and the friendly, display
   and domestic file names are held to literals by uTestContestIdentityPin,
   generated once at S8 from classes proven equal to the table.

   WHAT REMAINS IS THE ACCESSOR ITSELF: never nil, one instance per contest
   however often it is asked, and the registered class where there is one --
   a plain TContestBase only where there is not, which answers the enum's
   spelling for all three names. *)
procedure TContestFactoryTests.Test_IdentityIsWhatTheExportersWroteBeforeM1;
var
   c: ContestType;
   obj: TContestBase;
   who: string;
   checked: integer;
begin
   BeginTest('Test_IdentityIsWhatTheExportersWroteBeforeM1');
   checked := 0;
   for c := Low(ContestType) to High(ContestType) do
      begin
      who := string(ContestTypeSA[c]);
      obj := ContestIdentity(c);
      CheckTrue(obj <> nil, who + ': ContestIdentity answered nil');
      if obj = nil then
         begin
         Continue;
         end;

      CheckTrue(obj = ContestIdentity(c),
                who + ': a second ask built a second object');
      if ContestClassFor(c) <> nil then
         begin
         CheckTrue(obj.ClassType = ContestClassFor(c),
                   who + ' is answered by ' + obj.ClassName +
                   ', not its registered class');
         end
      else
         begin
         CheckTrue(obj.ClassType = TContestBase,
                   who + ' has no class but is answered by ' + obj.ClassName);
         (* DUMMYCONTEST, the one contest with no class: its row was blank,
            and the base's names are the enum's spelling (M10 S6). *)
         CheckEquals(who, obj.ADIFContestId, who + ' ADIF CONTEST_ID');
         CheckEquals(who, obj.CabrilloName, who + ' Cabrillo CONTEST:');
         CheckEquals(who, obj.FriendlyName, who + ' friendly name');
         CheckEquals(0, obj.WA7BNMId, who + ' WA7BNM calendar id');
         CheckEquals(0, obj.QRZRUId, who + ' QRZ.RU calendar id');
         end;
      inc(checked);
      end;

   CheckEquals(Ord(High(ContestType)) + 1, checked, 'every ContestType checked');
end;

(* EVERY CONTEST'S ADIF ID RESOLVES BACK TO THAT CONTEST -- inventory D9.

   The lookup alone, over every ContestType; uTestADIFRegression asks the same
   through the real emitter and importer. Before M1 the id of a contest with a
   blank ADIFName was '' and a blank matches nothing, so 139 contests failed
   here -- CQ WW, CQ WPX, ARRL DX, Sweepstakes and IARU among them.

   DUMMYCONTEST is "no contest" and is skipped. RSGB_ROPOCO_SSB shares its id
   with the CW running and the id alone resolves to it -- see the test below;
   an ADIF RECORD is then told apart by its mode (Test_RoPoCoRunningsAreToldApartByMode). *)
procedure TContestFactoryTests.Test_EveryContestResolvesItsOwnADIFId;
var
   contests: TContestIdentityList;
   k: integer;
   found: TContestHandle;
   id: string;
   who: string;
begin
   BeginTest('Test_EveryContestResolvesItsOwnADIFId');
   CheckEquals(Ord(DUMMYCONTEST), Ord(Low(ContestType)),
               'DUMMYCONTEST is the first ContestType');

   (* EVERY REGISTERED CONTEST (Q108 S1). "No contest" has no class, so it is
      not walked; the count of contests that resolve went with the enum walk
      -- each one is asserted by name below. *)
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      who := ContestWho(contests[k]);
      id := contests[k].ADIFContestId;
      CheckTrue(id <> '', who + ' has an ADIF id');
      CheckTrue(FindContestByADIFContestId(id, found),
                who + ': its own id [' + id + '] resolves to nothing');

      if IsLegacyContest(contests[k], RSGB_ROPOCO_SSB) then
         begin
         CheckEquals(Ord(RSGB_ROPOCO_CW), found.ToByte,
                     who + ': the shared RSGB-ROLO resolves to the CW running');
         Continue;
         end;

      (* THE HANDLE, NOT THE MEMBER: a contest registered by id has no
         member, and its id must resolve to it all the same (Q108 S3). *)
      CheckEquals(HandleOf(contests[k]).ToByte, found.ToByte,
                  who + ': its own id [' + id + '] resolves to ' +
                  ContestId(found));
      end;
end;

(* ONE ID, TWO CONTESTS -- AND ONLY ONE SUCH PAIR.

   Making the enum's spelling an id (M1) could have created a collision: a
   spelling equal to another contest's real ADIFName. Measured 2026-10-01,
   none did. The pair that exists predates M1 and is the ROW's: RSGB-ROLO is
   the ADIF id of both the CW and the SSB running, as ADIF defines it, so a
   CONTEST_ID alone cannot tell them apart. Any NEW pair fails here, because
   the second contest of it could never be re-imported. *)
procedure TContestFactoryTests.Test_OnlyRSGBRoloSharesACurrentADIFId;
var
   identities: TContestIdentityList;
   k, m: integer;
   pairs: integer;
   idC: string;
begin
   BeginTest('Test_OnlyRSGBRoloSharesACurrentADIFId');
   (* EVERY IDENTITY, by the registry (Q108 S1), each pair once. *)
   identities := IdentitiesToWalk;
   pairs := 0;
   for k := 0 to High(identities) - 1 do
      begin
      idC := identities[k].ADIFContestId;
      for m := k + 1 to High(identities) do
         begin
         if idC = identities[m].ADIFContestId then
            begin
            inc(pairs);
            CheckTrue((IsLegacyContest(identities[k], RSGB_ROPOCO_CW) and
                       IsLegacyContest(identities[m], RSGB_ROPOCO_SSB))      or
                      (IsLegacyContest(identities[k], RSGB_ROPOCO_SSB) and
                       IsLegacyContest(identities[m], RSGB_ROPOCO_CW)),
                      '[' + idC + '] is the ADIF id of both ' +
                      ContestWho(identities[k]) + ' and ' + ContestWho(identities[m]));
            end;
         end;
      end;
   (* THE ONE PAIR STILL EXISTS -- a fact about the RoPoCo runnings, not a
      count of contests. *)
   CheckEquals(1, pairs, 'contest pairs sharing a current ADIF id');
end;

(* M2 -- DEFECT #2: THE ZONE LIST IS A MEMBER OF ZoneModeType FOR EVERY CONTEST.

   FCONTEST cast a Boolean to ZoneModeType, and FPC produced 255 for 160 of
   185 contests -- neither CQ nor ITU -- so every `case CTY.ctyZoneMode of`
   in uctydat matched nothing and a zone came back 0. The contest states the
   mode now (TContestBase.GetZoneMode). This pins, for EVERY ContestType and
   through the accessor set-up reads, that the answer is a real member and
   that it is the array legend's rule: the bit set is CQ, clear is ITU -- which
   is what D7 did. Then four contests by name, whose zones are their
   exchange.

   THE BIT IS A LITERAL SINCE M10 S8, which deleted ContestsBooleanArray.
   CQ_ZONE_CONTESTS is every ContestType whose word had CQ_ZONE_MODE_BIT set,
   printed from the table by a program linking VC before it was deleted (25;
   a text count of ciCQZoneMode1 in VC.pas at 9dc93f67 gave 26, the
   constant's own declaration included).

   THE CROATIAN LEFT THE SET ON 2026-12-15 (plan F5 / Q95, NY4I's ruling):
   its multiplier counts ITU zones and its sponsor (docs/ContestRules/
   9ADX-rules.txt) has international stations send their ITU zone, so its
   CTY lookup is ITU now. *)
procedure TContestFactoryTests.Test_ZoneModeIsCQOrITUForEveryContest;
const
   CQ_ZONE_CONTESTS: set of ContestType = [
      CQ160CW, CQ160SSB, CQWPXCW, CQWPXSSB, CQWPXRTTY, CQWWCW, CQWWSSB,
      GACWWWSACW, JIDXCW, JIDXSSB, JTDX, KCJ, OKDX, UCG,
      DARCWAEDCCW, DARCWAEDCSSB, DARCXMAS, WAG, WWPMC, CQWWRTTY,
      ARRL_RTTY_ROUNDUP, WWIH, OKOMSSB, MWC];
var
   c: ContestType;
   mode: ZoneModeType;
   cqBit: boolean;
   contests: TContestIdentityList;
   k: integer;
begin
   BeginTest('Test_ZoneModeIsCQOrITUForEveryContest');
   (* THE LEGACY CONTESTS, FROZEN: the CQ bit, contest by contest. A class
      that gained or lost a CQ zone mode fails here by name. *)
   for c := Low(ContestType) to High(ContestType) do
      begin
      mode := ContestIdentity(c).ZoneMode;
      cqBit := c in CQ_ZONE_CONTESTS;
      CheckTrue((mode = CQZoneMode) = cqBit,
                string(ContestTypeSA[c]) + ' zone mode follows the CQ bit');
      end;

   (* THE INVARIANT, FOR EVERY REGISTERED CONTEST (Q108 S1): the answer is a
      member of ZoneModeType -- defect #2's 255 cannot come back. *)
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      mode := contests[k].ZoneMode;
      CheckTrue(Ord(mode) <= Ord(High(ZoneModeType)),
                ContestWho(contests[k]) + ' zone mode is out of range: ' +
                IntToStr(Ord(mode)));
      end;

   (* ONE KIND OF ZONE PER CONTEST (NY4I, 2026-12-20, after the D7 CROATIAN
      report): the zone a contest's multiplier counts and the zone CTY.DAT
      gives a logged call must be the same kind. The Croatian counted ITU
      zones while its lookup gave CQ zones (fixed 2026-12-15, Q95), and
      nothing walked every contest to find the next one. A contest that
      counts neither kind is exempt. *)
   for k := 0 to High(contests) do
      begin
      if contests[k].ZoneMultiplierZones = zmzCQZones then
         begin
         CheckTrue(contests[k].ZoneMode = CQZoneMode,
                   ContestWho(contests[k]) +
                   ' counts CQ zones but looks zones up in ITU mode');
         end;
      if contests[k].ZoneMultiplierZones = zmzITUZones then
         begin
         CheckTrue(contests[k].ZoneMode = ITUZoneMode,
                   ContestWho(contests[k]) +
                   ' counts ITU zones but looks zones up in CQ mode');
         end;
      end;

   CheckTrue(ContestIdentity(CQWWCW).ZoneMode = CQZoneMode, 'CQ WW CW uses CQ zones');
   CheckTrue(ContestIdentity(CQWWSSB).ZoneMode = CQZoneMode, 'CQ WW SSB uses CQ zones');
   CheckTrue(ContestIdentity(CQWPXCW).ZoneMode = CQZoneMode, 'CQ WPX CW uses CQ zones');
   CheckTrue(ContestIdentity(IARU).ZoneMode = ITUZoneMode, 'IARU uses ITU zones');
   CheckTrue(ContestIdentity(CROATIAN).ZoneMode = ITUZoneMode,
             'CROATIAN uses ITU zones (F5/Q95, ruled 2026-12-15)');
end;

(* M2 -- Q1, RULED BY NY4I 2026-10-01: ARRL FIELD DAY HAS NO MULTIPLIERS.
   The class said ARRLDXCC, transcribed from the row, while FCONTEST's arm set
   NoDXMults. Class and row were both corrected before set-up began reading
   the class, so the value set-up starts from is the value it ends with.
   Since M11 S4 part 2 deleted the DX kind, the question is the class's
   HasDXMultiplier, and Field Day leaves it at the base's False. *)
procedure TContestFactoryTests.Test_FieldDayHasNoDXMultiplier;
begin
   BeginTest('Test_FieldDayHasNoDXMultiplier');
   CheckFalse(ContestIdentity(ARRLFIELDDAY).HasDXMultiplier,
              'the Field Day class has no DX multiplier');
   (* The row's half of this went with the row (M10 S8); the class is the
      only statement left, and it is the literal above. *)
end;

(* M2 -- DEFECT #5 AND THE SHAPE SET-UP RELIES ON.

   A QSO party has TWO domestic files: the host's counties, which every other
   station loads and which in-state detection reads (DomesticFileName), and
   the in-state file (InStateDomesticFileName). Colorado's row had them
   shifted -- Email held 'colorado_cty' and DF was empty -- so its county file
   had no name. For every party, through the accessor set-up reads: both
   names are given, the county file is the in-state name plus _cty, and both
   ship. *)
procedure TContestFactoryTests.Test_EveryQSOPartyNamesBothDomesticFiles;
var
   contests: TContestIdentityList;
   k: integer;
   obj: TContestBase;
   who: string;
   parties: integer;
begin
   BeginTest('Test_EveryQSOPartyNamesBothDomesticFiles');
   parties := 0;
   (* EVERY REGISTERED CONTEST, BY THE REGISTRY -- an invariant, so a
      contest registered by its id is held to it too (Q108 S1). *)
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := contests[k];
      who := ContestWho(obj);
      if not obj.IsUSQSOParty then
         begin
         CheckEquals('', obj.InStateDomesticFileName,
                     who + ' is no party and has no in-state file');
         Continue;
         end;
      inc(parties);
      CheckTrue(obj.InStateDomesticFileName <> '', who + ' names its in-state file');
      CheckEquals(obj.InStateDomesticFileName + '_cty', obj.DomesticFileName,
                  who + ' county file is the in-state name plus _cty');
      CheckTrue(FileExists(ShippedDomDir + obj.DomesticFileName + '.dom'),
                who + ' county file ' + obj.DomesticFileName + '.dom ships');
      CheckTrue(FileExists(ShippedDomDir + obj.InStateDomesticFileName + '.dom'),
                who + ' in-state file ' + obj.InStateDomesticFileName + '.dom ships');
      end;
   CheckTrue(parties >= 15, 'only ' + IntToStr(parties) + ' QSO parties found');

   CheckEquals('colorado_cty', ContestIdentity(COLORADOQSOPARTY).DomesticFileName,
               'Colorado names its county file');
   CheckEquals('', ContestIdentity(COLORADOQSOPARTY).SubmissionEmail,
               'and a file name is no longer its e-mail address');
end;

(* EVERY DOMESTIC FILE A CONTEST CAN LOAD IS IN target\dom -- Q108 S1,
   2026-10-16 (design 8.2u). It replaces the party-only half of
   Lint-DomCoverage's source scan with the program's own answers, for EVERY
   registered contest: DomesticFileName (the file every other station loads),
   InStateDomesticFileName (a party's in-state file) and the DomesticFile its
   DescribeSession states, at a roster of entrants on four continents, in and
   out of the host state -- and every file those INCLUDE, as logdom follows
   them. Each name gets '.dom', as FCONTEST appends DOM_EXTENSION, and is
   looked up through uAppPaths.ExistingDataFile, the case-tolerant match
   ShippedDomFilePath uses, so a name that differs from the file only in case
   passes exactly where the program finds it (Linux included).

   WHAT SHIPS is the installer's question, not this one: full.nsi takes the
   whole directory. *)
procedure TContestFactoryTests.Test_EveryDomesticFileAContestCanLoadExists;
const
   ROSTER_COUNT = 9;
var
   roster: array[0..ROSTER_COUNT - 1] of TStationContext;
   contests: TContestIdentityList;
   k, s, i: integer;
   obj: TContestBase;
   session: TSessionDefaults;
   names: TStringList;
   checked: integer;

   function Entrant(const aCall, aCountry: string; aContinent: ContinentType;
                    const aState: string; aInHost: boolean): TStationContext;
   begin
      Result := NoStation;
      Result.MyCall := aCall;
      Result.MyCountry := CallString(aCountry);
      Result.MyContinent := aContinent;
      Result.MyState := aState;
      Result.InHostState := aInHost;
   end;

   procedure Want(const aName, aWhy: string);
   begin
      if (aName <> '') and (names.IndexOf(aName + '|' + aWhy) < 0) then
         begin
         names.Add(aName + '|' + aWhy);
         end;
   end;

   (* The file, and every file it INCLUDEs -- logdom.incfile's rule: the
      text after 'INCLUDE FILE' and one character, a file name. *)
   procedure CheckFile(const aFile, aWhy: string; aDepth: integer);
   var
      path: string;
      lines: TStringList;
      j: integer;
      line: string;
   begin
      path := ExistingDataFile(ShippedDomDir + aFile);
      Inc(checked);
      CheckTrue(FileExists(path), aWhy + ': ' + aFile + ' is in target' + PathDelim + 'dom');
      if (not FileExists(path)) or (aDepth > 4) then
         begin
         Exit;
         end;
      lines := TStringList.Create;
      try
         lines.LoadFromFile(AnsiString(path));
         for j := 0 to lines.Count - 1 do
            begin
            line := TrimLeft(lines[j]);
            if Copy(line, 1, Length('INCLUDE FILE')) = 'INCLUDE FILE' then
               begin
               CheckFile(Trim(Copy(line, Length('INCLUDE FILE') + 2, 200)),
                         aWhy + ', included by ' + aFile, aDepth + 1);
               end;
            end;
      finally
         lines.Free;
         end;
   end;

begin
   BeginTest('Test_EveryDomesticFileAContestCanLoadExists');
   roster[0] := Entrant('K0AAA', 'K', NorthAmerica, 'KS', False);
   roster[1] := Entrant('K0AAA', 'K', NorthAmerica, 'KS', True);
   roster[2] := Entrant('VE3AAA', 'VE', NorthAmerica, 'ON', False);
   roster[3] := Entrant('DL1AAA', 'DL', Europe, '', False);
   roster[4] := Entrant('JA1AAA', 'JA', Asia, '', False);
   roster[5] := Entrant('UA3AAA', 'UA', Europe, '', False);
   roster[6] := Entrant('OK1AAA', 'OK', Europe, '', False);
   roster[7] := Entrant('ON4AAA', 'ON', Europe, '', False);
   roster[8] := Entrant('PY1AAA', 'PY', SouthAmerica, '', False);

   names := TStringList.Create;
   try
      contests := ContestsToWalk;
      for k := 0 to High(contests) do
         begin
         obj := contests[k];
         Want(obj.DomesticFileName, ContestWho(obj) + ' DomesticFileName');
         Want(obj.InStateDomesticFileName, ContestWho(obj) + ' InStateDomesticFileName');
         for s := Low(roster) to High(roster) do
            begin
            session := TSessionDefaults.Create;
            try
               obj.DescribeSession(roster[s], session);
               if session.IsStated(svDomesticFile) then
                  begin
                  Want(session.DomesticFile, ContestWho(obj) + ' DescribeSession at ' +
                       roster[s].MyCall);
                  end;
            finally
               session.Free;
               end;
            end;
         end;

      checked := 0;
      for i := 0 to names.Count - 1 do
         begin
         CheckFile(Copy(names[i], 1, Pos('|', names[i]) - 1) + '.dom',
                   Copy(names[i], Pos('|', names[i]) + 1, MaxInt), 0);
         end;
      (* A FLOOR: the loop cannot pass by finding nothing to check. *)
      CheckTrue(checked >= 50, 'only ' + IntToStr(checked) + ' domestic files checked');
   finally
      names.Free;
      end;
end;

(* THE ANSWER AGAINST THE EXCHANGE ITSELF, 2026-12-24: a contest says that it
   sends MY SECTION (SendsSectionNotState) exactly when the exchange it sets up
   carries the station's section. The readiness check asks for the one or the
   other by it. *)
procedure TContestFactoryTests.Test_TheContestsThatSendTheSectionSaySo;
const
   SECTION_MARK = 'ZQX';
var
   contests: TContestIdentityList;
   station: TStationContext;
   session: TSessionDefaults;
   k: integer;
   sending: integer;
   sends: boolean;
begin
   BeginTest('Test_TheContestsThatSendTheSectionSaySo');
   station := NoStation;
   station.MyCall := 'K0AAA';
   station.MyCountry := 'K';
   station.MySection := SECTION_MARK;
   sending := 0;
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      session := TSessionDefaults.Create;
      try
         contests[k].DescribeSession(station, session);
         sends := Pos(SECTION_MARK, string(session.CQExchangeCW) +
                                    string(session.SPExchangeCW)) > 0;
      finally
         session.Free;
         end;
      CheckEquals(BoolToStr(sends, True),
                  BoolToStr(contests[k].SendsSectionNotState, True),
                  ContestWho(contests[k]) + ' sends MY SECTION');
      if sends then
         begin
         Inc(sending);
         end;
      end;
   (* Both Sweepstakes, Field Day and Winter Field Day at least: the walk cannot
      pass by finding nobody who sends one. *)
   CheckTrue(sending >= 4, IntToStr(sending) + ' contests send the section');
end;

(* M2 -- DEFECT #1, THE SEPARATOR ITSELF. FCONTEST built 'DOM' + name and no
   file of that name exists, so no station was ever in state. A name that is
   not on disk comes back unchanged from the case-tolerant lookup, so this
   asserts the composition: the dom directory, the platform's separator, the
   name. *)
procedure TContestFactoryTests.Test_ShippedDomFilePathHasItsSeparator;
var
   path: string;
begin
   BeginTest('Test_ShippedDomFilePathHasItsSeparator');
   path := ShippedDomFilePath('no_such_file_m2.dom');
   CheckEquals(DataFilePath('dom' + PathDelim + 'no_such_file_m2.dom'), path,
               'the shipped dom file is dom, a separator, then the name');
   CheckTrue(Pos('dom' + PathDelim + 'no_such_file_m2.dom', path) > 0,
             'the separator is there');
end;

(* M2 -- THE KEY RULE, EnumDOM2's LINE FOR LINE. Before '=', cut at '>',
   trimmed, compared without case. INCLUDE lines declare nothing, and an empty
   MY STATE is in nobody's state. *)
procedure TContestFactoryTests.Test_DomFileKeysAreEnumDOM2sRule;
var
   lines: TStringList;
begin
   BeginTest('Test_DomFileKeysAreEnumDOM2sRule');
   CheckEquals('APH', DomFileLineKey('APH = Apache'), 'the text before =');
   CheckEquals('APH', DomFileLineKey('  aph>Apache County = APH'),
               'cut at >, trimmed, upper-cased');
   CheckEquals('', DomFileLineKey('INCLUDE FILE S50.DOM'), 'an include declares nothing');
   CheckEquals('', DomFileLineKey(''), 'nor does an empty line');

   lines := TStringList.Create;
   try
      lines.Add('INCLUDE FILE S50.DOM');
      lines.Add('APH = Apache');
      lines.Add('COC>Cochise = COC');
      CheckTrue(DomFileDeclaresKey(lines, 'COC'), 'a key is declared');
      CheckTrue(DomFileDeclaresKey(lines, 'aph'), 'whatever its case');
      CheckFalse(DomFileDeclaresKey(lines, 'KS'), 'a state that is not a key is not');
      CheckFalse(DomFileDeclaresKey(lines, ''), 'an empty MY STATE is never in state');
      CheckFalse(DomFileDeclaresKey(lines, 'S50.DOM'), 'an include is not followed');
   finally
      lines.Free;
      end;
end;

(* M2 -- DEFECT #1 END TO END, OVER THE SHIPPED FILES: for every QSO party, a
   station whose MY STATE is the first key of the party's county file is in
   state -- what the contest matrix's us-host variant states -- and one whose
   MY STATE is not a key is not. Before the fix the first could not be true
   for any party, because the file was never found. *)
procedure TContestFactoryTests.Test_AnInStateStationIsFoundInItsCountyFile;
var
   contests: TContestIdentityList;
   k: integer;
   obj: TContestBase;
   lines: TStringList;
   path, firstKey: string;
   i: integer;
begin
   BeginTest('Test_AnInStateStationIsFoundInItsCountyFile');
   (* EVERY REGISTERED CONTEST, BY THE REGISTRY -- an invariant, so a
      contest registered by its id is held to it too (Q108 S1). *)
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      obj := contests[k];
      if not obj.IsUSQSOParty then
         begin
         Continue;
         end;
      path := ShippedDomDir + obj.DomesticFileName + '.dom';
      firstKey := '';
      lines := TStringList.Create;
      try
         if FileExists(path) then
            begin
            lines.LoadFromFile(AnsiString(path));
            end;
         for i := 0 to lines.Count - 1 do
            begin
            firstKey := DomFileLineKey(lines[i]);
            if firstKey <> '' then
               begin
               Break;
               end;
            end;
      finally
         lines.Free;
         end;
      CheckTrue(firstKey <> '', ContestWho(obj) + ' county file declares a key');
      CheckTrue(DomFileOnDiskDeclaresKey(path, firstKey),
                ContestWho(obj) + ' finds ' + firstKey + ' in state');
      CheckFalse(DomFileOnDiskDeclaresKey(path, 'NOT-A-COUNTY'),
                 ContestWho(obj) + ' does not find a non-key in state');
      end;
end;

(* ScoreQSO IS THE ONE PUBLIC SCORING ENTRY POINT, AND ITS ORDER IS THE RULE
   -- M3, 2026-10-01 (docs/CONTEST_OWNERSHIP_DESIGN.md 7.7):

     1. an off-band QSO scores 0, even under a stated override (7.4);
     2. a stated QSO POINTS ... override scores the QSOs it matches, first
        match winning in the engine's order -- domestic CW, DX CW, domestic
        phone, DX phone; FM and digital match none of them;
     3. otherwise the contest's own rule.

   Idaho is the contest because it is the one that states its bands, so all
   three steps are visible in one class: 20 m is in, 30 m is out, and its rule
   (CW 2, phone and FM 1, digital 2) differs from every override value used.

   THE ZERO-VALUE STATION STATES NO OVERRIDE. That is what the Stated flag
   buys over copying the setting's -1: a FillChar'd context scores by the
   contest's rule, not 0. And a stated override OF 0 is a real statement. *)
procedure TContestFactoryTests.Test_ScoreQSORunsBandThenOverridesThenTheRule;
var
   obj: TContestBase;
   station: TStationContext;
   qso: ContestExchange;

   function Score(aBand: BandType; aMode: ModeType;
                  const aDomesticQTH: string): integer;
   var
      rx: ContestExchange;
   begin
      rx.Clear;
      rx.Band := aBand;
      rx.Mode := aMode;
      rx.DomesticQTH := ShortString(aDomesticQTH);
      rx.QSOPoints := 99;
      obj.ScoreQSO(rx);
      Result := rx.QSOPoints;
   end;

begin
   BeginTest('Test_ScoreQSORunsBandThenOverridesThenTheRule');
   obj := MakeContest(IDAHOQSOPARTY);
   CheckTrue(obj <> nil, 'Idaho QSO Party has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      (* No override stated: the contest's rule. Every worked station is in
         the host area (the table knows every QTH -- the host-area rule's
         place in this order is uTestHostAreaRule's). *)
      FillChar(station, SizeOf(station), 0);
      station := WithHostAreaTable(station);
      obj.SetStation(station);
      CheckEquals(2, Score(Band20, CW, 'ADA'), 'no override: Idaho CW is 2');
      CheckEquals(1, Score(Band20, Phone, 'ADA'), 'no override: Idaho phone is 1');

      (* Each override, on the QSOs it matches and no others. *)
      station.PointOverrides.DomesticCW.Stated := True;
      station.PointOverrides.DomesticCW.Points := 7;
      obj.SetStation(station);
      CheckEquals(7, Score(Band20, CW, 'ADA'), 'domestic CW override scores a domestic CW QSO');
      CheckEquals(2, Score(Band20, CW, ''), 'domestic CW override leaves a DX CW QSO to the rule');
      CheckEquals(2, Score(Band20, Digital, 'ADA'), 'no override matches digital');
      CheckEquals(0, Score(Band30, CW, 'ADA'), 'the band check runs BEFORE the override');

      station.PointOverrides.DXCW.Stated := True;
      station.PointOverrides.DXCW.Points := 9;
      obj.SetStation(station);
      CheckEquals(9, Score(Band20, CW, ''), 'DX CW override scores a DX CW QSO');
      CheckEquals(7, Score(Band20, CW, 'ADA'), 'domestic CW still wins for a domestic QSO');

      station.PointOverrides.DomesticPhone.Stated := True;
      station.PointOverrides.DomesticPhone.Points := 4;
      station.PointOverrides.DXPhone.Stated := True;
      station.PointOverrides.DXPhone.Points := 6;
      obj.SetStation(station);
      CheckEquals(4, Score(Band20, Phone, 'ADA'), 'domestic phone override');
      CheckEquals(6, Score(Band20, Phone, ''), 'DX phone override');
      CheckEquals(1, Score(Band20, FM, 'ADA'), 'FM is not Phone to the overrides: the rule scores it');
      CheckEquals(0, Score(Band17, Phone, ''), 'off-band phone is 0 under an override too');

      (* A stated ZERO is a statement, not "not stated". *)
      station.PointOverrides.DomesticCW.Points := 0;
      obj.SetStation(station);
      CheckEquals(0, Score(Band20, CW, 'ADA'), 'a stated 0 scores 0');
   finally
      obj.Free;
      end;

   (* THE HELPER ALONE, as the classless engine path calls it: no override
      stated leaves the record untouched and answers False. *)
   FillChar(station, SizeOf(station), 0);
   qso.Clear;
   qso.Mode := CW;
   qso.QSOPoints := 99;
   CheckFalse(ApplyQSOPointOverride(station.PointOverrides, qso),
              'no override stated answers False');
   CheckEquals(99, qso.QSOPoints, 'and leaves the points alone');
end;

(* THE DUPE POLICY IS THE CONTEST'S -- M3, 2026-10-01; restated at M10 S4.

   LOGSUBS2 used to skip the dupe flag when the GLOBAL point method was
   AlwaysOnePointPerQSO ("ignores dupes"). It asks
   ContestIdentity(Contest).MarksDupes now. Until M10 S4 this test held the
   answer to "row QP <> AlwaysOnePointPerQSO" for every ContestType. S4
   deleted the point method as a concept, and the base's MarksDupes became
   the constant True -- equal to that row answer everywhere, because exactly
   two rows held AlwaysOnePointPerQSO (INTERNET SPRINT and SRR-JR) and they
   are exactly the two classes that override MarksDupes to say False.

   SO THE RULE IS NOW STATED HERE BY NAME, for EVERY ContestType -- class or
   not, DUMMYCONTEST included: those two ignore dupes and nothing else does.
   A third contest that starts ignoring dupes, or either of the two that
   stops, fails here rather than in a contest. *)
procedure TContestFactoryTests.Test_EveryContestMarksDupesButTheTwoThatIgnoreThem;
var
   identities: TContestIdentityList;
   k: integer;
   ignoresDupes: boolean;
begin
   BeginTest('Test_EveryContestMarksDupesButTheTwoThatIgnoreThem');
   (* EVERY IDENTITY, BY THE REGISTRY (Q108 S1): the two are a frozen
      exception set, and a contest registered by its id may not join it. *)
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      ignoresDupes := IsLegacyContest(identities[k], INTERNETSPRINT) or
                      IsLegacyContest(identities[k], YOUTHCHAMPIONSHIPRF);
      CheckTrue(identities[k].MarksDupes = not ignoresDupes,
                ContestWho(identities[k]) + ' MarksDupes');
      end;
   CheckFalse(ContestIdentity(INTERNETSPRINT).MarksDupes,
              'Internet Sprint ignores dupes');
   CheckFalse(ContestIdentity(YOUTHCHAMPIONSHIPRF).MarksDupes,
              'the Youth Championship of Russia ignores dupes');
   CheckTrue(ContestIdentity(CQWWCW).MarksDupes, 'CQ WW CW marks dupes');
   CheckTrue(ContestIdentity(DUMMYCONTEST).MarksDupes,
             'DUMMYCONTEST marks dupes -- the base''s answer');
end;

(* M3 -- A BASE CLASS IS A FAMILY, AND THE FAMILIES ARE A CLOSED LIST.

   TContestFixedPoints RETIRED AT M3 (2026-10-01). It was a MECHANISM base --
   "contests that score a number per mode", some twenty-five sponsors -- and
   NY4I's ownership ruling allows a base only for a FAMILY, contests under one
   rule (CONTEST_OWNERSHIP_DESIGN.md 1.5). Its subclasses now sit on
   TContestBase and call FixedModePoints as a helper.

   SO EVERY REGISTERED CLASS'S PARENT IS TContestBase OR ONE OF THE FAMILY
   BASES BELOW, AND EVERY FAMILY BASE SITS ON TContestBase ITSELF. The list is
   the ratchet: a new base fails this test until somebody adds it here, which
   is the moment to ask whether it is a family or a convenience. Families are
   NOT invented for resemblance -- a contest that looks like another starts
   as a COPY it owns (1.4).

   NRAU-BALTIC IS THE FAMILY M3 ADDED, by NY4I's ruling. Its two members are
   counted, so a third contest cannot be slipped under it unnoticed. *)
procedure TContestFactoryTests.Test_EveryClassSitsOnTheBaseOrAFamily;
const
   FamilyCount = 9;
var
   q108Contests: TContestIdentityList;
   k: integer;
   families: array[0..FamilyCount - 1] of TClass;
   obj: TContestBase;
   parent: TClass;
   i, direct, nrau: integer;
   known: boolean;
begin
   BeginTest('Test_EveryClassSitsOnTheBaseOrAFamily');

   families[0] := TContestStateQSOPartyBase;
   families[1] := TContestARRLDXBase;
   families[2] := TContestARRLSSBase;
   families[3] := TContestCQWWBase;
   families[4] := TContestCQWPXBase;
   families[5] := TContestNRAUBalticBase;
   (* The three rules texts are one but for the mode, the date and the entry
      classes -- see the unit's header (issue 466). *)
   families[6] := TContestBARTGSprintBase;
   (* One rules page for both runnings (issue 35). *)
   families[7] := TContestRSGBRoLoBase;
   (* One rules document for both modes (issue 331). *)
   families[8] := TContestCQ160Base;

   for i := 0 to FamilyCount - 1 do
      begin
      CheckTrue(families[i].ClassParent = TContestBase,
                families[i].ClassName + ' sits on TContestBase -- a family is'
                + ' never nested under another base');
      end;

   direct := 0;
   nrau := 0;
   (* EVERY REGISTERED CONTEST, BY THE REGISTRY -- an invariant, so a
      contest registered by its id is held to it too (Q108 S1). *)
   q108Contests := ContestsToWalk;
   for k := 0 to High(q108Contests) do
      begin
      obj := NewContestLike(q108Contests[k], WithHostAreaTable(NoStation));
      try
         parent := obj.ClassParent;
         known := parent = TContestBase;
         if known then
            begin
            inc(direct);
            end;
         for i := 0 to FamilyCount - 1 do
            begin
            if parent = families[i] then
               begin
               known := True;
               end;
            end;
         if parent = TContestNRAUBalticBase then
            begin
            inc(nrau);
            end;
         CheckTrue(known,
                   ContestWho(obj) + ' sits on '
                   + parent.ClassName + ', which is neither TContestBase nor a'
                   + ' listed family base');
      finally
         obj.Free;
         end;
      end;

   CheckEquals(2, nrau, 'the NRAU-Baltic family is its CW and SSB runnings');

   (* A FLOOR, so the loop cannot pass by finding nothing: the 25 former
      TContestFixedPoints contests alone put more than twenty on the base. *)
   CheckTrue(direct >= 20,
             'only ' + IntToStr(direct) + ' classes sit on TContestBase directly');
end;

(* NRAU-BALTIC -- ONE CONTEST, TWO RUNNINGS (NY4I, 2026-10-01).

   The legacy arm is TwoPointsPerQSO for both rows: 2 on every mode. Asserted
   on all four modes for both runnings, because the reason the family base
   exists is that points per mode may one day differ -- and the day they do,
   this is what has to change, deliberately.

   IDENTITY. The four fields that differ between the two rows are stated per
   mode class; everything else is the family's. The calendar ids are the ones
   bf395987 un-shifted (220 CW, 222 SSB). The Cabrillo names were what TR4W
   had always sent (NRAU-BALTIC-CW / -SSB) until Q15 (NY4I, 2026-10-16,
   docs/CONTEST_FACTORY_OPEN_QUESTIONS.md): they are now WA7BNM's NRAU-CW /
   NRAU-SSB, and the ADIF ids stay the ADIF enumeration's NRAU-BALTIC-*. So
   the two names are pinned apart. *)
procedure TContestFactoryTests.Test_NRAUBalticIsOneContestInTwoModes;

   procedure CheckRunning(aContest: ContestType; const aWhat, aCabrillo,
                          aName, aFriendly: string; aWA7BNM: integer);
   var
      obj: TContestBase;
   begin
      obj := MakeContest(aContest);
      CheckTrue(obj <> nil, aWhat + ' has no registered class');
      if obj = nil then
         begin
         Exit;
         end;
      try
         CheckTrue(obj.ClassParent = TContestNRAUBalticBase,
                   aWhat + ' is a member of the NRAU-Baltic family');
         CheckEquals(2, PointsFor(obj, CW), aWhat + ' CW');
         CheckEquals(2, PointsFor(obj, Phone), aWhat + ' phone');
         CheckEquals(2, PointsFor(obj, Digital), aWhat + ' digital');
         CheckEquals(2, PointsFor(obj, FM), aWhat + ' FM');

         CheckEquals(aCabrillo, obj.CabrilloName, aWhat + ' Cabrillo name');
         CheckEquals(aName, obj.ADIFContestId, aWhat + ' ADIF id');
         CheckEquals(aFriendly, obj.FriendlyName, aWhat + ' friendly name');
         CheckEquals(aWA7BNM, obj.WA7BNMId, aWhat + ' WA7BNM id');
         CheckEquals('nrau', obj.DomesticFileName, aWhat + ' domestic file');
         CheckEquals(Ord(RSTQSONumberAndDomesticQTHExchange), Ord(obj.ExchangeKind),
                     aWhat + ' exchange');
         CheckFalse(obj.IsUSQSOParty, aWhat + ' is not a US QSO party');
      finally
         obj.Free;
         end;
   end;

begin
   BeginTest('Test_NRAUBalticIsOneContestInTwoModes');
   CheckRunning(NRAUBALTICCW, 'NRAU-Baltic CW', 'NRAU-CW', 'NRAU-BALTIC-CW',
                'NRAU-Baltic Contest, CW', 220);
   CheckRunning(NRAUBALTICSSB, 'NRAU-Baltic SSB', 'NRAU-SSB', 'NRAU-BALTIC-SSB',
                'NRAU-Baltic Contest, SSB', 222);
end;

(* THE SSB SPRINT IS ITS OWN CONTEST (NY4I, 2026-10-01: "a different contest
   with a different sponsor so keep it separate").

   So it sits on TContestBase -- not under, and not beside as a family member
   of, the NCJ's NA Sprint classes -- and states OnePointPerQSO itself. Its
   ADIF and Cabrillo names are the ones its row STATES, NA-SPRINT-SSB, not its
   enum spelling SSB-SPRINT. Q16 (NY4I, 2026-10-16,
   docs/CONTEST_FACTORY_OPEN_QUESTIONS.md) kept them -- WA7BNM and the ADIF
   enumeration say NA-SPRINT-SSB -- and made the friendly name the sponsor's,
   "North American SSB Sprint". *)
procedure TContestFactoryTests.Test_SprintSSBIsItsOwnContest;
var
   obj: TContestBase;
begin
   BeginTest('Test_SprintSSBIsItsOwnContest');
   obj := MakeContest(SPRINTSSB);
   CheckTrue(obj <> nil, 'Sprint SSB has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      CheckTrue(obj.ClassParent = TContestBase, 'Sprint SSB sits on TContestBase');
      CheckEquals('TContestSprintSSB', obj.ClassName, 'Sprint SSB is its own class');

      CheckEquals(1, PointsFor(obj, CW), 'Sprint SSB CW');
      CheckEquals(1, PointsFor(obj, Phone), 'Sprint SSB phone');
      CheckEquals(1, PointsFor(obj, Digital), 'Sprint SSB digital');
      CheckEquals(1, PointsFor(obj, FM), 'Sprint SSB FM');

      CheckEquals('NA-SPRINT-SSB', obj.CabrilloName, 'Sprint SSB Cabrillo name');
      CheckEquals('NA-SPRINT-SSB', obj.ADIFContestId, 'Sprint SSB ADIF id');
      CheckEquals('North American SSB Sprint', obj.FriendlyName,
                  'Sprint SSB friendly name');
      CheckEquals(242, obj.WA7BNMId, 'Sprint SSB WA7BNM id');
   finally
      obj.Free;
      end;
end;

(* A Locust QSO Party contact's points: aCall, aName, on aBand in aMode. *)
function LocustPoints(aContest: TContestBase; aMode: ModeType; aBand: BandType;
                      const aCall, aName: ShortString): integer;
var
   qso: ContestExchange;
begin
   qso.Clear;
   qso.Band := aBand;
   qso.Mode := aMode;
   qso.Callsign := aCall;
   qso.Name := aName;
   qso.QSOPoints := 99;
   aContest.ScoreQSO(qso);
   Result := qso.QSOPoints;
end;

(* THE LOCUST QSO PARTY -- LQPQSOPointMethod, TRANSCRIBED.

   1000 a contact; 5000 when the name is LOCUST or the call is K6VVA. Every
   mode and every band score, because the legacy arm asks neither: the
   calendar says CW on 80 and 40 m only, and that is a question for NY4I, not
   a rule to slip in with the move. The 20 m and phone cases pin that the
   class did NOT narrow it.

   And it is NOT a state QSO party, which the party base's header claimed
   until M3. *)
procedure TContestFactoryTests.Test_LocustScoresItsLegacyArm;
var
   obj: TContestBase;
begin
   BeginTest('Test_LocustScoresItsLegacyArm');
   obj := MakeContest(LQP);
   CheckTrue(obj <> nil, 'Locust has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      CheckTrue(obj.ClassParent = TContestBase, 'Locust sits on TContestBase');
      CheckFalse(obj is TContestStateQSOPartyBase,
                 'Locust is not on the state-party base');
      CheckFalse(obj.IsUSQSOParty, 'Locust is not a US state QSO party');
      CheckEquals('', obj.HostState, 'Locust has no host state');

      CheckEquals(1000, LocustPoints(obj, CW, Band40, 'W1AW', 'JOE'),
                  'an ordinary contact');
      CheckEquals(5000, LocustPoints(obj, CW, Band40, 'W1AW', 'LOCUST'),
                  'the name LOCUST');
      CheckEquals(5000, LocustPoints(obj, CW, Band80, 'K6VVA', 'RICK'),
                  'the sponsor K6VVA');
      CheckEquals(5000, LocustPoints(obj, CW, Band80, 'K6VVA', 'LOCUST'),
                  'both at once is still 5000, not more');
      CheckEquals(1000, LocustPoints(obj, CW, Band40, 'K6VVA/7', 'JOE'),
                  'the call must match exactly -- K6VVA/7 is not K6VVA');
      CheckEquals(1000, LocustPoints(obj, Phone, Band20, 'W1AW', 'JOE'),
                  'phone on 20 m still scores: the arm asks neither');

      CheckEquals('LOCUST QSO PARTY', obj.CabrilloName, 'Locust Cabrillo name');
      CheckEquals('LOCUST QSO PARTY', obj.ADIFContestId, 'Locust ADIF id');
      CheckEquals('Locust QSO Party', obj.FriendlyName, 'Locust friendly name');
      CheckEquals(446, obj.WA7BNMId, 'Locust WA7BNM id');
   finally
      obj.Free;
      end;
end;

(* THE JOCK WHITE MEMORIAL FIELD DAY -- NZFieldDayQSOPointMethod, TRANSCRIBED.

   A ZL contact is 5 on CW and 3 on everything else; any other country is 10.
   And the arm writes a second field: a contact in OUR branch (zone) earns no
   branch multiplier, so ZoneMult is cleared. Our branch is MY BRANCH NUMBER
   since issue 320; the legacy arm read it from MY ZONE. *)
procedure TContestFactoryTests.Test_JockWhiteScoresItsLegacyArm;
var
   obj: TContestBase;
   station: TStationContext;

   function Score(aMode: ModeType; const aCountry: ShortString; aZone: byte;
                  out aZoneMult: boolean): integer;
   var
      qso: ContestExchange;
   begin
      qso.Clear;
      qso.Band := Band40;
      qso.Mode := aMode;
      qso.QTH.CountryID := aCountry;
      qso.Zone := aZone;
      qso.ZoneMult := True;
      qso.QSOPoints := 99;
      obj.ScoreQSO(qso);
      aZoneMult := qso.ZoneMult;
      Result := qso.QSOPoints;
   end;

var
   zoneMult: boolean;
begin
   BeginTest('Test_JockWhiteScoresItsLegacyArm');
   obj := MakeContest(NZFIELDDAY);
   CheckTrue(obj <> nil, 'Jock White Field Day has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      CheckTrue(obj.ClassParent = TContestBase,
                'Jock White Field Day sits on TContestBase');

      FillChar(station, SizeOf(station), 0);
      station.MyCountry := 'ZL';
      station.MyBranchNumber := '03';
      station.MyZone := 32;
      station.MyZoneValid := True;
      obj.SetStation(station);

      CheckEquals(5, Score(CW, 'ZL', 4, zoneMult), 'ZL on CW');
      CheckTrue(zoneMult, 'another branch keeps its multiplier');
      CheckEquals(3, Score(Phone, 'ZL', 4, zoneMult), 'ZL on phone');
      CheckEquals(3, Score(Digital, 'ZL', 4, zoneMult), 'ZL on digital scores the phone value');
      CheckEquals(3, Score(FM, 'ZL', 4, zoneMult), 'ZL on FM scores the phone value');
      CheckEquals(10, Score(CW, 'VK', 4, zoneMult), 'outside ZL on CW');
      CheckEquals(10, Score(Phone, 'K', 4, zoneMult), 'outside ZL on phone');

      CheckEquals(5, Score(CW, 'ZL', 3, zoneMult), 'own branch still scores');
      CheckFalse(zoneMult, 'our own branch earns no branch multiplier');
      Score(CW, 'ZL', 32, zoneMult);
      CheckTrue(zoneMult, 'a branch that equals our CQ zone is another branch');

      (* MY BRANCH NUMBER unset counts as 00, as the arm's StrToIntDef gave. *)
      FillChar(station, SizeOf(station), 0);
      obj.SetStation(station);
      Score(CW, 'ZL', 0, zoneMult);
      CheckFalse(zoneMult, 'an unset branch is 00, and matches branch 00');
      Score(CW, 'ZL', 3, zoneMult);
      CheckTrue(zoneMult, 'an unset branch does not match branch 3');

      CheckEquals('JW-FD', obj.CabrilloName, 'Cabrillo name');
      CheckEquals('JW-FD', obj.ADIFContestId, 'ADIF id');
      CheckEquals(1, Length(obj.FormerADIFContestIds), 'one former ADIF id');
      if Length(obj.FormerADIFContestIds) = 1 then
         begin
         CheckEquals('NZ FIELD DAY', obj.FormerADIFContestIds[0],
                     'the enum spelling export wrote before the rename');
         end;
      CheckEquals('Jock White Memorial Field Day', obj.FriendlyName, 'friendly name');
      CheckEquals(0, obj.WA7BNMId, 'not on the calendar: 0 disables the menu item');
      (* The row's BranchZones kind went with ZoneMultType (M11 S5 part 2):
         the class has a zone multiplier, the 99 NZART branches. *)
      CheckTrue(obj.HasZoneMultiplier, 'branch multipliers');
      CheckEquals(99, obj.ZoneMultiplierCount, 'the NZART branches, 1 to 99');
   finally
      obj.Free;
      end;
end;

(* THE CROATIAN DX CONTEST ADDS ITS NIGHT POINTS BY THE HOUR THE QSO WAS
   RECORDED IN.

   NY4I, 2026-10-01: "the event source is the wall clock recorded in the
   QSO". The legacy arm read the PC's clock at scoring time, so a rescore at
   23:30 UTC moved every QSO. THIS TEST CANNOT PASS IF ANY CLOCK IS READ:
   it asserts the day value and the night value for the same contact in one
   run, and whatever hour the machine says, one of the two would be wrong.

   The window is 23:00-04:59 UTC, and both edges are pinned. IT PINNED A
   DOUBLING UNTIL 2026-12-20, the legacy arm's; the sponsor ADDS 2 to each
   QSO, for every entrant (docs/ContestRules/9ADX-rules.txt and -HR.txt).
   The whole points table is uTestContestCroatian's. *)
procedure TContestFactoryTests.Test_CroatianNightPointsReadTheQSOsRecordedHour;
var
   obj: TContestBase;
   station: TStationContext;

   function Points(aHour, aMinute: byte): integer;
   begin
      Result := PointsAtRecordedTime(obj, Band20, 'W1AW', 'K', NorthAmerica,
                                     aHour, aMinute);
   end;

begin
   BeginTest('Test_CroatianNightPointsReadTheQSOsRecordedHour');
   obj := MakeContest(CROATIAN);
   CheckTrue(obj <> nil, 'Croatian has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      CheckTrue(obj.ClassParent = TContestBase, 'Croatian sits on TContestBase');
      CheckEquals('TContestCroatian', obj.ClassName, 'Croatian is its own class');

      FillChar(station, SizeOf(station), 0);
      station.MyCountry := 'DL';
      station.MyContinent := Europe;
      obj.SetStation(station);

      CheckEquals(3, Points(12, 0), 'midday: the day value');
      CheckEquals(3, Points(22, 59), '22:59 is still day');
      CheckEquals(5, Points(23, 0), '23:00 adds 2');
      CheckEquals(5, Points(0, 0), '00:00 adds 2');
      CheckEquals(5, Points(4, 59), '04:59 still adds 2');
      CheckEquals(3, Points(5, 0), '05:00 is day again');

      CheckEquals('CROATIAN', obj.CabrilloName, 'Croatian Cabrillo name');
      CheckEquals('CROATIAN', obj.ADIFContestId, 'Croatian ADIF id');
      CheckEquals('Croatian DX Contest', obj.FriendlyName, 'Croatian friendly name');
   finally
      obj.Free;
      end;
end;

(* UK/EI DX DOUBLES A UK OR EI STATION'S POINTS BY THE HOUR THE QSO WAS
   RECORDED IN -- the same defect and the same fix as Croatian (design Q21).
   Its window is 01:00-04:59 UTC, both edges pinned, and day and night are
   asserted in one run so no clock can satisfy both. Only a UK/EI station
   doubles; 80 and 40 m double again on top. *)
procedure TContestFactoryTests.Test_UKEIDoublesByTheQSOsRecordedHour;
var
   obj: TContestBase;
   station: TStationContext;

   function Points(aHour, aMinute: byte): integer;
   begin
      Result := PointsAtRecordedTime(obj, Band20, 'W1AW', 'K', NorthAmerica,
                                     aHour, aMinute);
   end;

begin
   BeginTest('Test_UKEIDoublesByTheQSOsRecordedHour');
   obj := MakeContest(UKEI);
   CheckTrue(obj <> nil, 'UK/EI has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      FillChar(station, SizeOf(station), 0);
      station.MyCountry := 'G';
      station.MyContinent := Europe;
      obj.SetStation(station);

      CheckEquals(4, Points(12, 0), 'a G working outside Europe at midday: 4');
      CheckEquals(4, Points(0, 59), '00:59 is still day');
      CheckEquals(8, Points(1, 0), '01:00 doubles');
      CheckEquals(8, Points(4, 59), '04:59 still doubles');
      CheckEquals(4, Points(5, 0), '05:00 is day again');
      CheckEquals(4, Points(23, 30), '23:30 is day for UK/EI');

      CheckEquals(16, PointsAtRecordedTime(obj, Band40, 'W1AW', 'K', NorthAmerica, 2, 0),
                  '40 m at night: 4, doubled by the hour, doubled by the band');
      CheckEquals(8, PointsAtRecordedTime(obj, Band40, 'W1AW', 'K', NorthAmerica, 12, 0),
                  '40 m by day: doubled by the band only');
      CheckEquals(4, PointsAtRecordedTime(obj, Band20, 'DL1ABC', 'DL', Europe, 2, 0),
                  'a G working Europe at night: 2, doubled');

      (* ONLY A UK/EI STATION DOUBLES BY THE HOUR. *)
      station.MyCountry := 'DL';
      obj.SetStation(station);
      CheckEquals(2, PointsAtRecordedTime(obj, Band20, 'W1AW', 'K', NorthAmerica, 2, 0),
                  'a DL station at night: 2, not doubled');
      CheckEquals(2, PointsAtRecordedTime(obj, Band20, 'W1AW', 'K', NorthAmerica, 12, 0),
                  'a DL station by day: 2');
   finally
      obj.Free;
      end;
end;

(* ---------------------------------------------------------------------------
   M7b BATCH 1 (2026-10-02)
   --------------------------------------------------------------------------- *)

(* A STUB FOR THE STATION CONTEXT'S DOMESTIC-COUNTRY SERVICE -- two US calls
   are domestic, nothing else is. *)
function StubDomesticCountryCall(const aCall: string): boolean;
begin
   Result := (aCall = 'W1AW') or (aCall = 'K0AAA');
end;

(* ARRL 160 SCORES BY THE SESSION'S DOMESTIC COUNTRIES, ASKED THROUGH A
   SERVICE (M7b, DECIDED): the class reads no global, and with no service
   nothing is domestic -- what the engine answers for an empty list. The four
   branches of the arm, and the absent service. *)
procedure TContestFactoryTests.Test_ARRL160AsksTheDomesticCountryService;
var
   obj: TContestBase;
   station: TStationContext;

   function Score(const aCall: string): integer;
   var
      qso: ContestExchange;
   begin
      qso.Clear;
      qso.Band := Band160;
      qso.Mode := CW;
      qso.Callsign := CallString(aCall);
      qso.QSOPoints := 99;
      obj.ScoreQSO(qso);
      Result := qso.QSOPoints;
   end;

begin
   BeginTest('Test_ARRL160AsksTheDomesticCountryService');
   obj := MakeContest(ARRL160);
   CheckTrue(obj <> nil, 'ARRL 160 has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      FillChar(station, SizeOf(station), 0);
      station.MyCall := 'K0AAA';
      station.IsDomesticCountryCall := @StubDomesticCountryCall;
      obj.SetStation(station);
      CheckEquals(2, Score('W1AW'), 'a domestic station works a domestic one: 2');
      CheckEquals(5, Score('DL1ABC'), 'a domestic station works DX: 5');

      station.MyCall := 'DL1AAA';
      obj.SetStation(station);
      CheckEquals(2, Score('W1AW'), 'DX works a domestic station: 2');
      CheckEquals(0, Score('DL1ABC'), 'DX works DX: 0');

      station.MyCall := 'K0AAA';
      station.IsDomesticCountryCall := nil;
      obj.SetStation(station);
      CheckEquals(0, Score('W1AW'), 'no service: nothing is domestic, so 0');
   finally
      obj.Free;
      end;
end;

(* THE THIRTY-NINE M7b CLASSES SIT ON TContestBase DIRECTLY -- DECIDED on
   evidence (design 8.2j): no new family base, and none joins an existing
   one. CQ WPX RTTY and CQ WW RTTY score by another arm than their CW/SSB
   families, so a family base would change them; 7QP and NEQP are multi-state
   parties, so they are NOT on the single-state party base; the CW/SSB pairs,
   the EU Sprints, the ARRL VHF runnings and the Oceania pair are siblings
   until NY4I answers Q7. *)
procedure TContestFactoryTests.Test_M7bContestsAreSiblingsOnTheBase;
const
   M7B: array[0..38] of ContestType = (
      SEVENQP, ALLASIANCW, ALLASIANSSB, ARCI, ARI_DX, ARRL10, ARRL160,
      ARRLVHFJAN, ARRLVHFJUN, ARRLVHFSEP, BALTIC, BWQP, CIS, CQM, CQVHF,
      CQWPXRTTY, CQWWRTTY, EUSPRINT_SPRING_CW, EUSPRINT_SPRING_SSB,
      EUSPRINT_AUTUMN_CW, EUSPRINT_AUTUMN_SSB, EUROPEANVHF, TESLA, FISTS,
      GACWWWSACW, GAGARINCUP, HADX, YUDX, HELVETIA, JIDXCW, JIDXSSB, JTDX,
      KCJ, NEWENGLANDQSO, OCEANIADXCW, OCEANIADXSSB, OLDNEWYEAR, OZCR_O,
      OZCR_Z);
var
   i: integer;
   obj: TContestBase;
begin
   BeginTest('Test_M7bContestsAreSiblingsOnTheBase');
   for i := Low(M7B) to High(M7B) do
      begin
      obj := MakeContest(M7B[i]);
      CheckTrue(obj <> nil, string(ContestTypeSA[M7B[i]]) + ' has no registered class');
      if obj = nil then
         begin
         Continue;
         end;
      try
         CheckTrue(obj.ClassParent = TContestBase,
                   string(ContestTypeSA[M7B[i]]) + ' sits on TContestBase directly');
      finally
         obj.Free;
         end;
      end;

   (* 7QP IS A QSO PARTY BY ITS ROW -- set-up's in-state test reads that --
      without the single-state base's rules. NEQP is neither. *)
   obj := MakeContest(SEVENQP);
   try
      CheckTrue(obj.IsUSQSOParty, '7QP: the row''s P makes it a party to set-up');
      CheckFalse(obj is TContestStateQSOPartyBase, '7QP is not a single-state party');
   finally
      obj.Free;
      end;
   obj := MakeContest(NEWENGLANDQSO);
   try
      CheckFalse(obj.IsUSQSOParty, 'NEQP: P 0');
      CheckFalse(obj is TContestStateQSOPartyBase, 'NEQP is not a single-state party');
   finally
      obj.Free;
      end;
end;

(* THE CQ-M OKRUG RULE, LIFTED FROM LOGSTUFF TO uCallSignRoutines at M7b.
   Its answer is True whenever it cannot tell -- a portable call, or a call
   with no oblast -- as the engine's copy answered; and the class's Russian
   branch reads it: one point in our own okrug, two outside it. *)
procedure TContestFactoryTests.Test_CQMOkrugRuleIsTheLiftedHelper;
var
   obj: TContestBase;
   station: TStationContext;

   function Score(const aCall: string): integer;
   var
      qso: ContestExchange;
   begin
      qso.Clear;
      qso.Band := Band20;
      qso.Mode := CW;
      qso.Callsign := CallString(aCall);
      qso.QTH.CountryID := 'UA';
      qso.QTH.Continent := Europe;
      qso.QSOPoints := 99;
      obj.ScoreQSO(qso);
      Result := qso.QSOPoints;
   end;

begin
   BeginTest('Test_CQMOkrugRuleIsTheLiftedHelper');
   CheckTrue(InSameFederalOkrug('UA3AAA', 'UA3DBB'), '3A and 3D: both Central');
   CheckFalse(InSameFederalOkrug('UA3AAA', 'UA1AAA'), '3A Central, 1A North-West');
   CheckTrue(InSameFederalOkrug('UA3AAA/P', 'UA1AAA'), 'a portable call cannot tell');
   CheckTrue(InSameFederalOkrug('UA3AAA', 'UA'), 'a call with no oblast cannot tell');

   obj := MakeContest(CQM);
   CheckTrue(obj <> nil, 'CQ-M has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      FillChar(station, SizeOf(station), 0);
      station.MyCall := 'UA3AAA';
      station.MyCountry := 'UA';
      station.MyContinent := Europe;
      obj.SetStation(station);
      CheckEquals(1, Score('UA3DBB'), 'a Russian station in our okrug: 1');
      CheckEquals(2, Score('UA1AAA'), 'a Russian station in another okrug: 2');
   finally
      obj.Free;
      end;
end;

(* THE M7b BATCH 2 CLASSES SIT ON TContestBase DIRECTLY -- DECIDED on
   evidence (design 8.2k): no new family base, and none joins an existing one.
   UCG scores by the CQ WPX arm and WWIH by the CQ WW RTTY arm, but neither
   is CQ's contest and both have always exported through the shared arms, so
   the arms are copies; the CW/SSB pairs (King of Spain, REF) and the
   two Region 1 Field Day RCC runnings are siblings while Q7 is open; IRTS
   and EUDX share a scoring arm by their rows and nothing else. *)
procedure TContestFactoryTests.Test_M7bBatch2ContestsAreSiblingsOnTheBase;
const
   M7B2: array[0..37] of ContestType = (
      RADIOVHFFD, RAEM, RDA, REGION1FIELDDAY, REGION1FIELDDAY_RCC_CW,
      REGION1FIELDDAY_RCC_SSB, RFASCHAMPIONSHIPCW, YBDX, SOUTHAMERICANWW, SPDX, STEWPERRY, TENTEN, TOEC,
      UCG, WWL, WWPMC, YODX, UNDX, KINGOFSPAINCW, KINGOFSPAINSSB, WRTC,
      R9W_UW9WK_MEMORIAL, RADIOMEMORY, REFCW, REFSSB, BSCI, CQMM, CWOPEN,
      MAKROTHEN, WWIH, RADIOYOC, OKOMSSB, MWC, IRTS, EUDX, YOTA, SST, RTC);

   (* M7b ENDED WITH FIVE STILL CLASSLESS, each for a recorded reason. POTA
      (Q6) left the list on 2026-10-13, when NY4I ruled it a class; the UA4W
      Championship (Q28) and RSGB 1.8 MHz (Q33) left it on 2026-10-14. Each
      sits on TContestBase like the forty above, and is checked below.
      IN7QPNE left it on 2026-10-14 as a composite of four parties (design
      7.14, 8.2r) -- on TContestBase too, but a US party to set-up by its
      row, so uTestContestIN7QPNE checks it rather than the loop below. One
      remains: DUMMYCONTEST, which is "no contest". *)
   STILL_CLASSLESS: array[0..0] of ContestType = (
      DUMMYCONTEST);

   (* THE CONTESTS THAT LEFT THAT LIST, each on TContestBase directly. *)
   LEFT_CLASSLESS: array[0..2] of ContestType = (
      POTA, UA4WCHAMPIONSHIP, RSGB18);
var
   i: integer;
   c: ContestType;
   obj: TContestBase;
   classless: integer;
begin
   BeginTest('Test_M7bBatch2ContestsAreSiblingsOnTheBase');
   for i := Low(M7B2) to High(M7B2) do
      begin
      obj := MakeContest(M7B2[i]);
      CheckTrue(obj <> nil, string(ContestTypeSA[M7B2[i]]) + ' has no registered class');
      if obj = nil then
         begin
         Continue;
         end;
      try
         CheckTrue(obj.ClassParent = TContestBase,
                   string(ContestTypeSA[M7B2[i]]) + ' sits on TContestBase directly');
         CheckFalse(obj.IsUSQSOParty,
                    string(ContestTypeSA[M7B2[i]]) + ': P 0, not a US QSO party');
      finally
         obj.Free;
         end;
      end;

   for i := Low(STILL_CLASSLESS) to High(STILL_CLASSLESS) do
      begin
      CheckTrue(ContestClassFor(STILL_CLASSLESS[i]) = nil,
                string(ContestTypeSA[STILL_CLASSLESS[i]]) + ' is classless on purpose');
      end;

   (* AND NOTHING ELSE IS. A contest added to the enum without a class fails
      here, which is the point: it would be scored by the legacy engine. *)
   classless := 0;
   for c := Low(ContestType) to High(ContestType) do
      begin
      if ContestClassFor(c) = nil then
         begin
         inc(classless);
         end;
      end;
   CheckEquals(Length(STILL_CLASSLESS), classless, 'the classless contests are exactly those listed');

   (* POTA ON THE BASE LIKE GENERAL QSO -- design section 6: no TActivityBase
      until a second activity shows what is shared. The UA4W Championship
      and RSGB 1.8 MHz on the base too: neither is a family member. *)
   for i := Low(LEFT_CLASSLESS) to High(LEFT_CLASSLESS) do
      begin
      obj := MakeContest(LEFT_CLASSLESS[i]);
      CheckTrue(obj <> nil, string(ContestTypeSA[LEFT_CLASSLESS[i]]) + ' has a registered class');
      if obj = nil then
         begin
         Continue;
         end;
      try
         CheckTrue(obj.ClassParent = TContestBase,
                   string(ContestTypeSA[LEFT_CLASSLESS[i]]) + ' sits on TContestBase directly');
         CheckFalse(obj.IsUSQSOParty,
                    string(ContestTypeSA[LEFT_CLASSLESS[i]]) + ': P 0, not a US QSO party');
      finally
         obj.Free;
         end;
      end;
end;

(* PORTABLE, LIFTED FROM TREE AT M7b BATCH 2 -- the Region 1 Field Day class and
   the legacy EuropeanFieldDay arm ask the one function. A single digit, P or M
   after the last '/' looked through (only two are looked through, as Tree's
   copy did). *)
procedure TContestFactoryTests.Test_PortableStationIsTheLiftedHelper;
var
   obj: TContestBase;
   station: TStationContext;

   function Score(const aCall: string; const aCountry: string;
                  aContinent: ContinentType; aBand: BandType): integer;
   var
      qso: ContestExchange;
   begin
      qso.Clear;
      qso.Band := aBand;
      qso.Mode := CW;
      qso.Callsign := CallString(aCall);
      qso.QTH.CountryID := CallString(aCountry);
      qso.QTH.Continent := aContinent;
      qso.QSOPoints := 99;
      obj.ScoreQSO(qso);
      Result := qso.QSOPoints;
   end;

begin
   BeginTest('Test_PortableStationIsTheLiftedHelper');
   CheckTrue(PortableStation('G4ABC/P'), 'G4ABC/P is portable');
   CheckTrue(PortableStation('DL1XYZ/3'), 'a call-area digit is portable');
   CheckTrue(PortableStation('F5AA/M'), 'mobile counts');
   CheckTrue(PortableStation('K/G4ABC/P'), 'the second part is looked through');
   CheckFalse(PortableStation('G4ABC'), 'no slash, not portable');
   CheckFalse(PortableStation('G4ABC/QRP'), 'a longer suffix is not');
   CheckFalse(PortableStation('W1AW/MM'), 'nor is maritime mobile');

   obj := MakeContest(REGION1FIELDDAY);
   CheckTrue(obj <> nil, 'Region 1 Field Day has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      FillChar(station, SizeOf(station), 0);
      station.MyCountry := 'F';
      station.MyContinent := Europe;
      obj.SetStation(station);
      CheckEquals(50, Score('F5AA/P', 'F', Europe, Band20), 'France: a French portable 50');
      CheckEquals(10, Score('F5AA', 'F', Europe, Band20), 'France: a French fixed station 10');
      CheckEquals(5, Score('DL1AA/P', 'DL', Europe, Band20), 'France: a European portable 5');
      CheckEquals(3, Score('W1AW', 'K', NorthAmerica, Band20), 'France: elsewhere 3');

      station.MyCountry := 'G';
      obj.SetStation(station);
      CheckEquals(8, Score('DL1AA/P', 'DL', Europe, Band160), 'G: a European portable 4, doubled on 160');
      CheckEquals(2, Score('DL1AA', 'DL', Europe, Band20), 'G: a European fixed station 2');
   finally
      obj.Free;
      end;
end;

(* ONE ADIF ID, TWO CONTESTS (design 8.2k). RSGB-ROLO resolves to the CW
   running by the id alone, as it always has; the record's MODE then picks
   the running that runs in it. A mode neither runs in keeps the id's answer,
   and a contest that shares no id is never moved. *)
procedure TContestFactoryTests.Test_RoPoCoRunningsAreToldApartByMode;
var
   cwRunning, ssbRunning: TContestBase;
   found: TContestHandle;
begin
   BeginTest('Test_RoPoCoRunningsAreToldApartByMode');
   cwRunning := MakeContest(RSGB_ROPOCO_CW);
   ssbRunning := MakeContest(RSGB_ROPOCO_SSB);
   try
      CheckTrue((cwRunning <> nil) and (ssbRunning <> nil), 'both RoPoCo runnings have a class');
      if (cwRunning = nil) or (ssbRunning = nil) then
         begin
         Exit;
         end;
      CheckTrue(cwRunning.RunsInMode(CW), 'the CW running runs in CW');
      CheckFalse(cwRunning.RunsInMode(Phone), 'the CW running does not run in phone');
      CheckTrue(ssbRunning.RunsInMode(Phone), 'the SSB running runs in phone');
      CheckFalse(ssbRunning.RunsInMode(CW), 'the SSB running does not run in CW');
   finally
      cwRunning.Free;
      ssbRunning.Free;
      end;

   CheckTrue(FindContestByADIFContestId('RSGB-ROLO', found), 'RSGB-ROLO resolves');
   CheckEquals(Ord(RSGB_ROPOCO_CW), found.ToByte, 'the id alone answers the CW running');

   CheckEquals(Ord(RSGB_ROPOCO_SSB), ContestOfADIFRecordMode(ContestHandleOf(RSGB_ROPOCO_CW), Phone).ToByte,
               'a phone record is the SSB running''s');
   CheckEquals(Ord(RSGB_ROPOCO_CW), ContestOfADIFRecordMode(ContestHandleOf(RSGB_ROPOCO_CW), CW).ToByte,
               'a CW record is the CW running''s');
   CheckEquals(Ord(RSGB_ROPOCO_CW), ContestOfADIFRecordMode(ContestHandleOf(RSGB_ROPOCO_SSB), CW).ToByte,
               'from either side');
   CheckEquals(Ord(RSGB_ROPOCO_CW), ContestOfADIFRecordMode(ContestHandleOf(RSGB_ROPOCO_CW), Digital).ToByte,
               'a mode neither runs in keeps the id''s answer');
   CheckEquals(Ord(CQWWCW), ContestOfADIFRecordMode(ContestHandleOf(CQWWCW), Phone).ToByte,
               'a contest that shares no id is never moved');
   CheckEquals(Ord(KINGOFSPAINCW), ContestOfADIFRecordMode(ContestHandleOf(KINGOFSPAINCW), Phone).ToByte,
               'not even a CW contest by a phone record');
end;

(* THE EDGES OF THE BATCH 2 ARMS THAT A WRONG TRANSCRIPTION WOULD MOVE, each
   against the LOGSTUFF arm it was transcribed from (deleted at M10 S3). The
   matrix scores seventeen QSOs per variant; these
   are the branches it does not reach. *)
procedure TContestFactoryTests.Test_M7bBatch2ScoringEdges;
var
   obj: TContestBase;
   station: TStationContext;
   qso: ContestExchange;

   procedure Use(aContest: ContestType);
   begin
      FreeAndNil(obj);
      obj := MakeContest(aContest);
      CheckTrue(obj <> nil, string(ContestTypeSA[aContest]) + ' has no registered class');
      if obj <> nil then
         begin
         obj.SetStation(station);
         end;
   end;

   procedure Fresh(aBand: BandType; aMode: ModeType; const aCountry: string;
                   aContinent: ContinentType);
   begin
      qso.Clear;
      qso.Band := aBand;
      qso.Mode := aMode;
      qso.QTH.CountryID := CallString(aCountry);
      qso.QTH.Continent := aContinent;
      qso.QSOPoints := 99;
   end;

   function Scored: integer;
   begin
      Result := -1;
      if obj <> nil then
         begin
         obj.ScoreQSO(qso);
         Result := qso.QSOPoints;
         end;
   end;

begin
   BeginTest('Test_M7bBatch2ScoringEdges');
   obj := nil;
   try
      FillChar(station, SizeOf(station), 0);
      station.MyCountry := 'K';
      station.MyContinent := NorthAmerica;
      station.MyGrid := 'FN36';

      (* RTC: off its bands, or off CW and phone, an X-QSO -- 0, and
         SetMultFlags gives an X-QSO no multiplier (since 2026-10-23 its
         UsesBand / UsesMode; the arm's InhibitMults is gone); on them the
         haversine tier -- FN36 to DM18 is the rules' 3664.72 km, tier 2. *)
      Use(RTC);
      Fresh(Band80, CW, 'K', NorthAmerica);
      qso.QTHString := 'DM18';
      CheckEquals(0, Scored, 'RTC 80 m: 0');
      CheckTrue(QSOIsXQSO(obj, qso), 'RTC 80 m: an X-QSO, so no multiplier');
      Fresh(Band20, Digital, 'K', NorthAmerica);
      qso.QTHString := 'DM18';
      CheckEquals(0, Scored, 'RTC digital: 0');
      CheckTrue(QSOIsXQSO(obj, qso), 'RTC digital: an X-QSO, so no multiplier');
      Fresh(Band20, FM, 'K', NorthAmerica);
      qso.QTHString := 'DM18';
      CheckEquals(0, Scored, 'RTC FM: 0 -- SSB is Phone, FM refused');
      CheckTrue(QSOIsXQSO(obj, qso), 'RTC FM: an X-QSO');
      Fresh(Band20, Phone, 'K', NorthAmerica);
      qso.QTHString := 'DM18';
      CheckEquals(2, Scored, 'RTC FN36 to DM18: 2000-4000 km, 2');
      CheckFalse(qso.InhibitMults, 'RTC on its bands: multipliers stand');

      (* TEN-TEN: 2 whether a number was sent or not -- design Q46. *)
      Use(TENTEN);
      Fresh(Band10, Phone, 'K', NorthAmerica);
      qso.TenTenNum := $FFFF;
      CheckEquals(2, Scored, 'Ten-Ten with no number still scores 2');

      (* WRTC: off 80-10 m, 0 -- and no InhibitMults. *)
      Use(WRTC);
      Fresh(Band160, CW, 'DL', Europe);
      CheckEquals(0, Scored, 'WRTC 160 m: 0');
      CheckFalse(qso.InhibitMults, 'WRTC 160 m: the arm sets no InhibitMults');
      Fresh(Band20, CW, 'DL', Europe);
      CheckEquals(2, Scored, 'WRTC Europe: 2');
      Use(CQMM);
      Fresh(Band160, CW, 'DL', Europe);
      CheckEquals(0, Scored, 'CQMM 160 m: 0');
      Fresh(Band40, CW, 'DL', Europe);
      CheckEquals(6, Scored, 'CQMM another continent on 40 m: 3, doubled');
      Fresh(Band20, CW, 'K', NorthAmerica);
      qso.QTHString := 'SAM';
      CheckEquals(10, Scored, 'CQMM a QTH ending M: 10');
      Fresh(Band20, CW, 'DL', Europe);
      qso.QTHString := 'EUC';
      CheckEquals(3, Scored, 'CQMM a QTH ending C, a multi-operator station: its continent''s 3');
      Fresh(Band40, CW, string(station.MyCountry), Oceania);
      CheckEquals(1, Scored, 'CQMM our own country is 1, whatever continent was sent');
      CheckTrue(ContestIdentity(CQMM).CountryMode = ARRLCountryMode, 'CQMM counts the DXCC list');
      Fresh(Band40, CW, 'PY', SouthAmerica);
      qso.Callsign := 'PY4KL/MM';
      qso.QTHString := 'SAM';
      CheckEquals(3, Scored, 'CQMM a /MM station: 3 whatever the band, country or letter');
      Fresh(Band40, Phone, 'DL', Europe);
      CheckEquals(0, Scored, 'CQMM phone: 0, a CW contest');
      Fresh(Band40, Digital, 'DL', Europe);
      CheckEquals(0, Scored, 'CQMM digital: 0');
      Fresh(Band30, CW, 'DL', Europe);
      CheckEquals(0, Scored, 'CQMM 30 m: 0');
      qso.Callsign := 'PY4KL/MM';
      CheckFalse(ContestIdentity(CQMM).CountsAsMultiplier(qso, rmPrefix), 'CQMM a /MM station is no prefix');
      CheckFalse(ContestIdentity(CQMM).CountsAsMultiplier(qso, rmDX), 'and no country');
      qso.Callsign := 'PY4KL';
      CheckTrue(ContestIdentity(CQMM).CountsAsMultiplier(qso, rmPrefix), 'CQMM ashore it is');

      (* STEW PERRY: two equal grids are 0 km, 1 point, AT EVERY POWER -- the
         sponsor's power factor is on the final score, never on a QSO
         (2026-12-14; uTestGridDistanceScoring pins the final score). *)
      Use(STEWPERRY);
      Fresh(Band160, CW, 'K', NorthAmerica);
      qso.DomesticQTH := 'FN36';
      CheckEquals(1, Scored, 'Stew Perry high power: 1');
      station.MyPower := cpQRP;
      Use(STEWPERRY);
      Fresh(Band160, CW, 'K', NorthAmerica);
      qso.DomesticQTH := 'FN36';
      CheckEquals(1, Scored, 'Stew Perry QRP: 1, no factor on the QSO');
      station.MyPower := cpLOW;
      Use(STEWPERRY);
      Fresh(Band160, CW, 'K', NorthAmerica);
      qso.DomesticQTH := 'FN36';
      CheckEquals(1, Scored, 'Stew Perry low power: 1, no factor on the QSO');
      Fresh(Band160, CW, 'K', NorthAmerica);
      CheckEquals(1, Scored, 'Stew Perry with no received grid: 1');
      station.MyPower := cpHIGH;

      (* MWC: the multiplier is the call's last character, or the one before
         a '/' followed by a letter. *)
      Use(MWC);
      Fresh(Band80, CW, 'OK', Europe);
      qso.Callsign := 'OK1ABC';
      CheckEquals(1, Scored, 'MWC: 1');
      CheckEquals('C', string(qso.DomMultQTH), 'MWC: the last character');
      Fresh(Band80, CW, 'OK', Europe);
      qso.Callsign := 'OK2/DL1AB';
      Scored;
      CheckEquals('2', string(qso.DomMultQTH), 'MWC: the character before /D');

      (* YOTA: the age is the multiplier and picks the points. *)
      Use(YOTA);
      Fresh(Band80, CW, 'K', NorthAmerica);
      qso.Age := 15;
      CheckEquals(12, Scored, 'YOTA age 15: 12');
      CheckEquals('15', string(qso.DomMultQTH), 'YOTA: the age is the multiplier');
      Fresh(Band80, CW, 'DL', Europe);
      qso.Age := 30;
      CheckEquals(3, Scored, 'YOTA over 25, another continent: 3');

      (* RDA: a Russian portable worked by a Russian, 10. *)
      station.MyCountry := 'UA';
      station.MyContinent := Europe;
      Use(RDA);
      Fresh(Band40, CW, 'UA', Europe);
      qso.Callsign := 'UA3ABC/P';
      CheckEquals(10, Scored, 'RDA: a Russian portable, 10');
      Fresh(Band40, CW, 'UA9', Asia);
      qso.Callsign := 'UA9ABC';
      CheckEquals(2, Scored, 'RDA: a Russian on another continent, 2');

      (* REF: only a French station scores. *)
      Use(REFCW);
      Fresh(Band40, CW, 'DL', Europe);
      CheckEquals(0, Scored, 'REF: not French, 0');
      Fresh(Band40, CW, 'F', Europe);
      CheckEquals(1, Scored, 'REF: French on our continent, 1');

      (* EUDX: the arm's DomMultQTH[4] <> '' was never false, so this VE
         scored 10 as an EU station. Q45 (NY4I, 2026-10-16) reads his
         resolved region instead: he sent none, so he is another country on
         our continent, 3. uTestContestRulings2026Oct pins the rest. *)
      station.MyCountry := 'K';
      station.MyContinent := NorthAmerica;
      station.MyState := 'KS';
      Use(EUDX);
      Fresh(Band20, CW, 'VE', NorthAmerica);
      CheckEquals(3, Scored, 'EUDX: a VE with no EU region scores 3 (Q45)');
   finally
      obj.Free;
      end;
end;

(* ---------------------------------------------------------------------------
   THE UA4W CHAMPIONSHIP AND RSGB 1.8 MHz (2026-10-14; design Q28, Q33)
   --------------------------------------------------------------------------- *)

var
   GStubCQZone: integer;
   GCQZoneAsked: integer;

(* A STUB FOR MY CQ ZONE -- counts the questions, so a test can see the
   service is asked only on the branch that needs it. *)
function StubMyCQZone: integer;
begin
   inc(GCQZoneAsked);
   Result := GStubCQZone;
end;

(* THE UA4W CHAMPIONSHIP SCORES BY MY CQ ZONE, ASKED THROUGH A SERVICE --
   design 7.12. Its legacy arm asked CTY.DAT for MY CALL's CQ zone; the class
   asks TStationContext.MyCQZone, and NEVER reads MyZone: in this ITU-zone
   contest an unstated MY ZONE is the ITU zone. So MyZone is set to 18 here
   with the service answering 16, and the bonus must NOT be paid. *)
procedure TContestFactoryTests.Test_UA4WAsksForMyCQZone;
var
   obj: TContestBase;
   station: TStationContext;

   function Score(const aCall: string; aBand: BandType; const aQTH: string): integer;
   var
      qso: ContestExchange;
   begin
      qso.Clear;
      qso.Band := aBand;
      qso.Mode := CW;
      qso.Callsign := CallString(aCall);
      qso.DomesticQTH := ShortString(aQTH);
      qso.QSOPoints := 99;
      obj.ScoreQSO(qso);
      Result := qso.QSOPoints;
   end;

begin
   BeginTest('Test_UA4WAsksForMyCQZone');
   obj := MakeContest(UA4WCHAMPIONSHIP);
   CheckTrue(obj <> nil, 'the UA4W Championship has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      (* A SIBERIAN STATION, CQ zone 18, working a 4W station. *)
      FillChar(station, SizeOf(station), 0);
      station.MyCall := 'UA9AAA';
      station.MyState := 'NS';
      station.MyCQZone := @StubMyCQZone;
      GStubCQZone := 18;
      GCQZoneAsked := 0;
      obj.SetStation(station);
      CheckEquals(10, Score('UA4WAA', Band80, 'UD'), 'CQ zone 18, a 4W station on 80: 10');
      CheckEquals(20, Score('UA4WAA', Band160, 'UD'), 'CQ zone 18, a 4W station on 160: 20');
      GStubCQZone := 19;
      CheckEquals(20, Score('UA4WAA', Band160, 'UD'), 'CQ zone 19 too: 20');
      CheckEquals(2, Score('UA4WAA', Band20, 'UD'), 'a 4W station on 20: 2');

      (* NOT CQ zone 18 or 19 -- the service decides, not MyZone. *)
      GStubCQZone := 16;
      station.MyZone := 18;
      station.MyZoneValid := True;
      obj.SetStation(station);
      CheckEquals(5, Score('UA4WAA', Band80, 'UD'), 'CQ zone 16 (MyZone 18 ignored), 4W on 80: 5');
      CheckEquals(10, Score('UA4WAA', Band160, 'UD'), 'CQ zone 16, 4W on 160: 10');

      (* THE SERVICE IS ASKED ONLY ON THE BRANCH THAT NEEDS IT. *)
      GCQZoneAsked := 0;
      CheckEquals(3, Score('UA3AAA', Band80, 'MO'), 'not 4W, another QTH, on 80: 3');
      CheckEquals(5, Score('UA3AAA', Band160, 'MO'), 'not 4W, another QTH, on 160: 5');
      CheckEquals(2, Score('UA4WAA', Band80, 'NS'), 'our own QTH: 2, whoever it is');
      CheckEquals(0, GCQZoneAsked, 'no 4W station in another QTH: the zone is never asked');

      (* NO SERVICE: zone 0, so no bonus. *)
      station.MyCQZone := nil;
      obj.SetStation(station);
      CheckEquals(10, Score('UA4WAA', Band160, 'UD'), 'no service: zone 0, 4W on 160: 10');

      (* A 4W STATION: 4 for another QTH on any band, 2 for its own. *)
      station.MyCall := 'UA4WBB';
      station.MyState := 'UD';
      station.MyCQZone := @StubMyCQZone;
      GStubCQZone := 18;
      obj.SetStation(station);
      CheckEquals(4, Score('UA3AAA', Band20, 'MO'), 'a 4W station, another QTH: 4');
      CheckEquals(4, Score('UA4WAA', Band160, 'NS'), 'a 4W station, another QTH on 160: 4, not 20');
      CheckEquals(2, Score('UA4WAA', Band160, 'UD'), 'a 4W station, its own QTH: 2');
   finally
      obj.Free;
      end;
end;

var
   GNewDomestic: string;
   GNewDXCountry: integer;
   GNewAsked: string;

(* A STUB FOR THE SHEET'S READ-ONLY QUESTION -- one domestic QTH and one
   country are unworked; everything else has been worked. Records the order
   of the questions. *)
function StubIsNewMultiplier(const aQso: ContestExchange;
                             aKind: TNewMultiplierKind): boolean;
begin
   case aKind of
      nmkDomestic:
         begin
         GNewAsked := GNewAsked + 'D';
         Result := string(aQso.DomMultQTH) = GNewDomestic;
         end;
      nmkDX:
         begin
         GNewAsked := GNewAsked + 'X';
         Result := aQso.QTH.Country = GNewDXCountry;
         end;
   else
      begin
      Result := False;
      end;
   end;
end;

(* RSGB 1.8 MHz PAYS 7 FOR A NEW MULTIPLIER AND 2 OTHERWISE -- design 7.13:
   the sheet asked read-only, through TStationContext.IsNewMultiplierAnywhere.
   A domestic multiplier is asked only when the QSO carries one; a QSO that is
   NOT a new multiplier scores 2; no service scores 2. *)
procedure TContestFactoryTests.Test_RSGB18AsksTheSheetReadOnly;
var
   obj: TContestBase;
   station: TStationContext;

   function Score(const aDomestic: string; aCountry: integer): integer;
   var
      qso: ContestExchange;
   begin
      qso.Clear;
      qso.Band := Band160;
      qso.Mode := CW;
      qso.Callsign := 'G3ABC';
      qso.DomMultQTH := ShortString(aDomestic);
      qso.QTH.Country := aCountry;
      qso.QSOPoints := 99;
      GNewAsked := '';
      obj.ScoreQSO(qso);
      Result := qso.QSOPoints;
   end;

begin
   BeginTest('Test_RSGB18AsksTheSheetReadOnly');
   obj := MakeContest(RSGB18);
   CheckTrue(obj <> nil, 'RSGB 1.8 has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      FillChar(station, SizeOf(station), 0);
      station.MyCall := 'G4AAA';
      station.IsNewMultiplierAnywhere := @StubIsNewMultiplier;
      obj.SetStation(station);
      GNewDomestic := 'NE';
      GNewDXCountry := 42;

      CheckEquals(7, Score('NE', 1), 'a new domestic multiplier: 7');
      CheckEquals('D', GNewAsked, 'a new domestic multiplier: the DX sheet is not asked');
      CheckEquals(7, Score('SW', 42), 'a worked district but a new country: 7');
      CheckEquals('DX', GNewAsked, 'domestic first, then DX');
      CheckEquals(7, Score('', 42), 'no district, a new country: 7');
      CheckEquals('X', GNewAsked, 'no district: the domestic sheet is not asked');

      (* NOT A NEW MULTIPLIER: 2. *)
      CheckEquals(2, Score('SW', 1), 'a worked district and a worked country: 2');
      CheckEquals(2, Score('', 1), 'no district and a worked country: 2');

      (* NO SHEET: nothing is new. *)
      station.IsNewMultiplierAnywhere := nil;
      obj.SetStation(station);
      CheckEquals(2, Score('NE', 42), 'no service: 2');
   finally
      obj.Free;
      end;
end;

(* RSGB 1.8 MHz: A STATION MAY BE WORKED ON CW AND AGAIN ON SSB -- issue 58,
   the sponsor's rule 6 ("In the February event, stations may be worked on
   both SSB and CW for QSO points"). QSO BY MODE, so the dupe sheet keeps the
   two apart; NOT mult by mode (the bonus is "regardless of mode"), and the
   same points on either mode. *)
procedure TContestFactoryTests.Test_RSGB18CountsAStationOncePerMode;
var
   obj: TContestBase;

   function Score(aMode: ModeType): integer;
   var
      qso: ContestExchange;
   begin
      qso := Default(ContestExchange);
      qso.Band := Band160;
      qso.Mode := aMode;
      qso.Callsign := 'G3ABC';
      qso.QSOPoints := 99;
      obj.ScoreQSO(qso);
      Result := qso.QSOPoints;
   end;

begin
   BeginTest('Test_RSGB18CountsAStationOncePerMode');
   CheckTrue(ContestIdentity(RSGB18).QSOByMode, 'a QSO counts once per mode');
   CheckFalse(ContestIdentity(RSGB18).MultByMode, 'the bonus is regardless of mode');
   CheckTrue(cfCountsDomesticCountries in ContestIdentity(RSGB18).Flags,
             'its other flag is unchanged');

   obj := MakeContest(RSGB18);
   CheckTrue(obj <> nil, 'RSGB 1.8 has no registered class');
   if obj = nil then
      begin
      Exit;
      end;
   try
      CheckEquals(2, Score(CW), 'CW: 2');
      CheckEquals(2, Score(Phone), 'SSB: the same 2');
   finally
      obj.Free;
      end;
end;

procedure TContestFactoryTests.RunAllTests;
begin
   Test_EveryRegisteredContestConstructs;
   Test_EveryStatePartyNamesItsState;
   Test_CountyLineAllowedIsDerivedEverywhere;
   Test_HostStateDerivationIsTheOneTable;
   Test_FloridaIsAStatePartyWithATwoCountyLimit;
   Test_MichiganForbidsCountyLine;
   Test_BothPartiesScoreOnePhoneTwoCW;
   Test_CountyCountValidationByContest;
   Test_CountyCountIsInertWhereNoLimitIsKnown;
   Test_ArktikaSpringScoresOnTheDomesticMultiplierQTH;
   Test_ArktikaSpringOwnsTheNarrowCabrilloLine;
   Test_ARRLDigiScoresByGridDistance;
   Test_ARRLDigiScoresNothingWithoutBothGrids;
   Test_TenStatePartiesScoreTheirLegacyArms;
   Test_TenStatePartiesCountyLineMaxima;
   Test_FourBespokeArmsScoreTheirLegacyShape;
   Test_VirginiaScoresMarineAndAirMobileAtThree;
   Test_NorthCarolinaBonusIsTheCurrentRules;
   Test_NorthCarolinaAllowsTwoCounties;
   Test_FourBespokeArmsCountyLineMaxima;
   Test_NewYorkTranscribesItsArm;
   Test_SalmonRunScoresTheCurrentRules;
   Test_IdahoOwnsItsRules;
   Test_IdahoCreditsOnlyItsSixBands;
   Test_IdahoQRPScoresFiveOnEveryMode;
   Test_FixedPointContestsTranscribeTheirArms;
   Test_EveryQSOPartySplitsARoverCallOnExport;
   Test_RoverSplitAndCountyLineDisagreeOnlyForTheKnownSeven;
   Test_DummyContestScoresOnlyTheOverrides;
   Test_ADIFIdsResolveOldAndNew;
   Test_AContestHandleIsItsLegacyNumber;
   Test_NoADIFIdIsClaimedTwice;
   Test_NRAUAndJockWhiteRowsAreNotShifted;
   Test_IdentityIsWhatTheExportersWroteBeforeM1;
   Test_EveryContestResolvesItsOwnADIFId;
   Test_OnlyRSGBRoloSharesACurrentADIFId;
   Test_ZoneModeIsCQOrITUForEveryContest;
   Test_FieldDayHasNoDXMultiplier;
   Test_EveryQSOPartyNamesBothDomesticFiles;
   Test_EveryDomesticFileAContestCanLoadExists;
   Test_TheContestsThatSendTheSectionSaySo;
   Test_ShippedDomFilePathHasItsSeparator;
   Test_DomFileKeysAreEnumDOM2sRule;
   Test_AnInStateStationIsFoundInItsCountyFile;
   Test_ScoreQSORunsBandThenOverridesThenTheRule;
   Test_EveryContestMarksDupesButTheTwoThatIgnoreThem;
   Test_EveryClassSitsOnTheBaseOrAFamily;
   Test_NRAUBalticIsOneContestInTwoModes;
   Test_SprintSSBIsItsOwnContest;
   Test_LocustScoresItsLegacyArm;
   Test_JockWhiteScoresItsLegacyArm;
   Test_CroatianNightPointsReadTheQSOsRecordedHour;
   Test_UKEIDoublesByTheQSOsRecordedHour;
   Test_ARRL160AsksTheDomesticCountryService;
   Test_M7bContestsAreSiblingsOnTheBase;
   Test_CQMOkrugRuleIsTheLiftedHelper;
   Test_M7bBatch2ContestsAreSiblingsOnTheBase;
   Test_PortableStationIsTheLiftedHelper;
   Test_RoPoCoRunningsAreToldApartByMode;
   Test_M7bBatch2ScoringEdges;
   Test_UA4WAsksForMyCQZone;
   Test_RSGB18AsksTheSheetReadOnly;
   Test_RSGB18CountsAStationOncePerMode;
end;

end.
