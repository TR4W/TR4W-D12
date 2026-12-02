unit uClusterCommandsFile;

(* WHERE THE DX CLUSTER WINDOW'S COMMANDS FILE IS, AND HOW AN OPERATOR GETS
  A COPY THEY MAY EDIT (issue 404).

  A LEAF, deliberately -- the directories are parameters, so every decision
  below can be pinned against a temporary folder without a form, a contest or
  uAppPaths.  uTelnet supplies the real three:

    contest folder   the open contest log's folder (TR4W_LOG_PATH_NAME)
    settings folder  uAppPaths.WritableSettingsDir -- writable on every
                     platform and moved by --settings
    shipped folder   uAppPaths.DataDir -- READ-ONLY: inside the signed bundle
                     on macOS, a read-only mount in an AppImage, and the
                     install folder (possibly under Program Files) on Windows

  LOOKUP ORDER: contest folder, then settings folder, then the shipped file.

  THE CONTEST FOLDER MAY BE THE SHIPPED FOLDER.  On a default Windows install
  the contest log sits beside tr4w.exe, so the first hit is the shipped file
  itself.  That is NOT an operator's copy, and treating it as one would send
  Edit into the install folder and never make the personal copy.  A hit that is
  the same file as the shipped one is therefore the shipped tier.

  NOTHING HERE WRITES TO THE SHIPPED FOLDER, AND NOTHING OVERWRITES OR DELETES
  A FILE THAT EXISTS. *)

{$I tr4w.inc}

interface

const
   CLUSTER_COMMANDS_FILENAME = 'cluster_commands.txt';

type
   TClusterCommandsTier = (cctNone, cctContest, cctSettings, cctShipped);

(* The file the menu is built from: its full path and the tier it came from.
  '' (and cctNone) when there is no such file anywhere.  A directory may be ''
  (not known), and is then skipped. *)
function ResolveClusterCommandsFile(const aContestDir, aSettingsDir,
                                    aShippedDir: string;
                                    out aTier: TClusterCommandsTier): string;

(* THE FILE TO HAND TO AN EDITOR.  An operator's copy is used as it is -- the
  contest folder's, else the settings folder's.  When only the shipped file
  exists it is COPIED to the settings folder (never over an existing file) and
  the copy's path is returned, so the shipped file is never opened for editing.

  False, with aReason, when there is nothing to copy or the copy was refused. *)
function PrepareClusterCommandsForEdit(const aContestDir, aSettingsDir,
                                       aShippedDir: string;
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
                                    aShippedDir: string;
                                    out aTier: TClusterCommandsTier): string;
var
   contestPath, settingsPath, shippedPath: string;
begin
   aTier := cctNone;
   Result := '';

   contestPath := '';
   settingsPath := '';
   shippedPath := '';
   if aContestDir <> '' then
      begin
      contestPath := WithSeparator(aContestDir) + CLUSTER_COMMANDS_FILENAME;
      end;
   if aSettingsDir <> '' then
      begin
      settingsPath := WithSeparator(aSettingsDir) + CLUSTER_COMMANDS_FILENAME;
      end;
   if aShippedDir <> '' then
      begin
      shippedPath := WithSeparator(aShippedDir) + CLUSTER_COMMANDS_FILENAME;
      end;

   if (contestPath <> '') and FileExists(contestPath) and
      ((shippedPath = '') or (not SameFile(contestPath, shippedPath))) then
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

   if (shippedPath <> '') and FileExists(shippedPath) then
      begin
      aTier := cctShipped;
      Result := shippedPath;
      end;
end;

function PrepareClusterCommandsForEdit(const aContestDir, aSettingsDir,
                                       aShippedDir: string;
                                       out aPath: string;
                                       out aReason: string): boolean;
var
   tier: TClusterCommandsTier;
   found, copyPath: string;
begin
   Result := False;
   aReason := '';
   found := ResolveClusterCommandsFile(aContestDir, aSettingsDir, aShippedDir, tier);
   aPath := found;

   case tier of
      cctNone:
         begin
         aReason := CLUSTER_COMMANDS_FILENAME;
         end;

      cctContest, cctSettings:
         begin
         Result := True;
         end;

      cctShipped:
         begin
         if aSettingsDir = '' then
            begin
            (* No writable folder to copy to.  Opening the shipped file would
              invite an edit that an upgrade overwrites, or that cannot be
              saved at all. *)
            aReason := 'no writable settings folder';
            Exit;
            end;
         copyPath := WithSeparator(aSettingsDir) + CLUSTER_COMMANDS_FILENAME;
         if FileExists(copyPath) then
            begin
            (* Cannot happen after the resolution above, unless it appeared
              meanwhile: it is the operator's, and it stands. *)
            aPath := copyPath;
            Result := True;
            Exit;
            end;
         if TryWriteAllTextUTF8(copyPath, ReadAllTextUTF8(found), aReason) then
            begin
            aPath := copyPath;
            Result := True;
            end;
         end;
   end;
end;

end.
