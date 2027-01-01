unit uTestEmptyExchangeNotice;
{$I ..\..\src\tr4w.inc}

(*
  ISSUE 292: ENTER IN CQ MODE ON AN EMPTY EXCHANGE SAYS WHY NOTHING WAS LOGGED.

  ParametersOkay refuses an empty exchange silently, and must go on doing so:
  the first Enter of a QSO, and LOG WITH SINGLE ENTER's logging attempt on that
  same Enter, reach it with an empty exchange as ordinary flow.  So the message
  is decided in ReturnInCQOpMode, by MainUnit.EmptyExchangeEnterNeedsNotice,
  and that rule is pinned here with plain calls:

  - only a SECOND Enter speaks: the call AND the exchange were both already
    sent when it arrived (the first Enter after CW auto-send has sent the call
    has sent no exchange yet, so it stays silent);
  - only an empty exchange speaks, and spaces are empty;
  - a contest that accepts a blank exchange never speaks.  Which contests do is
    pinned contest by contest in uTestExchangeRules; here one of each kind is
    asked through the real classes, so the rule and the contest answer are
    joined the way ReturnInCQOpMode joins them.

  NOT pinned here: that ReturnInCQOpMode calls it (a UI path with no harness),
  and search and pounce, which never reaches it (issue 292 leaves S&P open).
*)

interface

uses
   uTR4WTestFramework;

type
   TEmptyExchangeNoticeTests = class(TTestCase)
   protected
      procedure Test_OnlyASecondEnterSpeaks;
      procedure Test_OnlyAnEmptyExchangeSpeaks;
      procedure Test_AContestThatAcceptsBlankNeverSpeaks;
      procedure Test_TheContestAnswersThroughItsClass;
      procedure Test_AQuestionMarkSendsTheCallAlone;
      procedure Test_FromTheCallWindowItGoesBackToTheExchange;
      procedure Test_OnlyTheOldCallsUntouchedPrefillIsStale;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   VC,                   (* CWOPEN, GENERALQSO *)
   MainUnit,             (* EmptyExchangeEnterNeedsNotice *)
   uContestBase,         (* ContestAcceptsBlankExchange *)
   uTestContestObjects;  (* MakeContestOrNil, NoStation *)

procedure TEmptyExchangeNoticeTests.Test_OnlyASecondEnterSpeaks;
begin
   BeginTest('Test_OnlyASecondEnterSpeaks');
   CheckTrue(EmptyExchangeEnterNeedsNotice(True, True, '', False),
             'call and exchange already sent: the second Enter is told');
   CheckFalse(EmptyExchangeEnterNeedsNotice(False, False, '', False),
              'the first Enter sends the call and stays silent');
   CheckFalse(EmptyExchangeEnterNeedsNotice(True, False, '', False),
              'call sent by CW auto-send, exchange not yet: silent');
   CheckFalse(EmptyExchangeEnterNeedsNotice(False, True, '', False),
              'an exchange flag without the call: silent');
end;

procedure TEmptyExchangeNoticeTests.Test_OnlyAnEmptyExchangeSpeaks;
begin
   BeginTest('Test_OnlyAnEmptyExchangeSpeaks');
   CheckTrue(EmptyExchangeEnterNeedsNotice(True, True, '   ', False),
             'spaces are an empty exchange');
   CheckFalse(EmptyExchangeEnterNeedsNotice(True, True, 'TOM', False),
              'a partial exchange is the parser''s to judge, not this rule''s');
   CheckFalse(EmptyExchangeEnterNeedsNotice(True, True, ' 5NN FL ', False),
              'a full exchange is not empty');
end;

procedure TEmptyExchangeNoticeTests.Test_AContestThatAcceptsBlankNeverSpeaks;
begin
   BeginTest('Test_AContestThatAcceptsBlankNeverSpeaks');
   CheckFalse(EmptyExchangeEnterNeedsNotice(True, True, '', True),
              'a blank exchange is a loggable one there');
end;

procedure TEmptyExchangeNoticeTests.Test_TheContestAnswersThroughItsClass;

   function SecondEnterSpeaksIn(aContest: ContestType): boolean;
   var
      obj: TContestBase;
   begin
      obj := MakeContestOrNil(aContest, NoStation);
      try
         CheckTrue(obj <> nil, 'the contest has a class');
         Result := EmptyExchangeEnterNeedsNotice(True, True, '',
                                                 ContestAcceptsBlankExchange(obj));
      finally
         obj.Free;
      end;
   end;

begin
   BeginTest('Test_TheContestAnswersThroughItsClass');
   (* CW Open is where NY4I met it, 2026-11-11. *)
   CheckTrue(SecondEnterSpeaksIn(CWOPEN),
             'CW Open: an empty exchange on the second Enter is reported');
   CheckFalse(SecondEnterSpeaksIn(GENERALQSO),
              'General QSO accepts a blank exchange: nothing is reported');
end;

(* ISSUE 595: 'K6?', then 'K6T?', each goes out alone; 'K6TU' is an ordinary
   Enter. *)
procedure TEmptyExchangeNoticeTests.Test_AQuestionMarkSendsTheCallAlone;
begin
   BeginTest('Test_AQuestionMarkSendsTheCallAlone');
   CheckTrue(EnterSendsPartialCallOnly('K6?', True, False), 'K6?');
   CheckTrue(EnterSendsPartialCallOnly('K6T?', True, False), 'then K6T?');
   CheckTrue(EnterSendsPartialCallOnly('?', True, False), 'nothing copied');
   CheckFalse(EnterSendsPartialCallOnly('K6TU', True, False), 'the whole call');
   CheckFalse(EnterSendsPartialCallOnly('K6?', False, False), 'the setting is off');
   CheckFalse(EnterSendsPartialCallOnly('K6?', True, True), 'the exchange has been sent');
end;

(* The operator arrowed back to correct the call and pressed Enter
   (NY4I, 2026-12-10): move on to the exchange, do not complain. *)
procedure TEmptyExchangeNoticeTests.Test_FromTheCallWindowItGoesBackToTheExchange;
begin
   BeginTest('Test_FromTheCallWindowItGoesBackToTheExchange');
   CheckTrue(EmptyExchangeEnterGoesBackToExchange(True, True, False),
             'in the call window the cursor goes to the exchange');
   CheckFalse(EmptyExchangeEnterGoesBackToExchange(True, False, False),
              'in the exchange window the notice stands');
   CheckFalse(EmptyExchangeEnterGoesBackToExchange(True, True, True),
              'leave-cursor-in-call-window keeps the cursor where it is');
   CheckFalse(EmptyExchangeEnterGoesBackToExchange(False, True, False),
              'a first Enter is not this rule''s business');
end;

(* Calls and numbers here are made up. *)
procedure TEmptyExchangeNoticeTests.Test_OnlyTheOldCallsUntouchedPrefillIsStale;
begin
   BeginTest('Test_OnlyTheOldCallsUntouchedPrefillIsStale');
   CheckTrue(ExchangePrefillIsStale('I2XYZ', 'I2XXZ', 'MC12', 'MC12', 'MC34'),
             'corrected call, old prefill still there');
   CheckTrue(ExchangePrefillIsStale('I2XYZ', 'I2XXZ', 'MC12 ', 'MC12', ' '),
             'the new call knows nothing: the old number still goes');
   CheckFalse(ExchangePrefillIsStale('I2XXZ', 'I2XXZ', 'MC12', 'MC12', 'MC12'),
              'the call was not changed');
   CheckFalse(ExchangePrefillIsStale('I2XYZ', 'I2XXZ', 'MC99', 'MC12', 'MC34'),
              'the operator typed or edited the exchange');
   CheckFalse(ExchangePrefillIsStale('I2XYZ', 'I2XXZ', '15', '15', '15'),
              'both calls prefill the same zone');
   (* NY4I, 2026-12-10: the first call was unknown, so its prefill was one
      space; the corrected call's number must appear. *)
   CheckTrue(ExchangePrefillIsStale('I2XYZ', 'I2XXZ', ' ', ' ', 'MC34'),
             'blank because the old call was unknown');
   CheckFalse(ExchangePrefillIsStale('I2XYZ', 'I2XXZ', ' ', ' ', ' '),
              'neither call is known');
   CheckFalse(ExchangePrefillIsStale('I2XYZ', 'I2XXZ', '', 'MC12', 'MC34'),
              'the operator emptied the prefill');
   CheckFalse(ExchangePrefillIsStale('I2XYZ', '', 'MC12', 'MC12', 'MC34'),
              'nothing was sent');
end;

procedure TEmptyExchangeNoticeTests.RunAllTests;
begin
   Test_OnlyTheOldCallsUntouchedPrefillIsStale;
   Test_FromTheCallWindowItGoesBackToTheExchange;
   Test_OnlyASecondEnterSpeaks;
   Test_OnlyAnEmptyExchangeSpeaks;
   Test_AContestThatAcceptsBlankNeverSpeaks;
   Test_TheContestAnswersThroughItsClass;
   Test_AQuestionMarkSendsTheCallAlone;
end;

end.
