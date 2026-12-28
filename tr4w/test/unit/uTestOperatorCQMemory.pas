(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.

 This file is part of TR4W  (TEST)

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

(* Q9 -- AN OPERATOR-EDITED CQ MEMORY SURVIVES RE-SELECTING THE CONTEST
  (NY4I, 2026-10-15: "Accept"; "an edited memory is an operator statement").

  A contest's set-up writes default CQ memories -- its TSessionDefaults
  memories (FCONTEST.ApplySessionDefaults) and the engine's default exchange
  messages (CQ F3, FCONTEST's SetUpRST... writers) -- and overwrote the
  operator's edit every time the contest was set up again. Each now goes
  through LogCW.SetContestDefaultCQMemoryString, which leaves a memory the
  operator stated alone (the Alt-P dialog's TryApplyMessageCommand and the
  line-input edit latch it). A statement belongs to the contest set up last:
  setting up ANOTHER contest forgets it, so one contest's edit is never
  carried into the next.

  Driven through the latch and the engine's real default writer; the
  program's memories and messages are restored afterwards.

  Q113 -- AND ACROSS A RESTART (2026-10-23). The log's message table flags the
  memories the operator edited (schema 4, message.edited) and the open puts
  back ONLY those, after the contest has set up its defaults, through the
  same latch -- D7 kept an Alt-P edit across a restart in its .cfg. Pinned
  through uLogStore's own capture and restore against a real log file:

    an edited memory (both banks, a caption, an edit to empty) survives a
    close and reopen, and a re-selection after the restore keeps it;

    an UNEDITED memory comes back as the contest's CURRENT default, not the
    one the table stored -- restoring that would pin a default built from an
    old MY STATE;

    a log from before schema 4 opens, gains the column, and restores
    nothing. *)
unit uTestOperatorCQMemory;

{$I ..\..\src\tr4w.inc}

interface

uses
   (* FIRST OF ALL, so every unit after them -- here and in the implementation
     clause -- shadows them; named qualified only (uAppLogger.logger,
     Log4D.Fatal, Log4D.TLogLevel), to quiet the refused-probe Errors of
     issue #445's test. *)
   Log4D,
   MainUnit, uAppLogger,
   uTR4WTestFramework,
   VC,      (* ContestType *)
   LogCW;   (* FunctionKeyMemoryArray *)

type
   TOperatorCQMemoryTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      FSavedCQ: FunctionKeyMemoryArray;
      FSavedEX: FunctionKeyMemoryArray;
      FSavedCQCaption: FunctionKeyMemoryArray;
      FSavedEXCaption: FunctionKeyMemoryArray;
      FSavedCQExchange: string;
      FSavedSPExchange: string;
      FSavedRepeatSPExchange: string;
      FSavedLogName: string;
      FSavedSilent: boolean;
      FTrw: string;
      FDb: string;
      procedure Test_EveryMemorySlotReadsAndAStrayKeyReadsEmpty;
      procedure Test_445_NoProbeOutsideTheTableTouchesASlot;
      procedure Test_AMemoryLongerThan255BytesRoundTrips;
      (* Ctrl-F5.. and every Alt-F key sent nothing (codes #128 up). *)
      procedure Test_EveryFunctionKeyCodeReachesItsMemory;
      (* Issue #429: the keypad's empty-memory notice. *)
      procedure Test_429_AnEmptyKeypadMemorySaysSo;
      (* Issue #429 item 3: the messages of an old .cfg, imported. *)
      procedure Test_429_ImportCollectsOnlyTheMessageLines;
      procedure Test_429_ImportAppliesWhatTheFileDefinesAndSavesItEdited;
      procedure Test_429_ImportCancelledChangesNothing;
      (* The O list's "other" messages, by whitelist (NY4I, 2026-12-07). *)
      procedure Test_429_ImportCoversEveryOtherMessage;
      procedure Test_429_ImportTakesTheOtherMessagesByWhitelist;
      procedure Test_429_ImportedOtherMessagesSurviveTheReopen;
      procedure Test_461_APriorLogsMessagesApplyByteForByte;
      (* Issue 545: a leading <01> or <02>, imported and restored. *)
      procedure Test_545_TheOldRadioCodesThroughACfgAndTheLog;
      (* The preview: the plan's current values, and applying what is ticked. *)
      procedure Test_429_ThePlanCarriesWhatIsStoredNow;
      procedure Test_429_ApplyingASubsetLeavesTheRestAlone;
      procedure Test_429_ApplyingNoneWritesNothing;
      (* Issue #432: a byte of #128 and up survives the log's message row. *)
      procedure Test_432_EveryHighByteSurvivesTheLog;
      procedure Test_432_TheByteMappingRoundTripsEveryByte;
      function StoredMessageHex(const aFileName, aKind, aMode, aKeyId,
                                aColumn: string): string;
      procedure Test_OnlyTheRTTYContestsReport599;
      procedure Test_TheDefaultMessagesSendTheReportGiven;
      procedure Test_AStatedCQMemoryIsNotADefault;
      procedure Test_ReSelectingTheContestKeepsAnEditedCQMemory;
      procedure Test_Q113_AnEditedMemorySurvivesARestart;
      procedure Test_Q113_AnUneditedMemoryIsTheCurrentDefault;
      procedure Test_Q113_AnOldSchemaLogRestoresNothing;
      (* R2 and R3 (2026-10-23): through the production paths. *)
      procedure Test_R2_AnAcceptedEditIsCommittedWhenOKIsPressed;
      procedure Test_R2_ACommitThatFailsIsNotReportedSaved;
      procedure Test_R3_AnEditSurvivesTheProductionReopen;
      (* R3's focused cases, through the capture and restore helpers. *)
      procedure Test_R3_CWAndPhoneAreSeparateMemories;
      procedure Test_R3_EveryKeyRoundTripsInBothBanks;
      procedure Test_R3_ACaptionOnlyEditRoundTrips;
      procedure Test_R3_AKeyNoLongerEditedLeavesNoEditedRow;
      procedure Test_R3_AnUnknownRowIsSkippedAndTheRestRestore;
      procedure Test_R3_ARestoredEditIsCapturedAsAnEditAgain;
      (* Issue #460: the DIGITAL bank. *)
      procedure Test_460_ADigitalRowRoundTripsThroughTheLog;
      procedure Test_460_CWAndDigitalEditsDoNotLeak;
      procedure Test_460_TheDigitalBankIsSeededOnceAndNeverOverwritten;
      procedure Test_460_ACfgDKeyNamesTheDigitalRow;
      procedure Test_460_TheCWAndPhoneWalkSkipsADigitalRow;
      (* Issue 464: a contest's own Digital defaults, through the log. *)
      procedure Test_464_AFreshLogSeedsEachRTTYContestsDigitalBank;
      procedure Test_464_AnEditedDigitalRowSurvivesAndAnUneditedOneFollowsTheClass;
      procedure Test_464_ACWContestsDigitalBankStaysTheCWCopy;
      procedure Test_464_AStatedDigitalOtherMessageSurvivesTheRestore;
      (* The program's memories, captions and messages, kept and put back. *)
      procedure SaveProgramMemories;
      procedure RestoreProgramMemories;
      (* The STORE pointed at a database-only CQ WPX log, writes allowed, and
         back. A store test that fails can disable the store for the rest of
         the run (GDisabled is never cleared) and, with writes allowed, show a
         modal -- so each one checks the store is usable before it writes. *)
      procedure StartStore(const aLeaf: string);
      procedure StopStore;
      (* The memories into, and the edited ones back out of, a log file. *)
      procedure CaptureTo(const aFileName: string);
      function RestoreFrom(const aFileName: string): integer;
      (* One message row, read through its own connection. *)
      function ReadMessageRow(const aFileName, aKind, aMode, aKeyId: string;
                              out aText, aCaption: string;
                              out aEdited: integer): boolean;
      (* What FoundContest does for a contest's memories: forget another
         contest's statements, then write the defaults (CQ WPX's serial
         exchange: CQ F3 '5NN #', EX F3 '5NN', F4 'NR #', AltF4 'NR?'). *)
      procedure SetUpContest(aContest: ContestType);
      (* A NEW RUN OF THE PROGRAM, as far as the memories go: no statement is
         latched, the memories hold whatever start-up left, and the contest
         is then set up. *)
      procedure Restart;
      function TempLog(const aLeaf: string): string;
   end;

implementation

uses
   SysUtils,
   (* Listed first, so they shadow nothing the units below declare. *)
   LogStuff,            (* KeyStamp -- the function-key chain's signatures *)
   LOGSUBS1,             (* SendFunctionKeyMessage / FunctionKeyMemoryText *)
   LOGSUBS2,             (* ProcessExchangeFunctionKey *)
   Contnrs,              (* TObjectList -- LoadEditedMessages *)
   Tree,
   uSettingsModel,
   FCONTEST,
   PostUnit,             (* Contest -- the active contest's handle *)
   cfgdef,             (* UpdateSAndPF1Caption -- startup's last default writer *)
   uCFG,                 (* CFGCommandValueAsString *)
   uContestRegistry,
   uContestBase,         (* the default signal reports *)
   sqldb,
   utils_text,           (* CharBufferText / SetCharBuffer -- TR4W_LOG_FILENAME *)
   uLogSchema,
   uLogDatabase,
   uLogRepository,
   uLogStore,            (* CaptureMessageMemories / RestoreEditedMessageMemories *)
   uEditMessageForm,     (* ApplyAcceptedMessageEdit -- what OK does *)
   LCLType,              (* VK_NUMPAD0.. -- issue #429 *)
   uAppStrings,          (* SKeypadMemoryEmpty *)
   uFunctionKeys,        (* KeypadEmptyMemoryNotice and its helpers *)
   uMessageImport,       (* CollectMessageImport / ApplyMessageImport -- issue #429 *)
   TypInfo,              (* GetPropList -- the other messages' whitelist pin *)
   Classes,              (* TStringList -- the command names, the contest's rows *)
   uTestLatestContest;   (* MakeTestContestLog / ScrubTestLog / DowngradeTestLog *)

var
   (* What the replay handed the test's contest set-up, and how often. *)
   GSetUpContestId: string;
   GSetUpCalls: integer;
   (* The store's failure notices, taken instead of the modal. *)
   GNotices: integer;
   GLastNotice: string;

procedure TakeTheNotice(const aText: RawByteString);
begin
   Inc(GNotices);
   GLastNotice := string(aText);
end;

(* THE TEST'S CONTEST SET-UP for LogStoreApplyContestConfigWith: what
   FoundContest does to the memories -- forget another contest's statements,
   write CQ WPX's default memories -- and nothing else, so the session other
   suites read is not rewritten. *)
function SetUpTheLogsContest(const aContestId: ShortString): boolean;
begin
   GSetUpContestId := string(aContestId);
   Inc(GSetUpCalls);
   ForgetMemoryStatementsOfOtherContests(ContestHandleOf(CQWPXCW));
   SetUpRSTQSONumberExchange(CW_DEFAULT_REPORT);
   Result := True;
end;

(* The latch alone: a stated memory is not overwritten by a default, an
   unstated one is, and another contest's set-up forgets the statement. *)
procedure TOperatorCQMemoryTests.Test_AStatedCQMemoryIsNotADefault;
var
   savedF3: string;
   savedF4: string;
begin
   BeginTest('Test_AStatedCQMemoryIsNotADefault');
   savedF3 := string(GetCQMemoryString(CW, F3));
   savedF4 := string(GetCQMemoryString(CW, F4));
   try
      ForgetMemoryStatementsOfOtherContests(ContestHandleOf(CQWWCW));
      ForgetMemoryStatementsOfOtherContests(ContestHandleOf(ARRLDXCW));
      CheckFalse(CQMemoryIsOperatorStated(CW, F3), 'nothing is stated after a set-up');

      CheckTrue(TryApplyMessageCommand('CQ CW MEMORY F3', 'MY OWN F3'), 'the dialog''s edit applies');
      CheckEquals('MY OWN F3', string(GetCQMemoryString(CW, F3)), 'and is the memory');
      CheckTrue(CQMemoryIsOperatorStated(CW, F3), 'and is latched');
      CheckFalse(CQMemoryIsOperatorStated(CW, F4), 'only the key edited');

      SetContestDefaultCQMemoryString(CW, F3, 'A DEFAULT');
      CheckEquals('MY OWN F3', string(GetCQMemoryString(CW, F3)), 'a default does not overwrite it');
      SetContestDefaultCQMemoryString(CW, F4, 'A DEFAULT');
      CheckEquals('A DEFAULT', string(GetCQMemoryString(CW, F4)), 'a default fills an unstated key');

      (* THE SAME CONTEST AGAIN KEEPS IT; ANOTHER FORGETS IT. *)
      ForgetMemoryStatementsOfOtherContests(ContestHandleOf(ARRLDXCW));
      CheckTrue(CQMemoryIsOperatorStated(CW, F3), 'the same contest keeps the statement');
      ForgetMemoryStatementsOfOtherContests(ContestHandleOf(CQWWCW));
      CheckFalse(CQMemoryIsOperatorStated(CW, F3), 'another contest forgets it');
      SetContestDefaultCQMemoryString(CW, F3, 'A DEFAULT');
      CheckEquals('A DEFAULT', string(GetCQMemoryString(CW, F3)), 'and writes its own default');

      (* AN EXCHANGE MEMORY IS NOT A CQ MEMORY: no latch. *)
      CheckTrue(TryApplyMessageCommand('EX CW MEMORY F4', 'EX EDIT'), 'an exchange memory edit applies');
      CheckFalse(CQMemoryIsOperatorStated(CW, F4), 'and latches no CQ memory');
   finally
      SetCQMemoryString(CW, F3, ShortString(savedF3));
      SetCQMemoryString(CW, F4, ShortString(savedF4));
      ForgetMemoryStatementsOfOtherContests(NoContest);
   end;
end;

(* THROUGH THE ENGINE'S DEFAULT EXCHANGE MESSAGES -- the writer a serial
   contest's set-up runs (FCONTEST.SetUpRSTQSONumberExchange, CQ F3 = '5NN #').
   Each set-up below is what FoundContest does for a contest: forget another
   contest's statements, then write the defaults. FoundContest itself is not
   run -- it writes the whole session, which other suites read -- so the
   running program's re-selection is a bench item (BENCH_QUEUE). The writer
   also writes the exchange memories and three messages; they are restored. *)
procedure TOperatorCQMemoryTests.Test_ReSelectingTheContestKeepsAnEditedCQMemory;
const
   EX_KEYS: array[0..4] of AnsiChar = (F3, F4, F5, AltF3, AltF4);
var
   savedCQF3: string;
   savedEX: array[0..4] of string;
   savedCQExchange, savedSPExchange, savedRepeatSPExchange: string;
   i: integer;

   procedure SetUpForContest(aContest: ContestType);
   begin
      ForgetMemoryStatementsOfOtherContests(ContestHandleOf(aContest));
      SetUpRSTQSONumberExchange(CW_DEFAULT_REPORT);
   end;

begin
   BeginTest('Test_ReSelectingTheContestKeepsAnEditedCQMemory');
   savedCQF3 := string(GetCQMemoryString(CW, F3));
   for i := Low(EX_KEYS) to High(EX_KEYS) do
      begin
      savedEX[i] := string(GetEXMemoryString(CW, EX_KEYS[i]));
      end;
   savedCQExchange := string(Settings.Messages.CqExchangeCw);
   savedSPExchange := string(Settings.Messages.SpExchangeCw);
   savedRepeatSPExchange := string(Settings.Messages.RepeatSpExchangeCw);
   try
      SetUpForContest(CQWPXCW);
      CheckEquals('5NN #', string(GetCQMemoryString(CW, F3)), 'the set-up writes its default CQ F3');

      CheckTrue(TryApplyMessageCommand('CQ CW MEMORY F3', 'TEST NY4I EDITED'), 'the operator edits CQ F3');
      SetUpForContest(CQWPXCW);
      CheckEquals('TEST NY4I EDITED', string(GetCQMemoryString(CW, F3)),
                  're-selecting the contest keeps the operator''s CQ F3');
      CheckEquals('5NN', string(GetEXMemoryString(CW, F3)),
                  'and still writes the exchange memories it did not edit');

      SetUpForContest(ARRLDXCW);
      CheckEquals('5NN #', string(GetCQMemoryString(CW, F3)),
                  'another contest writes its own default: the edit is not carried over');
      SetUpForContest(CQWPXCW);
      CheckEquals('5NN #', string(GetCQMemoryString(CW, F3)),
                  'and coming back finds the default -- the edit belonged to the old set-up');
   finally
      ForgetMemoryStatementsOfOtherContests(NoContest);
      SetCQMemoryString(CW, F3, ShortString(savedCQF3));
      for i := Low(EX_KEYS) to High(EX_KEYS) do
         begin
         SetEXMemoryString(CW, EX_KEYS[i], ShortString(savedEX[i]));
         end;
      Settings.Messages.CqExchangeCw := savedCQExchange;
      Settings.Messages.SpExchangeCw := savedSPExchange;
      Settings.Messages.RepeatSpExchangeCw := savedRepeatSPExchange;
   end;
end;

procedure TOperatorCQMemoryTests.SaveProgramMemories;
begin
   FSavedCQ := CQMemory;
   FSavedEX := EXMemory;
   FSavedCQCaption := CQCaptionMemory;
   FSavedEXCaption := EXCaptionMemory;
   FSavedCQExchange := string(Settings.Messages.CqExchangeCw);
   FSavedSPExchange := string(Settings.Messages.SpExchangeCw);
   FSavedRepeatSPExchange := string(Settings.Messages.RepeatSpExchangeCw);
end;

procedure TOperatorCQMemoryTests.RestoreProgramMemories;
begin
   ForgetMemoryStatementsOfOtherContests(NoContest);
   CQMemory := FSavedCQ;
   EXMemory := FSavedEX;
   CQCaptionMemory := FSavedCQCaption;
   EXCaptionMemory := FSavedEXCaption;
   Settings.Messages.CqExchangeCw := FSavedCQExchange;
   Settings.Messages.SpExchangeCw := FSavedSPExchange;
   Settings.Messages.RepeatSpExchangeCw := FSavedRepeatSPExchange;
end;

procedure TOperatorCQMemoryTests.SetUpContest(aContest: ContestType);
begin
   ForgetMemoryStatementsOfOtherContests(ContestHandleOf(aContest));
   SetUpRSTQSONumberExchange(CW_DEFAULT_REPORT);
end;

procedure TOperatorCQMemoryTests.Restart;
begin
   ForgetMemoryStatementsOfOtherContests(NoContest);
   SetCQMemoryString(CW, F3, 'LEFT BY START-UP');
   SetCQCaptionMemoryString(CW, F3, '');
   SetEXMemoryString(CW, F4, 'LEFT BY START-UP');
   SetEXMemoryString(CW, AltF4, 'LEFT BY START-UP');
   SetUpContest(CQWPXCW);
end;

function TOperatorCQMemoryTests.TempLog(const aLeaf: string): string;
begin
   Result := IncludeTrailingPathDelimiter(GetTempDir) + 'tr4w_q113_' +
             IntToStr(GetProcessID) + '_' + aLeaf;
end;

(* EDITED, CLOSED, RESTARTED, REOPENED: the edits come back -- the CQ bank and
   its caption, the EX bank, and an exchange memory edited to EMPTY -- and a
   re-selection of the contest after the restore keeps them, because the
   restore latches them exactly as the edit did. *)
procedure TOperatorCQMemoryTests.Test_Q113_AnEditedMemorySurvivesARestart;
var
   fn: string;
   db: TLogDatabase;
   repo: TLogRepository;
begin
   BeginTest('Test_Q113_AnEditedMemorySurvivesARestart');
   CheckTrue(LOG_SCHEMA_VERSION >= 4, 'the schema carries message.edited');
   fn := TempLog('edited.db');
   SaveProgramMemories;
   try
      MakeTestContestLog(fn, ContestHandleOf(CQWPXCW), '');

      (* THE SESSION THAT EDITS. *)
      SetUpContest(CQWPXCW);
      CheckTrue(TryApplyMessageCommand('CQ CW MEMORY F3', 'MY CQ EDIT'), 'CQ F3 edited');
      CheckTrue(TryApplyMessageCommand('CQ CW MEMORY F3 CAPTION', 'MYCAP'), 'and its caption');
      CheckTrue(TryApplyMessageCommand('EX CW MEMORY F4', 'MY EX EDIT'), 'EX F4 edited');
      CheckTrue(TryApplyMessageCommand('EX CW MEMORY ALTF4', ''), 'EX AltF4 edited to empty');
      db := TLogDatabase.Create;
      try
         db.Open(fn);
         repo := TLogRepository.Create(db);
         try
            CaptureMessageMemories(repo);
            repo.Commit;
         finally
            repo.Free;
         end;
      finally
         db.Free;
      end;

      (* THE NEXT RUN, before the log is read: the contest's defaults. *)
      Restart;
      CheckEquals('5NN #', string(GetCQMemoryString(CW, F3)),
                  'the restart really starts from the default');
      CheckEquals('NR #', string(GetEXMemoryString(CW, F4)), 'EX F4 too');

      db := TLogDatabase.Create;
      try
         db.Open(fn);
         repo := TLogRepository.Create(db);
         try
            CheckEquals(3, RestoreEditedMessageMemories(repo),
                        'three edited keys restored: CQ F3, EX F4, EX AltF4');
         finally
            repo.Free;
         end;
      finally
         db.Free;
      end;

      CheckEquals('MY CQ EDIT', string(GetCQMemoryString(CW, F3)), 'the CQ edit is back');
      CheckEquals('MYCAP', string(CQCaptionMemory[CW, F3]), 'with its caption');
      CheckEquals('MY EX EDIT', string(GetEXMemoryString(CW, F4)), 'the EX edit is back');
      CheckEquals('', string(GetEXMemoryString(CW, AltF4)),
                  'an edit to empty is back as empty, not the default');
      CheckEquals('5NN', string(GetEXMemoryString(CW, F3)),
                  'an unedited key keeps the contest''s default');

      (* ONE RULE FOR A RE-SELECT AND A RESTART: the restored edits are
         statements, so setting the same contest up again keeps them. *)
      SetUpContest(CQWPXCW);
      CheckEquals('MY CQ EDIT', string(GetCQMemoryString(CW, F3)),
                  're-selecting after the restore keeps the CQ edit');
      CheckEquals('MY EX EDIT', string(GetEXMemoryString(CW, F4)),
                  'and the EX edit');
      CheckEquals('', string(GetEXMemoryString(CW, AltF4)),
                  'and the edit to empty');
   finally
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* A ROW NOBODY EDITED IS A RECORD, NOT A SETTING. Session one closes with a
   default built from an older station (EX F4 'NR OLD', written the way a
   contest's set-up writes it); the next run's contest builds 'NR #'; the
   open must leave 'NR #' alone. *)
procedure TOperatorCQMemoryTests.Test_Q113_AnUneditedMemoryIsTheCurrentDefault;
var
   fn: string;
   db: TLogDatabase;
   repo: TLogRepository;
   q: TSQLQuery;
begin
   BeginTest('Test_Q113_AnUneditedMemoryIsTheCurrentDefault');
   fn := TempLog('unedited.db');
   SaveProgramMemories;
   try
      MakeTestContestLog(fn, ContestHandleOf(CQWPXCW), '');

      SetUpContest(CQWPXCW);
      SetContestDefaultEXMemoryString(CW, F4, 'NR OLD');
      CheckEquals('NR OLD', string(GetEXMemoryString(CW, F4)), 'the old default is in force');
      db := TLogDatabase.Create;
      try
         db.Open(fn);
         repo := TLogRepository.Create(db);
         try
            CaptureMessageMemories(repo);
            repo.Commit;
         finally
            repo.Free;
         end;

         (* THE TABLE DOES HOLD IT -- so what follows discriminates. *)
         q := TSQLQuery.Create(nil);
         try
            q.DataBase := db.Connection;
            q.SQL.Text := 'SELECT text, edited FROM message WHERE kind = ''EX'' ' +
                          'AND mode = ''CW'' AND key_id = ''F4''';
            q.Open;
            CheckFalse(q.EOF, 'EX F4 has a row');
            CheckEquals('NR OLD', q.Fields[0].AsString, 'holding the old default');
            CheckEquals(0, q.Fields[1].AsInteger, 'flagged not edited');
            q.Close;
         finally
            q.Free;
         end;
      finally
         db.Free;
      end;

      Restart;
      db := TLogDatabase.Create;
      try
         db.Open(fn);
         repo := TLogRepository.Create(db);
         try
            CheckEquals(0, RestoreEditedMessageMemories(repo), 'nothing was edited');
         finally
            repo.Free;
         end;
      finally
         db.Free;
      end;
      CheckEquals('NR #', string(GetEXMemoryString(CW, F4)),
                  'the CURRENT default, not the stored one');
   finally
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* A LOG A SCHEMA-3 BUILD WROTE: the message table has no edited column, and
   its rows -- whatever they hold -- were never marked as edits. Opening it
   adds the column (0 throughout) and restores nothing. *)
procedure TOperatorCQMemoryTests.Test_Q113_AnOldSchemaLogRestoresNothing;
var
   fn: string;
   db: TLogDatabase;
   repo: TLogRepository;
begin
   BeginTest('Test_Q113_AnOldSchemaLogRestoresNothing');
   fn := TempLog('schema3.db');
   SaveProgramMemories;
   try
      MakeTestContestLog(fn, ContestHandleOf(CQWPXCW), '');

      (* A ROW, then BACK TO SCHEMA 3 on disk through the shared downgrade
        (R4): the edited column goes, the row stays as a schema-3 build
        wrote it, user_version 3. *)
      db := TLogDatabase.Create;
      try
         db.Open(fn);
         repo := TLogRepository.Create(db);
         try
            repo.SaveMessage('CQ', 'CW', 'F3', 'WRITTEN BY SCHEMA 3', '');
            repo.Commit;
         finally
            repo.Free;
         end;
      finally
         db.Free;
      end;
      DowngradeTestLog(fn, 3, Low(LOG_V3_QSO_COLUMNS));

      db := TLogDatabase.Create;
      try
         db.OpenReadOnly(fn);
         CheckEquals(3, db.SchemaVersion, 'the fixture really is schema 3');
         CheckFalse(TestLogHasColumn(db, 'message', 'edited'), 'with no edited column');
      finally
         db.Free;
      end;

      Restart;
      db := TLogDatabase.Create;
      try
         db.Open(fn);
         CheckEquals(LOG_SCHEMA_VERSION, db.SchemaVersion, 'it opens and migrates');
         CheckTrue(TestLogHasColumn(db, 'message', 'edited'), 'gaining the edited column');
         repo := TLogRepository.Create(db);
         try
            CheckEquals(0, RestoreEditedMessageMemories(repo),
                        'and restores nothing: no row was marked an edit');
         finally
            repo.Free;
         end;
      finally
         db.Free;
      end;
      CheckEquals('5NN #', string(GetCQMemoryString(CW, F3)),
                  'CQ F3 is the contest''s default, not the old row');
   finally
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* ------------------------------------------------------------- helpers *)

procedure TOperatorCQMemoryTests.StartStore(const aLeaf: string);
begin
   (* WHATEVER AN EARLIER SUITE LEFT OPEN IS CLOSED WITHOUT A CAPTURE first,
     so nothing is written into a file that is not this test's. *)
   FSavedSilent := tSilentExport;
   tSilentExport := True;
   LogStoreClose;

   FTrw := TempLog(aLeaf + '.trw');
   FDb := LogDatabaseFileName(FTrw);
   (* A DATABASE-ONLY CONTEST: a log naming CQ WPX CW, with no .cfg and no
     .TRW beside it. *)
   MakeTestContestLog(FDb, ContestHandleOf(CQWPXCW), '');
   FSavedLogName := CharBufferText(TR4W_LOG_FILENAME);
   SetCharBuffer(TR4W_LOG_FILENAME, FTrw);

   (* WRITES WANTED: an immediate record and the close capture both stand
     down for a batch run, which is what tSilentExport says. *)
   tSilentExport := False;
end;

procedure TOperatorCQMemoryTests.StopStore;
begin
   tSilentExport := True;
   LogStoreClose;
   SetCharBuffer(TR4W_LOG_FILENAME, FSavedLogName);
   tSilentExport := FSavedSilent;
   ScrubTestLog(FDb);
end;

procedure TOperatorCQMemoryTests.CaptureTo(const aFileName: string);
var
   db: TLogDatabase;
   repo: TLogRepository;
begin
   db := TLogDatabase.Create;
   try
      db.Open(aFileName);
      repo := TLogRepository.Create(db);
      try
         CaptureMessageMemories(repo);
         repo.Commit;
      finally
         repo.Free;
      end;
   finally
      db.Free;
   end;
end;

function TOperatorCQMemoryTests.RestoreFrom(const aFileName: string): integer;
var
   db: TLogDatabase;
   repo: TLogRepository;
begin
   db := TLogDatabase.Create;
   try
      db.Open(aFileName);
      repo := TLogRepository.Create(db);
      try
         Result := RestoreEditedMessageMemories(repo);
      finally
         repo.Free;
      end;
   finally
      db.Free;
   end;
end;

function TOperatorCQMemoryTests.ReadMessageRow(const aFileName, aKind, aMode,
                                               aKeyId: string;
                                               out aText, aCaption: string;
                                               out aEdited: integer): boolean;
var
   db: TLogDatabase;
   q: TSQLQuery;
begin
   aText := '';
   aCaption := '';
   aEdited := -1;
   db := TLogDatabase.Create;
   try
      db.OpenReadOnly(aFileName);
      q := TSQLQuery.Create(nil);
      try
         q.DataBase := db.Connection;
         q.UsePrimaryKeyAsKey := False;
         q.SQL.Text := 'SELECT text, IFNULL(caption, ''''), edited FROM message ' +
                       'WHERE kind = :kind AND mode = :mode AND key_id = :key_id';
         q.ParamByName('kind').AsString := aKind;
         q.ParamByName('mode').AsString := aMode;
         q.ParamByName('key_id').AsString := aKeyId;
         q.Open;
         Result := not q.EOF;
         if Result then
            begin
            aText := q.Fields[0].AsString;
            aCaption := q.Fields[1].AsString;
            aEdited := q.Fields[2].AsInteger;
            end;
         q.Close;
      finally
         q.Free;
      end;
   finally
      db.Free;
   end;
end;

(* ---------------------------------------------- R2: durable when accepted *)

(* OK IN THE ALT-P EDITOR COMMITS THE EDIT -- R2 (2026-10-23). D7 wrote it to
   the .cfg the moment OK was pressed; Q113 kept it only at a clean close. The
   edit goes through ApplyAcceptedMessageEdit, which is what OK runs; a
   SECOND CONNECTION then reads the row while the program still holds the
   log open, and again after a close that captures NOTHING -- which is what a
   crash leaves. *)
procedure TOperatorCQMemoryTests.Test_R2_AnAcceptedEditIsCommittedWhenOKIsPressed;
var
   text, caption: string;
   edited: integer;
begin
   BeginTest('R2: an accepted memory edit is committed to the log when OK is pressed');
   SaveProgramMemories;
   StartStore('r2');
   try
      CheckTrue(LogStoreEnsureOpen, 'the store opens the database-only contest');
      if not LogStoreIsUsable then
         begin
         Exit;
         end;
      SetUpContest(CQWPXCW);

      CheckTrue(ApplyAcceptedMessageEdit('CQ CW MEMORY F3', 'R2 CQ TEXT', True, 'R2CAP'),
                'OK on a CQ memory reports it committed');
      CheckTrue(ApplyAcceptedMessageEdit('EX SSB MEMORY ALTF5', 'R2 EX TEXT', True, 'R2EXCAP'),
                'and on a Phone exchange memory under an Alt key');

      (* A SECOND CONNECTION, with the program's still open. *)
      CheckTrue(ReadMessageRow(FDb, 'CQ', 'CW', 'F3', text, caption, edited),
                'the CQ row is in the file');
      CheckEquals('R2 CQ TEXT', text, 'with its text');
      CheckEquals('R2CAP', caption, 'its caption, in the same row');
      CheckEquals(1, edited, 'and flagged edited');
      CheckTrue(ReadMessageRow(FDb, 'EX', 'PHONE', 'AltF5', text, caption, edited),
                'the EX row is in the file');
      CheckEquals('R2 EX TEXT', text, 'with its text');
      CheckEquals('R2EXCAP', caption, 'its caption');
      CheckEquals(1, edited, 'and flagged edited');

      (* A CRASH: the store goes away and NO close capture runs. *)
      tSilentExport := True;
      LogStoreClose;
      CheckTrue(ReadMessageRow(FDb, 'CQ', 'CW', 'F3', text, caption, edited),
                'after a close with no capture the row is still there');
      CheckEquals('R2 CQ TEXT', text, 'text');
      CheckEquals('R2CAP', caption, 'caption');
      CheckEquals(1, edited, 'edited');
   finally
      StopStore;
      RestoreProgramMemories;
   end;
end;

(* A COMMIT THAT FAILS IS NOT REPORTED AS SAVED -- Codex follow-up A
   (2026-10-23). The result was set before the commit, so a failed commit
   still answered True.

   THE FAILURE IS THE COMMIT ITSELF, not the write: a trigger on message
   inserts a row breaking a DEFERRED foreign key, which SQLite checks only at
   COMMIT. So the row is written inside the transaction and the commit is
   what refuses it. The key already holds a committed edit, so "no half
   pair" is checkable: the file must still hold the OLD text AND the OLD
   caption. The store's own policy must still fire -- the notice, once, and
   the store standing down -- and the edit stays in force for the session,
   which is exactly what False distinguishes from saved. *)
procedure TOperatorCQMemoryTests.Test_R2_ACommitThatFailsIsNotReportedSaved;
var
   db: TLogDatabase;
   text, caption: string;
   edited: integer;
begin
   BeginTest('R2: an accepted edit whose commit fails is reported NOT saved, and the file keeps the old row');
   SaveProgramMemories;
   StartStore('r2fail');
   try
      db := TLogDatabase.Create;
      try
         db.Open(FDb);
         db.Connection.ExecuteDirect(
            'INSERT INTO message (kind, mode, key_id, text, caption, edited) VALUES ' +
            '(''CQ'', ''CW'', ''F11'', ''OLD TEXT'', ''OLDCAP'', 1)');
         db.Connection.ExecuteDirect('CREATE TABLE commit_trap_parent (id INTEGER PRIMARY KEY)');
         db.Connection.ExecuteDirect(
            'CREATE TABLE commit_trap (parent_id INTEGER REFERENCES ' +
            'commit_trap_parent(id) DEFERRABLE INITIALLY DEFERRED)');
         db.Connection.ExecuteDirect(
            'CREATE TRIGGER commit_trap_on_insert AFTER INSERT ON message ' +
            'BEGIN INSERT INTO commit_trap (parent_id) VALUES (-1); END');
         db.Connection.ExecuteDirect(
            'CREATE TRIGGER commit_trap_on_update AFTER UPDATE ON message ' +
            'BEGIN INSERT INTO commit_trap (parent_id) VALUES (-1); END');
         db.Transaction.Commit;
      finally
         db.Free;
      end;

      GNotices := 0;
      GLastNotice := '';
      LogStoreFailureNotice := @TakeTheNotice;
      CheckTrue(LogStoreEnsureOpen, 'the store opens the log');

      CheckFalse(ApplyAcceptedMessageEdit('CQ CW MEMORY F11', 'NEW TEXT', True, 'NEWCAP'),
                 'a commit that fails is reported as NOT saved');
      CheckEquals(1, GNotices, 'the operator is told, once');
      CheckTrue(Pos('NOT BEING SAVED', GLastNotice) > 0, 'with the store''s own notice');
      CheckFalse(LogStoreIsUsable, 'and the store stands down, as for every failed write');
      CheckEquals('NEW TEXT', string(GetCQMemoryString(CW, F11)),
                  'the edit is in force for this session only');

      CheckTrue(ReadMessageRow(FDb, 'CQ', 'CW', 'F11', text, caption, edited),
                'the file still holds the key''s row');
      CheckEquals('OLD TEXT', text, 'its OLD text');
      CheckEquals('OLDCAP', caption, 'and its OLD caption -- no half-written pair');
      CheckEquals(1, edited, 'still flagged as the earlier edit');
   finally
      LogStoreFailureNotice := nil;
      LogStoreForgetFailureForTests;
      StopStore;
      RestoreProgramMemories;
   end;
end;

(* ------------------------------------- R3: the production open, in order *)

(* AN EDIT SURVIVES THE PROGRAM'S OWN REOPEN -- R3 (2026-10-23). A
   database-only contest is opened, edited, closed and reopened entirely
   through production routines: LogStoreApplyContestConfigWith (the body of
   LogStoreApplyContestConfig) sets the log's contest up and restores the
   edits, the edit is what OK runs, the close is LogStoreClose's capture, and
   the last default writer at startup -- UpdateSAndPF1Caption -- runs after.
   Only the contest set-up is the test's: FoundContest's effect on the
   memories and nothing else (SetUpTheLogsContest).

   WHAT IT CATCHES: the restore deleted from the replay, or moved before the
   set-up (the set-up then forgets the latch and writes its defaults), or a
   database-only contest that never reaches the set-up. *)
procedure TOperatorCQMemoryTests.Test_R3_AnEditSurvivesTheProductionReopen;
var
   contestNow: string;
   exF1Text: string;
begin
   BeginTest('R3: an edited memory survives the production close and reopen, after every default writer');
   SaveProgramMemories;
   StartStore('r3');
   try
      contestNow := CFGCommandValueAsString('CONTEST');
      CheckTrue((contestNow = '') or (contestNow = ContestId(NoContest)),
                'precondition: no contest is in force, so the open sets up the ' +
                'log''s own (found "' + contestNow + '")');
      ForgetMemoryStatementsOfOtherContests(NoContest);

      (* THE SESSION THAT EDITS. *)
      GSetUpCalls := 0;
      LogStoreApplyContestConfigWith(@SetUpTheLogsContest);
      CheckEquals(1, GSetUpCalls, 'the open set the contest up from the log');
      CheckEquals(ContestId(ContestHandleOf(CQWPXCW)), GSetUpContestId,
                  'and it was the log''s contest');
      CheckTrue(LogStoreIsUsable, 'the store is open');
      if not LogStoreIsUsable then
         begin
         Exit;
         end;
      CheckEquals('5NN #', string(GetCQMemoryString(CW, F3)), 'the set-up wrote its default');

      CheckTrue(ApplyAcceptedMessageEdit('CQ CW MEMORY F3', 'LIFE CQ', True, 'LIFECAP'),
                'CQ F3 edited');
      (* A CAPTION EDIT: the text is accepted as it stands. *)
      exF1Text := string(GetEXMemoryString(CW, F1));
      CheckTrue(ApplyAcceptedMessageEdit('EX CW MEMORY F1', AnsiString(exF1Text),
                                         True, 'MYF1'),
                'EX F1''s caption edited');

      (* THE PRODUCTION CLOSE, capture and all. *)
      LogStoreClose;

      (* THE NEXT RUN, before the log is read. *)
      ForgetMemoryStatementsOfOtherContests(NoContest);
      SetCQMemoryString(CW, F3, 'LEFT BY START-UP');
      SetCQCaptionMemoryString(CW, F3, '');
      SetEXCaptionMemoryString(CW, F1, 'LEFT BY START-UP');

      GSetUpCalls := 0;
      LogStoreApplyContestConfigWith(@SetUpTheLogsContest);
      CheckEquals(1, GSetUpCalls, 'the reopen set the contest up again');
      (* STARTUP'S LAST DEFAULT WRITER, after the log is applied
        (uProgramMain): the S&P F1 caption. *)
      UpdateSAndPF1Caption;

      CheckEquals('LIFE CQ', string(GetCQMemoryString(CW, F3)),
                  'the CQ edit survived the set-up');
      CheckEquals('LIFECAP', string(CQCaptionMemory[CW, F3]), 'with its caption');
      CheckEquals('MYF1', string(EXCaptionMemory[CW, F1]),
                  'the caption edit survived the last default writer');
      CheckEquals(exF1Text, string(GetEXMemoryString(CW, F1)), 'its text as accepted');
      CheckTrue(CQMemoryIsOperatorStated(CW, F3), 'and the edit is latched again');
      CheckEquals('5NN', string(GetEXMemoryString(CW, F3)),
                  'an unedited key is the contest''s default');
   finally
      StopStore;
      RestoreProgramMemories;
   end;
end;

(* ------------------------------------------------- R3: focused cases *)

(* CW AND PHONE ARE TWO ROWS. Distinct text on one key comes back distinct; a
   CW-only edit does not reach the Phone key; and a DIG edit is the DIGITAL
   row, recorded under DIGITAL only.
   CHANGED DELIBERATELY, issue #460 (NY4I, 2026-12-12): until then the
   accessors folded Digital into CW and this test pinned the DIG edit as the
   CW row. Digital is its own bank now. *)
procedure TOperatorCQMemoryTests.Test_R3_CWAndPhoneAreSeparateMemories;
var
   fn: string;
   text, caption: string;
   edited: integer;
begin
   BeginTest('R3: CW, Digital and Phone memories of one key are separate rows');
   fn := TempLog('cwphone.db');
   SaveProgramMemories;
   try
      MakeTestContestLog(fn, ContestHandleOf(CQWPXCW), '');
      SetUpContest(CQWPXCW);
      SetCQMemoryString(Phone, F4, '');
      SetCQMemoryString(Phone, F5, '');
      CheckTrue(TryApplyMessageCommand('CQ CW MEMORY F2', 'CW TWO'), 'CW F2');
      CheckTrue(TryApplyMessageCommand('CQ SSB MEMORY F2', 'PH TWO'), 'Phone F2');
      CheckTrue(TryApplyMessageCommand('CQ CW MEMORY F4', 'CW FOUR'), 'CW F4 only');
      CheckTrue(TryApplyMessageCommand('CQ DIG MEMORY F5', 'DIG FIVE'), 'DIG F5');
      CaptureTo(fn);

      CheckFalse(ReadMessageRow(fn, 'CQ', 'PHONE', 'F4', text, caption, edited),
                 'no Phone row for a key edited only in CW');
      CheckFalse(ReadMessageRow(fn, 'CQ', 'PHONE', 'F5', text, caption, edited),
                 'nor for a DIG edit');
      CheckTrue(ReadMessageRow(fn, 'CQ', 'DIGITAL', 'F5', text, caption, edited),
                'the DIG edit is the DIGITAL row');
      CheckEquals('DIG FIVE', text, 'holding its text');
      CheckEquals(1, edited, 'flagged edited');
      if ReadMessageRow(fn, 'CQ', 'CW', 'F5', text, caption, edited) then
         begin
         CheckTrue(text <> 'DIG FIVE', 'the CW row does not hold the DIG edit');
         end;

      ForgetMemoryStatementsOfOtherContests(NoContest);
      SetCQMemoryString(CW, F2, 'X');
      SetCQMemoryString(Phone, F2, 'X');
      SetCQMemoryString(CW, F4, 'X');
      SetCQMemoryString(Phone, F4, 'LEFT');
      SetCQMemoryString(CW, F5, 'X');
      SetCQMemoryString(Digital, F5, 'X');
      SetUpContest(CQWPXCW);
      CheckEquals(4, RestoreFrom(fn), 'four edits restored');
      CheckEquals('CW TWO', string(GetCQMemoryString(CW, F2)), 'CW F2');
      CheckEquals('PH TWO', string(GetCQMemoryString(Phone, F2)), 'Phone F2, not the CW text');
      CheckEquals('CW FOUR', string(GetCQMemoryString(CW, F4)), 'CW F4');
      CheckEquals('LEFT', string(GetCQMemoryString(Phone, F4)),
                  'Phone F4 untouched: CW is never restored into Phone');
      CheckEquals('DIG FIVE', string(GetCQMemoryString(Digital, F5)), 'DIG F5, read as DIG');
   finally
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* EVERY END OF EVERY KEY GROUP, BOTH BANKS, BOTH MODES -- F1/F12,
   ControlF1/ControlF12, AltF1/AltF12. The Ctrl and Alt codes are #124..#147,
   where a Char conversion through the code page lost them (MemoryKeyId).
   Each name is built by MessageMemoryCommand and must parse back to itself;
   text, caption and latch must come back through the log. *)
procedure TOperatorCQMemoryTests.Test_R3_EveryKeyRoundTripsInBothBanks;
const
   KEYS: array[0..5] of AnsiChar = (F1, F12, ControlF1, ControlF12, AltF1, AltF12);
   MODES: array[0..1] of ModeType = (CW, Phone);
var
   fn: string;
   b, m, k, n: integer;
   bank, parsedBank, isCaption: boolean;
   parsedMode: ModeType;
   parsedKey: AnsiChar;
   name: ShortString;
   tag: string;

   function TextOf(aBank, aMode: integer; aKey: AnsiChar): string;
   begin
      if aBank = 0 then
         begin
         Result := string(GetCQMemoryString(MODES[aMode], aKey));
         end
      else
         begin
         Result := string(GetEXMemoryString(MODES[aMode], aKey));
         end;
   end;

   function CaptionOf(aBank, aMode: integer; aKey: AnsiChar): string;
   begin
      if aBank = 0 then
         begin
         Result := string(CQCaptionMemory[MODES[aMode], aKey]);
         end
      else
         begin
         Result := string(EXCaptionMemory[MODES[aMode], aKey]);
         end;
   end;

   function LatchedOf(aBank, aMode: integer; aKey: AnsiChar): boolean;
   begin
      if aBank = 0 then
         begin
         Result := CQMemoryIsOperatorStated(MODES[aMode], aKey);
         end
      else
         begin
         Result := EXMemoryIsOperatorStated(MODES[aMode], aKey);
         end;
   end;

begin
   BeginTest('R3: F1/F12, Ctrl and Alt F1/F12 round-trip in both banks and modes');
   fn := TempLog('everykey.db');
   SaveProgramMemories;
   try
      MakeTestContestLog(fn, ContestHandleOf(CQWPXCW), '');
      SetUpContest(CQWPXCW);
      n := 0;
      for b := 0 to 1 do
         begin
         bank := b = 0;
         for m := Low(MODES) to High(MODES) do
            begin
            for k := Low(KEYS) to High(KEYS) do
               begin
               name := MessageMemoryCommand(bank, MODES[m], KEYS[k]);
               tag := string(name);
               CheckTrue(ParseMessageMemoryCommand(name, parsedBank, parsedMode,
                                                   parsedKey, isCaption),
                         tag + ' parses');
               CheckTrue((parsedBank = bank) and (parsedMode = MODES[m]) and
                         (parsedKey = KEYS[k]) and (not isCaption),
                         tag + ' parses back to its own bank, mode and key');
               CheckTrue(TryApplyMessageCommand(name, ShortString(AnsiString('T' + IntToStr(n)))),
                         tag + ' applies');
               CheckTrue(TryApplyMessageCommand(ShortString(AnsiString(tag + ' CAPTION')),
                                                ShortString(AnsiString('C' + IntToStr(n)))),
                         tag + ' CAPTION applies');
               Inc(n);
               end;
            end;
         end;
      CaptureTo(fn);

      ForgetMemoryStatementsOfOtherContests(NoContest);
      for m := Low(MODES) to High(MODES) do
         begin
         for k := Low(KEYS) to High(KEYS) do
            begin
            SetCQMemoryString(MODES[m], KEYS[k], '');
            SetCQCaptionMemoryString(MODES[m], KEYS[k], '');
            SetEXMemoryString(MODES[m], KEYS[k], '');
            SetEXCaptionMemoryString(MODES[m], KEYS[k], '');
            end;
         end;
      SetUpContest(CQWPXCW);
      CheckEquals(n, RestoreFrom(fn), 'every edited key restored');

      n := 0;
      for b := 0 to 1 do
         begin
         for m := Low(MODES) to High(MODES) do
            begin
            for k := Low(KEYS) to High(KEYS) do
               begin
               tag := string(MessageMemoryCommand(b = 0, MODES[m], KEYS[k]));
               CheckEquals('T' + IntToStr(n), TextOf(b, m, KEYS[k]), tag + ': text');
               CheckEquals('C' + IntToStr(n), CaptionOf(b, m, KEYS[k]), tag + ': caption');
               CheckTrue(LatchedOf(b, m, KEYS[k]), tag + ': latched');
               Inc(n);
               end;
            end;
         end;
   finally
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* A CAPTION-ONLY EDIT. The key's text is whatever it was at close, and comes
   back with the caption, as one statement. *)
procedure TOperatorCQMemoryTests.Test_R3_ACaptionOnlyEditRoundTrips;
var
   fn: string;
begin
   BeginTest('R3: a caption-only edit comes back, with the text the key had');
   fn := TempLog('caption.db');
   SaveProgramMemories;
   try
      MakeTestContestLog(fn, ContestHandleOf(CQWPXCW), '');
      SetUpContest(CQWPXCW);
      SetEXMemoryString(CW, F6, 'BEFORE');
      CheckTrue(TryApplyMessageCommand('EX CW MEMORY F6 CAPTION', 'CAPONLY'),
                'the caption alone is edited');
      CaptureTo(fn);

      ForgetMemoryStatementsOfOtherContests(NoContest);
      SetEXMemoryString(CW, F6, 'X');
      SetEXCaptionMemoryString(CW, F6, '');
      SetUpContest(CQWPXCW);
      CheckEquals(1, RestoreFrom(fn), 'one key restored');
      CheckEquals('CAPONLY', string(EXCaptionMemory[CW, F6]), 'its caption');
      CheckEquals('BEFORE', string(GetEXMemoryString(CW, F6)), 'and the text it had');
   finally
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* CAPTURED TWICE: a key edited, captured, then no longer edited (another
   contest set up) and emptied, captured again -- no edited row may remain
   to be restored. The close capture rewrites the table whole. *)
procedure TOperatorCQMemoryTests.Test_R3_AKeyNoLongerEditedLeavesNoEditedRow;
var
   fn: string;
   text, caption: string;
   edited: integer;
begin
   BeginTest('R3: a second capture leaves no edited row for a key no longer edited');
   fn := TempLog('twice.db');
   SaveProgramMemories;
   try
      MakeTestContestLog(fn, ContestHandleOf(CQWPXCW), '');
      SetUpContest(CQWPXCW);
      CheckTrue(TryApplyMessageCommand('CQ CW MEMORY F9', 'TEMP'), 'CQ F9 edited');
      CaptureTo(fn);
      CheckTrue(ReadMessageRow(fn, 'CQ', 'CW', 'F9', text, caption, edited),
                'the first capture holds the edit');
      CheckEquals(1, edited, 'flagged');

      ForgetMemoryStatementsOfOtherContests(ContestHandleOf(ARRLDXCW));
      SetCQMemoryString(CW, F9, '');
      CaptureTo(fn);
      CheckFalse(ReadMessageRow(fn, 'CQ', 'CW', 'F9', text, caption, edited),
                 'the second capture leaves no row for it');

      ForgetMemoryStatementsOfOtherContests(NoContest);
      SetCQMemoryString(CW, F9, 'LEFT');
      CheckEquals(0, RestoreFrom(fn), 'and nothing is restored');
      CheckEquals('LEFT', string(GetCQMemoryString(CW, F9)), 'the key is untouched');
   finally
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* A ROW THIS BUILD CANNOT NAME -- an unknown kind, mode or key -- is skipped,
   and the rows after it still restore. The bad rows sort FIRST
   (ORDER BY kind, mode, key_id), so a skip that stopped the walk would
   restore nothing. *)
procedure TOperatorCQMemoryTests.Test_R3_AnUnknownRowIsSkippedAndTheRestRestore;
var
   fn: string;
   db: TLogDatabase;
begin
   BeginTest('R3: an unknown kind, mode or key row is skipped and the valid rows restore');
   fn := TempLog('unknown.db');
   SaveProgramMemories;
   try
      MakeTestContestLog(fn, ContestHandleOf(CQWPXCW), '');
      db := TLogDatabase.Create;
      try
         db.Open(fn);
         db.Connection.ExecuteDirect(
            'INSERT INTO message (kind, mode, key_id, text, caption, edited) VALUES ' +
            '(''AA'', ''CW'', ''F1'', ''BAD KIND'', '''', 1), ' +
            '(''CQ'', ''BOGUS'', ''F1'', ''BAD MODE'', '''', 1), ' +
            '(''CQ'', ''CW'', ''AAA'', ''BAD KEY'', '''', 1), ' +
            '(''CQ'', ''CW'', ''F7'', ''GOOD'', ''GCAP'', 1)');
         db.Transaction.Commit;
      finally
         db.Free;
      end;

      ForgetMemoryStatementsOfOtherContests(NoContest);
      SetCQMemoryString(CW, F7, 'X');
      SetUpContest(CQWPXCW);
      CheckEquals(1, RestoreFrom(fn), 'only the valid row is restored');
      CheckEquals('GOOD', string(GetCQMemoryString(CW, F7)), 'its text');
      CheckEquals('GCAP', string(CQCaptionMemory[CW, F7]), 'its caption');
   finally
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* ------------------------------------- issue #460: the DIGITAL bank *)

(* A DIGITAL ROW THROUGH THE LOG: an edited Digital memory (text and caption)
   is captured under mode DIGITAL, flagged edited, and comes back -- latched --
   into the Digital row at the next open, after the row was emptied. An
   unedited Digital memory is captured too (edited = 0) and comes back
   unlatched: the Digital bank is restored whole, defaults included. *)
procedure TOperatorCQMemoryTests.Test_460_ADigitalRowRoundTripsThroughTheLog;
var
   fn: string;
   text, caption: string;
   edited: integer;
begin
   BeginTest('#460: a DIGITAL row round-trips through the log');
   fn := TempLog('digital.db');
   SaveProgramMemories;
   try
      MakeTestContestLog(fn, ContestHandleOf(CQWPXCW), '');
      SetUpContest(CQWPXCW);
      ClearMemoryRow(Digital);
      CheckTrue(TryApplyMessageCommand('CQ DIG MEMORY F3', 'DIG CQ'), 'DIG F3 text');
      CheckTrue(TryApplyMessageCommand('CQ DIG MEMORY F3 CAPTION', 'DCAP'), 'DIG F3 caption');
      SetEXMemoryString(Digital, AltF2, 'DIG DEFAULT');
      CaptureTo(fn);

      CheckTrue(ReadMessageRow(fn, 'CQ', 'DIGITAL', 'F3', text, caption, edited),
                'the edit is a DIGITAL row');
      CheckEquals('DIG CQ', text, 'its text');
      CheckEquals('DCAP', caption, 'its caption');
      CheckEquals(1, edited, 'flagged edited');
      CheckTrue(ReadMessageRow(fn, 'EX', 'DIGITAL', string(MemoryKeyId(AltF2)),
                               text, caption, edited),
                'the unedited Digital memory is a row too');
      CheckEquals('DIG DEFAULT', text, 'holding its text');
      CheckEquals(0, edited, 'not flagged edited');

      ForgetMemoryStatementsOfOtherContests(NoContest);
      SetCQMemoryString(Digital, F3, 'X');
      SetEXMemoryString(Digital, AltF2, 'X');
      SetUpContest(CQWPXCW);
      RestoreFrom(fn);
      CheckEquals('DIG CQ', string(GetCQMemoryString(Digital, F3)), 'Digital F3 restored');
      CheckEquals('DCAP', string(GetCQCaptionMemoryString(Digital, F3)), 'with its caption');
      CheckTrue(CQMemoryIsOperatorStated(Digital, F3), 'and latched');
      CheckEquals('DIG DEFAULT', string(GetEXMemoryString(Digital, AltF2)),
                  'the unedited Digital memory is restored');
      CheckFalse(EXMemoryIsOperatorStated(Digital, AltF2), 'unlatched');
   finally
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* CW AND DIGITAL ARE TWO BANKS: an edit of one key in each comes back to its
   own row, and neither row holds the other's text. *)
procedure TOperatorCQMemoryTests.Test_460_CWAndDigitalEditsDoNotLeak;
var
   fn: string;
   text, caption: string;
   edited: integer;
begin
   BeginTest('#460: CW and Digital edits of one key do not leak');
   fn := TempLog('cwdig.db');
   SaveProgramMemories;
   try
      MakeTestContestLog(fn, ContestHandleOf(CQWPXCW), '');
      SetUpContest(CQWPXCW);
      CheckTrue(TryApplyMessageCommand('CQ CW MEMORY F2', 'CW ONLY'), 'CW F2');
      CheckTrue(TryApplyMessageCommand('CQ DIG MEMORY F2', 'DIG ONLY'), 'DIG F2');
      CheckEquals('CW ONLY', string(GetCQMemoryString(CW, F2)), 'CW holds its own');
      CheckEquals('DIG ONLY', string(GetCQMemoryString(Digital, F2)), 'Digital holds its own');
      CaptureTo(fn);

      CheckTrue(ReadMessageRow(fn, 'CQ', 'CW', 'F2', text, caption, edited), 'a CW row');
      CheckEquals('CW ONLY', text, 'with the CW text');
      CheckTrue(ReadMessageRow(fn, 'CQ', 'DIGITAL', 'F2', text, caption, edited), 'a DIGITAL row');
      CheckEquals('DIG ONLY', text, 'with the Digital text');

      ForgetMemoryStatementsOfOtherContests(NoContest);
      SetCQMemoryString(CW, F2, 'X');
      SetCQMemoryString(Digital, F2, 'X');
      SetUpContest(CQWPXCW);
      RestoreFrom(fn);
      CheckEquals('CW ONLY', string(GetCQMemoryString(CW, F2)), 'CW restored to CW');
      CheckEquals('DIG ONLY', string(GetCQMemoryString(Digital, F2)), 'Digital restored to Digital');
   finally
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* THE SEEDING RULE: a log with no DIGITAL row seeds the Digital bank from
   the CW bank, unlatched; once captured, the log HAS Digital rows and the
   next open restores them as they stand -- a later CW change is not copied,
   and a key with no DIGITAL row is empty, not left over from before. *)
procedure TOperatorCQMemoryTests.Test_460_TheDigitalBankIsSeededOnceAndNeverOverwritten;
var
   fn: string;
   text, caption: string;
   edited: integer;
begin
   BeginTest('#460: the Digital bank is seeded from CW once, and never overwritten');
   fn := TempLog('seed.db');
   SaveProgramMemories;
   try
      MakeTestContestLog(fn, ContestHandleOf(CQWPXCW), '');
      ForgetMemoryStatementsOfOtherContests(NoContest);
      ClearMemoryRow(CW);
      ClearMemoryRow(Digital);
      SetCQMemoryString(CW, F1, 'SEED CQ');
      SetCQCaptionMemoryString(CW, F1, 'SCAP');
      SetEXMemoryString(CW, F2, 'SEED EX');
      SetCQMemoryString(Digital, F1, 'STALE');

      CheckEquals(0, RestoreFrom(fn), 'nothing edited to restore');
      CheckEquals('SEED CQ', string(GetCQMemoryString(Digital, F1)), 'seeded from CW');
      CheckEquals('SCAP', string(GetCQCaptionMemoryString(Digital, F1)), 'caption too');
      CheckEquals('SEED EX', string(GetEXMemoryString(Digital, F2)), 'the EX bank too');
      CheckFalse(CQMemoryIsOperatorStated(Digital, F1), 'a seed is not an operator statement');

      CaptureTo(fn);
      CheckTrue(ReadMessageRow(fn, 'CQ', 'DIGITAL', 'F1', text, caption, edited),
                'the seed is captured');
      CheckEquals(0, edited, 'not flagged edited');

      (* NEXT OPEN: CW has moved on; Digital must not follow it. *)
      SetCQMemoryString(CW, F1, 'LATER CW');
      SetCQMemoryString(Digital, F1, 'X');
      SetCQMemoryString(Digital, F3, 'STALE');
      RestoreFrom(fn);
      CheckEquals('SEED CQ', string(GetCQMemoryString(Digital, F1)),
                  'restored from its own row, not reseeded from CW');
      CheckEquals('', string(GetCQMemoryString(Digital, F3)),
                  'a key with no DIGITAL row is empty, not left over');
   finally
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* A .cfg / import NAME WITH THE MODE LETTER 'D' -- 'CQ DIG MEMORY ..' -- is
   the Digital row since #460 (it was the CW row). MessageMemoryCommand names
   a Digital memory 'DIG' and the name parses back to itself. *)
procedure TOperatorCQMemoryTests.Test_460_ACfgDKeyNamesTheDigitalRow;
var
   cqBank: boolean;
   mode: ModeType;
   key: AnsiChar;
   isCaption: boolean;
begin
   BeginTest('#460: a cfg D key names the Digital row');
   SaveProgramMemories;
   try
      CheckTrue(ParseMessageMemoryCommand('CQ DIG MEMORY ALTF3', cqBank, mode, key, isCaption),
                'parses');
      CheckTrue(cqBank, 'the CQ bank');
      CheckTrue(mode = Digital, 'the Digital row');
      CheckTrue(key = AltF3, 'Alt-F3');
      CheckFalse(isCaption, 'the text');

      CheckEquals('CQ DIG MEMORY ALTF3',
                  UpperCase(string(MessageMemoryCommand(True, Digital, AltF3))),
                  'the name of a Digital memory');
      CheckTrue(ParseMessageMemoryCommand(MessageMemoryCommand(False, Digital, ControlF4),
                                          cqBank, mode, key, isCaption),
                'and it parses back');
      CheckTrue((not cqBank) and (mode = Digital) and (key = ControlF4), 'to itself');

      SetEXCaptionMemoryString(CW, F4, 'CW CAP');
      CheckTrue(TryApplyMessageCommand('EX DIG MEMORY F4 CAPTION', 'DIG CAP'), 'applied');
      CheckEquals('DIG CAP', string(GetEXCaptionMemoryString(Digital, F4)), 'into Digital');
      CheckEquals('CW CAP', string(GetEXCaptionMemoryString(CW, F4)), 'CW untouched');
   finally
      RestoreProgramMemories;
   end;
end;

(* WHAT AN OLDER BUILD DOES WITH A DIGITAL ROW: its restore walks the edited
   rows and keeps one only when the mode string is one of its own names
   ('CW', 'PHONE'); anything else is warned about and skipped. That walk is
   still this build's CW/Phone walk, so this pins that a DIGITAL row never
   lands in the CW or Phone row through it. An older binary cannot be run
   here; the unknown-mode skip itself is pinned by
   Test_R3_AnUnknownRowIsSkippedAndTheRestRestore ('BOGUS'). NOTE: an older
   build's close capture rewrites the table with CW and Phone only, so it
   DELETES the DIGITAL rows; the next open under this build reseeds. *)
procedure TOperatorCQMemoryTests.Test_460_TheCWAndPhoneWalkSkipsADigitalRow;
var
   fn: string;
   db: TLogDatabase;
begin
   BeginTest('#460: the CW/Phone walk never applies a DIGITAL row');
   fn := TempLog('oldreader.db');
   SaveProgramMemories;
   try
      MakeTestContestLog(fn, ContestHandleOf(CQWPXCW), '');
      db := TLogDatabase.Create;
      try
         db.Open(fn);
         db.Connection.ExecuteDirect(
            'INSERT INTO message (kind, mode, key_id, text, caption, edited) VALUES ' +
            '(''CQ'', ''DIGITAL'', ''F6'', ''DIGITAL ROW'', '''', 1), ' +
            '(''CQ'', ''CW'', ''F7'', ''GOOD'', '''', 1)');
         db.Transaction.Commit;
      finally
         db.Free;
      end;

      ForgetMemoryStatementsOfOtherContests(NoContest);
      SetCQMemoryString(CW, F6, 'CW LEFT');
      SetCQMemoryString(Phone, F6, 'PHONE LEFT');
      SetUpContest(CQWPXCW);
      CheckEquals(2, RestoreFrom(fn), 'the CW row and the Digital row');
      CheckEquals('CW LEFT', string(GetCQMemoryString(CW, F6)), 'never into CW');
      CheckEquals('PHONE LEFT', string(GetCQMemoryString(Phone, F6)), 'never into Phone');
      CheckEquals('DIGITAL ROW', string(GetCQMemoryString(Digital, F6)), 'only into Digital');
      CheckEquals('GOOD', string(GetCQMemoryString(CW, F7)), 'the CW row restores');
   finally
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* ISSUE 464 -- THE DIGITAL MESSAGES THE FOUR RTTY CONTESTS STATE, through
   the log's own open: a log with no DIGITAL row is seeded from CW and then
   the contest's Digital defaults go over the copy. Pinned for each contest:
   the CQ line is a fresh line, no key holds the CW-style '^' or '>' (the
   engines key a '^' literally), NAQP and NA Sprint say no report anywhere
   and the other two say 599 once, and nothing is latched (a default is not an
   operator statement). *)
procedure TOperatorCQMemoryTests.Test_464_AFreshLogSeedsEachRTTYContestsDigitalBank;
const
   CONTESTS: array[0..3] of ContestType =
      (NAQSORTTY, NASPRINTRTTY, CQWPXRTTY, ARRL_RTTY_ROUNDUP);
var
   fn: string;
   i: integer;
   k: AnsiChar;
   txt, all: string;
   savedContest: TContestHandle;
   savedName, savedState: string;
begin
   BeginTest('#464: a fresh log seeds each RTTY contest''s Digital bank');
   SaveProgramMemories;
   savedContest := Contest;
   savedName := Settings.My.Name;
   savedState := Settings.My.State;
   try
      Settings.My.Name := 'TOM';
      Settings.My.State := 'FL';
      for i := Low(CONTESTS) to High(CONTESTS) do
         begin
         Contest := ContestHandleOf(CONTESTS[i]);
         fn := TempLog('rtty464_' + IntToStr(i) + '.db');
         try
            MakeTestContestLog(fn, ContestHandleOf(CONTESTS[i]), '');
            ForgetMemoryStatementsOfOtherContests(ContestHandleOf(CONTESTS[i]));
            ClearMemoryRow(CW);
            ClearMemoryRow(Digital);
            SetCQMemoryString(CW, F1, 'CQ^NA \ \ NA>');
            SetEXMemoryString(CW, F5, '@ DE \ 599 5');
            RestoreFrom(fn);

            CheckTrue(Pos(#13#10 + 'CQ ', string(GetCQMemoryString(Digital, F1))) = 1,
                      ContestId(ContestHandleOf(CONTESTS[i])) + ': CQ F1 is a fresh line then CQ');
            all := '';
            for k := F1 to AltF12 do
               begin
               txt := string(GetCQMemoryString(Digital, k)) + string(GetEXMemoryString(Digital, k));
               all := all + txt;
               CheckFalse(CQMemoryIsOperatorStated(Digital, k),
                          'a contest default is not an operator statement');
               CheckTrue(Pos('DE', txt) = 0, 'no DE in key ' + IntToStr(Ord(k)));
               end;
            all := all + string(Settings.Messages.CqExchangeDigital) +
                   string(Settings.Messages.SpExchangeDigital) +
                   string(Settings.Messages.RepeatSpExchangeDigital) +
                   string(Settings.Messages.QslDigital) +
                   string(Settings.Messages.QuickQslDigital) +
                   string(Settings.Messages.QsoBeforeDigital) +
                   string(Settings.Messages.CallOkNowDigital);
            CheckTrue(Pos('^', all) = 0, 'no ^ anywhere in the Digital set');
            CheckTrue(Pos('>', all) = 0, 'no > anywhere in the Digital set');
            CheckTrue(Pos('_', all) = 0, 'no _ anywhere in the Digital set');
            CheckTrue(string(Settings.Messages.CqExchangeDigital) <> '', 'a run exchange');
            CheckTrue(string(Settings.Messages.SpExchangeDigital) <> '', 'an S&P exchange');
            CheckTrue(string(Settings.Messages.RepeatSpExchangeDigital) <> '', 'a repeat');
            if CONTESTS[i] in [NAQSORTTY, NASPRINTRTTY] then
               begin
               CheckTrue(Pos('599', all) = 0, 'no RST where the contest sends none');
               end
            else
               begin
               CheckTrue(Pos('599', string(Settings.Messages.CqExchangeDigital)) > 0,
                         'the run exchange carries the report');
               CheckEquals(1, Length(string(Settings.Messages.CqExchangeDigital)) -
                  Length(StringReplace(string(Settings.Messages.CqExchangeDigital),
                                       '599', '', [rfReplaceAll])) - 2,
                  'the report is sent once');
               end;
            (* CW's own keys are not touched by the Digital set. *)
            CheckEquals('CQ^NA \ \ NA>', string(GetCQMemoryString(CW, F1)), 'CW F1 untouched');
            CheckEquals('@ DE \ 599 5', string(GetEXMemoryString(CW, F5)), 'CW EX F5 untouched');
         finally
            ScrubTestLog(fn);
         end;
         end;
   finally
      Contest := savedContest;
      Settings.My.Name := savedName;
      Settings.My.State := savedState;
      Settings.Messages.CqExchangeDigital := '';
      Settings.Messages.SpExchangeDigital := '';
      Settings.Messages.RepeatSpExchangeDigital := '';
      Settings.Messages.QslDigital := '';
      Settings.Messages.QuickQslDigital := '';
      Settings.Messages.QsoBeforeDigital := '';
      Settings.Messages.CallOkNowDigital := '';
      RestoreProgramMemories;
   end;
end;

(* A REOPENED LOG: an operator-edited Digital key (edited = 1) is exactly
   what he left; an UNEDITED key stored from an older default is the class's
   CURRENT default (a later change of a default reaches a log already seeded). *)
procedure TOperatorCQMemoryTests.Test_464_AnEditedDigitalRowSurvivesAndAnUneditedOneFollowsTheClass;
var
   fn: string;
   text, caption: string;
   edited: integer;
   savedContest: TContestHandle;
   fresh: string;
begin
   BeginTest('#464: an edited Digital row survives, an unedited one follows the class');
   SaveProgramMemories;
   savedContest := Contest;
   fn := TempLog('rtty464b.db');
   try
      Contest := ContestHandleOf(NAQSORTTY);
      MakeTestContestLog(fn, ContestHandleOf(NAQSORTTY), '');
      ForgetMemoryStatementsOfOtherContests(ContestHandleOf(NAQSORTTY));
      ClearMemoryRow(Digital);
      RestoreFrom(fn);
      fresh := string(GetCQMemoryString(Digital, F2));
      CheckTrue(fresh <> '', 'a seeded F2');

      CheckTrue(TryApplyMessageCommand('CQ DIG MEMORY F1', 'MY OWN CQ'), 'the edit');
      SetCQMemoryString(Digital, F2, 'AN OLDER DEFAULT');
      CaptureTo(fn);
      CheckTrue(ReadMessageRow(fn, 'CQ', 'DIGITAL', 'F1', text, caption, edited), 'F1 row');
      CheckEquals(1, edited, 'F1 stored edited');
      CheckTrue(ReadMessageRow(fn, 'CQ', 'DIGITAL', 'F2', text, caption, edited), 'F2 row');
      CheckEquals(0, edited, 'F2 stored unedited');
      CheckEquals('AN OLDER DEFAULT', text, 'with the older text');

      (* THE NEXT RUN OF THE PROGRAM. *)
      ForgetMemoryStatementsOfOtherContests(NoContest);
      SetCQMemoryString(Digital, F1, 'X');
      SetCQMemoryString(Digital, F2, 'X');
      ForgetMemoryStatementsOfOtherContests(ContestHandleOf(NAQSORTTY));
      RestoreFrom(fn);
      CheckEquals('MY OWN CQ', string(GetCQMemoryString(Digital, F1)),
                  'the operator''s CQ is what he left');
      CheckTrue(CQMemoryIsOperatorStated(Digital, F1), 'and latched');
      CheckEquals(fresh, string(GetCQMemoryString(Digital, F2)),
                  'an unedited key follows the class''s current default');
      CheckFalse(CQMemoryIsOperatorStated(Digital, F2), 'unlatched');
   finally
      Contest := savedContest;
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* A CONTEST THAT STATES NO DIGITAL MESSAGES (a CW contest) keeps issue 460's
   plain copy of the CW bank, and its Digital OTHER messages stay empty, so
   every Enter path falls back to the CW text as it always did. *)
procedure TOperatorCQMemoryTests.Test_464_ACWContestsDigitalBankStaysTheCWCopy;
var
   fn: string;
   savedContest: TContestHandle;
begin
   BeginTest('#464: a CW contest''s Digital bank stays the CW copy');
   SaveProgramMemories;
   savedContest := Contest;
   fn := TempLog('rtty464c.db');
   try
      Contest := ContestHandleOf(CQWPXCW);
      MakeTestContestLog(fn, ContestHandleOf(CQWPXCW), '');
      ForgetMemoryStatementsOfOtherContests(ContestHandleOf(CQWPXCW));
      ClearMemoryRow(CW);
      ClearMemoryRow(Digital);
      SetCQMemoryString(CW, F1, 'SEED CQ');
      Settings.Messages.CqExchangeDigital := 'LEFT BY A PRIOR CONTEST';
      RestoreFrom(fn);
      CheckEquals('SEED CQ', string(GetCQMemoryString(Digital, F1)), 'the CW copy');
      CheckEquals('', string(Settings.Messages.CqExchangeDigital),
                  'a contest with none leaves nothing of another''s');
   finally
      Contest := savedContest;
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* AN OPERATOR-STATED DIGITAL OTHER MESSAGE is not rewritten by the contest's
   default when the log reopens. *)
procedure TOperatorCQMemoryTests.Test_464_AStatedDigitalOtherMessageSurvivesTheRestore;
var
   fn: string;
   savedContest: TContestHandle;
begin
   BeginTest('#464: a stated Digital other message survives the restore');
   SaveProgramMemories;
   savedContest := Contest;
   fn := TempLog('rtty464d.db');
   try
      Contest := ContestHandleOf(NAQSORTTY);
      MakeTestContestLog(fn, ContestHandleOf(NAQSORTTY), '');
      ForgetMemoryStatementsOfOtherContests(ContestHandleOf(NAQSORTTY));
      Settings.Messages.CqExchangeDigital := 'MY EXCHANGE';
      Settings.SetCommandStated('CQ DIG EXCHANGE', True);
      ClearMemoryRow(Digital);
      RestoreFrom(fn);
      CheckEquals('MY EXCHANGE', string(Settings.Messages.CqExchangeDigital),
                  'the stated message stands');
      CheckTrue(string(Settings.Messages.SpExchangeDigital) <> '',
                'an unstated one takes the contest''s default');
   finally
      Settings.SetCommandStated('CQ DIG EXCHANGE', False);
      Settings.Messages.CqExchangeDigital := '';
      Settings.Messages.SpExchangeDigital := '';
      Contest := savedContest;
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* RESTORE, CAPTURE, REOPEN: a restored edit is latched, so the next capture
   flags it edited again and the next open restores it again. *)
procedure TOperatorCQMemoryTests.Test_R3_ARestoredEditIsCapturedAsAnEditAgain;
var
   fn: string;
   db: TLogDatabase;
   text, caption: string;
   edited: integer;
begin
   BeginTest('R3: a restored edit is captured as an edit again');
   fn := TempLog('again.db');
   SaveProgramMemories;
   try
      MakeTestContestLog(fn, ContestHandleOf(CQWPXCW), '');
      db := TLogDatabase.Create;
      try
         db.Open(fn);
         db.Connection.ExecuteDirect(
            'INSERT INTO message (kind, mode, key_id, text, caption, edited) VALUES ' +
            '(''EX'', ''CW'', ''F8'', ''FLAGGED'', ''FCAP'', 1)');
         db.Transaction.Commit;
      finally
         db.Free;
      end;

      ForgetMemoryStatementsOfOtherContests(NoContest);
      SetUpContest(CQWPXCW);
      CheckEquals(1, RestoreFrom(fn), 'restored');
      CaptureTo(fn);
      CheckTrue(ReadMessageRow(fn, 'EX', 'CW', 'F8', text, caption, edited),
                'the capture after a restore keeps the row');
      CheckEquals('FLAGGED', text, 'its text');
      CheckEquals(1, edited, 'and flags it edited');

      ForgetMemoryStatementsOfOtherContests(NoContest);
      SetEXMemoryString(CW, F8, 'X');
      SetUpContest(CQWPXCW);
      CheckEquals(1, RestoreFrom(fn), 'so the next open restores it again');
      CheckEquals('FLAGGED', string(GetEXMemoryString(CW, F8)), 'with its text');
   finally
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* NY4I, 2026-11-26: the default CW messages send 5NN, and "in an RTTY
  contest, you should always send 599". Every registered contest is asked, so
  one that gains or loses 599 is named here. AN RTTY CONTEST ADDED LATER MUST
  BE ADDED TO THIS LIST AS WELL AS STATING IT ON ITS CLASS. *)
procedure TOperatorCQMemoryTests.Test_OnlyTheRTTYContestsReport599;
const
   RTTY_CONTESTS: array[0..5] of string =
      ('ARRL-RTTY', 'CQ-WPX-RTTY', 'CQ-WW-RTTY', 'RUS-WW-DIGI', 'URC-DX-RTTY',
       'BARTG-RTTY');
var
   handles: TContestHandleList;
   i, j: integer;
   id: string;
   expected: string;
   found: integer;
begin
   BeginTest('Test_OnlyTheRTTYContestsReport599');
   handles := KnownContests;
   found := 0;
   for i := 0 to High(handles) do
      begin
      id := string(ContestId(handles[i]));
      expected := CW_DEFAULT_REPORT;
      for j := Low(RTTY_CONTESTS) to High(RTTY_CONTESTS) do
         begin
         if SameText(id, RTTY_CONTESTS[j]) then
            begin
            expected := RTTY_DEFAULT_REPORT;
            Inc(found);
            end;
         end;
      CheckEquals(expected,
                  ContestDefaultSignalReport(ContestIdentity(handles[i])), id);
      end;
   CheckEquals(Length(RTTY_CONTESTS), found, 'every listed contest is registered');
   CheckEquals('5NN', ContestDefaultSignalReport(nil), 'no contest');
end;

(* The three writers put the report they are given into every default message
  that carries one. *)
procedure TOperatorCQMemoryTests.Test_TheDefaultMessagesSendTheReportGiven;

   procedure CheckMessages(const aWhich, aCQ, aSP, aRepeat, aMemoryF3: string);
   begin
      CheckEquals(aCQ, string(Settings.Messages.CqExchangeCw), aWhich + ' CQ exchange');
      CheckEquals(aSP, string(Settings.Messages.SpExchangeCw), aWhich + ' S&P exchange');
      CheckEquals(aRepeat, string(Settings.Messages.RepeatSpExchangeCw),
                  aWhich + ' repeat S&P exchange');
      CheckEquals(aMemoryF3, string(GetEXMemoryString(CW, F3)), aWhich + ' exchange F3');
   end;

begin
   BeginTest('Test_TheDefaultMessagesSendTheReportGiven');
   SaveProgramMemories;
   try
      SetUpRSTMyZoneExchange('5', False, RTTY_DEFAULT_REPORT);
      CheckMessages('zone', ' 599 5', ' 599 5', ' 599 5 5', '599');
      SetUpRSTQSONumberExchange(RTTY_DEFAULT_REPORT);
      CheckMessages('serial', ' 599 #', ' 599 #', ' 599 #', '599');
      CheckEquals('599 #', string(GetCQMemoryString(CW, F3)), 'serial CQ F3');
      CheckEquals('@ DE \ 599 #', string(GetEXMemoryString(CW, F5)), 'serial exchange F5');
      SetUpRSTQSONumberExchange(CW_DEFAULT_REPORT);
      CheckMessages('serial CW', ' 5NN #', ' 5NN #', ' 5NN #', '5NN');
      (* The state sent depends on the session, so only the report is pinned. *)
      SetUpRSTLocationExchange(RTTY_DEFAULT_REPORT, SentMyState);
      CheckEquals(1, Pos(' 599 ', string(Settings.Messages.CqExchangeCw)), 'state CQ exchange');
      CheckEquals(1, Pos('~ %599 ', string(Settings.Messages.SpExchangeCw)), 'state S&P exchange');
      CheckEquals('599', string(GetEXMemoryString(CW, F3)), 'state exchange F3');
      CheckEquals(0, Pos('5NN', string(GetCQMemoryString(CW, F3)) +
                                string(GetEXMemoryString(CW, F5)) +
                                string(Settings.Messages.RepeatSpExchangeCw)),
                  'no 5NN anywhere in the RTTY state messages');
   finally
      RestoreProgramMemories;
   end;
end;

(* EVERY SLOT READS, EMPTY AND SET, AND A KEY OR MODE OUTSIDE THE ARRAY READS
  '' (2026-12-07). An access violation was seen once inside GetCQMemoryString
  -- the copy of a slot's string faulted on a bad pointer -- and the EX getter
  had no guard at all, so a key outside F1..AltF12 read a pointer out of the
  global beside the array. This walks all 36 keys of both rows of both banks,
  through the getters, after clearing and after a set. *)
procedure TOperatorCQMemoryTests.Test_EveryMemorySlotReadsAndAStrayKeyReadsEmpty;
const
   STRAY_KEYS: array[0..4] of integer = (0, 63, 111, 148, 255);
var
   m: ModeType;
   key: AnsiChar;
   i: integer;
   expected: AnsiString;
   slots: integer;
begin
   BeginTest('Test_EveryMemorySlotReadsAndAStrayKeyReadsEmpty');
   SaveProgramMemories;
   try
      for m := CW to Phone do
         begin
         for key := F1 to AltF12 do
            begin
            CQMemory[m, key] := '';
            EXMemory[m, key] := '';
            end;
         end;

      (* CHANGED DELIBERATELY, issue #460: Digital is a row of its own, so it
        is walked like CW and Phone (it was skipped as a fold of CW). *)
      slots := 0;
      for m := CW to Phone do
         begin
         for key := F1 to AltF12 do
            begin
            CheckEquals('', string(GetCQMemoryString(m, key)),
                        'fresh CQ ' + IntToStr(Ord(m)) + '/' + IntToStr(Ord(key)));
            CheckEquals('', string(GetEXMemoryString(m, key)),
                        'fresh EX ' + IntToStr(Ord(m)) + '/' + IntToStr(Ord(key)));

            expected := AnsiString('M' + IntToStr(Ord(m)) + 'K' + IntToStr(Ord(key)));
            SetCQMemoryString(m, key, 'CQ' + expected);
            SetEXMemoryString(m, key, 'EX' + expected);
            CheckTrue(GetCQMemoryString(m, key) = 'CQ' + expected,
                      'set CQ ' + string(expected));
            CheckTrue(GetEXMemoryString(m, key) = 'EX' + expected,
                      'set EX ' + string(expected));
            Inc(slots);
            end;
         end;
      CheckEquals(108, slots, 'three rows of 36 keys, each in both banks');

      (* Digital reads its OWN row (issue #460; it read CW's), FM the Phone
        row, as it always did. *)
      CheckTrue(GetCQMemoryString(Digital, F3) <> GetCQMemoryString(CW, F3), 'Digital is not CW');
      CheckTrue(GetCQMemoryString(Digital, F3) = 'CQM' + AnsiString(IntToStr(Ord(Digital))) + 'K' +
                AnsiString(IntToStr(Ord(F3))), 'Digital reads its own row');
      CheckTrue(GetEXMemoryString(FM, AltF4) = GetEXMemoryString(Phone, AltF4), 'FM is Phone');

      for i := Low(STRAY_KEYS) to High(STRAY_KEYS) do
         begin
         CheckEquals('', string(GetCQMemoryString(CW, AnsiChar(STRAY_KEYS[i]))),
                     'CQ key #' + IntToStr(STRAY_KEYS[i]) + ' is outside the array');
         CheckEquals('', string(GetEXMemoryString(CW, AnsiChar(STRAY_KEYS[i]))),
                     'EX key #' + IntToStr(STRAY_KEYS[i]) + ' is outside the array');
         end;
      CheckEquals('', string(GetCQMemoryString(Both, F1)), 'CQ mode Both has no row');
      CheckEquals('', string(GetEXMemoryString(NoMode, F1)), 'EX mode NoMode has no row');
   finally
      RestoreProgramMemories;
   end;
end;

(* ISSUE #445: NOTHING OUTSIDE THE TABLE REACHES A SLOT. An access violation
  in GetCQMemoryString was seen in a field log; one explanation is a write
  with a key or mode outside [CW..Phone, F1..AltF12], which with range
  checking off lands in a neighbouring global. This fills EVERY slot of all
  four arrays (all three rows) with its own
  sentinel, then sends every public setter and latch a key outside the table
  in every mode, and a legal plain, Ctrl or Alt key in a mode with no row
  (Both, NoMode). Every getter must answer '' / False, and afterwards every
  slot and every latch must be exactly what it was. Then: Digital writes its
  own row (issue #460) and FM the Phone row, and nothing else. *)
procedure TOperatorCQMemoryTests.Test_445_NoProbeOutsideTheTableTouchesASlot;
const
   STRAY_KEYS: array[0..9] of integer = (0, 1, 12, 63, 100, 111, 148, 160, 200, 255);
   BANK_KEYS: array[0..5] of integer =
      (Ord(F1), Ord(F12), Ord(ControlF1), Ord(ControlF12), Ord(AltF1), Ord(AltF12));
   NO_ROW_MODES: array[0..1] of ModeType = (Both, NoMode);
var
   m: ModeType;
   key: AnsiChar;
   i, j: integer;
   probes: integer;
   savedLevel: Log4D.TLogLevel;
   cqStated: array[CW..Phone, F1..AltF12] of boolean;
   exStated: array[CW..Phone, F1..AltF12] of boolean;

   function Sentinel(const aBank: string; aMode: ModeType; aKey: AnsiChar): AnsiString;
   begin
      Result := AnsiString(aBank + ' ' + IntToStr(Ord(aMode)) + ' ' + IntToStr(Ord(aKey)));
   end;

   function Where(aMode: ModeType; aKey: AnsiChar): string;
   begin
      Result := 'mode ' + IntToStr(Ord(aMode)) + ' key #' + IntToStr(Ord(aKey));
   end;

   procedure Probe(aMode: ModeType; aKey: AnsiChar);
   begin
      SetCQMemoryString(aMode, aKey, 'PLANTED');
      SetEXMemoryString(aMode, aKey, 'PLANTED');
      SetCQCaptionMemoryString(aMode, aKey, 'PLANTED');
      SetEXCaptionMemoryString(aMode, aKey, 'PLANTED');
      SetContestDefaultCQMemoryString(aMode, aKey, 'PLANTED');
      SetContestDefaultEXMemoryString(aMode, aKey, 'PLANTED');
      SetContestDefaultEXCaptionMemoryString(aMode, aKey, 'PLANTED');
      NoteCQMemoryStatedByOperator(aMode, aKey);
      NoteEXMemoryStatedByOperator(aMode, aKey);

      CheckTrue(GetCQMemoryString(aMode, aKey) = '', 'CQ text reads empty: ' + Where(aMode, aKey));
      CheckTrue(GetEXMemoryString(aMode, aKey) = '', 'EX text reads empty: ' + Where(aMode, aKey));
      CheckTrue(GetCQCaptionMemoryString(aMode, aKey) = '',
                'CQ caption reads empty: ' + Where(aMode, aKey));
      CheckTrue(GetEXCaptionMemoryString(aMode, aKey) = '',
                'EX caption reads empty: ' + Where(aMode, aKey));
      CheckFalse(CQMemoryIsOperatorStated(aMode, aKey), 'CQ latch reads False: ' + Where(aMode, aKey));
      CheckFalse(EXMemoryIsOperatorStated(aMode, aKey), 'EX latch reads False: ' + Where(aMode, aKey));
      Inc(probes);
   end;

begin
   BeginTest('Test_445_NoProbeOutsideTheTableTouchesASlot');
   SaveProgramMemories;
   savedLevel := uAppLogger.logger.Level;
   (* Each refused probe logs an Error by design; hundreds of them say nothing
     the checks below do not. *)
   uAppLogger.logger.Level := Log4D.Fatal;
   try
      (* Every row through the four public setters. CHANGED DELIBERATELY,
        issue #460: the Digital row was written raw here because no setter
        reached it (Digital folded into CW); it is a row of its own now. *)
      for m := CW to Phone do
         begin
         for key := F1 to AltF12 do
            begin
            SetCQMemoryString(m, key, Sentinel('CQ', m, key));
            SetEXMemoryString(m, key, Sentinel('EX', m, key));
            SetCQCaptionMemoryString(m, key, Sentinel('CQCAP', m, key));
            SetEXCaptionMemoryString(m, key, Sentinel('EXCAP', m, key));
            cqStated[m, key] := CQMemoryIsOperatorStated(m, key);
            exStated[m, key] := EXMemoryIsOperatorStated(m, key);
            end;
         end;

      probes := 0;
      for m := Low(ModeType) to High(ModeType) do
         begin
         for i := Low(STRAY_KEYS) to High(STRAY_KEYS) do
            begin
            Probe(m, AnsiChar(STRAY_KEYS[i]));
            end;
         end;
      for j := Low(NO_ROW_MODES) to High(NO_ROW_MODES) do
         begin
         for i := Low(BANK_KEYS) to High(BANK_KEYS) do
            begin
            Probe(NO_ROW_MODES[j], AnsiChar(BANK_KEYS[i]));
            end;
         end;
      CheckEquals(72, probes, 'ten stray keys in six modes, six bank keys in two');

      for m := CW to Phone do
         begin
         for key := F1 to AltF12 do
            begin
            CheckTrue(CQMemory[m, key] = Sentinel('CQ', m, key), 'CQ slot unchanged: ' + Where(m, key));
            CheckTrue(EXMemory[m, key] = Sentinel('EX', m, key), 'EX slot unchanged: ' + Where(m, key));
            CheckTrue(CQCaptionMemory[m, key] = Sentinel('CQCAP', m, key),
                      'CQ caption slot unchanged: ' + Where(m, key));
            CheckTrue(EXCaptionMemory[m, key] = Sentinel('EXCAP', m, key),
                      'EX caption slot unchanged: ' + Where(m, key));
            CheckTrue(CQMemoryIsOperatorStated(m, key) = cqStated[m, key],
                      'CQ latch unchanged: ' + Where(m, key));
            CheckTrue(EXMemoryIsOperatorStated(m, key) = exStated[m, key],
                      'EX latch unchanged: ' + Where(m, key));
            end;
         end;

      (* Every legal slot reads back through the public getters, captions
        included. Digital reads its own row (issue #460; it read CW's). *)
      for key := F1 to AltF12 do
         begin
         CheckTrue(GetCQMemoryString(CW, key) = Sentinel('CQ', CW, key), 'CQ CW ' + Where(CW, key));
         CheckTrue(GetEXMemoryString(Phone, key) = Sentinel('EX', Phone, key),
                   'EX Phone ' + Where(Phone, key));
         CheckTrue(GetCQCaptionMemoryString(Phone, key) = Sentinel('CQCAP', Phone, key),
                   'CQ caption Phone ' + Where(Phone, key));
         CheckTrue(GetEXCaptionMemoryString(CW, key) = Sentinel('EXCAP', CW, key),
                   'EX caption CW ' + Where(CW, key));
         CheckTrue(GetCQCaptionMemoryString(Digital, key) = Sentinel('CQCAP', Digital, key),
                   'Digital reads its own caption ' + Where(Digital, key));
         CheckTrue(GetEXCaptionMemoryString(FM, key) = Sentinel('EXCAP', Phone, key),
                   'FM reads the Phone caption ' + Where(FM, key));
         end;

      (* EACH WRITE TOUCHES ONE SLOT: Digital its own row (issue #460 -- it
        wrote the CW row until then, and this pinned that), FM the Phone row. *)
      SetCQMemoryString(Digital, F5, 'OWN DIGITAL');
      CheckTrue(CQMemory[Digital, F5] = 'OWN DIGITAL', 'Digital writes the Digital row');
      CheckTrue(CQMemory[CW, F5] = Sentinel('CQ', CW, F5), 'and never the CW row');
      CheckTrue(CQMemory[Phone, F5] = Sentinel('CQ', Phone, F5), 'nor the Phone row');
      SetEXCaptionMemoryString(FM, AltF2, 'FOLD FM');
      CheckTrue(EXCaptionMemory[Phone, AltF2] = 'FOLD FM', 'FM writes the Phone row');
      CheckTrue(EXCaptionMemory[CW, AltF2] = Sentinel('EXCAP', CW, AltF2), 'and not the CW row');
      CheckTrue(EXCaptionMemory[Phone, AltF1] = Sentinel('EXCAP', Phone, AltF1), 'nor its neighbour');
      CheckTrue(EXCaptionMemory[Phone, AltF3] = Sentinel('EXCAP', Phone, AltF3), 'on either side');
   finally
      uAppLogger.logger.Level := savedLevel;
      RestoreProgramMemories;
   end;
end;

(* EVERY FUNCTION-KEY CODE REACHES ITS OWN MEMORY (2026-12-07, NY4I's bench).
  Ctrl-F5..Ctrl-F12 (#128..#135), every Alt-F key (#136..#147) and the keypad
  memories mapped to them sent NOTHING: MainUnit.ProcessFuntionKeys passed the
  code as a Char -- a WideChar in this tree -- through SendFunctionKeyMessage,
  and the implicit WideChar -> AnsiChar conversion at the getter went through
  DefaultSystemCodePage, which is UTF-8 in the program, and turned every code
  from #128 up into '?' (#63). tr4w.log said so: "key #63 ... is outside
  F1..AltF12 -- ignored".

  Two halves. At RUN TIME every code 112..147 goes, as the integer the
  keyboard delivers, through AnsiChar(code) -- what ProcessFuntionKeys does --
  into FunctionKeyMemoryText, the selection SendFunctionKeyMessage sends, and
  must come back with the text set for that slot: CW and Phone (and FM, which
  reads Phone), CQ and exchange. At COMPILE TIME the typed procedure variables
  below pin the chain's signatures to AnsiChar: put a Char back on any of them
  and this unit does not compile (FPC refuses a Char routine for an AnsiChar
  procedure type -- checked with a probe, 2026-12-07). The run-time half alone
  cannot fail on the old chain, because the helper is new. *)
type
   TFunctionKeySend = procedure(Key: AnsiChar; OpMode: OpModeType);
   TExchangeFunctionKeySend = procedure(ExtendedKey: AnsiChar);
   TFunctionKeyText = function(aKey: AnsiChar; aMode: ModeType; aOpMode: OpModeType): AnsiString;
   TFunctionKeyName = function(Key: AnsiChar): string;
   TFunctionKeyStamp = procedure(Key: AnsiChar);

procedure TOperatorCQMemoryTests.Test_EveryFunctionKeyCodeReachesItsMemory;
const
   (* The codes that were lost, named, on top of the full walk: both ends of
     Ctrl-F5..Ctrl-F12 and both ends of the Alt row. *)
   NAMED_CODES: array[0..3] of integer = (128, 135, 136, 147);
   MODES: array[0..1] of ModeType = (CW, Phone);
var
   sendPin: TFunctionKeySend;
   exchangePin: TExchangeFunctionKeySend;
   textPin: TFunctionKeyText;
   namePin: TFunctionKeyName;
   stampPin: TFunctionKeyStamp;
   code, m, i: integer;
   keyCode: AnsiChar;
   slots: integer;

   function TextFor(aBank: string; aMode: ModeType; aCode: integer): AnsiString;
   begin
      Result := AnsiString(aBank + ' M' + IntToStr(Ord(aMode)) + ' K' + IntToStr(aCode));
   end;

begin
   BeginTest('every function-key code 112..147 reaches its own memory under UTF-8');

   (* The compile-time half. Assigned so the compiler checks them, and read
     so it does not call them unused. *)
   sendPin := SendFunctionKeyMessage;
   exchangePin := ProcessExchangeFunctionKey;
   textPin := FunctionKeyMemoryText;
   namePin := KeyId;
   stampPin := KeyStamp;
   CheckTrue(Assigned(sendPin) and Assigned(exchangePin) and Assigned(textPin) and
             Assigned(namePin) and Assigned(stampPin),
             'the chain is typed AnsiChar end to end');

   (* THE PREMISE: the program runs with UTF-8 as its code page, and so must
     this binary, or a WideChar conversion here would not lose what it lost
     there (uTestSettingValueWidth.Test_TheTestProgramDecodesAsUTF8). *)
   CheckEquals(65001, integer(DefaultSystemCodePage), 'DefaultSystemCodePage');

   SaveProgramMemories;
   try
      for m := Low(MODES) to High(MODES) do
         begin
         for code := Ord(F1) to Ord(AltF12) do
            begin
            SetCQMemoryString(MODES[m], AnsiChar(code), TextFor('CQ', MODES[m], code));
            SetEXMemoryString(MODES[m], AnsiChar(code), TextFor('EX', MODES[m], code));
            end;
         end;

      slots := 0;
      for m := Low(MODES) to High(MODES) do
         begin
         for code := Ord(F1) to Ord(AltF12) do
            begin
            keyCode := AnsiChar(code);   (* as MainUnit.ProcessFuntionKeys converts it *)
            CheckEquals(code, Ord(keyCode), 'the key code survives AnsiChar(' + IntToStr(code) + ')');
            CheckTrue(FunctionKeyMemoryText(keyCode, MODES[m], CQOpMode) = TextFor('CQ', MODES[m], code),
                      'CQ memory of key #' + IntToStr(code) + ' mode ' + IntToStr(Ord(MODES[m])));
            CheckTrue(FunctionKeyMemoryText(keyCode, MODES[m], SearchAndPounceOpMode) = TextFor('EX', MODES[m], code),
                      'EX memory of key #' + IntToStr(code) + ' mode ' + IntToStr(Ord(MODES[m])));
            Inc(slots);
            end;
         end;
      CheckEquals(72, slots, '36 keys in each of two modes');

      for i := Low(NAMED_CODES) to High(NAMED_CODES) do
         begin
         code := NAMED_CODES[i];
         keyCode := AnsiChar(code);
         CheckTrue(FunctionKeyMemoryText(keyCode, CW, CQOpMode) = TextFor('CQ', CW, code),
                   'CW CQ key #' + IntToStr(code));
         CheckTrue(FunctionKeyMemoryText(keyCode, CW, SearchAndPounceOpMode) = TextFor('EX', CW, code),
                   'CW EX key #' + IntToStr(code));
         CheckTrue(FunctionKeyMemoryText(keyCode, Phone, CQOpMode) = TextFor('CQ', Phone, code),
                   'Phone CQ key #' + IntToStr(code));
         CheckTrue(FunctionKeyMemoryText(keyCode, FM, SearchAndPounceOpMode) = TextFor('EX', Phone, code),
                   'FM reads the Phone EX memory of key #' + IntToStr(code));
         CheckTrue(KeyId(keyCode) <> '', 'key #' + IntToStr(code) + ' has a name');
         end;
   finally
      RestoreProgramMemories;
   end;
end;

(* THE 255-BYTE LIMIT IS GONE, AND A MEMORY IS STILL BYTES (2026-12-07). The
  accessors were ShortString; they are AnsiString. A '<84>' escape is ONE byte,
  #132 -- the CPU keyer keys that byte as an accented letter -- which is why
  the accessors are not UTF-16 `string`. *)
procedure TOperatorCQMemoryTests.Test_AMemoryLongerThan255BytesRoundTrips;
var
   long: AnsiString;
   i: integer;
   got: AnsiString;
begin
   BeginTest('Test_AMemoryLongerThan255BytesRoundTrips');
   SaveProgramMemories;
   try
      long := '';
      for i := 1 to 400 do
         begin
         long := long + AnsiChar(Ord('A') + (i mod 26));
         end;

      SetCQMemoryString(CW, F5, long);
      CheckEquals(400, Length(GetCQMemoryString(CW, F5)), 'CQ keeps all 400 bytes');
      CheckTrue(GetCQMemoryString(CW, F5) = long, 'CQ reads back what was set');

      SetEXMemoryString(Phone, AltF7, long);
      CheckEquals(400, Length(GetEXMemoryString(Phone, AltF7)), 'EX keeps all 400 bytes');
      CheckTrue(GetEXMemoryString(Phone, AltF7) = long, 'EX reads back what was set');

      CheckTrue(TryApplyMessageCommand('CQ CW MEMORY F6', long), 'the editor path applies it');
      CheckEquals(400, Length(GetCQMemoryString(CW, F6)), 'and keeps all 400 bytes');

      SetCQMemoryString(CW, F7, 'A<84>B<03>');
      got := GetCQMemoryString(CW, F7);
      CheckEquals(4, Length(got), 'each escape is one byte');
      CheckEquals(132, Ord(got[2]), '<84> is the byte #132');
      CheckEquals(3, Ord(got[4]), '<03> is the byte #3');
   finally
      RestoreProgramMemories;
   end;
end;

(* ISSUE #429: A KEYPAD KEY THAT SENDS AN EMPTY MEMORY SAYS SO. Keypad 1..9 are
   Ctrl-F1..Ctrl-F9 and keypad 0 Ctrl-F10 before the live bank is added; the
   notice names the digit and the key, reads the bank the send reads, is ''
   when the memory has text, and '' for a key outside F1..AltF12 (a keypad key
   with Alt held) or a mode with no row. Keypad 5 and up are #128 and up, so
   the key is built with AnsiChar(n). A held key is one press. *)
procedure TOperatorCQMemoryTests.Test_429_AnEmptyKeypadMemorySaysSo;
var
   lastKey: AnsiChar;
   lastMs: QWord;
begin
   BeginTest('Test_429_AnEmptyKeypadMemorySaysSo');
   SaveProgramMemories;
   try
      (* The keypad's keys, and their names. *)
      CheckEquals(Ord(ControlF1), KeypadFunctionKey(VK_NUMPAD1), 'keypad 1 is Ctrl-F1');
      CheckEquals(Ord(ControlF1) + 4, KeypadFunctionKey(VK_NUMPAD5), 'keypad 5 is Ctrl-F5');
      CheckEquals(Ord(ControlF1) + 8, KeypadFunctionKey(VK_NUMPAD9), 'keypad 9 is Ctrl-F9');
      CheckEquals(Ord(ControlF10), KeypadFunctionKey(VK_NUMPAD0), 'keypad 0 is Ctrl-F10');
      CheckEquals(-1, KeypadFunctionKey(VK_F1), 'F1 is not a keypad key');
      CheckEquals('F1', FunctionKeyDisplayName(F1), 'plain');
      CheckEquals('F12', FunctionKeyDisplayName(F12), 'plain F12');
      CheckEquals('Ctrl-F1', FunctionKeyDisplayName(ControlF1), 'Ctrl');
      CheckEquals('Ctrl-F10', FunctionKeyDisplayName(ControlF10), 'Ctrl-F10, #133');
      CheckEquals('Alt-F1', FunctionKeyDisplayName(AltF1), 'Alt');
      CheckEquals('Alt-F12', FunctionKeyDisplayName(AltF12), 'Alt-F12');
      CheckEquals('', FunctionKeyDisplayName(AnsiChar(111)), 'below F1');
      CheckEquals('', FunctionKeyDisplayName(AnsiChar(148)), 'above Alt-F12');

      (* Empty: the notice. With text: nothing. Each bank on its own. *)
      SetCQMemoryString(CW, ControlF1, '');
      SetEXMemoryString(CW, ControlF1, 'EX TEXT');
      CheckEquals(UnicodeFormat(SKeypadMemoryEmpty, [1, 'Ctrl-F1']),
                  KeypadEmptyMemoryNotice(1, ControlF1, CW, True),
                  'an empty CQ memory says so');
      CheckEquals('', KeypadEmptyMemoryNotice(1, ControlF1, CW, False),
                  'the EX memory has text: nothing');
      SetCQMemoryString(CW, ControlF1, 'CQ TEXT');
      CheckEquals('', KeypadEmptyMemoryNotice(1, ControlF1, CW, True),
                  'a CQ memory with text: nothing');

      (* Keypad 0 and keypad 5: #133 and #128, built with AnsiChar(n). *)
      SetCQMemoryString(CW, ControlF10, '');
      CheckEquals(UnicodeFormat(SKeypadMemoryEmpty, [0, 'Ctrl-F10']),
                  KeypadEmptyMemoryNotice(0, AnsiChar(KeypadFunctionKey(VK_NUMPAD0)), CW, True),
                  'keypad 0 names Ctrl-F10');
      SetCQMemoryString(CW, AnsiChar(KeypadFunctionKey(VK_NUMPAD5)), 'CQ F5');
      CheckEquals('', KeypadEmptyMemoryNotice(5, AnsiChar(KeypadFunctionKey(VK_NUMPAD5)), CW, True),
                  'keypad 5 (#128) reads its own memory');

      (* With Ctrl held keypad 1 sends Alt-F1; with Alt held, past Alt-F12. *)
      SetEXMemoryString(CW, AltF1, '');
      CheckEquals(UnicodeFormat(SKeypadMemoryEmpty, [1, 'Alt-F1']),
                  KeypadEmptyMemoryNotice(1, AltF1, CW, False), 'Ctrl held: Alt-F1');
      CheckEquals('', KeypadEmptyMemoryNotice(1, AnsiChar(Ord(ControlF1) + 24), CW, False),
                  'Alt held: no such memory, no notice');

      (* Digital reads its OWN row -- CHANGED DELIBERATELY, issue #460: it
        read the CW row, and this pinned that -- FM the Phone row; Both has
        none. *)
      SetCQMemoryString(Digital, AnsiChar(KeypadFunctionKey(VK_NUMPAD5)), '');
      CheckEquals(UnicodeFormat(SKeypadMemoryEmpty, [5, 'Ctrl-F5']),
                  KeypadEmptyMemoryNotice(5, AnsiChar(KeypadFunctionKey(VK_NUMPAD5)), Digital, True),
                  'Digital is its own row: empty although CW F5 has text');
      SetEXMemoryString(Phone, ControlF2, '');
      CheckEquals(UnicodeFormat(SKeypadMemoryEmpty, [2, 'Ctrl-F2']),
                  KeypadEmptyMemoryNotice(2, ControlF2, FM, False), 'FM is the Phone row');
      CheckEquals('', KeypadEmptyMemoryNotice(2, ControlF2, Both, False), 'Both has no row');

      (* ONCE PER PRESS: a held key repeats inside the window and is one press. *)
      lastKey := #0;
      lastMs := 0;
      CheckTrue(KeypadNoticeIsNewPress(ControlF1, 10000, lastKey, lastMs), 'the first press');
      CheckFalse(KeypadNoticeIsNewPress(ControlF1, 10500, lastKey, lastMs), 'auto-repeat at 500 ms');
      CheckFalse(KeypadNoticeIsNewPress(ControlF1, 10533, lastKey, lastMs), 'and every 33 ms');
      (* Held for two seconds: the window slides, so still one press. *)
      CheckFalse(KeypadNoticeIsNewPress(ControlF1, 11000, lastKey, lastMs), 'held at 1 s');
      CheckFalse(KeypadNoticeIsNewPress(ControlF1, 11500, lastKey, lastMs), 'held at 1.5 s');
      CheckFalse(KeypadNoticeIsNewPress(ControlF1, 12000, lastKey, lastMs), 'held at 2 s');
      CheckTrue(KeypadNoticeIsNewPress(ControlF2, 12010, lastKey, lastMs), 'another key is a press');
      CheckTrue(KeypadNoticeIsNewPress(ControlF2,
                                       12010 + KEYPAD_NOTICE_SAME_PRESS_MS + 1,
                                       lastKey, lastMs),
                'the same key after a pause is a press');
   finally
      RestoreProgramMemories;
   end;
end;

(* ------------------------------------- issue #429 item 3: the .cfg import *)

(* A BYTE STRING AS HEX, two digits a byte, so a failure names every byte. *)
function BytesAsHex(const aBytes: AnsiString): string;
var
   i: integer;
begin
   Result := '';
   for i := 1 to Length(aBytes) do
      begin
      Result := Result + IntToHex(Ord(aBytes[i]), 2);
      end;
end;

(* A FILE'S BYTES, AS AN OLD .cfg HOLDS THEM: each line ended by CR LF. Built
  byte by byte, with no string concatenation, so a line holding #132 stays
  #132: in this mode a literal joined to an AnsiChar is a UnicodeString, and
  the trip back turns #132 into the three bytes of U+FFFD. *)
function CfgFileBytes(const aLines: array of AnsiString): TBytes;
var
   i, j, n: integer;
begin
   n := 0;
   for i := Low(aLines) to High(aLines) do
      begin
      n := n + Length(aLines[i]) + 2;
      end;
   SetLength(Result, n);
   n := 0;
   for i := Low(aLines) to High(aLines) do
      begin
      for j := 1 to Length(aLines[i]) do
         begin
         Result[n] := Ord(aLines[i][j]);
         Inc(n);
         end;
      Result[n] := 13;
      Result[n + 1] := 10;
      Inc(n, 2);
      end;
end;

(* 'EX CW MEMORY CONTROLF3 = ' then the byte #132 then 'y', set in place. *)
function LineWithRawByte132: AnsiString;
begin
   Result := AnsiString('EX CW MEMORY CONTROLF3 = ?y');
   UniqueString(Result);
   Result[Pos(AnsiString('?'), Result)] := AnsiChar(132);
end;

function RepeatedByte(aChar: AnsiChar; aCount: integer): AnsiString;
var
   i: integer;
begin
   Result := '';
   for i := 1 to aCount do
      begin
      Result := Result + aChar;
      end;
end;

(* A D7-ERA CONTEST .cfg: settings, a comment, a section header, the message
  lines -- both banks, both rows, a caption, a caption with no text, a key
  given twice (DIG and CW are separate rows since #460), a template
  that is not a memory, and three message lines that cannot be taken. *)
function OldCfgWithMessages: TBytes;
begin
   Result := CfgFileBytes([
      'MY CALL = ZZ9IMP',
      'CONTEST = CQ WPX CW',
      '; a comment',
      '[Messages]',
      'CQ CW MEMORY CONTROLF1 = cq test \ \ test',
      'CQ CW MEMORY CONTROLF1 CAPTION = cq',
      'EX CW MEMORY CONTROLF2 = tu <84>x',
      LineWithRawByte132,
      'CQ SSB MEMORY F2 = CQ.WAV',
      'EX SSB MEMORY ALTF4 CAPTION = Rpt',
      'CW TONE = 1234',
      'CQ XX MEMORY F1 = bad row',
      'CQ CW MEMORY F5',
      'CQ CW MEMORY F6 = ' + RepeatedByte('A', 256),
      'EX CW MEMORY F7 = ' + RepeatedByte('B', 255),
      'CQ DIG MEMORY CONTROLF4 = first',
      'CQ CW MEMORY CONTROLF4 = second']);
end;

(* THE FIRST PASS: the memories the file defines, under one name per row, in
  the order first defined; every other line ignored; each message line that
  cannot be taken named with its reason. Nothing is applied. *)
procedure TOperatorCQMemoryTests.Test_429_ImportCollectsOnlyTheMessageLines;
var
   plan: TMessageImportPlan;
   before: AnsiString;
begin
   BeginTest('Test_429_ImportCollectsOnlyTheMessageLines');
   SaveProgramMemories;
   plan := nil;
   try
      SetCQMemoryString(CW, ControlF1, 'BEFORE');
      before := GetCQMemoryString(CW, ControlF1);
      plan := CollectMessageImport(OldCfgWithMessages);

      (* CHANGED DELIBERATELY, issue #460: DIG is its own row now, so the two
        ControlF4 lines are two memories (7 became 8). *)
      CheckEquals(8, plan.MemoryCount, 'eight memories: DIG and CW are separate rows');
      CheckEquals('CQ CW MEMORY ControlF1', string(plan.Memory(0).Name), 'named as its row');
      CheckEquals('CQ TEST \ \ TEST', string(plan.Memory(0).Text), 'upper-cased, as the loader did');
      CheckTrue(plan.Memory(0).HasCaption, 'its caption line');
      CheckEquals('CQ', string(plan.Memory(0).Caption), 'the caption');
      CheckEquals('EX CW MEMORY ControlF2', string(plan.Memory(1).Name), 'the EX bank');
      CheckEquals('TU <84>X', string(plan.Memory(1).Text),
                  'the escape is the setter''s to resolve, as on load');
      CheckEquals(132, Ord(plan.Memory(2).Text[1]), 'a raw byte #132 stays one byte');
      CheckEquals('CQ SSB MEMORY F2', string(plan.Memory(3).Name), 'the Phone row');
      CheckEquals('EX SSB MEMORY AltF4', string(plan.Memory(4).Name), 'a caption alone');
      CheckFalse(plan.Memory(4).HasText, 'defines no text');
      CheckEquals('RPT', string(plan.Memory(4).Caption), 'its caption');
      CheckEquals('EX CW MEMORY F7', string(plan.Memory(5).Name), '255 bytes fit');
      CheckEquals(255, Length(plan.Memory(5).Text), 'all of them');
      CheckEquals('CQ DIG MEMORY ControlF4', string(plan.Memory(6).Name),
                  'DIG names the DIGITAL row (#460)');
      CheckEquals('FIRST', string(plan.Memory(6).Text), 'the DIG line');
      CheckEquals('CQ CW MEMORY ControlF4', string(plan.Memory(7).Name),
                  'CW is its own row');
      CheckEquals('SECOND', string(plan.Memory(7).Text), 'the CW line');

      CheckEquals(3, plan.SkippedCount,
                  'skipped: no such mode, no =, and 256 bytes');
      CheckTrue(Pos('CQ XX MEMORY F1', plan.Skipped[0]) > 0, 'names the unknown row');
      CheckTrue(Pos('CQ CW MEMORY F5', plan.Skipped[1]) > 0, 'names the line with no =');
      CheckTrue(Pos('256 bytes', plan.Skipped[2]) > 0, 'says how long, never cuts');

      CheckTrue(GetCQMemoryString(CW, ControlF1) = before, 'collecting applies nothing');
      CheckFalse(CQMemoryIsOperatorStated(CW, ControlF1), 'and latches nothing');
   finally
      plan.Free;
      RestoreProgramMemories;
   end;
end;

(* THE SECOND PASS, THROUGH THE ALT-P EDITOR'S OWN ROUTE: what the file
  defines replaces the memory, latched as the operator's and committed to the
  log as an edited row at once; what it does not define is untouched; nothing
  but a message is applied (MY CALL, CONTEST and CW TONE are
  in the file); a byte of #128 and up comes back from the log as itself. *)
procedure TOperatorCQMemoryTests.Test_429_ImportAppliesWhatTheFileDefinesAndSavesItEdited;
var
   plan: TMessageImportPlan;
   myCall: string;
   tone: integer;
   untouched: AnsiString;
   f6Before: AnsiString;
   got: AnsiString;
   text, caption: string;
   edited: integer;
begin
   BeginTest('Test_429_ImportAppliesWhatTheFileDefinesAndSavesItEdited');
   SaveProgramMemories;
   StartStore('import429');
   plan := nil;
   try
      CheckTrue(LogStoreEnsureOpen, 'the store opens the database-only contest');
      if not LogStoreIsUsable then
         begin
         Exit;
         end;
      SetUpContest(CQWPXCW);
      untouched := GetCQMemoryString(CW, F3);
      f6Before := GetCQMemoryString(CW, F6);
      SetEXMemoryString(Phone, AltF4, 'KEEP TEXT');
      myCall := Settings.My.Call;
      tone := Settings.Cw.Tone;
      (* The file's values are not what the session holds, so the pins below
        can fail. *)
      CheckFalse(SameText(myCall, 'ZZ9IMP'), 'MY CALL differs from the file''s');
      CheckFalse(tone = 1234,
                 'CW TONE differs from the file''s');

      plan := CollectMessageImport(OldCfgWithMessages);
      CheckEquals(8, ApplyMessageImport(plan), 'every memory the file defines (#460: DIG is a row of its own)');

      (* Applied, as the bytes the loader made. *)
      CheckEquals('CQ TEST \ \ TEST', string(GetCQMemoryString(CW, ControlF1)), 'CQ Ctrl-F1');
      CheckEquals('CQ', string(CQCaptionMemory[CW, ControlF1]), 'and its caption');
      got := GetEXMemoryString(CW, ControlF2);
      CheckEquals(5, Length(got), '''TU <84>X'': the escape is one byte');
      CheckEquals(132, Ord(got[4]), 'the byte #132');
      CheckEquals(132, Ord(GetEXMemoryString(CW, ControlF3)[1]), 'a raw #132 too');
      CheckEquals('CQ.WAV', string(GetCQMemoryString(Phone, F2)), 'the Phone bank');
      CheckEquals('RPT', string(EXCaptionMemory[Phone, AltF4]), 'a caption alone');
      CheckEquals('KEEP TEXT', string(GetEXMemoryString(Phone, AltF4)),
                  'leaves the text it does not define');
      CheckEquals('SECOND', string(GetCQMemoryString(CW, ControlF4)), 'the later line');

      (* The operator's statement: latched, and a default cannot replace it. *)
      CheckTrue(CQMemoryIsOperatorStated(CW, ControlF1), 'latched');
      CheckTrue(EXMemoryIsOperatorStated(Phone, AltF4), 'latched, caption alone');

      (* What the file does not define is untouched. *)
      CheckTrue(GetCQMemoryString(CW, F3) = untouched, 'CQ F3 is not in the file');
      CheckFalse(CQMemoryIsOperatorStated(CW, F3), 'and is not latched');
      CheckTrue(GetCQMemoryString(CW, F6) = f6Before, 'the 256-byte line applied nothing');

      (* Nothing but a memory. *)
      CheckEquals(myCall, Settings.My.Call, 'MY CALL in the file changed nothing');
      CheckEquals(tone, Settings.Cw.Tone,
                  'CW TONE in the file changed nothing');

      (* Saved, edited, without waiting for a close. *)
      CheckTrue(ReadMessageRow(FDb, 'CQ', 'CW', 'ControlF1', text, caption, edited),
                'the Ctrl-F1 row is in the file');
      CheckEquals('CQ TEST \ \ TEST', text, 'with its text');
      CheckEquals('CQ', caption, 'and its caption');
      CheckEquals(1, edited, 'flagged edited');
      CheckTrue(ReadMessageRow(FDb, 'EX', 'PHONE', 'AltF4', text, caption, edited),
                'the caption-only row');
      CheckEquals('KEEP TEXT', text, 'keeps the text');
      CheckEquals('RPT', caption, 'takes the caption');
      CheckEquals(1, edited, 'flagged edited');
      CheckTrue(ReadMessageRow(FDb, 'EX', 'CW', 'ControlF2', text, caption, edited),
                'the #132 row');
      CheckEquals(1, edited, 'flagged edited');
      if ReadMessageRow(FDb, 'CQ', 'CW', 'F3', text, caption, edited) then
         begin
         CheckEquals(0, edited, 'a key not in the file is not recorded as edited');
         end;

      (* A RESTART: the edited rows come back, a byte of #128 and up as
        itself (issue #432). *)
      SetCQMemoryString(CW, ControlF1, 'WIPED');
      SetEXMemoryString(CW, ControlF2, 'WIPED');
      SetEXMemoryString(CW, ControlF3, 'WIPED');
      CheckTrue(RestoreFrom(FDb) >= 7, 'the imported rows restore');
      CheckEquals('CQ TEST \ \ TEST', string(GetCQMemoryString(CW, ControlF1)),
                  'an imported memory comes back after a restart');
      got := GetEXMemoryString(CW, ControlF2);
      CheckEquals('54552084' + '58', BytesAsHex(got),
                  '''TU <84>X'' comes back as the same five bytes');
      CheckEquals(132, Ord(GetEXMemoryString(CW, ControlF3)[1]),
                  'a raw #132 comes back as itself');
   finally
      plan.Free;
      StopStore;
      RestoreProgramMemories;
   end;
end;

(* THE OLD <01> AND <02> OF A .cfg ARE {INACTIVE} AND {INACTIVE_SWAP} IN THE
  MEMORY AND IN THE LOG (issue 545); a second reading of the same file says
  "same"; and a log that still holds the BYTE, as an older TR4W saved it, gives
  the word when it is opened. *)
procedure TOperatorCQMemoryTests.Test_545_TheOldRadioCodesThroughACfgAndTheLog;
var
   plan: TMessageImportPlan;
   cfg: TBytes;
   text, caption: string;
   edited, i: integer;
   longText: AnsiString;
begin
   BeginTest('Test_545_TheOldRadioCodesThroughACfgAndTheLog');
   SaveProgramMemories;
   StartStore('import545');
   plan := nil;
   try
      CheckTrue(LogStoreEnsureOpen, 'the store opens the database-only contest');
      if not LogStoreIsUsable then
         begin
         Exit;
         end;
      SetUpContest(CQWPXCW);
      longText := RepeatedByte('A', 155);
      cfg := CfgFileBytes([
         'CQ CW MEMORY F5 = <01>CQ \',
         'CQ CW MEMORY F6 = <01><03>SAPMODE<04>\',
         'CQ CW MEMORY F7 = <02>CQ \',
         'EX SSB MEMORY F8 = <01>CQ.WAV',
         'CQ DIG MEMORY F9 = <01>CQ',
         'CQ CW MEMORY F10 = <01>' + longText]);
      plan := CollectMessageImport(cfg);
      CheckEquals(6, ApplyMessageImport(plan), 'every line');
      CheckEquals('{INACTIVE}CQ \', string(GetCQMemoryString(CW, F5)), '<01>');
      CheckEquals('{INACTIVE}{SAPMODE}\', string(GetCQMemoryString(CW, F6)), 'with a command');
      CheckEquals('{INACTIVE_SWAP}CQ \', string(GetCQMemoryString(CW, F7)), '<02>');
      CheckEquals('{INACTIVE}CQ.WAV', string(GetEXMemoryString(Phone, F8)), 'the Phone bank');
      CheckEquals('{INACTIVE}CQ', string(GetCQMemoryString(Digital, F9)), 'the Digital bank');
      CheckTrue(GetCQMemoryString(CW, F10) = #1 + longText, 'no room: the byte is kept, nothing is cut');

      CheckTrue(ReadMessageRow(FDb, 'CQ', 'CW', 'F5', text, caption, edited), 'the row');
      CheckEquals('{INACTIVE}CQ \', text, 'holds the word');

      (* The same file again: nothing to do. *)
      plan.Free;
      plan := CollectMessageImport(cfg);
      for i := 0 to plan.MemoryCount - 1 do
         begin
         CheckEquals(Ord(isSame), Ord(plan.Memory(i).Status), string(plan.Memory(i).Name) + ' is the same');
         end;

      (* A log an older TR4W wrote: the byte is in the row. *)
      CQMemory[CW, F5] := #1'CQ OLD \';
      CQMemory[CW, F10] := #1 + longText;
      CheckTrue(LogStoreRecordContestStatement('CQ CW MEMORY F5'), 'the byte is recorded');
      SetCQMemoryString(CW, F5, 'WIPED');
      SetCQMemoryString(CW, F10, 'WIPED');
      RestoreFrom(FDb);
      CheckEquals('{INACTIVE}CQ OLD \', string(GetCQMemoryString(CW, F5)), 'and read as the word');
      CheckTrue(GetCQMemoryString(CW, F10) = #1 + longText, 'the long one comes back whole');
   finally
      plan.Free;
      StopStore;
      RestoreProgramMemories;
   end;
end;

(* CANCEL: the first pass ran and the apply did not -- no memory, no latch,
  no row. *)
procedure TOperatorCQMemoryTests.Test_429_ImportCancelledChangesNothing;
var
   plan: TMessageImportPlan;
   text, caption: string;
   edited: integer;
begin
   BeginTest('Test_429_ImportCancelledChangesNothing');
   SaveProgramMemories;
   StartStore('import429cancel');
   try
      CheckTrue(LogStoreEnsureOpen, 'the store opens the database-only contest');
      if not LogStoreIsUsable then
         begin
         Exit;
         end;
      SetUpContest(CQWPXCW);
      SetCQMemoryString(CW, ControlF1, 'BEFORE');

      plan := CollectMessageImport(OldCfgWithMessages);
      try
         CheckEquals(8, plan.MemoryCount, 'the file was read (#460: DIG is a row of its own)');
      finally
         plan.Free;
      end;

      CheckEquals('BEFORE', string(GetCQMemoryString(CW, ControlF1)), 'the memory is as it was');
      CheckFalse(CQMemoryIsOperatorStated(CW, ControlF1), 'not latched');
      CheckFalse(ReadMessageRow(FDb, 'CQ', 'CW', 'ControlF1', text, caption, edited) and
                 (edited = 1),
                 'no edited row');
   finally
      StopStore;
      RestoreProgramMemories;
   end;
end;

(* ------------------------- issue #429: the other messages, by whitelist *)

(* THE THREE "OTHER" MESSAGE LINES OF NY4I'S 2025 ARRL-FD.CFG, VERBATIM, a
  second spelling of a fourth (CQ EXCHANGE is CQ CW EXCHANGE), lines that are
  NOT on the whitelist (MY CALL, CONTEST, CW TONE), and an S&P exchange
  holding a byte of #128, which such a setting cannot keep as a byte. *)
function OtherMessageLines: TBytes;
var
   highByteLine: AnsiString;
begin
   highByteLine := AnsiString('S&P CW EXCHANGE=5NN ?');
   UniqueString(highByteLine);
   highByteLine[Length(highByteLine)] := AnsiChar(132);
   Result := CfgFileBytes([
      'MY CALL=ZZ9IMP',
      'CONTEST=ARRL-FD',
      'CW TONE = 1234',
      '[Messages]',
      'QSL CW MESSAGE=>TU \ FD',
      'QUICK QSL CW MESSAGE=>TU',
      'REPEAT S&P CW EXCHANGE=3A 3A WCF WCF',
      'CQ EXCHANGE=5NN 3A WCF',
      highByteLine]);
end;

(* THE WHITELIST IS THE ALIAS TABLE, AND IT COVERS THE WHOLE GROUP: every
  published property of TMessageTemplateSettings has a command name that
  OtherMessagePath resolves to it. A property added to the group with no
  command fails here, so the import cannot silently miss it; nothing outside
  the group is on the list. *)
procedure TOperatorCQMemoryTests.Test_429_ImportCoversEveryOtherMessage;
var
   props: PPropList;
   count: integer;
   i, j: integer;
   names: TStringList;
   wanted: string;
   found: boolean;
begin
   BeginTest('Test_429_ImportCoversEveryOtherMessage');
   names := Settings.CommandNames;
   count := GetPropList(TMessageTemplateSettings, props);
   try
      CheckTrue(count >= 17, 'the group has its seventeen messages');
      for i := 0 to count - 1 do
         begin
         wanted := 'Messages.' + string(props^[i]^.Name);
         found := False;
         for j := 0 to names.Count - 1 do
            begin
            if OtherMessagePath(AnsiString(names[j])) = wanted then
               begin
               found := True;
               end;
            end;
         CheckTrue(found, wanted + ' has a command name the import takes');
         end;
      CheckEquals('', OtherMessagePath('MY CALL'), 'MY CALL is not a message');
      CheckEquals('', OtherMessagePath('CONTEST'), 'nor CONTEST');
      CheckEquals('', OtherMessagePath('CQ CW MEMORY F1'), 'a memory is not an other message');
      CheckEquals('Messages.CqExchangeCw', OtherMessagePath('CQ EXCHANGE'),
                  'the old spelling is taken');
   finally
      FreeMem(props);
      names.Free;
   end;
end;

(* THE ARRL-FD LINES LAND IN THE SETTINGS, AS THE O LIST'S SAVE PUTS THEM:
  applied, stated, and the contest's row written at once; a line off the
  whitelist changes nothing; the first pass alone (Cancel) changes nothing. *)
procedure TOperatorCQMemoryTests.Test_429_ImportTakesTheOtherMessagesByWhitelist;
var
   plan: TMessageImportPlan;
   myCall: string;
   tone: integer;
   qsl, quick, repeatSp, cqEx, sp: string;
   repeatAfterSetUp, spAfterSetUp: string;
   rows: TStringList;
   db: TLogDatabase;
   repo: TLogRepository;
begin
   BeginTest('Test_429_ImportTakesTheOtherMessagesByWhitelist');
   SaveProgramMemories;
   qsl := Settings.Messages.QslCw;
   quick := Settings.Messages.QuickQslCw1;
   repeatSp := Settings.Messages.RepeatSpExchangeCw;
   cqEx := Settings.Messages.CqExchangeCw;
   sp := Settings.Messages.SpExchangeCw;
   StartStore('import429other');
   plan := nil;
   try
      CheckTrue(LogStoreEnsureOpen, 'the store opens the database-only contest');
      if not LogStoreIsUsable then
         begin
         Exit;
         end;
      SetUpContest(CQWPXCW);
      myCall := Settings.My.Call;
      (* AFTER the set-up, which writes the contest's default exchanges. *)
      repeatAfterSetUp := Settings.Messages.RepeatSpExchangeCw;
      spAfterSetUp := Settings.Messages.SpExchangeCw;
      tone := Settings.Cw.Tone;
      CheckFalse(SameText(myCall, 'ZZ9IMP'), 'MY CALL differs from the file''s');
      CheckFalse(tone = 1234, 'CW TONE differs from the file''s');
      CheckFalse(Settings.Messages.RepeatSpExchangeCw = '3A 3A WCF WCF',
                 'REPEAT S&P differs from the file''s');

      plan := CollectMessageImport(OtherMessageLines);
      CheckEquals(0, plan.MemoryCount, 'no memories in these lines');
      CheckEquals(4, plan.OtherCount, 'four other messages');
      CheckEquals(4, plan.MessageCount, 'four messages in all');
      CheckEquals(1, plan.SkippedCount, 'the #132 exchange is skipped');
      CheckTrue(Pos('S&P CW EXCHANGE', plan.Skipped[0]) > 0, 'and named');

      (* CANCEL: the first pass ran, the apply did not. *)
      CheckEquals(repeatAfterSetUp, Settings.Messages.RepeatSpExchangeCw, 'reading applies nothing');
      CheckFalse(Settings.CommandIsStated('REPEAT S&P CW EXCHANGE'), 'and states nothing');

      CheckEquals(4, ApplyMessageImport(plan), 'every other message the file defines');
      CheckEquals('>TU \ FD', Settings.Messages.QslCw, 'QSL CW MESSAGE');
      CheckEquals('>TU', Settings.Messages.QuickQslCw1, 'QUICK QSL CW MESSAGE');
      CheckEquals('3A 3A WCF WCF', Settings.Messages.RepeatSpExchangeCw, 'REPEAT S&P CW EXCHANGE');
      CheckEquals('5NN 3A WCF', Settings.Messages.CqExchangeCw, 'CQ EXCHANGE, the old spelling');
      CheckEquals(spAfterSetUp, Settings.Messages.SpExchangeCw, 'the skipped line changed nothing');
      CheckTrue(Settings.CommandIsStated('REPEAT S&P CW EXCHANGE'), 'stated, as an O-list edit');
      CheckTrue(Settings.CommandIsStated('QSL CW MESSAGE'), 'stated');

      CheckEquals(myCall, Settings.My.Call, 'MY CALL in the file changed nothing');
      CheckEquals(tone, Settings.Cw.Tone, 'CW TONE in the file changed nothing');

      (* The contest's rows, read through a second connection. *)
      rows := TStringList.Create;
      db := TLogDatabase.Create;
      try
         db.OpenReadOnly(FDb);
         repo := TLogRepository.Create(db);
         try
            repo.LoadContestConfig(rows);
         finally
            repo.Free;
         end;
         CheckTrue(Pos('3A 3A WCF WCF', rows.Text) > 0, 'the REPEAT S&P row is in the log');
         CheckTrue(Pos('>TU \ FD', rows.Text) > 0, 'the QSL row is in the log');
         CheckFalse(Pos('ZZ9IMP', rows.Text) > 0, 'MY CALL from the file is not');
      finally
         db.Free;
         rows.Free;
      end;
   finally
      plan.Free;
      StopStore;
      Settings.SetCommandStated('QSL CW MESSAGE', False);
      Settings.SetCommandStated('QUICK QSL CW MESSAGE', False);
      Settings.SetCommandStated('REPEAT S&P CW EXCHANGE', False);
      Settings.SetCommandStated('CQ CW EXCHANGE', False);
      Settings.Messages.QslCw := qsl;
      Settings.Messages.QuickQslCw1 := quick;
      Settings.Messages.RepeatSpExchangeCw := repeatSp;
      Settings.Messages.CqExchangeCw := cqEx;
      RestoreProgramMemories;
   end;
end;

(* A RESTART: the production close, the start-up's own value, and the
  production reopen -- the imported other message comes back, stated. *)
procedure TOperatorCQMemoryTests.Test_429_ImportedOtherMessagesSurviveTheReopen;
var
   plan: TMessageImportPlan;
   contestNow: string;
   qsl, repeatSp, quick, cqEx: string;
begin
   BeginTest('Test_429_ImportedOtherMessagesSurviveTheReopen');
   SaveProgramMemories;
   qsl := Settings.Messages.QslCw;
   quick := Settings.Messages.QuickQslCw1;
   repeatSp := Settings.Messages.RepeatSpExchangeCw;
   cqEx := Settings.Messages.CqExchangeCw;
   StartStore('import429reopen');
   plan := nil;
   try
      contestNow := CFGCommandValueAsString('CONTEST');
      CheckTrue((contestNow = '') or (contestNow = ContestId(NoContest)),
                'precondition: no contest is in force (found "' + contestNow + '")');
      ForgetMemoryStatementsOfOtherContests(NoContest);
      LogStoreApplyContestConfigWith(@SetUpTheLogsContest);
      if not LogStoreIsUsable then
         begin
         CheckTrue(False, 'the store is open');
         Exit;
         end;

      plan := CollectMessageImport(OtherMessageLines);
      CheckEquals(4, ApplyMessageImport(plan), 'imported');
      LogStoreClose;

      (* THE NEXT RUN, before the log is read. *)
      Settings.SetCommandStated('REPEAT S&P CW EXCHANGE', False);
      Settings.SetCommandStated('QSL CW MESSAGE', False);
      Settings.Messages.RepeatSpExchangeCw := 'LEFT BY START-UP';
      Settings.Messages.QslCw := 'LEFT BY START-UP';

      LogStoreApplyContestConfigWith(@SetUpTheLogsContest);
      CheckEquals('3A 3A WCF WCF', Settings.Messages.RepeatSpExchangeCw,
                  'REPEAT S&P came back from the log');
      CheckEquals('>TU \ FD', Settings.Messages.QslCw, 'QSL came back from the log');
      CheckTrue(Settings.CommandIsStated('REPEAT S&P CW EXCHANGE'), 'stated again');
   finally
      plan.Free;
      StopStore;
      Settings.SetCommandStated('QSL CW MESSAGE', False);
      Settings.SetCommandStated('QUICK QSL CW MESSAGE', False);
      Settings.SetCommandStated('REPEAT S&P CW EXCHANGE', False);
      Settings.SetCommandStated('CQ CW EXCHANGE', False);
      Settings.Messages.QslCw := qsl;
      Settings.Messages.QuickQslCw1 := quick;
      Settings.Messages.RepeatSpExchangeCw := repeatSp;
      Settings.Messages.CqExchangeCw := cqEx;
      RestoreProgramMemories;
   end;
end;

(* ISSUE #461: A PRIOR LOG'S MESSAGES THROUGH THE SAME APPLY, BYTE FOR BYTE.
  A .cfg value arrives upper-cased and trimmed; a database row does not, so
  this is the first import that hands the apply lower case, a trailing
  blank and raw control and prosign bytes. They must arrive unchanged, and
  come back from this log on the next open. *)
procedure TOperatorCQMemoryTests.Test_461_APriorLogsMessagesApplyByteForByte;
const
   PRIOR_TEXT: AnsiString = 'cq Test '#3#132' ';
   PRIOR_CAPTION: AnsiString = 'Cq';
   PRIOR_REPEAT: AnsiString = 'tu 3a';
var
   prior: string;
   db: TLogDatabase;
   repo: TLogRepository;
   plan: TMessageImportPlan;
   why: string;
   repeatSp: string;
begin
   BeginTest('Test_461_APriorLogsMessagesApplyByteForByte');
   SaveProgramMemories;
   repeatSp := Settings.Messages.RepeatSpExchangeCw;
   prior := TempLog('prior461.db');
   MakeTestContestLog(prior, ContestHandleOf(CQWPXCW), 'NY4I');
   db := TLogDatabase.Create;
   try
      db.Open(prior);
      repo := TLogRepository.Create(db);
      try
         repo.SaveMessage('CQ', 'CW', MemoryKeyId(AltF11), PRIOR_TEXT, PRIOR_CAPTION, True);
         repo.SaveConfigValue('REPEAT S&P CW EXCHANGE', PRIOR_REPEAT, 'contest');
         repo.SaveSessionValue('configHoldsStatementsOnly', '1');
         repo.Commit;
      finally
         repo.Free;
      end;
   finally
      db.Free;
   end;

   StartStore('import461');
   plan := nil;
   try
      ForgetMemoryStatementsOfOtherContests(NoContest);
      LogStoreApplyContestConfigWith(@SetUpTheLogsContest);
      if not LogStoreIsUsable then
         begin
         CheckTrue(False, 'the store is open');
         Exit;
         end;

      CheckTrue(ReadMessageImportDatabase(prior, plan, why), 'the prior log is read: ' + why);
      if plan = nil then
         begin
         Exit;
         end;
      CheckEquals(2, ApplyMessageImport(plan), 'the memory and the other message');
      CheckTrue(GetCQMemoryString(CW, AltF11) = PRIOR_TEXT,
                'the text arrives byte for byte (got "' +
                string(GetCQMemoryString(CW, AltF11)) + '")');
      CheckTrue(GetCQCaptionMemoryString(CW, AltF11) = PRIOR_CAPTION, 'and its caption');
      CheckEquals(string(PRIOR_REPEAT), Settings.Messages.RepeatSpExchangeCw,
                  'the other message, as stored');
      LogStoreClose;

      (* THE NEXT RUN, before the log is read. *)
      SetCQMemoryString(CW, AltF11, 'LEFT BY START-UP');
      Settings.SetCommandStated('REPEAT S&P CW EXCHANGE', False);
      Settings.Messages.RepeatSpExchangeCw := 'LEFT BY START-UP';
      LogStoreApplyContestConfigWith(@SetUpTheLogsContest);
      CheckTrue(GetCQMemoryString(CW, AltF11) = PRIOR_TEXT,
                'the memory came back from this log unchanged (got "' +
                string(GetCQMemoryString(CW, AltF11)) + '")');
      CheckEquals(string(PRIOR_REPEAT), Settings.Messages.RepeatSpExchangeCw,
                  'and the other message');
   finally
      plan.Free;
      StopStore;
      ScrubTestLog(prior);
      Settings.SetCommandStated('REPEAT S&P CW EXCHANGE', False);
      Settings.Messages.RepeatSpExchangeCw := repeatSp;
      RestoreProgramMemories;
   end;
end;

(* ------------------------------ issue #429: the preview and the choice *)

(* Two memories, two other messages, and one line that cannot be taken. *)
function PreviewLines: TBytes;
begin
   Result := CfgFileBytes([
      'CQ CW MEMORY CONTROLF1=before',
      'CQ CW MEMORY CONTROLF2=fresh',
      'QSL CW MESSAGE=>TU \ FD',
      'REPEAT S&P CW EXCHANGE=3A 3A WCF WCF',
      'CQ XX MEMORY F1=bad']);
end;

(* EACH ROW CARRIES WHAT IS STORED NOW, AND SAYS WHAT THE IMPORT WOULD DO:
  same, new, replaces -- and a line that cannot be taken is unticked and
  cannot be ticked. *)
procedure TOperatorCQMemoryTests.Test_429_ThePlanCarriesWhatIsStoredNow;
var
   plan: TMessageImportPlan;
   qsl, repeatSp: string;
begin
   BeginTest('Test_429_ThePlanCarriesWhatIsStoredNow');
   SaveProgramMemories;
   qsl := Settings.Messages.QslCw;
   repeatSp := Settings.Messages.RepeatSpExchangeCw;
   plan := nil;
   try
      SetCQMemoryString(CW, ControlF1, 'BEFORE');
      SetCQMemoryString(CW, ControlF2, '');
      SetCQCaptionMemoryString(CW, ControlF2, '');
      Settings.Messages.QslCw := 'OLD QSL';
      Settings.Messages.RepeatSpExchangeCw := '3A 3A WCF WCF';

      plan := CollectMessageImport(PreviewLines);
      CheckEquals(5, plan.ItemCount, 'two memories, two others, one line not taken');
      CheckEquals(4, plan.SelectedCount, 'every message starts ticked');

      CheckEquals('BEFORE', string(plan.Memory(0).CurrentText), 'Ctrl-F1 holds BEFORE now');
      CheckTrue(plan.Memory(0).Status = isSame, 'and the file says the same');
      CheckEquals(SImportStatusSame, ImportItemStatusText(plan.Memory(0)), 'shown as same');
      CheckEquals(SImportGroupCQCW, ImportItemGroupText(plan.Memory(0)), 'group CQ CW');
      CheckEquals('Ctrl-F1', ImportItemKeyText(plan.Memory(0)), 'key Ctrl-F1');
      CheckTrue(plan.Memory(1).Status = isNew, 'Ctrl-F2 is empty now: new');

      CheckEquals('OLD QSL', plan.Other(0).Current, 'the QSL message now');
      CheckTrue(plan.Other(0).Status = isReplaces, 'the file replaces it');
      CheckEquals('OLD QSL', string(ImportItemCurrentText(plan.Other(0))), 'shown');
      CheckEquals(SImportGroupOther, ImportItemGroupText(plan.Other(0)), 'group Other');
      CheckTrue(plan.Other(1).Status = isSame, 'REPEAT S&P is the same');

      CheckTrue(plan.Item(4).Status = isNotImported, 'the bad line is not imported');
      CheckFalse(plan.Item(4).CanImport, 'and cannot be');
      CheckFalse(plan.Item(4).Selected, 'and is not ticked');
      plan.SelectAll(True);
      CheckFalse(plan.Item(4).Selected, 'Select all does not tick it');
      CheckEquals(4, plan.SelectedCount, 'four ticked');
      plan.SelectAll(False);
      CheckEquals(0, plan.SelectedCount, 'Select none');
      CheckEquals(4, plan.NotSelectedCount, 'four not selected');
   finally
      plan.Free;
      Settings.Messages.QslCw := qsl;
      Settings.Messages.RepeatSpExchangeCw := repeatSp;
      RestoreProgramMemories;
   end;
end;

(* ONLY WHAT IS TICKED IS APPLIED: an unticked memory and an unticked other
  message keep their values, are not latched or stated, and leave no edited
  row. *)
procedure TOperatorCQMemoryTests.Test_429_ApplyingASubsetLeavesTheRestAlone;
var
   plan: TMessageImportPlan;
   qsl, repeatSp: string;
   text, caption: string;
   edited: integer;
begin
   BeginTest('Test_429_ApplyingASubsetLeavesTheRestAlone');
   SaveProgramMemories;
   qsl := Settings.Messages.QslCw;
   repeatSp := Settings.Messages.RepeatSpExchangeCw;
   StartStore('import429subset');
   plan := nil;
   try
      CheckTrue(LogStoreEnsureOpen, 'the store opens the database-only contest');
      if not LogStoreIsUsable then
         begin
         Exit;
         end;
      SetUpContest(CQWPXCW);
      SetCQMemoryString(CW, ControlF2, 'KEEP ME');
      Settings.Messages.RepeatSpExchangeCw := 'KEEP REPEAT';

      plan := CollectMessageImport(PreviewLines);
      plan.Memory(1).Selected := False;   (* Ctrl-F2 *)
      plan.Other(1).Selected := False;    (* REPEAT S&P CW EXCHANGE *)
      CheckEquals(2, ApplyMessageImport(plan), 'two of four applied');
      CheckEquals(2, plan.NotSelectedCount, 'two not selected');

      CheckEquals('BEFORE', string(GetCQMemoryString(CW, ControlF1)), 'Ctrl-F1 applied');
      CheckEquals('>TU \ FD', Settings.Messages.QslCw, 'QSL applied');

      CheckEquals('KEEP ME', string(GetCQMemoryString(CW, ControlF2)), 'Ctrl-F2 untouched');
      CheckFalse(CQMemoryIsOperatorStated(CW, ControlF2), 'and not latched');
      CheckFalse(ReadMessageRow(FDb, 'CQ', 'CW', 'ControlF2', text, caption, edited) and
                 (edited = 1), 'and no edited row');
      CheckEquals('KEEP REPEAT', Settings.Messages.RepeatSpExchangeCw, 'REPEAT S&P untouched');
      CheckFalse(Settings.CommandIsStated('REPEAT S&P CW EXCHANGE'), 'and not stated');
   finally
      plan.Free;
      StopStore;
      Settings.SetCommandStated('QSL CW MESSAGE', False);
      Settings.SetCommandStated('REPEAT S&P CW EXCHANGE', False);
      Settings.Messages.QslCw := qsl;
      Settings.Messages.RepeatSpExchangeCw := repeatSp;
      RestoreProgramMemories;
   end;
end;

(* NOTHING TICKED, NOTHING WRITTEN. *)
procedure TOperatorCQMemoryTests.Test_429_ApplyingNoneWritesNothing;
var
   plan: TMessageImportPlan;
   qsl: string;
   text, caption: string;
   edited: integer;
begin
   BeginTest('Test_429_ApplyingNoneWritesNothing');
   SaveProgramMemories;
   qsl := Settings.Messages.QslCw;
   StartStore('import429none');
   plan := nil;
   try
      CheckTrue(LogStoreEnsureOpen, 'the store opens the database-only contest');
      if not LogStoreIsUsable then
         begin
         Exit;
         end;
      SetUpContest(CQWPXCW);
      SetCQMemoryString(CW, ControlF1, 'UNCHANGED');
      Settings.Messages.QslCw := 'UNCHANGED QSL';

      plan := CollectMessageImport(PreviewLines);
      plan.SelectAll(False);
      CheckEquals(0, ApplyMessageImport(plan), 'nothing applied');
      CheckEquals('UNCHANGED', string(GetCQMemoryString(CW, ControlF1)), 'Ctrl-F1 as it was');
      CheckFalse(CQMemoryIsOperatorStated(CW, ControlF1), 'not latched');
      CheckEquals('UNCHANGED QSL', Settings.Messages.QslCw, 'QSL as it was');
      CheckFalse(Settings.CommandIsStated('QSL CW MESSAGE'), 'not stated');
      CheckFalse(ReadMessageRow(FDb, 'CQ', 'CW', 'ControlF1', text, caption, edited) and
                 (edited = 1), 'no edited row');
   finally
      plan.Free;
      StopStore;
      Settings.Messages.QslCw := qsl;
      RestoreProgramMemories;
   end;
end;

(* ---------------------------------------- issue #432: bytes of #128 and up *)

(* EVERY BYTE FROM #128 TO #255, in order, set byte by byte: a literal joined
  to an AnsiChar is a UnicodeString in this mode and would not stay bytes. *)
function EveryHighByte: AnsiString;
var
   i: integer;
begin
   SetLength(Result, 128);
   for i := 1 to 128 do
      begin
      Result[i] := AnsiChar(127 + i);
      end;
end;

(* WHAT THE COLUMN SHOULD HOLD for EveryHighByte: each byte as the Unicode
  character of the same value, in UTF-8 -- C2 80 .. C2 BF, C3 80 .. C3 BF. *)
function EveryHighByteAsStoredHex: string;
var
   b: integer;
begin
   Result := '';
   for b := 128 to 255 do
      begin
      Result := Result + IntToHex($C0 or (b shr 6), 2) + IntToHex($80 or (b and $3F), 2);
      end;
end;

(* THE COLUMN'S STORED BYTES, read by SQLite's own hex() through a
  connection of its own, so no conversion of this program's sits between the
  file and the answer. aColumn is the test's own literal. *)
function TOperatorCQMemoryTests.StoredMessageHex(const aFileName, aKind, aMode,
                                                 aKeyId, aColumn: string): string;
var
   db: TLogDatabase;
   q: TSQLQuery;
begin
   Result := '(no row)';
   db := TLogDatabase.Create;
   try
      db.OpenReadOnly(aFileName);
      q := TSQLQuery.Create(nil);
      try
         q.DataBase := db.Connection;
         q.UsePrimaryKeyAsKey := False;
         (* IN 200-CHARACTER PIECES: an expression column is read as a string
           of 255 and a longer value is CUT, silently (log-database notes). *)
         q.SQL.Text := 'SELECT typeof(' + aColumn + '), ' +
                       'substr(hex(' + aColumn + '), 1, 200), ' +
                       'substr(hex(' + aColumn + '), 201, 200), ' +
                       'substr(hex(' + aColumn + '), 401, 200), ' +
                       'substr(hex(' + aColumn + '), 601, 200) ' +
                       'FROM message ' +
                       'WHERE kind = :kind AND mode = :mode AND key_id = :key_id';
         q.ParamByName('kind').AsString := aKind;
         q.ParamByName('mode').AsString := aMode;
         q.ParamByName('key_id').AsString := aKeyId;
         q.Open;
         if not q.EOF then
            begin
            Result := q.Fields[0].AsString + ':' + q.Fields[1].AsString +
                      q.Fields[2].AsString + q.Fields[3].AsString +
                      q.Fields[4].AsString;
            end;
         q.Close;
      finally
         q.Free;
      end;
   finally
      db.Free;
   end;
end;

(* ISSUE #432: A MEMORY IS A BYTE STRING, AND THE LOG KEEPS EVERY BYTE.
  Bytes of #128 and up carry prosigns and keyer control characters
  ('<84>' becomes #132), and the CPU keyer keys them. A memory and its
  caption holding every byte from #128 to #255 are captured into a log,
  the program "restarts", and the edit is restored: the same bytes come back.
  Beside it, an ASCII memory comes back unchanged, and a row as the OLD code
  wrote it (ASCII text, put in by SQL) still restores. The stored column is
  checked too: readable UTF-8 text, each byte the character of its value. *)
procedure TOperatorCQMemoryTests.Test_432_EveryHighByteSurvivesTheLog;
var
   fn: string;
   allHigh: AnsiString;
   db: TLogDatabase;
begin
   BeginTest('Test_432_EveryHighByteSurvivesTheLog');
   fn := TempLog('bytes432.db');
   allHigh := EveryHighByte;
   SaveProgramMemories;
   try
      MakeTestContestLog(fn, ContestHandleOf(CQWPXCW), '');
      SetUpContest(CQWPXCW);

      (* THE EDITS, as the Alt-P editor latches them. *)
      SetCQMemoryString(CW, F5, allHigh);
      SetCQCaptionMemoryString(CW, F5, allHigh);
      NoteCQMemoryStatedByOperator(CW, F5);
      SetEXMemoryString(CW, F6, 'TU 5NN ASCII');
      SetEXCaptionMemoryString(CW, F6, 'ASC');
      NoteEXMemoryStatedByOperator(CW, F6);
      (* The memory holds the bytes before the log sees them. *)
      CheckEquals(BytesAsHex(allHigh), BytesAsHex(GetCQMemoryString(CW, F5)),
                  'the memory holds every byte #128..#255 before the capture');

      CaptureTo(fn);

      (* WHAT THE FILE HOLDS: tells a lossy WRITE from a lossy READ. *)
      CheckEquals('text:' + EveryHighByteAsStoredHex,
                  StoredMessageHex(fn, 'CQ', 'CW', 'F5', 'text'),
                  'the text column holds each byte as its own character, in UTF-8');
      CheckEquals('text:' + EveryHighByteAsStoredHex,
                  StoredMessageHex(fn, 'CQ', 'CW', 'F5', 'caption'),
                  'and the caption column');
      CheckEquals('text:' + BytesAsHex('TU 5NN ASCII'),
                  StoredMessageHex(fn, 'EX', 'CW', 'F6', 'text'),
                  'an ASCII memory is stored as it always was');

      (* A ROW AS THE OLD CODE WROTE IT: ASCII text, edited. *)
      db := TLogDatabase.Create;
      try
         db.Open(fn);
         db.Connection.ExecuteDirect(
            'INSERT INTO message (kind, mode, key_id, text, caption, edited) VALUES ' +
            '(''CQ'', ''CW'', ''F7'', ''OLD ROW CQ TEST'', ''OLDCAP'', 1)');
         db.Transaction.Commit;
      finally
         db.Free;
      end;

      (* THE NEXT RUN: wiped, then the log's edits restored. *)
      SetCQMemoryString(CW, F5, 'WIPED');
      SetCQCaptionMemoryString(CW, F5, '');
      SetEXMemoryString(CW, F6, 'WIPED');
      SetCQMemoryString(CW, F7, 'WIPED');
      Restart;
      CheckEquals(3, RestoreFrom(fn), 'three edited rows restored: CQ F5, EX F6, CQ F7');

      CheckEquals(BytesAsHex(allHigh), BytesAsHex(GetCQMemoryString(CW, F5)),
                  'every byte #128..#255 of the memory comes back as itself');
      CheckEquals(BytesAsHex(allHigh), BytesAsHex(CQCaptionMemory[CW, F5]),
                  'and of its caption');
      CheckEquals('TU 5NN ASCII', string(GetEXMemoryString(CW, F6)),
                  'an ASCII memory comes back unchanged');
      CheckEquals('ASC', string(EXCaptionMemory[CW, F6]), 'with its caption');
      CheckEquals('OLD ROW CQ TEST', string(GetCQMemoryString(CW, F7)),
                  'a row the old code wrote still restores');
      CheckEquals('OLDCAP', string(CQCaptionMemory[CW, F7]), 'with its caption');
   finally
      RestoreProgramMemories;
      ScrubTestLog(fn);
   end;
end;

(* A STRING OF RAW BYTES, given as hex pairs: no code page is involved. *)
function BytesOfHex(const aHex: string): RawByteString;
var
   i: integer;
begin
   SetLength(Result, Length(aHex) div 2);
   for i := 1 to Length(Result) do
      begin
      Result[i] := AnsiChar(StrToInt('$' + Copy(aHex, 2 * i - 1, 2)));
      end;
end;

(* THE PAIR THE message TABLE IS WRITTEN AND READ THROUGH (issue #432), with
  no database: every byte value is the character of the same value, and the
  stored UTF-8 of that character reads back as the byte; ASCII is itself; a
  stored character above U+00FF (the U+FFFD an old row holds), a lone lead
  byte and a lead byte at the end are kept as the bytes they were. *)
procedure TOperatorCQMemoryTests.Test_432_TheByteMappingRoundTripsEveryByte;
var
   b: integer;
   one: AnsiString;
   asText: UnicodeString;
   stored: RawByteString;
   expected: string;
begin
   BeginTest('Test_432_TheByteMappingRoundTripsEveryByte');
   for b := 0 to 255 do
      begin
      SetLength(one, 1);
      one[1] := AnsiChar(b);
      asText := MessageBytesAsText(one);
      CheckEquals(1, Length(asText), Format('byte %d is one character', [b]));
      CheckEquals(b, Ord(asText[1]), Format('byte %d is the character of its value', [b]));
      if b < 128 then
         begin
         expected := IntToHex(b, 2);
         end
      else
         begin
         expected := IntToHex($C0 or (b shr 6), 2) + IntToHex($80 or (b and $3F), 2);
         end;
      stored := BytesOfHex(expected);
      CheckEquals(BytesAsHex(one), BytesAsHex(MessageTextAsBytes(stored)),
                  Format('stored %s reads back as byte %d', [expected, b]));
      end;

   CheckEquals('CQ TEST NY4I 5NN', string(MessageTextAsBytes(
                  BytesOfHex(BytesAsHex('CQ TEST NY4I 5NN')))),
               'ASCII reads as itself');
   CheckEquals('CQ TEST NY4I 5NN', string(MessageBytesAsText('CQ TEST NY4I 5NN')),
               'and is written as itself');
   CheckEquals(BytesAsHex(EveryHighByte),
               BytesAsHex(MessageTextAsBytes(BytesOfHex(EveryHighByteAsStoredHex))),
               'every high byte, in one string');
   CheckEquals('545520EFBFBD58', BytesAsHex(MessageTextAsBytes(BytesOfHex('545520EFBFBD58'))),
               'an old row''s U+FFFD stays its three bytes, as it read before');
   CheckEquals('C241', BytesAsHex(MessageTextAsBytes(BytesOfHex('C241'))),
               'a lead byte not followed by a continuation is kept');
   CheckEquals('41C3', BytesAsHex(MessageTextAsBytes(BytesOfHex('41C3'))),
               'a lead byte at the end is kept');
   CheckEquals('', BytesAsHex(MessageTextAsBytes('')), 'empty is empty');
end;

procedure TOperatorCQMemoryTests.RunAllTests;
begin
   Test_EveryMemorySlotReadsAndAStrayKeyReadsEmpty;
   Test_445_NoProbeOutsideTheTableTouchesASlot;
   Test_AMemoryLongerThan255BytesRoundTrips;
   Test_EveryFunctionKeyCodeReachesItsMemory;
   Test_429_AnEmptyKeypadMemorySaysSo;
   Test_429_ImportCollectsOnlyTheMessageLines;
   Test_429_ImportAppliesWhatTheFileDefinesAndSavesItEdited;
   Test_429_ImportCancelledChangesNothing;
   Test_432_TheByteMappingRoundTripsEveryByte;
   Test_432_EveryHighByteSurvivesTheLog;
   Test_OnlyTheRTTYContestsReport599;
   Test_TheDefaultMessagesSendTheReportGiven;
   Test_AStatedCQMemoryIsNotADefault;
   Test_ReSelectingTheContestKeepsAnEditedCQMemory;
   Test_Q113_AnEditedMemorySurvivesARestart;
   Test_Q113_AnUneditedMemoryIsTheCurrentDefault;
   Test_Q113_AnOldSchemaLogRestoresNothing;
   Test_R2_AnAcceptedEditIsCommittedWhenOKIsPressed;
   Test_R2_ACommitThatFailsIsNotReportedSaved;
   Test_R3_AnEditSurvivesTheProductionReopen;
   Test_R3_CWAndPhoneAreSeparateMemories;
   Test_R3_EveryKeyRoundTripsInBothBanks;
   Test_R3_ACaptionOnlyEditRoundTrips;
   Test_R3_AKeyNoLongerEditedLeavesNoEditedRow;
   Test_R3_AnUnknownRowIsSkippedAndTheRestRestore;
   Test_460_ADigitalRowRoundTripsThroughTheLog;
   Test_460_CWAndDigitalEditsDoNotLeak;
   Test_460_TheDigitalBankIsSeededOnceAndNeverOverwritten;
   Test_460_ACfgDKeyNamesTheDigitalRow;
   Test_460_TheCWAndPhoneWalkSkipsADigitalRow;
   Test_464_AFreshLogSeedsEachRTTYContestsDigitalBank;
   Test_464_AnEditedDigitalRowSurvivesAndAnUneditedOneFollowsTheClass;
   Test_464_ACWContestsDigitalBankStaysTheCWCopy;
   Test_464_AStatedDigitalOtherMessageSurvivesTheRestore;
   Test_R3_ARestoredEditIsCapturedAsAnEditAgain;
   (* LAST: the reopen sets the log's contest up, as R3's does. *)
   Test_429_ImportCoversEveryOtherMessage;
   Test_429_ImportTakesTheOtherMessagesByWhitelist;
   Test_429_ImportedOtherMessagesSurviveTheReopen;
   Test_461_APriorLogsMessagesApplyByteForByte;
   Test_545_TheOldRadioCodesThroughACfgAndTheLog;
   Test_429_ThePlanCarriesWhatIsStoredNow;
   Test_429_ApplyingASubsetLeavesTheRestAlone;
   Test_429_ApplyingNoneWritesNothing;
end;

end.
