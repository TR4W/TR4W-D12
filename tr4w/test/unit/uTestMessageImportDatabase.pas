unit uTestMessageImportDatabase;
{$I ..\..\src\tr4w.inc}

(* PROGRAM MESSAGES FROM A PRIOR CONTEST LOG -- issue #461, part 1 (the data
  layer; no dialog yet).

  Over real logs made through TLogDatabase and TLogRepository, closed, then
  read by uMessageImport.ReadMessageImportDatabase:
    - only rows the operator edited (edited = 1) are taken;
    - the CQ and EX banks, CW, PHONE and DIGITAL rows all arrive, and a log
      with no DIGITAL row gives no Digital memory;
    - the other messages are the log's statement rows, and a default in a
      log written before the statements-only mark is not one;
    - every stored byte arrives as it was;
    - too long, a character TR4W never wrote, an unknown key: a skipped item,
      never a cut and never a stop;
    - a foreign, damaged, newer, older or table-less file is refused whole,
      and the file is not changed and nothing is left beside it.
  And ListPriorMessageLogs: same contest and call first, newest first, the
  current log and anything that is not a TR4W log left out.

  Nothing here applies a plan: the apply path is ApplyMessageImport, which a
  .cfg plan uses too and uTestOperatorCQMemory pins. *)

interface

uses
   SysUtils, Classes, Contnrs, DateUtils,
   uTR4WTestFramework;

type
   TMessageImportDatabaseTests = class(TTestCase)
   private
      FDir: string;
      function TempName(const aLeaf: string): string;
      (* A real, closed CQ WPX CW log declared by NY4I. *)
      procedure MakeLog(const aFileName: string);
      procedure Exec(const aFileName, aSQL: string);
      function FileMD5(const aFileName: string): string;
   protected
      procedure Test_OnlyTheOperatorsEditsAreTaken;
      procedure Test_EveryBankAndModeArrives;
      procedure Test_ALogWithNoDigitalRowGivesNoDigitalMemory;
      procedure Test_TheStoredBytesArriveAsTheyWere;
      procedure Test_TheOtherMessagesAreTheStatementRows;
      procedure Test_AnUnmarkedLogsDefaultIsNotAStatement;
      procedure Test_TooLongAndForeignTextAreSkippedNotCut;
      procedure Test_AForeignDatabaseIsRefused;
      procedure Test_ADamagedFileIsRefusedWithoutRaising;
      procedure Test_ATextFileAndAMissingFileAreRefused;
      procedure Test_ANewerLogIsRefused;
      procedure Test_AnOlderLogIsRefused;
      procedure Test_ALogWithoutAMessageTableIsRefused;
      procedure Test_AnOlderLogWithEditsIsRead;
      procedure Test_TheReadChangesNothingAndLeavesNothing;
      procedure Test_ThePriorLogOrder;
      procedure Test_ThePriorLogsOfAFolder;
      procedure Test_ThePriorLogCells;
      procedure Test_EveryBankAndModeHasItsOwnGroup;
      procedure Test_ASkippedRowIsARowNotALine;
   public
      destructor Destroy; override;
      procedure RunAllTests; override;
   end;

implementation

uses
   md5,
   VC,
   Tree,                 (* F1..AltF12 -- the function-key codes *)
   LogCW,
   uEditMessageForm,     (* MESSAGE_EDIT_MAX_BYTES -- the editor's limit *)
   uSettingsModel,
   uContestRegistry,
   uLogSchema,
   uLogDatabase,
   uLogRepository,
   uLogContestStatements,
   uMessageImport,
   uAppStrings,          (* SImportGroup*, SImportPreviewIntro* -- the words pinned *)
   uTestLatestContest;   (* MakeTestContestLog, ScrubTestLog, WriteDamagedTestLog,
                            AddTestQSOAt, DowngradeTestLog -- one way to make a test log *)

destructor TMessageImportDatabaseTests.Destroy;
begin
   if (FDir <> '') and DirectoryExists(FDir) then
      begin
      (* Best effort: a file still open elsewhere leaves the folder. *)
      RemoveDir(FDir);
      end;
   inherited Destroy;
end;

function TMessageImportDatabaseTests.TempName(const aLeaf: string): string;
begin
   if FDir = '' then
      begin
      FDir := IncludeTrailingPathDelimiter(GetTempDir) +
              'tr4w_msgimportdb_' + IntToStr(GetProcessID);
      ForceDirectories(FDir);
      end;
   Result := IncludeTrailingPathDelimiter(FDir) + aLeaf;
end;

procedure TMessageImportDatabaseTests.MakeLog(const aFileName: string);
begin
   MakeTestContestLog(aFileName, ContestHandleOf(CQWPXCW), 'NY4I');
end;

procedure TMessageImportDatabaseTests.Exec(const aFileName, aSQL: string);
var
   db: TLogDatabase;
begin
   db := TLogDatabase.Create;
   try
      db.Open(aFileName);
      db.Connection.ExecuteDirect(AnsiString(aSQL));
      db.Transaction.Commit;
   finally
      db.Free;
   end;
end;

function TMessageImportDatabaseTests.FileMD5(const aFileName: string): string;
begin
   Result := MD5Print(MD5File(AnsiString(aFileName)));
end;

(* The rows a test log is given, written through the repository's own
  SaveMessage (so their bytes are stored as TR4W stores them), plus the
  other-message rows and, when aMark, the statements-only mark. *)
procedure WriteRows(const aFileName: string; aMessages: array of AnsiString;
                    aConfig: array of AnsiString; aMark: boolean);
var
   db: TLogDatabase;
   repo: TLogRepository;
   i: integer;
begin
   db := TLogDatabase.Create;
   try
      db.Open(aFileName);
      repo := TLogRepository.Create(db);
      try
         (* aMessages: kind, mode, key_id, text, caption, edited ('1'/'0'). *)
         i := 0;
         while i + 5 <= High(aMessages) do
            begin
            repo.SaveMessage(aMessages[i], aMessages[i + 1], aMessages[i + 2],
                             aMessages[i + 3], aMessages[i + 4],
                             aMessages[i + 5] = '1');
            Inc(i, 6);
            end;
         (* aConfig: command, value -- source 'contest', as a statement is. *)
         i := 0;
         while i + 1 <= High(aConfig) do
            begin
            repo.SaveConfigValue(aConfig[i], aConfig[i + 1], 'contest');
            Inc(i, 2);
            end;
         if aMark then
            begin
            repo.SaveSessionValue(AnsiString(STATEMENTS_ONLY_KEY), '1');
            end;
         repo.Commit;
      finally
         repo.Free;
      end;
   finally
      db.Free;
   end;
end;

function FindPlanMemory(aPlan: TMessageImportPlan; aCQBank: boolean;
                        aMode: ModeType; aKey: AnsiChar): TImportedMemory;
var
   i: integer;
   m: TImportedMemory;
begin
   Result := nil;
   for i := 0 to aPlan.MemoryCount - 1 do
      begin
      m := aPlan.Memory(i);
      if (m.CQBank = aCQBank) and (m.Mode = aMode) and (m.Key = aKey) then
         begin
         Result := m;
         end;
      end;
end;

(* ------------------------------------------------------------- the rows *)

procedure TMessageImportDatabaseTests.Test_OnlyTheOperatorsEditsAreTaken;
var
   fn: string;
   plan: TMessageImportPlan;
   why: string;
begin
   BeginTest('Test_OnlyTheOperatorsEditsAreTaken');
   fn := TempName('edited.db');
   MakeLog(fn);
   WriteRows(fn, ['CQ', 'CW', 'F1', 'CQ NY4I TEST', '', '1',
                  'CQ', 'CW', 'F2', 'THE CONTEST DEFAULT', '', '0',
                  'EX', 'CW', 'F3', 'DEFAULT TOO', '', '0'], [], True);
   plan := nil;
   try
      CheckTrue(ReadMessageImportDatabase(fn, plan, why), 'the log is read: ' + why);
      if plan = nil then
         begin
         Exit;
         end;
      CheckEquals(1, plan.MemoryCount, 'one memory: the one the operator edited');
      CheckTrue(FindPlanMemory(plan, True, CW, F1) <> nil, 'CQ CW F1');
      CheckTrue(FindPlanMemory(plan, True, CW, F2) = nil, 'not the default CQ F2');
      CheckTrue(FindPlanMemory(plan, False, CW, F3) = nil, 'not the default EX F3');
      CheckEquals(0, plan.SkippedCount, 'nothing skipped');
   finally
      plan.Free;
      ScrubTestLog(fn);
   end;
end;

procedure TMessageImportDatabaseTests.Test_EveryBankAndModeArrives;
var
   fn: string;
   plan: TMessageImportPlan;
   why: string;
   m: TImportedMemory;
begin
   BeginTest('Test_EveryBankAndModeArrives');
   fn := TempName('banks.db');
   MakeLog(fn);
   WriteRows(fn, ['CQ', 'CW',      'F1',       'CQ CW',  'CQ',   '1',
                  'EX', 'CW',      'ControlF2', 'EX CW',  '',     '1',
                  'CQ', 'PHONE',   'AltF3',    'CQ.WAV', 'CQV',  '1',
                  'EX', 'PHONE',   'F4',       'EX.WAV', '',     '1',
                  'CQ', 'DIGITAL', 'F5',       'CQ DIG', 'CQD',  '1',
                  'EX', 'DIGITAL', 'F6',       'EX DIG', '',     '1'], [], True);
   plan := nil;
   try
      CheckTrue(ReadMessageImportDatabase(fn, plan, why), 'the log is read: ' + why);
      if plan = nil then
         begin
         Exit;
         end;
      CheckEquals(6, plan.MemoryCount, 'six memories, one per row');
      CheckEquals(0, plan.SkippedCount, 'nothing skipped');

      m := FindPlanMemory(plan, True, CW, F1);
      CheckTrue((m <> nil) and m.HasText and (m.Text = 'CQ CW'), 'CQ CW F1 text');
      CheckTrue((m <> nil) and m.HasCaption and (m.Caption = 'CQ'), 'and its caption');
      m := FindPlanMemory(plan, False, CW, ControlF2);
      CheckTrue((m <> nil) and (m.Text = 'EX CW'), 'EX CW Ctrl-F2');
      CheckTrue((m <> nil) and (not m.HasCaption), 'a blank stored caption is not imported');
      m := FindPlanMemory(plan, True, Phone, AltF3);
      CheckTrue((m <> nil) and (m.Text = 'CQ.WAV') and (m.Caption = 'CQV'), 'CQ PHONE Alt-F3');
      CheckTrue(FindPlanMemory(plan, False, Phone, F4) <> nil, 'EX PHONE F4');
      m := FindPlanMemory(plan, True, Digital, F5);
      CheckTrue((m <> nil) and (m.Text = 'CQ DIG') and (m.Caption = 'CQD'), 'CQ DIGITAL F5');
      CheckTrue(FindPlanMemory(plan, False, Digital, F6) <> nil, 'EX DIGITAL F6');
      CheckTrue((m <> nil) and (m.Name = AnsiString(MessageMemoryCommand(True, Digital, F5))),
                'named as the apply path names it');
   finally
      plan.Free;
      ScrubTestLog(fn);
   end;
end;

procedure TMessageImportDatabaseTests.Test_ALogWithNoDigitalRowGivesNoDigitalMemory;
var
   fn: string;
   plan: TMessageImportPlan;
   why: string;
   i: integer;
   digitalCount: integer;
begin
   BeginTest('Test_ALogWithNoDigitalRowGivesNoDigitalMemory');
   fn := TempName('nodigital.db');
   MakeLog(fn);
   WriteRows(fn, ['CQ', 'CW', 'F1', 'CQ CW', '', '1',
                  'EX', 'PHONE', 'F2', 'EX.WAV', '', '1'], [], True);
   plan := nil;
   try
      CheckTrue(ReadMessageImportDatabase(fn, plan, why), 'the log is read: ' + why);
      if plan = nil then
         begin
         Exit;
         end;
      digitalCount := 0;
      for i := 0 to plan.MemoryCount - 1 do
         begin
         if plan.Memory(i).Mode = Digital then
            begin
            Inc(digitalCount);
            end;
         end;
      CheckEquals(2, plan.MemoryCount, 'the CW and PHONE rows');
      CheckEquals(0, digitalCount, 'and no Digital memory -- none was stated');
   finally
      plan.Free;
      ScrubTestLog(fn);
   end;
end;

procedure TMessageImportDatabaseTests.Test_TheStoredBytesArriveAsTheyWere;
var
   fn: string;
   plan: TMessageImportPlan;
   why: string;
   m: TImportedMemory;
   bytes: AnsiString;
   before: AnsiString;
   beforeCaption: AnsiString;
begin
   BeginTest('Test_TheStoredBytesArriveAsTheyWere');
   (* A control byte and a prosign byte (#132), as a keyer memory holds them. *)
   bytes := AnsiString('CQ ') + AnsiChar(3) + AnsiString(' TEST ') + AnsiChar(132) + AnsiString(' K');
   fn := TempName('bytes.db');
   MakeLog(fn);
   WriteRows(fn, ['CQ', 'CW', 'AltF12', bytes, '', '1'], [], True);

   (* THE SAME MEMORY NOW, so the plan must call it "same" -- which it can only
     do if the bytes arrived unchanged. *)
   before := GetCQMemoryString(CW, AltF12);
   beforeCaption := GetCQCaptionMemoryString(CW, AltF12);
   plan := nil;
   try
      SetCQMemoryString(CW, AltF12, bytes);
      CheckTrue(ReadMessageImportDatabase(fn, plan, why), 'the log is read: ' + why);
      if plan = nil then
         begin
         Exit;
         end;
      m := FindPlanMemory(plan, True, CW, AltF12);
      CheckTrue(m <> nil, 'the memory is in the plan');
      if m = nil then
         begin
         Exit;
         end;
      CheckTrue(m.Text = bytes, 'every byte as stored');
      CheckEquals(Length(bytes), Length(m.Text), 'and no more');
      CheckTrue(m.Status = isSame, 'the same bytes as the memory holds now read as same');
   finally
      SetCQMemoryString(CW, AltF12, before);
      SetCQCaptionMemoryString(CW, AltF12, beforeCaption);
      plan.Free;
      ScrubTestLog(fn);
   end;
end;

(* ------------------------------------------------------ the other messages *)

procedure TMessageImportDatabaseTests.Test_TheOtherMessagesAreTheStatementRows;
var
   fn: string;
   plan: TMessageImportPlan;
   why: string;
   i: integer;
   qsl: TImportedOtherMessage;
   rpt: TImportedOtherMessage;
   o: TImportedOtherMessage;
begin
   BeginTest('Test_TheOtherMessagesAreTheStatementRows');
   fn := TempName('others.db');
   MakeLog(fn);
   WriteRows(fn, [], ['QSL CW MESSAGE', 'TU NY4I',
                      'REPEAT S&P CW EXCHANGE', '5NN 5NN',
                      'CW TONE', '700'], True);
   plan := nil;
   try
      CheckTrue(ReadMessageImportDatabase(fn, plan, why), 'the log is read: ' + why);
      if plan = nil then
         begin
         Exit;
         end;
      CheckEquals(0, plan.MemoryCount, 'no memory rows');
      CheckEquals(2, plan.OtherCount, 'the two message rows, not CW TONE');
      qsl := nil;
      rpt := nil;
      for i := 0 to plan.OtherCount - 1 do
         begin
         o := plan.Other(i);
         if o.Path = OtherMessagePath('QSL CW MESSAGE') then
            begin
            qsl := o;
            end;
         if o.Path = OtherMessagePath('REPEAT S&P CW EXCHANGE') then
            begin
            rpt := o;
            end;
         end;
      CheckTrue((qsl <> nil) and (qsl.Value = 'TU NY4I'), 'QSL CW MESSAGE');
      CheckTrue((rpt <> nil) and (rpt.Value = '5NN 5NN'), 'REPEAT S&P CW EXCHANGE');
      CheckTrue((qsl <> nil) and (qsl.Name = 'QSL CW MESSAGE'), 'named as the apply path takes it');
   finally
      plan.Free;
      ScrubTestLog(fn);
   end;
end;

procedure TMessageImportDatabaseTests.Test_AnUnmarkedLogsDefaultIsNotAStatement;
var
   fn: string;
   plan: TMessageImportPlan;
   why: string;
   defaults: TR4WSettings;
   defaultQsl: string;
begin
   BeginTest('Test_AnUnmarkedLogsDefaultIsNotAStatement');
   defaults := TR4WSettings.Create;
   try
      defaultQsl := defaults.Messages.QslCw;
   finally
      defaults.Free;
   end;
   fn := TempName('unmarked.db');
   MakeLog(fn);
   (* NO MARK: a log written before the statements-only rule, whose config
     rows held every value. The default is not something the operator said. *)
   WriteRows(fn, [], ['QSL CW MESSAGE', AnsiString(defaultQsl),
                      'REPEAT S&P CW EXCHANGE', '5NN 5NN'], False);
   plan := nil;
   try
      CheckTrue(ReadMessageImportDatabase(fn, plan, why), 'the log is read: ' + why);
      if plan = nil then
         begin
         Exit;
         end;
      CheckEquals(1, plan.OtherCount, 'only the value that differs from the default');
      if plan.OtherCount = 1 then
         begin
         CheckEquals('5NN 5NN', string(plan.Other(0).Value), 'the REPEAT S&P row');
         end;
   finally
      plan.Free;
      ScrubTestLog(fn);
   end;
end;

(* ---------------------------------------------- what is skipped, not cut *)

procedure TMessageImportDatabaseTests.Test_TooLongAndForeignTextAreSkippedNotCut;
var
   fn: string;
   plan: TMessageImportPlan;
   why: string;
   long: AnsiString;
   i: integer;
   sawLong: boolean;
begin
   BeginTest('Test_TooLongAndForeignTextAreSkippedNotCut');
   long := AnsiString(StringOfChar('A', MESSAGE_EDIT_MAX_BYTES + 1));
   fn := TempName('oversize.db');
   MakeLog(fn);
   WriteRows(fn, ['CQ', 'CW', 'F1', long, '', '1',
                  'CQ', 'CW', 'F2', 'FINE', AnsiString(StringOfChar('C', MESSAGE_EDIT_MAX_BYTES + 5)), '1',
                  'CQ', 'CW', 'F7', 'KEPT', '', '1',
                  'CQ', 'RTTY', 'F8', 'NO SUCH ROW', '', '1',
                  'ZZ', 'CW', 'F9', 'NO SUCH BANK', '', '1',
                  'CQ', 'CW', 'F99', 'NO SUCH KEY', '', '1'],
             ['QSL CW MESSAGE', AnsiString(StringOfChar('Q', MESSAGE_EDIT_MAX_BYTES + 1))], True);
   (* TEXT TR4W NEVER WRITES: a Cyrillic letter (above U+00FF) in a memory,
     and an accented letter in an other message -- put in by SQL, as another
     program or a damaged file would. *)
   Exec(fn, 'INSERT INTO message (kind, mode, key_id, text, caption, edited) ' +
            'VALUES (''EX'', ''CW'', ''F10'', ''TU ' + UTF8Decode(#$D0#$96) + ''', '''', 1)');
   Exec(fn, 'INSERT INTO config (command, value, source) ' +
            'VALUES (''QUICK QSL CW MESSAGE'', ''' + UTF8Decode(#$C3#$A9) + ''', ''contest'')');
   plan := nil;
   try
      CheckTrue(ReadMessageImportDatabase(fn, plan, why), 'the log is read: ' + why);
      if plan = nil then
         begin
         Exit;
         end;
      CheckEquals(1, plan.MemoryCount, 'only F7 is importable');
      CheckTrue(FindPlanMemory(plan, True, CW, F7) <> nil, 'CQ CW F7');
      CheckTrue(FindPlanMemory(plan, True, CW, F1) = nil, 'the long text is not cut into a memory');
      CheckTrue(FindPlanMemory(plan, True, CW, F2) = nil, 'nor the row with a long caption');
      CheckEquals(0, plan.OtherCount, 'neither other message');
      CheckEquals(8, plan.SkippedCount,
                  'every refused row is reported: 2 long, 3 unknown, 1 foreign, 2 others');
      sawLong := False;
      for i := 0 to plan.SkippedCount - 1 do
         begin
         if Pos(IntToStr(MESSAGE_EDIT_MAX_BYTES + 1) + ' bytes', string(plan.Skipped[i])) > 0 then
            begin
            sawLong := True;
            end;
         end;
      CheckTrue(sawLong, 'a skip says how long');
   finally
      plan.Free;
      ScrubTestLog(fn);
   end;
end;

(* --------------------------------------------------- refused whole files *)

procedure TMessageImportDatabaseTests.Test_AForeignDatabaseIsRefused;
var
   fn: string;
   plan: TMessageImportPlan;
   why: string;
begin
   BeginTest('Test_AForeignDatabaseIsRefused');
   fn := TempName('foreign.db');
   MakeLog(fn);
   Exec(fn, 'PRAGMA application_id = 12345');
   plan := nil;
   try
      CheckFalse(ReadMessageImportDatabase(fn, plan, why), 'a database that is not ours is refused');
      CheckTrue(plan = nil, 'with no plan');
      CheckTrue(Pos('not a TR4W log', why) > 0, 'and says so: ' + why);
   finally
      plan.Free;
      ScrubTestLog(fn);
   end;
end;

procedure TMessageImportDatabaseTests.Test_ADamagedFileIsRefusedWithoutRaising;
var
   fn: string;
   plan: TMessageImportPlan;
   why: string;
begin
   BeginTest('Test_ADamagedFileIsRefusedWithoutRaising');
   fn := TempName('damaged.db');
   WriteDamagedTestLog(fn);
   plan := nil;
   try
      try
         CheckFalse(ReadMessageImportDatabase(fn, plan, why), 'a damaged file is refused');
         CheckTrue(plan = nil, 'with no plan');
         CheckTrue(why <> '', 'and a reason: ' + why);
      except
         on E: Exception do
            begin
            CheckTrue(False, 'raised ' + E.ClassName + ': ' + E.Message);
            end;
      end;
   finally
      plan.Free;
      ScrubTestLog(fn);
   end;
end;

procedure TMessageImportDatabaseTests.Test_ATextFileAndAMissingFileAreRefused;
var
   fn: string;
   plan: TMessageImportPlan;
   why: string;
   f: TStringList;
begin
   BeginTest('Test_ATextFileAndAMissingFileAreRefused');
   fn := TempName('old.cfg');
   f := TStringList.Create;
   try
      f.Add('MY CALL = NY4I');
      f.Add('CQ CW MEMORY F1 = CQ TEST');
      f.SaveToFile(fn);
   finally
      f.Free;
   end;
   plan := nil;
   try
      CheckFalse(ReadMessageImportDatabase(fn, plan, why), 'a .cfg is not a log');
      CheckTrue(plan = nil, 'no plan');
      CheckFalse(ReadMessageImportDatabase(TempName('absent.db'), plan, why), 'nor is a missing file');
      CheckTrue(plan = nil, 'no plan');
   finally
      plan.Free;
      SysUtils.DeleteFile(fn);
   end;
end;

procedure TMessageImportDatabaseTests.Test_ANewerLogIsRefused;
var
   fn: string;
   plan: TMessageImportPlan;
   why: string;
begin
   BeginTest('Test_ANewerLogIsRefused');
   fn := TempName('newer.db');
   MakeLog(fn);
   WriteRows(fn, ['CQ', 'CW', 'F1', 'CQ', '', '1'], [], True);
   Exec(fn, 'PRAGMA user_version = ' + IntToStr(LOG_SCHEMA_VERSION + 1));
   plan := nil;
   try
      CheckFalse(ReadMessageImportDatabase(fn, plan, why), 'a log from a newer build is refused');
      CheckTrue(plan = nil, 'with no plan');
      CheckTrue(why <> '', 'and a reason: ' + why);
   finally
      plan.Free;
      ScrubTestLog(fn);
   end;
end;

procedure TMessageImportDatabaseTests.Test_AnOlderLogIsRefused;
var
   fn: string;
   plan: TMessageImportPlan;
   why: string;
begin
   BeginTest('Test_AnOlderLogIsRefused');
   fn := TempName('schema3.db');
   MakeLog(fn);
   DowngradeTestLog(fn, 3, Low(LOG_V3_QSO_COLUMNS));
   plan := nil;
   try
      CheckFalse(ReadMessageImportDatabase(fn, plan, why),
                 'a schema-3 log does not say which memories were edited');
      CheckTrue(plan = nil, 'with no plan');
      CheckTrue(Pos('schema 3', why) > 0, 'and says which schema: ' + why);
   finally
      plan.Free;
      ScrubTestLog(fn);
   end;
end;

(* AN OLDER LOG THAT RECORDS EDITS IS READ, AND IS NOT UPGRADED: the import
  is read-only, so a log from schema 4 up gives its messages as it stands. *)
procedure TMessageImportDatabaseTests.Test_AnOlderLogWithEditsIsRead;
var
   fn: string;
   plan: TMessageImportPlan;
   why: string;
   db: TLogDatabase;
   versionAfter: integer;
begin
   BeginTest('Test_AnOlderLogWithEditsIsRead');
   fn := TempName('schema9.db');
   MakeLog(fn);
   WriteRows(fn, ['CQ', 'CW', 'F1', 'CQ OLD LOG', '', '1'], ['QSL CW MESSAGE', 'TU OLD'], True);
   DowngradeTestLog(fn, 9, Low(LOG_V3_QSO_COLUMNS));
   plan := nil;
   try
      CheckTrue(ReadMessageImportDatabase(fn, plan, why), 'a schema-9 log is read: ' + why);
      if plan <> nil then
         begin
         CheckEquals(1, plan.MemoryCount, 'its edited memory');
         CheckTrue(FindPlanMemory(plan, True, CW, F1) <> nil, 'CQ CW F1');
         CheckEquals(1, plan.OtherCount, 'and its other message');
         end;
      db := TLogDatabase.Create;
      try
         db.OpenReadOnly(fn);
         versionAfter := db.SchemaVersion;
      finally
         db.Free;
      end;
      CheckEquals(9, versionAfter, 'and it is still schema 9: nothing migrated it');
   finally
      plan.Free;
      ScrubTestLog(fn);
   end;
end;

procedure TMessageImportDatabaseTests.Test_ALogWithoutAMessageTableIsRefused;
var
   fn: string;
   plan: TMessageImportPlan;
   why: string;
begin
   BeginTest('Test_ALogWithoutAMessageTableIsRefused');
   fn := TempName('notable.db');
   MakeLog(fn);
   Exec(fn, 'DROP TABLE message');
   plan := nil;
   try
      CheckFalse(ReadMessageImportDatabase(fn, plan, why), 'a log with no message table is refused');
      CheckTrue(plan = nil, 'with no plan');
      CheckTrue(Pos('message table', why) > 0, 'and names the table: ' + why);
   finally
      plan.Free;
      ScrubTestLog(fn);
   end;
end;

procedure TMessageImportDatabaseTests.Test_TheReadChangesNothingAndLeavesNothing;
var
   fn: string;
   plan: TMessageImportPlan;
   why: string;
   before: string;
begin
   BeginTest('Test_TheReadChangesNothingAndLeavesNothing');
   fn := TempName('untouched.db');
   MakeLog(fn);
   WriteRows(fn, ['CQ', 'CW', 'F1', 'CQ NY4I', '', '1'], ['QSL CW MESSAGE', 'TU'], True);
   (* CHECKED BEFORE THE READ: the writer above closed cleanly, so nothing is
     beside the file, and the read is then immutable. *)
   CheckFalse(FileExists(fn + '-wal'), 'no -wal before');
   CheckFalse(FileExists(fn + '-shm'), 'no -shm before');
   before := FileMD5(fn);
   plan := nil;
   try
      CheckTrue(ReadMessageImportDatabase(fn, plan, why), 'the log is read: ' + why);
      CheckEquals(before, FileMD5(fn), 'the file is byte-for-byte the same');
      CheckFalse(FileExists(fn + '-wal'), 'no -wal left beside it');
      CheckFalse(FileExists(fn + '-shm'), 'no -shm left beside it');
      CheckFalse(FileExists(fn + '-journal'), 'no -journal left beside it');
      (* AND NOTHING IS HELD: the file can be renamed away at once (Windows
        refuses to rename an open file). *)
      CheckTrue(SysUtils.RenameFile(fn, fn + '.moved'), 'no handle is left open on it');
      SysUtils.RenameFile(fn + '.moved', fn);
   finally
      plan.Free;
      ScrubTestLog(fn);
   end;
end;

(* ------------------------------------------------------- the prior logs *)

function PriorLog(const aName: string; aSameContest, aSameCall: boolean;
                  aLastQSO, aFileTime: TDateTime): TPriorMessageLog;
begin
   Result := TPriorMessageLog.Create;
   Result.FileName := aName;
   Result.SameContest := aSameContest;
   Result.SameCall := aSameCall;
   Result.LastQSOTime := aLastQSO;
   Result.FileTime := aFileTime;
end;

procedure TMessageImportDatabaseTests.Test_ThePriorLogOrder;
var
   list: TObjectList;
   names: string;
   i: integer;
begin
   BeginTest('Test_ThePriorLogOrder');
   list := TObjectList.Create(True);
   try
      list.Add(PriorLog('other-old.db',     False, False, 100, 0));
      list.Add(PriorLog('call-only.db',     False, True,  900, 0));
      list.Add(PriorLog('contest-only.db',  True,  False, 50,  0));
      list.Add(PriorLog('both-old.db',      True,  True,  200, 0));
      list.Add(PriorLog('both-new.db',      True,  True,  300, 0));
      list.Add(PriorLog('both-noqso-b.db',  True,  True,  0,   20));
      list.Add(PriorLog('both-noqso-a.db',  True,  True,  0,   10));
      SortPriorMessageLogs(list);
      names := '';
      for i := 0 to list.Count - 1 do
         begin
         names := names + TPriorMessageLog(list[i]).FileName + ' ';
         end;
      CheckEquals('both-new.db both-old.db both-noqso-b.db both-noqso-a.db ' +
                  'contest-only.db call-only.db other-old.db ', names,
                  'same contest and call, newest QSO, then newest file; then the contest; then the call');
   finally
      list.Free;
   end;
end;

procedure TMessageImportDatabaseTests.Test_ThePriorLogsOfAFolder;
var
   dir: string;
   current: string;
   list: TObjectList;
   names: string;
   i: integer;
   e: TPriorMessageLog;
   f: TStringList;
begin
   BeginTest('Test_ThePriorLogsOfAFolder');
   dir := IncludeTrailingPathDelimiter(TempName('folder'));
   ForceDirectories(dir);
   MakeTestContestLog(dir + 'wpx-ny4i-2025.db', ContestHandleOf(CQWPXCW), 'NY4I');
   AddTestQSOAt(dir + 'wpx-ny4i-2025.db', 1748736000);   (* 2025-06-01 *)
   MakeTestContestLog(dir + 'wpx-ny4i-2024.db', ContestHandleOf(CQWPXCW), 'ny4i');
   AddTestQSOAt(dir + 'wpx-ny4i-2024.db', 1717200000);   (* 2024-06-01 *)
   MakeTestContestLog(dir + 'wpx-w1aw.db', ContestHandleOf(CQWPXCW), 'W1AW');
   AddTestQSOAt(dir + 'wpx-w1aw.db', 1780272000);        (* 2026-06-01: newest of all *)
   MakeTestContestLog(dir + 'dx-ny4i.db', ContestHandleOf(ARRLDXCW), 'NY4I');
   AddTestQSOAt(dir + 'dx-ny4i.db', 1780272000);
   MakeTestContestLog(dir + 'current.db', ContestHandleOf(CQWPXCW), 'NY4I');
   WriteDamagedTestLog(dir + 'damaged.db');
   f := TStringList.Create;
   try
      f.Add('MY CALL = NY4I');
      f.SaveToFile(dir + 'old.cfg');
      f.SaveToFile(dir + 'text.db');
   finally
      f.Free;
   end;
   current := dir + 'current.db';

   list := ListPriorMessageLogs([dir], current, ContestHandleOf(CQWPXCW), 'NY4I');
   try
      names := '';
      for i := 0 to list.Count - 1 do
         begin
         names := names + ExtractFileName(TPriorMessageLog(list[i]).FileName) + ' ';
         end;
      CheckEquals('wpx-ny4i-2025.db wpx-ny4i-2024.db wpx-w1aw.db dx-ny4i.db ', names,
                  'same contest and call newest first; the current log, the damaged ' +
                  'file and the text files left out');
      if list.Count > 0 then
         begin
         e := TPriorMessageLog(list[0]);
         CheckTrue(e.SameContest and e.SameCall, 'the first is the same contest and call');
         CheckEquals('NY4I', e.MyCall, 'its call as declared');
         CheckEquals(1, e.QSOCount, 'its QSO count, for the chooser');
         CheckEquals('2025-06-01 0000z', PriorMessageLogCell(e, plcLastQSO),
                     'its last QSO, in the New Contest dialog''s words');
         CheckEquals('1', PriorMessageLogCell(e, plcQSOs), 'the QSO cell');
         CheckEquals('wpx-ny4i-2025.db', PriorMessageLogCell(e, plcFile),
                     'the file cell is the name, not the path');
         CheckTrue(PriorMessageLogCell(e, plcContest) <> '', 'the contest cell is named');
         end;
   finally
      list.Free;
      ScrubTestLog(dir + 'wpx-ny4i-2025.db');
      ScrubTestLog(dir + 'wpx-ny4i-2024.db');
      ScrubTestLog(dir + 'wpx-w1aw.db');
      ScrubTestLog(dir + 'dx-ny4i.db');
      ScrubTestLog(dir + 'current.db');
      ScrubTestLog(dir + 'damaged.db');
      SysUtils.DeleteFile(dir + 'old.cfg');
      SysUtils.DeleteFile(dir + 'text.db');
      RemoveDir(dir);
   end;
end;

(* THE CHOOSER'S CELLS, from a hand-made entry: the file name without its
  folder, the stored contest name when the registry does not know the token,
  the call as declared, no date for a log with no QSO, the count. *)
procedure TMessageImportDatabaseTests.Test_ThePriorLogCells;
var
   e: TPriorMessageLog;
begin
   BeginTest('Test_ThePriorLogCells');
   e := TPriorMessageLog.Create;
   try
      e.FileName := IncludeTrailingPathDelimiter(GetTempDir) + 'old-contest.db';
      e.ContestToken := 'NO SUCH CONTEST TOKEN';
      e.ContestName := 'A Contest Long Gone';
      e.MyCall := 'NY4I';
      e.QSOCount := 0;
      e.LastQSOTime := 0;
      CheckEquals('old-contest.db', PriorMessageLogCell(e, plcFile), 'file');
      CheckEquals('A Contest Long Gone', PriorMessageLogCell(e, plcContest),
                  'an unknown token shows the stored name');
      CheckEquals('NY4I', PriorMessageLogCell(e, plcCall), 'call');
      CheckEquals('', PriorMessageLogCell(e, plcLastQSO), 'no QSO, no date');
      CheckEquals('0', PriorMessageLogCell(e, plcQSOs), 'count');

      CheckTrue(IsSameLogFile(e.FileName, e.FileName), 'a log is itself');
      CheckFalse(IsSameLogFile(e.FileName, e.FileName + '2'), 'and not another');
      if not FileNameCaseSensitive then
         begin
         CheckTrue(IsSameLogFile(e.FileName, UpperCase(e.FileName)),
                   'case-blind where the platform is');
         end;

      e.ContestToken := ContestId(ContestHandleOf(CQWPXCW));
      CheckTrue(PriorMessageLogCell(e, plcContest) <> 'A Contest Long Gone',
                'a known token shows the registry''s name, not the stored one');
   finally
      e.Free;
   end;
end;

(* The group word the preview should show for a bank and the mode at
  aModeIndex of (CW, Phone, Digital). *)
function ExpectedGroup(aCQBank: boolean; aModeIndex: integer): string;
begin
   case aModeIndex of
      0:
         begin
         Result := SImportGroupEXCW;
         if aCQBank then
            begin
            Result := SImportGroupCQCW;
            end;
         end;
      1:
         begin
         Result := SImportGroupEXPhone;
         if aCQBank then
            begin
            Result := SImportGroupCQPhone;
            end;
         end;
   else
      begin
      Result := SImportGroupEXDigital;
      if aCQBank then
         begin
         Result := SImportGroupCQDigital;
         end;
      end;
   end;
end;

(* EVERY BANK AND MODE HAS ITS OWN GROUP: a DIGITAL memory is not labelled
  phone (the preview did that before issue #461), for either source. *)
procedure TMessageImportDatabaseTests.Test_EveryBankAndModeHasItsOwnGroup;
const
   MODES: array[0..2] of ModeType = (CW, Phone, Digital);
var
   m: TImportedMemory;
   o: TImportedOtherMessage;
   i: integer;
   bank: boolean;
   expected: string;
begin
   BeginTest('Test_EveryBankAndModeHasItsOwnGroup');
   for bank := False to True do
      begin
      for i := Low(MODES) to High(MODES) do
         begin
         m := TImportedMemory.Create;
         try
            m.CQBank := bank;
            m.Mode := MODES[i];
            expected := ExpectedGroup(bank, i);
            CheckEquals(expected, ImportItemGroupText(m),
                        'bank ' + BoolToStr(bank, True) + ', mode ' + IntToStr(Ord(MODES[i])));
         finally
            m.Free;
         end;
         end;
      end;
   CheckTrue(SImportGroupCQDigital <> SImportGroupCQPhone, 'CQ digital is its own word');
   CheckTrue(SImportGroupEXDigital <> SImportGroupEXPhone, 'EX digital is its own word');
   o := TImportedOtherMessage.Create;
   try
      CheckEquals(SImportGroupOther, ImportItemGroupText(o), 'an other message');
   finally
      o.Free;
   end;
end;

(* A SKIPPED ROW OF A LOG IS A ROW: its log line says "row N", where a .cfg's
  says "line N"; and the preview's introduction speaks of the log. *)
procedure TMessageImportDatabaseTests.Test_ASkippedRowIsARowNotALine;
var
   fn: string;
   plan: TMessageImportPlan;
   why: string;
   cfg: TMessageImportPlan;
begin
   BeginTest('Test_ASkippedRowIsARowNotALine');
   fn := TempName('skiprow.db');
   MakeLog(fn);
   WriteRows(fn, ['CQ', 'RTTY', 'F8', 'NO SUCH ROW', '', '1'], [], True);
   plan := nil;
   cfg := nil;
   try
      CheckTrue(ReadMessageImportDatabase(fn, plan, why), 'the log is read: ' + why);
      if plan = nil then
         begin
         Exit;
         end;
      CheckTrue(plan.Source = misContestLog, 'the plan knows it came from a log');
      CheckEquals(1, plan.SkippedCount, 'the unknown row is reported');
      if plan.SkippedCount > 0 then
         begin
         CheckEquals(1, Pos('row 1:', string(plan.Skipped[0])),
                     'a row, not a line: ' + string(plan.Skipped[0]));
         end;
      CheckEquals(SImportPreviewIntroLog, ImportPreviewIntroText(plan.Source),
                  'the preview speaks of the log');

      cfg := CollectMessageImport(TEncoding.ASCII.GetBytes('CQ CW MEMORY F1 CQ TEST' + #13#10));
      CheckTrue(cfg.Source = misCfgFile, 'a .cfg plan is a file''s');
      CheckEquals(1, cfg.SkippedCount, 'the line with no = is reported');
      if cfg.SkippedCount > 0 then
         begin
         CheckEquals(1, Pos('line 1:', string(cfg.Skipped[0])),
                     'a .cfg still says line: ' + string(cfg.Skipped[0]));
         end;
      CheckEquals(SImportPreviewIntro, ImportPreviewIntroText(cfg.Source),
                  'the .cfg wording is unchanged');
   finally
      plan.Free;
      cfg.Free;
      ScrubTestLog(fn);
   end;
end;

procedure TMessageImportDatabaseTests.RunAllTests;
begin
   Test_OnlyTheOperatorsEditsAreTaken;
   Test_EveryBankAndModeArrives;
   Test_ALogWithNoDigitalRowGivesNoDigitalMemory;
   Test_TheStoredBytesArriveAsTheyWere;
   Test_TheOtherMessagesAreTheStatementRows;
   Test_AnUnmarkedLogsDefaultIsNotAStatement;
   Test_TooLongAndForeignTextAreSkippedNotCut;
   Test_AForeignDatabaseIsRefused;
   Test_ADamagedFileIsRefusedWithoutRaising;
   Test_ATextFileAndAMissingFileAreRefused;
   Test_ANewerLogIsRefused;
   Test_AnOlderLogIsRefused;
   Test_AnOlderLogWithEditsIsRead;
   Test_ALogWithoutAMessageTableIsRefused;
   Test_TheReadChangesNothingAndLeavesNothing;
   Test_ThePriorLogOrder;
   Test_ThePriorLogsOfAFolder;
   Test_ThePriorLogCells;
   Test_EveryBankAndModeHasItsOwnGroup;
   Test_ASkippedRowIsARowNotALine;
end;

end.
