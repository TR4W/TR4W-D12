unit uTestOwnDesktop;

(* THE TESTS RUN ON A DESKTOP OF THEIR OWN, on Windows.

  The suite shows about seventy forms, off screen. Showing one can still make it
  the foreground window, and then it takes the keyboard: a letter that NY4I was
  typing in a mail program landed in the Setup Wizard's callsign box, twice on
  2026-12-23, and failed TestShownLoggerPageFitsItsNote. The letter was lost to
  the mail as well. A window on another desktop can do neither.

  THE PROGRAM STARTS ITSELF AGAIN THERE, waits, and ends with that run's exit
  code. SetThreadDesktop is not enough: it moves one thread, the other threads
  and the programs a test starts stay on the operator's desktop, and DDE does not
  cross from one to the other (uTestDXLabPathfinder failed so).

  FIRST IN THE PROGRAM'S USES LIST: nothing else is to run in the first copy.

  RAW CALLS, because no FPC or LCL class knows about desktops: TProcess declares a
  Desktop property and its Windows code never reads it (FPC 3.2.2). Where they
  fail the suite runs where it is, and says so. The desktop goes away with the
  last program on it. *)

{$I ..\..\src\tr4w.inc}

interface

implementation

{$IFDEF WINDOWS}
uses
   Windows,
   SysUtils,     (* IntToStr *)
   Process;      (* TProcess *)

const
   (* The process id is added: Build-Tests.ps1 runs several copies at once, and
      two on one desktop would take the foreground window from each other. *)
   DESKTOP_PREFIX = 'TR4W unit tests ';
   (* Set for the second copy, so that it does not start a third. *)
   MARK: UnicodeString = 'TR4W_TESTS_OWN_DESKTOP';

var
   DesktopName: UnicodeString;

type
   (* TProcess waits and has the exit code; only the start is ours. *)
   TProcessOnOwnDesktop = class(TProcess)
   public
      procedure Execute; override;
   end;

procedure TProcessOnOwnDesktop.Execute;
var
   start: TStartupInfoW;
   info: TProcessInformation;
   command: UnicodeString;
begin
   start := Default(TStartupInfoW);
   start.cb := SizeOf(TStartupInfoW);
   start.lpDesktop := PWideChar(DesktopName);
   start.dwFlags := STARTF_USESTDHANDLES;
   start.hStdInput := GetStdHandle(STD_INPUT_HANDLE);
   start.hStdOutput := GetStdHandle(STD_OUTPUT_HANDLE);
   start.hStdError := GetStdHandle(STD_ERROR_HANDLE);
   (* A copy, because CreateProcessW may write to it. *)
   command := GetCommandLineW;
   UniqueString(command);
   if CreateProcessW(nil, PWideChar(command), nil, nil, True, 0, nil, nil,
                     start, info) then
      begin
      FProcessHandle := info.hProcess;
      FThreadHandle := info.hThread;
      FProcessID := info.dwProcessId;
      FThreadID := info.dwThreadId;
      FRunning := True;
      end;
end;

function RunOnOwnDesktop(out aExitCode: DWORD): boolean;
var
   again: TProcessOnOwnDesktop;
begin
   Result := False;
   aExitCode := 1;
   DesktopName := DESKTOP_PREFIX + UnicodeString(IntToStr(GetProcessID));
   if CreateDesktopW(PWideChar(DesktopName), nil, nil, 0, GENERIC_ALL, nil) = 0 then
      begin
      Exit;
      end;
   SetEnvironmentVariableW(PWideChar(MARK), '1');

   again := TProcessOnOwnDesktop.Create(nil);
   try
      again.Execute;
      if again.ProcessID <> 0 then
         begin
         again.WaitOnExit;
         aExitCode := DWORD(again.ExitCode);
         Result := True;
         end;
   finally
      again.Free;
   end;
end;

var
   exitWith: DWORD;

initialization
   if GetEnvironmentVariableW(PWideChar(MARK), nil, 0) = 0 then
      begin
      if RunOnOwnDesktop(exitWith) then
         begin
         ExitProcess(exitWith);      (* no finalization: nothing was started *)
         end;
      WriteLn('  the tests share the desktop with you (error ', GetLastError,
              '): typing elsewhere may disturb them');
      end;
{$ENDIF}

end.
