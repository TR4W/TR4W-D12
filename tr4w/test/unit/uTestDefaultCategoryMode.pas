unit uTestDefaultCategoryMode;
{$I ..\..\src\tr4w.inc}

(* THE CATEGORY-MODE THE NEW CONTEST DIALOG OFFERS FIRST (NY4I, 2026-12-14:
  "In a contest that is a specific mode, we default to CW in the CATEGORY-MODE
  field. That seems silly ... If we cannot tell, then we should leave it blank
  to hint the user select one"; 2026-12-15: "fix the cause ... if not a
  dedicated mode, then blank is ok (or mixed)").

  SINCE 2026-12-15 EVERY CONTEST STATES IT (TContestBase.DefaultCategoryMode;
  the base raises EContestNotStated). What used to be pinned here and is now
  pinned elsewhere:
  - EACH CONTEST'S VALUE (CQ WW CW -> CW, the Salmon Run -> blank, ...) is
    the MODE line of tr4w/test/unit/fixtures/log-columns-stated.txt,
    compared for every contest by uTestLogColumnsStated -- the per-contest
    CheckOffers pins of the derivation were deleted with it;
  - "a contest that states nothing" is uTestLogColumnsStated's worklist;
  - "no contest's identity answers blank" is gone: that identity is a plain
    TContestBase and RAISES now (uTestLogColumnsStated pins it); the New
    Contest dialog asks no contest when none is chosen (uNewContest).

  What still holds and is pinned here:
  - the Weekly RTTY Test offers RTTY (NY4I's screenshot showed CW);
  - nil offers the blank;
  - every contest that states a SINGLE mode (CW, SSB, FM, RTTY, DIGI) states
    one it credits. cmUNSET and cmMIXED are deliberate statements of a
    contest of several modes and need no check.

  What no unit test reaches: the dialog's combo box showing it. That is a
  bench item (docs/BENCH_QUEUE.md). *)

interface

uses
   uTR4WTestFramework;

type
   TDefaultCategoryModeTests = class(TTestCase)
   protected
      procedure Test_TheWeeklyRTTYTestOffersRTTY;
      procedure Test_NilOffersTheBlank;
      procedure Test_EveryStatedSingleModeIsOneTheContestCredits;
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
   uContestNotStated,   (* EContestNotStated *)
   uContestRegistry,    (* FindContestById, ContestIdentity, TContestIdentityList *)
   uTestRegisteredContests;  (* ContestsToWalk, ContestWho *)

(* NY4I's screenshot: the Weekly RTTY Test showed CW. *)
procedure TDefaultCategoryModeTests.Test_TheWeeklyRTTYTestOffersRTTY;
var
   h: TContestHandle;
   got: tCategoryMode;
begin
   BeginTest('CATEGORY-MODE: the Weekly RTTY Test offers RTTY');
   if not FindContestById('WRT', h) then
      begin
      CheckTrue(False, 'WRT is a registered contest');
      Exit;
      end;
   try
      got := ContestIdentity(h).DefaultCategoryMode;
   except
      on EContestNotStated do
         begin
         CheckTrue(False, 'WRT states its CATEGORY-MODE');
         Exit;
         end;
   end;
   CheckEquals('[' + tCategoryModeSA[cmRTTY] + ']',
               '[' + tCategoryModeSA[got] + ']',
               'WRT offers RTTY');
end;

procedure TDefaultCategoryModeTests.Test_NilOffersTheBlank;
begin
   BeginTest('CATEGORY-MODE: nil (no contest) offers the blank');
   CheckEquals(Ord(cmUNSET), Ord(ContestDefaultCategoryMode(nil)),
               'nil offers the blank');
end;

(* A REGISTRY WALK: a single mode a contest states is one it credits. A
  contest that states nothing yet is uTestLogColumnsStated's worklist, not
  this test's. *)
procedure TDefaultCategoryModeTests.Test_EveryStatedSingleModeIsOneTheContestCredits;
var
   contests: TContestIdentityList;
   k: integer;
   got: tCategoryMode;
   stated: boolean;
   who: string;
begin
   BeginTest('CATEGORY-MODE: every stated single mode is one the contest credits');
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      who := ContestWho(contests[k]);
      got := cmUNSET;
      stated := True;
      try
         got := contests[k].DefaultCategoryMode;
      except
         on EContestNotStated do
            begin
            stated := False;
            end;
         on e: Exception do
            begin
            stated := False;
            CheckTrue(False, who + ' raised ' + e.ClassName + ': ' + e.Message);
            end;
      end;
      if not stated then
         begin
         Continue;
         end;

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
                      contests[k].UsesMode(Digital, ePSK31) or
                      contests[k].UsesMode(Digital, ePSK63),
                      who + ' offers DIGI and credits a digital mode');
            end;
         end;
      end;
end;

procedure TDefaultCategoryModeTests.RunAllTests;
begin
   Test_TheWeeklyRTTYTestOffersRTTY;
   Test_NilOffersTheBlank;
   Test_EveryStatedSingleModeIsOneTheContestCredits;
end;

end.
