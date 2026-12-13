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
(* WHICH DIGITAL ENGINE A MESSAGE GOES TO (issue #460, stage 3).

  DIGITAL ENGINE (Settings.Digital.Engine, MMTTY | FLDIGI, default MMTTY) is
  the operator's choice.  This unit turns that choice into the engine in
  uDigitalEngine's slot; LogCW asks the slot and never the setting.

  WHERE IT RUNS: uSettingsEffects' token arm calls ApplyDigitalEngineSetting
  whenever Digital.Engine changes -- the startup load included, because the
  token effects are installed before LoadSettingsForStartup.  A file that
  never names the setting leaves the slot as uMmttyEngine's initialization
  set it: MMTTY, which is the default anyway.

  THE MMTTY ENGINE IS WHATEVER uMmttyEngine INSTALLED.  This unit does not
  reach into uMmttyEngine for its instance: it remembers the engine it finds
  in the slot the first time it displaces it, and puts that one back.

  FLDIGI IS NOT BUILT YET (stage 4 writes the XML-RPC client).  Until it is,
  FLDIGI selects TFldigiPlaceholderEngine: it says so ONCE in the log at Warn
  and hands every call to the MMTTY engine, so choosing FLDIGI today costs the
  operator nothing and crashes nothing.  When the real engine lands, it
  replaces the placeholder in DigitalEngineFor and the placeholder goes.

  AN UNKNOWN VALUE IS MMTTY.  The registered vocabulary refuses one by name,
  but a hand-edited tr4w.json bypasses that check. *)
unit uDigitalEngineSelect;

{$I tr4w.inc}

interface

uses
   uDigitalEngine;

type
   TFldigiPlaceholderEngine = class(TDigitalEngine)
   private
      FFallback: TDigitalEngine;
      procedure WarnOnce;
   public
      procedure SendText(const aText: AnsiString); override;
      procedure Abort; override;
      function IsBusy: boolean; override;
      function Name: string; override;
      (* The engine every call is handed to: MMTTY's.  Not owned. *)
      property Fallback: TDigitalEngine read FFallback write FFallback;
   end;

(* PURE: the engine for aEngineName, given the MMTTY engine.  FLDIGI (any
  case, surrounding blanks ignored) answers the placeholder, with aMmtty as
  its fallback; anything else answers aMmtty. *)
function DigitalEngineFor(const aEngineName: string;
                          aMmtty: TDigitalEngine): TDigitalEngine;

(* Install the engine Settings.Digital.Engine names. *)
procedure ApplyDigitalEngineSetting;

(* For tests: the placeholder warns again. *)
procedure ForgetFldigiPlaceholderWarning;

implementation

uses
   SysUtils,
   uSettingsModel,  (* Settings.Digital.Engine, DIGITAL_ENGINE_FLDIGI *)
   MainUnit;        (* logger *)

var
   FldigiPlaceholder: TFldigiPlaceholderEngine = nil;
   FldigiPlaceholderWarned: boolean = False;
   (* The engine the placeholder displaced: uMmttyEngine's.  Not owned. *)
   DisplacedEngine: TDigitalEngine = nil;

procedure TFldigiPlaceholderEngine.WarnOnce;
begin
   if FldigiPlaceholderWarned then
      begin
      Exit;
      end;
   FldigiPlaceholderWarned := True;
   if logger <> nil then
      begin
      logger.Warn('[DigitalEngine] fldigi engine not built yet; DIGITAL ENGINE = FLDIGI '
                  + 'sends through MMTTY until it is (issue 460)');
      end;
end;

procedure TFldigiPlaceholderEngine.SendText(const aText: AnsiString);
begin
   WarnOnce;
   if FFallback <> nil then
      begin
      FFallback.SendText(aText);
      end;
end;

procedure TFldigiPlaceholderEngine.Abort;
begin
   WarnOnce;
   if FFallback <> nil then
      begin
      FFallback.Abort;
      end;
end;

function TFldigiPlaceholderEngine.IsBusy: boolean;
begin
   Result := False;
   if FFallback <> nil then
      begin
      Result := FFallback.IsBusy;
      end;
end;

function TFldigiPlaceholderEngine.Name: string;
begin
   Result := 'FLDIGI (placeholder, sending through MMTTY)';
end;

function DigitalEngineFor(const aEngineName: string;
                          aMmtty: TDigitalEngine): TDigitalEngine;
begin
   if UnicodeSameText(Trim(aEngineName), DIGITAL_ENGINE_FLDIGI) then
      begin
      if FldigiPlaceholder = nil then
         begin
         FldigiPlaceholder := TFldigiPlaceholderEngine.Create;
         end;
      FldigiPlaceholder.Fallback := aMmtty;
      Result := FldigiPlaceholder;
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
   if (current <> nil) and (current = FldigiPlaceholder) then
      begin
      mmtty := DisplacedEngine;
      end
   else
      begin
      mmtty := current;
      DisplacedEngine := current;
      end;
   InstallDigitalEngine(DigitalEngineFor(Settings.Digital.Engine, mmtty));
end;

procedure ForgetFldigiPlaceholderWarning;
begin
   FldigiPlaceholderWarned := False;
end;

initialization

finalization
   (* Take the placeholder out of the slot before it is freed.  The slot is
     left EMPTY, not given back to DisplacedEngine: unit finalization order
     is not stated, so uMmttyEngine may already have freed that one. *)
   if (FldigiPlaceholder <> nil) and (ActiveDigitalEngine = FldigiPlaceholder) then
      begin
      InstallDigitalEngine(nil);
      end;
   FldigiPlaceholder.Free;
   FldigiPlaceholder := nil;
   DisplacedEngine := nil;

end.
