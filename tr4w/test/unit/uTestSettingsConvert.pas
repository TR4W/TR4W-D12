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
unit uTestSettingsConvert;
{$I ..\..\src\tr4w.inc}

(*
  THE CONVERTER, AGAINST FILES IT WRITES ITSELF.

  Every fixture here is built in the test's own temporary directory, so these
  run on a machine that has never had TR4W installed and cannot be affected by
  the developer's own settings -- which is the same reason the golden corpus
  was given its own settings file.

  THE CASE THAT MATTERS MOST IS THE NESTED ONE. A real tr4w.json groups its
  legacy commands by category, so 'MY GRID' is at commands/other/MY GRID. The
  startup seed this converter replaces looks for it with FindPath at the top of
  the object and therefore finds nothing at all; a test written only against a
  FLAT bucket would pass on both the broken code and the fixed code and would
  have caught nothing.
*)

interface

uses
   uTR4WTestFramework;

type
   TSettingsConvertTests = class(TTestCase)
   private
      procedure Test_NestedLegacyCommandsAreFound;
      procedure Test_DryRunWritesNothing;
      procedure Test_ApplyWritesAndIsIdempotent;
      procedure Test_ContestScopedCommandsAreLeftToTheDatabase;
      procedure Test_IniFillsAGapButDoesNotOverrideTheStore;
      procedure Test_AValueThePropertyRefusesIsReported;
      procedure Test_IniExportHeadersAreCarriedOnce;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, Classes,
   uSettingsModel,
   uSettingsConvert,
   uRadioConfigStore,
   uKeyerConfigStore,
   uTR4WConfigFile;


(* A settings file with the legacy commands NESTED the way the store writes
  them, and a settings section that is present but knows nothing about the
  group under test -- which is exactly the shape of the tracked corpus
  fixture, and the shape the old seed could not read. *)
function WriteNestedFixture(const aDir: string; const aGrid, aName: string): string;
var
   f: TStringList;
begin
   Result := IncludeTrailingPathDelimiter(aDir) + 'tr4w.json';
   f := TStringList.Create;
   try
      f.Add('{');
      f.Add('   "version" : 1,');
      f.Add('   "settings" : {');
      f.Add('      "ExternalLogger" : { "Port" : 52001 }');
      f.Add('   },');
      f.Add('   "commands" : {');
      f.Add('      "other" : {');
      f.Add('         "MY GRID" : "' + aGrid + '",');
      f.Add('         "MY NAME" : "' + aName + '"');
      f.Add('      }');
      f.Add('   }');
      f.Add('}');
      f.SaveToFile(Result);
   finally
      f.Free;
   end;
end;


function TempDirFor(const aWhat: string): string;
begin
   Result := IncludeTrailingPathDelimiter(GetTempDir)
             + 'tr4wconv_' + aWhat + PathDelim;
   ForceDirectories(Result);
end;


function OutcomeOf(const aReport: TConvertReport; const aCommand: string;
                   out aEntry: TConvertEntry): boolean;
var
   i: integer;
begin
   Result := False;
   for i := 0 to High(aReport) do
      begin
      if SameText(aReport[i].Command, aCommand) then
         begin
         aEntry := aReport[i];
         Result := True;
         Exit;
         end;
      end;
end;


procedure TSettingsConvertTests.Test_NestedLegacyCommandsAreFound;
var
   dir, file_: string;
   s: TR4WSettings;
   report: TConvertReport;
   err: string;
   e: TConvertEntry;
begin
   BeginTest('a legacy command nested under its category is found');

   dir := TempDirFor('nested');
   file_ := WriteNestedFixture(dir, 'EL88', 'TOM');
   s := TR4WSettings.Create;
   try
      CheckTrue(ConvertStationSettings(file_, '', False, s, report, err),
                'the conversion ran: ' + err);
      CheckTrue(OutcomeOf(report, 'MY GRID', e), 'MY GRID is in the report');
      (* THE WHOLE POINT. FindPath on the nested object returns nil, so the
        seed this replaces reported no old value here. *)
      CheckEquals(Ord(coConverted), Ord(e.Outcome),
                  'the nested value was found and applied');
      CheckEquals('EL88', e.NewValue, 'and it is the value from the file');
      CheckEquals('EL88', s.My.Grid, 'the property carries it');
   finally
      s.Free;
      DeleteFile(file_);
   end;
end;


procedure TSettingsConvertTests.Test_DryRunWritesNothing;
var
   dir, file_: string;
   s: TR4WSettings;
   report: TConvertReport;
   err: string;
   before, after: string;
   f: TStringList;
begin
   BeginTest('a dry run decides everything and writes nothing');

   dir := TempDirFor('dry');
   file_ := WriteNestedFixture(dir, 'FN20', 'JO');
   f := TStringList.Create;
   s := TR4WSettings.Create;
   try
      f.LoadFromFile(file_);
      before := f.Text;

      CheckTrue(ConvertStationSettings(file_, '', False, s, report, err),
                'the conversion ran: ' + err);
      CheckTrue(CountOutcome(report, coConverted) > 0, 'it had work to do');

      f.LoadFromFile(file_);
      after := f.Text;
      CheckEquals(before, after, 'the file is byte-for-byte what it was');
   finally
      s.Free;
      f.Free;
      DeleteFile(file_);
   end;
end;


procedure TSettingsConvertTests.Test_ApplyWritesAndIsIdempotent;
var
   dir, file_: string;
   s: TR4WSettings;
   report: TConvertReport;
   err: string;
   firstRun: integer;
begin
   BeginTest('applying writes the settings section, and running twice is safe');

   dir := TempDirFor('apply');
   file_ := WriteNestedFixture(dir, 'JN58', 'HANS');
   s := TR4WSettings.Create;
   try
      CheckTrue(ConvertStationSettings(file_, '', True, s, report, err),
                'the first run: ' + err);
      firstRun := CountOutcome(report, coConverted);
      CheckTrue(firstRun > 0, 'the first run converted something');
   finally
      s.Free;
   end;

   (* A SECOND RUN AGAINST A FRESH SETTINGS OBJECT reads the file the first one
     wrote. Nothing should be left to convert, which is what makes it safe to
     tell an operator to just run it again. *)
   s := TR4WSettings.Create;
   try
      CheckTrue(ConvertStationSettings(file_, '', True, s, report, err),
                'the second run: ' + err);
      CheckEquals('JN58', s.My.Grid, 'the value survived the round trip');
      CheckEquals(0, CountOutcome(report, coConverted),
                  'and the second run had nothing left to convert');
   finally
      s.Free;
      DeleteFile(file_);
   end;
end;


procedure TSettingsConvertTests.Test_ContestScopedCommandsAreLeftToTheDatabase;
var
   dir, file_: string;
   s: TR4WSettings;
   report: TConvertReport;
   err: string;
   e: TConvertEntry;
begin
   BeginTest('a contest setting is left to the contest database');

   dir := TempDirFor('scope');
   file_ := WriteNestedFixture(dir, 'EM12', 'SAM');
   s := TR4WSettings.Create;
   try
      CheckTrue(ConvertStationSettings(file_, '', False, s, report, err),
                'the conversion ran: ' + err);
      (* HF BAND ENABLE is contest-scoped and has been since the band enables
        moved; it must never be written into the station's settings file. *)
      CheckTrue(OutcomeOf(report, 'HF BAND ENABLE', e),
                'the contest-scoped command is still reported');
      CheckEquals(Ord(coContestScoped), Ord(e.Outcome),
                  'and it is reported as the contest''s');
      CheckTrue(CountOutcome(report, coContestScoped) > 1,
                'it is not the only one');
   finally
      s.Free;
      DeleteFile(file_);
   end;
end;


procedure TSettingsConvertTests.Test_IniFillsAGapButDoesNotOverrideTheStore;
var
   dir, file_, iniFile: string;
   s: TR4WSettings;
   report: TConvertReport;
   err: string;
   e: TConvertEntry;
   f: TStringList;
begin
   BeginTest('the old ini fills a gap but does not beat the newer store');

   dir := TempDirFor('ini');
   file_ := WriteNestedFixture(dir, 'IO91', 'ANNE');
   iniFile := dir + 'tr4w.ini';
   f := TStringList.Create;
   try
      f.Add('[COMMANDS]');
      (* MY GRID is in BOTH files and they disagree. The store is newer and is
        what the program applies last, so it wins. *)
      f.Add('MY GRID=AA00');
      (* MY SECTION is only in the ini, so it fills a gap. *)
      f.Add('MY SECTION=WCF');
      (* MY PARK is a contest log's, never the station's (issue 512). *)
      f.Add('MY PARK=US-1234');
      f.SaveToFile(iniFile);
   finally
      f.Free;
   end;

   s := TR4WSettings.Create;
   try
      CheckTrue(ConvertStationSettings(file_, iniFile, False, s, report, err),
                'the conversion ran: ' + err);

      CheckTrue(OutcomeOf(report, 'MY GRID', e), 'MY GRID is reported');
      CheckEquals('IO91', e.NewValue, 'the store won over the ini');

      CheckTrue(OutcomeOf(report, 'MY SECTION', e), 'MY SECTION is reported');
      CheckEquals('WCF', e.NewValue, 'and the ini filled the gap');

      CheckTrue(OutcomeOf(report, 'MY PARK', e), 'MY PARK is reported');
      CheckEquals(Ord(coContestScoped), Ord(e.Outcome), 'as the contest''s');
      CheckEquals('', s.My.IgnoredStationPark, 'and was not offered to the station');
   finally
      s.Free;
      DeleteFile(iniFile);
      DeleteFile(file_);
   end;
end;


procedure TSettingsConvertTests.Test_AValueThePropertyRefusesIsReported;
var
   dir, file_: string;
   s: TR4WSettings;
   report: TConvertReport;
   err: string;
   e: TConvertEntry;
   f: TStringList;
begin
   BeginTest('a value the property will not take is reported, not forced');

   dir := TempDirFor('refuse');
   file_ := IncludeTrailingPathDelimiter(dir) + 'tr4w.json';
   f := TStringList.Create;
   try
      f.Add('{');
      f.Add('   "version" : 1,');
      f.Add('   "settings" : { },');
      f.Add('   "commands" : {');
      (* A port is an integer property and this is not a number. *)
      f.Add('      "other" : { "EXTERNAL LOGGER PORT" : "not a number" }');
      f.Add('   }');
      f.Add('}');
      f.SaveToFile(file_);
   finally
      f.Free;
   end;

   s := TR4WSettings.Create;
   try
      s.ExternalLogger.Port := 52001;
      CheckTrue(ConvertStationSettings(file_, '', False, s, report, err),
                'the conversion ran: ' + err);
      CheckTrue(OutcomeOf(report, 'EXTERNAL LOGGER PORT', e),
                'the refused command is reported');
      CheckEquals(Ord(coRefused), Ord(e.Outcome), 'and it says REFUSED');
      CheckEquals(52001, s.ExternalLogger.Port,
                  'and the property is untouched');
   finally
      s.Free;
      DeleteFile(file_);
   end;
end;


(* THE INI'S EXPORT HEADERS REACH THE STORE THROUGH THE CONVERTER, and only
  there: the program stopped seeding them from tr4w.ini at run time. A dry run
  reports and writes nothing; an apply creates the file and carries both
  sections; a second run over a changed ini leaves the store's header alone. *)
procedure TSettingsConvertTests.Test_IniExportHeadersAreCarriedOnce;
var
   dir, file_, iniFile: string;
   s: TR4WSettings;
   report: TConvertReport;
   err: string;
   e: TConvertEntry;
   f: TStringList;
   radios: TRadioConfigStore;
   keyers: TKeyerConfigStore;
begin
   BeginTest('the ini''s export headers are carried into an empty store once');

   dir := TempDirFor('headers');
   file_ := dir + 'tr4w.json';
   iniFile := dir + 'tr4w.ini';
   DeleteFile(file_);
   f := TStringList.Create;
   try
      f.Add('[REPORT]');
      f.Add('_LOCATION=WCF');
      f.Add('_CLUB=Florida Contest Group');
      f.Add('[ERMAKREPORT]');
      f.Add('_OP_INFO_101=NY4I');
      f.SaveToFile(iniFile);
   finally
      f.Free;
   end;

   radios := nil;
   keyers := nil;
   s := TR4WSettings.Create;
   try
      CheckTrue(ConvertStationSettings(file_, iniFile, False, s, report, err),
                'the dry run ran: ' + err);
      CheckTrue(OutcomeOf(report, '[REPORT] _LOCATION', e),
                'a header tag is reported');
      CheckEquals(Ord(coConverted), Ord(e.Outcome), 'as converted');
      CheckEquals('WCF', e.NewValue, 'with the ini''s value');
      CheckTrue(OutcomeOf(report, '[ERMAKREPORT] _OP_INFO_101', e),
                'the ERMAK section is reported too');
      CheckFalse(FileExists(file_), 'and the dry run wrote nothing');

      FreeAndNil(s);
      s := TR4WSettings.Create;
      CheckTrue(ConvertStationSettings(file_, iniFile, True, s, report, err),
                'the apply ran: ' + err);
      CheckTrue(FileExists(file_), 'and created the settings file');

      radios := TRadioConfigStore.Create;
      keyers := TKeyerConfigStore.Create;
      CheckTrue(LoadConfig(file_, radios, keyers, err), 'the file loads: ' + err);
      CheckEquals('WCF', radios.Header('REPORT').Values['_LOCATION'],
                  'the Cabrillo header was carried');
      CheckEquals('Florida Contest Group', radios.Header('REPORT').Values['_CLUB'],
                  'every tag of it');
      CheckEquals('NY4I', radios.Header('ERMAKREPORT').Values['_OP_INFO_101'],
                  'and the ERMAK roster');

      (* The store's header is newer than the ini: a later run over a changed
        ini neither reports nor writes it. *)
      f := TStringList.Create;
      try
         f.Add('[REPORT]');
         f.Add('_LOCATION=GA');
         f.SaveToFile(iniFile);
      finally
         f.Free;
      end;
      FreeAndNil(s);
      s := TR4WSettings.Create;
      CheckTrue(ConvertStationSettings(file_, iniFile, True, s, report, err),
                'the second apply ran: ' + err);
      CheckFalse(OutcomeOf(report, '[REPORT] _LOCATION', e),
                 'a section the store holds is not reported again');
      radios.Free;
      radios := TRadioConfigStore.Create;
      keyers.Free;
      keyers := TKeyerConfigStore.Create;
      CheckTrue(LoadConfig(file_, radios, keyers, err), 'the file reloads: ' + err);
      CheckEquals('WCF', radios.Header('REPORT').Values['_LOCATION'],
                  'and the store kept its own header');
   finally
      keyers.Free;
      radios.Free;
      s.Free;
      DeleteFile(iniFile);
      DeleteFile(file_);
   end;
end;


procedure TSettingsConvertTests.RunAllTests;
begin
   Test_NestedLegacyCommandsAreFound;
   Test_DryRunWritesNothing;
   Test_ApplyWritesAndIsIdempotent;
   Test_ContestScopedCommandsAreLeftToTheDatabase;
   Test_IniFillsAGapButDoesNotOverrideTheStore;
   Test_AValueThePropertyRefusesIsReported;
   Test_IniExportHeadersAreCarriedOnce;
end;

end.
