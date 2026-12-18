unit uTestSerialHandleInherit;
{$I ..\..\src\tr4w.inc}

(*
  A SERIAL HANDLE IS NEVER INHERITABLE.

  Measured on NY4I's station, 2026-12-17: "Open in text editor" started
  Notepad++, which was handed a copy of TR4W's inheritable COM5 handle and kept
  it after TR4W exited. Every later start was refused the port ("Cannot open
  COM5 (error 5: Access is denied)") until Notepad++ was closed.

  This opens a device through the program's own open, TSerialPort.OpenOverlapped,
  and asks Windows whether the handle carries HANDLE_FLAG_INHERIT. The device is
  NUL, which every Windows has, so no port and no hardware is needed: the
  security attributes are what is under test, and they do not depend on which
  device is opened.

  WINDOWS ONLY. On Linux and macOS a descriptor's inheritance is close-on-exec,
  a different mechanism, and OpenOverlapped does not exist there.
*)

interface

uses
   SysUtils, uTR4WTestFramework;

type
   TSerialHandleInheritTests = class(TTestCase)
   protected
      {$IFDEF WINDOWS}
      procedure Test_OpenOverlappedHandleIsNotInheritable;
      {$ENDIF}
   public
      procedure RunAllTests; override;
   end;

implementation

{$IFDEF WINDOWS}
uses
   Windows, tr4wserial, uSerialPort;

procedure TSerialHandleInheritTests.Test_OpenOverlappedHandleIsNotInheritable;
var
   h:      TSerialHandle;
   flags:  DWORD;
   gotInfo: boolean;
begin
   BeginTest('a handle from TSerialPort.OpenOverlapped is not inheritable');
   h := TSerialPort.OpenOverlapped('NUL');
   (* Asserted first, so a failed open cannot pass the inherit check
     vacuously. *)
   CheckTrue(h <> TSerialHandle(0), 'OpenOverlapped(''NUL'') did not open');
   if h = TSerialHandle(0) then
      begin
      Exit;
      end;
   try
      flags := 0;
      gotInfo := Windows.GetHandleInformation(THandle(h), flags);
      CheckTrue(gotInfo, 'GetHandleInformation failed on the opened handle');
      CheckEquals(0, integer(flags and HANDLE_FLAG_INHERIT),
                  'the serial handle is inheritable: a child process started '
                  + 'while it is open would keep the port after TR4W exits');
   finally
      Windows.CloseHandle(THandle(h));
   end;
end;
{$ENDIF}

procedure TSerialHandleInheritTests.RunAllTests;
begin
   {$IFDEF WINDOWS}
   Test_OpenOverlappedHandleIsNotInheritable;
   {$ENDIF}
end;

end.
