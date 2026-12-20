(* THE RECEIVED MEMBER NUMBER MOVES TO rcvd_member_no, ONCE -- issue #486, a
  data step with no schema change (uLogMemberNumberMove; the store calls it
  from LogStoreApplyContestConfigWith). WHAT IS PINNED HERE:

    the rule      each contest's old form (CWT digits in rcvd_qth, Marconi
                  'MC' + digits in rcvd_qth, FOC digits in rcvd_power); 0 and
                  numbers past 65534 are unusable; Marconi's rule is
                  TContestMarconiClubQP.IsMemberNumber's
    the choice    the store asks the LOG's contest, and only the three move
    the move      on a real log: the old form moves and its place goes NULL,
                  everything else on the row is unchanged (server flags
                  included), a row that already holds a number is left, a
                  state or a serial is left, an unusable number is left and
                  counted
    the backup    taken before the first write, only when something moves, a
                  sound copy holding the OLD values; a failed backup changes
                  nothing and writes no mark
    once          a second run is AlreadyDone and changes nothing; without the
                  mark a rerun finds nothing to move and takes no backup *)
unit uTestLogMemberNumberMove;

{$I ..\..\src\tr4w.inc}

interface

uses
   uTR4WTestFramework;

type
   TLogMemberNumberMoveTests = class(TTestCase)
   private
      FDir: string;
      function TempLogName(const aLeaf: string): string;
      function BackupFolder: string;
   protected
      procedure Test_TheRuleReadsEachContestsOldForm;
      procedure Test_MarconisRuleIsTheContestsOwn;
      procedure Test_TheStoreAsksTheLogsContest;
      procedure Test_ACWTLogMovesOnceAfterABackup;
      procedure Test_AMarconiLogMovesMembersAndLeavesTheRest;
      procedure Test_AFOCLogMovesThePowerField;
      procedure Test_AFailedBackupChangesNothing;
      procedure Test_AnotherContestIsNotTouched;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   VC,
   uLogDatabase, uLogRepository, uLogBackup,
   uLogMemberNumberMove,
   uLogStore,              (* LogStoreOldMemberNumberHome *)
   uContestRegistry,       (* ContestHandleOf, FindContestById *)
   uContestMarconiClubQP,  (* MCD_QSO_PARTY_CONTEST_ID, IsMemberNumber *)
   uTestLatestContest,     (* MakeTestContestLog, ScrubTestLog *)
   uTestLogReceivedYear;   (* MakeRow, QueryText *)

const
   (* Each QSO row as member number / old place, in row order. Short values,
     so the concatenation stays far below sqlite3conn's 255-character cut. *)
   QTH_ROWS_SQL = 'SELECT group_concat(v, '','') FROM (SELECT ' +
                  'IFNULL(rcvd_member_no, ''N'') || ''/'' || IFNULL(rcvd_qth, ''N'') AS v ' +
                  'FROM qso ORDER BY id)';
   POWER_ROWS_SQL = 'SELECT group_concat(v, '','') FROM (SELECT ' +
                    'IFNULL(rcvd_member_no, ''N'') || ''/'' || IFNULL(rcvd_power, ''N'') AS v ' +
                    'FROM qso ORDER BY id)';
   (* Everything the move must NOT change, per row. *)
   UNTOUCHED_SQL = 'SELECT group_concat(v, '','') FROM (SELECT ' +
                   'IFNULL(server_dirty, ''N'') || IFNULL(sent_to_server, ''N'') || ''/'' || IFNULL(rcvd_age, ''N'') || ' +
                   '''/'' || IFNULL(serial_received, ''N'') AS v ' +
                   'FROM qso ORDER BY id)';
   MARK_SQL = 'SELECT count(key) FROM session_state WHERE key = ''' +
              MEMBER_NUMBER_MOVED_KEY + '''';

var
   (* The backup the tests hand the move: TLogFileBackup, by path -- the
     same staged, verified copy every backup here is. *)
   GBackupSource: string = '';
   GBackupTarget: string = '';
   GBackupCalls: integer = 0;
   GBackupRefuses: boolean = False;

function TestBackup(out aPath, aReport: string): boolean;
var
   backup: TLogFileBackup;
begin
   inc(GBackupCalls);
   aPath := GBackupTarget;
   if GBackupRefuses then
      begin
      aReport := 'refused by the test';
      Result := False;
      Exit;
      end;
   backup := TLogFileBackup.Create(GBackupSource);
   try
      Result := backup.Run(GBackupTarget, aReport);
   finally
      backup.Free;
   end;
end;

function TLogMemberNumberMoveTests.TempLogName(const aLeaf: string): string;
begin
   if FDir = '' then
      begin
      FDir := IncludeTrailingPathDelimiter(GetTempDir) +
              'tr4w_membermove_' + IntToStr(GetProcessID);
      ForceDirectories(FDir);
      end;
   Result := IncludeTrailingPathDelimiter(FDir) + aLeaf;
   ScrubTestLog(Result);
end;

function TLogMemberNumberMoveTests.BackupFolder: string;
begin
   Result := TempLogName('backup');
   ForceDirectories(Result);
end;

(* One QSO row: QTH, Power and the member number column as given (65535 is
  none, stored NULL). *)
procedure SaveRow(aRepo: TLogRepository; aSeed: integer; const aQth, aPower: string;
                  aMemberNo: word; aSerial: integer);
var
   rec: ContestExchange;
begin
   rec := MakeRow(aSeed, 255);
   rec.QTHString := ShortString(aQth);
   rec.Power := ShortString(aPower);
   rec.TenTenNum := aMemberNo;
   rec.NumberReceived := aSerial;
   aRepo.SaveQSO(rec);
end;

procedure TLogMemberNumberMoveTests.Test_TheRuleReadsEachContestsOldForm;
var
   n: word;
begin
   BeginTest('OldMemberNumberForm reads each contest''s old form');
   CheckEquals(Ord(omfNumber), Ord(OldMemberNumberForm(omhCWTQth, '1234', n)), 'CWT digits');
   CheckEquals(1234, n, 'its number');
   CheckEquals(Ord(omfNumber), Ord(OldMemberNumberForm(omhCWTQth, ' 0042 ', n)), 'blanks and a leading zero');
   CheckEquals(42, n, 'the zero dropped');
   CheckEquals(Ord(omfNumber), Ord(OldMemberNumberForm(omhCWTQth, '65534', n)), 'the largest');
   CheckEquals(65534, n, 'fits');
   CheckEquals(Ord(omfNotOldForm), Ord(OldMemberNumberForm(omhCWTQth, 'FL', n)), 'a state');
   CheckEquals(Ord(omfNotOldForm), Ord(OldMemberNumberForm(omhCWTQth, 'VE3', n)), 'a DX prefix');
   CheckEquals(Ord(omfNotOldForm), Ord(OldMemberNumberForm(omhCWTQth, '', n)), 'empty');
   CheckEquals(Ord(omfUnusable), Ord(OldMemberNumberForm(omhCWTQth, '0', n)), '0 is no member');
   CheckEquals(Ord(omfUnusable), Ord(OldMemberNumberForm(omhCWTQth, '65535', n)), 'the sentinel');
   CheckEquals(Ord(omfUnusable), Ord(OldMemberNumberForm(omhCWTQth, '70000', n)), 'past a Word');
   CheckEquals(Ord(omfUnusable), Ord(OldMemberNumberForm(omhCWTQth, '9999999999', n)), 'ten digits');
   CheckEquals(0, n, 'and no number');

   CheckEquals(Ord(omfNumber), Ord(OldMemberNumberForm(omhMarconiQth, 'MC123', n)), 'Marconi');
   CheckEquals(123, n, 'its digits');
   CheckEquals(Ord(omfNumber), Ord(OldMemberNumberForm(omhMarconiQth, ' mc060 ', n)), 'case and blanks');
   CheckEquals(60, n, 'leading zero dropped');
   CheckEquals(Ord(omfNotOldForm), Ord(OldMemberNumberForm(omhMarconiQth, '123', n)), 'digits alone are not Marconi''s');
   CheckEquals(Ord(omfNotOldForm), Ord(OldMemberNumberForm(omhMarconiQth, 'MC', n)), 'no digits');
   CheckEquals(Ord(omfNotOldForm), Ord(OldMemberNumberForm(omhMarconiQth, 'MC12A', n)), 'not all digits');
   CheckEquals(Ord(omfUnusable), Ord(OldMemberNumberForm(omhMarconiQth, 'MC0', n)), 'MC0');
   CheckEquals(Ord(omfUnusable), Ord(OldMemberNumberForm(omhMarconiQth, 'MC70000', n)), 'past a Word');

   CheckEquals(Ord(omfNumber), Ord(OldMemberNumberForm(omhFOCPower, '1999', n)), 'FOC power digits');
   CheckEquals(1999, n, 'its number');
   CheckEquals(Ord(omfNotOldForm), Ord(OldMemberNumberForm(omhFOCPower, 'KW', n)), 'a real power');
   CheckEquals(Ord(omfNotOldForm), Ord(OldMemberNumberForm(omhNone, '1234', n)), 'no contest, no form');
   CheckEquals('rcvd_qth', OldMemberNumberColumn(omhCWTQth), 'CWT''s column');
   CheckEquals('rcvd_qth', OldMemberNumberColumn(omhMarconiQth), 'Marconi''s column');
   CheckEquals('rcvd_power', OldMemberNumberColumn(omhFOCPower), 'FOC''s column');
   CheckEquals('', OldMemberNumberColumn(omhNone), 'none');
end;

(* THE LEAF RESTATES MARCONI'S PREDICATE (a domain unit cannot see the
  contest); this holds the two together. *)
procedure TLogMemberNumberMoveTests.Test_MarconisRuleIsTheContestsOwn;
const
   SAMPLES: array[0..11] of string = (
      'MC123', 'mc1', ' MC060 ', 'MC', 'M', '', 'MC12A', '123', 'MC 12',
      'MC0', 'MC70000', 'XMC1');
var
   i: integer;
   n: word;
begin
   BeginTest('Marconi''s old form is TContestMarconiClubQP.IsMemberNumber');
   for i := Low(SAMPLES) to High(SAMPLES) do
      begin
      CheckTrue(TContestMarconiClubQP.IsMemberNumber(SAMPLES[i]) =
                (OldMemberNumberForm(omhMarconiQth, SAMPLES[i], n) <> omfNotOldForm),
                'sample "' + SAMPLES[i] + '"');
      end;
end;

procedure TLogMemberNumberMoveTests.Test_TheStoreAsksTheLogsContest;
var
   marconi: TContestHandle;
begin
   BeginTest('LogStoreOldMemberNumberHome: the three contests, and no other');
   CheckEquals(Ord(omhCWTQth), Ord(LogStoreOldMemberNumberHome(ContestHandleOf(CWOPS))), 'CWT');
   CheckEquals(Ord(omhFOCPower), Ord(LogStoreOldMemberNumberHome(ContestHandleOf(FOCMARATHON))), 'FOC');
   CheckTrue(FindContestById(MCD_QSO_PARTY_CONTEST_ID, marconi), 'Marconi Day is registered');
   CheckEquals(Ord(omhMarconiQth), Ord(LogStoreOldMemberNumberHome(marconi)), 'Marconi Day');
   CheckEquals(Ord(omhNone), Ord(LogStoreOldMemberNumberHome(ContestHandleOf(EUROPEANHFC))), 'EUHFC');
   CheckEquals(Ord(omhNone), Ord(LogStoreOldMemberNumberHome(NoContest)), 'no contest');
end;

procedure TLogMemberNumberMoveTests.Test_ACWTLogMovesOnceAfterABackup;
var
   fn, before, untouched, why: string;
   db, backupDb: TLogDatabase;
   repo: TLogRepository;
   step: TOldMemberNumberMove;
begin
   BeginTest('a CWT log: the number moves once, after a sound backup');
   fn := TempLogName('cwt.db');
   MakeTestContestLog(fn, ContestHandleOf(CWOPS), '');
   GBackupSource := fn;
   GBackupTarget := IncludeTrailingPathDelimiter(BackupFolder) + 'cwt before correction.db';
   ScrubTestLog(GBackupTarget);
   GBackupCalls := 0;
   GBackupRefuses := False;
   db := TLogDatabase.Create;
   try
      db.Open(fn);
      repo := TLogRepository.Create(db);
      try
         SaveRow(repo, 1, '1234', '', 65535, -1);    (* moves *)
         SaveRow(repo, 2, 'FL', '', 65535, -1);      (* a state: left *)
         SaveRow(repo, 3, '70000', '', 65535, -1);   (* past a Word: left *)
         SaveRow(repo, 4, '65535', '', 65535, -1);   (* the sentinel: left *)
         SaveRow(repo, 5, '0042', '', 65535, -1);    (* moves as 42 *)
         SaveRow(repo, 6, '777', '', 99, -1);        (* holds a number: left *)
         SaveRow(repo, 7, '555', '', 0, -1);         (* 0 is none: moves *)
         repo.Commit;
      finally
         repo.Free;
      end;
      before := QueryText(db, QTH_ROWS_SQL);
      CheckEquals('N/1234,N/FL,N/70000,N/65535,N/0042,99/777,0/555', before, 'the old form');
      untouched := QueryText(db, UNTOUCHED_SQL);
      CheckTrue(untouched <> '', 'the untouched columns were read');

      step := TOldMemberNumberMove.Create(db, omhCWTQth);
      try
         CheckTrue(step.Run(@TestBackup), 'the step runs');
         CheckTrue(step.Wrote, 'and wrote');
         CheckEquals(3, step.Moved, 'three moved');
         CheckEquals(2, step.Unusable, '70000 and 65535 left and counted');
         CheckEquals(1, step.NotOldForm, 'the state left');
         CheckEquals(1, step.AlreadyHeld, 'the held number left');
         CheckEquals(0, step.Failed, 'none failed');
         CheckEquals(GBackupTarget, step.BackupPath, 'the backup named');
         CheckTrue(Pos('3 moved', step.Summary) > 0, 'the log line counts: ' + step.Summary);
      finally
         step.Free;
      end;
      db.Transaction.Commit;
      CheckEquals(1, GBackupCalls, 'one backup');
      CheckEquals('1234/N,N/FL,N/70000,N/65535,42/N,99/777,555/N',
                  QueryText(db, QTH_ROWS_SQL), 'moved, and nothing else');
      CheckEquals(untouched, QueryText(db, UNTOUCHED_SQL),
                  'server flags, age and serial unchanged');
      CheckEquals('1', QueryText(db, MARK_SQL), 'the mark');

      (* ONCE. *)
      step := TOldMemberNumberMove.Create(db, omhCWTQth);
      try
         CheckTrue(step.Run(@TestBackup), 'a second run');
         CheckTrue(step.AlreadyDone, 'is already done');
         CheckFalse(step.Wrote, 'and writes nothing');
      finally
         step.Free;
      end;
      CheckEquals(1, GBackupCalls, 'no second backup');

      (* AND IDEMPOTENT WITHOUT THE MARK: nothing matches any more. *)
      db.Connection.ExecuteDirect(AnsiString('DELETE FROM session_state WHERE key = ''' +
                                             MEMBER_NUMBER_MOVED_KEY + ''''));
      db.Transaction.Commit;
      step := TOldMemberNumberMove.Create(db, omhCWTQth);
      try
         CheckTrue(step.Run(@TestBackup), 'a rerun with no mark');
         CheckEquals(0, step.Moved, 'moves nothing');
         CheckEquals('', step.BackupPath, 'takes no backup');
      finally
         step.Free;
      end;
      db.Transaction.Commit;
      CheckEquals(1, GBackupCalls, 'still one backup');
      CheckEquals('1234/N,N/FL,N/70000,N/65535,42/N,99/777,555/N',
                  QueryText(db, QTH_ROWS_SQL), 'unchanged by the rerun');
   finally
      db.Free;
   end;

   (* THE BACKUP is a sound log holding the rows as they were. *)
   CheckTrue(FileExists(GBackupTarget), 'the backup exists');
   CheckTrue(StagedBackupIsSound(GBackupTarget, why), 'the backup is sound: ' + why);
   backupDb := TLogDatabase.Create;
   try
      backupDb.OpenReadOnly(GBackupTarget);
      CheckEquals(before, QueryText(backupDb, QTH_ROWS_SQL), 'the backup holds the old form');
      CheckEquals('0', QueryText(backupDb, MARK_SQL), 'and no mark');
   finally
      backupDb.Free;
   end;
   ScrubTestLog(GBackupTarget);
   ScrubTestLog(fn);
end;

procedure TLogMemberNumberMoveTests.Test_AMarconiLogMovesMembersAndLeavesTheRest;
var
   fn: string;
   db: TLogDatabase;
   repo: TLogRepository;
   step: TOldMemberNumberMove;
   marconi: TContestHandle;
begin
   BeginTest('a Marconi Day log: MC numbers move, a non-member''s serial stays');
   CheckTrue(FindContestById(MCD_QSO_PARTY_CONTEST_ID, marconi), 'Marconi Day is registered');
   fn := TempLogName('marconi.db');
   MakeTestContestLog(fn, marconi, '');
   GBackupSource := fn;
   GBackupTarget := IncludeTrailingPathDelimiter(BackupFolder) + 'marconi before correction.db';
   ScrubTestLog(GBackupTarget);
   GBackupCalls := 0;
   GBackupRefuses := False;
   db := TLogDatabase.Create;
   try
      db.Open(fn);
      repo := TLogRepository.Create(db);
      try
         SaveRow(repo, 1, 'MC123', '', 65535, -1);    (* moves *)
         SaveRow(repo, 2, 'mc060', '', 65535, -1);    (* moves as 60 *)
         SaveRow(repo, 3, '', '', 65535, 15);         (* a non-member: serial 15, no QTH *)
         SaveRow(repo, 4, 'MC0', '', 65535, -1);      (* unusable: left *)
         SaveRow(repo, 5, 'MC70000', '', 65535, -1);  (* unusable: left *)
         SaveRow(repo, 6, '42', '', 65535, -1);       (* not Marconi's form: left *)
         repo.Commit;
      finally
         repo.Free;
      end;
      step := TOldMemberNumberMove.Create(db, omhMarconiQth);
      try
         CheckTrue(step.Run(@TestBackup), 'the step runs');
         CheckEquals(2, step.Moved, 'two moved');
         CheckEquals(2, step.Unusable, 'MC0 and MC70000 left and counted');
         CheckEquals(1, step.NotOldForm, 'the bare digits left');
      finally
         step.Free;
      end;
      db.Transaction.Commit;
      CheckEquals('123/N,60/N,N/N,N/MC0,N/MC70000,N/42',
                  QueryText(db, QTH_ROWS_SQL), 'moved, and nothing else');
      CheckEquals('15', QueryText(db, 'SELECT serial_received FROM qso WHERE id = 3'),
                  'the non-member''s serial');
   finally
      db.Free;
   end;
   CheckEquals(1, GBackupCalls, 'one backup');
   ScrubTestLog(GBackupTarget);
   ScrubTestLog(fn);
end;

procedure TLogMemberNumberMoveTests.Test_AFOCLogMovesThePowerField;
var
   fn: string;
   db: TLogDatabase;
   repo: TLogRepository;
   step: TOldMemberNumberMove;
begin
   BeginTest('an FOC Marathon log: the number in Power moves');
   fn := TempLogName('foc.db');
   MakeTestContestLog(fn, ContestHandleOf(FOCMARATHON), '');
   GBackupSource := fn;
   GBackupTarget := IncludeTrailingPathDelimiter(BackupFolder) + 'foc before correction.db';
   ScrubTestLog(GBackupTarget);
   GBackupCalls := 0;
   GBackupRefuses := False;
   db := TLogDatabase.Create;
   try
      db.Open(fn);
      repo := TLogRepository.Create(db);
      try
         SaveRow(repo, 1, 'FL', '1999', 65535, -1);   (* moves; the QTH is not FOC's *)
         SaveRow(repo, 2, '', 'KW', 65535, -1);       (* not a number: left *)
         SaveRow(repo, 3, '', '', 65535, -1);         (* none *)
         repo.Commit;
      finally
         repo.Free;
      end;
      step := TOldMemberNumberMove.Create(db, omhFOCPower);
      try
         CheckTrue(step.Run(@TestBackup), 'the step runs');
         CheckEquals(1, step.Moved, 'one moved');
         CheckEquals(1, step.NotOldForm, 'KW left');
      finally
         step.Free;
      end;
      db.Transaction.Commit;
      CheckEquals('1999/N,N/KW,N/N', QueryText(db, POWER_ROWS_SQL), 'Power moved');
      CheckEquals('1999/FL,N/N,N/N', QueryText(db, QTH_ROWS_SQL), 'the QTH not touched');
   finally
      db.Free;
   end;
   ScrubTestLog(GBackupTarget);
   ScrubTestLog(fn);
end;

procedure TLogMemberNumberMoveTests.Test_AFailedBackupChangesNothing;
var
   fn: string;
   db: TLogDatabase;
   repo: TLogRepository;
   step: TOldMemberNumberMove;
begin
   BeginTest('no backup, no change, no mark');
   fn := TempLogName('refused.db');
   MakeTestContestLog(fn, ContestHandleOf(CWOPS), '');
   GBackupSource := fn;
   GBackupTarget := IncludeTrailingPathDelimiter(BackupFolder) + 'refused.db';
   GBackupCalls := 0;
   GBackupRefuses := True;
   db := TLogDatabase.Create;
   try
      db.Open(fn);
      repo := TLogRepository.Create(db);
      try
         SaveRow(repo, 1, '1234', '', 65535, -1);
         repo.Commit;
      finally
         repo.Free;
      end;
      step := TOldMemberNumberMove.Create(db, omhCWTQth);
      try
         CheckFalse(step.Run(@TestBackup), 'refused');
         CheckFalse(step.Wrote, 'nothing written');
         CheckEquals('refused by the test', step.Report, 'the backup''s reason');
         CheckEquals(0, step.Moved, 'nothing moved');
      finally
         step.Free;
      end;
      db.Rollback;
      CheckEquals(1, GBackupCalls, 'the backup was asked');
      CheckEquals('N/1234', QueryText(db, QTH_ROWS_SQL), 'the row as it was');
      CheckEquals('0', QueryText(db, MARK_SQL), 'no mark: the next open tries again');
   finally
      db.Free;
   end;
   GBackupRefuses := False;
   ScrubTestLog(fn);
end;

procedure TLogMemberNumberMoveTests.Test_AnotherContestIsNotTouched;
var
   fn: string;
   db: TLogDatabase;
   repo: TLogRepository;
   step: TOldMemberNumberMove;
begin
   BeginTest('any other contest: nothing read, nothing written');
   fn := TempLogName('other.db');
   MakeTestContestLog(fn, ContestHandleOf(EUROPEANHFC), '');
   GBackupCalls := 0;
   db := TLogDatabase.Create;
   try
      db.Open(fn);
      repo := TLogRepository.Create(db);
      try
         SaveRow(repo, 1, '1234', '1999', 65535, -1);
         repo.Commit;
      finally
         repo.Free;
      end;
      step := TOldMemberNumberMove.Create(db, omhNone);
      try
         CheckTrue(step.Run(@TestBackup), 'nothing to do');
         CheckFalse(step.Wrote, 'nothing written');
      finally
         step.Free;
      end;
      CheckEquals(0, GBackupCalls, 'no backup');
      CheckEquals('N/1234', QueryText(db, QTH_ROWS_SQL), 'the QTH as it was');
      CheckEquals('N/1999', QueryText(db, POWER_ROWS_SQL), 'the Power as it was');
      CheckEquals('0', QueryText(db, MARK_SQL), 'no mark');
   finally
      db.Free;
   end;
   ScrubTestLog(fn);
end;

procedure TLogMemberNumberMoveTests.RunAllTests;
begin
   Test_TheRuleReadsEachContestsOldForm;
   Test_MarconisRuleIsTheContestsOwn;
   Test_TheStoreAsksTheLogsContest;
   Test_ACWTLogMovesOnceAfterABackup;
   Test_AMarconiLogMovesMembersAndLeavesTheRest;
   Test_AFOCLogMovesThePowerField;
   Test_AFailedBackupChangesNothing;
   Test_AnotherContestIsNotTouched;
end;

end.
