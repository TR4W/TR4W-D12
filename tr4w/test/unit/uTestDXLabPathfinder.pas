unit uTestDXLabPathfinder;
{$I ..\..\src\tr4w.inc}

(* THE DXLAB LINK MUST NOT HOLD TR4W UP (issue 252). DDE asks every window on
  the desktop and waits for each, so one program that does not answer used to
  delay the main window by many seconds. The test makes such a window, and then
  sends a call the way SpotCollector does.

  The services have names of their own here, so a DXLab program or a TR4W
  running on this machine is neither found nor told anything. *)

interface

uses
   uTR4WTestFramework;

type
   TDXLabPathfinderTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      procedure Test_AStuckProgramHoldsNothingUp;
      procedure Test_ACallFromSpotCollectorArrives;
   end;

implementation

uses
   {$IFDEF WINDOWS}Windows,{$ENDIF}
   Classes, SysUtils, Forms, uDXLabPathfinder;

{$IFDEF WINDOWS}
(* The client half of DDE, which SpotCollector plays. There is no RTL wrapper;
  the unit under test declares its own for the same reason. *)
function DdeInitializeA(var pidInst: DWORD; pfnCallback: Pointer; afCmd, ulRes: DWORD): UINT;
   stdcall; external 'user32.dll';
function DdeUninitialize(idInst: DWORD): BOOL; stdcall; external 'user32.dll';
function DdeCreateStringHandleA(idInst: DWORD; psz: PAnsiChar; iCodePage: integer): THandle;
   stdcall; external 'user32.dll';
function DdeConnect(idInst: DWORD; hszService, hszTopic: THandle; pCC: Pointer): THandle;
   stdcall; external 'user32.dll';
function DdeNameService(idInst: DWORD; hsz1, hsz2: THandle; afCmd: UINT): THandle;
   stdcall; external 'user32.dll';
function DdeDisconnect(hConv: THandle): BOOL; stdcall; external 'user32.dll';
function DdeClientTransaction(pData: Pointer; cbData: DWORD; hConv, hszItem: THandle;
   wFmt, wType: UINT; dwTimeout: DWORD; pdwResult: PDWORD): THandle;
   stdcall; external 'user32.dll';

type
   (* A program that has stopped answering: a DDE server, so Windows gives it a
     window that is asked, whose thread never reads its messages until it is let
     go. *)
   TStuckWindow = class(TThread)
   protected
      procedure Execute; override;
   public
      Ready, Release: PRTLEvent;
   end;

var
   Arrived: string;

(* DDEML calls every instance back, a client's too; nil is a crash. *)
function ClientCallback(uType, uFmt: UINT; hConv, hsz1, hsz2, hData: THandle;
   dwData1, dwData2: PtrUInt): THandle; stdcall;
begin
   Result := 0;
end;

procedure NoteCall(const aCall: string);
begin
   Arrived := aCall;
end;

procedure TStuckWindow.Execute;
var
   inst: DWORD;
   service: THandle;
begin
   inst := 0;
   DdeInitializeA(inst, @ClientCallback, 0, 0);
   service := DdeCreateStringHandleA(inst, 'TR4WTestStuckProgram', 1004 (* CP_WINANSI *));
   DdeNameService(inst, service, 0, 1 (* DNS_REGISTER *));
   RTLEventSetEvent(Ready);
   RTLEventWaitFor(Release, 60000);
   DdeUninitialize(inst);
end;

(* How long one DdeConnect takes now, in ms, to a service nobody has. *)
function ConnectMs: QWord;
var
   inst: DWORD;
   service: THandle;
   began: QWord;
begin
   inst := 0;
   DdeInitializeA(inst, @ClientCallback, $00000010 (* APPCMD_CLIENTONLY *), 0);
   service := DdeCreateStringHandleA(inst, 'TR4WTestNoSuchService', 1004 (* CP_WINANSI *));
   began := GetTickCount64;
   DdeConnect(inst, service, service, nil);
   Result := GetTickCount64 - began;
   DdeUninitialize(inst);
end;

procedure TDXLabPathfinderTests.Test_AStuckProgramHoldsNothingUp;
var
   stuck: TStuckWindow;
   began: QWord;
begin
   BeginTest('Test_AStuckProgramHoldsNothingUp');
   stuck := TStuckWindow.Create(True);
   stuck.Ready := RTLEventCreate;
   stuck.Release := RTLEventCreate;
   stuck.Start;
   try
      RTLEventWaitFor(stuck.Ready, 5000);
      began := ConnectMs;
      CheckTrue(began > 250, 'the stand-in really holds a connect up: ' + IntToStr(began) + ' ms');
      began := GetTickCount64;
      CheckTrue(StartDXLabPathfinder, 'started');
      CheckTrue(GetTickCount64 - began < 250, 'starting does not wait for the stuck program: '
                + IntToStr(GetTickCount64 - began) + ' ms');
      Sleep(200);
      began := GetTickCount64;
      StopDXLabPathfinder;
      CheckTrue(GetTickCount64 - began < 1500, 'nor does closing: '
                + IntToStr(GetTickCount64 - began) + ' ms');
      CheckFalse(IsDXLabPathfinderRunning, 'stopped');
   finally
      RTLEventSetEvent(stuck.Release);
      stuck.WaitFor;
      RTLEventDestroy(stuck.Ready);
      RTLEventDestroy(stuck.Release);
      stuck.Free;
   end;
end;

procedure TDXLabPathfinderTests.Test_ACallFromSpotCollectorArrives;
const
   XTYP_EXECUTE = $4050;
var
   inst: DWORD;
   service, conversation: THandle;
   command: AnsiString;
   deadline: QWord;
begin
   BeginTest('Test_ACallFromSpotCollectorArrives');
   Arrived := '';
   StartDXLabPathfinder;
   inst := 0;
   DdeInitializeA(inst, @ClientCallback, $00000010 (* APPCMD_CLIENTONLY *), 0);
   try
      service := DdeCreateStringHandleA(inst, PAnsiChar(PathfinderService), 1004 (* CP_WINANSI *));
      conversation := 0;
      deadline := GetTickCount64 + 30000;
      while (conversation = 0) and (GetTickCount64 < deadline) do
         begin
         conversation := DdeConnect(inst, service, service, nil);
         Application.ProcessMessages;
         Sleep(20);
         end;
      CheckTrue(conversation <> 0, 'TR4W answers as Pathfinder');
      command := '002getqslinfo<callsign:4>AK7G' + #0;
      CheckTrue(DdeClientTransaction(PAnsiChar(command), Length(command), conversation,
                                     0, 0, XTYP_EXECUTE, 30000, nil) <> 0, 'and takes the command');
      deadline := GetTickCount64 + 30000;
      while (Arrived = '') and (GetTickCount64 < deadline) do
         begin
         Application.ProcessMessages;
         Sleep(10);
         end;
      CheckEquals('AK7G', Arrived, 'the call reaches the main thread');
      DdeDisconnect(conversation);
   finally
      DdeUninitialize(inst);
      StopDXLabPathfinder;
   end;
   CheckFalse(IsDXLabPathfinderRunning, 'stopped');
end;
{$ELSE}
procedure TDXLabPathfinderTests.Test_AStuckProgramHoldsNothingUp;
begin
   BeginTest('Test_AStuckProgramHoldsNothingUp');
   CheckFalse(StartDXLabPathfinder, 'DDE is Windows only');
end;

procedure TDXLabPathfinderTests.Test_ACallFromSpotCollectorArrives;
begin
   BeginTest('Test_ACallFromSpotCollectorArrives');
   CheckFalse(IsDXLabPathfinderRunning, 'DDE is Windows only');
end;
{$ENDIF}

procedure TDXLabPathfinderTests.RunAllTests;
begin
   PathfinderService := 'TR4WTestPathfinder' + AnsiString(IntToStr(GetProcessID));
   SpotCollectorService := 'TR4WTestSpotCollector' + AnsiString(IntToStr(GetProcessID));
   {$IFDEF WINDOWS}
   OnSpotCollectorCall := NoteCall;
   {$ENDIF}
   try
      Test_ACallFromSpotCollectorArrives;
      Test_AStuckProgramHoldsNothingUp;
   finally
      OnSpotCollectorCall := nil;
      PathfinderService := 'Pathfinder';
      SpotCollectorService := 'SpotCollector';
   end;
end;

end.
