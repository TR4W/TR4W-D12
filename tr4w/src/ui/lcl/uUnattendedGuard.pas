unit uUnattendedGuard;

(* THE BACKSTOP FOR --unattended (see uStartupArgs): no window that waits for an
  answer may open when nobody is there to answer it.

  TWO HOOKS, NOT A TEST AT EACH DIALOG, so a dialog added next year is covered
  without anybody remembering to:

     a message box    uWidgetSetBoxes, on every platform. Its words go to the log.
     a modal form     Application.ModalStarted, which the LCL also calls for a file
                      dialog. It carries no text.

  Until 2026-12-25 the second was the only one, and on Linux it never hears of a
  message box: the run waited for ever (issue 543).

  WHO ASKED is the call stack, written to tr4w-early.log as ADDRESSES; the build's
  .dbg file resolves them to the routine, as for a crash report. *)

{$IFDEF FPC}{$MODE Delphi}{$MODESWITCH UnicodeStrings}{$ENDIF}

interface

(* Call once, before anything that can open a window. *)
procedure InstallUnattendedGuard;

(* True in an --unattended run: a window that has a question to ask on its way
  out answers it itself instead. *)
function UnattendedGuardInstalled: boolean;

implementation

uses
   Classes, SysUtils, Forms,
   uCrashLog,
   uWidgetSetBoxes,
   VC;

type
   TUnattendedGuard = class
      procedure ModalBeginning(Sender: TObject);
   end;

var
   guard: TUnattendedGuard;

procedure EndTheRun(const aWhat: string);
const
   MAX_FRAMES = 24;
var
   frames: array[0..MAX_FRAMES - 1] of CodePointer;
   count, i: integer;
begin
   EarlyTrace('[Unattended] ' + aWhat + '; ending the run. Called from:');
   count := CaptureBacktrace(1, MAX_FRAMES, @frames[0]);
   for i := 0 to count - 1 do
      begin
      EarlyTrace('[Unattended]   ' + string(BackTraceStrFunc(frames[i])));
      end;
   Halt(EXITCODE_UNATTENDED);
end;

procedure BoxCaught(const aMessage: string);
begin
   EndTheRun('a message box was about to open: "' + aMessage + '"');
end;

procedure TUnattendedGuard.ModalBeginning(Sender: TObject);
begin
   EndTheRun('a window that waits for an answer was about to open');
end;

function UnattendedGuardInstalled: boolean;
begin
   Result := guard <> nil;
end;

procedure InstallUnattendedGuard;
begin
   if guard <> nil then
      begin
      Exit;
      end;
   guard := TUnattendedGuard.Create;
   Application.AddOnModalBeginHandler(guard.ModalBeginning);
   CatchMessageBoxes(BoxCaught);
end;

finalization
   (* NOT REMOVED FROM Application first: Interfaces' finalization, which frees
     Application, runs after this one, and nothing opens a window during it. *)
   FreeAndNil(guard);

end.
