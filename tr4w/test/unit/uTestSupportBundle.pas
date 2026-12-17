unit uTestSupportBundle;
{$I ..\..\src\tr4w.inc}

(*
  HELP -> SEND SUPPORT FILES: the zip and the email, over real files in a
  scratch folder. The window and LogStoreBackup are not run here; they need a
  booted program, and this unit is the part that can be wrong without one.
*)

interface

uses
   SysUtils, Classes, uTR4WTestFramework;

type
   TSupportBundleTests = class(TTestCase)
   protected
      procedure Test_TheZipNameCarriesTheMomentItWasMade;
      procedure Test_TheMailtoNamesTheAddressAndTheZip;
      procedure Test_TheMailtoBodyCarriesTheCompletePath;
      procedure Test_TheMailtoBodyIsPercentEncoded;
      procedure Test_AMissingFileIsNotAdded;
      procedure Test_TheZipHoldsEveryFileUnderItsArchiveName;
      procedure Test_AnUnreadableFileIsReportedAndTheRestAreZipped;
      procedure Test_NothingReadableMakesNoZip;
      procedure Test_OnlyTheFilesThisRunWroteAreBundled;
      procedure Test_ADeletedTimingFileIsLeftOut;
      procedure Test_NoTimingFilesWrittenMeansNone;
      procedure Test_AGrowingFileIsReadAsItWasWhenOpened;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   Zipper,
   uCWTimingLog,   // NoteCWTimingFileWritten, ForgetCWTimingFiles
   uSupportBundle;

const
   SCRATCH_PREFIX = 'tr4w-support-test-';

function ScratchFolder: string;
begin
   Result := IncludeTrailingPathDelimiter(GetTempDir) + SCRATCH_PREFIX +
             IntToStr(GetProcessID) + PathDelim;
   ForceDirectories(Result);
end;

procedure WriteText(const aPath, aText: string);
var
   s: TStringList;
begin
   s := TStringList.Create;
   try
      s.Text := aText;
      s.SaveToFile(aPath);
   finally
      s.Free;
   end;
end;

function ReadFileText(const aPath: string): string;
var
   s: TStringList;
begin
   s := TStringList.Create;
   try
      s.LoadFromFile(aPath);
      Result := s.Text;
   finally
      s.Free;
   end;
end;

(* THE ENTRY NAMES OF A ZIP, comma separated, sorted. *)
function ZipEntryNames(const aZipPath: string): string;
var
   un:    TUnZipper;
   names: TStringList;
   i:     integer;
begin
   un := TUnZipper.Create;
   names := TStringList.Create;
   try
      un.FileName := aZipPath;
      un.Examine;
      for i := 0 to un.Entries.Count - 1 do
         begin
         names.Add(un.Entries[i].ArchiveFileName);
         end;
      names.Sort;
      names.Delimiter := ',';
      names.StrictDelimiter := True;
      Result := names.DelimitedText;
   finally
      names.Free;
      un.Free;
   end;
end;

procedure TSupportBundleTests.Test_TheZipNameCarriesTheMomentItWasMade;
begin
   CheckEquals('tr4w-support-2026-12-15_093007.zip',
               SupportBundleFileName(EncodeDate(2026, 12, 15) + EncodeTime(9, 30, 7, 0)),
               'name is tr4w-support-<date>_<time>.zip');
end;

procedure TSupportBundleTests.Test_TheMailtoNamesTheAddressAndTheZip;
var
   url: string;
begin
   url := SupportMailtoUrl('TR4W v.5.0.99', 'win64', 'tr4w-support-x.zip');
   CheckTrue(Pos('mailto:' + SUPPORT_EMAIL + '?subject=', url) = 1,
             'starts with the address and a subject');
   CheckTrue(Pos('&body=', url) > 0, 'has a body');
   CheckTrue(Pos('tr4w-support-x.zip', url) > 0, 'the body names the zip to attach');
end;

(* THE BODY CARRIES THE ZIP'S COMPLETE PATH on a line of its own (NY4I,
  2026-12-15): the drive, the folders and the name, percent-encoded. *)
procedure TSupportBundleTests.Test_TheMailtoBodyCarriesTheCompletePath;
var
   url: string;
begin
   url := SupportMailtoUrl('TR4W v.5.0.99', 'win64',
                           'C:\Users\Op One\Desktop\tr4w-support-2026-12-15_163137.zip');
   CheckTrue(Pos('PLEASE%20ATTACH%20THE%20ZIP%20FILE%3A%0D%0AC%3A%5CUsers%5COp%20One%5C' +
                 'Desktop%5Ctr4w-support-2026-12-15%5F163137.zip%0D%0A', url) > 0,
             'the heading, then the whole path on its own line: ' + url);
   CheckTrue(Pos('Version%3A%20TR4W%20v.5.0.99', url) > 0, 'the version follows the path');
end;

procedure TSupportBundleTests.Test_TheMailtoBodyIsPercentEncoded;
var
   url: string;
begin
   url := SupportMailtoUrl('TR4W v.5.0.99', 'win64', 'a b.zip');
   CheckFalse(Pos(' ', url) > 0, 'no raw space survives');
   CheckFalse(Pos('+', url) > 0, 'a space is never a plus: mail clients show it literally');
   CheckTrue(Pos('a%20b.zip', url) > 0, 'the zip name carries its space as %20');
   CheckTrue(Pos('%0D%0A', url) > 0, 'the body''s line breaks are %0D%0A');
   CheckFalse(Pos(#13, url) > 0, 'no raw carriage return survives');
   CheckFalse(Pos(#10, url) > 0, 'no raw line feed survives');
end;

procedure TSupportBundleTests.Test_AMissingFileIsNotAdded;
var
   files: TSupportFiles;
begin
   files := nil;
   AddSupportFileIfPresent(files, ScratchFolder + 'no-such-file.log', 'no-such-file.log');
   AddSupportFileIfPresent(files, '', 'empty.log');
   CheckEquals(0, Length(files), 'neither a missing path nor an empty one is listed');
end;

procedure TSupportBundleTests.Test_TheZipHoldsEveryFileUnderItsArchiveName;
var
   dir, zipPath, skipped, report: string;
   files: TSupportFiles;
begin
   dir := ScratchFolder;
   WriteText(dir + 'a.log', 'log text');
   WriteText(dir + 'b.json', '{}');
   files := nil;
   AddSupportFileIfPresent(files, dir + 'a.log', 'tr4w.log');
   AddSupportFileIfPresent(files, dir + 'b.json', 'tr4w.json');
   zipPath := dir + 'out1.zip';

   CheckTrue(WriteSupportZip(zipPath, files, skipped, report), 'zip written: ' + report);
   CheckEquals('', skipped, 'nothing skipped');
   CheckEquals('tr4w.json,tr4w.log', ZipEntryNames(zipPath),
               'entries carry the archive names, not the disk paths');
end;

procedure TSupportBundleTests.Test_AnUnreadableFileIsReportedAndTheRestAreZipped;
var
   dir, zipPath, skipped, report: string;
   files: TSupportFiles;
begin
   dir := ScratchFolder;
   WriteText(dir + 'c.log', 'log text');
   files := nil;
   AddSupportFileIfPresent(files, dir + 'c.log', 'tr4w.log');
   (* A file that vanishes between listing and zipping: added by hand, since
     AddSupportFileIfPresent would refuse it. *)
   SetLength(files, 2);
   files[1].DiskPath    := dir + 'gone.json';
   files[1].ArchiveName := 'tr4w.json';
   zipPath := dir + 'out2.zip';

   CheckTrue(WriteSupportZip(zipPath, files, skipped, report), 'the readable file is still zipped');
   CheckTrue(Pos('tr4w.json', skipped) > 0, 'the unreadable one is named');
   CheckEquals('tr4w.log', ZipEntryNames(zipPath), 'only the readable file is in the zip');
end;

procedure TSupportBundleTests.Test_NothingReadableMakesNoZip;
var
   dir, zipPath, skipped, report: string;
   files: TSupportFiles;
begin
   dir := ScratchFolder;
   files := nil;
   SetLength(files, 1);
   files[0].DiskPath    := dir + 'gone.log';
   files[0].ArchiveName := 'tr4w.log';
   zipPath := dir + 'out3.zip';

   CheckFalse(WriteSupportZip(zipPath, files, skipped, report), 'no zip when nothing could be read');
   CheckTrue(report <> '', 'and it says why');
   CheckFalse(FileExists(zipPath), 'no empty zip left behind');
end;

procedure MakeFile(const aPath: string);
begin
   WriteText(aPath, 'time,value');
end;

function Names(const aFiles: TSupportFiles): string;
var
   i: integer;
begin
   Result := '';
   for i := 0 to High(aFiles) do
      begin
      if Result <> '' then
         begin
         Result := Result + ',';
         end;
      Result := Result + aFiles[i].ArchiveName;
      end;
end;

procedure TSupportBundleTests.Test_OnlyTheFilesThisRunWroteAreBundled;
var
   dir: string;
begin
   ForgetCWTimingFiles;
   dir := ScratchFolder;
   MakeFile(dir + 'cwtiming-mine1.csv');
   MakeFile(dir + 'cwtiming-mine2.csv');
   MakeFile(dir + 'cwtiming-someone-elses.csv');   // in the folder, never noted
   NoteCWTimingFileWritten(dir + 'cwtiming-mine1.csv');
   NoteCWTimingFileWritten(dir + 'cwtiming-mine2.csv');
   CheckEquals('cwtiming-mine1.csv,cwtiming-mine2.csv', Names(TimingSupportFiles),
               'the noted files, in write order; the stranger is not there');
   ForgetCWTimingFiles;
end;

procedure TSupportBundleTests.Test_ADeletedTimingFileIsLeftOut;
var
   dir: string;
begin
   ForgetCWTimingFiles;
   dir := ScratchFolder;
   MakeFile(dir + 'cwtiming-kept.csv');
   NoteCWTimingFileWritten(dir + 'cwtiming-kept.csv');
   NoteCWTimingFileWritten(dir + 'cwtiming-deleted.csv');   // noted, then removed
   CheckEquals('cwtiming-kept.csv', Names(TimingSupportFiles), 'only what still exists');
   ForgetCWTimingFiles;
end;

procedure TSupportBundleTests.Test_NoTimingFilesWrittenMeansNone;
begin
   ForgetCWTimingFiles;
   CheckEquals(0, Length(TimingSupportFiles), 'an empty list gives no files');
end;

(* A FILE THAT GROWS AFTER IT IS OPENED IS READ AS IT WAS (NY4I, 2026-12-17).
  The live tr4w.log went into a zip with a header size 129,894 bytes longer
  than the data, and its CRC failed on extraction. The stream fixes its size at
  Create: the writer appends, the size does not move and a read stops there. *)
procedure TSupportBundleTests.Test_AGrowingFileIsReadAsItWasWhenOpened;
var
   path: string;
   got: AnsiString;
   reader: TFixedSizeFileStream;
   writer: TFileStream;
   n: integer;
begin
   path := ScratchFolder + 'growing.log';
   WriteText(path, 'abcdef');
   n := Length(Trim(ReadFileText(path)));
   CheckEquals(6, n, 'precondition: six characters (WriteText adds a line end)');

   reader := TFixedSizeFileStream.Create(AnsiString(path));
   try
      n := reader.Size;
      writer := TFileStream.Create(AnsiString(path), fmOpenReadWrite or fmShareDenyNone);
      try
         writer.Seek(0, soEnd);
         writer.WriteBuffer('XYZXYZXYZ', 9);
      finally
         writer.Free;
      end;
      CheckEquals(n, reader.Size, 'the size is the size at Create, not the grown size');
      SetLength(got, 4096);
      got[1] := #0;
      n := reader.Read(got[1], 4096);
      CheckEquals(reader.Size, n, 'a read stops at the size it reported');
      CheckEquals(0, reader.Read(got[1], 4096), 'and a second read finds the end');
      SetLength(got, n);
      CheckTrue(Pos('XYZ', got) = 0, 'none of the appended bytes are read');
   finally
      reader.Free;
   end;
end;

procedure TSupportBundleTests.RunAllTests;
begin
   Test_AGrowingFileIsReadAsItWasWhenOpened;
   Test_TheZipNameCarriesTheMomentItWasMade;
   Test_TheMailtoNamesTheAddressAndTheZip;
   Test_TheMailtoBodyCarriesTheCompletePath;
   Test_TheMailtoBodyIsPercentEncoded;
   Test_AMissingFileIsNotAdded;
   Test_TheZipHoldsEveryFileUnderItsArchiveName;
   Test_AnUnreadableFileIsReportedAndTheRestAreZipped;
   Test_NothingReadableMakesNoZip;
   Test_OnlyTheFilesThisRunWroteAreBundled;
   Test_ADeletedTimingFileIsLeftOut;
   Test_NoTimingFilesWrittenMeansNone;
end;

end.
