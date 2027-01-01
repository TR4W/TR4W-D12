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
(* ISSUE 460, STAGE 5: the fldigi engine and its link state, with no fldigi.

  uFldigiLink is pure and is tested directly.  TFldigiEngine is tested with a
  FAKE TRANSPORT (a TFldigiTransport that answers canned XML-RPC replies and
  records the method of each request) and a CLOCK the test advances, so no
  socket opens and no 2-second probe is waited for.

  THE ENGINE'S NOTES (status, log, completion) reach the main thread through
  FldigiPostHook.  Here the hook does NOTHING, so a note stays queued until the
  test thread -- standing in for the main thread -- calls DrainNotes.  That is
  how "the engine never touches the UI thread" is pinned: the status, log and
  completion hooks run only inside the test thread's own DrainNotes, and the
  test records the thread id each one ran on.

  The test thread waits for the worker with a bounded loop (5 s, 5 ms steps);
  a hang is a failure, not a stuck run. *)
unit uTestFldigiEngine;
{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TFldigiLinkTests = class(TTestCase)
   protected
      procedure Test_ThreeMissesTakeTheLinkDown;
      procedure Test_AGoodCallRecovers;
      procedure Test_TheTransmissionFollowsTheTrxState;
      procedure Test_AnRxBeforeTheStartIsNotTheEnd;
      procedure Test_TheFirstTryWaitsLessThanTheRetry;
      procedure Test_ProbeIsDueEveryTwoSeconds;
   public
      procedure RunAllTests; override;
   end;

   TFldigiEngineTests = class(TTestCase)
   protected
      procedure Test_TheMessageTextIsEscapedAndEndsWithCaretR;
      procedure Test_EndMessageCommitsOneMessageAndItCompletesOnce;
      procedure Test_TheCallAndTheExchangeAreOneTransmission;
      procedure Test_TwoKeypressesAreTwoTransmissions;
      procedure Test_AbortSendsAbortDropsTheQueueAndFiresNoCompletion;
      procedure Test_TheEngineNeverTouchesPTT;
      procedure Test_ThreeFailedProbesTakeTheLinkDownAndItRecovers;
      procedure Test_ADownLinkRefusesAMessage;
      procedure Test_DestroyJoinsTheWorkerIdleAndMidTransmission;
      procedure Test_TheSelectorFreesTheFldigiEngineItMade;
      procedure Test_ReceivedChunksArriveInOrderWithBytesIntact;
      procedure Test_TheTxEchoIsTagged;
      procedure Test_EmptyRepliesRaiseNothingAndLogNothing;
      procedure Test_APollIsNotLoggedAndADownLinkBacksOff;
      procedure Test_NoTextEventsAfterTheEngineIsFreed;
      procedure Test_TheSlotBindsTheTextHandlerToTheActiveEngineOnly;
      procedure Test_TextIsPolledWhileAMessageIsSent;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   Classes, SysUtils,
   uFldigiXmlRpc,
   uFldigiLink,
   uFldigiEngine,
   uDigitalEngine,
   uAppStrings,
   LogRadio,       (* ActiveRadioPtr *)
   VC;             (* PTT_ON / PTT_OFF *)

(* ---- the pure link ------------------------------------------------------- *)

var
   TestClockMs: Int64 = 0;

function TestClock: Int64;
begin
   Result := TestClockMs;
end;

procedure TFldigiLinkTests.Test_ThreeMissesTakeTheLinkDown;
var
   link: TFldigiLink;
begin
   BeginTest('LINK: 3 failed calls in a row take it Down, once');
   TestClockMs := 0;
   link := TFldigiLink.Create(TestClock, FLDIGI_LINK_MISS_LIMIT);
   try
      CheckTrue(link.State = flsUp, 'up at the start');
      CheckTrue(link.NoteCall(False) = flcNone, 'miss 1');
      CheckTrue(link.NoteCall(False) = flcNone, 'miss 2');
      CheckTrue(link.State = flsUp, 'still up after 2');
      CheckTrue(link.NoteCall(False) = flcWentDown, 'miss 3 is the change');
      CheckTrue(link.State = flsDown, 'down');
      CheckTrue(link.NoteCall(False) = flcNone, 'miss 4 is not a second change');
      CheckEquals(4, link.Misses, 'the misses are counted');
   finally
      link.Free;
   end;
end;

procedure TFldigiLinkTests.Test_AGoodCallRecovers;
var
   link: TFldigiLink;
begin
   BeginTest('LINK: a good call resets the count and recovers a Down link');
   link := TFldigiLink.Create(TestClock, FLDIGI_LINK_MISS_LIMIT);
   try
      link.NoteCall(False);
      link.NoteCall(False);
      CheckTrue(link.NoteCall(True) = flcNone, 'a good call while up is no change');
      CheckEquals(0, link.Misses, 'and resets the count');
      link.NoteCall(False);
      link.NoteCall(False);
      link.NoteCall(False);
      CheckTrue(link.State = flsDown, 'down again');
      CheckTrue(link.NoteCall(True) = flcRecovered, 'recovered');
      CheckTrue(link.State = flsUp, 'up');
   finally
      link.Free;
   end;
end;

procedure TFldigiLinkTests.Test_TheTransmissionFollowsTheTrxState;
var
   link: TFldigiLink;
begin
   BeginTest('LINK: Starting -> TX began -> RX ended');
   TestClockMs := 0;
   link := TFldigiLink.Create(TestClock, FLDIGI_LINK_MISS_LIMIT);
   try
      CheckTrue(link.TxPhase = ftpIdle, 'idle');
      link.BeginTx;
      CheckTrue(link.TxPhase = ftpStarting, 'starting');
      CheckTrue(link.NoteTrxState(ftsTX) = fteBegan, 'TX began');
      CheckTrue(link.NoteTrxState(ftsOther) = fteNone, 'OTHER changes nothing');
      CheckTrue(link.NoteTrxState(ftsTX) = fteNone, 'TX again changes nothing');
      CheckTrue(link.NoteTrxState(ftsRX) = fteEnded, 'RX ended it');
      CheckTrue(link.TxPhase = ftpFinishing, 'finishing');
      link.EndTx;
      CheckTrue(link.TxPhase = ftpIdle, 'idle again');
   finally
      link.Free;
   end;
end;

procedure TFldigiLinkTests.Test_AnRxBeforeTheStartIsNotTheEnd;
var
   link: TFldigiLink;
begin
   BeginTest('LINK: RX while Starting waits; only the timeout says it never began');
   TestClockMs := 1000;
   link := TFldigiLink.Create(TestClock, FLDIGI_LINK_MISS_LIMIT);
   try
      link.BeginTx;
      TestClockMs := TestClockMs + 100;
      CheckTrue(link.NoteTrxState(ftsRX) = fteNone, 'an early RX is not an end');
      CheckTrue(link.TxPhase = ftpStarting, 'still starting');
      TestClockMs := TestClockMs + FLDIGI_TX_START_TIMEOUT_MS;
      CheckTrue(link.NoteTrxState(ftsRX) = fteNeverStarted, 'after the timeout it never began');
      CheckTrue(link.TxPhase = ftpIdle, 'idle');
   finally
      link.Free;
   end;
end;

procedure TFldigiLinkTests.Test_TheFirstTryWaitsLessThanTheRetry;
var
   link: TFldigiLink;
begin
   BeginTest('LINK: the first main.tx waits FIRST_TRY ms, the retry the full timeout');
   TestClockMs := 1000;
   link := TFldigiLink.Create(TestClock, FLDIGI_LINK_MISS_LIMIT);
   try
      link.BeginTx(FLDIGI_TX_FIRST_TRY_MS);
      TestClockMs := TestClockMs + FLDIGI_TX_FIRST_TRY_MS - 1;
      CheckTrue(link.NoteTrxState(ftsRX) = fteNone, 'just under the first wait');
      TestClockMs := TestClockMs + 1;
      CheckTrue(link.NoteTrxState(ftsRX) = fteNeverStarted, 'at the first wait');
      link.BeginTx;
      TestClockMs := TestClockMs + FLDIGI_TX_FIRST_TRY_MS + 1;
      CheckTrue(link.NoteTrxState(ftsRX) = fteNone, 'the retry is still waiting');
      TestClockMs := TestClockMs + FLDIGI_TX_START_TIMEOUT_MS;
      CheckTrue(link.NoteTrxState(ftsRX) = fteNeverStarted, 'the retry gives up at the full timeout');
   finally
      link.Free;
   end;
end;

procedure TFldigiLinkTests.Test_ProbeIsDueEveryTwoSeconds;
var
   link: TFldigiLink;
begin
   BeginTest('LINK: a probe is due at once, then every 2 s');
   TestClockMs := 5000;
   link := TFldigiLink.Create(TestClock, FLDIGI_LINK_MISS_LIMIT);
   try
      CheckTrue(link.ProbeDue, 'due at the start');
      link.NoteProbe;
      CheckFalse(link.ProbeDue, 'not due right after');
      TestClockMs := TestClockMs + FLDIGI_PROBE_INTERVAL_MS - 1;
      CheckFalse(link.ProbeDue, 'not due at 1999 ms');
      TestClockMs := TestClockMs + 1;
      CheckTrue(link.ProbeDue, 'due at 2000 ms');
   finally
      link.Free;
   end;
end;

procedure TFldigiLinkTests.RunAllTests;
begin
   Test_ThreeMissesTakeTheLinkDown;
   Test_AGoodCallRecovers;
   Test_TheTransmissionFollowsTheTrxState;
   Test_AnRxBeforeTheStartIsNotTheEnd;
   Test_TheFirstTryWaitsLessThanTheRetry;
   Test_ProbeIsDueEveryTwoSeconds;
end;

(* ---- the engine, over a fake transport ----------------------------------- *)

type
   (* Answers like fldigi.  main.tx starts a transmission that reports TX for
     TxPolls get_trx_state calls and then RX.  All state is under FLock: the
     worker calls Handle, the test thread reads. *)
   TFakeFldigi = class
   private
      FLock: TRTLCriticalSection;
      FMethods: TStringList;
      FBodies: TStringList;
      FInTx: boolean;
      FPollsLeft: integer;
      (* Canned rx.get_data / tx.get_data answers, one per call, as the base64
        TEXT of the bytes; an empty list answers an empty bytestring. *)
      FRxReplies: TStringList;
      FTxReplies: TStringList;
      function NextData(aReplies: TStringList): string;
   public
      TxPolls: integer;
      Fail: boolean;
      constructor Create;
      destructor Destroy; override;
      procedure AddRx(const aBytes: RawByteString);
      procedure AddTx(const aBytes: RawByteString);
      function Handle(const aRequest: RawByteString;
                      out aResponse: RawByteString; out aError: string): boolean;
      function CountOf(const aMethod: string): integer;
      function Total: integer;
      function IndexOfBodyHolding(const aText: string): integer;
      function MethodAt(aIndex: integer): string;
      function FirstIndexOf(const aMethod: string): integer;
   end;

function Reply(const aValueXml: string): RawByteString;
var
   body: RawByteString;
begin
   body := UTF8Encode('<?xml version="1.0"?><methodResponse><params><param>' +
                      aValueXml + '</param></params></methodResponse>');
   Result := UTF8Encode('HTTP/1.1 200 OK' + #13#10 + 'Content-Type: text/xml' + #13#10 +
                        'Content-length: ' + IntToStr(Length(body)) + #13#10 + #13#10) + body;
end;

constructor TFakeFldigi.Create;
begin
   inherited Create;
   InitCriticalSection(FLock);
   FMethods := TStringList.Create;
   FBodies := TStringList.Create;
   FRxReplies := TStringList.Create;
   FTxReplies := TStringList.Create;
   TxPolls := 2;
end;

procedure TFakeFldigi.AddRx(const aBytes: RawByteString);
begin
   EnterCriticalSection(FLock);
   try
      FRxReplies.Add(AnsiString(FldigiBase64Encode(aBytes)));
   finally
      LeaveCriticalSection(FLock);
   end;
end;

procedure TFakeFldigi.AddTx(const aBytes: RawByteString);
begin
   EnterCriticalSection(FLock);
   try
      FTxReplies.Add(AnsiString(FldigiBase64Encode(aBytes)));
   finally
      LeaveCriticalSection(FLock);
   end;
end;

(* Under FLock.  The first canned answer, consumed; the empty bytestring when
  none is left. *)
function TFakeFldigi.NextData(aReplies: TStringList): string;
begin
   Result := '';
   if aReplies.Count > 0 then
      begin
      Result := string(aReplies[0]);
      aReplies.Delete(0);
      end;
   Result := '<value><base64>' + Result + '</base64></value>';
end;

destructor TFakeFldigi.Destroy;
begin
   FTxReplies.Free;
   FRxReplies.Free;
   FBodies.Free;
   FMethods.Free;
   DoneCriticalSection(FLock);
   inherited Destroy;
end;

function TFakeFldigi.Handle(const aRequest: RawByteString;
                            out aResponse: RawByteString; out aError: string): boolean;
var
   text, method: string;
   startAt, endAt: integer;
begin
   text := string(aRequest);
   startAt := Pos('<methodName>', text);
   endAt := Pos('</methodName>', text);
   method := '';
   if (startAt > 0) and (endAt > startAt) then
      begin
      method := Copy(text, startAt + Length('<methodName>'), endAt - startAt - Length('<methodName>'));
      end;
   aError := '';
   EnterCriticalSection(FLock);
   try
      FMethods.Add(AnsiString(method));
      FBodies.Add(AnsiString(text));
      if Fail then
         begin
         aResponse := '';
         aError := 'fake: fldigi is not there';
         Result := False;
         Exit;
         end;
      Result := True;
      if method = FLDIGI_METHOD_MAIN_TX then
         begin
         FInTx := True;
         FPollsLeft := TxPolls;
         aResponse := Reply('<value><nil/></value>');
         end
      else if method = FLDIGI_METHOD_MAIN_ABORT then
         begin
         FInTx := False;
         aResponse := Reply('<value><nil/></value>');
         end
      else if method = FLDIGI_METHOD_GET_TRX_STATE then
         begin
         if FInTx and (FPollsLeft > 0) then
            begin
            Dec(FPollsLeft);
            aResponse := Reply('<value><string>TX</string></value>');
            end
         else
            begin
            FInTx := False;
            aResponse := Reply('<value><string>RX</string></value>');
            end;
         end
      else if method = FLDIGI_METHOD_VERSION then
         begin
         aResponse := Reply('<value><string>4.2.0</string></value>');
         end
      else if method = FLDIGI_METHOD_RX_GET_DATA then
         begin
         aResponse := Reply(NextData(FRxReplies));
         end
      else if method = FLDIGI_METHOD_TX_GET_DATA then
         begin
         aResponse := Reply(NextData(FTxReplies));
         end
      else
         begin
         aResponse := Reply('<value><nil/></value>');
         end;
   finally
      LeaveCriticalSection(FLock);
   end;
end;

function TFakeFldigi.CountOf(const aMethod: string): integer;
var
   i: integer;
begin
   Result := 0;
   EnterCriticalSection(FLock);
   try
      for i := 0 to FMethods.Count - 1 do
         begin
         if string(FMethods[i]) = aMethod then
            begin
            Inc(Result);
            end;
         end;
   finally
      LeaveCriticalSection(FLock);
   end;
end;

function TFakeFldigi.Total: integer;
begin
   EnterCriticalSection(FLock);
   try
      Result := FMethods.Count;
   finally
      LeaveCriticalSection(FLock);
   end;
end;

function TFakeFldigi.IndexOfBodyHolding(const aText: string): integer;
var
   i: integer;
begin
   Result := -1;
   EnterCriticalSection(FLock);
   try
      for i := 0 to FBodies.Count - 1 do
         begin
         if Pos(aText, string(FBodies[i])) > 0 then
            begin
            Result := i;
            Break;
            end;
         end;
   finally
      LeaveCriticalSection(FLock);
   end;
end;

function TFakeFldigi.MethodAt(aIndex: integer): string;
begin
   EnterCriticalSection(FLock);
   try
      Result := string(FMethods[aIndex]);
   finally
      LeaveCriticalSection(FLock);
   end;
end;

function TFakeFldigi.FirstIndexOf(const aMethod: string): integer;
var
   i: integer;
begin
   Result := -1;
   EnterCriticalSection(FLock);
   try
      for i := 0 to FMethods.Count - 1 do
         begin
         if string(FMethods[i]) = aMethod then
            begin
            Result := i;
            Break;
            end;
         end;
   finally
      LeaveCriticalSection(FLock);
   end;
end;

var
   (* What the hooks saw.  Written ONLY by the test thread's DrainNotes. *)
   SeenStatus: TStringList = nil;
   SeenWarns: integer = 0;
   SeenInfos: integer = 0;
   SeenDone: integer = 0;
   SeenDoneOk: boolean = False;
   SeenLogLines: integer = 0;
   HooksRanOffThread: boolean = False;
   TestThreadId: TThreadID;

procedure RecordStatus(const aText: string);
begin
   if GetCurrentThreadId <> TestThreadId then
      begin
      HooksRanOffThread := True;
      end;
   SeenStatus.Add(AnsiString(aText));
end;

procedure RecordLog(aWarn: boolean; const aText: string);
begin
   if GetCurrentThreadId <> TestThreadId then
      begin
      HooksRanOffThread := True;
      end;
   (* The one-off "engine started" line (added after the first bench, so the log
     shows the engine was made) is not a POLL line: the "polling writes no log
     line" test counts what polling writes, not what construction writes. *)
   if Pos('engine started', aText) = 0 then
      begin
      Inc(SeenLogLines);
      end;
   if aWarn then
      begin
      Inc(SeenWarns);
      end
   else
      begin
      (* SeenInfos counts the RECOVERY line only: the engine now also logs
        diagnostics at Info (engine started, a failed probe, a committed
        message, each call), added after the first bench found no trace of
        what the engine did. *)
      if Pos('answering again', aText) > 0 then
         begin
         Inc(SeenInfos);
         end;
      end;
end;

(* The test thread drains by hand: this hook only has to exist. *)
procedure NoPost(aEngine: TObject);
begin
end;

procedure NoForget(aEngine: TObject);
begin
end;

type
   TDoneCounter = class
   public
      procedure Done(aCompleted: boolean);
   end;

procedure TDoneCounter.Done(aCompleted: boolean);
begin
   if GetCurrentThreadId <> TestThreadId then
      begin
      HooksRanOffThread := True;
      end;
   Inc(SeenDone);
   SeenDoneOk := aCompleted;
end;

var
   SavedStatusHook: TFldigiStatusProc;
   SavedLogHook: TFldigiLogProc;
   SavedPostHook: TFldigiPostProc;
   SavedForgetHook: TFldigiForgetProc;
   Counter: TDoneCounter = nil;

procedure InstallRecorders;
begin
   SavedStatusHook := FldigiStatusHook;
   SavedLogHook := FldigiLogHook;
   SavedPostHook := FldigiPostHook;
   SavedForgetHook := FldigiForgetHook;
   FldigiStatusHook := RecordStatus;
   FldigiLogHook := RecordLog;
   FldigiPostHook := NoPost;
   FldigiForgetHook := NoForget;
   SeenStatus := TStringList.Create;
   SeenWarns := 0;
   SeenInfos := 0;
   SeenDone := 0;
   SeenDoneOk := False;
   SeenLogLines := 0;
   HooksRanOffThread := False;
   TestThreadId := GetCurrentThreadId;
   Counter := TDoneCounter.Create;
   TestClockMs := 100000;
end;

procedure RestoreHooks;
begin
   FldigiStatusHook := SavedStatusHook;
   FldigiLogHook := SavedLogHook;
   FldigiPostHook := SavedPostHook;
   FldigiForgetHook := SavedForgetHook;
   SeenStatus.Free;
   SeenStatus := nil;
   Counter.Free;
   Counter := nil;
end;

function NewEngine(aFake: TFakeFldigi): TFldigiEngine;
begin
   Result := TFldigiEngine.Create('127.0.0.1', 7362, aFake.Handle, TestClock);
   Result.OnMessageDone := Counter.Done;
end;

(* Wait up to 5 s for the fake to have seen aCount calls of aMethod. *)
function WaitForCount(aFake: TFakeFldigi; const aMethod: string; aCount: integer): boolean;
var
   waited: integer;
begin
   waited := 0;
   while (aFake.CountOf(aMethod) < aCount) and (waited < 5000) do
      begin
      Sleep(5);
      Inc(waited, 5);
      end;
   Result := aFake.CountOf(aMethod) >= aCount;
end;

(* Wait up to 5 s for the engine to be idle. *)
function WaitForIdle(aEngine: TFldigiEngine): boolean;
var
   waited: integer;
begin
   waited := 0;
   while aEngine.IsBusy and (waited < 5000) do
      begin
      Sleep(5);
      Inc(waited, 5);
      end;
   Result := not aEngine.IsBusy;
end;

function StatusSeen(const aText: string): boolean;
begin
   Result := SeenStatus.IndexOf(AnsiString(aText)) >= 0;
end;

procedure TFldigiEngineTests.Test_TheMessageTextIsEscapedAndEndsWithCaretR;
begin
   BeginTest('ENGINE: ^ is dropped and every message ends with ^r');
   CheckEquals('CQ TEST^r', FldigiMessageText('CQ TEST'), 'plain');
   (* CHANGED DELIBERATELY (NY4I, 2026-12-13): a '^' in a TR4W message is the CW
     half-space and means nothing in a keyboard mode; it was sent as '^^' and
     showed on the air as a literal '^'.  Now it is dropped. *)
   CheckEquals('AB^r', FldigiMessageText('A^B'), 'a ^ is dropped');
   CheckEquals('^r', FldigiMessageText('^^'), 'two of them are both dropped');
   CheckEquals('^r', FldigiMessageText(''), 'empty still ends the transmission');
end;

procedure TFldigiEngineTests.Test_EndMessageCommitsOneMessageAndItCompletesOnce;
var
   fake: TFakeFldigi;
   engine: TFldigiEngine;
   addTxAt, txAt, i: integer;
begin
   BeginTest('ENGINE: pieces accumulate, EndMessage commits ONE message, completion fires once');
   InstallRecorders;
   fake := TFakeFldigi.Create;
   engine := NewEngine(fake);
   try
      engine.SendText('CQ ');
      engine.SendText('TEST ^');
      CheckEquals(0, fake.CountOf(FLDIGI_METHOD_ADD_TX), 'SendText alone sends nothing');
      engine.EndMessage;
      engine.EndMessage;   // nothing accumulated: no second message
      CheckTrue(WaitForCount(fake, FLDIGI_METHOD_MAIN_TX, 1), 'main.tx was called');
      CheckTrue(WaitForIdle(engine), 'the engine returns to idle');
      CheckEquals(1, fake.CountOf(FLDIGI_METHOD_ADD_TX), 'one text.add_tx');
      CheckEquals(1, fake.CountOf(FLDIGI_METHOD_MAIN_TX), 'one main.tx');
      addTxAt := fake.IndexOfBodyHolding('CQ TEST ^r');
      CheckTrue(addTxAt >= 0, 'the ^ is dropped and the text ends with ^r');
      txAt := fake.FirstIndexOf(FLDIGI_METHOD_MAIN_TX);
      CheckTrue((addTxAt >= 0) and (addTxAt < txAt), 'add_tx comes before main.tx');
      CheckTrue(fake.CountOf(FLDIGI_METHOD_GET_TRX_STATE) >= 3, 'it polled the state');

      (* Nothing ran on any hook yet: the worker only posted notes. *)
      CheckEquals(0, SeenDone, 'the completion has not run before the main thread drains');
      engine.DrainNotes(0);
      CheckEquals(1, SeenDone, 'the completion fires once, on draining');
      CheckTrue(SeenDoneOk, 'and says the message completed');
      for i := 1 to 20 do
         begin
         Sleep(10);
         end;
      engine.DrainNotes(0);
      CheckEquals(1, SeenDone, 'and only once');
      CheckFalse(HooksRanOffThread, 'every hook ran on the draining thread');
   finally
      engine.Free;
      fake.Free;
      RestoreHooks;
   end;
end;

(* Issue 464: two messages of one keypress keyed the radio twice, with a gap in
  the middle of the answer. *)
procedure TFldigiEngineTests.Test_TheCallAndTheExchangeAreOneTransmission;
var
   fake: TFakeFldigi;
   engine: TFldigiEngine;
begin
   BeginTest('ENGINE: the messages of one keypress are one transmission');
   InstallRecorders;
   fake := TFakeFldigi.Create;
   engine := NewEngine(fake);
   try
      engine.BeginGroup;
      engine.SendText('W1AW');
      engine.EndMessage;
      Sleep(150);   (* a slow second message changes nothing *)
      CheckEquals(0, fake.CountOf(FLDIGI_METHOD_ADD_TX), 'nothing goes out before the keypress is done');
      engine.SendText(' 599 FL FL W1AW ');
      engine.EndMessage;
      engine.EndGroup;
      engine.EndGroup;   (* again, as the finally does: nothing more *)
      CheckTrue(WaitForCount(fake, FLDIGI_METHOD_MAIN_TX, 1), 'main.tx was called');
      CheckTrue(WaitForIdle(engine), 'the engine returns to idle');
      CheckEquals(1, fake.CountOf(FLDIGI_METHOD_ADD_TX), 'one text.add_tx');
      CheckEquals(1, fake.CountOf(FLDIGI_METHOD_MAIN_TX), 'one main.tx');
      CheckTrue(fake.IndexOfBodyHolding('W1AW 599 FL FL W1AW ^r') >= 0, 'both texts, one ^r, at the end');
      engine.DrainNotes(0);
      CheckEquals(1, SeenDone, 'the completion fires once');

      (* A message of its own, later, is a transmission of its own. *)
      engine.SendText('TU');
      engine.EndMessage;
      CheckTrue(WaitForCount(fake, FLDIGI_METHOD_MAIN_TX, 2), 'the next message transmits');
      CheckTrue(WaitForIdle(engine), 'idle again');
      CheckTrue(fake.IndexOfBodyHolding('TU^r') >= 0, 'with its own text');

      (* Withdrawn in the middle of a keypress: what was gathered is gone. *)
      engine.BeginGroup;
      engine.SendText('WITHDRAWN');
      engine.Abort;
      engine.EndGroup;
      engine.SendText('AFTER');
      engine.EndMessage;
      CheckTrue(WaitForCount(fake, FLDIGI_METHOD_MAIN_TX, 3), 'the message after it transmits');
      CheckTrue(WaitForIdle(engine), 'idle at the end');
      CheckEquals(-1, fake.IndexOfBodyHolding('WITHDRAWN'), 'the withdrawn text never went out');
   finally
      engine.Free;
      fake.Free;
      RestoreHooks;
   end;
end;

(* Issue 464: two keypresses are two transmissions, queued behind a third. *)
procedure TFldigiEngineTests.Test_TwoKeypressesAreTwoTransmissions;
var
   fake: TFakeFldigi;
   engine: TFldigiEngine;
begin
   BeginTest('ENGINE: keypresses queued while it transmits each go out alone');
   InstallRecorders;
   fake := TFakeFldigi.Create;
   engine := NewEngine(fake);
   try
      engine.SendText('CQ TEST');
      engine.EndMessage;
      CheckTrue(WaitForCount(fake, FLDIGI_METHOD_MAIN_TX, 1), 'the first is on the air');
      engine.SendText('ONE');
      engine.EndMessage;
      engine.BeginGroup;
      engine.SendText('TWO');
      engine.EndMessage;
      engine.EndGroup;
      CheckTrue(WaitForCount(fake, FLDIGI_METHOD_MAIN_TX, 3), 'three transmissions');
      CheckTrue(WaitForIdle(engine), 'the engine returns to idle');
      CheckEquals(3, fake.CountOf(FLDIGI_METHOD_ADD_TX), 'three texts');
      CheckTrue(fake.IndexOfBodyHolding('ONE^r') >= 0, 'the second alone, with its own ^r');
      CheckTrue(fake.IndexOfBodyHolding('TWO^r') > fake.IndexOfBodyHolding('ONE^r'), 'then the third');
      CheckEquals(-1, fake.IndexOfBodyHolding('ONETWO'), 'and never the two together');
      engine.DrainNotes(0);
      CheckEquals(3, SeenDone, 'each completes');
   finally
      engine.Free;
      fake.Free;
      RestoreHooks;
   end;
end;

procedure TFldigiEngineTests.Test_AbortSendsAbortDropsTheQueueAndFiresNoCompletion;
var
   fake: TFakeFldigi;
   engine: TFldigiEngine;
   i: integer;
begin
   BeginTest('ENGINE: Abort sends main.abort, drops the queued message, fires no completion');
   InstallRecorders;
   fake := TFakeFldigi.Create;
   fake.TxPolls := 100000;     // a transmission that never ends by itself
   engine := NewEngine(fake);
   try
      engine.SendText('FIRST');
      engine.EndMessage;
      CheckTrue(WaitForCount(fake, FLDIGI_METHOD_MAIN_TX, 1), 'the first is on the air');
      engine.SendText('SECOND');
      engine.EndMessage;
      CheckTrue(engine.IsBusy, 'busy');
      engine.Abort;
      CheckTrue(WaitForCount(fake, FLDIGI_METHOD_MAIN_ABORT, 1), 'main.abort was sent');
      CheckTrue(WaitForIdle(engine), 'idle after the abort');
      for i := 1 to 40 do
         begin
         Sleep(10);
         end;
      CheckEquals(1, fake.CountOf(FLDIGI_METHOD_ADD_TX), 'the queued message never went out');
      CheckEquals(1, fake.CountOf(FLDIGI_METHOD_MAIN_TX), 'main.tx once only');
      CheckTrue(fake.IndexOfBodyHolding('SECOND') < 0, 'its text was never sent');
      engine.DrainNotes(0);
      CheckEquals(0, SeenDone, 'an aborted message fires no completion');
      CheckFalse(HooksRanOffThread, 'no hook ran off the draining thread');
   finally
      engine.Free;
      fake.Free;
      RestoreHooks;
   end;
end;

(* NY4I, 2026-12-12: fldigi keys the radio through its OWN PTT setting.  TR4W
  asserts and releases nothing, on a send, an abort or a down link. *)
procedure TFldigiEngineTests.Test_TheEngineNeverTouchesPTT;
var
   fake: TFakeFldigi;
   engine: TFldigiEngine;
   saved: PTTStatusType;
   haveRadio: boolean;
begin
   BeginTest('ENGINE: the fldigi engine never touches PTT (fldigi keys its own)');
   InstallRecorders;
   haveRadio := ActiveRadioPtr <> nil;
   saved := PTT_OFF;
   if haveRadio then
      begin
      saved := ActiveRadioPtr.tPTTStatus;
      ActiveRadioPtr.tPTTStatus := PTT_OFF;
      end;
   fake := TFakeFldigi.Create;
   fake.TxPolls := 100000;
   engine := NewEngine(fake);
   try
      engine.SendText('CQ');
      engine.EndMessage;
      CheckTrue(WaitForCount(fake, FLDIGI_METHOD_MAIN_TX, 1), 'transmitting');
      if haveRadio then
         begin
         CheckTrue(ActiveRadioPtr.tPTTStatus = PTT_OFF, 'PTT not asserted during the send');
         end;
      engine.Abort;
      CheckTrue(WaitForCount(fake, FLDIGI_METHOD_MAIN_ABORT, 1), 'aborted');
      CheckTrue(WaitForIdle(engine), 'idle');
      if haveRadio then
         begin
         CheckTrue(ActiveRadioPtr.tPTTStatus = PTT_OFF, 'PTT not asserted or released by the abort');
         end;
   finally
      engine.Free;
      fake.Free;
      if haveRadio then
         begin
         ActiveRadioPtr.tPTTStatus := saved;
         end;
      RestoreHooks;
   end;
end;

(* Advance the test clock and drain until aDone says so, 5 s at most. *)
function DrainUntilWarn(aEngine: TFldigiEngine; aWarns: integer): boolean;
var
   waited: integer;
begin
   waited := 0;
   while (SeenWarns < aWarns) and (waited < 5000) do
      begin
      TestClockMs := TestClockMs + FLDIGI_PROBE_INTERVAL_MS + 100;
      Sleep(30);
      Inc(waited, 30);
      aEngine.DrainNotes(0);
      end;
   Result := SeenWarns >= aWarns;
end;

function DrainUntilInfo(aEngine: TFldigiEngine; aInfos: integer): boolean;
var
   waited: integer;
begin
   waited := 0;
   while (SeenInfos < aInfos) and (waited < 5000) do
      begin
      TestClockMs := TestClockMs + FLDIGI_PROBE_INTERVAL_MS + 100;
      Sleep(30);
      Inc(waited, 30);
      aEngine.DrainNotes(0);
      end;
   Result := SeenInfos >= aInfos;
end;

procedure TFldigiEngineTests.Test_ThreeFailedProbesTakeTheLinkDownAndItRecovers;
var
   fake: TFakeFldigi;
   engine: TFldigiEngine;
   i: integer;
begin
   BeginTest('ENGINE: 3 failed probes = Down (one Warn, one status); recovery logs one Info');
   InstallRecorders;
   fake := TFakeFldigi.Create;
   fake.Fail := True;
   engine := NewEngine(fake);
   try
      CheckTrue(DrainUntilWarn(engine, 1), 'the link went down');
      for i := 1 to 10 do
         begin
         TestClockMs := TestClockMs + FLDIGI_PROBE_INTERVAL_MS + 100;
         Sleep(30);
         end;
      engine.DrainNotes(0);
      CheckEquals(1, SeenWarns, 'ONE warning, however long it stays down');
      CheckFalse(StatusSeen(SFldigiLinkDown), 'a link change is logged, not shown on the status line');
      CheckEquals(0, SeenInfos, 'no recovery yet');

      fake.Fail := False;
      CheckTrue(DrainUntilInfo(engine, 1), 'the link recovered');
      CheckEquals(1, SeenInfos, 'ONE recovery line');
      CheckFalse(StatusSeen(SFldigiLinkUp), 'a recovery is logged, not shown on the status line');
      CheckFalse(HooksRanOffThread, 'every hook ran on the draining thread');
   finally
      engine.Free;
      fake.Free;
      RestoreHooks;
   end;
end;

procedure TFldigiEngineTests.Test_ADownLinkRefusesAMessage;
var
   fake: TFakeFldigi;
   engine: TFldigiEngine;
begin
   BeginTest('ENGINE: with the link Down a message is refused with a status, never queued');
   InstallRecorders;
   fake := TFakeFldigi.Create;
   fake.Fail := True;
   engine := NewEngine(fake);
   try
      CheckTrue(DrainUntilWarn(engine, 1), 'the link went down');
      engine.SendText('CQ TEST');
      engine.EndMessage;
      engine.DrainNotes(0);
      CheckFalse(engine.IsBusy, 'nothing was queued');
      CheckTrue(StatusSeen(SFldigiRefused), 'the refusal is visible');
      fake.Fail := False;
      Sleep(100);
      CheckEquals(0, fake.CountOf(FLDIGI_METHOD_ADD_TX), 'the refused message was never sent');
   finally
      engine.Free;
      fake.Free;
      RestoreHooks;
   end;
end;

procedure TFldigiEngineTests.Test_DestroyJoinsTheWorkerIdleAndMidTransmission;
var
   fake: TFakeFldigi;
   engine: TFldigiEngine;
begin
   BeginTest('ENGINE: Destroy joins the worker, idle or mid-transmission, without deadlock');
   InstallRecorders;
   fake := TFakeFldigi.Create;
   try
      engine := NewEngine(fake);
      engine.Free;          // freed at once, the worker barely started

      fake.TxPolls := 100000;
      engine := NewEngine(fake);
      engine.SendText('LONG MESSAGE');
      engine.EndMessage;
      CheckTrue(WaitForCount(fake, FLDIGI_METHOD_MAIN_TX, 1), 'on the air');
      engine.Free;          // freed mid-transmission
      CheckTrue(True, 'both frees returned');
   finally
      fake.Free;
      RestoreHooks;
   end;
end;

function CountingMaker(const aHost: string; aPort: integer): TDigitalEngine;
begin
   (* A real engine on a fake that answers nothing: no socket opens. *)
   Result := TFldigiEngine.Create(aHost, aPort, nil, nil);
end;

(* The selector's ownership rule, with the real engine class: RetireFldigiEngine
  is covered with a stub in uTestDigitalSettings; this checks the real class
  frees (joins) without deadlock when constructed on an unreachable port. *)
procedure TFldigiEngineTests.Test_TheSelectorFreesTheFldigiEngineItMade;
var
   engine: TDigitalEngine;
begin
   BeginTest('ENGINE: the real engine, on a closed port, frees cleanly');
   engine := CountingMaker('127.0.0.1', 1);
   try
      CheckEquals('FLDIGI', engine.Name, 'its name');
      CheckFalse(engine.IsBusy, 'idle');
   finally
      engine.Free;
   end;
end;

(* ---- received text (issue 460, DIGITAL window stage 2) ------------------ *)

type
   TTextCounter = class
   public
      Texts: TStringList;
      IsTx: TStringList;
      constructor Create;
      destructor Destroy; override;
      procedure Got(const aText: AnsiString; aIsTx: boolean);
   end;

constructor TTextCounter.Create;
begin
   inherited Create;
   Texts := TStringList.Create;
   IsTx := TStringList.Create;
end;

destructor TTextCounter.Destroy;
begin
   IsTx.Free;
   Texts.Free;
   inherited Destroy;
end;

procedure TTextCounter.Got(const aText: AnsiString; aIsTx: boolean);
begin
   if GetCurrentThreadId <> TestThreadId then
      begin
      HooksRanOffThread := True;
      end;
   (* A TStringList would split on CR LF: keep each chunk whole as base64. *)
   Texts.Add(AnsiString(FldigiBase64Encode(aText)));
   if aIsTx then
      begin
      IsTx.Add('T');
      end
   else
      begin
      IsTx.Add('R');
      end;
end;

(* Drain by hand until the counter holds aCount chunks, 5 s at most. *)
function DrainUntilChunks(aEngine: TFldigiEngine; aCounter: TTextCounter;
                          aCount: integer): boolean;
var
   waited: integer;
begin
   waited := 0;
   while (aCounter.Texts.Count < aCount) and (waited < 5000) do
      begin
      Sleep(10);
      Inc(waited, 10);
      aEngine.DrainNotes(0);
      end;
   Result := aCounter.Texts.Count >= aCount;
end;

(* The chunk text as the bytes the engine received. *)
function ChunkBytes(aCounter: TTextCounter; aIndex: integer): RawByteString;
begin
   FldigiBase64Decode(string(aCounter.Texts[aIndex]), Result);
end;

procedure TFldigiEngineTests.Test_ReceivedChunksArriveInOrderWithBytesIntact;
var
   fake: TFakeFldigi;
   engine: TFldigiEngine;
   counter: TTextCounter;
   first: RawByteString;
begin
   BeginTest('ENGINE: rx chunks reach OnTextReceived in order, bytes 128+ and CR LF intact');
   InstallRecorders;
   fake := TFakeFldigi.Create;
   counter := TTextCounter.Create;
   first := 'CQ DE W4AFC' + #13#10 + 'K ' + #233;
   fake.AddRx(first);
   fake.AddRx('SECOND');
   engine := NewEngine(fake);
   engine.OnTextReceived := counter.Got;
   try
      CheckTrue(DrainUntilChunks(engine, counter, 2), 'two chunks arrived');
      CheckEquals(first, ChunkBytes(counter, 0), 'chunk 1: every byte, the CR LF and the high byte');
      CheckEquals('SECOND', ChunkBytes(counter, 1), 'chunk 2 follows chunk 1');
      CheckEquals('R', counter.IsTx[0], 'received, not sent');
      CheckEquals('R', counter.IsTx[1], 'received, not sent');
      CheckFalse(HooksRanOffThread, 'the handler ran on the draining thread');
   finally
      engine.Free;
      counter.Free;
      fake.Free;
      RestoreHooks;
   end;
end;

procedure TFldigiEngineTests.Test_TheTxEchoIsTagged;
var
   fake: TFakeFldigi;
   engine: TFldigiEngine;
   counter: TTextCounter;
begin
   BeginTest('ENGINE: tx.get_data text is raised with aIsTx True');
   InstallRecorders;
   fake := TFakeFldigi.Create;
   counter := TTextCounter.Create;
   fake.AddTx('CQ CQ');
   engine := NewEngine(fake);
   engine.OnTextReceived := counter.Got;
   try
      CheckTrue(DrainUntilChunks(engine, counter, 1), 'the echo arrived');
      CheckEquals('CQ CQ', ChunkBytes(counter, 0), 'its text');
      CheckEquals('T', counter.IsTx[0], 'tagged as sent');
   finally
      engine.Free;
      counter.Free;
      fake.Free;
      RestoreHooks;
   end;
end;

procedure TFldigiEngineTests.Test_EmptyRepliesRaiseNothingAndLogNothing;
var
   fake: TFakeFldigi;
   engine: TFldigiEngine;
   counter: TTextCounter;
begin
   BeginTest('ENGINE: empty replies raise no event; polling writes no log line');
   InstallRecorders;
   fake := TFakeFldigi.Create;
   counter := TTextCounter.Create;
   engine := NewEngine(fake);
   engine.OnTextReceived := counter.Got;
   try
      CheckTrue(WaitForCount(fake, FLDIGI_METHOD_RX_GET_DATA, 5), 'it polled rx at least 5 times');
      CheckTrue(WaitForCount(fake, FLDIGI_METHOD_TX_GET_DATA, 5), 'and tx');
      engine.DrainNotes(0);
      CheckEquals(0, counter.Texts.Count, 'nothing raised');
      CheckEquals(0, SeenLogLines, 'a poll logs nothing, answered or not');
   finally
      engine.Free;
      counter.Free;
      fake.Free;
      RestoreHooks;
   end;
end;

procedure TFldigiEngineTests.Test_APollIsNotLoggedAndADownLinkBacksOff;
var
   fake: TFakeFldigi;
   engine: TFldigiEngine;
   before, i: integer;
begin
   BeginTest('ENGINE: a failed poll takes the link down with ONE warning; Down polls no text');
   InstallRecorders;
   fake := TFakeFldigi.Create;
   fake.Fail := True;
   engine := NewEngine(fake);
   try
      CheckTrue(DrainUntilWarn(engine, 1), 'the failed polls took the link down');
      Sleep(100);
      before := fake.CountOf(FLDIGI_METHOD_RX_GET_DATA);
      (* The test clock does not move, so no probe is due: a Down link must make
        no call of any kind, least of all a poll storm. *)
      for i := 1 to 10 do
         begin
         Sleep(30);
         end;
      CheckEquals(before, fake.CountOf(FLDIGI_METHOD_RX_GET_DATA), 'no rx poll while Down');
      CheckEquals(0, fake.CountOf(FLDIGI_METHOD_TX_GET_DATA), 'the failed rx poll never reached tx');
      engine.DrainNotes(0);
      CheckEquals(1, SeenWarns, 'one warning, however many polls failed');
   finally
      engine.Free;
      fake.Free;
      RestoreHooks;
   end;
end;

procedure TFldigiEngineTests.Test_NoTextEventsAfterTheEngineIsFreed;
var
   fake: TFakeFldigi;
   engine: TFldigiEngine;
   counter: TTextCounter;
begin
   BeginTest('ENGINE: text queued but not yet drained is dropped when the engine is freed');
   InstallRecorders;
   fake := TFakeFldigi.Create;
   counter := TTextCounter.Create;
   fake.AddRx('LATE');
   engine := NewEngine(fake);
   engine.OnTextReceived := counter.Got;
   try
      CheckTrue(WaitForCount(fake, FLDIGI_METHOD_RX_GET_DATA, 2), 'the worker took the text');
      engine.Free;          // never drained
      engine := nil;
      CheckEquals(0, counter.Texts.Count, 'Free raised nothing');
   finally
      engine.Free;
      counter.Free;
      fake.Free;
      RestoreHooks;
   end;
end;

procedure TFldigiEngineTests.Test_TheSlotBindsTheTextHandlerToTheActiveEngineOnly;
var
   fake: TFakeFldigi;
   first, second: TFldigiEngine;
   counter: TTextCounter;
   saved: TDigitalEngine;
begin
   BeginTest('SLOT: the text handler follows the installed engine and leaves the replaced one');
   InstallRecorders;
   fake := TFakeFldigi.Create;
   counter := TTextCounter.Create;
   first := NewEngine(fake);
   second := NewEngine(fake);
   saved := InstallDigitalEngine(first);
   try
      SetDigitalTextHandler(counter.Got);
      CheckTrue(Assigned(first.OnTextReceived), 'the installed engine is bound');
      InstallDigitalEngine(second);
      CheckFalse(Assigned(first.OnTextReceived), 'the replaced engine is unbound');
      CheckTrue(Assigned(second.OnTextReceived), 'the new engine is bound');
   finally
      SetDigitalTextHandler(nil);
      InstallDigitalEngine(saved);
      first.Free;
      second.Free;
      counter.Free;
      fake.Free;
      RestoreHooks;
   end;
end;

procedure TFldigiEngineTests.Test_TextIsPolledWhileAMessageIsSent;
var
   fake: TFakeFldigi;
   engine: TFldigiEngine;
   counter: TTextCounter;
begin
   BeginTest('ENGINE: text is polled between the state calls of a send; the send still completes');
   InstallRecorders;
   fake := TFakeFldigi.Create;
   counter := TTextCounter.Create;
   fake.TxPolls := 4;
   fake.AddTx('CQ TEST');
   engine := NewEngine(fake);
   engine.OnTextReceived := counter.Got;
   try
      engine.SendText('CQ TEST');
      engine.EndMessage;
      CheckTrue(WaitForCount(fake, FLDIGI_METHOD_MAIN_TX, 1), 'main.tx was called');
      CheckTrue(WaitForIdle(engine), 'the message ended');
      CheckTrue(DrainUntilChunks(engine, counter, 1), 'the echo arrived');
      CheckEquals('T', counter.IsTx[0], 'tagged as sent');
      CheckEquals(1, SeenDone, 'the completion fired once');
      CheckTrue(SeenDoneOk, 'and it was a completion');
   finally
      engine.Free;
      counter.Free;
      fake.Free;
      RestoreHooks;
   end;
end;

procedure TFldigiEngineTests.RunAllTests;
begin
   Test_ReceivedChunksArriveInOrderWithBytesIntact;
   Test_TheTxEchoIsTagged;
   Test_EmptyRepliesRaiseNothingAndLogNothing;
   Test_APollIsNotLoggedAndADownLinkBacksOff;
   Test_NoTextEventsAfterTheEngineIsFreed;
   Test_TheSlotBindsTheTextHandlerToTheActiveEngineOnly;
   Test_TextIsPolledWhileAMessageIsSent;
   Test_TheMessageTextIsEscapedAndEndsWithCaretR;
   Test_EndMessageCommitsOneMessageAndItCompletesOnce;
   Test_TheCallAndTheExchangeAreOneTransmission;
   Test_TwoKeypressesAreTwoTransmissions;
   Test_AbortSendsAbortDropsTheQueueAndFiresNoCompletion;
   Test_TheEngineNeverTouchesPTT;
   Test_ThreeFailedProbesTakeTheLinkDownAndItRecovers;
   Test_ADownLinkRefusesAMessage;
   Test_DestroyJoinsTheWorkerIdleAndMidTransmission;
   Test_TheSelectorFreesTheFldigiEngineItMade;
end;

end.
