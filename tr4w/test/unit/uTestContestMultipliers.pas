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

(* EACH CONTEST DECLARES ITS OWN MULTIPLIER RULES -- milestone M8, 2026-10-02
  (docs/CONTEST_OWNERSHIP_DESIGN.md 7.7, stage 2: the contest declares, the
  shared sheet keeps the state).

  Two seams, each pinned against the arms it replaced:

    * CountsAsMultiplier -- logdupe's SetMultFlags named five contests: a
      'DX' multiplier QTH earns nothing in the New York and Indiana parties
      ('dx', lower case, in BC's), the PCC's own country earns no prefix,
      and the Jock White Field Day's own branch and branch 00 earn no zone.
      Each class answers it now; every other contest answers True for every
      kind (the base), and this suite checks every registered contest.
    * DomesticMultiplierFromCall -- LOGEDIT.GetMultArray's `case Contest of`
      for the need-multiplier hint: a Russian station's oblast (Russian DX, RF
      Championship CW and SSB -- uCallSignRoutines.RussianStationOblast since
      Q50), CTY.DAT's grid (Ural Cup), the remembered exchange of a Russian
      (RDA, by its CTY.DAT country) or 'Y' (YO DX) call. The engine's answers
      are handed in as lookups, stubbed here, so what is pinned is the
      contest's own rule.

  The SHEET's half -- that SetMultFlags asks, and that a false answer leaves
  the flag false -- is the contest matrix's to pin: its scoring line records
  every multiplier flag for every contest, frozen before this moved. *)
unit uTestContestMultipliers;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TContestMultipliersTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_DXQTHEarnsNoMultiplierInThreeParties;
      procedure Test_PCCOwnCountryEarnsNoPrefix;
      procedure Test_JockWhiteOwnBranchEarnsNoZone;
      procedure Test_EveryOtherContestCountsEveryMultiplier;
      procedure Test_RussianCallsImplyTheirOblast;
      procedure Test_LookupContestsAskTheEngine;
      procedure Test_EveryOtherContestImpliesNoMultiplierFromACall;
   end;

implementation

uses
   SysUtils, VC, uContestBase, uContestRegistry, uCallSignRoutines,
   uTestContestObjects,
   (* IdentitiesToWalk, IsLegacyContest, HandleOf, ContestWho -- the two
      "every other contest" ratchets walk the registry (issue #135). *)
   uTestRegisteredContests;

const
   KINDS: array[0..3] of RemainingMultiplierType = (rmDomestic, rmDX, rmZone, rmPrefix);

(* A QSO whose multiplier fields are set, and nothing else. *)
function Qso(const aDomMultQTH, aCountryID: string; aZone: integer): ContestExchange;
begin
   Result.Clear;
   Result.Callsign := 'W1AW';
   Result.DomMultQTH := ShortString(aDomMultQTH);
   Result.QTH.CountryID := ShortString(aCountryID);
   Result.Zone := aZone;
end;

(* True when aContest counts aQso for every one of the four kinds. *)
function CountsAll(aContest: TContestBase; const aQso: ContestExchange): boolean;
var
   i: integer;
begin
   Result := True;
   for i := Low(KINDS) to High(KINDS) do
      begin
      if not aContest.CountsAsMultiplier(aQso, KINDS[i]) then
         begin
         Result := False;
         end;
      end;
end;

(* True when aContest counts aQso for NONE of the four kinds. *)
function CountsNone(aContest: TContestBase; const aQso: ContestExchange): boolean;
var
   i: integer;
begin
   Result := True;
   for i := Low(KINDS) to High(KINDS) do
      begin
      if aContest.CountsAsMultiplier(aQso, KINDS[i]) then
         begin
         Result := False;
         end;
      end;
end;

procedure TContestMultipliersTests.Test_DXQTHEarnsNoMultiplierInThreeParties;
var
   c: TContestBase;
begin
   BeginTest('Test_DXQTHEarnsNoMultiplierInThreeParties');

   c := Make(NYQP);
   try
      CheckTrue(CountsNone(c, Qso('DX', 'DL', 14)), 'NYQP: a DX QTH earns no multiplier of any kind');
      CheckTrue(CountsAll(c, Qso('ALB', 'K', 5)), 'NYQP: a county does');
   finally
      c.Free;
      end;

   c := Make(INQSOPARTY);
   try
      CheckTrue(CountsNone(c, Qso('DX', 'DL', 14)), 'Indiana: a DX QTH earns no multiplier of any kind');
      CheckTrue(CountsAll(c, Qso('MAR', 'K', 4)), 'Indiana: a county does');
   finally
      c.Free;
      end;

   (* CORRECTED 2026-10-17 (Q49, Q84 "ignore case"): BC's arm tested the
      lower-case 'dx' and its file maps to 'DX', so the rule never fired.
      Either case earns nothing now; a county still counts. *)
   c := Make(BCQP);
   try
      CheckTrue(CountsNone(c, Qso('dx', 'DL', 14)), 'BC: a lower-case ''dx'' earns nothing');
      CheckTrue(CountsNone(c, Qso('DX', 'DL', 14)), 'BC: an upper-case ''DX'' earns nothing (Q49)');
      CheckTrue(CountsAll(c, Qso('VAN', 'VE', 3)), 'BC: a county does');
   finally
      c.Free;
      end;
end;

procedure TContestMultipliersTests.Test_PCCOwnCountryEarnsNoPrefix;
var
   c: TContestBase;
   station: TStationContext;
begin
   BeginTest('Test_PCCOwnCountryEarnsNoPrefix');

   station := NoStation;
   station.MyCountry := 'PY';
   c := Make(PCC, station);
   try
      CheckFalse(c.CountsAsMultiplier(Qso('', 'PY', 11), rmPrefix), 'PCC: our own country''s prefix is no multiplier');
      CheckTrue(c.CountsAsMultiplier(Qso('', 'PY', 11), rmDX), 'PCC: the rule names the prefix kind only');
      CheckTrue(c.CountsAsMultiplier(Qso('', 'DL', 14), rmPrefix), 'PCC: another country''s prefix is the sheet''s');
   finally
      c.Free;
      end;
end;

procedure TContestMultipliersTests.Test_JockWhiteOwnBranchEarnsNoZone;
var
   c: TContestBase;
   station: TStationContext;
begin
   BeginTest('Test_JockWhiteOwnBranchEarnsNoZone');

   station := NoStation;
   (* A CQ zone of 32 beside it: the branch is not MY ZONE (issue 320). *)
   station.MyBranchNumber := '07';
   station.MyZone := 32;
   station.MyZoneValid := True;
   c := Make(NZFIELDDAY, station);
   try
      CheckFalse(c.CountsAsMultiplier(Qso('', 'ZL', 7), rmZone), 'JW FD: our own branch is no zone multiplier');
      CheckFalse(c.CountsAsMultiplier(Qso('', 'ZL', 0), rmZone), 'JW FD: nor is branch 00');
      CheckTrue(c.CountsAsMultiplier(Qso('', 'ZL', 12), rmZone), 'JW FD: another branch is the sheet''s');
      CheckTrue(c.CountsAsMultiplier(Qso('', 'ZL', 32), rmZone), 'JW FD: branch 32 is not our CQ zone 32');
      CheckTrue(c.CountsAsMultiplier(Qso('', 'ZL', 7), rmDomestic), 'JW FD: the rule names the zone kind only');
   finally
      c.Free;
      end;
end;

type
   TCountsAsMultiplierMethod = function(const aQso: ContestExchange;
                                        aKind: RemainingMultiplierType): boolean of object;

(* The code behind aObj's CountsAsMultiplier -- for
   uTestRegisteredContests.ClassOverridesTheBase. *)
function CountsAsMultiplierCode(aObj: TContestBase): CodePointer;
var
   method: TCountsAsMultiplierMethod;
begin
   method := aObj.CountsAsMultiplier;
   Result := TMethod(method).Code;
end;

type
   TMultiplierFromCallMethod = function(const aCall: string;
                                        const aLookups: TMultiplierHintLookups): string of object;

(* The code behind aObj's DomesticMultiplierFromCall -- the same. *)
function MultiplierFromCallCode(aObj: TContestBase): CodePointer;
var
   method: TMultiplierFromCallMethod;
begin
   method := aObj.DomesticMultiplierFromCall;
   Result := TMethod(method).Code;
end;

procedure TContestMultipliersTests.Test_EveryOtherContestCountsEveryMultiplier;
const
   (* The contests whose CountsAsMultiplier says no to something. A contest
      that gains a multiplier rule joins this list in the same commit.
      IN7QPNE (2026-10-14) answers with the judging party's rule, and no for
      a QSO in no party -- uTestContestIN7QPNE pins it. #88 round 3
      (2026-10-26): the host state is no multiplier for an in-state entrant
      in Michigan, Ohio, Tennessee, Texas, Virginia and the Salmon Run, and a
      DE-to-DE QSO earns none -- each party's own test unit pins it
      (uTestQSOPartyRules). WW Digi (2026-12-14): a received grid that is no
      grid (the sponsor's ZZ00) is no grid-field multiplier --
      uTestContestWWDigi pins it. Croatian DX (2026-12-15): a QSO with a
      9A station, or with no zone, earns no zone multiplier (a 9A station
      sends a county, never a zone) -- uTestContestCroatian pins it. The
      three DARC contests (2026-12-16): NM, a German non-member, is no
      domestic multiplier -- uTestDARCExchange pins it. The Gagarin Cup
      (2026-12-16): its special-station code is no domestic multiplier, it
      counts on the prefix sheet per band and mode -- uTestGagarinCup pins
      it. The two UBA DX contests (2026-12-20): a UBA section counts only from
      a Belgian station, and XXX never -- uTestContestUBA pins it. *)
   STATED: array[0..20] of ContestType = (BCQP, NYQP, INQSOPARTY, PCC, NZFIELDDAY, IN7QPNE,
                                          MICHQSOPARTY, OHIOQSOPARTY, TENNESSEEQSOPARTY,
                                          TEXASQSOPARTY, VAQP, SALMONRUN, DELAWAREQSOPARTY,
                                          WWDIGI, CROATIAN, WAG, DARCXMAS, DARC10M,
                                          GAGARINCUP, UBACW, UBASSB);
var
   identities: TContestIdentityList;
   k: integer;
   i: integer;
   isStated: boolean;
   c: TContestBase;
   member: ContestType;
begin
   BeginTest('Test_EveryOtherContestCountsEveryMultiplier');

   (* Every identity the registry answers with, by-id contests included
      (issue #135). *)
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      isStated := False;
      for i := Low(STATED) to High(STATED) do
         begin
         if IsLegacyContest(identities[k], STATED[i]) then
            begin
            isStated := True;
            end;
         end;
      (* A CONTEST REGISTERED BY ITS ID is in no list: it states a rule
         exactly where its class overrides CountsAsMultiplier (North Dakota's
         host state, URC's maritime mobile today), and each such rule is
         pinned by its own unit. *)
      if (not TryLegacyContestOf(identities[k], member)) and
         ClassOverridesTheBase(identities[k], CountsAsMultiplierCode) then
         begin
         isStated := True;
         end;
      if isStated then
         begin
         Continue;
         end;

      c := Make(HandleOf(identities[k]), NoStation);
      try
         (* The shapes the five rules turn on: a DX QTH, either case, our own
            country (the zero station's is ''), our own zone (0), zone 0. *)
         CheckTrue(CountsAll(c, Qso('DX', '', 0)) and CountsAll(c, Qso('dx', 'PY', 0)),
                   ContestWho(identities[k]) + ' counts every multiplier the sheet finds');
      finally
         c.Free;
         end;
      end;
end;

(* STUBS FOR THE ENGINE'S TWO ANSWERS -- each names its own call, so the
   test can see which was asked and with what. *)
function StubExchange(const aCall: string): string;
begin
   Result := 'EX:' + aCall;
end;

function StubGrid(const aCall: string): string;
begin
   Result := 'GR:' + aCall;
end;

(* CTY.DAT's country for the calls these tests use -- a fixed table, so no
   test depends on a loaded country file. UB3ABC is a Russian call whose
   first letters RussianID refuses; R1FJL is Franz Josef Land, a Russian
   entity outside UA. Q50 (2026-10-15). *)
function StubCountry(const aCall: string): string;
begin
   Result := '';
   if (aCall = 'UA3ABC') or (aCall = 'UB3ABC') then
      begin
      Result := 'UA';
      end
   else if aCall = 'RA9XYZ' then
      begin
      Result := 'UA9';
      end
   else if aCall = 'R1FJL' then
      begin
      Result := 'R1FJ';
      end
   else if aCall = 'DL1ABC' then
      begin
      Result := 'DL';
      end
   else if aCall = 'YO3ABC' then
      begin
      Result := 'YO';
      end;
end;

function Lookups: TMultiplierHintLookups;
begin
   Result.InitialExchangeOf := @StubExchange;
   Result.GridOfCall := @StubGrid;
   Result.CountryOfCall := @StubCountry;
end;

(* Q50, ruled 2026-10-15: the hint is uCallSignRoutines.RussianStationOblast
   -- RussianID of the call's CTY.DAT COUNTRY, then GetRussiaOblastID of the
   call. Until then it was RussianID of the raw CALL, which refused UB3ABC. *)
procedure TContestMultipliersTests.Test_RussianCallsImplyTheirOblast;
const
   CONTESTS: array[0..2] of ContestType = (RUSSIANDX, RFCHAMPIONSHIPCW, RFCHAMPIONSHIPSSB);
var
   i: integer;
   c: TContestBase;
   none: TMultiplierHintLookups;
begin
   BeginTest('Test_RussianCallsImplyTheirOblast');
   FillChar(none, SizeOf(TMultiplierHintLookups), 0);

   (* The controls: each call below has an oblast to find, so an empty
      answer is the contest's, not GetRussiaOblastID's. *)
   CheckTrue(GetRussiaOblastID('UA3ABC') <> '', 'the control: UA3ABC has an oblast to find');
   CheckTrue(GetRussiaOblastID('RA9XYZ') <> '', 'the control: RA9XYZ has an oblast to find');
   CheckTrue(GetRussiaOblastID('UB3ABC') <> '', 'the control: UB3ABC has an oblast to find');
   CheckFalse(RussianID('UB3ABC'), 'the control: RussianID of the CALL refuses UB3ABC');

   for i := Low(CONTESTS) to High(CONTESTS) do
      begin
      c := Make(CONTESTS[i]);
      try
         CheckEquals(GetRussiaOblastID('UA3ABC'), c.DomesticMultiplierFromCall('UA3ABC', Lookups),
                     string(ContestTypeSA[CONTESTS[i]]) + ': a UA call implies its oblast');
         CheckEquals(GetRussiaOblastID('RA9XYZ'), c.DomesticMultiplierFromCall('RA9XYZ', Lookups),
                     string(ContestTypeSA[CONTESTS[i]]) + ': so does an R call in Asiatic Russia');
         CheckEquals(GetRussiaOblastID('UB3ABC'), c.DomesticMultiplierFromCall('UB3ABC', Lookups),
                     string(ContestTypeSA[CONTESTS[i]]) + ': and a UB call -- the COUNTRY decides (Q50)');
         CheckEquals('', c.DomesticMultiplierFromCall('DL1ABC', Lookups),
                     string(ContestTypeSA[CONTESTS[i]]) + ': another call implies nothing');
         CheckEquals('', c.DomesticMultiplierFromCall('UA3ABC', none),
                     string(ContestTypeSA[CONTESTS[i]]) + ': no country service, no hint');
      finally
         c.Free;
         end;
      end;
end;

procedure TContestMultipliersTests.Test_LookupContestsAskTheEngine;
var
   c: TContestBase;
   none: TMultiplierHintLookups;
begin
   BeginTest('Test_LookupContestsAskTheEngine');
   FillChar(none, SizeOf(TMultiplierHintLookups), 0);

   c := Make(CUPURAL);
   try
      CheckEquals('GR:UA9CDC', c.DomesticMultiplierFromCall('UA9CDC', Lookups), 'Ural Cup: the call''s grid');
      CheckEquals('', c.DomesticMultiplierFromCall('UA9CDC', none), 'Ural Cup: no service, no answer');
   finally
      c.Free;
      end;

   c := Make(RDA);
   try
      CheckEquals('EX:UA3ABC', c.DomesticMultiplierFromCall('UA3ABC', Lookups), 'RDA: a Russian call''s remembered exchange');
      CheckEquals('EX:UB3ABC', c.DomesticMultiplierFromCall('UB3ABC', Lookups),
                  'RDA: a UB call is Russian too -- the COUNTRY decides (Q50)');
      CheckEquals('', c.DomesticMultiplierFromCall('DL1ABC', Lookups), 'RDA: not for another call');
      CheckEquals('', c.DomesticMultiplierFromCall('UA3ABC', none), 'RDA: no service, no answer');
   finally
      c.Free;
      end;

   c := Make(YODX);
   try
      CheckEquals('EX:YO3ABC', c.DomesticMultiplierFromCall('YO3ABC', Lookups), 'YO DX: a Y call''s remembered exchange');
      CheckEquals('', c.DomesticMultiplierFromCall('DL1ABC', Lookups), 'YO DX: not for another call');
      CheckEquals('', c.DomesticMultiplierFromCall('', Lookups), 'YO DX: nor for no call');
   finally
      c.Free;
      end;

   (* MWC (issue 209): the letter its scoring counts, from the call alone --
      no service asked. *)
   c := Make(MWC);
   try
      CheckEquals('W', c.DomesticMultiplierFromCall('OK1W', none), 'MWC: the last character');
      CheckEquals('C', c.DomesticMultiplierFromCall('OK2C', none), 'MWC: C');
      CheckEquals('W', c.DomesticMultiplierFromCall('OK1W/P', none), 'MWC: the character before a slash and a letter');
      CheckEquals('', c.DomesticMultiplierFromCall('', none), 'MWC: nor for no call');
   finally
      c.Free;
      end;
end;

procedure TContestMultipliersTests.Test_EveryOtherContestImpliesNoMultiplierFromACall;
const
   (* MINNQSOPARTY since issue 211: an in-state entrant's DX call implies
      the one DX key -- uTestContestMinnesotaQP pins it. RU3AXMEMORIAL since
      issue 57 (2026-11-22): its 2025 exchange is a grid, so a Russian
      station's oblast multiplier comes from its call (rule 7.1) and the hint
      says so, as the Russian DX contest's does. *)
   STATED: array[0..8] of ContestType = (RUSSIANDX, RFCHAMPIONSHIPCW, RFCHAMPIONSHIPSSB,
                                         CUPURAL, RDA, YODX, MWC, MINNQSOPARTY,
                                         RU3AXMEMORIAL);
var
   identities: TContestIdentityList;
   k: integer;
   i: integer;
   isStated: boolean;
   c: TContestBase;
   member: ContestType;
begin
   BeginTest('Test_EveryOtherContestImpliesNoMultiplierFromACall');

   (* Every identity the registry answers with, by-id contests included
      (issue #135). *)
   identities := IdentitiesToWalk;
   for k := 0 to High(identities) do
      begin
      isStated := False;
      for i := Low(STATED) to High(STATED) do
         begin
         if IsLegacyContest(identities[k], STATED[i]) then
            begin
            isStated := True;
            end;
         end;
      (* A CONTEST REGISTERED BY ITS ID is in no list: it states a rule
         exactly where its class overrides DomesticMultiplierFromCall (none
         does today), and its own unit pins it. *)
      if (not TryLegacyContestOf(identities[k], member)) and
         ClassOverridesTheBase(identities[k], MultiplierFromCallCode) then
         begin
         isStated := True;
         end;
      if isStated then
         begin
         Continue;
         end;

      c := Make(HandleOf(identities[k]), NoStation);
      try
         CheckEquals('', c.DomesticMultiplierFromCall('UA3ABC', Lookups) +
                         c.DomesticMultiplierFromCall('YO3ABC', Lookups),
                     ContestWho(identities[k]) + ' implies no multiplier from a call');
      finally
         c.Free;
         end;
      end;
end;

procedure TContestMultipliersTests.RunAllTests;
begin
   Test_DXQTHEarnsNoMultiplierInThreeParties;
   Test_PCCOwnCountryEarnsNoPrefix;
   Test_JockWhiteOwnBranchEarnsNoZone;
   Test_EveryOtherContestCountsEveryMultiplier;
   Test_RussianCallsImplyTheirOblast;
   Test_LookupContestsAskTheEngine;
   Test_EveryOtherContestImpliesNoMultiplierFromACall;
end;

end.
