unit uTestNoExceptionDialog;
{$I ..\..\src\tr4w.inc}

(*
  NOBODY IS THERE TO ANSWER AN EXCEPTION BOX IN A UNIT-TEST RUN (issue 311).

  The box seen on 2026-11-13 -- title tr4w_unit_tests_fpc, "Disk Full. Press OK
  to ignore and risk data corruption. Press Abort to kill the program." -- is
  NOT a Windows hard-error box. It is the LCL's TApplication.ShowException
  (lclstrconsts rsPressOkToIgnoreAndRiskDataCorruptionPressAbortToK), and
  "Disk Full" is the RTL's text for I/O error 101, which a refused text write
  reports whatever the cause. SetErrorMode would not have stopped it.

  Application.CaptureExceptions := False (the program body) covers only the
  LCL's own message loop and ExceptProc. An exception in an EVENT HANDLER is
  caught by the LCL itself and handed to Application.HandleException whatever
  that setting says -- TCustomTimer.Timer (customtimer.pas) and DeliverMessage
  (lclmessageglue.pas) both do -- and HandleException shows the box unless
  Application.OnException is assigned. So the program assigns one: the
  exception is written out with its backtrace, counted, and the run ends with
  exit code 1. Nothing waits.

  The test below raises that same RTL error inside a timer event and pumps
  messages. Without the handler it would not fail, it would wait for ever, so
  it checks for the handler FIRST and fails without raising when it is absent.
*)

interface

uses
   SysUtils, Classes, Forms, ExtCtrls, uTR4WTestFramework;

(* Called once, by the program body, before any suite. *)
procedure InstallUnattendedExceptionHandler;

(* Exceptions from event handlers that no test expected. Non-zero fails the run. *)
function UnexpectedEventExceptions: integer;

type
   TNoExceptionDialogTests = class(TTestCase)
   private
      procedure TimerRefusesAWrite(Sender: TObject);
   protected
      procedure Test_AFailedWriteInAnEventHandlerIsRecordedNotShown;
   public
      procedure RunAllTests; override;
   end;

implementation

type
   (* A class only because Application.OnException is a method pointer, and a
     CLASS method so there is no instance to free while Application -- which
     outlives this unit -- still points at it. uCrashLogLCL's reporter was
     changed the same way for the same reason. *)
   TUnattendedExceptions = class
   public
      class procedure Note(Sender: TObject; E: Exception);
   end;

var
   GCount: integer = 0;
   GLastClass: string = '';
   GLastIOCode: integer = 0;

class procedure TUnattendedExceptions.Note(Sender: TObject; E: Exception);
begin
   Inc(GCount);
   GLastClass := E.ClassName;
   GLastIOCode := 0;
   if E is EInOutError then
      begin
      GLastIOCode := EInOutError(E).ErrorCode;
      end;
   (* Written, never shown. A write to a broken standard output can itself
     fail, and an exception here would be the LCL's "circular" case, which
     halts; so a failure to report is swallowed and the count still stands. *)
   try
      WriteLn('');
      WriteLn('UNHANDLED EXCEPTION in an event handler: ', E.ClassName, ': ', E.Message);
      DumpExceptionBackTrace(Output);
   except
      on Exception do
         begin
         end;
   end;
end;

procedure InstallUnattendedExceptionHandler;
begin
   Application.OnException := TUnattendedExceptions.Note;
end;

function UnexpectedEventExceptions: integer;
begin
   Result := GCount;
end;

procedure TNoExceptionDialogTests.TimerRefusesAWrite(Sender: TObject);
begin
   TTimer(Sender).Enabled := False;
   (* What a refused text write leaves behind: InOutRes 101. The I/O check the
     compiler emits after Flush raises it as the RTL does -- EInOutError,
     "Disk Full" -- the exception the 2026-11-13 box reported. *)
   InOutRes := 101;
   {$PUSH}
   {$I+}
   Flush(Output);
   {$POP}
end;

procedure TNoExceptionDialogTests.Test_AFailedWriteInAnEventHandlerIsRecordedNotShown;
var
   timer: TTimer;
   before: integer;
   deadline: QWord;
begin
   CheckTrue(Assigned(Application.OnException),
      'Application.OnException is not assigned: an exception in an event handler ' +
      'would open the LCL box and wait for an operator. Not raised.');
   if not Assigned(Application.OnException) then
      begin
      Exit;
      end;
   (* Timers need the widget set's window classes. Repeat calls are harmless. *)
   Application.Initialize;
   before := GCount;
   timer := TTimer.Create(nil);
   try
      timer.Interval := 1;
      timer.OnTimer := TimerRefusesAWrite;
      timer.Enabled := True;
      deadline := GetTickCount64 + 5000;
      while (GCount = before) and (GetTickCount64 < deadline) do
         begin
         Application.ProcessMessages;
         Sleep(1);
         end;
   finally
      timer.Free;
   end;
   CheckEquals(before + 1, GCount, 'the event handler''s exception was recorded once');
   CheckEquals('EInOutError', GLastClass, 'the exception recorded');
   CheckEquals(101, GLastIOCode, 'its I/O error code');
   (* Expected here, so it does not fail the run. *)
   GCount := before;
end;

procedure TNoExceptionDialogTests.RunAllTests;
begin
   Test_AFailedWriteInAnEventHandlerIsRecordedNotShown;
end;

end.
