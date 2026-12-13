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
   SysUtils, uTR4WTestFramework, VC, uDigitalText, uDigitalClick;

type
   TDigitalClickTests = class(TTestCase)
   protected
      procedure Test_ACallIsUpperCasedForTheCallWindow;
      procedure Test_ACallTooLongOrEmptyIsRefused;
      procedure Test_AWordIsAppendedToTheExchange;
      procedure Test_TheOfferedSpaceIsReplaced;
      procedure Test_TheWindowSlot;
      procedure Test_AClickOnARunTakesTheRun;
   public
      procedure RunAllTests; override;
   end;

implementation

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
      CheckEquals('2I GA', DigitalExchangeWithWord(' ', '2I GA'),
                  'the run into the offered-space field, whole');
      CheckEquals('W4AFC 2I GA', DigitalExchangeWithWord('W4AFC', '2I GA'),
                  'appended by the word rule');
   finally
      wrd.Free;
      call.Free;
   end;
end;

procedure TDigitalClickTests.RunAllTests;
begin
   Test_ACallIsUpperCasedForTheCallWindow;
   Test_ACallTooLongOrEmptyIsRefused;
   Test_AWordIsAppendedToTheExchange;
   Test_TheOfferedSpaceIsReplaced;
   Test_TheWindowSlot;
   Test_AClickOnARunTakesTheRun;
end;

end.
