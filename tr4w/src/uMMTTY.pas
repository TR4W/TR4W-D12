(*
 Copyright Dmitriy Gulyaev UA4WLI 2015.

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
(* TR4W'S SIDE OF MMTTY: WHAT THE PROGRAM DOES WHEN MMTTY SPEAKS.

  THE PROTOCOL'S NUMBERS (RXM_x, TXM_x) are in uMmttyProtocol, with the
  reasoning for each that the original left unclear.  THE WINDOW THAT RECEIVES
  MMTTY'S MESSAGE, the shared memory and the handshake are uMmttyLink's; this
  unit is what the link hands each message to (mmttyProcessMessage), the one
  place TR4W posts to MMTTY (PostMmttyMessage), and the MMTTY global the rest
  of the program reads.

  MMTTY.mmttyEngine IS "THE LINK IS UP": MMTTY's window once its TXM_HANDLE
  was answered, 0 before that and after the process is gone.  It was always 0
  until 2026-12-17, because nothing received MMTTY's window message. *)
unit uMMTTY;
{$I tr4w.inc}
{$IMPORTEDDATA OFF}

interface

uses
  //  Richedit,
  TF,
  VC,
{$IFDEF WINDOWS}
  Windows,      // HWND
  Messages,
{$ENDIF}
  LogK1EA,
  LogWind,
  Tree;

type

  TCallSignProcessObject = record
    cpBuffer: array[0..15] of AnsiChar;
    cpEnable: boolean;
    cpPos: integer;
    cpPos1: integer;
    cpPos2: integer;
    cpContainN: boolean;
    cpContainA: boolean;
    cpStartPos: integer;
  end;

  MMTTYObject = record
    (* The registered message id, as uMmttyLink got it from the system. *)
    mmttyMSG: Cardinal;
    (* THandle, not HWND: these ARE window handles and always will be -- MMTTY
      is a Windows program -- but THandle is the same type without naming a
      unit the rest of this interface no longer needs.  Zero means "no engine",
      which is the state every caller already tests. *)
    mmttyEngine: THandle;
    mmttyTXIsOn: boolean;
    mmttyCallProcess: TCallSignProcessObject;
    mmttyLastCallsign: CallString;
    mmttyCurrentPos: integer;
  end;

(* One message from MMTTY, after the link has handled the handshake: wp is a
  TXM_x, lp its lParam masked to 32 bits (a 64-bit LPARAM carries 32 bits of
  what MMTTY posted). *)
procedure mmttyProcessMessage(wp: PtrUInt; lp: LongWord);
(* The one post to MMTTY.  Does nothing while the link is down (mmttyEngine is
  0); a post that fails because MMTTY's window is gone puts the link down. *)
procedure PostMmttyMessage(Command: integer; lParam: integer);

(* What the Digital window's start of MMTTY used to do in the MMTTY window's
  OnShow (the window is gone, NY4I 2026-12-14): the callsign capture on.
  Off Windows it does nothing, as every routine here. *)
procedure mmttyInitialize;

(* THE FIRST TWO STEPS OF A LAUNCH, in the original's order: the link's window,
  then the shared memory with the ports filled (aOwnsPttPort: MMTTY opens the
  PTT port it was configured with; else TR4W keys PTT and MMTTY is told to
  open none).  Returns the window to pass as -h, or 0 when there is none. *)
function mmttyPrepareLaunch(aOwnsPttPort: boolean): PtrUInt;
(* The process is up: the 10 s handshake clock starts. *)
procedure mmttyProcessStarted(aProcessId: LongWord);
(* The process is gone (or never started): the link is down.  The mapping is
  released only if aProcessExited.  True when everything was released. *)
function mmttyReleaseLink(aProcessExited: boolean): boolean;

(* One character MMTTY decoded (TXM_CHAR) or sent; aIsTx is its PTT state.
  uMmttyEngine binds it and fires the engine's OnTextReceived, which the
  Digital window shows.  Replaced the RichEdit pane of the MMTTY window. *)
type
   TMmttyTextProc = procedure(aChar: AnsiChar; aIsTx: boolean);

var

  MMTTY                                 : MMTTYObject;
  MmttyTextHook                         : TMmttyTextProc = nil;
  (* MMTTY's PTT CHANGED (TXM_PTTEVENT).  uMmttyEngine binds it: it keys or
    drops TR4W's radio PTT, unless MMTTY owns the PTT port (the setting
    DIGITAL MMTTY OWNS PTT PORT).  It used to be a bare PTTOff here. *)
  MmttyPttChangedHook                   : procedure(aTransmit: boolean) = nil;
  (* MMTTY's PTT DROPPED (issue #460 stage 6).  Called from the TXM_PTTEVENT
    lp = 0 arm, after mmttyTXIsOn is False; uMmttyEngine binds it and decides
    whether the drop ends a message TR4W sent.  It replaces the bare
    tStartAutoCQ that arm made, which re-armed auto-CQ on EVERY drop --
    aborted, or a transmission TR4W never started. *)
  MmttyTXEndedHook                      : procedure = nil;

implementation

(* THE WHOLE IMPLEMENTATION IS WINDOWS-ONLY, AND THAT IS THE FEATURE, NOT A
  PORTING GAP.

  MMTTY is a separate Windows EXE -- launched as a program of its own, not
  loaded as a library -- and every interaction with it is a Win32 window
  message (uMmttyLink).  None of that has a macOS or Linux counterpart to port
  it to; the RTTY engine itself does not run there. So on another platform the
  exported routines do nothing, and MMTTY.mmttyEngine stays 0, which is what
  every caller already treats as "not running".

  NY4I, 2026-09-06: "put the mmtty code under a {$IF WINDOWS}... that implicitly
  means any related items like ShowWindow" -- the ShowWindow pair in
  uMainWindowProc is gated in the same change.

  {$IFDEF WINDOWS}, not {$IF WINDOWS}: WINDOWS is a symbol FPC DEFINES for a
  Windows target, not a boolean constant. {$IF} would ask for the value of an
  identifier named WINDOWS and, under FPC's compile-time evaluator, an
  unresolved identifier degrades to a string of its own name instead of
  erroring -- so it would evaluate quietly and wrongly.

  "No ungated Windows. references" and "compiles off Windows" are different
  claims, and only a compiler targeting the other platform can settle the
  second (a bare type name such as UINT names no unit). *)

{$IFDEF WINDOWS}

uses
  uMmttyProtocol,     // TXM_x, PTT event decode
  uMmttyLink,         // the window, the handshake, the shared memory
  uMainForm,          // QueuePasteIntoCallField -- the call field is a control
  uPlatformProcess,   // RunWindowsUtility -- the only launcher
  SysUtils,           // Format -- the RTL one, not TF's buffer shim
  LogEdit,
  uFileView,
  MainUnit, uAppLogger,
  utils_text;         // CharBufferBytes -- the captured callsign

const
   (* The title of MMTTY's panel and task bar entry.  Empty: MMTTY's own. *)
   MMTTY_LINK_TITLE = '';

(* mmttyInitialize: what the MMTTY window's OnShow did besides the launch --
  the callsign capture switched on. *)
procedure mmttyInitialize;
begin
  MMTTY.mmttyCallProcess.cpEnable := True;
end;

procedure mmttyProcessChar(c: AnsiChar);
begin
  if MMTTY.mmttyTXIsOn then Exit;

  if c in ['.', ' ', #13, #10] then
     begin

     if MMTTY.mmttyCallProcess.cpEnable then
       if MMTTY.mmttyCallProcess.cpPos in [3..8] then
         if MMTTY.mmttyCallProcess.cpContainN then
           if MMTTY.mmttyCallProcess.cpContainA then
              begin
              (* The decoded callsign is kept in mmttyLastCallsign (the Enter key
                reads it).  It used to go to the MMTTY window's title bar and to a
                RichEdit selection; both are gone with that window. *)
              FillChar(MMTTY.mmttyLastCallsign, SizeOf(MMTTY.mmttyLastCallsign), 0);
              Move(MMTTY.mmttyCallProcess.cpBuffer, MMTTY.mmttyLastCallsign[1], MMTTY.mmttyCallProcess.cpPos);
              MMTTY.mmttyLastCallsign[0] := AnsiChar(MMTTY.mmttyCallProcess.cpPos);
              end;

     FillChar(MMTTY.mmttyCallProcess, SizeOf(MMTTY.mmttyCallProcess), 0);
     MMTTY.mmttyCallProcess.cpEnable := True;
     MMTTY.mmttyCallProcess.cpStartPos := MMTTY.mmttyCurrentPos;
     Exit;
     end;

  if MMTTY.mmttyCallProcess.cpPos = 15 then
     begin
     MMTTY.mmttyCallProcess.cpEnable := False;
     end;

  if not MMTTY.mmttyCallProcess.cpEnable then Exit;

  MMTTY.mmttyCallProcess.cpBuffer[MMTTY.mmttyCallProcess.cpPos] := c;

  if c in ['0'..'9'] then
     begin
     MMTTY.mmttyCallProcess.cpContainN := True
     end
  else
    if c in ['A'..'Z', {'a'..'z',} '/'] then MMTTY.mmttyCallProcess.cpContainA := True
    else
       begin
       MMTTY.mmttyCallProcess.cpEnable := False;
       end;

  inc(MMTTY.mmttyCallProcess.cpPos);

end;

procedure mmttyProcessMessage(wp: PtrUInt; lp: LongWord);
begin
  case wp of

    TXM_PTTEVENT:
      begin
        if lp = 0 then
           begin
           MMTTY.mmttyTXIsOn := False;
           (* TR4W's radio PTT follows MMTTY's, unless MMTTY keys its own port. *)
           if Assigned(MmttyPttChangedHook) then
              begin
              MmttyPttChangedHook(False);
              end;

           (* Was tStartAutoCQ: the end-of-message job (auto-CQ re-arm and the
             SO2R swap) now runs from the engine's OnMessageDone. *)
           if Assigned(MmttyTXEndedHook) then
              begin
              MmttyTXEndedHook;
              end;
           end;
        if MmttyPttEventIsTransmit(lp) then
           begin
           MMTTY.mmttyTXIsOn := True;
           if Assigned(MmttyPttChangedHook) then
              begin
              MmttyPttChangedHook(True);
              end;
           end;
      end;

    TXM_HANDLE:
      begin
        (* The link has already answered it (RXM_HANDLE with ITS window) and
          holds MMTTY's window; this only publishes it for the program. *)
        MMTTY.mmttyEngine := THandle(MmttyLinkPeerWindow);
      end;

    TXM_CHAR:
      begin
        if Assigned(MmttyTextHook) then
           begin
           MmttyTextHook(AnsiChar(lp and $FF), MMTTY.mmttyTXIsOn);
           end;
        mmttyProcessChar(AnsiChar(lp and $FF));
        inc(MMTTY.mmttyCurrentPos);
      end;
  end;

end;

(* The link is gone: MMTTY's window no longer answers, or the process ended.
  Nothing is "linked" or "transmitting" any more. *)
procedure mmttyLinkLost;
begin
  MMTTY.mmttyEngine := 0;
  MMTTY.mmttyTXIsOn := False;
end;

procedure PostMmttyMessage(Command: integer; lParam: integer);
begin
  if MMTTY.MMTTYEngine = 0 then Exit;
  if not MmttyLinkPost(PtrUInt(Command), PtrInt(lParam)) then
     begin
     logger.Warn('[MMTTY] a message could not be posted: MMTTY''s window is gone; the link is down');
     mmttyLinkLost;
     end;
end;

function mmttyPrepareLaunch(aOwnsPttPort: boolean): PtrUInt;
begin
  mmttyLinkLost;
  Result := MmttyLinkOpen(MMTTY_LINK_TITLE, aOwnsPttPort);
  MMTTY.mmttyMSG := MmttyLinkMessageId;
end;

procedure mmttyProcessStarted(aProcessId: LongWord);
begin
  MmttyLinkProcessStarted(aProcessId);
end;

function mmttyReleaseLink(aProcessExited: boolean): boolean;
begin
  (* DOWN WHATEVER THE ANSWER: we are done with the program, so nothing is
    "linked" or "transmitting" any more.  Only the UNMAPPING waits for the
    process to have exited. *)
  mmttyLinkLost;
  Result := MmttyLinkClose(aProcessExited);
end;

(* The link's own words go to the program's log. *)
procedure mmttyLinkWrites(aLevel: TMmttyLinkLogLevel; const aText: string);
begin
  if logger = nil then
     begin
     Exit;
     end;
  case aLevel of
     mllError: logger.Error(aText);
     mllWarn:  logger.Warn(aText);
     mllDebug: logger.Debug(aText);
     else      logger.Info(aText);
  end;
end;

initialization
  MmttyLinkOnMessage := mmttyProcessMessage;
  MmttyLinkLog := mmttyLinkWrites;

{$ELSE}

(* NO RTTY ENGINE OFF WINDOWS, so these do nothing and say so.

  Not stubs that pretend: MMTTY.mmttyEngine is left 0, which every caller
  already reads as "the engine is not running" -- the same state as a Windows
  machine where the operator has not configured DIGITAL PROGRAM PATH.  So the
  callers need no gate of their own to behave correctly here. *)

procedure mmttyProcessMessage(wp: PtrUInt; lp: LongWord);
begin
end;

procedure PostMmttyMessage(Command: integer; lParam: integer);
begin
end;

procedure mmttyInitialize;
begin
end;

function mmttyPrepareLaunch(aOwnsPttPort: boolean): PtrUInt;
begin
  Result := 0;
end;

procedure mmttyProcessStarted(aProcessId: LongWord);
begin
end;

function mmttyReleaseLink(aProcessExited: boolean): boolean;
begin
  Result := True;
end;

{$ENDIF}

end.
