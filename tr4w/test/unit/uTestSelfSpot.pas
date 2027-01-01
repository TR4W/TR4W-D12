unit uTestSelfSpot;
{$I ..\..\src\tr4w.inc}

(* SELF-SPOTTING (issue 188): THE DECISION AND THE CONTEST'S ANSWER.

  uSelfSpotRule is a pure leaf, so every refusal NY4I asked for (2026-11-19) is
  pinned here with no radio, cluster or clock:

    - a contest that does not allow it never sends, by any trigger;
    - never in S&P;
    - the interval never goes below the contest's stated minimum, whatever the
      operator's setting;
    - the macro and the menu need the VFO to have moved 300 Hz; the automatic
      trigger does not (it exists to repeat on one frequency);
    - exactly the contests whose sponsor permits it allow it, each at 10 minutes
      (Test_OnlyTheNamedContestsAllowItAndAtTenMinutes);
    - where the sponsor permits it to some entries only, the others are refused
      and told who may. *)

interface

uses
   uTR4WTestFramework;

type
   TSelfSpotTests = class(TTestCase)
   protected
      procedure Test_ContestThatDoesNotAllowNeverSends;
      procedure Test_ACategoryTheContestExcludesNeverSends;
      procedure Test_RACAsksTheEntryCategory;
      procedure Test_NewYorkAsksForAMobileOrPortableEntry;
      procedure Test_MississippiAsksForAMobileOrPortableMSStation;
      procedure Test_FloridaAsksForAOneByOneCall;
      procedure Test_AContestThatRefusesSomeEntriesSaysWhoMay;
      procedure Test_SearchAndPounceNeverSends;
      procedure Test_NoCallNoFrequencyNoLinkRefuse;
      procedure Test_FirstSpotGoesByEveryTrigger;
      procedure Test_IntervalIsTheLargerOfSettingAndContestMinimum;
      procedure Test_IntervalBoundaryIsExact;
      procedure Test_ManualTriggersNeedThreeHundredHertz;
      procedure Test_AutoDoesNotNeedTheVFOToMove;
      procedure Test_ClockStepBackwardsIsTooSoonNotSend;
      procedure Test_RefusalOrderNamesTheMostBasicReasonFirst;
      procedure Test_SpotFrequencyRoundsToTheNearestHundred;
      procedure Test_TheContestDefaultIsNoAndNoMinimum;
      procedure Test_OnlyTheNamedContestsAllowItAndAtTenMinutes;
      procedure Test_ANilContestAnswersNo;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, DateUtils,
   uSettingsModel,            (* the Cabrillo categories *)
   VC,                        (* NoContest *)
   uSelfSpotRule,
   uContestBase,
   uContestRegistry,          (* TContestIdentityList *)
   uContestARRLSSCW,
   uContestARRLSSSSB,
   uContestColoradoQP,
   uContestVirginiaQP,
   uContestMinnesotaQP,
   uContestOntarioQP,
   uContestAtlanticCanadaQP,
   uContestNebraskaQP,
   uContestNewEnglandQP,
   uContestCanadaWinter,
   uContestCanadaDay,
   uContestRSGBCommonwealth,
   uContestWisconsinQP,
   uContestIowaQP,
   uContestIndianaQP,
   uContestArkansasQP,
   uContestIllinoisQP,
   uContestGeorgiaQP,
   uContestNewHampshireQP,
   uContestDelawareQP,
   uContestAlabamaQP,
   uContestNewJerseyQP,
   uContestMichiganQP,
   uContestQuebecQP,
   uContestTennesseeQP,
   uContestNewMexicoQP,
   uContestVermontQP,
   uContestOhioQP,
   uContestSouthCarolinaQP,
   uContestPennsylvaniaQP,
   uContestSevenQP,
   uContestWashingtonSalmonRun,
   uContestIN7QPNE,
   uContestNewYorkQP,
   uContestMississippiQP,
   uContestFloridaQP,
   uTestContestObjects,       (* NoStation *)
   uTestRegisteredContests;   (* ContestsToWalk *)

function Noon: TDateTime;
begin
   Result := EncodeDate(2026, 11, 21) + EncodeTime(12, 0, 0, 0);
end;

function After(aMinutes, aSeconds: integer): TDateTime;
begin
   Result := IncSecond(Noon, aMinutes * 60 + aSeconds);
end;

(* The verdict for a station that is fit to spot (allowed, running, call,
  frequency, link) except for whatever the test then changes. *)
function Ask(aTrigger: TSelfSpotTrigger; aSetting, aMinimum: integer;
             aHaveLast: boolean; aLastFreq, aFreq: integer;
             const aNow: TDateTime): TSelfSpotVerdict;
begin
   Result := SelfSpotVerdictFor(aTrigger, True, True, aMinimum, aSetting,
                                False, True, aFreq, True,
                                aHaveLast, Noon, aNow, aLastFreq);
end;

procedure TSelfSpotTests.Test_ContestThatDoesNotAllowNeverSends;
var
   t: TSelfSpotTrigger;
begin
   BeginTest('Test_ContestThatDoesNotAllowNeverSends');
   for t := Low(TSelfSpotTrigger) to High(TSelfSpotTrigger) do
      begin
      CheckEquals(Ord(ssvContestDoesNotAllow),
                  Ord(SelfSpotVerdictFor(t, False, True, 0, 10, False, True,
                                         14025000, True, False, Noon, Noon, 0)),
                  'a contest that does not allow it refuses every trigger');
      end;
end;

procedure TSelfSpotTests.Test_ACategoryTheContestExcludesNeverSends;
var
   t: TSelfSpotTrigger;
begin
   BeginTest('Test_ACategoryTheContestExcludesNeverSends');
   for t := Low(TSelfSpotTrigger) to High(TSelfSpotTrigger) do
      begin
      CheckEquals(Ord(ssvCategoryDoesNotAllow),
                  Ord(SelfSpotVerdictFor(t, True, False, 10, 10, False, True,
                                         14025000, True, False, Noon, Noon, 0)),
                  'the contest allows it, this category does not');
      end;
end;

(* RAC, 2026: "permitted for assisted and multi-operator entries". Three QSO
  parties limit it another way (below); every other contest that allows it
  allows it to every entry. *)
procedure TSelfSpotTests.Test_RACAsksTheEntryCategory;
var
   all: TContestIdentityList;
   a: tCategoryAssisted;
   o: tCategoryOperator;
   k: integer;
   expected: boolean;
begin
   BeginTest('Test_RACAsksTheEntryCategory');
   all := ContestsToWalk;
   for k := 0 to High(all) do
      begin
      for a := Low(tCategoryAssisted) to High(tCategoryAssisted) do
         begin
         for o := Low(tCategoryOperator) to High(tCategoryOperator) do
            begin
            if (all[k].ClassType = TContestCanadaWinter) or
               (all[k].ClassType = TContestCanadaDay)    or
               (all[k].ClassType = TContestRSGBCommonwealth) then
               begin
               expected := (a = caASSISTED) or (o = coMULTIOP);
               end
            else if (all[k].ClassType = TContestNewYorkQP)     or
                    (all[k].ClassType = TContestMississippiQP) or
                    (all[k].ClassType = TContestFloridaQP)     then
               begin
               (* No station and no station category: nobody who may. *)
               expected := False;
               end
            else
               begin
               expected := all[k].AllowsSelfSpotting;
               end;
            CheckTrue(expected = all[k].AllowsSelfSpottingIn(a, o, ''),
                      all[k].DisplayName + ', "' + tCategoryAssistedSA[a]
                      + '" "' + tCategoryOperatorSA[o] + '"');
            end;
         end;
      end;
end;

const
   STATION_CATEGORIES: array[0..6] of string =
      ('', 'FIXED', 'ROVER', 'EXPEDITION', 'MOBILE', 'PORTABLE', 'mobile');

(* Which of the list above a mobile or portable entry is: the last three. *)
function IsAMobileOrPortableRow(aIndex: integer): boolean;
begin
   Result := aIndex >= 4;
end;

procedure TSelfSpotTests.Test_NewYorkAsksForAMobileOrPortableEntry;
var
   rules: TContestBase;
   i: integer;
begin
   BeginTest('Test_NewYorkAsksForAMobileOrPortableEntry');
   rules := TContestNewYorkQP.Create(NoContest);
   try
      for i := Low(STATION_CATEGORIES) to High(STATION_CATEGORIES) do
         begin
         CheckTrue(IsAMobileOrPortableRow(i) =
                   rules.AllowsSelfSpottingIn(caASSISTED, coMULTIOP, STATION_CATEGORIES[i]),
                   '"' + STATION_CATEGORIES[i] + '"');
         end;
   finally
      rules.Free;
   end;
end;

procedure TSelfSpotTests.Test_MississippiAsksForAMobileOrPortableMSStation;
var
   rules: TContestBase;
   station: TStationContext;
   inState: boolean;
   i: integer;
begin
   BeginTest('Test_MississippiAsksForAMobileOrPortableMSStation');
   rules := TContestMississippiQP.Create(NoContest);
   try
      for inState := False to True do
         begin
         station := NoStation;
         station.InHostState := inState;
         rules.SetStation(station);
         for i := Low(STATION_CATEGORIES) to High(STATION_CATEGORIES) do
            begin
            CheckTrue((inState and IsAMobileOrPortableRow(i)) =
                      rules.AllowsSelfSpottingIn(caASSISTED, coMULTIOP, STATION_CATEGORIES[i]),
                      '"' + STATION_CATEGORIES[i] + '", in state ' + BoolToStr(inState, True));
            end;
         end;
   finally
      rules.Free;
   end;
end;

procedure TSelfSpotTests.Test_FloridaAsksForAOneByOneCall;
var
   rules: TContestBase;

   function AllowedAs(const aCall: string): boolean;
   var
      station: TStationContext;
   begin
      station := NoStation;
      station.MyCall := aCall;
      rules.SetStation(station);
      Result := rules.AllowsSelfSpottingIn(caASSISTED, coMULTIOP, 'MOBILE');
   end;

begin
   BeginTest('Test_FloridaAsksForAOneByOneCall');
   rules := TContestFloridaQP.Create(NoContest);
   try
      CheckTrue(AllowedAs('W4F'), 'W4F, a special 1x1');
      CheckTrue(AllowedAs('k4q'), 'lower case is the same call');
      CheckFalse(AllowedAs('NY4I'), 'an ordinary call, even mobile');
      CheckFalse(AllowedAs(''), 'no call');
   finally
      rules.Free;
   end;
end;

(* A refusal with no words is a blank status line. The identity objects hold no
   station and these arguments name no category, so every limited contest
   refuses here. *)
procedure TSelfSpotTests.Test_AContestThatRefusesSomeEntriesSaysWhoMay;
var
   all: TContestIdentityList;
   k: integer;
   limited: boolean;
begin
   BeginTest('Test_AContestThatRefusesSomeEntriesSaysWhoMay');
   all := ContestsToWalk;
   for k := 0 to High(all) do
      begin
      limited := all[k].AllowsSelfSpotting and
                 (not all[k].AllowsSelfSpottingIn(caUNSET, Low(tCategoryOperator), ''));
      CheckTrue(limited = (all[k].SelfSpotCategoryRefusal <> ''), all[k].DisplayName);
      if all[k].ClassType = TContestMississippiQP then
         begin
         CheckTrue(Pos(' MS.', all[k].SelfSpotCategoryRefusal) > 0, 'Mississippi names its state');
         end;
      end;
end;

procedure TSelfSpotTests.Test_SearchAndPounceNeverSends;
var
   t: TSelfSpotTrigger;
begin
   BeginTest('Test_SearchAndPounceNeverSends');
   for t := Low(TSelfSpotTrigger) to High(TSelfSpotTrigger) do
      begin
      CheckEquals(Ord(ssvSearchAndPounce),
                  Ord(SelfSpotVerdictFor(t, True, True, 10, 10, True, True,
                                         14025000, True, False, Noon, Noon, 0)),
                  'S&P refuses every trigger');
      end;
end;

procedure TSelfSpotTests.Test_NoCallNoFrequencyNoLinkRefuse;
begin
   BeginTest('Test_NoCallNoFrequencyNoLinkRefuse');
   CheckEquals(Ord(ssvNoCall),
               Ord(SelfSpotVerdictFor(sstMenu, True, True, 10, 10, False, False,
                                      14025000, True, False, Noon, Noon, 0)),
               'no call');
   CheckEquals(Ord(ssvNoFrequency),
               Ord(SelfSpotVerdictFor(sstMenu, True, True, 10, 10, False, True,
                                      0, True, False, Noon, Noon, 0)),
               'no frequency');
   CheckEquals(Ord(ssvNoLink),
               Ord(SelfSpotVerdictFor(sstMenu, True, True, 10, 10, False, True,
                                      14025000, False, False, Noon, Noon, 0)),
               'no cluster and no network: the spot would be dropped silently');
end;

procedure TSelfSpotTests.Test_FirstSpotGoesByEveryTrigger;
var
   t: TSelfSpotTrigger;
begin
   BeginTest('Test_FirstSpotGoesByEveryTrigger');
   for t := Low(TSelfSpotTrigger) to High(TSelfSpotTrigger) do
      begin
      CheckEquals(Ord(ssvSend),
                  Ord(Ask(t, 10, 10, False, 0, 14025000, Noon)),
                  'nothing sent yet, so nothing to be too soon after');
      end;
end;

procedure TSelfSpotTests.Test_IntervalIsTheLargerOfSettingAndContestMinimum;
begin
   BeginTest('Test_IntervalIsTheLargerOfSettingAndContestMinimum');
   CheckEquals(10, SelfSpotEffectiveMinutes(10, 10), 'equal');
   CheckEquals(10, SelfSpotEffectiveMinutes(5, 10),
               'a setting below the contest minimum is lifted to it');
   CheckEquals(15, SelfSpotEffectiveMinutes(15, 10),
               'a longer setting is kept');
   CheckEquals(1, SelfSpotEffectiveMinutes(0, 0),
               'no setting and no minimum is still never zero');

   (* THE INVARIANT, through the decision: setting 1 minute, contest 10 --
     five minutes after the last spot is still too soon. *)
   CheckEquals(Ord(ssvTooSoon),
               Ord(Ask(sstAuto, 1, 10, True, 14025000, 14025000, After(5, 0))),
               'the interval never goes below the contest minimum');
end;

procedure TSelfSpotTests.Test_IntervalBoundaryIsExact;
begin
   BeginTest('Test_IntervalBoundaryIsExact');
   CheckEquals(Ord(ssvTooSoon),
               Ord(Ask(sstAuto, 10, 10, True, 14025000, 14025000, After(9, 59))),
               '9 min 59 s after is too soon');
   CheckEquals(Ord(ssvSend),
               Ord(Ask(sstAuto, 10, 10, True, 14025000, 14025000, After(10, 0))),
               'exactly 10 minutes goes');
   CheckEquals(Ord(ssvTooSoon),
               Ord(Ask(sstAuto, 15, 10, True, 14025000, 14025000, After(14, 59))),
               'a 15 minute setting holds past the contest 10');
end;

procedure TSelfSpotTests.Test_ManualTriggersNeedThreeHundredHertz;
begin
   BeginTest('Test_ManualTriggersNeedThreeHundredHertz');
   CheckEquals(Ord(ssvNotMoved),
               Ord(Ask(sstMacro, 10, 10, True, 14025000, 14025299, After(11, 0))),
               'the macro: 299 Hz up is not enough');
   CheckEquals(Ord(ssvSend),
               Ord(Ask(sstMacro, 10, 10, True, 14025000, 14025300, After(11, 0))),
               'the macro: 300 Hz up is enough');
   CheckEquals(Ord(ssvNotMoved),
               Ord(Ask(sstMacro, 10, 10, True, 14025000, 14024701, After(11, 0))),
               'the macro: 299 Hz DOWN is not enough either');
   CheckEquals(Ord(ssvSend),
               Ord(Ask(sstMacro, 10, 10, True, 14025000, 14024700, After(11, 0))),
               'the macro: 300 Hz down is enough');
   CheckEquals(Ord(ssvNotMoved),
               Ord(Ask(sstMenu, 10, 10, True, 14025000, 14025000, After(11, 0))),
               'the menu item is the same hot key by another route');
   CheckEquals(Ord(ssvTooSoon),
               Ord(Ask(sstMacro, 10, 10, True, 14025000, 14030000, After(2, 0))),
               'a 5 kHz QSY does not buy a spot inside the interval');
end;

procedure TSelfSpotTests.Test_AutoDoesNotNeedTheVFOToMove;
begin
   BeginTest('Test_AutoDoesNotNeedTheVFOToMove');
   CheckEquals(Ord(ssvSend),
               Ord(Ask(sstAuto, 10, 10, True, 14025000, 14025000, After(10, 0))),
               'a station running on one frequency is re-spotted at the interval');
end;

procedure TSelfSpotTests.Test_ClockStepBackwardsIsTooSoonNotSend;
begin
   BeginTest('Test_ClockStepBackwardsIsTooSoonNotSend');
   (* uSpotAge.AgeSeconds reads a stamp in the future as age zero. For a rate
     limit that is the safe direction: wait for the clock to catch up. *)
   CheckEquals(Ord(ssvTooSoon),
               Ord(Ask(sstAuto, 10, 10, True, 14025000, 14025000, After(-30, 0))),
               'a clock stepped back does not let a spot through');
end;

procedure TSelfSpotTests.Test_RefusalOrderNamesTheMostBasicReasonFirst;
begin
   BeginTest('Test_RefusalOrderNamesTheMostBasicReasonFirst');
   CheckEquals(Ord(ssvContestDoesNotAllow),
               Ord(SelfSpotVerdictFor(sstMacro, False, True, 0, 10, True, False,
                                      0, False, True, Noon, Noon, 14025000)),
               'the contest says no before S&P, call, frequency or link do');
   CheckEquals(Ord(ssvSearchAndPounce),
               Ord(SelfSpotVerdictFor(sstMacro, True, True, 10, 10, True, False,
                                      0, False, True, Noon, Noon, 14025000)),
               'S&P before the rest');
end;

procedure TSelfSpotTests.Test_SpotFrequencyRoundsToTheNearestHundred;
begin
   BeginTest('Test_SpotFrequencyRoundsToTheNearestHundred');
   CheckEquals(14025000, SpotFrequencyRoundedHz(14025049), '49 Hz rounds down');
   CheckEquals(14025100, SpotFrequencyRoundedHz(14025050), '50 Hz rounds up');
   CheckEquals(14025000, SpotFrequencyRoundedHz(14025000), 'exact');
   CheckEquals(7100100, SpotFrequencyRoundedHz(7100099), '99 Hz rounds up');
end;

procedure TSelfSpotTests.Test_TheContestDefaultIsNoAndNoMinimum;
var
   rules: TContestBase;
begin
   BeginTest('Test_TheContestDefaultIsNoAndNoMinimum');
   rules := TContestBase.Create(NoContest);
   try
      CheckFalse(rules.AllowsSelfSpotting,
                 'the base does not spot an operator whose rules were never read');
      CheckEquals(0, rules.SelfSpotMinimumMinutes, 'and states no minimum');
   finally
      rules.Free;
   end;
end;

(* THE EXACT SET, each from its sponsor's text: Sweepstakes, the two RAC
   contests and the QSO parties whose rules permit it (New York, Mississippi and
   Florida to some entries, above). The parties state no interval: their ten
   minutes is the community minimum Sweepstakes states. *)
procedure TSelfSpotTests.Test_OnlyTheNamedContestsAllowItAndAtTenMinutes;
const
   ALLOWED: array[0..35] of TContestClass = (
      TContestARRLSSCW, TContestARRLSSSSB, TContestColoradoQP,
      TContestVirginiaQP, TContestMinnesotaQP, TContestOntarioQP,
      TContestAtlanticCanadaQP, TContestCanadaWinter, TContestCanadaDay,
      TContestNebraskaQP, TContestNewEnglandQP,
      TContestWisconsinQP, TContestIowaQP, TContestIndianaQP,
      TContestArkansasQP, TContestIllinoisQP, TContestGeorgiaQP,
      TContestNewHampshireQP, TContestDelawareQP, TContestAlabamaQP,
      TContestNewJerseyQP, TContestMichiganQP, TContestQuebecQP,
      TContestTennesseeQP, TContestNewMexicoQP, TContestVermontQP,
      TContestOhioQP, TContestSouthCarolinaQP, TContestPennsylvaniaQP,
      TContestSevenQP, TContestWashingtonSalmonRun, TContestIN7QPNE,
      TContestNewYorkQP, TContestMississippiQP, TContestFloridaQP,
      TContestRSGBCommonwealth);
var
   all: TContestIdentityList;
   seen: array[Low(ALLOWED)..High(ALLOWED)] of integer;
   i, k, named: integer;
begin
   BeginTest('Test_OnlyTheNamedContestsAllowItAndAtTenMinutes');
   all := ContestsToWalk;
   for i := Low(seen) to High(seen) do
      begin
      seen[i] := 0;
      end;
   for k := 0 to High(all) do
      begin
      if all[k].AllowsSelfSpotting then
         begin
         named := -1;
         for i := Low(ALLOWED) to High(ALLOWED) do
            begin
            if all[k].ClassType = ALLOWED[i] then
               begin
               named := i;
               end;
            end;
         CheckTrue(named >= 0,
                   all[k].DisplayName + ' allows self-spotting but is not'
                   + ' named here: each contest that allows it is stated'
                   + ' from its sponsor''s rules, with its source');
         CheckEquals(10, all[k].SelfSpotMinimumMinutes,
                     all[k].DisplayName + ' states its minimum interval');
         if named >= 0 then
            begin
            inc(seen[named]);
            end;
         end
      else
         begin
         CheckEquals(0, all[k].SelfSpotMinimumMinutes,
                     all[k].DisplayName + ' does not allow it, so it has no'
                     + ' interval to state');
         end;
      end;
   for i := Low(ALLOWED) to High(ALLOWED) do
      begin
      CheckEquals(1, seen[i], string(ALLOWED[i].ClassName) + ' allows it');
      end;
end;

procedure TSelfSpotTests.Test_ANilContestAnswersNo;
begin
   BeginTest('Test_ANilContestAnswersNo');
   CheckFalse(ContestAllowsSelfSpotting(nil), 'the classless contest');
   CheckFalse(ContestAllowsSelfSpottingIn(nil, caASSISTED, coMULTIOP, 'MOBILE'), 'in any category');
   CheckEquals('', ContestSelfSpotCategoryRefusal(nil), 'nothing to say about categories');
   CheckEquals(0, ContestSelfSpotMinimumMinutes(nil), 'no minimum');
end;

procedure TSelfSpotTests.RunAllTests;
begin
   Test_ContestThatDoesNotAllowNeverSends;
   Test_ACategoryTheContestExcludesNeverSends;
   Test_RACAsksTheEntryCategory;
   Test_NewYorkAsksForAMobileOrPortableEntry;
   Test_MississippiAsksForAMobileOrPortableMSStation;
   Test_FloridaAsksForAOneByOneCall;
   Test_AContestThatRefusesSomeEntriesSaysWhoMay;
   Test_SearchAndPounceNeverSends;
   Test_NoCallNoFrequencyNoLinkRefuse;
   Test_FirstSpotGoesByEveryTrigger;
   Test_IntervalIsTheLargerOfSettingAndContestMinimum;
   Test_IntervalBoundaryIsExact;
   Test_ManualTriggersNeedThreeHundredHertz;
   Test_AutoDoesNotNeedTheVFOToMove;
   Test_ClockStepBackwardsIsTooSoonNotSend;
   Test_RefusalOrderNamesTheMostBasicReasonFirst;
   Test_SpotFrequencyRoundsToTheNearestHundred;
   Test_TheContestDefaultIsNoAndNoMinimum;
   Test_OnlyTheNamedContestsAllowItAndAtTenMinutes;
   Test_ANilContestAnswersNo;
end;

end.
