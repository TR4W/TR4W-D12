unit uTestCPUKeyerTwoRadios;
{$I ..\..\src\tr4w.inc}

(*
  ISSUE 546: A CW MESSAGE FOR THE INACTIVE RADIO, WITH DTR/RTS KEYING.

  The CPU keyer drove the ACTIVE radio's lines whatever the message was for, so
  a CQ meant for the second radio keyed the first one's transmitter. These run
  the SHIPPED path -- TCWKeyerCPU.SendString, the real CW thread, PTT with its
  delay, the flush -- on two recording ports, and read back what each line did.

  NO HARDWARE. A TEdgePort is never opened: it answers IsOpen itself and writes
  every line change into one list, in order, across both radios. Whether two
  transmitters were ever on at once is read off that list (EverBothOn).
*)

interface

uses
   SysUtils,
   uTR4WTestFramework;

type
   TCPUKeyerTwoRadiosTests = class(TTestCase)
   protected
      procedure Test_AMessageForTheInactiveRadioKeysThatRadioOnly;
      procedure Test_TheMessageStaysOnItsRadioThroughASwap;
      procedure Test_AMessageForTheOtherRadioEndsTheOneBeingSent;
      procedure Test_EscapeDropsKeyAndPTTOnTheRadioBeingKeyed;
      procedure Test_AnEndedRunLeavesBothLinesDownAndNoAutoCQ;
      procedure Test_ARadioThatCannotBeKeyedKeysNothingAnywhere;
      procedure Test_AFaultOnThePortDropsPTTAndEndsTheThread;
      procedure Test_EachRadioHasItsOwnInvert;
      procedure Test_OneRadioKeysAsItDid;
      procedure Test_TextForTheActiveRadioReturnsToIt;
      procedure Test_TheMessagePrefixReachesTheOtherRadio;
      procedure Test_TwoKindsOfKeyerRefuseTheOtherRadio;
      procedure Test_TheCellAndTheTraceNameTheKeyedRadio;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
{$IFDEF WINDOWS}
   Windows,             (* CloseHandle -- the element clock's event *)
{$ENDIF}
   Classes,
   Forms,               (* Application.ProcessMessages -- the queued jobs *)
   SyncObjs,
   Log4D,
   VC,
   TF,                  (* ThreadStarted *)
   Tree,                (* CodeSpeed *)
   LogWind,             (* CWEnabled *)
   LogRadio,
   LogCW,
   LogK1EA,
   LogSubs1,            (* SendCrypticMessage *)
   MainUnit,
   uAppTimers,
   uCrashLog,           (* InstallCrashLog -- the main thread on record *)
   uCWKeyerBase,
   uCWKeyerCPU,
   uMainForm,           (* MainElement *)
   uPortAddress,
   uSerialPort,
   uSettingsModel,
   uTestLogCapture,
   uTestMainFormHarness,
   uTXInhibitView,
   uWinKey,
   uYCCCSO2R;

type
   TEdgeLog = class(TObject)
   private
      FLock: TCriticalSection;
      FOn: array[1..2, 0..1] of boolean;   (* [radio, 0 = DTR 1 = RTS] *)
      FEverOn: array[1..2] of boolean;
   public
      Text: string;           (* 'R2.RTS+ R2.DTR+ ...', changes only *)
      EverBothOn: boolean;
      constructor Create;
      destructor Destroy; override;
      procedure Note(aRadio, aLine: integer; aOn: boolean);
      procedure Clear;
      function AnyOn(aRadio: integer): boolean;
      function EverOn(aRadio: integer): boolean;
      function LineIsOn(aRadio, aLine: integer): boolean;
   end;

   TEdgePort = class(TSerialPort)
   private
      FLog: TEdgeLog;
      FRadio: integer;
   protected
      function GetIsOpen: Boolean; override;
   public
      AnswersOpen: boolean;
      RaisesOnKeyDown: boolean;
      Inverted: boolean;      (* DTR's sense only: the CW line of every test *)
      procedure SetDTR(aOn: Boolean); override;
      procedure SetRTS(aOn: Boolean); override;
   end;

   (* Two radios on two ports, DTR = CW and RTS = PTT, and every global these
     tests move, put back afterwards. *)
   TTwoPorts = class(TObject)
   private
      FName: array[1..2] of string;
      FPortValue: array[1..2] of PortType;
      FSerial: array[1..2] of TSerialPort;
      FDTR, FRTS: array[1..2] of tr4w_RTSDTRType;
      FCWByCAT, FSync, FLatch: array[1..2] of boolean;
      FPTT: array[1..2] of PTTStatusType;
      FSpeed: array[1..2] of integer;
      FMode: array[1..2] of ModeType;
      FTwoRadio: array[1..2] of TRMode;
      FReported: array[1..2] of boolean;
      FRadioName: array[1..2] of string;
      FInvert1, FInvert2: boolean;
      FActive, FInactive: RadioPtr;
      FActiveRadio, FInactiveRadio: RadioType;
      FSwapped, FOne, FTwo, FCWEnabled: boolean;
      FAutoSend, FWaitNext, FAutoCQ: boolean;
      FPttEnable, FPttVia, FTwoRadioMode: boolean;
      FDelay: integer;
      FCodeSpeed, FDisplayed: integer;
      FActiveMode: ModeType;
      FWk: LongBool;
      FYccc: boolean;
{$IFDEF WINDOWS}
      FEvent: System.THandle;
{$ENDIF}
      procedure Save(aIndex: integer; aRadio: RadioPtr);
      procedure Restore(aIndex: integer; aRadio: RadioPtr);
   public
      Log: TEdgeLog;
      Port: array[1..2] of TEdgePort;
      constructor Create;
      destructor Destroy; override;
      function WaitForEnd: boolean;
      function WaitForKeyDown(aRadio: integer): boolean;
   end;

const
   LINE_DTR = 0;
   LINE_RTS = 1;
   BUDGET_MS = 5000;

(* ---------------------------------------------------------------- the log - *)

constructor TEdgeLog.Create;
begin
   inherited Create;
   FLock := TCriticalSection.Create;
end;

destructor TEdgeLog.Destroy;
begin
   FLock.Free;
   inherited Destroy;
end;

procedure TEdgeLog.Note(aRadio, aLine: integer; aOn: boolean);
const
   LINE: array[0..1] of string = ('DTR', 'RTS');
   LEVEL: array[boolean] of string = ('-', '+');
begin
   FLock.Enter;
   try
      if FOn[aRadio, aLine] = aOn then
         begin
         Exit;      (* a level written again is no change on the wire *)
         end;
      FOn[aRadio, aLine] := aOn;
      Text := Text + 'R' + IntToStr(aRadio) + '.' + LINE[aLine] + LEVEL[aOn] + ' ';
      if aOn then
         begin
         FEverOn[aRadio] := True;
         end;
      if (FOn[1, 0] or FOn[1, 1]) and (FOn[2, 0] or FOn[2, 1]) then
         begin
         EverBothOn := True;
         end;
   finally
      FLock.Leave;
   end;
end;

procedure TEdgeLog.Clear;
begin
   FLock.Enter;
   try
      Text := '';
      EverBothOn := False;
      FEverOn[1] := False;
      FEverOn[2] := False;
   finally
      FLock.Leave;
   end;
end;

function TEdgeLog.AnyOn(aRadio: integer): boolean;
begin
   FLock.Enter;
   try
      Result := FOn[aRadio, 0] or FOn[aRadio, 1];
   finally
      FLock.Leave;
   end;
end;

function TEdgeLog.EverOn(aRadio: integer): boolean;
begin
   FLock.Enter;
   try
      Result := FEverOn[aRadio];
   finally
      FLock.Leave;
   end;
end;

function TEdgeLog.LineIsOn(aRadio, aLine: integer): boolean;
begin
   FLock.Enter;
   try
      Result := FOn[aRadio, aLine];
   finally
      FLock.Leave;
   end;
end;

(* --------------------------------------------------------------- the port - *)

function TEdgePort.GetIsOpen: Boolean;
begin
   Result := AnswersOpen;
end;

procedure TEdgePort.SetDTR(aOn: Boolean);
begin
   if RaisesOnKeyDown and aOn then
      begin
      raise Exception.Create('the port is gone');
      end;
   FLog.Note(FRadio, LINE_DTR, aOn xor Inverted);
end;

procedure TEdgePort.SetRTS(aOn: Boolean);
begin
   FLog.Note(FRadio, LINE_RTS, aOn);
end;

(* ------------------------------------------------------------ the fixture - *)

procedure TTwoPorts.Save(aIndex: integer; aRadio: RadioPtr);
begin
   FName[aIndex] := aRadio^.tKeyerPortName;
   FPortValue[aIndex] := aRadio^.tKeyerPort;
   FSerial[aIndex] := aRadio^.tKeyerSerialPort;
   FDTR[aIndex] := aRadio^.tr4w_keyer_DTR_state;
   FRTS[aIndex] := aRadio^.tr4w_keyer_rts_state;
   FCWByCAT[aIndex] := aRadio^.CWByCAT;
   FSync[aIndex] := aRadio^.CWSpeedSync;
   FLatch[aIndex] := aRadio^.CATPTTKeyed;
   FPTT[aIndex] := aRadio^.tPTTStatus;
   FSpeed[aIndex] := aRadio^.SpeedMemory;
   FMode[aIndex] := aRadio^.ModeMemory;
   FTwoRadio[aIndex] := aRadio^.tTwoRadioMode;
   FReported[aIndex] := CPUKeyerCannotKeyReported[aIndex];
   FRadioName[aIndex] := string(aRadio^.RadioName);

   Port[aIndex] := TEdgePort.Create('TESTPORT' + IntToStr(aIndex));
   Port[aIndex].FLog := Log;
   Port[aIndex].FRadio := aIndex;
   Port[aIndex].AnswersOpen := True;

   aRadio^.tKeyerPortName := 'TESTPORT' + IntToStr(aIndex);
   aRadio^.tKeyerPort := Serial1;
   aRadio^.tKeyerSerialPort := Port[aIndex];
   aRadio^.tr4w_keyer_DTR_state := RtsDtr_CW;
   aRadio^.tr4w_keyer_rts_state := RtsDtr_PTT;
   aRadio^.CWByCAT := False;
   aRadio^.CWSpeedSync := False;
   aRadio^.CATPTTKeyed := False;
   aRadio^.tPTTStatus := PTT_OFF;
   aRadio^.SpeedMemory := 40;
   aRadio^.ModeMemory := CW;
   aRadio^.tTwoRadioMode := TR0;
   CPUKeyerCannotKeyReported[aIndex] := False;
end;

procedure TTwoPorts.Restore(aIndex: integer; aRadio: RadioPtr);
begin
   aRadio^.tKeyerPortName := FName[aIndex];
   aRadio^.tKeyerPort := FPortValue[aIndex];
   aRadio^.tKeyerSerialPort := FSerial[aIndex];
   aRadio^.tr4w_keyer_DTR_state := FDTR[aIndex];
   aRadio^.tr4w_keyer_rts_state := FRTS[aIndex];
   aRadio^.CWByCAT := FCWByCAT[aIndex];
   aRadio^.CWSpeedSync := FSync[aIndex];
   aRadio^.CATPTTKeyed := FLatch[aIndex];
   aRadio^.tPTTStatus := FPTT[aIndex];
   aRadio^.SpeedMemory := FSpeed[aIndex];
   aRadio^.ModeMemory := FMode[aIndex];
   aRadio^.tTwoRadioMode := FTwoRadio[aIndex];
   aRadio^.RadioName := FRadioName[aIndex];
   CPUKeyerCannotKeyReported[aIndex] := FReported[aIndex];
   Port[aIndex].Free;
end;

constructor TTwoPorts.Create;
begin
   inherited Create;
   EnsureTestMainForm;
   InstallCrashLog;
   Log := TEdgeLog.Create;
   Save(1, @Radio1);
   Save(2, @Radio2);
   Radio1.RadioName := 'RIGONE';
   Radio2.RadioName := 'RIGTWO';
   FInvert1 := Radio1SerialInvert;
   FInvert2 := Radio2SerialInvert;
   FActive := ActiveRadioPtr;
   FInactive := InactiveRadioPtr;
   FActiveRadio := ActiveRadio;
   FInactiveRadio := InactiveRadio;
   FSwapped := KeyersSwapped;
   FOne := SendingOnRadioOne;
   FTwo := SendingOnRadioTwo;
   FCWEnabled := CWEnabled;
   FAutoSend := tAutoSendMode;
   FWaitNext := tWaitForNextChar;
   FAutoCQ := tAutoCQMode;
   FPttEnable := Settings.Ptt.Enable;
   FPttVia := Settings.Ptt.ViaCommands;
   FDelay := Settings.Ptt.TurnOnDelay;
   FTwoRadioMode := Settings.So2r.TwoRadioMode;
   FCodeSpeed := CodeSpeed;
   FDisplayed := DisplayedCodeSpeed;
   FActiveMode := ActiveMode;
   FWk := wkActive;
   FYccc := ycccActive;

   Radio1SerialInvert := False;
   Radio2SerialInvert := False;
   ActiveRadioPtr := @Radio1;
   InactiveRadioPtr := @Radio2;
   ActiveRadio := RadioOne;
   InactiveRadio := RadioTwo;
   KeyersSwapped := False;
   SendingOnRadioOne := True;
   SendingOnRadioTwo := False;
   CWEnabled := True;
   tAutoSendMode := False;
   tWaitForNextChar := False;
   tAutoCQMode := False;
   Settings.Ptt.Enable := True;
   Settings.Ptt.ViaCommands := False;
   Settings.Ptt.TurnOnDelay := 5;
   CodeSpeed := 40;
   DisplayedCodeSpeed := 40;
   ActiveMode := CW;
   wkActive := False;
   ycccActive := False;
   CPUKeyerRadio := nil;
   CWBufferStart := CWBufferEnd;
{$IFDEF WINDOWS}
   (* The program makes it at start-up; without it no element waits at all. *)
   FEvent := tCW_Event;
   tCW_Event := CreateCWElementEvent;
{$ENDIF}
end;

destructor TTwoPorts.Destroy;
begin
   EndCPUKeyerRun('the test is over');
   Application.ProcessMessages;
   StopAppTimer(atAutoCQ);
{$IFDEF WINDOWS}
   CloseHandle(tCW_Event);
   tCW_Event := FEvent;
{$ENDIF}
   CPUKeyerRadio := nil;
   ActiveRadioPtr := FActive;
   InactiveRadioPtr := FInactive;
   ActiveRadio := FActiveRadio;
   InactiveRadio := FInactiveRadio;
   KeyersSwapped := FSwapped;
   SendingOnRadioOne := FOne;
   SendingOnRadioTwo := FTwo;
   CWEnabled := FCWEnabled;
   tAutoSendMode := FAutoSend;
   tWaitForNextChar := FWaitNext;
   tAutoCQMode := FAutoCQ;
   Settings.Ptt.Enable := FPttEnable;
   Settings.Ptt.ViaCommands := FPttVia;
   Settings.Ptt.TurnOnDelay := FDelay;
   Settings.So2r.TwoRadioMode := FTwoRadioMode;
   ActiveMode := FActiveMode;
   wkActive := FWk;
   ycccActive := FYccc;
   Radio1SerialInvert := FInvert1;
   Radio2SerialInvert := FInvert2;
   Restore(1, @Radio1);
   Restore(2, @Radio2);
   CodeSpeed := FCodeSpeed;
   DisplayedCodeSpeed := FDisplayed;
   ResetTXInhibitAlerts;
   Application.ProcessMessages;
   Log.Free;
   inherited Destroy;
end;

function TTwoPorts.WaitForEnd: boolean;
var
   started: QWord;
begin
   started := GetTickCount64;
   while ThreadStarted(CWThreadID) and (GetTickCount64 - started < BUDGET_MS) do
      begin
      Sleep(1);
      end;
   Result := not ThreadStarted(CWThreadID);
end;

function TTwoPorts.WaitForKeyDown(aRadio: integer): boolean;
var
   started: QWord;
begin
   started := GetTickCount64;
   while (not Log.LineIsOn(aRadio, LINE_DTR)) and
         (GetTickCount64 - started < BUDGET_MS) do
      begin
      Sleep(1);
      end;
   Result := Log.LineIsOn(aRadio, LINE_DTR);
end;

(* -------------------------------------------------------------- the tests - *)

procedure TCPUKeyerTwoRadiosTests.Test_AMessageForTheInactiveRadioKeysThatRadioOnly;
var
   fx: TTwoPorts;
begin
   BeginTest('Test_AMessageForTheInactiveRadioKeysThatRadioOnly');
   fx := TTwoPorts.Create;
   try
      SetUpToSendOnInactiveRadio;
      fx.Log.Clear;
      KeyerCPU.SendString('E', 0);
      CheckTrue(fx.WaitForEnd, 'the message ended');
      CheckEquals('R2.RTS+ R2.DTR+ R2.DTR- R2.RTS- ', fx.Log.Text,
                  'PTT, one dit, PTT off -- on radio 2, and nothing on radio 1');
      CheckTrue(Radio2.tPTTStatus = PTT_OFF, 'radio 2 is not left transmitting');
      CheckTrue(Radio1.tPTTStatus = PTT_OFF, 'radio 1 never was');

      (* And with radio 2 active, the inactive one is radio 1. *)
      ActiveRadioPtr := @Radio2;
      InactiveRadioPtr := @Radio1;
      ActiveRadio := RadioTwo;
      InactiveRadio := RadioOne;
      SetUpToSendOnActiveRadio;
      SetUpToSendOnInactiveRadio;
      fx.Log.Clear;
      KeyerCPU.SendString('E', 0);
      CheckTrue(fx.WaitForEnd, 'the message ended');
      CheckEquals('R1.RTS+ R1.DTR+ R1.DTR- R1.RTS- ', fx.Log.Text, 'the other way round');
   finally
      fx.Free;
   end;
end;

(* The radio is decided when the message starts. ActiveRadioPtr and the swap
  flag move under it here with no flush, which no operator action does -- that
  is the point: nothing but the message's end may move the lines. *)
procedure TCPUKeyerTwoRadiosTests.Test_TheMessageStaysOnItsRadioThroughASwap;
var
   fx: TTwoPorts;
begin
   BeginTest('Test_TheMessageStaysOnItsRadioThroughASwap');
   fx := TTwoPorts.Create;
   try
      SetUpToSendOnInactiveRadio;
      fx.Log.Clear;
      KeyerCPU.SendString('EEEEE', 0);
      CheckTrue(fx.WaitForKeyDown(2), 'radio 2 is being keyed');
      KeyersSwapped := False;
      CheckTrue(fx.WaitForEnd, 'the message ended');
      CheckEquals('R2.RTS+ R2.DTR+ R2.DTR- R2.DTR+ R2.DTR- R2.DTR+ R2.DTR- ' +
                  'R2.DTR+ R2.DTR- R2.DTR+ R2.DTR- R2.RTS- ', fx.Log.Text,
                  'the swap flag changed: all five dits and the PTT release on radio 2');

      (* On the ACTIVE radio, which stops being active half way. *)
      fx.Log.Clear;
      KeyerCPU.SendString('EEEEE', 0);
      CheckTrue(fx.WaitForKeyDown(1), 'radio 1 is being keyed');
      ActiveRadioPtr := @Radio2;
      InactiveRadioPtr := @Radio1;
      ActiveRadio := RadioTwo;
      InactiveRadio := RadioOne;
      CheckTrue(fx.WaitForEnd, 'the message ended');
      CheckEquals('R1.RTS+ R1.DTR+ R1.DTR- R1.DTR+ R1.DTR- R1.DTR+ R1.DTR- ' +
                  'R1.DTR+ R1.DTR- R1.DTR+ R1.DTR- R1.RTS- ', fx.Log.Text,
                  'the active radio changed: every element and the PTT release on radio 1');
   finally
      fx.Free;
   end;
end;

procedure TCPUKeyerTwoRadiosTests.Test_AMessageForTheOtherRadioEndsTheOneBeingSent;
var
   fx: TTwoPorts;
   offAt, onAt: integer;
   i: integer;
begin
   BeginTest('Test_AMessageForTheOtherRadioEndsTheOneBeingSent');
   fx := TTwoPorts.Create;
   try
      (* THROUGH THE REAL SET-UP, as a Ctrl-A message arrives. *)
      fx.Log.Clear;
      KeyerCPU.SendString('0000000000', 0);
      CheckTrue(fx.WaitForKeyDown(1), 'radio 1 is being keyed');
      SetUpToSendOnInactiveRadio;
      KeyerCPU.SendString('E', 0);
      CheckTrue(fx.WaitForEnd, 'the second message ended');
      CheckFalse(fx.Log.EverBothOn, 'never two transmitters: ' + fx.Log.Text);
      offAt := Pos('R1.RTS- ', fx.Log.Text);
      onAt := Pos('R2.RTS+ ', fx.Log.Text);
      CheckTrue((offAt > 0) and (onAt > offAt), 'radio 1 was off before radio 2 went on');
      CheckTrue(Pos('R1', Copy(fx.Log.Text, onAt, MaxInt)) = 0,
                'and radio 1 was not touched after that');

      (* WITH NO FLUSH BEFORE IT: the keyer alone holds the rule. Many times, at
        whatever instant of an element it falls. *)
      for i := 1 to 10 do
         begin
         KeyersSwapped := False;
         KeyerCPU.SendString('00000', 0);
         Sleep(25 + i);
         KeyersSwapped := True;
         KeyerCPU.SendString('00000', 0);
         Sleep(25 + i);
         end;
      EndCPUKeyerRun('test');
      CheckFalse(fx.Log.EverBothOn, 'twenty messages, radio after radio: never two on');
      CheckTrue(fx.Log.EverOn(1) and fx.Log.EverOn(2), 'and both were keyed');
      CheckFalse(fx.Log.AnyOn(1) or fx.Log.AnyOn(2), 'all four lines are down');
   finally
      fx.Free;
   end;
end;

procedure TCPUKeyerTwoRadiosTests.Test_EscapeDropsKeyAndPTTOnTheRadioBeingKeyed;
var
   fx: TTwoPorts;
begin
   BeginTest('Test_EscapeDropsKeyAndPTTOnTheRadioBeingKeyed');
   fx := TTwoPorts.Create;
   try
      SetUpToSendOnInactiveRadio;
      fx.Log.Clear;
      KeyerCPU.SendString('0000000000', 0);
      CheckTrue(fx.WaitForKeyDown(2), 'radio 2 is being keyed');
      FlushCWBufferAndClearPTT('test: Escape');      (* what Escape_proc calls *)
      CheckFalse(fx.Log.LineIsOn(2, LINE_RTS), 'PTT is down on radio 2 at once');
      CheckTrue(Radio2.tPTTStatus = PTT_OFF, 'and TR4W says so');
      CheckTrue(fx.WaitForEnd, 'the CW thread ended');
      CheckFalse(fx.Log.AnyOn(1) or fx.Log.AnyOn(2), 'every line is down: ' + fx.Log.Text);
      CheckFalse(fx.Log.EverOn(1), 'radio 1 was never keyed');

      (* THE FLUSH ALONE (a function key): the thread drops PTT as it ends. *)
      fx.Log.Clear;
      KeyerCPU.SendString('0000000000', 0);
      CheckTrue(fx.WaitForKeyDown(2), 'radio 2 is being keyed again');
      FlushCWBuffer;
      CheckTrue(fx.WaitForEnd, 'the CW thread ended');
      CheckFalse(fx.Log.AnyOn(1) or fx.Log.AnyOn(2), 'every line is down after a flush');

      (* THE KEY ITSELF, with the active radio's mode reported as Phone while the
        CW goes out on the other one. *)
      fx.Log.Clear;
      KeyerCPU.SendString('0000000000', 0);
      CheckTrue(fx.WaitForKeyDown(2), 'radio 2 is being keyed once more');
      ActiveMode := Phone;
      Escape_proc;
      ActiveMode := CW;
      CheckFalse(fx.Log.LineIsOn(2, LINE_RTS), 'Escape drops radio 2''s PTT');
      CheckTrue(fx.WaitForEnd, 'and the CW thread ended');
      CheckFalse(fx.Log.AnyOn(1) or fx.Log.AnyOn(2), 'every line is down after Escape');
   finally
      fx.Free;
   end;
end;

(* Reset Radio Ports, a profile change and the program's end all call this. *)
procedure TCPUKeyerTwoRadiosTests.Test_AnEndedRunLeavesBothLinesDownAndNoAutoCQ;
var
   fx: TTwoPorts;
begin
   BeginTest('Test_AnEndedRunLeavesBothLinesDownAndNoAutoCQ');
   fx := TTwoPorts.Create;
   try
      CheckTrue(EndCPUKeyerRun('nothing to end'), 'with no message there is nothing to do');
      CheckEquals('', fx.Log.Text, 'and no line moves');

      SetUpToSendOnInactiveRadio;
      tAutoCQMode := True;
      tWaitForNextChar := True;       (* would keep the thread, and PTT, up *)
      KeyerCPU.SendString('00000', 0);
      CheckTrue(fx.WaitForKeyDown(2), 'radio 2 is being keyed');
      CheckTrue(EndCPUKeyerRun('test'), 'ended');
      CheckFalse(ThreadStarted(CWThreadID), 'no CW thread is left when it returns');
      CheckFalse(fx.Log.AnyOn(1) or fx.Log.AnyOn(2), 'every line is down');
      Sleep(50);
      Application.ProcessMessages;
      CheckFalse(AppTimerRunning(atAutoCQ), 'an ended message starts no auto-CQ');

      tWaitForNextChar := False;
      tAutoSendMode := True;          (* auto-send waits for typed text *)
      KeyerCPU.SendString('E', 0);
      CheckTrue(fx.WaitForKeyDown(2), 'radio 2 is being keyed');
      CheckTrue(EndCPUKeyerRun('test'), 'ended while auto-send waited');
      CheckFalse(fx.Log.AnyOn(1) or fx.Log.AnyOn(2), 'every line is down');
   finally
      fx.Free;
   end;
end;

procedure TCPUKeyerTwoRadiosTests.Test_ARadioThatCannotBeKeyedKeysNothingAnywhere;
var
   fx: TTwoPorts;
   capture: TCaptureAppender;
   keep: ILogAppender;
   savedLevel: TLogLevel;

   procedure Refused(const aWhat: string);
   begin
      fx.Log.Clear;
      capture.Lines.Clear;
      KeyerCPU.SendString('EEE', 0);
      CheckFalse(ThreadStarted(CWThreadID), aWhat + ': no CW thread was started');
      Sleep(60);
      CheckEquals('', fx.Log.Text, aWhat + ': no line moved on either radio');
      CheckTrue(KeyerCPU.KeyedRadio = nil, aWhat + ': the keyer says it keys no radio');
      CheckTrue(CWBufferStart = CWBufferEnd, aWhat + ': nothing waits in the buffer');
   end;

begin
   BeginTest('Test_ARadioThatCannotBeKeyedKeysNothingAnywhere');
   fx := TTwoPorts.Create;
   capture := TCaptureAppender.Create('two-radios-refused');
   keep := capture;
   savedLevel := logger.Level;
   logger.Level := Log4D.Warn;
   logger.AddAppender(keep);
   try
      SetUpToSendOnInactiveRadio;

      Radio2.tKeyerSerialPort := nil;
      Refused('no port object');
      CheckTrue(Pos('RIGTWO', capture.Lines.Text) > 0, 'the log names the radio');
      Application.ProcessMessages;
      CheckEquals('CW not sent: RIGTWO cannot be keyed',
                  string(MainElement(mweQuickCommand).Caption), 'and so does the notice');

      Radio2.tKeyerSerialPort := fx.Port[2];
      fx.Port[2].AnswersOpen := False;
      Refused('the port is not open');

      fx.Port[2].AnswersOpen := True;
      Radio2.tr4w_keyer_DTR_state := RtsDtr_OFF;
      Refused('no line set to CW');
      Radio2.tr4w_keyer_DTR_state := RtsDtr_CW;

      Radio2.tKeyerPortName := '';
      Radio2.tKeyerPort := NoPort;
      Refused('no keyer port configured');

      (* A refused message leaves nothing behind that silences the next one. *)
      SendCrypticMessage('E');
      CheckTrue(fx.WaitForEnd, 'ended');
      CheckEquals('R1.RTS+ R1.DTR+ R1.DTR- R1.RTS- ', fx.Log.Text,
                  'the active radio is keyed by the next message');
   finally
      logger.RemoveAppender(keep);
      logger.Level := savedLevel;
      keep := nil;
      fx.Free;
   end;
end;

procedure TCPUKeyerTwoRadiosTests.Test_AFaultOnThePortDropsPTTAndEndsTheThread;
var
   fx: TTwoPorts;
begin
   BeginTest('Test_AFaultOnThePortDropsPTTAndEndsTheThread');
   fx := TTwoPorts.Create;
   try
      SetUpToSendOnInactiveRadio;
      fx.Log.Clear;
      fx.Port[2].RaisesOnKeyDown := True;
      KeyerCPU.SendString('EEE', 0);
      CheckTrue(fx.WaitForEnd, 'the CW thread ended');
      CheckEquals('R2.RTS+ R2.RTS- ', fx.Log.Text, 'PTT went down on the radio it was up on');
      fx.Port[2].RaisesOnKeyDown := False;
      fx.Log.Clear;
      KeyerCPU.SendString('E', 0);
      CheckTrue(fx.WaitForEnd, 'and the next message keys');
      CheckEquals('R2.RTS+ R2.DTR+ R2.DTR- R2.RTS- ', fx.Log.Text, 'on the same radio');
   finally
      fx.Free;
   end;
end;

procedure TCPUKeyerTwoRadiosTests.Test_EachRadioHasItsOwnInvert;
var
   fx: TTwoPorts;
begin
   BeginTest('Test_EachRadioHasItsOwnInvert');
   fx := TTwoPorts.Create;
   try
      (* The port turns the level round, as the interface does, so the log is
        in key terms: a line driven with the other radio's flag reads the
        wrong way round. *)
      Radio2SerialInvert := True;
      fx.Port[2].Inverted := True;
      SetUpToSendOnInactiveRadio;
      fx.Log.Clear;
      KeyerCPU.SendString('E', 0);
      CheckTrue(fx.WaitForEnd, 'ended');
      CheckEquals('R2.RTS+ R2.DTR+ R2.DTR- R2.RTS- ', fx.Log.Text, 'radio 2, inverted');
      SetUpToSendOnActiveRadio;
      fx.Log.Clear;
      KeyerCPU.SendString('E', 0);
      CheckTrue(fx.WaitForEnd, 'ended');
      CheckEquals('R1.RTS+ R1.DTR+ R1.DTR- R1.RTS- ', fx.Log.Text,
                  'radio 1, not inverted, and radio 2''s key does not move');
   finally
      fx.Free;
   end;
end;

(* THE PIN: one radio, two radio mode off. *)
procedure TCPUKeyerTwoRadiosTests.Test_OneRadioKeysAsItDid;
var
   fx: TTwoPorts;
begin
   BeginTest('Test_OneRadioKeysAsItDid');
   fx := TTwoPorts.Create;
   try
      Settings.So2r.TwoRadioMode := False;
      Radio2.tKeyerPortName := '';
      Radio2.tKeyerPort := NoPort;
      Radio2.tKeyerSerialPort := nil;

      fx.Log.Clear;
      KeyerCPU.SendString('E', 0);
      KeyerCPU.SendString('E', 0);     (* joins the message being sent *)
      CheckTrue(fx.WaitForEnd, 'ended');
      CheckEquals('R1.RTS+ R1.DTR+ R1.DTR- R1.DTR+ R1.DTR- R1.RTS- ', fx.Log.Text,
                  'one PTT over both texts, on radio 1');
      CheckTrue(KeyerCPU.KeyedRadio = @Radio1, 'the keyed radio is the active one');

      (* A message for the inactive radio is refused with two radio mode off
        (issue 545): nothing is keyed, on this radio either. *)
      fx.Log.Clear;
      CheckFalse(SendCrypticMessage(ControlA + 'E'), 'refused');
      CheckFalse(ThreadStarted(CWThreadID), 'no CW thread was started');
      CheckEquals('', fx.Log.Text, 'and no line moved');
      CheckFalse(KeyersSwapped, 'the keyers are not swapped');

      (* AND THE KEYER IS NOT LEFT SILENT BY IT, nor by a message that was ended
        by Reset Radio Ports or a profile change. *)
      SendCrypticMessage('E');
      CheckTrue(fx.WaitForEnd, 'ended');
      CheckEquals('R1.RTS+ R1.DTR+ R1.DTR- R1.RTS- ', fx.Log.Text,
                  'the next message after a refused one is sent on radio 1');
      KeyerCPU.SendString('00000', 0);
      CheckTrue(fx.WaitForKeyDown(1), 'radio 1 is being keyed');
      CheckTrue(EndCPUKeyerRun('test'), 'ended');
      fx.Log.Clear;
      SendCrypticMessage('E');
      CheckTrue(fx.WaitForEnd, 'ended');
      CheckEquals('R1.RTS+ R1.DTR+ R1.DTR- R1.RTS- ', fx.Log.Text,
                  'and so is the next one after an ended one');

      (* A radio that cannot key: the thread runs and keys nothing, as before,
        and nothing is refused. *)
      Radio1.tKeyerSerialPort := nil;
      fx.Log.Clear;
      KeyerCPU.SendString('E', 0);
      CheckTrue(ThreadStarted(CWThreadID), 'the active radio is not refused');
      CheckTrue(fx.WaitForEnd, 'ended');
      CheckEquals('', fx.Log.Text, 'and nothing is keyed');
      Radio1.tKeyerSerialPort := fx.Port[1];
   finally
      fx.Free;
   end;
end;

procedure TCPUKeyerTwoRadiosTests.Test_TextForTheActiveRadioReturnsToIt;
var
   fx: TTwoPorts;
begin
   BeginTest('Test_TextForTheActiveRadioReturnsToIt');
   fx := TTwoPorts.Create;
   try
      (* The swap flag outlives the message it was set for. *)
      SetUpToSendOnInactiveRadio;
      KeyerCPU.SendString('E', 0);
      CheckTrue(fx.WaitForEnd, 'ended');
      CheckTrue(KeyersSwapped, 'precondition: still swapped');
      fx.Log.Clear;
      SendStringAndStop('E');
      CheckTrue(fx.WaitForEnd, 'ended');
      CheckEquals('R1.RTS+ R1.DTR+ R1.DTR- R1.RTS- ', fx.Log.Text,
                  'a QTC, QRV or DE and the call go to the active radio');
   finally
      fx.Free;
   end;
end;

(* The whole road an operator's message takes. *)
procedure TCPUKeyerTwoRadiosTests.Test_TheMessagePrefixReachesTheOtherRadio;
var
   fx: TTwoPorts;
begin
   BeginTest('Test_TheMessagePrefixReachesTheOtherRadio');
   fx := TTwoPorts.Create;
   try
      Settings.So2r.TwoRadioMode := True;
      Radio2.SpeedMemory := 50;
      fx.Log.Clear;
      SendCrypticMessage(ControlA + 'E');
      CheckEquals(50, CodeSpeed, 'at radio 2''s speed');
      CheckTrue(fx.WaitForEnd, 'ended');
      CheckEquals('R2.RTS+ R2.DTR+ R2.DTR- R2.RTS- ', fx.Log.Text, 'Ctrl-A: radio 2');

      fx.Log.Clear;
      SendCrypticMessage('E');
      CheckEquals(40, CodeSpeed, 'back at radio 1''s speed');
      CheckTrue(fx.WaitForEnd, 'ended');
      CheckEquals('R1.RTS+ R1.DTR+ R1.DTR- R1.RTS- ', fx.Log.Text, 'none: radio 1');
      CheckFalse(fx.Log.EverBothOn, 'never two on');
   finally
      fx.Free;
   end;
end;

(* ActiveCWKeyer goes by the ACTIVE radio. Where the other radio is keyed in
  another way the message is refused and said so -- never keyed here. *)
procedure TCPUKeyerTwoRadiosTests.Test_TwoKindsOfKeyerRefuseTheOtherRadio;
var
   fx: TTwoPorts;
   capture: TCaptureAppender;
   keep: ILogAppender;
   savedLevel: TLogLevel;
begin
   BeginTest('Test_TwoKindsOfKeyerRefuseTheOtherRadio');
   fx := TTwoPorts.Create;
   capture := TCaptureAppender.Create('two-kinds');
   keep := capture;
   savedLevel := logger.Level;
   logger.Level := Log4D.Warn;
   logger.AddAppender(keep);
   try
      (* Radio 1 by DTR, radio 2 by CAT: its keyer port is released to CAT. *)
      SetUpToSendOnInactiveRadio;
      Radio2.CWByCAT := True;
      Radio2.tKeyerPortName := '';
      Radio2.tKeyerPort := NoPort;
      Radio2.tKeyerSerialPort := nil;
      CheckTrue(ActiveCWKeyer = KeyerCPU, 'the active radio''s keyer is asked');
      fx.Log.Clear;
      ActiveCWKeyer.SendString('EEE', 0);
      Sleep(60);
      CheckEquals('', fx.Log.Text, 'nothing is keyed');
      CheckTrue(Pos('CW for RIGTWO was not sent', capture.Lines.Text) > 0, 'and it is said');

      (* The active radio by CAT, the other one by DTR: the CAT keyer is asked,
        and it dropped the message without a word. *)
      Radio2.CWByCAT := False;
      Sleep(1600);                 (* the notice gap: this is another message *)
      capture.Lines.Clear;
      KeyerCAT.SendString('EEE', 0);
      CheckTrue(Pos('CW for RIGTWO was not sent', capture.Lines.Text) > 0,
                'the CAT keyer says so too');
      CheckEquals('', fx.Log.Text, 'and nothing is keyed');
   finally
      logger.RemoveAppender(keep);
      logger.Level := savedLevel;
      keep := nil;
      fx.Free;
   end;
end;

procedure TCPUKeyerTwoRadiosTests.Test_TheCellAndTheTraceNameTheKeyedRadio;
var
   fx: TTwoPorts;
   capture: TCaptureAppender;
   keep: ILogAppender;
   savedLevel: TLogLevel;
begin
   BeginTest('Test_TheCellAndTheTraceNameTheKeyedRadio');
   fx := TTwoPorts.Create;
   capture := TCaptureAppender.Create('two-radios-trace');
   keep := capture;
   savedLevel := logger.Level;
   logger.Level := Log4D.Trace;
   logger.AddAppender(keep);
   try
      (* Radio 2 keys on RTS, so the cell can tell the two apart. *)
      Radio2.tr4w_keyer_DTR_state := RtsDtr_PTT;
      Radio2.tr4w_keyer_rts_state := RtsDtr_CW;
      SetUpToSendOnInactiveRadio;
      CheckTrue(KeyerCPU.KeyedRadio = @Radio2, 'the TX-inhibit warning asks about radio 2');
      CheckEquals('DTR', KeyerCPU.MethodLabel, 'at rest the cell is the active radio''s');
      KeyerCPU.SendString('000', 0);
      CheckEquals('RTS', KeyerCPU.MethodLabel, 'while radio 2 is keyed it is radio 2''s');
      CheckTrue(TXInhibitAlertOf(@Radio2).ProgramKeyUp or fx.Log.LineIsOn(2, LINE_DTR),
                'the key-up is noted on radio 2');
      CheckTrue(fx.WaitForEnd, 'ended');
      Sleep(20);
      CheckEquals('DTR', KeyerCPU.MethodLabel, 'and back');
      CheckTrue(Pos('CPU keyer run on RIGTWO: 15 key-down elements', capture.Lines.Text) > 0,
                'the run is reported for radio 2');
      CheckTrue(Pos('CPU keyer run on RIGONE', capture.Lines.Text) = 0, 'not for radio 1');
   finally
      logger.RemoveAppender(keep);
      logger.Level := savedLevel;
      keep := nil;
      fx.Free;
   end;
end;

procedure TCPUKeyerTwoRadiosTests.RunAllTests;
begin
   Test_AMessageForTheInactiveRadioKeysThatRadioOnly;
   Test_TheMessageStaysOnItsRadioThroughASwap;
   Test_AMessageForTheOtherRadioEndsTheOneBeingSent;
   Test_EscapeDropsKeyAndPTTOnTheRadioBeingKeyed;
   Test_AnEndedRunLeavesBothLinesDownAndNoAutoCQ;
   Test_ARadioThatCannotBeKeyedKeysNothingAnywhere;
   Test_AFaultOnThePortDropsPTTAndEndsTheThread;
   Test_EachRadioHasItsOwnInvert;
   Test_OneRadioKeysAsItDid;
   Test_TextForTheActiveRadioReturnsToIt;
   Test_TheMessagePrefixReachesTheOtherRadio;
   Test_TwoKindsOfKeyerRefuseTheOtherRadio;
   Test_TheCellAndTheTraceNameTheKeyedRadio;
end;

end.
