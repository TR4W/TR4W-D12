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
      procedure Test_AMenuDoesNotLeaveALongRequestBehind;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uFileText, uHttpTransport, uHTTPDownload, uQsoRecording, uTestFakeTransport;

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

procedure TQsoRecordingTests.Test_AMenuDoesNotLeaveALongRequestBehind;
var
   fake: TFakeHttpTransport;
begin
   BeginTest('the question a menu asks is given up after a second, the question to play is not');
   fake := TFakeHttpTransport.Create;
   SetHttpTransportForTest(fake);
   try
      fake.ScriptStatus := 404;
      CheckFalse(ShortRecordingExists(8873, QSO_ID, 'W1AW', QSO_TIME, 5000), 'a 404 has none');
      CheckEquals(1, fake.Calls, 'one request');
      CheckTrue(fake.Last.ConnectMs <= 1000, 'menu: connect');
      CheckTrue(fake.Last.IOMs <= 1000, 'menu: answer');
      AskForRecording(8873, QSO_ID, 'W1AW', QSO_TIME).Free;
      CheckTrue(fake.Last.IOMs > 1000, 'play: a search of old recordings takes long');
   finally
      SetHttpTransportForTest(nil);
      fake.Free;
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
   Test_AMenuDoesNotLeaveALongRequestBehind;
end;

end.
