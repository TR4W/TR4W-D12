unit uExternalLoggers;
{$I tr4w.inc}
interface
uses SysUtils, Generics.Collections, SyncObjs, VC, uQsoDispatcher, uExternalLoggerService,
   uQsoMyFacts, uExternalLoggerConfig, uLogDatabase, uLogRepository, uExternalLoggerActions;
type
   (* BUILDS THE SERVICE FOR ONE DEFINITION (issue 511). The composite cannot
      name the factory (the factory names the composite), so whoever creates the
      composite hands it this; a test hands it a stub. It raises when the
      definition cannot be served. Main thread. *)
   TServiceBuilder = function(const aDefinition: TExternalLoggerDefinition): TExternalLoggerService;

   (* ONE DESTINATION THE COMPOSITE KNOWS: its delivery id, its service and what
      Save last decided about it. Main thread only, except that Service is read
      through the published table (below), never through this object. *)
   TLoggerEntry = class
   public
      DeliveryId, Stamp, KeptReason: string;
      Service: TExternalLoggerService;
      (* Active: switched on. Stale: holds old settings it could not take.
         Retired: no saved definition names this destination any more (it was
         changed or removed): switched off, and out of every fan-out, but KEPT
         so its delivery in flight can settle and a message prepared for it
         before Save still finds it. Matched is scratch for ApplyConfiguration. *)
      Active, Stale, Retired, Matched: boolean;
      destructor Destroy; override;
   end;

   (* THE ONLY THING THE DISPATCHER THREAD READS (issue 511): an immutable
      id-to-service table. Never changed after it is published; replaced as a
      whole. *)
   TServiceTable = class
   public
      Ids: array of string;
      Services: array of TExternalLoggerService;
      function Find(const aId: string): TExternalLoggerService;
   end;

   (* THE SET OF SERVICES GROWS DURING A SESSION, AND THE DISPATCHER THREAD
      STILL READS NO LOCK-FREE MUTABLE STATE (issue 511, which replaced the
      "fixed set" of issue 233).

      THE INVARIANT. Every service ever added stays alive, owned by FEntries,
      until Destroy: Save RETIRES a service (switched off, no longer asked to
      capture, resend or start; its delivery in flight settles on its own) and
      never frees or replaces it. The dispatcher thread reaches a service only
      through FTable, an immutable TServiceTable that lists EVERY entry, retired
      ones included, and that the main thread REPLACES (never edits) under
      FTableLock after each change. The dispatcher copies the reference under
      the same lock, so it sees one whole table; a table it holds is never
      freed (superseded tables are parked in FOldTables until Destroy), and the
      services it names are never freed either. So a message prepared before
      Save finds the destination it was prepared for, once, whatever Save did
      since. The one exception, a service that would not stop in time at
      LogClosed, is dropped from the NEXT table and deliberately leaked.

      One service per delivery id, ever: a destination that comes back (A, B,
      A) revives its entry, so two workers never serve one durable queue.

      MAIN-THREAD ONLY: FEntries, FOrder, FFailures, FBuilder and every method
      but SubmitMessage. SubmitMessage runs on the dispatcher thread and works
      from the message's own targets and the published table. *)
   TExternalLoggers = class(TExternalLoggerService)
   private
      FEntries: TObjectList<TLoggerEntry>;
      (* Delivery order: PrepareMessage walks this. Entries, not ids, so
         LogClosed can drop a stuck one. *)
      FOrder: TList<TLoggerEntry>;
      FTable: TServiceTable;
      FTableLock: TCriticalSection;
      FOldTables: TObjectList<TServiceTable>;
      (* Delivery id -> why no service could be built for it (issue 511). *)
      FFailures: TDictionary<string, string>;
      FBuilder: TServiceBuilder;
      function EntryFor(const aId: string): TLoggerEntry;
      function CurrentTable: TServiceTable;
      procedure PublishTable;
      function BuildEntry(const aDefinition: TExternalLoggerDefinition): TLoggerEntry;
      procedure Retire(aEntry: TLoggerEntry);
   public
      constructor Create;
      destructor Destroy; override;
      procedure Add(const aId: string; aService: TExternalLoggerService;
         aActive: boolean = True; const aStamp: string = '');
      function ApplyConfiguration(const aConfig: TExternalLoggerConfig): integer; override;
      procedure PrepareMessage(const aMessage: TQsoMessage;
                               const ce: ContestExchange;
                               const aFacts: TQsoMyFacts;
                               const aRecordedSent: AnsiString); override;
      procedure SubmitMessage(const aMessage: TQsoMessage); override;
      function PrepareOp(const aKind: TQsoMessageKind; const ce: ContestExchange;
         const aFacts: TQsoMyFacts; const aRecordedSent: AnsiString;
         out aCommand1, aCommand2: string): TQsoExternalOp; override;
      procedure SubmitOp(const aOp: TQsoExternalOp;
         const aCommand1, aCommand2, aDescription: string); override;
      function LookupCallsign(ce: ContestExchange): integer; override;
      (* Issue 226. Keyed by the DELIVERY id the service was Added under. A
         retired destination answers False: nothing saved names it. A
         destination whose service could not be built answers True with
         NotStartedReason set. *)
      function StateSnapshot(const aDeliveryId: string;
         out aSnapshot: TExternalLoggerSnapshot): boolean; override;
      function ConfiguredCount: integer; override;
      procedure CaptureSavedQso(aDatabase: TLogDatabase; aRepository: TLogRepository;
         aRowId: Int64; aNew: boolean); override;
      procedure AfterLogCommit(aDatabase: TLogDatabase); override;
      (* Issue 356: hands the resend to the ONE service aDeliveryId names; an
         id this composite does not run (or has retired) is refused
         (RESEND_NOT_RUNNING). *)
      function ResendQsos(aDatabase: TLogDatabase; aRepository: TLogRepository;
         const aDeliveryId: string; aMode: TResendMode; const aTally: TResendTally;
         out aRefusal: string): boolean; override;
      procedure LogClosed; override;
      (* How a definition becomes a service (issue 511). Without one, Save can
         not start a service and says so ("Not sending"). *)
      property Builder: TServiceBuilder read FBuilder write FBuilder;
   end;
implementation
uses Log4D, uAppStrings;

destructor TLoggerEntry.Destroy;
begin
   Service.Free;
   inherited Destroy;
end;

function TServiceTable.Find(const aId: string): TExternalLoggerService;
var
   i: integer;
begin
   Result := nil;
   for i := 0 to High(Ids) do
      begin
      if Ids[i] = aId then
         begin
         Result := Services[i];
         Exit;
         end;
      end;
end;

constructor TExternalLoggers.Create;
begin
   inherited Create;
   FEntries := TObjectList<TLoggerEntry>.Create(True);
   FOrder := TList<TLoggerEntry>.Create;
   FTableLock := TCriticalSection.Create;
   FOldTables := TObjectList<TServiceTable>.Create(True);
   FFailures := TDictionary<string, string>.Create;
   FTable := TServiceTable.Create;
end;

destructor TExternalLoggers.Destroy;
begin
   if FEntries <> nil then
      begin
      LogClosed;
      end;
   (* The dispatcher is shut down before this runs (ExitProgram), so nothing
      reads FTable any more; the services are freed with their entries. *)
   FEntries.Free;
   FOrder.Free;
   FOldTables.Free;
   FTable.Free;
   FTableLock.Free;
   FFailures.Free;
   inherited Destroy;
end;

function TExternalLoggers.EntryFor(const aId: string): TLoggerEntry;
var
   entry: TLoggerEntry;
begin
   Result := nil;
   for entry in FEntries do
      begin
      if entry.DeliveryId = aId then
         begin
         Result := entry;
         Exit;
         end;
      end;
end;

function TExternalLoggers.CurrentTable: TServiceTable;
begin
   FTableLock.Enter;
   try
      Result := FTable;
   finally
      FTableLock.Leave;
   end;
end;

(* Builds a new table from FEntries and swaps it in. The old table is parked,
   not freed: the dispatcher thread may be reading it. *)
procedure TExternalLoggers.PublishTable;
var
   table: TServiceTable;
   i: integer;
begin
   table := TServiceTable.Create;
   SetLength(table.Ids, FEntries.Count);
   SetLength(table.Services, FEntries.Count);
   for i := 0 to FEntries.Count - 1 do
      begin
      table.Ids[i] := FEntries[i].DeliveryId;
      table.Services[i] := FEntries[i].Service;
      end;
   FTableLock.Enter;
   try
      FOldTables.Add(FTable);
      FTable := table;
   finally
      FTableLock.Leave;
   end;
end;

procedure TExternalLoggers.Add(const aId: string; aService: TExternalLoggerService;
   aActive: boolean = True; const aStamp: string = '');
var
   entry: TLoggerEntry;
begin
   if EntryFor(aId) <> nil then
      begin
      raise EArgumentException.Create(UTF8Encode('Destination already running: ' + aId));
      end;
   entry := TLoggerEntry.Create;
   entry.DeliveryId := aId;
   entry.Stamp := aStamp;
   entry.Service := aService;
   entry.Active := aActive;
   aService.SetActive(aActive);
   FEntries.Add(entry);
   FOrder.Add(entry);
   PublishTable;
end;

(* A new destination for a saved definition: the service is built, added
   switched off, and ApplyConfiguration then switches it on if it is wanted.
   A definition that cannot be built is remembered with the reason, so the
   status says "Not sending: ..." instead of showing nothing. *)
function TExternalLoggers.BuildEntry(
   const aDefinition: TExternalLoggerDefinition): TLoggerEntry;
var
   service: TExternalLoggerService;
   reason: string;
begin
   Result := nil;
   service := nil;
   reason := '';
   if not Assigned(FBuilder) then
      begin
      reason := UnicodeFormat(SLoggerNotStarted, ['no builder']);
      end
   else
      begin
      try
         service := FBuilder(aDefinition);
      except
         on E: EArgumentException do
            begin
            (* A definition the provider refuses: its message is our own text
               (the missing field, the port range), never a secret. *)
            reason := UnicodeFormat(SLoggerNotStarted, [string(E.Message)]);
            end;
         on E: Exception do
            begin
            reason := UnicodeFormat(SLoggerNotStarted, [E.ClassName]);
            end;
      end;
      end;
   if service = nil then
      begin
      if reason = '' then
         begin
         reason := UnicodeFormat(SLoggerNotStarted, ['no service']);
         end;
      FFailures.AddOrSetValue(aDefinition.DeliveryId, reason);
      TLogLogger.GetLogger('ExternalLoggers').Error(
         'Destination %s (%s) could not be started: %s',
         [aDefinition.DeliveryId, aDefinition.Name, reason]);
      Exit;
      end;
   Add(aDefinition.DeliveryId, service, False, aDefinition.SettingsStamp);
   Result := EntryFor(aDefinition.DeliveryId);
   TLogLogger.GetLogger('ExternalLoggers').Info(
      'Destination %s (%s) started', [aDefinition.DeliveryId, aDefinition.Name]);
end;

(* The destination no saved definition names: switched off, and out of every
   fan-out from now on. The service is kept (see the invariant). What a restart
   would do is the same: no service would exist for it, so no edit or delete of
   a contact bound to it would be captured, and its queue stays parked under
   its own id. *)
procedure TExternalLoggers.Retire(aEntry: TLoggerEntry);
begin
   aEntry.Retired := True;
   aEntry.Stale := False;
   aEntry.KeptReason := '';
   if aEntry.Active then
      begin
      aEntry.Active := False;
      aEntry.Service.SetActive(False);
      end;
   FOrder.Remove(aEntry);
   TLogLogger.GetLogger('ExternalLoggers').Info(
      'Destination %s retired: no saved definition names it', [aEntry.DeliveryId]);
end;

(* THE ONE RULE (issues 233, 393 and 511), applied to the saved definitions:

   - a definition whose delivery id has no service gets one (a new definition,
     or a changed destination: the delivery id is the destination). A build
     that fails is remembered and the definition is not served;
   - an entry no definition names is RETIRED (removed, or its destination
     changed): switched off, kept, never given another contact, edit, delete or
     resend. Its queue stays parked under its old id and is never sent
     anywhere else; the delivery in flight settles with the old destination;
   - an entry a definition names again is revived (A, B, A);
   - an entry whose settings differ from the definition's takes them in place
     when its service can (RefreshSettings); one that cannot keeps what it has
     and is never switched ON (it would send with the old settings): off
     always applies, on waits;
   - the wanted flag is the saved one; the delivery order is the saved active
     list.

   Returns how many switched-on definitions are NOT being served as saved: ones
   that could not be started, and ones that kept old settings. Nothing is
   joined and nothing is waited for here. *)
function TExternalLoggers.ApplyConfiguration(const aConfig: TExternalLoggerConfig): integer;
var
   definition: TExternalLoggerDefinition;
   entry: TLoggerEntry;
   wanted, want: boolean;
   id: AnsiString;
begin
   Result := 0;
   for entry in FEntries do
      begin
      entry.Matched := False;
      end;
   FFailures.Clear;
   for definition in aConfig.Definitions do
      begin
      wanted := aConfig.ActivePosition(definition.Id) > 0;
      entry := EntryFor(definition.DeliveryId);
      if entry = nil then
         begin
         entry := BuildEntry(definition);
         if entry = nil then
            begin
            if wanted then
               begin
               Inc(Result);
               end;
            Continue;
            end;
         end
      else if entry.Retired then
         begin
         entry.Retired := False;
         TLogLogger.GetLogger('ExternalLoggers').Info(
            'Destination %s is named again: its service takes it back', [entry.DeliveryId]);
         end;
      entry.Matched := True;
      entry.KeptReason := '';
      entry.Stale := entry.Stamp <> definition.SettingsStamp;
      (* SAME DESTINATION, OTHER SETTINGS (issue 393): the service takes them
         in place if it can, and is then no longer stale. *)
      if entry.Stale then
         begin
         if entry.Service.RefreshSettings(definition) then
            begin
            entry.Stamp := definition.SettingsStamp;
            entry.Stale := False;
            TLogLogger.GetLogger('ExternalLoggers').Info(
               'Destination %s took its changed settings without a restart', [entry.DeliveryId]);
            end
         else
            begin
            entry.KeptReason := entry.Service.KeptOldReason(definition);
            TLogLogger.GetLogger('ExternalLoggers').Warn(
               'Destination %s keeps its old settings (%s)', [entry.DeliveryId, entry.KeptReason]);
            end;
         end;
      want := wanted;
      if entry.Stale then
         begin
         if wanted then
            begin
            Inc(Result);
            end;
         want := wanted and entry.Active;
         end;
      if want <> entry.Active then
         begin
         entry.Active := want;
         entry.Service.SetActive(want);
         TLogLogger.GetLogger('ExternalLoggers').Info(
            'Destination %s switched %s without a restart',
            [entry.DeliveryId, BoolToStr(want, 'on', 'off')]);
         end;
      end;
   for entry in FEntries do
      begin
      if (not entry.Matched) and (not entry.Retired) then
         begin
         Retire(entry);
         end;
      end;
   FOrder.Clear;
   for id in aConfig.ActiveIds do
      begin
      definition := aConfig.Find(string(id));
      if definition = nil then
         begin
         Continue;
         end;
      entry := EntryFor(definition.DeliveryId);
      if (entry <> nil) and (not entry.Retired) and (FOrder.IndexOf(entry) < 0) then
         begin
         FOrder.Add(entry);
         end;
      end;
end;

procedure TExternalLoggers.PrepareMessage(const aMessage: TQsoMessage;
   const ce: ContestExchange; const aFacts: TQsoMyFacts;
   const aRecordedSent: AnsiString);
var
   entry: TLoggerEntry;
   count, target: integer;
begin
   count := 0;
   for entry in FOrder do
      begin
      if entry.Active and (not entry.Retired) and entry.Service.QueuesCommands then
         begin
         Inc(count);
         end;
      end;
   SetLength(aMessage.ExtDeliveries, count);
   if count = 0 then
      begin
      Exit;
      end;
   target := 0;
   for entry in FOrder do
      begin
      if (not entry.Active) or entry.Retired or (not entry.Service.QueuesCommands) then
         begin
         Continue;
         end;
      aMessage.ExtDeliveries[target].TargetId := entry.DeliveryId;
      (* A delete or a lookup leaves no delivery record: only a QSO that is new
         or was edited names its row. *)
      if aMessage.Kind in [qmNew, qmEdited] then
         begin
         aMessage.ExtDeliveries[target].SessionId := ce.ceQSOID1;
         aMessage.ExtDeliveries[target].SessionSeq := ce.ceQSOID2;
         end;
      try
         aMessage.ExtDeliveries[target].Op := entry.Service.PrepareOp(aMessage.Kind, ce,
            aFacts, aRecordedSent, aMessage.ExtDeliveries[target].Command1, aMessage.ExtDeliveries[target].Command2);
      except
         on E: Exception do
            begin
            aMessage.ExtDeliveries[target].Op := xoNone;
            TLogLogger.GetLogger('ExternalLoggers').Error(
               'Destination %s could not prepare its contact (%s)', [entry.DeliveryId, E.ClassName]);
            end;
      end;
      Inc(target);
      end;
end;

(* DISPATCHER THREAD. Reads the published table and the message, nothing else
   of this object. A retired destination is still in the table, so a message
   prepared for it before Save is delivered to it once. *)
procedure TExternalLoggers.SubmitMessage(const aMessage: TQsoMessage);
var
   i: integer;
   table: TServiceTable;
   service: TExternalLoggerService;
begin
   table := CurrentTable;
   for i := 0 to High(aMessage.ExtDeliveries) do
      begin
      if aMessage.ExtDeliveries[i].Op = xoNone then
         begin
         Continue;
         end;
      service := table.Find(aMessage.ExtDeliveries[i].TargetId);
      if service = nil then
         begin
         TLogLogger.GetLogger('ExternalLoggers').Error(
            'Destination %s is no longer running; its contact was not handed over',
            [aMessage.ExtDeliveries[i].TargetId]);
         Continue;
         end;
      try
         service.SubmitOpFor(aMessage.ExtDeliveries[i].TargetId,
            aMessage.ExtDeliveries[i].SessionId, aMessage.ExtDeliveries[i].SessionSeq,
            aMessage.ExtDeliveries[i].Op,
            aMessage.ExtDeliveries[i].Command1, aMessage.ExtDeliveries[i].Command2,
            aMessage.Description);
      except
         on E: Exception do
            begin
            TLogLogger.GetLogger('ExternalLoggers').Error(
               'Destination %s could not enqueue (%s)',
               [aMessage.ExtDeliveries[i].TargetId, E.ClassName]);
            end;
      end;
      end;
end;

function TExternalLoggers.PrepareOp(const aKind: TQsoMessageKind;
   const ce: ContestExchange; const aFacts: TQsoMyFacts;
   const aRecordedSent: AnsiString; out aCommand1, aCommand2: string): TQsoExternalOp;
begin
   aCommand1 := '';
   aCommand2 := '';
   Result := xoNone;
end;

procedure TExternalLoggers.SubmitOp(const aOp: TQsoExternalOp;
   const aCommand1, aCommand2, aDescription: string);
begin
   raise EInvalidOp.Create('Use destination-addressed external logger messages');
end;

function TExternalLoggers.LookupCallsign(ce: ContestExchange): integer;
begin
   Result := -1;
end;

function TExternalLoggers.StateSnapshot(const aDeliveryId: string;
   out aSnapshot: TExternalLoggerSnapshot): boolean;
var
   entry: TLoggerEntry;
   reason: string;
begin
   aSnapshot := Default(TExternalLoggerSnapshot);
   Result := False;
   entry := EntryFor(aDeliveryId);
   if (entry <> nil) and (not entry.Retired) then
      begin
      aSnapshot.Active := entry.Active;
      aSnapshot.Stale := entry.Stale;
      aSnapshot.KeptReason := entry.KeptReason;
      entry.Service.FillSnapshot(aSnapshot);
      Result := True;
      end
   else if (entry = nil) and FFailures.TryGetValue(aDeliveryId, reason) then
      begin
      aSnapshot.NotStartedReason := reason;
      Result := True;
      end;
end;

function TExternalLoggers.ConfiguredCount: integer;
var
   entry: TLoggerEntry;
begin
   Result := FFailures.Count;
   for entry in FEntries do
      begin
      if not entry.Retired then
         begin
         Inc(Result);
         end;
      end;
end;

procedure TExternalLoggers.CaptureSavedQso(aDatabase: TLogDatabase;
   aRepository: TLogRepository; aRowId: Int64; aNew: boolean);
var
   entry: TLoggerEntry;
begin
   (* A retired destination captures nothing: after a restart no service would
      exist for it, so an edit or delete of a contact bound to it is not
      queued anywhere (the new destination has no row for that contact). *)
   for entry in FEntries do
      begin
      if not entry.Retired then
         begin
         entry.Service.CaptureSavedQso(aDatabase, aRepository, aRowId, aNew);
         end;
      end;
end;

procedure TExternalLoggers.AfterLogCommit(aDatabase: TLogDatabase);
var
   entry: TLoggerEntry;
begin
   for entry in FEntries do
      begin
      if entry.Retired then
         begin
         Continue;
         end;
      try
         entry.Service.AfterLogCommit(aDatabase);
      except
         on E: Exception do
            begin
            TLogLogger.GetLogger('ExternalLoggers').Error(
               'Destination %s could not start delivery (%s)', [entry.DeliveryId, E.ClassName]);
            end;
      end;
      end;
end;

function TExternalLoggers.ResendQsos(aDatabase: TLogDatabase;
   aRepository: TLogRepository; const aDeliveryId: string; aMode: TResendMode;
   const aTally: TResendTally; out aRefusal: string): boolean;
var
   entry: TLoggerEntry;
begin
   entry := EntryFor(aDeliveryId);
   if (entry = nil) or entry.Retired then
      begin
      aRefusal := 'RESEND_NOT_RUNNING';
      Result := False;
      Exit;
      end;
   Result := entry.Service.ResendQsos(aDatabase, aRepository, aDeliveryId, aMode,
      aTally, aRefusal);
end;

procedure TExternalLoggers.LogClosed;
var
   entry: TLoggerEntry;
   deadline: QWord;
   i: integer;
   dropped: boolean;
begin
   for entry in FEntries do
      begin
      entry.Service.RequestStop;
      end;
   deadline := GetTickCount64 + 1000;
   dropped := False;
   for i := FEntries.Count - 1 downto 0 do
      begin
      entry := FEntries[i];
      while (not entry.Service.StopFinished) and (GetTickCount64 < deadline) do
         begin
         Sleep(10);
         end;
      if entry.Service.StopFinished then
         begin
         entry.Service.LogClosed;
         end
      else
         begin
         entry.Service.DetachOwner;
         TLogLogger.GetLogger('ExternalLoggers').Error(
            'Destination %s did not stop within the shared deadline; retained until process exit',
            [entry.DeliveryId]);
         FOrder.Remove(entry);
         (* Retained, never freed: the worker may still be running. *)
         entry.Service := nil;
         FEntries.Delete(i);
         dropped := True;
         end;
      end;
   if dropped then
      begin
      PublishTable;
      end;
end;
end.
