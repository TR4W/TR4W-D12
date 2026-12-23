unit uExternalLoggerResendUI;
(* THE RESYNC BUTTON'S DIALOGS, ONCE, for every window that has one (the
   Preferences > External Logger grid and the standalone External loggers
   window; NY4I, 2026-11-24: "ONE implementation shared by both windows").

   Lifted out of uExternalLoggerGrid unchanged: the confirmation text, the
   duplicate-safe rules and the summary are what they were. The decisions are
   uExternalLoggerActions' and uExternalLoggerStatusModel's (pure, tested); the
   queueing is uLogStore.LogStoreResendToExternalLogger's, in one transaction.
   This unit is only the questions and the answers. *)
{$I ..\..\tr4w.inc}
interface
uses
   uExternalLoggerConfig, uExternalLoggerService, uExternalLoggerActions;

(* THE RESYNC BUTTON. A logger that is switched off, not running yet or not
   applied yet is refused first with the reason (the dialog would only say the
   same thing after asking a question); otherwise the Resend dialog. aState is
   the logger's state as the window shows it. *)
procedure ResyncLogger(const aDefinition: TExternalLoggerDefinition;
   aState: TExternalLoggerState);

(* RESEND QSOs (issue 356): two choices and a confirmation. 'Resend all' asks
   again, because it can put a contact at the destination twice. Cancel is both
   the default and Escape. *)
procedure ResendQsosDialog(const aDefinition: TExternalLoggerDefinition;
   aWhileOff: boolean);

type
   (* The question put to the operator before a switched-off logger sends its
      one-off batch (issue 520): the contest log, the destination, how many
      contacts and the logger's name; True when they agree. *)
   TOffResyncAsk = function(const aLogName, aDestination: string; aCount: integer;
      const aLoggerName: string): boolean;
   (* The resend itself (production: uLogStore.LogStoreResendToExternalLogger),
      so a test can stand a stub in and nothing real is touched. *)
   TOffResyncRun = function(const aDeliveryId: string; aMode: TResendMode;
      const aTally: TResendTally; out aRefusal: string): boolean;

(* Issue 520: counts the batch with a dry run (nothing is written), asks aAsk,
   and returns True only when it says yes. False with aRefusal naming why
   (RESEND_NOTHING when nothing needs sending; the service's own code when it
   refused); '' for a plain Cancel. Cancel queues nothing. *)
function ConfirmOffResync(const aDefinition: TExternalLoggerDefinition;
   aMode: TResendMode; const aLogName: string; aRun: TOffResyncRun;
   aAsk: TOffResyncAsk; out aRefusal: string; out aToSend: integer): boolean;

(* The operator's words for a refusal code of LogStoreResendToExternalLogger. *)
function ResendRefusalText(const aCode: string): string;

implementation
uses
   SysUtils, Forms, Dialogs, Controls, LCLType, uAppStrings,
   uExternalLoggerStatusModel, uExternalLoggerRegistry, uLogStore, utils_text;

function ResendRefusalText(const aCode: string): string;
begin
   if aCode = 'RESEND_NOT_RUNNING' then
      begin
      Result := SLoggerResendWhyNotRunning;
      end
   else if aCode = 'RESEND_NOT_ACTIVE' then
      begin
      Result := SLoggerResendWhyNotActive;
      end
   else if aCode = 'SYNCHRONIZATION_GAP' then
      begin
      Result := SLoggerResendWhyPaused;
      end
   else if aCode = 'LOGGER_SETUP_REQUIRED' then
      begin
      Result := SLoggerResendWhySetup;
      end
   else if aCode = 'RESEND_NOT_SUPPORTED' then
      begin
      Result := SLoggerResendWhyUnsupported;
      end
   else if aCode = 'RESEND_BATCH_RUNNING' then
      begin
      Result := SLoggerResendWhyBatchRunning;
      end
   else if aCode = 'RESEND_NO_LOG' then
      begin
      Result := SLoggerResendWhyNoLog;
      end
   else
      begin
      Result := SLoggerResendWhyFailed;
      end;
end;

procedure ResyncLogger(const aDefinition: TExternalLoggerDefinition;
   aState: TExternalLoggerState);
var
   reason: string;
begin
   if aDefinition = nil then
      begin
      Exit;
      end;
   reason := ResyncUnavailableText(aState,
      ExternalLoggerResyncsWhileOff(aDefinition.ProviderId));
   if reason <> '' then
      begin
      MessageDlg(UTF8Encode(reason), mtInformation, [mbOK], 0);
      Exit;
      end;
   (* ISSUE 520: a switched-off logger resyncs as a one-off batch. *)
   ResendQsosDialog(aDefinition, aState = elsDisabled);
end;

(* The decisions are uExternalLoggerActions's; the queueing is
   LogStoreResendToExternalLogger's, in one transaction. The QuestionDlg
   captions are LclText (ansi) and the answer is read by RESULT, never by button
   position (GTK draws them the other way round). *)
(* RESYNC FOR A HAND-OFF LOGGER (DXKeeper): the confirmation says DXKeeper is told
   again only about QSOs it never received; the sends run on the logger's own
   sender thread (one attempt each), so the answer here is how many were handed
   to it, and a line on the quick-command panel says if DXKeeper did not answer. *)
procedure ResendHandOffQsos(const aDefinition: TExternalLoggerDefinition);
var
   tally: TResendTally;
   refusal, summary: string;
begin
   if QuestionDlg('TR4W',
                  LclText(UnicodeFormat(SLoggerResendHandOffBody, [aDefinition.Name])),
                  mtConfirmation,
                  [mrOk, LclText(SLoggerResendHandOffButton),
                   mrCancel, 'IsDefault', 'IsCancel'], 0) <> mrOk then
      begin
      Exit;
      end;
   tally := TResendTally.Create;
   try
      if LogStoreResendToExternalLogger(aDefinition.DeliveryId, rmUndelivered, tally, refusal) then
         begin
         if tally.Requeued = 0 then
            begin
            summary := UnicodeFormat(SLoggerResendHandOffNone, [aDefinition.Name]);
            end
         else
            begin
            summary := UnicodeFormat(SLoggerResendHandOffDone, [aDefinition.Name, tally.Requeued]);
            if tally.HalfDone > 0 then
               begin
               summary := summary + #10#10 +
                  UnicodeFormat(SLoggerResendHandOffHalfDone, [tally.HalfDone]);
               end;
            end;
         MessageDlg(UTF8Encode(summary), mtInformation, [mbOK], 0);
         end
      else
         begin
         MessageDlg(UTF8Encode(UnicodeFormat(SLoggerResendRefused,
            [aDefinition.Name, ResendRefusalText(refusal)])), mtWarning, [mbOK], 0);
         end;
   finally
      tally.Free;
   end;
end;

(* ISSUE 520. THE CONFIRMATION BEFORE A SWITCHED-OFF LOGGER SENDS ANYTHING:
   the contest log, the destination and how many contacts, so a batch cannot
   reach a logbook the operator did not mean (WRL is switched off when another
   contest log opens, for exactly this reason). The count comes from a DRY RUN
   that writes nothing. Returns True when the operator agreed; aToSend is the
   count. aAsk is the question (a test replaces it, so nothing is ever shown). *)
function ConfirmOffResync(const aDefinition: TExternalLoggerDefinition;
   aMode: TResendMode; const aLogName: string; aRun: TOffResyncRun;
   aAsk: TOffResyncAsk; out aRefusal: string; out aToSend: integer): boolean;
var
   dry: TResendTally;
begin
   Result := False;
   aToSend := 0;
   dry := TResendTally.Create;
   try
      dry.WhileOff := True;
      dry.DryRun := True;
      if not aRun(aDefinition.DeliveryId, aMode, dry, aRefusal) then
         begin
         Exit;
         end;
      aToSend := dry.Queued + dry.AlreadyQueued;
   finally
      dry.Free;
   end;
   if aToSend = 0 then
      begin
      aRefusal := 'RESEND_NOTHING';
      Exit;
      end;
   Result := aAsk(aLogName, ExternalLoggerDestinationText(aDefinition), aToSend,
      aDefinition.Name);
   if not Result then
      begin
      aRefusal := '';
      end;
end;

function AskOffResyncInDialog(const aLogName, aDestination: string; aCount: integer;
   const aLoggerName: string): boolean;
begin
   Result := QuestionDlg('TR4W',
      LclText(UnicodeFormat(SLoggerResendOffConfirm,
         [aLogName, aDestination, aCount, aLoggerName])),
      mtConfirmation,
      [mrOk, LclText(SLoggerResyncColumn), mrCancel, 'IsDefault', 'IsCancel'],
      0) = mrOk;
end;

procedure ResendQsosDialog(const aDefinition: TExternalLoggerDefinition;
   aWhileOff: boolean);
var
   registration: TExternalLoggerRegistration;
   answer: TModalResult;
   mode: TResendMode;
   tally: TResendTally;
   refusal, summary: string;
   toSend: integer;
begin
   if aDefinition = nil then
      begin
      Exit;
      end;
   if FindExternalLoggerRegistration(aDefinition.ProviderId, registration) and
      registration.HandOffOnly then
      begin
      (* DXKeeper: one choice only. It cannot say what it already holds, so
         only the QSOs it never received (failed rows) are sent again. *)
      ResendHandOffQsos(aDefinition);
      Exit;
      end;
   answer := QuestionDlg('TR4W',
                         LclText(UnicodeFormat(SLoggerResendBody, [aDefinition.Name]) +
                            #10#10 + SLoggerResendDuplicateNote),
                         mtConfirmation,
                         [mrOk,     LclText(SLoggerResendUndelivered),
                          mrYes,    LclText(SLoggerResendAll),
                          mrCancel, 'IsDefault', 'IsCancel'], 0);
   if answer = mrOk then
      begin
      mode := rmUndelivered;
      end
   else if answer = mrYes then
      begin
      mode := rmAll;
      if MessageDlg(UTF8Encode(UnicodeFormat(SLoggerResendAllAsk, [aDefinition.Name])),
         mtWarning, [mbYes, mbNo], 0) <> mrYes then
         begin
         Exit;
         end;
      end
   else
      begin
      Exit;
      end;
   if aWhileOff then
      begin
      (* Count, then confirm; Cancel (or nothing to send) queues nothing. *)
      if not ConfirmOffResync(aDefinition, mode, ExtractFileName(LogStoreFileName),
         LogStoreResendToExternalLogger, AskOffResyncInDialog, refusal, toSend) then
         begin
         if refusal = 'RESEND_NOTHING' then
            begin
            MessageDlg(UTF8Encode(UnicodeFormat(SLoggerResendOffNone, [aDefinition.Name])),
               mtInformation, [mbOK], 0);
            end
         else if refusal <> '' then
            begin
            MessageDlg(UTF8Encode(UnicodeFormat(SLoggerResendRefused,
               [aDefinition.Name, ResendRefusalText(refusal)])), mtWarning, [mbOK], 0);
            end;
         Exit;
         end;
      end;
   tally := TResendTally.Create;
   try
      tally.WhileOff := aWhileOff;
      if LogStoreResendToExternalLogger(aDefinition.DeliveryId, mode, tally, refusal) then
         begin
         summary := UnicodeFormat(SLoggerResendDone,
            [aDefinition.Name, tally.Queued, tally.Created, tally.Requeued,
             tally.Delivered, tally.AlreadyQueued, tally.Uncertain, tally.NotOurs]);
         if aWhileOff then
            begin
            summary := UnicodeFormat(SLoggerResendOffStarted,
               [aDefinition.Name, tally.Queued + tally.AlreadyQueued]);
            end;
         if tally.NotDeliverable > 0 then
            begin
            summary := summary + #10#10 +
               UnicodeFormat(SLoggerResendNotDeliverable, [tally.NotDeliverable]);
            end;
         if tally.Resumed then
            begin
            summary := summary + #10#10 + SLoggerResendResumed;
            end;
         MessageDlg(UTF8Encode(summary), mtInformation, [mbOK], 0);
         end
      else
         begin
         MessageDlg(UTF8Encode(UnicodeFormat(SLoggerResendRefused,
            [aDefinition.Name, ResendRefusalText(refusal)])), mtWarning, [mbOK], 0);
         end;
   finally
      tally.Free;
   end;
end;

end.
