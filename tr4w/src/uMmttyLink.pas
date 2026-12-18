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
(* THE LINK TO MMTTY'S REMOTE MODE: ITS WINDOW AND ITS SHARED MEMORY.

  WHY THIS EXISTS.  MMTTY talks to a program through one REGISTERED WINDOW
  MESSAGE ("MMTTY") that it posts to a window of that program, and through an
  optional named file mapping.  D7 received the message in the .dpr's window
  procedure.  This tree had no receiver at all: MMTTY.mmttyEngine stayed 0,
  mmttyTXIsOn never turned True, and "message done", "busy" and Escape never
  fired for MMTTY.

  THE WINDOW IS THE LCL'S OWN AllocateHWnd, NOT A HAND-ROLLED CLASS.  Read in
  lcl\interfaces\win32\win32lclintf.inc: TWin32WidgetSet.AllocateHWnd calls
  CreateWindow with NO parent (so a top-level WS_OVERLAPPED window, never
  shown, and NOT a message-only window: a message-only window misses
  HWND_BROADCAST, which is how MMTTY announces itself until it knows us) and
  forwards EVERY message, registered ones included, to our method as a
  TLMessage; the callback itself ends in DefWindowProc.  The method runs on the
  thread that pumps the window's queue, which is the main thread because the
  window is created there (checked in MmttyLinkOpen).  So nothing here is
  queued across threads and nothing needs a lock beyond the snapshot's.

  WHAT IS STILL A RAW WIN32 CALL, AND WHY (there is no LCL equivalent for any):
    RegisterWindowMessage    the id MMTTY posts is the system's registered id;
    PostMessage              to MMTTY's window -- a FOREIGN process' window
                             (PostThreadMessage for RXM_EXIT when only its
                             thread is known);
    GetWindowThreadProcessId  to check a TXM_HANDLE came from the process we
                             launched and not from another program's MMTTY;
    SetTimer / KillTimer     the 10 s handshake timeout, delivered to OUR
                             window so no LCL timer (and no Forms) is needed
                             -- the bench links this unit without an Application;
    CreateFileMapping / MapViewOfFile / UnmapViewOfFile
                             the named shared memory (no FPC class makes a
                             named mapping another program opens by name).
  The names are passed as PAnsiChar because MMTTY reads them as ANSI.

  THE ORDER IS FIXED BY THE ORIGINAL: window, then mapping, then launch with
  -h<hex window>.  MmttyLinkOpen does the first two and returns the window; the
  launcher adds the argument and starts the process, then calls
  MmttyLinkProcessStarted.

  THE SHARED MEMORY IS OURS ONLY IF WE CREATED IT.  CreateFileMapping succeeds
  with ERROR_ALREADY_EXISTS when another program (or another TR4W) owns
  "MMTTY", possibly at an older, smaller size.  Then nothing is zero-filled,
  nothing is read, the handle is closed and the state is mssForeign: the
  program runs without shared data and says so.  GetLastError is read the
  instant the call returns.

  THE MAPPED POINTER NEVER LEAVES THIS UNIT.  A reader gets a TMmttySnapshot,
  a private copy taken under the flag protocol on TXM_LEVEL.  The mapping is
  unmapped only after the process has exited (MmttyLinkClose).

  RXM_EXIT CANNOT COVER EVERYTHING.  It is sent at a normal stop, at program
  exit and from this unit's finalization (which runs on an unhandled
  exception).  A HARD KILL OF TR4W (the task manager, a power cut) runs
  nothing, and MMTTY in remote mode cannot close itself: it quits only when
  it stops getting an answer (5 to 10 seconds, per the original, after it
  asks for one) -- that is MMTTY's own behaviour, not something TR4W can
  guarantee.

  OFF WINDOWS EVERY ROUTINE IS A DO-NOTHING that says "no link": the state is
  always idle and MmttyLinkOpen returns 0. *)
unit uMmttyLink;

{$I tr4w.inc}

interface

uses
   uMmttyProtocol;

type
   TMmttyLinkLogLevel = (mllInfo, mllWarn, mllError, mllDebug);

   (* Who owns the shared memory. *)
   TMmttySharedState = (
      mssNone,      // not created (never opened, closed, or not Windows)
      mssOurs,      // we created it: it is zeroed and TR4W filled the ports
      mssForeign,   // a mapping named MMTTY already existed: not touched
      mssFailed     // the mapping could not be created or mapped
      );

   (* Every message MMTTY posted that is not another program's, after the
     handshake has been handled: wParam is a TXM_x, lParam is the low 32
     bits.  Called on the main thread. *)
   TMmttyLinkMessageProc = procedure(aWParam: PtrUInt; aLParam32: LongWord);
   TMmttyLinkLogProc = procedure(aLevel: TMmttyLinkLogLevel; const aText: string);
   TMmttyLinkClock = function: Int64;

var
   (* Bound by uMMTTY at start-up (and by the bench).  A bare assignment. *)
   MmttyLinkOnMessage: TMmttyLinkMessageProc = nil;
   MmttyLinkLog: TMmttyLinkLogProc = nil;
   (* Milliseconds from a monotonic clock; nil = the system's.  A test seam. *)
   MmttyLinkClock: TMmttyLinkClock = nil;

(* Step 1 and 2 of the order: the hidden window and (when it is ours to make)
  the shared memory, filled with the title and the port names.  Returns the
  window handle to pass as -h, or 0 when no window could be made (off Windows,
  off the main thread, or the widget set is not up).  Safe to call again for
  a second launch: the window and an owned mapping are reused and the flags
  zeroed. *)
function MmttyLinkOpen(const aTitle: AnsiString; aOwnsPttPort: boolean): PtrUInt;

(* Step 4: the process is running; start the 10 s handshake clock.  aProcessId
  is the id of the process just started (0 when unknown). *)
procedure MmttyLinkProcessStarted(aProcessId: LongWord);

function MmttyLinkState: TMmttyHandshakeState;
(* MMTTY's window once TXM_HANDLE was answered, else 0. *)
function MmttyLinkPeerWindow: PtrUInt;
function MmttyLinkWindow: PtrUInt;
function MmttyLinkMessageId: Cardinal;
function MmttyLinkSharedState: TMmttySharedState;

(* Post one message to MMTTY's window: False when there is none or the post
  failed (the window is gone). *)
function MmttyLinkPost(aWParam: PtrUInt; aLParam: PtrInt): boolean;
(* RXM_EXIT, if MMTTY's window is known.  Never waits. *)
function MmttyLinkRequestExit: boolean;

(* Rewrite comName and RadioName and send RXM_UPDATECOM (the original: send it
  when comName, comRadio or title changed).  False when there is no owned
  shared memory to write. *)
function MmttyLinkUpdatePorts(aOwnsPttPort: boolean): boolean;

(* Copy the latest snapshot into aInto (under the snapshot's lock).  False
  when there is no owned shared memory or nothing was read yet. *)
function MmttyLinkSnapshot(aInto: TMmttySnapshot): boolean;

(* Tear down: the timer, the window, and -- ONLY IF aProcessExited -- the
  mapping.  Returns True when everything was released; False when MMTTY is
  still running (nothing is unmapped and the window stays, so its posts
  have somewhere to go). *)
function MmttyLinkClose(aProcessExited: boolean): boolean;

implementation

uses
   Classes,
   SysUtils
{$IFDEF WINDOWS}
   , Windows
   , LCLIntf     (* AllocateHWnd, DeallocateHWnd *)
   , LMessages   (* TLMessage, the shape AllocateHWnd hands its method *)
{$ENDIF}
   ;

procedure Say(aLevel: TMmttyLinkLogLevel; const aText: string);
begin
   if Assigned(MmttyLinkLog) then
      begin
      MmttyLinkLog(aLevel, aText);
      end;
end;

function NowMs: Int64;
begin
   if Assigned(MmttyLinkClock) then
      begin
      Result := MmttyLinkClock();
      end
   else
      begin
      Result := Int64(GetTickCount64);
      end;
end;

{$IFDEF WINDOWS}

const
   HANDSHAKE_TIMER_ID = 1;
   HANDSHAKE_TIMER_MS = 1000;

function HandshakeStateName(aState: TMmttyHandshakeState): string;
begin
   case aState of
      mhsIdle:      Result := 'idle';
      mhsLaunching: Result := 'launching';
      mhsConnected: Result := 'connected';
      mhsFailed:    Result := 'failed';
      else          Result := 'unknown';
   end;
end;

function HandshakeMessageName(aWParam: PtrUInt): string;
begin
   if aWParam = TXM_THREAD then
      begin
      Result := 'TXM_THREAD';
      end
   else if aWParam = TXM_HANDLE then
      begin
      Result := 'TXM_HANDLE';
      end
   else if aWParam = TXM_START then
      begin
      Result := 'TXM_START';
      end
   else
      begin
      Result := 'TXM_$' + IntToHex(aWParam, 4);
      end;
end;

(* RXM_PTT's lParam in words, for the log. *)
function PttRequestName(aLParam: PtrInt): string;
begin
   case LongWord(aLParam) of
      RXM_PTT_SWITCH_TO_RX_IMMEDIATELY:                          Result := 'switch to RX immediately';
      RXM_PTT_SWITCH_TO_RX_AFTER_THE_TRANSMISSION_IS_COMPLETED:  Result := 'switch to RX after the transmission is complete';
      RXM_PTT_SWITCH_TO_TX:                                      Result := 'switch to TX';
      RXM_PTT_CLEAR_THE_TX_BUFFER:                               Result := 'clear the TX buffer';
      else                                                       Result := 'value $' + IntToHex(aLParam, 1);
   end;
end;

type
   TMmttyLinkObject = class
   private
      FWindow:     PtrUInt;
      FMessageId:  Cardinal;
      FHandshake:  TMmttyHandshake;
      FSnapshot:   TMmttySnapshot;
      FSnapLock:   TRTLCriticalSection;
      FHaveSnap:   boolean;
      FMapping:    THandle;
      FView:       PMMTTYShared;
      FShared:     TMmttySharedState;
      FTitle:      AnsiString;
      FTimerOn:    boolean;
      procedure CreateShared(aOwnsPttPort: boolean);
      procedure ReleaseShared;
      procedure StartTimer;
      procedure StopTimer;
      procedure HandleMmtty(aWParam: PtrUInt; aLParam32: LongWord);
      procedure HandleTimer;
      procedure CaptureShared;
      function  SenderProcessId(aLParam32: LongWord): LongWord;
   public
      constructor Create;
      destructor Destroy; override;
      procedure WndProc(var aMessage: TLMessage);
      function  Open(const aTitle: AnsiString; aOwnsPttPort: boolean): PtrUInt;
      procedure ProcessStarted(aProcessId: LongWord);
      function  Post(aWParam: PtrUInt; aLParam: PtrInt): boolean;
      function  UpdatePorts(aOwnsPttPort: boolean): boolean;
      function  Snapshot(aInto: TMmttySnapshot): boolean;
      function  Close(aProcessExited: boolean): boolean;
      procedure ExitNow;
      property Window: PtrUInt read FWindow;
      property MessageId: Cardinal read FMessageId;
      property Handshake: TMmttyHandshake read FHandshake;
      property SharedState: TMmttySharedState read FShared;
   end;

var
   GLink: TMmttyLinkObject = nil;

function Link: TMmttyLinkObject;
begin
   if GLink = nil then
      begin
      GLink := TMmttyLinkObject.Create;
      end;
   Result := GLink;
end;

constructor TMmttyLinkObject.Create;
begin
   inherited Create;
   InitCriticalSection(FSnapLock);
   FHandshake := TMmttyHandshake.Create;
   FSnapshot := TMmttySnapshot.Create;
   FShared := mssNone;
end;

destructor TMmttyLinkObject.Destroy;
begin
   FHandshake.Free;
   FSnapshot.Free;
   DoneCriticalSection(FSnapLock);
   inherited Destroy;
end;

procedure TMmttyLinkObject.StartTimer;
begin
   if (FWindow <> 0) and not FTimerOn then
      begin
      FTimerOn := Windows.SetTimer(FWindow, HANDSHAKE_TIMER_ID, HANDSHAKE_TIMER_MS, nil) <> 0;
      end;
end;

procedure TMmttyLinkObject.StopTimer;
begin
   if FTimerOn then
      begin
      Windows.KillTimer(FWindow, HANDSHAKE_TIMER_ID);
      FTimerOn := False;
      end;
end;

(* The process that owns a window MMTTY named in TXM_HANDLE, or 0 when the
  handle is not a window (the check then proves nothing and the handshake
  accepts it). *)
function TMmttyLinkObject.SenderProcessId(aLParam32: LongWord): LongWord;
var
   pid: DWORD;
begin
   pid := 0;
   Windows.GetWindowThreadProcessId(MmttyHandleFromLParam(aLParam32), @pid);
   Result := pid;
end;

procedure TMmttyLinkObject.CreateShared(aOwnsPttPort: boolean);
var
   err: DWORD;
begin
   if FShared = mssOurs then
      begin
      (* The same block, for the next launch: zero the flags and the readings
        and write the ports again.  The process that used it has exited. *)
      FView^ := Default(TMMTTYShared);
      MmttyFillPorts(FView, FTitle, aOwnsPttPort);
      Exit;
      end;

   FShared := mssNone;
   (* PAnsiChar: MMTTY opens the mapping by an ANSI name.  INVALID_HANDLE_VALUE
     is the paging file, as the original's sample (HANDLE(0xffffffff)). *)
   FMapping := Windows.CreateFileMappingA(INVALID_HANDLE_VALUE, nil, PAGE_READWRITE,
                                          0, MMTTY_SHARED_SIZE, PAnsiChar(MMTTY_SHARED_NAME));
   err := Windows.GetLastError;   (* THE INSTANT IT RETURNS *)
   if FMapping = 0 then
      begin
      FShared := mssFailed;
      Say(mllWarn, '[MMTTY] the shared memory could not be created (error ' + IntToStr(err)
                   + '); running without FFT, XY or status data');
      Exit;
      end;
   if err = ERROR_ALREADY_EXISTS then
      begin
      (* Another program (or another TR4W) owns "MMTTY", possibly an older and
        smaller one.  Not ours: no zero fill, no read, no write. *)
      Windows.CloseHandle(FMapping);
      FMapping := 0;
      FShared := mssForeign;
      Say(mllWarn, '[MMTTY] a shared memory named MMTTY already exists (another program '
                   + 'owns it); running without shared data, so no FFT, XY or status');
      Exit;
      end;
   FView := PMMTTYShared(Windows.MapViewOfFile(FMapping, FILE_MAP_WRITE, 0, 0, 0));
   if FView = nil then
      begin
      err := Windows.GetLastError;
      Windows.CloseHandle(FMapping);
      FMapping := 0;
      FShared := mssFailed;
      Say(mllWarn, '[MMTTY] the shared memory could not be mapped (error ' + IntToStr(err)
                   + '); running without shared data');
      Exit;
      end;
   FView^ := Default(TMMTTYShared);
   MmttyFillPorts(FView, FTitle, aOwnsPttPort);
   FShared := mssOurs;
end;

procedure TMmttyLinkObject.ReleaseShared;
begin
   if FView <> nil then
      begin
      Windows.UnmapViewOfFile(FView);
      FView := nil;
      end;
   if FMapping <> 0 then
      begin
      Windows.CloseHandle(FMapping);
      FMapping := 0;
      end;
   FShared := mssNone;
   EnterCriticalSection(FSnapLock);
   try
      FSnapshot.Clear;
      FHaveSnap := False;
   finally
      LeaveCriticalSection(FSnapLock);
   end;
end;

function TMmttyLinkObject.Open(const aTitle: AnsiString; aOwnsPttPort: boolean): PtrUInt;
begin
   Result := 0;
   if GetCurrentThreadId <> MainThreadID then
      begin
      (* The window's handler runs on the thread that created it; it must be
        the one that pumps messages. *)
      Say(mllError, '[MMTTY] the link window must be opened on the main thread');
      Exit;
      end;
   FTitle := aTitle;
   if FWindow = 0 then
      begin
      (* Registered once; the same id every time. *)
      FMessageId := Windows.RegisterWindowMessageA(PAnsiChar(MMTTY_MESSAGE_NAME));
      FWindow := PtrUInt(LCLIntf.AllocateHWnd(WndProc));
      if FWindow = 0 then
         begin
         Say(mllError, '[MMTTY] the link window could not be created');
         Exit;
         end;
      end;
   CreateShared(aOwnsPttPort);
   Result := FWindow;
end;

procedure TMmttyLinkObject.ProcessStarted(aProcessId: LongWord);
begin
   FHandshake.Start(NowMs, aProcessId);
   StartTimer;
end;

function TMmttyLinkObject.Post(aWParam: PtrUInt; aLParam: PtrInt): boolean;
begin
   Result := False;
   if FMessageId = 0 then
      begin
      Exit;
      end;
   if FHandshake.PeerWindow <> 0 then
      begin
      Result := Windows.PostMessage(FHandshake.PeerWindow, FMessageId,
                                    WPARAM(aWParam), LPARAM(aLParam));
      if aWParam = RXM_PTT then
         begin
         Say(mllInfo, '[MMTTY] RXM_PTT sent: ' + PttRequestName(aLParam)
                      + ' (posted: ' + BoolToStr(Result, True) + ')');
         end
      else if aWParam = RXM_EXIT then
         begin
         Say(mllInfo, '[MMTTY] RXM_EXIT sent to MMTTY window $' + IntToHex(FHandshake.PeerWindow, 1)
                      + ' (posted: ' + BoolToStr(Result, True) + ')');
         end;
      Exit;
      end;
   (* MMTTY ACCEPTS A THREAD MESSAGE TOO (the original): when it has told us
     its thread but its window never reached us, RXM_EXIT still gets there.
     Nothing else is sent that way -- a thread message is not addressed to a
     window we have checked. *)
   if (aWParam = RXM_EXIT) and (FHandshake.ThreadId <> 0) then
      begin
      Result := Windows.PostThreadMessage(FHandshake.ThreadId, FMessageId,
                                          WPARAM(aWParam), LPARAM(aLParam));
      Say(mllInfo, '[MMTTY] RXM_EXIT sent to MMTTY thread ' + IntToStr(FHandshake.ThreadId)
                   + ' (its window never reached us; posted: ' + BoolToStr(Result, True) + ')');
      end;
end;

function TMmttyLinkObject.UpdatePorts(aOwnsPttPort: boolean): boolean;
begin
   Result := False;
   if (FShared <> mssOurs) or (FView = nil) then
      begin
      Exit;
      end;
   MmttyFillPorts(FView, FTitle, aOwnsPttPort);
   Post(RXM_UPDATECOM, 0);
   Result := True;
end;

function TMmttyLinkObject.Snapshot(aInto: TMmttySnapshot): boolean;
begin
   Result := False;
   if aInto = nil then
      begin
      Exit;
      end;
   EnterCriticalSection(FSnapLock);
   try
      if FHaveSnap then
         begin
         aInto.Assign(FSnapshot);
         Result := True;
         end;
   finally
      LeaveCriticalSection(FSnapLock);
   end;
end;

(* TXM_LEVEL is the tick on which MMTTY has updated the arrays (the original). *)
procedure TMmttyLinkObject.CaptureShared;
begin
   if (FShared <> mssOurs) or (FView = nil) then
      begin
      Exit;
      end;
   EnterCriticalSection(FSnapLock);
   try
      FHaveSnap := MmttyCaptureShared(FView, FSnapshot) or FHaveSnap;
   finally
      LeaveCriticalSection(FSnapLock);
   end;
end;

procedure TMmttyLinkObject.HandleMmtty(aWParam: PtrUInt; aLParam32: LongWord);
var
   action: TMmttyHandshakeAction;
   stateBefore: TMmttyHandshakeState;
begin
   (* Only MMTTY -> app messages: anything below $8000 is another program's
     request to its own MMTTY that happened to reach a broadcast. *)
   if aWParam < TXM_HANDLE then
      begin
      Exit;
      end;

   (* NOTHING LAUNCHED, NOTHING EXPECTED: an MMTTY the operator started by
     hand broadcasts to every window that registered the message, ours too.
     Its text is not ours to show and its handle is not ours to answer. *)
   if FHandshake.State = mhsIdle then
      begin
      if MmttyClassifyTxm(aWParam) = mtkHandshake then
         begin
         Say(mllDebug, '[MMTTY] ' + HandshakeMessageName(aWParam)
                       + ' ignored: no MMTTY was launched by TR4W (state ' + HandshakeStateName(FHandshake.State) + ')');
         end;
      Exit;
      end;

   if MmttyClassifyTxm(aWParam) = mtkHandshake then
      begin
      stateBefore := FHandshake.State;
      if aWParam = TXM_HANDLE then
         begin
         action := FHandshake.Receive(aWParam, aLParam32, SenderProcessId(aLParam32));
         end
      else
         begin
         action := FHandshake.Receive(aWParam, aLParam32, 0);
         end;
      if action = mhaIgnored then
         begin
         Say(mllWarn, '[MMTTY] a message from a program that is not the one TR4W started '
                      + 'was ignored (wParam $' + IntToHex(aWParam, 4) + ')');
         Exit;
         end;
      if aWParam = TXM_THREAD then
         begin
         Say(mllInfo, '[MMTTY] TXM_THREAD received: MMTTY thread id ' + IntToStr(aLParam32));
         end
      else if aWParam = TXM_START then
         begin
         Say(mllInfo, '[MMTTY] TXM_START received: MMTTY has started (nothing to answer)');
         end;
      if (aWParam <> TXM_HANDLE) and (stateBefore <> mhsLaunching) then
         begin
         Say(mllDebug, '[MMTTY] ' + HandshakeMessageName(aWParam)
                       + ' arrived out of order (state ' + HandshakeStateName(stateBefore) + ')');
         end;
      if action = mhaReplyHandle then
         begin
         (* ON EVERY TXM_HANDLE: MMTTY never changes its window, and the
           original says to answer each one, so a repeat is answered too. *)
         StopTimer;
         if stateBefore = mhsLaunching then
            begin
            Say(mllInfo, '[MMTTY] TXM_HANDLE received: MMTTY window $' + IntToHex(FHandshake.PeerWindow, 1)
                         + '; answering with RXM_HANDLE, TR4W window $' + IntToHex(FWindow, 1));
            end
         else
            begin
            Say(mllDebug, '[MMTTY] TXM_HANDLE received again (state ' + HandshakeStateName(stateBefore)
                          + '): MMTTY window $' + IntToHex(FHandshake.PeerWindow, 1)
                          + '; answering with RXM_HANDLE, TR4W window $' + IntToHex(FWindow, 1));
            end;
         Post(RXM_HANDLE, MmttyLParamFromHandle(FWindow));
         Say(mllInfo, '[MMTTY] linked: MMTTY window $' + IntToHex(FHandshake.PeerWindow, 1)
                      + ', thread ' + IntToStr(FHandshake.ThreadId)
                      + ', reply number ' + IntToStr(FHandshake.Replies));
         end;
      end
   else if MmttyClassifyTxm(aWParam) = mtkLevel then
      begin
      CaptureShared;
      end;

   if Assigned(MmttyLinkOnMessage) then
      begin
      MmttyLinkOnMessage(aWParam, aLParam32);
      end;
end;

procedure TMmttyLinkObject.HandleTimer;
begin
   if FHandshake.Tick(NowMs) then
      begin
      StopTimer;
      (* Reported, not repaired: MMTTY quits itself when it gets no reply, and
        a process TR4W did not start is never killed here. *)
      Say(mllError, '[MMTTY] no TXM_HANDLE arrived within '
                    + IntToStr(MMTTY_HANDSHAKE_TIMEOUT_MS div 1000)
                    + ' seconds of its start and MMTTY was not killed; the link failed (thread id '
                    + IntToStr(FHandshake.ThreadId) + ', start notice seen: '
                    + BoolToStr(FHandshake.StartSeen, True) + ')');
      end;
end;

(* THE LCL CALLS THIS FOR EVERY MESSAGE OF THE WINDOW, then DefWindowProc
  itself.  A bare stdcall callback is behind it with no net of the LCL's, so
  nothing may escape. *)
procedure TMmttyLinkObject.WndProc(var aMessage: TLMessage);
begin
   try
      if (FMessageId <> 0) and (aMessage.Msg = FMessageId) then
         begin
         HandleMmtty(PtrUInt(aMessage.WParam), MmttyMaskLParam(PtrInt(aMessage.LParam)));
         end
      else if (aMessage.Msg = WM_TIMER) and (PtrUInt(aMessage.WParam) = HANDSHAKE_TIMER_ID) then
         begin
         HandleTimer;
         end;
   except
      on E: Exception do
         begin
         Say(mllError, '[MMTTY] link message failed: ' + E.ClassName + ': ' + E.Message);
         end;
   end;
end;

function TMmttyLinkObject.Close(aProcessExited: boolean): boolean;
begin
   if (not aProcessExited) and ((FView <> nil) or (FWindow <> 0)) then
      begin
      Say(mllInfo, '[MMTTY] the program has not exited: the link window and the shared memory are kept');
      Result := False;
      Exit;
      end;
   StopTimer;
   FHandshake.Stop;
   ReleaseShared;
   if FWindow <> 0 then
      begin
      LCLIntf.DeallocateHWnd(FWindow);
      FWindow := 0;
      end;
   Result := True;
end;

(* The last request: the finalization path.  No wait, no unmapping (the
  process is ending and the system closes both). *)
procedure TMmttyLinkObject.ExitNow;
begin
   StopTimer;
   Post(RXM_EXIT, 0);
end;

function MmttyLinkOpen(const aTitle: AnsiString; aOwnsPttPort: boolean): PtrUInt;
begin
   Result := Link.Open(aTitle, aOwnsPttPort);
end;

procedure MmttyLinkProcessStarted(aProcessId: LongWord);
begin
   Link.ProcessStarted(aProcessId);
end;

function MmttyLinkState: TMmttyHandshakeState;
begin
   if GLink = nil then
      begin
      Result := mhsIdle;
      end
   else
      begin
      Result := GLink.Handshake.State;
      end;
end;

function MmttyLinkPeerWindow: PtrUInt;
begin
   if GLink = nil then
      begin
      Result := 0;
      end
   else
      begin
      Result := GLink.Handshake.PeerWindow;
      end;
end;

function MmttyLinkWindow: PtrUInt;
begin
   if GLink = nil then
      begin
      Result := 0;
      end
   else
      begin
      Result := GLink.Window;
      end;
end;

function MmttyLinkMessageId: Cardinal;
begin
   if GLink = nil then
      begin
      Result := 0;
      end
   else
      begin
      Result := GLink.MessageId;
      end;
end;

function MmttyLinkSharedState: TMmttySharedState;
begin
   if GLink = nil then
      begin
      Result := mssNone;
      end
   else
      begin
      Result := GLink.SharedState;
      end;
end;

function MmttyLinkPost(aWParam: PtrUInt; aLParam: PtrInt): boolean;
begin
   if GLink = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := GLink.Post(aWParam, aLParam);
      end;
end;

function MmttyLinkRequestExit: boolean;
begin
   Result := MmttyLinkPost(RXM_EXIT, 0);
end;

function MmttyLinkUpdatePorts(aOwnsPttPort: boolean): boolean;
begin
   if GLink = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := GLink.UpdatePorts(aOwnsPttPort);
      end;
end;

function MmttyLinkSnapshot(aInto: TMmttySnapshot): boolean;
begin
   if GLink = nil then
      begin
      Result := False;
      end
   else
      begin
      Result := GLink.Snapshot(aInto);
      end;
end;

function MmttyLinkClose(aProcessExited: boolean): boolean;
begin
   if GLink = nil then
      begin
      Result := True;
      end
   else
      begin
      Result := GLink.Close(aProcessExited);
      end;
end;

initialization

finalization
   (* THE LAST CHANCE TO TELL MMTTY TO QUIT, on every path that runs
     finalization -- a normal exit and an unhandled exception.  A hard kill
     of TR4W runs none of this (see the unit header). *)
   if GLink <> nil then
      begin
      try
         GLink.ExitNow;
      except
         on E: Exception do
            begin
            (* nothing left to tell anyone *)
            end;
      end;
      (* The window is left to the process' end: the widget set may already be
        finalized, and DeallocateHWnd needs it. *)
      FreeAndNil(GLink);
      end;

{$ELSE}

(* NO MMTTY OFF WINDOWS: every call is "no link" and the state is idle. *)

function MmttyLinkOpen(const aTitle: AnsiString; aOwnsPttPort: boolean): PtrUInt;
begin
   Result := 0;
end;

procedure MmttyLinkProcessStarted(aProcessId: LongWord);
begin
end;

function MmttyLinkState: TMmttyHandshakeState;
begin
   Result := mhsIdle;
end;

function MmttyLinkPeerWindow: PtrUInt;
begin
   Result := 0;
end;

function MmttyLinkWindow: PtrUInt;
begin
   Result := 0;
end;

function MmttyLinkMessageId: Cardinal;
begin
   Result := 0;
end;

function MmttyLinkSharedState: TMmttySharedState;
begin
   Result := mssNone;
end;

function MmttyLinkPost(aWParam: PtrUInt; aLParam: PtrInt): boolean;
begin
   Result := False;
end;

function MmttyLinkRequestExit: boolean;
begin
   Result := False;
end;

function MmttyLinkUpdatePorts(aOwnsPttPort: boolean): boolean;
begin
   Result := False;
end;

function MmttyLinkSnapshot(aInto: TMmttySnapshot): boolean;
begin
   Result := False;
end;

function MmttyLinkClose(aProcessExited: boolean): boolean;
begin
   Result := True;
end;

{$ENDIF}

end.
