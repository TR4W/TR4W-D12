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
(* FLDIGI AS A DIGITAL ENGINE (issue 460, stage 5).

  TR4W's program messages carry the text and fldigi is the modem.  LogCW's
  Digital arm calls SendText for each piece of an expanded message and
  EndMessage for the end-of-message marker; this engine gathers the pieces and
  EndMessage commits ONE message to the worker thread's queue.

  WHAT THE WORKER DOES PER MESSAGE (calls and sources: uFldigiXmlRpc's header)
    1. text.add_tx with the message, '^' doubled and '^r' appended.  fldigi does
       NOT return to receive when its TX text runs out (the PSK modem sends
       idle bits); the ^r token is what ends the transmission.
    2. main.tx -- text.add_tx only queues, main.tx starts the transmission.
    3. main.get_trx_state about every 250 ms until fldigi says RX again.
    4. The completion event, on the MAIN thread.

  THREADS.  One worker, created with the engine and joined in Destroy; it owns
  its TFldigiXmlRpcClient (the client is not thread-safe).  EVERYTHING the
  worker wants shown -- a status, a log line, the completion event -- is put on
  a note list and handed to the main thread through Application.QueueAsyncCall
  (the WSJT-X rule: never TThread.Queue, which purges a thread's calls when it
  ends).  The worker never touches a control, the logger or an event handler.
  SendText, EndMessage and Abort are for the CALLER's thread, the main thread.

  ONE KEYPRESS IS ONE TRANSMISSION.  TR4W answers a caller with two messages,
  the call and then the exchange, committed in the same instant.  Sent one by
  one, fldigi went back to receive between them: the radio unkeyed in the
  middle of the answer (seen with a real fldigi, 2027-01-01, issue 464).  So
  the worker waits FLDIGI_JOIN_MS after the first and sends everything waiting
  as one text with one ^r.

  PTT IS NOT TR4W'S (NY4I, 2026-12-12): fldigi keys the radio through its own
  PTT setting, as MMTTY does.  This unit does not call PTTOn or PTTOff and
  holds no hook for them.  TR4W also serves no rig control to fldigi (norig).

  ABORT is immediate in practice: it drops the queue under the lock and bumps
  an abort counter; the worker looks at the counter before every call and at
  every poll, then sends main.abort (which acts only in TX or TUNE and drops
  fldigi's queue) and text.clear_tx (so text add_tx queued but main.tx had not
  started cannot go out with the next message).  The one thing it cannot do is
  interrupt a call already in flight: up to the client's timeouts against a
  fldigi that has hung; a localhost call is milliseconds.  An aborted message
  fires no completion event.

  THE LINK.  uFldigiLink counts failed calls; FLDIGI_LINK_MISS_LIMIT in a row
  is Down.  Idle, the worker probes fldigi.version every
  FLDIGI_PROBE_INTERVAL_MS.  Down logs one Warn and shows a status; recovery
  logs one Info.  While Down, SendText and EndMessage REFUSE with a visible
  status rather than queue for ever.

  THE ENGINE OWNS ITS WORKER; whoever created the engine frees it
  (uDigitalEngineSelect owns the fldigi engine it makes). *)
unit uFldigiEngine;

{$I tr4w.inc}

interface

uses
   Classes, SysUtils,
   uDigitalEngine, uFldigiXmlRpc, uFldigiLink;

type
   (* What the engine shows and logs.  Bound to the program in the
     initialization below; a test assigns recorders.  Called ONLY on the
     thread that calls DrainNotes (the main thread), or directly from
     SendText / EndMessage on their caller's thread. *)
   TFldigiStatusProc = procedure(const aText: string);
   TFldigiLogProc    = procedure(aWarn: boolean; const aText: string);
   (* Arrange for TFldigiEngine(aEngine).DrainNotes to run on the main thread
     and for nothing to run after the engine is gone. *)
   TFldigiPostProc   = procedure(aEngine: TObject);
   TFldigiForgetProc = procedure(aEngine: TObject);

   (* fnkText: received (Flag False) or sent (Flag True) text; its bytes are in
     RawText, never in Text (a Unicode string could mangle bytes 128+). *)
   TFldigiNoteKind = (fnkStatus, fnkWarn, fnkInfo, fnkDone, fnkText);

   TFldigiNote = class
   public
      Kind: TFldigiNoteKind;
      Text: string;
      Flag: boolean;
      RawText: AnsiString;
   end;

   TFldigiEngine = class(TDigitalEngine)
   private
      FHost:      string;
      FPort:      integer;
      FTransport: TFldigiTransport;
      FLock:      TRTLCriticalSection;
      FWake:      PRTLEvent;
      FWorker:    TThread;
      (* Guarded by FLock: *)
      FLink:      TFldigiLink;
      FQueue:     TStringList;
      FNotes:     TList;
      FAbortSeq:  integer;
      FTrxRequest: integer;      (* 0 none, 1 main.tx, 2 main.rx -- the RX/TX button *)
      FInFlight:  boolean;
      FStopping:  boolean;
      (* The caller's thread only: *)
      FAccum:     AnsiString;
      FRefusing:  boolean;

      procedure PostNote(aKind: TFldigiNoteKind; const aText: string; aFlag: boolean);
      procedure Enqueue(aNote: TFldigiNote);
      procedure PostTextNote(const aBytes: RawByteString; aIsTx: boolean);
      procedure PollText(aClient: TFldigiXmlRpcClient; aResult: TFldigiResult);
      function  LinkIsDown: boolean;
      procedure Refuse;
      procedure LetMessagesGather;
      function  TakeNext(out aMessage: string; out aSeq: integer): boolean;
      function  Aborted(aSeq: integer): boolean;
      function  AbortPending(var aSeen: integer): boolean;
      procedure CallResult(aOk: boolean);
      procedure DoAbort(aClient: TFldigiXmlRpcClient; aResult: TFldigiResult);
      function  TakeTrxRequest: integer;
      procedure DoTrxRequest(aClient: TFldigiXmlRpcClient; aResult: TFldigiResult;
                             aRequest: integer);
      procedure SendOne(aClient: TFldigiXmlRpcClient; aResult: TFldigiResult;
                        const aMessage: string; aSeq: integer);
      procedure FinishMessage(aCompleted: boolean);
   public
      (* aTransport nil: the Indy one.  aClock nil: the system clock. *)
      constructor Create(const aHost: string; aPort: integer;
                         aTransport: TFldigiTransport; aClock: TFldigiClock);
      destructor Destroy; override;

      procedure SendText(const aText: AnsiString); override;
      procedure EndMessage; override;
      procedure Abort; override;
      function IsBusy: boolean; override;
      function RequestTransmit(aTransmit: boolean): boolean; override;
      function IsLinked: boolean; override;
      function Name: string; override;

      (* The worker's loop.  Public only for the thread class. *)
      procedure RunWorker;
      (* Run the notes the worker left.  QueueAsyncCall's signature. *)
      procedure DrainNotes(aData: PtrInt);

      property Host: string read FHost;
      property Port: integer read FPort;
   end;

(* PURE.  What fldigi is given for a message: every '^' DROPPED (a single one
  starts one of fldigi's TX tokens, and TR4W's '^' is the CW half-space, which
  means nothing in a keyboard mode) and the ^r that ends the transmission. *)
function FldigiMessageText(const aText: AnsiString): string;

var
   FldigiStatusHook: TFldigiStatusProc = nil;
   FldigiLogHook:    TFldigiLogProc = nil;
   FldigiPostHook:   TFldigiPostProc = nil;
   FldigiForgetHook: TFldigiForgetProc = nil;

const
   (* Both the idle loop and the wait between get_trx_state calls in a send;
     rx.get_data and tx.get_data are asked once per turn of either.  While the
     link is Down nothing is polled: only the 2 s version probe runs. *)
   FLDIGI_POLL_INTERVAL_MS = 200;

   (* How long a committed message waits for one committed with it. Both come
     from one keypress, well under a millisecond apart. *)
   FLDIGI_JOIN_MS = 30;

   (* The token that ends a transmission: see the unit header, step 1. *)
   FLDIGI_END_OF_TX = '^r';

implementation

uses
   Forms,           (* Application.QueueAsyncCall *)
   uAppStrings,     (* the status captions *)
   MainUnit, uAppLogger,        (* logger *)
   logwind;         (* QuickDisplay *)

type
   TFldigiWorker = class(TThread)
   private
      FOwner: TFldigiEngine;
   protected
      procedure Execute; override;
   public
      constructor Create(aOwner: TFldigiEngine);
   end;

constructor TFldigiWorker.Create(aOwner: TFldigiEngine);
begin
   FOwner := aOwner;
   inherited Create(False);
end;

procedure TFldigiWorker.Execute;
begin
   FOwner.RunWorker;
end;

function FldigiMessageText(const aText: AnsiString): string;
var
   i: integer;
begin
   Result := '';
   for i := 1 to Length(aText) do
      begin
      if aText[i] = '^' then
         begin
         (* DROPPED (NY4I, 2026-12-13).  '^' in a TR4W message is the CW
           half-space; in a keyboard mode it means nothing, and sent as '^^'
           it showed as a literal '^' in the text on the air. *)
         end
      else
         begin
         Result := Result + string(aText[i]);
         end;
      end;
   Result := Result + FLDIGI_END_OF_TX;
end;

constructor TFldigiEngine.Create(const aHost: string; aPort: integer;
                                 aTransport: TFldigiTransport; aClock: TFldigiClock);
begin
   inherited Create;
   FHost := aHost;
   FPort := aPort;
   FTransport := aTransport;
   InitCriticalSection(FLock);
   FWake := RTLEventCreate;
   FLink := TFldigiLink.Create(aClock, FLDIGI_LINK_MISS_LIMIT);
   FQueue := TStringList.Create;
   FNotes := TList.Create;
   FWorker := TFldigiWorker.Create(Self);
   if Assigned(FldigiLogHook) then
      begin
      FldigiLogHook(False, Format('[Fldigi] engine started for %s:%d', [aHost, aPort]));
      end;
end;

destructor TFldigiEngine.Destroy;
var
   i: integer;
begin
   EnterCriticalSection(FLock);
   try
      FStopping := True;
   finally
      LeaveCriticalSection(FLock);
   end;
   RTLEventSetEvent(FWake);
   (* The worker looks at FStopping between every call, so this waits for at
     most the call in flight. *)
   FWorker.WaitFor;
   FWorker.Free;
   FWorker := nil;
   if Assigned(FldigiForgetHook) then
      begin
      FldigiForgetHook(Self);
      end;
   for i := 0 to FNotes.Count - 1 do
      begin
      TFldigiNote(FNotes[i]).Free;
      end;
   FNotes.Free;
   FQueue.Free;
   FLink.Free;
   RTLEventDestroy(FWake);
   DoneCriticalSection(FLock);
   inherited Destroy;
end;

function TFldigiEngine.Name: string;
begin
   Result := 'FLDIGI';
end;

procedure TFldigiEngine.PostNote(aKind: TFldigiNoteKind; const aText: string; aFlag: boolean);
var
   note: TFldigiNote;
begin
   note := TFldigiNote.Create;
   note.Kind := aKind;
   note.Text := aText;
   note.Flag := aFlag;
   Enqueue(note);
end;

procedure TFldigiEngine.PostTextNote(const aBytes: RawByteString; aIsTx: boolean);
var
   note: TFldigiNote;
begin
   note := TFldigiNote.Create;
   note.Kind := fnkText;
   note.Flag := aIsTx;
   (* Byte for byte: RawByteString to AnsiString converts nothing. *)
   note.RawText := aBytes;
   Enqueue(note);
end;

procedure TFldigiEngine.Enqueue(aNote: TFldigiNote);
begin
   EnterCriticalSection(FLock);
   try
      FNotes.Add(aNote);
   finally
      LeaveCriticalSection(FLock);
   end;
   if Assigned(FldigiPostHook) then
      begin
      FldigiPostHook(Self);
      end;
end;

procedure TFldigiEngine.DrainNotes(aData: PtrInt);
var
   note: TFldigiNote;
begin
   repeat
      note := nil;
      EnterCriticalSection(FLock);
      try
         if FNotes.Count > 0 then
            begin
            note := TFldigiNote(FNotes[0]);
            FNotes.Delete(0);
            end;
      finally
         LeaveCriticalSection(FLock);
      end;
      if note <> nil then
         begin
         try
            case note.Kind of
               fnkStatus:
                  begin
                  if Assigned(FldigiStatusHook) then
                     begin
                     FldigiStatusHook(note.Text);
                     end;
                  end;
               fnkWarn,
               fnkInfo:
                  begin
                  if Assigned(FldigiLogHook) then
                     begin
                     FldigiLogHook(note.Kind = fnkWarn, note.Text);
                     end;
                  end;
               fnkDone:
                  begin
                  if Assigned(OnMessageDone) then
                     begin
                     OnMessageDone(note.Flag);
                     end;
                  end;
               fnkText:
                  begin
                  if Assigned(OnTextReceived) then
                     begin
                     OnTextReceived(note.RawText, note.Flag);
                     end;
                  end;
            else
               begin
               end;
            end;
         finally
            note.Free;
         end;
         end;
   until note = nil;
end;

function TFldigiEngine.LinkIsDown: boolean;
begin
   EnterCriticalSection(FLock);
   try
      Result := FLink.State = flsDown;
   finally
      LeaveCriticalSection(FLock);
   end;
end;

procedure TFldigiEngine.Refuse;
begin
   if Assigned(FldigiStatusHook) then
      begin
      FldigiStatusHook(SFldigiRefused);
      end;
   if Assigned(FldigiLogHook) then
      begin
      FldigiLogHook(True, '[Fldigi] message refused: the fldigi link is down');
      end;
end;

procedure TFldigiEngine.SendText(const aText: AnsiString);
begin
   if FRefusing then
      begin
      Exit;
      end;
   if LinkIsDown then
      begin
      FRefusing := True;
      FAccum := '';
      Refuse;
      Exit;
      end;
   FAccum := FAccum + aText;
end;

procedure TFldigiEngine.EndMessage;
var
   committed: string;
begin
   if FRefusing then
      begin
      FRefusing := False;
      FAccum := '';
      Exit;
      end;
   if FAccum = '' then
      begin
      Exit;
      end;
   committed := FldigiMessageText(FAccum);
   FAccum := '';
   if Assigned(FldigiLogHook) then
      begin
      FldigiLogHook(False, '[Fldigi] message committed (' + IntToStr(Length(committed)) +
                    ' characters): ' + committed);
      end;
   if LinkIsDown then
      begin
      Refuse;
      Exit;
      end;
   EnterCriticalSection(FLock);
   try
      FQueue.Add(AnsiString(committed));
   finally
      LeaveCriticalSection(FLock);
   end;
   RTLEventSetEvent(FWake);
end;

procedure TFldigiEngine.Abort;
begin
   FAccum := '';
   FRefusing := False;
   EnterCriticalSection(FLock);
   try
      Inc(FAbortSeq);
      FQueue.Clear;
   finally
      LeaveCriticalSection(FLock);
   end;
   RTLEventSetEvent(FWake);
end;

(* THE RX / TX BUTTON.  Main thread: the request is only recorded under the
  lock and the worker is woken -- the XML-RPC client belongs to the worker and
  is never used from here.  False while the link is down (nothing would be
  heard by fldigi). *)
function TFldigiEngine.RequestTransmit(aTransmit: boolean): boolean;
begin
   Result := not LinkIsDown;
   if not Result then
      begin
      Exit;
      end;
   EnterCriticalSection(FLock);
   try
      if aTransmit then
         begin
         FTrxRequest := 1;
         end
      else
         begin
         FTrxRequest := 2;
         end;
   finally
      LeaveCriticalSection(FLock);
   end;
   RTLEventSetEvent(FWake);
end;

function TFldigiEngine.TakeTrxRequest: integer;
begin
   EnterCriticalSection(FLock);
   try
      Result := FTrxRequest;
      FTrxRequest := 0;
   finally
      LeaveCriticalSection(FLock);
   end;
end;

function TFldigiEngine.IsLinked: boolean;
begin
   Result := not LinkIsDown;
end;

function TFldigiEngine.IsBusy: boolean;
begin
   EnterCriticalSection(FLock);
   try
      Result := (FQueue.Count > 0) or FInFlight or (FLink.TxPhase <> ftpIdle);
   finally
      LeaveCriticalSection(FLock);
   end;
end;

(* ---- the worker's side ------------------------------------------------- *)

procedure TFldigiEngine.LetMessagesGather;
var
   waiting: boolean;
begin
   EnterCriticalSection(FLock);
   try
      waiting := (not FStopping) and (FQueue.Count > 0);
   finally
      LeaveCriticalSection(FLock);
   end;
   (* Outside the lock: the main thread commits the second message meanwhile. *)
   if waiting then
      begin
      Sleep(FLDIGI_JOIN_MS);
      end;
end;

(* EVERYTHING WAITING, as one text: only the last message keeps its ^r. *)
function TFldigiEngine.TakeNext(out aMessage: string; out aSeq: integer): boolean;
var
   i: integer;
   part: string;
begin
   aMessage := '';
   EnterCriticalSection(FLock);
   try
      aSeq := FAbortSeq;
      Result := (not FStopping) and (FQueue.Count > 0);
      if Result then
         begin
         for i := 0 to FQueue.Count - 1 do
            begin
            part := string(FQueue[i]);
            if i < FQueue.Count - 1 then
               begin
               SetLength(part, Length(part) - Length(FLDIGI_END_OF_TX));
               end;
            aMessage := aMessage + part;
            end;
         FQueue.Clear;
         FInFlight := True;
         end;
   finally
      LeaveCriticalSection(FLock);
   end;
end;

function TFldigiEngine.Aborted(aSeq: integer): boolean;
begin
   EnterCriticalSection(FLock);
   try
      Result := FStopping or (FAbortSeq <> aSeq);
   finally
      LeaveCriticalSection(FLock);
   end;
end;

function TFldigiEngine.AbortPending(var aSeen: integer): boolean;
begin
   EnterCriticalSection(FLock);
   try
      Result := FAbortSeq <> aSeen;
      aSeen := FAbortSeq;
   finally
      LeaveCriticalSection(FLock);
   end;
end;

(* Why a call failed, for the log: the status, then the client's own error or
  the fault fldigi answered with. *)
function CallFailureText(aClient: TFldigiXmlRpcClient; aStatus: TFldigiCallStatus;
                         aResult: TFldigiResult): string;
begin
   Result := 'status ' + IntToStr(Ord(aStatus));
   if aClient.LastError <> '' then
      begin
      Result := Result + ', ' + aClient.LastError;
      end;
   if aResult.Error <> '' then
      begin
      Result := Result + ', ' + aResult.Error;
      end;
   if aResult.FaultText <> '' then
      begin
      Result := Result + ', fault ' + IntToStr(aResult.FaultCode) + ': ' + aResult.FaultText;
      end;
end;

procedure TFldigiEngine.CallResult(aOk: boolean);
var
   change: TFldigiLinkChange;
begin
   EnterCriticalSection(FLock);
   try
      change := FLink.NoteCall(aOk);
   finally
      LeaveCriticalSection(FLock);
   end;
   case change of
      flcWentDown:
         begin
         PostNote(fnkWarn, Format('[Fldigi] no answer from fldigi at %s:%d after %d calls; '
                  + 'digital messages are refused until it answers', [FHost, FPort,
                  FLDIGI_LINK_MISS_LIMIT]), False);
         (* NY4I, 2026-12-13: a link change is the LOG's news, not the operator's.
           fldigi stalled for 10 s after a transmission while the message had
           gone fine, and the status line said "not answering" then "answering
           again" with nothing sent.  The operator hears about a down link
           when a send is refused (SFldigiRefused). *)
         end;
      flcRecovered:
         begin
         PostNote(fnkInfo, Format('[Fldigi] fldigi at %s:%d is answering again', [FHost, FPort]), False);
         end;
   else
      begin
      (* flcNone: nothing changed *)
      end;
   end;
end;

(* ONE TURN OF THE TEXT POLL: rx.get_data, then tx.get_data.  Two calls, not
  rxtx.get_data, because rxtx is the same bytes interleaved with NO marker of
  which came from where (fl_digi.cxx add_rxtx_char), so the TX echo could not be
  told from received text.  The three buffers are fldigi's own and global: a
  query empties its buffer for every client, so another program polling fldigi
  takes text from us.  A failed poll counts toward the link (CallResult) and
  logs NOTHING: a down link is announced once, by CallResult.  An empty reply
  posts nothing.  Worker thread only. *)
procedure TFldigiEngine.PollText(aClient: TFldigiXmlRpcClient; aResult: TFldigiResult);
var
   status: TFldigiCallStatus;
begin
   if LinkIsDown then
      begin
      Exit;
      end;
   status := aClient.GetRxData(aResult);
   CallResult(status = fcOk);
   if status <> fcOk then
      begin
      Exit;
      end;
   if Length(aResult.Bytes) > 0 then
      begin
      PostTextNote(aResult.Bytes, False);
      end;

   status := aClient.GetTxData(aResult);
   CallResult(status = fcOk);
   if (status = fcOk) and (Length(aResult.Bytes) > 0) then
      begin
      PostTextNote(aResult.Bytes, True);
      end;
end;

(* The worker's side of the RX / TX button: aRequest 1 is main.tx, 2 main.rx. *)
procedure TFldigiEngine.DoTrxRequest(aClient: TFldigiXmlRpcClient; aResult: TFldigiResult;
                                     aRequest: integer);
var
   status: TFldigiCallStatus;
begin
   if aRequest = 1 then
      begin
      status := aClient.Tx(aResult);
      end
   else
      begin
      status := aClient.Rx(aResult);
      end;
   CallResult(status = fcOk);
   if status <> fcOk then
      begin
      PostNote(fnkInfo, '[Fldigi] main.tx / main.rx failed: ' +
               CallFailureText(aClient, status, aResult), False);
      end;
end;

procedure TFldigiEngine.DoAbort(aClient: TFldigiXmlRpcClient; aResult: TFldigiResult);
begin
   CallResult(aClient.Abort(aResult) = fcOk);
   if not LinkIsDown then
      begin
      CallResult(aClient.ClearTx(aResult) = fcOk);
      end;
   EnterCriticalSection(FLock);
   try
      FLink.EndTx;
   finally
      LeaveCriticalSection(FLock);
   end;
end;

procedure TFldigiEngine.FinishMessage(aCompleted: boolean);
begin
   EnterCriticalSection(FLock);
   try
      FLink.EndTx;
      (* Not in flight BEFORE the done note is posted (issue #460 stage 6):
        the main thread may drain the note before the worker's finally in
        the run loop clears it, and LogCW.DigitalMessageDone asks IsBusy to
        tell "another message is queued" from "this was the last one".
        SendOne returns straight after this call, so nothing later in it
        reads the flag. *)
      FInFlight := False;
   finally
      LeaveCriticalSection(FLock);
   end;
   if not aCompleted then
      begin
      PostNote(fnkStatus, SFldigiSendFailed, False);
      end;
   PostNote(fnkDone, '', aCompleted);
end;

procedure TFldigiEngine.SendOne(aClient: TFldigiXmlRpcClient; aResult: TFldigiResult;
                                const aMessage: string; aSeq: integer);
var
   status: TFldigiCallStatus;
   state: TFldigiTrxState;
   event: TFldigiTxEvent;
   retried: boolean;
const
   TRX_STATE_NAMES: array[TFldigiTrxState] of string = ('unknown', 'RX', 'TX', 'other');
begin
   retried := False;
   if Aborted(aSeq) then
      begin
      Exit;
      end;

   status := aClient.AddTxText(aMessage, aResult);
   CallResult(status = fcOk);
   if status <> fcOk then
      begin
      PostNote(fnkInfo, '[Fldigi] text.add_tx failed: ' + CallFailureText(aClient, status, aResult), False);
      FinishMessage(False);
      Exit;
      end;
   if Aborted(aSeq) then
      begin
      Exit;
      end;

   status := aClient.Tx(aResult);
   CallResult(status = fcOk);
   if status = fcOk then
      begin
      PostNote(fnkInfo, '[Fldigi] text queued and main.tx sent; waiting for fldigi to transmit', False);
      end
   else
      begin
      PostNote(fnkInfo, '[Fldigi] main.tx failed: ' + CallFailureText(aClient, status, aResult), False);
      end;
   if status <> fcOk then
      begin
      if not LinkIsDown then
         begin
         aClient.ClearTx(aResult);
         end;
      FinishMessage(False);
      Exit;
      end;
   EnterCriticalSection(FLock);
   try
      FLink.BeginTx(FLDIGI_TX_FIRST_TRY_MS);
   finally
      LeaveCriticalSection(FLock);
   end;

   while True do
      begin
      RTLEventWaitFor(FWake, FLDIGI_POLL_INTERVAL_MS);
      if Aborted(aSeq) then
         begin
         Exit;
         end;
      (* Text first, so what was sent reaches the window before "done". *)
      PollText(aClient, aResult);
      status := aClient.GetTrxState(state, aResult);
      CallResult(status = fcOk);
      if status = fcOk then
         begin
         EnterCriticalSection(FLock);
         try
            event := FLink.NoteTrxState(state);
         finally
            LeaveCriticalSection(FLock);
         end;
         case event of
            fteEnded:
               begin
               PostNote(fnkInfo, '[Fldigi] fldigi is back in receive: message complete', False);
               FinishMessage(True);
               Exit;
               end;
            fteNeverStarted:
               if not retried then
                  begin
                  (* Found on the bench 2026-12-13: a second message sent 4 ms
                    after the first one's receive switch was queued but never
                    transmitted.  The text is already in fldigi's TX buffer, so
                    ask once more before giving up.  The cause is a guess (main.tx
                    arrived while fldigi was still switching); the state fldigi
                    reported is logged so the next failure shows it. *)
                  retried := True;
                  PostNote(fnkInfo, '[Fldigi] fldigi did not start TX within ' +
                           IntToStr(FLDIGI_TX_FIRST_TRY_MS) +
                           ' ms (last state ' +
                           TRX_STATE_NAMES[state] +
                           '); sending main.tx once more', False);
                  status := aClient.Tx(aResult);
                  CallResult(status = fcOk);
                  EnterCriticalSection(FLock);
                  try
                     FLink.BeginTx;
                  finally
                     LeaveCriticalSection(FLock);
                  end;
                  end
               else
                  begin
                  PostNote(fnkInfo, '[Fldigi] fldigi never reported TX after main.tx twice; message abandoned', False);
                  CallResult(aClient.Abort(aResult) = fcOk);
                  aClient.ClearTx(aResult);
                  FinishMessage(False);
                  Exit;
                  end;
         else
            begin
            (* still starting or still transmitting: poll again *)
            end;
         end;
         end
      else
         begin
         if LinkIsDown then
            begin
            FinishMessage(False);
            Exit;
            end;
         end;
      end;
end;

procedure TFldigiEngine.RunWorker;
var
   client: TFldigiXmlRpcClient;
   res: TFldigiResult;
   msg: string;
   seq, seen, trxRequest: integer;
   probeDue: boolean;
   probeStatus: TFldigiCallStatus;
begin
   client := TFldigiXmlRpcClient.Create(FHost, FPort);
   res := TFldigiResult.Create;
   try
      if Assigned(FTransport) then
         begin
         client.Transport := FTransport;
         end;
      EnterCriticalSection(FLock);
      try
         seen := FAbortSeq;
      finally
         LeaveCriticalSection(FLock);
      end;

      while True do
         begin
         EnterCriticalSection(FLock);
         try
            if FStopping then
               begin
               Break;
               end;
         finally
            LeaveCriticalSection(FLock);
         end;

         if AbortPending(seen) then
            begin
            DoAbort(client, res);
            end;

         trxRequest := TakeTrxRequest;
         if trxRequest <> 0 then
            begin
            DoTrxRequest(client, res, trxRequest);
            end;

         LetMessagesGather;
         if TakeNext(msg, seq) then
            begin
            try
               SendOne(client, res, msg, seq);
            finally
               EnterCriticalSection(FLock);
               try
                  FInFlight := False;
               finally
                  LeaveCriticalSection(FLock);
               end;
            end;
            end
         else if not LinkIsDown then
            begin
            (* Idle and Up: the text poll IS the liveness check (a failed one
              counts as a miss), so no version probe is needed. *)
            PollText(client, res);
            RTLEventWaitFor(FWake, FLDIGI_POLL_INTERVAL_MS);
            end
         else
            begin
            (* Down: no text poll, only the 2 s version probe below. *)
            EnterCriticalSection(FLock);
            try
               probeDue := FLink.ProbeDue;
               if probeDue then
                  begin
                  FLink.NoteProbe;
                  end;
            finally
               LeaveCriticalSection(FLock);
            end;
            if probeDue then
               begin
               probeStatus := client.GetVersion(res);
               if (probeStatus <> fcOk) and (not LinkIsDown) then
                  begin
                  PostNote(fnkInfo, '[Fldigi] probe (fldigi.version) failed: ' +
                           CallFailureText(client, probeStatus, res), False);
                  end;
               CallResult(probeStatus = fcOk);
               end
            else
               begin
               RTLEventWaitFor(FWake, FLDIGI_POLL_INTERVAL_MS);
               end;
            end;
         end;
   finally
      res.Free;
      client.Free;
   end;
end;

(* ---- binding to the program ------------------------------------------- *)

procedure ProgramStatus(const aText: string);
begin
   QuickDisplay(aText);
end;

procedure ProgramLog(aWarn: boolean; const aText: string);
begin
   if logger = nil then
      begin
      Exit;
      end;
   if aWarn then
      begin
      logger.Warn(aText);
      end
   else
      begin
      logger.Info(aText);
      end;
end;

(* QueueAsyncCall RAISES on a shut-down queue rather than returning False. *)
procedure ProgramPost(aEngine: TObject);
begin
   if (Application = nil) or Application.Terminated then
      begin
      Exit;
      end;
   try
      Application.QueueAsyncCall(TFldigiEngine(aEngine).DrainNotes, 0);
   except
      on E: Exception do
         begin
         ProgramLog(True, '[Fldigi] could not queue a note for the main thread: ' + E.Message);
         end;
   end;
end;

procedure ProgramForget(aEngine: TObject);
begin
   if Application <> nil then
      begin
      Application.RemoveAsyncCalls(aEngine);
      end;
end;

initialization
   FldigiStatusHook := ProgramStatus;
   FldigiLogHook := ProgramLog;
   FldigiPostHook := ProgramPost;
   FldigiForgetHook := ProgramForget;

end.
