unit uTestWRLDelivery;
{$I ..\..\src\tr4w.inc}

interface

uses
   SysUtils, sqldb, uTR4WTestFramework, uLogDatabase, uExternalDelivery,
   uWRLClient, uHTTPDownload;

type
   TWRLDeliveryTests = class(TTestCase)
   private
      FFileName: string;
      FDatabase: TLogDatabase;
      FDelivery: TExternalDelivery;
      function Key(const aContact: string = 'contact'): TDeliveryKey;
      procedure OpenFixture;
      procedure CloseFixture;
      function Field(const aName: AnsiString): string;
      procedure TestRevisions;
      procedure TestRecovery;
      procedure TestRollback;
      procedure TestDestinationsAndRetry;
      procedure TestMigration;
      procedure TestClient;
      procedure TestDuplicateContact;
      procedure TestAuthenticationGuards;
      procedure TestADIFMapping;
      procedure TestPOTAActivitiesAndState;
      procedure TestMoreThanSevenActivities;
      procedure TestNotesCarryTheExchange;
      procedure TestSavedContactCapture;
      procedure TestClearingFields;
      procedure TestSecretType;
      procedure TestWorkerEditDuringHTTP;
      procedure TestNoticeForgetOwner;
      procedure TestFullContactAndCaptureCost;
      procedure TestMinimalPatch;
      procedure TestLastSent;
      procedure TestStatusOfQso;
      procedure TestDeliveryRowsNameTheirLoggers;
      procedure TestHandOffRecords;
      procedure TestLastSentMigration;
      procedure TestNotDeliverableQso;
      procedure TestUnlistedLoggersAreListed;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   (* FIRST, so every unit below still wins a name it shares.
      DateUtils: DateTimeToUnix. uLogSchema: the v5 index DDL.
      uDeliveryStatusForm: DeliveryRowCells, the Edit QSO delivery window.
      uExternalLoggerConfig: the definitions that name a delivery.
      PostUnit: ADIFContactForExternal, the record WRL is given. *)
   PostUnit, Classes, DateUtils, uLogSchema, uDeliveryStatusForm, uExternalLoggerConfig, uAppStrings,
   fpjson, uJSON, uWRLContact, uWRLExternalLogger, uLogRepository,
   uSettingsModel, VC, LogDupe, SyncObjs, uWRLWorker, uQsoMyFacts,
   uContestRegistry, Tree, uExternalLoggerRegistry, uExternalLoggerActions,
   uExternalLoggerService, uADIF, uContestBase, uTestEngineEntry;

type
   TStubRequest = class(THttpRequest)
   public
      function Send: boolean; override;
   end;

   TStubWRLClient = class(TWRLClient)
   protected
      function NewRequest(const aURL: string): THttpRequest; override;
   end;

   TStubWRLWorker = class(TWRLWorker)
   protected
      function NewClient: TWRLClient; override;
   end;

   (* PEER REVIEW R1: a worker that exposes Notice, never started, so the test
      owns every thread involved. *)
   TNoticeProbeWorker = class(TWRLWorker)
   public
      procedure Post(const aText: string);
   end;

   (* The owner's callback: signals that it is running, then stays inside until
      released, like QueueDeliveryNotice caught mid-call on the worker. *)
   TNoticeProbe = class
   public
      Entered, Release: TEvent;
      Calls: integer;
      Returned: boolean;
      constructor Create;
      destructor Destroy; override;
      procedure Callback;
   end;

   TProbeAction = (paPost, paForget);

   TProbeThread = class(TThread)
   private
      FWorker: TNoticeProbeWorker;
      FAction: TProbeAction;
   public
      Done: TEvent;
      ReturnedWhenFinished: boolean;
      Probe: TNoticeProbe;
      constructor Create(aWorker: TNoticeProbeWorker; aProbe: TNoticeProbe;
                         aAction: TProbeAction);
      destructor Destroy; override;
      procedure Execute; override;
   end;

procedure TNoticeProbeWorker.Post(const aText: string);
begin
   Notice(aText);
end;

constructor TNoticeProbe.Create;
begin
   inherited Create;
   Entered := TEvent.Create(nil, True, False, '');
   Release := TEvent.Create(nil, True, False, '');
end;

destructor TNoticeProbe.Destroy;
begin
   Release.SetEvent;
   Entered.Free;
   Release.Free;
   inherited Destroy;
end;

procedure TNoticeProbe.Callback;
begin
   Inc(Calls);
   Entered.SetEvent;
   Release.WaitFor(5000);
   Returned := True;
end;

constructor TProbeThread.Create(aWorker: TNoticeProbeWorker; aProbe: TNoticeProbe;
                                aAction: TProbeAction);
begin
   FWorker := aWorker;
   FAction := aAction;
   Probe := aProbe;
   Done := TEvent.Create(nil, True, False, '');
   inherited Create(False);
end;

destructor TProbeThread.Destroy;
begin
   inherited Destroy;
   Done.Free;
end;

procedure TProbeThread.Execute;
begin
   if FAction = paPost then
      begin
      FWorker.Post('FIRST');
      end
   else
      begin
      FWorker.ForgetOwner;
      ReturnedWhenFinished := Probe.Returned;
      end;
   Done.SetEvent;
end;

var
   StubStatus: integer;
   StubResponse, StubRetry, LastMethod, LastBody, LastURL: string;
   StubSent: boolean;
   StubInFlight, StubRelease: TEvent;
   StubMethods: string;

function TStubRequest.Send: boolean;
begin
   LastMethod := Method;
   LastBody := Body;
   LastURL := URL;
   StubMethods := StubMethods + Method + ' ';
   if StubInFlight <> nil then
      begin
      StubInFlight.SetEvent;
      StubRelease.WaitFor(5000);
      end;
   StatusCode := StubStatus;
   Response := StubResponse;
   RetryAfter := StubRetry;
   RequestId := 'test-request';
   Result := StubSent;
end;

function TStubWRLWorker.NewClient: TWRLClient;
begin
   Result := TStubWRLClient.Create('test-secret');
end;

function TStubWRLClient.NewRequest(const aURL: string): THttpRequest;
begin
   Result := TStubRequest.Create(aURL);
end;

function TWRLDeliveryTests.Key(const aContact: string): TDeliveryKey;
begin
   Result.Logger := 'WRL';
   Result.Account := 'account';
   Result.Logbook := 'book';
   Result.Contact := aContact;
end;

procedure TWRLDeliveryTests.OpenFixture;
begin
   FFileName := UniqueTempFileName('tr4wwrl');
   DeleteFile(FFileName);
   FDatabase := TLogDatabase.Create;
   FDatabase.CreateNew(FFileName);
   FDelivery := TExternalDelivery.Create(FDatabase);
end;

procedure TWRLDeliveryTests.CloseFixture;
begin
   FreeAndNil(FDelivery);
   FreeAndNil(FDatabase);
   DeleteFile(FFileName);
   DeleteFile(FFileName + '-wal');
   DeleteFile(FFileName + '-shm');
end;

function TWRLDeliveryTests.Field(const aName: AnsiString): string;
var
   q: TSQLQuery;
begin
   q := TSQLQuery.Create(nil);
   try
      q.Database := FDatabase.Connection;
      q.Transaction := FDatabase.Transaction;
      q.SQL.Text := 'SELECT ' + aName + ' FROM external_delivery ORDER BY contact LIMIT 1';
      q.Open;
      Result := UTF8Decode(q.Fields[0].AsUTF8String);
   finally
      q.Free;
   end;
end;

procedure TWRLDeliveryTests.TestRevisions;
var
   first, second, none: TDeliveryJob;
   counts: TDeliveryCounts;
begin
   BeginTest('an old completion cannot acknowledge a newer saved edit');
   OpenFixture;
   try
      FDelivery.Enqueue(Key, '{"call":"W1AW"}', False);
      FDatabase.Transaction.Commit;
      counts := ExternalDeliveryCounts(FFileName, 'WRL');
      CheckTrue(counts.Pending = 1, 'Preferences reads a fresh committed snapshot');
      CheckTrue(FDelivery.Claim('WRL', 'account', 0, first));
      FDatabase.Transaction.Commit;
      FDelivery.Enqueue(Key, '{"call":"W2AW"}', False);
      CheckFalse(FDelivery.Claim('WRL', 'account', 0, none), 'one flight per contact');
      FDelivery.Complete(first, doConfirmed, 'abcd-1234', '', '', 0);
      CheckEquals('pending', Field('state'));
      CheckEquals('1', Field('confirmed_revision'));
      CheckTrue(FDelivery.Claim('WRL', 'account', 0, second));
      CheckEquals('abcd-1234', second.RemoteId, 'create ID survives an overlapping edit');
      CheckEquals('{"call":"W2AW"}', second.Payload);
      FDelivery.Complete(first, doConfirmed, 'wrong-id', '', '', 0);
      CheckEquals('inflight', Field('state'), 'stale completion is ignored');
      CheckEquals('abcd-1234', Field('remote_id'));
      FDelivery.Complete(second, doConfirmed, '', '', '', 0);
      CheckEquals('synced', Field('state'));
      CheckEquals('2', Field('confirmed_revision'));
   finally
      CloseFixture;
   end;
end;

procedure TWRLDeliveryTests.TestRecovery;
var
   job: TDeliveryJob;
begin
   BeginTest('a crash after claiming POST leaves creation uncertain across restart');
   OpenFixture;
   try
      FDelivery.Enqueue(Key, '{"call":"W1AW"}', False);
      CheckTrue(FDelivery.Claim('WRL', 'account', 0, job));
      FDatabase.Transaction.Commit;
      FDelivery.Free;
      FDatabase.Close;
      FDatabase.Open(FFileName);
      FDelivery := TExternalDelivery.Create(FDatabase);
      FDelivery.RecoverInterrupted('WRL', 'account');
      CheckEquals('uncertain', Field('state'));
      FDelivery.Enqueue(Key, '{}', True);
      CheckEquals('{"call":"W1AW"}', Field('flight_payload'),
         'preserve the attempted contact even if the local QSO changes before recovery');
      CheckEquals('uncertain', Field('state'), 'deleting cannot erase an uncertain creation');
      CheckFalse(FDelivery.Claim('WRL', 'account', 999, job));
      FDelivery.Enqueue(Key('other'), '{}', False);
      CheckTrue(FDelivery.Claim('WRL', 'account', 999, job), 'unrelated contacts can proceed');
   finally
      CloseFixture;
   end;
end;

procedure TWRLDeliveryTests.TestRollback;
var
   job: TDeliveryJob;
begin
   BeginTest('delivery intent rolls back with its owning QSO transaction');
   OpenFixture;
   try
      FDelivery.Enqueue(Key, '{}', False);
      FDatabase.Transaction.Rollback;
      CheckFalse(FDelivery.Claim('WRL', 'account', 0, job));
   finally
      CloseFixture;
   end;
end;

procedure TWRLDeliveryTests.TestDestinationsAndRetry;
var
   job: TDeliveryJob;
   other: TDeliveryKey;
begin
   BeginTest('retry deadlines and account/logbook identity survive new edits');
   OpenFixture;
   try
      FDelivery.Enqueue(Key, '{}', False);
      CheckTrue(FDelivery.Claim('WRL', 'account', 0, job));
      FDelivery.Complete(job, doRetry, '', 'RATE_LIMITED', 'request', 120);
      FDelivery.Enqueue(Key, '{"call":"W1AW"}', False);
      CheckFalse(FDelivery.Claim('WRL', 'account', 119, job));
      CheckFalse(FDelivery.Claim('WRL', 'different-account', 120, job));
      CheckTrue(FDelivery.Claim('WRL', 'account', 120, job));
      other := Key;
      other.Logbook := 'new-book';
      FDelivery.Enqueue(other, '{}', False);
      CheckTrue(FDelivery.Claim('WRL', 'account', 120, job));
      CheckEquals('new-book', job.Key.Logbook, 'changing logbooks cannot retarget old work');
   finally
      CloseFixture;
   end;
end;

procedure TWRLDeliveryTests.TestMigration;
var
   job: TDeliveryJob;
begin
   BeginTest('schema 4 logs migrate delivery tables and preserve the log');
   OpenFixture;
   try
      FDatabase.Connection.ExecuteDirect('DROP TABLE external_delivery');
      FDatabase.Connection.ExecuteDirect('PRAGMA user_version = 4');
      FDatabase.Transaction.Commit;
      FDatabase.Close;
      FDatabase.Open(FFileName);
      FDelivery.Enqueue(Key, '{}', False);
      CheckTrue(FDelivery.Claim('WRL', 'account', 0, job));
      CheckEquals('0', Field('last_sent'), 'the table a migration creates carries last_sent');
      CheckEquals(LOG_SCHEMA_VERSION, FDatabase.SchemaVersion, 'stamped current (8 since issue 300)');
   finally
      CloseFixture;
   end;
end;

procedure TWRLDeliveryTests.TestClient;
var
   client: TWRLClient;
   job: TDeliveryJob;
   answer: TWRLResult;
   body: TJSONData;
begin
   BeginTest('WRL requests preserve destination, classify uncertainty and honor throttling');
   client := TStubWRLClient.Create('test-secret');
   try
      job := Default(TDeliveryJob);
      job.Key := Key;
      job.Payload := '{"call":"W1AW","logbookId":"wrong","freq":14.031}';
      StubSent := True;
      StubStatus := 201;
      StubRetry := '';
      StubResponse := '{"data":{"id":"abcd-1234"},"error":null}';
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed);
      CheckEquals('abcd-1234', answer.RemoteId);
      CheckEquals('POST', LastMethod);
      body := GetJSON(UTF8Encode(LastBody));
      try
         CheckEquals('book', UTF8Decode(TJSONObject(body).Get('logbookId', '')));
         CheckEquals('TR4W', UTF8Decode(TJSONObject(body).Get('programId', '')));
      finally
         body.Free;
      end;
      job.RemoteId := 'abcd-1234';
      answer := client.Deliver(job);
      CheckEquals('PATCH', LastMethod);
      CheckEquals(0, Pos('logbookId', LastBody), 'PATCH cannot move logbooks');
      CheckEquals(0, Pos('programId', LastBody));
      job.Deleted := True;
      StubResponse := '{"data":{"id":"abcd-1234","deleted":false},"error":null}';
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doRetry, 'HTTP success alone is not a deletion receipt');
      StubResponse := '{"data":{"id":"abcd-1234","deleted":true},"error":null}';
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed);
      job.Deleted := False;
      job.RemoteId := '';
      StubSent := False;
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doUncertain, 'lost POST response is never blindly retried');
      StubSent := True;
      StubStatus := 429;
      StubRetry := '123';
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doRetry);
      CheckTrue(answer.RetrySeconds = 123);
      StubStatus := 500;
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doUncertain, 'server failure may follow creation');
      StubStatus := 201;
      StubResponse := '{"data":{},"error":null}';
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doUncertain, 'creation without ID requires review');
      StubResponse := '<html>invalid response</html>';
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doUncertain);
      StubStatus := 401;
      StubResponse := '{"data":null,"error":{"code":"UNAUTHORIZED","message":"test-secret"}}';
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doFailed);
      CheckEquals('UNAUTHORIZED', answer.ErrorCode);
      CheckEquals(0, Pos('test-secret', answer.ErrorCode));
      job.Deleted := True;
      LastMethod := '';
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed);
      CheckEquals('', LastMethod, 'unsent creation cancelled locally without an API request');
   finally
      client.Free;
   end;
end;

procedure TWRLDeliveryTests.TestDuplicateContact;
var
   client: TWRLClient;
   job: TDeliveryJob;
   answer: TWRLResult;
begin
   BeginTest('a DUPLICATE_CONTACT answer is a delivery; an edit or delete of it is a no-op');
   client := TStubWRLClient.Create('test-secret');
   try
      job := Default(TDeliveryJob);
      job.Key := Key;
      job.Payload := '{"call":"W1AW","freq":14.031}';
      StubSent := True;
      StubRetry := '';
      (* With and without an id in the error body: the same answer, since no
         id field is known; the marker stands in either way. *)
      StubStatus := 409;
      StubResponse := '{"data":null,"error":{"code":"DUPLICATE_CONTACT","message":"exists"}}';
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed, 'already at WRL is delivered');
      CheckEquals('', answer.ErrorCode, 'no failure code');
      CheckEquals(WRL_DUPLICATE_MARKER, answer.RemoteId);
      CheckEquals('POST', LastMethod);
      StubResponse := '{"data":null,"error":{"code":"DUPLICATE_CONTACT","id":"abcd-1234"}}';
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed);
      CheckEquals(WRL_DUPLICATE_MARKER, answer.RemoteId);
      (* Another refusal is still a failure. *)
      StubStatus := 400;
      StubResponse := '{"data":null,"error":{"code":"VALIDATION_ERROR"}}';
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doFailed);
      (* An edit of the marker contact sends nothing and does not fail. *)
      LastMethod := '';
      job.RemoteId := WRL_DUPLICATE_MARKER;
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed, 'edit settles');
      CheckEquals('', answer.ErrorCode);
      CheckEquals(WRL_DUPLICATE_MARKER, answer.RemoteId);
      CheckEquals('', LastMethod, 'nothing was sent');
      job.Deleted := True;
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed, 'delete settles');
      CheckTrue(answer.Deleted);
      CheckEquals('', LastMethod, 'nothing was sent');
   finally
      client.Free;
   end;
   (* The seven old failed rows: failed, no remote id, so a resync queues them
      again (the POST then answers DUPLICATE_CONTACT and settles). *)
   CheckTrue(ResendVerdict(rmUndelivered, True, 'failed', False, True) = rvRequeue);
   CheckTrue(ResendVerdict(rmAll, True, 'failed', False, True) = rvRequeue);
end;

procedure TWRLDeliveryTests.TestAuthenticationGuards;
var
   request: THttpRequest;
begin
   BeginTest('bearer keys cannot be sent over HTTP, redirected or injected into headers');
   request := THttpRequest.Create('http://127.0.0.1:1');
   try
      request.BearerToken := 'test-secret';
      request.AllowInsecure := True;
      CheckFalse(request.Send);
      request.URL := 'https://127.0.0.1:1';
      request.FollowRedirects := True;
      CheckFalse(request.Send);
      request.FollowRedirects := False;
      request.BearerToken := 'test-secret'#13#10'Injected: yes';
      CheckFalse(request.Send);
      CheckEquals(0, Pos('test-secret', request.FailReason));
   finally
      request.Free;
   end;
end;

procedure TWRLDeliveryTests.TestADIFMapping;
var
   body: TJSONData;
   obj: TJSONObject;
begin
   BeginTest('WRL adapts contest-produced ADIF fields without a second contest policy');
   body := GetJSON(UTF8Encode(WRLContactFromADIF(
      '<CALL:4>W1AW<BAND:3>20m<FREQ:6>14.031<MODE:4>MFSK<SUBMODE:3>FT8' +
      '<QSO_DATE:8>20261030<TIME_ON:6>123456<TX_PWR:3>100' +
      '<MY_POTA_REF:15>US-0001,US-0002<POTA_REF:7>US-0003<EOR>', 'N1MM')));
   try
      obj := TJSONObject(body);
      CheckEquals('FT8', obj.Get('mode', UnicodeString('')));
      CheckEquals('N1MM', obj.Get('stationCallsign', UnicodeString('')));
      CheckTrue(obj.Find('freq').JSONType = jtNumber, 'MHz is numeric');
      CheckTrue(obj.Find('txPwr').JSONType = jtString, 'WRL watts is a string');
      CheckEquals(2, obj.Find('myActivities').Count, 'all emitted local park references');
      CheckEquals(1, obj.Find('theirActivities').Count);
      CheckTrue(obj.Find('dxcc') = nil, 'do not send a field absent from the request schema');
   finally
      body.Free;
   end;
end;

(* THE POTA PATH, END TO END: an exchange typed as an operator types it (the
   engine's own parse), the contest's ADIF, then WRL's JSON. WRL gets each park
   WITHOUT its '@location', and its state is the ADIF STATE, else the one state
   every located park names. The ADIF itself is the contest's. *)
procedure TWRLDeliveryTests.TestPOTAActivitiesAndState;
var
   adif: string;

   function CountOf(const aWord, aText: string): integer;
   var
      at: integer;
   begin
      Result := 0;
      at := Pos(aWord, aText);
      while at > 0 do
         begin
         Inc(Result);
         at := Pos(aWord, aText, at + Length(aWord));
         end;
   end;

   function Payload(const aExchange, aExtraADIF: string): TJSONObject;
   var
      rx: ContestExchange;
   begin
      CheckTrue(Enter('K6RB', aExchange, rx), 'accepted: ' + aExchange);
      rx.ceRecordKind := rkQSO;
      rx.ceContest := ContestHandleOf(POTA);
      rx.Callsign := CallString('K6RB');
      rx.QTH.CountryID := 'K';
      rx.tSysTime.qtYear := 26;
      rx.tSysTime.qtMonth := 12;
      rx.tSysTime.qtDay := 22;
      rx.tSysTime.qtHour := 12;
      rx.tSysTime.qtMinute := 30;
      rx.tSysTime.qtSecond := 15;
      (* THE RECORD WRL IS GIVEN: uWRLExternalLogger's own call. Until
         2026-12-22 the test put one together without
         EmitADIFExchangeFields, where POTA writes STATE. *)
      adif := ADIFContactForExternal(rx, Default(TQsoMyFacts), '');
      CheckEquals(1, CountOf('<EOR>', UnicodeUpperCase(adif)), 'one record: ' + adif);
      adif := Copy(adif, 1, Pos('<EOR>', UnicodeUpperCase(adif)) - 1) +
              aExtraADIF + '<EOR>';
      Result := TJSONObject(GetJSON(UTF8Encode(WRLContactFromADIF(adif, 'N1MM'))));
   end;

   function Refs(aObj: TJSONObject; const aSide: string): string;
   var
      list: TJSONArray;
      i: integer;
   begin
      Result := '';
      list := TJSONArray(aObj.Find(aSide));
      for i := 0 to list.Count - 1 do
         begin
         CheckEquals('POTA', string(TJSONObject(list[i]).Get('type', UnicodeString(''))), 'type');
         if i > 0 then
            begin
            Result := Result + ',';
            end;
         Result := Result + string(TJSONObject(list[i]).Get('ref', UnicodeString('')));
         end;
   end;

   function WRLState(aObj: TJSONObject): string;
   begin
      if aObj.Find('state').JSONType = jtNull then
         begin
         Result := '<none>';
         end
      else
         begin
         Result := string(aObj.Get('state', UnicodeString('')));
         end;
   end;

   function ADIFState: string;
   var
      fields: TADIFFieldList;
   begin
      ParseADIFFieldsList(adif, fields);
      Result := ADIFFieldValue(fields, 'STATE');
      if Result = '' then
         begin
         Result := '<none>';
         end;
   end;

var
   obj: TJSONObject;
begin
   BeginTest('WRL: POTA refs lose their location; the state is the ADIF STATE, else the parks location');
   SetUpSession(POTA, ['K', 'VE'], '');
   try
      (* A STATE TYPED IN THE EXCHANGE IS THE ADIF STATE (NY4I, 2026-12-22),
         with a park or without one, and WRL takes it from there. *)
      obj := Payload('599 OH', '');
      try
         CheckEquals('OH', ADIFState, 'ADIF: a typed hunter state');
         CheckEquals('OH', WRLState(obj), 'WRL: the same');
         CheckEquals('', Refs(obj, 'theirActivities'), 'no park');
      finally
         obj.Free;
      end;

      obj := Payload('599 US-1880 FL', '');
      try
         CheckEquals('FL', ADIFState, 'ADIF: a park and a typed state');
         CheckEquals('US-1880', Refs(obj, 'theirActivities'));
         CheckEquals('FL', WRLState(obj));
      finally
         obj.Free;
      end;

      (* A SECTION IS NOT A STATE: nothing is written for it. *)
      obj := Payload('599 EMA', '');
      try
         CheckEquals('<none>', ADIFState, 'ADIF: a section is no STATE');
      finally
         obj.Free;
      end;

      obj := Payload('599 US-4562@US-CA', '');
      try
         CheckTrue(Pos('<POTA_REF:13>US-4562@US-CA', adif) > 0, 'the ADIF keeps the location: ' + adif);
         CheckEquals('CA', ADIFState, 'and its state is the contact''s (NY4I, 2026-12-26)');
         CheckEquals('US-4562', Refs(obj, 'theirActivities'), 'WRL: the park alone');
         CheckEquals('CA', WRLState(obj), 'WRL: the state the location names');
      finally
         obj.Free;
      end;

      obj := Payload('599 US-1234 US-4562@US-CA', '');
      try
         CheckEquals('US-1234,US-4562', Refs(obj, 'theirActivities'), 'a two-fer, in order');
         CheckEquals('CA', WRLState(obj), 'the located one names it');
      finally
         obj.Free;
      end;

      obj := Payload('599 US-4562@US-CA US-3000@US-OR', '');
      try
         CheckEquals('US-4562,US-3000', Refs(obj, 'theirActivities'));
         CheckEquals('<none>', WRLState(obj), 'two states: none, never a guess');
      finally
         obj.Free;
      end;

      (* THE ADIF STATE WINS: a record that has one keeps it. *)
      obj := Payload('599 US-4562@US-CA NV', '');
      try
         CheckEquals('NV', WRLState(obj), 'ADIF STATE first');
      finally
         obj.Free;
      end;

      (* MY SIDE: MY_POTA_REF is a list; each park alone, location dropped. *)
      obj := Payload('599 US-1880', '<MY_POTA_REF:21>US-1234,US-9876@US-NY');
      try
         CheckEquals('US-1234,US-9876', Refs(obj, 'myActivities'), 'my two-fer');
         CheckEquals('US-1880', Refs(obj, 'theirActivities'), 'both sides');
         CheckEquals(2, obj.Find('myActivities').Count);
      finally
         obj.Free;
      end;
   finally
      RestoreSession;
   end;
end;

(* NY4I, 2026-12-22: WRL takes 7 per side; send the first 7 and say so. *)
procedure TWRLDeliveryTests.TestMoreThanSevenActivities;
var
   obj: TJSONObject;
   job: TDeliveryJob;
   client: TWRLClient;
   answer: TWRLResult;
   body: TJSONData;
   adif, parks, first7: string;
   i: integer;
begin
   BeginTest('WRL: more than 7 references on a side send the first 7 and say so');
   parks := '';
   first7 := '';
   for i := 1 to 8 do
      begin
      if i > 1 then
         begin
         parks := parks + ',';
         end;
      parks := parks + 'US-' + IntToStr(1000 + i);
      if i = 7 then
         begin
         first7 := parks;
         end;
      end;
   adif := '<CALL:4>K6RB<BAND:3>20m<FREQ:6>14.031<MODE:2>CW' +
           '<QSO_DATE:8>20261222<TIME_ON:6>123015<POTA_REF:' + IntToStr(Length(parks)) + '>' +
           parks + '<MY_POTA_REF:7>US-0001<EOR>';
   obj := TJSONObject(GetJSON(UTF8Encode(WRLContactFromADIF(adif, 'N1MM'))));
   try
      CheckEquals(7, obj.Find('theirActivities').Count, 'seven sent');
      CheckEquals('US-1007', string(TJSONObject(TJSONArray(obj.Find('theirActivities'))[6]).Get('ref', UnicodeString(''))),
                  'the seventh, in order');
      CheckEquals(1, obj.Find('myActivities').Count, 'the other side is its own count');
      CheckEquals(1, obj.Get('activitiesLeftOut', 0), 'one left out, noted for the client');
   finally
      obj.Free;
   end;

   client := TStubWRLClient.Create('test-secret');
   try
      job := Default(TDeliveryJob);
      job.Key := Key;
      job.Payload := WRLContactFromADIF(adif, 'N1MM');
      StubSent := True;
      StubStatus := 201;
      StubRetry := '';
      StubResponse := '{"data":{"id":"abcd-1234"},"error":null}';
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed, 'the contact is still sent');
      CheckEquals(Format(SWRLActivitiesLeftOut, [1, 'K6RB']), answer.OperatorNotice, 'and the status says so');
      body := GetJSON(UTF8Encode(LastBody));
      try
         CheckEquals(0, Pos('activitiesLeftOut', LastBody), 'the note is never sent to WRL');
         CheckEquals(7, TJSONObject(body).Find('theirActivities').Count, 'seven on the wire');
      finally
         body.Free;
      end;
      job.Payload := WRLContactFromADIF(Copy(adif, 1, Pos('<POTA_REF', adif) - 1) + '<EOR>', 'N1MM');
      answer := client.Deliver(job);
      CheckEquals('', answer.OperatorNotice, 'nothing left out, nothing said');
   finally
      client.Free;
   end;
   CheckEquals('US-1001,US-1002,US-1003,US-1004,US-1005,US-1006,US-1007', first7, 'the first seven');
end;

procedure TWRLDeliveryTests.TestNotesCarryTheExchange;
const
   BASE = '<CALL:4>W1AW<BAND:3>20m<FREQ:6>14.031<MODE:2>CW' +
      '<QSO_DATE:8>20261030<TIME_ON:6>123456';
var
   longText: string;

   function Notes(const aExtra: string): string;
   var
      body: TJSONData;
      node: TJSONData;
   begin
      body := GetJSON(UTF8Encode(WRLContactFromADIF(BASE + aExtra + '<EOR>', 'N1MM')));
      try
         node := TJSONObject(body).Find('notes');
         if (node = nil) or (node.JSONType = jtNull) then
            begin
            Result := '<none>';
            end
         else
            begin
            Result := node.AsString;
            end;
      finally
         body.Free;
      end;
   end;

begin
   BeginTest('notes carry the contest exchange; no contest data leaves them as the comment');
   CheckEquals('<none>', Notes(''), 'no comment, no contest: null as before');
   CheckEquals('hello', Notes('<COMMENT:5>hello'), 'comment alone is unchanged');
   CheckEquals('CQ-WW-CW: sent 5NN 05, rcvd 5NN 14',
      Notes('<CONTEST_ID:8>CQ-WW-CW<STX_STRING:6>5NN 05<SRX_STRING:6>5NN 14'));
   CheckEquals('hello | CQ-WW-CW: sent 5NN 05, rcvd 5NN 14',
      Notes('<COMMENT:5>hello<CONTEST_ID:8>CQ-WW-CW<STX_STRING:6>5NN 05<SRX_STRING:6>5NN 14'));
   CheckEquals('ARRL-DX-CW: rcvd 5NN 100',
      Notes('<CONTEST_ID:10>ARRL-DX-CW<SRX_STRING:7>5NN 100'));
   (* 1999 ASCII then a two-unit character: 2000 code points, so it stays. *)
   longText := StringOfChar('a', 1999) + #$D83D#$DE00 + 'zz';
   CheckEquals(2000, Length(WRLNotesLimit(StringOfChar('a', 2005))), 'ASCII cut at 2000');
   CheckEquals(1999 + 2, Length(WRLNotesLimit(longText)),
      'a surrogate pair at the boundary is kept whole and counts once');
   longText := StringOfChar('a', 2000) + #$D83D#$DE00;
   CheckEquals(2000, Length(WRLNotesLimit(longText)), 'a pair past 2000 is dropped whole');
   CheckEquals(2000, Length(WRLNotesLimit(StringOfChar('a', 2000))), 'exactly 2000 is kept');
end;

procedure TWRLDeliveryTests.TestSavedContactCapture;
var
   repository: TLogRepository;
   service: TWRLExternalLogger;
   rec: ContestExchange;
   rowId: Int64;
   q: TSQLQuery;
begin
   BeginTest('only the original computer captures delivery and failed capture preserves the QSO');
   OpenFixture;
   repository := TLogRepository.Create(FDatabase);
   service := TWRLExternalLogger.Create('account', 'book', 'test-secret', 'A', True);
   try
      rec := Default(ContestExchange);
      rec.Callsign := 'W1AW';
      rec.ceComputerID := 'B';
      rec.ceRecordKind := rkQSO;
      rec.ceQSO_Deleted := True;
      rowId := repository.SaveQSO(rec);
      service.CaptureSavedQso(FDatabase, repository, rowId, True);
      q := TSQLQuery.Create(nil);
      try
         q.Database := FDatabase.Connection;
         q.Transaction := FDatabase.Transaction;
         q.SQL.Text := 'SELECT COUNT(*) FROM external_delivery';
         q.Open;
         CheckEquals(0, q.Fields[0].AsInteger, 'receiving another computer''s row cannot upload it');
         q.Close;
         rec.ceComputerID := 'A';
         rowId := repository.SaveQSO(rec);
         service.CaptureSavedQso(FDatabase, repository, rowId, False);
         q.Open;
         CheckEquals(0, q.Fields[0].AsInteger, 'an old row is not implicitly backfilled');
         q.Close;
         service.CaptureSavedQso(FDatabase, repository, rowId, True);
         q.Open;
         CheckEquals(1, q.Fields[0].AsInteger, 'a locally created row is tracked');
         q.Close;
         FDatabase.Transaction.Commit;
         service.Free;
         service := TWRLExternalLogger.Create('account', 'book', '', 'A', True);
         rowId := repository.SaveQSO(rec);
         service.CaptureSavedQso(FDatabase, repository, rowId, True);
         q.Open;
         CheckEquals(2, q.Fields[0].AsInteger,
            'a temporarily unavailable API key must not discard pending contacts');
         q.Close;
         FDatabase.Transaction.Commit;
         FDatabase.Connection.ExecuteDirect('CREATE TRIGGER fail_delivery ' +
            'BEFORE INSERT ON external_delivery BEGIN ' +
            'SELECT RAISE(ABORT, ''injected delivery failure''); END');
         repository.Free;
         repository := TLogRepository.Create(FDatabase);
         rowId := repository.SaveQSO(rec);
         service.CaptureSavedQso(FDatabase, repository, rowId, True);
         FDatabase.Transaction.Commit;
         CheckTrue(repository.LoadQSO(rowId, rec), 'payload failure must not roll back the contact');
         rowId := repository.SaveQSO(rec);
         FDatabase.Transaction.Commit;
         CheckTrue(repository.LoadQSO(rowId, rec), 'subsequent contacts still save through the same repository');
         q.SQL.Text := 'SELECT value FROM session_state WHERE key = ''external_delivery_gap''';
         q.Open;
         CheckFalse(q.EOF, 'the synchronization gap survives restart');
      finally
         q.Free;
      end;
   finally
      service.Free;
      repository.Free;
      CloseFixture;
   end;
end;

procedure TWRLDeliveryTests.TestClearingFields;
var
   client: TWRLClient;
   job: TDeliveryJob;
   answer: TWRLResult;
begin
   BeginTest('unsupported field clearing cannot silently leave stale WRL data');
   client := TStubWRLClient.Create('test-secret');
   try
      job := Default(TDeliveryJob);
      job.Key := Key;
      job.RemoteId := 'abcd-1234';
      job.Payload := '{"gridsquare":null}';
      job.ConfirmedPayload := '{"gridsquare":"FN31"}';
      LastMethod := '';
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doFailed);
      CheckEquals('FIELD_CLEAR_UNSUPPORTED', answer.ErrorCode);
      CheckEquals('', LastMethod, 'do not make a request known to be incomplete');
   finally
      client.Free;
   end;
end;

procedure TWRLDeliveryTests.TestSecretType;
var
   settings: TR4WSettings;
begin
   BeginTest('the WRL API key follows the common secret-storage contract');
   settings := TR4WSettings.Create;
   try
      CheckTrue(settings.CommandIsSecret('EXTERNAL LOGGER API KEY'));
      CheckFalse(settings.CommandIsSecret('EXTERNAL LOGGER LOGBOOK ID'));
   finally
      settings.Free;
   end;
end;

procedure TWRLDeliveryTests.TestWorkerEditDuringHTTP;
var
   worker: TWRLWorker;
   deadline: QWord;
   state: string;
begin
   BeginTest('a slow POST holds no database lock and a saved edit follows it as PATCH');
   OpenFixture;
   worker := nil;
   StubInFlight := TEvent.Create(nil, True, False, '');
   StubRelease := TEvent.Create(nil, True, False, '');
   try
      FDelivery.Enqueue(Key, '{"call":"W1AW"}', False);
      FDatabase.Transaction.Commit;
      StubSent := True;
      StubStatus := 201;
      StubRetry := '';
      StubResponse := '{"data":{"id":"abcd-1234"},"error":null}';
      StubMethods := '';
      worker := TStubWRLWorker.Create(FFileName, 'account', 'test-secret');
      worker.Start;
      CheckTrue(StubInFlight.WaitFor(5000) = wrSignaled, 'POST reaches the worker');
      FDelivery.Enqueue(Key, '{"call":"W2AW"}', False);
      FDatabase.Transaction.Commit;
      CheckEquals('inflight', Field('state'), 'main connection can save while HTTP waits');
      FDatabase.Transaction.Commit;
      StubRelease.SetEvent;
      deadline := GetTickCount64 + 5000;
      repeat
         state := Field('state');
         FDatabase.Transaction.Commit;
         if state = 'synced' then
            begin
            Break;
            end;
         Sleep(10);
      until GetTickCount64 >= deadline;
      CheckEquals('synced', state);
      worker.Free;
      worker := nil;
      CheckEquals('POST PATCH ', StubMethods, 'no overlapping or repeated creation');
      CheckEquals('2', Field('confirmed_revision'));
   finally
      StubRelease.SetEvent;
      worker.Free;
      FreeAndNil(StubRelease);
      FreeAndNil(StubInFlight);
      CloseFixture;
   end;
end;

procedure TWRLDeliveryTests.TestNoticeForgetOwner;
var
   worker: TNoticeProbeWorker;
   probe: TNoticeProbe;
   poster, forgetter: TProbeThread;
begin
   BeginTest('ForgetOwner waits for a notice callback in flight, and none fires after it returns');
   worker := TNoticeProbeWorker.Create('', 'account', 'test-secret');
   probe := TNoticeProbe.Create;
   poster := nil;
   forgetter := nil;
   try
      worker.OnNotice := probe.Callback;
      poster := TProbeThread.Create(worker, probe, paPost);
      CheckTrue(probe.Entered.WaitFor(5000) = wrSignaled, 'the callback is in flight');
      forgetter := TProbeThread.Create(worker, probe, paForget);
      CheckTrue(forgetter.Done.WaitFor(300) = wrTimeout,
         'ForgetOwner is held back by the call in flight');
      probe.Release.SetEvent;
      CheckTrue(forgetter.Done.WaitFor(5000) = wrSignaled, 'ForgetOwner returns once it finished');
      CheckTrue(forgetter.ReturnedWhenFinished,
         'the callback had returned before ForgetOwner did');
      CheckTrue(poster.Done.WaitFor(5000) = wrSignaled, 'the notice post completed');
      (* The stalled worker keeps running after the owner let go: a further
         notice is recorded for nobody and calls nothing. *)
      CheckEquals('FIRST', worker.TakeNotice, 'the notice was recorded');
      worker.Post('AFTER');
      CheckEquals(1, probe.Calls, 'no callback after ForgetOwner returned');
   finally
      probe.Release.SetEvent;
      forgetter.Free;
      poster.Free;
      probe.Free;
      worker.Free;
   end;
end;

procedure TWRLDeliveryTests.TestFullContactAndCaptureCost;
var
   repository: TLogRepository;
   service: TWRLExternalLogger;
   rec: ContestExchange;
   facts: TQsoMyFacts;
   rowId: Int64;
   body: TJSONData;
   start, baselineMs, deliveryMs: QWord;
   i: integer;
begin
   BeginTest('a saved contact uses the complete contest/export pipeline');
   OpenFixture;
   repository := TLogRepository.Create(FDatabase);
   service := TWRLExternalLogger.Create('account', 'book', 'test-secret', 'A', True);
   try
      rec := Default(ContestExchange);
      rec.Callsign := 'W1AW';
      rec.ceComputerID := 'A';
      rec.ceRecordKind := rkQSO;
      rec.ceContest := ContestHandleOf(GENERALQSO);
      rec.Band := Band20;
      rec.Mode := CW;
      rec.ExtMode := eCW;
      rec.Frequency := 14031000;
      rec.RSTSent := 599;
      rec.RSTReceived := 599;
      rec.tSysTime.qtYear := 26;
      rec.tSysTime.qtMonth := 10;
      rec.tSysTime.qtDay := 30;
      rec.tSysTime.qtHour := 12;
      facts := NotCapturedMyFacts;
      facts.Source := mfsLogged;
      facts.Call := 'NY4I';
      repository.SetNextMyFacts(facts);
      rowId := repository.SaveQSO(rec);
      service.CaptureSavedQso(FDatabase, repository, rowId, True);
      FDatabase.Transaction.Commit;
      CheckEquals('pending', Field('state'));
      body := GetJSON(UTF8Encode(Field('payload')));
      try
         CheckEquals('W1AW', TJSONObject(body).Get('call', UnicodeString('')));
         CheckEquals('NY4I', TJSONObject(body).Get('stationCallsign', UnicodeString('')));
         CheckEquals('CW', TJSONObject(body).Get('mode', UnicodeString('')));
      finally
         body.Free;
      end;
      FDatabase.Transaction.Commit;
      start := GetTickCount64;
      for i := 1 to 100 do
         begin
         repository.SetNextMyFacts(facts);
         repository.SaveQSO(rec);
         FDatabase.Transaction.Commit;
         end;
      baselineMs := GetTickCount64 - start;
      start := GetTickCount64;
      for i := 1 to 100 do
         begin
         repository.SetNextMyFacts(facts);
         rowId := repository.SaveQSO(rec);
         service.CaptureSavedQso(FDatabase, repository, rowId, True);
         FDatabase.Transaction.Commit;
         end;
      deliveryMs := GetTickCount64 - start;
      WriteLn('WRL capture measurement (100 local QSO commits): baseline=', baselineMs,
         'ms; with delivery intent=', deliveryMs, 'ms');
   finally
      service.Free;
      repository.Free;
      CloseFixture;
   end;
end;

procedure TWRLDeliveryTests.TestMinimalPatch;
var
   client: TWRLClient;
   job: TDeliveryJob;
   answer: TWRLResult;
   body: TJSONData;
begin
   BeginTest('PATCH preserves unrelated remote changes and skips unchanged snapshots');
   client := TStubWRLClient.Create('test-secret');
   try
      job := Default(TDeliveryJob);
      job.Key := Key;
      job.RemoteId := 'abcd-1234';
      job.ConfirmedPayload := '{"call":"W1AW","freq":14.031,"name":"Alice"}';
      job.Payload := '{"call":"W1AW","freq":14.041,"name":"Alice"}';
      StubSent := True;
      StubStatus := 200;
      StubResponse := '{"data":{"id":"abcd-1234"},"error":null}';
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed);
      body := GetJSON(UTF8Encode(LastBody));
      try
         CheckEquals(1, body.Count);
         CheckTrue(TJSONObject(body).Find('freq') <> nil);
      finally
         body.Free;
      end;
      LastMethod := '';
      job.Payload := job.ConfirmedPayload;
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed);
      CheckEquals('', LastMethod, 'no API call or quota cost when local values are unchanged');
   finally
      client.Free;
   end;
end;

(* last_sent IS WRITTEN WHEN THE DESTINATION ANSWERED -- confirmed or failed --
  and by nothing else: not a retry, not a stale completion. SQLite's clock is
  UTC, so the value is compared with this machine's UTC now. *)
procedure TWRLDeliveryTests.TestLastSent;
var
   job, stale: TDeliveryJob;
   before, sent: Int64;
begin
   BeginTest('last_sent records when the destination answered, in UTC');
   OpenFixture;
   try
      before := DateTimeToUnix(Now, False);
      FDelivery.Enqueue(Key, '{}', False);
      CheckEquals('0', Field('last_sent'), 'a new row has never been answered');
      CheckTrue(FDelivery.Claim('WRL', 'account', 0, job));
      FDelivery.Complete(job, doRetry, '', 'NETWORK', 'request', 0);
      CheckEquals('0', Field('last_sent'), 'a retry is not an answer');

      CheckTrue(FDelivery.Claim('WRL', 'account', 0, job));
      stale := job;
      FDelivery.Complete(job, doFailed, '', 'BAD_CALL', 'request', 0);
      CheckEquals('failed', Field('state'));
      sent := StrToInt64(Field('last_sent'));
      CheckTrue((sent >= before - 5) and (sent <= DateTimeToUnix(Now, False) + 5),
         'a failure is an answer, stamped UTC now (got ' + IntToStr(sent) + ')');

      FDatabase.Connection.ExecuteDirect('UPDATE external_delivery SET last_sent = 1');
      FDelivery.Complete(stale, doConfirmed, 'abcd-1234', '', 'request', 0);
      CheckEquals('1', Field('last_sent'), 'a stale completion does not move it');

      FDelivery.Enqueue(Key, '{"call":"W1AW"}', False);
      CheckEquals('1', Field('last_sent'), 'a new revision keeps the last answer');
      CheckTrue(FDelivery.Claim('WRL', 'account', 0, job));
      FDelivery.Complete(job, doConfirmed, 'abcd-1234', '', 'request', 0);
      CheckEquals('synced', Field('state'));
      CheckTrue(StrToInt64(Field('last_sent')) >= before - 5, 'a confirmation is an answer');
   finally
      CloseFixture;
   end;
end;

(* EDIT QSO'S READ: EVERY delivery of a qso row, joined through its guid, read
  from the FILE on its own connection -- so only what is committed -- in key
  order, and the row texts the delivery window shows, in every state. *)
procedure TWRLDeliveryTests.TestStatusOfQso;
var
   repository: TLogRepository;
   rec: ContestExchange;
   tracked, untracked: Int64;
   guid: string;
   q: TSQLQuery;
   statuses: TDeliveryStatusList;
   status: TDeliveryStatus;
   job: TDeliveryJob;
   other: TDeliveryKey;
   cells: TStringList;
begin
   BeginTest('Edit QSO reads every delivery of one QSO through its guid');
   OpenFixture;
   repository := TLogRepository.Create(FDatabase);
   cells := TStringList.Create;
   try
      rec := Default(ContestExchange);
      rec.Callsign := 'W1AW';
      rec.ceRecordKind := rkQSO;
      tracked := repository.SaveQSO(rec);
      untracked := repository.SaveQSO(rec);
      q := TSQLQuery.Create(nil);
      try
         q.Database := FDatabase.Connection;
         q.Transaction := FDatabase.Transaction;
         q.SQL.Text := 'SELECT guid FROM qso WHERE id = :id';
         q.ParamByName('id').AsLargeInt := tracked;
         q.Open;
         guid := UTF8Decode(q.Fields[0].AsUTF8String);
         q.Close;
      finally
         q.Free;
      end;
      FDelivery.Enqueue(Key(guid), '{}', False);
      CheckFalse(ExternalDeliveryStatusesOfQso(FFileName, tracked, statuses),
         'an uncommitted row is not shown');
      CheckEquals(0, Length(statuses));
      FDatabase.Transaction.Commit;

      CheckTrue(ExternalDeliveryStatusesOfQso(FFileName, tracked, statuses));
      CheckEquals(1, Length(statuses));
      CheckEquals('WRL', statuses[0].Logger);
      CheckEquals('account', statuses[0].Account);
      CheckEquals('book', statuses[0].Logbook);
      CheckEquals('pending', statuses[0].State);
      CheckTrue(statuses[0].LastSent = 0, 'never answered');
      (* A bare 'WRL' key (a log from before definitions) is named by the
         provider's registered DisplayName. *)
      DeliveryRowCells(statuses[0], nil, cells);
      CheckEquals(DELIVERY_COLUMNS, cells.Count);
      CheckEquals('World Radio League', string(cells[DELIVERY_COL_LOGGER]));
      CheckEquals('pending', string(cells[DELIVERY_COL_STATUS]));
      CheckEquals('Not sent yet', string(cells[DELIVERY_COL_LAST_SENT]));

      CheckFalse(ExternalDeliveryStatusesOfQso(FFileName, untracked, statuses),
         'a QSO with no delivery row has none');
      CheckEquals(0, Length(statuses), 'and the button is hidden');

      CheckTrue(FDelivery.Claim('WRL', 'account', 0, job));
      FDelivery.Complete(job, doFailed, '', 'BAD_CALL', 'request', 0);
      FDatabase.Connection.ExecuteDirect('UPDATE external_delivery SET last_sent = 1793458800');
      FDatabase.Transaction.Commit;
      CheckTrue(ExternalDeliveryStatusesOfQso(FFileName, tracked, statuses));
      CheckEquals('failed', statuses[0].State);
      CheckEquals('BAD_CALL', statuses[0].ErrorCode);
      (* 1793458800 is 2026-10-31 15:00:00 UTC, shown as UTC on any machine. *)
      DeliveryRowCells(statuses[0], nil, cells);
      CheckEquals('failed (BAD_CALL)', string(cells[DELIVERY_COL_STATUS]));
      CheckEquals('2026-10-31 15:00', string(cells[DELIVERY_COL_LAST_SENT]));

      (* A SECOND DESTINATION of the same QSO: both rows come back, in key
         order (logger, account, logbook) -- 'book' before 'new-book' --
         whichever answered last. The old read returned one of them. *)
      other := Key(guid);
      other.Logbook := 'new-book';
      FDelivery.Enqueue(other, '{}', False);
      FDatabase.Connection.ExecuteDirect('UPDATE external_delivery SET state = ''synced'', ' +
         'last_sent = 1793462400 WHERE logbook = ''new-book''');
      FDatabase.Transaction.Commit;
      CheckTrue(ExternalDeliveryStatusesOfQso(FFileName, tracked, statuses));
      CheckEquals(2, Length(statuses), 'every destination, not the one answered last');
      CheckEquals('book', statuses[0].Logbook);
      CheckEquals('failed', statuses[0].State);
      CheckEquals('new-book', statuses[1].Logbook);
      CheckEquals('synced', statuses[1].State);
      DeliveryRowCells(statuses[1], nil, cells);
      CheckEquals('up to date', string(cells[DELIVERY_COL_STATUS]));
      CheckEquals('2026-10-31 16:00', string(cells[DELIVERY_COL_LAST_SENT]));

      status := statuses[1];
      status.State := 'inflight';
      CheckEquals('sending', DeliveryStateText(status));
      status.State := 'uncertain';
      CheckEquals('uncertain', DeliveryStateText(status));
      status.State := 'failed';
      status.ErrorCode := '';
      CheckEquals('failed', DeliveryStateText(status));
      status.State := 'someday';
      CheckEquals('someday', DeliveryStateText(status), 'an unknown state is shown as stored');
   finally
      cells.Free;
      repository.Free;
      CloseFixture;
   end;
end;

(* A DESTINATION THAT GIVES NO REPLY (DXKeeper, AC Log) STILL APPEARS in Edit
  QSO's window, and says only what is known: 'handed off (not confirmed)', or
  the failure's code -- never 'up to date'. The row is made from the QSO's
  network key (session_id, session_seq), which is all the sender thread holds,
  and a key that names no QSO, or (0, 0), writes nothing. A 'pending' row that
  carries a code is a retry. The same stored state 'synced' reads 'up to date'
  for a destination that does confirm. *)
procedure TWRLDeliveryTests.TestHandOffRecords;
var
   repository: TLogRepository;
   rec: ContestExchange;
   tracked, other: Int64;
   handOff: TExternalHandOff;
   statuses: TDeliveryStatusList;
   status: TDeliveryStatus;
   registration: TExternalLoggerRegistration;
begin
   BeginTest('A destination with no reply leaves a hand-off record, worded as a hand-off');
   OpenFixture;
   repository := TLogRepository.Create(FDatabase);
   handOff := TExternalHandOff.Create;
   try
      rec := Default(ContestExchange);
      rec.Callsign := 'W1AW';
      rec.ceRecordKind := rkQSO;
      rec.ceQSOID1 := 1111;
      rec.ceQSOID2 := 2222;
      tracked := repository.SaveQSO(rec);
      rec.ceQSOID2 := 3333;
      other := repository.SaveQSO(rec);

      handOff.Logger := 'DXKEEPER/definition/fingerprint';
      handOff.Account := 'localhost';
      handOff.Logbook := '52001';
      handOff.SessionId := 1111;
      handOff.SessionSeq := 2222;
      handOff.Delivered := True;
      CheckTrue(FDelivery.RecordHandOff(handOff), 'the QSO is found by its key');
      FDatabase.Transaction.Commit;
      CheckTrue(ExternalDeliveryStatusesOfQso(FFileName, tracked, statuses));
      CheckEquals(1, Length(statuses));
      CheckEquals('synced', statuses[0].State);
      CheckEquals('', statuses[0].ErrorCode);
      CheckTrue(statuses[0].LastSent > 0, 'the command was written just now');
      CheckFalse(ExternalDeliveryStatusesOfQso(FFileName, other, statuses),
         'the other QSO of the session has no row');
      CheckTrue(FindExternalLoggerRegistration('DXKEEPER', registration));
      CheckTrue(registration.HandOffOnly, 'DXKeeper declares itself hand-off only');
      CheckTrue(FindExternalLoggerRegistration('ACLOG', registration));
      CheckTrue(registration.HandOffOnly, 'AC Log declares itself hand-off only');
      CheckTrue(FindExternalLoggerRegistration('WRL', registration));
      CheckFalse(registration.HandOffOnly, 'a confirming destination does not');

      CheckTrue(ExternalDeliveryStatusesOfQso(FFileName, tracked, statuses));
      status := statuses[0];
      CheckEquals('handed off (not confirmed)', DeliveryStateText(status));
      status.Logger := 'ACLOG/definition/fingerprint';
      CheckEquals('handed off (not confirmed)', DeliveryStateText(status));
      status.Logger := 'WRL';
      CheckEquals('up to date', DeliveryStateText(status),
         'the same stored state, a destination that confirms');
      status.State := 'pending';
      status.ErrorCode := 'WRL_RATE_LIMITED';
      CheckEquals('retrying (WRL_RATE_LIMITED)', DeliveryStateText(status));
      status.ErrorCode := '';
      CheckEquals('pending', DeliveryStateText(status));

      (* A second hand-off of the same QSO and destination UPDATES the row. *)
      handOff.Delivered := False;
      handOff.ErrorCode := 'DXKEEPER_NOT_DELIVERED';
      CheckTrue(FDelivery.RecordHandOff(handOff));
      FDatabase.Transaction.Commit;
      CheckTrue(ExternalDeliveryStatusesOfQso(FFileName, tracked, statuses));
      CheckEquals(1, Length(statuses), 'one row per QSO and destination');
      CheckEquals('failed', statuses[0].State);
      (* The code has words now (2026-11-25): the operator reads why, not the
         code. *)
      CheckEquals(1, Pos('failed: DXKeeper did not answer', DeliveryStateText(statuses[0])),
                  'a failed hand-off says DXKeeper did not answer: ' + DeliveryStateText(statuses[0]));

      handOff.SessionSeq := 9999;
      CheckFalse(FDelivery.RecordHandOff(handOff), 'no QSO carries that key');
      handOff.SessionId := 0;
      handOff.SessionSeq := 0;
      CheckFalse(FDelivery.RecordHandOff(handOff), '(0, 0) names no QSO');
      FDatabase.Transaction.Commit;
   finally
      handOff.Free;
      repository.Free;
      CloseFixture;
   end;
end;

(* TWO LOGGERS ON ONE QSO, as the delivery window names them: each row's key
  is <provider>/<definition id>/<fingerprint>, and the window shows the NAME
  the operator gave that definition. A definition since removed falls back
  to the provider's DisplayName, an unregistered provider to its id. *)
procedure TWRLDeliveryTests.TestDeliveryRowsNameTheirLoggers;
var
   repository: TLogRepository;
   rec: ContestExchange;
   tracked: Int64;
   guid: string;
   q: TSQLQuery;
   statuses: TDeliveryStatusList;
   config: TExternalLoggerConfig;
   wrl, clublog: TExternalLoggerDefinition;
   first, second: TDeliveryKey;
   cells: TStringList;
   removedId: string;
begin
   BeginTest('The delivery window lists two loggers by their names');
   OpenFixture;
   repository := TLogRepository.Create(FDatabase);
   config := TExternalLoggerConfig.Create;
   cells := TStringList.Create;
   try
      wrl := TExternalLoggerDefinition.Create;
      wrl.Name := 'WRL contest log';
      wrl.ProviderId := 'WRL';
      config.Definitions.Add(wrl);
      clublog := TExternalLoggerDefinition.Create;
      clublog.Name := 'Club Log main';
      clublog.ProviderId := 'CLUBLOG';
      config.Definitions.Add(clublog);

      rec := Default(ContestExchange);
      rec.Callsign := 'W1AW';
      rec.ceRecordKind := rkQSO;
      tracked := repository.SaveQSO(rec);
      q := TSQLQuery.Create(nil);
      try
         q.Database := FDatabase.Connection;
         q.Transaction := FDatabase.Transaction;
         q.SQL.Text := 'SELECT guid FROM qso WHERE id = :id';
         q.ParamByName('id').AsLargeInt := tracked;
         q.Open;
         guid := UTF8Decode(q.Fields[0].AsUTF8String);
         q.Close;
      finally
         q.Free;
      end;

      first := Key(guid);
      first.Logger := wrl.DeliveryId;
      second := Key(guid);
      second.Logger := clublog.DeliveryId;
      FDelivery.Enqueue(first, '{}', False);
      FDelivery.Enqueue(second, '{}', False);
      FDatabase.Transaction.Commit;

      CheckTrue(ExternalDeliveryStatusesOfQso(FFileName, tracked, statuses));
      CheckEquals(2, Length(statuses), 'one row per logger');
      (* Key order: the logger column, so 'CLUBLOG/...' before 'WRL/...'. *)
      CheckEquals(clublog.DeliveryId, statuses[0].Logger);
      CheckEquals(wrl.DeliveryId, statuses[1].Logger);

      DeliveryRowCells(statuses[0], config, cells);
      CheckEquals('Club Log main', string(cells[DELIVERY_COL_LOGGER]));
      DeliveryRowCells(statuses[1], config, cells);
      CheckEquals('WRL contest log', string(cells[DELIVERY_COL_LOGGER]));
      CheckEquals('pending', string(cells[DELIVERY_COL_STATUS]));

      CheckEquals('WRL contest log', DeliveryLoggerName(wrl.DeliveryId, config));
      CheckEquals('World Radio League', DeliveryLoggerName(wrl.DeliveryId, nil),
         'no definitions: the provider''s name');
      removedId := wrl.Id;
      config.RemoveDefinition(removedId);
      CheckEquals('World Radio League', DeliveryLoggerName(statuses[1].Logger, config),
         'a removed definition: the provider''s name');
      CheckEquals('World Radio League', DeliveryLoggerName('WRL', config),
         'a bare provider key from an older log');
      CheckEquals('NOSUCH', DeliveryLoggerName('NOSUCH/def/fp', config),
         'an unregistered provider: its id');
   finally
      cells.Free;
      config.Free;
      repository.Free;
      CloseFixture;
   end;
end;

function DeliveryColumns(aDatabase: TLogDatabase): string;
var
   q: TSQLQuery;
begin
   Result := '';
   q := TSQLQuery.Create(nil);
   try
      q.Database := aDatabase.Connection;
      q.Transaction := aDatabase.Transaction;
      q.UsePrimaryKeyAsKey := False;
      q.SQL.Text := 'SELECT name FROM pragma_table_info(''external_delivery'') ORDER BY cid';
      q.Open;
      while not q.EOF do
         begin
         Result := Result + UTF8Decode(q.Fields[0].AsUTF8String) + ' ';
         q.Next;
         end;
      q.Close;
   finally
      q.Free;
   end;
end;

(* last_sent ARRIVED INSIDE SCHEMA 5, so a log a development build already
  stamped 5 lacks it. The fixture is that log exactly: the table as its DDL
  stood before the column (a literal here, on purpose -- the constant has
  moved on), one row in it, user_version left at 5. *)
procedure TWRLDeliveryTests.TestLastSentMigration;
var
   fresh: string;
begin
   BeginTest('a schema-5 log from before last_sent gains it on open, once');
   OpenFixture;
   try
      fresh := DeliveryColumns(FDatabase);
      FreeAndNil(FDelivery);
      FDatabase.Connection.ExecuteDirect('DROP TABLE external_delivery');
      FDatabase.Connection.ExecuteDirect(
         'CREATE TABLE external_delivery (' +
         'logger TEXT NOT NULL, account TEXT NOT NULL, logbook TEXT NOT NULL, ' +
         'contact TEXT NOT NULL, remote_id TEXT NOT NULL DEFAULT '''', ' +
         'revision INTEGER NOT NULL, confirmed_revision INTEGER NOT NULL DEFAULT 0, ' +
         'payload TEXT NOT NULL, confirmed_payload TEXT NOT NULL DEFAULT '''', ' +
         'deleted INTEGER NOT NULL DEFAULT 0, ' +
         'state TEXT NOT NULL CHECK(state IN ' +
         '(''pending'',''inflight'',''synced'',''uncertain'',''failed'')), ' +
         'flight_revision INTEGER NOT NULL DEFAULT 0, ' +
         'flight_payload TEXT NOT NULL DEFAULT '''', ' +
         'flight_deleted INTEGER NOT NULL DEFAULT 0, ' +
         'next_attempt INTEGER NOT NULL DEFAULT 0, ' +
         'error_code TEXT NOT NULL DEFAULT '''', request_id TEXT NOT NULL DEFAULT '''', ' +
         'PRIMARY KEY(logger, account, logbook, contact))');
      FDatabase.Connection.ExecuteDirect(LOG_V5_DELIVERY_INDEX);
      FDatabase.Connection.ExecuteDirect(LOG_V5_DELIVERY_CONTACT_INDEX);
      FDatabase.Connection.ExecuteDirect('INSERT INTO external_delivery ' +
         '(logger, account, logbook, contact, revision, payload, state) ' +
         'VALUES (''WRL'', ''account'', ''book'', ''contact'', 1, ''{}'', ''synced'')');
      FDatabase.Connection.ExecuteDirect('PRAGMA user_version = 5');
      FDatabase.Transaction.Commit;
      CheckEquals(0, Pos('last_sent', DeliveryColumns(FDatabase)), 'the fixture lacks the column');
      FDatabase.Close;

      FDatabase.Open(FFileName);
      (* last_sent did not move the number; the same open now also takes the
        log to 6 (issue 298, rcvd_year), so it is stamped current. *)
      CheckEquals(LOG_SCHEMA_VERSION, FDatabase.SchemaVersion, 'stamped current');
      CheckEquals(fresh, DeliveryColumns(FDatabase), 'a migrated table matches a new one');
      CheckEquals('synced', Field('state'), 'the existing row is kept');
      CheckEquals('0', Field('last_sent'), 'and reads as never answered');
      FDatabase.Close;

      FDatabase.Open(FFileName);
      CheckEquals(fresh, DeliveryColumns(FDatabase), 'a second open changes nothing');
   finally
      CloseFixture;
   end;
end;

var
   StandingKnown: boolean;
   StandingSnapshot: TExternalLoggerSnapshot;

(* The test's stand-in for the program's running composite. *)
function TestStanding(const aDeliveryId: string;
                      out aSnapshot: TExternalLoggerSnapshot): boolean;
begin
   aSnapshot := StandingSnapshot;
   Result := StandingKnown;
end;

(* A QSO WITH NO FREQUENCY MUST NOT STOP THE LOGGER (2026-11-24: one QSO logged
   with frequency 0 raised EConvertError in the WRL payload builder, and the
   capture treated it as a storage failure -- it paused WRL, wrote a gap marker
   and left no row for Edit QSO to list). Three things are pinned: the refused
   QSO leaves a FAILED row that names the reason and the logger keeps capturing;
   a REAL storage failure still pauses; and a resync resumes the paused logger,
   creates what the gap missed, marks again what is still refused, queues the
   QSO the operator has since corrected, and never makes a second row. *)
procedure TWRLDeliveryTests.TestNotDeliverableQso;
var
   repository: TLogRepository;
   service: TWRLExternalLogger;
   rec, good: ContestExchange;
   noFreq, fine, gapped: Int64;
   facts: TQsoMyFacts;
   snapshot: TExternalLoggerSnapshot;
   tally: TResendTally;
   refusal: string;
   q: TSQLQuery;
   savedSilent: boolean;
   function RowOf(aRowId: Int64; const aColumn: AnsiString): string;
   begin
      q.Close;
      q.SQL.Text := 'SELECT d.' + aColumn + ' FROM external_delivery d JOIN qso ON ' +
         'qso.guid = d.contact WHERE qso.id = :id';
      q.ParamByName('id').AsLargeInt := aRowId;
      q.Open;
      if q.EOF then
         begin
         Result := '<none>';
         end
      else
         begin
         Result := UTF8Decode(q.Fields[0].AsUTF8String);
         end;
      q.Close;
   end;
   function RowCount: integer;
   begin
      q.Close;
      q.SQL.Text := 'SELECT COUNT(*) FROM external_delivery';
      q.Open;
      Result := q.Fields[0].AsInteger;
      q.Close;
   end;
begin
   BeginTest('a QSO with no frequency is failed with its reason and the logger keeps going; storage failure pauses; resync resumes');
   savedSilent := tSilentExport;
   tSilentExport := True;  (* the notice goes through QuickDisplay: no panel here *)
   OpenFixture;
   repository := TLogRepository.Create(FDatabase);
   service := TWRLExternalLogger.Create('account', 'book', 'test-secret', 'A', True);
   q := TSQLQuery.Create(nil);
   tally := TResendTally.Create;
   try
      q.Database := FDatabase.Connection;
      q.Transaction := FDatabase.Transaction;
      rec := Default(ContestExchange);
      rec.Callsign := 'J8HGH';
      rec.ceComputerID := 'A';
      rec.ceRecordKind := rkQSO;
      rec.ceContest := ContestHandleOf(GENERALQSO);
      (* A BAND WITH NO DEFAULT FREQUENCY: the export writes a band's default
         for a QSO with none (2026-11-24), so 20 m would no longer be refused. *)
      rec.Band := Band5760;
      rec.Mode := CW;
      rec.ExtMode := eCW;
      rec.Frequency := 0;
      rec.RSTSent := 599;
      rec.RSTReceived := 599;
      rec.tSysTime.qtYear := 26;
      rec.tSysTime.qtMonth := 11;
      rec.tSysTime.qtDay := 24;
      rec.tSysTime.qtHour := 8;
      facts := NotCapturedMyFacts;
      facts.Source := mfsLogged;
      facts.Call := 'NY4I';
      repository.SetNextMyFacts(facts);
      noFreq := repository.SaveQSO(rec);
      service.CaptureSavedQso(FDatabase, repository, noFreq, True);
      FDatabase.Transaction.Commit;
      CheckEquals('failed', RowOf(noFreq, 'state'), 'the refused QSO leaves a row, so the window lists the logger');
      CheckEquals('MISSING_FREQUENCY', RowOf(noFreq, 'error_code'), 'and the reason');
      snapshot := Default(TExternalLoggerSnapshot);
      service.FillSnapshot(snapshot);
      CheckFalse(snapshot.Halted, 'one bad QSO does not pause the logger');

      good := rec;
      good.Frequency := 14031000;
      good.Callsign := 'W1AW';
      repository.SetNextMyFacts(facts);
      fine := repository.SaveQSO(good);
      service.CaptureSavedQso(FDatabase, repository, fine, True);
      FDatabase.Transaction.Commit;
      CheckEquals('pending', RowOf(fine, 'state'), 'the next QSO is captured as usual');

      (* EDIT QSO'S SAVE re-captures an edit (aNew False) through the row's own
         destination: the operator adds the frequency, the failed row returns to
         pending with its reason cleared, and a second save makes no second row. *)
      CheckTrue(repository.LoadQSO(noFreq, rec));
      rec.Frequency := 14031000;
      CheckTrue(repository.UpdateQSO(noFreq, rec));
      FDatabase.Transaction.Commit;
      service.CaptureSavedQso(FDatabase, repository, noFreq, False);
      FDatabase.Transaction.Commit;
      CheckEquals('pending', RowOf(noFreq, 'state'), 'the corrected QSO is queued by the edit save');
      CheckEquals('', RowOf(noFreq, 'error_code'), 'with the reason cleared');
      CheckEquals(2, RowCount, 'on its own row');
      service.CaptureSavedQso(FDatabase, repository, noFreq, False);
      FDatabase.Transaction.Commit;
      CheckEquals(2, RowCount, 'a second save changes nothing');
      (* ... and an edit that REMOVES the frequency fails the row again. *)
      rec.Frequency := 0;
      CheckTrue(repository.UpdateQSO(noFreq, rec));
      FDatabase.Transaction.Commit;
      service.CaptureSavedQso(FDatabase, repository, noFreq, False);
      FDatabase.Transaction.Commit;
      CheckEquals('failed', RowOf(noFreq, 'state'));
      CheckEquals('MISSING_FREQUENCY', RowOf(noFreq, 'error_code'));
      snapshot := Default(TExternalLoggerSnapshot);
      service.FillSnapshot(snapshot);
      CheckFalse(snapshot.Halted, 'an edit does not pause the logger either');

      (* A REAL storage failure keeps the old behaviour: pause, gap marker. *)
      FDatabase.Connection.ExecuteDirect('CREATE TRIGGER fail_delivery ' +
         'BEFORE INSERT ON external_delivery BEGIN ' +
         'SELECT RAISE(ABORT, ''injected delivery failure''); END');
      (* A schema change invalidates the repository's prepared statements. *)
      repository.Free;
      repository := TLogRepository.Create(FDatabase);
      good.Callsign := 'K1ABC';
      repository.SetNextMyFacts(facts);
      gapped := repository.SaveQSO(good);
      service.CaptureSavedQso(FDatabase, repository, gapped, True);
      FDatabase.Transaction.Commit;
      FDatabase.Connection.ExecuteDirect('DROP TRIGGER fail_delivery');
      FDatabase.Transaction.Commit;
      repository.Free;
      repository := TLogRepository.Create(FDatabase);
      service.FillSnapshot(snapshot);
      CheckTrue(snapshot.Halted, 'a storage failure pauses');
      CheckEquals('SYNCHRONIZATION_GAP', snapshot.Code);
      CheckEquals('<none>', RowOf(gapped, 'state'), 'the QSO the gap missed has no row');
      q.SQL.Text := 'SELECT value FROM session_state WHERE key = ''external_delivery_gap''';
      q.Open;
      CheckFalse(q.EOF, 'the gap marker is written');
      q.Close;

      (* THE OPERATOR CORRECTS THE FREQUENCY of the first QSO, then resyncs. *)
      CheckTrue(repository.LoadQSO(noFreq, rec));
      rec.Frequency := 14031000;
      CheckTrue(repository.UpdateQSO(noFreq, rec));
      FDatabase.Transaction.Commit;
      (* A QSO still refused, to see the resend carry on past it. *)
      good.Callsign := 'N2NOF';
      good.Frequency := 0;
      repository.SetNextMyFacts(facts);
      gapped := repository.SaveQSO(good);
      FDatabase.Transaction.Commit;

      CheckTrue(service.ResendQsos(FDatabase, repository, 'WRL', rmAll, tally, refusal),
         'a paused logger takes the operator''s resync, ' + refusal);
      FDatabase.Transaction.Commit;
      CheckTrue(tally.Resumed, 'and is resumed by it');
      snapshot := Default(TExternalLoggerSnapshot);
      service.FillSnapshot(snapshot);
      CheckFalse(snapshot.Halted, 'no longer paused');
      q.SQL.Text := 'SELECT value FROM session_state WHERE key = ''external_delivery_gap''';
      q.Open;
      CheckTrue(q.EOF, 'the gap marker is cleared');
      q.Close;
      CheckEquals('pending', RowOf(noFreq, 'state'), 'the corrected QSO goes out from its CURRENT data');
      CheckEquals('', RowOf(noFreq, 'error_code'));
      CheckEquals(1, tally.NotDeliverable, 'the QSO still without a frequency is failed again, not fatal');
      CheckEquals('failed', RowOf(gapped, 'state'));
      CheckEquals('MISSING_FREQUENCY', RowOf(gapped, 'error_code'));
      CheckEquals(1, tally.AlreadyQueued, 'the pending one is left alone');
      CheckEquals(4, RowCount, 'one row per QSO: the gap-missed one was created, none twice');

      (* DUPLICATE SAFETY: a QSO the logger already holds is never created again. *)
      FDatabase.Connection.ExecuteDirect('UPDATE external_delivery SET state = ''synced'', ' +
         'remote_id = ''remote-1'', confirmed_payload = payload WHERE state = ''pending''');
      FDatabase.Transaction.Commit;
      tally.Free;
      tally := TResendTally.Create;
      CheckTrue(service.ResendQsos(FDatabase, repository, 'WRL', rmUndelivered, tally, refusal));
      FDatabase.Transaction.Commit;
      CheckEquals(0, tally.Created, 'nothing new to create');
      CheckEquals(4, RowCount, 'still one row per QSO');
      CheckEquals('synced', RowOf(noFreq, 'state'), 'a delivered QSO is left alone');
      CheckEquals('remote-1', RowOf(noFreq, 'remote_id'));
   finally
      tally.Free;
      q.Free;
      service.Free;
      repository.Free;
      CloseFixture;
      tSilentExport := savedSilent;
   end;
end;

(* EVERY CONFIGURED LOGGER IS LISTED FOR EVERY QSO, and the words and codes. *)
procedure TWRLDeliveryTests.TestUnlistedLoggersAreListed;
var
   config: TExternalLoggerConfig;
   wrl, clublog, qrz: TExternalLoggerDefinition;
   rows, listed: TDeliveryStatusList;
   snapshot: TExternalLoggerSnapshot;
   status: TDeliveryStatus;
begin
   BeginTest('the delivery window lists a configured logger with no row, and says why');
   CheckEquals('MISSING_FREQUENCY', NotDeliverableCode('Contact is missing a numeric FREQ'));
   CheckEquals('MISSING_MODE', NotDeliverableCode('Contact is missing its mode'));
   CheckEquals('MISSING_TIME', NotDeliverableCode('Contact is missing its UTC date/time'));
   CheckEquals('MISSING_STATION_CALL', NotDeliverableCode('Contact is missing its station callsign'));
   CheckEquals('QSO_NOT_DELIVERABLE', NotDeliverableCode('Contact is missing CALL'));
   CheckEquals('no frequency', NotDeliverableReasonText('MISSING_FREQUENCY'));
   CheckEquals('', NotDeliverableReasonText('WRL_RATE_LIMITED'), 'a refusal is not a not-deliverable reason');
   CheckTrue(NotDeliverableNoticeDue(1000, 0), 'the first line is shown');
   CheckFalse(NotDeliverableNoticeDue(1000 + 59000, 1000), 'not twice in a minute');
   CheckTrue(NotDeliverableNoticeDue(1000 + 60000, 1000), 'once the minute is up');

   status := Default(TDeliveryStatus);
   status.State := 'failed';
   status.ErrorCode := 'MISSING_FREQUENCY';
   CheckEquals('failed: no frequency', DeliveryStateText(status));
   status.ErrorCode := 'WRL_REJECTED';
   CheckEquals('failed (WRL_REJECTED)', DeliveryStateText(status), 'other codes read as before');
   status.ErrorCode := 'CLOUDLOG_HTTP_404';
   CheckEquals('failed: ' + SLoggerWhyCloudlog404, DeliveryStateText(status),
      'Edit QSO names the Cloudlog 404 cure');

   snapshot := Default(TExternalLoggerSnapshot);
   CheckEquals('off', UnsentReasonToken(False, False, snapshot));
   CheckEquals('notrunning', UnsentReasonToken(True, False, snapshot));
   snapshot.NotStartedReason := 'could not be started';
   CheckEquals('notrunning', UnsentReasonToken(True, True, snapshot),
      'a service that could not be built is not running');
   snapshot.NotStartedReason := '';
   snapshot.Active := True;
   CheckEquals('notqueued', UnsentReasonToken(True, True, snapshot));
   snapshot.Halted := True;
   snapshot.Code := 'SYNCHRONIZATION_GAP';
   CheckEquals('paused', UnsentReasonToken(True, True, snapshot));
   snapshot.Code := 'LOGGER_SETUP_REQUIRED';
   CheckEquals('setup', UnsentReasonToken(True, True, snapshot));
   snapshot.Halted := False;
   CheckEquals('off', UnsentReasonToken(False, True, snapshot), 'switched off in the dialog');

   config := TExternalLoggerConfig.Create;
   try
      wrl := TExternalLoggerDefinition.Create;
      wrl.Name := 'WRL contest log';
      wrl.ProviderId := 'WRL';
      config.Definitions.Add(wrl);
      clublog := TExternalLoggerDefinition.Create;
      clublog.Name := 'Club Log main';
      clublog.ProviderId := 'CLUBLOG';
      config.Definitions.Add(clublog);
      qrz := TExternalLoggerDefinition.Create;
      qrz.Name := 'QRZ';
      qrz.ProviderId := 'QRZ';
      config.Definitions.Add(qrz);
      config.SetActive(wrl.Id, True);
      config.SetActive(clublog.Id, True);

      rows := nil;
      SetLength(rows, 1);
      rows[0].Logger := wrl.DeliveryId;
      rows[0].State := 'synced';
      StandingKnown := True;
      StandingSnapshot := Default(TExternalLoggerSnapshot);
      StandingSnapshot.Active := True;
      StandingSnapshot.Halted := True;
      StandingSnapshot.Code := 'SYNCHRONIZATION_GAP';
      listed := WithUnlistedLoggers(rows, config, TestStanding);
      CheckEquals(3, Length(listed), 'the row, and one line each for the two loggers without one');
      CheckEquals(wrl.DeliveryId, listed[0].Logger);
      CheckEquals(clublog.DeliveryId, listed[1].Logger);
      CheckEquals('not sent: paused (review needed)', DeliveryStateText(listed[1]));
      CheckEquals(qrz.DeliveryId, listed[2].Logger);
      CheckEquals('not sent: switched off', DeliveryStateText(listed[2]), 'QRZ was never switched on');
      StandingKnown := False;
      listed := WithUnlistedLoggers(rows, config, TestStanding);
      CheckEquals('not sent: not running (see the Connection column in Preferences)', DeliveryStateText(listed[1]));
      CheckEquals(1, Length(WithUnlistedLoggers(rows, nil, TestStanding)), 'no configuration, no extra rows');
      (* A row whose key carries the definition's id belongs to it even after the
         destination was edited (a new delivery id). *)
      rows[0].Logger := 'WRL/' + wrl.Id + '/old-fingerprint';
      listed := WithUnlistedLoggers(rows, config, TestStanding);
      CheckEquals(3, Length(listed), 'the edited definition is not listed twice');
   finally
      config.Free;
   end;
end;

procedure TWRLDeliveryTests.RunAllTests;
begin
   TestRevisions;
   TestRecovery;
   TestRollback;
   TestDestinationsAndRetry;
   TestMigration;
   TestClient;
   TestDuplicateContact;
   TestAuthenticationGuards;
   TestADIFMapping;
   TestPOTAActivitiesAndState;
   TestMoreThanSevenActivities;
   TestNotesCarryTheExchange;
   TestSavedContactCapture;
   TestClearingFields;
   TestSecretType;
   TestWorkerEditDuringHTTP;
   TestNoticeForgetOwner;
   TestFullContactAndCaptureCost;
   TestMinimalPatch;
   TestLastSent;
   TestStatusOfQso;
   TestDeliveryRowsNameTheirLoggers;
   TestHandOffRecords;
   TestLastSentMigration;
   TestNotDeliverableQso;
   TestUnlistedLoggersAreListed;
end;

end.
