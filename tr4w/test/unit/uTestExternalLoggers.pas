unit uTestExternalLoggers;
{$I ..\..\src\tr4w.inc}
interface
uses uTR4WTestFramework;
type
   TExternalLoggersTests = class(TTestCase)
   private
      procedure LiveApplyTests;
      procedure RefreshInPlaceTests;
      procedure OffResyncTests;
      procedure WrlLogSwitchTests;
   public
      procedure RunAllTests; override;
   end;
implementation
uses Classes, SysUtils, SyncObjs, sqldb, Forms, VC, uExternalDeliveryWorker,
   uACLogExternalLogger, uCloudlogExternalLogger, uQRZExternalLogger,
   uExternalLoggerMigration, uSettingsModel, uExternalLoggersForm, uQsoMyFacts, uJSON, uKeychain, uExternalLoggerConfig,
   uExternalLoggers, uExternalLoggerService, uQsoDispatcher,
   uExternalLoggerFactory, uExternalLoggerRegistry, uClubLogClient,
   uClubLogExternalLogger, uWRLExternalLogger, uHTTPDownload,
   uExternalDeliveryClient, uExternalDelivery, uLogDatabase, uLogRepository,
   uWRLLogSwitch, uExternalLoggerActions, uExternalLoggerResendUI,
   uExternalLoggerStatusModel;
type
   TRecordingService = class(TExternalLoggerService)
   public
      Calls: integer;
      Fail, PrepareFail: boolean;
      LastOp: TQsoExternalOp;
      (* Issue 233. Tag names the service in SubmitLog; Gate, when set, holds
         SubmitOp open (on the dispatcher thread) until the test releases it,
         and Entered says it got there; SwitchedOn/SwitchedOff count the live
         SetActive calls. *)
      Tag: string;
      Gate, Entered: TEvent;
      SwitchedOn, SwitchedOff: integer;
      procedure SetActive(aActive: boolean); override;
      function PrepareOp(const aKind: TQsoMessageKind; const ce: ContestExchange;
         const aFacts: TQsoMyFacts; const aRecordedSent: AnsiString;
         out aCommand1, aCommand2: string): TQsoExternalOp; override;
      procedure SubmitOp(const aOp: TQsoExternalOp;
         const aCommand1, aCommand2, aDescription: string); override;
      function LookupCallsign(ce: ContestExchange): integer; override;
   end;
   TClubRequest = class(THttpRequest)
   public
      function Send: boolean; override;
   end;
   TClubClientProbe = class(TClubLogClient)
   protected
      function NewRequest: THttpRequest; override;
   end;
   TCaptureService = class(TWRLExternalLogger)
   protected
      function BuildPayload(const aRecord: ContestExchange; const aFacts: TQsoMyFacts;
         const aSent: AnsiString): string; override;
   end;
   TGateClient = class(TExternalDeliveryClient)
   public
      Entered, Gate: TEvent;
      (* The key the worker that owns this client was built with. *)
      Key: string;
      function Deliver(const aJob: TDeliveryJob): TExternalDeliveryResult; override;
   end;
   TGateWorker = class(TExternalDeliveryWorker)
   private
      FEntered, FGate: TEvent;
   protected
      function NewClient: TExternalDeliveryClient; override;
   public
      Key: string;
      constructor Create(const aFile, aScope: string; aEntered, aGate: TEvent);
   end;
var
   Bodies, URLs, Replies, Methods, Tokens: TStringList;
   ReplyCode: integer;
   (* 'tag:call' per SubmitOp, in arrival order; written on the dispatcher
      thread in the race test, so locked. *)
   SubmitLog: TStringList;
   SubmitLock: TCriticalSection;
   (* 'key:payload' per gate-client delivery, in order; written on a worker
      thread, so locked. nil except while a test wants it. *)
   KeyLog: TStringList;
   KeyLock: TCriticalSection;
   (* Issue 511: how many services FixtureBuilder made, and an id it refuses. *)
   BuiltCount: integer;
   FailBuildFor: string;
   (* Issue 520: the gate client answers "retry later" while set; and the log and
      repository the stub resend runs against. *)
   GateRetry: boolean;
   OffDatabase: TLogDatabase;
   OffRepository: TLogRepository;
   OffService: TExternalLoggerService;
   OffAsked: integer;
   OffAnswer: boolean;
   OffAskedCount: integer;
   OffAskedDestination, OffAskedLog: string;
procedure TRecordingService.SetActive(aActive: boolean);
begin
   if aActive then
      begin
      Inc(SwitchedOn);
      end
   else
      begin
      Inc(SwitchedOff);
      end;
end;
function TCaptureService.BuildPayload(const aRecord: ContestExchange;
   const aFacts: TQsoMyFacts; const aSent: AnsiString): string;
begin
   Result := string(aRecord.Callsign);
end;
constructor TGateWorker.Create(const aFile, aScope: string; aEntered, aGate: TEvent);
begin
   inherited Create(aFile, 'account', aScope);
   FEntered := aEntered;
   FGate := aGate;
end;
function TGateWorker.NewClient: TExternalDeliveryClient;
var
   client: TGateClient;
begin
   client := TGateClient.Create;
   client.Entered := FEntered;
   client.Gate := FGate;
   client.Key := Key;
   Result := client;
end;
function TGateClient.Deliver(const aJob: TDeliveryJob): TExternalDeliveryResult;
begin
   if KeyLog <> nil then
      begin
      KeyLock.Enter;
      try
         KeyLog.Add(AnsiString(Key + ':' + aJob.Payload));
      finally
         KeyLock.Leave;
      end;
      end;
   Entered.SetEvent;
   if Gate <> nil then
      begin
      Gate.WaitFor(10000);
      end;
   Result := Default(TExternalDeliveryResult);
   if GateRetry then
      begin
      (* Issue 520: a delivery that must be retried later. *)
      Result.Outcome := doRetry;
      Result.RetrySeconds := 300;
      Result.ErrorCode := 'FIXTURE_RETRY';
      Exit;
      end;
   Result.Outcome := doConfirmed;
   Result.RemoteId := 'fixture-remote';
end;
function TRecordingService.PrepareOp(const aKind: TQsoMessageKind;
   const ce: ContestExchange; const aFacts: TQsoMyFacts; const aRecordedSent: AnsiString;
   out aCommand1, aCommand2: string): TQsoExternalOp;
begin
   if PrepareFail then
      begin
      raise EInvalidOp.Create('fixture preparation failed');
      end;
   aCommand1 := string(ce.Callsign);
   aCommand2 := 'replacement';
   Result := xoSingle;
   if aKind = qmEdited then
      begin
      Result := xoReplace;
      end;
end;
procedure TRecordingService.SubmitOp(const aOp: TQsoExternalOp;
   const aCommand1, aCommand2, aDescription: string);
begin
   if Entered <> nil then
      begin
      Entered.SetEvent;
      end;
   if Gate <> nil then
      begin
      Gate.WaitFor(10000);
      end;
   Inc(Calls);
   LastOp := aOp;
   if SubmitLog <> nil then
      begin
      SubmitLock.Enter;
      try
         SubmitLog.Add(AnsiString(Tag + ':' + aCommand1));
      finally
         SubmitLock.Leave;
      end;
      end;
   if Fail then
      begin
      raise EInvalidOp.Create('fixture');
      end;
end;
function TRecordingService.LookupCallsign(ce: ContestExchange): integer;
begin
   Result := -1;
end;
function TClubRequest.Send: boolean;
begin
   URLs.Add(AnsiString(URL));
   Bodies.Add(AnsiString(Body));
   Methods.Add(AnsiString(Method));
   Tokens.Add(AnsiString(BearerToken));
   StatusCode := ReplyCode;
   Response := string(Replies[0]);
   (* 'CODE:nnn body' gives one reply its own status, for a call that makes two
     requests. *)
   if Copy(Response, 1, 5) = 'CODE:' then
      begin
      StatusCode := StrToIntDef(AnsiString(Copy(Response, 6, 3)), 0);
      Response := Copy(Response, 10, MaxInt);
      end;
   if Copy(Response, 1, 7) = 'HEADER:' then
      begin
      ResponseStatusText := Copy(Response, 8, MaxInt);
      Response := '';
      end;
   Replies.Delete(0);
   Result := True;
end;
function TClubClientProbe.NewRequest: THttpRequest;
begin
   Result := TClubRequest.Create('https://clublog.org/api/v1/qso');
end;
procedure TExternalLoggersTests.RunAllTests;
const
   ORIGINAL = '<CALL:4>W1AW<QSO_DATE:8>20261101<TIME_ON:6>123456<BAND:3>20m<EOR>';
   EDITED = '<CALL:5>W2XYZ<QSO_DATE:8>20261102<TIME_ON:6>010203<BAND:3>40m<EOR>';
var
   config, copy: TExternalLoggerConfig;
   a, b: TExternalLoggerDefinition;
   root: TJSONObject;
   manager: TExternalLoggers;
   first, second, inactive: TRecordingService;
   message: TQsoMessage;
   rec: ContestExchange;
   client: TClubClientProbe;
   job, other: TDeliveryJob;
   answer: TExternalDeliveryResult;
   database: TLogDatabase;
   delivery: TExternalDelivery;
   key: TDeliveryKey;
   path, originalId, error: string;
   service: TExternalLoggerService;
   legacy: TExternalLoggerSettings;
   form: TExternalLoggersForm;
   workerA, workerB: TGateWorker;
   gate, enteredA, enteredB: TEvent;
   start, deadline: QWord;
   counts: TDeliveryCounts;
   snapshot: TExternalLoggerSnapshot;
   serviceA, serviceB: TWRLExternalLogger;
   repository: TLogRepository;
   query: TSQLQuery;
   rowId: Int64;
begin
   BeginTest('definitions preserve activation order, IDs and vault-only credentials');
   InstallTestKeychain;
   config := TExternalLoggerConfig.Create;
   copy := TExternalLoggerConfig.Create;
   try
      config.Present := True;
      a := TExternalLoggerDefinition.Create;
      a.Name := 'First';
      a.ProviderId := 'WRL';
      a.Account := 'account';
      a.Logbook := 'book';
      a.ApiKey := 'fixture-secret';
      config.Definitions.Add(a);
      b := TExternalLoggerDefinition.Create;
      b.Assign(a);
      b.Id := 'second';
      b.Name := 'Second';
      config.Definitions.Add(b);
      config.ActiveIds.Add(AnsiString(b.Id));
      config.ActiveIds.Add(AnsiString(a.Id));
      CheckTrue(config.Validate(error));
      originalId := a.DeliveryId;
      a.Name := 'Renamed';
      CheckEquals(originalId, a.DeliveryId, 'rename does not change queue ownership');
      a.Logbook := 'different-book';
      CheckTrue(originalId <> a.DeliveryId, 'destination change parks old backlog');
      root := TJSONObject.Create;
      try
         config.SaveJSON(root);
         CheckEquals(0, Pos('fixture-secret', root.ToJSON));
         copy.LoadJSON(root);
         CheckEquals(b.Id, string(copy.ActiveIds[0]));
         CheckEquals('fixture-secret', copy.Definitions[0].ApiKey);
         CheckEquals(a.Id, copy.Definitions[0].Id);
      finally
         root.Free;
      end;
      copy.ActiveIds.Add(AnsiString(b.Id));
      CheckFalse(copy.Validate(error), 'duplicate active IDs are refused');
      copy.ActiveIds.Clear;
      CheckTrue(copy.Validate(error), 'empty list deliberately disables all destinations');
      service := TExternalLoggerFactory.CreateLogger(a, 'A');
      CheckTrue(service is TWRLExternalLogger);
      service.Free;
      a.ProviderId := 'CLUBLOG';
      service := TExternalLoggerFactory.CreateLogger(a, 'A');
      CheckTrue(service is TClubLogExternalLogger, 'third provider uses the registry');
      service.Free;
   finally
      copy.Free;
      config.Free;
   end;

   BeginTest('migration runs once and an explicit empty active list stays disabled');
   config := TExternalLoggerConfig.Create;
   legacy := TExternalLoggerSettings.Create;
   try
      legacy.LoggerType := 'WRL';
      legacy.AccountId := 'account';
      legacy.LogbookId := 'book';
      legacy.Enabled := True;
      CheckTrue(SeedExternalLoggers(config, legacy));
      CheckEquals(1, config.Definitions.Count);
      originalId := config.Definitions[0].Id;
      CheckTrue(config.Definitions[0].LegacySecretPending);
      config.ActiveIds.Clear;
      CheckFalse(SeedExternalLoggers(config, legacy));
      CheckEquals(0, config.ActiveIds.Count);
      CheckEquals(originalId, config.Definitions[0].Id);
   finally
      legacy.Free;
      config.Free;
   end;
   BeginTest('native logger editor streams its provider list; its rows are pinned in uTestExternalLoggerFields');
   form := TExternalLoggersForm.Create(nil);
   try
      CheckTrue(form.cbProvider.Items.IndexOf('CLUBLOG') >= 0);
      CheckTrue(form.cbProvider.Items.IndexOf('WRL') >= 0);
      CheckTrue(form.cbProvider.Items.IndexOf('DXKEEPER') >= 0);
   finally
      form.Free;
   end;

   BeginTest('manager contains one enqueue failure and preserves per-destination operations');
   manager := TExternalLoggers.Create;
   first := TRecordingService.Create;
   second := TRecordingService.Create;
   manager.Add('first', first);
   manager.Add('second', second);
   inactive := TRecordingService.Create;
   manager.Add('inactive', inactive, False);
   first.Fail := True;
   message := TQsoMessage.Create(qmEdited, 'W1AW');
   try
      rec := Default(ContestExchange);
      rec.Callsign := 'W1AW';
      manager.PrepareMessage(message, rec, NotCapturedMyFacts, '');
      CheckEquals('first', message.ExtDeliveries[0].TargetId);
      CheckEquals('second', message.ExtDeliveries[1].TargetId);
      manager.SubmitMessage(message);
      CheckEquals(1, first.Calls);
      CheckEquals(1, second.Calls, 'one failed destination cannot skip the next');
      CheckTrue(second.LastOp = xoReplace);
      CheckEquals(2, Length(message.ExtDeliveries), 'inactive destinations allocate no command slot');
      CheckEquals(0, inactive.Calls);
      first.Fail := False;
      first.PrepareFail := True;
      manager.PrepareMessage(message, rec, NotCapturedMyFacts, '');
      manager.SubmitMessage(message);
      CheckEquals(1, first.Calls, 'failed preparation is not submitted');
      CheckEquals(2, second.Calls, 'failed preparation does not lose the next destination');
      (* Issue 226: a snapshot by DELIVERY id; the started-active flag is the
         composite's, the rest the service's. *)
      CheckTrue(manager.StateSnapshot('first', snapshot), 'a running destination');
      CheckTrue(snapshot.Active, 'started switched on');
      CheckTrue(manager.StateSnapshot('inactive', snapshot));
      CheckFalse(snapshot.Active, 'started switched off');
      CheckFalse(manager.StateSnapshot('nobody', snapshot), 'not a running destination');
      CheckFalse(snapshot.Active);
   finally
      message.Free;
      manager.Free;
   end;

   BeginTest('Club Log bearer JSON API creates, replaces and deletes by qsoid');
   Bodies := TStringList.Create;
   URLs := TStringList.Create;
   Replies := TStringList.Create;
   Methods := TStringList.Create;
   Tokens := TStringList.Create;
   client := TClubClientProbe.Create('NY4I', 'fixture-token');
   try
      ReplyCode := 201;
      job := Default(TDeliveryJob);
      job.Payload := ORIGINAL;
      Replies.Add('{"status":"created","qsoid":123456789}');
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed);
      CheckEquals('123456789', answer.RemoteId);
      CheckEquals('https://clublog.org/api/v1/qso', string(URLs[0]));
      CheckEquals('POST', string(Methods[0]));
      CheckEquals('fixture-token', string(Tokens[0]));
      root := TJSONObject.ParseJSONValue(string(Bodies[0])) as TJSONObject;
      try
         CheckEquals('NY4I', JSONGetStr(root, 'call', ''));
         CheckEquals(ORIGINAL, JSONGetStr(root, 'adif', ''));
         CheckTrue(root.GetValue('email') = nil);
         CheckTrue(root.GetValue('password') = nil);
      finally
         root.Free;
      end;
      job.RemoteId := answer.RemoteId;
      job.ConfirmedPayload := ORIGINAL;
      job.Payload := EDITED;
      ReplyCode := 200;
      Replies.Add('{"status":"deleted"}');
      Replies.Add('{"status":"updated","qsoid":987654321}');
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed);
      CheckEquals('987654321', answer.RemoteId);
      CheckEquals('https://clublog.org/api/v1/qso/123456789', string(URLs[1]));
      CheckEquals('DELETE', string(Methods[1]));
      CheckEquals('', string(Bodies[1]), 'delete sends only the saved remote ID');
      CheckEquals('POST', string(Methods[2]));
      job.RemoteId := answer.RemoteId;
      job.ConfirmedPayload := EDITED;
      job.Deleted := True;
      Replies.Add('{"status":"deleted"}');
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed);
      CheckEquals('https://clublog.org/api/v1/qso/987654321', string(URLs[3]));
      ReplyCode := 403;
      Replies.Add('do not expose server text: fixture-token');
      job.Deleted := False;
      answer := client.Deliver(job);
      CheckTrue(answer.Pause, 'credential rejection stops the destination');
      CheckEquals(5, Bodies.Count, 'failed delete cannot be followed by a create');
      CheckEquals(0, Pos('fixture-token', answer.ErrorCode));
      CheckEquals('do not expose server text: ********', string(answer.ServerMessage),
                  'the reply is kept for the log, the token masked');
      ReplyCode := 201;
      job.RemoteId := '';
      Replies.Add('{"status":"created","qsoid":null,"test_mode":true}');
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed, 'test mode counts as successful delivery');
      CheckEquals('', answer.ErrorCode);
      CheckEquals('clublog:test-mode', answer.RemoteId);
      CheckTrue(not answer.Pause, 'test token does not stop the queue');
      CheckTrue(Pos('TEST MODE', answer.OperatorNotice) = 1,
                'the operator is told nothing was saved');
      job.RemoteId := answer.RemoteId;
      Replies.Add('{"status":"created","qsoid":null,"test_mode":true}');
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed, 'test-mode edit validates another upload');
      CheckEquals('', answer.OperatorNotice, 'and told once');

      (* THE LOG LINES (2026-11-28): one per delivery, one per reply. *)
      job.Payload := '<call:5>W2XYZ<EOR>';
      job.Deleted := False;
      answer.Outcome := doConfirmed;
      answer.Status := 201;
      answer.ErrorCode := '';
      answer.ServerMessage := 'a reply that succeeded is not logged';
      CheckEquals('Club Log shack: send W2XYZ succeeded (HTTP 201)',
                  string(DeliveryResultLine('Club Log shack', job, answer)));
      job.Payload := '{"id":1}';
      job.Key.Contact := 'abc123';
      job.Deleted := True;
      answer.Outcome := doFailed;
      answer.Status := 403;
      answer.ErrorCode := 'CLUBLOG_HTTP_403';
      answer.ServerMessage := '';
      CheckEquals('Club Log shack: delete QSO abc123 FAILED (HTTP 403) CLUBLOG_HTTP_403',
                  string(DeliveryResultLine('Club Log shack', job, answer)));
      answer.ServerMessage := 'Invalid QSO';
      CheckEquals('Club Log shack: delete QSO abc123 FAILED (HTTP 403) CLUBLOG_HTTP_403; ' +
                  'server said: Invalid QSO',
                  string(DeliveryResultLine('Club Log shack', job, answer)));
      CheckEquals('key ******** was refused again ********',
                  string(ServerMessageText('key  s3cret' + #13#10 + 'was'#9'refused again other',
                     's3cret', 'other')),
                  'both secrets masked; one line');
      CheckEquals(SERVER_MESSAGE_MAX + 3,
                  Length(ServerMessageText(StringOfChar(WideChar('x'), 5000), '', '')),
                  'a long reply is cut');
      job.Deleted := False;
      job.Payload := EDITED;
      CheckEquals('POST', string(Methods[Methods.Count - 1]));
      CheckEquals('https://clublog.org/api/v1/qso', string(URLs[URLs.Count - 1]));
      job.Deleted := True;
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed, 'test-mode delete has nothing remote to delete');
      CheckEquals(0, Replies.Count);
      job.Deleted := False;
      ReplyCode := 201;
      Replies.Add('{"status":"created","qsoid":2468}');
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed, 'test contact can become a real upload later');
      CheckEquals('2468', answer.RemoteId);
      CheckEquals('POST', string(Methods[Methods.Count - 1]));
      job.RemoteId := '';
      Replies.Add('{"status":"rejected","qsoid":null,"test_mode":true}');
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome <> doConfirmed, 'test flag alone cannot turn rejection into success');
      Replies.Add('{"status":"created","qsoid":null}');
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doUncertain, 'missing qsoid needs reconciliation');
      Replies.Add('unexpected success response');
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doUncertain);
      CheckTrue(client.RecoverUpdatesAsUncertain);
      ReplyCode := 429;
      Replies.Add('{"error":"rate_limited"}');
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doRetry);
      CheckTrue(not answer.Pause);
      CheckTrue(answer.RetrySeconds >= 60);
      ReplyCode := 422;
      Replies.Add('{"message":"contact refused"}');
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doFailed, '422: this contact is not stored');
      CheckTrue(not answer.Pause, '422 refuses one contact; the others are still sent');
      CheckEquals('CLUBLOG_HTTP_422', string(answer.ErrorCode));
      job.RemoteId := '123456789';
      Replies.Add('{"message":"delete refused"}');
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doFailed);
      CheckTrue(answer.Pause, 'a 422 to a DELETE still pauses');
      Replies.Add('CODE:200 {"status":"deleted"}');
      Replies.Add('CODE:422 {"message":"replacement refused"}');
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doUncertain, 'the old contact is gone');
      CheckTrue(answer.Pause, 'a refused replacement waits for review');
      CheckEquals('CLUBLOG_REPLACEMENT_REQUIRES_REVIEW', string(answer.ErrorCode));
      CheckEquals(0, Replies.Count);
      ReplyCode := 404;
      Replies.Add('{"error":"not_found"}');
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doFailed, 'unknown remote ID stops replacement');
      CheckTrue(answer.Pause);
      job.RemoteId := 'uploaded';
      answer := client.Deliver(job);
      CheckEquals('CLUBLOG_INVALID_QSOID', answer.ErrorCode);
      job.RemoteId := '';
      job.Deleted := True;
      answer := client.Deliver(job);
      CheckTrue(answer.Outcome = doConfirmed, 'unsent create can be cancelled locally');
   finally
      client.Free;
      Tokens.Free;
      Methods.Free;
      Replies.Free;
      URLs.Free;
      Bodies.Free;
   end;

   BeginTest('durable claims and recovery are isolated by destination');
   path := UniqueTempFileName('tr4wextlog');
   DeleteFile(path);
   database := TLogDatabase.Create;
   try
      database.CreateNew(path);
      delivery := TExternalDelivery.Create(database);
      try
         key := Default(TDeliveryKey);
         key.Logger := 'WRL/first';
         key.Account := 'same-account';
         key.Logbook := 'same-book';
         key.Contact := 'contact';
         delivery.Enqueue(key, ORIGINAL, False);
         key.Logger := 'WRL/second';
         delivery.Enqueue(key, EDITED, False);
         database.EndTransaction;
         CheckTrue(delivery.Claim('WRL/first', 'same-account', 0, job));
         database.EndTransaction;
         CheckTrue(delivery.Claim('WRL/second', 'same-account', 0, other));
         database.EndTransaction;
         delivery.RecoverInterrupted('WRL/first', 'same-account');
         database.EndTransaction;
         delivery.Complete(other, doConfirmed, 'second-remote', '', '', 0);
         database.EndTransaction;
         CheckFalse(delivery.Claim('WRL/first', 'same-account', 0, job),
            'interrupted creation is uncertain, never replayed blindly');
         database.EndTransaction;
      finally
         delivery.Free;
      end;
   finally
      database.Free;
      DeleteFile(path);
      DeleteFile(path + '-wal');
      DeleteFile(path + '-shm');
   end;
   BeginTest('legacy adoption preserves confirmed delivery and unsafe update recovery is isolated');
   path := UniqueTempFileName('tr4wextlog');
   DeleteFile(path);
   database := TLogDatabase.Create;
   try
      database.CreateNew(path);
      delivery := TExternalDelivery.Create(database);
      try
         key := Default(TDeliveryKey);
         key.Logger := 'WRL';
         key.Account := 'account';
         key.Logbook := 'book';
         key.Contact := 'contact';
         delivery.Enqueue(key, ORIGINAL, False);
         database.EndTransaction;
         CheckTrue(delivery.Claim('WRL', 'account', 0, job));
         delivery.Complete(job, doConfirmed, 'existing-remote', '', '', 0);
         database.EndTransaction;
         key.Account := 'other-account';
         delivery.Enqueue(key, ORIGINAL, False);
         database.EndTransaction;
         delivery.MigrateLogger('WRL', 'modern', 'account', 'book');
         database.EndTransaction;
         counts := ExternalDeliveryCounts(path, 'modern');
         CheckTrue(counts.Synced = 1, 'adoption does not resend a confirmed contact');
         counts := ExternalDeliveryCounts(path, 'WRL');
         CheckTrue(counts.Pending = 1, 'another account is not adopted');
         key.Account := 'account';
         key.Logger := 'modern';
         delivery.Enqueue(key, EDITED, False);
         database.EndTransaction;
         CheckTrue(delivery.Claim('modern', 'account', 0, job));
         CheckEquals('existing-remote', job.RemoteId);
         database.EndTransaction;
         delivery.RecoverInterrupted('modern', 'account', True);
         database.EndTransaction;
         counts := ExternalDeliveryCounts(path, 'modern');
         CheckTrue(counts.Uncertain = 1, 'interrupted replace may already have created a new identity');
      finally
         delivery.Free;
      end;
   finally
      database.Free;
      DeleteFile(path);
      DeleteFile(path + '-wal');
      DeleteFile(path + '-shm');
   end;

   BeginTest('capture updates only its own binding and inactive destinations keep existing changes');
   path := UniqueTempFileName('tr4wextlog');
   DeleteFile(path);
   database := TLogDatabase.Create;
   serviceA := TCaptureService.Create('account', 'book', '', 'A', True, 'first');
   serviceB := TCaptureService.Create('account', 'book', '', 'A', True, 'second');
   try
      database.CreateNew(path);
      repository := TLogRepository.Create(database);
      query := TSQLQuery.Create(nil);
      try
         rec := Default(ContestExchange);
         rec.Callsign := 'W1AW';
         rec.ceRecordKind := rkQSO;
         rec.ceComputerID := 'A';
         rec.ceQSO_Deleted := True;
         rowId := repository.SaveQSO(rec);
         serviceA.CaptureSavedQso(database, repository, rowId, True);
         serviceB.CaptureSavedQso(database, repository, rowId, True);
         rec.ceQSO_Deleted := False;
         repository.UpdateQSO(rowId, rec);
         serviceB.SetActive(False);
         serviceB.CaptureSavedQso(database, repository, rowId, False);
         repository.Commit;
         query.Database := database.Connection;
         query.Transaction := database.Transaction;
         query.SQL.Text := 'SELECT logger, revision FROM external_delivery ORDER BY logger';
         query.Open;
         CheckEquals('first', string(query.Fields[0].AsUTF8String));
         CheckEquals(1, query.Fields[1].AsInteger);
         query.Next;
         CheckEquals('second', string(query.Fields[0].AsUTF8String));
         CheckEquals(2, query.Fields[1].AsInteger, 'inactive binding still records edits/deletes');
         query.Next;
         CheckTrue(query.EOF, 'exactly one row per destination, no cross-instance capture');
         query.Close;
         database.EndTransaction;
         rowId := repository.SaveQSO(rec);
         serviceB.CaptureSavedQso(database, repository, rowId, True);
         repository.Commit;
         query.SQL.Text := 'SELECT COUNT(*) FROM external_delivery';
         query.Open;
         CheckEquals(2, query.Fields[0].AsInteger, 'inactive destination does not acquire a new QSO');
      finally
         query.Free;
         repository.Free;
      end;
   finally
      serviceA.Free;
      serviceB.Free;
      database.Free;
      DeleteFile(path);
      DeleteFile(path + '-wal');
      DeleteFile(path + '-shm');
   end;

   BeginTest('a blocked HTTP destination holds no writer lock and does not delay another worker');
   path := UniqueTempFileName('tr4wextlog');
   DeleteFile(path);
   database := TLogDatabase.Create;
   gate := TEvent.Create(nil, True, False, '');
   enteredA := TEvent.Create(nil, True, False, '');
   enteredB := TEvent.Create(nil, True, False, '');
   workerA := nil;
   workerB := nil;
   try
      database.CreateNew(path);
      delivery := TExternalDelivery.Create(database);
      try
         key := Default(TDeliveryKey);
         key.Logger := 'blocked';
         key.Account := 'account';
         key.Logbook := 'book';
         key.Contact := 'first';
         delivery.Enqueue(key, ORIGINAL, False);
         key.Logger := 'healthy';
         delivery.Enqueue(key, EDITED, False);
         database.EndTransaction;
         workerA := TGateWorker.Create(path, 'blocked', enteredA, gate);
         workerA.Start;
         CheckTrue(enteredA.WaitFor(3000) = wrSignaled);
         start := GetTickCount64;
         key.Contact := 'second';
         delivery.Enqueue(key, EDITED, False);
         database.EndTransaction;
         WriteLn('External logger capture while HTTP blocked: ', GetTickCount64 - start, ' ms');
         CheckTrue(GetTickCount64 - start < 500, 'network wait must not hold the local writer lock');
         workerB := TGateWorker.Create(path, 'healthy', enteredB, nil);
         workerB.Start;
         CheckTrue(enteredB.WaitFor(3000) = wrSignaled);
         deadline := GetTickCount64 + 3000;
         repeat
            counts := ExternalDeliveryCounts(path, 'healthy');
            if counts.Synced >= 2 then
               begin
               Break;
               end;
            Sleep(10);
         until GetTickCount64 >= deadline;
         CheckTrue(counts.Synced >= 2, 'healthy destination drains while first destination is blocked');
         counts := ExternalDeliveryCounts(path, 'blocked');
         CheckTrue(counts.InFlight = 1);
         (* Issue 226: the worker says what it is doing, without a database. *)
         snapshot := Default(TExternalLoggerSnapshot);
         workerA.FillSnapshot(snapshot);
         CheckTrue(snapshot.Busy, 'a request is out');
         CheckFalse(snapshot.HasResult, 'nothing has settled yet');
         CheckFalse(snapshot.Halted);
         gate.SetEvent;
         deadline := GetTickCount64 + 3000;
         repeat
            workerA.FillSnapshot(snapshot);
            if snapshot.HasResult then
               begin
               Break;
               end;
            Sleep(10);
         until GetTickCount64 >= deadline;
         CheckTrue(snapshot.HasResult, 'the settled delivery is recorded');
         CheckFalse(snapshot.Busy, 'the request is over');
         CheckTrue(snapshot.LastOutcome = doConfirmed, 'confirmed');
         CheckEquals('', snapshot.Code, 'a confirmed delivery has no code');
      finally
         delivery.Free;
      end;
   finally
      gate.SetEvent;
      workerA.Free;
      workerB.Free;
      enteredA.Free;
      enteredB.Free;
      gate.Free;
      database.Free;
      DeleteFile(path);
      DeleteFile(path + '-wal');
      DeleteFile(path + '-shm');
   end;
   LiveApplyTests;
   RefreshInPlaceTests;
   OffResyncTests;
   WrlLogSwitchTests;
end;

(* ----------------------------------------------------------------------- *)
(* Issue 233: Save applies Enabled and Order to the RUNNING composite       *)
(* ----------------------------------------------------------------------- *)

type
   (* The dispatcher's external-logger sink in miniature: hands every message
      to the composite on the dispatcher thread, as TExternalLoggerQsoSink. *)
   TCompositeSink = class(TQsoSink)
   private
      FManager: TExternalLoggers;
   public
      constructor Create(aManager: TExternalLoggers);
      function Name: string; override;
      function Wants(const aMessage: TQsoMessage): boolean; override;
      procedure Deliver(const aMessage: TQsoMessage); override;
   end;
   (* A durable service whose worker is the gated fixture, and whose watchdog
      tick the test drives (the LCL timer needs a message loop). *)
   TWorkerProbe = class(TCaptureService)
   public
      Started: integer;
      WorkerEntered: TEvent;
      (* Holds the delivery open until set; nil = deliver at once. *)
      WorkerGate: TEvent;
      (* When set, the worker opens THIS file instead of the log: a missing
        one makes it stop on a failure of its own (DELIVERY_STOPPED). *)
      WorkerFileName: string;
      function CreateWorker: TExternalDeliveryWorker; override;
      procedure Tick;
      (* What the watchdog does when it gives up on the running worker. *)
      procedure Stall;
      (* The two things that stop a logger until a restart. *)
      procedure ForcePaused;
   end;

constructor TCompositeSink.Create(aManager: TExternalLoggers);
begin
   inherited Create;
   FManager := aManager;
end;

function TCompositeSink.Name: string;
begin
   Result := 'composite';
end;

function TCompositeSink.Wants(const aMessage: TQsoMessage): boolean;
begin
   Result := True;
end;

procedure TCompositeSink.Deliver(const aMessage: TQsoMessage);
begin
   FManager.SubmitMessage(aMessage);
end;

function TWorkerProbe.CreateWorker: TExternalDeliveryWorker;
var
   fileName: string;
begin
   Inc(Started);
   fileName := FFileName;
   if WorkerFileName <> '' then
      begin
      fileName := WorkerFileName;
      end;
   Result := TGateWorker.Create(fileName, FLoggerId, WorkerEntered, WorkerGate);
   TGateWorker(Result).Key := FApiKey;
end;

procedure TWorkerProbe.ForcePaused;
begin
   FPaused := True;
   FReported := True;
   FLocalNotice := 'LOGGER_SETUP_REQUIRED';
end;

procedure TWorkerProbe.Tick;
begin
   WatchdogTick(nil);
end;

procedure TWorkerProbe.Stall;
begin
   WorkerStalled(FWorker.Watch);
end;

function FixtureDefinition(const aConfig: TExternalLoggerConfig; const aId: string;
   aActive: boolean): TExternalLoggerDefinition;
begin
   Result := TExternalLoggerDefinition.Create;
   Result.Id := aId;
   Result.Name := aId;
   Result.ProviderId := 'FIX';
   Result.Address := 'host-' + aId;
   Result.Port := 1000;
   aConfig.Definitions.Add(Result);
   if aActive then
      begin
      aConfig.ActiveIds.Add(AnsiString(aId));
      end;
end;

(* The builder Save uses for a definition that has no service (issue 511): a
   recording service tagged with the definition's id, and a '*' when its address
   is not the one FixtureDefinition gave it, so a test can tell the service for
   the OLD destination from the one for the NEW. Never a real service. *)
function FixtureBuilder(const aDefinition: TExternalLoggerDefinition): TExternalLoggerService;
var
   service: TRecordingService;
begin
   if (FailBuildFor <> '') and (aDefinition.Id = FailBuildFor) then
      begin
      raise EArgumentException.Create('fixture refused');
      end;
   Inc(BuiltCount);
   service := TRecordingService.Create;
   service.Tag := aDefinition.Id;
   if aDefinition.Address <> 'host-' + aDefinition.Id then
      begin
      service.Tag := aDefinition.Id + '*';
      end;
   Result := service;
end;

(* One running service per definition, in the order start-up would add them
   (active first, then the rest), each tagged with its definition's id. *)
function FixtureService(const aManager: TExternalLoggers;
   const aDefinition: TExternalLoggerDefinition; aActive: boolean): TRecordingService;
begin
   Result := TRecordingService.Create;
   Result.Tag := aDefinition.Id;
   aManager.Add(aDefinition.DeliveryId, Result, aActive, aDefinition.SettingsStamp);
end;

(* A new-contact message prepared and submitted in a row on this thread. *)
procedure SendOne(const aManager: TExternalLoggers; const aCall: string);
var
   msg: TQsoMessage;
   rec: ContestExchange;
begin
   msg := TQsoMessage.Create(qmNew, aCall);
   try
      rec := Default(ContestExchange);
      rec.Callsign := ShortString(aCall);
      aManager.PrepareMessage(msg, rec, NotCapturedMyFacts, '');
      aManager.SubmitMessage(msg);
   finally
      msg.Free;
   end;
end;

function SubmitsSoFar: string;
var
   i: integer;
begin
   Result := '';
   SubmitLock.Enter;
   try
      for i := 0 to SubmitLog.Count - 1 do
         begin
         if Result <> '' then
            begin
            Result := Result + ',';
            end;
         Result := Result + string(SubmitLog[i]);
         end;
   finally
      SubmitLock.Leave;
   end;
end;

procedure TExternalLoggersTests.LiveApplyTests;
var
   config: TExternalLoggerConfig;
   defA, defB, defC, defD: TExternalLoggerDefinition;
   manager: TExternalLoggers;
   sa, sb, sc: TRecordingService;
   snapshot: TExternalLoggerSnapshot;
   dispatcher: TQsoDispatcher;
   msg: TQsoMessage;
   rec: ContestExchange;
   switchedBefore: integer;
   path: string;
   database: TLogDatabase;
   repository: TLogRepository;
   query: TSQLQuery;
   rowId: Int64;
   probe: TWorkerProbe;
   deadline: QWord;
   workerSignal: TEvent;
begin
   SubmitLog := TStringList.Create;
   SubmitLock := TCriticalSection.Create;
   try
      BeginTest('live apply: enabling hands NEW contacts only, order follows the saved list, disabling stops new handoffs');
      config := TExternalLoggerConfig.Create;
      manager := TExternalLoggers.Create;
      try
         defA := FixtureDefinition(config, 'a', True);
         defB := FixtureDefinition(config, 'b', False);
         defC := FixtureDefinition(config, 'c', False);
         sa := FixtureService(manager, defA, True);
         sb := FixtureService(manager, defB, False);
         sc := FixtureService(manager, defC, False);
         SendOne(manager, 'W1');
         CheckEquals('a:W1', SubmitsSoFar);
         config.SetActive('b', True);
         CheckEquals(0, manager.ApplyConfiguration(config), 'nothing needs a restart');
         CheckEquals(1, sb.SwitchedOn, 'b was switched on by Save');
         SendOne(manager, 'W2');
         CheckEquals('a:W1,a:W2,b:W2', SubmitsSoFar,
            'b gets the contact logged after the switch, never the earlier one');
         (* Reorder: c on, then c, b, a. *)
         config.ActiveIds.Clear;
         config.ActiveIds.Add('c');
         config.ActiveIds.Add('b');
         config.ActiveIds.Add('a');
         CheckEquals(0, manager.ApplyConfiguration(config));
         SendOne(manager, 'W3');
         CheckEquals('a:W1,a:W2,b:W2,c:W3,b:W3,a:W3', SubmitsSoFar,
            'delivery order is the saved active order');
         (* Nothing changed: no service is touched again. *)
         switchedBefore := sa.SwitchedOn + sa.SwitchedOff + sb.SwitchedOn + sb.SwitchedOff +
            sc.SwitchedOn + sc.SwitchedOff;
         CheckEquals(0, manager.ApplyConfiguration(config));
         CheckEquals(switchedBefore, sa.SwitchedOn + sa.SwitchedOff + sb.SwitchedOn +
            sb.SwitchedOff + sc.SwitchedOn + sc.SwitchedOff, 'a repeated apply flips nothing');
         config.SetActive('a', False);
         config.SetActive('c', False);
         CheckEquals(0, manager.ApplyConfiguration(config));
         CheckEquals(1, sa.SwitchedOff);
         SendOne(manager, 'W4');
         CheckEquals('a:W1,a:W2,b:W2,c:W3,b:W3,a:W3,b:W4', SubmitsSoFar,
            'a switched-off logger is handed nothing new');
         CheckTrue(manager.StateSnapshot(defA.DeliveryId, snapshot));
         CheckFalse(snapshot.Active, 'the snapshot the grid reads follows the live switch');
      finally
         manager.Free;
         config.Free;
      end;

      BeginTest('live apply (issue 511): an unreadable key keeps the old service and says so; a new destination, an added and a removed logger apply at Save with no restart');
      SubmitLog.Clear;
      BuiltCount := 0;
      FailBuildFor := '';
      config := TExternalLoggerConfig.Create;
      manager := TExternalLoggers.Create;
      manager.Builder := FixtureBuilder;
      try
         defA := FixtureDefinition(config, 'a', True);
         defB := FixtureDefinition(config, 'b', True);
         defC := FixtureDefinition(config, 'c', False);
         sa := FixtureService(manager, defA, True);
         sb := FixtureService(manager, defB, True);
         sc := FixtureService(manager, defC, False);
         defA.ApiKey := 'a-new-key';
         CheckEquals(1, manager.ApplyConfiguration(config), 'a service that cannot take the new key is counted');
         CheckTrue(manager.StateSnapshot(defA.DeliveryId, snapshot));
         CheckTrue(snapshot.Stale, 'the grid is told');
         CheckTrue(snapshot.Active, 'and a keeps running with what it was started with');
         CheckTrue(snapshot.KeptReason <> '', 'and says why');
         CheckEquals(Ord(elsOldSettings),
            Ord(DeriveExternalLoggerState(True, True, snapshot, Default(TDeliveryCounts))));
         config.SetActive('a', False);
         CheckEquals(0, manager.ApplyConfiguration(config), 'switching a stale logger off needs nothing');
         CheckEquals(1, sa.SwitchedOff, 'off applies');
         config.SetActive('a', True);
         CheckEquals(1, manager.ApplyConfiguration(config));
         CheckEquals(1, sa.SwitchedOn, 'on does not (only the start-up call): it would send with the old key');
         defA.ApiKey := '';
         CheckEquals(0, manager.ApplyConfiguration(config), 'putting the key back clears it');
         CheckEquals(2, sa.SwitchedOn, 'and a comes back on');
         (* A new destination under the same definition: the old service is
            retired, a new one is built under the new delivery id. *)
         defB.Address := 'elsewhere';
         CheckEquals(0, manager.ApplyConfiguration(config), 'nothing is left unapplied');
         CheckEquals(1, BuiltCount, 'one service was built, for the new destination');
         CheckTrue(manager.StateSnapshot(defB.DeliveryId, snapshot), 'the new destination is running');
         CheckTrue(snapshot.Active);
         CheckEquals(1, sb.SwitchedOff, 'the old service was switched off');
         SendOne(manager, 'W5');
         CheckEquals('b*:W5,a:W5', SubmitsSoFar,
            'b goes to the NEW destination only (a was re-enabled after it: Order b, a)');
         (* Removing b, and adding d: d is built at Save and takes the next contact. *)
         config.RemoveDefinition('b');
         defD := FixtureDefinition(config, 'd', True);
         CheckEquals(0, manager.ApplyConfiguration(config), 'an added logger needs no restart');
         CheckEquals(2, BuiltCount);
         SendOne(manager, 'W6');
         CheckEquals('b*:W5,a:W5,a:W6,d:W6', SubmitsSoFar,
            'the removed logger is retired, the added one gets the next contact');
         (* Repeated Saves change nothing and build nothing. *)
         CheckEquals(0, manager.ApplyConfiguration(config));
         CheckEquals(0, manager.ApplyConfiguration(config));
         CheckEquals(2, BuiltCount, 'a repeated Save builds nothing');
         SendOne(manager, 'W7');
         CheckEquals('b*:W5,a:W5,a:W6,d:W6,a:W7,d:W7', SubmitsSoFar);
         (* OFF TO ON WITH A NEW LOGBOOK IN ONE SAVE: c was off at its old destination;
            one Save moves it AND switches it on. The old service is never switched
            on (it would send to the old destination); the new one takes the next contact. *)
         defC.Address := 'elsewhere';
         config.SetActive('c', True);
         CheckEquals(0, manager.ApplyConfiguration(config));
         CheckEquals(0, sc.SwitchedOn, 'the old destination was never switched on');
         CheckEquals(3, BuiltCount, 'a service for the new destination');
         SendOne(manager, 'W8');
         CheckEquals('b*:W5,a:W5,a:W6,d:W6,a:W7,d:W7,a:W8,d:W8,c*:W8', SubmitsSoFar,
            'only the new c takes it');
      finally
         manager.Free;
         config.Free;
      end;

      BeginTest('live apply (issue 511): a destination that comes back revives its service; a failed build says so and sends nothing');
      SubmitLog.Clear;
      BuiltCount := 0;
      FailBuildFor := '';
      config := TExternalLoggerConfig.Create;
      manager := TExternalLoggers.Create;
      manager.Builder := FixtureBuilder;
      try
         defA := FixtureDefinition(config, 'a', True);
         sa := FixtureService(manager, defA, True);
         defA.Address := 'elsewhere';
         CheckEquals(0, manager.ApplyConfiguration(config));
         CheckEquals(1, BuiltCount);
         defA.Address := 'host-a';
         CheckEquals(0, manager.ApplyConfiguration(config), 'back to the first destination');
         CheckEquals(1, BuiltCount, 'it is the SAME service again, never a second one on the same queue');
         SendOne(manager, 'W1');
         CheckEquals('a:W1', SubmitsSoFar, 'only the revived service takes the contact');
         (* A build that fails: the definition is on, nothing sends, and the row says why. *)
         FailBuildFor := 'z';
         defD := FixtureDefinition(config, 'z', True);
         CheckEquals(1, manager.ApplyConfiguration(config), 'counted: on but not being served as saved');
         CheckTrue(manager.StateSnapshot(defD.DeliveryId, snapshot), 'it is known');
         CheckTrue(snapshot.NotStartedReason <> '', 'with the reason');
         CheckEquals(Ord(elsNotSending),
            Ord(DeriveExternalLoggerState(True, True, snapshot, Default(TDeliveryCounts))));
         SendOne(manager, 'W2');
         CheckEquals('a:W1,a:W2', SubmitsSoFar, 'nothing is handed to the one that did not start');
         FailBuildFor := '';
         CheckEquals(0, manager.ApplyConfiguration(config), 'the next Save builds it');
         CheckTrue(manager.StateSnapshot(defD.DeliveryId, snapshot));
         CheckEquals('', snapshot.NotStartedReason);
      finally
         manager.Free;
         config.Free;
      end;

      BeginTest('live apply: a message prepared before Save is delivered once, one prepared after follows the new switches');
      config := TExternalLoggerConfig.Create;
      manager := TExternalLoggers.Create;
      dispatcher := TQsoDispatcher.Create;
      sa := nil;
      try
         SubmitLog.Clear;
         defA := FixtureDefinition(config, 'a', True);
         defB := FixtureDefinition(config, 'b', False);
         sa := FixtureService(manager, defA, True);
         sb := FixtureService(manager, defB, False);
         sa.Gate := TEvent.Create(nil, True, False, '');
         sa.Entered := TEvent.Create(nil, True, False, '');
         dispatcher.AddSink(TCompositeSink.Create(manager));
         rec := Default(ContestExchange);
         rec.Callsign := 'W1';
         msg := TQsoMessage.Create(qmNew, 'W1');
         manager.PrepareMessage(msg, rec, NotCapturedMyFacts, '');
         dispatcher.Post(msg);
         (* The dispatcher thread is now INSIDE a's SubmitOp, held open. *)
         CheckTrue(sa.Entered.WaitFor(3000) = wrSignaled, 'the dispatcher is mid-delivery');
         config.SetActive('a', False);
         config.SetActive('b', True);
         CheckEquals(0, manager.ApplyConfiguration(config), 'applied on this thread meanwhile');
         rec.Callsign := 'W2';
         msg := TQsoMessage.Create(qmNew, 'W2');
         manager.PrepareMessage(msg, rec, NotCapturedMyFacts, '');
         dispatcher.Post(msg);
         sa.Gate.SetEvent;
         CheckTrue(dispatcher.WaitIdle(3000), 'both delivered');
         CheckEquals('a:W1,b:W2', SubmitsSoFar,
            'W1 went to a once and not to b; W2 went to b and not to a: nothing lost, nothing doubled');
      finally
         if sa <> nil then
            begin
            sa.Gate.SetEvent;
            end;
         dispatcher.Free;
         if sa <> nil then
            begin
            sa.Gate.Free;
            sa.Entered.Free;
            sa.Gate := nil;
            sa.Entered := nil;
            end;
         manager.Free;
         config.Free;
      end;

      BeginTest('live apply (issue 511): a message prepared for the old destination goes there once, mid-delivery, while Save moves the logger; shutdown settles the retired service too');
      SubmitLog.Clear;
      BuiltCount := 0;
      FailBuildFor := '';
      config := TExternalLoggerConfig.Create;
      manager := TExternalLoggers.Create;
      manager.Builder := FixtureBuilder;
      dispatcher := TQsoDispatcher.Create;
      sa := nil;
      try
         defA := FixtureDefinition(config, 'a', True);
         sa := FixtureService(manager, defA, True);
         sa.Gate := TEvent.Create(nil, True, False, '');
         sa.Entered := TEvent.Create(nil, True, False, '');
         dispatcher.AddSink(TCompositeSink.Create(manager));
         rec := Default(ContestExchange);
         rec.Callsign := 'W1';
         msg := TQsoMessage.Create(qmNew, 'W1');
         manager.PrepareMessage(msg, rec, NotCapturedMyFacts, '');
         dispatcher.Post(msg);
         CheckTrue(sa.Entered.WaitFor(3000) = wrSignaled, 'the dispatcher is inside the old service');
         (* Save moves the logger to another destination while that delivery is open. *)
         defA.Address := 'elsewhere';
         CheckEquals(0, manager.ApplyConfiguration(config), 'applied on this thread meanwhile');
         CheckEquals(1, BuiltCount, 'a new service for the new destination');
         rec.Callsign := 'W2';
         msg := TQsoMessage.Create(qmNew, 'W2');
         manager.PrepareMessage(msg, rec, NotCapturedMyFacts, '');
         dispatcher.Post(msg);
         sa.Gate.SetEvent;
         CheckTrue(dispatcher.WaitIdle(3000), 'both delivered');
         CheckEquals('a:W1,a*:W2', SubmitsSoFar,
            'W1 reached the destination it was prepared for, once, and never the new one; W2 went only to the new one');
         CheckTrue(manager.StateSnapshot(defA.DeliveryId, snapshot), 'the saved destination is known');
         CheckTrue(snapshot.Active, 'and it is the new, running one');
         CheckEquals('', snapshot.NotStartedReason);
      finally
         if sa <> nil then
            begin
            sa.Gate.SetEvent;
            end;
         dispatcher.Free;
         if sa <> nil then
            begin
            sa.Gate.Free;
            sa.Entered.Free;
            sa.Gate := nil;
            sa.Entered := nil;
            end;
         manager.Free;
         config.Free;
      end;
   finally
      SubmitLock.Free;
      SubmitLock := nil;
      SubmitLog.Free;
      SubmitLog := nil;
   end;

   BeginTest('durable: a switch-off keeps what is queued, a switch-on captures only contacts logged while on, no backfill');
   path := UniqueTempFileName('tr4wextlog');
   DeleteFile(path);
   database := TLogDatabase.Create;
   probe := TWorkerProbe.Create('account', 'book', 'key', 'A', True, 'live');
   try
      database.CreateNew(path);
      repository := TLogRepository.Create(database);
      query := TSQLQuery.Create(nil);
      try
         rec := Default(ContestExchange);
         rec.Callsign := 'W1AW';
         rec.ceRecordKind := rkQSO;
         rec.ceComputerID := 'A';
         rowId := repository.SaveQSO(rec);
         probe.CaptureSavedQso(database, repository, rowId, True);
         probe.SetActive(False);
         rec.Callsign := 'W2';
         rowId := repository.SaveQSO(rec);
         probe.CaptureSavedQso(database, repository, rowId, True);
         probe.SetActive(True);
         rec.Callsign := 'W3';
         rowId := repository.SaveQSO(rec);
         probe.CaptureSavedQso(database, repository, rowId, True);
         repository.Commit;
         query.Database := database.Connection;
         query.Transaction := database.Transaction;
         query.SQL.Text := 'SELECT COUNT(*) FROM external_delivery';
         query.Open;
         CheckEquals(2, query.Fields[0].AsInteger,
            'W1 (queued before the switch-off) is kept; W2 (logged while off) is not backfilled; W3 is captured');
         query.Close;
         database.EndTransaction;
      finally
         query.Free;
         repository.Free;
      end;
   finally
      probe.Free;
      database.Free;
      DeleteFile(path);
      DeleteFile(path + '-wal');
      DeleteFile(path + '-shm');
   end;

   BeginTest('durable: switching off parks the worker, switching on never runs two, and the tick starts one');
   if Application <> nil then
      begin
      Application.Initialize;
      end;
   path := UniqueTempFileName('tr4wextlog');
   DeleteFile(path);
   database := TLogDatabase.Create;
   workerSignal := TEvent.Create(nil, True, False, '');
   probe := TWorkerProbe.Create('account', 'book', 'key', 'A', True, 'live');
   probe.WorkerEntered := workerSignal;
   try
      database.CreateNew(path);
      probe.AfterLogCommit(database);
      CheckEquals(1, probe.Started, 'the first commit starts the worker');
      probe.SetActive(False);
      deadline := GetTickCount64 + 5000;
      while (not probe.StopFinished) and (GetTickCount64 < deadline) do
         begin
         Sleep(5);
         end;
      CheckTrue(probe.StopFinished, 'the worker was asked to stop and left');
      probe.AfterLogCommit(database);
      CheckEquals(1, probe.Started, 'a switched-off logger starts nothing');
      probe.SetActive(True);
      probe.AfterLogCommit(database);
      CheckEquals(1, probe.Started, 'the retired worker is still parked: no second worker beside it');
      probe.Tick;
      CheckEquals(2, probe.Started, 'the tick frees the old one and starts the new one');
      probe.Tick;
      probe.AfterLogCommit(database);
      CheckEquals(2, probe.Started, 'and only one');
   finally
      probe.Free;
      workerSignal.Free;
      database.Free;
      DeleteFile(path);
      DeleteFile(path + '-wal');
      DeleteFile(path + '-shm');
   end;

   (* ISSUE 311: A WORKER WHOSE CONNECTION FAILED -- the log's drive went away
     -- stopped for the session. The next logged QSO now starts a new one.
     The worker here fails at its open (a missing file), which ends the same
     way a dead connection's statement does: DELIVERY_STOPPED, then exit. *)
   BeginTest('durable: a worker that stopped on a failure is started again by the next QSO');
   path := UniqueTempFileName('tr4wextlog');
   DeleteFile(path);
   database := TLogDatabase.Create;
   probe := TWorkerProbe.Create('account', 'book', 'key', 'A', True, 'live');
   try
      database.CreateNew(path);
      probe.WorkerFileName := path + '.gone';
      probe.AfterLogCommit(database);
      CheckEquals(1, probe.Started, 'the first commit starts the worker');
      deadline := GetTickCount64 + 5000;
      while (not probe.StopFinished) and (GetTickCount64 < deadline) do
         begin
         Sleep(5);
         end;
      CheckTrue(probe.StopFinished, 'it could not open its log, stopped and exited');

      probe.WorkerFileName := '';
      probe.AfterLogCommit(database);
      CheckEquals(2, probe.Started, 'the next QSO starts a new worker');
      probe.AfterLogCommit(database);
      CheckEquals(2, probe.Started, 'and only one: a running worker is not restarted');
   finally
      probe.Free;
      database.Free;
      DeleteFile(path);
      DeleteFile(path + '-wal');
      DeleteFile(path + '-shm');
   end;
end;

(* A comma list in a fixed order. The order a worker takes queued contacts in
   is not a contract (two rows of one second tie), so a test compares sets. *)
function CanonList(const aList: string): string;
var
   items: TStringList;
begin
   items := TStringList.Create;
   try
      items.Delimiter := ',';
      items.StrictDelimiter := True;
      items.DelimitedText := aList;
      items.Sort;
      Result := items.DelimitedText;
   finally
      items.Free;
   end;
end;

(* The stand-in for uLogStore.LogStoreResendToExternalLogger (issue 520): the
   same steps against the test's own log and service, nothing global. *)
function OffRun(const aDeliveryId: string; aMode: TResendMode;
   const aTally: TResendTally; out aRefusal: string): boolean;
begin
   Result := OffService.ResendQsos(OffDatabase, OffRepository, aDeliveryId, aMode,
      aTally, aRefusal);
   if Result then
      begin
      OffRepository.Commit;
      OffDatabase.EndTransaction;
      if not aTally.DryRun then
         begin
         OffService.AfterLogCommit(OffDatabase);
         end;
      end
   else
      begin
      OffDatabase.EndTransaction;
      end;
end;

function OffAsk(const aLogName, aDestination: string; aCount: integer;
   const aLoggerName: string): boolean;
begin
   Inc(OffAsked);
   OffAskedLog := aLogName;
   OffAskedDestination := aDestination;
   OffAskedCount := aCount;
   Result := OffAnswer;
end;

(* ISSUE 520: a one-off resync of a logger that is switched OFF. Stub client,
   a temporary log, nothing real is contacted. *)
procedure TExternalLoggersTests.OffResyncTests;
var
   config: TExternalLoggerConfig;
   def: TExternalLoggerDefinition;
   probe: TWorkerProbe;
   database: TLogDatabase;
   repository: TLogRepository;
   entered, gate: TEvent;
   snapshot: TExternalLoggerSnapshot;
   counts: TDeliveryCounts;
   tally: TResendTally;
   path, oldId, refusal: string;
   toSend, startedBefore, round: integer;
   deadline: QWord;

   procedure LogOff(const aCall: string);
   var
      rec: ContestExchange;
      rowId: Int64;
   begin
      rec := Default(ContestExchange);
      rec.Callsign := ShortString(aCall);
      rec.ceRecordKind := rkQSO;
      rec.ceComputerID := 'A';
      rowId := repository.SaveQSO(rec);
      probe.CaptureSavedQso(database, repository, rowId, True);
      repository.Commit;
      database.EndTransaction;
      probe.AfterLogCommit(database);
   end;

   function Delivered: string;
   var
      i: integer;
   begin
      Result := '';
      KeyLock.Enter;
      try
         for i := 0 to KeyLog.Count - 1 do
            begin
            if Result <> '' then
               begin
               Result := Result + ',';
               end;
            Result := Result + string(KeyLog[i]);
            end;
      finally
         KeyLock.Leave;
      end;
   end;

   procedure TickUntil(const aWanted: string);
   begin
      deadline := GetTickCount64 + 8000;
      while (CanonList(Delivered) <> CanonList(aWanted)) and (GetTickCount64 < deadline) do
         begin
         probe.Tick;
         Sleep(10);
         end;
   end;

   (* Ticks the watchdog until the batch is no longer reported. *)
   procedure TickUntilBatchEnds;
   begin
      deadline := GetTickCount64 + 8000;
      repeat
         probe.Tick;
         Sleep(10);
         probe.FillSnapshot(snapshot);
      until (not snapshot.Resyncing) or (GetTickCount64 > deadline);
   end;

   procedure Snap;
   begin
      snapshot := Default(TExternalLoggerSnapshot);
      probe.FillSnapshot(snapshot);
      counts := ExternalDeliveryCounts(path, oldId);
   end;

begin
   BeginTest('off resync (issue 520): a logger that is off sends its batch once, stays off and ends by itself');
   if Application <> nil then
      begin
      Application.Initialize;
      end;
   path := UniqueTempFileName('tr4wextlog');
   DeleteFile(path);
   KeyLog := TStringList.Create;
   KeyLock := TCriticalSection.Create;
   entered := TEvent.Create(nil, True, False, '');
   gate := TEvent.Create(nil, True, True, '');
   config := TExternalLoggerConfig.Create;
   database := TLogDatabase.Create;
   repository := nil;
   probe := nil;
   tally := nil;
   GateRetry := False;
   try
      def := FixtureDefinition(config, 'a', False);
      def.Account := 'account';
      def.Logbook := 'book';
      def.LogbookName := 'My Logbook';
      def.ApiKey := 'old-key';
      oldId := def.DeliveryId;
      probe := TWorkerProbe.Create('account', 'book', 'old-key', 'A', False, oldId);
      probe.WorkerEntered := entered;
      probe.WorkerGate := gate;
      database.CreateNew(path);
      repository := TLogRepository.Create(database);
      OffDatabase := database;
      OffRepository := repository;
      OffService := probe;
      LogOff('W1');
      LogOff('W2');
      LogOff('W3');
      CheckEquals(0, ExternalDeliveryCounts(path, oldId).Pending,
         'contacts logged while it is off are neither queued nor sent');
      CheckEquals(0, probe.Started, 'and no worker runs');

      (* CANCEL AT THE CONFIRMATION: the dry run counts, the question names the
         log, the destination and the number, and a No queues nothing. *)
      OffAnswer := False;
      OffAsked := 0;
      CheckFalse(ConfirmOffResync(def, rmUndelivered, 'contest.db', OffRun, OffAsk,
         refusal, toSend), 'Cancel is not a yes');
      CheckEquals(1, OffAsked, 'the operator was asked once');
      CheckEquals(3, OffAskedCount, 'with how many contacts');
      CheckEquals('contest.db', OffAskedLog, 'for which contest log');
      CheckTrue(Pos('My Logbook', OffAskedDestination) > 0, 'to which logbook (its name)');
      CheckEquals('', refusal, 'a Cancel is not a refusal');
      Snap;
      CheckEquals(0, counts.Pending, 'Cancel queued nothing');
      CheckEquals(0, probe.Started, 'and started nothing');
      CheckFalse(snapshot.Resyncing, 'and the logger is not resyncing');

      (* THE BATCH: agreed, sent once, ends by itself, stays off. *)
      OffAnswer := True;
      CheckTrue(ConfirmOffResync(def, rmUndelivered, 'contest.db', OffRun, OffAsk,
         refusal, toSend), 'agreed');
      CheckEquals(3, toSend);
      tally := TResendTally.Create;
      tally.WhileOff := True;
      CheckTrue(OffRun(oldId, rmUndelivered, tally, refusal), 'the batch is queued');
      CheckEquals(3, tally.Queued);
      tally.Free;
      tally := TResendTally.Create;
      tally.WhileOff := True;
      CheckFalse(OffRun(oldId, rmUndelivered, tally, refusal), 'a second batch is refused while one runs');
      CheckEquals('RESEND_BATCH_RUNNING', refusal);
      tally.Free;
      tally := nil;
      TickUntil('old-key:W3,old-key:W2,old-key:W1');
      CheckEquals(CanonList('old-key:W3,old-key:W2,old-key:W1'), CanonList(Delivered), 'every contact of the batch went out');
      TickUntilBatchEnds;
      Snap;
      CheckFalse(snapshot.Resyncing, 'the batch ended by itself');
      CheckEquals('', snapshot.ResyncStopCode, 'ended because the queue was empty, not on an error');
      CheckEquals(0, counts.Pending, 'nothing is left queued');
      CheckEquals(Ord(elsDisabled), Ord(DeriveExternalLoggerState(False, True, snapshot, counts)),
         'and it reads Disabled again');
      CheckEquals(1, probe.Started, 'one worker, and it is gone');
      LogOff('W4');
      probe.Tick;
      CheckEquals(CanonList('old-key:W3,old-key:W2,old-key:W1'), CanonList(Delivered), 'a new contact is still not sent: it stays off');
      CheckEquals(1, probe.Started);

      BeginTest('off resync (issue 520): a contact logged DURING the batch is neither queued nor sent');
      gate.ResetEvent;
      entered.ResetEvent;
      LogOff('X1');
      tally := TResendTally.Create;
      tally.WhileOff := True;
      CheckTrue(OffRun(oldId, rmUndelivered, tally, refusal));
      tally.Free;
      tally := nil;
      CheckTrue(entered.WaitFor(5000) = wrSignaled, 'the batch is sending');
      Snap;
      CheckTrue(snapshot.Resyncing, 'it reads as resyncing');
      CheckEquals(Ord(elsResyncing), Ord(DeriveExternalLoggerState(False, True, snapshot, counts)),
         'Resyncing (logger stays off)');
      LogOff('LATE');
      gate.SetEvent;
      TickUntilBatchEnds;
      Snap;
      CheckFalse(Pos('LATE', Delivered) > 0, 'the late contact was not sent');
      CheckEquals(0, counts.Pending, 'and was not queued');

      BeginTest('off resync (issue 520): a delivery that must be retried stops the batch with its reason; the rest stays queued');
      GateRetry := True;
      gate.SetEvent;
      LogOff('Y1');
      tally := TResendTally.Create;
      tally.WhileOff := True;
      CheckTrue(OffRun(oldId, rmUndelivered, tally, refusal));
      tally.Free;
      tally := nil;
      deadline := GetTickCount64 + 8000;
      repeat
         probe.Tick;
         Sleep(10);
         Snap;
      until ((not snapshot.Resyncing) and (snapshot.ResyncStopCode <> '')) or
         (GetTickCount64 > deadline);
      CheckEquals('FIXTURE_RETRY', snapshot.ResyncStopCode, 'the stop says why');
      CheckEquals(Ord(elsDisabled), Ord(DeriveExternalLoggerState(False, True, snapshot, counts)),
         'and the logger reads Disabled');
      CheckTrue(Pos('FIXTURE_RETRY', ExternalLoggerStateText(elsDisabled, snapshot, counts)) > 0,
         'with the reason in the text');
      CheckTrue(counts.Pending >= 1, 'what was not sent stays queued');
      GateRetry := False;

      BeginTest('off resync (issue 520): a second Resync sends the put-off contact now, not after its retry delay');
      tally := TResendTally.Create;
      tally.WhileOff := True;
      CheckTrue(OffRun(oldId, rmUndelivered, tally, refusal));
      tally.Free;
      tally := nil;
      TickUntilBatchEnds;
      Snap;
      CheckFalse(snapshot.Resyncing, 'the batch ended');
      CheckEquals('', snapshot.ResyncStopCode, 'because nothing was left');
      CheckEquals(0, counts.Pending, 'the put-off contact was sent');

      BeginTest('off resync (issue 520): a worker the watchdog gives up on ends the batch, and Resync works again');
      (* REPEATED because the old worker settles its delivery while the new
         batch is being queued: a resend that read before it took the write
         lock was refused about once in thirteen rounds. *)
      for round := 1 to 40 do
         begin
         gate.ResetEvent;
         entered.ResetEvent;
         LogOff('S1');
         tally := TResendTally.Create;
         tally.WhileOff := True;
         CheckTrue(OffRun(oldId, rmUndelivered, tally, refusal));
         tally.Free;
         tally := nil;
         CheckTrue(entered.WaitFor(5000) = wrSignaled, 'the batch is sending');
         probe.Stall;
         Snap;
         CheckFalse(snapshot.Resyncing, 'it no longer reads as resyncing');
         CheckEquals('DELIVERY_STALLED', snapshot.ResyncStopCode, 'and says why it stopped');
         gate.SetEvent;
         LogOff('S2');
         tally := TResendTally.Create;
         tally.WhileOff := True;
         OffRun(oldId, rmUndelivered, tally, refusal);
         CheckEquals('', refusal, 'a new batch is accepted');
         tally.Free;
         tally := nil;
         TickUntilBatchEnds;
         Snap;
         CheckEquals('', snapshot.ResyncStopCode, 'the new batch ended normally');
         CheckEquals(0, counts.Pending, 'with nothing left queued');
         end;

      BeginTest('off resync (issue 520): closing the log ends the batch and nothing resumes it');
      gate.ResetEvent;
      entered.ResetEvent;
      LogOff('Z1');
      tally := TResendTally.Create;
      tally.WhileOff := True;
      CheckTrue(OffRun(oldId, rmUndelivered, tally, refusal));
      tally.Free;
      tally := nil;
      CheckTrue(entered.WaitFor(5000) = wrSignaled, 'a batch is in flight');
      gate.SetEvent;
      probe.LogClosed;
      Snap;
      CheckFalse(snapshot.Resyncing, 'the batch is over');
      startedBefore := probe.Started;
      probe.AfterLogCommit(database);
      probe.Tick;
      CheckEquals(startedBefore, probe.Started, 'and it is not started again by itself');
   finally
      gate.SetEvent;
      tally.Free;
      repository.Free;
      probe.Free;
      database.Free;
      config.Free;
      entered.Free;
      gate.Free;
      OffService := nil;
      OffDatabase := nil;
      OffRepository := nil;
      FreeAndNil(KeyLog);
      FreeAndNil(KeyLock);
      DeleteFile(path);
      DeleteFile(path + '-wal');
      DeleteFile(path + '-shm');
   end;
end;

procedure TExternalLoggersTests.RefreshInPlaceTests;
var
   config: TExternalLoggerConfig;
   def, added: TExternalLoggerDefinition;
   manager: TExternalLoggers;
   probe: TWorkerProbe;
   database: TLogDatabase;
   repository: TLogRepository;
   entered, gate: TEvent;
   snapshot: TExternalLoggerSnapshot;
   counts: TDeliveryCounts;
   rowW5: Int64;
   path, oldId: string;
   deadline: QWord;

   function LogOne(const aCall: string): Int64;
   var
      rec: ContestExchange;
      rowId: Int64;
   begin
      rec := Default(ContestExchange);
      rec.Callsign := ShortString(aCall);
      rec.ceRecordKind := rkQSO;
      rec.ceComputerID := 'A';
      rowId := repository.SaveQSO(rec);
      probe.CaptureSavedQso(database, repository, rowId, True);
      repository.Commit;
      database.EndTransaction;
      probe.AfterLogCommit(database);
      Result := rowId;
   end;

   function Delivered: string;
   var
      i: integer;
   begin
      Result := '';
      KeyLock.Enter;
      try
         for i := 0 to KeyLog.Count - 1 do
            begin
            if Result <> '' then
               begin
               Result := Result + ',';
               end;
            Result := Result + string(KeyLog[i]);
            end;
      finally
         KeyLock.Leave;
      end;
   end;

   (* Ticks the watchdog, as its timer would, until the log reads aWanted. *)
   procedure TickUntil(const aWanted: string);
   begin
      deadline := GetTickCount64 + 8000;
      while (CanonList(Delivered) <> CanonList(aWanted)) and (GetTickCount64 < deadline) do
         begin
         probe.Tick;
         Sleep(10);
         end;
   end;

   (* Whether this provider's running service takes new settings in place. *)
   function Takes(const aProvider, aKey: string): boolean;
   var
      d: TExternalLoggerDefinition;
      service: TExternalLoggerService;
   begin
      d := TExternalLoggerDefinition.Create;
      try
         d.Name := 'one';
         d.ProviderId := aProvider;
         d.URL := 'https://logger.invalid';
         d.Address := 'localhost';
         d.Port := 1100;
         d.Account := 'account';
         d.Logbook := 'W1AW';
         d.ApiKey := 'first';
         service := CreateExternalLogger(d, 'A');
         try
            d.ApiKey := aKey;
            d.Name := 'renamed';
            d.VerifyServer := False;
            Result := service.RefreshSettings(d);
            if Result then
               begin
               CheckEquals('renamed', service.DisplayName, aProvider + ': the name is re-read');
               CheckFalse(service.VerifyServer, aProvider + ': the certificate choice is re-read');
               end;
         finally
            service.Free;
         end;
      finally
         d.Free;
      end;
   end;

begin
   BeginTest('refresh: every durable provider takes new settings; an empty key is refused where there is a key');
   CheckTrue(Takes('CLUBLOG', 'second'), 'Club Log');
   CheckTrue(Takes('WRL', 'second'), 'WRL');
   CheckTrue(Takes('CLOUDLOG', 'second'), 'Cloudlog');
   CheckTrue(Takes('QRZ', 'second'), 'QRZ');
   CheckTrue(Takes('ACLOG', ''), 'ACLog has no key, so an empty one is normal');
   CheckFalse(Takes('CLUBLOG', ''), 'Club Log, empty key');
   CheckFalse(Takes('WRL', ''), 'WRL, empty key');
   CheckFalse(Takes('CLOUDLOG', ''), 'Cloudlog, empty key');
   CheckFalse(Takes('QRZ', ''), 'QRZ, empty key');

   BeginTest('refresh: a new key is applied in place; the queued QSO goes out with it, and never two workers');
   if Application <> nil then
      begin
      Application.Initialize;
      end;
   path := UniqueTempFileName('tr4wextlog');
   DeleteFile(path);
   KeyLog := TStringList.Create;
   KeyLock := TCriticalSection.Create;
   entered := TEvent.Create(nil, True, False, '');
   gate := TEvent.Create(nil, True, False, '');
   config := TExternalLoggerConfig.Create;
   manager := TExternalLoggers.Create;
   database := TLogDatabase.Create;
   repository := nil;
   probe := nil;
   try
      def := FixtureDefinition(config, 'a', True);
      def.Account := 'account';
      def.Logbook := 'book';
      def.ApiKey := 'old-key';
      oldId := def.DeliveryId;
      probe := TWorkerProbe.Create('account', 'book', 'old-key', 'A', True, oldId);
      probe.WorkerEntered := entered;
      probe.WorkerGate := gate;
      manager.Add(oldId, probe, True, def.SettingsStamp);
      database.CreateNew(path);
      repository := TLogRepository.Create(database);
      LogOne('W1');
      CheckTrue(entered.WaitFor(5000) = wrSignaled, 'the old worker is sending W1');
      LogOne('W2');

      def.ApiKey := 'new-key';
      CheckEquals(0, manager.ApplyConfiguration(config), 'a new key needs no restart');
      CheckTrue(manager.StateSnapshot(oldId, snapshot));
      CheckFalse(snapshot.Stale, 'the row is no longer waiting');
      CheckFalse(snapshot.Halted, 'a worker retired on purpose is not a stalled one');
      probe.AfterLogCommit(database);
      probe.Tick;
      CheckEquals(1, probe.Started, 'the old worker is mid-request: no second worker beside it');
      gate.SetEvent;
      TickUntil('old-key:W1,new-key:W2');
      CheckEquals(CanonList('old-key:W1,new-key:W2'), CanonList(Delivered),
         'the request in flight finished; the queued one went out with the new key');
      CheckEquals(2, probe.Started);

      BeginTest('refresh: it clears what a restart would clear');
      probe.ForcePaused;
      def.ApiKey := 'third-key';
      CheckEquals(0, manager.ApplyConfiguration(config));
      CheckTrue(manager.StateSnapshot(oldId, snapshot));
      CheckFalse(snapshot.Halted, 'pause and notice are gone');
      LogOne('W3');
      TickUntil('old-key:W1,new-key:W2,third-key:W3');
      CheckEquals(CanonList('old-key:W1,new-key:W2,third-key:W3'), CanonList(Delivered), 'and it delivers again');
      CheckEquals(3, probe.Started);

      BeginTest('refresh: a key the vault could not read never replaces a working one');
      def.ApiKey := '';
      def.ApiKeyProtected := True;
      CheckEquals(1, manager.ApplyConfiguration(config), 'it is counted: on, but not served as saved');
      CheckTrue(manager.StateSnapshot(oldId, snapshot));
      CheckTrue(snapshot.Stale);
      CheckEquals(KEPT_KEY_EMPTY, snapshot.KeptReason, 'and the row says the key is the reason');
      LogOne('W4');
      TickUntil('old-key:W1,new-key:W2,third-key:W3,third-key:W4');
      CheckEquals(CanonList('old-key:W1,new-key:W2,third-key:W3,third-key:W4'), CanonList(Delivered),
         'the running logger still has its key');
      CheckEquals(3, probe.Started, 'and its worker was left alone');

      BeginTest('refresh (issue 511): a changed destination retires the old service and builds a new one; the old queue stays parked and comes back with its own destination');
      manager.Builder := FixtureBuilder;
      BuiltCount := 0;
      FailBuildFor := '';
      (* W5 is in flight and W6 is queued behind it when Save moves the logger. *)
      gate.ResetEvent;
      entered.ResetEvent;
      rowW5 := LogOne('W5');
      CheckTrue(entered.WaitFor(5000) = wrSignaled, 'W5 is in flight');
      LogOne('W6');
      def.ApiKey := 'fourth-key';
      def.Logbook := 'another';
      CheckEquals(0, manager.ApplyConfiguration(config), 'a new logbook is a new destination, served at Save');
      CheckFalse(manager.StateSnapshot(oldId, snapshot), 'the old service is retired: it is no longer a row');
      CheckTrue(manager.StateSnapshot(def.DeliveryId, snapshot), 'the new one is running');
      CheckEquals(1, BuiltCount);
      gate.SetEvent;
      TickUntil('old-key:W1,new-key:W2,third-key:W3,third-key:W4,third-key:W5');
      CheckEquals(CanonList('old-key:W1,new-key:W2,third-key:W3,third-key:W4,third-key:W5'), CanonList(Delivered),
         'the request in flight settled to the OLD destination, and W6 did not follow it anywhere');
      Sleep(200);
      TickUntil('old-key:W1,new-key:W2,third-key:W3,third-key:W4,third-key:W5');
      counts := ExternalDeliveryCounts(path, oldId);
      CheckEquals(1, counts.Pending, 'W6 stays parked under the old delivery id');
      CheckEquals(0, counts.InFlight, 'nothing is left in flight');
      counts := ExternalDeliveryCounts(path, def.DeliveryId);
      CheckEquals(0, counts.Pending + counts.InFlight + counts.Synced + counts.Uncertain + counts.Failed,
         'the new destination has no rows: the old queue was never moved');
      (* An edit of a contact bound to the old destination is captured nowhere while
         it is retired (as after a restart, when no service exists for it). *)
      manager.CaptureSavedQso(database, repository, rowW5, False);
      repository.Commit;
      database.EndTransaction;
      counts := ExternalDeliveryCounts(path, oldId);
      CheckEquals(1, counts.Pending, 'the edit queued nothing under the old id');
      counts := ExternalDeliveryCounts(path, def.DeliveryId);
      CheckEquals(0, counts.Pending + counts.InFlight + counts.Synced + counts.Uncertain + counts.Failed,
         'and nothing under the new one');
      added := FixtureDefinition(config, 'd', True);
      CheckEquals(0, manager.ApplyConfiguration(config), 'the added one is served at Save too');
      CheckEquals(2, BuiltCount);
      def.Logbook := 'book';
      CheckEquals(0, manager.ApplyConfiguration(config),
         'back at its own destination the old service returns, and takes the key');
      CheckEquals(2, BuiltCount, 'it was revived, not built again');
      CheckTrue(manager.StateSnapshot(oldId, snapshot));
      CheckFalse(snapshot.Stale, 'the revived service holds the saved settings');
      LogOne('W7');
      TickUntil('old-key:W1,new-key:W2,third-key:W3,third-key:W4,third-key:W5,fourth-key:W6,fourth-key:W7');
      CheckEquals(CanonList('old-key:W1,new-key:W2,third-key:W3,third-key:W4,third-key:W5,fourth-key:W6,fourth-key:W7'),
         CanonList(Delivered), 'the parked contact goes out when its own destination returns, with the key now saved');
      counts := ExternalDeliveryCounts(path, oldId);
      CheckEquals(0, counts.Pending, 'the old queue is empty');

      BeginTest('shutdown (issue 511): a retired service is settled at close, and what it still holds stays on disk');
      gate.ResetEvent;
      entered.ResetEvent;
      LogOne('W8');
      CheckTrue(entered.WaitFor(5000) = wrSignaled, 'W8 is in flight');
      LogOne('W9');
      def.Logbook := 'another';
      CheckEquals(0, manager.ApplyConfiguration(config), 'moved away again, with W8 in flight');
      gate.SetEvent;
      manager.LogClosed;
      Sleep(200);
      counts := ExternalDeliveryCounts(path, oldId);
      CheckEquals(0, counts.InFlight, 'the delivery in flight was settled, not abandoned');
      CheckEquals(1, counts.Pending, 'and the queued contact survives for the next session');
   finally
      gate.SetEvent;
      repository.Free;
      manager.Free;   (* owns the probe *)
      database.Free;
      config.Free;
      entered.Free;
      gate.Free;
      FreeAndNil(KeyLog);
      FreeAndNil(KeyLock);
      DeleteFile(path);
      DeleteFile(path + '-wal');
      DeleteFile(path + '-shm');
   end;
end;

(* WRL IS OFF WHEN A DIFFERENT CONTEST LOG IS OPEN (NY4I, 2026-12-20). *)
procedure TExternalLoggersTests.WrlLogSwitchTests;
var
   config: TExternalLoggerConfig;
   wrl, other: TExternalLoggerDefinition;
   switched: integer;
begin
   BeginTest('WRL switch rule: first run adopts, same log keeps, another log turns off, nothing to turn off');
   CheckFalse(WrlShouldTurnOff(True, '', 'C:\Logs\one.db'), 'no previous log: adopt silently');
   CheckFalse(WrlShouldTurnOff(True, 'C:\Logs\one.db', 'C:\Logs\one.db'), 'same file');
   CheckTrue(WrlShouldTurnOff(True, 'C:\Logs\one.db', 'C:\Logs\two.db'), 'another log');
   CheckFalse(WrlShouldTurnOff(False, 'C:\Logs\one.db', 'C:\Logs\two.db'), 'no active WRL');
   CheckFalse(WrlShouldTurnOff(True, 'C:\Logs\one.db', ''), 'unknown current file is not a different log');
   CheckTrue((not FileNameCaseSensitive) =
      (not WrlShouldTurnOff(True, 'C:\Logs\One.db', 'C:\logs\one.DB')),
      'a case difference follows the platform rule of File > Open Log');

   BeginTest('WRL switch step: WRL goes off, another active provider stays, an unchanged log leaves WRL on');
   config := TExternalLoggerConfig.Create;
   try
      config.Present := True;
      wrl := FixtureDefinition(config, 'wrl-1', True);
      wrl.ProviderId := 'WRL';
      other := FixtureDefinition(config, 'cloud-1', True);
      other.ProviderId := 'CLOUDLOG';
      CheckTrue(HasActiveWrl(config));

      (* the same log: the step is not run at all *)
      if WrlShouldTurnOff(HasActiveWrl(config), 'C:\Logs\one.db', 'C:\Logs\one.db') then
         begin
         TurnOffActiveWrl(config);
         end;
      CheckTrue(config.ActivePosition('wrl-1') > 0, 'unchanged log leaves WRL on');

      (* another log *)
      switched := 0;
      if WrlShouldTurnOff(HasActiveWrl(config), 'C:\Logs\one.db', 'C:\Logs\two.db') then
         begin
         switched := TurnOffActiveWrl(config);
         end;
      CheckEquals(1, switched);
      CheckEquals(0, config.ActivePosition('wrl-1'), 'WRL is no longer active');
      CheckTrue(config.ActivePosition('cloud-1') > 0, 'a non-WRL logger stays active');
      CheckEquals(2, config.Definitions.Count, 'definitions are kept, only switched off');
      CheckFalse(HasActiveWrl(config));
      CheckEquals(0, TurnOffActiveWrl(config), 'a second run changes nothing');
   finally
      config.Free;
   end;
end;
end.
