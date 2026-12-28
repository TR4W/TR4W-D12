unit uWarningBox;
{$I ..\..\tr4w.inc}

(* THE PROGRAM'S WARNINGS TO THE OPERATOR: logged, then shown in a box.

  OUT OF TF, because a box needs the LCL and TF is what most of the program
  uses for numbers and file names: through these three routines most units with
  no window of their own depended on Forms (issue 585). Do not name this unit
  from TF or from anything TF names. *)

interface

procedure showwarning(Text: string);
procedure ShowSysErrorMessage(const ID: string);
procedure UnableToFindFileMessage(FileName: string; aSetting: string = '');

implementation

uses
   SysUtils, Dialogs, Log4D, VC,
   utils_text,    (* LclText *)
   uCrashLog,     (* OnMainThread *)
   uMainThread,
   uAppStrings;

var
   logger: TLogLogger;

(* Shows the warning once we are known to be on the main thread. Called
  directly, or through uMainThread when showwarning was reached from a worker.
  aData is a PString this routine owns and disposes. *)
type
  (* ^string, NOT PString. FPC declares PString as ^AnsiString under {$H+},
    so carrying our UTF-16 text through one would narrow it on the way in and
    widen it again on the way out -- a round trip through the system code page
    for no reason, in the one path that exists to report a problem. *)
  PWarningText = ^string;

procedure ShowWarningOnMainThread(aData: PtrInt);
var
  text: PWarningText;
begin
  text := PWarningText(aData);
  try
     MessageDlg('TR4W', LclText(text^), mtWarning, [mbOK], 0);
  finally
     Dispose(text);
  end;
end;

procedure showwarning(Text: string);
var
  carried: PWarningText;
begin
  logger.Warn(Text);

  // Silent/batch export (/EXPORT) runs headless with no operator to dismiss a
  // modal -- a MessageBox would block the run indefinitely (e.g. the ARRL10 /
  // Winter Field Day "LOCATION field is empty" check in PostUnit). The warning
  // is already in the log above; skip the modal in that mode.
  (* AND A RUN WITH NO OPERATOR AT ALL -- the unit tests (VC's
    WarningsHaveNoOperator, issue #138). *)
  if tSilentExport or WarningsHaveNoOperator then
     begin
     Exit;
     end;

  (* THE THREAD GUARD LIVES HERE, not at the call sites, because at least one
    caller is not on the main thread: uRadioIcomBase warns about CI-V Transceive
    being off from inside the CI-V parser, which runs on TReadingThread.

    MessageBoxW did not care -- Win32 will put up a message box from any thread,
    on that thread's own modal loop. An LCL MessageDlg is not safe that way, so
    swapping one for the other at the call site would have turned a working
    warning into an intermittent fault in a driver. Marshalling in the one place
    every warning already passes through makes every caller safe, including the
    ones nobody has audited.

    MB_SYSTEMMODAL and MB_TOPMOST are gone with the Win32 call. They existed to
    beat TR4W's always-on-top main window; an application-modal LCL dialog does
    not need them -- the same reasoning YesOrNo recorded when it converted. *)
  if OnMainThread then
     begin
     MessageDlg('TR4W', LclText(Text), mtWarning, [mbOK], 0);
     Exit;
     end;

  New(carried);
  carried^ := Text;
  RunOnMainThread(@ShowWarningOnMainThread, PtrInt(carried));
end;

procedure UnableToFindFileMessage(FileName: string; aSetting: string = '');
var
  source                                : string;
begin
  (* SAY WHICH IT IS, RATHER THAN REPORTING WHATEVER errno HAPPENED TO BE SET.

    This showed SysErrorMessage(GetLastOSError) unconditionally, and the errno
    is only meaningful if the most recent system call is the one that failed.
    It usually is not: a missing domestic-multiplier file was reported to NY4I
    as "Bad file number" (2026-09-09), which is errno 9, EBADF, left over from
    something else entirely. The operator is then sent to diagnose a file
    handle when the file simply was not where the program looked.

    The common case by far is that the file is not there, and that is worth
    stating plainly with the full path so it can be checked. The OS message is
    still shown when the file DOES exist, because then something really did go
    wrong opening it and the errno is likely to be about that.

    SysUtils.SysErrorMessage returns a trimmed string directly -- no cast; TF's
    own SysErrorMessage shadows it here and returns PAnsiChar untrimmed.
    GetLastOSError, not Windows' GetLastError: SysUtils declares it for every
    platform. *)
  source := '';
  if aSetting <> '' then
     begin
     source := #13#13 + SysUtils.Format(SFileNameCameFromSetting, [aSetting]);
     end;

  if not FileExists(FileName) then
     begin
     (* THE FOLDER IS MISSING TOO: the file was never going to be there.  That
       is a copy of the program that was not installed (an exe copied out of a
       build folder, seen 2026-11-15 from c:\radio\d12fresh with no dom folder),
       and "could not find this file" leaves a new operator nowhere to go. *)
     if not DirectoryExists(ExtractFilePath(FileName)) then
        begin
        source := source + #13#13 + SIncompleteInstallHint;
        end;
     showwarning(SysUtils.Format('%s'#13#13'%s%s',
                 [SFileNotFoundThere, FileName, source]));
     end
  else
     begin
     showwarning(SysUtils.Format('%s'#13#13'%s%s',
                 [SysUtils.SysErrorMessage(SysUtils.GetLastOSError), FileName,
                  source]));
     end;
end;

procedure ShowSysErrorMessage(const ID: string);
begin
  showwarning(SysUtils.Format('%s: %s', [ID, SysUtils.SysErrorMessage(GetLastOSError)]));
end;

initialization
   logger := TLogLogger.GetLogger('TR4WDebugLog.TF');   (* the category these lines always had *)

end.
