{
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
}
unit uDXLabPathfinder;
{$I tr4w.inc}

{
  DXLab Pathfinder DDE Integration for TR4W

  Registers TR4W as "Pathfinder" on the DDE service bus, then sends a
  "002start" handshake to SpotCollector. When a user double-clicks a spot in
  SpotCollector the callsign arrives via a DDE EXECUTE command and is placed
  in TR4W's call-entry window.

  Enable in Preferences (or a contest .cfg line):
    SPOT COLLECTOR ENABLED = TRUE

  If the real DXLab PathFinder application is already running, TR4W will not
  attempt to register and will silently do nothing.
}

interface

function  StartDXLabPathfinder: boolean;
procedure StopDXLabPathfinder;
function  IsDXLabPathfinderRunning: boolean;

(* FOR THE TEST PROGRAM, AND ONLY FOR IT: names of its own, so a test neither
  finds nor tells a DXLab that is running, and the call instead of the entry
  window. The program never assigns them. *)
type
   TSpotCollectorCallEvent = procedure(const aCall: string);

var
   PathfinderService: AnsiString = 'Pathfinder';
   SpotCollectorService: AnsiString = 'SpotCollector';
   OnSpotCollectorCall: TSpotCollectorCallEvent = nil;

(* THE WHOLE IMPLEMENTATION IS WINDOWS-ONLY, AND SO IS THE FEATURE
  (gated 2026-09-08).

  This is DDE -- Dynamic Data Exchange -- talking to DXLab SpotCollector. Both
  halves of that are Windows: DDEML is a Win32 IPC mechanism with no counterpart
  on Linux or macOS, and DXLab is a Windows application, so there is nothing to
  talk TO even if there were a way to talk. This is not a port that has been
  deferred; it is a feature that does not exist off Windows.

  ITS NINE `external 'user32.dll'` IMPORTS ARE WHY THE PROGRAM WOULD NOT LINK.
  An import costs nothing at COMPILE time -- it is resolved by the linker -- so
  this unit compiled cleanly for x86_64-linux while making the whole program
  fail with "ld.bfd: cannot find -luser32.dll". A per-unit compile probe cannot
  see this class of dependency at all; only linking the program can.

  THE INTERFACE IS UNCHANGED, so neither caller needs a conditional:
  MainUnit asks IsDXLabPathfinderRunning before calling Stop, and uProgramMain
  calls Start. Off Windows Start reports that it did nothing and returns False,
  and IsRunning answers False forever, which is the truth. *)
implementation

(* ONE uses CLAUSE FOR BOTH ARMS. I split it and got it wrong: the {$ELSE} arm
  named VC for `logger`, and logger is a MAINUNIT global, not a VC one -- the
  Linux build said "Identifier not found logger" and the Windows build could
  not have noticed. All of these compile on every target, so there was
  never a reason to have two clauses; only the DDE imports and bodies below
  need gating. *)
uses
  {$IFDEF WINDOWS}Windows,{$ENDIF} LCLType, SysUtils, Classes, Forms, VC, MainUnit, uAppLogger, utils_text;

{$IFNDEF WINDOWS}
function StartDXLabPathfinder: boolean;
begin
   (* Reported, not silent: "my DXLab link is not working" is otherwise an
     unanswerable question, and the answer is not a bug. *)
   logger.Info('[uDXLabPathfinder] DDE is Windows-only, and so is DXLab ' +
               'SpotCollector. Not started on this platform.');
   Result := False;
end;

procedure StopDXLabPathfinder;
begin
   (* Nothing was started. MainUnit guards this with IsDXLabPathfinderRunning
     anyway, so this exists to keep the interface identical. *)
end;

function IsDXLabPathfinderRunning: boolean;
begin
   Result := False;
end;
{$ELSE}

// ---------------------------------------------------------------------------
// Raw DDEML Win32 API declarations
// (All handle types map to THandle to avoid conflicts with Windows.pas)
// ---------------------------------------------------------------------------

const
  DMLERR_NO_ERROR      = 0;
  APPCLASS_STANDARD    = $00000000;
  APPCMD_CLIENTONLY    = $00000010;
  DNS_REGISTER         = $0001;
  DNS_UNREGISTER       = $0002;
  XTYP_CONNECT         = $1062;
  XTYP_CONNECT_CONFIRM = $8072;
  XTYP_EXECUTE         = $4050;
  XTYP_WILDCONNECT     = $20A2;
  XTYP_ADVSTART        = $1030;
  DDE_FACK             = $8000;
  DDE_FNOTPROCESSED    = 0;
  CP_WINANSI_          = 1004;  // DDEML CP_WINANSI value (renamed to avoid clash with Windows unit)
  QSLINFO_SERVER_ID    = 2;     // PathFinder (QSLInfoServer) ID in DXLab

function DdeInitializeA(var pidInst: DWORD; pfnCallback: Pointer;
  afCmd: DWORD; ulRes: DWORD): UINT;
  stdcall; external 'user32.dll' name 'DdeInitializeA';

function DdeUninitialize(idInst: DWORD): BOOL;
  stdcall; external 'user32.dll' name 'DdeUninitialize';

function DdeCreateStringHandleA(idInst: DWORD; psz: PAnsiChar;
  iCodePage: Integer): THandle;
  stdcall; external 'user32.dll' name 'DdeCreateStringHandleA';

function DdeFreeStringHandle(idInst: DWORD; hsz: THandle): BOOL;
  stdcall; external 'user32.dll' name 'DdeFreeStringHandle';

function DdeNameService(idInst: DWORD; hsz1: THandle; hsz2: THandle;
  afCmd: UINT): THandle;
  stdcall; external 'user32.dll' name 'DdeNameService';

function DdeConnect(idInst: DWORD; hszService: THandle; hszTopic: THandle;
  pCC: Pointer): THandle;
  stdcall; external 'user32.dll' name 'DdeConnect';

function DdeDisconnect(hConv: THandle): BOOL;
  stdcall; external 'user32.dll' name 'DdeDisconnect';

function DdeClientTransaction(pData: Pointer; cbData: DWORD; hConv: THandle;
  hszItem: THandle; wFmt: UINT; wType: UINT; dwTimeout: DWORD;
  pdwResult: PDWORD): THandle;
  stdcall; external 'user32.dll' name 'DdeClientTransaction';

function DdeGetData(hData: THandle; pDst: Pointer; cbMax: DWORD;
  cbOff: DWORD): DWORD;
  stdcall; external 'user32.dll' name 'DdeGetData';

// ---------------------------------------------------------------------------
// Module-level state
// ---------------------------------------------------------------------------

type
   (* One call from SpotCollector, on its way to the main thread. Frees itself. *)
   TSpotCollectorCall = class
   public
      Call: string;
      procedure Deliver(aData: PtrInt);
   end;

procedure PutCallInTheCallWindow(const aCall: string);
var
   cs: CallString;
begin
   cs := aCall;
   logger.debug('[uDXLabPathfinder] Calling PutCallToCallWindow with "%s"', [aCall]);
   (* A new call is a new entry: clear the exchange first, as the band map's
     tune path does (issue 48), then prefill from the call. *)
   tCleareExchangeWindow;
   PutCallToCallWindow(cs);
end;

procedure TSpotCollectorCall.Deliver(aData: PtrInt);
begin
   try
      if Assigned(OnSpotCollectorCall) then
         begin
         OnSpotCollectorCall(Call);
         end
      else
         begin
         PutCallInTheCallWindow(Call);
         end;
   finally
      Free;
   end;
end;

// ---------------------------------------------------------------------------
// Parse callsign from SpotCollector EXECUTE command
// Format example: "002getqslinfo<callsign:4>AK7G"
// ---------------------------------------------------------------------------

function ParseCallsign(const cmd: string): string;
var
  tag    : string;
  p, q   : integer;
  lenVal : integer;
begin
  Result := '';
  tag := '<callsign:';
  p := Pos(tag, LowerCase(cmd));
  if p = 0 then Exit;
  Inc(p, Length(tag));
  q := p;
  while (q <= Length(cmd)) and (cmd[q] <> '>') do
     begin
     Inc(q);
     end;
  if q > Length(cmd) then Exit;
  lenVal := StrToIntDef(Copy(cmd, p, q - p), 0);
  if lenVal <= 0 then Exit;
  Result := Trim(Copy(cmd, q + 1, lenVal));
end;

// ---------------------------------------------------------------------------
// DDE callback — must be a plain stdcall function (not a class method)
// ---------------------------------------------------------------------------

function DdeCallback(uType: UINT; uFmt: UINT; hConv: THandle;
  hsz1: THandle; hsz2: THandle; hData: THandle;
  dwData1: PtrUInt; dwData2: PtrUInt): THandle; stdcall;
var
  dataSize : DWORD;
  buf      : array[0..511] of AnsiChar;
  cmd      : string;
  callsign : string;
  arrived  : TSpotCollectorCall;
begin
  Result := DDE_FNOTPROCESSED;

  logger.debug('[uDXLabPathfinder] DdeCallback uType=$%x', [uType]);

  case uType of
    XTYP_CONNECT:
      begin
        logger.debug('[uDXLabPathfinder] XTYP_CONNECT received');
        Result := 1; // TRUE
      end;

    XTYP_CONNECT_CONFIRM:
      begin
        logger.debug('[uDXLabPathfinder] XTYP_CONNECT_CONFIRM received');
        Result := DDE_FNOTPROCESSED;
      end;

    XTYP_WILDCONNECT:
      begin
        logger.debug('[uDXLabPathfinder] XTYP_WILDCONNECT received');
        Result := 1; // TRUE
      end;

    XTYP_EXECUTE:
      begin
        logger.debug('[uDXLabPathfinder] XTYP_EXECUTE received hData=%d', [hData]);
        Result := DDE_FACK;
        if hData = 0 then
           begin
           logger.debug('[uDXLabPathfinder] XTYP_EXECUTE: hData is nil, ignoring');
           Exit;
           end;
        dataSize := DdeGetData(hData, nil, 0, 0);
        logger.debug('[uDXLabPathfinder] XTYP_EXECUTE: dataSize=%d', [dataSize]);
        if (dataSize = 0) or (dataSize > SizeOf(buf)) then
           begin
           logger.debug('[uDXLabPathfinder] XTYP_EXECUTE: bad dataSize, ignoring');
           Exit;
           end;
        FillChar(buf, SizeOf(buf), 0);
        DdeGetData(hData, @buf, dataSize, 0);
        (* BOUNDED BY THE BUFFER. dataSize may be all 512 bytes, and then nothing
          terminates it -- a PAnsiChar read ran on past the end. The DDE text is
          DXLab's, so it comes across as bytes. *)
        cmd      := string(CharBufferBytes(buf));
        logger.debug('[uDXLabPathfinder] XTYP_EXECUTE: command="%s"', [cmd]);
        callsign := ParseCallsign(cmd);
        logger.debug('[uDXLabPathfinder] XTYP_EXECUTE: parsed callsign="%s"', [callsign]);
        if callsign <> '' then
           begin
           (* The main thread owns the entry windows. *)
           arrived := TSpotCollectorCall.Create;
           arrived.Call := callsign;
           Application.QueueAsyncCall(arrived.Deliver, 0);
           end;
      end;

    XTYP_ADVSTART:
      begin
        logger.debug('[uDXLabPathfinder] XTYP_ADVSTART received');
        Result := DDE_FACK;
      end;
  end;
end;

// ---------------------------------------------------------------------------
// Send "002start" handshake to SpotCollector
// ---------------------------------------------------------------------------

procedure InformSpotCollector(aInst: DWORD);
var
  hszSvc, hszTop : THandle;
  hConv          : THandle;
  hResult        : THandle;
  cmd            : AnsiString;
  tStart         : QWord;
begin
  logger.debug('[uDXLabPathfinder] InformSpotCollector: connecting to SpotCollector|DDEClient');
  hszSvc := DdeCreateStringHandleA(aInst, PAnsiChar(SpotCollectorService), CP_WINANSI_);
  hszTop := DdeCreateStringHandleA(aInst, 'DDEClient',     CP_WINANSI_);
  if (hszSvc = 0) or (hszTop = 0) then
     begin
     logger.debug('[uDXLabPathfinder] InformSpotCollector: failed to create string handles');
     if hszSvc <> 0 then
        begin
        DdeFreeStringHandle(aInst, hszSvc);
        end;
     if hszTop <> 0 then
        begin
        DdeFreeStringHandle(aInst, hszTop);
        end;
     Exit;
     end;
  tStart := GetTickCount64;
  hConv  := DdeConnect(aInst, hszSvc, hszTop, nil);
  logger.debug('[uDXLabPathfinder] SpotCollector DdeConnect took %d ms',
               [Integer(GetTickCount64 - tStart)]);
  if hConv = 0 then
     begin
     logger.debug('[uDXLabPathfinder] InformSpotCollector: DdeConnect failed - SpotCollector not running?');
     end
  else
     begin
     cmd := Format('%.3d', [QSLINFO_SERVER_ID]) + 'start' + #0;
     logger.debug('[uDXLabPathfinder] InformSpotCollector: sending "%s"', [string(cmd)]);
     hResult := DdeClientTransaction(PAnsiChar(cmd), Length(cmd), hConv,
                                     0, 0, XTYP_EXECUTE, 5000, nil);
     if hResult <> 0 then
        begin
        logger.debug('[uDXLabPathfinder] InformSpotCollector: handshake OK')
        end
     else
        begin
        logger.debug('[uDXLabPathfinder] InformSpotCollector: handshake FAILED');
        end;
     DdeDisconnect(hConv);
     end;
  DdeFreeStringHandle(aInst, hszSvc);
  DdeFreeStringHandle(aInst, hszTop);
end;

// ---------------------------------------------------------------------------
// The DDE thread
// ---------------------------------------------------------------------------

(* ALL OF THE DDE WORK IS THIS THREAD'S (issue 252). DdeConnect asks every
  top-level window on the desktop and waits for each, so one program that does
  not answer held TR4W's start for 20.9 s (2026-12-23) while it ran on the main
  thread. DDEML ties an instance to the thread that made it and calls back
  through that thread's message loop, so the probe, the registration, the
  handshake and the loop stay together here and nothing outside waits.

  It touches no window: a call from SpotCollector is queued to the main thread
  (DeliverCall). *)

(* THE PROBE'S CALLBACK. DDEML requires one of every instance and calls it when
  a service comes or goes while the probe waits; a nil one is an access
  violation then. There is nothing to answer. *)
function ProbeCallback(uType, uFmt: UINT; hConv, hsz1, hsz2, hData: THandle;
   dwData1, dwData2: PtrUInt): THandle; stdcall;
begin
   Result := 0;
end;

type
   TPathfinderThread = class(TThread)
   private
      function RealPathfinderIsRunning: boolean;
   protected
      procedure Execute; override;
   end;

var
   GThread: TPathfinderThread = nil;

function TPathfinderThread.RealPathfinderIsRunning: boolean;
var
   checkInst: DWORD;
   hszSvc, hszTop, hTest: THandle;
   tStart: QWord;
begin
   Result := False;
   checkInst := 0;
   if DdeInitializeA(checkInst, @ProbeCallback, APPCMD_CLIENTONLY, 0) <> DMLERR_NO_ERROR then
      begin
      Exit;
      end;
   hszSvc := DdeCreateStringHandleA(checkInst, PAnsiChar(PathfinderService), CP_WINANSI_);
   hszTop := DdeCreateStringHandleA(checkInst, 'DDEServer', CP_WINANSI_);
   if (hszSvc <> 0) and (hszTop <> 0) then
      begin
      (* TIMED, so a slow desktop still names itself in the log. *)
      tStart := GetTickCount64;
      hTest  := DdeConnect(checkInst, hszSvc, hszTop, nil);
      logger.debug('[uDXLabPathfinder] Pathfinder probe DdeConnect took %d ms',
                   [Integer(GetTickCount64 - tStart)]);
      if hTest <> 0 then
         begin
         Result := True;
         DdeDisconnect(hTest);
         end;
      end;
   if hszSvc <> 0 then
      begin
      DdeFreeStringHandle(checkInst, hszSvc);
      end;
   if hszTop <> 0 then
      begin
      DdeFreeStringHandle(checkInst, hszTop);
      end;
   DdeUninitialize(checkInst);
end;

procedure TPathfinderThread.Execute;
var
   msg: Windows.MSG;   (* VC and LCLType have a TMsg of their own *)
   inst: DWORD;
   hszSvc: THandle;
begin
   (* MAKES THIS THREAD'S MESSAGE QUEUE, so StopDXLabPathfinder's WM_QUIT has
     somewhere to go. A stop before this line is seen by Terminated. *)
   PeekMessage(msg, 0, WM_USER, WM_USER, PM_NOREMOVE);

   if RealPathfinderIsRunning then
      begin
      logger.debug('[uDXLabPathfinder] Real PathFinder already running - not registering');
      Exit;
      end;
   if Terminated then
      begin
      Exit;
      end;

   inst := 0;
   if DdeInitializeA(inst, @DdeCallback, APPCLASS_STANDARD, 0) <> DMLERR_NO_ERROR then
      begin
      logger.debug('[uDXLabPathfinder] DdeInitializeA failed');
      Exit;
      end;
   try
      hszSvc := DdeCreateStringHandleA(inst, PAnsiChar(PathfinderService), CP_WINANSI_);
      if hszSvc = 0 then
         begin
         logger.debug('[uDXLabPathfinder] DdeCreateStringHandleA for Pathfinder failed');
         Exit;
         end;
      try
         if DdeNameService(inst, hszSvc, 0, DNS_REGISTER) = 0 then
            begin
            logger.debug('[uDXLabPathfinder] DdeNameService registration failed');
            Exit;
            end;
         logger.debug('[uDXLabPathfinder] Registered as Pathfinder DDE server OK');
         if not Terminated then
            begin
            InformSpotCollector(inst);
            end;
         (* Terminated is asked before each wait: DDEML pumps messages of its own
           during the handshake and may have taken a WM_QUIT with them. *)
         while (not Terminated) and (Integer(GetMessage(msg, 0, 0, 0)) > 0) do
            begin
            TranslateMessage(msg);
            DispatchMessage(msg);
            end;
         DdeNameService(inst, hszSvc, 0, DNS_UNREGISTER);
      finally
         DdeFreeStringHandle(inst, hszSvc);
      end;
   finally
      DdeUninitialize(inst);
   end;
   logger.debug('[uDXLabPathfinder] Stopped');
end;

// ---------------------------------------------------------------------------
// Public API
// ---------------------------------------------------------------------------

function StartDXLabPathfinder: boolean;
begin
   logger.debug('[uDXLabPathfinder] StartDXLabPathfinder called');
   if GThread = nil then
      begin
      GThread := TPathfinderThread.Create(False);
      end;
   Result := True;
end;

(* MAIN THREAD, at exit. A thread inside DdeConnect is waiting for another
  program and cannot be hurried, so it is given a moment and then left for the
  end of the process to take: closing TR4W must not wait on it either. *)
procedure StopDXLabPathfinder;
const
   STOP_WAIT_MS = 500;
var
   began: QWord;
begin
   logger.debug('[uDXLabPathfinder] StopDXLabPathfinder called');
   if GThread = nil then
      begin
      Exit;
      end;
   GThread.Terminate;
   PostThreadMessage(GThread.ThreadID, WM_QUIT, 0, 0);
   began := GetTickCount64;
   while (not GThread.Finished) and (GetTickCount64 - began < STOP_WAIT_MS) do
      begin
      Sleep(5);
      end;
   if GThread.Finished then
      begin
      GThread.Free;
      end
   else
      begin
      logger.info('[uDXLabPathfinder] the DDE thread is still waiting for another program; left to end with TR4W');
      end;
   GThread := nil;
end;

function IsDXLabPathfinderRunning: boolean;
begin
   Result := GThread <> nil;
end;
{$ENDIF}

end.
