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
(* WHICH DIGITAL ENGINE A MESSAGE GOES TO (issue #460, stages 3 and 5).

  DIGITAL ENGINE (Settings.Digital.SelectedEngine, MMTTY | FLDIGI, default MMTTY) is
  the operator's choice.  This unit turns that choice into the engine in
  uDigitalEngine's slot; LogCW asks the slot and never the setting.

  WHERE IT RUNS: uSettingsEffects' token arm calls ApplyDigitalEngineSetting
  whenever Digital.SelectedEngine changes -- the startup load included, because the
  token effects are installed before LoadSettingsForStartup.  A file that
  never names the setting leaves the slot as uMmttyEngine's initialization
  set it: MMTTY, which is the default anyway.

  THE MMTTY ENGINE IS WHATEVER uMmttyEngine INSTALLED.  This unit does not
  reach into uMmttyEngine for its instance: it remembers the engine it finds
  in the slot the first time it displaces it, and puts that one back.

  WHO FREES WHAT.  THE SLOT NEVER OWNS AN ENGINE (uDigitalEngine says so).
  uMmttyEngine owns the MMTTY engine.  THIS UNIT OWNS THE FLDIGI ENGINE it
  makes (it has a worker thread, so it must be freed): it is built from
  Settings.Digital.FldigiHost / FldigiPort when FLDIGI is chosen, and
  ApplyDigitalEngineSetting takes it OUT of the slot before it frees it, on
  every apply -- so choosing FLDIGI again rebuilds it with the current host
  and port.  Freeing joins the worker; a message still in flight is dropped.
  The finalization retires it the same way.

  AN UNKNOWN VALUE IS MMTTY.  The registered vocabulary refuses one by name,
  but a hand-edited tr4w.json bypasses that check. *)
unit uDigitalEngineSelect;

{$I tr4w.inc}

interface

uses
   uDigitalEngine;

type
   (* Builds the fldigi engine.  The default builds a TFldigiEngine on the
     Indy transport; a test assigns one that builds a stub, so no worker
     thread dials a port. *)
   TFldigiEngineMaker = function(const aHost: string; aPort: integer): TDigitalEngine;

var
   FldigiEngineMaker: TFldigiEngineMaker = nil;

(* The engine for aEngineName, given the MMTTY engine.  FLDIGI (any case,
  surrounding blanks ignored) answers the fldigi engine this unit owns, made
  on first use; anything else answers aMmtty. *)
function DigitalEngineFor(const aEngineName: string;
                          aMmtty: TDigitalEngine): TDigitalEngine;

(* Install the engine Settings.Digital.SelectedEngine names. *)
procedure ApplyDigitalEngineSetting;

(* Take the fldigi engine out of the slot (if it is there) and free it.  For
  the finalization and for tests. *)
procedure RetireFldigiEngine;

implementation

uses
   SysUtils,
   uSettingsModel,  (* Settings.Digital, DIGITAL_ENGINE_FLDIGI *)
   uFldigiEngine;

var
   FldigiEngine: TDigitalEngine = nil;
   (* The engine the fldigi engine displaced: uMmttyEngine's.  Not owned. *)
   DisplacedEngine: TDigitalEngine = nil;

function DefaultFldigiEngineMaker(const aHost: string; aPort: integer): TDigitalEngine;
begin
   Result := TFldigiEngine.Create(aHost, aPort, nil, nil);
end;

procedure RetireFldigiEngine;
begin
   if FldigiEngine = nil then
      begin
      Exit;
      end;
   if ActiveDigitalEngine = FldigiEngine then
      begin
      InstallDigitalEngine(nil);
      end;
   FldigiEngine.Free;
   FldigiEngine := nil;
end;

function DigitalEngineFor(const aEngineName: string;
                          aMmtty: TDigitalEngine): TDigitalEngine;
begin
   if UnicodeSameText(Trim(aEngineName), DIGITAL_ENGINE_FLDIGI) then
      begin
      if FldigiEngine = nil then
         begin
         FldigiEngine := FldigiEngineMaker(Settings.Digital.FldigiHost,
                                           Settings.Digital.FldigiPort);
         end;
      Result := FldigiEngine;
      end
   else
      begin
      Result := aMmtty;
      end;
end;

procedure ApplyDigitalEngineSetting;
var
   current: TDigitalEngine;
   mmtty: TDigitalEngine;
begin
   current := ActiveDigitalEngine;
   if (current <> nil) and (current = FldigiEngine) then
      begin
      mmtty := DisplacedEngine;
      end
   else
      begin
      mmtty := current;
      DisplacedEngine := current;
      end;
   (* Out of the slot BEFORE the free: LogCW can be called while Destroy
     joins the worker. *)
   InstallDigitalEngine(mmtty);
   RetireFldigiEngine;
   InstallDigitalEngine(DigitalEngineFor(Settings.Digital.SelectedEngine, mmtty));
end;

initialization
   FldigiEngineMaker := DefaultFldigiEngineMaker;

finalization
   (* The slot is left EMPTY, not given back to DisplacedEngine: unit
     finalization order is not stated, so uMmttyEngine may already have freed
     that one. *)
   RetireFldigiEngine;
   DisplacedEngine := nil;

end.
