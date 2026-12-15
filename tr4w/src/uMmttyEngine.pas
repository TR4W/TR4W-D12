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
   private
      (* A message TR4W sent is on the air and its end has not been seen. *)
      FAwaitingDone: boolean;
      (* PTT drops still owed to an Abort, which must end nothing. *)
      FDropsToSwallow: integer;
   public
      procedure SendText(const aText: AnsiString); override;
      procedure Abort; override;
      function IsBusy: boolean; override;
      (* The RX / TX button: RXM_PTT.  False when MMTTY has not told TR4W its
        window handle (MMTTY.mmttyEngine = 0, which is every case off Windows and
        today every case on it: see IsBusy's note). *)
      function RequestTransmit(aTransmit: boolean): boolean; override;
      function IsLinked: boolean; override;
      function Name: string; override;
      (* MMTTY HAS NO COMPLETION CALLBACK; ITS PTT DROP IS THE END (issue
        #460 stage 6).  uMMTTY calls this (through MmttyTXEndedHook) when
        TXM_PTTEVENT reports receive.  It fires OnMessageDone(True) once when
        the drop ends a message SendText started, and nothing for a drop an
        Abort caused or a transmission TR4W did not start.

        THE ABORT RACE: Abort asks MMTTY to drop at once, but the drop arrives
        later, possibly after the NEXT message's SendText.  So an Abort while
        MMTTY is transmitting owes one drop to swallow, and SendText never
        clears that debt -- otherwise the abort's late drop would end the new
        message before it went out. *)
      procedure TransmitEnded;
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

   FAwaitingDone := True;
end;

(* Escape in Digital (LogCW.StopDigitalMessageOnEscape) -- the same request
  the call window's Escape posted to MMTTY before stage 6.  An aborted message
  ends nothing: see TransmitEnded. *)
procedure TMmttyEngine.Abort;
begin
   MmttyPostHook(RXM_PTT, RXM_PTT_SWITCH_TO_RX_IMMEDIATELY);
   if FAwaitingDone and MMTTY.mmttyTXIsOn then
      begin
      Inc(FDropsToSwallow);
      end;
   FAwaitingDone := False;
end;

procedure TMmttyEngine.TransmitEnded;
begin
   if FDropsToSwallow > 0 then
      begin
      Dec(FDropsToSwallow);
      Exit;
      end;
   if not FAwaitingDone then
      begin
      Exit;
      end;
   FAwaitingDone := False;
   if Assigned(OnMessageDone) then
      begin
      OnMessageDone(True);
      end;
end;

(* MMTTY reports its own PTT state (TXM_PTTEVENT), which uMMTTY keeps in
  mmttyTXIsOn.  Asked by Escape (LogCW.StopDigitalMessageOnEscape), the
  chaining test and the end-of-message job's "anything still queued" test in
  Digital (issue #460 stage 6).  NOTE: nothing in this tree dispatches MMTTY's
  window message to uMMTTY.mmttyProcessMessage today, so mmttyTXIsOn never
  becomes True and TransmitEnded is never called at run time. *)
function TMmttyEngine.IsBusy: boolean;
begin
   Result := MMTTY.mmttyTXIsOn;
end;

function TMmttyEngine.IsLinked: boolean;
begin
   Result := MMTTY.mmttyEngine <> 0;
end;

function TMmttyEngine.RequestTransmit(aTransmit: boolean): boolean;
begin
   Result := (MMTTY.mmttyEngine <> 0) and Assigned(MmttyPostHook);
   if not Result then
      begin
      Exit;
      end;
   if aTransmit then
      begin
      MmttyPostHook(RXM_PTT, RXM_PTT_SWITCH_TO_TX);
      end
   else
      begin
      MmttyPostHook(RXM_PTT, RXM_PTT_SWITCH_TO_RX_IMMEDIATELY);
      end;
end;

function TMmttyEngine.Name: string;
begin
   Result := 'MMTTY';
end;

(* The hook uMMTTY calls on a PTT drop: whichever MMTTY engine exists. *)
procedure MmttyTransmitEnded;
begin
   if MmttyEngineInstance <> nil then
      begin
      MmttyEngineInstance.TransmitEnded;
      end;
end;

(* The hook uMMTTY calls for each character MMTTY decoded or sent: hand it to
  the engine's text handler (the Digital window), which replaced the MMTTY
  window's RichEdit pane. *)
procedure MmttyTextReceived(aChar: AnsiChar; aIsTx: boolean);
begin
   if (MmttyEngineInstance <> nil) and Assigned(MmttyEngineInstance.OnTextReceived) then
      begin
      MmttyEngineInstance.OnTextReceived(AnsiString(aChar), aIsTx);
      end;
end;

initialization
   MmttyTextHook := MmttyTextReceived;
   MmttyTXEndedHook := MmttyTransmitEnded;
   MmttyPostHook := PostMmttyMessage;
   MmttyPTTOnHook := PTTOn;
   MmttyEngineInstance := TMmttyEngine.Create;
   InstallDigitalEngine(MmttyEngineInstance);

finalization
   MmttyTextHook := nil;
   MmttyTXEndedHook := nil;
   if ActiveDigitalEngine = MmttyEngineInstance then
      begin
      InstallDigitalEngine(nil);
      end;
   MmttyEngineInstance.Free;
   MmttyEngineInstance := nil;

end.
