unit uTestLogBackup;

(* PUBLISHING A BACKUP OF THE CONTEST LOG -- the order of the file operations.

  TLogBackup (src/domain/uLogBackup.pas) is what LogStoreBackup runs. These
  tests drive it with a FAKE source, so that a snapshot can be made to come
  out good, come out as garbage, or raise -- and REAL files in a temporary
  directory, because what is being pinned is exactly which files exist, under
  which names, holding which bytes, after each path.

  THE GOOD SNAPSHOT IS A REAL ONE. The fake's "good" case calls
  TLogDatabase.SnapshotTo on a real log, and verification is the real
  StagedBackupIsSound, so the happy path is SQLite end to end. Only the
  failures are contrived, and they have to be: a real snapshot will not
  corrupt itself on request.

  The report sentences are pinned EXACTLY. They are the only thing an operator
  sees of an unattended periodic backup, so a change to one is a behaviour
  change and should fail a test. *)

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TLogBackupTests = class(TTestCase)
   private
      FDir: string;
      function TempName(const aLeaf: string): string;
      procedure Scrub(const aDestination: string);
   protected
      (* refusals before anything is written *)
      procedure TestBlankDestinationIsRefusedBeforeTheLogIsAsked;
      procedure TestUnopenedLogIsReportedAndNothingIsWritten;

      (* the happy path *)
      procedure TestFirstBackupPublishes;
      procedure TestSnapshotIsStagedAndVerifiedNotWrittenInPlace;
      procedure TestPublishIsARenameAndTheOldBackupBecomesBak;
      procedure TestAnOlderBakIsReplacedByTheDisplacedBackup;
      procedure TestAnOlderBakIsKeptWhenThereIsNothingToDisplace;
      procedure TestAStaleStagedFileIsDiscardedFirst;

      (* failures *)
      (* verifying must not modify what it verifies *)
      procedure TestTheBackupPublishedIsTheSnapshotByteForByte;
      procedure TestVerifyingLeavesNoWalOrShmBesideTheStagedFile;

      procedure TestCorruptSnapshotIsRejectedAndThePriorBackupSurvives;
      procedure TestSnapshotThatRaisesLeavesNoStagedFile;
      procedure TestAFullDiskIsClassifiedForTheStatusLine;
      procedure TestVerifierThatRaisesLeavesNoStagedFile;
      procedure TestAFailedFlushPublishesNothing;
      procedure TestFailedPublishKeepsTheVerifiedCopyAndNamesIt;
      procedure TestFailedBakDisplacementStopsThePublishAndKeepsBoth;

      (* the verifier itself *)
      procedure TestSoundAcceptsARealSnapshotAndReleasesIt;
      procedure TestSoundRejectsGarbage;
      procedure TestSoundRejectsAMissingFile;
   public
      procedure RunAllTests; override;
   end;

   (* WHEN THE PERIODIC BACKUP IS DUE -- uLogBackup.PeriodicBackupDue, the
     rule behind logstuff.CountQsoTowardPeriodicBackup (2026-10-31). The tests
     play BackupLogNow's part themselves: when the rule says due, they set the
     count to 0, which is all BackupLogNow does to it. *)
   TPeriodicBackupDueTests = class(TTestCase)
   private
      FSinceBackup: integer;
      (* Log aCount QSOs at aFrequency and answer the 1-based numbers of the
        ones that backed up, as '5,10'. *)
      function LogQsos(aCount, aFrequency: integer): string;
   protected
      procedure TestFrequencyZeroNeverBacksUp;
      procedure TestFiveBacksUpOnTheFifthAndTenth;
      procedure TestAMenuBackupRestartsTheCount;
      procedure TestATotalThatGoesDownDoesNotFireEarly;
      procedure TestLoweringTheFrequencyBelowTheCountFiresNext;
      (* Issue 351 (b), 2026-11-21: the clock, and a failure. *)
      procedure TestAnOldBackupBacksUpOnTheFirstQso;
      procedure TestAFailureDoesNotResetAndRetriesLater;
      procedure TestFrequencyZeroIgnoresTheClock;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils, Classes, md5, uLogDatabase, uLogBackup, uBackupCopier;

const
   ABSENT = '<absent>';

type
   TSnapshotKind = (skGood, skGarbage, skRaise, skPartialThenRaise, skDiskFull);

   (* A BACKUP SOURCE THAT DOES WHAT IT IS TOLD AND WRITES DOWN WHAT IT SAW.

     Calls records every question the run asked, in order, with the path it
     asked about -- which is how the tests prove the snapshot went to .new and
     that .new, not the destination, was verified. *)
   TFakeBackup = class(TLogBackup)
   private
      FSource: TLogDatabase;
   protected
      function SourceIsReady: boolean; override;
      procedure SnapshotTo(const aStaged: string); override;
      function StagedIsSound(const aStaged: string; out aWhy: string): boolean; override;
      procedure FlushStaged(const aStaged: string); override;
   public
      Ready: boolean;
      Kind: TSnapshotKind;
      VerifyRaises: boolean;
      (* The flush raises an EOSError with this code, as a failed fsync does. *)
      FlushRaisesCode: integer;
      (* What the destination and .bak held when the flush ran. *)
      DestinationAtFlush: RawByteString;
      BakExistedAtFlush: boolean;
      Calls: TStringList;
      (* What the destination held at the moment the snapshot was taken. *)
      DestinationAtSnapshot: RawByteString;
      StagedExistedAtSnapshot: boolean;
      (* The exact bytes the snapshot produced. *)
      StagedBytes: RawByteString;
      (* MD5 of .new the moment the snapshot finished, and again the moment
        verification returned. A hash rather than the bytes because what is
        being asserted is "the same file", and a digest says that in one line
        of output when it is not. *)
      StagedHash: string;
      VerifiedHash: string;
      (* The bytes .new held once verification returned -- the last moment
        before publish, so what a rename must carry across unchanged. NOT the
        same as StagedBytes: see TestPublishIsARenameAndTheOldBackupBecomesBak. *)
      VerifiedBytes: RawByteString;
      Destination: string;
      constructor Create(aSource: TLogDatabase; const aDestination: string);
      destructor Destroy; override;
   end;

function ReadBytes(const aPath: string): RawByteString;
var
   fs: TFileStream;
begin
   if not FileExists(aPath) then
      begin
      Result := ABSENT;
      Exit;
      end;
   fs := TFileStream.Create(aPath, fmOpenRead or fmShareDenyNone);
   try
      Result := '';
      SetLength(Result, fs.Size);
      if fs.Size > 0 then
         begin
         fs.ReadBuffer(Result[1], fs.Size);
         end;
   finally
      fs.Free;
   end;
end;

(* MD5 of a file, or ABSENT when there is none. MD5File rather than hashing a
  string, because a `string` is UTF-16 in this build and hashing one would
  measure the conversion rather than the file. *)
function HashOf(const aPath: string): string;
begin
   if not FileExists(aPath) then
      begin
      Result := ABSENT;
      Exit;
      end;
   Result := MD5Print(MD5File(aPath));
end;

procedure WriteBytes(const aPath: string; const aBytes: RawByteString);
var
   fs: TFileStream;
begin
   fs := TFileStream.Create(aPath, fmCreate);
   try
      if Length(aBytes) > 0 then
         begin
         fs.WriteBuffer(aBytes[1], Length(aBytes));
         end;
   finally
      fs.Free;
   end;
end;

constructor TFakeBackup.Create(aSource: TLogDatabase; const aDestination: string);
begin
   inherited Create;
   FSource := aSource;
   Destination := aDestination;
   Ready := True;
   Kind := skGood;
   VerifyRaises := False;
   FlushRaisesCode := 0;
   DestinationAtFlush := '';
   BakExistedAtFlush := False;
   Calls := TStringList.Create;
   DestinationAtSnapshot := '';
   StagedExistedAtSnapshot := False;
   StagedBytes := '';
   VerifiedBytes := '';
   StagedHash := '';
   VerifiedHash := '';
end;

destructor TFakeBackup.Destroy;
begin
   Calls.Free;
   inherited Destroy;
end;

function TFakeBackup.SourceIsReady: boolean;
begin
   Calls.Add('ready');
   Result := Ready;
end;

procedure TFakeBackup.SnapshotTo(const aStaged: string);
var
   full: ELogDatabaseError;
begin
   Calls.Add('snapshot ' + aStaged);
   DestinationAtSnapshot := ReadBytes(Destination);
   StagedExistedAtSnapshot := FileExists(aStaged);

   case Kind of
      skGood:
         begin
         FSource.SnapshotTo(aStaged);
         end;
      skGarbage:
         begin
         WriteBytes(aStaged, 'this is not a database, whatever the name says');
         end;
      skRaise:
         begin
         raise Exception.Create('the backup volume is full');
         end;
      skPartialThenRaise:
         begin
         WriteBytes(aStaged, 'half a snapshot');
         raise Exception.Create('the backup volume is full');
         end;
      skDiskFull:
         begin
         (* What TLogDatabase.SnapshotTo raises when VACUUM INTO meets a full
           disk: SQLite's words, and SQLITE_FULL as the code. *)
         WriteBytes(aStaged, 'half a snapshot');
         full := ELogDatabaseError.Create('database or disk is full');
         full.SQLiteCode := 13;
         raise full;
         end;
   end;

   StagedBytes := ReadBytes(aStaged);
   StagedHash := HashOf(aStaged);
end;

function TFakeBackup.StagedIsSound(const aStaged: string; out aWhy: string): boolean;
begin
   Calls.Add('verify ' + aStaged);
   if VerifyRaises then
      begin
      raise Exception.Create('the verifier fell over');
      end;
   Result := inherited StagedIsSound(aStaged, aWhy);
   VerifiedBytes := ReadBytes(aStaged);
   VerifiedHash := HashOf(aStaged);
end;

procedure TFakeBackup.FlushStaged(const aStaged: string);
var
   failure: EOSError;
begin
   Calls.Add('flush ' + aStaged);
   DestinationAtFlush := ReadBytes(Destination);
   BakExistedAtFlush := FileExists(Destination + '.bak');
   if FlushRaisesCode <> 0 then
      begin
      failure := EOSError.Create('the flush failed');
      failure.ErrorCode := FlushRaisesCode;
      raise failure;
      end;
   (* The REAL flush otherwise, so it is run on a real file. *)
   inherited FlushStaged(aStaged);
end;

(* ---------------------------------------------------------------------------
  fixture
  --------------------------------------------------------------------------- *)

function TLogBackupTests.TempName(const aLeaf: string): string;
begin
   if FDir = '' then
      begin
      FDir := IncludeTrailingPathDelimiter(GetTempDir) +
              'tr4w_logbackup_' + IntToStr(GetProcessID);
      ForceDirectories(FDir);
      end;
   Result := IncludeTrailingPathDelimiter(FDir) + aLeaf;
end;

(* Every name a run can leave behind, plus the WAL pair SQLite puts beside any
  of them it opens. A destination made a directory by one test is removed as
  one. *)
procedure TLogBackupTests.Scrub(const aDestination: string);
const
   SUFFIXES: array[0..2] of string = ('', '.new', '.bak');
var
   i: integer;
   base: string;
begin
   for i := Low(SUFFIXES) to High(SUFFIXES) do
      begin
      base := aDestination + SUFFIXES[i];
      if DirectoryExists(base) then
         begin
         RemoveDir(base);
         end;
      if FileExists(base) then
         begin
         DeleteFile(base);
         end;
      if FileExists(base + '-wal') then
         begin
         DeleteFile(base + '-wal');
         end;
      if FileExists(base + '-shm') then
         begin
         DeleteFile(base + '-shm');
         end;
      end;
end;

(* ---------------------------------------------------------------------------
  refusals before anything is written
  --------------------------------------------------------------------------- *)

procedure TLogBackupTests.TestBlankDestinationIsRefusedBeforeTheLogIsAsked;
var
   backup: TFakeBackup;
   report: string;
   ok: boolean;
begin
   (* ORDER: the name is checked before the log is asked whether it is ready,
     because asking OPENS the log in the real program -- a side effect a
     backup with nowhere to go should not have. *)
   BeginTest('a blank destination is refused before the log is asked');
   backup := TFakeBackup.Create(nil, '   ');
   try
      ok := backup.Run('   ', report);
      CheckFalse(ok, 'a blank name does not back up');
      CheckEquals('No backup file name was given, so nothing was backed up.',
                  report, 'and says so');
      CheckEquals(0, backup.Calls.Count, 'and the log was never asked anything');
   finally
      backup.Free;
   end;
end;

procedure TLogBackupTests.TestUnopenedLogIsReportedAndNothingIsWritten;
var
   backup: TFakeBackup;
   dest: string;
   report: string;
   ok: boolean;
begin
   BeginTest('a log that will not open is reported and nothing is written');
   dest := TempName('unopened.db');
   Scrub(dest);

   backup := TFakeBackup.Create(nil, dest);
   try
      backup.Ready := False;
      ok := backup.Run(dest, report);
      CheckFalse(ok, 'it does not back up');
      CheckEquals('The contest log could not be opened, so it was not backed up.',
                  report, 'and says why');
      CheckEquals('ready', Trim(backup.Calls.Text), 'no snapshot was attempted');
      CheckFalse(FileExists(dest + '.new'), 'no staged file');
      CheckFalse(FileExists(dest), 'no destination');
   finally
      backup.Free;
   end;
end;

(* ---------------------------------------------------------------------------
  the happy path
  --------------------------------------------------------------------------- *)

procedure TLogBackupTests.TestFirstBackupPublishes;
var
   source: TLogDatabase;
   backup: TFakeBackup;
   src: string;
   dest: string;
   report: string;
   ok: boolean;
   why: string;
begin
   BeginTest('the first backup publishes a sound log and leaves nothing else');
   src  := TempName('first-src.db');
   dest := TempName('first.db');
   Scrub(src);
   Scrub(dest);

   source := TLogDatabase.Create;
   backup := TFakeBackup.Create(source, dest);
   try
      source.CreateNew(src);
      ok := backup.Run(dest, report);
      CheckTrue(ok, 'it backs up: ' + report);
      CheckEquals('Log backed up to ' + dest + '.', report, 'and says where');
      CheckTrue(FileExists(dest), 'the destination exists');
      CheckFalse(FileExists(dest + '.new'), 'the staged file is gone');
      CheckFalse(FileExists(dest + '.bak'), 'there was nothing to displace');
   finally
      backup.Free;
      source.Free;
   end;

   (* The published file is itself sound, not merely present. *)
   CheckTrue(StagedBackupIsSound(dest, why), 'the published backup opens and '
             + 'passes its integrity check: ' + why);

   Scrub(src);
   Scrub(dest);
end;

procedure TLogBackupTests.TestSnapshotIsStagedAndVerifiedNotWrittenInPlace;
var
   source: TLogDatabase;
   backup: TFakeBackup;
   src: string;
   dest: string;
   report: string;
begin
   (* THE DESTINATION IS NEVER WRITTEN IN PLACE: when the snapshot is taken the
     old backup is still there, byte for byte, and the snapshot goes to .new.
     And it is .new that is verified -- verifying the destination would be
     checking the OLD backup. *)
   BeginTest('the snapshot goes to .new and .new is what is verified');
   src  := TempName('staged-src.db');
   dest := TempName('staged.db');
   Scrub(src);
   Scrub(dest);
   WriteBytes(dest, 'OLD BACKUP');

   source := TLogDatabase.Create;
   backup := TFakeBackup.Create(source, dest);
   try
      source.CreateNew(src);
      CheckTrue(backup.Run(dest, report), 'it backs up: ' + report);
      CheckEquals(4, backup.Calls.Count, 'four steps were taken');
      if backup.Calls.Count = 4 then
         begin
         CheckEquals('ready', backup.Calls[0], 'first: is the log ready');
         CheckEquals('snapshot ' + dest + '.new', backup.Calls[1],
                     'second: snapshot to the STAGED name');
         CheckEquals('verify ' + dest + '.new', backup.Calls[2],
                     'third: verify the STAGED file');
         CheckEquals('flush ' + dest + '.new', backup.Calls[3],
                     'fourth: flush the VERIFIED file to storage (issue 311)');
         end;
      CheckEquals('OLD BACKUP', string(backup.DestinationAtSnapshot),
                  'the old backup was untouched while the snapshot was taken');
      CheckEquals('OLD BACKUP', string(backup.DestinationAtFlush),
                  'and still in place when the flush ran: it comes before the publish');
      CheckFalse(backup.BakExistedAtFlush, 'nothing was displaced to .bak yet');
   finally
      backup.Free;
      source.Free;
   end;

   Scrub(src);
   Scrub(dest);
end;

procedure TLogBackupTests.TestPublishIsARenameAndTheOldBackupBecomesBak;
var
   source: TLogDatabase;
   backup: TFakeBackup;
   src: string;
   dest: string;
   report: string;
   staged: RawByteString;
   snapped: RawByteString;
begin
   (* A RENAME, NOT A COPY: after publishing, .new is gone and the destination
     holds exactly the bytes .new held when verification returned. A copy
     would leave .new behind.

     THE BYTES COMPARED ARE THE POST-VERIFICATION ONES, and as of 2026-09-19
     they are also the pre-verification ones -- the verifier no longer changes
     the file. That was not always so, and the history is worth keeping
     because it is what the next test pins: verification used to open .new
     through TLogDatabase.Open, whose PRAGMA journal_mode = WAL is a WRITE,
     and four header bytes changed -- offsets 18 and 19 (rollback journal to
     WAL), 27 (the change counter) and 95 (version-valid-for), each 1 to 2.
     No page content ever changed. See
     TestTheBackupPublishedIsTheSnapshotByteForByte. *)
   BeginTest('publishing renames .new over the destination and keeps the old as .bak');
   src  := TempName('publish-src.db');
   dest := TempName('publish.db');
   Scrub(src);
   Scrub(dest);
   WriteBytes(dest, 'OLD BACKUP');

   source := TLogDatabase.Create;
   backup := TFakeBackup.Create(source, dest);
   try
      source.CreateNew(src);
      CheckTrue(backup.Run(dest, report), 'it backs up: ' + report);
      staged := backup.VerifiedBytes;
      snapped := backup.StagedBytes;
   finally
      backup.Free;
      source.Free;
   end;

   CheckTrue(Length(snapped) > 0, 'the snapshot produced bytes');
   CheckTrue(Length(staged) > 0, 'and they were still there after verification');
   CheckTrue(ReadBytes(dest) = staged, 'the destination holds the verified bytes');
   CheckFalse(FileExists(dest + '.new'), 'and .new is gone -- it was renamed');
   CheckEquals('OLD BACKUP', string(ReadBytes(dest + '.bak')),
               'the previous backup was displaced to .bak, not deleted');

   Scrub(src);
   Scrub(dest);
end;

procedure TLogBackupTests.TestAnOlderBakIsReplacedByTheDisplacedBackup;
var
   source: TLogDatabase;
   backup: TFakeBackup;
   src: string;
   dest: string;
   report: string;
begin
   (* ONE GENERATION BACK, NOT TWO: the displaced backup replaces an older
     .bak. *)
   BeginTest('an older .bak is replaced by the backup it displaces');
   src  := TempName('older-src.db');
   dest := TempName('older.db');
   Scrub(src);
   Scrub(dest);
   WriteBytes(dest, 'OLD BACKUP');
   WriteBytes(dest + '.bak', 'OLDER BACKUP');

   source := TLogDatabase.Create;
   backup := TFakeBackup.Create(source, dest);
   try
      source.CreateNew(src);
      CheckTrue(backup.Run(dest, report), 'it backs up: ' + report);
   finally
      backup.Free;
      source.Free;
   end;

   CheckEquals('OLD BACKUP', string(ReadBytes(dest + '.bak')),
               '.bak is now the backup that was just displaced');

   Scrub(src);
   Scrub(dest);
end;

procedure TLogBackupTests.TestAnOlderBakIsKeptWhenThereIsNothingToDisplace;
var
   source: TLogDatabase;
   backup: TFakeBackup;
   src: string;
   dest: string;
   report: string;
begin
   (* .bak IS ONLY TOUCHED WHEN THERE IS A DESTINATION TO DISPLACE. With no
     destination -- the operator deleted it, or a crash fell between the two
     renames -- an existing .bak is the only good copy, and it stays. *)
   BeginTest('with no destination to displace, an older .bak is left alone');
   src  := TempName('keepbak-src.db');
   dest := TempName('keepbak.db');
   Scrub(src);
   Scrub(dest);
   WriteBytes(dest + '.bak', 'OLDER BACKUP');

   source := TLogDatabase.Create;
   backup := TFakeBackup.Create(source, dest);
   try
      source.CreateNew(src);
      CheckTrue(backup.Run(dest, report), 'it backs up: ' + report);
   finally
      backup.Free;
      source.Free;
   end;

   CheckTrue(FileExists(dest), 'the new backup is published');
   CheckEquals('OLDER BACKUP', string(ReadBytes(dest + '.bak')),
               'and the older .bak is untouched');

   Scrub(src);
   Scrub(dest);
end;

procedure TLogBackupTests.TestAStaleStagedFileIsDiscardedFirst;
var
   source: TLogDatabase;
   backup: TFakeBackup;
   src: string;
   dest: string;
   report: string;
begin
   (* A .new left by an interrupted run would make the snapshot refuse -- SQLite
     will not VACUUM INTO an existing file -- so it goes first. *)
   BeginTest('a .new left by an interrupted run is discarded before the snapshot');
   src  := TempName('stale-src.db');
   dest := TempName('stale.db');
   Scrub(src);
   Scrub(dest);
   WriteBytes(dest + '.new', 'LEFT BY A CRASH');

   source := TLogDatabase.Create;
   backup := TFakeBackup.Create(source, dest);
   try
      source.CreateNew(src);
      CheckTrue(backup.Run(dest, report), 'it backs up: ' + report);
      CheckFalse(backup.StagedExistedAtSnapshot,
                 'the stale file was gone when the snapshot was taken');
   finally
      backup.Free;
      source.Free;
   end;

   CheckFalse(FileExists(dest + '.new'), 'and nothing is left staged');

   Scrub(src);
   Scrub(dest);
end;

(* ---------------------------------------------------------------------------
  verifying must not modify what it verifies
  --------------------------------------------------------------------------- *)

procedure TLogBackupTests.TestTheBackupPublishedIsTheSnapshotByteForByte;
var
   source: TLogDatabase;
   backup: TFakeBackup;
   src: string;
   dest: string;
   report: string;
   snapHash: string;
   verifiedHash: string;
begin
   (* THE BACKUP AN OPERATOR KEEPS IS THE FILE SQLITE MADE, unchanged by the
     act of checking it.

     THIS FAILED UNTIL 2026-09-19 and the failure was invisible: the verifier
     opened the snapshot through TLogDatabase.Open, which applies PRAGMA
     journal_mode = WAL, so four header bytes were rewritten between the
     snapshot and the publish. Nothing reported it, the file was still a
     perfectly good database, and the published backup was simply not the one
     that had been verified in the state it was verified in.

     HASHES, NOT LENGTHS. A length comparison passes on exactly this defect --
     the file is the same size, four bytes along differ -- which is why the
     assertion is a digest. *)
   BeginTest('verifying does not modify the snapshot: what is published is what was made');
   src  := TempName('identical-src.db');
   dest := TempName('identical.db');
   Scrub(src);
   Scrub(dest);

   source := TLogDatabase.Create;
   backup := TFakeBackup.Create(source, dest);
   try
      source.CreateNew(src);
      CheckTrue(backup.Run(dest, report), 'it backs up: ' + report);
      snapHash := backup.StagedHash;
      verifiedHash := backup.VerifiedHash;
   finally
      backup.Free;
      source.Free;
   end;

   CheckTrue(snapHash <> ABSENT, 'the snapshot produced a file');
   CheckEquals(snapHash, verifiedHash,
               'verification left the staged file exactly as it found it');
   CheckEquals(snapHash, HashOf(dest),
               'and the published backup is the snapshot byte for byte');

   Scrub(src);
   Scrub(dest);
end;

procedure TLogBackupTests.TestVerifyingLeavesNoWalOrShmBesideTheStagedFile;
var
   source: TLogDatabase;
   backup: TFakeBackup;
   src: string;
   dest: string;
   report: string;
begin
   (* NO SIDECARS, ON EITHER OUTCOME. A connection that puts the database into
     WAL mode creates <file>-wal and <file>-shm beside it, and a run
     interrupted between the check and the publish would leave them orphaned
     next to a staged file that is then deleted or renamed away from them. A
     read-only connection to a rollback-journal snapshot -- which is what
     VACUUM INTO produces -- creates neither.

     MEASURED HERE RATHER THAN ASSUMED: "SQLite probably will not" is exactly
     the reasoning that made the header rewrite above a surprise. *)
   BeginTest('verification leaves no -wal or -shm beside the staged file');
   src  := TempName('sidecar-src.db');
   dest := TempName('sidecar.db');
   Scrub(src);
   Scrub(dest);

   source := TLogDatabase.Create;
   backup := TFakeBackup.Create(source, dest);
   try
      source.CreateNew(src);
      CheckTrue(backup.Run(dest, report), 'it backs up: ' + report);
   finally
      backup.Free;
      source.Free;
   end;

   CheckFalse(FileExists(dest + '.new-wal'), 'no -wal beside the staged name');
   CheckFalse(FileExists(dest + '.new-shm'), 'no -shm beside the staged name');
   CheckFalse(FileExists(dest + '-wal'), 'and none beside the published backup');
   CheckFalse(FileExists(dest + '-shm'), 'nor an -shm');

   Scrub(src);
   Scrub(dest);

   (* AND NOT ON THE FAILING PATH EITHER, where the staged file is deleted:
     a sidecar left behind would outlive the file it belongs to. *)
   backup := TFakeBackup.Create(nil, dest);
   try
      backup.Kind := skGarbage;
      CheckFalse(backup.Run(dest, report), 'garbage is rejected: ' + report);
   finally
      backup.Free;
   end;

   CheckFalse(FileExists(dest + '.new'), 'the rejected file is gone');
   CheckFalse(FileExists(dest + '.new-wal'), 'and it left no -wal behind');
   CheckFalse(FileExists(dest + '.new-shm'), 'and no -shm');

   Scrub(dest);
end;

(* ---------------------------------------------------------------------------
  failures
  --------------------------------------------------------------------------- *)

procedure TLogBackupTests.TestCorruptSnapshotIsRejectedAndThePriorBackupSurvives;
var
   backup: TFakeBackup;
   dest: string;
   report: string;
   ok: boolean;
   prefix: string;
begin
   (* THE ONE THAT MATTERS: a snapshot that is not a sound database never
     replaces a backup that is. The real verifier judges it. *)
   BeginTest('a corrupt snapshot is rejected and the previous backup survives');
   dest := TempName('corrupt.db');
   Scrub(dest);
   WriteBytes(dest, 'OLD BACKUP');
   WriteBytes(dest + '.bak', 'OLDER BACKUP');

   backup := TFakeBackup.Create(nil, dest);
   try
      backup.Kind := skGarbage;
      ok := backup.Run(dest, report);
   finally
      backup.Free;
   end;

   CheckFalse(ok, 'it does not report success');
   prefix := 'The backup of ' + dest + ' failed its integrity check and was discarded: ';
   CheckEquals(prefix, Copy(report, 1, Length(prefix)),
               'the report says so and names the file');
   CheckTrue(Length(report) > Length(prefix),
             'and carries SQLite''s reason: ' + report);
   CheckFalse(FileExists(dest + '.new'), 'the rejected snapshot is deleted');
   CheckEquals('OLD BACKUP', string(ReadBytes(dest)),
               'the previous backup is exactly where it was');
   CheckEquals('OLDER BACKUP', string(ReadBytes(dest + '.bak')),
               'and so is .bak');

   Scrub(dest);
end;

(* ISSUE 311: A FULL DISK IS SAID IN SHORT. The run's report is the long
  sentence for the log; Failure is what the status line says, and SQLite's
  "disk or database is full" is bcfDiskFull by its code, not its words. *)
procedure TLogBackupTests.TestAFullDiskIsClassifiedForTheStatusLine;
var
   backup: TFakeBackup;
   dest: string;
   report: string;
   ok: boolean;
   failure: TBackupCopyFailure;
begin
   BeginTest('a full disk fails the backup and is classified as a full disk');
   dest := TempName('full.db');
   Scrub(dest);
   WriteBytes(dest, 'OLD BACKUP');

   backup := TFakeBackup.Create(nil, dest);
   try
      backup.Kind := skDiskFull;
      ok := backup.Run(dest, report);
      failure := backup.Failure;
   finally
      backup.Free;
   end;

   CheckFalse(ok, 'it does not report success');
   CheckTrue(failure = bcfDiskFull, 'the short reason is a full disk');
   CheckTrue(Pos('database or disk is full', report) > 0,
             'the full report keeps SQLite''s words: ' + report);
   CheckFalse(FileExists(dest + '.new'), 'the partial snapshot is deleted');
   CheckEquals('OLD BACKUP', string(ReadBytes(dest)), 'the earlier backup is untouched');

   Scrub(dest);
end;

procedure TLogBackupTests.TestSnapshotThatRaisesLeavesNoStagedFile;
var
   backup: TFakeBackup;
   dest: string;
   report: string;
   ok: boolean;
   failure: TBackupCopyFailure;
begin
   (* A SNAPSHOT THAT FAILS HALFWAY -- the disk filled -- leaves half a file.
     It is deleted, the backups stand, and the run does not raise. *)
   BeginTest('a snapshot that raises part-way leaves no .new and no damage');
   dest := TempName('raises.db');
   Scrub(dest);
   WriteBytes(dest, 'OLD BACKUP');
   WriteBytes(dest + '.bak', 'OLDER BACKUP');

   backup := TFakeBackup.Create(nil, dest);
   try
      backup.Kind := skPartialThenRaise;
      ok := backup.Run(dest, report);
      failure := backup.Failure;
   finally
      backup.Free;
   end;

   CheckFalse(ok, 'it does not report success');
   CheckTrue(failure = bcfOther, 'a reason with no code is not given a cause');
   CheckEquals('The backup to ' + dest + ' failed: the backup volume is full',
               report, 'the report names the file and carries the reason');
   CheckFalse(FileExists(dest + '.new'), 'the partial snapshot is deleted');
   CheckEquals('OLD BACKUP', string(ReadBytes(dest)), 'the backup is untouched');
   CheckEquals('OLDER BACKUP', string(ReadBytes(dest + '.bak')),
               'and so is .bak');

   Scrub(dest);
end;

procedure TLogBackupTests.TestVerifierThatRaisesLeavesNoStagedFile;
var
   source: TLogDatabase;
   backup: TFakeBackup;
   src: string;
   dest: string;
   report: string;
   ok: boolean;
begin
   (* The real verifier cannot raise, but a failure AT ANY STEP is the
     contract, and the step after the snapshot is the one where a complete,
     unverified .new exists. *)
   BeginTest('a verifier that raises leaves no .new and no damage');
   src  := TempName('vraises-src.db');
   dest := TempName('vraises.db');
   Scrub(src);
   Scrub(dest);
   WriteBytes(dest, 'OLD BACKUP');

   source := TLogDatabase.Create;
   backup := TFakeBackup.Create(source, dest);
   try
      source.CreateNew(src);
      backup.VerifyRaises := True;
      ok := backup.Run(dest, report);
   finally
      backup.Free;
      source.Free;
   end;

   CheckFalse(ok, 'it does not report success');
   CheckEquals('The backup to ' + dest + ' failed: the verifier fell over',
               report, 'the report names the file and carries the reason');
   CheckFalse(FileExists(dest + '.new'), 'the unverified snapshot is deleted');
   CheckEquals('OLD BACKUP', string(ReadBytes(dest)), 'the backup is untouched');
   CheckFalse(FileExists(dest + '.bak'), 'and nothing was displaced');

   Scrub(src);
   Scrub(dest);
end;

(* ISSUE 311: a snapshot that cannot be put on the storage is never published.
  The previous backup stays where it was, .new is deleted, and the failure is
  classified from the system's code like any other. *)
procedure TLogBackupTests.TestAFailedFlushPublishesNothing;
const
   (* Any system code: what is pinned is that it reaches the classifier. *)
   FLUSH_FAILURE_CODE = 5;
var
   source: TLogDatabase;
   backup: TFakeBackup;
   src: string;
   dest: string;
   report: string;
   ok: boolean;
   failure: TBackupCopyFailure;
begin
   BeginTest('a snapshot that cannot be flushed is not published');
   src  := TempName('flushfails-src.db');
   dest := TempName('flushfails.db');
   Scrub(src);
   Scrub(dest);
   WriteBytes(dest, 'OLD BACKUP');

   source := TLogDatabase.Create;
   backup := TFakeBackup.Create(source, dest);
   try
      source.CreateNew(src);
      backup.FlushRaisesCode := FLUSH_FAILURE_CODE;
      ok := backup.Run(dest, report);
      failure := backup.Failure;
   finally
      backup.Free;
      source.Free;
   end;

   CheckFalse(ok, 'it does not report success');
   CheckEquals('The backup to ' + dest + ' failed: the flush failed',
               report, 'the report names the file and carries the reason');
   CheckTrue(failure = BackupFailureOfOSCode(FLUSH_FAILURE_CODE),
             'classified from the system''s code, like any other failure');
   CheckFalse(FileExists(dest + '.new'), 'the unflushed snapshot is deleted');
   CheckEquals('OLD BACKUP', string(ReadBytes(dest)), 'the previous backup is untouched');
   CheckFalse(FileExists(dest + '.bak'), 'and nothing was displaced');

   Scrub(src);
   Scrub(dest);
end;

procedure TLogBackupTests.TestFailedPublishKeepsTheVerifiedCopyAndNamesIt;
var
   source: TLogDatabase;
   backup: TFakeBackup;
   src: string;
   dest: string;
   report: string;
   ok: boolean;
begin
   (* THE ONE FAILURE THAT KEEPS .new, on purpose: the file has been written AND
     verified, so it is the newest good copy there is, and the report says
     where it is.

     The rename is made to fail by putting a DIRECTORY at the destination
     name. That fails on every platform -- MoveFileW refuses any existing
     target and rename(2) refuses a file over a directory -- and FileExists
     is False for a directory on both, so nothing is displaced first. *)
   BeginTest('a publish rename that fails keeps the verified .new and names it');
   src  := TempName('pubfail-src.db');
   dest := TempName('pubfail.db');
   Scrub(src);
   Scrub(dest);
   CreateDir(dest);

   source := TLogDatabase.Create;
   backup := TFakeBackup.Create(source, dest);
   try
      source.CreateNew(src);
      ok := backup.Run(dest, report);
   finally
      backup.Free;
      source.Free;
   end;

   CheckFalse(ok, 'it does not report success');
   CheckEquals('The backup was written and verified but could not be renamed to '
               + dest + '. It is at ' + dest + '.new.',
               report, 'the report names both files');
   CheckTrue(FileExists(dest + '.new'), 'the verified copy is kept');
   CheckFalse(FileExists(dest + '.bak'), 'nothing was displaced');

   Scrub(src);
   Scrub(dest);
end;

procedure TLogBackupTests.TestFailedBakDisplacementStopsThePublishAndKeepsBoth;
var
   source: TLogDatabase;
   backup: TFakeBackup;
   src: string;
   dest: string;
   report: string;
   ok: boolean;
   before: string;
   why: string;
begin
   (* A DISPLACEMENT THAT FAILS STOPS THE RUN, and until 2026-09-19 its result
     was discarded entirely.

     WHAT THAT COST WAS PLATFORM-DEPENDENT, which is the worst kind of silent
     defect. On Windows the publish rename then failed too, because MoveFileW
     refuses an existing target -- so the operator was told the new backup
     "could not be renamed" and nothing at all about the generation that had
     just been deleted. On Unix rename(2) overwrites, so the publish
     SUCCEEDED and the previous backup vanished with no .bak to show for it.

     THE FAILURE IS MADE PORTABLY, the way the publish test already does it:
     a DIRECTORY at the .bak name. MoveFileW refuses any existing target and
     rename(2) refuses a file over a directory, and FileExists is False for a
     directory on both, so the delete-the-older-.bak step does not fire and
     the rename is what is being tested.

     WHAT MUST SURVIVE: the existing backup, still where it was and still
     sound -- nothing moved, because the move is what failed -- and the new
     one, verified, at .new. Both are named in the report, because an
     unattended backup's report is all the operator gets. *)
   BeginTest('a .bak displacement that fails stops the publish and keeps both copies');
   src  := TempName('bakfail-src.db');
   dest := TempName('bakfail.db');
   Scrub(src);
   Scrub(dest);

   (* The existing backup is a REAL database, so "still sound" can be asked
     of it rather than merely "still those bytes". *)
   source := TLogDatabase.Create;
   try
      source.CreateNew(src);
      source.SnapshotTo(dest);
   finally
      source.Free;
   end;
   before := HashOf(dest);
   CreateDir(dest + '.bak');

   source := TLogDatabase.Create;
   backup := TFakeBackup.Create(source, dest);
   try
      source.Open(src);
      ok := backup.Run(dest, report);
   finally
      backup.Free;
      source.Free;
   end;

   CheckFalse(ok, 'it does not report success');
   CheckEquals('The backup was written and verified, but the existing backup at '
               + dest + ' could not be moved aside to ' + dest + '.bak, so it '
               + 'was left alone. The new backup is at ' + dest + '.new.',
               report, 'the report names the existing backup, the .bak it '
               + 'could not become, and where the new one is');
   CheckEquals(before, HashOf(dest),
               'the existing backup was not published over');
   CheckTrue(StagedBackupIsSound(dest, why),
             'and it is still a sound database: ' + why);
   CheckTrue(FileExists(dest + '.new'), 'the verified new backup is kept');
   CheckTrue(DirectoryExists(dest + '.bak'),
             'and nothing was written over the obstruction');

   Scrub(src);
   Scrub(dest);
end;

(* ---------------------------------------------------------------------------
  the verifier itself
  --------------------------------------------------------------------------- *)

procedure TLogBackupTests.TestSoundAcceptsARealSnapshotAndReleasesIt;
var
   source: TLogDatabase;
   src: string;
   snap: string;
   why: string;
begin
   (* RELEASES IT: the publish step renames the file straight after, and on
     Windows an open file cannot be renamed. Deleting it is the same test. *)
   BeginTest('StagedBackupIsSound accepts a real snapshot and lets go of it');
   src  := TempName('sound-src.db');
   snap := TempName('sound-snap.db');
   Scrub(src);
   Scrub(snap);

   source := TLogDatabase.Create;
   try
      source.CreateNew(src);
      source.SnapshotTo(snap);
   finally
      source.Free;
   end;

   CheckTrue(StagedBackupIsSound(snap, why), 'a real snapshot is sound: ' + why);
   CheckEquals('', why, 'and there is nothing to say about it');
   CheckTrue(DeleteFile(snap), 'the file is not held open afterwards');

   Scrub(src);
   Scrub(snap);
end;

procedure TLogBackupTests.TestSoundRejectsGarbage;
var
   snap: string;
   why: string;
begin
   BeginTest('StagedBackupIsSound rejects a file that is not a database');
   snap := TempName('garbage.db');
   Scrub(snap);
   WriteBytes(snap, 'this is not a database, whatever the name says');

   CheckFalse(StagedBackupIsSound(snap, why), 'garbage is not sound');
   CheckTrue(why <> '', 'and the reason is given');
   CheckTrue(DeleteFile(snap), 'the file is not held open afterwards');

   Scrub(snap);
end;

procedure TLogBackupTests.TestSoundRejectsAMissingFile;
var
   why: string;
begin
   (* Not "created empty and found sound" -- TLogDatabase.Open refuses a
     missing file rather than letting SQLite make one. *)
   BeginTest('StagedBackupIsSound rejects a file that is not there');
   CheckFalse(StagedBackupIsSound(TempName('never-written.db'), why),
              'a missing file is not sound');
   CheckTrue(why <> '', 'and the reason is given');
   CheckFalse(FileExists(TempName('never-written.db')),
              'and checking it did not create it');
end;

procedure TLogBackupTests.RunAllTests;
begin
   TestBlankDestinationIsRefusedBeforeTheLogIsAsked;
   TestUnopenedLogIsReportedAndNothingIsWritten;

   TestFirstBackupPublishes;
   TestSnapshotIsStagedAndVerifiedNotWrittenInPlace;
   TestPublishIsARenameAndTheOldBackupBecomesBak;
   TestAnOlderBakIsReplacedByTheDisplacedBackup;
   TestAnOlderBakIsKeptWhenThereIsNothingToDisplace;
   TestAStaleStagedFileIsDiscardedFirst;

   TestTheBackupPublishedIsTheSnapshotByteForByte;
   TestVerifyingLeavesNoWalOrShmBesideTheStagedFile;

   TestCorruptSnapshotIsRejectedAndThePriorBackupSurvives;
   TestSnapshotThatRaisesLeavesNoStagedFile;
   TestAFullDiskIsClassifiedForTheStatusLine;
   TestVerifierThatRaisesLeavesNoStagedFile;
   TestAFailedFlushPublishesNothing;
   TestFailedPublishKeepsTheVerifiedCopyAndNamesIt;
   TestFailedBakDisplacementStopsThePublishAndKeepsBoth;

   TestSoundAcceptsARealSnapshotAndReleasesIt;
   TestSoundRejectsGarbage;
   TestSoundRejectsAMissingFile;

   if (FDir <> '') and DirectoryExists(FDir) then
      begin
      RemoveDir(FDir);
      end;
end;

(* TPeriodicBackupDueTests *)

function TPeriodicBackupDueTests.LogQsos(aCount, aFrequency: integer): string;
var
   i: integer;
begin
   Result := '';
   for i := 1 to aCount do
      begin
      (* A backup that just succeeded (0 s ago) and no failure: the count
        alone decides, as it did before issue 351. *)
      if PeriodicBackupDue(FSinceBackup, aFrequency, 0, -1) then
         begin
         (* What a SUCCESSFUL BackupLogNow does to the count. *)
         FSinceBackup := 0;
         if Result <> '' then
            begin
            Result := Result + ',';
            end;
         Result := Result + IntToStr(i);
         end;
      end;
end;

procedure TPeriodicBackupDueTests.TestFrequencyZeroNeverBacksUp;
begin
   BeginTest('BACKUP LOG FREQUENCY 0 never backs up, and leaves the count alone');
   FSinceBackup := 0;
   CheckEquals('', LogQsos(100, 0), 'no QSO backs up');
   CheckEquals(0, FSinceBackup, 'the count did not move');
end;

procedure TPeriodicBackupDueTests.TestFiveBacksUpOnTheFifthAndTenth;
begin
   BeginTest('frequency 5 backs up on the 5th and 10th QSO logged');
   FSinceBackup := 0;
   CheckEquals('5,10', LogQsos(12, 5), 'the QSOs that backed up');
   CheckEquals(2, FSinceBackup, 'two logged since the last one');
end;

procedure TPeriodicBackupDueTests.TestAMenuBackupRestartsTheCount;
begin
   BeginTest('a Backup Log menu backup restarts the count');
   FSinceBackup := 0;
   CheckEquals('', LogQsos(3, 5), 'three QSOs, no backup yet');
   (* The menu calls BackupLogNow, which sets the count to 0. *)
   FSinceBackup := 0;
   CheckEquals('5', LogQsos(5, 5), 'the next backup is 5 QSOs after the menu one');
end;

procedure TPeriodicBackupDueTests.TestATotalThatGoesDownDoesNotFireEarly;
begin
   (* THE CASE SEEN LIVE, 2026-10-31. Frequency 5: the 5th QSO backed up,
     W4UB was then marked X-QSO and deleted and a rescore dropped
     QSOTotals[AllBands, Both] from 5 to 4, so under the old modulo the 6th
     QSO made the total 5 again and backed up a second time. The count is
     not a total, and nothing a rescore does reaches it. *)
   BeginTest('a QSO total that goes down does not bring the next backup forward');
   FSinceBackup := 0;
   CheckEquals('5', LogQsos(5, 5), 'the 5th QSO backs up');
   (* The rescore: it rebuilds QSOTotals and touches nothing here. *)
   CheckEquals('', LogQsos(1, 5), 'the 6th QSO does not');
   CheckEquals('4', LogQsos(4, 5), 'the next is the 10th QSO, 4 later');
end;

procedure TPeriodicBackupDueTests.TestLoweringTheFrequencyBelowTheCountFiresNext;
begin
   BeginTest('lowering the frequency below the count backs up on the next QSO');
   FSinceBackup := 0;
   CheckEquals('', LogQsos(7, 10), 'seven at 10, no backup');
   CheckEquals('1', LogQsos(1, 5), 'the next QSO at 5 backs up');
end;

procedure TPeriodicBackupDueTests.TestAnOldBackupBacksUpOnTheFirstQso;
var
   since: integer;
begin
   BeginTest('a short session backs up on its first QSO when the last success is old, or there is none');
   since := 0;
   CheckTrue(PeriodicBackupDue(since, 50, PERIODIC_BACKUP_MAX_AGE_SEC, -1),
             'the last success is exactly the maximum age: due on QSO 1 of 50');
   since := 0;
   CheckTrue(PeriodicBackupDue(since, 50, -1, -1),
             'no successful backup at all: due on QSO 1');
   since := 0;
   CheckFalse(PeriodicBackupDue(since, 50, PERIODIC_BACKUP_MAX_AGE_SEC - 1, -1),
              'a second younger: not due on the count alone');
end;

procedure TPeriodicBackupDueTests.TestAFailureDoesNotResetAndRetriesLater;
var
   since: integer;
begin
   BeginTest('a failed backup resets nothing, is not retried on the next QSO, and is retried after the interval');
   since := 4;
   CheckTrue(PeriodicBackupDue(since, 5, 0, -1), 'the 5th QSO is due');
   (* The backup FAILED: BackupLogNow leaves the count at 5. *)
   CheckEquals(5, since, 'the count is not reset by the rule');
   CheckFalse(PeriodicBackupDue(since, 5, 0, 1),
              'the next QSO, a second after the failure: not retried');
   CheckEquals(6, since, 'but it is still counted');
   CheckFalse(PeriodicBackupDue(since, 5, 0, PERIODIC_BACKUP_RETRY_SEC - 1),
              'nor just before the retry interval');
   CheckTrue(PeriodicBackupDue(since, 5, 0, PERIODIC_BACKUP_RETRY_SEC),
             'at the interval, the QSOs since the last SUCCESS make it due at once');
   since := 0;
   CheckFalse(PeriodicBackupDue(since, 50, PERIODIC_BACKUP_MAX_AGE_SEC * 10, 10),
              'an old backup does not override the retry throttle');
end;

procedure TPeriodicBackupDueTests.TestFrequencyZeroIgnoresTheClock;
var
   since: integer;
begin
   BeginTest('BACKUP LOG FREQUENCY 0 never backs up, however old the last backup');
   since := 0;
   CheckFalse(PeriodicBackupDue(since, 0, -1, -1), 'no backup ever: still never');
   CheckFalse(PeriodicBackupDue(since, 0, PERIODIC_BACKUP_MAX_AGE_SEC * 100, -1),
              'a very old one: still never');
   CheckEquals(0, since, 'and the count did not move');
end;

procedure TPeriodicBackupDueTests.RunAllTests;
begin
   TestAnOldBackupBacksUpOnTheFirstQso;
   TestAFailureDoesNotResetAndRetriesLater;
   TestFrequencyZeroIgnoresTheClock;
   TestFrequencyZeroNeverBacksUp;
   TestFiveBacksUpOnTheFifthAndTenth;
   TestAMenuBackupRestartsTheCount;
   TestATotalThatGoesDownDoesNotFireEarly;
   TestLoweringTheFrequencyBelowTheCountFiresNext;
end;

end.
