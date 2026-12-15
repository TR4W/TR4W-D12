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
unit uSupportBundleForm;
{$I ..\..\tr4w.inc}

(*
  HELP -> SEND SUPPORT FILES: the window. The logic (what goes in the zip, how
  it is written, the mail address and body) is uSupportBundle, which has no
  window in it; this asks which parts, gathers them, and does the three things
  an operator would otherwise do by hand -- find the files, find the zip, open
  an email.

  THREE CHECK BOXES, ALL TICKED. The debug log is what a support person asks
  for first, the settings next, the contest database least often and it is the
  biggest and the most personal, so the operator may untick it.

  THE DATABASE IS A SNAPSHOT, NOT THE FILE. uLogStore.LogStoreBackup writes a
  verified copy through its own read-only connection, into the temp folder; the
  zip carries that, and the temp copy is deleted afterwards. It runs on the main
  thread, which is how the periodic and clear-log backups already take it; the
  window is modal and says nothing until it is done.

  THE ZIP GOES TO THE DESKTOP when there is one, else the profile folder, and the
  file manager opens with it selected, so it is found wherever it landed.
*)

interface

uses
   Classes, Forms, Controls, StdCtrls;

type
   TfrmSupportBundle = class(TForm)
      lblIntro:    TLabel;
      chkLog:      TCheckBox;
      chkSettings: TCheckBox;
      chkDatabase: TCheckBox;
      chkTiming:   TCheckBox;
      btnCreate:   TButton;
      btnCancel:   TButton;
      procedure HandleShow(Sender: TObject);
      procedure btnCreateClick(Sender: TObject);
   end;

(* Modal, owned by nothing the caller keeps. *)
procedure ShowSupportBundle;

implementation

{$R *.lfm}

uses
   SysUtils,
   Dialogs,           // ShowMessage
   LCLIntf,           // OpenURL -- the cross-platform launcher
   {$IFDEF WINDOWS}
   WinDirs,           // GetWindowsSpecialDirUnicode, FOLDERID_Desktop -- as uAppPaths
   {$ENDIF}
   Log4D,
   uAppPaths,         // LogFilePath, SettingsFilePath
   uAppStrings,
   uLCLFormHelpers,
   uLogStore,         // LogStoreBackup, LogStoreFileName
   uPlatformProcess,  // RevealInFileManager
   uSupportBundle,
   utils_text,        // LclText -- text going to the LCL is UTF-8, no implicit narrowing
   Version;           // TR4W_CURRENTVERSION

const
   (* The target OS as FPC names it ('win64', 'linux', 'darwin'), fixed at
     compile time -- for the subject line, so support knows which build. *)
   PLATFORM_NAME = {$I %FPCTARGETOS%};

   (* The early log holds a crash before tr4w.log opened; it goes with the log. *)
   LOG_FILE_NAME       = 'tr4w.log';
   EARLY_LOG_FILE_NAME = 'tr4w-early.log';
   SETTINGS_FILE_NAME  = 'tr4w.json';

   (* The vertical step between check boxes in the .lfm (28 px). *)
   ROW_PITCH = 28;

   TEMP_DB_PREFIX = 'tr4w-contest-log-';
   TEMP_DB_STAMP  = 'yyyymmddhhnnss';

function Logger: TLogLogger;
begin
   Result := TLogLogger.GetLogger('TR4WDebugLog.Support');
end;

(* WHERE THE ZIP IS SAVED, with a trailing separator: the Desktop (the
  shell's own answer on Windows), else the profile folder, else the temp
  folder. *)
function SupportZipFolder: string;
var
   home: string;
begin
   {$IFDEF WINDOWS}
   (* THE SHELL'S ANSWER FIRST: a Desktop that OneDrive redirects is not
     <profile>\Desktop. An empty answer or an exception (the RTL raises when
     shell32 lacks the entry point) falls through to the profile folder. *)
   try
      Result := GetWindowsSpecialDirUnicode(FOLDERID_Desktop, False);
   except
      on E: Exception do
         begin
         Result := '';
         end;
   end;
   if (Result <> '') and DirectoryExists(Result) then
      begin
      Result := IncludeTrailingPathDelimiter(Result);
      Exit;
      end;
   home := GetEnvironmentVariable('USERPROFILE');
   {$ELSE}
   home := GetEnvironmentVariable('HOME');
   {$ENDIF}

   if home = '' then
      begin
      Result := IncludeTrailingPathDelimiter(GetTempDir);
      Exit;
      end;

   home := IncludeTrailingPathDelimiter(home);
   if DirectoryExists(home + 'Desktop') then
      begin
      Result := home + 'Desktop' + PathDelim;
      end
   else
      begin
      Result := home;
      end;
end;

procedure TfrmSupportBundle.HandleShow(Sender: TObject);
var
   timing: TSupportFiles;
begin
   Caption             := SSupportTitle;
   lblIntro.Caption    := SSupportIntro;
   chkLog.Caption      := SSupportPartLog;
   chkSettings.Caption := SSupportPartSettings;
   chkDatabase.Caption := SSupportPartDatabase;

   (* THE TIMING BOX EXISTS ONLY WHEN THERE IS SOMETHING TO TICK: most
     operators never turn the CW timing log on. Hiding it closes its gap. *)
   timing := TimingSupportFiles;
   if Length(timing) = 0 then
      begin
      chkTiming.Visible := False;
      chkTiming.Checked := False;
      btnCreate.Top     := btnCreate.Top - ROW_PITCH;
      btnCancel.Top     := btnCancel.Top - ROW_PITCH;
      ClientHeight      := ClientHeight - ROW_PITCH;
      end
   else
      begin
      chkTiming.Caption := Format(SSupportPartTiming, [Length(timing)]);
      end;
   btnCreate.Caption   := SSupportCreate;
   btnCancel.Caption   := SSupportCancel;
end;

(* GATHER THE FILES FOR THE TICKED PARTS. aTempDb is the snapshot's temp path
  when one was made (the caller deletes it); aNotes collects what the operator
  should be told, one line each. *)
function CollectFiles(aParts: TSupportParts; out aTempDb, aNotes: string): TSupportFiles;
var
   report: string;
begin
   Result  := nil;
   aTempDb := '';
   aNotes  := '';

   if spLog in aParts then
      begin
      AddSupportFileIfPresent(Result, LogFilePath(LOG_FILE_NAME), LOG_FILE_NAME);
      AddSupportFileIfPresent(Result, LogFilePath(EARLY_LOG_FILE_NAME), EARLY_LOG_FILE_NAME);
      end;

   if spTiming in aParts then
      begin
      AppendSupportFiles(Result, TimingSupportFiles);
      end;

   if spSettings in aParts then
      begin
      AddSupportFileIfPresent(Result, SettingsFilePath(SETTINGS_FILE_NAME), SETTINGS_FILE_NAME);
      end;

   if spDatabase in aParts then
      begin
      aTempDb := IncludeTrailingPathDelimiter(GetTempDir) + TEMP_DB_PREFIX +
                 FormatDateTime(TEMP_DB_STAMP, Now) + '.db';
      if LogStoreBackup(aTempDb, report) then
         begin
         AddSupportFileIfPresent(Result, aTempDb, ExtractFileName(LogStoreFileName));
         end
      else
         begin
         aNotes := aNotes + Format(SSupportNoDatabase, [report]) + LineEnding;
         end;
      end;
end;

procedure TfrmSupportBundle.btnCreateClick(Sender: TObject);
var
   parts:   TSupportParts;
   files:   TSupportFiles;
   tempDb:  string;
   notes:   string;
   skipped: string;
   report:  string;
   zipPath: string;
   summary: string;
begin
   parts := [];
   if chkLog.Checked then
      begin
      Include(parts, spLog);
      end;
   if chkSettings.Checked then
      begin
      Include(parts, spSettings);
      end;
   if chkDatabase.Checked then
      begin
      Include(parts, spDatabase);
      end;
   if chkTiming.Visible and chkTiming.Checked then
      begin
      Include(parts, spTiming);
      end;

   if parts = [] then
      begin
      ShowMessage(SSupportNothingChosen);
      Exit;
      end;

   zipPath := SupportZipFolder + SupportBundleFileName(Now);
   Screen.Cursor := crHourGlass;
   try
      files := CollectFiles(parts, tempDb, notes);
      try
         if not WriteSupportZip(zipPath, files, skipped, report) then
            begin
            ShowMessage(Format(SSupportFailed, [report]));
            Exit;
            end;
      finally
         if (tempDb <> '') and FileExists(tempDb) then
            begin
            DeleteFile(tempDb);
            end;
      end;
   finally
      Screen.Cursor := crDefault;
   end;

   Logger.Info('Support zip written: %s', [zipPath]);

   RevealInFileManager(zipPath);

   summary := Format(SSupportDone, [LineEnding, zipPath, LineEnding + LineEnding]);
   if notes <> '' then
      begin
      summary := summary + LineEnding + LineEnding + notes;
      end;
   if skipped <> '' then
      begin
      summary := summary + LineEnding + LineEnding + SSupportSkipped + LineEnding + skipped;
      end;

   if not OpenURL(LclText(SupportMailtoUrl(TR4W_CURRENTVERSION, PLATFORM_NAME,
                                           ExtractFileName(zipPath)))) then
      begin
      Logger.Warn('Support zip: no email program answered the mailto: request');
      summary := summary + LineEnding + LineEnding + Format(SSupportNoMailClient, [SUPPORT_EMAIL]);
      end;

   ShowMessage(LclText(summary));
   ModalResult := mrOk;
end;

procedure ShowSupportBundle;
var
   frm: TfrmSupportBundle;
begin
   frm := TfrmSupportBundle.Create(nil);
   try
      OwnFormByMainWindow(frm);
      frm.ShowModal;
   finally
      frm.Free;
   end;
end;

end.
