unit uTestDefaultCategoryMode;
{$I ..\..\src\tr4w.inc}

(* THE CATEGORY-MODE THE NEW CONTEST DIALOG OFFERS FIRST (NY4I, 2026-12-14:
  "In a contest that is a specific mode, we default to CW in the CATEGORY-MODE
  field. That seems silly ... If we cannot tell, then we should leave it blank
  to hint the user select one").

  What these pin -- TContestBase.DefaultCategoryMode, asked of the identity:
  - a contest that credits one mode family answers it: CW (CQ WW CW, ARRL SS
    CW), SSB (CQ WW SSB, ARRL SS SSB -- phone credits FM too and is still
    SSB);
  - a RTTY contest answers RTTY: the Weekly RTTY Test (WRT) pinned, the ARRL
    RTTY Roundup, CQ WW RTTY;
  - an FT contest answers DIGI: WW Digi, ARRL Digi, Batavia FT8;
  - a contest of several mode families answers BLANK (cmUNSET), because the
    Cabrillo mode of such an entry is the entrant's choice: the Salmon Run
    (CW, phone, FM), Winter Field Day (every family);
  - "no contest" and nil answer blank;
  - EVERY registered contest answers without raising, never MIXED (nothing
    derives it), and only a value the contest itself credits.

  What no unit test reaches: the dialog's combo box showing it. That is a
  bench item (docs/BENCH_QUEUE.md). *)

interface

uses
   uTR4WTestFramework;

type
   TDefaultCategoryModeTests = class(TTestCase)
   protected
      procedure Test_ASingleModeContestOffersItsMode;
      procedure Test_TheWeeklyRTTYTestOffersRTTY;
      procedure Test_RTTYContestsOfferRTTYAndFTContestsDIGI;
      procedure Test_AContestOfSeveralModesOffersTheBlank;
      procedure Test_NoContestOffersTheBlank;
      procedure Test_EveryContestOffersAModeItCredits;
      procedure CheckOffers(const aId: string; aExpected: integer);
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   (* tCategoryMode, tCategoryModeSA. BEFORE VC, so VC's names win, as in
      uContestBase. *)
   uSettingsModel,
   VC,
   uContestBase,        (* TContestBase, ContestDefaultCategoryMode *)
   uContestRegistry,    (* FindContestById, ContestIdentity, TContestIdentityList *)
   uTestRegisteredContests;  (* ContestsToWalk, ContestWho *)

(* aExpected is Ord(tCategoryMode): the framework compares integers and
  strings, and the message spells both values. *)
procedure TDefaultCategoryModeTests.CheckOffers(const aId: string; aExpected: integer);
var
   h: TContestHandle;
   got: tCategoryMode;
begin
   if not FindContestById(aId, h) then
      begin
      CheckTrue(False, aId + ' is a registered contest');
      Exit;
      end;
   got := ContestIdentity(h).DefaultCategoryMode;
   CheckEquals('[' + tCategoryModeSA[tCategoryMode(aExpected)] + ']',
               '[' + tCategoryModeSA[got] + ']',
               aId + ' offers its CATEGORY-MODE');
end;

procedure TDefaultCategoryModeTests.Test_ASingleModeContestOffersItsMode;
begin
   BeginTest('CATEGORY-MODE: a single-mode contest offers its mode');
   CheckOffers('CQ-WW-CW', Ord(cmCW));
   CheckOffers('ARRL-SS-CW', Ord(cmCW));
   CheckOffers('CQ-WW-SSB', Ord(cmSSB));
   CheckOffers('ARRL-SS-SSB', Ord(cmSSB));
end;

(* NY4I's screenshot: the Weekly RTTY Test showed CW. *)
procedure TDefaultCategoryModeTests.Test_TheWeeklyRTTYTestOffersRTTY;
begin
   BeginTest('CATEGORY-MODE: the Weekly RTTY Test offers RTTY');
   CheckOffers('WRT', Ord(cmRTTY));
end;

procedure TDefaultCategoryModeTests.Test_RTTYContestsOfferRTTYAndFTContestsDIGI;
begin
   BeginTest('CATEGORY-MODE: RTTY contests offer RTTY, FT contests DIGI');
   CheckOffers('ARRL-RTTY', Ord(cmRTTY));
   CheckOffers('CQ-WW-RTTY', Ord(cmRTTY));
   CheckOffers('CQ-WPX-RTTY', Ord(cmRTTY));
   CheckOffers('MAKROTHEN-RTTY', Ord(cmRTTY));
   CheckOffers('URC-DX-RTTY', Ord(cmRTTY));
   (* RTTY and PSK63 (its own UsesMode): two digital modes, so blank. *)
   CheckOffers('RUS-WW-DIGI', Ord(cmUNSET));
   CheckOffers('WWDIGI', Ord(cmDIGITAL));
   CheckOffers('ARRL-DIGI', Ord(cmDIGITAL));
   CheckOffers('BATAVIA-FT8', Ord(cmDIGITAL));
end;

(* THE RULE: several mode families is the entrant's choice, so the blank item
  -- MIXED is never derived. *)
procedure TDefaultCategoryModeTests.Test_AContestOfSeveralModesOffersTheBlank;
begin
   BeginTest('CATEGORY-MODE: a contest of several modes offers the blank');
   CheckOffers('SALMON RUN', Ord(cmUNSET));
   CheckOffers('WINTER FIELD DAY', Ord(cmUNSET));
end;

procedure TDefaultCategoryModeTests.Test_NoContestOffersTheBlank;
begin
   BeginTest('CATEGORY-MODE: no contest offers the blank');
   CheckEquals(Ord(cmUNSET), Ord(ContestIdentity(NoContest).DefaultCategoryMode),
               'NoContest''s identity offers the blank');
   CheckEquals(Ord(cmUNSET), Ord(ContestDefaultCategoryMode(nil)),
               'nil offers the blank');
end;

(* A REGISTRY WALK: every contest answers, never MIXED, and an answer other
  than the blank is a mode the contest credits. *)
procedure TDefaultCategoryModeTests.Test_EveryContestOffersAModeItCredits;
var
   contests: TContestIdentityList;
   k: integer;
   got: tCategoryMode;
   who: string;
begin
   BeginTest('CATEGORY-MODE: every contest offers a mode it credits');
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      who := ContestWho(contests[k]);
      (* A raise is reported and that contest is checked no further: cmUNSET
        matches no arm below. *)
      got := cmUNSET;
      try
         got := contests[k].DefaultCategoryMode;
      except
         on e: Exception do
            begin
            CheckTrue(False, who + ' raised ' + e.ClassName + ': ' + e.Message);
            end;
      end;

      CheckTrue(got <> cmMIXED, who + ' never offers MIXED');
      case got of
         cmCW:
            begin
            CheckTrue(contests[k].UsesMode(CW, eCW), who + ' offers CW and credits it');
            end;
         cmSSB:
            begin
            CheckTrue(contests[k].UsesMode(Phone, eSSB), who + ' offers SSB and credits it');
            end;
         cmFM:
            begin
            CheckTrue(contests[k].UsesMode(FM, eFM) or contests[k].UsesMode(Phone, eFM),
                      who + ' offers FM and credits it');
            end;
         cmRTTY:
            begin
            CheckTrue(contests[k].UsesMode(Digital, eRTTY), who + ' offers RTTY and credits it');
            end;
         cmDIGITAL:
            begin
            CheckTrue(contests[k].UsesMode(Digital, eFT8) or
                      contests[k].UsesMode(Digital, ePSK31),
                      who + ' offers DIGI and credits a digital mode');
            end;
         end;
      end;
end;

procedure TDefaultCategoryModeTests.RunAllTests;
begin
   Test_ASingleModeContestOffersItsMode;
   Test_TheWeeklyRTTYTestOffersRTTY;
   Test_RTTYContestsOfferRTTYAndFTContestsDIGI;
   Test_AContestOfSeveralModesOffersTheBlank;
   Test_NoContestOffersTheBlank;
   Test_EveryContestOffersAModeItCredits;
end;

end.
