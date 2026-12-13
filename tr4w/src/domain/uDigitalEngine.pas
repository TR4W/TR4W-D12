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
(* THE DIGITAL ENGINE SEAM (issue #460, stage 1).

  A program message sent while ActiveMode is Digital is TEXT for a modem
  program, not CW: LogCW.AddStringToBuffer hands it to ActiveDigitalEngine and
  knows nothing more about where it goes.  Today there is ONE engine, MMTTY
  (uMmttyEngine, which installs itself into the slot below from its
  initialization, the way the CW keyer adapters install into theirs).  A later
  stage adds the fldigi engine and selects between them by a setting; that
  selection belongs HERE, in ActiveDigitalEngine, and nowhere else -- no
  consumer branches on which engine it is.

  A LEAF ON PURPOSE.  This unit names no engine, no window, no MainUnit: it is
  under src\domain\ and Lint-DomainPurity holds it there.  The engines live in
  src\ because they need the program (PTT, the MMTTY window message).

  THE TEXT IS AnsiString, NOT string.  The message arrives as a Str160 and
  MMTTY takes one byte per character; under the UnicodeStrings modeswitch a
  plain string would carry a byte of #128 and up through the code page and
  post a different value. *)
unit uDigitalEngine;

{$I ..\tr4w.inc}

interface

type
   TDigitalEngine = class
   public
      (* Send the text.  An engine may queue it; the call does not wait for
        the transmission to end. *)
      procedure SendText(const aText: AnsiString); virtual; abstract;
      (* Withdraw what is still queued and return to receive. *)
      procedure Abort; virtual; abstract;
      (* True while the engine is transmitting what it was given.  An engine
        that cannot tell answers False. *)
      function IsBusy: boolean; virtual; abstract;
      (* A protocol name for the log -- not translated. *)
      function Name: string; virtual; abstract;
   end;

(* The engine a Digital message goes to, or nil when none is installed. *)
function ActiveDigitalEngine: TDigitalEngine;

(* Install aEngine as the active engine and return the one it replaces.  The
  caller keeps ownership of both: the slot never frees an engine.  A test
  installs a recording engine and puts the returned one back in a finally. *)
function InstallDigitalEngine(aEngine: TDigitalEngine): TDigitalEngine;

implementation

var
   DigitalEngineSlot: TDigitalEngine = nil;

function ActiveDigitalEngine: TDigitalEngine;
begin
   Result := DigitalEngineSlot;
end;

function InstallDigitalEngine(aEngine: TDigitalEngine): TDigitalEngine;
begin
   Result := DigitalEngineSlot;
   DigitalEngineSlot := aEngine;
end;

end.
