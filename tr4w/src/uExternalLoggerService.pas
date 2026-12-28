unit uExternalLoggerService;
{$I tr4w.inc}

interface

uses
   VC, uQsoDispatcher, uLogDatabase, uLogRepository, uExternalDelivery, uQsoMyFacts,
   uExternalLoggerConfig, uExternalLoggerActions;

type
   (* WHAT A LOGGER IS DOING NOW (issue 226), as the Preferences grid shows it.
      The state is DERIVED (DeriveExternalLoggerState) from a snapshot of the
      running service plus the configured flag; nothing stores it. *)
   TExternalLoggerState = (
      elsDisabled,       (* switched off, and the running service agrees *)
      elsOldSettings,  (* sending with the settings it started with: it could not take what was saved (issue 511) *)
      elsApplyOnSave,    (* changed here and not saved yet; Save applies it live (233, 511) *)
      elsIdle,          (* on, nothing pending, nothing wrong *)
      elsSending,        (* a request is out, or work is waiting its turn *)
      elsRetrying,       (* the last attempt failed in a way that will be retried *)
      elsPaused,         (* stopped until the operator acts (credentials, URL...) *)
      elsFailed,         (* the last delivery was refused, or the worker died *)
      elsNotSending,     (* no service runs this definition: it could not be started (issue 511) *)
      elsResyncing);     (* switched off, and running a one-off resync batch (issue 520) *)

   (* A VALUE COPIED OUT OF A RUNNING SERVICE, on the main thread. Everything
      a worker thread owns is read under that worker's own lock; nothing here
      points back into the service. A record because it is only ever passed by
      value as an interface parameter. *)
   TExternalLoggerSnapshot = record
      (* The running service was started switched on. *)
      Active: boolean;
      (* The service holds settings that differ from the ones last saved and
         could not take them in place (issue 511: only an empty, unreadable key
         is left; every destination change is a new service). KeptReason says
         why, as a fixed code (KEPT_KEY_EMPTY, KEPT_NOT_REFRESHABLE). *)
      Stale: boolean;
      KeptReason: string;
      (* The destination has no running service because building it failed;
         the operator's sentence, shown after "Not sending: " (issue 511).
         Active, Stale and the worker fields mean nothing then. *)
      NotStartedReason: string;
      (* The worker thread exists and has not exited. *)
      WorkerRunning: boolean;
      (* A request to the destination is out right now. *)
      Busy: boolean;
      (* Delivery has stopped. Code says why. A pause does not resume this
         session; DELIVERY_STOPPED (a failure of the worker's own, such as the
         log's drive going away) does, when the next QSO is logged
         (TDurableExternalLogger.RestartWorkerStoppedByAFailure, issue 311). *)
      Halted: boolean;
      (* The worker has settled at least one delivery; LastOutcome is that one's. *)
      HasResult: boolean;
      LastOutcome: TDeliveryOutcome;
      (* The last delivery's error code, or the reason delivery halted. A fixed
         code, never text from a server. *)
      Code: string;
      (* Operations waiting in a service that keeps an in-memory queue. *)
      QueueDepth: integer;
      (* Issue 520. A one-off resync batch of a switched-off logger is queued or
         running; and, once one has ended on a stop, its code (a delivery that
         must be retried later, or a refusal), kept until the next batch or
         until the log closes. Not Halted: "off beats a stale halt". *)
      Resyncing: boolean;
      ResyncStopCode: string;
   end;

   (* Protocol-neutral contract. The factory selects the implementation;
      callers neither select a wire format nor own a transport. *)
   TExternalLoggerService = class
   private
      (* STORED INVERTED, so a service nobody configured verifies: a class's
         fields start as zero, and the safe default must be the zero one. *)
      FUnverified: boolean;
      function GetVerifyServer: boolean;
      procedure SetVerifyServer(aValue: boolean);
   public
      DisplayName: string;
      (* THIS DESTINATION'S OWN "VERIFY THE SERVER'S CERTIFICATE" CHOICE (issue
         256), from its definition. True unless the operator opted out; only
         an HTTPS service reads it, and it can only lower what the global
         master switch allows (uHTTPDownload.VerifyWanted). Set once, on the
         main thread, right after construction. *)
      property VerifyServer: boolean read GetVerifyServer write SetVerifyServer;
      (* What every service takes from its definition, whatever its provider:
         the name and the certificate choice. Called when the registry builds
         the service and again by RefreshSettings. Main thread. *)
      procedure TakeCommonSettings(const aDefinition: TExternalLoggerDefinition);
      (* Issue 393. aDefinition names the SAME destination (the same
         DeliveryId) with different settings. True when this running service
         has taken them in place and is now what a restart would have built;
         False when it cannot, and keeps what it has until a restart. The base
         cannot. Main thread. *)
      function RefreshSettings(const aDefinition: TExternalLoggerDefinition): boolean;
         virtual;
      (* WHY RefreshSettings said no (issue 511), as a fixed code the status
         text words: KEPT_KEY_EMPTY when the saved credential is empty (an
         unreadable vault must never replace a working key) and
         KEPT_NOT_REFRESHABLE otherwise. Called only after a refusal. *)
      function KeptOldReason(const aDefinition: TExternalLoggerDefinition): string;
         virtual;
      (* Fills the parts of aSnapshot only this service knows. Main thread. *)
      procedure FillSnapshot(var aSnapshot: TExternalLoggerSnapshot); virtual;
      (* The snapshot of the destination aDeliveryId names; False when this
         service does not run it. Only the composite answers. Main thread. *)
      function StateSnapshot(const aDeliveryId: string;
         out aSnapshot: TExternalLoggerSnapshot): boolean; virtual;
      (* How many destinations this service runs (the composite: one per saved
         definition at start). Edit QSO shows its External loggers button when
         there is at least one, so an empty list never reads as "never tried".
         Main thread. *)
      function ConfiguredCount: integer; virtual;
      (* Issues 233, 393 and 511. Applies a SAVED configuration to the running
         service, on the main thread: the Enabled flag, the delivery order,
         new settings for a destination that can take them (RefreshSettings),
         a new service for an added definition or a changed destination, and
         the retirement of one that no definition names any more. Returns the
         number of switched-on definitions that are NOT being served as saved
         (one that could not be started, or one that kept an old key). The
         base runs nothing and needs none. *)
      function ApplyConfiguration(const aConfig: TExternalLoggerConfig): integer; virtual;
      procedure SetActive(aActive: boolean); virtual;
      function QueuesCommands: boolean; virtual;
      (* aFacts and aRecordedSent are the QSO's own station and recorded sent
         exchange, as the ADIF export reads them (a QSO logged now: the session's
         capture and ''). A service that embeds ADIF builds it from them. *)
      procedure PrepareMessage(const aMessage: TQsoMessage;
                               const ce: ContestExchange;
                               const aFacts: TQsoMyFacts;
                               const aRecordedSent: AnsiString); virtual;
      procedure SubmitMessage(const aMessage: TQsoMessage); virtual;
      function PrepareOp(const aKind: TQsoMessageKind; const ce: ContestExchange;
                         const aFacts: TQsoMyFacts; const aRecordedSent: AnsiString;
                         out aCommand1: string; out aCommand2: string): TQsoExternalOp;
                         virtual; abstract;
      procedure SubmitOp(const aOp: TQsoExternalOp; const aCommand1: string;
                         const aCommand2: string; const aDescription: string);
                         virtual; abstract;
      function LookupCallsign(ce: ContestExchange): integer; virtual; abstract;
      (* SubmitOp, told which destination and which QSO the op is for, so a
         service that keeps no durable outbox can still leave a delivery
         record. Dispatcher thread, like SubmitOp, which is all this does. *)
      procedure SubmitOpFor(const aDeliveryId: string; aSessionId, aSessionSeq: Int64;
                            const aOp: TQsoExternalOp; const aCommand1: string;
                            const aCommand2: string; const aDescription: string); virtual;
      (* Main-thread database hook. The row is saved but not committed yet.
         TCP loggers retain their dispatcher path; durable loggers override. *)
      procedure CaptureSavedQso(aDatabase: TLogDatabase; aRepository: TLogRepository;
                                aRowId: Int64; aNew: boolean); virtual;
      procedure AfterLogCommit(aDatabase: TLogDatabase); virtual;
      (* RESEND QSOs (issue 356), main thread, inside the caller's transaction
         (it commits, and calls AfterLogCommit to wake the worker). Queues to
         the destination aDeliveryId names, and to no other, the QSOs of the
         open log that the rules in uExternalLoggerActions say to send; aTally
         receives what was decided for every QSO. False, with a fixed code in
         aRefusal, when nothing was queued because the destination cannot take
         it (not running, switched off, paused, no durable outbox). The base
         refuses: DXKeeper's in-memory command queue has no delivery state to
         reason from. *)
      function ResendQsos(aDatabase: TLogDatabase; aRepository: TLogRepository;
         const aDeliveryId: string; aMode: TResendMode; const aTally: TResendTally;
         out aRefusal: string): boolean; virtual;
      (* Issue 520: can this service run a one-off resync batch while it is
         switched OFF (TResendTally.WhileOff)? Only one with a durable outbox
         whose deliveries are acknowledged, so a batch can be counted, bounded
         to this destination and ended: False here; True for WRL, Club Log,
         Cloudlog and QRZ; False again for ACLog (hand-off only) and DXKeeper
         (an in-memory queue). *)
      function ResyncsWhileOff: boolean; virtual;
      procedure LogClosed; virtual;
      procedure RequestStop; virtual;
      function StopFinished: boolean; virtual;
      procedure DetachOwner; virtual;
   end;

(* THE STATE, FROM ITS INPUTS, AND NOTHING ELSE (so a table test pins it).
   aConfigEnabled is the Preferences flag; aKnown says the running service
   has this destination, and aSnapshot is meaningful only then. aCounts are the
   durable queue counts (zero when the log is not open).

   In order: a destination whose service could not be built is NotSending
   (issue 511); one the service does not know (and the flag is on) is a change
   made here that Save will apply; one holding settings that differ from the
   saved ones (a key it could not read) is OldSettings;
   one whose running switch differs from the flag was changed here and Save
   applies it live (issue 233); switched off is Disabled, or Resyncing while a
   one-off batch runs (issue 520); a halted worker is Paused, unless it died
   (DELIVERY_STOPPED), which is Failed; a request out is Sending; the last
   delivery refused is Failed, and one to be retried is Retrying; work waiting
   is Sending; otherwise Idle. Old failed or uncertain rows do NOT make a row
   Failed -- the text carries their counts instead. *)
function DeriveExternalLoggerState(aConfigEnabled, aKnown: boolean;
   const aSnapshot: TExternalLoggerSnapshot;
   const aCounts: TDeliveryCounts): TExternalLoggerState;

const
   (* The worker's code when it stopped on a fault rather than on a refusal. *)
   DELIVERY_STOPPED_CODE = 'DELIVERY_STOPPED';
   (* Why a running service kept its old settings (TExternalLoggerSnapshot.KeptReason). *)
   KEPT_KEY_EMPTY = 'KEPT_KEY_EMPTY';
   KEPT_NOT_REFRESHABLE = 'KEPT_NOT_REFRESHABLE';

var
   (* THE PROGRAM'S ONE SERVICE: every configured logger behind it, or nil. *)
   externalLogger: TExternalLoggerService;

implementation

function DeriveExternalLoggerState(aConfigEnabled, aKnown: boolean;
   const aSnapshot: TExternalLoggerSnapshot;
   const aCounts: TDeliveryCounts): TExternalLoggerState;
begin
   if not aKnown then
      begin
      (* No service runs it. A saved definition always has one (or a recorded
         failure), so this is a definition added or changed in an open
         Preferences window: Save builds its service. *)
      if aConfigEnabled then
         begin
         Result := elsApplyOnSave;
         end
      else
         begin
         Result := elsDisabled;
         end;
      Exit;
      end;
   if aSnapshot.NotStartedReason <> '' then
      begin
      (* Only a switched-on definition is "not sending"; a switched-off one
         that could not be built is simply off. *)
      if aConfigEnabled then
         begin
         Result := elsNotSending;
         end
      else
         begin
         Result := elsDisabled;
         end;
      Exit;
      end;
   (* Known, but it holds settings that differ from the saved ones and could
      not take them: it keeps sending with what it has. (Switching it OFF is
      applied anyway, so one that is on here and off there reads as old
      settings, not Disabled.) *)
   if aSnapshot.Stale and (aConfigEnabled or aSnapshot.Active) then
      begin
      Result := elsOldSettings;
      Exit;
      end;
   if aConfigEnabled <> aSnapshot.Active then
      begin
      (* Changed in the dialog and not saved yet; Save applies it. *)
      Result := elsApplyOnSave;
      Exit;
      end;
   if not aConfigEnabled then
      begin
      if aSnapshot.Resyncing then
         begin
         Result := elsResyncing;
         end
      else
         begin
         Result := elsDisabled;
         end;
      end
   else if aSnapshot.Halted then
      begin
      if aSnapshot.Code = DELIVERY_STOPPED_CODE then
         begin
         Result := elsFailed;
         end
      else
         begin
         Result := elsPaused;
         end;
      end
   else if aSnapshot.Busy then
      begin
      Result := elsSending;
      end
   else if aSnapshot.HasResult and (aSnapshot.LastOutcome = doFailed) then
      begin
      Result := elsFailed;
      end
   else if aSnapshot.HasResult and (aSnapshot.LastOutcome = doRetry) then
      begin
      Result := elsRetrying;
      end
   else if (aCounts.Pending + aCounts.InFlight + aSnapshot.QueueDepth) > 0 then
      begin
      Result := elsSending;
      end
   else
      begin
      Result := elsIdle;
      end;
end;

function TExternalLoggerService.GetVerifyServer: boolean;
begin
   Result := not FUnverified;
end;

procedure TExternalLoggerService.SetVerifyServer(aValue: boolean);
begin
   FUnverified := not aValue;
end;

procedure TExternalLoggerService.TakeCommonSettings(
   const aDefinition: TExternalLoggerDefinition);
begin
   DisplayName := aDefinition.Name;
   VerifyServer := aDefinition.VerifyServer;
end;

function TExternalLoggerService.RefreshSettings(
   const aDefinition: TExternalLoggerDefinition): boolean;
begin
   Result := False;
end;

function TExternalLoggerService.KeptOldReason(
   const aDefinition: TExternalLoggerDefinition): string;
begin
   Result := KEPT_NOT_REFRESHABLE;
end;

procedure TExternalLoggerService.FillSnapshot(var aSnapshot: TExternalLoggerSnapshot);
begin
end;

function TExternalLoggerService.StateSnapshot(const aDeliveryId: string;
   out aSnapshot: TExternalLoggerSnapshot): boolean;
begin
   aSnapshot := Default(TExternalLoggerSnapshot);
   Result := False;
end;

function TExternalLoggerService.QueuesCommands: boolean;
begin
   Result := True;
end;

function TExternalLoggerService.ConfiguredCount: integer;
begin
   Result := 0;
end;

procedure TExternalLoggerService.SetActive(aActive: boolean);
begin
end;

function TExternalLoggerService.ApplyConfiguration(
   const aConfig: TExternalLoggerConfig): integer;
begin
   Result := 0;
end;

procedure TExternalLoggerService.RequestStop;
begin
end;

function TExternalLoggerService.StopFinished: boolean;
begin
   Result := True;
end;

procedure TExternalLoggerService.DetachOwner;
begin
end;

procedure TExternalLoggerService.PrepareMessage(const aMessage: TQsoMessage;
   const ce: ContestExchange; const aFacts: TQsoMyFacts;
   const aRecordedSent: AnsiString);
begin
   aMessage.ExtOp := PrepareOp(aMessage.Kind, ce, aFacts, aRecordedSent,
      aMessage.ExtCommand1, aMessage.ExtCommand2);
end;

procedure TExternalLoggerService.SubmitMessage(const aMessage: TQsoMessage);
begin
   SubmitOp(aMessage.ExtOp, aMessage.ExtCommand1, aMessage.ExtCommand2,
      aMessage.Description);
end;

procedure TExternalLoggerService.SubmitOpFor(const aDeliveryId: string;
   aSessionId, aSessionSeq: Int64; const aOp: TQsoExternalOp; const aCommand1: string;
   const aCommand2: string; const aDescription: string);
begin
   SubmitOp(aOp, aCommand1, aCommand2, aDescription);
end;

procedure TExternalLoggerService.CaptureSavedQso(aDatabase: TLogDatabase;
   aRepository: TLogRepository; aRowId: Int64; aNew: boolean);
begin
end;

procedure TExternalLoggerService.AfterLogCommit(aDatabase: TLogDatabase);
begin
end;

function TExternalLoggerService.ResendQsos(aDatabase: TLogDatabase;
   aRepository: TLogRepository; const aDeliveryId: string; aMode: TResendMode;
   const aTally: TResendTally; out aRefusal: string): boolean;
begin
   aRefusal := 'RESEND_NOT_SUPPORTED';
   Result := False;
end;

function TExternalLoggerService.ResyncsWhileOff: boolean;
begin
   Result := False;
end;

procedure TExternalLoggerService.LogClosed;
begin
end;

end.
