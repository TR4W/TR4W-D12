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

(* WHAT THE WSJT-X UDP LISTENER MAY DO ITSELF -- 2026-10-14.

  uWSJTX sets ThreadedEvent, so its read handler runs on Indy's listener thread.
  It used to evaluate CQ decodes, status messages, clears and LOGGED QSOs right
  there: the dupe sheet, ActiveContest, the entry fields and the log store all
  touched from a thread that is not the main one. Each of the four is now a job
  (PostCQDecode and its siblings) that the main thread evaluates
  (EvaluateCQDecode and its siblings). These tests pin that for
  ALL FOUR kinds, named by the letter PendingMessageOrder uses:

    C  CQ decode      S  status      X  clear      L  logged ADIF
    D  a decode from the station being worked (fills the exchange window)

    * A message posted from another thread is QUEUED, not evaluated.
    * The evaluation refuses to run on any thread but the main one.
    * The four kinds share ONE queue and keep arrival order -- a QSO's L and
      the S / C messages around it must not be reordered.
    * A queued message never evaluates after its server has stopped or been
      freed -- EXCEPT a LOGGED one, which Stop evaluates (a logged QSO is never
      dropped; the status, clear and decode messages around it are). The queue
      is drained with ProcessMessages, which pops the detached jobs and finds
      nothing to run; nothing here frees a server with a message queued and
      then drains for the crash.

  WHAT THIS CANNOT SHOW, and says so rather than pretending: that a WSJT-X QSO
  is LOGGED correctly. LogContact needs a booted contest -- the sheet, the log
  store, the entry fields -- and this binary does not boot one. That, and the
  colourisation, need a live WSJT-X session: docs/BENCH_QUEUE.md. *)
unit uTestWSJTXThreading;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TWSJTXThreadingTests = class(TTestCase)
   private
      FSeen: string;       (* the ADIF the seam received, '|' between *)
      procedure Drain;
      procedure RecordADIF(const aAdif: string);
      procedure Test_EveryListenerMessageIsQueuedNotEvaluated;
      procedure Test_EvaluationRefusesAnyThreadButTheMainOne;
      procedure Test_TheKindsShareOneQueueInArrivalOrder;
      procedure Test_AQueuedMessageIsDroppedOnceTheServerIsFreed;
      procedure Test_StopLogsAQueuedQSOInsteadOfDroppingIt;
      procedure Test_TheServerListensOnTheBroadcastPortSetting;
      procedure Test_ASavedPortMovesTheOneListener;
      procedure Test_APortThatCannotBeOpenedIsReported;
   public
      procedure RunAllTests; override;
   end;

(* A TCP port on the loopback that the system says is free. *)
function FreeTcpPort: integer;
(* Two different free UDP ports: both held at once, then let go. *)
procedure TwoFreePorts(out aFirst, aSecond: integer);

implementation

uses
   SysUtils, Classes, Forms,
   IdGlobal, IdSocketHandle, IdStack, IdStackConsts, IdUDPClient, IdUDPServer,
   VC,                     (* mweQuickCommand *)
   uMainForm,              (* MainElement *)
   NetworkMessageUtils,    (* Pack -- WSJT-X's own encoding *)
   uWSJTXState,
   uTestMainFormHarness,   (* EnsureTestMainForm -- the status line *)
   uSettingsModel,   (* Settings.Wsjtx.BroadcastPort *)
   uCrashLog,   (* InstallCrashLog -- records the MAIN THREAD, without which
                  OnMainThread is False everywhere *)
   uWSJTX;

type
   (* Does, from a thread of its own, what the UDP listener does: one Post* per
     letter of the script, in order -- or, with aEvaluate, calls the matching
     Evaluate* directly the way a caller that bypassed the hand-off would. *)
   TListenerThread = class(TThread)
   private
      FServer: TWSJTXServer;
      FScript: string;
      FEvaluate: boolean;
   protected
      procedure Execute; override;
   public
      constructor Create(aServer: TWSJTXServer; const aScript: string;
                         aEvaluate: boolean);
   end;

constructor TListenerThread.Create(aServer: TWSJTXServer;
                                   const aScript: string;
                                   aEvaluate: boolean);
begin
   FServer := aServer;
   FScript := aScript;
   FEvaluate := aEvaluate;
   FreeOnTerminate := False;
   inherited Create(False);
end;

procedure TListenerThread.Execute;
var
   i: integer;
begin
   for i := 1 to Length(FScript) do
      begin
      case FScript[i] of
        'C':
           begin
           if FEvaluate then
              begin
              FServer.EvaluateCQDecode('K1ABC', 'FN42', 'WSJT-X', 14074000);
              end
           else
              begin
              FServer.PostCQDecode('K1ABC', 'FN42', 'WSJT-X', 14074000);
              end;
           end;

        'S':
           begin
           if FEvaluate then
              begin
              FServer.EvaluateStatus(14074000, 'K1ABC', 'FN42', True);
              end
           else
              begin
              FServer.PostStatus(14074000, 'K1ABC', 'FN42', True);
              end;
           end;

        'X':
           begin
           if FEvaluate then
              begin
              FServer.EvaluateClear;
              end
           else
              begin
              FServer.PostClear;
              end;
           end;

        'L':
           begin
           if FEvaluate then
              begin
              FServer.EvaluateLoggedADIF('<call:5>K1ABC<eor>');
              end
           else
              begin
              FServer.PostLoggedADIF('<call:5>K1ABC<eor>');
              end;
           end;

        (* A decode from the station WSJT-X is working, addressed to somebody:
          the kind that fills the exchange window. *)
        'D':
           begin
           if FEvaluate then
              begin
              FServer.EvaluateDecode('K1ABC', 'NY4I K1ABC -15');
              end
           else
              begin
              FServer.PostDecode('K1ABC', 'NY4I K1ABC -15');
              end;
           end;

        (* A second, different logged record, so order among LOGGED is visible. *)
        'M':
           begin
           FServer.PostLoggedADIF('<call:5>K2XYZ<eor>');
           end;
      end;
      end;
end;

procedure RunListener(aServer: TWSJTXServer; const aScript: string;
                      aEvaluate: boolean);
var
   th: TListenerThread;
begin
   th := TListenerThread.Create(aServer, aScript, aEvaluate);
   try
      th.WaitFor;
   finally
      th.Free;
   end;
end;

procedure TWSJTXThreadingTests.RecordADIF(const aAdif: string);
begin
   if FSeen <> '' then
      begin
      FSeen := FSeen + '|';
      end;
   FSeen := FSeen + aAdif;
end;

procedure TWSJTXThreadingTests.Drain;
begin
   if Application <> nil then
      begin
      Application.ProcessMessages;
      end;
end;

procedure TWSJTXThreadingTests.Test_EveryListenerMessageIsQueuedNotEvaluated;
const
   KINDS = 'CSXLD';
var
   server: TWSJTXServer;
   k: integer;
begin
   InstallCrashLog;
   FSeen := '';
   for k := 1 to Length(KINDS) do
      begin
      server := TWSJTXServer.Create;
      server.LoggedADIFHook := RecordADIF;
      try
         RunListener(server, KINDS[k], False);

         CheckEquals(1, PendingMessageCount,
                     KINDS[k] + ': the message is waiting for the main thread');
         CheckEquals(string(KINDS[k]), PendingMessageOrder,
                     KINDS[k] + ': and it is the kind that was posted');
         CheckEquals(0, server.MessagesEvaluated,
                     KINDS[k] + ': the listener thread did NOT evaluate it -- '
                     + 'the sheet, ActiveContest, the entry fields and the log '
                     + 'store are the main thread''s');

         server.Stop;
         Drain;
         CheckEquals(0, PendingMessageCount,
                     KINDS[k] + ': the queue is empty again');
         if KINDS[k] = 'L' then
            begin
            CheckEquals(1, server.MessagesEvaluated,
                        'L: Stop LOGS a queued QSO rather than dropping it');
            end
         else
            begin
            CheckEquals(0, server.MessagesEvaluated,
                        KINDS[k] + ': Stop drops a transient message unevaluated');
            end;
      finally
         server.Free;
      end;
      end;
end;

procedure TWSJTXThreadingTests.Test_EvaluationRefusesAnyThreadButTheMainOne;
const
   KINDS = 'CSXLD';
var
   server: TWSJTXServer;
   k: integer;
begin
   InstallCrashLog;
   server := TWSJTXServer.Create;
   try
      for k := 1 to Length(KINDS) do
         begin
         RunListener(server, KINDS[k], True);
         CheckEquals(0, server.MessagesEvaluated,
                     KINDS[k] + ': Evaluate* refuses to run off the main '
                     + 'thread -- EvaluateLoggedADIF is the one that logs a QSO');
         end;
   finally
      server.Free;
   end;
end;

procedure TWSJTXThreadingTests.Test_TheKindsShareOneQueueInArrivalOrder;
var
   server: TWSJTXServer;
begin
   InstallCrashLog;
   FSeen := '';
   server := TWSJTXServer.Create;
   (* THE HOOK, AS IN EVERY OTHER TEST HERE: Stop below evaluates the queued
     logged record, and without it that record went down the REAL inbound path
     into LogContact -- against whatever log the process has, which in this
     binary is no log name at all, so ".db" in the working directory. It was
     harmless only while ParametersOkay refused a record with no exchange;
     since 2026-11-25 an inbound record's fields are the QSO and a bare call
     is logged (with a notice), so this test wrote a QSO and stood the log
     store down for every suite after it. *)
   server.LoggedADIFHook := RecordADIF;
   try
      (* A status, the QSO's logged message, WSJT-X's clear, a decode, and the
        next QSO's status. *)
      RunListener(server, 'SDLXCS', False);

      CheckEquals('SDLXCS', PendingMessageOrder,
                  'one FIFO for all five kinds: nothing is reordered, and the '
                  + 'logged message sits between the messages around it');
      CheckEquals(0, server.MessagesEvaluated,
                  'none evaluated off the main thread');

      server.Stop;
      Drain;
      CheckEquals('', PendingMessageOrder, 'and the queue empties');
   finally
      server.Free;
   end;
end;

procedure TWSJTXThreadingTests.Test_AQueuedMessageIsDroppedOnceTheServerIsFreed;
var
   server: TWSJTXServer;
begin
   InstallCrashLog;
   FSeen := '';
   server := TWSJTXServer.Create;
   server.LoggedADIFHook := RecordADIF;
   try
      RunListener(server, 'CSXL', False);
      CheckEquals(4, PendingMessageCount, 'queued');

      (* Destroy stops the server, which detaches every job. The server is then
        gone and the queue is drained: the jobs are popped and DROPPED, not run
        against freed memory. *)
      server.Free;
      server := nil;
      Drain;

      CheckEquals(0, PendingMessageCount,
                  'the orphaned messages were popped and discarded');
      CheckEquals('<call:5>K1ABC<eor>', FSeen,
                  'and the logged one was LOGGED by the destructor''s Stop');
   finally
      server.Free;
   end;
end;

procedure TWSJTXThreadingTests.Test_StopLogsAQueuedQSOInsteadOfDroppingIt;
var
   server: TWSJTXServer;
begin
   InstallCrashLog;
   FSeen := '';
   server := TWSJTXServer.Create;
   server.LoggedADIFHook := RecordADIF;
   try
      (* status, QSO 1, clear, QSO 2, decode -- two LOGGED among transient ones *)
      RunListener(server, 'SLXMC', False);
      CheckEquals('SLXLC', PendingMessageOrder, 'queued in arrival order');
      CheckEquals(0, server.MessagesEvaluated, 'nothing evaluated off the main thread');

      server.Stop;

      CheckEquals(2, server.MessagesEvaluated,
                  'Stop evaluated both LOGGED jobs and nothing else: the '
                  + 'status, clear and decode are transient and were dropped');
      CheckEquals('<call:5>K2XYZ<eor>', Copy(FSeen, Pos('|', FSeen) + 1, MaxInt),
                  'the second QSO was logged second');
      CheckEquals('<call:5>K1ABC<eor>', Copy(FSeen, 1, Pos('|', FSeen) - 1),
                  'FIFO: the first QSO was logged first');

      Drain;
      CheckEquals(0, PendingMessageCount, 'the rest was detached and dropped');
      CheckEquals(2, server.MessagesEvaluated, 'and the drain evaluated nothing more');
   finally
      server.Free;
   end;
end;

procedure TWSJTXThreadingTests.RunAllTests;
begin
   if Application <> nil then
      begin
      Application.Initialize;
      end;

   Test_EveryListenerMessageIsQueuedNotEvaluated;
   Test_EvaluationRefusesAnyThreadButTheMainOne;
   Test_TheKindsShareOneQueueInArrivalOrder;
   Test_AQueuedMessageIsDroppedOnceTheServerIsFreed;
   Test_StopLogsAQueuedQSOInsteadOfDroppingIt;
   Test_TheServerListensOnTheBroadcastPortSetting;
   Test_ASavedPortMovesTheOneListener;
   Test_APortThatCannotBeOpenedIsReported;
end;

(* WSJT-X BROADCAST PORT was saved and never read: the server always bound
  2237 whatever the operator had set. *)
procedure TWSJTXThreadingTests.Test_TheServerListensOnTheBroadcastPortSetting;
var
   server: TWSJTXServer;
   saved: integer;
begin
   BeginTest('the server is created on the WSJT-X BROADCAST PORT setting');
   InstallCrashLog;
   saved := Settings.Wsjtx.BroadcastPort;
   try
      Settings.Wsjtx.BroadcastPort := 2345;
      server := TWSJTXServer.Create;
      try
         CheckEquals(2345, server.UDPPort, 'the configured port, not 2237');
      finally
         server.Free;
      end;
   finally
      Settings.Wsjtx.BroadcastPort := saved;
   end;
end;

(* ------------------------------------------------------------ issue 487 ---

  THE RUNNING SERVER TAKES THE SAVED SETTINGS. Every socket below is on the
  loopback and on a port the system handed out; never 2237, which the
  operator's own programs may be using. *)

const
   LOOPBACK = '127.0.0.1';

type
   (* A UDP port nobody else can open while this object lives. aPort 0 asks the
     system for a free one. Held is False when somebody has it already -- which
     is how a test asks whether a port is being listened on. *)
   THeldPort = class
   private
      FOwner: TIdUDPServer;   (* never opened; it keeps Indy's stack loaded *)
      FHandles: TIdSocketHandles;
      FHandle: TIdSocketHandle;
   public
      Port: integer;
      Held: boolean;
      constructor Create(aPort: integer; aStream: boolean = False);
      destructor Destroy; override;
   end;

constructor THeldPort.Create(aPort: integer; aStream: boolean);
begin
   inherited Create;
   FOwner := TIdUDPServer.Create(nil);
   FHandles := TIdSocketHandles.Create(FOwner);
   FHandle := FHandles.Add;
   try
      if aStream then
         begin
         FHandle.AllocateSocket(Id_SOCK_STREAM);
         end
      else
         begin
         FHandle.AllocateSocket(Id_SOCK_DGRAM);
         end;
      {$IFDEF WINDOWS}
      (* SO_EXCLUSIVEADDRUSE (not SO_REUSEADDR). Without it Windows lets the
        server's SO_REUSEADDR socket share this port. *)
      FHandle.SetSockOpt(Id_SOL_SOCKET, not Id_SO_REUSEADDR, 1);
      {$ENDIF}
      GStack.Bind(FHandle.Handle, LOOPBACK, aPort, Id_IPv4);
      FHandle.UpdateBindingLocal;
      Port := FHandle.Port;
      Held := True;
   except
      on E: Exception do
         begin
         Held := False;
         end;
   end;
end;

destructor THeldPort.Destroy;
begin
   if FHandle.HandleAllocated then
      begin
      FHandle.CloseSocket;
      end;
   FHandles.Free;
   FOwner.Free;
   inherited Destroy;
end;

function PortIsFree(aPort: integer): boolean;
var
   probe: THeldPort;
begin
   probe := THeldPort.Create(aPort);
   try
      Result := probe.Held;
   finally
      probe.Free;
   end;
end;

function FreeTcpPort: integer;
var
   held: THeldPort;
begin
   held := THeldPort.Create(0, True);
   try
      Result := held.Port;
   finally
      held.Free;
   end;
end;

procedure TwoFreePorts(out aFirst, aSecond: integer);
var
   a, b: THeldPort;
begin
   a := THeldPort.Create(0);
   b := THeldPort.Create(0);
   try
      aFirst := a.Port;
      aSecond := b.Port;
   finally
      a.Free;
      b.Free;
   end;
end;

(* What WSJT-X sends every few seconds, to aPort. True when the server heard
  it: the link state is what the main window's box shows. *)
function HeartbeatIsHeard(aPort: integer): boolean;
var
   client: TIdUDPClient;
   data: TIdBytes;
   magic, schema, kind: LongInt;
   waited: integer;
begin
   WSJTXState.Connected := False;
   SetLength(data, 0);
   magic := LongInt($ADBCCBDA);
   schema := 2;
   kind := WSJTX_MESSAGETYPE_HEARTBEATV;
   Pack(data, magic);
   Pack(data, schema);
   Pack(data, kind);
   Pack(data, string('WSJT-X'));
   client := TIdUDPClient.Create(nil);
   try
      client.SendBuffer(LOOPBACK, aPort, data);
      waited := 0;
      while (not WSJTXState.Connected) and (waited < 3000) do
         begin
         Sleep(20);
         Inc(waited, 20);
         end;
      Result := WSJTXState.Connected;
   finally
      client.Free;
   end;
end;

type
   TSavedWsjtx = record
      Enabled: boolean;
      Highlights: boolean;
      Port: integer;
      Group: string;
   end;

function SaveWsjtx: TSavedWsjtx;
begin
   Result.Enabled := Settings.Wsjtx.Enabled;
   Result.Highlights := Settings.Wsjtx.SendHighlights;
   Result.Port := Settings.Wsjtx.BroadcastPort;
   Result.Group := Settings.Wsjtx.MulticastGroup;
end;

procedure RestoreWsjtx(const aSaved: TSavedWsjtx);
begin
   Settings.Wsjtx.Enabled := aSaved.Enabled;
   Settings.Wsjtx.SendHighlights := aSaved.Highlights;
   Settings.Wsjtx.BroadcastPort := aSaved.Port;
   Settings.Wsjtx.MulticastGroup := aSaved.Group;
end;

procedure TWSJTXThreadingTests.Test_ASavedPortMovesTheOneListener;
var
   server: TWSJTXServer;
   saved: TSavedWsjtx;
   first, second: integer;
begin
   BeginTest('a saved WSJT-X port moves the one listener to it (issue 487)');
   InstallCrashLog;
   FSeen := '';
   saved := SaveWsjtx;
   TwoFreePorts(first, second);
   server := nil;
   try
      Settings.Wsjtx.Enabled := False;
      Settings.Wsjtx.SendHighlights := False;
      Settings.Wsjtx.MulticastGroup := '';
      Settings.Wsjtx.BroadcastPort := first;
      server := TWSJTXServer.Create;
      server.ListenAddress := LOOPBACK;
      server.LoggedADIFHook := RecordADIF;

      server.ApplySettings;
      CheckFalse(server.Running, 'off: nothing listens');
      CheckTrue(PortIsFree(first), 'and the port is free');

      Settings.Wsjtx.Enabled := True;
      server.ApplySettings;
      CheckTrue(HeartbeatIsHeard(first), 'turned on: WSJT-X is heard, with no restart');
      CheckFalse(PortIsFree(first), 'and the port is taken');

      server.ApplySettings;
      CheckTrue(WSJTXState.Connected, 'a Save that changes nothing leaves the link alone');

      (* A QSO logged just before the Save must survive it. *)
      RunListener(server, 'L', False);
      Settings.Wsjtx.BroadcastPort := second;
      server.ApplySettings;
      CheckEquals('L', PendingMessageOrder, 'a QSO waiting to be logged is still waiting');
      CheckFalse(WSJTXState.Connected, 'the link to the old port is not claimed');
      CheckTrue(PortIsFree(first), 'the old port was let go: there is one listener');
      CheckTrue(HeartbeatIsHeard(second), 'and WSJT-X is heard on the new one');

      Settings.Wsjtx.Enabled := False;
      server.ApplySettings;
      CheckFalse(server.Running, 'turned off: it stops');
      CheckTrue(PortIsFree(second), 'the port is free');
      CheckEquals('<call:5>K1ABC<eor>', FSeen, 'and the waiting QSO was logged');
      Drain;
   finally
      server.Free;
      RestoreWsjtx(saved);
   end;
end;

procedure TWSJTXThreadingTests.Test_APortThatCannotBeOpenedIsReported;
var
   server: TWSJTXServer;
   saved: TSavedWsjtx;
   first, second: integer;
   taken: THeldPort;
begin
   BeginTest('a WSJT-X port that cannot be opened is reported, and the next one works (issue 487)');
   saved := SaveWsjtx;
   TwoFreePorts(first, second);
   server := nil;
   taken := nil;
   try
      EnsureTestMainForm;
      Settings.Wsjtx.Enabled := True;
      Settings.Wsjtx.MulticastGroup := '';
      Settings.Wsjtx.BroadcastPort := first;
      server := TWSJTXServer.Create;
      server.ListenAddress := LOOPBACK;
      server.ApplySettings;
      CheckTrue(server.Running, 'listening');

      taken := THeldPort.Create(0);
      Settings.Wsjtx.BroadcastPort := taken.Port;
      server.ApplySettings;
      CheckFalse(server.Running, 'another program has the port: nothing listens');
      CheckTrue(Pos(IntToStr(taken.Port), string(MainElement(mweQuickCommand).Caption)) > 0,
                'the status line names the port: "'
                + string(MainElement(mweQuickCommand).Caption) + '"');
      CheckTrue(PortIsFree(first), 'and the old port is not kept behind the operator''s back');

      Settings.Wsjtx.BroadcastPort := second;
      server.ApplySettings;
      CheckTrue(HeartbeatIsHeard(second), 'a port that can be opened works at the next Save');
   finally
      server.Free;
      taken.Free;
      ReleaseTestMainForm;
      RestoreWsjtx(saved);
   end;
end;

end.
