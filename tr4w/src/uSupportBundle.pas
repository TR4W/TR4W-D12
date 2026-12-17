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
unit uSupportBundle;
{$I tr4w.inc}

(*
  HELP -> SEND SUPPORT FILES: the logic, with no window in it.

  WHY IT EXISTS. An operator with a problem is asked for tr4w.log, tr4w.json
  and sometimes the contest database, and cannot find them: they live under
  the program folder or %APPDATA%\TR4W on Windows, ~/.config and ~/.local
  elsewhere, and which one depends on whether the install folder was writable
  (uAppPaths). This gathers the three into ONE zip on the Desktop, shows it to
  the operator and opens a new message to the support address.

  MAIL CANNOT ATTACH A FILE. A mailto: URI is the only portable way to reach
  whichever mail client the operator has set up, and it carries a subject and
  a body, never an attachment (uFileView records the same finding, 2026-09-08,
  when the MAPI "Send log" was removed). So the zip is saved where the
  operator can see it, the file manager is opened with it selected, and the
  message body tells them to attach it. TR4W never sends anything itself.

  ZIPPING IS FPC's OWN Zipper UNIT, not a child process. TR4QT shells out to
  PowerShell Compress-Archive (Windows) or zip (elsewhere); that is a second
  program to be present, and its failure text is not ours to report. Zipper is
  in the RTL package this project already builds against.

  THE FILES ARE READ WITH fmShareDenyNone because tr4w.log is held open by
  the running program, and through TFixedSizeFileStream so a file that grows
  while it is zipped still gives an entry whose size and CRC agree. A file
  that still cannot be read is REPORTED and the rest are zipped: a bundle
  without the log is worth sending, no bundle is not.

  THE DATABASE IS NEVER COPIED WHILE OPEN. The contest log is SQLite in WAL
  mode, so the .db alone omits committed QSOs still in the -wal, and a plain
  copy of a file being written can be torn. uLogStore.LogStoreBackup takes a
  verified point-in-time snapshot (VACUUM INTO on its own read-only
  connection); the caller makes that snapshot into a temporary file and hands
  its path in as the database file. This unit zips whatever path it is given.

  NO SECRETS IN tr4w.json. Passwords and API keys are stored in the OS
  keychain and the JSON holds only a reference name (uKeychainJSON), which is
  why it is safe to ask for. The operator sees the file list before anything
  leaves the machine, and nothing leaves it without them attaching it.
*)

interface

uses
   Classes;

type
   TSupportPart = (spLog, spSettings, spDatabase, spTiming);
   TSupportParts = set of TSupportPart;

   (* ONE FILE TO PUT IN THE ZIP. DiskPath is where it is now; ArchiveName is
     the name inside the zip (no folder), so an operator's own path never
     travels with it. *)
   TSupportFile = record
      DiskPath:    string;
      ArchiveName: string;
   end;
   TSupportFiles = array of TSupportFile;

const
   (* WHERE THE MESSAGE IS ADDRESSED. Confirmed by NY4I, 2026-12-15. Change it here and nowhere else. *)
   SUPPORT_EMAIL = 'tr4w@ny4i.com';

(* THE NAME OF THE ZIP, from the moment it is made, so two bundles never
  overwrite one another and the support person can tell them apart. *)
function SupportBundleFileName(aNow: TDateTime): string;

(* THE mailto: URI -- address, subject and body percent-encoded. aAttachedPath
  is the zip's COMPLETE path (NY4I, 2026-12-15), on its own line in the body,
  which asks the operator to attach it: the path is where the file is, so it
  can be found and attached even if the file manager did not open. *)
function SupportMailtoUrl(const aVersion, aPlatform, aAttachedPath: string): string;

(* ADD ONE FILE TO THE LIST IF IT EXISTS. A missing file is not an error here
  (an operator who never crashed has no tr4w-early.log); the caller decides
  whether a part that produced no file is worth saying. *)
procedure AddSupportFileIfPresent(var aFiles: TSupportFiles;
                                  const aDiskPath, aArchiveName: string);

(* THE CW TIMING FILES THIS RUN OF THE PROGRAM WROTE, from the list
  uCWTimingLog keeps (CWTimingFilesThisRun) -- not a glob or a time test of
  the log folder, where something else can be put (NY4I, 2026-12-15). A file
  that has since been deleted is left out. In the order they were written. *)
function TimingSupportFiles: TSupportFiles;

(* ADD aMore TO THE END OF aFiles. *)
procedure AppendSupportFiles(var aFiles: TSupportFiles; const aMore: TSupportFiles);

(* A FILE READ AS IT WAS WHEN IT WAS OPENED (NY4I, 2026-12-17). tr4w.log is
  held open and written by the running program, so a file that was 85,718,893
  bytes when the zipper asked its size could be longer by the time it was
  read: the archive then held a size and a CRC that disagreed with the data,
  and a strict extractor (PowerShell's Expand-Archive) refused the log. This
  stream reports the size the file had at Create and never reads past it, so
  the entry is a consistent prefix of the log. Read only; shares the file
  with the writer. *)
type
   TFixedSizeFileStream = class(TFileStream)
   private
      FFixedSize: Int64;
   protected
      function GetSize: Int64; override;
   public
      constructor Create(const aFileName: AnsiString);
      function Read(var Buffer; Count: Longint): Longint; override;
   end;

(* WRITE THE ZIP. True when the archive was written and holds every file it was
  given; False with aReport naming what went wrong. aSkipped lists the files
  that could not be read, by archive name, and the archive is still written
  for the rest (True) -- the caller shows the list. Never raises. *)
function WriteSupportZip(const aZipPath: string; const aFiles: TSupportFiles;
                         out aSkipped, aReport: string): boolean;

implementation

uses
   SysUtils,
   Contnrs,
   Zipper,
   uHTTPDownload,   // EncodeUrlSegment -- the one percent-encoder
   uCWTimingLog,    // CWTimingFilesThisRun
   Log4D;

const
   (* The stamp in the zip's name. '-' , '_' and ' ' are literals to
     FormatDateTime, and neither '/' nor ':' appears, so no locale separator
     can reach a file name. *)
   ZIP_STAMP_FORMAT = 'yyyy-mm-dd_hhnnss';

   MAIL_SUBJECT_FORMAT = 'TR4W Support Request - %s (%s)';

   MAIL_BODY_FORMAT =
      'Please describe the problem:' + #13#10 + #13#10 + #13#10 + #13#10 +
      '---' + #13#10 +
      'PLEASE ATTACH THE ZIP FILE:' + #13#10 +
      '%s' + #13#10 +
      'Version: %s' + #13#10 +
      'Platform: %s';

function SupportBundleFileName(aNow: TDateTime): string;
begin
   Result := 'tr4w-support-' + FormatDateTime(ZIP_STAMP_FORMAT, aNow) + '.zip';
end;

function SupportMailtoUrl(const aVersion, aPlatform, aAttachedPath: string): string;
var
   subject: string;
   body:    string;
begin
   subject := Format(MAIL_SUBJECT_FORMAT, [aVersion, aPlatform]);
   body    := Format(MAIL_BODY_FORMAT, [aAttachedPath, aVersion, aPlatform]);
   Result  := 'mailto:' + SUPPORT_EMAIL +
              '?subject=' + EncodeUrlSegment(subject) +
              '&body='    + EncodeUrlSegment(body);
end;

procedure AddSupportFileIfPresent(var aFiles: TSupportFiles;
                                  const aDiskPath, aArchiveName: string);
var
   n: integer;
begin
   if (aDiskPath = '') or (not FileExists(aDiskPath)) then
      begin
      Exit;
      end;
   n := Length(aFiles);
   SetLength(aFiles, n + 1);
   aFiles[n].DiskPath    := aDiskPath;
   aFiles[n].ArchiveName := aArchiveName;
end;

procedure AppendSupportFiles(var aFiles: TSupportFiles; const aMore: TSupportFiles);
var
   n: integer;
   i: integer;
begin
   n := Length(aFiles);
   SetLength(aFiles, n + Length(aMore));
   for i := 0 to High(aMore) do
      begin
      aFiles[n + i] := aMore[i];
      end;
end;

function TimingSupportFiles: TSupportFiles;
var
   written: TStringList;
   i:       integer;
begin
   Result  := nil;
   written := CWTimingFilesThisRun;      // a copy: freed here
   try
      for i := 0 to written.Count - 1 do
         begin
         AddSupportFileIfPresent(Result, written[i], ExtractFileName(written[i]));
         end;
   finally
      written.Free;
   end;
end;

constructor TFixedSizeFileStream.Create(const aFileName: AnsiString);
begin
   inherited Create(aFileName, fmOpenRead or fmShareDenyNone);
   FFixedSize := inherited GetSize;
end;

function TFixedSizeFileStream.GetSize: Int64;
begin
   Result := FFixedSize;
end;

function TFixedSizeFileStream.Read(var Buffer; Count: Longint): Longint;
var
   remaining: Int64;
begin
   remaining := FFixedSize - Position;
   if remaining <= 0 then
      begin
      Result := 0;
      Exit;
      end;
   if Count > remaining then
      begin
      Count := remaining;
      end;
   Result := inherited Read(Buffer, Count);
end;

function WriteSupportZip(const aZipPath: string; const aFiles: TSupportFiles;
                         out aSkipped, aReport: string): boolean;
var
   zip:     TZipper;
   streams: TObjectList;
   stream:  TFixedSizeFileStream;
   i:       integer;
   added:   integer;
begin
   Result   := False;
   aSkipped := '';
   aReport  := '';
   added    := 0;

   zip     := TZipper.Create;
   streams := TObjectList.Create(True);   // owns the streams: freed after ZipAllFiles
   try
      try
         (* AnsiString(...) at each FPC file-API boundary, as uAppPaths and
           uCommandHelp do; the implicit conversion is a counted narrowing. *)
         zip.FileName := AnsiString(aZipPath);
         for i := 0 to High(aFiles) do
            begin
            try
               stream := TFixedSizeFileStream.Create(AnsiString(aFiles[i].DiskPath));
            except
               on E: Exception do
                  begin
                  aSkipped := aSkipped + aFiles[i].ArchiveName + ' (' + E.Message + ')' + LineEnding;
                  TLogLogger.GetLogger('TR4WDebugLog.Support').Warn(
                     'Support zip: could not read %s: %s', [aFiles[i].DiskPath, E.Message]);
                  Continue;
                  end;
            end;
            streams.Add(stream);
            zip.Entries.AddFileEntry(stream, AnsiString(aFiles[i].ArchiveName));
            Inc(added);
            end;

         if added = 0 then
            begin
            aReport := 'None of the selected files could be read.';
            Exit;
            end;

         zip.ZipAllFiles;
         Result := True;
      except
         on E: Exception do
            begin
            aReport := E.Message;
            TLogLogger.GetLogger('TR4WDebugLog.Support').Error(
               'Support zip %s failed: %s', [aZipPath, E.Message]);
            end;
      end;
   finally
      zip.Free;
      streams.Free;
   end;
end;

end.
