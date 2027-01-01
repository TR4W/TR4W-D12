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
   (* Fired ON THE MAIN THREAD, once, when an engine has finished with a
     message it accepted: aCompleted is True when the message went out and
     the engine is back in receive, False when it could not be sent.  An
     aborted message fires nothing.  Both engines fire it (issue #460 stage
     6): fldigi from its worker's done note, MMTTY when its PTT drops after
     a send.  NOBODY ASSIGNS IT BUT THE SLOT: see SetDigitalMessageDoneHandler. *)
   TDigitalMessageDoneEvent = procedure(aCompleted: boolean) of object;

   (* Fired ON THE MAIN THREAD with text an engine received (aIsTx False) or
     sent (aIsTx True, the echo of what went on the air).  aText is the engine's
     raw bytes in order, chunk by chunk: it may split a line, hold CR LF and
     bytes above 127, and is never empty.  NOBODY ASSIGNS IT BUT THE SLOT: see
     SetDigitalTextHandler. *)
   TDigitalTextEvent = procedure(const aText: AnsiString; aIsTx: boolean) of object;

   (* What an engine can do beyond text (see TDigitalEngine.Capabilities). *)
   TDigitalEngineCapability = (
      decMarkShiftBaud,   // SetMarkShiftBaud
      decSetup,           // ShowSetup
      decProfiles,        // LoadProfile
      decPanel,           // SetPanelBounds, SetPanelVisible
      decSuspend,         // SetSuspended
      decTxDelay,         // SetTxDelayMs
      decPttTimer,        // SetPttTimerSeconds
      decLinkStatus       // LinkStatusText
      );
   TDigitalEngineCapabilities = set of TDigitalEngineCapability;

   TDigitalEngine = class
   private
      FOnMessageDone: TDigitalMessageDoneEvent;
      FOnTextReceived: TDigitalTextEvent;
   public
      (* Send the text.  An engine may queue it; the call does not wait for
        the transmission to end. *)
      procedure SendText(const aText: AnsiString); virtual; abstract;
      (* The message the SendText calls have been building is complete (LogCW
        calls it for the end-of-message marker SendCrypticCWString appends to
        every message).  An engine that gathers text before sending commits it
        here.  The default does nothing: MMTTY sends each SendText at once. *)
      procedure EndMessage; virtual;
      (* ONE KEYPRESS, ONE TRANSMISSION (issue 464).  The messages that end
        between BeginGroup and EndGroup go out as one; a message outside a
        group goes out alone.  EndGroup without a group open does nothing, so
        a producer may end its group early and again in a finally.  The
        default does nothing: MMTTY sends each SendText at once. *)
      procedure BeginGroup; virtual;
      procedure EndGroup; virtual;
      property OnMessageDone: TDigitalMessageDoneEvent
         read FOnMessageDone write FOnMessageDone;
      (* Nil (the default) ignores received text. *)
      property OnTextReceived: TDigitalTextEvent
         read FOnTextReceived write FOnTextReceived;
      (* Withdraw what is still queued and return to receive. *)
      procedure Abort; virtual; abstract;
      (* True while the engine is transmitting what it was given.  An engine
        that cannot tell answers False. *)
      function IsBusy: boolean; virtual; abstract;
      (* Key the program's transmitter on (aTransmit True) or return it to
        receive, the Digital window's RX / TX button (issue 460, NY4I
        2026-12-14: a TOGGLE).  Returns False when the engine cannot do it or
        has no link to its program; the default is False.  fldigi sends
        main.tx / main.rx from its worker; MMTTY posts RXM_PTT. *)
      function RequestTransmit(aTransmit: boolean): boolean; virtual;
      (* Is the engine's program reachable now?  The Digital window's send line
        refuses when it is not (a typed line would be lost).  Default True. *)
      function IsLinked: boolean; virtual;
      (* A protocol name for the log -- not translated. *)
      function Name: string; virtual; abstract;

      (* ENGINE-ONLY EXTRAS (issue 460, MMTTY remote mode).  What an engine
        can do beyond sending text is DECLARED, and a consumer asks
        HasCapability -- it never asks which engine it is talking to.  An
        engine that does not declare one answers False / '' to the call, so
        asking anyway is harmless.  Every call returns True when the engine
        took the request. *)
      function Capabilities: TDigitalEngineCapabilities; virtual;
      function HasCapability(aCapability: TDigitalEngineCapability): boolean;
      (* Mark frequency and shift in Hz, baud rate as a number (45.45). *)
      function SetMarkShiftBaud(aMarkHz, aShiftHz: integer; aBaud: double): boolean; virtual;
      (* The program's own setup window. *)
      function ShowSetup: boolean; virtual;
      (* Load the stored parameter set in slot aSlot (0..15). *)
      function LoadProfile(aSlot: integer): boolean; virtual;
      (* The program's own panel: position and size in screen pixels, shown or hidden. *)
      function SetPanelBounds(aLeft, aTop, aWidth, aHeight: integer): boolean; virtual;
      function SetPanelVisible(aVisible: boolean): boolean; virtual;
      (* The delay between the program asking for PTT and the first tone, in
        milliseconds -- for a PTT that is slow to switch. *)
      function SetTxDelayMs(aMs: integer): boolean; virtual;
      (* Release (True) or take back (False) the sound card and serial port. *)
      function SetSuspended(aSuspended: boolean): boolean; virtual;
      (* Drop PTT after this many seconds of continuous transmission; 0 = off. *)
      function SetPttTimerSeconds(aSeconds: integer): boolean; virtual;
      (* A sentence worth showing about the link ('' = nothing to say): not
        linked, sound lost, input too loud, bytes waiting to go out. *)
      function LinkStatusText: string; virtual;
   end;

(* The engine a Digital message goes to, or nil when none is installed. *)
function ActiveDigitalEngine: TDigitalEngine;

(* BeginGroup and EndGroup on the active engine; nothing when there is none. *)
procedure BeginDigitalGroup;
procedure EndDigitalGroup;

(* Install aEngine as the active engine and return the one it replaces.  The
  caller keeps ownership of both: the slot never frees an engine.  A test
  installs a recording engine and puts the returned one back in a finally. *)
function InstallDigitalEngine(aEngine: TDigitalEngine): TDigitalEngine;

(* THE ONE "DIGITAL MESSAGE DONE" HANDLER (issue #460 stage 6).  The slot
  binds it to whichever engine is installed -- now, and on every later
  InstallDigitalEngine -- and unbinds the engine it replaces, so only the
  active engine can end a message.  It is bound HERE and not in the selector
  because a settings file that never names the engine leaves the engine that
  MMTTY's initialization installed in place; the selector never runs for it.
  Unit initialization order is not relied on either way: setting the handler
  binds the engine already in the slot. *)
procedure SetDigitalMessageDoneHandler(aHandler: TDigitalMessageDoneEvent);

(* THE ONE "DIGITAL TEXT RECEIVED" HANDLER (the Digital window sets it once).
  Bound and unbound exactly like the message-done handler above, so only the
  active engine speaks. *)
procedure SetDigitalTextHandler(aHandler: TDigitalTextEvent);

implementation

var
   DigitalEngineSlot: TDigitalEngine = nil;
   DigitalMessageDoneHandler: TDigitalMessageDoneEvent = nil;
   DigitalTextHandler: TDigitalTextEvent = nil;

procedure TDigitalEngine.EndMessage;
begin
   (* nothing to commit: see the declaration *)
end;

procedure TDigitalEngine.BeginGroup;
begin
   (* nothing to hold: see the declaration *)
end;

procedure TDigitalEngine.EndGroup;
begin
   (* nothing was held *)
end;

procedure BeginDigitalGroup;
begin
   if DigitalEngineSlot <> nil then
      begin
      DigitalEngineSlot.BeginGroup;
      end;
end;

procedure EndDigitalGroup;
begin
   if DigitalEngineSlot <> nil then
      begin
      DigitalEngineSlot.EndGroup;
      end;
end;

function TDigitalEngine.RequestTransmit(aTransmit: boolean): boolean;
begin
   Result := False;
end;

function TDigitalEngine.IsLinked: boolean;
begin
   Result := True;
end;

function TDigitalEngine.Capabilities: TDigitalEngineCapabilities;
begin
   Result := [];
end;

function TDigitalEngine.HasCapability(aCapability: TDigitalEngineCapability): boolean;
begin
   Result := aCapability in Capabilities;
end;

function TDigitalEngine.SetMarkShiftBaud(aMarkHz, aShiftHz: integer; aBaud: double): boolean;
begin
   Result := False;
end;

function TDigitalEngine.ShowSetup: boolean;
begin
   Result := False;
end;

function TDigitalEngine.LoadProfile(aSlot: integer): boolean;
begin
   Result := False;
end;

function TDigitalEngine.SetPanelBounds(aLeft, aTop, aWidth, aHeight: integer): boolean;
begin
   Result := False;
end;

function TDigitalEngine.SetPanelVisible(aVisible: boolean): boolean;
begin
   Result := False;
end;

function TDigitalEngine.SetTxDelayMs(aMs: integer): boolean;
begin
   Result := False;
end;

function TDigitalEngine.SetSuspended(aSuspended: boolean): boolean;
begin
   Result := False;
end;

function TDigitalEngine.SetPttTimerSeconds(aSeconds: integer): boolean;
begin
   Result := False;
end;

function TDigitalEngine.LinkStatusText: string;
begin
   Result := '';
end;

function ActiveDigitalEngine: TDigitalEngine;
begin
   Result := DigitalEngineSlot;
end;

function InstallDigitalEngine(aEngine: TDigitalEngine): TDigitalEngine;
begin
   Result := DigitalEngineSlot;
   if (Result <> nil) and (Result <> aEngine) then
      begin
      Result.OnMessageDone := nil;
      Result.OnTextReceived := nil;
      end;
   DigitalEngineSlot := aEngine;
   if aEngine <> nil then
      begin
      aEngine.OnMessageDone := DigitalMessageDoneHandler;
      aEngine.OnTextReceived := DigitalTextHandler;
      end;
end;

procedure SetDigitalMessageDoneHandler(aHandler: TDigitalMessageDoneEvent);
begin
   DigitalMessageDoneHandler := aHandler;
   if DigitalEngineSlot <> nil then
      begin
      DigitalEngineSlot.OnMessageDone := aHandler;
      end;
end;

procedure SetDigitalTextHandler(aHandler: TDigitalTextEvent);
begin
   DigitalTextHandler := aHandler;
   if DigitalEngineSlot <> nil then
      begin
      DigitalEngineSlot.OnTextReceived := aHandler;
      end;
end;

end.
