unit uTestClusterCommandsFile;

(* WHERE THE CLUSTER COMMANDS FILE IS, AND THE COPY AN OPERATOR EDITS (issue 404).

  Every case runs against a throw-away folder tree, so the three tiers are real
  directories and "never write to the shipped folder" and "never overwrite an
  existing copy" are CHECKED rather than read off the code:

    shipped\    stands for the install folder -- inside the signed bundle on
                macOS, a read-only mount in an AppImage.  It holds the sample,
                or a legacy operator's cluster_commands.txt.  Its files must
                come out of every case byte-for-byte as they went in.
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
      procedure TestTheSampleAloneIsNotACommandsFile;
      procedure TestAcceptingTheSampleCopiesItToSettings;
      procedure TestTheSampleNeverOverwritesACopy;
      procedure TestAMissingSampleIsReported;
      procedure TestEditWithOnlyTheSampleCopiesIt;
      procedure TestTheFilesNotUsedAreNamed;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, uFileText, uClusterCommandsFile;

var
   GRoot: string = '';

function SampleFile: string;
begin
   Result := CombinePath(CombinePath(GRoot, 'shipped'), CLUSTER_COMMANDS_SAMPLE_FILENAME);
end;

procedure PutSample(const aText: string);
var
   reason: string;
begin
   TryWriteAllTextUTF8(SampleFile, aText, reason);
end;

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
   DeleteFileIfExists(CombinePath(CombinePath(GRoot, 'shipped'), CLUSTER_COMMANDS_SAMPLE_FILENAME));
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
   CheckTrue(tier = cctInstall, 'and is the shipped tier');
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
   CheckTrue(tier = cctInstall, 'it is the shipped tier, whichever name found it');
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
   CheckTrue(tier = cctInstall, 'shipped');
end;

procedure TClusterCommandsFileTests.TestTheSampleAloneIsNotACommandsFile;
var
   tier: TClusterCommandsTier;
begin
   BeginTest('TestTheSampleAloneIsNotACommandsFile');
   NewTree;
   PutSample('HELP');
   CheckEquals('', Resolve(tier), 'the menu is never built from the sample');
   CheckTrue(tier = cctNone, 'no tier, so the operator is asked');
   CheckEquals(SampleFile, ClusterCommandsSamplePath(Dir('shipped')),
               'and there is a sample to offer');
end;

procedure TClusterCommandsFileTests.TestAcceptingTheSampleCopiesItToSettings;
var
   path, reason: string;
   tier: TClusterCommandsTier;
begin
   BeginTest('TestAcceptingTheSampleCopiesItToSettings');
   NewTree;
   PutSample('HELP' + #13#10 + 'SHOW/WWV');
   CheckTrue(CopyClusterCommandsSample(Dir('settings'), Dir('shipped'), path, reason),
             'the sample is copied');
   CheckEquals(FileIn('settings'), path, 'to the settings folder, without .sample');
   CheckEquals('HELP' + #13#10 + 'SHOW/WWV', ReadAllTextUTF8(FileIn('settings')),
               'with its content');
   CheckEquals('HELP' + #13#10 + 'SHOW/WWV', ReadAllTextUTF8(SampleFile),
               'and the sample is untouched');
   CheckEquals(FileIn('settings'), Resolve(tier), 'and the menu now reads the copy');
end;

procedure TClusterCommandsFileTests.TestTheSampleNeverOverwritesACopy;
var
   path, reason: string;
begin
   BeginTest('TestTheSampleNeverOverwritesACopy');
   NewTree;
   PutSample('HELP');
   Put('settings', 'MY OWN EDITS');
   CheckTrue(CopyClusterCommandsSample(Dir('settings'), Dir('shipped'), path, reason),
             'the existing file is the answer');
   CheckEquals('MY OWN EDITS', ReadAllTextUTF8(FileIn('settings')),
               'and it stands');
end;

procedure TClusterCommandsFileTests.TestAMissingSampleIsReported;
var
   path, reason: string;
begin
   BeginTest('TestAMissingSampleIsReported');
   NewTree;
   CheckEquals('', ClusterCommandsSamplePath(Dir('shipped')), 'no sample');
   CheckFalse(CopyClusterCommandsSample(Dir('settings'), Dir('shipped'), path, reason),
              'nothing to copy');
   CheckEquals('', path, 'no path');
   CheckTrue(reason <> '', 'and the reason is stated');
   CheckFalse(FileExists(FileIn('settings')), 'and nothing is invented');
end;

procedure TClusterCommandsFileTests.TestEditWithOnlyTheSampleCopiesIt;
var
   path, reason: string;
begin
   BeginTest('TestEditWithOnlyTheSampleCopiesIt');
   NewTree;
   PutSample('HELP');
   CheckTrue(PrepareClusterCommandsForEdit(Dir('contest'), Dir('settings'),
                                           Dir('shipped'), path, reason),
             'an editable copy is made from the sample');
   CheckEquals(FileIn('settings'), path, 'in the settings folder');
   CheckEquals('HELP', ReadAllTextUTF8(FileIn('settings')), 'with its content');
end;

procedure TClusterCommandsFileTests.TestTheFilesNotUsedAreNamed;
var
   unused: TClusterCommandsPaths;
begin
   BeginTest('TestTheFilesNotUsedAreNamed');
   NewTree;
   PutSample('sample');
   CheckEquals(0, Length(UnusedClusterCommandsFiles(Dir('contest'), Dir('settings'), Dir('shipped'))),
               'no file: nothing to warn of, and a sample is none');

   Put('settings', 'mine');
   CheckEquals(0, Length(UnusedClusterCommandsFiles(Dir('contest'), Dir('settings'), Dir('shipped'))),
               'one file is the one in use');

   Put('shipped', 'edited by mistake');
   unused := UnusedClusterCommandsFiles(Dir('shipped'), Dir('settings'), Dir('shipped'));
   CheckEquals(1, Length(unused), 'the contest folder is the program folder: named once');
   if Length(unused) = 1 then
      begin
      CheckEquals(FileIn('shipped'), unused[0], 'the one beside the program');
      CheckTrue(IsInstallCommandsFile(unused[0], Dir('shipped')), 'and it is known as that one');
      CheckFalse(IsInstallCommandsFile(FileIn('settings'), Dir('shipped')), 'the settings one is not');
      end;

   Put('contest', 'this contest');
   unused := UnusedClusterCommandsFiles(Dir('contest'), Dir('settings'), Dir('shipped'));
   CheckEquals(2, Length(unused), 'a contest file leaves two unused');
   NewTree;
end;

procedure TClusterCommandsFileTests.RunAllTests;
begin
   TestTheFilesNotUsedAreNamed;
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
   TestTheSampleAloneIsNotACommandsFile;
   TestAcceptingTheSampleCopiesItToSettings;
   TestTheSampleNeverOverwritesACopy;
   TestAMissingSampleIsReported;
   TestEditWithOnlyTheSampleCopiesIt;
end;

end.
