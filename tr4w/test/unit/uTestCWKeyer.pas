unit uTestCWKeyer;
{$I ..\..\src\tr4w.inc}

{
  CW keyer factory -- selection and capability tests (plan T1-T3, T8).

  FLAGS ONLY -- no hardware opens, no threads: ActiveCWKeyer is a pure
  function of four globals (Radio1.CWByCAT + capability, wkActive,
  ycccActive), and these tests drive exactly those.  Fixture facts:
  ActiveRadioPtr is the typed const @Radio1, and uRadioRegistry.SupportsFor
  answers instance-free -- both hold without app startup.

  Every test saves and restores the globals it touches in try..finally, so
  test order cannot leak state.
}

interface

uses
  uConfigValues,
   Classes,             (* TStringList *)
   SysUtils, uTR4WTestFramework, uCWKeyerBase, uWinKey, uYCCCSO2R,
   LogRadio, LogCW,
   uKeyerConfigApply,   (* SetWinKeyerRadios *)
   Tree,       // CodeSpeed
   LogWind,    // CWEnabled, DisplayedCodeSpeed
   MainUnit, uAppLogger,   // CWByCATBufferTerminator
   VC;         // tAutoSendMode, InterfacedRadioType

type
   TCWKeyerTests = class(TTestCase)
   protected
      procedure Test_SelectionPrecedence;
      procedure Test_WinKeyerAsyncFallback;
      procedure Test_TheRadioOfTheMessageDecidesTheKeyer;
      procedure Test_CATNeedsCapabilityAndConfig;
      procedure Test_CapabilityPins;
      procedure Test_FacadeSendRouting;
      procedure Test_DigitalMessageNeverKeysCWByCAT;
      procedure Test_FacadeBusyAndDeleteRouting;
      procedure Test_FlushOrderAndBroadcast;
      procedure Test_SetSpeedBroadcast;
      procedure Test_ProfileDrivenSelectionIsNotAConflict;
      procedure Test_AMessageOnAnInhibitedRadioWarnsAtOnce;
      procedure Test_EachKeyerStatesTheRadioItKeys;
      procedure Test_CATRoutingFollowsTheSwap;
      procedure Test_SplitWithTheTransmitVFONotInCWIsSaid;
      procedure Test_SendStringAndStopKeysOneRadio;
      procedure Test_NoKeyUpIsNotedWhenCATKeysNothing;
      procedure Test_AFaultInTheReviewNeverReachesKeying;
      procedure Test_CATPTTIsNotSentInCWAndRXFollowsTX;
      procedure Test_AutoSendKeysNoPossibleCallKey;
      procedure Test_AClearedCallEndsAutoSend;
      procedure Test_AutoSendByCATIsNotPadded;
      procedure Test_TheCATBusyWindowAddsUp;
      procedure Test_AWordSpaceIsSevenDits;
      procedure Test_AGapBetweenWordsIsNotTheEnd;
      procedure Test_CallWindowCWOffAndOnGoThroughSetCWState;
      procedure Test_PhoneEnterWithTheDVKOffSendsNothing;
      procedure Test_66_PhoneEnterWithTheDVKOffRunsARadioCommand;
      procedure Test_66_PhoneF1IsEditedAndF2IsNot;
      procedure Test_AWinKeyerThatCannotOpenSaysWhy;
      procedure Test_CWKeyingLineIsOneRule;
      procedure Test_EachKeyerNamesItsMethod;
      procedure Test_CPUKeyerMethodNamesItsLine;
      procedure Test_ASavedCWEnableReachesTheGateAndAltKDoesNotSave;
      procedure Test_ASavedCodeSpeedReachesTheSessionAndAKeyDoesNotSave;
      procedure Test_545_WordAndByteChooseTheInactiveRadioAlike;
      procedure Test_545_WithoutTwoRadioModeNothingHappens;
      procedure Test_545_ARefusedMessageEndsTheAutoCQ;
      procedure Test_545_TheTwoRadioMessagesOfTheGuide;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   uAppStrings,         (* SCWMethodNone -- first, so nothing later is shadowed *)
   Log4D,
   ExtCtrls,            (* TTimer -- the CW-by-CAT busy window a slot needs *)
   uSerialPort,         (* TSerialPort -- a keyer port object, never opened *)
   uPortAddress,        (* PortValueFromDeviceName, NoPort *)
   uKeyerState,         (* GetIdentity / SetIdentity -- the WinKeyer's label *)
   uCWKeyerCPU,         (* CPUKeyerMethodLabel *)
   uCWKeyerCAT,         (* SplitCWWarning *)
   uCWMessageEnd,       (* CWMessageNextLook *)
   uRadioPolling,       (* LookAtCWByCATMessage *)
   uFactoryRadioBase,   (* TFactoryRadioBase *)
   uRadioElecraftK4,    (* TK4Radio -- the recording radio's base *)
   uSettingsModel,      (* Settings.Ptt *)
   uCrashLog,           (* InstallCrashLog -- the main thread on record *)
   uPanelUpdate,        (* CurrentStatusText -- what the status panel was given *)
   uRadioState,         (* KeyedRadio -- what the PTT indicator paints from *)
   uTXInhibitView,      (* TXInhibitAlertOf, ResetTXInhibitAlerts *)
   uTestLogCapture,     (* TCaptureAppender *)
   uTestTXInhibitAlert, (* SetSettledTXState *)
   uTestMainFormHarness, (* EnsureTestMainForm -- the quick-command panel *)
   uMainForm,           (* MainElement *)
   uTR4WStrings,        (* TC_CWOFF *)
   uDigitalEngine,      (* the engine a digital message is handed to *)
   logdvp,              (* DVPMessagesArray -- the recordings asked for *)
   uAltP,               (* ExchangeKeyIsSetElsewhere *)
   LOGSUBS1,            (* SendCrypticMessage, SendFunctionKeyMessage *)
   LOGK1EA,             (* AutoCQTick *)
   LogStuff;            (* CallWindowString, CallString *)

type
   // Records what the facade routed where.  Installed by swapping the KeyerXXX
   // slot vars -- the facade holds no cached reference, so a swap takes effect
   // immediately and is undone in the test's finally block.
   TSpyKeyer = class(TCWKeyer)
   private
      FTag: string;
   public
      BusyResult: boolean;
      DeleteResult: boolean;
      (* What KeyedRadio answers -- @Radio1 unless a test says otherwise. *)
      Keyed: RadioPtr;
      constructor Create(const tag: string);
      procedure SendString(const Msg: Str160; Tone: integer); override;
      procedure SendChar(ch: Char); override;
      function StillBeingSent: boolean; override;
      function DeleteLastChar: boolean; override;
      procedure Flush; override;
      procedure SetSpeed(wpm: integer); override;
      function KeyedRadio: RadioPtr; override;
   end;

var
   SpyLog: string = '';

constructor TSpyKeyer.Create(const tag: string);
begin
   inherited Create;
   FTag := tag;
   FName := 'spy:' + tag;
   BusyResult := False;
   DeleteResult := False;
   Keyed := @Radio1;
end;

function TSpyKeyer.KeyedRadio: RadioPtr;
begin
   Result := Keyed;
end;

procedure TSpyKeyer.SendString(const Msg: Str160; Tone: integer);
begin
   SpyLog := SpyLog + Format('%s.SendString(%s,%d);', [FTag, string(Msg), Tone]);
end;

procedure TSpyKeyer.SendChar(ch: Char);
begin
   SpyLog := SpyLog + Format('%s.SendChar(%s);', [FTag, ch]);
end;

function TSpyKeyer.StillBeingSent: boolean;
begin
   SpyLog := SpyLog + FTag + '.Busy;';
   Result := BusyResult;
end;

function TSpyKeyer.DeleteLastChar: boolean;
begin
   SpyLog := SpyLog + FTag + '.Delete;';
   Result := DeleteResult;
end;

procedure TSpyKeyer.Flush;
begin
   SpyLog := SpyLog + FTag + '.Flush;';
end;

procedure TSpyKeyer.SetSpeed(wpm: integer);
begin
   SpyLog := SpyLog + Format('%s.SetSpeed(%d);', [FTag, wpm]);
end;

procedure TCWKeyerTests.Test_SelectionPrecedence;
var
   savedWkActive: LongBool;
   savedYccc: boolean;
   savedCWByCAT: boolean;
   savedModel: InterfacedRadioType;
begin
   // T1: the pinned AddStringToBuffer order -- CAT -> WinKeyer -> CPU. The keyer in
   // a YCCC box is a WinKeyer on another port (issue 547).
   BeginTest('selection precedence: CAT -> WinKeyer -> CPU');
   savedWkActive := wkActive;
   savedYccc := ycccActive;
   savedCWByCAT := Radio1.CWByCAT;
   savedModel := Radio1.RadioModel;
   try
      wkActive := False;
      ycccActive := False;
      Radio1.CWByCAT := False;

      CheckTrue(ActiveCWKeyer = KeyerCPU, 'everything off -> CPU keyer');

      ycccActive := True;
      CheckTrue(ActiveCWKeyer = KeyerCPU, 'a YCCC box that only switches radios keys nothing');

      wkActive := True;
      CheckTrue(ActiveCWKeyer = KeyerWinKey, 'WinKeyer open -> WinKeyer');

      (* The profile's CW output for the active radio's slot is not the WinKeyer:
        an open one keyed that radio all the same (NY4I, 2026-12-24). *)
      SetWinKeyerRadios(ActiveRadioPtr <> @Radio1, ActiveRadioPtr <> @Radio2);
      CheckTrue(ActiveCWKeyer = KeyerCPU, 'its own keyer port does');
      SetWinKeyerRadios(ActiveRadioPtr = @Radio1, ActiveRadioPtr = @Radio2);
      CheckTrue(ActiveCWKeyer = KeyerWinKey, 'the other radio''s output does not matter');
      KeyersSwapped := True;
      CheckTrue(MessageCWKeyer = KeyerCPU,
                'a message for the other radio is not keyed by the WinKeyer');
      KeyersSwapped := False;
      SetWinKeyerRadios(True, True);

      Radio1.CWByCAT := True;
      Radio1.RadioModel := K3;   // has rcCWByCAT
      CheckTrue(ActiveCWKeyer = KeyerCAT, 'eligible CW-by-CAT outranks everything');
   finally
      KeyersSwapped := False;
      SetWinKeyerRadios(True, True);
      wkActive := savedWkActive;
      ycccActive := savedYccc;
      Radio1.CWByCAT := savedCWByCAT;
      Radio1.RadioModel := savedModel;
   end;
end;

procedure TCWKeyerTests.Test_WinKeyerAsyncFallback;
var
   savedWkActive: LongBool;
   savedYccc: boolean;
   savedEnable: boolean;
   savedCWByCAT: boolean;
begin
   // T2 -- the trickiest correctness point, pinned: wkActive only goes True in
   // the read thread AFTER a successful echo test.  A WinKeyer that is ENABLED
   // but never opened must fall through to the next keyer, exactly as today.
   // A static selection on wksWinKey2Enable would break this.
   BeginTest('an enabled-but-unopened WinKeyer falls through (wksWinKey2Enable ignored)');
   savedWkActive := wkActive;
   savedYccc := ycccActive;
   savedEnable := WinKeySettings.wksWinKey2Enable;
   savedCWByCAT := Radio1.CWByCAT;
   try
      Radio1.CWByCAT := False;
      WinKeySettings.wksWinKey2Enable := True;   // configured...
      wkActive := False;                          // ...but the echo test never passed
      ycccActive := True;
      CheckTrue(ActiveCWKeyer = KeyerCPU,
                'selection must test wkActive (live), never wksWinKey2Enable (config)');
   finally
      wkActive := savedWkActive;
      ycccActive := savedYccc;
      WinKeySettings.wksWinKey2Enable := savedEnable;
      Radio1.CWByCAT := savedCWByCAT;
   end;
end;

procedure TCWKeyerTests.Test_CATNeedsCapabilityAndConfig;
var
   savedWkActive: LongBool;
   savedYccc: boolean;
   savedCWByCAT: boolean;
   savedModel: InterfacedRadioType;
begin
   // T3: CW-by-CAT requires BOTH the operator's config AND the radio's
   // rcCWByCAT capability -- either alone must not select the CAT keyer.
   BeginTest('CAT selection needs config AND capability');
   savedWkActive := wkActive;
   savedYccc := ycccActive;
   savedCWByCAT := Radio1.CWByCAT;
   savedModel := Radio1.RadioModel;
   try
      wkActive := False;
      ycccActive := False;

      Radio1.CWByCAT := True;
      Radio1.RadioModel := FT747GX;   // no rcCWByCAT
      CheckTrue(ActiveCWKeyer = KeyerCPU,
                'config on a radio without the capability must not select CAT');

      Radio1.CWByCAT := False;
      Radio1.RadioModel := K3;        // has rcCWByCAT
      CheckTrue(ActiveCWKeyer = KeyerCPU,
                'capability without the config must not select CAT');
   finally
      wkActive := savedWkActive;
      ycccActive := savedYccc;
      Radio1.CWByCAT := savedCWByCAT;
      Radio1.RadioModel := savedModel;
   end;
end;

procedure TCWKeyerTests.Test_CapabilityPins;
begin
   // T8: capability declarations pinned so a refactor cannot silently drop one.
   BeginTest('capability pins: tune, chaining, delete-last-char');
   CheckTrue(KeyerWinKey.Supports(ckTune), 'only the WinKeyer tunes today');
   CheckFalse(KeyerCPU.Supports(ckTune), 'CPU keyer has no tune (TuneWithDits is dead)');
   CheckFalse(KeyerCAT.Supports(ckTune), 'tune is pinned to the WinKeyer even under CAT');
   CheckTrue(KeyerCAT.Supports(ckMessageChaining), 'CAT messages chain via the terminator');
   CheckTrue(KeyerCAT.Supports(ckDeleteLastChar), 'CAT retracts via DeleteLastCWCharacter');
   CheckTrue(KeyerWinKey.Supports(ckDeleteLastChar), 'WinKeyer retracts via BACKSPACE');
   CheckTrue(KeyerCPU.Supports(ckDeleteLastChar), 'CPU keyer retracts from its buffer');
end;

// ---------------------------------------------------------------------------
// A2 facade tests: LogCW's public procedures must ROUTE to the selected keyer
// (send/busy/delete) and BROADCAST to all of them (flush/speed), in the
// historical order.  Spies replace the real adapters so nothing touches
// hardware; the four slots and every global are restored in finally.
// ---------------------------------------------------------------------------

type
   TSavedKeyers = record
      cat, wk, cpu: TCWKeyer;
   end;

function InstallSpies(out spyCAT, spyWK, spyCPU: TSpyKeyer): TSavedKeyers;
begin
   Result.cat := KeyerCAT;
   Result.wk := KeyerWinKey;
   Result.cpu := KeyerCPU;
   spyCAT := TSpyKeyer.Create('CAT');
   spyWK := TSpyKeyer.Create('WK');
   spyCPU := TSpyKeyer.Create('CPU');
   KeyerCAT := spyCAT;
   KeyerWinKey := spyWK;
   KeyerCPU := spyCPU;
   SpyLog := '';
end;

procedure RestoreKeyers(const saved: TSavedKeyers;
                        spyCAT, spyWK, spyCPU: TSpyKeyer);
begin
   KeyerCAT := saved.cat;
   KeyerWinKey := saved.wk;
   KeyerCPU := saved.cpu;
   spyCAT.Free;
   spyWK.Free;
   spyCPU.Free;
end;

procedure TCWKeyerTests.Test_FacadeSendRouting;
var
   saved: TSavedKeyers;
   spyCAT, spyWK, spyCPU: TSpyKeyer;
   savedWk: LongBool;
   savedYccc, savedCWByCAT, savedEnabled: boolean;
   savedModel: InterfacedRadioType;
   savedMode: ModeType;
begin
   // T4: AddStringToBuffer routes to the SELECTED keyer, and the CWByCAT
   // terminator reaches the CAT keyer even when the CW enables are off (it is
   // a control sentinel, not on-air content -- that bypass is deliberate).
   BeginTest('facade send routing follows the selected keyer');
   saved := InstallSpies(spyCAT, spyWK, spyCPU);
   savedWk := wkActive;
   savedYccc := ycccActive;
   savedCWByCAT := Radio1.CWByCAT;
   savedModel := Radio1.RadioModel;
   savedEnabled := CWEnabled;
   savedMode := ActiveMode;
   try
      // ActiveMode MUST be set: it defaults to Digital under MMTTYMODE
      // (logwind.pas:485), and AddStringToBuffer's MMTTY branch exits before
      // any keyer is reached.  Leaving it at the default made these checks
      // silently exercise nothing.
      ActiveMode := CW;
      CWEnabled := True;
      wkActive := False;
      ycccActive := False;
      Radio1.CWByCAT := False;

      SpyLog := '';
      AddStringToBuffer('TEST', 700);
      CheckEquals('CPU.SendString(TEST,700);', SpyLog, 'plain message -> CPU keyer');

      wkActive := True;
      SpyLog := '';
      AddStringToBuffer('TEST', 700);
      CheckEquals('WK.SendString(TEST,700);', SpyLog, 'WinKeyer open -> WinKeyer');

      // Terminator with the enables OFF: must still reach the CAT keyer.
      wkActive := False;
      CWEnabled := False;
      SpyLog := '';
      AddStringToBuffer(CWByCATBufferTerminator, 700);
      CheckTrue(Pos('CAT.SendString', SpyLog) = 1,
                'the CWByCAT terminator bypasses the enable gates: ' + SpyLog);

      // Plain message with the enables off: nothing is keyed at all.
      SpyLog := '';
      AddStringToBuffer('TEST', 700);
      CheckEquals('', SpyLog, 'CW disabled -> no keyer is called');
   finally
      wkActive := savedWk;
      ycccActive := savedYccc;
      Radio1.CWByCAT := savedCWByCAT;
      Radio1.RadioModel := savedModel;
      CWEnabled := savedEnabled;
      ActiveMode := savedMode;
      RestoreKeyers(saved, spyCAT, spyWK, spyCPU);
   end;
end;

procedure TCWKeyerTests.Test_DigitalMessageNeverKeysCWByCAT;
var
   saved: TSavedKeyers;
   spyCAT, spyWK, spyCPU: TSpyKeyer;
   savedWk: LongBool;
   savedYccc, savedCWByCAT, savedEnabled, savedPtt: boolean;
   savedModel: InterfacedRadioType;
   savedMode: ModeType;
begin
   (* A message sent while ActiveMode is Digital goes to the digital engine
     (MMTTY today), NEVER to the CW keyer -- not even on a radio with CW by CAT
     on, and not for the CW-by-CAT terminator that LogSend appends to every
     message.  The CAT arm was tested BEFORE the Digital arm and has no mode
     test of its own, so a Digital message on such a radio went out as a CW KY
     command (found 2026-12-12 in the fldigi design review). *)
   BeginTest('a digital message never reaches a CW keyer, CW by CAT included');
   saved := InstallSpies(spyCAT, spyWK, spyCPU);
   savedWk := wkActive;
   savedYccc := ycccActive;
   savedCWByCAT := Radio1.CWByCAT;
   savedModel := Radio1.RadioModel;
   savedEnabled := CWEnabled;
   savedMode := ActiveMode;
   savedPtt := Settings.Ptt.Enable;
   try
      Settings.Ptt.Enable := False;     (* no PTT work in this test *)
      CWEnabled := True;
      wkActive := False;
      ycccActive := False;
      Radio1.CWByCAT := True;
      Radio1.RadioModel := K3;          (* has rcCWByCAT, as in the precedence test *)
      CheckTrue(ActiveCWKeyer = KeyerCAT, 'precondition: CW by CAT is the selected keyer');

      ActiveMode := CW;
      SpyLog := '';
      AddStringToBuffer('TEST', 700);
      CheckTrue(Pos('CAT.SendString', SpyLog) = 1, 'in CW the message reaches the CAT keyer');

      ActiveMode := Digital;
      SpyLog := '';
      AddStringToBuffer('TEST', 700);
      CheckEquals('', SpyLog, 'in Digital the text reaches no CW keyer: ' + SpyLog);
      AddStringToBuffer(CWByCATBufferTerminator, 700);
      CheckEquals('', SpyLog, 'in Digital the terminator reaches no CW keyer: ' + SpyLog);
   finally
      Settings.Ptt.Enable := savedPtt;
      wkActive := savedWk;
      ycccActive := savedYccc;
      Radio1.CWByCAT := savedCWByCAT;
      Radio1.RadioModel := savedModel;
      CWEnabled := savedEnabled;
      ActiveMode := savedMode;
      RestoreKeyers(saved, spyCAT, spyWK, spyCPU);
   end;
end;

(* A STATION WITH TWO KINDS OF KEYER: the radio a message is for decides which one
  sends it, whichever radio is active (NY4I, 2026-12-24). Every pair of the three,
  both ways round. *)
procedure TCWKeyerTests.Test_TheRadioOfTheMessageDecidesTheKeyer;
type
   TOutput = (outCAT, outWK, outPort);
const
   TAG: array[TOutput] of string = ('CAT', 'WK', 'CPU');
var
   saved: TSavedKeyers;
   spyCAT, spyWK, spyCPU: TSpyKeyer;
   savedWk: LongBool;
   savedYccc, savedEnabled, savedPtt, savedSwapped: boolean;
   savedCAT: array[1..2] of boolean;
   savedModel: array[1..2] of InterfacedRadioType;
   savedMode: ModeType;
   one, two, mine, other: TOutput;
   swapped: boolean;
   what: string;
begin
   BeginTest('the radio a message is for decides the keyer');
   saved := InstallSpies(spyCAT, spyWK, spyCPU);
   savedWk := wkActive;
   savedYccc := ycccActive;
   savedEnabled := CWEnabled;
   savedPtt := Settings.Ptt.Enable;
   savedSwapped := KeyersSwapped;
   savedMode := ActiveMode;
   savedCAT[1] := Radio1.CWByCAT;
   savedCAT[2] := Radio2.CWByCAT;
   savedModel[1] := Radio1.RadioModel;
   savedModel[2] := Radio2.RadioModel;
   try
      Settings.Ptt.Enable := False;
      CWEnabled := True;
      ActiveMode := CW;
      wkActive := True;
      ycccActive := False;
      Radio1.RadioModel := K3;
      Radio2.RadioModel := K3;
      for one := Low(TOutput) to High(TOutput) do
         begin
         for two := Low(TOutput) to High(TOutput) do
            begin
            Radio1.CWByCAT := one = outCAT;
            Radio2.CWByCAT := two = outCAT;
            SetWinKeyerRadios(one = outWK, two = outWK);
            mine := one;
            other := two;
            if ActiveRadioPtr = @Radio2 then
               begin
               mine := two;
               other := one;
               end;
            for swapped := False to True do
               begin
               KeyersSwapped := swapped;
               what := 'active ' + TAG[mine] + ', inactive ' + TAG[other];
               SpyLog := '';
               AddStringToBuffer('E', 0);
               if swapped then
                  begin
                  CheckEquals(TAG[other] + '.SendString(E,0);', SpyLog, what + ': for the inactive one');
                  CheckTrue(MessageGoesByCAT = (other = outCAT), what + ': needs the CAT marker');
                  end
               else
                  begin
                  CheckEquals(TAG[mine] + '.SendString(E,0);', SpyLog, what + ': for the active one');
                  CheckTrue(MessageGoesByCAT = (mine = outCAT), what + ': needs the CAT marker');
                  end;
               end;

            (* Still being sent on the inactive radio is still being sent. *)
            spyCAT.BusyResult := other = outCAT;
            spyWK.BusyResult := other = outWK;
            spyCPU.BusyResult := other = outPort;
            KeyersSwapped := True;
            CheckTrue(CWStillBeingSent, what + ': the inactive one''s message is busy');
            spyCAT.BusyResult := False;
            spyWK.BusyResult := False;
            spyCPU.BusyResult := False;
            CheckFalse(CWStillBeingSent, what + ': and then over');
            end;
         end;
   finally
      SetWinKeyerRadios(True, True);
      Settings.Ptt.Enable := savedPtt;
      wkActive := savedWk;
      ycccActive := savedYccc;
      Radio1.CWByCAT := savedCAT[1];
      Radio2.CWByCAT := savedCAT[2];
      Radio1.RadioModel := savedModel[1];
      Radio2.RadioModel := savedModel[2];
      KeyersSwapped := savedSwapped;
      CWEnabled := savedEnabled;
      ActiveMode := savedMode;
      RestoreKeyers(saved, spyCAT, spyWK, spyCPU);
   end;
end;

procedure TCWKeyerTests.Test_FacadeBusyAndDeleteRouting;
var
   saved: TSavedKeyers;
   spyCAT, spyWK, spyCPU: TSpyKeyer;
   savedWk: LongBool;
   savedYccc, savedCWByCAT: boolean;
begin
   // T5: the busy and delete predicates hit EXACTLY the selected keyer -- the
   // old chains asked each backend in turn, so this pins the exclusivity.
   BeginTest('facade busy/delete route to exactly the selected keyer');
   saved := InstallSpies(spyCAT, spyWK, spyCPU);
   savedWk := wkActive;
   savedYccc := ycccActive;
   savedCWByCAT := Radio1.CWByCAT;
   try
      Radio1.CWByCAT := False;
      wkActive := True;
      spyWK.BusyResult := True;
      spyWK.DeleteResult := True;

      SpyLog := '';
      CheckTrue(CWStillBeingSent, 'busy answer comes from the selected keyer');
      CheckEquals('WK.Busy;', SpyLog, 'only the WinKeyer spy was asked');

      SpyLog := '';
      CheckTrue(DeleteLastCharacter, 'delete answer comes from the selected keyer');
      CheckEquals('WK.Delete;', SpyLog, 'only the WinKeyer spy was asked');
   finally
      wkActive := savedWk;
      ycccActive := savedYccc;
      Radio1.CWByCAT := savedCWByCAT;
      RestoreKeyers(saved, spyCAT, spyWK, spyCPU);
   end;
end;

procedure TCWKeyerTests.Test_FlushOrderAndBroadcast;
var
   saved: TSavedKeyers;
   spyCAT, spyWK, spyCPU: TSpyKeyer;
   savedAutoSend: boolean;
begin
   // T6: flush is a BROADCAST, not a route -- every backend, in the exact
   // historical order, and tAutoSendMode cleared between CAT and CPU.
   BeginTest('flush broadcasts to all three keyers in the historical order');
   saved := InstallSpies(spyCAT, spyWK, spyCPU);
   savedAutoSend := tAutoSendMode;
   try
      tAutoSendMode := True;
      SpyLog := '';
      FlushCWBuffer;
      CheckEquals('CAT.Flush;CPU.Flush;WK.Flush;', SpyLog,
                  'flush order must match the pre-factory sequence');
      CheckFalse(tAutoSendMode, 'flush clears autosend mode');
   finally
      tAutoSendMode := savedAutoSend;
      RestoreKeyers(saved, spyCAT, spyWK, spyCPU);
   end;
end;

procedure TCWKeyerTests.Test_SetSpeedBroadcast;
var
   saved: TSavedKeyers;
   spyCAT, spyWK, spyCPU: TSpyKeyer;
   savedCode, savedDisplayed: integer;
   savedSync: boolean;
begin
   // T7: SetSpeed broadcasts to CPU/WinKeyer (never the CAT keyer -- radio
   // speed-sync is a separate concern handled in the facade), and Speed = 0
   // updates only the displayed speed.
   BeginTest('SetSpeed broadcasts to CPU/WK and never the CAT keyer');
   saved := InstallSpies(spyCAT, spyWK, spyCPU);
   savedCode := CodeSpeed;
   savedDisplayed := DisplayedCodeSpeed;
   savedSync := Radio1.CWSpeedSync;
   try
      Radio1.CWSpeedSync := False;   // keep the radio out of it
      SpyLog := '';
      SetSpeed(28);
      CheckEquals(28, CodeSpeed, 'CodeSpeed updated');
      CheckEquals(28, DisplayedCodeSpeed, 'DisplayedCodeSpeed updated');
      CheckEquals('CPU.SetSpeed(28);WK.SetSpeed(28);', SpyLog,
                  'speed broadcast order, CAT excluded');

      SpyLog := '';
      SetSpeed(0);
      CheckEquals(0, DisplayedCodeSpeed, 'Speed 0 still updates the display');
      CheckEquals(28, CodeSpeed, 'Speed 0 does NOT change the real code speed');
      CheckEquals('', SpyLog, 'Speed 0 calls no keyer');
   finally
      CodeSpeed := savedCode;
      DisplayedCodeSpeed := savedDisplayed;
      Radio1.CWSpeedSync := savedSync;
      RestoreKeyers(saved, spyCAT, spyWK, spyCPU);
   end;
end;

procedure TCWKeyerTests.Test_ProfileDrivenSelectionIsNotAConflict;
var
   savedProfileDriven, savedEnable, savedCWByCAT: boolean;
   savedModel: InterfacedRadioType;
begin
   // The CW-by-CAT-plus-hardware-keyer warning predates station profiles.  A
   // profile names ONE CW output per slot and writes it as the per-radio
   // CWByCAT that ActiveCWKeyer already tests, so a K3 on a WinKeyer alongside
   // a 7100 on CAT resolves by radio with nothing left to guess (NY4I,
   // 2026-08-08).  Without a profile the ini states both facts globally and
   // cannot say which wins -- that station must still be warned.
   BeginTest('a profile-driven keyer selection is a statement, not a conflict');
   savedProfileDriven := KeyerSelectionIsProfileDriven;
   savedEnable        := WinKeySettings.wksWinKey2Enable;
   savedCWByCAT       := Radio1.CWByCAT;
   savedModel         := Radio1.RadioModel;
   try
      // The exact combination NY4I saw: CAT on a capable radio AND a WinKeyer.
      Radio1.RadioModel := K3;
      Radio1.CWByCAT := True;
      WinKeySettings.wksWinKey2Enable := True;

      KeyerSelectionIsProfileDriven := False;
      CheckTrue(CATAndHardwareKeyerIsAmbiguous,
                'with no profile the ini cannot say which wins -- still warn');

      KeyerSelectionIsProfileDriven := True;
      CheckFalse(CATAndHardwareKeyerIsAmbiguous,
                 'a profile stated the output per slot -- nothing to warn about');
   finally
      Radio1.RadioModel := savedModel;
      Radio1.CWByCAT := savedCWByCAT;
      WinKeySettings.wksWinKey2Enable := savedEnable;
      KeyerSelectionIsProfileDriven := savedProfileDriven;
   end;
end;

(* ISSUE #97, TRIGGER 1 THROUGH THE FACADE: a CW message on a radio that reports
  TX inhibited is warned the moment it is handed to the keyer -- before the
  radio says anything about TX -- on the radio the message KEYS (KeyersSwapped
  picks the inactive one), once per key-up, and never across a down link.  The
  message still goes: this is a warning, not a block. *)
function TXInhibitWarnings(aCapture: TCaptureAppender): integer;
var
   i: integer;
begin
   Result := 0;
   for i := 0 to aCapture.Lines.Count - 1 do
      begin
      if Pos('[TX inhibit]', aCapture.Lines[i]) > 0 then
         begin
         Inc(Result);
         end;
      end;
end;

procedure TCWKeyerTests.Test_AMessageOnAnInhibitedRadioWarnsAtOnce;
const
   REASON = 'TX test mode';
var
   saved: TSavedKeyers;
   spyCAT, spyWK, spyCPU: TSpyKeyer;
   savedWk: LongBool;
   savedYccc, savedCWByCAT, savedEnabled, savedSwapped: boolean;
   savedDisc1, savedDisc2: boolean;
   savedStatus1, savedStatus2: RadioStatusRecord;
   savedMode: ModeType;
   savedLevel: TLogLevel;
   capture: TCaptureAppender;
   keep: ILogAppender;
begin
   BeginTest('trigger 1: a CW message on an inhibited radio warns at once, on the keyed radio');
   InstallCrashLog;      (* the main thread on record, so the review runs NOW *)
   saved := InstallSpies(spyCAT, spyWK, spyCPU);
   savedWk := wkActive;
   savedYccc := ycccActive;
   savedCWByCAT := Radio1.CWByCAT;
   savedEnabled := CWEnabled;
   savedSwapped := KeyersSwapped;
   savedMode := ActiveMode;
   savedDisc1 := Radio1.RadioDisconnected;
   savedDisc2 := Radio2.RadioDisconnected;
   savedStatus1 := ReadRadioStatus(@Radio1);
   savedStatus2 := ReadRadioStatus(@Radio2);

   capture := TCaptureAppender.Create('tx-inhibit');
   keep := capture;
   savedLevel := logger.Level;
   logger.Level := Log4D.Warn;
   logger.AddAppender(keep);
   try
      ActiveMode := CW;
      CWEnabled := True;
      wkActive := False;
      ycccActive := False;
      Radio1.CWByCAT := False;
      KeyersSwapped := False;
      Radio1.RadioDisconnected := False;
      Radio2.RadioDisconnected := False;
      CheckTrue(ActiveRadioPtr = @Radio1, 'precondition: radio 1 is active');
      ResetTXInhibitAlerts;

      (* Radio 1 receiving, in TX test mode.  No TX report will come. *)
      SetSettledTXState(@Radio1, False, True, REASON);
      SetSettledTXState(@Radio2, False, False, '');

      AddStringToBuffer('CQ TEST', 700);
      CheckTrue(TXInhibitAlertOf(@Radio1).Showing,
                'the alert is up the moment the message is handed over -- not ' +
                'behind the radio''s TX report');
      CheckTrue(RadioState.TXInhibited, 'and the PTT indicator is told');
      CheckEquals(1, RadioState.KeyedRadio, 'that radio 1 is keyed');
      CheckEquals('TX INHIBITED: ' + REASON, CurrentStatusText(stoRadio1),
                  'radio 1''s status panel carries the sentence');
      CheckEquals(1, TXInhibitWarnings(capture), 'one Warn line for the key-up');

      AddStringToBuffer(' NY4I', 700);     (* the next piece of the same message *)
      CheckEquals(1, TXInhibitWarnings(capture),
                  'a second piece of the message is the same key-up -- no second line');
      CheckEquals('CPU.SendString(CQ TEST,700);CPU.SendString( NY4I,700);', SpyLog,
                  'the message still goes -- a warning, not a block');

      (* SO2R: the KEYER says it keys radio 2 (TCWKeyer.KeyedRadio -- which
        radio each real adapter names is pinned in
        Test_EachKeyerStatesTheRadioItKeys), and radio 2 is in test mode. *)
      ResetTXInhibitAlerts;
      capture.Lines.Clear;
      SetSettledTXState(@Radio1, False, False, '');
      SetSettledTXState(@Radio2, False, True, REASON);
      spyCPU.Keyed := @Radio2;
      AddStringToBuffer('TEST', 700);
      CheckFalse(TXInhibitAlertOf(@Radio1).Showing, 'radio 1 is not the one keyed');
      CheckTrue(TXInhibitAlertOf(@Radio2).Showing,
                'the radio checked is the one the keyer keys');
      CheckEquals(2, RadioState.KeyedRadio, 'and the main window names it');
      CheckEquals('TX INHIBITED: ' + REASON, CurrentStatusText(stoRadio2),
                  'on radio 2''s status panel');
      CheckEquals(1, TXInhibitWarnings(capture), 'one Warn line');

      (* Not inhibited: an ordinary message, nothing raised. *)
      spyCPU.Keyed := @Radio1;
      ResetTXInhibitAlerts;
      capture.Lines.Clear;
      SetSettledTXState(@Radio2, False, False, '');
      AddStringToBuffer('TEST', 700);
      CheckFalse(TXInhibitAlertOf(@Radio1).Showing, 'not inhibited: no alert');
      CheckFalse(RadioState.TXInhibited, 'and the indicator is not told');
      CheckEquals(0, TXInhibitWarnings(capture), 'and nothing is logged');

      (* A DOWN LINK IS NOT BELIEVED: the slot still says inhibited from the
        last session, but the radio is disconnected. *)
      ResetTXInhibitAlerts;
      SetSettledTXState(@Radio1, False, True, REASON);
      Radio1.RadioDisconnected := True;
      AddStringToBuffer('TEST', 700);
      CheckFalse(TXInhibitAlertOf(@Radio1).Showing,
                 'a stale "inhibited" across a dropped link is not warned');
      CheckEquals(0, TXInhibitWarnings(capture), 'and nothing is logged');

      (* CW disabled: nothing keys, so nothing is warned. *)
      Radio1.RadioDisconnected := False;
      ResetTXInhibitAlerts;
      CWEnabled := False;
      AddStringToBuffer('TEST', 700);
      CheckFalse(TXInhibitAlertOf(@Radio1).Showing, 'CW off: nothing keyed, nothing warned');

      (* AN EMPTY STRING KEYS NOTHING -- the sidetone toggle sends one
        (MainUnit.tr4w_toggle_sidetone). *)
      CWEnabled := True;
      ResetTXInhibitAlerts;
      capture.Lines.Clear;
      AddStringToBuffer('', 700);
      CheckFalse(TXInhibitAlertOf(@Radio1).Showing, 'an empty string keys nothing: no alert');
      CheckFalse(TXInhibitAlertOf(@Radio1).ProgramKeyUp, 'and no key-up is noted');
      CheckEquals(0, TXInhibitWarnings(capture), 'and nothing is logged');
   finally
      logger.RemoveAppender(keep);
      logger.Level := savedLevel;
      keep := nil;
      SetSettledTXState(@Radio1, savedStatus1.TXOn, savedStatus1.TXInhibited,
                        string(savedStatus1.TXInhibitReason));
      SetSettledTXState(@Radio2, savedStatus2.TXOn, savedStatus2.TXInhibited,
                        string(savedStatus2.TXInhibitReason));
      Radio1.RadioDisconnected := savedDisc1;
      Radio2.RadioDisconnected := savedDisc2;
      ResetTXInhibitAlerts;
      wkActive := savedWk;
      ycccActive := savedYccc;
      Radio1.CWByCAT := savedCWByCAT;
      CWEnabled := savedEnabled;
      KeyersSwapped := savedSwapped;
      ActiveMode := savedMode;
      RestoreKeyers(saved, spyCAT, spyWK, spyCPU);
   end;
end;

(* ---------------------------------------------------------------------------
  ISSUE #97 REVIEW (2026-10-26): which radio each keyer keys, the CW-by-CAT
  routing, SendStringAndStop's terminator, and a TX-inhibit fault never
  reaching a keying path.  These drive the REAL adapters against two radio
  slots that carry a recording K4: nothing reaches a port, and what the CAT
  keyer hands its driver is written down.
  --------------------------------------------------------------------------- *)

type
   (* A K4 that keys nothing and writes down what it was asked to do. *)
   TRecordingK4 = class(TK4Radio)
   public
      Log: string;
      procedure Transmit; override;
      procedure Receive; override;
      procedure BufferCW(cwChars: string); override;
      procedure SendCW; override;
   end;

procedure TRecordingK4.Transmit;
begin
   Log := Log + 'Transmit;';
end;

procedure TRecordingK4.Receive;
begin
   Log := Log + 'Receive;';
end;

procedure TRecordingK4.BufferCW(cwChars: string);
begin
   Log := Log + 'BufferCW(' + cwChars + ');';
end;

procedure TRecordingK4.SendCW;
begin
   Log := Log + 'SendCW;';
end;

type
   (* Two CAT-capable slots with recording radios, and everything they change. *)
   TTwoRadioFixture = class(TObject)
   private
      (* Each slot's fields these tests write, so they can be put back. *)
      FFactory: array[1..2] of TFactoryRadioBase;
      FTimer: array[1..2] of TTimer;
      FCWByCAT, FSending, FSawTX, FDisconnected: array[1..2] of boolean;
      FBuffer: array[1..2] of string;
      FPTT: array[1..2] of PTTStatusType;
      FSwapped, FEnabled, FPttEnable, FPttVia, FPttNoPoll: boolean;
      FWk: LongBool;
      FYccc: boolean;
      FMode: ModeType;
      FSpeed: integer;
      procedure SaveSlot(const aIndex: integer; rig: RadioPtr);
      procedure RestoreSlot(const aIndex: integer; rig: RadioPtr);
   public
      Rec1, Rec2: TRecordingK4;
      constructor Create;
      destructor Destroy; override;
   end;

procedure TTwoRadioFixture.SaveSlot(const aIndex: integer; rig: RadioPtr);
begin
   FFactory[aIndex] := rig^.tFactoryObject;
   FTimer[aIndex] := rig^.tmrCWByCAT;
   FCWByCAT[aIndex] := rig^.CWByCAT;
   FSending[aIndex] := rig^.CWByCAT_Sending;
   FSawTX[aIndex] := rig^.CWByCAT_SawTX;
   FDisconnected[aIndex] := rig^.RadioDisconnected;
   FBuffer[aIndex] := rig^.CWByCATBuffer;
   FPTT[aIndex] := rig^.tPTTStatus;
end;

procedure TTwoRadioFixture.RestoreSlot(const aIndex: integer; rig: RadioPtr);
begin
   if rig^.tmrCWByCAT <> FTimer[aIndex] then
      begin
      rig^.tmrCWByCAT.Free;
      end;
   rig^.tFactoryObject := FFactory[aIndex];
   rig^.tmrCWByCAT := FTimer[aIndex];
   rig^.CWByCAT := FCWByCAT[aIndex];
   rig^.CWByCAT_Sending := FSending[aIndex];
   rig^.CWByCAT_SawTX := FSawTX[aIndex];
   rig^.RadioDisconnected := FDisconnected[aIndex];
   rig^.CWByCATBuffer := FBuffer[aIndex];
   rig^.tPTTStatus := FPTT[aIndex];
end;

constructor TTwoRadioFixture.Create;

   procedure Arm(rig: RadioPtr; rec: TRecordingK4);
   begin
      rig^.tFactoryObject := rec;
      (* The CW-by-CAT busy window, built as LOGRADIO builds it: disabled and
        with no handler, so it can never fire in a test. *)
      rig^.tmrCWByCAT := TTimer.Create(nil);
      rig^.tmrCWByCAT.Enabled := False;
      rig^.CWByCAT := True;
      rig^.CWByCAT_Sending := False;
      rig^.CWByCAT_SawTX := False;
      rig^.RadioDisconnected := False;
      rig^.CWByCATBuffer := '';
   end;

begin
   inherited Create;
   SaveSlot(1, @Radio1);
   SaveSlot(2, @Radio2);
   FSwapped := KeyersSwapped;
   FEnabled := CWEnabled;
   FWk := wkActive;
   FYccc := ycccActive;
   FMode := ActiveMode;
   FSpeed := DisplayedCodeSpeed;
   FPttEnable := Settings.Ptt.Enable;
   FPttVia := Settings.Ptt.ViaCommands;
   FPttNoPoll := Settings.Ptt.NoPollDuring;

   Rec1 := TRecordingK4.Create;
   Rec2 := TRecordingK4.Create;
   Arm(@Radio1, Rec1);
   Arm(@Radio2, Rec2);
   KeyersSwapped := False;
   CWEnabled := True;
   wkActive := False;
   ycccActive := False;
   ActiveMode := CW;
   DisplayedCodeSpeed := 25;     (* the busy window divides by it *)
   InstallCrashLog;              (* the main thread on record *)
   ResetTXInhibitAlerts;
end;

destructor TTwoRadioFixture.Destroy;
begin
   RestoreSlot(1, @Radio1);
   RestoreSlot(2, @Radio2);
   KeyersSwapped := FSwapped;
   CWEnabled := FEnabled;
   wkActive := FWk;
   ycccActive := FYccc;
   ActiveMode := FMode;
   DisplayedCodeSpeed := FSpeed;
   Settings.Ptt.Enable := FPttEnable;
   Settings.Ptt.ViaCommands := FPttVia;
   Settings.Ptt.NoPollDuring := FPttNoPoll;
   TXInhibitFaultInjection := False;
   ResetTXInhibitAlerts;
   Rec1.Free;
   Rec2.Free;
   inherited Destroy;
end;

(* ITEM 3: EACH KEYER STATES THE RADIO IT KEYS, swapped and not.  CW-by-CAT and
  the WinKeyer follow the swap, and so does the CPU keyer since issue 546, which
  keys nothing when the other radio has no keyer port (uTestCPUKeyerTwoRadios has
  the case where it has one); and a CAT radio
  whose CAT keying is off keys nothing. *)
procedure TCWKeyerTests.Test_EachKeyerStatesTheRadioItKeys;
var
   fx: TTwoRadioFixture;
   base: TCWKeyer;
begin
   BeginTest('each keyer states the radio it keys, with the keyers swapped and not');
   CheckTrue(ActiveRadioPtr = @Radio1, 'precondition: radio 1 is active');
   fx := TTwoRadioFixture.Create;
   base := TCWKeyer.Create;
   try
      CheckTrue(base.KeyedRadio = nil, 'the base names no radio');

      KeyersSwapped := False;
      CheckTrue(KeyerCAT.KeyedRadio = @Radio1, 'CAT, not swapped: radio 1');
      CheckTrue(KeyerWinKey.KeyedRadio = @Radio1, 'WinKeyer, not swapped: radio 1');
      CheckTrue(KeyerCPU.KeyedRadio = @Radio1, 'CPU keyer, not swapped: radio 1');

      KeyersSwapped := True;
      CheckTrue(KeyerCAT.KeyedRadio = @Radio2, 'CAT, swapped: radio 2');
      CheckTrue(KeyerWinKey.KeyedRadio = @Radio2,
                'WinKeyer, swapped: radio 2 (wkSetKeyerOutput(InActiveRadioPtr))');
      CheckTrue(KeyerCPU.KeyedRadio = nil,
                'CPU keyer, swapped onto a radio with no keyer port: nothing, never radio 1');

      Radio2.CWByCAT := False;
      CheckTrue(KeyerCAT.KeyedRadio = nil,
                'CAT, swapped onto a radio whose CAT keying is off: nothing is keyed');
      Radio2.CWByCAT := True;

   finally
      base.Free;
      fx.Free;
   end;
end;

(* An IC-7110 in split with VFO B in USB sends no CW and says nothing (NY4I,
  2026-12-27). *)
procedure TCWKeyerTests.Test_SplitWithTheTransmitVFONotInCWIsSaid;
var
   warning: string;
begin
   BeginTest('Test_SplitWithTheTransmitVFONotInCWIsSaid');
   warning := SplitCWWarning(True, 'B', True, False, 'USB');
   CheckTrue(Pos('B', warning) > 0, 'it names the VFO');
   CheckTrue(Pos('USB', warning) > 0, 'and its mode');
   CheckEquals('', SplitCWWarning(True, 'B', True, True, 'CW'), 'nothing when it is in CW');
   CheckEquals('', SplitCWWarning(False, 'B', True, False, 'USB'), 'nor out of split');
   CheckEquals('', SplitCWWarning(True, 'B', False, False, ''), 'nor for a mode never reported');
end;

(* ITEM 3, THE PIN: CW-by-CAT's routing is unchanged by the move onto
  KeyerOutputRadioPtr -- the text lands in the swapped radio's buffer, and only
  there. *)
procedure TCWKeyerTests.Test_CATRoutingFollowsTheSwap;
var
   fx: TTwoRadioFixture;
begin
   BeginTest('CW-by-CAT routes text to the active radio, or the inactive one when swapped');
   fx := TTwoRadioFixture.Create;
   try
      KeyersSwapped := False;
      KeyerCAT.SendString('ABC', 700);
      CheckEquals('ABC', Radio1.CWByCATBuffer, 'not swapped: radio 1 holds the text');
      CheckEquals('', Radio2.CWByCATBuffer, 'and radio 2 nothing');

      Radio1.CWByCATBuffer := '';
      KeyersSwapped := True;
      KeyerCAT.SendString('XYZ', 700);
      CheckEquals('XYZ', Radio2.CWByCATBuffer, 'swapped: radio 2 holds the text');
      CheckEquals('', Radio1.CWByCATBuffer, 'and radio 1 nothing');
   finally
      fx.Free;
   end;
end;

(* ITEM 4: SendStringAndStop sends its text AND its terminator to the same
  radio, so the message goes out.  It sent the terminator to ActiveRadioPtr,
  and the swapped radio's text waited for one that never came.

  THAT RADIO IS THE ACTIVE ONE (issue 546), also when the swap is still set from
  the last message: every caller sends a QTC, QRV or DE and the call, for the
  radio the operator is on. *)
procedure TCWKeyerTests.Test_SendStringAndStopKeysOneRadio;
var
   fx: TTwoRadioFixture;
begin
   BeginTest('SendStringAndStop with the keyers swapped: text and terminator reach the active radio');
   fx := TTwoRadioFixture.Create;
   try
      KeyersSwapped := True;
      SendStringAndStop('QRV');
      CheckTrue((Pos('BufferCW(QRV', fx.Rec1.Log) > 0) and (Pos('SendCW;', fx.Rec1.Log) > 0),
                'radio 1 -- the active radio -- got the text AND keyed it: ' + fx.Rec1.Log);
      CheckEquals('', Radio1.CWByCATBuffer, 'nothing is left waiting in its buffer');
      CheckEquals('', fx.Rec2.Log, 'and radio 2 was not touched');
      CheckFalse(KeyersSwapped, 'the keyers are back on the active radio');

      fx.Rec1.Log := '';
      SendStringAndStop('QRU');
      CheckTrue((Pos('BufferCW(QRU', fx.Rec1.Log) = 1) and (Pos('SendCW;', fx.Rec1.Log) > 0),
                'not swapped: radio 1 keys it: ' + fx.Rec1.Log);
      CheckEquals('', fx.Rec2.Log, 'and radio 2 nothing');
   finally
      fx.Free;
   end;
end;

(* ITEM 2, THE CAT HALF: the active radio keys by CAT, the keyers are swapped
  onto radio 2, and radio 2's CAT keying is OFF -- so CWByCATSend sends
  nothing, and no key-up may be noted on either radio, even with radio 2 in
  test mode. *)
procedure TCWKeyerTests.Test_NoKeyUpIsNotedWhenCATKeysNothing;
var
   fx: TTwoRadioFixture;
begin
   BeginTest('a CW-by-CAT message that keys no radio notes no key-up');
   fx := TTwoRadioFixture.Create;
   try
      SetSettledTXState(@Radio2, False, True, 'TX test mode');
      Radio2.CWByCAT := False;
      KeyersSwapped := True;
      AddStringToBuffer('TEST', 700);
      CheckEquals('', fx.Rec2.Log, 'precondition: radio 2 was not keyed');
      CheckFalse(TXInhibitAlertOf(@Radio2).Showing, 'radio 2 is not warned');
      CheckFalse(TXInhibitAlertOf(@Radio2).ProgramKeyUp, 'no key-up noted on radio 2');
      CheckFalse(TXInhibitAlertOf(@Radio1).ProgramKeyUp, 'nor on radio 1');
   finally
      SetSettledTXState(@Radio2, False, False, '');
      fx.Free;
   end;
end;

(* ITEM 1: A FAULT IN THE TX-INHIBIT REVIEW NEVER REACHES A KEYING PATH.  With
  the review forced to raise, PTTOn still keys and PTTOff still unkeys, and
  AddStringToBuffer still sends -- each with an Error line, and nothing
  raised to the caller. *)
procedure TCWKeyerTests.Test_AFaultInTheReviewNeverReachesKeying;
var
   fx: TTwoRadioFixture;
   saved: TSavedKeyers;
   spyCAT, spyWK, spyCPU: TSpyKeyer;
   capture: TCaptureAppender;
   keep: ILogAppender;
   savedLevel: TLogLevel;
   raised: string;

   (* A fault logged since the last time this was asked. Not a count: one PTT
     change may ask for more than one review. *)
   function FaultLogged: boolean;
   begin
      Result := Pos('keying carries on', capture.Lines.Text) > 0;
      capture.Lines.Clear;
   end;

begin
   BeginTest('a fault in the TX-inhibit review: PTT still keys and unkeys, CW still goes');
   fx := TTwoRadioFixture.Create;
   capture := TCaptureAppender.Create('tx-inhibit-fault');
   keep := capture;
   savedLevel := logger.Level;
   logger.Level := Log4D.Warn;
   logger.AddAppender(keep);
   try
      (* PTT by CAT command on radio 1, the recording K4. *)
      Radio1.CWByCAT := False;
      Settings.Ptt.Enable := True;
      Settings.Ptt.ViaCommands := True;
      Settings.Ptt.NoPollDuring := False;
      Radio1.tPTTStatus := PTT_OFF;
      TXInhibitFaultInjection := True;
      (* PHONE, because CAT PTT is never sent in CW (issue #427) and this half
        observes PTT through the CAT recording. The fixture restores the mode;
        the CW half below sets it back itself. *)
      ActiveMode := Phone;

      raised := '';
      try
         PTTOn;
      except
         on E: Exception do
            begin
            raised := E.Message;
            end;
      end;
      CheckEquals('', raised, 'PTTOn must not raise a TX-inhibit fault');
      CheckEquals('Transmit;', fx.Rec1.Log, 'the radio was keyed');
      CheckTrue(Radio1.tPTTStatus = PTT_ON, 'and PTT is on');
      CheckTrue(FaultLogged, 'the fault is logged at Error');

      raised := '';
      try
         PTTOff;
      except
         on E: Exception do
            begin
            raised := E.Message;
            end;
      end;
      CheckEquals('', raised, 'PTTOff must not raise a TX-inhibit fault');
      CheckEquals('Transmit;Receive;', fx.Rec1.Log, 'the radio was unkeyed');
      CheckTrue(Radio1.tPTTStatus = PTT_OFF, 'and PTT is off');
      CheckTrue(FaultLogged, 'that fault is logged too');

      (* CW through the facade, on a spy keyer. *)
      ActiveMode := CW;
      Radio2.CWByCAT := False;
      saved := InstallSpies(spyCAT, spyWK, spyCPU);
      try
         raised := '';
         try
            AddStringToBuffer('CQ', 700);
         except
            on E: Exception do
               begin
               raised := E.Message;
               end;
         end;
         CheckEquals('', raised, 'AddStringToBuffer must not raise a TX-inhibit fault');
         CheckEquals('CPU.SendString(CQ,700);', SpyLog, 'and the CW was still sent');
         CheckTrue(FaultLogged, 'with the fault logged');
      finally
         RestoreKeyers(saved, spyCAT, spyWK, spyCPU);
      end;
   finally
      TXInhibitFaultInjection := False;
      logger.RemoveAppender(keep);
      logger.Level := savedLevel;
      keep := nil;
      fx.Free;
   end;
end;

(* ISSUE #427 THROUGH THE REAL PATH: in CW neither TX; nor RX; reaches the
  radio, and False lets PTTOn fall through to the keyer's PTT line. An RX
  follows a TX this path sent even when the mode has since become CW, so a
  mode change mid-transmission cannot leave the rig keyed. *)
procedure TCWKeyerTests.Test_CATPTTIsNotSentInCWAndRXFollowsTX;
var
   fx: TTwoRadioFixture;
begin
   BeginTest('CAT PTT: nothing in CW; RX always follows a TX this path sent');
   fx := TTwoRadioFixture.Create;
   try
      Settings.Ptt.ViaCommands := True;
      Settings.Ptt.NoPollDuring := False;
      Radio1.CATPTTKeyed := False;

      ActiveMode := CW;
      CheckFalse(tPTTVIACATForRadio(@Radio1, True), 'CW: TX refused');
      CheckFalse(tPTTVIACATForRadio(@Radio1, False), 'CW: RX refused -- no TX was sent');
      CheckEquals('', fx.Rec1.Log, 'nothing reached the radio in CW');

      ActiveMode := Phone;
      CheckTrue(tPTTVIACATForRadio(@Radio1, True), 'Phone: TX sent');
      ActiveMode := CW;
      CheckTrue(tPTTVIACATForRadio(@Radio1, False), 'RX sent after the mode became CW');
      CheckEquals('Transmit;Receive;', fx.Rec1.Log, 'the rig is not left keyed');
      CheckFalse(Radio1.CATPTTKeyed, 'and the latch is clear');

      CheckFalse(tPTTVIACATForRadio(@Radio1, False), 'a second RX in CW is not sent');
      CheckEquals('Transmit;Receive;', fx.Rec1.Log, 'nothing more reached the radio');
   finally
      Radio1.CATPTTKeyed := False;
      fx.Free;
   end;
end;

(* ISSUE 258.  While auto-send runs, the possible-call keys are call-window
  commands, not CW: the call field refuses them, so keying them sent a call
  that differed from the one on the screen.  The rule follows the SETTINGS --
  a remapped key is filtered and the freed default is keyed again -- and the
  start-sending-now exclusion it absorbed is unchanged. *)
(* The K4 keys the pad as a space: "W5A F C ". *)
procedure TCWKeyerTests.Test_AutoSendByCATIsNotPadded;
var
   fx: TTwoRadioFixture;
   savedAutoSend: boolean;
begin
   savedAutoSend := tAutoSendMode;
   fx := TTwoRadioFixture.Create;
   try
      tAutoSendMode := True;
      KeyerCAT.SendString('W5A', 0);
      KeyerCAT.SendString(CWByCATBufferTerminator, 0);
      KeyerCAT.SendChar('F');
      CheckEquals('BufferCW(W5A);SendCW;BufferCW(F);SendCW;', fx.Rec1.Log,
                  'text sent as it is typed has nothing added');

      tAutoSendMode := False;
      fx.Rec1.Log := '';
      KeyerCAT.SendString('TU', 0);
      KeyerCAT.SendString(CWByCATBufferTerminator, 0);
      CheckEquals('BufferCW( TU' + StringOfChar(' ', 19) + ');SendCW;', fx.Rec1.Log,
                  'the exchange is a new word, and padded');

      fx.Rec1.Log := '';
      KeyerCAT.SendString('TU', 0);
      KeyerCAT.SendString(CWByCATBufferTerminator, 0);
      CheckEquals('BufferCW(TU' + StringOfChar(' ', 20) + ');SendCW;', fx.Rec1.Log,
                  'a message after a padded one is as before');
   finally
      tAutoSendMode := savedAutoSend;
      fx.Free;
   end;
end;

(* Each letter left only its own time, so Escape took the radio for idle. *)
procedure TCWKeyerTests.Test_TheCATBusyWindowAddsUp;
var
   fx: TTwoRadioFixture;
begin
   fx := TTwoRadioFixture.Create;
   try
      Radio1.CWByCATBusyUntil := 0;
      Radio1.EnableCWBYCATTimer(5000, 1);
      Radio1.CWByCAT_Sending := True;
      Radio1.EnableCWBYCATTimer(1000, 1);
      CheckTrue(Radio1.tmrCWByCAT.Interval > 5000, 'a letter adds to what is being sent');
      CheckTrue(Radio1.tmrCWByCAT.Interval <= 6000, 'and adds its own time only');

      Radio1.StopSendingCW;
      Radio1.EnableCWBYCATTimer(1000, 1);
      CheckEquals(1000, Radio1.tmrCWByCAT.Interval, 'nothing is left after a stop');

      Radio1.StopSendingCW;
      Radio1.EnableCWBYCATTimer(1000, 1.25);
      CheckEquals(1250, Radio1.tmrCWByCAT.Interval, 'with the factor of the radio');
      CheckEquals(250, integer(Radio1.CWByCATBusyUntil - Radio1.CWByCATTextEnd), 'and the text without it');
   finally
      Radio1.CWByCATBusyUntil := 0;
      fx.Free;
   end;
end;

(* The timer counted ten: the three after every character and seven more (issue 590). *)
procedure TCWKeyerTests.Test_AWordSpaceIsSevenDits;
var
   saved: TStringList;
begin
   BeginTest('Test_AWordSpaceIsSevenDits');
   saved := slElements;
   slElements := TStringList.Create;
   try
      LoadElements(slElements);
      CheckEquals(4, CalculateElements('E'), 'a dit and the space after a character');
      CheckEquals(1 + 7 + 4, CalculateElements('E E'), 'seven between two words');
      CheckEquals(176, CalculateElements('CQ POTA NY4I NY4I '), 'the message NY4I measured');
   finally
      slElements.Free;
      slElements := saved;
   end;
end;

(* A K4 with break-in goes to receive between the words, and TR4W took the first of them for
  the end: 2.2 s into a CQ of 11.6 (issue 590). *)
procedure TCWKeyerTests.Test_AGapBetweenWordsIsNotTheEnd;
var
   fx: TTwoRadioFixture;
   now: QWord;
   savedReceiving: QWord;
begin
   BeginTest('Test_AGapBetweenWordsIsNotTheEnd');
   CheckEquals(560, integer(LongestCWPause(30)), 'two word spaces at 30');
   CheckEquals(0, integer(LongestCWPause(0)), 'no speed');
   CheckEquals(10500, CWMessageNextLook(1000, 0, 9000, 9500, 900), 'transmitting: past the end and some more');
   CheckEquals(0, CWMessageNextLook(11500, 0, 9000, 9500, 900), 'transmitting far too long');
   CheckEquals(800, CWMessageNextLook(2100, 2000, 9000, 9500, 900), 'a gap');
   CheckEquals(0, CWMessageNextLook(2900, 2000, 9000, 9500, 900), 'stopped at the radio');
   CheckEquals(0, CWMessageNextLook(9100, 9090, 9000, 11250, 900), 'after the text there is no wait');

   savedReceiving := Radio1.CWByCATReceivingSince;
   fx := TTwoRadioFixture.Create;
   try
      now := GetTickCount64;
      Radio1.CWByCAT_Sending := True;
      Radio1.CWByCAT_SawTX := True;
      Radio1.CWByCATTextEnd := now + 60000;
      Radio1.CWByCATBusyUntil := now + 60000;

      Radio1.CWByCATReceivingSince := now;
      LookAtCWByCATMessage(@Radio1);
      CheckTrue(Radio1.CWByCAT_Sending, 'a gap: still sending');
      CheckTrue(Radio1.tmrCWByCAT.Enabled, 'and it looks again');
      CheckTrue(Radio1.tmrCWByCAT.Interval <= integer(LongestCWPause(DisplayedCodeSpeed)), 'soon');

      Radio1.CWByCATReceivingSince := 0;
      LookAtCWByCATMessage(@Radio1);
      CheckTrue(Radio1.CWByCAT_Sending, 'the next word');
      CheckTrue(Radio1.tmrCWByCAT.Interval > 60000, 'the timer waits for the message again');

      Radio1.CWByCAT_SawTX := False;
      Radio1.CWByCATReceivingSince := now - 5000;
      LookAtCWByCATMessage(@Radio1);
      CheckTrue(Radio1.CWByCAT_Sending, 'receive before it began says nothing');

      Radio1.CWByCAT_SawTX := True;
      LookAtCWByCATMessage(@Radio1);
      CheckFalse(Radio1.CWByCAT_Sending, 'receive for longer than a pause: over');
      CheckFalse(Radio1.tmrCWByCAT.Enabled, 'and the timer is off');
   finally
      Radio1.CWByCATReceivingSince := savedReceiving;
      Radio1.CWByCATTextEnd := 0;
      Radio1.CWByCATBusyUntil := 0;
      fx.Free;
   end;
end;

(* Escape after the CW had gone out left auto-send on, and the next call was sent
  from its first letter. *)
procedure TCWKeyerTests.Test_AClearedCallEndsAutoSend;
var
   savedAutoSend: boolean;
   savedEditing: boolean;
begin
   savedAutoSend := tAutoSendMode;
   savedEditing := EditingCallsignSent;
   try
      tAutoSendMode := True;
      tCleareCallWindow('test');
      CheckFalse(tAutoSendMode, 'clearing the call ends auto-send');

      (* The last letter gone with Backspace: CallWindowChange calls this. *)
      tAutoSendMode := True;
      EditingCallsignSent := True;
      EndAutoSendOfTheCall;
      CheckFalse(tAutoSendMode, 'backspaced out: it ends too');
      CheckFalse(EditingCallsignSent, 'and the next call starts by itself again');
   finally
      tAutoSendMode := savedAutoSend;
      EditingCallsignSent := savedEditing;
   end;
end;

procedure TCWKeyerTests.Test_AutoSendKeysNoPossibleCallKey;
var
   savedLeft: Char;
   savedRight: Char;
   savedAccept: Char;
   savedStartNow: Char;
   ch: Char;
begin
   savedLeft := Settings.PossibleCall.LeftKey;
   savedRight := Settings.PossibleCall.RightKey;
   savedAccept := Settings.PossibleCall.AcceptKey;
   savedStartNow := Settings.Cw.StartSendingNowKey;
   try
      Settings.PossibleCall.LeftKey := ',';
      Settings.PossibleCall.RightKey := '.';
      Settings.PossibleCall.AcceptKey := ';';
      Settings.Cw.StartSendingNowKey := '''';

      CheckFalse(AutoSendKeysCallWindowKey(','), 'the possible-call LEFT key is not keyed');
      CheckFalse(AutoSendKeysCallWindowKey('.'), 'the possible-call RIGHT key is not keyed');
      CheckFalse(AutoSendKeysCallWindowKey(';'), 'the possible-call ACCEPT key is not keyed');
      CheckFalse(AutoSendKeysCallWindowKey(''''), 'the start-sending-now key is still not keyed');

      for ch := 'A' to 'Z' do
         begin
         CheckTrue(AutoSendKeysCallWindowKey(ch), 'a letter is keyed: ' + ch);
         end;
      for ch := '0' to '9' do
         begin
         CheckTrue(AutoSendKeysCallWindowKey(ch), 'a digit is keyed: ' + ch);
         end;
      CheckTrue(AutoSendKeysCallWindowKey('/'), 'a slash is keyed');
      CheckTrue(AutoSendKeysCallWindowKey('?'), 'a question mark is keyed');

      (* Remapped: the rule is the settings, not the literals. *)
      Settings.PossibleCall.LeftKey := '[';
      Settings.PossibleCall.RightKey := ']';
      Settings.PossibleCall.AcceptKey := '\';
      CheckFalse(AutoSendKeysCallWindowKey('['), 'a remapped LEFT key is not keyed');
      CheckFalse(AutoSendKeysCallWindowKey(']'), 'a remapped RIGHT key is not keyed');
      CheckFalse(AutoSendKeysCallWindowKey('\'), 'a remapped ACCEPT key is not keyed');
      CheckTrue(AutoSendKeysCallWindowKey(','), 'a comma that is no longer a command is keyed');
      CheckTrue(AutoSendKeysCallWindowKey('.'), 'a period that is no longer a command is keyed');
      CheckTrue(AutoSendKeysCallWindowKey(';'), 'a semicolon that is no longer a command is keyed');
   finally
      Settings.PossibleCall.LeftKey := savedLeft;
      Settings.PossibleCall.RightKey := savedRight;
      Settings.PossibleCall.AcceptKey := savedAccept;
      Settings.Cw.StartSendingNowKey := savedStartNow;
   end;
end;

(* ISSUE 324.  The call window's CWOFF / CWON commands were a drifted copy of
  LogCW.SetCWState; they call it now.  Pinned through the real command arm
  (CheckCommandInCallsignWindow), on spy keyers and the streamed main form:
  both flags move together, the flush is the full broadcast and is TAGGED,
  the speed is re-broadcast, CWOFF while already off does nothing, and each
  command says what it did on the quick-command panel. *)
procedure TCWKeyerTests.Test_CallWindowCWOffAndOnGoThroughSetCWState;
var
   saved: TSavedKeyers;
   spyCAT, spyWK, spyCPU: TSpyKeyer;
   capture: TCaptureAppender;
   keep: ILogAppender;
   savedLevel: TLogLevel;
   savedCall: CallString;
   savedEnabled, savedAutoSend, savedPtt, savedSync: boolean;
   savedCode, savedDisplayed: integer;
   i: integer;
   tagged, untagged: integer;
const
   FLUSH_BROADCAST = 'CAT.Flush;CPU.Flush;WK.Flush;';
   SPEED_BROADCAST = 'CPU.SetSpeed(27);WK.SetSpeed(27);';
begin
   BeginTest('call window CWOFF / CWON go through SetCWState (issue 324)');
   savedCall := CallWindowString;
   savedEnabled := CWEnabled;
   savedAutoSend := tAutoSendMode;
   savedPtt := Settings.Ptt.Enable;
   savedSync := Radio1.CWSpeedSync;
   savedCode := CodeSpeed;
   savedDisplayed := DisplayedCodeSpeed;
   savedLevel := logger.Level;
   capture := TCaptureAppender.Create('cw-on-off');
   keep := capture;
   saved := InstallSpies(spyCAT, spyWK, spyCPU);
   try
      EnsureTestMainForm;
      Settings.Ptt.Enable := False;    (* PTTOff exits before any port *)
      Radio1.CWSpeedSync := False;     (* keep the radio out of SetSpeed *)
      CodeSpeed := 27;
      logger.Level := Log4D.Debug;
      logger.AddAppender(keep);

      (* CWOFF while CW is on. *)
      CWEnabled := True;
      tAutoSendMode := True;
      (* THE COMMAND IS THE PARAMETER, not the call window's text (issue 87
        step 0): the window holds something else, and CWOFF still runs. *)
      CallWindowString := 'W1AW';
      SpyLog := '';
      CheckTrue(CheckCommandInCallsignWindow('CWOFF'), 'CWOFF is a call-window command');
      CheckFalse(CWEnabled, 'CWOFF clears the transmit gate');
      CheckFalse(tAutoSendMode, 'the flush ended autosend');
      CheckEquals(FLUSH_BROADCAST + SPEED_BROADCAST, SpyLog,
                  'CWOFF flushes every keyer, then re-broadcasts the speed');
      CheckEquals(string(TC_CWOFF), string(MainElement(mweQuickCommand).Caption),
                  'CWOFF says CW Off');

      tagged := 0;
      untagged := 0;
      for i := 0 to capture.Lines.Count - 1 do
         begin
         if Pos('LogCW.SetCWState: CW turned Off', capture.Lines[i]) > 0 then
            begin
            Inc(tagged);
            end;
         if Pos('UNTAGGED', capture.Lines[i]) > 0 then
            begin
            Inc(untagged);
            end;
         end;
      CheckEquals(1, tagged, 'the flush names SetCWState as its caller');
      CheckEquals(0, untagged, 'and no flush is logged as untagged');

      (* CWOFF while CW is already off: the call window's own guard. *)
      SpyLog := '';
      CheckTrue(CheckCommandInCallsignWindow('cwoff'), 'CWOFF is still consumed, in any case');
      CheckEquals('', SpyLog, 'CWOFF while off flushes nothing and sets no speed');
      CheckFalse(CWEnabled, 'and CW stays off');

      (* CWON. *)
      SpyLog := '';
      CheckFalse(CheckCommandInCallsignWindow('W1AW'), 'a call is no command');
      CheckEquals('', SpyLog, 'and runs nothing');
      CheckTrue(CheckCommandInCallsignWindow('CWON'), 'CWON is a call-window command');
      CheckTrue(CWEnabled, 'CWON sets the transmit gate');
      CheckEquals(SPEED_BROADCAST, SpyLog, 'CWON flushes nothing and re-broadcasts the speed');
      CheckEquals('CW On', string(MainElement(mweQuickCommand).Caption),
                  'CWON says CW On');

      (* TOOLS -> COMMANDS runs the same arm (issue 87 step 0). *)
      CallWindowString := 'K1ABC';
      SpyLog := '';
      ProcessMenu(menu_cmd_cwoff);
      CheckFalse(CWEnabled, 'the CWOFF menu item turns CW off');
      CheckEquals(FLUSH_BROADCAST + SPEED_BROADCAST, SpyLog,
                  'through the same SetCWState call as the typed CWOFF');
      CheckEquals('K1ABC', string(CallWindowString),
                  'and the menu leaves the call window alone');
   finally
      logger.RemoveAppender(keep);
      logger.Level := savedLevel;
      keep := nil;
      ReleaseTestMainForm;
      RestoreKeyers(saved, spyCAT, spyWK, spyCPU);
      CallWindowString := savedCall;
      CWEnabled := savedEnabled;
      tAutoSendMode := savedAutoSend;
      Settings.Ptt.Enable := savedPtt;
      Radio1.CWSpeedSync := savedSync;
      CodeSpeed := savedCode;
      DisplayedCodeSpeed := savedDisplayed;
   end;
end;

(* ---------------------------------------------------------------------------
  ISSUE 545: A MESSAGE FOR THE INACTIVE RADIO, through the real sender. Two
  recording K4s keyed by CAT, a recording digital engine, and the list of
  recordings with its player already "running", so none is started.
  --------------------------------------------------------------------------- *)

type
   TInactiveEngine = class(TDigitalEngine)
   public
      Sent: string;
      Aborts: integer;
      procedure SendText(const aText: AnsiString); override;
      procedure EndMessage; override;
      procedure Abort; override;
      function IsBusy: boolean; override;
      function Name: string; override;
   end;

procedure TInactiveEngine.SendText(const aText: AnsiString);
begin
   Sent := Sent + string(aText);
end;

procedure TInactiveEngine.EndMessage;
begin
   Sent := Sent + '<end>';
end;

procedure TInactiveEngine.Abort;
begin
   Inc(Aborts);
end;

function TInactiveEngine.IsBusy: boolean;
begin
   Result := True;
end;

function TInactiveEngine.Name: string;
begin
   Result := 'inactive545';
end;

type
   (* The fixture above, and everything a message for the inactive radio
     changes. Radio 1 is the active one. *)
   TInactiveFixture = class(TTwoRadioFixture)
   private
      FTwoRadioMode, FDvk, FDigitalEnable, FSync1, FSync2: boolean;
      FOnOne, FOnTwo, FAutoSend, FAutoCQ, FSwapRadio, FMsgEnable: boolean;
      FNext, FSwitchFlag, FCalling: boolean;
      FMode1, FMode2: ModeType;
      FOp, FOp2: OpModeType;
      FSpeed1, FSpeed2, FCode, FDvpIndex: integer;
      FCommand: CWMessageCommandType;
      FLastCW, FLastDigital: Str160;
      FCall, FExchange: CallString;
      FCQ: array[1..2] of AnsiString;
      FAutoKey: AnsiChar;
      FThread: TThreadID;
      FEngine: TDigitalEngine;
   public
      Engine: TInactiveEngine;
      constructor Create(aTwoRadioMode: boolean);
      destructor Destroy; override;
      procedure Start(aMode: ModeType);
      function State: string;
      function Send(aMode: ModeType; const aMessage: AnsiString): string;
      function Notice: string;
   end;

constructor TInactiveFixture.Create(aTwoRadioMode: boolean);
begin
   inherited Create;
   EnsureTestMainForm;
   FTwoRadioMode := Settings.So2r.TwoRadioMode;
   FDvk := Settings.Dvk.Enable;
   FDigitalEnable := Settings.Contest.DigitalModeEnable;
   FMsgEnable := Settings.Message.Enable;
   FSync1 := Radio1.CWSpeedSync;
   FSync2 := Radio2.CWSpeedSync;
   FOnOne := SendingOnRadioOne;
   FOnTwo := SendingOnRadioTwo;
   FAutoSend := AutoSendEnable;
   FAutoCQ := tAutoCQMode;
   FSwapRadio := InactiveSwapRadio;
   FNext := SwitchNext;
   FSwitchFlag := Switch;
   FCalling := InactiveRigCallingCQ;
   FMode1 := Radio1.ModeMemory;
   FMode2 := Radio2.ModeMemory;
   FOp := OpMode;
   FOp2 := OpMode2;
   FSpeed1 := Radio1.SpeedMemory;
   FSpeed2 := Radio2.SpeedMemory;
   FCode := CodeSpeed;
   FDvpIndex := DVPMessagesArrayIndex;
   FCommand := CWMessageCommand;
   FLastCW := LastCWMessage;
   FLastDigital := LastDigitalMessage;
   FCall := CallWindowString;
   FExchange := ExchangeWindowString;
   FCQ[1] := CQMemory[CW, F5];
   FCQ[2] := CQMemory[Digital, F5];
   FAutoKey := AutoCQMemory;
   FThread := DVPThreadID;

   Settings.So2r.TwoRadioMode := aTwoRadioMode;
   Settings.Dvk.Enable := True;
   Settings.Contest.DigitalModeEnable := True;
   Settings.Message.Enable := True;
   Settings.Ptt.Enable := False;
   Radio1.CWSpeedSync := False;
   Radio2.CWSpeedSync := False;
   AutoSendEnable := False;
   tAutoCQMode := False;
   (* ThreadStarted answers True, so the player is never started. *)
   DVPThreadID := TThreadID(1);
   Engine := TInactiveEngine.Create;
   FEngine := InstallDigitalEngine(Engine);
end;

destructor TInactiveFixture.Destroy;
begin
   InstallDigitalEngine(FEngine);
   Engine.Free;
   DVPThreadID := FThread;
   Settings.So2r.TwoRadioMode := FTwoRadioMode;
   Settings.Dvk.Enable := FDvk;
   Settings.Contest.DigitalModeEnable := FDigitalEnable;
   Settings.Message.Enable := FMsgEnable;
   Radio1.CWSpeedSync := FSync1;
   Radio2.CWSpeedSync := FSync2;
   SendingOnRadioOne := FOnOne;
   SendingOnRadioTwo := FOnTwo;
   AutoSendEnable := FAutoSend;
   tAutoCQMode := FAutoCQ;
   InactiveSwapRadio := FSwapRadio;
   SwitchNext := FNext;
   Switch := FSwitchFlag;
   InactiveRigCallingCQ := FCalling;
   Radio1.ModeMemory := FMode1;
   Radio2.ModeMemory := FMode2;
   OpMode := FOp;
   OpMode2 := FOp2;
   Radio1.SpeedMemory := FSpeed1;
   Radio2.SpeedMemory := FSpeed2;
   CodeSpeed := FCode;
   DVPMessagesArrayIndex := FDvpIndex;
   CWMessageCommand := FCommand;
   LastCWMessage := FLastCW;
   LastDigitalMessage := FLastDigital;
   CallWindowString := FCall;
   ExchangeWindowString := FExchange;
   CQMemory[CW, F5] := FCQ[1];
   CQMemory[Digital, F5] := FCQ[2];
   AutoCQMemory := FAutoKey;
   ReleaseTestMainForm;
   inherited Destroy;
end;

(* EVERY SEND STARTS FROM THE SAME PLACE: radio 1 active and sending, the
  other radio in the same mode, nothing said and nothing sent. *)
procedure TInactiveFixture.Start(aMode: ModeType);
begin
   ActiveMode := aMode;
   Radio1.ModeMemory := aMode;
   Radio2.ModeMemory := aMode;
   Radio1.SpeedMemory := 25;
   Radio2.SpeedMemory := 25;
   CodeSpeed := 25;
   SendingOnRadioOne := True;
   SendingOnRadioTwo := False;
   KeyersSwapped := False;
   SwitchNext := False;
   Switch := False;
   InactiveRigCallingCQ := False;
   InactiveSwapRadio := False;
   CWMessageCommand := NoCWCommand;
   OpMode := CQOpMode;
   OpMode2 := CQOpMode;
   LastCWMessage := 'earlier cw';
   LastDigitalMessage := 'earlier digital';
   CallWindowString := '';
   ExchangeWindowString := '';
   DVPMessagesArrayIndex := 1;
   DVPMessagesArray[1] := '';
   Radio1.CWByCATBuffer := '';
   Radio2.CWByCATBuffer := '';
   Radio1.CWByCAT_Sending := False;
   Radio2.CWByCAT_Sending := False;
   Rec1.Log := '';
   Rec2.Log := '';
   Engine.Sent := '';
   Engine.Aborts := 0;
   QuickDisplay('nothing said');
end;

function TInactiveFixture.State: string;
begin
   Result := UnicodeFormat('one=%s two=%s engine=%s aborts=%d wav=%s swapped=%d on2=%d ' +
      'mode=%d next=%d switch=%d calling=%d swapradio=%d command=%d op=%d lastcw=%s lastdig=%s',
      [Rec1.Log, Rec2.Log, Engine.Sent, Engine.Aborts, string(DVPMessagesArray[1]),
       Ord(KeyersSwapped), Ord(SendingOnRadioTwo), Ord(ActiveMode), Ord(SwitchNext),
       Ord(Switch), Ord(InactiveRigCallingCQ), Ord(InactiveSwapRadio),
       Ord(CWMessageCommand), Ord(OpMode), string(LastCWMessage), string(LastDigitalMessage)]);
end;

function TInactiveFixture.Send(aMode: ModeType; const aMessage: AnsiString): string;
begin
   Start(aMode);
   SendCrypticMessage(ShortString(aMessage));
   Result := State;
end;

function TInactiveFixture.Notice: string;
begin
   Result := string(MainElement(mweQuickCommand).Caption);
end;

(* TWO RADIO MODE ON: the word and the byte leave the program in the same
  state, whatever stands beside them, in CW, digital and phone. *)
procedure TCWKeyerTests.Test_545_WordAndByteChooseTheInactiveRadioAlike;
var
   fx: TInactiveFixture;

   procedure Same(aMode: ModeType; const aWord, aByte: AnsiString; const aWhat: string);
   begin
      CheckEquals(fx.Send(aMode, aByte), fx.Send(aMode, aWord), aWhat);
   end;

begin
   BeginTest('Test_545_WordAndByteChooseTheInactiveRadioAlike');
   fx := TInactiveFixture.Create(True);
   try
      CheckTrue(ActiveRadioPtr = @Radio1, 'precondition: radio 1 is active');

      fx.Send(CW, 'CQ X');
      CheckTrue(Pos('BufferCW(CQ X', fx.Rec1.Log) > 0, 'plain CW: radio 1: ' + fx.Rec1.Log);
      CheckEquals(0, Pos('BufferCW', fx.Rec2.Log), 'and not radio 2');

      fx.Send(CW, '{INACTIVE}CQ X');
      CheckTrue(Pos('BufferCW(CQ X', fx.Rec2.Log) > 0, '{INACTIVE}: radio 2 keys it: ' + fx.Rec2.Log);
      CheckEquals(0, Pos('BufferCW', fx.Rec1.Log), 'and not radio 1');
      CheckTrue(ActiveRadioPtr = @Radio1, 'radio 1 stays the active one');
      CheckTrue(KeyersSwapped, 'the keyer points at the other radio');
      CheckFalse(SwitchNext, 'no switch is waiting');
      CheckEquals('CQ X', string(LastCWMessage), 'repeat last message holds the text alone');

      fx.Send(CW, '{INACTIVE_SWAP}CQ X');
      CheckTrue(Pos('BufferCW(CQ X', fx.Rec2.Log) > 0, '{INACTIVE_SWAP}: radio 2 keys it');
      CheckTrue(ActiveRadioPtr = @Radio1, 'radio 1 is still active while it goes out');
      CheckTrue(SwitchNext, 'and a typed call will switch');

      Same(CW, '{INACTIVE}CQ X', #1'CQ X', 'Ctrl-A');
      Same(CW, '{INACTIVE_SWAP}CQ X', #2'CQ X', 'Ctrl-B');
      Same(CW, '{INACTIVE}{QSY}CQ X', #1#3'QSY'#4'CQ X', 'a command behind it');
      Same(CW, '{QSY}{INACTIVE}CQ X', #3'QSY'#4#1'CQ X', 'a command in front of it');
      Same(CW, '{QSY}{INACTIVE}CQ X', '{INACTIVE}{QSY}CQ X', 'and either way round is one message');
      Same(CW, '{INACTIVE}', #1, 'the word alone');
      fx.Send(CW, '{INACTIVE}{QSY}CQ X');
      CheckTrue(CWMessageCommand = CWCommandQSY, 'the command ran');
      CheckTrue(Pos('BufferCW(CQ X', fx.Rec2.Log) > 0, 'and the text went to radio 2');

      fx.Send(CW, 'TU {INACTIVE}CQ X');
      CheckTrue(Pos('BufferCW(TU CQ X', fx.Rec1.Log) > 0,
                'a word after text is skipped and not keyed: ' + fx.Rec1.Log);
      CheckTrue(Pos('{INACTIVE} chooses the radio', fx.Notice) > 0, 'and the operator is told');

      Same(Digital, '{INACTIVE}CQ X', #1'CQ X', 'digital');
      fx.Send(Digital, '{INACTIVE}CQ X');
      CheckEquals('CQ X<end>', fx.Engine.Sent, 'the engine is handed the text alone');
      CheckTrue(KeyersSwapped, 'with the other radio chosen');
      CheckEquals('CQ X', string(LastDigitalMessage), 'and so is its repeat');

      Same(Phone, '{INACTIVE}CQ.WAV', #1'CQ.WAV', 'phone');
      Same(Phone, '{INACTIVE_SWAP}CQ.WAV', #2'CQ.WAV', 'phone, Ctrl-B');
      fx.Send(Phone, '{INACTIVE}CQ.WAV');
      CheckEquals('CQ.WAV', string(DVPMessagesArray[1]), 'the recording is asked for by its own name');
      CheckTrue(KeyersSwapped, 'with the other radio chosen');
   finally
      fx.Free;
   end;
end;

(* TWO RADIO MODE OFF: a message for the inactive radio does nothing at all but
  say why (NY4I, 2026-12-23). In 4.x it went out on the active radio. *)
procedure TCWKeyerTests.Test_545_WithoutTwoRadioModeNothingHappens;
var
   fx: TInactiveFixture;
   m: ModeType;
   i: integer;
   before: string;
   saved: TSavedKeyers;
   spyCAT, spyWK, spyCPU: TSpyKeyer;
const
   MESSAGES: array[0..6] of AnsiString =
      ('{INACTIVE}CQ X', '{INACTIVE_SWAP}CQ X', #1'CQ X', #2'CQ X',
       '{QSY}{INACTIVE}CQ X.WAV', '{INACTIVE}{QSY}>CQ X.WAV', #1#3'QSY'#4'CQ X.WAV');
begin
   BeginTest('Test_545_WithoutTwoRadioModeNothingHappens');
   fx := TInactiveFixture.Create(False);
   try
      for m := CW to Phone do
         begin
         for i := Low(MESSAGES) to High(MESSAGES) do
            begin
            fx.Start(m);
            before := fx.State;
            CheckEquals(before, fx.Send(m, MESSAGES[i]),
                        UnicodeFormat('mode %d, message %d: nothing changed', [Ord(m), i]));
            CheckEquals(SMessageNeedsTwoRadioMode, fx.Notice,
                        UnicodeFormat('mode %d, message %d: and the operator is told', [Ord(m), i]));
            end;
         end;

      (* A message that does not name the inactive radio is not affected. *)
      fx.Send(CW, '{QSY}CQ X');
      CheckTrue(CWMessageCommand = CWCommandQSY, 'its command runs');
      CheckTrue(Pos('BufferCW(CQ X', fx.Rec1.Log) > 0, 'and its text goes out: ' + fx.Rec1.Log);
      fx.Send(CW, 'TU {INACTIVE}CQ X');
      CheckTrue(Pos('BufferCW(TU CQ X', fx.Rec1.Log) > 0, 'nor one with the word after text');

      (* THROUGH A FUNCTION KEY: the CW or the digital message going out is not
        cut off, and a switch that was waiting still is. *)
      SetCQMemoryString(CW, F5, '{INACTIVE}CQ X');
      CQMemory[Digital, F5] := '{INACTIVE}CQ X';
      fx.Start(CW);
      SwitchNext := True;
      Switch := True;
      InactiveRigCallingCQ := True;
      before := fx.State;
      saved := InstallSpies(spyCAT, spyWK, spyCPU);
      try
         SpyLog := '';
         SendFunctionKeyMessage(F5, CQOpMode);
         CheckEquals('', SpyLog, 'no keyer was flushed, stopped or given anything');
      finally
         RestoreKeyers(saved, spyCAT, spyWK, spyCPU);
      end;
      CheckEquals(before, fx.State, 'and nothing else changed');
      CheckEquals(SMessageNeedsTwoRadioMode, fx.Notice, 'but the notice');

      fx.Start(Digital);
      SendFunctionKeyMessage(F5, CQOpMode);
      CheckEquals(0, fx.Engine.Aborts, 'the digital message going out is not stopped');
      CheckEquals('', fx.Engine.Sent, 'and nothing is added to it');
   finally
      fx.Free;
   end;
end;

(* AN AUTO-CQ ON A REFUSED MESSAGE STOPS, and one is not started on it: with
  nothing sent, nothing would arm the next tick, and the window would go on
  saying that it repeats. *)
procedure TCWKeyerTests.Test_545_ARefusedMessageEndsTheAutoCQ;
var
   fx: TInactiveFixture;
begin
   BeginTest('Test_545_ARefusedMessageEndsTheAutoCQ');
   fx := TInactiveFixture.Create(False);
   try
      SetCQMemoryString(CW, F5, '{INACTIVE}CQ X');
      AutoCQMemory := F5;
      fx.Start(CW);
      tAutoCQMode := True;
      AutoCQTick;
      CheckFalse(tAutoCQMode, 'the auto-CQ is over');
      CheckEquals(SMessageNeedsTwoRadioMode, fx.Notice, 'and the notice is the last word');
      CheckEquals('', fx.Rec1.Log + fx.Rec2.Log, 'nothing was keyed');

      fx.Start(CW);
      OpMode := SearchAndPounceOpMode;
      RunAutoCQ;
      CheckFalse(tAutoCQMode, 'one is not started either');
      CheckTrue(OpMode = SearchAndPounceOpMode, 'and the operating mode is left alone');
      CheckEquals(SMessageNeedsTwoRadioMode, fx.Notice, 'with the same notice');

      (* A message for the active radio goes on calling. *)
      SetCQMemoryString(CW, F5, 'CQ X');
      fx.Start(CW);
      tAutoCQMode := True;
      AutoCQTick;
      CheckTrue(tAutoCQMode, 'an ordinary auto-CQ is not touched');
      CheckTrue(Pos('BufferCW(CQ X', fx.Rec1.Log) > 0, 'and calls');
   finally
      fx.Free;
   end;
end;

(* THE TWO-RADIO MESSAGES THE USER GUIDE LISTS (station/cw-messages.md), each
  sent by a function key: which radio keys, which one is active after it, and
  the operating mode it leaves. MY CALL is asked for by its own setting. *)
procedure TCWKeyerTests.Test_545_TheTwoRadioMessagesOfTheGuide;
var
   fx: TInactiveFixture;
   myCall: string;

   procedure Press(const aMessage: AnsiString; aOpMode: OpModeType);
   begin
      if ActiveRadioPtr <> @Radio1 then
         begin
         SwapActiveRadio;
         end;
      fx.Start(CW);
      OpMode := aOpMode;
      OpMode2 := aOpMode;
      SetCQMemoryString(CW, F5, aMessage);
      SendFunctionKeyMessage(F5, CQOpMode);
   end;

   procedure Expect(const aText: string; aKeyed: integer; aActive: RadioPtr;
                    aOpMode: OpModeType; const aWhat: string);
   var
      logs: array[1..2] of string;
   begin
      logs[1] := fx.Rec1.Log;
      logs[2] := fx.Rec2.Log;
      if aText <> '' then
         begin
         CheckTrue(Pos('BufferCW(' + aText, logs[aKeyed]) > 0,
                   aWhat + UnicodeFormat(': radio %d keys it: ', [aKeyed]) + logs[aKeyed]);
         CheckEquals(0, Pos('BufferCW', logs[3 - aKeyed]), aWhat + ': and not the other');
         end
      else
         begin
         CheckEquals(0, Pos('BufferCW', logs[1] + logs[2]), aWhat + ': nothing is keyed');
         end;
      CheckTrue(ActiveRadioPtr = aActive, aWhat + ': the active radio');
      CheckTrue(OpMode = aOpMode, aWhat + ': the operating mode');
   end;

begin
   BeginTest('Test_545_TheTwoRadioMessagesOfTheGuide');
   myCall := Settings.My.Call;
   fx := TInactiveFixture.Create(True);
   try
      Settings.My.Call := 'NY4I';
      Press('{INACTIVE}CQ \', CQOpMode);
      Expect('CQ NY4I', 2, @Radio1, CQOpMode, 'CQ on the other radio');
      Press('{INACTIVE}{SAPMODE}\', CQOpMode);
      Expect('NY4I', 2, @Radio1, SearchAndPounceOpMode, 'my call on the other radio');
      Press('{INACTIVE}5NN X', CQOpMode);
      Expect('5NN X', 2, @Radio1, CQOpMode, 'the exchange on the other radio');
      Press('{SWAPRADIOS}{SAPMODE}\', CQOpMode);
      Expect('NY4I', 2, @Radio2, SearchAndPounceOpMode, 'swap, S&P, my call');
      Press('{SWAPRADIOS}{CQMODE}CQ \', SearchAndPounceOpMode);
      Expect('CQ NY4I', 2, @Radio2, CQOpMode, 'swap, CQ mode, CQ');
      Press('{SWAPRADIOS}', CQOpMode);
      Expect('', 1, @Radio2, CQOpMode, 'swap only');
      Press('{SWAPRADIOS}CQ TEST \', CQOpMode);
      Expect('CQ TEST NY4I', 2, @Radio2, CQOpMode, 'alternating CQs, the first press');
      fx.Rec1.Log := '';
      fx.Rec2.Log := '';
      SendFunctionKeyMessage(F5, CQOpMode);
      Expect('CQ TEST NY4I', 1, @Radio1, CQOpMode, 'and the second, back on radio 1');
   finally
      if ActiveRadioPtr <> @Radio1 then
         begin
         SwapActiveRadio;
         end;
      Settings.My.Call := myCall;
      fx.Free;
   end;
end;

procedure TCWKeyerTests.RunAllTests;
begin
   Test_SelectionPrecedence;
   Test_WinKeyerAsyncFallback;
   Test_TheRadioOfTheMessageDecidesTheKeyer;
   Test_CATNeedsCapabilityAndConfig;
   Test_CapabilityPins;
   Test_FacadeSendRouting;
   Test_DigitalMessageNeverKeysCWByCAT;
   Test_FacadeBusyAndDeleteRouting;
   Test_FlushOrderAndBroadcast;
   Test_SetSpeedBroadcast;
   Test_ProfileDrivenSelectionIsNotAConflict;
   Test_AMessageOnAnInhibitedRadioWarnsAtOnce;
   Test_EachKeyerStatesTheRadioItKeys;
   Test_CATRoutingFollowsTheSwap;
   Test_SplitWithTheTransmitVFONotInCWIsSaid;
   Test_SendStringAndStopKeysOneRadio;
   Test_NoKeyUpIsNotedWhenCATKeysNothing;
   Test_AFaultInTheReviewNeverReachesKeying;
   Test_CATPTTIsNotSentInCWAndRXFollowsTX;
   Test_AutoSendKeysNoPossibleCallKey;
   Test_AClearedCallEndsAutoSend;
   Test_AutoSendByCATIsNotPadded;
   Test_TheCATBusyWindowAddsUp;
   Test_AWordSpaceIsSevenDits;
   Test_AGapBetweenWordsIsNotTheEnd;
   Test_CallWindowCWOffAndOnGoThroughSetCWState;
   Test_PhoneEnterWithTheDVKOffSendsNothing;
   Test_66_PhoneEnterWithTheDVKOffRunsARadioCommand;
   Test_66_PhoneF1IsEditedAndF2IsNot;
   Test_AWinKeyerThatCannotOpenSaysWhy;
   Test_CWKeyingLineIsOneRule;
   Test_EachKeyerNamesItsMethod;
   Test_CPUKeyerMethodNamesItsLine;
   Test_ASavedCWEnableReachesTheGateAndAltKDoesNotSave;
   Test_ASavedCodeSpeedReachesTheSessionAndAKeyDoesNotSave;
   Test_545_WordAndByteChooseTheInactiveRadioAlike;
   Test_545_WithoutTwoRadioModeNothingHappens;
   Test_545_ARefusedMessageEndsTheAutoCQ;
   Test_545_TheTwoRadioMessagesOfTheGuide;
end;

(* ISSUE 487, OPTION 2: CWEnabled is a SESSION value. A CHANGE of the saved
  CW ENABLE is pushed into it (uSettingsEffects -> ApplySavedCWEnable, the
  call made here), and Alt-K never writes the setting back. *)
procedure TCWKeyerTests.Test_ASavedCWEnableReachesTheGateAndAltKDoesNotSave;
var
   saved: TSavedKeyers;
   spyCAT, spyWK, spyCPU: TSpyKeyer;
   savedEnabled, savedSetting, savedPtt, savedSync: boolean;
   savedCode, savedDisplayed: integer;
   savedMode: ModeType;
begin
   BeginTest('a saved CW ENABLE reaches the gate; Alt-K does not save (issue 487)');
   savedEnabled := CWEnabled;
   savedSetting := Settings.Cw.Enable;
   savedPtt := Settings.Ptt.Enable;
   savedSync := Radio1.CWSpeedSync;
   savedCode := CodeSpeed;
   savedDisplayed := DisplayedCodeSpeed;
   savedMode := ActiveMode;
   saved := InstallSpies(spyCAT, spyWK, spyCPU);
   try
      EnsureTestMainForm;
      Settings.Ptt.Enable := False;    (* PTTOff exits before any port *)
      Radio1.CWSpeedSync := False;     (* keep the radio out of SetSpeed *)
      ActiveMode := CW;
      CWEnabled := True;

      Settings.Cw.Enable := False;
      ApplySavedCWEnable;
      CheckFalse(CWEnabled, 'a saved CW ENABLE = FALSE closes the gate at once');

      Settings.Cw.Enable := True;
      ApplySavedCWEnable;
      CheckTrue(CWEnabled, 'a saved CW ENABLE = TRUE opens it at once');

      ToggleCW(False);
      CheckFalse(CWEnabled, 'Alt-K turns the session''s CW off');
      CheckTrue(Settings.Cw.Enable, 'and does not write the setting');
   finally
      ReleaseTestMainForm;
      RestoreKeyers(saved, spyCAT, spyWK, spyCPU);
      CWEnabled := savedEnabled;
      Settings.Cw.Enable := savedSetting;
      Settings.Ptt.Enable := savedPtt;
      Radio1.CWSpeedSync := savedSync;
      CodeSpeed := savedCode;
      DisplayedCodeSpeed := savedDisplayed;
      ActiveMode := savedMode;
   end;
end;

(* ISSUE 487, OPTION 2: CodeSpeed is a SESSION value. A CHANGE of the saved
  CODE SPEED is pushed into it (ApplySavedCodeSpeed, through SetSpeed, so
  every keyer hears it), and a speed change of the session's own is not
  written back. *)
procedure TCWKeyerTests.Test_ASavedCodeSpeedReachesTheSessionAndAKeyDoesNotSave;
var
   saved: TSavedKeyers;
   spyCAT, spyWK, spyCPU: TSpyKeyer;
   savedSetting: TCwCodeSpeed;
   savedPtt, savedSync: boolean;
   savedCode, savedDisplayed: integer;
begin
   BeginTest('a saved CODE SPEED reaches the session; a speed key does not save (issue 487)');
   savedSetting := Settings.Cw.CodeSpeed;
   savedPtt := Settings.Ptt.Enable;
   savedSync := Radio1.CWSpeedSync;
   savedCode := CodeSpeed;
   savedDisplayed := DisplayedCodeSpeed;
   saved := InstallSpies(spyCAT, spyWK, spyCPU);
   try
      EnsureTestMainForm;
      Settings.Ptt.Enable := False;
      Radio1.CWSpeedSync := False;
      CodeSpeed := 22;

      Settings.Cw.CodeSpeed := 31;
      SpyLog := '';
      ApplySavedCodeSpeed;
      CheckEquals(31, CodeSpeed, 'a saved CODE SPEED is the session''s speed at once');
      CheckEquals('CPU.SetSpeed(31);WK.SetSpeed(31);', SpyLog,
                  'and every keyer is told, through SetSpeed');

      (* THE SPEED KEYS, CW SPEED SYNC and a CW control code all land in
        SetSpeed or CodeSpeed; none may reach the setting. *)
      SetSpeed(40);
      CheckEquals(40, CodeSpeed, 'the session speed moves');
      CheckEquals(31, Settings.Cw.CodeSpeed, 'and the saved CODE SPEED does not');
   finally
      ReleaseTestMainForm;
      RestoreKeyers(saved, spyCAT, spyWK, spyCPU);
      Settings.Cw.CodeSpeed := savedSetting;
      Settings.Ptt.Enable := savedPtt;
      Radio1.CWSpeedSync := savedSync;
      CodeSpeed := savedCode;
      DisplayedCodeSpeed := savedDisplayed;
   end;
end;

(* THE CW METHOD CELL'S LINE RULE IS DriveCWLine'S RULE: one pure function,
  LogRadio.CWKeyingLine. RTS wins when both lines are CW (the original tested
  DTR and let RTS overwrite it). *)
procedure TCWKeyerTests.Test_CWKeyingLineIsOneRule;
begin
   BeginTest('Test_CWKeyingLineIsOneRule');
   CheckTrue(CWKeyingLine(RtsDtr_CW, RtsDtr_PTT) = cklDTR, 'DTR only: DTR');
   CheckTrue(CWKeyingLine(RtsDtr_Nothing, RtsDtr_CW) = cklRTS, 'RTS only: RTS');
   CheckTrue(CWKeyingLine(RtsDtr_CW, RtsDtr_CW) = cklRTS, 'both CW: RTS wins');
   CheckTrue(CWKeyingLine(RtsDtr_PTT, RtsDtr_ON) = cklNone, 'neither: none');
   CheckTrue(CWKeyingLine(RtsDtr_Nothing, RtsDtr_Nothing) = cklNone, 'both Nothing: none');
end;

(* EACH ADAPTER NAMES ITSELF for the main window's CW method cell; the view
  never branches on keyer type. The WinKeyer's name is what it said it was. *)
procedure TCWKeyerTests.Test_EachKeyerNamesItsMethod;
var
   savedFamily, savedVersion: integer;
   savedPort: string;
   base: TCWKeyer;
begin
   BeginTest('Test_EachKeyerNamesItsMethod');
   KeyerState.GetIdentity(savedFamily, savedVersion);
   base := TCWKeyer.Create;
   try
      CheckTrue(base.CanKeyNow, 'the base can key -- only the CPU keyer says otherwise');
      CheckEquals('CAT', KeyerCAT.MethodLabel, 'CW-by-CAT');
      CheckTrue(KeyerCAT.CanKeyNow, 'CAT is never dimmed');

      KeyerState.SetIdentity(0, 0);
      CheckEquals('WK', KeyerWinKey.MethodLabel, 'a WinKeyer that has not identified itself');
      KeyerState.SetIdentity(3, 31);
      CheckEquals('WK3 v31', KeyerWinKey.MethodLabel, 'a WK3, version 31');
      CheckTrue(KeyerWinKey.CanKeyNow, 'a WinKeyer that answers is not dimmed');
      wkNoteAnswering(False);
      CheckFalse(KeyerWinKey.CanKeyNow, 'one that said nothing about its CW is');
      CheckEquals('WK3 v31', KeyerWinKey.MethodLabel, 'and keeps its name');
      wkNoteAnswering(True);
      CheckTrue(KeyerWinKey.CanKeyNow, 'until it answers again');
      savedPort := WinKeySettings.wksWinKey2PortName;
      WinKeySettings.wksWinKey2PortName := PORT_YCCC_BOX;
      CheckEquals('YCCC', KeyerWinKey.MethodLabel, 'the one in a YCCC box is called the YCCC keyer');
      WinKeySettings.wksWinKey2PortName := savedPort;
   finally
      KeyerState.SetIdentity(savedFamily, savedVersion);
      base.Free;
   end;
end;

(* THE CPU KEYER NAMES THE LINE THAT CARRIES CW on the ACTIVE radio, or
  SCWMethodNone (dimmed) when it can key nothing: no port, a port configured
  but not open, or no line set to CW. *)
procedure TCWKeyerTests.Test_CPUKeyerMethodNamesItsLine;
var
   savedName: string;
   savedPort: PortType;
   savedSerial: TSerialPort;
   savedDTR, savedRTS: tr4w_RTSDTRType;
   port: TSerialPort;
   savedKeyer: TWinKeySettings;
begin
   BeginTest('Test_CPUKeyerMethodNamesItsLine');
   savedKeyer := WinKeySettings;
   WinKeySettings.wksWinKey2Enable := False;
   CheckTrue(ActiveRadioPtr = @Radio1, 'precondition: radio 1 is active');
   savedName   := Radio1.tKeyerPortName;
   savedPort   := Radio1.tKeyerPort;
   savedSerial := Radio1.tKeyerSerialPort;
   savedDTR    := Radio1.tr4w_keyer_DTR_state;
   savedRTS    := Radio1.tr4w_keyer_rts_state;
   port := TSerialPort.Create('COM5');
   try
      CheckEquals(SCWMethodNone, CPUKeyerMethodLabel(nil), 'no radio');

      Radio1.tKeyerPortName       := '';
      Radio1.tKeyerPort           := NoPort;
      Radio1.tKeyerSerialPort     := nil;
      Radio1.tr4w_keyer_DTR_state := RtsDtr_CW;
      Radio1.tr4w_keyer_rts_state := RtsDtr_PTT;
      CheckEquals(SCWMethodNone, KeyerCPU.MethodLabel, 'no keyer port configured');
      CheckFalse(KeyerCPU.CanKeyNow, 'no keyer port: dimmed');

      (* The WinKeyer unplugged: CW comes here, with nothing to key. *)
      WinKeySettings.wksWinKey2Enable := True;
      WinKeySettings.wksKeysRadio1 := True;
      CheckEquals('WK', KeyerCPU.MethodLabel, 'a WinKeyer set up and not connected is named');
      CheckFalse(KeyerCPU.CanKeyNow, 'and dimmed');
      WinKeySettings.wksKeysRadio1 := False;
      CheckEquals(SCWMethodNone, KeyerCPU.MethodLabel, 'set up for the other radio only');
      WinKeySettings.wksWinKey2Enable := False;

      Radio1.tKeyerPortName := 'COM5';
      Radio1.tKeyerPort     := PortValueFromDeviceName('COM5');
      CheckEquals('DTR', KeyerCPU.MethodLabel, 'configured but not open: the line, dimmed');
      CheckFalse(KeyerCPU.CanKeyNow, 'configured but not open: dimmed');

      Radio1.tr4w_keyer_DTR_state := RtsDtr_PTT;
      Radio1.tr4w_keyer_rts_state := RtsDtr_CW;
      CheckEquals('RTS', KeyerCPU.MethodLabel, 'RTS = CW, port not open: RTS, dimmed');
      CheckFalse(KeyerCPU.CanKeyNow, 'RTS = CW, port not open: dimmed');
      Radio1.tr4w_keyer_DTR_state := RtsDtr_CW;
      Radio1.tr4w_keyer_rts_state := RtsDtr_PTT;

      Radio1.tKeyerSerialPort := port;
      CheckEquals('DTR', KeyerCPU.MethodLabel, 'the K4 on COM5: DTR = CW, RTS = PTT');
      CheckTrue(KeyerCPU.CanKeyNow, 'DTR keys: not dimmed');

      Radio1.tr4w_keyer_DTR_state := RtsDtr_PTT;
      Radio1.tr4w_keyer_rts_state := RtsDtr_CW;
      CheckEquals('RTS', KeyerCPU.MethodLabel, 'RTS = CW');

      Radio1.tr4w_keyer_DTR_state := RtsDtr_CW;
      CheckEquals('RTS', KeyerCPU.MethodLabel, 'both CW: RTS, as DriveCWLine keys');

      Radio1.tr4w_keyer_DTR_state := RtsDtr_PTT;
      Radio1.tr4w_keyer_rts_state := RtsDtr_Nothing;
      CheckEquals(SCWMethodNone, KeyerCPU.MethodLabel, 'an open port with no line set to CW');
      CheckFalse(KeyerCPU.CanKeyNow, 'no line set to CW: dimmed');
   finally
      WinKeySettings              := savedKeyer;
      Radio1.tKeyerPortName       := savedName;
      Radio1.tKeyerPort           := savedPort;
      Radio1.tKeyerSerialPort     := savedSerial;
      Radio1.tr4w_keyer_DTR_state := savedDTR;
      Radio1.tr4w_keyer_rts_state := savedRTS;
      port.Free;
   end;
end;

(* A WINKEYER THAT CANNOT OPEN SAYS WHY (review H5).  wkOpen returned False
  with nothing said, and the thread that ran it discarded even that.  No
  keyer is needed for the two failures that happen before a byte is sent: no
  serial port configured, and a port that does not exist.  What the thread
  then does with the reason (one log Error, one notice) is bench work. *)
procedure TCWKeyerTests.Test_AWinKeyerThatCannotOpenSaysWhy;
var
   savedEnable: boolean;
   savedPort: PortType;
   savedName: string;
   reason: string;
begin
   BeginTest('Test_AWinKeyerThatCannotOpenSaysWhy');
   savedEnable := WinKeySettings.wksWinKey2Enable;
   savedPort := WinKeySettings.wksWinKey2Port;
   savedName := WinKeySettings.wksWinKey2PortName;
   try
      WinKeySettings.wksWinKey2Enable := True;

      WinKeySettings.wksWinKey2Port := NoPort;
      WinKeySettings.wksWinKey2PortName := '';
      CheckFalse(wkOpen(reason), 'no port: the open fails');
      CheckTrue(Pos('needs a serial port', reason) > 0,
                'no port: the reason says so; got: ' + reason);

      WinKeySettings.wksWinKey2PortName := 'COM250';
      CheckFalse(wkOpen(reason), 'a port that does not exist: the open fails');
      CheckTrue(Pos('COM250', reason) > 0,
                'a port that does not exist: the reason names it; got: ' + reason);
      CheckFalse(wkActive, 'a failed open leaves the keyer inactive');
   finally
      (* The open creates the port object before it fails; nothing else
        will free it here. *)
      FreeAndNil(WinKeyPort);
      WinKeySettings.wksWinKey2Enable := savedEnable;
      WinKeySettings.wksWinKey2Port := savedPort;
      WinKeySettings.wksWinKey2PortName := savedName;
   end;
end;

(* ENTER ON A PHONE S&P CALL WITH THE DVK OFF SENDS NOTHING, AS IN D7 (review
  M10).  D7's Send_DE: `if DVKEnable and MessageEnable and not BeSilent then
  SendFunctionKeyMessage(F1, SearchAndPounceOpMode)`.  Issue 66 dropped the
  DVK gate, so every phone Enter ran SendFunctionKeyMessage, which clears the
  SO2R pending-switch flags (SwitchNext, Switch) and InactiveRigCallingCQ
  before it even looks at the memory.  Pinned through those flags: they are
  what the operator loses. *)
procedure TCWKeyerTests.Test_PhoneEnterWithTheDVKOffSendsNothing;
var
   savedMode: ModeType;
   savedDvk, savedMsg, savedSilent: boolean;
   savedSwitchNext, savedSwitch, savedInactiveCQ: boolean;
begin
   BeginTest('Test_PhoneEnterWithTheDVKOffSendsNothing');
   savedMode := ActiveMode;
   savedDvk := Settings.Dvk.Enable;
   savedMsg := Settings.Message.Enable;
   savedSilent := BeSilent;
   savedSwitchNext := SwitchNext;
   savedSwitch := Switch;
   savedInactiveCQ := InactiveRigCallingCQ;
   try
      ActiveMode := Phone;
      Settings.Dvk.Enable := False;
      Settings.Message.Enable := True;
      BeSilent := False;
      SwitchNext := True;
      Switch := True;
      InactiveRigCallingCQ := True;

      CheckTrue(Send_DE, 'Send_DE answers True on phone');
      CheckTrue(SwitchNext, 'a pending SO2R switch survives Enter with the DVK off');
      CheckTrue(Switch, 'the switch flag survives Enter with the DVK off');
      CheckTrue(InactiveRigCallingCQ, 'the inactive-rig CQ survives Enter with the DVK off');
   finally
      ActiveMode := savedMode;
      Settings.Dvk.Enable := savedDvk;
      Settings.Message.Enable := savedMsg;
      BeSilent := savedSilent;
      SwitchNext := savedSwitchNext;
      Switch := savedSwitch;
      InactiveRigCallingCQ := savedInactiveCQ;
   end;
end;

(* ISSUE 66: with the DVK off, a command held by the phone S&P F1 runs on Enter, and
  the SO2R flags are left alone. A radio memory needs a radio; CWENABLETOGGLE is a
  command that shows it ran, because on phone it turns the DVK setting over. *)
procedure TCWKeyerTests.Test_66_PhoneEnterWithTheDVKOffRunsARadioCommand;
var
   savedMode: ModeType;
   savedF1: AnsiString;
   savedDvk, savedMsg, savedSilent: boolean;
   savedSwitchNext, savedSwitch, savedInactiveCQ: boolean;
begin
   BeginTest('Test_66_PhoneEnterWithTheDVKOffRunsARadioCommand');
   savedMode := ActiveMode;
   savedF1 := GetEXMemoryString(Phone, F1);
   savedDvk := Settings.Dvk.Enable;
   savedMsg := Settings.Message.Enable;
   savedSilent := BeSilent;
   savedSwitchNext := SwitchNext;
   savedSwitch := Switch;
   savedInactiveCQ := InactiveRigCallingCQ;
   try
      ActiveMode := Phone;
      Settings.Dvk.Enable := False;
      Settings.Message.Enable := True;
      BeSilent := False;
      SwitchNext := True;
      Switch := True;
      InactiveRigCallingCQ := True;

      SetEXMemoryString(Phone, F1, 'MYCALL.WAV');
      CheckTrue(Send_DE, 'Enter with a recording');
      CheckFalse(Settings.Dvk.Enable, 'runs nothing');

      SetEXMemoryString(Phone, F1, '{CWENABLETOGGLE}');
      CheckTrue(Send_DE, 'Enter with a command');
      CheckTrue(Settings.Dvk.Enable, 'the command ran');
      CheckTrue(SwitchNext, 'a pending SO2R switch survives');
      CheckTrue(Switch, 'and so does the switch flag');
      CheckTrue(InactiveRigCallingCQ, 'and the CQ on the other radio');

      Settings.Dvk.Enable := False;
      Settings.Message.Enable := False;
      CheckTrue(Send_DE, 'Enter with messages off');
      CheckFalse(Settings.Dvk.Enable, 'runs nothing');
   finally
      ActiveMode := savedMode;
      SetEXMemoryString(Phone, F1, savedF1);
      Settings.Dvk.Enable := savedDvk;
      Settings.Message.Enable := savedMsg;
      BeSilent := savedSilent;
      SwitchNext := savedSwitchNext;
      Switch := savedSwitch;
      InactiveRigCallingCQ := savedInactiveCQ;
   end;
end;

procedure TCWKeyerTests.Test_66_PhoneF1IsEditedAndF2IsNot;
begin
   BeginTest('Test_66_PhoneF1IsEditedAndF2IsNot');
   CheckFalse(ExchangeKeyIsSetElsewhere(F1, Phone), 'phone F1 is a message');
   CheckFalse(ExchangeKeyIsSetElsewhere(F1, FM), 'and in FM');
   CheckTrue(ExchangeKeyIsSetElsewhere(F1, CW), 'CW F1 is MY CALL');
   CheckTrue(ExchangeKeyIsSetElsewhere(F1, Digital), 'and so is Digital F1');
   CheckTrue(ExchangeKeyIsSetElsewhere(F2, Phone), 'F2 is the S&P exchange');
   CheckFalse(ExchangeKeyIsSetElsewhere(F3, CW), 'F3 is a message');
end;

end.
