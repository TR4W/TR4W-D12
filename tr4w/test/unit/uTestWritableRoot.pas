{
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
}
unit uTestWritableRoot;
{$I ..\..\src\tr4w.inc}

(* A READ-ONLY INSTALL FOLDER (issue 165, 2026-11-20).

  NY4I installed TR4W in C:\Program Files\TR4W and ran it as a standard user:
  "could not open its log file", then a raw RTL exception when the setup
  wizard saved. These pin the parts a unit test can reach:

    * the decision, with the probe INJECTED -- a writable folder changes
      nothing and creates nothing; a refused one moves to <base>\TR4W\,
      created once; no base keeps today's answer and says why;
    * an install under the shell's Program Files folders is redirected BY
      POLICY without asking the probe, so an elevated run agrees with a
      normal one; the match is on a path component, ignores case and
      separators, and a failed lookup leaves the probe to decide;
    * the shell's Roaming AppData answer beats the APPDATA variable, which
      is only the reported fallback;
    * --settings still wins over the redirect;
    * the operator's notice is due once per per-user root;
    * the first redirected run carries the install's settings across and
      never overwrites one already there;
    * every written-file kind answers what its accessor answers, and the
      contest-log composition is plain string work (the same on every
      platform);
    * a settings save the disk refuses leaves the old file byte-identical,
      raises nothing, tells the operator once and logs the reason;
    * the diagnostic-log message names tr4w.log and says it is NOT the
      contest log.

  A real read-only install cannot be made here (a read-only attribute on a
  Windows directory does not stop a file being created in it); the bench
  steps are in docs/BENCH_QUEUE.md. *)

interface

uses
   SysUtils, Classes, uFileText, uTR4WTestFramework, uAppPaths,
   uTR4WConfigFile, uSettingsModel, uAppStrings,
   utils_file;   (* LimitReportWritesForTests -- a disk that fills *)

type
   TWritableRootTests = class(TTestCase)
   private
      FScratch: string;
      function NewScratchDir(const aName: string): string;
   protected
      procedure Test_AWritableFolderChangesNothing;
      procedure Test_ARefusedFolderMovesUnderTheBase;
      procedure Test_NoBaseKeepsTodaysFolderAndSaysWhy;
      procedure Test_SettingsOverrideStillWins;
      procedure Test_TheNoticeIsDueOncePerRoot;
      procedure Test_TheFirstRunCarriesTheSettingsAcross;
      procedure Test_TheRealProbeLeavesNothingBehind;
      procedure Test_ThreadsMayProbeOneFolderTogether;
      procedure Test_EveryKindAnswersItsAccessor;
      procedure Test_ExportsGoBesideTheContestLog;
      procedure Test_OnlyTR4WsOwnFoldersUseTheOutputFolders;
      procedure Test_ALogElsewhereKeepsItsExports;
      procedure Test_AFileKeptBesideAnOldLogIsStillFound;
      procedure Test_ARefusedSettingsSaveKeepsTheOldFile;
      procedure Test_AFullDiskSettingsSaveSaysWhyAndLeavesNothing;
      procedure Test_TheLogMessageNamesTheDiagnosticLog;
      procedure Test_ProgramFilesIsMatchedOnAComponent;
      procedure Test_ProgramFilesMatchIgnoresCaseAndSeparators;
      procedure Test_OtherDrivesAndSharesAreNotProgramFiles;
      procedure Test_AThirtyTwoBitProcessSeesTheX86Folder;
      procedure Test_NoProgramFilesAnswerLeavesTheProbe;
      procedure Test_ThePolicyRedirectsWithoutProbing;
      procedure Test_ThePolicyWithNoBaseSaysWhy;
      procedure Test_TheShellAnswerBeatsTheEnvironment;
      procedure Test_TheProgramFilesNoticeIsTrueForAnAdministrator;
      procedure Test_ADownloadNeverTargetsAShippedPackage;
   public
      constructor Create(const AName: string);
      destructor Destroy; override;
      procedure RunAllTests; override;
   end;

implementation

function ProbeSaysYes(const aDir: string): boolean;
begin
   Result := True;
end;

function ProbeSaysNo(const aDir: string): boolean;
begin
   Result := False;
end;

var
   GProbeCalls: integer = 0;

(* An elevated administrator: the folder accepts a file. Counts its calls so
  a test can prove the policy never asked. *)
function CountingProbeSaysYes(const aDir: string): boolean;
begin
   Inc(GProbeCalls);
   Result := True;
end;

const
   (* What a 64-bit TR4W gets from the shell on a stock 64-bit Windows. *)
   PF    = 'C:\Program Files';
   PFX86 = 'C:\Program Files (x86)';

var
   GNoticeCount: integer = 0;
   GNoticeFile: string = '';

function CountNotice(const aFileName, aReason: string): boolean;
begin
   Inc(GNoticeCount);
   GNoticeFile := aFileName;
   Result := True;
end;

(* A hook that could not show anything: the latch must stay open. *)
function NoticeNotShown(const aFileName, aReason: string): boolean;
begin
   Inc(GNoticeCount);
   Result := False;
end;

procedure RemoveTree(const aDir: string);
var
   rec: TSearchRec;
   dir: string;
begin
   dir := IncludeTrailingPathDelimiter(aDir);
   if FindFirst(AnsiString(dir + '*'), faAnyFile, rec) = 0 then
      begin
      try
         repeat
            if (rec.Name = '.') or (rec.Name = '..') then
               begin
               Continue;
               end;
            if (rec.Attr and faDirectory) <> 0 then
               begin
               RemoveTree(dir + rec.Name);
               end
            else
               begin
               DeleteFile(dir + rec.Name);
               end;
         until FindNext(rec) <> 0;
      finally
         FindClose(rec);
      end;
      end;
   RemoveDir(aDir);
end;

constructor TWritableRootTests.Create(const AName: string);
begin
   inherited Create(AName);
   FScratch := IncludeTrailingPathDelimiter(
                  TempDirectory + 'tr4w_writableroot_' + TGUID.NewGuid.ToString);
   ForceDirectories(FScratch);
end;

destructor TWritableRootTests.Destroy;
begin
   RemoveTree(FScratch);
   inherited Destroy;
end;

function TWritableRootTests.NewScratchDir(const aName: string): string;
begin
   Result := IncludeTrailingPathDelimiter(FScratch + aName);
   ForceDirectories(Result);
end;

procedure TWritableRootTests.Test_AWritableFolderChangesNothing;
var
   install, base, root, problem: string;
   redirected, created: boolean;
begin
   BeginTest('Test_AWritableFolderChangesNothing');
   install := NewScratchDir('install-writable');
   base    := NewScratchDir('appdata-writable');
   root := ChooseWritableRoot(install, base, False, @ProbeSaysYes, redirected, created, problem);
   CheckEquals(install, root, 'a writable program folder is the answer, unchanged');
   CheckFalse(redirected, 'not redirected');
   CheckFalse(created, 'nothing created');
   CheckEquals('', problem, 'no problem');
   CheckFalse(DirectoryExists(base + 'TR4W'), 'no per-user folder was made');
end;

procedure TWritableRootTests.Test_ARefusedFolderMovesUnderTheBase;
var
   install, base, root, problem: string;
   redirected, created: boolean;
begin
   BeginTest('Test_ARefusedFolderMovesUnderTheBase');
   install := NewScratchDir('install-refused');
   base    := NewScratchDir('appdata-refused');
   root := ChooseWritableRoot(install, base, False, @ProbeSaysNo, redirected, created, problem);
   CheckEquals(base + 'TR4W' + PathDelim, root, 'the per-user root under the base');
   CheckTrue(redirected, 'redirected');
   CheckTrue(created, 'this call created the per-user root');
   CheckTrue(DirectoryExists(root), 'the per-user root exists');
   CheckEquals('', problem, 'no problem');

   root := ChooseWritableRoot(install, base, False, @ProbeSaysNo, redirected, created, problem);
   CheckTrue(redirected, 'still redirected on the next run');
   CheckFalse(created, 'and not created a second time');
end;

procedure TWritableRootTests.Test_NoBaseKeepsTodaysFolderAndSaysWhy;
var
   install, root, problem: string;
   redirected, created: boolean;
begin
   BeginTest('Test_NoBaseKeepsTodaysFolderAndSaysWhy');
   install := NewScratchDir('install-nobase');
   root := ChooseWritableRoot(install, '', False, @ProbeSaysNo, redirected, created, problem);
   CheckEquals(install, root, 'no APPDATA: the program folder, as before');
   CheckFalse(redirected, 'not redirected');
   CheckTrue(Pos('APPDATA', problem) > 0, 'the problem names APPDATA: ' + problem);
end;

procedure TWritableRootTests.Test_SettingsOverrideStillWins;
var
   named, redirectedDefault: string;
begin
   BeginTest('Test_SettingsOverrideStillWins');
   named := NewScratchDir('corpus-settings') + 'tr4w.json';
   redirectedDefault := NewScratchDir('appdata-default') + 'TR4W' + PathDelim
                        + 'settings' + PathDelim;
   CheckEquals(ExtractFilePath(named), WritableSettingsDirFor(named, redirectedDefault),
               '--settings names the folder even when the default is redirected');
   CheckEquals(redirectedDefault, WritableSettingsDirFor('', redirectedDefault),
               'no --settings: the default');
end;

procedure TWritableRootTests.Test_TheNoticeIsDueOncePerRoot;
var
   root: string;
begin
   BeginTest('Test_TheNoticeIsDueOncePerRoot');
   root := NewScratchDir('appdata-notice');
   CheckFalse(WritableRootNoticeDue(False, root), 'never due when not redirected');
   CheckTrue(WritableRootNoticeDue(True, root), 'due the first time');
   RecordWritableRootNotice(root, 'C:\Program Files\TR4W\', True);
   CheckTrue(FileExists(root + WRITABLE_ROOT_NOTE), 'the note is written');
   CheckFalse(WritableRootNoticeDue(True, root), 'not due once the note is there');
end;

procedure TWritableRootTests.Test_TheFirstRunCarriesTheSettingsAcross;
var
   install, root, copied: string;
   lines: TStringList;
begin
   BeginTest('Test_TheFirstRunCarriesTheSettingsAcross');
   install := NewScratchDir('install-seed');
   root    := NewScratchDir('appdata-seed');
   ForceDirectories(install + 'settings');
   ForceDirectories(root + 'settings');
   lines := TStringList.Create;
   try
      lines.Text := '{"from":"install"}';
      lines.SaveToFile(AnsiString(install + 'settings' + PathDelim + 'tr4w.json'));
      lines.Text := 'pos';
      lines.SaveToFile(AnsiString(install + 'settings' + PathDelim + 'tr4w.pos'));
      lines.Text := 'already here';
      lines.SaveToFile(AnsiString(root + 'settings' + PathDelim + 'tr4w.pos'));

      copied := SeedPerUserSettings(install, root);
      CheckEquals('tr4w.json', copied, 'only the file the root did not have');
      lines.LoadFromFile(AnsiString(root + 'settings' + PathDelim + 'tr4w.json'));
      CheckEquals('{"from":"install"}', Trim(lines.Text), 'the settings came across');
      lines.LoadFromFile(AnsiString(root + 'settings' + PathDelim + 'tr4w.pos'));
      CheckEquals('already here', Trim(lines.Text), 'an existing file is never overwritten');
      CheckTrue(FileExists(install + 'settings' + PathDelim + 'tr4w.json'),
                'the install''s copy is left where it was');
      CheckEquals('', SeedPerUserSettings(install, root), 'a second seed copies nothing');
   finally
      lines.Free;
   end;
end;

procedure TWritableRootTests.Test_TheRealProbeLeavesNothingBehind;
var
   dir: string;
   rec: TSearchRec;
   found: integer;
begin
   BeginTest('Test_TheRealProbeLeavesNothingBehind');
   dir := NewScratchDir('probe');
   CheckTrue(DirectoryIsWritable(dir), 'a temp folder accepts a file');
   found := 0;
   if FindFirst(AnsiString(dir + '*'), faAnyFile, rec) = 0 then
      begin
      try
         repeat
            if (rec.Name <> '.') and (rec.Name <> '..') then
               begin
               Inc(found);
               end;
         until FindNext(rec) <> 0;
      finally
         FindClose(rec);
      end;
      end;
   CheckEquals(0, found, 'the probe deleted its file');
   CheckFalse(DirectoryIsWritable(dir + 'no-such-folder'), 'a missing folder is not writable');
   CheckFalse(DirectoryIsWritable(''), 'no folder is not writable');
end;

type
   TProbingThread = class(TThread)
   private
      FDir: string;
      FRefused: integer;
   protected
      procedure Execute; override;
   public
      constructor CreateFor(const aDir: string);
      property Refused: integer read FRefused;
   end;

constructor TProbingThread.CreateFor(const aDir: string);
begin
   FDir := aDir;
   inherited Create(True);
end;

procedure TProbingThread.Execute;
var
   i: integer;
begin
   for i := 1 to 200 do
      begin
      if not DirectoryIsWritable(FDir) then
         begin
         Inc(FRefused);
         end;
      end;
end;

(* Issue 536: two threads that used one probe file could refuse a good folder. *)
procedure TWritableRootTests.Test_ThreadsMayProbeOneFolderTogether;
var
   threads: array[1..4] of TProbingThread;
   dir: string;
   i: integer;
begin
   BeginTest('Test_ThreadsMayProbeOneFolderTogether');
   dir := NewScratchDir('probes');
   for i := Low(threads) to High(threads) do
      begin
      threads[i] := TProbingThread.CreateFor(dir);
      end;
   for i := Low(threads) to High(threads) do
      begin
      threads[i].Start;
      end;
   for i := Low(threads) to High(threads) do
      begin
      threads[i].WaitFor;
      CheckEquals(0, threads[i].Refused, 'a writable folder is never refused');
      threads[i].Free;
      end;
end;

procedure TWritableRootTests.Test_EveryKindAnswersItsAccessor;
begin
   BeginTest('Test_EveryKindAnswersItsAccessor');
   (* Platform-neutral: on every platform each kind must be its accessor, so
     routing a writer through WrittenFilePath can never move a file. *)
   CheckEquals(IncludeTrailingPathDelimiter(SettingsDir), WrittenFileDir(wfSettings), 'settings');
   CheckEquals(IncludeTrailingPathDelimiter(LogDir), WrittenFileDir(wfDiagnosticLog), 'diagnostic log');
   CheckEquals(IncludeTrailingPathDelimiter(LogDir), WrittenFileDir(wfCrashLog), 'crash log');
   CheckEquals(IncludeTrailingPathDelimiter(DatabasesDir), WrittenFileDir(wfContestLog), 'contest log');
   CheckEquals(ContestDir + 'databases' + PathDelim, DatabasesDir, 'the databases folder');
   CheckEquals(ContestDir + 'exports' + PathDelim, WrittenFileDir(wfExport), 'exports');
   CheckEquals(ContestDir + 'reports' + PathDelim, WrittenFileDir(wfReport), 'reports');
   CheckEquals(IncludeTrailingPathDelimiter(BackupDir), WrittenFileDir(wfBackup), 'backup');
   CheckEquals(IncludeTrailingPathDelimiter(DownloadedDataDir), WrittenFileDir(wfDownload), 'download');
   CheckEquals(IncludeTrailingPathDelimiter(StationStateDir), WrittenFileDir(wfStationState), 'station state');
   CheckEquals(WrittenFileDir(wfStationState) + 'bandmap.bin',
               WrittenFilePath(wfStationState, 'bandmap.bin'), 'the path is the folder plus the name');
{$IFNDEF WINDOWS}
   (* Off Windows the station-state files are NOT in DataDir: that is the
     signed .app's Resources or the AppImage mount, and bandmap.bin got
     "Permission denied" there (NY4I's Mac, 2026-11-23). *)
   CheckTrue(IncludeTrailingPathDelimiter(DataDir) <> WrittenFileDir(wfStationState),
             'off Windows the station state is not the read-only DataDir');
   CheckFalse(WritableFilesRedirected, 'off Windows nothing is ever redirected');
   CheckEquals('', WritableFilesRoot, 'off Windows there is no single root');
{$ELSE}
   (* The test binary runs from a writable folder: nothing moves. *)
   CheckFalse(WritableFilesRedirected, 'the test folder is writable, so not redirected');
   CheckEquals(IncludeTrailingPathDelimiter(GetCurrentDir), WritableFilesRoot,
               'and the root is the working directory, as before');
   CheckEquals(DataDir, StationStateDir, 'station state is the program folder, as before');
{$ENDIF}
end;

procedure TWritableRootTests.Test_ExportsGoBesideTheContestLog;
begin
   BeginTest('Test_ExportsGoBesideTheContestLog');
   (* Built with PathDelim, not a spelled separator: ExtractFilePath splits
     at the platform's separators only, so a Windows-spelled path is one
     file name on Linux. The composition is the same on every platform. *)
   CheckEquals(PathDelim + 'home' + PathDelim + 'op' + PathDelim + 'tr4w' + PathDelim + 'a.adi',
               BesideContestLogFilePath(PathDelim + 'home' + PathDelim + 'op' + PathDelim
                                        + 'tr4w' + PathDelim + 'a.db', 'a.adi'),
               'an export goes in the log''s own folder');
{$IFDEF WINDOWS}
   CheckEquals('C:\Users\op\AppData\Roaming\TR4W\a.log',
               BesideContestLogFilePath('C:\Users\op\AppData\Roaming\TR4W\a.db', 'a.log'),
               'a redirected Windows log takes its exports with it');
{$ENDIF}
   CheckEquals('a.log', BesideContestLogFilePath('a.db', 'a.log'),
               'a bare name stays a bare name');
end;

(* Issue 499. Pure: the folder of a log against the folder TR4W keeps logs in. *)
procedure TWritableRootTests.Test_OnlyTR4WsOwnFoldersUseTheOutputFolders;
var
   root: string;
begin
   BeginTest('Test_OnlyTR4WsOwnFoldersUseTheOutputFolders');
   root := PathDelim + 'op' + PathDelim + 'tr4w';
   CheckTrue(IsTR4WLogFolder(root, root), 'the old place');
   CheckTrue(IsTR4WLogFolder(root + PathDelim, root), 'a trailing separator does not matter');
   CheckTrue(IsTR4WLogFolder(root + PathDelim + 'databases' + PathDelim, root), 'the databases folder');
   CheckFalse(IsTR4WLogFolder(root + PathDelim + '2026 CWT' + PathDelim, root),
              'a folder of the operator''s own inside it is not');
   CheckFalse(IsTR4WLogFolder(root + 'x', root), 'nor a longer name');
   CheckFalse(IsTR4WLogFolder(PathDelim + 'share' + PathDelim + 'databases', root),
              'nor somebody else''s databases folder');
   CheckFalse(IsTR4WLogFolder('', root), 'nor a log with no folder');
end;

procedure TWritableRootTests.Test_ALogElsewhereKeepsItsExports;
var
   elsewhere: string;
begin
   BeginTest('Test_ALogElsewhereKeepsItsExports');
   elsewhere := NewScratchDir('elsewhere') + 'a.adi';
   CheckEquals(elsewhere, LogOutputFilePath(wfExport, elsewhere), 'an export stays beside it');
   CheckEquals(elsewhere, LogOutputFilePath(wfReport, elsewhere), 'and so does a report');
   CheckEquals(WrittenFileDir(wfExport) + 'a.adi',
               LogOutputFilePath(wfExport, DatabasesDir + 'a.adi'), 'a log in databases');
   CheckEquals(WrittenFileDir(wfExport) + 'a.adi',
               LogOutputFilePath(wfExport, ContestDir + 'a.adi'), 'a log in the old place');
   CheckEquals(WrittenFileDir(wfReport) + 'Summary.txt',
               LogOutputFilePath(wfReport, DatabasesDir + 'Summary.txt'), 'a report');
   CheckEquals('a.adi', LogOutputFilePath(wfExport, 'a.adi'), 'a bare name stays bare');
end;

procedure TWritableRootTests.Test_AFileKeptBesideAnOldLogIsStillFound;
var
   name: string;
begin
   BeginTest('Test_AFileKeptBesideAnOldLogIsStillFound');
   name := 'tr4w-test-499-' + IntToStr(GetProcessID) + '.dom';
   CheckEquals(DatabasesDir, ContestFileFolder(DatabasesDir, name), 'in neither: the log''s folder');
   WriteAllTextUTF8(ContestDir + name, 'x');
   try
      CheckEquals(ContestDir, ContestFileFolder(DatabasesDir, name), 'where it was before');
      WriteAllTextUTF8(DatabasesDir + name, 'x');
      try
         CheckEquals(DatabasesDir, ContestFileFolder(DatabasesDir, name), 'the log''s own folder first');
      finally
         DeleteFile(DatabasesDir + name);
      end;
      CheckEquals(FScratch, ContestFileFolder(FScratch, name),
                  'a log kept elsewhere never reads TR4W''s folder');
   finally
      DeleteFile(ContestDir + name);
   end;
end;

(* ISSUE 311: A SETTINGS SAVE ON A FULL DISK. The disk fills while tr4w.json.new
  is being written -- utils_file's LimitReportWritesForTests, as the report
  test makes it. The save answers False, the old file is byte-identical, no
  .new or .partial is left behind (the full-disk run found an empty
  tr4w.json.new), and the reason is the cause, not "Stream write error". *)
procedure TWritableRootTests.Test_AFullDiskSettingsSaveSaysWhyAndLeavesNothing;
var
   dir, fn, before: string;
   settings: TR4WSettings;
   saved: boolean;
begin
   BeginTest('Test_AFullDiskSettingsSaveSaysWhyAndLeavesNothing');
   dir := NewScratchDir('full-save');
   fn  := dir + 'tr4w.json';
   WriteAllTextUTF8(fn, '{"settings":{"marker":"the old file"}}');
   before := ReadAllTextUTF8(fn);

   GNoticeCount := 0;
   ForgetConfigWriteNotice;
   SetConfigWriteNotice(CountNotice);
   settings := TR4WSettings.Create;
   try
      LimitReportWritesForTests(10);
      try
         saved := SaveSettings(fn, settings);
      finally
         LimitReportWritesForTests(-1);
      end;
      CheckFalse(saved, 'the save answered False');
      CheckEquals(before, ReadAllTextUTF8(fn), 'the previous file is byte-identical');
      CheckFalse(FileExists(fn + '.new'), 'no .new is left behind');
      CheckFalse(FileExists(fn + '.new.partial'), 'and no partial file');
      CheckEquals(1, GNoticeCount, 'the operator is told');
      CheckEquals(fn, GNoticeFile, 'the notice names the file');
      CheckTrue(Pos('the disk may be full', LastConfigWriteFailure) > 0,
                'the reason is the cause: ' + LastConfigWriteFailure);
      CheckTrue(Pos('Stream write error', LastConfigWriteFailure) = 0,
                'not the stream''s words');
   finally
      LimitReportWritesForTests(-1);
      settings.Free;
      SetConfigWriteNotice(nil);
      ForgetConfigWriteNotice;
   end;

   settings := TR4WSettings.Create;
   try
      CheckTrue(SaveSettings(fn, settings), 'with room again, a save works');
      CheckEquals('', LastConfigWriteFailure, 'and clears the reason');
   finally
      settings.Free;
   end;
end;

procedure TWritableRootTests.Test_ARefusedSettingsSaveKeepsTheOldFile;
var
   dir, fn, before, after: string;
   settings: TR4WSettings;
   saved, escaped: boolean;
begin
   BeginTest('Test_ARefusedSettingsSaveKeepsTheOldFile');
   dir := NewScratchDir('refused-save');
   fn  := dir + 'tr4w.json';
   WriteAllTextUTF8(fn, '{"settings":{"marker":"the old file"}}');
   before := ReadAllTextUTF8(fn);

   (* A FOLDER WHERE THE .new FILE MUST GO: creating the file fails exactly
     as an access-denied folder does, and a unit test can make it. *)
   ForceDirectories(fn + '.new');

   GNoticeCount := 0;
   ForgetConfigWriteNotice;
   SetConfigWriteNotice(CountNotice);
   settings := TR4WSettings.Create;
   try
      escaped := False;
      saved   := True;
      try
         saved := SaveSettings(fn, settings);
         SaveSettings(fn, settings);
      except
         on E: Exception do
            begin
            escaped := True;
            end;
      end;
      CheckFalse(escaped, 'no exception escaped the refused save');
      CheckFalse(saved, 'the save answered False');
      after := ReadAllTextUTF8(fn);
      CheckEquals(before, after, 'the previous file is byte-identical');
      CheckEquals(1, GNoticeCount, 'two failures, one notice');
      CheckEquals(fn, GNoticeFile, 'the notice names the file');
      CheckTrue(LastConfigWriteFailure <> '', 'the reason is kept: ' + LastConfigWriteFailure);

      (* A hook that could not show anything leaves the latch open, so the
        operator is still told by the next failure that CAN be shown. *)
      GNoticeCount := 0;
      ForgetConfigWriteNotice;
      SetConfigWriteNotice(NoticeNotShown);
      SaveSettings(fn, settings);
      SetConfigWriteNotice(CountNotice);
      SaveSettings(fn, settings);
      CheckEquals(2, GNoticeCount, 'an unshown notice is offered again');
   finally
      settings.Free;
      SetConfigWriteNotice(nil);
      ForgetConfigWriteNotice;
      RemoveDir(fn + '.new');
   end;

   (* And once the folder is fixed, a save works and clears the reason. *)
   settings := TR4WSettings.Create;
   try
      CheckTrue(SaveSettings(fn, settings), 'a save into a writable folder works');
      CheckEquals('', LastConfigWriteFailure, 'and clears the reason');
   finally
      settings.Free;
   end;
end;

procedure TWritableRootTests.Test_TheLogMessageNamesTheDiagnosticLog;
var
   text: string;
begin
   BeginTest('Test_TheLogMessageNamesTheDiagnosticLog');
   text := UnicodeFormat(SDiagnosticLogUnavailable, ['Access is denied', 'C:\somewhere\']);
   CheckTrue(Pos('diagnostic log', text) > 0, 'it says diagnostic log');
   CheckTrue(Pos('tr4w.log', text) > 0, 'it names tr4w.log');
   CheckTrue(Pos('NOT your contest log', text) > 0, 'it says it is not the contest log');
   CheckTrue(Pos('its log file', text) = 0, 'the ambiguous old wording is gone');
   CheckTrue(Pos('C:\somewhere\', text) > 0, 'it names the folder TR4W writes to');
   CheckTrue(Pos('Access is denied', text) > 0, 'it carries the system''s reason');
   text := UnicodeFormat(SSettingsNotSaved, ['C:\x\tr4w.json', 'Access is denied']);
   CheckTrue(Pos('C:\x\tr4w.json', text) > 0, 'the settings notice names the file');
   CheckTrue(Pos('was not changed', text) > 0, 'and says the file on disk was not changed');
   text := UnicodeFormat(SWritableRootMoved, ['C:\Program Files\TR4W\', 'C:\AppData\TR4W\']);
   CheckTrue((Pos('C:\Program Files\TR4W\', text) > 0) and (Pos('C:\AppData\TR4W\', text) > 0),
             'the move notice names both folders');
end;

(* ------------------------------------------------------------------------
  THE PROGRAM FILES POLICY (NY4I, 2026-11-20). Pure string work with the
  shell's answers injected, so these run identically on every platform.
  ------------------------------------------------------------------------ *)

procedure TWritableRootTests.Test_ProgramFilesIsMatchedOnAComponent;
begin
   BeginTest('Test_ProgramFilesIsMatchedOnAComponent');
   CheckTrue(InstallIsUnderProgramFiles('C:\Program Files\TR4W', PF, PFX86),
             'the default install folder is under Program Files');
   CheckTrue(InstallIsUnderProgramFiles('C:\Program Files\Ham\TR4W\', PF, PFX86),
             'a deeper folder is under it too');
   CheckTrue(InstallIsUnderProgramFiles('C:\Program Files (x86)\TR4W\', PF, PFX86),
             'the X86 folder counts');
   CheckTrue(InstallIsUnderProgramFiles('C:\Program Files', PF, PFX86),
             'Program Files itself counts');
   CheckFalse(InstallIsUnderProgramFiles('C:\Program Files Extra\x', PF, PFX86),
              'a sibling whose name starts the same is NOT under it');
   CheckFalse(InstallIsUnderProgramFiles('C:\Program FilesTR4W', PF, PFX86),
              'a name with no separator after the folder is NOT under it');
   CheckFalse(InstallIsUnderProgramFiles('C:\radio\tr4w\', PF, PFX86),
              'C:\radio\tr4w is not');
   CheckFalse(InstallIsUnderProgramFiles('C:\tr4w\', PF, PFX86), 'C:\tr4w is not');
   CheckFalse(InstallIsUnderProgramFiles('C:\', PF, PFX86),
              'the drive root is not inside Program Files');
end;

procedure TWritableRootTests.Test_ProgramFilesMatchIgnoresCaseAndSeparators;
begin
   BeginTest('Test_ProgramFilesMatchIgnoresCaseAndSeparators');
   CheckTrue(InstallIsUnderProgramFiles('c:\PROGRAM FILES\tr4w', PF, PFX86),
             'case is ignored');
   CheckTrue(InstallIsUnderProgramFiles('C:\Program Files\TR4W', 'C:\Program Files\', ''),
             'a trailing separator on the shell''s answer is ignored');
   CheckTrue(InstallIsUnderProgramFiles('C:\Program Files\', PF, ''),
             'a trailing separator on the install folder is ignored');
   CheckTrue(InstallIsUnderProgramFiles('C:/Program Files/TR4W/', PF, PFX86),
             'forward slashes are folded');
   CheckTrue(PathIsWithinFolder('C:\Program Files\\TR4W', 'C:\Program Files\\'),
             'a doubled trailing separator on the folder is ignored');
end;

procedure TWritableRootTests.Test_OtherDrivesAndSharesAreNotProgramFiles;
begin
   BeginTest('Test_OtherDrivesAndSharesAreNotProgramFiles');
   CheckFalse(InstallIsUnderProgramFiles('\\server\share\Program Files\TR4W', PF, PFX86),
              'a UNC path is not the local Program Files');
   CheckFalse(InstallIsUnderProgramFiles('Z:\Program Files\TR4W', PF, PFX86),
              'a mapped drive is not the local Program Files');
   CheckFalse(InstallIsUnderProgramFiles('D:\Program Files\TR4W', PF, PFX86),
              'another drive''s folder of the same name is not');
   CheckTrue(InstallIsUnderProgramFiles('D:\Program Files\TR4W', 'D:\Program Files', ''),
             'but Program Files moved to D: is matched where the shell says it is');
   CheckTrue(PathIsWithinFolder('\\server\share\apps\TR4W', '\\server\share\apps'),
             'UNC paths compare on components like any other');
end;

procedure TWritableRootTests.Test_AThirtyTwoBitProcessSeesTheX86Folder;
begin
   BeginTest('Test_AThirtyTwoBitProcessSeesTheX86Folder');
   (* A 32-bit process on 64-bit Windows is answered the X86 folder for BOTH
     lookups. TR4W is 64-bit only; this pins that the comparison still holds
     for whatever the shell says. *)
   CheckTrue(InstallIsUnderProgramFiles('C:\Program Files (x86)\TR4W', PFX86, PFX86),
             'the X86 folder answered twice still matches');
   CheckFalse(InstallIsUnderProgramFiles('C:\Program Files\TR4W', PFX86, PFX86),
              'and the folder it was not told about does not');
end;

procedure TWritableRootTests.Test_NoProgramFilesAnswerLeavesTheProbe;
var
   install, base, root, problem: string;
   redirected, created: boolean;
begin
   BeginTest('Test_NoProgramFilesAnswerLeavesTheProbe');
   CheckFalse(InstallIsUnderProgramFiles('C:\Program Files\TR4W', '', ''),
              'a failed lookup matches nothing');
   CheckFalse(PathIsWithinFolder('C:\anything', ''), 'an empty folder contains nothing');
   CheckFalse(PathIsWithinFolder('', PF), 'an empty path is inside nothing');

   (* So the decision falls back to the probe alone: writable stays put. *)
   install := NewScratchDir('install-nolookup');
   base    := NewScratchDir('appdata-nolookup');
   root := ChooseWritableRoot(install, base,
                              InstallIsUnderProgramFiles(install, '', ''),
                              @ProbeSaysYes, redirected, created, problem);
   CheckEquals(install, root, 'no Program Files answer: the probe decides');
   CheckFalse(redirected, 'and a writable folder is not redirected');
end;

procedure TWritableRootTests.Test_ThePolicyRedirectsWithoutProbing;
var
   install, base, root, problem: string;
   redirected, created: boolean;
begin
   BeginTest('Test_ThePolicyRedirectsWithoutProbing');
   install := NewScratchDir('install-policy');
   base    := NewScratchDir('appdata-policy');
   GProbeCalls := 0;
   root := ChooseWritableRoot(install, base, True, @CountingProbeSaysYes,
                              redirected, created, problem);
   CheckEquals(base + 'TR4W' + PathDelim, root,
               'under Program Files an administrator still gets the per-user root');
   CheckTrue(redirected, 'redirected by policy');
   CheckTrue(created, 'the per-user root was made');
   CheckEquals('', problem, 'no problem');
   CheckEquals(0, GProbeCalls, 'the probe was never asked');

   (* A standard user on the same install lands in the SAME place. *)
   root := ChooseWritableRoot(install, base, True, @ProbeSaysNo,
                              redirected, created, problem);
   CheckEquals(base + 'TR4W' + PathDelim, root, 'a standard user agrees');
   CheckFalse(created, 'and it is not made twice');
end;

procedure TWritableRootTests.Test_ThePolicyWithNoBaseSaysWhy;
var
   install, root, problem: string;
   redirected, created: boolean;
begin
   BeginTest('Test_ThePolicyWithNoBaseSaysWhy');
   install := NewScratchDir('install-policy-nobase');
   root := ChooseWritableRoot(install, '', True, @ProbeSaysYes,
                              redirected, created, problem);
   CheckEquals(install, root, 'no per-user folder: the program folder, as before');
   CheckFalse(redirected, 'not redirected');
   CheckTrue(Pos('Program Files', problem) > 0, 'the problem names the policy: ' + problem);
   CheckTrue(Pos('APPDATA', problem) > 0, 'and the missing per-user folder: ' + problem);
end;

procedure TWritableRootTests.Test_TheShellAnswerBeatsTheEnvironment;
var
   note: string;
begin
   BeginTest('Test_TheShellAnswerBeatsTheEnvironment');
   CheckEquals('C:\Users\op\AppData\Roaming',
               ChoosePerUserBase('C:\Users\op\AppData\Roaming', 'C:\wrong', note),
               'the shell''s answer is used when it gives one');
   CheckEquals('', note, 'and nothing is reported');

   CheckEquals('C:\from-env',
               ChoosePerUserBase('', 'C:\from-env', note),
               'the environment is the fallback');
   CheckTrue((Pos('APPDATA', note) > 0) and (Pos('C:\from-env', note) > 0),
             'and the note names the source and its value: ' + note);

   CheckEquals('', ChoosePerUserBase('', '', note), 'neither: nothing');
   CheckTrue(Pos('neither', note) > 0, 'and the note says neither answered: ' + note);
end;

procedure TWritableRootTests.Test_TheProgramFilesNoticeIsTrueForAnAdministrator;
var
   text, root: string;
   lines: TStringList;
begin
   BeginTest('Test_TheProgramFilesNoticeIsTrueForAnAdministrator');
   text := UnicodeFormat(SWritableRootMovedProgramFiles,
                         ['C:\Program Files\TR4W\', 'C:\AppData\TR4W\']);
   CheckTrue((Pos('C:\Program Files\TR4W\', text) > 0) and (Pos('C:\AppData\TR4W\', text) > 0),
             'the Program Files notice names both folders');
   CheckTrue(Pos('cannot save', text) = 0,
             'and does not claim the folder refuses files (an administrator''s does not)');
   CheckTrue(Pos('administrator', text) > 0, 'it says an elevated run agrees');

   root := NewScratchDir('appdata-notice-policy');
   RecordWritableRootNotice(root, 'C:\Program Files\TR4W\', True);
   lines := TStringList.Create;
   try
      lines.LoadFromFile(AnsiString(root + WRITABLE_ROOT_NOTE));
      CheckTrue(Pos('under Program Files', lines.Text) > 0, 'the note gives the policy reason');
      CheckTrue(Pos('does not accept new files', lines.Text) = 0,
                'and not the probe''s');
   finally
      lines.Free;
   end;
   CheckFalse(WritableRootNoticeDue(True, root), 'and the notice is then not due again');
end;

procedure TWritableRootTests.Test_ADownloadNeverTargetsAShippedPackage;
const
   SETTINGS_COPY = '/Users/op/Library/Application Support/TR4W/TRMASTER.DTA';
   BUNDLE_COPY   = '/Applications/TR4W.app/Contents/Resources/TRMASTER.DTA';
   CONTEST_COPY  = '/Users/op/tr4w/TRMASTER.DTA';
   PF_COPY       = 'C:\Program Files\TR4W\TRMASTER.DTA';
   APPIMAGE_COPY = '/tmp/.mount_TR4W-5EnhBOm/usr/bin/TRMASTER.DTA';
begin
   BeginTest('Test_ADownloadNeverTargetsAShippedPackage');
   CheckTrue(PathIsInsideShippedPackage(BUNDLE_COPY), 'a file in a .app bundle is packaged');
   CheckTrue(PathIsInsideShippedPackage('/applications/tr4w.APP/contents/Resources/x'),
             'case does not matter');
   CheckTrue(PathIsInsideShippedPackage(APPIMAGE_COPY), 'a file in an AppImage mount is packaged');
   CheckFalse(PathIsInsideShippedPackage(CONTEST_COPY), 'a contest folder is not');
   CheckFalse(PathIsInsideShippedPackage(PF_COPY), 'Program Files is not');
   CheckFalse(PathIsInsideShippedPackage('/Users/op/my.app/TRMASTER.DTA'),
              'a folder merely named .app, with no Contents, is not a bundle');

   (* The bug: the bundle folder is WRITABLE to its owner. *)
   CheckEquals(SETTINGS_COPY,
               DownloadTargetFor(BUNDLE_COPY, SETTINGS_COPY, True, False, True),
               'a writable bundle copy goes to the settings tier');
   CheckEquals(SETTINGS_COPY,
               DownloadTargetFor(APPIMAGE_COPY, SETTINGS_COPY, True, False, True),
               'an AppImage mount copy goes to the settings tier');
   CheckEquals(CONTEST_COPY,
               DownloadTargetFor(CONTEST_COPY, SETTINGS_COPY, True, False, True),
               'the contest-folder copy still updates in place');
   CheckEquals(PF_COPY,
               DownloadTargetFor(PF_COPY, 'C:\Users\op\AppData\Roaming\TR4W\settings\TRMASTER.DTA',
                                 True, False, True),
               'a writable Program Files copy is unchanged');
   CheckEquals(SETTINGS_COPY,
               DownloadTargetFor(PF_COPY, SETTINGS_COPY, True, True, True),
               'a redirected run goes to the settings tier');
   CheckEquals(SETTINGS_COPY,
               DownloadTargetFor(CONTEST_COPY, SETTINGS_COPY, True, False, False),
               'a folder that refuses a file goes to the settings tier');
   CheckEquals(SETTINGS_COPY,
               DownloadTargetFor(CONTEST_COPY, SETTINGS_COPY, False, False, True),
               'no file yet goes to the settings tier');
end;

procedure TWritableRootTests.RunAllTests;
begin
   Test_AWritableFolderChangesNothing;
   Test_ARefusedFolderMovesUnderTheBase;
   Test_NoBaseKeepsTodaysFolderAndSaysWhy;
   Test_SettingsOverrideStillWins;
   Test_TheNoticeIsDueOncePerRoot;
   Test_TheFirstRunCarriesTheSettingsAcross;
   Test_TheRealProbeLeavesNothingBehind;
   Test_ThreadsMayProbeOneFolderTogether;
   Test_EveryKindAnswersItsAccessor;
   Test_ExportsGoBesideTheContestLog;
   Test_OnlyTR4WsOwnFoldersUseTheOutputFolders;
   Test_ALogElsewhereKeepsItsExports;
   Test_AFileKeptBesideAnOldLogIsStillFound;
   Test_ARefusedSettingsSaveKeepsTheOldFile;
   Test_AFullDiskSettingsSaveSaysWhyAndLeavesNothing;
   Test_TheLogMessageNamesTheDiagnosticLog;
   Test_ProgramFilesIsMatchedOnAComponent;
   Test_ProgramFilesMatchIgnoresCaseAndSeparators;
   Test_OtherDrivesAndSharesAreNotProgramFiles;
   Test_AThirtyTwoBitProcessSeesTheX86Folder;
   Test_NoProgramFilesAnswerLeavesTheProbe;
   Test_ThePolicyRedirectsWithoutProbing;
   Test_ThePolicyWithNoBaseSaysWhy;
   Test_TheShellAnswerBeatsTheEnvironment;
   Test_TheProgramFilesNoticeIsTrueForAnAdministrator;
   Test_ADownloadNeverTargetsAShippedPackage;
end;

end.
