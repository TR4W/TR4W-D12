unit uTestDigitalEngine;
{$I ..\..\src\tr4w.inc}

(* THE DIGITAL ENGINE SEAM (issue #460, stage 1).

  What these pin:
  - a Digital message reaches ActiveDigitalEngine, the CW-by-CAT terminator
    never does, and a CW-mode message never does;
  - MMTTY is the engine installed by default;
  - TMmttyEngine asks for exactly what LogCW's Digital arm asked for, in the
    same order: PTT on and switch-to-TX (only when the active radio is not
    transmitting AND PTT is enabled), one RXM_CHAR per byte, and last the
    switch-to-RX-after (unless Ctrl-A mode holds the transmitter).

  No MMTTY window and no keyer port: the engine's two calls out are recorded
  through uMmttyEngine's hooks, and the routing tests install a recording
  engine into the slot.  Every global a test touches is saved and restored
  in a finally. *)

interface

uses
   uTR4WTestFramework;

type
   TDigitalEngineTests = class(TTestCase)
   protected
      procedure Test_MmttyIsTheDefaultEngine;
      procedure Test_ADigitalMessageGoesToTheEngine;
      procedure Test_TheTerminatorIsNeverForwarded;
      procedure Test_ACWMessageNeverReachesTheEngine;
      procedure Test_MmttyOrderWithPTT;
      procedure Test_MmttyWithPTTDisabledRaisesNoPTT;
      procedure Test_MmttyWithPTTAlreadyOnRaisesNoPTT;
      procedure Test_MmttyInControlAModeStaysInTX;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uConfigValues,   (* Config.CWEnable *)
   SysUtils,
   uDigitalEngine,
   uMmttyEngine,
   uMMTTY,          (* MMTTY.mmttyTXIsOn *)
   uMmttyProtocol,  (* RXM_* *)
   LogCW,           (* AddStringToBuffer *)
   LogWind,         (* ActiveMode, CWEnabled *)
   LogRadio,        (* ActiveRadioPtr *)
   MainUnit,        (* CWByCATBufferTerminator *)
   VC,              (* ControlAMode, PTT_OFF, ModeType *)
   uSettingsModel;  (* Settings.Ptt.Enable *)

type
   (* Records every call made on it. *)
   TRecordingEngine = class(TDigitalEngine)
   public
      Log: string;
      procedure SendText(const aText: AnsiString); override;
      procedure Abort; override;
      function IsBusy: boolean; override;
      function Name: string; override;
   end;

var
   HookLog: string = '';

procedure TRecordingEngine.SendText(const aText: AnsiString);
begin
   Log := Log + 'Send(' + string(aText) + ');';
end;

procedure TRecordingEngine.Abort;
begin
   Log := Log + 'Abort;';
end;

function TRecordingEngine.IsBusy: boolean;
begin
   Log := Log + 'Busy;';
   Result := False;
end;

function TRecordingEngine.Name: string;
begin
   Result := 'recording';
end;

procedure RecordPost(Command: integer; lParam: integer);
begin
   HookLog := HookLog + Format('Post(%d,%d);', [Command, lParam]);
end;

procedure RecordPTTOn;
begin
   HookLog := HookLog + 'PTTOn;';
end;

(* The posts one byte makes, as the recorder writes them. *)
function CharPost(ch: AnsiChar): string;
begin
   Result := Format('Post(%d,%d);', [RXM_CHAR, Ord(ch)]);
end;

function PTTOnAndTX: string;
begin
   Result := 'PTTOn;' + Format('Post(%d,%d);', [RXM_PTT, RXM_PTT_SWITCH_TO_TX]);
end;

function RXAfter: string;
begin
   Result := Format('Post(%d,%d);', [RXM_PTT, RXM_PTT_SWITCH_TO_RX_AFTER_THE_TRANSMISSION_IS_COMPLETED]);
end;

procedure TDigitalEngineTests.Test_MmttyIsTheDefaultEngine;
begin
   BeginTest('MMTTY is the digital engine installed by default');
   CheckTrue(ActiveDigitalEngine <> nil, 'an engine is installed');
   CheckTrue(ActiveDigitalEngine is TMmttyEngine, 'the installed engine is MMTTY');
   CheckEquals('MMTTY', ActiveDigitalEngine.Name, 'its name');
end;

procedure TDigitalEngineTests.Test_ADigitalMessageGoesToTheEngine;
var
   fake: TRecordingEngine;
   saved: TDigitalEngine;
   savedMode: ModeType;
begin
   BeginTest('a Digital message is handed to the active digital engine, whole');
   fake := TRecordingEngine.Create;
   saved := InstallDigitalEngine(fake);
   savedMode := ActiveMode;
   try
      ActiveMode := Digital;
      AddStringToBuffer('CQ TEST NY4I', 0);
      CheckEquals('Send(CQ TEST NY4I);', fake.Log, 'one SendText with the text');
   finally
      ActiveMode := savedMode;
      InstallDigitalEngine(saved);
      fake.Free;
   end;
end;

procedure TDigitalEngineTests.Test_TheTerminatorIsNeverForwarded;
var
   fake: TRecordingEngine;
   saved: TDigitalEngine;
   savedMode: ModeType;
   savedPost: TMmttyPostProc;
   savedPTTOn: TMmttyPTTOnProc;
begin
   BeginTest('the CW-by-CAT terminator never reaches a digital engine');
   fake := TRecordingEngine.Create;
   saved := InstallDigitalEngine(fake);
   savedMode := ActiveMode;
   savedPost := MmttyPostHook;
   savedPTTOn := MmttyPTTOnHook;
   try
      ActiveMode := Digital;
      AddStringToBuffer(CWByCATBufferTerminator, 0);
      CheckEquals('', fake.Log, 'the recording engine was not called: ' + fake.Log);

      (* And through the real MMTTY engine: nothing is posted at all. *)
      InstallDigitalEngine(saved);
      MmttyPostHook := RecordPost;
      MmttyPTTOnHook := RecordPTTOn;
      HookLog := '';
      AddStringToBuffer(CWByCATBufferTerminator, 0);
      CheckEquals('', HookLog, 'MMTTY was asked for nothing: ' + HookLog);
   finally
      MmttyPostHook := savedPost;
      MmttyPTTOnHook := savedPTTOn;
      ActiveMode := savedMode;
      InstallDigitalEngine(saved);
      fake.Free;
   end;
end;

procedure TDigitalEngineTests.Test_ACWMessageNeverReachesTheEngine;
var
   fake: TRecordingEngine;
   saved: TDigitalEngine;
   savedMode: ModeType;
   savedEnable, savedEnabled: boolean;
begin
   (* The CW enables are OFF so no real keyer is driven; the CW path's own
     routing is pinned in uTestCWKeyer.  What this pins is that the Digital
     arm is reached by ActiveMode = Digital and by nothing else. *)
   BeginTest('a CW-mode message never reaches the digital engine');
   fake := TRecordingEngine.Create;
   saved := InstallDigitalEngine(fake);
   savedMode := ActiveMode;
   savedEnable := Config.CWEnable;
   savedEnabled := CWEnabled;
   try
      Config.CWEnable := False;
      CWEnabled := False;
      ActiveMode := CW;
      AddStringToBuffer('TEST', 700);
      CheckEquals('', fake.Log, 'CW: the digital engine was not called: ' + fake.Log);
   finally
      Config.CWEnable := savedEnable;
      CWEnabled := savedEnabled;
      ActiveMode := savedMode;
      InstallDigitalEngine(saved);
      fake.Free;
   end;
end;

(* Runs TMmttyEngine.SendText(aText) with the hooks recording and the three
  gates set as given; answers what was asked for. *)
function MmttyCallsFor(const aText: AnsiString; pttEnable, pttIsOn, controlA: boolean): string;
var
   engine: TMmttyEngine;
   savedPost: TMmttyPostProc;
   savedPTTOn: TMmttyPTTOnProc;
   savedPtt, savedControlA: boolean;
   savedStatus: PTTStatusType;
begin
   engine := TMmttyEngine.Create;
   savedPost := MmttyPostHook;
   savedPTTOn := MmttyPTTOnHook;
   savedPtt := Settings.Ptt.Enable;
   savedControlA := ControlAMode;
   savedStatus := ActiveRadioPtr.tPTTStatus;
   try
      MmttyPostHook := RecordPost;
      MmttyPTTOnHook := RecordPTTOn;
      Settings.Ptt.Enable := pttEnable;
      ControlAMode := controlA;
      if pttIsOn then
         begin
         ActiveRadioPtr.tPTTStatus := PTT_ON;
         end
      else
         begin
         ActiveRadioPtr.tPTTStatus := PTT_OFF;
         end;
      HookLog := '';
      engine.SendText(aText);
      Result := HookLog;
   finally
      ActiveRadioPtr.tPTTStatus := savedStatus;
      ControlAMode := savedControlA;
      Settings.Ptt.Enable := savedPtt;
      MmttyPTTOnHook := savedPTTOn;
      MmttyPostHook := savedPost;
      engine.Free;
   end;
end;

procedure TDigitalEngineTests.Test_MmttyOrderWithPTT;
begin
   BeginTest('MMTTY: PTT on and TX, then each byte, then RX after');
   CheckEquals(PTTOnAndTX + CharPost('A') + CharPost('B') + RXAfter,
               MmttyCallsFor('AB', True, False, False), 'the order');
end;

procedure TDigitalEngineTests.Test_MmttyWithPTTDisabledRaisesNoPTT;
begin
   BeginTest('MMTTY: with PTT disabled there is no PTT call and no switch to TX');
   CheckEquals(CharPost('A') + RXAfter,
               MmttyCallsFor('A', False, False, False), 'no PTT');
end;

procedure TDigitalEngineTests.Test_MmttyWithPTTAlreadyOnRaisesNoPTT;
begin
   BeginTest('MMTTY: a radio already transmitting gets no second PTT');
   CheckEquals(CharPost('A') + RXAfter,
               MmttyCallsFor('A', True, True, False), 'PTT already on');
end;

procedure TDigitalEngineTests.Test_MmttyInControlAModeStaysInTX;
begin
   BeginTest('MMTTY: Ctrl-A mode posts no switch back to RX');
   CheckEquals(PTTOnAndTX + CharPost('A'),
               MmttyCallsFor('A', True, False, True), 'Ctrl-A holds TX');
end;

procedure TDigitalEngineTests.RunAllTests;
begin
   Test_MmttyIsTheDefaultEngine;
   Test_ADigitalMessageGoesToTheEngine;
   Test_TheTerminatorIsNeverForwarded;
   Test_ACWMessageNeverReachesTheEngine;
   Test_MmttyOrderWithPTT;
   Test_MmttyWithPTTDisabledRaisesNoPTT;
   Test_MmttyWithPTTAlreadyOnRaisesNoPTT;
   Test_MmttyInControlAModeStaysInTX;
end;

end.
