unit uCTYUpdate;
{$I tr4w.inc}
{
  CTY.DAT version check and automatic download.

  Startup: CheckCTYVersionAsync fetches the RSS feed from country-files.com
  on a background thread, compares the date version to the installed file,
  and posts WM_CTY_VERSION_CHECKED(wParam=1, lParam=date) when an update is
  available. The main thread handler shows a QuickDisplay hint.

  Download: DownloadCTYAsync fetches cty.dat on a background thread and
  posts WM_CTY_DOWNLOAD_DONE when done. The main thread handler calls
  ctyLoadInCountryFile to reload — safe because the message handler is a
  quiescent point (CTY tables have no locking).

  Threading model matches uPOTAParks.pas exactly.
}

interface

uses
   LCLType, Classes, SysUtils;

type
   (* Both raised ON THE MAIN THREAD -- see the note in the implementation.

     aLatestDate is the date of the CTY.DAT on country-files.com, or 0 when
     there is nothing newer or the check could not be made. ONE VALUE WHERE
     THERE USED TO BE TWO: the old message carried a found/not-found flag
     beside the date, and "not found" only ever came with a date of 0, so the
     date alone says it and there is no pair to fall out of step. *)
   TCTYVersionCheckedEvent = procedure(Sender: TObject;
                                       aLatestDate: integer) of object;
   TCTYDownloadDoneEvent   = procedure(Sender: TObject;
                                       aSucceeded: boolean) of object;

procedure CheckCTYVersionAsync(const aOnChecked: TCTYVersionCheckedEvent);
// Starts a background thread that fetches the RSS feed and compares the
// latest version to the installed CTY.DAT. Posts WM_CTY_VERSION_CHECKED.

procedure DownloadCTYAsync(const ATargetFile: string;
                           const aOnDone: TCTYDownloadDoneEvent);
// Starts a background thread that downloads cty.dat to ATargetFile.
// Hands the result to ACallback on the main thread.

function DownloadCTYFile(const ATargetFile: string): boolean; overload;
// Downloads cty.dat to ATargetFile and returns True on success. SYNCHRONOUS:
// it runs on the calling thread. This is exactly what DownloadCTYAsync's
// thread does, minus the thread and the completion PostMessage.
//
// It exists for the one caller that cannot use the async form: the startup
// country-file check runs BEFORE CreateMainWindow, so there is no window to
// post WM_CTY_DOWNLOAD_DONE to and no message loop to receive it.
//
// PREFER DownloadCTYAsync EVERYWHERE ELSE. Blocking on a network fetch is
// only acceptable at startup because there is no UI yet to freeze.

function DownloadCTYFile(const ATargetFile: string;
                         out AFailReason: string): boolean; overload;
// As above, and hands back WHY it failed so the caller can say so. The startup
// caller has no log in front of the operator; without this it could only guess,
// and it guessed wrong.

function LoadCountryFileFrom(const aPath: string): boolean;
// Makes aPath THE country file -- TR4W_CTY_FILENAME names it from here on --
// and loads it, replacing any table already held.  True when it parsed.  The
// one place a freshly downloaded file is adopted, so startup and the setup
// wizard cannot drift apart on what "adopted" means.

function ParseCTYRSS(const AXML: string;
   out ALatestDate, ANumericBuild: integer): boolean;
// The newest CTY.DAT that the feed of country-files.com announces: its date
// (VER20261224 -> 20261224) and its number (CTY-3641 -> 3641, for the log).
// False when the feed names none.
//
// THE POST IS FOUND BY ITS TITLE, NOT BY ITS PLACE. The first post was read, and
// on 2026-12-24 that was the DX4WIN one, put up five minutes after CTY-3641: the
// check failed and the operator was told nothing. The posts of the other files
// (Big CTY, N3FJP, DX4WIN) are not about cty.dat.

function GetInstalledCTYVersion: integer;
// Scans the installed CTY.DAT for the embedded =VER\d{8} version marker
// and returns the date as an integer (e.g. 20260414), or 0 if not found.
// Called from background thread only.

implementation

uses
   uAppLogger,
   VC,
   // The atomic HTTPS fetch used to live in this unit as a private helper.  It
   // moved out when TRMASTER.DTA became a second caller -- see uHTTPDownload.
   uHTTPDownload,
   uctydat,         // ctyLoadInCountryFile
   utils_text;      // CharBufferText -- the cty.dat name

const
   CTY_RSS_URL      = 'https://www.country-files.com/feed/';
   CTY_DOWNLOAD_URL = 'https://www.country-files.com/cty/cty.dat';

// ---------------------------------------------------------------------------
// ParseVERDate
//
// Scans S for the pattern 'VER' followed immediately by exactly 8 digits.
// Returns the 8-digit integer (e.g. 20251218) or 0 if not found.
// ---------------------------------------------------------------------------

function ParseVERDate(const S: string): integer;
var
   P: integer;
   I: integer;
   Digits: string;
begin
   Result := 0;
   P := Pos('VER', S);
   if P = 0 then
      begin
      Exit;
      end;
   Inc(P, 3);  // advance past 'VER'
   if (P + 7) > Length(S) then
      begin
      Exit;
      end;
   Digits := '';
   for I := P to P + 7 do
      begin
      if not (S[I] in ['0'..'9']) then
         begin
         Exit;
         end;
      Digits := Digits + S[I];
      end;
   Result := StrToIntDef(Digits, 0);
end;

(* The text between aOpen and aClose in aText; '' when there is none. *)
function TextBetween(const aText, aOpen, aClose: string): string;
var
   start, stop: integer;
begin
   Result := '';
   start := Pos(aOpen, aText);
   if start = 0 then
      begin
      Exit;
      end;
   Result := Copy(aText, start + Length(aOpen), Length(aText));
   stop := Pos(aClose, Result);
   if stop > 0 then
      begin
      SetLength(Result, stop - 1);
      end;
end;

// No XML library is needed: the WordPress RSS structure is predictable.
function ParseCTYRSS(const AXML: string;
   out ALatestDate, ANumericBuild: integer): boolean;
const
   CTY_POST = 'CTY-';
var
   rest, item, title, digits: string;
   start, i, date: integer;
begin
   ALatestDate   := 0;
   ANumericBuild := 0;

   rest := AXML;
   start := Pos('<item>', rest);
   while start > 0 do
      begin
      rest := Copy(rest, start + Length('<item>'), Length(rest));
      item := rest;
      start := Pos('</item>', item);
      if start > 0 then
         begin
         SetLength(item, start - 1);
         end;

      title := Trim(TextBetween(item, '<title>', '</title>'));
      if Pos(CTY_POST, title) = 1 then
         begin
         date := ParseVERDate(TextBetween(item, '<description>', '</description>'));
         if date > ALatestDate then
            begin
            ALatestDate := date;
            digits := '';
            i := Length(CTY_POST) + 1;
            while (i <= Length(title)) and (title[i] in ['0'..'9']) do
               begin
               digits := digits + title[i];
               Inc(i);
               end;
            ANumericBuild := StrToIntDef(digits, 0);
            end;
         end;

      start := Pos('<item>', rest);
      end;

   Result := ALatestDate > 0;
end;

// ---------------------------------------------------------------------------
// GetInstalledCTYVersion
//
// Scans CTY.DAT line-by-line for the embedded =VER\d{8} version marker.
// Returns the date integer (e.g. 20260414), or 0 if absent or not found.
// ---------------------------------------------------------------------------

function GetInstalledCTYVersion: integer;
var
   F:      TextFile;
   Line:   string;
   P, I:   integer;
   Digits: string;
begin
   Result := 0;
   AssignFile(F, CharBufferText(TR4W_CTY_FILENAME));
   {$I-}
   Reset(F);
   {$I+}
   if IOResult <> 0 then
      begin
      Exit;
      end;
   try
      while not EOF(F) do
         begin
         ReadLn(F, Line);
         // Match =VER\d{8} — the '=' prefix makes this unambiguous vs. other
         // occurrences of 'VER' in the file.
         P := Pos('=VER', Line);
         if P = 0 then
            begin
            Continue;
            end;
         Inc(P, 4);  // advance past '=VER'
         if (P + 7) > Length(Line) then
            begin
            Continue;
            end;
         Digits := '';
         for I := P to P + 7 do
            begin
            if not (Line[I] in ['0'..'9']) then
               begin
               Digits := '';
               Break;
               end;
            Digits := Digits + Line[I];
            end;
         if Length(Digits) = 8 then
            begin
            Result := StrToIntDef(Digits, 0);
            if Result > 0 then
               begin
               Exit;
               end;
            end;
         end;
   finally
      CloseFile(F);
   end;
end;

// ---------------------------------------------------------------------------
// Version check thread
// ---------------------------------------------------------------------------

type
   TCTYVersionCheckThread = class(TThread)
   private
      FLatestDate: integer;
      FOnChecked:  TCTYVersionCheckedEvent;
      procedure ReportChecked(Sender: TObject);
   protected
      procedure Execute; override;
   public
      constructor Create(const aOnChecked: TCTYVersionCheckedEvent);
   end;

constructor TCTYVersionCheckThread.Create(const aOnChecked: TCTYVersionCheckedEvent);
begin
   inherited Create(True);  // suspended; caller calls Resume
   FOnChecked      := aOnChecked;
   FLatestDate     := 0;
   OnTerminate     := ReportChecked;
   FreeOnTerminate := True;
end;

procedure TCTYVersionCheckThread.Execute;
var
   rssXml:        string;
   why:           string;
   latestDate:    integer;
   numericBuild:  integer;
   installedDate: integer;
begin
   (* THROUGH uHTTPDownload NOW (2026-09-09). The comment that stood here said
     this "does not go through that unit" because it is a GET into a string
     rather than a file fetch -- true of the unit as it was, and the wrong
     conclusion to draw. The answer was to give the shared unit the verb, not
     to keep a second transport in this one; the shared unit is where the
     timeouts, the scheme check and the TLS loading live. It gained HttpGetText
     the day Indy turned out to be unable to speak to OpenSSL 3, which had to
     be fixed in five separate copies instead of one. *)
   if not HttpGetText(CTY_RSS_URL, rssXml, why) then
      begin
      logger.Error('[CTYUpdate] Version check failed: %s', [why]);
      Exit;
      end;

   if ParseCTYRSS(rssXml, latestDate, numericBuild) then
      begin
      installedDate := GetInstalledCTYVersion;
      logger.Info('[CTYUpdate] Installed CTY version: %d', [installedDate]);
      logger.Info('[CTYUpdate] Latest CTY version available: %d (CTY-%d)',
         [latestDate, numericBuild]);
      if latestDate > installedDate then
         begin
         logger.Info('[CTYUpdate] Update available: notifying the operator');
         FLatestDate := latestDate;
         end
      else
         begin
         logger.Info('[CTYUpdate] CTY is up to date');
         end;
      end
   else
      begin
      logger.Warn('[CTYUpdate] The feed names no CTY.DAT version (%d characters read)',
                  [Length(rssXml)]);
      end;
end;

// ---------------------------------------------------------------------------
// Download thread
// ---------------------------------------------------------------------------

type
   TCTYDownloadThread = class(TThread)
   private
      FTargetFile: string;
      FSucceeded: boolean;
      FOnDone:    TCTYDownloadDoneEvent;
      procedure ReportDone(Sender: TObject);
   protected
      procedure Execute; override;
   public
      constructor Create(const ATargetFile: string;
                         const aOnDone: TCTYDownloadDoneEvent);
   end;

constructor TCTYDownloadThread.Create(const ATargetFile: string;
   const aOnDone: TCTYDownloadDoneEvent);
begin
   inherited Create(True);  // suspended; caller calls Resume
   FTargetFile     := ATargetFile;
   FOnDone         := aOnDone;
   OnTerminate     := ReportDone;
   FreeOnTerminate := True;
end;

procedure TCTYDownloadThread.Execute;
begin
   if DownloadFileToPath(CTY_DOWNLOAD_URL, FTargetFile) then
      begin
      FSucceeded := True
      end
   else
      begin
      FSucceeded := False;
      end;
end;

// ---------------------------------------------------------------------------
// Public API
// ---------------------------------------------------------------------------

(* THE RESULT COMES BACK AS AN EVENT, ON THE MAIN THREAD.

  TThread.OnTerminate is raised through Synchronize by the RTL itself
  (rtl/win/tthread.inc:46-50), so a handler assigned here runs on the main
  thread with nothing else needed -- no queue, no posted message, no window
  handle. The thread stores its result during Execute and the event carries it
  out.

  TYPED, so the caller is handed a boolean or a date rather than an integer
  whose meaning lives in a comment. *)
procedure TCTYVersionCheckThread.ReportChecked(Sender: TObject);
begin
   if Assigned(FOnChecked) then
      begin
      FOnChecked(Self, FLatestDate);
      end;
end;

procedure TCTYDownloadThread.ReportDone(Sender: TObject);
begin
   if Assigned(FOnDone) then
      begin
      FOnDone(Self, FSucceeded);
      end;
end;

procedure CheckCTYVersionAsync(const aOnChecked: TCTYVersionCheckedEvent);
var
   Thread: TCTYVersionCheckThread;
begin
   Thread := TCTYVersionCheckThread.Create(aOnChecked);
   Thread.Resume;
end;

procedure DownloadCTYAsync(const ATargetFile: string;
                           const aOnDone: TCTYDownloadDoneEvent);
var
   Thread: TCTYDownloadThread;
begin
   Thread := TCTYDownloadThread.Create(ATargetFile, aOnDone);
   Thread.Resume;
end;

// The URL stays private: callers name the FILE they want, never the site it
// comes from. TCTYDownloadThread.Execute above is the same one line.
function DownloadCTYFile(const ATargetFile: string): boolean;
var
   ignored: string;
begin
   Result := DownloadCTYFile(ATargetFile, ignored);
end;

function DownloadCTYFile(const ATargetFile: string;
                         out AFailReason: string): boolean;
begin
   Result := DownloadFileToPath(CTY_DOWNLOAD_URL, ATargetFile, AFailReason);
end;

function LoadCountryFileFrom(const aPath: string): boolean;
begin
   SetCharBuffer(TR4W_CTY_FILENAME, aPath);
   Result := ctyLoadInCountryFile(aPath, False, True, {ReplaceTable} True);
end;

end.
