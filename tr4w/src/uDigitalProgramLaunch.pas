(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.
 This file is part of TR4W  (SRC)
 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 3 of the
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
  the child must inherit no handle -- fldigi is left running when the window
  closes (there is no exit message) and may outlive TR4W, so an inherited
  socket (the DX cluster, a listening TCI or WSJT-X port) would stay open in
  it after TR4W exits. *)
unit uDigitalProgramLaunch;

{$I tr4w.inc}

interface

uses
   uDigitalProgram;

type
   (* Does fldigi's XML-RPC server answer at aHost:aPort?  Replaceable so a
     test dials nothing. *)
   TFldigiAnsweringProbe = function(const aHost: string; aPort: integer): boolean;

var
   FldigiAnsweringProbe: TFldigiAnsweringProbe = nil;

(* Start the digital program for the selected engine, or not; answers what
  it decided (dlStartMmtty / dlStartFldigi are answered even when the start
  itself failed -- that is logged by uPlatformProcess). *)
function LaunchDigitalProgram: TDigitalLaunch;

(* The same, for the values given rather than Settings' -- what
  LaunchDigitalProgram calls, and what a test calls without touching the
  global settings (DIGITAL ENGINE's setter re-selects the live engine). *)
function LaunchDigitalProgramFor(const aPath, aEngine, aHost: string;
                                 aPort: integer): TDigitalLaunch;

(* The real probe: main.get_version with a connect and a reply limit of
  FLDIGI_PROBE_TIMEOUT_MS each.  Anything but a failed link counts as
  answering -- whatever holds the port, a second fldigi could not bind it. *)
function FldigiIsAnswering(const aHost: string; aPort: integer): boolean;

const
   (* ON THE MAIN THREAD, ON PURPOSE AND BOUNDED.  TFldigiXmlRpcClient says
     "never for the main thread" because an ordinary call may wait for
     seconds; this one is a single probe when the operator opens a window,
     and it waits at most twice this. *)
   FLDIGI_PROBE_TIMEOUT_MS = 250;

implementation

uses
   SysUtils,
   Log4D,
   uSettingsModel,    (* Settings.Digital *)
   uFldigiXmlRpc,     (* TFldigiXmlRpcClient *)
   uPlatformProcess;  (* RunWindowsUtility, RunProgramIndependent *)

var
   GLog: TLogLogger = nil;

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
   answering: boolean;
begin
   path := Trim(aPath);
   engine := aEngine;
   host := Trim(aHost);
   port := aPort;

   answering := False;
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
      end;

   Result := DigitalLaunchDecision(path, engine, answering);
   case Result of
      dlNothing:
         begin
         (* As MMTTY did: no path, nothing started, nothing said. *)
         end;
      dlAlreadyRunning:
         begin
         Log.Info('[Digital] fldigi already answers at ' + host + ':' + IntToStr(port)
                  + ' -- not started again');
         end;
      dlStartMmtty:
         begin
         Log.Info('[Digital] starting MMTTY: '
                  + DigitalProgramCommandLine(path, engine, host, port));
         RunWindowsUtility(DigitalProgramCommandLine(path, engine, host, port));
         end;
      dlStartFldigi:
         begin
         Log.Info('[Digital] starting fldigi: "' + path + '" '
                  + DigitalProgramArguments(engine, host, port));
         RunProgramIndependent(path, DigitalProgramArgumentList(engine, host, port));
         end;
   end;
end;

end.
