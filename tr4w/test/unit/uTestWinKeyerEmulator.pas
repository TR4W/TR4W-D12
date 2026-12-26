unit uTestWinKeyerEmulator;
{$I ..\..\src\tr4w.inc}

(* TR4W'S OWN WINKEYER CODE AGAINST THE EMULATOR (NY4I, 2026-12-25: "to run the
  emulator and pass the command to use the wk3_peer").

  THE TEST STARTS tools/winkey_peer/wk3_peer.py ITSELF, on a free port, and gives
  its number to NewWinKeyerPort as the command line would. So every run of the
  suite has it, on every platform, and no build script knows of it. From there it is
  the shipped code: wkOpen, its reader thread, the keyer adapter, the lost port.

  No serial port is opened and nothing is keyed: COM251 is only a name.

  PYTHON IS NOT NEEDED TO BUILD TR4W, so without it this says SKIPPED -- but a build
  server has it, and there a missing one fails (the CI variable). *)

interface

uses
   SysUtils, Classes, Process,
   uTR4WTestFramework;

type
   TWinKeyerEmulatorTests = class(TTestCase)
   private
      FPython:   string;
      FTcpPort:  Word;
      FRecord:   string;       (* what the emulator received and answered *)
      FEmulator: TProcess;
      function  FindPython: string;
      function  FreeTcpPort: Word;
      procedure StartEmulator;
      procedure StopEmulator;
      function  OpenKeyer(out aReason: string): boolean;
      function  Received: string;
   protected
      procedure Test_OpenSendLoseAndOpenAgain;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   IdTCPServer,
   VC, Tree, LogRadio, LogWind, LogCW,
   uKeyerState,
   uCWKeyerBase,
   uWinKey,
   uWinKeyerPorts,
   uWinKeyerCheck,
   uPlatformProcess;

const
   PORT_NAME = 'COM251';

type
   TCondition = function: boolean;

function IsBusy: boolean;
begin
   Result := wkBUSY;
end;

function IsIdle: boolean;
begin
   Result := not wkBUSY;
end;

function PotWasRead: boolean;
begin
   Result := CodeSpeed = 18;      (* the emulator's pot: step 8, and TR4W's minimum of 10 *)
end;

function IsClosed: boolean;
begin
   Result := not wkActive;
end;

function WaitFor(const aCondition: TCondition; aMs: integer): boolean;
var
   started: QWord;
begin
   started := GetTickCount64;
   Result := aCondition();
   while (not Result) and (GetTickCount64 - started < QWord(aMs)) do
      begin
      Sleep(5);
      Result := aCondition();
      end;
end;

function TWinKeyerEmulatorTests.FindPython: string;
const
   {$IFDEF WINDOWS}
   NAMES: array[0..0] of string = ('python.exe');
   {$ELSE}
   NAMES: array[0..1] of string = ('python3', 'python');
   {$ENDIF}
var
   i: integer;
begin
   Result := '';
   for i := Low(NAMES) to High(NAMES) do
      begin
      if Result = '' then
         begin
         Result := string(ExeSearch(AnsiString(NAMES[i]), AnsiString(GetEnvironmentVariable('PATH'))));
         end;
      end;
end;

function TWinKeyerEmulatorTests.FreeTcpPort: Word;
var
   server: TIdTCPServer;
begin
   server := TIdTCPServer.Create(nil);
   try
      with server.Bindings.Add do
         begin
         IP := '127.0.0.1';
         Port := 0;
         end;
      server.OnExecute := nil;
      server.Bindings[0].AllocateSocket;
      server.Bindings[0].Bind;
      Result := server.Bindings[0].Port;
      server.Bindings[0].CloseSocket;
   finally
      server.Free;
   end;
end;

procedure TWinKeyerEmulatorTests.StartEmulator;
var
   script: string;
begin
   script := ExpandFileName(ExtractFilePath(ParamStr(0)) + '../../../tools/winkey_peer/wk3_peer.py');
   CheckTrue(FileExists(script), 'the emulator is there: ' + script);
   (* --stop-after: it ends by itself if this program dies. *)
   FEmulator := StartOwnedProgram(FPython, [script, '--port', string(IntToStr(FTcpPort)),
                                            '--record', FRecord, '--stop-after', '120']);
end;

procedure TWinKeyerEmulatorTests.StopEmulator;
begin
   if FEmulator <> nil then
      begin
      TerminateOwnedProgram(FEmulator);
      FEmulator.WaitOnExit;
      FreeOwnedProgram(FEmulator);
      end;
end;

(* Tries until the emulator listens: Python takes a moment to start. *)
function TWinKeyerEmulatorTests.OpenKeyer(out aReason: string): boolean;
var
   started: QWord;
begin
   started := GetTickCount64;
   repeat
      if WinKeyPort = nil then
         begin
         WinKeyPort := NewWinKeyerPort(PORT_NAME,
                                       ['--winkeyer-test-port', string(IntToStr(FTcpPort))], aReason);
         end;
      Result := wkOpen(aReason);
      if not Result then
         begin
         Sleep(100);
         end;
   until Result or (GetTickCount64 - started > 20000);
end;

(* Every byte the emulator was sent, in hexadecimal. The file is opened with nothing
  denied: the emulator may be writing to it, and a write that is refused ends it. *)
function TWinKeyerEmulatorTests.Received: string;
const
   KEY = '"rx": "';
var
   source: TFileStream;
   lines: TStringList;
   i: integer;
   line: string;
begin
   Result := '';
   lines := TStringList.Create;
   try
      source := TFileStream.Create(FRecord, fmOpenRead or fmShareDenyNone);
      try
         lines.LoadFromStream(source);
      finally
         source.Free;
      end;
      for i := 0 to lines.Count - 1 do
         begin
         line := string(lines[i]);
         line := Copy(line, Pos(KEY, line) + Length(KEY), MaxInt);
         Result := Result + Copy(line, 1, Pos('"', line) - 1);
         end;
   finally
      lines.Free;
   end;
end;

procedure TWinKeyerEmulatorTests.Test_OpenSendLoseAndOpenAgain;
var
   savedSettings: TWinKeySettings;
   savedSpeed, savedShown, savedMemory: integer;
   savedBusy: boolean;
   family, version: integer;
   sidetone: TWKSidetoneFrequency;
   reason: string;
   started: QWord;
   says: string;
begin
   BeginTest('Test_OpenSendLoseAndOpenAgain');
   FPython := FindPython;
   if FPython = '' then
      begin
      WriteLn('  SKIPPED -- no Python on PATH: the WinKeyer emulator was not run');
      CheckEquals('', string(GetEnvironmentVariable('CI')), 'a build server must have Python for the WinKeyer emulator');
      Exit;
      end;

   savedSettings := WinKeySettings;
   savedSpeed    := CodeSpeed;
   savedShown    := DisplayedCodeSpeed;
   savedMemory   := ActiveRadioPtr.SpeedMemory;
   savedBusy     := wkBUSY;
   FTcpPort := FreeTcpPort;
   FRecord  := string(GetTempFileName(GetTempDir(False), 'wkr'));
   try
      CheckTrue(WinKeyPort = nil, 'no keyer is open before the test');
      WinKeySettings.wksWinKey2Enable   := True;
      WinKeySettings.wksWinKey2Port     := NoPort;
      WinKeySettings.wksWinKey2PortName := PORT_NAME;
      WinKeySettings.wksSidetoneStated  := False;
      WinKeySettings.wksTimingsStated   := [wtTail];
      wkSetTiming(wtTail, 7);
      WinKeySettings.wksIgnoreSpeedSpot := False;
      WinKeySettings.wksKeysRadio1      := True;
      WinKeySettings.wksKeysRadio2      := True;
      CodeSpeed := 25;

      StartEmulator;
      CheckTrue(OpenKeyer(reason), 'opened; the reason if not: ' + reason);
      if not wkActive then
         begin
         Exit;
         end;
      KeyerState.GetIdentity(family, version);
      CheckEquals('WK3 v31', UnicodeFormat('WK%d v%d', [family, version]), 'what it says it is');
      CheckTrue(wkOwnSidetone(PORT_NAME, sidetone) and (sidetone = stf500),
                'the keyer''s own sidetone was read from its memory');
      (* THE EDITOR'S TEST BUTTON (issue 564) does not open a second time what is open. *)
      CheckTrue(CheckWinKeyer(PORT_NAME, ['--winkeyer-test-port', string(IntToStr(FTcpPort))], says), says);
      CheckEquals('WinKeyer 3, version 31, on ' + PORT_NAME + ' is connected and in use by TR4W.', says,
                  'the test of a keyer in use');
      CheckTrue(WaitFor(PotWasRead, 2000), 'the pot sets the speed: ' + string(IntToStr(CodeSpeed)));
      (* Weight, lead-in, tail, the pot's two, first extension, compensation, 18,
        switchpoint, ratio: the keyer's own, but for the tail that was chosen.
        They went out before the pot was asked. *)
      CheckTrue(Pos('3702070a280405122d34', Received) > 0,
                'the keyer got its own numbers back and the tail that was chosen: ' + Received);

      KeyerWinKey.SetSpeed(50);
      KeyerWinKey.SendString('CQ TEST', 0);
      CheckTrue(WaitFor(IsBusy, 2000), 'busy while it sends');
      CheckTrue(WaitFor(IsIdle, 10000), 'idle at the end');
      CheckTrue(Pos('0232', Received) > 0, 'the speed reached the keyer: ' + Received);
      CheckTrue(Pos('43512054455354', Received) > 0, 'and the text, in order: ' + Received);

      (* About fourteen seconds of CW, stopped at once. *)
      KeyerWinKey.SendString('PARIS PARIS PARIS PARIS PARIS PARIS PARIS PARIS PARIS PARIS PARIS PARIS', 0);
      CheckTrue(WaitFor(IsBusy, 2000), 'busy with a long message');
      started := GetTickCount64;
      wkClearBuffer;
      CheckTrue(WaitFor(IsIdle, 2000), 'a clear ends it: the keyer says idle');
      CheckTrue(GetTickCount64 - started < 2000, 'at once');

      StopEmulator;
      CheckTrue(WaitFor(IsClosed, 5000), 'a keyer that went is noticed');
      CheckFalse(WinKeyPort.IsOpen, 'and its port closed');
      wkStop;

      StartEmulator;
      CheckTrue(OpenKeyer(reason), 'opened again when it is back; the reason if not: ' + reason);
      wkStop;
      CheckTrue(WinKeyPort = nil, 'a stop leaves no port behind');

      (* ONE OPEN OF A PORT AT A TIME, the test's or TR4W's (issue 564). *)
      CheckTrue(wkBeginTest(PORT_NAME), 'a free port may be tested');
      try
         CheckFalse(wkClaimOpen, 'and TR4W does not open it meanwhile');
         CheckFalse(CheckWinKeyer(PORT_NAME, [], says), 'nor does a second test');
      finally
         wkEndTest;
      end;
      CheckTrue(wkClaimOpen, 'after it TR4W may');
      try
         CheckFalse(wkBeginTest(PORT_NAME), 'and then it is not tested');
         CheckTrue(wkBeginTest('COM252'), 'but another port may be');
         wkEndTest;
      finally
         wkEndOpen;
      end;

      CheckTrue(CheckWinKeyer(PORT_NAME, ['--winkeyer-test-port', string(IntToStr(FTcpPort))], says), says);
      CheckEquals('WinKeyer 3, version 31, answered on ' + PORT_NAME + '.', says, 'the test of a free one');
      CheckTrue(CheckWinKeyer(PORT_NAME, ['--winkeyer-test-port', string(IntToStr(FTcpPort))], says),
                'and again: it closed the port behind it');
      StopEmulator;
      CheckFalse(CheckWinKeyer(PORT_NAME, ['--winkeyer-test-port', string(IntToStr(FTcpPort))], says),
                 'and none');
      CheckTrue(Pos(PORT_NAME + ' could not be opened', says) = 1, 'says so: ' + says);
   finally
      wkStop;
      StopEmulator;
      DeleteFile(FRecord);
      WinKeySettings             := savedSettings;
      CodeSpeed                  := savedSpeed;
      DisplayedCodeSpeed         := savedShown;
      ActiveRadioPtr.SpeedMemory := savedMemory;
      wkBUSY                     := savedBusy;
      if KeyerState <> nil then
         begin
         KeyerState.SetIdentity(0, 0);
         end;
   end;
end;

procedure TWinKeyerEmulatorTests.RunAllTests;
begin
   Test_OpenSendLoseAndOpenAgain;
end;

end.
