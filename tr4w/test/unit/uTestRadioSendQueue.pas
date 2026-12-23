unit uTestRadioSendQueue;
{$I ..\..\src\tr4w.inc}

(*
   PINS THE PER-RADIO SEND QUEUE (issue #425 part B), uRadioSendQueue.

   The queue does no I/O, so these tests give it a fake link: a write procedure
   that records what it was given, and that can be made to BLOCK on a gate, the
   way a write to a dead network radio blocks in the OS.  A blocked first write
   is also how ordering is made deterministic: everything enqueued behind it is
   queued, not yet written, and the gate is opened once the test has finished
   arranging them.

   WHAT EACH ONE PINS, and why it matters on the air:
   - Test_EnqueueNeverWaitsOnABlockedWrite: the bug itself.  The write blocks for
     as long as the test likes; Enqueue returns at once.
   - Test_UrgentGoesFirst / Test_FifoWithinAPriority.
   - Test_AbortPurgesQueuedCWText: an abort must not be followed by text queued
     before it.
   - Test_UnkeyPurgesAQueuedKeyUp: RX; must not be overtaken by its own TX;.
   - Test_CoalescePreservesIssueOrder / Test_CoalesceNeverTouchesOtherKeys.
   - Test_OnlyOrdinaryItemsAreDropped: at the cap an ordinary item is dropped, CW
     text and an unkey never are.
   - Test_WaitWritten*: the PTT path waits for its key-up to be on the wire; a
     purged ticket must not wait for ever.
   - Test_Flush*: the exit path puts the unkey on the wire before the link closes.
   - Test_ClearDropsTheBacklog: a backlog from the old link must not reach the new.
   - Test_PauseIsMeasuredFromTheWrite: the K3's settle after an abort.
   - Test_HooksBracketEveryWrite: Icom's bus-quiet wait and inter-command delay.
   - Test_AWriteThatRaisesDoesNotKillTheThread.
   - Test_StopRefusesNewWorkAndJoins.
*)

interface

uses
   SysUtils, Classes, SyncObjs, uTR4WTestFramework, uRadioSendQueue, uFactoryRadioBase;

type
   (* The fake link.  Records each write in order, with the tick it happened at. *)
   TFakeLink = class
   private
      FLock: TCriticalSection;
      FWritten: TStringList;
      FTicks: array of QWord;
      FHeld: TEvent;           // a write whose wire starts with 'HOLD' waits for this
      FPickedUp: TEvent;       // set when such a write has begun
      FBefore: Integer;
      FDelayMs: Integer;
   public
      constructor Create;
      destructor Destroy; override;
      procedure Write(const aItem: TSendItem);
      procedure WriteWire(const aWire: string);
      procedure Before;
      function Delay: Integer;
      procedure Release;
      (* Until the thread has the HOLD in its hands: "being written", no longer
         "queued". A sleep of 50 ms stood here and was too short on a busy PC. *)
      procedure WaitUntilHeld;
      function Count: Integer;
      function At(aIndex: Integer): string;
      function TickAt(aIndex: Integer): QWord;
      function Joined: string;
      property BeforeCount: Integer read FBefore;
      property DelayMs: Integer read FDelayMs write FDelayMs;
   end;

   (* A real TFactoryRadioBase whose write is the fake link, so the tests below
      pin what the BASE CLASS does with the queue: SendToRadio returns at once, a
      stop purges what it should, and the object can be freed with a backlog.
      LinkIsOpen is True so SendStopToRadio does not treat it as "nothing to
      stop". *)
   TQueueProbeRadio = class(TFactoryRadioBase)
   private
      FLink: TFakeLink;
   public
      constructor Create(aLink: TFakeLink); reintroduce;
      procedure WriteNow(const s: string); override;
      function LinkIsOpen: boolean; override;
      procedure ForgetTheLink;   // what a reconnect does
   end;

   TRadioSendQueueTests = class(TTestCase)
   protected
      procedure Test_EnqueueNeverWaitsOnABlockedWrite;
      procedure Test_FifoWithinAPriority;
      procedure Test_UrgentGoesFirst;
      procedure Test_AbortPurgesQueuedCWText;
      procedure Test_UnkeyPurgesAQueuedKeyUp;
      procedure Test_CombinedStopPurgesBoth;
      procedure Test_CoalescePreservesIssueOrder;
      procedure Test_CoalesceNeverTouchesOtherKeys;
      procedure Test_OnlyOrdinaryItemsAreDropped;
      procedure Test_WaitWrittenSeesAWrite;
      procedure Test_WaitWrittenReleasesAPurgedTicket;
      procedure Test_WaitWrittenTimesOutOnAHeldWrite;
      procedure Test_FlushDrainsAndTimesOut;
      procedure Test_ClearDropsTheBacklog;
      procedure Test_PauseIsMeasuredFromTheWrite;
      procedure Test_HooksBracketEveryWrite;
      procedure Test_AWriteThatRaisesDoesNotKillTheThread;
      procedure Test_StopRefusesNewWorkAndJoins;
      procedure Test_BaseSendToRadioNeverWaitsOnAWrite;
      procedure Test_BaseStopsPurgeWhatTheyShould;
      procedure Test_BaseResetClearsTheBacklog;
      procedure Test_BaseFreesWithABacklog;
   public
      procedure RunAllTests; override;
   end;

implementation

const
   HOLD = 'HOLD';
   WAIT_MS = 5000;

constructor TFakeLink.Create;
begin
   inherited Create;
   FLock := TCriticalSection.Create;
   FWritten := TStringList.Create;
   FHeld := TEvent.Create(nil, True, False, '');
   FPickedUp := TEvent.Create(nil, True, False, '');
end;

destructor TFakeLink.Destroy;
begin
   FHeld.SetEvent;   // never leave a thread parked on a freed event
   FHeld.Free;
   FPickedUp.Free;
   FWritten.Free;
   FLock.Free;
   inherited Destroy;
end;

procedure TFakeLink.Write(const aItem: TSendItem);
begin
   WriteWire(aItem.Wire);
end;

procedure TFakeLink.WriteWire(const aWire: string);
begin
   if aWire = 'BOOM' then
      begin
      raise Exception.Create('the link fell over');
      end;
   if Copy(aWire, 1, Length(HOLD)) = HOLD then
      begin
      FPickedUp.SetEvent;
      FHeld.WaitFor(WAIT_MS);
      end;
   FLock.Enter;
   try
      FWritten.Add(aWire);
      SetLength(FTicks, FWritten.Count);
      FTicks[FWritten.Count - 1] := GetTickCount64;
   finally
      FLock.Leave;
   end;
end;

procedure TFakeLink.Before;
begin
   FLock.Enter;
   try
      Inc(FBefore);
   finally
      FLock.Leave;
   end;
end;

function TFakeLink.Delay: Integer;
begin
   Result := FDelayMs;
end;

procedure TFakeLink.Release;
begin
   FHeld.SetEvent;
end;

procedure TFakeLink.WaitUntilHeld;
begin
   FPickedUp.WaitFor(WAIT_MS);
end;

function TFakeLink.Count: Integer;
begin
   FLock.Enter;
   try
      Result := FWritten.Count;
   finally
      FLock.Leave;
   end;
end;

function TFakeLink.At(aIndex: Integer): string;
begin
   FLock.Enter;
   try
      Result := FWritten[aIndex];
   finally
      FLock.Leave;
   end;
end;

function TFakeLink.TickAt(aIndex: Integer): QWord;
begin
   FLock.Enter;
   try
      Result := FTicks[aIndex];
   finally
      FLock.Leave;
   end;
end;

function TFakeLink.Joined: string;
var
   i: Integer;
begin
   Result := '';
   FLock.Enter;
   try
      for i := 0 to FWritten.Count - 1 do
         begin
         if i > 0 then
            begin
            Result := Result + ',';
            end;
         Result := Result + FWritten[i];
         end;
   finally
      FLock.Leave;
   end;
end;

(* A queue whose first write is parked on the gate, so what follows is queued and
   not yet written.  The caller releases the gate when its arrangement is done. *)
function MakeHeldQueue(aLink: TFakeLink): TRadioSendQueue;
begin
   Result := TRadioSendQueue.Create('test', aLink.Write);
   Result.Enqueue(HOLD);
   aLink.WaitUntilHeld;
end;

procedure TRadioSendQueueTests.Test_EnqueueNeverWaitsOnABlockedWrite;
var
   link: TFakeLink;
   q: TRadioSendQueue;
   started: QWord;
   i: Integer;
begin
   BeginTest('Test_EnqueueNeverWaitsOnABlockedWrite');
   link := TFakeLink.Create;
   q := MakeHeldQueue(link);
   try
      started := GetTickCount64;
      for i := 1 to 20 do
         begin
         q.Enqueue('cmd' + IntToStr(i));
         end;
      // the write is parked for up to WAIT_MS; twenty Enqueues must not notice
      Check(GetTickCount64 - started < 200,
            'twenty Enqueues behind a blocked write took ' + IntToStr(GetTickCount64 - started) + ' ms');
      CheckEquals(0, link.Count, 'nothing is written while the first write is blocked');
      link.Release;
      CheckTrue(q.Flush(WAIT_MS), 'drained once the write was released');
      CheckEquals(21, link.Count, 'everything was written in the end');
   finally
      link.Release;
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_FifoWithinAPriority;
var
   link: TFakeLink;
   q: TRadioSendQueue;
begin
   BeginTest('Test_FifoWithinAPriority');
   link := TFakeLink.Create;
   q := MakeHeldQueue(link);
   try
      q.Enqueue('a');
      q.Enqueue('b');
      q.Enqueue('c');
      link.Release;
      CheckTrue(q.Flush(WAIT_MS), 'drained');
      CheckEquals('HOLD,a,b,c', link.Joined, 'ordinary items go out in the order issued');
   finally
      link.Release;
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_UrgentGoesFirst;
var
   link: TFakeLink;
   q: TRadioSendQueue;
begin
   BeginTest('Test_UrgentGoesFirst');
   link := TFakeLink.Create;
   q := MakeHeldQueue(link);
   try
      q.Enqueue('a');
      q.Enqueue('b');
      q.Enqueue('u1', skOther, True);
      q.Enqueue('u2', skOther, True);
      link.Release;
      CheckTrue(q.Flush(WAIT_MS), 'drained');
      CheckEquals('HOLD,u1,u2,a,b', link.Joined, 'urgent first, FIFO among themselves');
   finally
      link.Release;
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_AbortPurgesQueuedCWText;
var
   link: TFakeLink;
   q: TRadioSendQueue;
begin
   BeginTest('Test_AbortPurgesQueuedCWText');
   link := TFakeLink.Create;
   q := MakeHeldQueue(link);
   try
      q.Enqueue('KY CQ TEST;', skCWText);
      q.Enqueue('FA14025000;');
      q.Enqueue('KY DE NY4I;', skCWText);
      q.Enqueue('ABORT', skAbort);
      q.Enqueue('KY AFTER;', skCWText);   // text AFTER the abort is a new message
      link.Release;
      CheckTrue(q.Flush(WAIT_MS), 'drained');
      CheckEquals('HOLD,ABORT,FA14025000;,KY AFTER;', link.Joined,
                  'the abort is first, the text queued before it is gone, the tune and later text stay');
   finally
      link.Release;
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_UnkeyPurgesAQueuedKeyUp;
var
   link: TFakeLink;
   q: TRadioSendQueue;
begin
   BeginTest('Test_UnkeyPurgesAQueuedKeyUp');
   link := TFakeLink.Create;
   q := MakeHeldQueue(link);
   try
      q.Enqueue('TX;', skKeyUp);
      q.Enqueue('FA7030000;');
      q.Enqueue('RX;', skUnkey);
      link.Release;
      CheckTrue(q.Flush(WAIT_MS), 'drained');
      CheckEquals('HOLD,RX;,FA7030000;', link.Joined,
                  'the queued key-up never reaches the radio, so it cannot be left keyed');
   finally
      link.Release;
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_CombinedStopPurgesBoth;
var
   link: TFakeLink;
   q: TRadioSendQueue;
begin
   BeginTest('Test_CombinedStopPurgesBoth');
   link := TFakeLink.Create;
   q := MakeHeldQueue(link);
   try
      q.Enqueue('KY CQ;', skCWText);
      q.Enqueue('TX;', skKeyUp);
      q.Enqueue('FA7030000;');
      q.Enqueue('KY ABORT;RX;', skAbortUnkey);
      link.Release;
      CheckTrue(q.Flush(WAIT_MS), 'drained');
      CheckEquals('HOLD,KY ABORT;RX;,FA7030000;', link.Joined,
                  'one write that stops CW and unkeys; neither queued text nor a queued key-up survives it');
   finally
      link.Release;
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_CoalescePreservesIssueOrder;
var
   link: TFakeLink;
   q: TRadioSendQueue;
begin
   BeginTest('Test_CoalescePreservesIssueOrder');
   link := TFakeLink.Create;
   q := MakeHeldQueue(link);
   try
      q.Enqueue('FA7000000;', skOther, False, 'freq:A');
      q.Enqueue('MD3;');
      q.Enqueue('FA7010000;', skOther, False, 'freq:A');
      q.Enqueue('FA7020000;', skOther, False, 'freq:A');
      link.Release;
      CheckTrue(q.Flush(WAIT_MS), 'drained');
      CheckEquals('HOLD,MD3;,FA7020000;', link.Joined,
                  'only the newest tune is sent, and it still comes after the mode change issued between');
   finally
      link.Release;
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_CoalesceNeverTouchesOtherKeys;
var
   link: TFakeLink;
   q: TRadioSendQueue;
begin
   BeginTest('Test_CoalesceNeverTouchesOtherKeys');
   link := TFakeLink.Create;
   q := MakeHeldQueue(link);
   try
      q.Enqueue('FA7000000;', skOther, False, 'freq:A');
      q.Enqueue('FB14000000;', skOther, False, 'freq:B');
      q.Enqueue('MD3;');
      q.Enqueue('MD3;');
      link.Release;
      CheckTrue(q.Flush(WAIT_MS), 'drained');
      CheckEquals('HOLD,FA7000000;,FB14000000;,MD3;,MD3;', link.Joined,
                  'different keys, and items with no key, are never merged');
   finally
      link.Release;
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_OnlyOrdinaryItemsAreDropped;
var
   link: TFakeLink;
   q: TRadioSendQueue;
   i: Integer;
   t: QWord;
begin
   BeginTest('Test_OnlyOrdinaryItemsAreDropped');
   link := TFakeLink.Create;
   q := MakeHeldQueue(link);
   try
      q.MaxDroppable := 5;
      for i := 1 to 5 do
         begin
         CheckTrue(q.Enqueue('o' + IntToStr(i)) <> 0, 'ordinary item ' + IntToStr(i) + ' is accepted');
         end;
      CheckEquals(0, Integer(q.Enqueue('o6')), 'the sixth ordinary item is dropped');
      CheckTrue(q.Enqueue('KY X;', skCWText) <> 0, 'CW text is never dropped');
      CheckTrue(q.Enqueue('TX;', skKeyUp) <> 0, 'a key-up is never dropped');
      t := q.Enqueue('RX;', skUnkey);
      CheckTrue(t <> 0, 'an unkey is never dropped');
      CheckTrue(q.Enqueue('u', skOther, True) <> 0, 'an urgent item is never dropped');
      link.Release;
      CheckTrue(q.Flush(WAIT_MS), 'drained');
   finally
      link.Release;
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_WaitWrittenSeesAWrite;
var
   link: TFakeLink;
   q: TRadioSendQueue;
   t: QWord;
begin
   BeginTest('Test_WaitWrittenSeesAWrite');
   link := TFakeLink.Create;
   q := TRadioSendQueue.Create('test', link.Write);
   try
      t := q.Enqueue('TX;', skKeyUp);
      CheckTrue(t <> 0, 'queued');
      CheckTrue(q.WaitWritten(t, WAIT_MS), 'WaitWritten returns once it is on the wire');
      CheckEquals(1, link.Count, 'and it was written');
      CheckTrue(q.WaitWritten(0, 1), 'ticket 0 means nothing was queued: nothing to wait for');
   finally
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_WaitWrittenReleasesAPurgedTicket;
var
   link: TFakeLink;
   q: TRadioSendQueue;
   t: QWord;
begin
   BeginTest('Test_WaitWrittenReleasesAPurgedTicket');
   link := TFakeLink.Create;
   q := MakeHeldQueue(link);
   try
      t := q.Enqueue('TX;', skKeyUp);
      q.Enqueue('RX;', skUnkey);          // purges the key-up
      // the ticket is gone, not written: waiting on it must not run to the timeout
      CheckTrue(q.WaitWritten(t, 1000), 'a purged ticket is released, not waited on for ever');
   finally
      link.Release;
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_WaitWrittenTimesOutOnAHeldWrite;
var
   link: TFakeLink;
   q: TRadioSendQueue;
   t: QWord;
begin
   BeginTest('Test_WaitWrittenTimesOutOnAHeldWrite');
   link := TFakeLink.Create;
   q := MakeHeldQueue(link);
   try
      t := q.Enqueue('TX;', skKeyUp);
      CheckFalse(q.WaitWritten(t, 100), 'behind a blocked write the wait gives up at its timeout');
   finally
      link.Release;
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_FlushDrainsAndTimesOut;
var
   link: TFakeLink;
   q: TRadioSendQueue;
begin
   BeginTest('Test_FlushDrainsAndTimesOut');
   link := TFakeLink.Create;
   q := TRadioSendQueue.Create('test', link.Write);
   try
      CheckTrue(q.Flush(100), 'an idle queue is already flushed');
      q.Enqueue('a');
      q.Enqueue('b');
      CheckTrue(q.Flush(WAIT_MS), 'flush waits for the writes');
      CheckEquals('a,b', link.Joined, 'and they are written');
   finally
      q.Free;
      link.Free;
   end;
   link := TFakeLink.Create;
   q := MakeHeldQueue(link);
   try
      q.Enqueue('a');
      CheckFalse(q.Flush(100), 'a write that never completes makes flush time out, not hang');
   finally
      link.Release;
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_ClearDropsTheBacklog;
var
   link: TFakeLink;
   q: TRadioSendQueue;
begin
   BeginTest('Test_ClearDropsTheBacklog');
   link := TFakeLink.Create;
   q := MakeHeldQueue(link);
   try
      q.Enqueue('old1');
      q.Enqueue('old2', skOther, True);
      CheckEquals(2, q.Clear, 'Clear reports what it discarded');
      q.Enqueue('new');
      link.Release;
      CheckTrue(q.Flush(WAIT_MS), 'drained');
      CheckEquals('HOLD,new', link.Joined, 'the old link''s backlog never reaches the new one');
   finally
      link.Release;
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_PauseIsMeasuredFromTheWrite;
var
   link: TFakeLink;
   q: TRadioSendQueue;
begin
   BeginTest('Test_PauseIsMeasuredFromTheWrite');
   link := TFakeLink.Create;
   q := MakeHeldQueue(link);
   try
      q.Enqueue('ABORT', skAbort, True, '', 200);
      q.Enqueue('KY NEXT;', skCWText);
      Sleep(300);    // a pause counted from the ENQUEUE would already be spent
      link.Release;
      CheckTrue(q.Flush(WAIT_MS), 'drained');
      CheckEquals('HOLD,ABORT,KY NEXT;', link.Joined, 'order');
      Check(link.TickAt(2) - link.TickAt(1) >= 180,
            'the item after the abort waited its 200 ms from the abort''s WRITE: ' +
            IntToStr(link.TickAt(2) - link.TickAt(1)) + ' ms');
   finally
      link.Release;
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_HooksBracketEveryWrite;
var
   link: TFakeLink;
   q: TRadioSendQueue;
begin
   BeginTest('Test_HooksBracketEveryWrite');
   link := TFakeLink.Create;
   link.DelayMs := 80;
   q := TRadioSendQueue.Create('test', link.Write);
   try
      q.BeforeWrite := link.Before;
      q.AfterWriteDelay := link.Delay;
      q.Enqueue('a');
      q.Enqueue('b');
      CheckTrue(q.Flush(WAIT_MS), 'drained');
      CheckEquals(2, link.BeforeCount, 'the before hook ran once per write');
      Check(link.TickAt(1) - link.TickAt(0) >= 70,
            'the after-write delay spaced the two writes: ' +
            IntToStr(link.TickAt(1) - link.TickAt(0)) + ' ms');
   finally
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_AWriteThatRaisesDoesNotKillTheThread;
var
   link: TFakeLink;
   q: TRadioSendQueue;
begin
   BeginTest('Test_AWriteThatRaisesDoesNotKillTheThread');
   link := TFakeLink.Create;
   q := TRadioSendQueue.Create('test', link.Write);
   try
      q.Enqueue('BOOM');
      q.Enqueue('after');
      CheckTrue(q.Flush(WAIT_MS), 'drained');
      CheckEquals('after', link.Joined, 'the command after a failed write still goes out');
   finally
      q.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_StopRefusesNewWorkAndJoins;
var
   link: TFakeLink;
   q: TRadioSendQueue;
begin
   BeginTest('Test_StopRefusesNewWorkAndJoins');
   link := TFakeLink.Create;
   q := TRadioSendQueue.Create('test', link.Write);
   try
      q.Enqueue('a');
      CheckTrue(q.Flush(WAIT_MS), 'drained');
      q.Stop;
      CheckEquals(0, Integer(q.Enqueue('late')), 'nothing is accepted once stopped');
   finally
      q.Free;       // Destroy joins; a hang here is the failure
      link.Free;
   end;
   CheckTrue(True, 'the thread joined');
end;

constructor TQueueProbeRadio.Create(aLink: TFakeLink);
begin
   inherited Create(nil);   // see uTestCWFraming: nil is safe, nothing calls it here
   FLink := aLink;
end;

procedure TQueueProbeRadio.WriteNow(const s: string);
begin
   (* Not inherited: the base writes a port or socket this probe does not have.
      The fake link takes the wire text and may block on HOLD. *)
   FLink.WriteWire(s);
end;

function TQueueProbeRadio.LinkIsOpen: boolean;
begin
   Result := True;
end;

procedure TQueueProbeRadio.ForgetTheLink;
begin
   ResetPerLinkState;
end;

procedure TRadioSendQueueTests.Test_BaseSendToRadioNeverWaitsOnAWrite;
var
   link: TFakeLink;
   r: TQueueProbeRadio;
   started: QWord;
   i: Integer;
begin
   BeginTest('Test_BaseSendToRadioNeverWaitsOnAWrite');
   link := TFakeLink.Create;
   r := TQueueProbeRadio.Create(link);
   try
      r.SendToRadio('HOLD');          // the write blocks, like a dead network radio
      link.WaitUntilHeld;
      started := GetTickCount64;
      for i := 1 to 10 do
         begin
         r.SendToRadio('FA' + IntToStr(i) + ';');
         end;
      r.SendToRadioUrgent('RX;');
      Check(GetTickCount64 - started < 200,
            'eleven sends behind a blocked write took ' + IntToStr(GetTickCount64 - started) + ' ms');
      link.Release;
      CheckTrue(r.FlushSendQueue(WAIT_MS), 'drained');
      CheckEquals('HOLD,RX;,FA1;,FA2;,FA3;,FA4;,FA5;,FA6;,FA7;,FA8;,FA9;,FA10;', link.Joined,
                  'everything went out, the urgent one first');
   finally
      link.Release;
      r.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_BaseStopsPurgeWhatTheyShould;
var
   link: TFakeLink;
   r: TQueueProbeRadio;
begin
   BeginTest('Test_BaseStopsPurgeWhatTheyShould');
   link := TFakeLink.Create;
   r := TQueueProbeRadio.Create(link);
   try
      r.SendToRadio('HOLD');
      link.WaitUntilHeld;
      r.QueueToRadio('KY CQ;', skCWText);
      r.QueueToRadio('TX;', skKeyUp);
      r.SendStopToRadio('KY ABORT;RX;', skAbortUnkey, 0);
      link.Release;
      CheckTrue(r.FlushSendQueue(WAIT_MS), 'drained');
      CheckEquals('HOLD,KY ABORT;RX;', link.Joined,
                  'the combined stop removed the queued text AND the queued key-up');
   finally
      link.Release;
      r.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_BaseResetClearsTheBacklog;
var
   link: TFakeLink;
   r: TQueueProbeRadio;
begin
   BeginTest('Test_BaseResetClearsTheBacklog');
   link := TFakeLink.Create;
   r := TQueueProbeRadio.Create(link);
   try
      r.SendToRadio('HOLD');
      link.WaitUntilHeld;
      r.SendToRadio('stale tune;');
      r.ForgetTheLink;                 // the link is made again
      r.SendToRadio('##CN;');
      link.Release;
      CheckTrue(r.FlushSendQueue(WAIT_MS), 'drained');
      CheckEquals('HOLD,##CN;', link.Joined,
                  'a backlog from the old link does not go out ahead of the new one');
   finally
      link.Release;
      r.Free;
      link.Free;
   end;
end;

procedure TRadioSendQueueTests.Test_BaseFreesWithABacklog;
var
   link: TFakeLink;
   r: TQueueProbeRadio;
begin
   BeginTest('Test_BaseFreesWithABacklog');
   link := TFakeLink.Create;
   r := TQueueProbeRadio.Create(link);
   try
      r.SendToRadio('HOLD');
      link.WaitUntilHeld;
      r.SendToRadio('a');
      r.SendToRadio('b');
      link.Release;       // the blocked write returns, as InterruptLink makes it
   finally
      r.Free;             // joins the sender before anything it uses goes; a hang is the failure
      link.Free;
   end;
   CheckTrue(True, 'the radio was freed with commands still queued');
end;

procedure TRadioSendQueueTests.RunAllTests;
begin
   Test_EnqueueNeverWaitsOnABlockedWrite;
   Test_FifoWithinAPriority;
   Test_UrgentGoesFirst;
   Test_AbortPurgesQueuedCWText;
   Test_UnkeyPurgesAQueuedKeyUp;
   Test_CombinedStopPurgesBoth;
   Test_CoalescePreservesIssueOrder;
   Test_CoalesceNeverTouchesOtherKeys;
   Test_OnlyOrdinaryItemsAreDropped;
   Test_WaitWrittenSeesAWrite;
   Test_WaitWrittenReleasesAPurgedTicket;
   Test_WaitWrittenTimesOutOnAHeldWrite;
   Test_FlushDrainsAndTimesOut;
   Test_ClearDropsTheBacklog;
   Test_PauseIsMeasuredFromTheWrite;
   Test_HooksBracketEveryWrite;
   Test_AWriteThatRaisesDoesNotKillTheThread;
   Test_StopRefusesNewWorkAndJoins;
   Test_BaseSendToRadioNeverWaitsOnAWrite;
   Test_BaseStopsPurgeWhatTheyShould;
   Test_BaseResetClearsTheBacklog;
   Test_BaseFreesWithABacklog;
end;

end.
