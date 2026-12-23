unit uDurableExternalLogger;
{$I tr4w.inc}

interface

uses
   VC, uQsoDispatcher, uExternalLoggerService, uLogDatabase, uLogRepository, uQsoMyFacts,
   uExternalDeliveryWorker, uLogConnectionWatch, uExternalLoggerActions,
   uExternalLoggerConfig, ExtCtrls;

type
   TDurableExternalLogger = class(TExternalLoggerService)
   protected
      FLoggerId, FPassword: string;
      FAccount, FLogbook, FApiKey, FFileName: string;
      FComputerId: AnsiChar;
      FEnabled, FPaused: boolean;
      FWorker: TExternalDeliveryWorker;
      FReported: boolean;
      FLocalNotice: string;
      (* The tick of the last 'QSO not sent' line, and how many QSOs were held
         back since it (the throttle: one line per minute, with a count). *)
      FNoticeTick: QWord;
      FNoticeHeld: integer;
      (* THE WATCHDOG (uLogConnectionWatch) -- a main-thread LCL timer, 1 s,
        alive while a worker is. It lives HERE because this is the only owner
        of a secondary connection, and its last resort (stop the worker,
        start another) is this owner's to take. *)
      FWatchdog: TTimer;
      (* A worker the watchdog gave up on: asked to stop, not yet exited. It
        is freed, and a new one started, once it has (never waited for on the
        main thread -- it may be stuck in the very statement that stalled). *)
      FStalled: TExternalDeliveryWorker;
      (* FStalled is there because the WATCHDOG gave up on it, not because this
        owner asked a healthy worker to stop; only the first is reported as a
        stalled delivery. *)
      FGaveUp: boolean;
      (* ISSUE 520, a ONE-OFF RESYNC BATCH of a logger that is switched OFF.
         Never FEnabled: the logger stays off (new contacts are neither queued
         nor sent), and these three are memory only, so a restart never resumes
         a batch. FBatchPending: queued, waiting for the commit and for any
         retiring worker to leave. FBatchRunning: FWorker is a drain-only
         worker. FBatchStopCode: why the last batch ended on a stop ('' = it
         ended because nothing was left, or was cancelled). Main thread. *)
      FBatchPending, FBatchRunning: boolean;
      FBatchStopCode: string;
      (* THE ONE WAY A WORKER IS RETIRED while the log stays open. *)
      procedure RetireWorker;
      (* Starts the drain-only worker for a pending batch when nothing else
         holds the slot: a worker still retiring (FStalled) keeps it pending
         for WatchdogTick. Needs FFileName. *)
      procedure StartPendingBatch;
      (* The batch is over or cancelled; its worker, if any, is left to the
         caller (RetireWorker) or the tick. *)
      procedure DropBatch;
      (* The credential this provider's workers are given: the definition's API
        key, unless a provider has none. '' means there is none to use. *)
      function CredentialOf(const aDefinition: TExternalLoggerDefinition): string; virtual;
      (* EVERYTHING A PROVIDER TAKES FROM ITS DEFINITION, in one place, so the
        constructor and RefreshSettings cannot differ. A provider overrides it,
        calls inherited, and reads every field of its own here. *)
      procedure ReadDefinition(const aDefinition: TExternalLoggerDefinition); virtual;
      procedure QueueDeliveryNotice;
      procedure ShowDeliveryNotice(aData: PtrInt);
      procedure StartWorker(aDrainOnly: boolean = False);
      (* A WORKER THAT STOPPED ON A FAILURE OF ITS OWN (DELIVERY_STOPPED) and
        has exited is freed and a new one started; True when it did. See the
        body for why, and for the stops it leaves alone. Main thread. *)
      function RestartWorkerStoppedByAFailure: boolean;
      procedure WatchdogTick(Sender: TObject);
      procedure WorkerStalled(aWatch: TLogConnectionWatch);
      (* The payload a delivery of this QSO carries: '{}' for a deleted one.
         The one place a capture and a resend build it.

         TWO KINDS OF FAILURE, kept apart. The builder refusing THIS QSO (a
         required field missing: EConvertError and the like) returns False with
         aCode naming the reason; the QSO cannot become this logger's contact,
         which is no reason to stop the logger. A failure to READ the QSO's
         station facts is storage, and propagates. *)
      function PayloadFor(aRepository: TLogRepository; aRowId: Int64;
         const aRec: ContestExchange; out aPayload, aCode: string): boolean;
      (* One non-modal line on the quick-command panel, at most once a minute. *)
      procedure AnnounceNotDeliverable(const aCall, aCode: string);
   public
      function BuildPayload(const aRecord: ContestExchange; const aFacts: TQsoMyFacts;
                            const aSent: AnsiString): string; virtual; abstract;
      function CreateWorker: TExternalDeliveryWorker; virtual; abstract;
      (* Whether a contact already delivered can be REPLACED at the
         destination (an edit call exists). True by default; Cloudlog and ACLog
         say False, so 'resend all' leaves a delivered contact there alone
         rather than creating a second row. *)
      function CanUpdateDelivered: boolean; virtual;
   public
      constructor Create(const aLoggerId, aAccount, aLogbook, aApiKey: string;
                         aComputerId: AnsiChar; aEnabled: boolean);
      destructor Destroy; override;
      function PrepareOp(const aKind: TQsoMessageKind; const ce: ContestExchange;
                         const aFacts: TQsoMyFacts; const aRecordedSent: AnsiString;
                         out aCommand1: string; out aCommand2: string): TQsoExternalOp; override;
      procedure SubmitOp(const aOp: TQsoExternalOp; const aCommand1: string;
                         const aCommand2: string; const aDescription: string); override;
      function LookupCallsign(ce: ContestExchange): integer; override;
      procedure CaptureSavedQso(aDatabase: TLogDatabase; aRepository: TLogRepository;
                                aRowId: Int64; aNew: boolean); override;
      procedure AfterLogCommit(aDatabase: TLogDatabase); override;
      function ResendQsos(aDatabase: TLogDatabase; aRepository: TLogRepository;
         const aDeliveryId: string; aMode: TResendMode; const aTally: TResendTally;
         out aRefusal: string): boolean; override;
      procedure LogClosed; override;
      procedure RequestStop; override;
      procedure SetActive(aActive: boolean); override;
      function RefreshSettings(const aDefinition: TExternalLoggerDefinition): boolean;
         override;
      function KeptOldReason(const aDefinition: TExternalLoggerDefinition): string;
         override;
      procedure FillSnapshot(var aSnapshot: TExternalLoggerSnapshot); override;
      function ResyncsWhileOff: boolean; override;
      function QueuesCommands: boolean; override;
      function StopFinished: boolean; override;
      procedure DetachOwner; override;
   end;

implementation

uses
   SysUtils, sqldb, Generics.Collections, uExternalDelivery,  PostUnit, Log4D,
   uAppStrings, TF, Forms, logwind;

constructor TDurableExternalLogger.Create(const aLoggerId, aAccount, aLogbook, aApiKey: string;
   aComputerId: AnsiChar; aEnabled: boolean);
begin
   inherited Create;
   FLoggerId := aLoggerId;
   FAccount := aAccount;
   FLogbook := aLogbook;
   FApiKey := aApiKey;
   FComputerId := aComputerId;
   FEnabled := aEnabled;
end;

destructor TDurableExternalLogger.Destroy;
begin
   LogClosed;
   inherited Destroy;
end;

function TDurableExternalLogger.PrepareOp(const aKind: TQsoMessageKind;
   const ce: ContestExchange; const aFacts: TQsoMyFacts; const aRecordedSent: AnsiString;
   out aCommand1: string; out aCommand2: string): TQsoExternalOp;
begin
   aCommand1 := '';
   aCommand2 := '';
   Result := xoNone;  (* Delivery was captured with the QSO, not in this volatile queue. *)
end;

procedure TDurableExternalLogger.SubmitOp(const aOp: TQsoExternalOp;
   const aCommand1, aCommand2, aDescription: string);
begin
end;

function TDurableExternalLogger.LookupCallsign(ce: ContestExchange): integer;
begin
   Result := -1;
end;

function TDurableExternalLogger.CanUpdateDelivered: boolean;
begin
   Result := True;
end;

function TDurableExternalLogger.PayloadFor(aRepository: TLogRepository; aRowId: Int64;
   const aRec: ContestExchange; out aPayload, aCode: string): boolean;
var
   facts: TQsoMyFacts;
   sent: AnsiString;
begin
   aPayload := '{}';
   aCode := '';
   Result := True;
   if not aRec.ceQSO_Deleted then
      begin
      aRepository.LoadQSOMyFacts(aRowId, facts, sent);
      try
         aPayload := BuildPayload(aRec, facts, sent);
      except
         on E: Exception do
            begin
            Result := False;
            aPayload := '';
            aCode := NotDeliverableCode(E.Message);
            (* The message names a missing field, never a secret or a path. *)
            TLogLogger.GetLogger(FLoggerId).Warn(
               '[ExternalDelivery] QSO %s cannot be sent to this logger (%s: %s); ' +
               'delivery continues for the other QSOs.',
               [string(aRec.Callsign), aCode, E.Message]);
            end;
      end;
      end;
end;

procedure TDurableExternalLogger.AnnounceNotDeliverable(const aCall, aCode: string);
var
   now: QWord;
begin
   Inc(FNoticeHeld);
   now := GetTickCount64;
   if (not NotDeliverableNoticeDue(now, FNoticeTick)) or tSilentExport then
      begin
      Exit;
      end;
   if FNoticeHeld = 1 then
      begin
      QuickDisplay(UnicodeFormat(SLoggerQsoNotSent,
         [DisplayName, aCall, NotDeliverableReasonText(aCode)]));
      end
   else
      begin
      QuickDisplay(UnicodeFormat(SLoggerQsosNotSent,
         [DisplayName, FNoticeHeld, aCall, NotDeliverableReasonText(aCode)]));
      end;
   FNoticeTick := now;
   FNoticeHeld := 0;
end;

type
   (* One QSO of the open log and what this destination remembers of it. *)
   TResendRow = class
   public
      RowId: Int64;
      Guid, State, RemoteId, Account, Logbook: string;
      HasRow: boolean;
   end;

(* RESEND (issue 356). The decisions are uExternalLoggerActions.ResendVerdict's;
   this reads the rows, applies them and counts. One savepoint around it all,
   so a failure part-way leaves nothing queued, and the capture's own rule is
   kept: a failure here does NOT pause the logger (nothing was lost; the
   operator can try again). The caller commits and wakes the worker. *)
function TDurableExternalLogger.ResendQsos(aDatabase: TLogDatabase;
   aRepository: TLogRepository; const aDeliveryId: string; aMode: TResendMode;
   const aTally: TResendTally; out aRefusal: string): boolean;
var
   rows: TObjectList<TResendRow>;
   row: TResendRow;
   q: TSQLQuery;
   delivery: TExternalDelivery;
   rec: ContestExchange;
   key: TDeliveryKey;
   verdict: TResendVerdict;
   lastId: Int64;
   canUpdate, savepointOpen, writing, offBatch: boolean;
   payload, code: string;
begin
   Result := False;
   aRefusal := '';
   if aDeliveryId <> FLoggerId then
      begin
      aRefusal := 'RESEND_NOT_RUNNING';
      Exit;
      end;
   (* ISSUE 520. A logger that is OFF resyncs only as a one-off batch the
      operator asked for (TResendTally.WhileOff), only where the provider can
      count and end one, and only one at a time. A dry run decides and counts
      like the real thing and writes nothing. *)
   writing := not aTally.DryRun;
   offBatch := False;
   if not FEnabled then
      begin
      if not (aTally.WhileOff and ResyncsWhileOff) then
         begin
         aRefusal := 'RESEND_NOT_ACTIVE';
         Exit;
         end;
      if FBatchPending or FBatchRunning then
         begin
         aRefusal := 'RESEND_BATCH_RUNNING';
         Exit;
         end;
      if FApiKey = '' then
         begin
         (* Nothing could be sent, and the status would read "Resyncing" for ever. *)
         aRefusal := 'LOGGER_SETUP_REQUIRED';
         Exit;
         end;
      offBatch := True;
      end;
   if (FAccount = '') or (FLogbook = '') then
      begin
      aRefusal := 'LOGGER_SETUP_REQUIRED';
      Exit;
      end;
   canUpdate := CanUpdateDelivered;
   rows := TObjectList<TResendRow>.Create(True);
   savepointOpen := False;
   try
      try
         if writing then
            begin
            aDatabase.Connection.ExecuteDirect('SAVEPOINT external_resend');
            savepointOpen := True;
            (* THE WRITE LOCK BEFORE THE READ. A delivery worker that commits
               between the read below and the first write makes this snapshot
               stale, and SQLite then refuses the write at once ("database is
               locked"), whatever the busy timeout. A write that changes no row
               takes the lock here, waiting for a worker if it must. *)
            aDatabase.Connection.ExecuteDirect('DELETE FROM external_delivery WHERE 0');
            end;
         (* Read every QSO and its row first and close the cursor: the capture
            below runs its own statements on this connection. A contact with
            two rows for this logger (a hand edit; capture keeps edits on the
            first) is judged by its first. *)
         q := TSQLQuery.Create(nil);
         try
            q.Database := aDatabase.Connection;
            q.Transaction := aDatabase.Transaction;
            q.UsePrimaryKeyAsKey := False;
            q.SQL.Text := 'SELECT q.id, q.guid, d.state, d.remote_id, d.account, d.logbook ' +
               'FROM qso q LEFT JOIN external_delivery d ON d.contact = q.guid ' +
               'AND d.logger = :logger WHERE q.record_kind = ''QSO'' AND q.deleted = 0 ' +
               'ORDER BY q.id';
            q.ParamByName('logger').AsUTF8String := UTF8Encode(FLoggerId);
            q.Open;
            lastId := -1;
            while not q.EOF do
               begin
               if q.Fields[0].AsLargeInt <> lastId then
                  begin
                  lastId := q.Fields[0].AsLargeInt;
                  row := TResendRow.Create;
                  rows.Add(row);
                  row.RowId := lastId;
                  row.Guid := UTF8Decode(q.Fields[1].AsUTF8String);
                  row.HasRow := not q.Fields[2].IsNull;
                  row.State := UTF8Decode(q.Fields[2].AsUTF8String);
                  row.RemoteId := UTF8Decode(q.Fields[3].AsUTF8String);
                  row.Account := UTF8Decode(q.Fields[4].AsUTF8String);
                  row.Logbook := UTF8Decode(q.Fields[5].AsUTF8String);
                  end;
               q.Next;
               end;
            q.Close;
         finally
            q.Free;
         end;
         delivery := TExternalDelivery.Create(aDatabase);
         try
            for row in rows do
               begin
               verdict := ResendVerdict(aMode, row.HasRow, row.State,
                  row.RemoteId <> '', canUpdate);
               if verdict in [rvCreate, rvRequeue] then
                  begin
                  if not aRepository.LoadQSO(row.RowId, rec) or (rec.ceRecordKind <> rkQSO) then
                     begin
                     Continue;
                     end;
                  if (verdict = rvCreate) and
                     not QsoWasLoggedHere(rec.ceComputerID, FComputerId) then
                     begin
                     (* A peer's QSO: that station uploads it (the capture's rule). *)
                     verdict := rvNotOurs;
                     end;
                  end;
               case verdict of
                  rvCreate:
                     begin
                     key.Logger := FLoggerId;
                     key.Account := FAccount;
                     key.Logbook := FLogbook;
                     key.Contact := row.Guid;
                     if not writing then
                        begin
                        (* a dry run counts the verdict and queues nothing *)
                        end
                     else if PayloadFor(aRepository, row.RowId, rec, payload, code) then
                        begin
                        delivery.Enqueue(key, payload, False);
                        end
                     else
                        begin
                        (* One QSO the builder refuses does not stop the
                           resend: it is marked failed with its reason. *)
                        delivery.RecordNotDeliverable(key, code);
                        verdict := rvNotDeliverable;
                        end;
                     end;
                  rvRequeue:
                     begin
                     (* The row's own destination (the original uploader's
                        ownership), a fresh payload in case the QSO was edited
                        while this logger was off, then the requeue. Enqueue
                        alone moves the row when the payload changed, and
                        Requeue then matches nothing. *)
                     key.Logger := FLoggerId;
                     key.Account := row.Account;
                     key.Logbook := row.Logbook;
                     key.Contact := row.Guid;
                     if not writing then
                        begin
                        (* a dry run counts the verdict and queues nothing *)
                        end
                     else if PayloadFor(aRepository, row.RowId, rec, payload, code) then
                        begin
                        delivery.Enqueue(key, payload, False);
                        delivery.Requeue(key);
                        end
                     else
                        begin
                        delivery.RecordNotDeliverable(key, code);
                        verdict := rvNotDeliverable;
                        end;
                     end;
               end;
               aTally.Add(verdict);
               end;
            if writing and offBatch then
               begin
               (* A contact the last batch had to put off waits out its retry
                  delay (minutes). A batch does not wait, so without this a second
                  Resync would skip it and end at once. *)
               delivery.MakePendingDueNow(FLoggerId, FAccount);
               end;
         finally
            delivery.Free;
         end;
         if writing and FPaused then
            begin
            (* THE OPERATOR'S EXPLICIT ACTION is what resumes a logger paused
               after a storage failure: this resend has just looked at every QSO
               of the log (the ones the gap missed have no row, so they were
               created above), so the gap is closed. The marker goes inside the
               savepoint, so it is cleared only if the resend is kept. *)
            q := TSQLQuery.Create(nil);
            try
               q.Database := aDatabase.Connection;
               q.Transaction := aDatabase.Transaction;
               q.SQL.Text := 'DELETE FROM session_state WHERE key = :key';
               q.ParamByName('key').AsUTF8String := UTF8Encode(ExternalDeliveryGapKey(FLoggerId));
               q.ExecSQL;
            finally
               q.Free;
            end;
            end;
         if writing then
            begin
            aDatabase.Connection.ExecuteDirect('RELEASE SAVEPOINT external_resend');
            savepointOpen := False;
            end;
         Result := True;
         if writing and offBatch then
            begin
            (* The caller commits, then AfterLogCommit starts the one-off worker. *)
            FBatchPending := True;
            FBatchStopCode := '';
            end;
         if writing and FPaused then
            begin
            FPaused := False;
            FReported := False;
            aTally.Resumed := True;
            (* AfterLogCommit stopped the worker when the pause began and left
               it in place; retire it, so the watchdog starts a fresh one. *)
            RetireWorker;
            TLogLogger.GetLogger(FLoggerId).Warn('[ExternalDelivery] Delivery resumed by the ' +
               'operator''s resync.');
            end;
      except
         on E: Exception do
            begin
            aRefusal := 'RESEND_FAILED';
            TLogLogger.GetLogger(FLoggerId).Error('[ExternalDelivery] Resend failed (%s); ' +
               'nothing was queued.', [E.ClassName]);
            if savepointOpen then
               begin
               try
                  aDatabase.Connection.ExecuteDirect('ROLLBACK TO SAVEPOINT external_resend');
                  aDatabase.Connection.ExecuteDirect('RELEASE SAVEPOINT external_resend');
                  aRepository.ReprepareAfterSavepointRollback;
               except
                  on rollbackError: Exception do
                     begin
                     TLogLogger.GetLogger(FLoggerId).Error(
                        '[ExternalDelivery] Resend rollback failed too (%s)',
                        [rollbackError.ClassName]);
                     end;
               end;
               end;
            end;
      end;
   finally
      rows.Free;
   end;
end;

procedure TDurableExternalLogger.CaptureSavedQso(aDatabase: TLogDatabase;
   aRepository: TLogRepository; aRowId: Int64; aNew: boolean);
var
   rec: ContestExchange;
   key: TDeliveryKey;
   destinations: array of TDeliveryKey;
   i: integer;
   payload, code: string;
   q: TSQLQuery;
   delivery: TExternalDelivery;
   savepointOpen, deliverable, announce: boolean;
begin
   announce := False;
   code := '';
   if (not FEnabled and aNew) or FPaused or (FAccount = '') or (FLogbook = '') then
      begin
      Exit;
      end;
   if not aRepository.LoadQSO(aRowId, rec) or (rec.ceRecordKind <> rkQSO) then
      begin
      Exit;
      end;
   savepointOpen := False;
   try
      aDatabase.Connection.ExecuteDirect('SAVEPOINT external_capture');
      savepointOpen := True;
      key.Logger := FLoggerId;
      key.Account := FAccount;
      key.Logbook := FLogbook;
      q := TSQLQuery.Create(nil);
      try
         q.Database := aDatabase.Connection;
         q.Transaction := aDatabase.Transaction;
         q.UsePrimaryKeyAsKey := False;
         q.SQL.Text := 'SELECT guid FROM qso WHERE id = :id';
         q.ParamByName('id').AsLargeInt := aRowId;
         q.Open;
         key.Contact := UTF8Decode(q.Fields[0].AsUTF8String);
         q.Close;
         (* An existing binding is the original uploader's durable ownership.
            It survives an edited computer ID and a changed setup destination. *)
         q.SQL.Text := 'SELECT account, logbook FROM external_delivery ' +
            'WHERE logger = :logger AND contact = :contact';
         q.ParamByName('logger').AsUTF8String := UTF8Encode(FLoggerId);
         q.ParamByName('contact').AsUTF8String := UTF8Encode(key.Contact);
         q.Open;
         SetLength(destinations, 0);
         while not q.EOF do
            begin
            i := Length(destinations);
            SetLength(destinations, i + 1);
            destinations[i] := key;
            destinations[i].Account := UTF8Decode(q.FieldByName('account').AsUTF8String);
            destinations[i].Logbook := UTF8Decode(q.FieldByName('logbook').AsUTF8String);
            q.Next;
            end;
         q.Close;
         if Length(destinations) = 0 then
            begin
            if not FEnabled or not aNew or not QsoWasLoggedHere(rec.ceComputerID, FComputerId) then
               begin
               (* No implicit backfill and no upload of a peer-owned row. *)
               aDatabase.Connection.ExecuteDirect('RELEASE SAVEPOINT external_capture');
               Exit;
               end;
            SetLength(destinations, 1);
            destinations[0] := key;
            end;
      finally
         q.Free;
      end;
      (* A QSO the builder refuses (no frequency, say) is THIS QSO's problem:
         its row is recorded as failed with the reason, the logger stays on and
         the next QSO is captured as usual. Only a storage failure, the except
         arm below, pauses the logger. *)
      deliverable := PayloadFor(aRepository, aRowId, rec, payload, code);
      delivery := TExternalDelivery.Create(aDatabase);
      try
         for i := 0 to High(destinations) do
            begin
            if deliverable then
               begin
               delivery.Enqueue(destinations[i], payload, rec.ceQSO_Deleted);
               end
            else
               begin
               delivery.RecordNotDeliverable(destinations[i], code);
               end;
            end;
      finally
         delivery.Free;
      end;
      aDatabase.Connection.ExecuteDirect('RELEASE SAVEPOINT external_capture');
      announce := not deliverable;
   except
      on E: Exception do
         begin
         FPaused := True;
         if savepointOpen then
            begin
            (* If SQLite aborted the outer transaction, this raises too: the
               caller must then report LOCAL save failure rather than success. *)
            aDatabase.Connection.ExecuteDirect('ROLLBACK TO SAVEPOINT external_capture');
            aDatabase.Connection.ExecuteDirect('RELEASE SAVEPOINT external_capture');
            aRepository.ReprepareAfterSavepointRollback;
            end;
         try
            q := TSQLQuery.Create(nil);
            try
               q.Database := aDatabase.Connection;
               q.Transaction := aDatabase.Transaction;
               q.SQL.Text := 'INSERT OR REPLACE INTO session_state(key, value) VALUES (:key, ''1'')';
               q.ParamByName('key').AsUTF8String := UTF8Encode(ExternalDeliveryGapKey(FLoggerId));
               q.ExecSQL;
            finally
               q.Free;
            end;
         except
            on markerError: Exception do
               begin
               TLogLogger.GetLogger(FLoggerId).Error(
                  '[ExternalDelivery] Could not persist the synchronization-gap marker (%s)',
                  [markerError.ClassName]);
               end;
         end;
         TLogLogger.GetLogger(FLoggerId).Error(
            '[ExternalDelivery] Delivery capture paused (%s); local logging continues. ' +
            'Review delivery before resuming synchronization.', [E.ClassName]);
         end;
   end;
   (* Outside the try: a failing notice must never be read as a storage
      failure (the arm above pauses the logger and rolls a savepoint back). *)
   if announce then
      begin
      AnnounceNotDeliverable(string(rec.Callsign), code);
      end;
end;

procedure TDurableExternalLogger.AfterLogCommit(aDatabase: TLogDatabase);
begin
   if FPaused then
      begin
      if FWorker <> nil then
         begin
         FWorker.RequestStop;
         end;
      ShowDeliveryNotice(0);
      Exit;
      end;
   if not FEnabled then
      begin
      (* SWITCHED OFF: nothing is woken and no new contact is sent. The one
         exception is the batch the operator just asked for (issue 520), which
         starts HERE, after the commit that made its rows visible. *)
      if FBatchPending then
         begin
         FFileName := aDatabase.FileName;
         StartPendingBatch;
         end;
      Exit;
      end;
   if (FAccount = '') or (FLogbook = '') or (FApiKey = '') then
      begin
      (* A temporarily unavailable vault must not discard delivery intent.
         Capture still queues contacts when their destination is known. *)
      FLocalNotice := 'LOGGER_SETUP_REQUIRED';
      ShowDeliveryNotice(0);
      Exit;
      end;
   if (FWorker <> nil) and (FFileName <> aDatabase.FileName) then
      begin
      LogClosed;
      end;
   if (FWorker = nil) and (FStalled = nil) then
      begin
      (* ~~PRAGMA busy_timeout = 250 on the MAIN connection~~ stood here until
        2026-10-31. It was the main connection's only busy wait, set only
        after its first commit, and it LOWERED that wait for the rest of the
        session. Every connection now gets its wait at open
        (TLogDatabase.BusyTimeoutMs; LOG_BUSY_TIMEOUT_MS for the main one),
        and the worker, the junior partner, a shorter one of its own. *)
      FFileName := aDatabase.FileName;
      StartWorker;
      end;
   RestartWorkerStoppedByAFailure;
   if FWorker <> nil then
      begin
      FWorker.Wake;
      end;
end;

procedure TDurableExternalLogger.StartPendingBatch;
begin
   if FWorker <> nil then
      begin
      (* Not expected while off; whatever it is, it is not the batch's worker. *)
      RetireWorker;
      end;
   if (FStalled <> nil) or (FFileName = '') then
      begin
      (* A worker is still leaving: WatchdogTick starts the batch once it has,
         so there is never a second worker beside it. *)
      Exit;
      end;
   FBatchPending := False;
   FBatchRunning := True;
   FBatchStopCode := '';
   StartWorker(True);
   TLogLogger.GetLogger(FLoggerId).Info('[ExternalDelivery] One-off resync started while ' +
      'the logger is switched off; it stops when the queue is empty.');
end;

procedure TDurableExternalLogger.DropBatch;
begin
   FBatchPending := False;
   FBatchRunning := False;
end;

procedure TDurableExternalLogger.StartWorker(aDrainOnly: boolean);
begin
   FWorker := CreateWorker;
   FWorker.DrainOnly := aDrainOnly;
   (* THE DEFINITION'S CERTIFICATE CHOICE reaches every HTTP request through
      here: worker, then client, then THttpRequest (issue 256). *)
   FWorker.VerifyServer := VerifyServer;
   FWorker.Destination := DisplayName;
   FWorker.OnNotice := QueueDeliveryNotice;
   FWorker.Watch.OnGiveUp := WorkerStalled;
   if FWatchdog = nil then
      begin
      FWatchdog := TTimer.Create(nil);
      FWatchdog.Interval := 1000;
      FWatchdog.OnTimer := WatchdogTick;
      end;
   FWatchdog.Enabled := True;
   FWorker.Start;
end;

(* ISSUE 311, 2026-12-22: A LOG WHOSE DRIVE WENT AWAY AND CAME BACK. A
  worker keeps one connection to the log for its whole life. With the drive
  gone, that connection is dead -- the handles go with the volume, and the
  drive's return does not bring them back -- so the worker's next statement
  fails, it says "Delivery stopped" and exits. Until this, only a restart of
  TR4W started another: WRL and Club Log uploads stopped for the session.

  Called by AfterLogCommit: a QSO just committed is the proof the log can be
  reached again (the store reconnects its own connection, uLogStore
  ReopenForWriting). Pending deliveries are durable in the log, so a new
  worker carries on where the old one stopped, as after the watchdog's
  restart (WatchdogTick).

  NOT a worker that PAUSED -- a refused key, a refusing server: its code is
  not DELIVERY_STOPPED, and starting it again would repeat the refusal on
  every QSO. Not one still running, and not while a stalled one is parked
  (FStalled): never two workers on one destination. A failure that is
  permanent stops each new worker again, once per logged QSO, each time
  logged. *)
function TDurableExternalLogger.RestartWorkerStoppedByAFailure: boolean;
var
   snapshot: TExternalLoggerSnapshot;
begin
   Result := False;
   if (FWorker = nil) or (not FWorker.Finished) or (FStalled <> nil) then
      begin
      Exit;
      end;
   FWorker.FillSnapshot(snapshot);
   if (not snapshot.Halted) or (snapshot.Code <> DELIVERY_STOPPED_CODE) then
      begin
      Exit;
      end;
   TLogLogger.GetLogger(FLoggerId).Warn('[ExternalDelivery] the delivery worker had ' +
      'stopped on a failure; a QSO has been logged since, so starting a new one');
   FreeAndNil(FWorker);
   StartWorker;
   Result := True;
end;

procedure TDurableExternalLogger.WatchdogTick(Sender: TObject);
var
   events: TLogWatchEvents;
   i: integer;
   ended: TExternalLoggerSnapshot;
begin
   events := nil;
   if FWorker <> nil then
      begin
      events := RunLogWatchdog(GetTickCount64, FWorker.Watch);
      end;
   (* A FINISHED ONE-OFF BATCH IS REAPED HERE (issue 520), or its dead worker
      would sit in FWorker and block every later normal start. Its halt, if it
      had one, is the reason the batch stopped. *)
   if FBatchRunning and (FWorker <> nil) and FWorker.Finished then
      begin
      ended := Default(TExternalLoggerSnapshot);
      FWorker.FillSnapshot(ended);
      FBatchStopCode := '';
      if ended.Halted then
         begin
         FBatchStopCode := ended.Code;
         end;
      FBatchRunning := False;
      FreeAndNil(FWorker);
      TLogLogger.GetLogger(FLoggerId).Info('[ExternalDelivery] One-off resync ended' +
         ' (%s); the logger stays switched off.', [FBatchStopCode]);
      end;
   for i := 0 to High(events) do
      begin
      TLogLogger.GetLogger(FLoggerId).Warn('[LogWatchdog] %s', [events[i]]);
      end;

   (* THE LAST RESORT'S SECOND HALF: the stopped worker has exited, so its
     connection is closed and its lock gone. Pending deliveries are durable
     in external_delivery, so a new worker simply carries on. *)
   if (FStalled <> nil) and FStalled.Finished then
      begin
      FreeAndNil(FStalled);
      FGaveUp := False;
      if (FFileName <> '') and FEnabled then
         begin
         TLogLogger.GetLogger(FLoggerId).Warn('[LogWatchdog] the old delivery worker has ' +
            'exited; starting a new one');
         StartWorker;
         FWorker.Wake;
         end;
      end;
   if FBatchPending and (not FEnabled) and (FWorker = nil) and (FStalled = nil) and
      (FFileName <> '') then
      begin
      StartPendingBatch;
      end;
end;

procedure TDurableExternalLogger.WorkerStalled(aWatch: TLogConnectionWatch);
begin
   (* On the main thread, from the watchdog. The worker is NOT waited for
     here: it may be inside the statement that will not finish, and the main
     thread is the operator's. It is asked to stop, and the tick above frees
     it once it has. Its connection is never closed from this thread --
     sqldb objects belong to the thread that made them. *)
   if (FWorker = nil) or (aWatch <> FWorker.Watch) then
      begin
      Exit;
      end;
   TLogLogger.GetLogger(FLoggerId).Error('[LogWatchdog] the delivery worker''s transaction will ' +
      'not end; stopping the worker. Pending deliveries remain in the log.');
   if FBatchRunning then
      begin
      (* The batch ends here (issue 520): its worker leaves FWorker, so the
         tick would never reap it and it would read "Resyncing" until the log
         closed. *)
      DropBatch;
      FBatchStopCode := 'DELIVERY_STALLED';
      end;
   RetireWorker;
   FGaveUp := True;
end;

(* NEVER WAITED FOR HERE (an HTTP request may be out, and this is the
   operator's thread): the worker is asked to stop and parked in FStalled, the
   slot it waits in until it has exited. It finishes and settles the delivery
   it holds, then leaves; WatchdogTick frees it and, if the logger is on,
   starts its replacement -- so there are never two workers side by side, which
   matters because a starting worker treats every in-flight row as interrupted.
   A worker that already exited (a refused key) is retired the same way.
   FStalled is nil whenever FWorker is not: StartWorker runs only when both
   are, and this moves one into the other. *)
procedure TDurableExternalLogger.RetireWorker;
begin
   if (FWorker <> nil) and (FStalled = nil) then
      begin
      FWorker.RequestStop;
      FStalled := FWorker;
      FWorker := nil;
      end;
end;

function TDurableExternalLogger.CredentialOf(
   const aDefinition: TExternalLoggerDefinition): string;
begin
   Result := aDefinition.ApiKey;
end;

procedure TDurableExternalLogger.ReadDefinition(
   const aDefinition: TExternalLoggerDefinition);
begin
   FApiKey := CredentialOf(aDefinition);
end;

(* Issue 393, main thread. The destination is the one this service already
   serves, so its durable queue (delivery id, account, logbook) does not move:
   only what is used to reach it does. A worker holds COPIES of those values,
   taken when it was built, so changing the owner's fields cannot reach a
   running one; it is retired and its successor is built from the new ones.

   AN EMPTY CREDENTIAL IS REFUSED. It is what a secret the operating system's
   vault could not read looks like, and it must never replace a working key
   under a running logger. A key the operator really cleared is refused too:
   that takes effect at the next start. *)
function TDurableExternalLogger.RefreshSettings(
   const aDefinition: TExternalLoggerDefinition): boolean;
begin
   Result := False;
   if CredentialOf(aDefinition) = '' then
      begin
      Exit;
      end;
   ReadDefinition(aDefinition);
   TakeCommonSettings(aDefinition);
   (* A one-off batch holds the old key: it is cancelled, and what it did not
      send stays queued (issue 520). *)
   DropBatch;
   RetireWorker;
   (* WHAT A RESTART WOULD CLEAR: the pause, the notices and their latches. The
     gap marker of a paused logger stays in the log, and the new worker reports
     and clears it, as the first one after a restart does. *)
   FPaused := False;
   FReported := False;
   FLocalNotice := '';
   FNoticeTick := 0;
   FNoticeHeld := 0;
   Result := True;
end;

function TDurableExternalLogger.KeptOldReason(
   const aDefinition: TExternalLoggerDefinition): string;
begin
   if CredentialOf(aDefinition) = '' then
      begin
      Result := KEPT_KEY_EMPTY;
      end
   else
      begin
      Result := KEPT_NOT_REFRESHABLE;
      end;
end;

procedure TDurableExternalLogger.QueueDeliveryNotice;
begin
   (* Called on the worker, under the worker's notice lock, so it must stay
      this small: it only queues a main-thread notice and never waits on the
      main thread. LogClosed frees the live worker (a join), and for a stalled
      one calls ForgetOwner, which waits out a call in flight; only then does
      it remove this owner's queued calls. *)
   Application.QueueAsyncCall(ShowDeliveryNotice, 0);
end;

procedure TDurableExternalLogger.ShowDeliveryNotice(aData: PtrInt);
var
   notice: string;
begin
   if FReported then
      begin
      Exit;
      end;
   notice := '';
   if FLocalNotice <> '' then
      begin
      notice := FLocalNotice;
      end
   else if FPaused then
      begin
      notice := 'SYNCHRONIZATION_GAP';
      end
   else if FWorker <> nil then
      begin
      notice := FWorker.TakeNotice;
      end;
   if notice <> '' then
      begin
      FReported := True;
      if not tSilentExport then
         begin
         (* NON-MODAL (NY4I, live contest): a notice must never interrupt the
           operator's flow. The quick-command panel shows it, wipes it after
           30 s and logs it at Info. The worker already logged the cause and
           the Connection column keeps the Failed/Paused state. *)
         QuickDisplay(DisplayName + ': ' + notice);
         end;
      end;
end;

procedure TDurableExternalLogger.RequestStop;
begin
   if FWorker <> nil then
      begin
      FWorker.RequestStop;
      end;
   if FStalled <> nil then
      begin
      FStalled.RequestStop;
      end;
end;

(* Main thread. Issue 233: this is also how Save switches a RUNNING logger.

   ON only sets the flag: the worker starts on the next AfterLogCommit (Save
   calls it, so the pending outbox resumes at once), and contacts logged while
   it was off were never captured and stay unsent -- no backfill.

   OFF retires the worker (RetireWorker). Unsent work stays in the outbox,
   untouched, for the next enable. Capture of an EDIT or DELETE of an
   already-bound contact continues, as the design says. *)
procedure TDurableExternalLogger.SetActive(aActive: boolean);
begin
   FEnabled := aActive;
   (* A one-off batch ends whichever way the switch moves (issue 520): off
      cancels it, and on must not leave its drain-only worker as the logger's
      worker, which would stop at the end of the queue. What it did not send
      stays queued. *)
   if (not aActive) or FBatchRunning then
      begin
      RetireWorker;
      end;
   DropBatch;
end;

function TDurableExternalLogger.ResyncsWhileOff: boolean;
begin
   Result := True;
end;

(* Main thread, so FPaused, FLocalNotice and the worker pointers cannot change
   under it; the worker's own fields are read under its status lock. A worker
   that has exited without halting (the log closed) is simply not running. *)
procedure TDurableExternalLogger.FillSnapshot(var aSnapshot: TExternalLoggerSnapshot);
begin
   if FWorker <> nil then
      begin
      FWorker.FillSnapshot(aSnapshot);
      aSnapshot.WorkerRunning := not FWorker.Finished;
      end
   else if (FStalled <> nil) and FGaveUp then
      begin
      aSnapshot.Halted := True;
      aSnapshot.Code := 'DELIVERY_STALLED';
      end;
   aSnapshot.Resyncing := FBatchPending or FBatchRunning;
   aSnapshot.ResyncStopCode := FBatchStopCode;
   if FPaused then
      begin
      aSnapshot.Halted := True;
      aSnapshot.Code := 'SYNCHRONIZATION_GAP';
      end
   else if FLocalNotice <> '' then
      begin
      aSnapshot.Halted := True;
      aSnapshot.Code := FLocalNotice;
      end;
end;

function TDurableExternalLogger.QueuesCommands: boolean;
begin
   Result := False;  // uses its durable outbox, not a second in-memory command queue
end;

function TDurableExternalLogger.StopFinished: boolean;
begin
   Result := ((FWorker = nil) or FWorker.Finished) and
      ((FStalled = nil) or FStalled.Finished);
end;

procedure TDurableExternalLogger.DetachOwner;
begin
   FreeAndNil(FWatchdog);
   if FWorker <> nil then
      begin
      FWorker.ForgetOwner;
      end;
   if FStalled <> nil then
      begin
      FStalled.ForgetOwner;
      end;
   Application.RemoveAsyncCalls(Self);
end;

procedure TDurableExternalLogger.LogClosed;
begin
   FreeAndNil(FWatchdog);
   FreeAndNil(FWorker);
   (* A worker the watchdog gave up on is freed only if it has exited.
     Otherwise it is left, not waited for: freeing it would block the close
     on the statement that stalled it. It holds a connection that the
     process's exit releases. *)
   if FStalled <> nil then
      begin
      if FStalled.Finished then
         begin
         FreeAndNil(FStalled);
         end
      else
         begin
         TLogLogger.GetLogger(FLoggerId).Error('[LogWatchdog] a stalled WRL worker had ' +
            'not exited by the close; left running');
         FStalled.ForgetOwner;
         FStalled := nil;
         end;
      end;
   FGaveUp := False;
   Application.RemoveAsyncCalls(Self);
   FFileName := '';
   (* CLOSING THE LOG ENDS A ONE-OFF BATCH and nothing resumes it at the next
      start: what is left stays queued (issue 520). *)
   DropBatch;
   FBatchStopCode := '';
   FPaused := False;
   FReported := False;
   FLocalNotice := '';
end;

end.
