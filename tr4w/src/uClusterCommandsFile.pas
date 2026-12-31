unit uClusterCommandsFile;

(* WHERE THE DX CLUSTER WINDOW'S COMMANDS FILE IS, AND HOW AN OPERATOR GETS
  A COPY THEY MAY EDIT (issue 404).

  A LEAF, deliberately -- the directories are parameters, so every decision
  below can be pinned against a temporary folder without a form, a contest or
  uAppPaths.  uTelnet supplies the real three:

    contest folder   the open contest log's folder (TR4W_LOG_PATH_NAME)
    settings folder  uAppPaths.WritableSettingsDir -- writable on every
                     platform and moved by --settings
    install folder   uAppPaths.DataDir -- READ-ONLY: inside the signed bundle
                     on macOS, a read-only mount in an AppImage, and the
                     install folder (possibly under Program Files) on Windows

  ONLY A SAMPLE IS SHIPPED, cluster_commands.txt.sample in the install folder.
  The sample is never what the menu is built from: the operator is asked, and a
  yes COPIES it to the settings folder.

  LOOKUP ORDER: contest folder, then settings folder, then install folder.  A
  cluster_commands.txt in the install folder is a LEGACY operator file: earlier
  installers put it there and operators edited it in place.  It is read as it
  always was.

  THE CONTEST FOLDER MAY BE THE INSTALL FOLDER.  On a default Windows install
  the contest log sits beside tr4w.exe.  A hit there is the install tier
  whichever name found it, so a settings-folder copy still wins over it and Edit
  never opens a file in the install folder.

  NOTHING HERE WRITES TO THE INSTALL FOLDER, AND NOTHING OVERWRITES OR DELETES
  A FILE THAT EXISTS. *)

{$I tr4w.inc}

interface

const
   CLUSTER_COMMANDS_FILENAME = 'cluster_commands.txt';
   CLUSTER_COMMANDS_SAMPLE_FILENAME = CLUSTER_COMMANDS_FILENAME + '.sample';

type
   TClusterCommandsTier = (cctNone, cctContest, cctSettings, cctInstall);
   TClusterCommandsPaths = array of string;

(* The file the menu is built from: its full path and the tier it came from.
  '' (and cctNone) when there is no such file anywhere; the sample does not
  count.  A directory may be '' (not known), and is then skipped. *)
function ResolveClusterCommandsFile(const aContestDir, aSettingsDir,
                                    aInstallDir: string;
                                    out aTier: TClusterCommandsTier): string;

(* THE OTHERS: every cluster_commands.txt in the three folders that is NOT the one
  in use, so the operator who edited one of them can be told (NY4I, 2026-12-31).
  The sample does not count. *)
function UnusedClusterCommandsFiles(const aContestDir, aSettingsDir,
                                    aInstallDir: string): TClusterCommandsPaths;

(* Is aPath the commands file of the install folder? *)
function IsInstallCommandsFile(const aPath, aInstallDir: string): boolean;

(* The shipped sample's full path, or '' when there is none. *)
function ClusterCommandsSamplePath(const aInstallDir: string): string;

(* THE OPERATOR SAID YES TO THE SAMPLE: copy it to the settings folder as
  cluster_commands.txt, never over an existing file.  aPath is the file in the
  settings folder on success.  On failure aPath is '' when there is no sample,
  else the sample that could not be copied, and aReason says why. *)
function CopyClusterCommandsSample(const aSettingsDir, aInstallDir: string;
                                   out aPath: string;
                                   out aReason: string): boolean;

(* THE FILE TO HAND TO AN EDITOR.  An operator's copy is used as it is -- the
  contest folder's, else the settings folder's.  An install-folder file is
  COPIED to the settings folder first, and so is the sample when there is no
  file at all; a file in the install folder is never opened for editing.

  False, with aReason, when there is nothing to copy (aPath = '') or the copy
  was refused. *)
function PrepareClusterCommandsForEdit(const aContestDir, aSettingsDir,
                                       aInstallDir: string;
                                       out aPath: string;
                                       out aReason: string): boolean;

implementation

uses
   SysUtils,
   uFileText;

function WithSeparator(const aDir: string): string;
begin
   Result := '';
   if aDir <> '' then
      begin
      Result := IncludeTrailingPathDelimiter(aDir);
      end;
end;

function SameFile(const aPathA, aPathB: string): boolean;
begin
   (* SameFileName's own rule -- case-blind on Windows, exact elsewhere -- spelt
     with the Unicode compare, because SameFileName takes AnsiString in this
     build and narrows both paths. *)
{$IFDEF WINDOWS}
   Result := UnicodeSameText(ExpandFileName(aPathA), ExpandFileName(aPathB));
{$ELSE}
   Result := ExpandFileName(aPathA) = ExpandFileName(aPathB);
{$ENDIF}
end;

function ResolveClusterCommandsFile(const aContestDir, aSettingsDir,
                                    aInstallDir: string;
                                    out aTier: TClusterCommandsTier): string;
var
   contestPath, settingsPath, installPath: string;
begin
   aTier := cctNone;
   Result := '';

   contestPath := '';
   settingsPath := '';
   installPath := '';
   if aContestDir <> '' then
      begin
      contestPath := WithSeparator(aContestDir) + CLUSTER_COMMANDS_FILENAME;
      end;
   if aSettingsDir <> '' then
      begin
      settingsPath := WithSeparator(aSettingsDir) + CLUSTER_COMMANDS_FILENAME;
      end;
   if aInstallDir <> '' then
      begin
      installPath := WithSeparator(aInstallDir) + CLUSTER_COMMANDS_FILENAME;
      end;

   if (contestPath <> '') and FileExists(contestPath) and
      ((installPath = '') or (not SameFile(contestPath, installPath))) then
      begin
      aTier := cctContest;
      Result := contestPath;
      Exit;
      end;

   if (settingsPath <> '') and FileExists(settingsPath) then
      begin
      aTier := cctSettings;
      Result := settingsPath;
      Exit;
      end;

   if (installPath <> '') and FileExists(installPath) then
      begin
      aTier := cctInstall;
      Result := installPath;
      end;
end;

function UnusedClusterCommandsFiles(const aContestDir, aSettingsDir,
                                    aInstallDir: string): TClusterCommandsPaths;
var
   tier: TClusterCommandsTier;
   inUse: string;

   procedure Consider(const aDir: string);
   var
      path: string;
      i: integer;
   begin
      if aDir = '' then
         begin
         Exit;
         end;
      path := WithSeparator(aDir) + CLUSTER_COMMANDS_FILENAME;
      if (not FileExists(path)) or SameFile(path, inUse) then
         begin
         Exit;
         end;
      (* Two of the folders may be one: named once. *)
      for i := 0 to High(Result) do
         begin
         if SameFile(path, Result[i]) then
            begin
            Exit;
            end;
         end;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := path;
   end;

begin
   Result := nil;
   inUse := ResolveClusterCommandsFile(aContestDir, aSettingsDir, aInstallDir, tier);
   if inUse = '' then
      begin
      Exit;
      end;
   Consider(aContestDir);
   Consider(aSettingsDir);
   Consider(aInstallDir);
end;

function IsInstallCommandsFile(const aPath, aInstallDir: string): boolean;
begin
   Result := (aInstallDir <> '') and
             SameFile(aPath, WithSeparator(aInstallDir) + CLUSTER_COMMANDS_FILENAME);
end;

function ClusterCommandsSamplePath(const aInstallDir: string): string;
begin
   Result := '';
   if (aInstallDir <> '') and
      FileExists(WithSeparator(aInstallDir) + CLUSTER_COMMANDS_SAMPLE_FILENAME) then
      begin
      Result := WithSeparator(aInstallDir) + CLUSTER_COMMANDS_SAMPLE_FILENAME;
      end;
end;

(* Copy aSource to cluster_commands.txt in the settings folder.  A file already
  there is the operator's: it stands, and is the answer.  On failure aPath is
  left naming the source. *)
function CopyToSettings(const aSource, aSettingsDir: string;
                        out aPath: string; out aReason: string): boolean;
var
   copyPath: string;
begin
   Result := False;
   aReason := '';
   aPath := aSource;

   if aSettingsDir = '' then
      begin
      (* No writable folder to copy to.  Opening the source would invite an
        edit that an upgrade overwrites, or that cannot be saved at all. *)
      aReason := 'no writable settings folder';
      Exit;
      end;

   copyPath := WithSeparator(aSettingsDir) + CLUSTER_COMMANDS_FILENAME;
   if FileExists(copyPath) or
      TryWriteAllTextUTF8(copyPath, ReadAllTextUTF8(aSource), aReason) then
      begin
      aPath := copyPath;
      Result := True;
      end;
end;

function CopyClusterCommandsSample(const aSettingsDir, aInstallDir: string;
                                   out aPath: string;
                                   out aReason: string): boolean;
var
   sample: string;
begin
   sample := ClusterCommandsSamplePath(aInstallDir);
   if sample = '' then
      begin
      Result := False;
      aPath := '';
      aReason := CLUSTER_COMMANDS_SAMPLE_FILENAME;
      Exit;
      end;
   Result := CopyToSettings(sample, aSettingsDir, aPath, aReason);
end;

function PrepareClusterCommandsForEdit(const aContestDir, aSettingsDir,
                                       aInstallDir: string;
                                       out aPath: string;
                                       out aReason: string): boolean;
var
   tier: TClusterCommandsTier;
   found: string;
begin
   Result := False;
   aReason := '';
   found := ResolveClusterCommandsFile(aContestDir, aSettingsDir, aInstallDir, tier);
   aPath := found;

   case tier of
      cctNone:
         begin
         Result := CopyClusterCommandsSample(aSettingsDir, aInstallDir, aPath, aReason);
         end;

      cctContest, cctSettings:
         begin
         Result := True;
         end;

      cctInstall:
         begin
         Result := CopyToSettings(found, aSettingsDir, aPath, aReason);
         end;
   end;
end;

end.
