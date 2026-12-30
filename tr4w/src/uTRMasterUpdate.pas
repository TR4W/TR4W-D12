unit uTRMasterUpdate;
{$I tr4w.inc}
{
  TRMASTER.DTA download -- the Super Check Partial database.

  Shape deliberately mirrors uCTYUpdate: an async form that posts a completion
  message to a window, and a synchronous form for callers that have no window
  and no message loop yet (a first-run wizard, or startup).

  WHAT THIS UNIT DOES NOT DO: load the file.  The caller's completion handler
  does (uMainWindowProc, TRMasterDownloadFinished -> CD.ReplaceTRMasterFile),
  which builds a snapshot of the new file and swaps it in -- no restart.
}

interface

uses
   uTRMasterDownloadResult,
   Version;

const

   (* Stable data address, independent of the installed application version.
     The endpoint inventory probes https://tr4w.github.io/TRMASTER.DTA and
     the legacy mirror https://tr4w.net/TRMASTER.DTA. *)
   TRMASTER_DOWNLOAD_URL = TR4W_DATA_SITE + '/TRMASTER.DTA';
   TRMASTER_FALLBACK_URL = TR4W_WEBSITE + '/TRMASTER.DTA';

procedure DownloadTRMasterAsync(const aTargetFile, aFileInUse: string;
                                const aOnDone: TTRMasterDownloadDoneEvent);
// Starts a background thread that downloads TRMASTER.DTA to aTargetFile and
// raises aOnDone when it finishes. aFileInUse is the file SCP reads now, whose
// date the new one is compared with; it is not always the target.

(* PUTS THE FILE THAT WAITED IN PLACE, at the operator's word. *)
function InstallWaitingTRMaster(const aWaitingFile, aTargetFile: string): boolean;
procedure DiscardWaitingTRMaster(const aWaitingFile: string);

procedure DownloadTRMasterFile(const aTargetFile, aFileInUse: string;
                               aResult: TTRMasterDownloadResult);
// Synchronous. Never raises; aResult is filled.
//
// For callers with no window to post to and no message loop to receive it --
// a setup wizard, or a startup check.  Everywhere else prefer the async form:
// this is a multi-megabyte transfer and it will block whatever thread it is on.

implementation

uses
   Classes,
   SysUtils,
   Log4D,
   LogSCP,
   uCallHistoryDownload,
   uHTTPDownload;

var
   // Own logger, not MainUnit's global -- see uHTTPDownload for the reasoning.
   logger: TLogLogger;

type
   TTRMasterDownloadThread = class(TThread)
   private
      FTargetFile: string;
      FFileInUse:  string;
      FResult:     TTRMasterDownloadResult;
      FOnDone:     TTRMasterDownloadDoneEvent;
      procedure ReportDone(Sender: TObject);
   protected
      procedure Execute; override;
   public
      constructor Create(const aTargetFile, aFileInUse: string;
                         const aOnDone: TTRMasterDownloadDoneEvent);
      destructor Destroy; override;
   end;

constructor TTRMasterDownloadThread.Create(const aTargetFile, aFileInUse: string;
   const aOnDone: TTRMasterDownloadDoneEvent);
begin
   inherited Create(True);  // suspended; caller calls Resume
   FTargetFile     := aTargetFile;
   FFileInUse      := aFileInUse;
   FResult         := TTRMasterDownloadResult.Create;
   FOnDone         := aOnDone;
   OnTerminate     := ReportDone;
   FreeOnTerminate := True;
end;

destructor TTRMasterDownloadThread.Destroy;
begin
   inherited Destroy;
   FResult.Free;
end;

procedure TTRMasterDownloadThread.Execute;
begin
   DownloadTRMasterFile(FTargetFile, FFileInUse, FResult);
end;

(* THE RESULT COMES BACK AS AN EVENT, ON THE MAIN THREAD.

  TThread.OnTerminate is raised through Synchronize by the RTL itself
  (rtl/win/tthread.inc:46-50), so a handler assigned here runs on the main
  thread with nothing else needed -- no queue, no posted message, no window
  handle. The thread stores its result during Execute and the event carries it
  out.

  TYPED, so the caller is handed a result or a date rather than an integer
  whose meaning lives in a comment. *)
procedure TTRMasterDownloadThread.ReportDone(Sender: TObject);
begin
   if Assigned(FOnDone) then
      begin
      FOnDone(Self, FResult);
      end;
end;

procedure DownloadTRMasterAsync(const aTargetFile, aFileInUse: string;
                                const aOnDone: TTRMasterDownloadDoneEvent);
var
   Thread: TTRMasterDownloadThread;
begin
   logger.Info('[TRMaster] downloading to %s', [aTargetFile]);
   Thread := TTRMasterDownloadThread.Create(aTargetFile, aFileInUse, aOnDone);
   Thread.Resume;
end;

function FetchTRMaster(const aURL, aStagedFile: string): boolean;
var
   snapshot: TTRMasterSnapshot;
   why: string;
begin
   Result := False;
   if not DownloadFileToPath(aURL, aStagedFile) then
      begin
      Exit;
      end;
   snapshot := LoadTRMasterSnapshot(aStagedFile, why);
   if snapshot = nil then
      begin
      logger.Warn('[TRMaster] %s returned unusable data: %s', [aURL, why]);
      Exit;
      end;
   snapshot.Free;
   Result := True;
end;

procedure DiscardWaitingTRMaster(const aWaitingFile: string);
begin
   SysUtils.DeleteFile(aWaitingFile);
   SysUtils.DeleteFile(aWaitingFile + '.tmp');
end;

function InstallWaitingTRMaster(const aWaitingFile, aTargetFile: string): boolean;
begin
   Result := ReplaceFileAtomic(aWaitingFile, aTargetFile);
   if Result then
      begin
      logger.Info('[TRMaster] saved %s', [aTargetFile]);
      end
   else
      begin
      logger.Error('[TRMaster] could not replace %s: %s',
                   [aTargetFile, SysErrorMessage(GetLastOSError)]);
      end;
   DiscardWaitingTRMaster(aWaitingFile);
end;

procedure DownloadTRMasterFile(const aTargetFile, aFileInUse: string;
                               aResult: TTRMasterDownloadResult);
var
   stageId: TGUID;
   stagedFile: string;
begin
   aResult.Outcome := tmdFailed;
   aResult.WaitingFile := '';
   aResult.NewDate := '';
   aResult.InUseDate := '';
   stagedFile := '';
   try
      try
         if CreateGUID(stageId) <> 0 then
            begin
            logger.Error('[TRMaster] could not stage data beside %s', [aTargetFile]);
            Exit;
            end;
         stagedFile := aTargetFile + '.' + GUIDToString(stageId) + '.download';
         if not FetchTRMaster(TRMASTER_DOWNLOAD_URL, stagedFile) then
            begin
            logger.Warn('[TRMaster] trying fallback %s', [TRMASTER_FALLBACK_URL]);
            if not FetchTRMaster(TRMASTER_FALLBACK_URL, stagedFile) then
               begin
               Exit;
               end;
            end;

         (* THE SAME DATE INSTALLS: it is the call list's date, and two builds
           from one list can differ. *)
         aResult.NewDate := TRMasterFileDate(stagedFile);
         aResult.InUseDate := TRMasterFileDate(aFileInUse);
         if aResult.NewDate < aResult.InUseDate then
            begin
            logger.Warn('[TRMaster] the downloaded file (date "%s") is older than %s (date "%s"): not installed unless the operator says so',
                        [aResult.NewDate, aFileInUse, aResult.InUseDate]);
            aResult.WaitingFile := stagedFile;
            aResult.Outcome := tmdOlder;
            end
         else if InstallWaitingTRMaster(stagedFile, aTargetFile) then
            begin
            aResult.Outcome := tmdInstalled;
            end;
      except
         on E: Exception do
            begin
            aResult.Outcome := tmdFailed;
            logger.Error('[TRMaster] download to %s failed: %s', [aTargetFile, E.Message]);
            end;
      end;
   finally
      if (stagedFile <> '') and (aResult.Outcome <> tmdOlder) then
         begin
         DiscardWaitingTRMaster(stagedFile);
         end;
   end;
end;

initialization
   logger := TLogLogger.GetLogger('TR4WDebugLog.TRMaster');

end.
