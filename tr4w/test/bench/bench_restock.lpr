program bench_restock;

(* WHERE DOES A MULTI-OP RESTOCK OR RESEND SPEND THE MAIN THREAD? (issue 381)

  Times, over one scratch log of N QSOs logged at this station, each step the
  client takes for a large backlog, one step at a time:

    plan                 CollectRowKeysForServer: the keys query and the
                         guid-set question, when the server lacks every row and
                         when it holds every row.
    read, one at a time  ReadWireValues per row: what posting a row costs when
                         every row is its own statement. It is also what the
                         plan did for every row before issue 381.
    read, in batches     ReadWireValuesBatch: one statement per batch of rows.
    build                BuildWireMessage: checksum and JSON.
    of which checksum    RecordCrc32 alone.
    resend list          ReadUnsentKeys, and MarkServerProgress in
                         batches of the size a drain hands it.

  A scratch folder under the system temp directory -- never tr4w\target, never a
  real log. No network. Nothing here writes to a server, so there is no commit
  in the plan or the read path to time.

  Usage:  bench_restock [qsos]      (default 5000)
  sqlite3.dll must be beside the exe (copy tr4w\redist\x86_64-win64\sqlite3.dll). *)

{$I ..\..\src\tr4w.inc}

uses
   Interfaces,   (* first: see bench_enter_latency *)
   SysUtils,
   Classes,
   sqldb,
{$IFDEF WINDOWS}
   Windows,
{$ENDIF}
   Log4D,
   MainUnit, uAppLogger,
   VC,
   uLogDatabase,
   uLogRepository,
   uGuidSet,
   uWireQso,
   uQsoColumns,
   uNetFraming;

type
   THolds = class(TObject)
   public
      Set_: TGuidSet;
      function None(const aGuid: string): boolean;
      function All(const aGuid: string): boolean;
   end;

var
   gFreq: Int64 = 0;

procedure StartClock(out aAt: Int64);
begin
{$IFDEF WINDOWS}
   QueryPerformanceCounter(aAt);
{$ELSE}
   aAt := Int64(GetTickCount64);
{$ENDIF}
end;

function StopClock(const aAt: Int64): double;
var
   stamp: Int64;
begin
{$IFDEF WINDOWS}
   QueryPerformanceCounter(stamp);
   Result := (stamp - aAt) * 1000.0 / gFreq;
{$ELSE}
   stamp := Int64(GetTickCount64);
   Result := stamp - aAt;
{$ENDIF}
end;

function THolds.None(const aGuid: string): boolean;
begin
   Result := Set_.Contains(aGuid);
end;

function THolds.All(const aGuid: string): boolean;
begin
   Set_.Contains(aGuid);
   Result := True;
end;

procedure Report(const aName: string; aMs: double; aRows: integer);
begin
   WriteLn(Format('  %-28s %9.1f ms  %8.1f us/row',
                  [aName, aMs, aMs * 1000.0 / aRows]));
end;

const
   FIRST_BATCH = 16;
   SESSION = 4000;
   MARK_ROUNDS = 5;
   MARK_SIZES: array[0..2] of integer = (1, 10, 100);

var
   qsos, i, n, j, BATCH: integer;
   dir, logFile: string;
   db: TLogDatabase;
   repo: TLogRepository;
   rec: ContestExchange;
   rows: TServerRowKeys;
   unsent: TUnsentKeys;
   holds: THolds;
   values: TWireValues;
   batchIds: array of Int64;
   batchValues: array of TWireValues;
   stripped: integer;
   all: array of TWireValues;
   keys: TQsoSessionKeys;
   noKeys: TQsoSessionKeys;
   at: Int64;
   packet: TBytes;
   bytes: Int64;
   worst, one, byPair: double;
   k: integer;
   q: TSQLQuery;

begin
{$IFDEF WINDOWS}
   QueryPerformanceFrequency(gFreq);
{$ENDIF}
   logger := TLogLogger.GetLogger('RestockBench');
   qsos := StrToIntDef(ParamStr(1), 5000);
   BATCH := StrToIntDef(ParamStr(2), FIRST_BATCH);
   if (qsos < 1) or (BATCH < 1) then
      begin
      WriteLn('usage: bench_restock [qsos] [rows per batch]');
      Halt(2);
      end;

   dir := IncludeTrailingPathDelimiter(GetTempDir) + 'tr4w_bench_restock_' + IntToStr(GetProcessID);
   ForceDirectories(dir);
   logFile := IncludeTrailingPathDelimiter(dir) + 'bench.db';

   db := TLogDatabase.Create;
   repo := nil;
   holds := THolds.Create;
   holds.Set_ := TGuidSet.Create;
   try
      db.CreateNew(logFile);
      repo := TLogRepository.Create(db);
      for i := 1 to qsos do
         begin
         rec := Default(ContestExchange);
         rec.Callsign := ShortString('K' + IntToStr(i mod 10) + 'B' + IntToStr(i));
         rec.ceRecordKind := rkQSO;
         rec.Band := Band20;
         rec.Mode := CW;
         rec.Frequency := 14025000;
         rec.tSysTime.qtYear := 26;
         rec.tSysTime.qtMonth := 6;
         rec.tSysTime.qtDay := 1;
         rec.tSysTime.qtHour := 12;
         rec.NumberSent := i;
         rec.ceComputerID := 'A';
         rec.ceQSOID1 := SESSION;
         rec.ceQSOID2 := i;
         repo.SaveQSO(rec);
         end;
      repo.Commit;
      WriteLn(Format('%d QSOs, SQLite %s', [qsos, db.SQLiteVersion]));

      rows := TServerRowKeys.Create;
      StartClock(at);
      repo.CollectRowKeysForServer(rows, 'A', holds.None);
      Report('plan, every row to send', StopClock(at), qsos);
      rows.Free;

      rows := TServerRowKeys.Create;
      StartClock(at);
      repo.CollectRowKeysForServer(rows, 'A', holds.All);
      Report('plan, server holds all', StopClock(at), qsos);
      rows.Free;

      SetLength(all, qsos);
      StartClock(at);
      for i := 1 to qsos do
         begin
         repo.ReadWireValues(i, all[i - 1], stripped);
         end;
      Report('read, one at a time', StopClock(at), qsos);

      SetLength(batchIds, BATCH);
      i := 1;
      StartClock(at);
      while i <= qsos do
         begin
         n := qsos - i + 1;
         if n > BATCH then
            begin
            n := BATCH;
            end;
         SetLength(batchIds, n);
         for j := 0 to n - 1 do
            begin
            batchIds[j] := i + j;
            end;
         repo.ReadWireValuesBatch(batchIds, batchValues, stripped);
         Inc(i, n);
         end;
      Report('read, batches of ' + IntToStr(BATCH), StopClock(at), qsos);

      bytes := 0;
      StartClock(at);
      for i := 0 to qsos - 1 do
         begin
         packet := BuildWireMessage(NET_WIRE_OFFLINE_ID, 1, QsoWireColumns, all[i]);
         Inc(bytes, Length(packet));
         end;
      Report('build', StopClock(at), qsos);

      StartClock(at);
      for i := 0 to qsos - 1 do
         begin
         RecordCrc32(QsoWireColumns, all[i], -1);
         end;
      Report('  of which checksum', StopClock(at), qsos);
      WriteLn(Format('  %d bytes a message', [bytes div qsos]));

      StartClock(at);
      unsent := repo.ReadUnsentKeys;
      Report('resend list', StopClock(at), qsos);

      (* A FEW REPLIES AND A DRAIN'S WORTH, WITH THE WHOLE BACKLOG OWED. What
        SettleServerProgress hands over: from one confirmation to a read's
        worth. Each size is timed MARK_ROUNDS times over rows not yet marked,
        rolled back, so the backlog stays the same. "by the pair" is the UPDATE
        the repository had before issue 381. *)
      noKeys := nil;
      for k := 0 to High(MARK_SIZES) do
         begin
         SetLength(keys, MARK_SIZES[k]);
         worst := 0;
         byPair := 0;
         for n := 0 to MARK_ROUNDS - 1 do
            begin
            for j := 0 to High(keys) do
               begin
               i := ((n * MARK_SIZES[k]) + j) mod qsos + 1;
               keys[j].SessionId := SESSION;
               keys[j].SessionSeq := i;
               keys[j].RowId := i;
               end;
            StartClock(at);
            repo.MarkServerProgress(keys, noKeys);
            one := StopClock(at);
            worst := worst + one;
            db.Rollback;

            q := TSQLQuery.Create(nil);
            StartClock(at);
            q.DataBase := db.Connection;
            q.SQL.Text := 'UPDATE qso SET sent_to_server = 1 WHERE sent_to_server = 0 ' +
                          'AND session_id = :sid AND session_seq = :sseq';
            for j := 0 to High(keys) do
               begin
               q.ParamByName('sid').AsLargeInt := keys[j].SessionId;
               q.ParamByName('sseq').AsLargeInt := keys[j].SessionSeq;
               q.ExecSQL;
               end;
            byPair := byPair + StopClock(at);
            q.Free;
            db.Rollback;
            end;
         WriteLn(Format('  mark %3d sent: %7.2f ms; by the pair %7.2f ms (%d owed)',
                        [MARK_SIZES[k], worst / MARK_ROUNDS, byPair / MARK_ROUNDS, qsos]));
         end;
   finally
      holds.Set_.Free;
      holds.Free;
      repo.Free;
      db.Free;
      SysUtils.DeleteFile(logFile);
      SysUtils.DeleteFile(logFile + '-wal');
      SysUtils.DeleteFile(logFile + '-shm');
      RemoveDir(dir);
   end;
end.
