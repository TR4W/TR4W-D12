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
(* MMTTY AS A DIGITAL ENGINE (issue #460, stage 1; remote mode 2026-12-17).

  SendText is the body that stood in LogCW.AddStringToBuffer's Digital arm,
  MOVED here: raise PTT and switch MMTTY to TX when the active radio is not
  transmitting and PTT is enabled, post the text one RXM_CHAR per byte, then --
  unless Ctrl-A mode holds the transmitter -- ask MMTTY to return to receive
  when the transmission completes.

  WHO KEYS THE RADIO is the setting DIGITAL MMTTY OWNS PTT PORT
  (Settings.Digital.MmttyOwnsPttPort).  OFF (the default): TR4W keys its own
  PTT, before the switch to TX and again from MMTTY's TXM_PTTEVENT (so a TX
  button pressed in MMTTY's own panel keys the radio too), and MMTTY is told
  to open no PTT port (uMmttyProtocol.MmttyFillPorts).  ON: MMTTY opens the
  port it was configured with and keys it; TR4W posts RXM_PTT but never calls
  PTTOn or PTTOff for it.  Two programs opening one serial port would give the
  second one "Access is denied", which is why this is one explicit choice.

  THE CALLS OUT OF THIS UNIT ARE HOOKS (MmttyPostHook, MmttyPTTOnHook,
  MmttyPTTOffHook), bound to uMMTTY.PostMmttyMessage and MainUnit.PTTOn /
  PTTOff in the initialization below, so a unit test can record what the
  engine asks for without an MMTTY window or a keyer port.  Assign a hook
  bare, never with an address-of operator: Lint-TypedCodePointers fails the
  build on that shape.

  THE ENGINE-ONLY EXTRAS (profiles, the panel, setup, suspend, TX delay, the
  PTT timer, mark / shift / baud) are DECLARED through
  TDigitalEngine.Capabilities, and every one is a request posted through the
  same hook.  TR4W never asks "is it MMTTY": it asks HasCapability.

  The engine installs itself into uDigitalEngine's slot from its
  initialization and is freed by its finalization.  LogCW lists this unit
  only so that initialization runs. *)
unit uMmttyEngine;

{$I tr4w.inc}

interface

uses
   uDigitalEngine,
   uMmttyProtocol,
   uMmttyLink;

type
   TMmttyPostProc = procedure(Command: integer; lParam: integer);
   TMmttyPTTOnProc = procedure;
   TMmttyPTTOffProc = procedure;

   TMmttyEngine = class(TDigitalEngine)
   private
      (* A message TR4W sent is on the air and its end has not been seen. *)
      FAwaitingDone: boolean;
      (* PTT drops still owed to an Abort, which must end nothing. *)
      FDropsToSwallow: integer;
      FSnapshot: TMmttySnapshot;
      function CanPost: boolean;
      procedure PostValue(aCommand: integer; aValue: LongWord);
   public
      constructor Create;
      destructor Destroy; override;
      procedure SendText(const aText: AnsiString); override;
      procedure Abort; override;
      function IsBusy: boolean; override;
      (* The RX / TX button: RXM_PTT.  False when MMTTY has not told TR4W its
        window handle (MMTTY.mmttyEngine = 0: the handshake has not finished). *)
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
      (* MMTTY'S PTT CHANGED (TXM_PTTEVENT, through MmttyPttChangedHook): key
        or drop TR4W's radio PTT -- unless MMTTY owns the PTT port.  The
        key-down is skipped when the radio is already keyed (SendText did it);
        the drop is always sent, as the arm it replaces did. *)
      procedure PttChanged(aTransmit: boolean);

      function Capabilities: TDigitalEngineCapabilities; override;
      (* RXM_SETMARK, RXM_SETSPACE (mark + shift: TODO(verify) which side MMTTY
        calls space, against its default of 2125 / 2295) and RXM_SETBAUD. *)
      function SetMarkShiftBaud(aMarkHz, aShiftHz: integer; aBaud: double): boolean; override;
      (* RXM_SHOWSETUP with the 'disable the application' argument OFF: the
        setup window is not modal to TR4W. *)
      function ShowSetup: boolean; override;
      function LoadProfile(aSlot: integer): boolean; override;
      function SetPanelBounds(aLeft, aTop, aWidth, aHeight: integer): boolean; override;
      function SetPanelVisible(aVisible: boolean): boolean; override;
      function SetTxDelayMs(aMs: integer): boolean; override;
      function SetSuspended(aSuspended: boolean): boolean; override;
      function SetPttTimerSeconds(aSeconds: integer): boolean; override;
      function LinkStatusText: string; override;
   end;

(* The sentence the Digital window shows about the link, from the facts: ''
  when there is nothing to say.  Pure, so it is tested without a window. *)
function MmttyLinkStatusFor(aState: TMmttyHandshakeState;
                            aShared: TMmttySharedState;
                            aHaveSnapshot, aLostSound, aOverflow: boolean;
                            aTxBuffer: integer): string;

var
   MmttyPostHook: TMmttyPostProc = nil;
   MmttyPTTOnHook: TMmttyPTTOnProc = nil;
   MmttyPTTOffHook: TMmttyPTTOffProc = nil;

implementation

uses
   SysUtils,
   VC,              (* ControlAMode, PTT_OFF *)
   LogRadio,        (* ActiveRadioPtr *)
   uSettingsModel,  (* Settings.Ptt.Enable, Settings.Digital *)
   uAppStrings,     (* SMmtty* -- the link's words *)
   uMMTTY,          (* PostMmttyMessage, MMTTY.mmttyTXIsOn *)
   MainUnit, uAppLogger;        (* PTTOn, PTTOff, logger *)

var
   MmttyEngineInstance: TMmttyEngine = nil;

const
   (* The ranges a request is held to before it is posted: the original gives
     none, so these are only "a plausible RTTY setting" and keep a bad value
     from becoming a 16-bit wrap-around. *)
   MMTTY_MARK_MIN = 100;
   MMTTY_MARK_MAX = 4000;
   MMTTY_SHIFT_MIN = 10;
   MMTTY_SHIFT_MAX = 2000;
   MMTTY_BAUD_MIN = 10.0;
   MMTTY_BAUD_MAX = 300.0;
   MMTTY_TX_DELAY_MAX = 10000;   (* the original: 0 - 10000 ms *)
   MMTTY_PTT_TIMER_MAX = 3600;

constructor TMmttyEngine.Create;
begin
   inherited Create;
   FSnapshot := TMmttySnapshot.Create;
end;

destructor TMmttyEngine.Destroy;
begin
   FSnapshot.Free;
   inherited Destroy;
end;

procedure TMmttyEngine.SendText(const aText: AnsiString);
var
   i: integer;
begin
   if ActiveRadioPtr.tPTTStatus = PTT_OFF then
      begin
      if Settings.Digital.MmttyOwnsPttPort then
         begin
         (* MMTTY keys its own port: TR4W only switches it to TX. *)
         MmttyPostHook(RXM_PTT, RXM_PTT_SWITCH_TO_TX);
         end
      else if Settings.Ptt.Enable then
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

procedure TMmttyEngine.PttChanged(aTransmit: boolean);
begin
   if Settings.Digital.MmttyOwnsPttPort then
      begin
      if aTransmit then
         begin
         logger.Info('[MMTTY] TXM_PTTEVENT: MMTTY is transmitting; PTT left to MMTTY (DIGITAL MMTTY OWNS PTT PORT is on)');
         end
      else
         begin
         logger.Info('[MMTTY] TXM_PTTEVENT: MMTTY is receiving; PTT left to MMTTY (DIGITAL MMTTY OWNS PTT PORT is on)');
         end;
      Exit;
      end;
   if aTransmit then
      begin
      if (ActiveRadioPtr.tPTTStatus = PTT_OFF) and Assigned(MmttyPTTOnHook) then
         begin
         logger.Info('[MMTTY] TXM_PTTEVENT: MMTTY is transmitting; PTT on by TR4W');
         MmttyPTTOnHook;
         end
      else
         begin
         logger.Info('[MMTTY] TXM_PTTEVENT: MMTTY is transmitting; PTT already on, nothing done');
         end;
      end
   else
      begin
      if Assigned(MmttyPTTOffHook) then
         begin
         logger.Info('[MMTTY] TXM_PTTEVENT: MMTTY is receiving; PTT off by TR4W');
         MmttyPTTOffHook;
         end
      else
         begin
         logger.Info('[MMTTY] TXM_PTTEVENT: MMTTY is receiving; no PTT hook, nothing done');
         end;
      end;
end;

(* MMTTY reports its own PTT state (TXM_PTTEVENT), which uMMTTY keeps in
  mmttyTXIsOn.  Asked by Escape (LogCW.StopDigitalMessageOnEscape), the
  chaining test and the end-of-message job's "anything still queued" test in
  Digital (issue #460 stage 6).  True only once MMTTY's window has answered
  the handshake (uMmttyLink): before that no PTT event can arrive. *)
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

function TMmttyEngine.CanPost: boolean;
begin
   Result := (MMTTY.mmttyEngine <> 0) and Assigned(MmttyPostHook);
end;

(* A 32-bit value as the hook's integer: the same bits, so a pair whose upper
  half has the top bit set is not refused by a range check. *)
procedure TMmttyEngine.PostValue(aCommand: integer; aValue: LongWord);
begin
   MmttyPostHook(aCommand, LongInt(aValue));
end;

function TMmttyEngine.Capabilities: TDigitalEngineCapabilities;
begin
   Result := [decMarkShiftBaud, decSetup, decProfiles, decPanel, decSuspend,
              decTxDelay, decPttTimer, decLinkStatus];
end;

function TMmttyEngine.SetMarkShiftBaud(aMarkHz, aShiftHz: integer; aBaud: double): boolean;
begin
   Result := CanPost and
             (aMarkHz >= MMTTY_MARK_MIN) and (aMarkHz <= MMTTY_MARK_MAX) and
             (aShiftHz >= MMTTY_SHIFT_MIN) and (aShiftHz <= MMTTY_SHIFT_MAX) and
             (aBaud >= MMTTY_BAUD_MIN) and (aBaud <= MMTTY_BAUD_MAX);
   if not Result then
      begin
      Exit;
      end;
   MmttyPostHook(RXM_SETMARK, aMarkHz);
   MmttyPostHook(RXM_SETSPACE, aMarkHz + aShiftHz);
   MmttyPostHook(RXM_SETBAUD, MmttyBaudToLParam(aBaud));
end;

function TMmttyEngine.ShowSetup: boolean;
begin
   Result := CanPost;
   if Result then
      begin
      MmttyPostHook(RXM_SHOWSETUP, 0);
      end;
end;

function TMmttyEngine.LoadProfile(aSlot: integer): boolean;
begin
   Result := CanPost and (aSlot >= 0) and (aSlot < MMTTY_PROFILE_SLOTS);
   if Result then
      begin
      PostValue(RXM_PROFILE, MmttyPackProfile(aSlot, MMTTY_PROFILE_RETRIEVE));
      end;
end;

function TMmttyEngine.SetPanelBounds(aLeft, aTop, aWidth, aHeight: integer): boolean;
begin
   Result := CanPost and (aLeft >= 0) and (aTop >= 0) and
             (aWidth > 0) and (aHeight > 0) and
             (aLeft <= $FFFF) and (aTop <= $FFFF) and
             (aWidth <= $FFFF) and (aHeight <= $FFFF);
   if not Result then
      begin
      Exit;
      end;
   PostValue(RXM_WINPOS, MmttyPackPair(aLeft, aTop));       (* lo = X, hi = Y *)
   PostValue(RXM_WIDTH, MmttyPackPair(aWidth, aHeight));    (* lo = width, hi = height *)
end;

function TMmttyEngine.SetPanelVisible(aVisible: boolean): boolean;
begin
   Result := CanPost;
   if Result then
      begin
      MmttyPostHook(RXM_SHOW, Ord(aVisible));
      end;
end;

function TMmttyEngine.SetTxDelayMs(aMs: integer): boolean;
begin
   Result := CanPost and (aMs >= 0) and (aMs <= MMTTY_TX_DELAY_MAX);
   if Result then
      begin
      MmttyPostHook(RXM_SETTXDELAY, aMs);
      end;
end;

function TMmttyEngine.SetSuspended(aSuspended: boolean): boolean;
begin
   Result := CanPost;
   if Result then
      begin
      MmttyPostHook(RXM_SUSPEND, Ord(aSuspended));
      end;
end;

function TMmttyEngine.SetPttTimerSeconds(aSeconds: integer): boolean;
begin
   Result := CanPost and (aSeconds >= 0) and (aSeconds <= MMTTY_PTT_TIMER_MAX);
   if Result then
      begin
      MmttyPostHook(RXM_TIMER, aSeconds);
      end;
end;

function MmttyLinkStatusFor(aState: TMmttyHandshakeState;
                            aShared: TMmttySharedState;
                            aHaveSnapshot, aLostSound, aOverflow: boolean;
                            aTxBuffer: integer): string;

   procedure Add(const aPart: string);
   begin
      if Result <> '' then
         begin
         Result := Result + '  ';
         end;
      Result := Result + aPart;
   end;

begin
   Result := '';
   case aState of
      mhsLaunching:
         begin
         Add(SMmttyLinkWaiting);
         end;
      mhsFailed:
         begin
         Add(SMmttyLinkNoAnswer);
         end;
      mhsConnected:
         begin
         if (aShared = mssForeign) or (aShared = mssFailed) then
            begin
            Add(SMmttyNoSharedData);
            end;
         if aHaveSnapshot then
            begin
            if aLostSound then
               begin
               Add(SMmttySoundLost);
               end;
            if aOverflow then
               begin
               Add(SMmttyInputTooHigh);
               end;
            if aTxBuffer > 0 then
               begin
               Add(Format(SMmttyTxBuffer, [aTxBuffer]));
               end;
            end;
         end;
   end;
end;

function TMmttyEngine.LinkStatusText: string;
var
   have: boolean;
begin
   have := MmttyLinkSnapshot(FSnapshot);
   Result := MmttyLinkStatusFor(MmttyLinkState, MmttyLinkSharedState, have,
                                FSnapshot.LostSound, FSnapshot.Overflow,
                                FSnapshot.TxBufCount);
end;

(* The hook uMMTTY calls on a PTT drop: whichever MMTTY engine exists. *)
procedure MmttyTransmitEnded;
begin
   if MmttyEngineInstance <> nil then
      begin
      MmttyEngineInstance.TransmitEnded;
      end;
end;

(* The hook uMMTTY calls whenever MMTTY's PTT changes. *)
procedure MmttyPttChanged(aTransmit: boolean);
begin
   if MmttyEngineInstance <> nil then
      begin
      MmttyEngineInstance.PttChanged(aTransmit);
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
   MmttyPttChangedHook := MmttyPttChanged;
   MmttyPostHook := PostMmttyMessage;
   MmttyPTTOnHook := PTTOn;
   MmttyPTTOffHook := PTTOff;
   MmttyEngineInstance := TMmttyEngine.Create;
   InstallDigitalEngine(MmttyEngineInstance);

finalization
   MmttyTextHook := nil;
   MmttyTXEndedHook := nil;
   MmttyPttChangedHook := nil;
   if ActiveDigitalEngine = MmttyEngineInstance then
      begin
      InstallDigitalEngine(nil);
      end;
   MmttyEngineInstance.Free;
   MmttyEngineInstance := nil;

end.
