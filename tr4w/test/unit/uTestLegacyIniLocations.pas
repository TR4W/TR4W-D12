unit uTestLegacyIniLocations;

(* WHERE A 4.x tr4w.ini IS LOOKED FOR, AND HOW A CONVERSION IS JUDGED
  (issue 447).

  The picker and the start-up offer for an operator whose 5.x is in a new
  folder ask uLegacyIniLocations three things: where the picker opens, whether
  an ini sits in one of the usual 4.x folders, and whether the converter wrote
  the settings file.  All three take the disk as a predicate, so each test
  here describes a machine as a list of paths and builds nothing.

  AND THE COMMAND LINE FOR A PICKED FILE: uLegacyConversionCheck's existing
  arguments, pinned again for a path with spaces in it -- the usual case for
  "C:\Program Files (x86)\TR4W\settings\tr4w.ini".

  WHAT THIS CANNOT TEST: the open dialog itself and the launch of tr4wconvert
  (uFirstRunConvert links the LCL).  Those are bench items. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TLegacyIniLocationsTests = class(TTestCase)
   protected
      procedure Test_NothingIsLookedForOffWindows;
      procedure Test_TheBaseFoldersAreTheUsualFourInOrder;
      procedure Test_NoDocumentsFolderLeavesThreeBaseFolders;
      procedure Test_ThePickerOpensInTheFirstSettingsFolderThatExists;
      procedure Test_ABaseFolderWithNoSettingsFolderIsUsedItself;
      procedure Test_ALaterFolderIsUsedWhenTheEarlierAreAbsent;
      procedure Test_NoFolderExistsGivesNoStartFolder;
      procedure Test_TheIniInASettingsFolderIsFoundFirst;
      procedure Test_AnIniInTheDocumentsFolderIsFound;
      procedure Test_NoIniAnywhereFindsNothing;
      procedure Test_ANewSettingsFileIsAConversion;
      procedure Test_AnUnchangedSettingsFileIsNotAConversion;
      procedure Test_ARewrittenSettingsFileIsAConversion;
      procedure Test_NoSettingsFileIsNotAConversion;
      procedure Test_APickedPathWithSpacesIsOneArgument;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, uLegacyIniLocations, uLegacyConversionCheck;

const
   (* A synthetic Documents folder: no real user name. *)
   DOCS = 'C:\Users\testop\Documents';

var
   (* The paths the predicates below answer True for.  Set by each test. *)
   GPresent: array of string;

function Present(const aPath: string): boolean;
var
   p: string;
begin
   Result := False;
   for p in GPresent do
      begin
      if SameText(p, aPath) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

procedure TLegacyIniLocationsTests.Test_NothingIsLookedForOffWindows;
begin
   BeginTest('off Windows there is no 4.x folder to look in');
   GPresent := ['C:\TR4W', 'C:\TR4W\settings', 'C:\TR4W\settings\tr4w.ini'];
   CheckEquals(0, Length(LegacyIniBaseFolders(False, DOCS)), 'no base folders');
   CheckEquals('', LegacyIniStartFolder(False, DOCS, @Present), 'no start folder');
   CheckEquals('', LegacyIniFoundIn(False, DOCS, @Present), 'no ini found');
end;

procedure TLegacyIniLocationsTests.Test_TheBaseFoldersAreTheUsualFourInOrder;
var
   folders: TLegacyFolderList;
begin
   BeginTest('the base folders are C:\TR4W, Program Files, Program Files (x86), Documents');
   folders := LegacyIniBaseFolders(True, DOCS);
   CheckEquals(4, Length(folders), 'four folders');
   CheckEquals('C:\TR4W', folders[0], 'first');
   CheckEquals('C:\Program Files\TR4W', folders[1], 'second');
   CheckEquals('C:\Program Files (x86)\TR4W', folders[2], 'third');
   CheckEquals(DOCS + '\TR4W', folders[3], 'fourth');
end;

procedure TLegacyIniLocationsTests.Test_NoDocumentsFolderLeavesThreeBaseFolders;
begin
   BeginTest('a Documents folder the shell did not answer is left out');
   CheckEquals(3, Length(LegacyIniBaseFolders(True, '')), 'three folders');
   CheckEquals(3, Length(LegacyIniBaseFolders(True, '   ')), 'blank is empty');
end;

procedure TLegacyIniLocationsTests.Test_ThePickerOpensInTheFirstSettingsFolderThatExists;
begin
   BeginTest('the picker opens in <install>\settings, where 4.x kept tr4w.ini');
   GPresent := ['C:\TR4W', 'C:\TR4W\settings'];
   CheckEquals('C:\TR4W\settings', LegacyIniStartFolder(True, DOCS, @Present),
               'the settings folder before its parent');
end;

procedure TLegacyIniLocationsTests.Test_ABaseFolderWithNoSettingsFolderIsUsedItself;
begin
   BeginTest('an install folder with no settings folder is opened itself');
   GPresent := ['C:\TR4W', 'C:\Program Files\TR4W\settings'];
   CheckEquals('C:\TR4W', LegacyIniStartFolder(True, DOCS, @Present),
               'the first folder that exists wins, in order');
end;

procedure TLegacyIniLocationsTests.Test_ALaterFolderIsUsedWhenTheEarlierAreAbsent;
begin
   BeginTest('a later folder is used when the earlier ones are absent');
   GPresent := ['C:\Program Files (x86)\TR4W\settings'];
   CheckEquals('C:\Program Files (x86)\TR4W\settings',
               LegacyIniStartFolder(True, DOCS, @Present), 'the x86 folder');
   GPresent := [DOCS + '\TR4W'];
   CheckEquals(DOCS + '\TR4W', LegacyIniStartFolder(True, DOCS, @Present),
               'the Documents folder');
end;

procedure TLegacyIniLocationsTests.Test_NoFolderExistsGivesNoStartFolder;
begin
   BeginTest('no usual folder exists: no start folder');
   GPresent := ['D:\elsewhere'];
   CheckEquals('', LegacyIniStartFolder(True, DOCS, @Present), 'empty');
   CheckEquals('', LegacyIniStartFolder(True, DOCS, nil), 'no predicate is no answer');
end;

procedure TLegacyIniLocationsTests.Test_TheIniInASettingsFolderIsFoundFirst;
begin
   BeginTest('an ini in <install>\settings is found before one beside it');
   GPresent := ['C:\TR4W\tr4w.ini', 'C:\TR4W\settings\tr4w.ini'];
   CheckEquals('C:\TR4W\settings\tr4w.ini', LegacyIniFoundIn(True, DOCS, @Present),
               'the settings folder first');
   GPresent := ['C:\TR4W\tr4w.ini'];
   CheckEquals('C:\TR4W\tr4w.ini', LegacyIniFoundIn(True, DOCS, @Present),
               'then the install folder');
end;

procedure TLegacyIniLocationsTests.Test_AnIniInTheDocumentsFolderIsFound;
begin
   BeginTest('an ini under Documents\TR4W is found');
   GPresent := [DOCS + '\TR4W\settings\tr4w.ini'];
   CheckEquals(DOCS + '\TR4W\settings\tr4w.ini', LegacyIniFoundIn(True, DOCS, @Present),
               'the fourth folder');
end;

procedure TLegacyIniLocationsTests.Test_NoIniAnywhereFindsNothing;
begin
   BeginTest('no ini in any usual folder finds nothing');
   GPresent := ['C:\TR4W', 'C:\TR4W\settings', 'C:\TR4W\settings\tr4w.json'];
   CheckEquals('', LegacyIniFoundIn(True, DOCS, @Present), 'folders alone are not an ini');
   CheckEquals('', LegacyIniFoundIn(True, DOCS, nil), 'no predicate is no answer');
end;

procedure TLegacyIniLocationsTests.Test_ANewSettingsFileIsAConversion;
begin
   BeginTest('a settings file that appeared was written by the converter');
   CheckTrue(ConversionWroteSettings(False, 0, True, 1234), 'absent, then present');
end;

procedure TLegacyIniLocationsTests.Test_AnUnchangedSettingsFileIsNotAConversion;
begin
   BeginTest('a settings file that was there and did not change is not a conversion');
   (* The operator answered No in the converter's window: exit 0, and the
     file is exactly as it was. *)
   CheckFalse(ConversionWroteSettings(True, 1234, True, 1234), 'same time stamp');
end;

procedure TLegacyIniLocationsTests.Test_ARewrittenSettingsFileIsAConversion;
begin
   BeginTest('a settings file whose time stamp moved was written');
   CheckTrue(ConversionWroteSettings(True, 1234, True, 5678), 'time stamp moved');
end;

procedure TLegacyIniLocationsTests.Test_NoSettingsFileIsNotAConversion;
begin
   BeginTest('no settings file afterwards is not a conversion');
   CheckFalse(ConversionWroteSettings(False, 0, False, 0), 'never there');
   CheckFalse(ConversionWroteSettings(True, 1234, False, 0), 'there, then gone');
end;

procedure TLegacyIniLocationsTests.Test_APickedPathWithSpacesIsOneArgument;
var
   args: TLegacyConversionArgs;
begin
   BeginTest('a picked ini under Program Files (x86) is one argument, unquoted');
   (* RunConsoleProgramAndWait takes the ARRAY, so a path with spaces stays
     one argument; a quote added here would reach the converter as part of
     the file name. *)
   args := LegacyConversionArguments('C:\Program Files (x86)\TR4W\settings\tr4w.ini',
                                     'C:\TR4W 5\settings\tr4w.json');
   CheckEquals(4, Length(args), 'two switches and two paths');
   CheckEquals('--settings', args[0], 'destination switch');
   CheckEquals('C:\TR4W 5\settings\tr4w.json', args[1], 'destination, as given');
   CheckEquals('--ini', args[2], 'ini switch');
   CheckEquals('C:\Program Files (x86)\TR4W\settings\tr4w.ini', args[3],
               'the picked file, as given');
end;

procedure TLegacyIniLocationsTests.RunAllTests;
begin
   Test_NothingIsLookedForOffWindows;
   Test_TheBaseFoldersAreTheUsualFourInOrder;
   Test_NoDocumentsFolderLeavesThreeBaseFolders;
   Test_ThePickerOpensInTheFirstSettingsFolderThatExists;
   Test_ABaseFolderWithNoSettingsFolderIsUsedItself;
   Test_ALaterFolderIsUsedWhenTheEarlierAreAbsent;
   Test_NoFolderExistsGivesNoStartFolder;
   Test_TheIniInASettingsFolderIsFoundFirst;
   Test_AnIniInTheDocumentsFolderIsFound;
   Test_NoIniAnywhereFindsNothing;
   Test_ANewSettingsFileIsAConversion;
   Test_AnUnchangedSettingsFileIsNotAConversion;
   Test_ARewrittenSettingsFileIsAConversion;
   Test_NoSettingsFileIsNotAConversion;
   Test_APickedPathWithSpacesIsOneArgument;
   GPresent := nil;
end;

end.
