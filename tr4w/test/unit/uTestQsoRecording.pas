unit uTestQsoRecording;
{$I ..\..\src\tr4w.inc}
(*
  WHERE IS THE RECORDING OF THIS QSO (issue 575): the question TR4W puts to
  qsorder, and what each answer comes to.

  NO NETWORK AND NO QSORDER. The request goes through the shared HTTP layer to a
  scripted TFakeHttpTransport. The one that matters most is the file name: it
  comes from outside and is handed to the operating system to open, so anything
  that is not an MP3 that exists must never read as playable.
*)

interface

uses
   SysUtils, uTR4WTestFramework;

type
   TQsoRecordingTests = class(TTestCase)
   protected
      procedure Test_TheQuestionIsEncoded;
      procedure Test_ASavedRecordingIsPlayable;
      procedure Test_OnlyAnMp3ThatExistsIsPlayable;
      procedure Test_TheShortOneIsForPlayQso;
      procedure Test_EveryOtherStateSaysWhy;
      procedure Test_AnAnswerToSomethingElseIsNotPlayable;
      procedure Test_TheRequestIsAReadOnlyGet;
      procedure Test_NoQsorderAndASlowOneAreToldApart;
      procedure Test_WhatAMenuIsTold;
      procedure Test_ASlowQsorderIsAskedOnce;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SyncObjs, uFileText, uHttpTransport, uHTTPDownload, uQsoRecording, uTestFakeTransport;

const
   QSO_ID   = '{1C2D}';
   QSO_TIME = 1798303712;

function TempMp3: string;
begin
   Result := CombinePath(TempDirectory, 'tr4w-test-recording.mp3');
end;

(* A path as it stands inside a JSON string. *)
function JsonPath(const aPath: string): string;
begin
   Result := UnicodeStringReplace(aPath, '\', '\\', [rfReplaceAll]);
end;

procedure WriteTempMp3;
begin
   WriteAllTextUTF8(TempMp3, 'not audio');
end;

(* The state one answer body comes to. *)
function StateOf(const aBody: string; out aText: string): TRecordingState;
var
   answer: TRecordingAnswer;
begin
   answer := TRecordingAnswer.Create;
   try
      answer.Callsign := 'W1AW';
      ReadRecordingAnswer(aBody, answer);
      Result := answer.State;
      aText  := RecordingAnswerText(answer);
   finally
      answer.Free;
   end;
end;

procedure TQsoRecordingTests.Test_TheQuestionIsEncoded;
begin
   BeginTest('the ID and the call are percent-encoded, the time is Unix seconds');
   CheckEquals('http://127.0.0.1:8873/api/qso?id=%7B1C2D%7D&time=1798303712&call=W1AW%2F9',
               RecordingLookupUrl(8873, QSO_ID, 'W1AW/9', QSO_TIME), 'the URL');
end;

procedure TQsoRecordingTests.Test_ASavedRecordingIsPlayable;
var
   text: string;
begin
   BeginTest('a saved recording that exists is playable, and a silent one says so');
   WriteTempMp3;
   try
      CheckTrue(StateOf('{"state":"saved","file":"' + JsonPath(TempMp3)
                        + '","silent":false}', text) = rsSaved, 'saved');
      CheckEquals('', text, 'nothing to say');
      CheckTrue(StateOf('{"state":"saved","file":"' + JsonPath(TempMp3)
                        + '","silent":true}', text) = rsSaved, 'saved and silent');
      CheckTrue(text <> '', 'a silent one is announced');
   finally
      DeleteFileIfExists(TempMp3);
   end;
end;

procedure TQsoRecordingTests.Test_OnlyAnMp3ThatExistsIsPlayable;
var
   text: string;
begin
   BeginTest('a file that is not an MP3, or is not there, is never playable');
   DeleteFileIfExists(TempMp3);
   CheckTrue(StateOf('{"state":"saved","file":"' + JsonPath(TempMp3) + '"}', text)
             = rsMissing, 'an MP3 that is not there');
   CheckTrue(StateOf('{"state":"saved","file":"' + JsonPath(ParamStr(0)) + '"}', text)
             = rsUnusable, 'a program that is there');
   CheckTrue(StateOf('{"state":"saved"}', text) = rsUnusable, 'no file named');
end;

procedure TQsoRecordingTests.Test_TheShortOneIsForPlayQso;
var
   shortMp3: string;

   function FileFor(const aShort: string; const aKind: TRecordingKind): string;
   var
      answer: TRecordingAnswer;
   begin
      answer := TRecordingAnswer.Create;
      try
         ReadRecordingAnswer('{"state":"saved","file":"' + JsonPath(TempMp3) + '"'
                             + aShort + '}', answer);
         CheckTrue(answer.State = rsSaved, 'saved, whatever the short one is');
         Result := RecordingFileToPlay(answer, aKind);
      finally
         answer.Free;
      end;
   end;

begin
   BeginTest('Play QSO plays the one without dead air when there is one, else all of it');
   shortMp3 := CombinePath(TempDirectory, 'tr4w-test-recording-short.mp3');
   DeleteFileIfExists(shortMp3);
   WriteTempMp3;
   try
      CheckEquals(TempMp3, FileFor('', rckQso), 'no short one');
      CheckEquals(TempMp3, FileFor(',"short":"' + JsonPath(shortMp3) + '"', rckQso), 'not written yet');
      CheckEquals(TempMp3, FileFor(',"short":"' + JsonPath(ParamStr(0)) + '"', rckQso), 'not an MP3');
      WriteAllTextUTF8(shortMp3, 'not audio');
      CheckEquals(shortMp3, FileFor(',"short":"' + JsonPath(shortMp3) + '"', rckQso), 'the short one');
      CheckEquals(TempMp3, FileFor(',"short":"' + JsonPath(shortMp3) + '"', rckOriginal), 'all of it');
   finally
      DeleteFileIfExists(shortMp3);
      DeleteFileIfExists(TempMp3);
   end;
end;

procedure TQsoRecordingTests.Test_EveryOtherStateSaysWhy;
var
   text: string;
begin
   BeginTest('each state without a recording has its own sentence');
   CheckTrue(StateOf('{"state":"waiting"}', text) = rsWaiting, 'waiting');
   CheckTrue(Pos('W1AW', text) > 0, 'names the call: ' + text);
   CheckTrue(StateOf('{"state":"missing","file":"C:\\a.mp3"}', text) = rsMissing, 'missing');
   CheckTrue(Pos('W1AW', text) > 0, 'names the call: ' + text);
   CheckTrue(StateOf('{"state":"unknown"}', text) = rsUnknown, 'unknown');
   CheckTrue(Pos('W1AW', text) > 0, 'names the call: ' + text);
   CheckTrue(StateOf('{"state":"failed","reason":"disk full"}', text) = rsNotSaved, 'failed');
   CheckTrue(Pos('disk full', text) > 0, 'gives the reason: ' + text);
   CheckTrue(StateOf('{"state":"ignored"}', text) = rsNotSaved, 'ignored, no reason');
   CheckTrue(Pos(':', text) = 0, 'no empty reason: ' + text);
end;

procedure TQsoRecordingTests.Test_AnAnswerToSomethingElseIsNotPlayable;
var
   text: string;
begin
   BeginTest('a page, an array, an empty answer or a new state is a bad answer');
   CheckTrue(StateOf('<html></html>', text) = rsBadAnswer, 'a page');
   CheckTrue(StateOf('[1,2]', text) = rsBadAnswer, 'an array');
   CheckTrue(StateOf('', text) = rsBadAnswer, 'nothing');
   CheckTrue(StateOf('{"state":"uploading"}', text) = rsBadAnswer, 'a state not known here');
end;

procedure TQsoRecordingTests.Test_TheRequestIsAReadOnlyGet;
var
   fake:   TFakeHttpTransport;
   answer: TRecordingAnswer;
begin
   BeginTest('one GET, no credentials; a status other than 200 is a bad answer');
   fake := TFakeHttpTransport.Create;
   SetHttpTransportForTest(fake);
   try
      fake.ScriptStatus := 404;
      answer := AskForRecording(8873, QSO_ID, 'W1AW', QSO_TIME);
      try
         CheckTrue(answer.State = rsBadAnswer, '404');
         CheckEquals(8873, answer.Port, 'the port asked');
      finally
         answer.Free;
      end;
      CheckEquals(1, fake.Calls, 'one request');
      CheckEquals('GET', fake.Last.Method, 'method');
      CheckEquals('', fake.Last.BearerToken, 'no token');
      CheckEquals('', fake.Last.Username, 'no user');
   finally
      SetHttpTransportForTest(nil);
      fake.Free;
   end;
end;

procedure TQsoRecordingTests.Test_NoQsorderAndASlowOneAreToldApart;
var
   fake:   TFakeHttpTransport;

   function StateFor(const aFailure: THttpFailure): TRecordingState;
   var
      answer: TRecordingAnswer;
   begin
      fake.ScriptFailure := aFailure;
      answer := AskForRecording(8873, QSO_ID, 'W1AW', QSO_TIME);
      try
         Result := answer.State;
      finally
         answer.Free;
      end;
   end;

begin
   BeginTest('a refused connection is "not running", a silent one is "too long"');
   fake := TFakeHttpTransport.Create;
   SetHttpTransportForTest(fake);
   try
      CheckTrue(StateFor(hfCannotConnect) = rsNoAnswer, 'refused');
      CheckTrue(StateFor(hfConnectTimedOut) = rsNoAnswer, 'no connection in time');
      CheckTrue(StateFor(hfIOTimedOut) = rsTimedOut, 'no answer in time');
   finally
      SetHttpTransportForTest(nil);
      fake.Free;
   end;
end;

var
   (* The stand-in for qsorder: it holds each question until GAnswer is set. *)
   GAnswer: TEvent = nil;
   GAsked:  longint = 0;
   GState:  TRecordingState;
   GShort:  string;

function HeldAnswer(const aPort: integer; const aId, aCallsign: string;
                    const aUnixUTC: Int64): TRecordingAnswer;
begin
   InterlockedIncrement(GAsked);
   GAnswer.WaitFor(10000);
   Result := TRecordingAnswer.Create;
   Result.State         := GState;
   Result.ShortFileName := GShort;
end;

procedure TQsoRecordingTests.Test_WhatAMenuIsTold;

   function Told(const aState: TRecordingState; const aShort: string): TShortRecording;
   var
      known: TShortRecordings;
   begin
      GState := aState;
      GShort := aShort;
      known := TShortRecordings.Create(HeldAnswer);
      try
         Result := known.Look(8873, QSO_ID, 'W1AW', QSO_TIME, 5000);
      finally
         known.Free;
      end;
   end;

var
   known: TShortRecordings;
begin
   BeginTest('Test_WhatAMenuIsTold');
   GAnswer := TEvent.Create(nil, True, True, '');
   try
      CheckTrue(Told(rsSaved, 'short.mp3') = srExists, 'saved, with a short version');
      CheckTrue(Told(rsSaved, '') = srNone, 'saved, without one');
      CheckTrue(Told(rsUnknown, '') = srNone, 'qsorder knows of no recording');
      CheckTrue(Told(rsNoAnswer, '') = srNone, 'no qsorder');
      CheckTrue(Told(rsTimedOut, '') = srNotKnown, 'too slow is not a no');

      GState := rsSaved;
      GShort := '';
      GAsked := 0;
      known := TShortRecordings.Create(HeldAnswer);
      try
         CheckTrue(known.Look(8873, QSO_ID, 'W1AW', QSO_TIME, 5000) = srNone, 'not made yet');
         GShort := 'short.mp3';
         CheckTrue(known.Look(8873, QSO_ID, 'W1AW', QSO_TIME, 5000) = srExists,
                   'made since: a "none" is asked again');
         CheckTrue(known.Look(8873, QSO_ID, 'W1AW', QSO_TIME, 5000) = srExists, 'and stays');
         CheckEquals(2, GAsked, 'a short version that exists is not asked about again');
      finally
         known.Free;
      end;
   finally
      FreeAndNil(GAnswer);
   end;
end;

(* Elapsed time and the number of questions, not the limits handed to HTTP:
  opening menus against a qsorder that does not answer (issue 575). *)
procedure TQsoRecordingTests.Test_ASlowQsorderIsAskedOnce;
var
   known:   TShortRecordings;
   i:       integer;
   started: QWord;
begin
   BeginTest('Test_ASlowQsorderIsAskedOnce');
   GAnswer := TEvent.Create(nil, True, False, '');
   GState  := rsSaved;
   GShort  := 'short.mp3';
   GAsked  := 0;
   known   := TShortRecordings.Create(HeldAnswer);
   try
      started := GetTickCount64;
      CheckTrue(known.Look(8873, QSO_ID, 'W1AW', QSO_TIME, 50) = srNotKnown,
                'the first menu is not told "none"');
      for i := 1 to 10 do
         begin
         CheckTrue(known.Look(8873, QSO_ID, 'W1AW', QSO_TIME, 0) = srNotKnown, 'opened again');
         CheckTrue(known.Look(8873, '{OTHER}', 'K1ABC', QSO_TIME, 5000) = srNotKnown,
                   'another QSO does not wait for this one');
         end;
      CheckTrue(GetTickCount64 - started < 3000, 'no menu waited for the answer');
      CheckEquals(1, GAsked, 'twenty-one menus, one question');

      GAnswer.SetEvent;
      CheckTrue(known.Look(8873, QSO_ID, 'W1AW', QSO_TIME, 5000) = srExists,
                'the late answer is kept');
      CheckEquals(1, GAsked, 'and nothing was asked again for it');
      CheckTrue(known.Look(8873, '{OTHER}', 'K1ABC', QSO_TIME, 5000) = srExists,
                'the other QSO has its turn');
      CheckEquals(2, GAsked, 'with a question of its own');
   finally
      GAnswer.SetEvent;
      known.Free;
      (* Every question was answered above, so no thread still waits on it. *)
      FreeAndNil(GAnswer);
   end;
end;

procedure TQsoRecordingTests.RunAllTests;
begin
   Test_TheQuestionIsEncoded;
   Test_ASavedRecordingIsPlayable;
   Test_OnlyAnMp3ThatExistsIsPlayable;
   Test_TheShortOneIsForPlayQso;
   Test_EveryOtherStateSaysWhy;
   Test_AnAnswerToSomethingElseIsNotPlayable;
   Test_TheRequestIsAReadOnlyGet;
   Test_NoQsorderAndASlowOneAreToldApart;
   Test_WhatAMenuIsTold;
   Test_ASlowQsorderIsAskedOnce;
end;

end.
