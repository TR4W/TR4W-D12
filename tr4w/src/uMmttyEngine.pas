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
(* MMTTY AS A DIGITAL ENGINE (issue #460, stage 1).

  SendText is the body that stood in LogCW.AddStringToBuffer's Digital arm,
  MOVED here unchanged: raise PTT and switch MMTTY to TX when the active radio
  is not transmitting and PTT is enabled, post the text one RXM_CHAR per byte,
  then -- unless Ctrl-A mode holds the transmitter -- ask MMTTY to return to
  receive when the transmission completes.

  THE TWO CALLS OUT OF THIS UNIT ARE HOOKS (MmttyPostHook, MmttyPTTOnHook),
  bound to uMMTTY.PostMmttyMessage and MainUnit.PTTOn in the initialization
  below, so a unit test can record what the engine asks for without an MMTTY
  window or a keyer port.  Assign a hook bare, never with an address-of
  operator: Lint-TypedCodePointers fails the build on that shape.

  The engine installs itself into uDigitalEngine's slot from its
  initialization and is freed by its finalization.  LogCW lists this unit
  only so that initialization runs. *)
unit uMmttyEngine;

{$I tr4w.inc}

interface

uses
   uDigitalEngine;

type
   TMmttyPostProc = procedure(Command: integer; lParam: integer);
   TMmttyPTTOnProc = procedure;

   TMmttyEngine = class(TDigitalEngine)
   public
      procedure SendText(const aText: AnsiString); override;
      procedure Abort; override;
      function IsBusy: boolean; override;
      function Name: string; override;
   end;

var
   MmttyPostHook: TMmttyPostProc = nil;
   MmttyPTTOnHook: TMmttyPTTOnProc = nil;

implementation

uses
   VC,              (* ControlAMode, PTT_OFF *)
   LogRadio,        (* ActiveRadioPtr *)
   uSettingsModel,  (* Settings.Ptt.Enable *)
   uMMTTY,          (* PostMmttyMessage, the RXM_* commands, MMTTY.mmttyTXIsOn *)
   MainUnit;        (* PTTOn, logger *)

var
   MmttyEngineInstance: TMmttyEngine = nil;

procedure TMmttyEngine.SendText(const aText: AnsiString);
var
   i: integer;
begin
   if ActiveRadioPtr.tPTTStatus = PTT_OFF then
      begin
      if Settings.Ptt.Enable then
         begin
         logger.debug('Calling PTTOn from AddStringToBuffer');
         MmttyPTTOnHook;
         MmttyPostHook(RXM_PTT, RXM_PTT_SWITCH_TO_TX);
         end;
      end;

   for i := 1 to Length(aText) do
      begin
      MmttyPostHook(RXM_CHAR, integer(aText[i]));
      end;

   if not ControlAMode then
      begin
      MmttyPostHook(RXM_PTT, RXM_PTT_SWITCH_TO_RX_AFTER_THE_TRANSMISSION_IS_COMPLETED);
      end;
end;

(* Not called by anything yet (stage 1).  The same request the call window's
  Escape posts to MMTTY today (MainUnit). *)
procedure TMmttyEngine.Abort;
begin
   MmttyPostHook(RXM_PTT, RXM_PTT_SWITCH_TO_RX_IMMEDIATELY);
end;

(* Not called by anything yet (stage 1).  MMTTY reports its own PTT state
  (TXM_PTTEVENT), which uMMTTY keeps in mmttyTXIsOn. *)
function TMmttyEngine.IsBusy: boolean;
begin
   Result := MMTTY.mmttyTXIsOn;
end;

function TMmttyEngine.Name: string;
begin
   Result := 'MMTTY';
end;

initialization
   MmttyPostHook := PostMmttyMessage;
   MmttyPTTOnHook := PTTOn;
   MmttyEngineInstance := TMmttyEngine.Create;
   InstallDigitalEngine(MmttyEngineInstance);

finalization
   if ActiveDigitalEngine = MmttyEngineInstance then
      begin
      InstallDigitalEngine(nil);
      end;
   MmttyEngineInstance.Free;
   MmttyEngineInstance := nil;

end.
