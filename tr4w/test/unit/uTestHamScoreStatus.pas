unit uTestHamScoreStatus;
{$I ..\..\src\tr4w.inc}
(*
  WHAT THE HAMSCORE WINDOW SAYS, AND THAT IT SAYS IT IN THE OPERATOR'S LANGUAGE
  (issue 42).

  Each case runs a real upload cycle (THamScoreUploader.DoCycle) into a scripted
  transport: no thread, no network. A "translated" run replaces every SHamScore
  text with itself behind a marker, so a text that is still a literal in the
  code shows no marker, and a decision taken by comparing a shown text comes out
  differently.

  NOT covered here (a screen is needed): the window itself.
*)

interface

uses
   uTR4WTestFramework;

type
   THamScoreStatusTests = class(TTestCase)
   protected
      procedure Test_EachCycleResultInEnglish;
      procedure Test_EachCycleResultTranslated;
      procedure Test_AContestThatForbidsPosting;
      procedure Test_TheWindowLines;
      procedure Test_AWrongSpecifierLosesNoQSO;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   Classes, SysUtils,
   VC,                (* WRTC, CQWWCW *)
   PostUnit,          (* the open contest *)
   uContestRegistry,  (* ContestHandleOf *)
   uAppStrings, uSettingsModel,
   uHttpTransport, uHTTPDownload, uHamScore,
   uTestFakeTransport;

const
   TEST_URL = 'https://hs.example.invalid/postxml/';
   MARKER = '[x] ';

type
   THamScoreCycle = class(THamScoreUploader)
   public
      procedure QueueOne;
      procedure RunCycle;
   end;

   TCycleCase = record
      Failure: THttpFailure;
      Body:    RawByteString;
      Queued:  boolean;    (* is a QSO waiting when the cycle runs? *)
      Kept:    integer;    (* QSOs still waiting afterwards *)
      Status:  string;     (* the English the window shows *)
   end;

const
   CASES: array[0..8] of TCycleCase = (
      (Failure: hfNone; Body: '{"Status":"CFM"}'; Queued: True; Kept: 0;
       Status: 'CFM -- 1 QSO(s) confirmed'),
      (Failure: hfNone; Body: '{"Status":"CFM","Description":"Warning! Exchange error"}';
       Queued: True; Kept: 0;
       Status: 'CFM (warning: Warning! Exchange error) -- 1 QSO(s) confirmed'),
      (Failure: hfNone; Body: '{"Status":"OK"}'; Queued: False; Kept: 0;
       Status: 'OK -- score-only post accepted'),
      (Failure: hfNone; Body: '{"Status":"OK"}'; Queued: True; Kept: 1;
       Status: 'Unexpected response -- 1 QSO(s) retained'),
      (Failure: hfNone; Body: '{"Status":"ResyncLog"}'; Queued: True; Kept: 1;
       Status: 'ResyncLog requested -- use "Re-send Log to HamScore..." in the Tools menu'),
      (Failure: hfNone; Body: '{"Status":"Error","Description":"Bad credentials 100%d"}';
       Queued: True; Kept: 1; Status: 'Server error: Bad credentials 100%d'),
      (Failure: hfNone; Body: '{"Status":"Error"}'; Queued: True; Kept: 1;
       Status: 'Server error: {"Status":"Error"}'),
      (Failure: hfNone; Body: '<html>proxy</html>'; Queued: True; Kept: 1;
       Status: 'Unexpected response -- 1 QSO(s) retained'),
      (Failure: hfCannotConnect; Body: ''; Queued: True; Kept: 1;
       Status: 'Network error -- 1 QSO(s) retained'));

procedure THamScoreCycle.QueueOne;
begin
   Enqueue(TRTCContact.Create(rckInfo, 'id-1', '<contactinfo></contactinfo>'));
end;

procedure THamScoreCycle.RunCycle;
begin
   DoCycle;
end;

function IsHamScoreText(const aName: AnsiString): boolean;
begin
   Result := Pos('uappstrings.shamscore', LowerCase(string(aName))) = 1;
end;

(* SetResourceStrings' iterators. Value is the compiled English; '' changes
  nothing. *)
function MarkText(Name, Value: AnsiString; Hash: Longint; arg: pointer): AnsiString;
begin
   Result := '';
   if IsHamScoreText(Name) then
      begin
      Result := AnsiString(MARKER) + Value;
      end;
end;

(* A translation that asks for one argument more than the program gives. *)
function BreakText(Name, Value: AnsiString; Hash: Longint; arg: pointer): AnsiString;
begin
   Result := '';
   if IsHamScoreText(Name) then
      begin
      Result := Value + ' %9:d';
      end;
end;

function EnglishText(Name, Value: AnsiString; Hash: Longint; arg: pointer): AnsiString;
begin
   Result := '';
   if IsHamScoreText(Name) then
      begin
      Result := Value;
      end;
end;

(* One cycle with one scripted answer: what the window then shows, and how many
  QSOs still wait. aRaised says whether the cycle raised. *)
function RunCase(const aCase: TCycleCase; out aKept, aPosts: integer;
                 out aRaised: boolean): string;
var
   fake:  TFakeHttpTransport;
   cycle: THamScoreCycle;
begin
   aRaised := False;
   fake := TFakeHttpTransport.Create;
   fake.ScriptStatus := 200;
   fake.ScriptBody := aCase.Body;
   fake.ScriptFailure := aCase.Failure;
   SetHttpTransportForTest(fake);
   cycle := THamScoreCycle.Create(TEST_URL, 'W1AW', 'not-a-real-password');
   try
      if aCase.Queued then
         begin
         cycle.QueueOne;
         end;
      try
         cycle.RunCycle;
      except
         on EConvertError do
            begin
            aRaised := True;
            end;
      end;
      Result := cycle.GetLastCycleStatus;
      aKept := cycle.GetPendingCount;
      aPosts := fake.Calls;
   finally
      cycle.Free;
      SetHttpTransportForTest(nil);
      fake.Free;
   end;
end;

procedure THamScoreStatusTests.Test_EachCycleResultInEnglish;
var
   savedContest: TContestHandle;
   i, kept, posts: integer;
   raised: boolean;
begin
   BeginTest('each cycle result: the English status, and which QSOs stay queued');
   savedContest := Contest;
   try
      Contest := ContestHandleOf(CQWWCW);
      for i := Low(CASES) to High(CASES) do
         begin
         CheckEquals(CASES[i].Status, RunCase(CASES[i], kept, posts, raised), CASES[i].Status);
         CheckEquals(CASES[i].Kept, kept, CASES[i].Status + ': QSOs kept');
         CheckEquals(1, posts, CASES[i].Status + ': one post');
         end;
   finally
      Contest := savedContest;
   end;
end;

procedure THamScoreStatusTests.Test_EachCycleResultTranslated;
var
   savedContest: TContestHandle;
   i, kept, posts: integer;
   raised: boolean;
   expected, shown: string;
begin
   BeginTest('each cycle result is translated, and the language decides nothing');
   savedContest := Contest;
   SetResourceStrings(MarkText, nil);
   try
      Contest := ContestHandleOf(CQWWCW);
      for i := Low(CASES) to High(CASES) do
         begin
         shown := RunCase(CASES[i], kept, posts, raised);
         (* The menu item's own name is translated too. *)
         expected := MARKER + UnicodeStringReplace(CASES[i].Status, '"Re-send',
                                                   '"' + MARKER + 'Re-send', []);
         CheckEquals(expected, shown, CASES[i].Status);
         CheckEquals(CASES[i].Kept, kept, CASES[i].Status + ': QSOs kept');
         end;
   finally
      SetResourceStrings(EnglishText, nil);
      Contest := savedContest;
   end;
end;

procedure THamScoreStatusTests.Test_AContestThatForbidsPosting;
var
   savedContest: TContestHandle;
   kept, posts: integer;
   raised: boolean;
begin
   BeginTest('a contest that forbids score posting says so, posts nothing and keeps the queue');
   savedContest := Contest;
   try
      Contest := ContestHandleOf(WRTC);
      CheckEquals('Score posting is not permitted for this contest',
                  RunCase(CASES[0], kept, posts, raised), 'status');
      CheckEquals(0, posts, 'nothing posted');
      CheckEquals(1, kept, 'the QSO still waits');
   finally
      Contest := savedContest;
   end;
end;

procedure THamScoreStatusTests.Test_TheWindowLines;
var
   status:    THamScoreStatus;
   uploader:  THamScoreCycle;
   savedCall: string;
begin
   BeginTest('the window''s lines: not running, a user name, no user name, never run');
   status := HamScoreStatusOf(nil);
   CheckEquals('URL: (uploader not running -- HAMSCORE ENABLE = FALSE or password missing)',
               status.URL, 'not running: URL');
   CheckEquals('User: --', status.User, 'not running: user');
   CheckEquals('Disabled', status.Status, 'not running: status');
   CheckEquals('', status.LastRun, 'not running: last cycle');

   savedCall := string(Settings.My.Call);
   SetResourceStrings(MarkText, nil);
   try
      Settings.My.Call := 'NY4I';
      CheckEquals(MARKER + 'Disabled', HamScoreStatusOf(nil).Status, 'not running, translated');
      uploader := THamScoreCycle.Create(TEST_URL, 'W1AW', 'not-a-real-password');
      try
         status := HamScoreStatusOf(uploader);
         CheckEquals(MARKER + 'URL: ' + TEST_URL, status.URL, 'URL');
         CheckEquals(MARKER + 'User: W1AW', status.User, 'user');
         CheckEquals('0', status.Queue, 'queue');
         CheckEquals(MARKER + 'Not yet run', status.Status, 'status before the first cycle');
         CheckEquals(MARKER + 'Last cycle: never', status.LastRun, 'last cycle');
      finally
         uploader.Free;
      end;
      uploader := THamScoreCycle.Create(TEST_URL, '', 'not-a-real-password');
      try
         CheckEquals(MARKER + 'User: NY4I (default; HAMSCORE USERNAME empty)',
                     HamScoreStatusOf(uploader).User, 'no user name: the station call');
      finally
         uploader.Free;
      end;
   finally
      SetResourceStrings(EnglishText, nil);
      Settings.My.Call := savedCall;
   end;
end;

procedure THamScoreStatusTests.Test_AWrongSpecifierLosesNoQSO;
var
   savedContest: TContestHandle;
   i, kept, posts: integer;
   raised: boolean;
   shown: string;
begin
   BeginTest('a translation with a wrong specifier raises, and the QSOs that must stay queued do');
   savedContest := Contest;
   SetResourceStrings(BreakText, nil);
   try
      Contest := ContestHandleOf(CQWWCW);
      for i := Low(CASES) to High(CASES) do
         begin
         if CASES[i].Kept > 0 then
            begin
            shown := RunCase(CASES[i], kept, posts, raised);
            CheckTrue(raised, CASES[i].Status + ': the wrong specifier raised (' + shown + ')');
            CheckEquals(CASES[i].Kept, kept, CASES[i].Status + ': QSOs kept');
            end;
         end;
   finally
      SetResourceStrings(EnglishText, nil);
      Contest := savedContest;
   end;
end;

procedure THamScoreStatusTests.RunAllTests;
begin
   Test_EachCycleResultInEnglish;
   Test_EachCycleResultTranslated;
   Test_AContestThatForbidsPosting;
   Test_TheWindowLines;
   Test_AWrongSpecifierLosesNoQSO;
end;

end.
