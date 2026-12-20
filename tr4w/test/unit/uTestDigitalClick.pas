unit uTestDigitalClick;
{$I ..\..\src\tr4w.inc}

(*
  A CLICK ON A WORD IN THE DIGITAL WINDOW (issue 460, stage 3): the two pure
  decisions uDigitalClick makes before it writes a field.  The writes
  themselves (PutCallToCallWindow, SetEntryText) are the existing routines and
  are not driven here.
*)

interface

uses
   SysUtils, Classes, uTR4WTestFramework, VC, uDigitalText, uDigitalClick;

type
   TDigitalClickTests = class(TTestCase)
   protected
      procedure Test_ACallIsUpperCasedForTheCallWindow;
      procedure Test_ACallTooLongOrEmptyIsRefused;
      procedure Test_AWordIsAppendedToTheExchange;
      procedure Test_TheOfferedSpaceIsReplaced;
      procedure Test_TheWindowSlot;
      procedure Test_AClickOnARunTakesTheRun;
      procedure Test_ARunReplacesAndAWordAppends;
      procedure Test_ARightClickSendsEnterOnlyWhenAsked;
      procedure Test_CtrlEqualsResendsTheLastMessageOfTheMode;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   LogWind,   (* ActiveMode *)
   LogCW;     (* EndCWCapture, LastMessageForMode *)

(* ISSUE #463: what Ctrl+= resends.  EndCWCapture files the burst under the
  active mode; a Digital message must not touch the CW text and the reverse.
  The capture text is set directly (CWBurstAccum) so nothing is sent. *)
procedure TDigitalClickTests.Test_CtrlEqualsResendsTheLastMessageOfTheMode;
var
   savedMode: ModeType;
   savedCW: Str160;
   savedDigital: Str160;
begin
   BeginTest('Test_CtrlEqualsResendsTheLastMessageOfTheMode');
   savedMode := ActiveMode;
   savedCW := LastCWMessage;
   savedDigital := LastDigitalMessage;
   try
      LastCWMessage := '';
      LastDigitalMessage := '';
      CheckEquals('', string(LastMessageForMode(Digital)), 'nothing sent in Digital: nothing to resend');
      CheckEquals('', string(LastMessageForMode(CW)), 'nothing sent in CW: nothing to resend');

      ActiveMode := Digital;
      CWBurstAccum := '';
      EndCWCapture;
      CheckEquals('', string(LastMessageForMode(Digital)), 'an empty capture records nothing');

      CWBurstAccum := 'CQ TEST W4AFC';
      EndCWCapture;
      CheckEquals('CQ TEST W4AFC', string(LastMessageForMode(Digital)), 'a Digital capture is the Digital text');
      CheckEquals('', string(LastMessageForMode(CW)), 'and leaves the CW text alone');

      ActiveMode := CW;
      CWBurstAccum := 'TU';
      EndCWCapture;
      CheckEquals('TU', string(LastMessageForMode(CW)), 'a CW capture is the CW text');
      CheckEquals('CQ TEST W4AFC', string(LastMessageForMode(Digital)), 'and leaves the Digital text alone');

      CWBurstAccum := '';
      EndCWCapture;
      CheckEquals('TU', string(LastMessageForMode(CW)), 'an empty capture keeps the last text');
   finally
      ActiveMode := savedMode;
      LastCWMessage := savedCW;
      LastDigitalMessage := savedDigital;
      CWBurstAccum := '';
   end;
end;

procedure TDigitalClickTests.Test_ACallIsUpperCasedForTheCallWindow;
var
   call: AnsiString;
begin
   BeginTest('Test_ACallIsUpperCasedForTheCallWindow');
   CheckTrue(DigitalCallForCallWindow('w4afc', call), 'a lower-case call is accepted');
   CheckEquals('W4AFC', string(call), 'and goes in upper-cased');
   CheckTrue(DigitalCallForCallWindow('Dl1abc/P', call), 'a portable call');
   CheckEquals('DL1ABC/P', string(call), 'upper-cased, the slash kept');
end;

procedure TDigitalClickTests.Test_ACallTooLongOrEmptyIsRefused;
var
   call: AnsiString;
begin
   BeginTest('Test_ACallTooLongOrEmptyIsRefused');
   CheckFalse(DigitalCallForCallWindow('', call), 'empty');
   CheckEquals('', string(call), 'empty leaves no call');
   CheckTrue(DigitalCallForCallWindow('VP2E/W4AFC/QR', call), '13 characters fit');
   CheckFalse(DigitalCallForCallWindow('VP2E/W4AFC/QRP', call), '14 do not: never cut');
   CheckEquals('', string(call), 'a refused call leaves no call');
end;

procedure TDigitalClickTests.Test_AWordIsAppendedToTheExchange;
begin
   BeginTest('Test_AWordIsAppendedToTheExchange');
   CheckEquals('599', DigitalExchangeWithWord('', '599'), 'into an empty field');
   CheckEquals('599 FL', DigitalExchangeWithWord('599', 'FL'), 'one space between');
   CheckEquals('599 FL', DigitalExchangeWithWord('599  ', 'FL'), 'trailing blanks collapse to one');
   CheckEquals('599', DigitalExchangeWithWord('599', ''), 'an empty word changes nothing');
end;

procedure TDigitalClickTests.Test_TheOfferedSpaceIsReplaced;
begin
   BeginTest('Test_TheOfferedSpaceIsReplaced');
   CheckEquals('599', DigitalExchangeWithWord(' ', '599'),
               'the single-space keying state is a blank field');
end;

(* The Digital window's slot: after the rotator, inside the managed range, its
  menu id the Windows-menu rule (10199 + ordinal), its saved-position key. *)
procedure TDigitalClickTests.Test_TheWindowSlot;
begin
   BeginTest('Test_TheWindowSlot');
   CheckTrue(Succ(tw_ROTATORWINDOW_INDEX) = tw_DIGITALWINDOW_INDEX, 'after the rotator');
   CheckEquals(10199 + Ord(tw_DIGITALWINDOW_INDEX), menu_windows_digital, 'menu id');
   CheckEquals('Digital', WindowNames[tw_DIGITALWINDOW_INDEX], 'saved-position key');
   CheckTrue(tw_DIGITALWINDOW_INDEX <= LastManagedWindow, 'restored and saved');
end;

(* Issue 460: a plain click on a word of a highlighted run takes the run; a
  call click and the extend modifier are unchanged. *)
procedure TDigitalClickTests.Test_AClickOnARunTakesTheRun;
var
   wrd:  TDigitalToken;
   call: TDigitalToken;
begin
   BeginTest('Test_AClickOnARunTakesTheRun');
   wrd  := TDigitalToken.Create('GA', dtkWord, False);
   call := TDigitalToken.Create('W4AFC', dtkCall, False);
   try
      CheckTrue(DigitalClickTakesRun(wrd, '2I GA', False), 'a word in a run');
      CheckFalse(DigitalClickTakesRun(wrd, '', False), 'a word in no run');
      CheckFalse(DigitalClickTakesRun(wrd, '2I GA', True), 'Ctrl takes the one word');
      CheckFalse(DigitalClickTakesRun(call, '2I GA', False), 'a call is never a run');
      CheckFalse(DigitalClickTakesRun(nil, '2I GA', False), 'no token');
      CheckEquals('2I GA', DigitalExchangeAfterClick(' ', '2I GA', True),
                  'the run into the offered-space field, whole');
   finally
      wrd.Free;
      call.Free;
   end;
end;

(* 2026-12-13, NY4I's bench: a station sent its exchange twice, both boxes
  were clicked, and the field read `2I GA 2I GA`.  A run is a complete
  exchange and REPLACES the field; a single word still appends, so an
  exchange can be built from poorly copied pieces. *)
procedure TDigitalClickTests.Test_ARunReplacesAndAWordAppends;
begin
   BeginTest('Test_ARunReplacesAndAWordAppends');
   CheckEquals('2I GA', DigitalExchangeAfterClick('2I GA', '2I GA', True),
               'the same run clicked twice is not doubled');
   CheckEquals('2I GA', DigitalExchangeAfterClick('W4AFC 3A NFL', '2I GA', True),
               'a run replaces whatever the field held');
   CheckEquals('2I', DigitalExchangeAfterClick('', '2I', False),
               'a word into an empty field');
   CheckEquals('2I xbfbdb GA', DigitalExchangeAfterClick('2I xbfbdb', 'GA', False),
               'a word (no run, or Ctrl+click) appends');
   CheckEquals('2I GA GA', DigitalExchangeAfterClick('2I GA', 'GA', False),
               'a word appends even when it repeats: the operator chose it');
end;

(* DIGITAL RIGHT CLICK SENDS ENTER: only with the option on and neither Shift
  nor Ctrl held; either modifier always opens the menu. *)
procedure TDigitalClickTests.Test_ARightClickSendsEnterOnlyWhenAsked;
begin
   BeginTest('Test_ARightClickSendsEnterOnlyWhenAsked');
   CheckTrue(DigitalRightClickSendsEnter(True, []), 'option on, plain right-click');
   CheckFalse(DigitalRightClickSendsEnter(False, []), 'option off: the menu');
   CheckFalse(DigitalRightClickSendsEnter(True, [ssShift]), 'Shift opens the menu');
   CheckFalse(DigitalRightClickSendsEnter(True, [ssCtrl]), 'Ctrl opens the menu');
   CheckTrue(DigitalRightClickSendsEnter(True, [ssRight]), 'the button itself is no modifier');
end;

procedure TDigitalClickTests.RunAllTests;
begin
   Test_ACallIsUpperCasedForTheCallWindow;
   Test_ACallTooLongOrEmptyIsRefused;
   Test_AWordIsAppendedToTheExchange;
   Test_TheOfferedSpaceIsReplaced;
   Test_TheWindowSlot;
   Test_AClickOnARunTakesTheRun;
   Test_ARunReplacesAndAWordAppends;
   Test_ARightClickSendsEnterOnlyWhenAsked;
   Test_CtrlEqualsResendsTheLastMessageOfTheMode;
end;

end.
