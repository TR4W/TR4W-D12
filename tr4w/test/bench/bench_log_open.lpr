program bench_log_open;

(* DO SEVERAL THREADS OPEN A LOG TOGETHER WITHOUT A FAULT (issue 536)?

  FPC's SQLite binding loads the library for its first user and unloads it after the
  last, by a count and no lock: a second thread could call a function that was not
  loaded yet, or not any more. An access violation, now and then.

  Each round all threads open the same log at one signal, read from it and close it, so
  that the library is loaded and unloaded in every round when nothing else holds it.

  THE FIRST ROUND OF A PROGRAM IS THE HARD ONE: an open that failed leaves the count too
  high, and the library is never unloaded again. So run it many times, too.

  Usage:  bench_log_open [rounds] [threads]       default 2000 4
  Exit code 0: no fault. Otherwise the first fault of each kind with its call stack. *)

{$I ..\..\src\tr4w.inc}

uses
   {$IFDEF UNIX}
   cthreads,
   cwstring,
   {$ENDIF}
   Classes, SysUtils, SyncObjs, sqldb, sqlite3conn,
   uLogDatabase;

type
   TOpener = class(TThread)
   protected
      procedure Execute; override;
   end;

var
   GFile:    string;
   GRounds:  integer = 2000;
   GThreads: integer = 4;
   GRound:   integer = 0;
   GReady:   integer = 0;
   GDone:    integer = 0;
   GFaults:  integer = 0;
   GOther:   integer = 0;
   GLock:    SyncObjs.TCriticalSection;
   GKinds:   TStringList;

procedure Note(E: Exception);
var
   what: AnsiString;
   i: integer;
begin
   GLock.Enter;
   try
      if E is EAccessViolation then
         begin
         Inc(GFaults);
         end
      else
         begin
         Inc(GOther);
         end;
      what := E.ClassName + ' at ' + BackTraceStrFunc(ExceptAddr);
      if GKinds.IndexOf(what) >= 0 then
         begin
         Exit;
         end;
      GKinds.Add(what);
      WriteLn('round ', GRound, ': ', what, ': ', E.Message);
      for i := 0 to ExceptFrameCount - 1 do
         begin
         WriteLn('   ', BackTraceStrFunc(ExceptFrames[i]));
         end;
   finally
      GLock.Leave;
   end;
end;

procedure TOpener.Execute;
var
   round: integer;
   db: TLogConnection;
begin
   for round := 1 to GRounds do
      begin
      InterlockedIncrement(GReady);
      while GRound < round do      (* a spin, so that all start at once *)
         begin
         end;
      try
         (* The connection itself, so that a fault is not wrapped in our own error. *)
         db := TLogConnection.Create(nil);
         try
            db.DatabaseName := AnsiString(GFile);
            db.OpenFlags := [sofReadWrite];
            db.Open;
            (* Closing threads lock each other out for a moment, which is no fault. *)
            db.ExecutePragma('PRAGMA busy_timeout = 5000');
            db.ExecutePragma('PRAGMA schema_version');
            db.Close;
         finally
            db.Free;
         end;
      except
         on E: Exception do
            begin
            Note(E);
            end;
      end;
      InterlockedIncrement(GDone);
      end;
end;

var
   openers: array of TOpener;
   i, round: integer;
   db: TLogDatabase;
   started: QWord;
begin
   if ParamCount >= 1 then
      begin
      GRounds := StrToIntDef(ParamStr(1), GRounds);
      end;
   if ParamCount >= 2 then
      begin
      GThreads := StrToIntDef(ParamStr(2), GThreads);
      end;
   GLock := SyncObjs.TCriticalSection.Create;
   GKinds := TStringList.Create;
   GFile := string(GetTempFileName(GetTempDir(False), 'tr4wopen'));
   DeleteFile(GFile);
   db := TLogDatabase.Create;
   db.CreateNew(GFile);
   db.Free;

   started := GetTickCount64;
   SetLength(openers, GThreads);
   for i := 0 to High(openers) do
      begin
      openers[i] := TOpener.Create(False);
      end;
   for round := 1 to GRounds do
      begin
      while GReady < GThreads do
         begin
         Sleep(0);
         end;
      GReady := 0;
      GDone := 0;
      GRound := round;
      while GDone < GThreads do
         begin
         Sleep(0);
         end;
      end;
   for i := 0 to High(openers) do
      begin
      openers[i].WaitFor;
      openers[i].Free;
      end;
   WriteLn(GRounds, ' rounds of ', GThreads, ' threads in ', GetTickCount64 - started,
           ' ms: ', GFaults, ' access violation(s), ', GOther, ' other failure(s)');
   DeleteFile(GFile);
   DeleteFile(GFile + '-wal');
   DeleteFile(GFile + '-shm');
   GKinds.Free;
   GLock.Free;
   if GFaults + GOther > 0 then
      begin
      Halt(1);
      end;
end.
