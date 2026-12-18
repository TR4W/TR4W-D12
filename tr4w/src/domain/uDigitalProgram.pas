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
(* THE DIGITAL PROGRAM'S COMMAND LINE, PER ENGINE (issue 460, stage 5).

  PURE: no process, no socket, no LCL.  uDigitalProgramLaunch starts the
  program; this unit only says WHAT to hand it.

  WHY PER ENGINE.  DIGITAL PROGRAM PATH (Settings.Digital.ProgramPath, once
  MMTTY ENGINE) is the program of whichever engine DIGITAL ENGINE selects.
  It used to be started with MMTTY's switches whatever it was, and on the
  bench (2026-12-13) fldigi answered 'fldigi.exe -t -s -u -r' with "error
  while parsing command line" -- fldigi's arg_error for an option it does
  not know (main.cxx parse_args).

  MMTTY: '-t -s -u -r', UNCHANGED from the MMTTY window's launch (the
  meanings as that launch's comment gave them):
     -t  FFT spectrum, waterfall and XY scope
     -s  control menus as well
     -u  control buttons
     -r  control menus in addition to the above

  FLDIGI: '--xmlrpc-server-address <host> --xmlrpc-server-port <port>', so
  fldigi's XML-RPC server listens where the fldigi engine will call it
  (DIGITAL FLDIGI HOST / PORT).  The option names and the SEPARATE-argument
  form are fldigi's own: main.cxx's longopts table (has_arg 1) and its
  --help text ("--xmlrpc-server-address HOSTNAME", "--xmlrpc-server-port
  PORT"); parse_args also accepts '--opt=value', but the separate form is the
  documented one.  Note the address is fldigi's BIND address: a host other
  than this machine makes a local launch pointless, which is the operator's
  configuration, not this unit's to judge.

  ANY ENGINE NAME BUT FLDIGI IS MMTTY, as uDigitalEngineSelect reads it. *)
unit uDigitalProgram;

{$I ..\tr4w.inc}

interface

type
   TDigitalProgramArgs = array of string;

   (* What opening the digital window does about the program. *)
   TDigitalLaunch = (
      dlNothing,          // no path: start nothing, say nothing (as MMTTY did)
      dlAlreadyRunning,   // FLDIGI, and its XML-RPC port already answers
      dlStartMmtty,       // the MMTTY command line, unchanged
      dlStartFldigi,      // fldigi with its XML-RPC address and port
      dlForeignMmttyRunning // MMTTY, already running and not started by TR4W: start nothing
      );

(* The arguments, one element per argv entry -- for RunProgram-style
  launchers, which quote nothing because there is no shell. *)
function DigitalProgramArgumentList(const aEngine, aHost: string;
                                    aPort: integer): TDigitalProgramArgs;

(* The same arguments joined by single spaces, for a log line and for a
  command-line launcher (MMTTY's).  A golden string in uTestDigitalProgram. *)
function DigitalProgramArguments(const aEngine, aHost: string;
                                 aPort: integer): string;

(* The whole command line: the executable QUOTED (a path with a space is one
  argument), then the arguments.  Used for MMTTY, which is started through
  RunWindowsUtility as it always was. *)
function DigitalProgramCommandLine(const aPath, aEngine, aHost: string;
                                   aPort: integer): string;

(* True when aEngine names fldigi (case and blanks ignored). *)
function DigitalEngineIsFldigi(const aEngine: string): boolean;

(* The decision.  aFldigiAnswering is consulted for FLDIGI only: a running
  fldigi is used, never started twice (a second instance could not bind the
  port anyway).  MMTTY is started unless aForeignMmttyRunning: an MMTTY that
  TR4W did not start is already up.  A SECOND COPY IS NOT STARTED, because only
  the copy started with -h<window> can be linked, so the new one would be the
  only one TR4W could talk to while it fought the first for the sound card and
  the FSK serial port.  TR4W cannot link to the first (nothing hands it our
  window), so the caller says so and starts nothing. *)
function DigitalLaunchDecision(const aPath, aEngine: string;
                               aFldigiAnswering,
                               aForeignMmttyRunning: boolean): TDigitalLaunch;

implementation

uses
   SysUtils,
   uSettingsModel;   (* DIGITAL_ENGINE_FLDIGI -- the one spelling *)

function DigitalEngineIsFldigi(const aEngine: string): boolean;
begin
   Result := UnicodeSameText(Trim(aEngine), DIGITAL_ENGINE_FLDIGI);
end;

function DigitalProgramArgumentList(const aEngine, aHost: string;
                                    aPort: integer): TDigitalProgramArgs;
begin
   if DigitalEngineIsFldigi(aEngine) then
      begin
      SetLength(Result, 4);
      Result[0] := '--xmlrpc-server-address';
      Result[1] := Trim(aHost);
      Result[2] := '--xmlrpc-server-port';
      Result[3] := IntToStr(aPort);
      end
   else
      begin
      SetLength(Result, 4);
      Result[0] := '-t';
      Result[1] := '-s';
      Result[2] := '-u';
      Result[3] := '-r';
      end;
end;

function DigitalProgramArguments(const aEngine, aHost: string;
                                 aPort: integer): string;
var
   args: TDigitalProgramArgs;
   i: integer;
begin
   Result := '';
   args := DigitalProgramArgumentList(aEngine, aHost, aPort);
   for i := 0 to High(args) do
      begin
      if i > 0 then
         begin
         Result := Result + ' ';
         end;
      Result := Result + args[i];
      end;
end;

function DigitalProgramCommandLine(const aPath, aEngine, aHost: string;
                                   aPort: integer): string;
begin
   Result := '"' + aPath + '" ' + DigitalProgramArguments(aEngine, aHost, aPort);
end;

function DigitalLaunchDecision(const aPath, aEngine: string;
                               aFldigiAnswering,
                               aForeignMmttyRunning: boolean): TDigitalLaunch;
begin
   if Trim(aPath) = '' then
      begin
      Result := dlNothing;
      end
   else if not DigitalEngineIsFldigi(aEngine) then
      begin
      if aForeignMmttyRunning then
         begin
         Result := dlForeignMmttyRunning;
         end
      else
         begin
         Result := dlStartMmtty;
         end;
      end
   else if aFldigiAnswering then
      begin
      Result := dlAlreadyRunning;
      end
   else
      begin
      Result := dlStartFldigi;
      end;
end;

end.
