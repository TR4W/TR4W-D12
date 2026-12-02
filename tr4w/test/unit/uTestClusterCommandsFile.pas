unit uTestClusterCommandsFile;

(* WHERE THE CLUSTER COMMANDS FILE IS, AND THE COPY AN OPERATOR EDITS (issue 404).

  Every case runs against a throw-away folder tree, so the three tiers are real
  directories and "never write to the shipped folder" and "never overwrite an
  existing copy" are CHECKED rather than read off the code:

    shipped\    stands for the program folder -- inside the signed bundle on
                macOS, a read-only mount in an AppImage.  Its file must come
                out of every case byte-for-byte as it went in.
    settings\   the writable tier.
    contest\    the open contest log's folder. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TClusterCommandsFileTests = class(TTestCase)
   protected
      procedure TestNoFileAnywhere;
      procedure TestShippedFileAlone;
      procedure TestSettingsCopyBeatsShipped;
      procedure TestContestCopyBeatsSettings;
      procedure TestAContestFolderThatIsTheShippedFolderIsTheShippedTier;
      procedure TestFirstEditCopiesTheShippedFileToSettings;
      procedure TestAnExistingCopyIsNeverOverwritten;
      procedure TestAContestCopyIsEditedInPlace;
      procedure TestNothingToEdit;
      procedure TestNoWritableFolderMeansNoEditableCopy;
      procedure TestUnknownFoldersAreSkipped;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, uFileText, uClusterCommandsFile;

var
   GRoot: string = '';

(* A fresh empty tree under the temp folder: root\shipped, root\settings,
  root\contest all exist and are empty. *)
procedure NewTree;
begin
   GRoot := CombinePath(TempDirectory, 'tr4w_cmdfile_test');
   ForceDirectories(CombinePath(GRoot, 'shipped'));
   ForceDirectories(CombinePath(GRoot, 'settings'));
   ForceDirectories(CombinePath(GRoot, 'contest'));
   DeleteFileIfExists(CombinePath(CombinePath(GRoot, 'shipped'), CLUSTER_COMMANDS_FILENAME));
   DeleteFileIfExists(CombinePath(CombinePath(GRoot, 'settings'), CLUSTER_COMMANDS_FILENAME));
   DeleteFileIfExists(CombinePath(CombinePath(GRoot, 'contest'), CLUSTER_COMMANDS_FILENAME));
end;

function Dir(const aName: string): string;
begin
   Result := CombinePath(GRoot, aName);
end;

function FileIn(const aName: string): string;
begin
   Result := CombinePath(Dir(aName), CLUSTER_COMMANDS_FILENAME);
end;

procedure Put(const aName, aText: string);
var
   reason: string;
begin
   TryWriteAllTextUTF8(FileIn(aName), aText, reason);
end;

function Resolve(out aTier: TClusterCommandsTier): string;
begin
   Result := ResolveClusterCommandsFile(Dir('contest'), Dir('settings'),
                                        Dir('shipped'), aTier);
end;

procedure TClusterCommandsFileTests.TestNoFileAnywhere;
var
   tier: TClusterCommandsTier;
begin
   BeginTest('TestNoFileAnywhere');
   NewTree;
   CheckEquals('', Resolve(tier), 'nothing found');
   CheckTrue(tier = cctNone, 'no tier');
end;

procedure TClusterCommandsFileTests.TestShippedFileAlone;
var
   tier: TClusterCommandsTier;
begin
   BeginTest('TestShippedFileAlone');
   NewTree;
   Put('shipped', 'HELP');
   CheckEquals(FileIn('shipped'), Resolve(tier), 'the shipped file is read');
   CheckTrue(tier = cctShipped, 'and is the shipped tier');
end;

procedure TClusterCommandsFileTests.TestSettingsCopyBeatsShipped;
var
   tier: TClusterCommandsTier;
begin
   BeginTest('TestSettingsCopyBeatsShipped');
   NewTree;
   Put('shipped', 'HELP');
   Put('settings', 'MINE');
   CheckEquals(FileIn('settings'), Resolve(tier), 'the personal copy wins');
   CheckTrue(tier = cctSettings, 'settings tier');
end;

procedure TClusterCommandsFileTests.TestContestCopyBeatsSettings;
var
   tier: TClusterCommandsTier;
begin
   BeginTest('TestContestCopyBeatsSettings');
   NewTree;
   Put('shipped', 'HELP');
   Put('settings', 'MINE');
   Put('contest', 'THIS CONTEST');
   CheckEquals(FileIn('contest'), Resolve(tier), 'the contest folder wins');
   CheckTrue(tier = cctContest, 'contest tier');
end;

procedure TClusterCommandsFileTests.TestAContestFolderThatIsTheShippedFolderIsTheShippedTier;
var
   tier: TClusterCommandsTier;
begin
   BeginTest('TestAContestFolderThatIsTheShippedFolderIsTheShippedTier');
   (* A default Windows install: the contest log sits beside tr4w.exe, so the
     "contest folder" and the shipped folder are one folder.  That file is the
     shipped one, not an operator's copy. *)
   NewTree;
   Put('shipped', 'HELP');
   CheckEquals(FileIn('shipped'),
               ResolveClusterCommandsFile(Dir('shipped'), Dir('settings'),
                                          Dir('shipped'), tier),
               'the one file');
   CheckTrue(tier = cctShipped, 'it is the shipped tier, whichever name found it');
end;

procedure TClusterCommandsFileTests.TestFirstEditCopiesTheShippedFileToSettings;
var
   path, reason: string;
begin
   BeginTest('TestFirstEditCopiesTheShippedFileToSettings');
   NewTree;
   Put('shipped', 'HELP' + #13#10 + 'SHOW/WWV');
   CheckTrue(PrepareClusterCommandsForEdit(Dir('contest'), Dir('settings'),
                                           Dir('shipped'), path, reason),
             'an editable copy is made');
   CheckEquals(FileIn('settings'), path, 'the editor is handed the settings copy');
   CheckTrue(FileExists(FileIn('settings')), 'which exists');
   CheckEquals(ReadAllTextUTF8(FileIn('shipped')), ReadAllTextUTF8(FileIn('settings')),
               'with the shipped content');
   CheckEquals('HELP' + #13#10 + 'SHOW/WWV', ReadAllTextUTF8(FileIn('shipped')),
               'and the shipped file is untouched');
end;

procedure TClusterCommandsFileTests.TestAnExistingCopyIsNeverOverwritten;
var
   path, reason: string;
begin
   BeginTest('TestAnExistingCopyIsNeverOverwritten');
   NewTree;
   Put('shipped', 'HELP');
   Put('settings', 'MY OWN EDITS');
   CheckTrue(PrepareClusterCommandsForEdit(Dir('contest'), Dir('settings'),
                                           Dir('shipped'), path, reason),
             'the personal copy is used');
   CheckEquals(FileIn('settings'), path, 'as it is');
   CheckEquals('MY OWN EDITS', ReadAllTextUTF8(FileIn('settings')),
               'and its content is not replaced by the shipped file');
end;

procedure TClusterCommandsFileTests.TestAContestCopyIsEditedInPlace;
var
   path, reason: string;
begin
   BeginTest('TestAContestCopyIsEditedInPlace');
   NewTree;
   Put('shipped', 'HELP');
   Put('contest', 'THIS CONTEST');
   CheckTrue(PrepareClusterCommandsForEdit(Dir('contest'), Dir('settings'),
                                           Dir('shipped'), path, reason),
             'the contest copy is used');
   CheckEquals(FileIn('contest'), path,
               'Edit opens the file the menu is showing');
   CheckFalse(FileExists(FileIn('settings')), 'and no second copy is made');
end;

procedure TClusterCommandsFileTests.TestNothingToEdit;
var
   path, reason: string;
begin
   BeginTest('TestNothingToEdit');
   NewTree;
   CheckFalse(PrepareClusterCommandsForEdit(Dir('contest'), Dir('settings'),
                                            Dir('shipped'), path, reason),
              'no file anywhere: nothing to open');
   CheckFalse(FileExists(FileIn('settings')), 'and nothing is invented');
end;

procedure TClusterCommandsFileTests.TestNoWritableFolderMeansNoEditableCopy;
var
   path, reason: string;
begin
   BeginTest('TestNoWritableFolderMeansNoEditableCopy');
   NewTree;
   Put('shipped', 'HELP');
   CheckFalse(PrepareClusterCommandsForEdit('', '', Dir('shipped'), path, reason),
              'with nowhere to put a copy the shipped file is not offered for editing');
   CheckTrue(reason <> '', 'and the reason is stated');
end;

procedure TClusterCommandsFileTests.TestUnknownFoldersAreSkipped;
var
   tier: TClusterCommandsTier;
begin
   BeginTest('TestUnknownFoldersAreSkipped');
   NewTree;
   Put('shipped', 'HELP');
   CheckEquals(FileIn('shipped'),
               ResolveClusterCommandsFile('', '', Dir('shipped'), tier),
               'an unknown contest and settings folder do not hide the shipped file');
   CheckTrue(tier = cctShipped, 'shipped');
end;

procedure TClusterCommandsFileTests.RunAllTests;
begin
   TestNoFileAnywhere;
   TestShippedFileAlone;
   TestSettingsCopyBeatsShipped;
   TestContestCopyBeatsSettings;
   TestAContestFolderThatIsTheShippedFolderIsTheShippedTier;
   TestFirstEditCopiesTheShippedFileToSettings;
   TestAnExistingCopyIsNeverOverwritten;
   TestAContestCopyIsEditedInPlace;
   TestNothingToEdit;
   TestNoWritableFolderMeansNoEditableCopy;
   TestUnknownFoldersAreSkipped;
end;

end.
