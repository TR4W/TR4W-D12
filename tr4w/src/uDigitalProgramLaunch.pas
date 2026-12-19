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
(* START THE DIGITAL PROGRAM (issue 460, stage 5) -- the ONE launcher, used by
  the MMTTY window's HandleShow today and by the Digital window later.

  WHAT IT STARTS is Settings.Digital.ProgramPath (DIGITAL PROGRAM PATH, once
  MMTTY ENGINE) with the selected engine's arguments (uDigitalProgram).  An
  empty path starts nothing and says nothing, as the MMTTY window did.

  MMTTY: through RunWindowsUtility with the quoted command line, exactly as
  HandleShow did -- MMTTY is a Windows program and out of process.

  FLDIGI: only when its XML-RPC port does NOT already answer (a short probe,
  see FldigiIsAnswering), and then through RunProgramIndependent with an
  argument list: no quoting is needed, fldigi exists on every platform, and
  the child must inherit no handle. A polite exit message IS sent on every
  normal shutdown path TR4W owns the process for (StopDigitalProgramIfOwned,
  fldigi.terminate, with a force-kill fallback) -- but an abnormal exit
  (a crash, or anything that does not reach that call or this unit's own
  finalization backstop) still leaves fldigi running and able to outlive
  TR4W, so an inherited socket (the DX cluster, a listening TCI or WSJT-X
  port) would stay open in it in that case. *)
unit uDigitalProgramLaunch;

{$I tr4w.inc}

interface

uses
   uDigitalProgram,
   uDigitalWindowRules;   (* TDigitalProgramOwner *)

type
   (* Does fldigi's XML-RPC server answer at aHost:aPort?  Replaceable so a
     test dials nothing. *)
   TFldigiAnsweringProbe = function(const aHost: string; aPort: integer): boolean;

   (* Is another copy of the MMTTY program at aPath running (not started by
     TR4W)?  Replaceable so a test needs no process; aPid is its process id. *)
   TMmttyForeignProbe = function(const aPath: string; out aPid: LongWord): boolean;

var
   FldigiAnsweringProbe: TFldigiAnsweringProbe = nil;
   MmttyForeignProbe: TMmttyForeignProbe = nil;

(* Start the digital program for the selected engine, or not; answers what
  it decided (dlStartMmtty / dlStartFldigi are answered even when the start
  itself failed -- that is logged by uPlatformProcess). *)
function LaunchDigitalProgram: TDigitalLaunch;

(* The same, for the values given rather than Settings' -- what
  LaunchDigitalProgram calls, and what a test calls without touching the
  global settings (DIGITAL ENGINE's setter re-selects the live engine). *)
function LaunchDigitalProgramFor(const aPath, aEngine, aHost: string;
                                 aPort: integer): TDigitalLaunch;

(* The real probe: fldigi.version with a connect and a reply limit of
  FLDIGI_PROBE_TIMEOUT_MS each.  Anything but a failed link counts as
  answering -- whatever holds the port, a second fldigi could not bind it. *)
function FldigiIsAnswering(const aHost: string; aPort: integer): boolean;

(* WHO STARTED THE PROGRAM (NY4I, 2026-12-14: only close the program if TR4W
  started it).  dpoStartedByUs after a start that produced a process;
  dpoFoundRunning when fldigi already answered; dpoNotStarted otherwise.  The
  rule that turns it into a close is uDigitalWindowRules.DigitalShouldCloseProgram. *)
function DigitalProgramOwner: TDigitalProgramOwner;

(* Bring the program down IF TR4W started it; a program found running is left
  alone and the call only logs that.  Politely first (fldigi: fldigi.terminate
  over XML-RPC on a short-lived thread; MMTTY: RXM_EXIT), then, if the process
  is still there DIGITAL_STOP_GRACE_MS later, terminated through
  uPlatformProcess.  The wait is an LCL timer, never a sleep.  aAtExit is
  TR4W's own shutdown: no timer will fire, so the grace is a bounded wait
  there (the one blocking wait in this unit, at process exit only). *)
procedure StopDigitalProgramIfOwned(aAtExit: boolean);

const
   DIGITAL_STOP_GRACE_MS = 3000;
   DIGITAL_STOP_EXIT_WAIT_MS = 3000;

const
   (* ON THE MAIN THREAD, ON PURPOSE AND BOUNDED.  TFldigiXmlRpcClient says
     "never for the main thread" because an ordinary call may wait for
     seconds; this one is a single probe when the operator opens a window,
     and it waits at most twice this. *)
   FLDIGI_PROBE_TIMEOUT_MS = 250;

implementation

uses
   SysUtils, Classes, Process, ExtCtrls,
   Log4D,
   uSettingsModel,    (* Settings.Digital *)
   uFldigiXmlRpc,     (* TFldigiXmlRpcClient *)
   uMMTTY,            (* mmttyPrepareLaunch, mmttyProcessStarted, mmttyReleaseLink *)
   uMmttyLink,        (* MmttyLinkRequestExit *)
   uMmttyProtocol,    (* MmttyHandleArgument, MmttyArgumentsHaveHandle *)
   uPlatformProcess;  (* StartOwnedProgram and the owned-program calls *)

type
   (* fldigi.terminate on its own thread: the XML-RPC client must never run on
     the main thread, and fldigi may drop the connection before it answers. *)
   TFldigiQuitThread = class(TThread)
   private
      FHost: string;
      FPort: integer;
   protected
      procedure Execute; override;
   public
      constructor Create(const aHost: string; aPort: integer);
   end;

   (* The handler object of the stop timer (an LCL timer wants a method). *)
   TStopWatcher = class
      procedure StopTimerTick(Sender: TObject);
   end;

var
   GLog: TLogLogger = nil;
   GOwned: TProcess = nil;
   GOwner: TDigitalProgramOwner = dpoNotStarted;
   GStopTimer: TTimer = nil;
   GWatcher: TStopWatcher = nil;

function Log: TLogLogger;
begin
   if GLog = nil then
      begin
      GLog := TLogLogger.GetLogger('TR4WDebugLog.Digital');
      end;
   Result := GLog;
end;

function FldigiIsAnswering(const aHost: string; aPort: integer): boolean;
var
   client: TFldigiXmlRpcClient;
   answer: TFldigiResult;
begin
   client := TFldigiXmlRpcClient.Create(aHost, aPort);
   answer := TFldigiResult.Create;
   try
      client.ConnectTimeoutMs := FLDIGI_PROBE_TIMEOUT_MS;
      client.ReplyTimeoutMs := FLDIGI_PROBE_TIMEOUT_MS;
      Result := client.GetVersion(answer) <> fcLinkFailed;
   finally
      answer.Free;
      client.Free;
   end;
end;

(* The arguments as one line, for the log. *)
function JoinArguments(const aArgs: TDigitalProgramArgs): string;
var
   i: integer;
begin
   Result := '';
   for i := 0 to High(aArgs) do
      begin
      if i > 0 then
         begin
         Result := Result + ' ';
         end;
      Result := Result + aArgs[i];
      end;
end;

function LaunchDigitalProgram: TDigitalLaunch;
begin
   Result := LaunchDigitalProgramFor(Settings.Digital.ProgramPath,
                                     Settings.Digital.SelectedEngine,
                                     Settings.Digital.FldigiHost,
                                     Settings.Digital.FldigiPort);
end;

function LaunchDigitalProgramFor(const aPath, aEngine, aHost: string;
                                 aPort: integer): TDigitalLaunch;
var
   path, engine, host: string;
   port: integer;
   answering, foreignFound: boolean;
   foreignPid: LongWord;
   args: TDigitalProgramArgs;
   linkWindow: PtrUInt;
begin
   path := Trim(aPath);
   engine := aEngine;
   host := Trim(aHost);
   port := aPort;

   answering := False;
   foreignFound := False;
   foreignPid := 0;
   if (path <> '') and DigitalEngineIsFldigi(engine) then
      begin
      if Assigned(FldigiAnsweringProbe) then
         begin
         answering := FldigiAnsweringProbe(host, port);
         end
      else
         begin
         answering := FldigiIsAnswering(host, port);
         end;
      end
   else if (path <> '') and not OwnedProgramRunning(GOwned) then
      begin
      (* MMTTY has no port to probe: ask the process list for another copy of
        the configured program.  Only when the copy TR4W started is not up (that
        one is handled below), and the list is read only. *)
      if Assigned(MmttyForeignProbe) then
         begin
         foreignFound := MmttyForeignProbe(path, foreignPid);
         end
      else
         begin
         foreignFound := FindRunningProgram(path, 0, foreignPid);
         end;
      end;

   Result := DigitalLaunchDecision(path, engine, answering, foreignFound);
   if (Result in [dlStartMmtty, dlStartFldigi]) and OwnedProgramRunning(GOwned) then
      begin
      (* We started it and it is still up (the window was closed and opened
        again before the stop ran): no second copy. *)
      Log.Info('[Digital] the program TR4W started is still running -- not started again');
      Result := dlAlreadyRunning;
      end;
   case Result of
      dlForeignMmttyRunning:
         begin
         (* Nothing is started, signalled or closed: the program is not ours.
           The operator is told by the caller (the window), once per attempt. *)
         Log.Warn('[Digital] MMTTY is already running (pid ' + IntToStr(foreignPid)
                  + ') and TR4W did not start it -- TR4W cannot connect to it; '
                  + 'close it and open the Digital window again ("' + path + '")');
         end;
      dlNothing:
         begin
         (* As MMTTY did: no path, nothing started, nothing said. *)
         end;
      dlAlreadyRunning:
         begin
         if not OwnedProgramRunning(GOwned) then
            begin
            GOwner := dpoFoundRunning;
            Log.Info('[Digital] fldigi already answers at ' + host + ':' + IntToStr(port)
                     + ' -- not started again; it will be left running when TR4W is done with it');
            end;
         end;
      dlStartMmtty,
      dlStartFldigi:
         begin
         args := DigitalProgramArgumentList(engine, host, port);
         (* THE REAL BINARY, NOT THE PATH THE OPERATOR PICKED -- on macOS that
           path is naturally fldigi's .app BUNDLE (a directory; Browse now
           offers it, see uPlatformProcess.ProgramFileDialogFilter), and
           TProcess cannot exec a directory. Settings.Digital.ProgramPath (and
           `path` above, used for the foreign-copy probe) keeps what the
           operator sees and chose; only the launch itself uses the resolved
           one. Off macOS this is `path` unchanged. *)
         path := ResolveProgramExecutable(path);
         linkWindow := 0;
         if not DigitalEngineIsFldigi(engine) then
            begin
            (* MMTTY, IN THE ORIGINAL'S ORDER: the callsign capture on (what the
              MMTTY window's OnShow did), then OUR WINDOW and the shared memory,
              then the launch with -h<hex window>, so MMTTY posts to the window
              instead of broadcasting.  An argument list that already has a -h
              is left alone. *)
            mmttyInitialize;
            linkWindow := mmttyPrepareLaunch(Settings.Digital.MmttyOwnsPttPort);
            if (linkWindow <> 0) and not MmttyArgumentsHaveHandle(args) then
               begin
               SetLength(args, Length(args) + 1);
               args[High(args)] := MmttyHandleArgument(linkWindow);
               end;
            end;
         Log.Info('[Digital] starting the digital program: "' + path + '" '
                  + JoinArguments(args));
         FreeOwnedProgram(GOwned);
         GOwned := StartOwnedProgram(path, args);
         if GOwned <> nil then
            begin
            GOwner := dpoStartedByUs;
            if linkWindow <> 0 then
               begin
               (* THE 10 SECOND CLOCK STARTS NOW: MMTTY quits itself if it
                 gets no answer, and a TXM_HANDLE we do not answer is a link
                 that failed. *)
               mmttyProcessStarted(LongWord(GOwned.ProcessID));
               end;
            end
         else
            begin
            GOwner := dpoNotStarted;
            if linkWindow <> 0 then
               begin
               (* Nothing is running, so the window and the mapping go. *)
               mmttyReleaseLink(True);
               end;
            end;
         end;
   end;
end;

function DigitalProgramOwner: TDigitalProgramOwner;
begin
   Result := GOwner;
end;

constructor TFldigiQuitThread.Create(const aHost: string; aPort: integer);
begin
   FHost := aHost;
   FPort := aPort;
   FreeOnTerminate := True;
   inherited Create(False);
end;

procedure TFldigiQuitThread.Execute;
var
   client: TFldigiXmlRpcClient;
   answer: TFldigiResult;
begin
   client := TFldigiXmlRpcClient.Create(FHost, FPort);
   answer := TFldigiResult.Create;
   try
      client.ConnectTimeoutMs := 1000;
      client.ReplyTimeoutMs := 1000;
      (* The status is not looked at: fldigi may close the socket as it quits. *)
      client.Terminate(answer);
   finally
      answer.Free;
      client.Free;
   end;
end;

procedure ForgetOwnedProgram;
begin
   (* The link's window and shared memory go with the program -- the mapping
     only once the process HAS exited (a process just terminated may need a
     moment: then the mapping is kept and the next launch reuses it). *)
   mmttyReleaseLink(not OwnedProgramRunning(GOwned));
   FreeOwnedProgram(GOwned);
   GOwner := dpoNotStarted;
end;

procedure TStopWatcher.StopTimerTick(Sender: TObject);
begin
   GStopTimer.Enabled := False;
   if OwnedProgramRunning(GOwned) then
      begin
      Log.Info('[Digital] the program did not quit when asked; terminating it');
      TerminateOwnedProgram(GOwned);
      end
   else
      begin
      Log.Info('[Digital] the program TR4W started has quit');
      end;
   ForgetOwnedProgram;
end;

procedure StopDigitalProgramIfOwned(aAtExit: boolean);
var
   waited: integer;
begin
   if not DigitalShouldCloseProgram(GOwner) then
      begin
      if GOwner = dpoFoundRunning then
         begin
         Log.Info('[Digital] the program was already running when TR4W met it -- left running');
         end;
      Exit;
      end;

   if not OwnedProgramRunning(GOwned) then
      begin
      Log.Info('[Digital] the program TR4W started is no longer running');
      ForgetOwnedProgram;
      Exit;
      end;

   (* Politely first. *)
   if DigitalEngineIsFldigi(Settings.Digital.SelectedEngine) then
      begin
      Log.Info('[Digital] asking fldigi to quit (fldigi.terminate)');
      TFldigiQuitThread.Create(Trim(Settings.Digital.FldigiHost), Settings.Digital.FldigiPort);
      end
   else
      begin
      (* RXM_EXIT through the link, which falls back to MMTTY's thread when
        its window never reached us.  MMTTY in remote mode cannot close
        itself. *)
      Log.Info('[Digital] asking MMTTY to quit (RXM_EXIT)');
      MmttyLinkRequestExit;
      end;

   if aAtExit then
      begin
      waited := 0;
      while OwnedProgramRunning(GOwned) and (waited < DIGITAL_STOP_EXIT_WAIT_MS) do
         begin
         Sleep(100);
         Inc(waited, 100);
         end;
      if OwnedProgramRunning(GOwned) then
         begin
         Log.Info('[Digital] the program did not quit within the exit wait; terminating it');
         TerminateOwnedProgram(GOwned);
         end;
      ForgetOwnedProgram;
      Exit;
      end;

   if GStopTimer = nil then
      begin
      GWatcher := TStopWatcher.Create;
      GStopTimer := TTimer.Create(nil);
      GStopTimer.Enabled := False;
      GStopTimer.OnTimer := GWatcher.StopTimerTick;
      end;
   GStopTimer.Interval := DIGITAL_STOP_GRACE_MS;
   GStopTimer.Enabled := False;
   GStopTimer.Enabled := True;
end;

(* A BACKSTOP FOR THE EXIT PATHS THAT ARE NOT tr4w_ShutDown (NY4I, bench,
  2026-12-18) -- the same reasoning as uLogStore's own finalization section,
  which this one is modelled on.

  ORDINARY Cmd-Q, or "Quit TR4W" from the Application menu, DOES NOT REACH
  ExitProgram on macOS: the LCL's Cocoa delegate implements neither
  applicationShouldTerminate: nor applicationWillTerminate:, so Cocoa's own
  default handling for its own "Quit" menu action just calls exit() --
  OnQueryEndSession (see uMainForm.ArmQueryEndSessionHandler) only fires for
  the DIFFERENT "quit application" Apple Event used by a system-wide
  logout/shutdown or by another program asking TR4W to quit, confirmed by
  its own log line never appearing for a plain Cmd-Q. exit() still runs unit
  finalization (unlike Windows' ExitProcess, which tr4w_ShutDown uses and
  which runs none), so this is where the digital program TR4W started
  actually comes down for that case.

  SAFE TO RUN TWICE: StopDigitalProgramIfOwned's own guards (GOwner,
  OwnedProgramRunning) make a second call, after ExitProgram already ran
  one, a no-op. *)
finalization
   try
      StopDigitalProgramIfOwned(True);
   except
      on E: Exception do
         begin
         (* Finalization order is not ours to choose and a unit this one
           depends on may already be gone. A crash HERE loses the whole
           run for a stop that has usually already happened in
           tr4w_ShutDown. *)
         end;
   end;

end.
