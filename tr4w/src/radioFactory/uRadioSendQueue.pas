unit uRadioSendQueue;
{$I ..\tr4w.inc}

(*
   THE PER-RADIO SEND QUEUE (issue #425 part B).

   WHY IT EXISTS.  NY4I's rule: no I/O on the main window thread, except to feed
   a queue.  TFactoryRadioBase.SendToRadio wrote the serial port or the Indy
   socket on the CALLER's thread, and the UI thread is one of its callers (a
   band-map tune, an F-key, the startup command).  A healthy link accepts a
   write at once, which hid it; a network radio that is switched off blocks the
   write until the OS gives up (4.6 s on a Raspberry Pi), and the window freezes
   for exactly that long.

   WHAT IT IS.  The CI-V send thread the Icom family already had
   (TCIVSendThread), lifted out so every radio has the one implementation, and
   made to know what a command MEANS, because a plain FIFO is wrong for a radio:

   - URGENT items go first.  An UNKEY or an ABORT is always urgent.
   - AN ABORT PURGES QUEUED CW TEXT.  Without that, an abort overtakes the text
     enqueued before it and the text then goes out after the stop.  (Icom had
     this defect before the queue was shared: text normal, stop urgent, nothing
     purged.)
   - A COMBINED STOP (skAbortUnkey: the K3's 'KY <abort>;RX;', which must reach
     the radio as ONE write) does both purges.
   - AN UNKEY PURGES A QUEUED KEY-UP.  Otherwise RX; overtakes its own TX; and
     the rig stays keyed.  (DXLab Commander and FLRig already guard this by
     cancelling the queued key first.)
   - A COALESCE KEY lets a caller say "a newer one of these makes the older one
     irrelevant" (a second set-frequency).  The key is declared by the CALLER,
     never worked out from wire text: a K4 sends compound lines, CI-V and Yaesu
     frames are binary, and every Flex line carries a fresh sequence number.
     The old item is REMOVED and the new one appended, so the order in which the
     commands were issued survives (a mode change between two tunes must still
     sit between them).
   - ONLY AN ORDINARY ITEM CAN BE DROPPED.  Past MaxDroppable queued ordinary
     items the new one is dropped and a warning is logged.  CW text, a key-up,
     an unkey, an abort and anything urgent are never dropped: losing a PTT is
     a rig stuck on transmit.
   - A PAUSE can ride with an item: the radio needs a settle time after this
     write (the K3's 75 ms after an abort) and that time must be measured from
     the WRITE, not from the moment someone queued it.
   - AN ITEM HAS A TICKET, and WaitWritten(ticket) answers "has it left the
     queue" -- written, or removed by a purge or a Clear.  The PTT path uses it
     so the first CW element is not driven before the key-up is on the wire.

   WHAT IT IS NOT.  It does no I/O and knows no protocol.  The owner hands it a
   write procedure; the thread calls that procedure, one item at a time, with no
   lock held, so the lock is a leaf.

   TEARDOWN.  Stop terminates and joins.  A thread blocked inside the owner's
   write (a dead link) cannot be joined until that write returns, so the OWNER
   must break the link first (InterruptLink), exactly as it already does before
   freeing a radio.

   Pinned by test/unit/uTestRadioSendQueue.
*)

interface

uses
   Classes, SysUtils, SyncObjs, Log4D;

type
   (* What a command IS, as far as ordering goes.  skOther is everything the
      queue may reorder around, coalesce or drop: polls, tunes, mode, power. *)
   TSendKind = (skOther, skCWText, skKeyUp, skUnkey, skAbort, skAbortUnkey);

   (* The queue's unit of work.  A class, not a record (project rule); it is
      owned by the queue and is not handed out. *)
   TSendItem = class
   private
      FWire: string;
      FKind: TSendKind;
      FUrgent: Boolean;
      FCoalesceKey: string;
      FPauseAfterMs: Integer;
      FTicket: QWord;
   public
      property Wire: string read FWire;
      property Kind: TSendKind read FKind;
      property Urgent: Boolean read FUrgent;
      property CoalesceKey: string read FCoalesceKey;
      property PauseAfterMs: Integer read FPauseAfterMs;
      property Ticket: QWord read FTicket;
   end;

   (* The owner's write.  Called on the queue's thread, never the caller's. *)
   TSendWriteEvent = procedure(const aItem: TSendItem) of object;
   (* Before each write; Icom waits here for the CI-V bus to go quiet. *)
   TSendHookEvent = procedure of object;
   (* Extra settle time after every write, in ms; Icom's inter-command delay. *)
   TSendDelayFunc = function: Integer of object;

   TRadioSendQueue = class(TThread)
   private
      FWrite: TSendWriteEvent;
      FBeforeWrite: TSendHookEvent;
      FAfterWriteDelay: TSendDelayFunc;
      FLabel: string;
      FLock: TCriticalSection;       (* a LEAF: never held across FWrite *)
      FUrgent: TList;                (* TSendItem, FIFO, drained first *)
      FNormal: TList;                (* TSendItem, FIFO *)
      FCurrent: QWord;               (* the ticket being written, 0 = none *)
      FNextTicket: QWord;
      FMaxDroppable: Integer;
      FAccepting: Boolean;
      FHasWork: TEvent;              (* auto-reset; set by every Enqueue *)
      FChanged: TEvent;              (* manual-reset; set when an item leaves *)
      FStopWake: TEvent;             (* manual-reset; set by Stop, ends a pause *)
      procedure DrainQueues;
      procedure RemoveWhere(aList: TList; aKind: TSendKind; aUseKind: Boolean;
                            const aKey: string; aUseKey: Boolean);
      function PendingLocked(aTicket: QWord): Boolean;
      function CountDroppableLocked: Integer;
      procedure FreeItems(aList: TList);
   public
      constructor Create(const aLabel: string; aWrite: TSendWriteEvent);
      destructor Destroy; override;
      procedure Execute; override;

      (* Queue a command.  Returns its ticket, or 0 when it was not queued (the
         queue is stopped, or an ordinary item was dropped at the cap). *)
      function Enqueue(const aWire: string; aKind: TSendKind = skOther;
                       aUrgent: Boolean = False; const aCoalesceKey: string = '';
                       aPauseAfterMs: Integer = 0): QWord;
      (* True once the item is no longer queued or being written: it was written,
         or a purge or Clear removed it.  False if the timeout ran out first. *)
      function WaitWritten(aTicket: QWord; aTimeoutMs: Cardinal): Boolean;
      (* True once everything queued has been written (or the timeout ran out:
         False).  The exit path uses it so an unkey is on the wire before the
         link is closed. *)
      function Flush(aTimeoutMs: Cardinal): Boolean;
      (* Throw away everything queued; what is being written finishes.  Returns
         how many were discarded.  Called when the link is made or reset, so a
         backlog from the old link cannot go out ahead of the new handshake. *)
      function Clear: Integer;
      function Depth: Integer;
      procedure Stop;

      property BeforeWrite: TSendHookEvent read FBeforeWrite write FBeforeWrite;
      property AfterWriteDelay: TSendDelayFunc read FAfterWriteDelay write FAfterWriteDelay;
      property MaxDroppable: Integer read FMaxDroppable write FMaxDroppable;
   end;

const
   (* Icom's CIV_QUEUE_MAX_NORMAL, kept: in normal running the depth is the
      handful of one poll burst. *)
   SEND_QUEUE_MAX_DROPPABLE = 50;

implementation

var
   logger: TLogLogger;

constructor TRadioSendQueue.Create(const aLabel: string; aWrite: TSendWriteEvent);
begin
   inherited Create(True);   // suspended; Stop starts a never-started thread so it can end
   FLabel := aLabel;
   FWrite := aWrite;
   FLock := TCriticalSection.Create;
   FUrgent := TList.Create;
   FNormal := TList.Create;
   FHasWork := TEvent.Create(nil, False, False, '');
   FChanged := TEvent.Create(nil, True, False, '');
   FStopWake := TEvent.Create(nil, True, False, '');
   FMaxDroppable := SEND_QUEUE_MAX_DROPPABLE;
   FNextTicket := 1;
   FAccepting := True;
   FreeOnTerminate := False;
   Start;
end;

(* STOP AND JOIN FIRST, THEN FREE WHAT THE THREAD USES -- the order issue #105
   fixed in the Icom thread.  inherited Destroy is what terminates and joins. *)
destructor TRadioSendQueue.Destroy;
begin
   Stop;
   inherited Destroy;
   if FUrgent <> nil then
      begin
      FreeItems(FUrgent);
      FUrgent.Free;
      end;
   if FNormal <> nil then
      begin
      FreeItems(FNormal);
      FNormal.Free;
      end;
   FStopWake.Free;
   FChanged.Free;
   FHasWork.Free;
   FLock.Free;
end;

procedure TRadioSendQueue.FreeItems(aList: TList);
var
   i: Integer;
begin
   for i := 0 to aList.Count - 1 do
      begin
      TSendItem(aList[i]).Free;
      end;
   aList.Clear;
end;

procedure TRadioSendQueue.Execute;
begin
   while not Terminated do
      begin
      FHasWork.WaitFor(50);   // 50 ms so a missed signal costs at most that
      DrainQueues;
      end;
end;

procedure TRadioSendQueue.DrainQueues;
var
   item: TSendItem;
   settle: Integer;
begin
   repeat
      item := nil;
      FLock.Acquire;
      try
         if FUrgent.Count > 0 then
            begin
            item := TSendItem(FUrgent[0]);
            FUrgent.Delete(0);
            end
         else if FNormal.Count > 0 then
            begin
            item := TSendItem(FNormal[0]);
            FNormal.Delete(0);
            end;
         if item <> nil then
            begin
            FCurrent := item.FTicket;   // still "pending" to WaitWritten and Flush
            end;
      finally
         FLock.Release;
      end;

      if item <> nil then
         begin
         try
            try
               if Assigned(FBeforeWrite) then
                  begin
                  FBeforeWrite;
                  end;
               FWrite(item);
            except
               on E: Exception do
                  begin
                  logger.Error('[%s] send thread: write raised %s: %s',
                               [FLabel, E.ClassName, E.Message]);
                  end;
            end;

            // The settle time is measured from the write, and a Stop cuts it short.
            settle := item.FPauseAfterMs;
            if Assigned(FAfterWriteDelay) then
               begin
               settle := settle + FAfterWriteDelay();
               end;
            if (settle > 0) and (not Terminated) then
               begin
               FStopWake.WaitFor(settle);
               end;
         finally
            FLock.Acquire;
            try
               FCurrent := 0;
            finally
               FLock.Release;
            end;
            item.Free;
            FChanged.SetEvent;
         end;
         end;
   until (item = nil) or Terminated;
end;

function TRadioSendQueue.CountDroppableLocked: Integer;
var
   i: Integer;
begin
   Result := 0;
   for i := 0 to FNormal.Count - 1 do
      begin
      if TSendItem(FNormal[i]).FKind = skOther then
         begin
         Inc(Result);
         end;
      end;
end;

(* Remove, from one list, every item matching the kind and/or the coalesce key
   given.  Caller holds FLock. *)
procedure TRadioSendQueue.RemoveWhere(aList: TList; aKind: TSendKind; aUseKind: Boolean;
                                      const aKey: string; aUseKey: Boolean);
var
   i: Integer;
   item: TSendItem;
   hit: Boolean;
begin
   for i := aList.Count - 1 downto 0 do
      begin
      item := TSendItem(aList[i]);
      hit := False;
      if aUseKind and (item.FKind = aKind) then
         begin
         hit := True;
         end;
      if aUseKey and (item.FCoalesceKey = aKey) then
         begin
         hit := True;
         end;
      if hit then
         begin
         aList.Delete(i);
         item.Free;
         end;
      end;
end;

function TRadioSendQueue.Enqueue(const aWire: string; aKind: TSendKind;
                                 aUrgent: Boolean; const aCoalesceKey: string;
                                 aPauseAfterMs: Integer): QWord;
var
   item: TSendItem;
   purged: Boolean;
begin
   Result := 0;
   purged := False;
   FLock.Acquire;
   try
      if not FAccepting then
         begin
         Exit;
         end;

      (* An unkey and an abort are urgent whatever the caller said: they exist to
         stop something, and waiting behind a tune defeats them. *)
      if aKind in [skUnkey, skAbort, skAbortUnkey] then
         begin
         aUrgent := True;
         end;

      // What a stop makes pointless is purged BEFORE it is queued.
      if aKind in [skAbort, skAbortUnkey] then
         begin
         RemoveWhere(FNormal, skCWText, True, '', False);
         RemoveWhere(FUrgent, skCWText, True, '', False);
         purged := True;
         end;
      if aKind in [skUnkey, skAbortUnkey] then
         begin
         RemoveWhere(FNormal, skKeyUp, True, '', False);
         RemoveWhere(FUrgent, skKeyUp, True, '', False);
         purged := True;
         end;

      // A newer command replaces an older one of the same declared kind.
      if aCoalesceKey <> '' then
         begin
         RemoveWhere(FNormal, skOther, False, aCoalesceKey, True);
         RemoveWhere(FUrgent, skOther, False, aCoalesceKey, True);
         purged := True;
         end;

      // Only an ordinary, non-urgent item can be dropped.
      if (aKind = skOther) and (not aUrgent) and
         (CountDroppableLocked >= FMaxDroppable) then
         begin
         logger.Warn('[%s] send queue full (%d ordinary items) -- dropping a command',
                     [FLabel, FMaxDroppable]);
         if purged then
            begin
            FChanged.SetEvent;
            end;
         Exit;
         end;

      item := TSendItem.Create;
      item.FWire := aWire;
      item.FKind := aKind;
      item.FUrgent := aUrgent;
      item.FCoalesceKey := aCoalesceKey;
      item.FPauseAfterMs := aPauseAfterMs;
      item.FTicket := FNextTicket;
      Inc(FNextTicket);
      if aUrgent then
         begin
         FUrgent.Add(item);
         end
      else
         begin
         FNormal.Add(item);
         end;
      Result := item.FTicket;
   finally
      FLock.Release;
   end;
   if purged then
      begin
      FChanged.SetEvent;   // a waiter on a purged ticket can stop waiting
      end;
   FHasWork.SetEvent;
end;

(* Caller holds FLock. *)
function TRadioSendQueue.PendingLocked(aTicket: QWord): Boolean;
var
   i: Integer;
begin
   Result := (FCurrent = aTicket);
   if Result then
      begin
      Exit;
      end;
   for i := 0 to FUrgent.Count - 1 do
      begin
      if TSendItem(FUrgent[i]).FTicket = aTicket then
         begin
         Result := True;
         Exit;
         end;
      end;
   for i := 0 to FNormal.Count - 1 do
      begin
      if TSendItem(FNormal[i]).FTicket = aTicket then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

function TRadioSendQueue.WaitWritten(aTicket: QWord; aTimeoutMs: Cardinal): Boolean;
var
   deadline: QWord;
   remaining: Int64;
   pending: Boolean;
begin
   if aTicket = 0 then
      begin
      Result := True;     // nothing was queued, so nothing is outstanding
      Exit;
      end;
   deadline := GetTickCount64 + aTimeoutMs;
   repeat
      FLock.Acquire;
      try
         pending := PendingLocked(aTicket);
         if pending then
            begin
            FChanged.ResetEvent;   // under the lock: a leaver sets it AFTER leaving
            end;
      finally
         FLock.Release;
      end;
      if not pending then
         begin
         Result := True;
         Exit;
         end;
      remaining := Int64(deadline) - Int64(GetTickCount64);
      if remaining <= 0 then
         begin
         Result := False;
         Exit;
         end;
      FChanged.WaitFor(Cardinal(remaining));
   until False;
end;

function TRadioSendQueue.Flush(aTimeoutMs: Cardinal): Boolean;
var
   deadline: QWord;
   remaining: Int64;
   busy: Boolean;
begin
   deadline := GetTickCount64 + aTimeoutMs;
   repeat
      FLock.Acquire;
      try
         busy := (FCurrent <> 0) or (FUrgent.Count > 0) or (FNormal.Count > 0);
         if busy then
            begin
            FChanged.ResetEvent;
            end;
      finally
         FLock.Release;
      end;
      if not busy then
         begin
         Result := True;
         Exit;
         end;
      remaining := Int64(deadline) - Int64(GetTickCount64);
      if remaining <= 0 then
         begin
         Result := False;
         Exit;
         end;
      FChanged.WaitFor(Cardinal(remaining));
   until False;
end;

function TRadioSendQueue.Clear: Integer;
begin
   FLock.Acquire;
   try
      Result := FUrgent.Count + FNormal.Count;
      FreeItems(FUrgent);
      FreeItems(FNormal);
   finally
      FLock.Release;
   end;
   FChanged.SetEvent;
end;

function TRadioSendQueue.Depth: Integer;
begin
   FLock.Acquire;
   try
      Result := FUrgent.Count + FNormal.Count;
      if FCurrent <> 0 then
         begin
         Inc(Result);
         end;
   finally
      FLock.Release;
   end;
end;

procedure TRadioSendQueue.Stop;
begin
   FLock.Acquire;
   try
      FAccepting := False;   // nothing new once we are going down
   finally
      FLock.Release;
   end;
   Terminate;
   // nil only when the constructor raised before creating them
   if FStopWake <> nil then
      begin
      FStopWake.SetEvent;
      end;
   if FHasWork <> nil then
      begin
      FHasWork.SetEvent;
      end;
   if FChanged <> nil then
      begin
      FChanged.SetEvent;
      end;
end;

initialization
   logger := TLogLogger.GetLogger('uRadioSendQueue');

end.
