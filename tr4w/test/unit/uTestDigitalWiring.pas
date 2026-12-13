unit uTestDigitalWiring;
{$I ..\..\src\tr4w.inc}

(* THE DIGITAL ENGINE IN THE MESSAGE PATHS (issue #460, stage 6).

  What these pin:
  - Escape in Digital aborts a busy engine and is spent; with nothing being
    sent it does nothing; outside Digital it never asks the engine at all
    (StopDigitalMessageOnEscape -- MainUnit's Escape only calls it, so the
    DECISION lives in LogCW where a test reaches it);
  - the busy test in Digital is the engine's IsBusy;
  - the slot binds the one done handler to every engine it installs and
    unbinds the engine it replaces;
  - a completed message runs the end-of-message job (auto-CQ re-arm, then
    the SO2R swap) exactly once; a failed message, an aborted one, or one
    with another still queued runs nothing;
  - MMTTY's PTT drop ends a message SendText started, once, and an abort's
    late drop never ends the next message.

  The end-of-message job is replaced by a counter (LogCW.DigitalMessageEndedJob),
  so the real tStartAutoCQ / BackToInactiveRadioAfterQSO are not run here;
  that they arm the timer and swap is bench work (docs/BENCH_QUEUE.md).
  Every global a test touches is saved and restored in a finally. *)

interface

uses
   uTR4WTestFramework;

type
   TDigitalWiringTests = class(TTestCase)
   protected
      procedure Test_ADigitalMessageEndsWithoutCWByCAT;
      procedure Test_EscapeInDigitalAbortsABusyEngine;
      procedure Test_EscapeInDigitalWithNothingSentDoesNothing;
      procedure Test_EscapeOutsideDigitalNeverAsksTheEngine;
      procedure Test_TheBusyTestFollowsTheEngine;
      procedure Test_ACompletedMessageRunsTheEndJobOnce;
      procedure Test_AFailedMessageRunsNoEndJob;
      procedure Test_AQueuedMessageDefersTheEndJob;
      procedure Test_TheSlotRebindsOnEngineChange;
      procedure Test_MmttyDropEndsOnlyASentMessage;
      procedure Test_MmttyAbortsLateDropEndsNothing;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uDigitalEngine,
   uMmttyEngine,
   uMMTTY,          (* MMTTY.mmttyTXIsOn *)
   LogCW,           (* StopDigitalMessageOnEscape, DigitalMessageBusy, DigitalMessageEndedJob *)
   LogWind,         (* ActiveMode *)
   LogSend,         (* SendCrypticCWString *)
   uSettingsModel,  (* Settings.Contest.DigitalModeEnable *)
   VC;              (* ModeType *)

type
   (* Records Abort and IsBusy; Busy is what IsBusy answers. *)
   TWiringEngine = class(TDigitalEngine)
   public
      Log: string;
      Busy: boolean;
      Sent: string;
      Ends: integer;
      procedure SendText(const aText: AnsiString); override;
      procedure EndMessage; override;
      procedure Abort; override;
      function IsBusy: boolean; override;
      function Name: string; override;
      procedure FireDone(aCompleted: boolean);
   end;

var
   EndJobRuns: integer = 0;

procedure TWiringEngine.SendText(const aText: AnsiString);
begin
   Log := Log + 'Send;';
   Sent := Sent + string(aText);
end;

procedure TWiringEngine.EndMessage;
begin
   Inc(Ends);
end;

procedure TWiringEngine.Abort;
begin
   Log := Log + 'Abort;';
   Busy := False;
end;

function TWiringEngine.IsBusy: boolean;
begin
   Log := Log + 'Busy;';
   Result := Busy;
end;

function TWiringEngine.Name: string;
begin
   Result := 'wiring';
end;

procedure TWiringEngine.FireDone(aCompleted: boolean);
begin
   if Assigned(OnMessageDone) then
      begin
      OnMessageDone(aCompleted);
      end;
end;

procedure CountEndJob;
begin
   Inc(EndJobRuns);
end;

procedure IgnorePost(Command: integer; lParam: integer);
begin
end;

procedure IgnorePTTOn;
begin
end;

(* THE BENCH FAILURE, 2026-12-13: F1 in Digital sent nothing to fldigi.  The
  end-of-message marker SendCrypticCWString appends was CW-by-CAT only, so with
  CW by CAT off EndMessage never ran and the engine held the text for ever.
  Every other test here sent the marker by hand; this one drives the REAL
  sender, with no CW-by-CAT radio, and wants the text and exactly one end. *)
procedure TDigitalWiringTests.Test_ADigitalMessageEndsWithoutCWByCAT;
var
   fake: TWiringEngine;
   saved: TDigitalEngine;
   savedMode: ModeType;
   savedEnable: boolean;
begin
   BeginTest('a digital message through SendCrypticCWString ends the message with CW by CAT off');
   fake := TWiringEngine.Create;
   saved := InstallDigitalEngine(fake);
   savedMode := ActiveMode;
   savedEnable := Settings.Contest.DigitalModeEnable;
   try
      ActiveMode := Digital;
      Settings.Contest.DigitalModeEnable := True;
      SendCrypticCWString('CQ TEST');
      CheckEquals('CQ TEST', fake.Sent, 'the message text reached the engine');
      CheckEquals(1, fake.Ends, 'EndMessage ran exactly once, with no CW-by-CAT radio');
   finally
      Settings.Contest.DigitalModeEnable := savedEnable;
      ActiveMode := savedMode;
      InstallDigitalEngine(saved);
      fake.Free;
   end;
end;

procedure TDigitalWiringTests.Test_EscapeInDigitalAbortsABusyEngine;
var
   fake: TWiringEngine;
   saved: TDigitalEngine;
   savedMode: ModeType;
begin
   BeginTest('Escape in Digital aborts a busy engine and is spent');
   fake := TWiringEngine.Create;
   fake.Busy := True;
   saved := InstallDigitalEngine(fake);
   savedMode := ActiveMode;
   try
      ActiveMode := Digital;
      CheckTrue(StopDigitalMessageOnEscape, 'Escape is spent');
      CheckEquals('Busy;Abort;', fake.Log, 'asked busy, then aborted');
   finally
      ActiveMode := savedMode;
      InstallDigitalEngine(saved);
      fake.Free;
   end;
end;

procedure TDigitalWiringTests.Test_EscapeInDigitalWithNothingSentDoesNothing;
var
   fake: TWiringEngine;
   saved: TDigitalEngine;
   savedMode: ModeType;
begin
   BeginTest('Escape in Digital with nothing being sent aborts nothing');
   fake := TWiringEngine.Create;
   saved := InstallDigitalEngine(fake);
   savedMode := ActiveMode;
   try
      ActiveMode := Digital;
      CheckFalse(StopDigitalMessageOnEscape, 'Escape goes on as before');
      CheckEquals('Busy;', fake.Log, 'asked busy only');

      (* And with no engine installed at all. *)
      InstallDigitalEngine(nil);
      CheckFalse(StopDigitalMessageOnEscape, 'no engine: Escape goes on');
   finally
      ActiveMode := savedMode;
      InstallDigitalEngine(saved);
      fake.Free;
   end;
end;

procedure TDigitalWiringTests.Test_EscapeOutsideDigitalNeverAsksTheEngine;
var
   fake: TWiringEngine;
   saved: TDigitalEngine;
   savedMode: ModeType;
begin
   BeginTest('Escape in CW, Phone and FM never asks the digital engine');
   fake := TWiringEngine.Create;
   fake.Busy := True;
   saved := InstallDigitalEngine(fake);
   savedMode := ActiveMode;
   try
      ActiveMode := CW;
      CheckFalse(StopDigitalMessageOnEscape, 'not spent in CW');
      ActiveMode := Phone;
      CheckFalse(StopDigitalMessageOnEscape, 'not spent in Phone');
      ActiveMode := FM;
      CheckFalse(StopDigitalMessageOnEscape, 'not spent in FM');
      CheckEquals('', fake.Log, 'the engine was never called: ' + fake.Log);
   finally
      ActiveMode := savedMode;
      InstallDigitalEngine(saved);
      fake.Free;
   end;
end;

procedure TDigitalWiringTests.Test_TheBusyTestFollowsTheEngine;
var
   fake: TWiringEngine;
   saved: TDigitalEngine;
begin
   BeginTest('the Digital busy test is the engine''s IsBusy');
   fake := TWiringEngine.Create;
   saved := InstallDigitalEngine(fake);
   try
      CheckFalse(DigitalMessageBusy, 'idle engine');
      fake.Busy := True;
      CheckTrue(DigitalMessageBusy, 'busy engine');
      InstallDigitalEngine(nil);
      CheckFalse(DigitalMessageBusy, 'no engine is never busy');
   finally
      InstallDigitalEngine(saved);
      fake.Free;
   end;
end;

procedure TDigitalWiringTests.Test_ACompletedMessageRunsTheEndJobOnce;
var
   fake: TWiringEngine;
   saved: TDigitalEngine;
   savedJob: TDigitalMessageEndedJob;
begin
   BeginTest('a completed digital message runs the end-of-message job once');
   fake := TWiringEngine.Create;
   saved := InstallDigitalEngine(fake);
   savedJob := DigitalMessageEndedJob;
   try
      DigitalMessageEndedJob := CountEndJob;
      EndJobRuns := 0;
      CheckTrue(Assigned(fake.OnMessageDone), 'the slot bound the done handler');
      fake.FireDone(True);
      CheckEquals(1, EndJobRuns, 'one completed message, one end job');
   finally
      DigitalMessageEndedJob := savedJob;
      InstallDigitalEngine(saved);
      fake.Free;
   end;
end;

procedure TDigitalWiringTests.Test_AFailedMessageRunsNoEndJob;
var
   fake: TWiringEngine;
   saved: TDigitalEngine;
   savedJob: TDigitalMessageEndedJob;
begin
   BeginTest('a failed or refused digital message runs no end-of-message job');
   fake := TWiringEngine.Create;
   saved := InstallDigitalEngine(fake);
   savedJob := DigitalMessageEndedJob;
   try
      DigitalMessageEndedJob := CountEndJob;
      EndJobRuns := 0;
      fake.FireDone(False);
      CheckEquals(0, EndJobRuns, 'no auto-CQ re-arm on a dead link');
   finally
      DigitalMessageEndedJob := savedJob;
      InstallDigitalEngine(saved);
      fake.Free;
   end;
end;

procedure TDigitalWiringTests.Test_AQueuedMessageDefersTheEndJob;
var
   fake: TWiringEngine;
   saved: TDigitalEngine;
   savedJob: TDigitalMessageEndedJob;
begin
   BeginTest('a message done with another still queued runs no end job yet');
   fake := TWiringEngine.Create;
   saved := InstallDigitalEngine(fake);
   savedJob := DigitalMessageEndedJob;
   try
      DigitalMessageEndedJob := CountEndJob;
      EndJobRuns := 0;
      fake.Busy := True;
      fake.FireDone(True);
      CheckEquals(0, EndJobRuns, 'the chained message is still going out');
      fake.Busy := False;
      fake.FireDone(True);
      CheckEquals(1, EndJobRuns, 'the last message ends it');
   finally
      DigitalMessageEndedJob := savedJob;
      InstallDigitalEngine(saved);
      fake.Free;
   end;
end;

procedure TDigitalWiringTests.Test_TheSlotRebindsOnEngineChange;
var
   first: TWiringEngine;
   second: TWiringEngine;
   saved: TDigitalEngine;
   savedJob: TDigitalMessageEndedJob;
begin
   BeginTest('the slot binds the done handler to each new engine and unbinds the old');
   first := TWiringEngine.Create;
   second := TWiringEngine.Create;
   saved := InstallDigitalEngine(first);
   savedJob := DigitalMessageEndedJob;
   try
      DigitalMessageEndedJob := CountEndJob;
      EndJobRuns := 0;
      CheckTrue(Assigned(first.OnMessageDone), 'first engine bound');
      InstallDigitalEngine(second);
      CheckFalse(Assigned(first.OnMessageDone), 'the replaced engine is unbound');
      CheckTrue(Assigned(second.OnMessageDone), 'the new engine is bound');
      first.FireDone(True);
      CheckEquals(0, EndJobRuns, 'the replaced engine ends nothing');
      second.FireDone(True);
      CheckEquals(1, EndJobRuns, 'the active engine ends its message');
   finally
      DigitalMessageEndedJob := savedJob;
      InstallDigitalEngine(saved);
      first.Free;
      second.Free;
   end;
end;

procedure TDigitalWiringTests.Test_MmttyDropEndsOnlyASentMessage;
var
   engine: TMmttyEngine;
   saved: TDigitalEngine;
   savedJob: TDigitalMessageEndedJob;
   savedPost: TMmttyPostProc;
   savedPTTOn: TMmttyPTTOnProc;
   savedTX: boolean;
begin
   BeginTest('MMTTY: a PTT drop ends a message TR4W sent, once');
   engine := TMmttyEngine.Create;
   saved := InstallDigitalEngine(engine);
   savedJob := DigitalMessageEndedJob;
   savedPost := MmttyPostHook;
   savedPTTOn := MmttyPTTOnHook;
   savedTX := MMTTY.mmttyTXIsOn;
   try
      DigitalMessageEndedJob := CountEndJob;
      MmttyPostHook := IgnorePost;
      MmttyPTTOnHook := IgnorePTTOn;
      MMTTY.mmttyTXIsOn := False;
      EndJobRuns := 0;

      engine.TransmitEnded;
      CheckEquals(0, EndJobRuns, 'a drop TR4W did not start ends nothing');

      engine.SendText('CQ');
      engine.SendText(' TEST');
      engine.TransmitEnded;
      CheckEquals(1, EndJobRuns, 'the drop after a send ends it');
      engine.TransmitEnded;
      CheckEquals(1, EndJobRuns, 'a second drop ends nothing more');
   finally
      MMTTY.mmttyTXIsOn := savedTX;
      MmttyPostHook := savedPost;
      MmttyPTTOnHook := savedPTTOn;
      DigitalMessageEndedJob := savedJob;
      InstallDigitalEngine(saved);
      engine.Free;
   end;
end;

procedure TDigitalWiringTests.Test_MmttyAbortsLateDropEndsNothing;
var
   engine: TMmttyEngine;
   saved: TDigitalEngine;
   savedJob: TDigitalMessageEndedJob;
   savedPost: TMmttyPostProc;
   savedPTTOn: TMmttyPTTOnProc;
   savedTX: boolean;
begin
   BeginTest('MMTTY: an aborted message ends nothing, even when its drop is late');
   engine := TMmttyEngine.Create;
   saved := InstallDigitalEngine(engine);
   savedJob := DigitalMessageEndedJob;
   savedPost := MmttyPostHook;
   savedPTTOn := MmttyPTTOnHook;
   savedTX := MMTTY.mmttyTXIsOn;
   try
      DigitalMessageEndedJob := CountEndJob;
      MmttyPostHook := IgnorePost;
      MmttyPTTOnHook := IgnorePTTOn;
      EndJobRuns := 0;

      (* Sent, on the air, aborted; the drop arrives AFTER the next send. *)
      engine.SendText('CQ');
      MMTTY.mmttyTXIsOn := True;
      engine.Abort;
      engine.SendText('NY4I');
      MMTTY.mmttyTXIsOn := False;
      engine.TransmitEnded;
      CheckEquals(0, EndJobRuns, 'the abort''s late drop ends nothing');

      (* The new message's own drop ends it. *)
      engine.TransmitEnded;
      CheckEquals(1, EndJobRuns, 'the next message''s drop ends it');
   finally
      MMTTY.mmttyTXIsOn := savedTX;
      MmttyPostHook := savedPost;
      MmttyPTTOnHook := savedPTTOn;
      DigitalMessageEndedJob := savedJob;
      InstallDigitalEngine(saved);
      engine.Free;
   end;
end;

procedure TDigitalWiringTests.RunAllTests;
begin
   Test_ADigitalMessageEndsWithoutCWByCAT;
   Test_EscapeInDigitalAbortsABusyEngine;
   Test_EscapeInDigitalWithNothingSentDoesNothing;
   Test_EscapeOutsideDigitalNeverAsksTheEngine;
   Test_TheBusyTestFollowsTheEngine;
   Test_ACompletedMessageRunsTheEndJobOnce;
   Test_AFailedMessageRunsNoEndJob;
   Test_AQueuedMessageDefersTheEndJob;
   Test_TheSlotRebindsOnEngineChange;
   Test_MmttyDropEndsOnlyASentMessage;
   Test_MmttyAbortsLateDropEndsNothing;
end;

end.
