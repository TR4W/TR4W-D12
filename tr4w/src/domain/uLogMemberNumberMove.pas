(* THE RECEIVED MEMBER NUMBER MOVES TO ITS OWN COLUMN -- issue #486, a ONE-TIME
  DATA STEP WITH NO SCHEMA CHANGE (NY4I, 2026-12-20).

  The received member number has a column: qso.rcvd_member_no, which is
  ContestExchange.TenTenNum (a Word; NULL is none). Three contests held it
  somewhere else until #486, and a log made before that still does:

    CWT (CWOPS)              rcvd_qth, digits only -- the QTH slot held a
                             member number, a state or province, or a DX
                             prefix (uContestCWOps; the pre-#486 build's CWTSlotIsMemberNumber)
    Marconi Day              rcvd_qth, 'MC' + digits -- the member's QTH slot
    (MCD-QSO-PARTY)          (uContestMarconiClubQP.IsMemberNumber; a
                             non-member's QSO leaves the slot empty and keeps
                             its serial in serial_received)
    FOC Marathon             rcvd_power -- the exchange is ARRL DX's RST and
    (FOC MARATHON)           Power, and Power held the number
                             (uContestFOCMarathon.GetPowerFieldIsFOCNumber)

  This unit moves it: the number into rcvd_member_no, the old place to NULL.

  WHAT IS MOVED, AND WHAT IS NOT
    - QSO rows only (record_kind 'QSO'); deleted QSOs too, so an undelete
      shows the number.
    - Only a row whose rcvd_member_no is none: NULL, 0 or 65535. 0 is not a
      member number (uContestBase's held-fields test treats it as absent) and
      65535 is the record's sentinel. A row that already holds a number is
      LEFT ALONE and counted.
    - Only the old form: anything else in the slot (a state, a DX prefix, a
      power that is not all digits) is not touched and is counted.
    - A number that is 0 or above 65534 cannot be a Word value here; the row
      is LEFT IN PLACE and counted as unusable.
    - Nothing else on the row changes: not rcvd_age (CWT's ADIF import copied
      the QTH into Age as a BYTE, so it is a truncation, not a copy -- see
      the report in #486), not the prefix/multiplier columns, not
      exchange_received, and NOT server_dirty, sent_to_server or the external
      delivery queue: the QSO did not change, only where this program keeps
      one of its values.

  ONCE PER LOG, BY A session_state ROW (MEMBER_NUMBER_MOVED_KEY), written in
  the same transaction as the move. With nothing to move the mark is still
  written (and no backup is taken), so the scan is paid once. The step is
  also idempotent without the mark: a moved row no longer matches.

  A BACKUP FIRST, AND NO BACKUP MEANS NO CHANGE. A data step without a schema
  version change gets no automatic backup (TLogDatabase.BeforeMigration runs
  only for an older user_version), so the caller hands in the backup it
  wants; it is called only when there is something to move, after the
  candidates are read and before the first write. False leaves the log as it
  was and writes no mark, so the next writable open tries again.

  NO COMMIT HERE: the caller commits when Wrote is True, and rolls back
  (TLogDatabase.Rollback) when Run raises. *)
unit uLogMemberNumberMove;
{$I ..\tr4w.inc}

interface

uses
   SysUtils, sqldb, uLogDatabase;

const
   (* THE ONCE-ONLY MARK, in session_state. Its presence says the step ran on
     this log; its value is '1'. Not in uLogSchema, because no schema change
     comes with it. *)
   MEMBER_NUMBER_MOVED_KEY = 'memberNumberMovedToItsColumn';

   (* THE LARGEST NUMBER rcvd_member_no CAN HOLD: TenTenNum is a Word and
     65535 is its "none". *)
   OLD_MEMBER_NUMBER_MAX = 65534;

type
   (* WHERE A CONTEST KEPT THE RECEIVED MEMBER NUMBER BEFORE #486. The store
     decides it from the log's contest; omhNone for every other contest. *)
   TOldMemberNumberHome = (omhNone, omhCWTQth, omhMarconiQth, omhFOCPower);

   (* WHAT AN OLD PLACE HOLDS:
       omfNotOldForm  something else -- a state, a prefix, a serial -- never
                      touched
       omfNumber      a member number that fits the column
       omfUnusable    the old form, but 0 or above OLD_MEMBER_NUMBER_MAX:
                      left in place and counted *)
   TOldMemberNumberForm = (omfNotOldForm, omfNumber, omfUnusable);

   (* THE BACKUP the caller wants taken before the first write. aPath is the
     file written; aReport says what happened, on every path. *)
   TOldMemberNumberBackup = function(out aPath, aReport: string): boolean;

   TOldMemberNumberMove = class(TObject)
   private
      FDatabase: TLogDatabase;
      FHome: TOldMemberNumberHome;
      FAlreadyDone: boolean;
      FWrote: boolean;
      FMoved: integer;
      FAlreadyHeld: integer;
      FNotOldForm: integer;
      FUnusable: integer;
      FFailed: integer;
      FBackupPath: string;
      FReport: string;
      function MarkIsPresent: boolean;
      procedure WriteMark;
   public
      constructor Create(aDatabase: TLogDatabase; aHome: TOldMemberNumberHome);

      (* THE STEP. True when it is finished -- moved, or nothing to move, or
        already done on an earlier open (AlreadyDone). False ONLY when the
        backup failed: nothing written, Report says why. Raises on a database
        error, with whatever it wrote uncommitted. *)
      function Run(aBackup: TOldMemberNumberBackup): boolean;

      (* One line for tr4w.log: the contest's old place and every count. *)
      function Summary: string;

      property Home: TOldMemberNumberHome read FHome;
      property AlreadyDone: boolean read FAlreadyDone;
      (* True when this run wrote anything (rows or the mark): commit. *)
      property Wrote: boolean read FWrote;
      property Moved: integer read FMoved;
      (* Old form, but rcvd_member_no already held a number: left alone. *)
      property AlreadyHeld: integer read FAlreadyHeld;
      (* Something other than the old form in the old place: left alone. *)
      property NotOldForm: integer read FNotOldForm;
      (* The old form with a number the column cannot hold: left in place. *)
      property Unusable: integer read FUnusable;
      (* A planned row that the guarded UPDATE did not change. *)
      property Failed: integer read FFailed;
      property BackupPath: string read FBackupPath;
      property Report: string read FReport;
   end;

(* THE COLUMN the old number lives in for aHome: rcvd_qth or rcvd_power; ''
  for omhNone. *)
function OldMemberNumberColumn(aHome: TOldMemberNumberHome): string;

(* WHAT aText, read from aHome's column, holds -- the rule, pure. aNumber is
  the number when the answer is omfNumber, else 0.

    omhCWTQth      all digits after Trim (the pre-#486 CWTSlotIsMemberNumber's rule)
    omhMarconiQth  'MC' + at least one digit after UpperCase and Trim
                   (TContestMarconiClubQP.IsMemberNumber's rule; pinned
                   against it); the digits, leading zeros dropped
    omhFOCPower    all digits after Trim *)
function OldMemberNumberForm(aHome: TOldMemberNumberHome; const aText: string;
   out aNumber: word): TOldMemberNumberForm;

implementation

const
   HOME_NAMES: array[TOldMemberNumberHome] of string = (
      'none', 'CWT rcvd_qth', 'Marconi Day rcvd_qth', 'FOC Marathon rcvd_power');

function OldMemberNumberColumn(aHome: TOldMemberNumberHome): string;
begin
   case aHome of
      omhCWTQth, omhMarconiQth:
         begin
         Result := 'rcvd_qth';
         end;
      omhFOCPower:
         begin
         Result := 'rcvd_power';
         end;
   else
      begin
      Result := '';
      end;
   end;
end;

(* The number of a digits-only text. omfNotOldForm for an empty text or any
  other character; omfUnusable for 0 or a number past the column's range.
  By hand, digit by digit, stopping past the range: no conversion routine
  (Val is not range-checked on Win64), and a ten-digit text cannot overflow. *)
function DigitsForm(const aDigits: string; out aNumber: word): TOldMemberNumberForm;
var
   i: integer;
   value: integer;
begin
   aNumber := 0;
   if aDigits = '' then
      begin
      Result := omfNotOldForm;
      Exit;
      end;
   for i := 1 to Length(aDigits) do
      begin
      if (aDigits[i] < '0') or (aDigits[i] > '9') then
         begin
         Result := omfNotOldForm;
         Exit;
         end;
      end;
   value := 0;
   for i := 1 to Length(aDigits) do
      begin
      value := value * 10 + (Ord(aDigits[i]) - Ord('0'));
      if value > OLD_MEMBER_NUMBER_MAX then
         begin
         Result := omfUnusable;
         Exit;
         end;
      end;
   if value = 0 then
      begin
      Result := omfUnusable;
      Exit;
      end;
   aNumber := word(value);
   Result := omfNumber;
end;

function OldMemberNumberForm(aHome: TOldMemberNumberHome; const aText: string;
   out aNumber: word): TOldMemberNumberForm;
var
   text: string;
begin
   aNumber := 0;
   Result := omfNotOldForm;
   case aHome of
      omhCWTQth, omhFOCPower:
         begin
         Result := DigitsForm(Trim(aText), aNumber);
         end;
      omhMarconiQth:
         begin
         text := UpperCase(Trim(aText));
         if (Length(text) >= 3) and (Copy(text, 1, 2) = 'MC') then
            begin
            Result := DigitsForm(Copy(text, 3, MaxInt), aNumber);
            end;
         end;
   end;
end;

constructor TOldMemberNumberMove.Create(aDatabase: TLogDatabase;
   aHome: TOldMemberNumberHome);
begin
   inherited Create;
   if aDatabase = nil then
      begin
      raise EArgumentException.Create('The member number move needs a database');
      end;
   FDatabase := aDatabase;
   FHome := aHome;
end;

function TOldMemberNumberMove.MarkIsPresent: boolean;
var
   q: TSQLQuery;
begin
   q := TSQLQuery.Create(nil);
   try
      q.DataBase := FDatabase.Connection;
      q.Transaction := FDatabase.Transaction;
      q.UsePrimaryKeyAsKey := False;
      q.SQL.Text := 'SELECT value FROM session_state WHERE key = :key';
      q.ParamByName('key').AsString := MEMBER_NUMBER_MOVED_KEY;
      q.Open;
      Result := not q.EOF;
      q.Close;
   finally
      q.Free;
   end;
end;

procedure TOldMemberNumberMove.WriteMark;
var
   q: TSQLQuery;
begin
   q := TSQLQuery.Create(nil);
   try
      q.DataBase := FDatabase.Connection;
      q.Transaction := FDatabase.Transaction;
      q.SQL.Text := 'INSERT OR REPLACE INTO session_state (key, value, saved_at) ' +
                    'VALUES (:key, ''1'', NULL)';
      q.ParamByName('key').AsString := MEMBER_NUMBER_MOVED_KEY;
      q.ExecSQL;
   finally
      q.Free;
   end;
   FWrote := True;
end;

function TOldMemberNumberMove.Run(aBackup: TOldMemberNumberBackup): boolean;
var
   (* AnsiString: it is spliced into the SQL, whose text is AnsiString. *)
   column: AnsiString;
   q: TSQLQuery;
   ids: array of Int64;
   numbers: array of word;
   olds: array of AnsiString;
   count: integer;
   number: word;
   held: boolean;
   i: integer;
begin
   Result := True;
   FAlreadyDone := False;
   FWrote := False;
   FMoved := 0;
   FAlreadyHeld := 0;
   FNotOldForm := 0;
   FUnusable := 0;
   FFailed := 0;
   FBackupPath := '';
   FReport := '';
   column := AnsiString(OldMemberNumberColumn(FHome));
   if column = '' then
      begin
      Exit;
      end;
   if MarkIsPresent then
      begin
      FAlreadyDone := True;
      Exit;
      end;

   (* 1. THE CANDIDATES, read whole and the cursor closed before anything is
     written. By position, never FieldByName per row. *)
   count := 0;
   SetLength(ids, 0);
   SetLength(numbers, 0);
   SetLength(olds, 0);
   q := TSQLQuery.Create(nil);
   try
      q.DataBase := FDatabase.Connection;
      q.Transaction := FDatabase.Transaction;
      q.UsePrimaryKeyAsKey := False;
      (* The cast is the narrowing, stated: the column name is one of two
         ASCII literals (OldMemberNumberColumn), and the SQL text is AnsiString. *)
      q.SQL.Text := AnsiString('SELECT id, ' + string(column) + ', rcvd_member_no FROM qso ' +
                    'WHERE record_kind = ''QSO'' AND ' + string(column) + ' IS NOT NULL ' +
                    'ORDER BY id');
      q.Open;
      while not q.EOF do
         begin
         case OldMemberNumberForm(FHome, q.Fields[1].AsString, number) of
            omfNotOldForm:
               begin
               inc(FNotOldForm);
               end;
            omfUnusable:
               begin
               inc(FUnusable);
               end;
            omfNumber:
               begin
               held := (not q.Fields[2].IsNull) and
                       (q.Fields[2].AsInteger <> 0) and
                       (q.Fields[2].AsInteger <> 65535);
               if held then
                  begin
                  inc(FAlreadyHeld);
                  end
               else
                  begin
                  if count = Length(ids) then
                     begin
                     SetLength(ids, count + 64);
                     SetLength(numbers, count + 64);
                     SetLength(olds, count + 64);
                     end;
                  ids[count] := q.Fields[0].AsLargeInt;
                  numbers[count] := number;
                  olds[count] := q.Fields[1].AsString;
                  inc(count);
                  end;
               end;
         end;
         q.Next;
         end;
      q.Close;
   finally
      q.Free;
   end;

   (* 2. THE BACKUP, only when a row will change. *)
   if count > 0 then
      begin
      if not Assigned(aBackup) then
         begin
         FReport := 'no backup was given to the member number move';
         Result := False;
         Exit;
         end;
      if not aBackup(FBackupPath, FReport) then
         begin
         Result := False;
         Exit;
         end;
      end;

   (* 3. THE MOVE, by id, guarded: still none, and the old place still holds
     the text read in step 1. One statement, prepared once. *)
   if count > 0 then
      begin
      q := TSQLQuery.Create(nil);
      try
         q.DataBase := FDatabase.Connection;
         q.Transaction := FDatabase.Transaction;
         q.SQL.Text := AnsiString('UPDATE qso SET rcvd_member_no = :number, ' +
                       string(column) + ' = NULL ' +
                       'WHERE id = :id ' +
                       'AND (rcvd_member_no IS NULL OR rcvd_member_no IN (0, 65535)) ' +
                       'AND ' + string(column) + ' = :old');
         q.Prepare;
         for i := 0 to count - 1 do
            begin
            q.ParamByName('number').AsInteger := numbers[i];
            q.ParamByName('id').AsLargeInt := ids[i];
            q.ParamByName('old').AsString := olds[i];
            q.ExecSQL;
            FWrote := True;
            if q.RowsAffected = 1 then
               begin
               inc(FMoved);
               end
            else
               begin
               inc(FFailed);
               end;
            end;
      finally
         q.Free;
      end;
      end;

   (* 4. THE MARK, in the same transaction. *)
   WriteMark;
end;

function TOldMemberNumberMove.Summary: string;
var
   backupText: string;
begin
   (* The backup's name, when one was taken. *)
   if FBackupPath <> '' then
      begin
      backupText := '; backed up first to ' + FBackupPath;
      end
   else
      begin
      backupText := '; nothing to move, no backup taken';
      end;
   (* UnicodeFormat: Format takes AnsiString and would narrow a backup path. *)
   Result := UnicodeFormat('member numbers (%s -> rcvd_member_no), once: %d moved, ' +
                    '%d already held a number (left), %d not a member number ' +
                    '(left), %d out of range (left), %d not changed by the ' +
                    'update%s',
                    [HOME_NAMES[FHome], FMoved, FAlreadyHeld, FNotOldForm,
                     FUnusable, FFailed, backupText]);
end;

end.
