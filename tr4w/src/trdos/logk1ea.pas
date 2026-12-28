{
 Copyright Larry Tyree, N6TR, 2011,2012,2013,2014,2015.

 This file is part of TR4W    (TRDOS)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.

 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General
     Public License along with TR4W.  If not, see
 <http: www.gnu.org/licenses/>.
 }
unit LogK1EA;
{$I ..\tr4w.inc}

{$F+}
{$IMPORTEDDATA OFF}
interface

uses
  uConfigValues,   // Config -- migrated settings
  {Dos, Crt, SlowTree,} Tree,
  uWinKey,
  (* TSerialPort -- the keyer keys on one. In the INTERFACE clause because
    K1EAKeyer.SerialPortObject is declared there. *)
  uSerialPort,
  (* TPortKind -- tGetPortType asks the KIND, not the ordinal.  Moved up from
    the implementation clause; FPC rejects a unit named in both. *)
  uPortAddress,
  TF, uWarningBox,
  VC,
  BeepUnit,
{$IFDEF WINDOWS}
  MMSystem,     // the CW element clock -- see tCWSleep
  (* WHAT IS LEFT OF Windows, and all of it is gated at the call site:
       timeBeginPeriod / timeSetEvent   the CW element clock -- there is no
                                        counterpart, and the {$ELSE} says so
       WaitForSingleObject              on the event that clock signals
       AttachThreadInput x1             per-thread input queues, a Win32
                                        concept with nothing to map to (the
                                        CW thread's went with issue #132)
     Messages declared nothing. *)
  Windows,
{$ENDIF}
  (* SysUtils ENDS THE CLAUSE, UNCONDITIONALLY, and both of those matter.

    UNCONDITIONALLY, because the var block below initialises four port
    handles to feInvalidHandle -- an INTERFACE declaration, which cannot see
    the implementation clause. It used to be named only in a {$ELSE} arm,
    which is why swapping INVALID_HANDLE_VALUE for feInvalidHandle compiled
    for Linux and broke the Windows build.

    ENDING THE CLAUSE, because the alternative is a conditional holding the
    terminating semicolon -- and then the {$ELSE} arm has to name SOME unit,
    every candidate is already listed above, and FPC answers "Duplicate
    identifier". Two attempts at that failed here before this shape.

    This unit calls SysUtils.Format explicitly anyway, because TF exports a
    C-style Format of its own, so the ordering carries no hidden meaning. *)
  SysUtils;
//procedure TimerInterrupt(uTimerID, uMessage: UINT; dwUser, dw1, dw2: DWORD) stdcall;
const

  ElementLengthConstant                 = 1200;
  CWBufferSize                          = 1024 * 2 - 1;
  CommandBufferSize                     = 256; { Buffer size for data sent to serial ports }

  { Parallel port bit assignments:  (Bits are shown 0 to 7.  0 = LSB)

    Pin     Port    Bit    Description
    ---     ----    ---    -----------
     1     Base+2    0     Input/Output - Output to emitters of transistors.
     2     Base+0    0     Output - Band bit 0 or DVK Clear
     3     Base+0    1     Output - DVK #1
     4     Base+0    2     Output - DVK #2
     5     Base+0    3     Output - DVK #3 or WX0B SO2R Stereo/Mono KK1L: 6.71
     6     Base+0    4     Output - DVK #4
     7     Base+0    5     Output - Band bit 1 or DVK #5 KK1L: 6.71
     8     Base+0    6     Output - Band bit 2 or DVK #6 KK1L: 6.71
     9     Base+0    7     Output - Band bit 3 or WX0B SO2R Stereo/Mono KK1L: 6.71
    10
    11
    12     Base+1    5     Input - Dit paddle
    13     Base+1    4     Input - Dah paddle
    14     Base+2    1     Input/Output - Used for paddle pullup or relay.
    15     Base+1    3     Input - Foot switch input.
    16     Base+2    2     Input/Output - Output PTT
    17     Base+2    3     Input/Output - Output CW

    18-25                  Grounds

    None   Base+2    5     W9XT card record bit (set to 1, pulse memory, then
                           clear this bit to stop recording).

    BIT Patterns for Band bits:

    BAND   9   8   7   2      Value written to I/O port
    ----  --- --- --- ---     -------------------------
    160   lo  lo  lo  hi      $01   $00 is written if not one of these bands.
     80   lo  lo  hi  lo      $20
     40   lo  lo  hi  hi      $21
     30   lo  hi  lo  lo      $40
     20   lo  hi  lo  hi      $41
     17   lo  hi  hi  lo      $60
     15   lo  hi  hi  hi      $61
     12   hi  lo  lo  lo      $80
     10   hi  lo  lo  hi      $81
      6   hi  lo  hi  lo      $A0
      2   hi  lo  hi  hi      $A1
    222   hi  hi  lo  lo      $C0
    432   hi  hi  lo  hi      $C1
    902   hi  hi  hi  lo      $E0
    1296  hi  hi  hi  hi      $E1

  And if anyone is ever wondering about the Mem [$40:$17] bits

         1 = Right Shift
         2 = Left Shift
         4 = Control Key
         8 = Alt key pressed
        10 = Scroll Lock Active
        20 = Num lock on
        40 = Caps lock on
        80 = Insert mode on

  }

type

  FootSwitchModeType = (
    FootSwitchDisabled,
    CWGrant,
    FootSwitchF1,
    FootSwitchLastCQFreq,
    FootSwitchNextBandMap,
    FootSwitchNextDisplayedBandMap, {KK1L: 6.64}
    FootSwitchNextMultBandMap, {KK1L: 6.68}
    FootSwitchNextMultDisplayedBandMap, {KK1L: 6.68}
    FootSwitchUpdateBandMapBlinkingCall,
    FootSwitchDupecheck,
    Normal,
    QSONormal,
    QSOQuick,
    FootSwitchControlEnter,
    StartSending,
    SwapRadio
    );

  BeepType = (Beepsingle, BeepCongrats, ThreeHarmonics, PromptBeep, Warning, WakeUp, Congrats);

  CWElementRecord = record
    length: integer;
    Key: boolean;
  end;

  (* THE ELEMENT RING. Indexed 0..CWBufferSize, but appended to and walked
    modulo CWBufferSize (IncrementBufferEnd, CWThreadProc; the wrap is pinned
    by uTestCPUKeyerRing), so nothing reads or writes the last slot. Step
    with NextRingSlot / PreviousRingSlot, never by hand: FlushCWBuffer once
    wrapped -1 to CWBufferSize, and from End = 0 the CW thread then keyed the
    stale ring from slot 1 round to 0 instead of stopping (FIXED in P6,
    NY4I 2026-10-17). *)
  CWBufferType = array[0..CWBufferSize] of CWElementRecord;

  K1EAKeyer = object
    NumberInterruptConstant: integer;

//    CurtisModeA: boolean;
    (* NO CodeSpeed FIELD (2026-12-15). The keyer kept its own copy of the
      speed, set only by SetSpeed, so a speed the radio reported (CW SPEED
      SYNC writes Tree.CodeSpeed from the poll thread and calls no SetSpeed)
      keyed one message late. The keyer now reads Tree.CodeSpeed itself --
      see CWRunElementLength. *)

    KeyerInitialized: boolean;

    //wli      SerialPortConfigured: array[Serial1..Serial9] of boolean;
    (* THE KEYER'S OWN SERIAL PORTS, as objects.

      This was an array of raw THandles opened by Tree.InitializeSerialPort,
      and for years it was ALSO where the radios' CAT ports and the rotators'
      ports lived -- which is what made LOGNET's header claim serial had been
      "consolidated" into this unit. Both of those have their own TSerialPort
      now, so this array holds what its name always implied: the ports the CPU
      keyer keys on.

      KEYED BY DEVICE NAME since 2026-12-03 (issue 423).  It was
      array[TSerialPortRange], indexed by the PortType ordinal, and a port on
      /dev/ttyUSB0 has none -- the index was NoPort, outside the range.  Created
      on first use by KeyerPortTable; the table owns every port in it.  Ask
      KeyerPortTable, never this field directly. *)
    SerialPortObject: TSerialPortTable;

    //    SerialPortOutputBuffer: array[Serial1..Serial9] of CharacterBuffer;
    //    SerialPortInputBuffer: array[Serial1..Serial9] of CharacterBuffer;

    //ua4wli    SerialPortDefaultDelay: array[Serial1..Serial9] of integer;
    //ua4wli    SerialPortDelay: array[Serial1..Serial9] of integer;

    //    SlowInterrupts: boolean;

    //    UseIRQs: boolean;

    //    procedure AddSerialPortCharacter(port: PortType; Character: Char);
//    procedure AddSerialPortString(port: PortType; data: Str80);

    procedure AddCharacterToCWBuffer(Character: Char);
    procedure AddStringToCWBuffer(Msg: Str160; Tone: integer);
    (* One element of the ring, by index -- read-only, for the unit tests
      (uTestCPUKeyerRing) and anything else that must look without keying. *)
    function BufferedElement(Index: integer): CWElementRecord;
    function BufferEmpty: boolean;
//    procedure CheckPTT;
    //    procedure CheckSerialPortReceiveData(SerialPort: PortType);
    //    procedure CheckSerialPortSendData(SerialPort: PortType);
    procedure ClearSerialPortInputBuffer(port: PortType);

    function CWStillBeingSent: boolean;
    procedure Dah;
    procedure Dat;
    function DeleteLastCharacter: boolean;
    procedure Dit;

    procedure FlushCWBuffer;
    procedure IncrementBufferEnd;
    procedure InitializeKeyer;

//    procedure PTTForceOn;
//    procedure PTTUnForce;
    (* SetSpeed IS GONE with the CodeSpeed field (2026-12-15): there is no
      copy to set. TCWKeyerCPU.SetSpeed is the base class's no-op. *)

    (* SetUpSerialPort IS GONE (2026-09-07) -- it had no live caller. Its three
      references, two in LOGNET and one in LOGPACK, are all commented out and
      have been for years, so this opened nothing; it was simply one of the
      last two callers of Tree.InitializeSerialPort keeping that routine
      alive. *)
    procedure UnInitializeKeyer;
  private
    (* THE RING IS THE KEYER'S OWN, AND IT IS NOT ON THE HEAP (pointer audit
      P6, defect D4). It was a unit global CWBuffer: ^CWBufferType, New()'d
      lazily by Dit, Dah, Dat and AddStringToCWBuffer and never disposed --
      and the space, '^', control-character and unmapped-character arms of
      AddCharacterToCWBuffer wrote through it WITHOUT that check, so a first
      autosend character of ' ' wrote to address 0. A field cannot be nil
      and has nothing to leak. Zeroed with the rest of the typed constant
      CPUKeyer, which names only the fields it sets.

      PRIVATE, so only this unit writes it -- SendCWBufferStart, the plain
      procedure the CW thread calls, reads CPUKeyer.CWBuffer. Everything
      else reads it through BufferedElement. *)
    CWBuffer: CWBufferType;
  end;

  (* THE CONST SECTION HERE IS DELETED, not left empty: `const` with no
    members is a syntax error at the NEXT keyword.

    It held FootSwitchModeTypeStringArray and nothing else, and that table is
    GONE -- 2026-09-14, for the same reason as CallWindowPositionTypeSA in
    logwind. FOOT SWITCH MODE is withdrawn (uCFG.RETIRED_COMMANDS), so the
    table spelled its values for a parser that no longer asks. The ENUM stays:
    FootSwitchModeType is still what the foot switch does. *)
var

{$IF CWDEBUG}
  cwDebugArray                          : array[0..1000] of integer;
{$IFEND}

  //   ii:integer;

//  tHighCWPerformance                    : boolean ;
//  TimerResolutionIsSet                  : boolean ;

  (* feInvalidHandle, NOT INVALID_HANDLE_VALUE -- same value, but only one of
    the two names exists off Windows, and these four INITIALISERS were what
    stopped this unit compiling for Linux. That in turn blocked MainUnit, so
    the compiler could not be asked what MainUnit itself still needs. *)
  (* TLPTBaseAddress, NOT THandle -- see the type's note in VC.pas. These are
    I/O port addresses, and the handle typing resolved to two DIFFERENT widths
    depending on whether a unit named LCLType. LPT_NO_PORT keeps the exact bit
    pattern feInvalidHandle had on Win32, so no comparison changes value. *)

  (* tUseControlPort is gone (2026-09-12) --
    Settings.Hardware.UseControlPort. *)

  TR4W_BeepThread                       : TThreadID;
  (* NO INITIALISER, AND THE OLD ONE WAS WRONG. It was feInvalidHandle -- -1,
    a FILE-handle sentinel on a THREAD -- so the "is it running" guard in
    MainUnit was true before any thread existed. BeginThread returns ZERO on
    failure; a global is already zero. See TF.ThreadStarted. *)
  tPaddleFootSwitchThread               : TThreadID;

  tExitFromPaddleFootSwitchThread       : boolean;
  tPTTOnCounter                         : Cardinal;
  PaddlePTTOn                           : boolean;
  TR4W_BeepThreadID                     : TThreadID;
  tPaddleThreadID                       : TThreadID;
  (* tFlashQDThreadID was declared here and NEVER READ -- the only surviving
    mention in the tree is a comment in logwind explaining what its guard
    USED to do. Deleted 2026-09-14 rather than widened. *)

  (* THESE ARE WIN32 HANDLES AND Cardinal TRUNCATES THEM AT 64 BITS.

    All three are assigned from CreateEvent (uProgramMain.pas:2271-2273),
    which returns a pointer-sized THandle. Measured with FPC 3.2.2:

                        Win64   Win32
        System.THandle      8       4
        TThreadID           8       4
        Cardinal            4       4

    So on i386 this was correct by coincidence -- Cardinal and THandle are the
    same width there -- and on x86_64-win64 every event handle loses its top
    32 bits. It is silent: the handle is simply invalid, so every wait on it
    fails and CW/paddle/DVP timing stops, with no exception and no message.

    THE 64-BIT TASK LIST HAD "pointer truncation: DONE, 0 sites" WHEN THIS WAS
    WRITTEN, and it was measured honestly -- that scan looked for casts of the
    shape Pointer(Integer(x)). A HANDLE STORED IN A 32-BIT VARIABLE has no
    cast to find. It surfaced only because one of the three is passed where a
    pointer-sized argument is required (logdvp.pas:769), so the compiler had
    to object; the other two would have failed at run time on the bench.

    System.THandle rather than Windows.THandle: the Windows unit is
    {$IFDEF WINDOWS}-gated in this unit's uses clause, and System.THandle is
    the OS handle type on every platform. Do NOT write a bare THandle here --
    LCLType redeclares that name, which is the trap recorded in the agent
    memory `thandle-means-two-types`. *)
  tCW_Event                             : System.THandle;
  tCWPaddle_Event                       : System.THandle;
  tDVP_Event                            : System.THandle;

  tDVPTimerEventID                      : Cardinal;
  tExitFromDVPThread                    : boolean;
  //   tNetEvent                       : Cardinal;

  ActiveDVKPort                         : PortType; //���� ������
  ActiveFootSwitchPort                  : PortType {= NoPort};
//  ActiveKeyerPort                       : PortType {= NoPort};
//  tActiveKeyerHandle                    : HWND = INVALID_HANDLE_VALUE;

  ActivePaddlePort                      : PortType {= NoPort};
  ActiveRadio                           : RadioType = RadioOne;

  InactiveRadio                         : RadioType = RadioTwo; {KK1L: 6.73}
  ActiveStereoPort                      : PortType {= NoPort}; {KK1L: 6.71}

  (* BeepEnable is gone (2026-09-12) -- Settings.Operating.BeepEnable. *)
  BeepFreq                              : integer = 1200;

//  CountsSinceLastCW                     : LONGINT = 0;
  CPUKeyer                              : K1EAKeyer =
    (
//    CurtisModeA: False;
    KeyerInitialized: False;
    (* Created on first use -- see KeyerPortTable. *)
    SerialPortObject: nil
    );

  DVKDelay                              : integer;
  DVKPortAddress                        : Word;
  DVPOn                                 : boolean;
  DVKClearAllBits                       : Byte = $80;
  DVKClearMessageBits                   : Byte = $81;
  (* ElementLength IS GONE (2026-12-15) -- CWRunElementLength answers it from
    Tree.CodeSpeed each element. *)

  EnableSixDVKMessages                  : boolean = True;

  FootSwitchDebug                       : boolean;
  FootSwitchMode                        : FootSwitchModeType {= FootSwitchDisabled};
  tFootSwitchPressed                    : boolean;

  MonitorTone                           : integer = 700;


  PaddleActive                          : boolean;
  PaddleBug                             : boolean;
  PaddleBugDahBeingSent                 : boolean;
  PaddlePTTOffTimerCount                : integer;
  PaddlePTTOffTimer                     : integer;
  tPaddleElementLength                  : Cardinal;

  PortBeingUsed                         : PortType {= NoPort};
  // Default TRUE (NY4I, 2026-08-09).  This selects the PTT INTERFACE -- key by
  // CAT command, or key by the hardware line above -- and defaulting it FALSE
  // meant the CAT path silently did nothing: tPTTVIACAT logs one DEBUG line
  // and returns False, and every caller in the program ignored that result.
  // The switch is kept because the choice is real (CI-V bus contention during
  // transmit, amplifier sequencing off Config.PTTTurnOnDelay, radios with no CAT
  // transmit command at all) -- only the default changes, so a station that
  // wants the hardware line still turns it off.
  //
  // NOTE this moves the default ONLY.  TR4W writes every CommandsArray key
  // back to tr4w.ini, so an existing station already has an explicit
  // 'PTT VIA COMMANDS=' line and the file still wins.  This changes fresh
  // installs.
  tr4w_PTTStartTime                     : QWord;   // GetTickCount64
  { QWord: MainUnit already wrote GetTickCount64 into this, which a DWORD
    silently truncated. Every writer uses the 64-bit clock now. }
  tElapsedTimeFromLastQSO               : QWord;

//  tPTTStatus                            : PTTStatusType = PTT_OFF;
  {
    tr4w_lpt1_address                     : word = $378;
    tr4w_lpt2_address                     : word = $278;
    tr4w_lpt3_address                     : word = $3BC;
  }


  Radio1SerialInvert                    : boolean;
  Radio2SerialInvert                    : boolean;
//  RadioDebugWrite                       : file;

  RealTimeCWMessagePlaying              : boolean;
  RealTimeCWMessageRecording            : boolean;
  REalTimeCWMessageActive               : integer; { 0 through 9 }
  RealTimeCWMessageAddress              : integer; { 0 through 1024 }

  RelayControlPort                      : PortType {= NoPort};
  RememberCodeSpeed                     : integer;
  RITEnable                             : boolean = True;

  (* ShiftKeyEnable is gone (2026-09-12) --
    Settings.Operating.ShiftKeyEnable. *)
  StereoPinState                        : boolean;

  TalkDebugWrite                        : file;
  TuningWithDits                        : boolean;
  //  Trace                                 : boolean;
  Tuning                                : boolean;


  ActiveBeep                            : BeepType;
  CWMessageToNetwork                    : string[CWMessageToNetworkLength];

procedure DoABeep(TypeOfBeep: BeepType);

procedure DVKEnableWrite;
procedure DVKDisableWrite;
function DVKMessagePlaying: boolean;
procedure SetDVKDelay(Delay: integer);
procedure StartDVK(MemorySwitch: integer);

(* THE RING'S TWO STEPS, in one place so its modulus is written once. The
  ring runs modulo CWBufferSize (see CWBufferType): NextRingSlot(CWBufferSize
  - 1) is 0 and PreviousRingSlot(0) is CWBufferSize - 1. A hand-written wrap
  to CWBufferSize was FlushCWBuffer's defect; uTestCPUKeyerRing pins both. *)
function NextRingSlot(Index: integer): integer;
function PreviousRingSlot(Index: integer): integer;

procedure SendCWBufferStart;

(* THE CPU KEYER'S SPEED IS Tree.CodeSpeed, AND THE KEYER KEEPS NO COPY OF IT
  (2026-12-15).

  It kept one -- CPUKeyer.CodeSpeed and a unit ElementLength, set only by
  K1EAKeyer.SetSpeed -- and CW SPEED SYNC writes CodeSpeed from the poll
  thread without calling SetSpeed. The copy caught up only when the CW thread
  ended (its SetSpeed(DisplayedCodeSpeed)), so every send after a radio speed
  change keyed at the speed before it: measured 35 wpm on the first F1 with
  the radio at 26, 26 on the first after the radio went to 60.

  CWRunElementLength is the dit unit in ms for the next element: 1200 / the
  run's speed. The run's speed is CodeSpeed, read on each call, plus the
  Ctrl-F / Ctrl-S bumps the message carries (SendCWBufferStart). A bump lasts
  until the run ends or CodeSpeed changes, whichever is first -- what the
  copy did, since SetSpeed overwrote it and the run's end reset it.
  CWRunStarts forgets the bumps; CWThreadProc calls it once per run.

  THREADS: written by the CW thread only (and the unit tests). CodeSpeed is a
  plain aligned integer written by the main thread or the poll thread; it is
  read ONCE per call into a local, so a change lands between elements, never
  inside one. *)
procedure CWRunStarts;
function CWRunElementLength: integer;

(* WEIGHT, READ LIVE FROM Settings.Cw.Weight -- there is no copy to go stale.
  aLength is the element in tenths of a dit, aDitMillis one dit. 1.0 leaves
  both alone; above it the key-down grows and the gap shrinks by the same. *)
function CWKeyDownMillis(aLength, aDitMillis: integer): integer;
function CWKeyUpMillis(aLength, aDitMillis: integer): integer;

(* THE TRACE LINE FOR ONE CW THREAD RUN (issue #438), pure so a test can read
  it. aKeyDowns is the key-down elements the run asked for; whether a line
  actually moved is aPortText's business (no port object, closed, no CW
  line). aFirstDownTick/aLastUpTick are GetTickCount64 readings; a last
  key-up that is missing or earlier than the first key-down gives no span. *)
function CWTraceRunText(const aRadioName, aPortText, aLinesText: string;
                        aKeyDowns: integer;
                        aFirstDownTick, aLastUpTick: QWord): string;

function CWThreadProc(aParameter: Pointer): DWORD; stdcall;
function tDoABeep(aParameter: Pointer): DWORD; stdcall;
procedure AutoCQTick;
(* ONE DIT, DAH OR SPACE, timed from aLineStart -- HPTicks read just before the
  line was switched. macOS waits for aLineStart plus the element, so neither
  the time the port took nor a late wake-up is added to it (issue 497). Every
  other platform calls tCWSleep, unchanged. *)
procedure CWElementSleep(aMillis: Cardinal; myEvent: System.THandle; const aLineStart: Int64);
procedure tCWSleep(millsec: Cardinal; myEvent: System.THandle);   (* myEvent is a HANDLE -- see the note on tCW_Event *)
{$IFDEF WINDOWS}
(* THE EVENT tCWSleep WAITS ON, for tCW_Event: auto-reset, and a Win32 handle
  because the multimedia timer signals it. Made here, beside the wait, so the
  program's start and the keyer's tests make the same one. *)
function CreateCWElementEvent: System.THandle;
{$ENDIF}
function tPaddleFootSwitchThreadProc(aParameter: Pointer): DWORD; stdcall;

procedure tSetPaddleElementLength;
function DisplayByte(b: Byte): string;
procedure tFootSwitchProcedure;
(* The KIND of a keyer port -- RadioObject.KeyerPortKind -- not its ordinal:
  a keyer on /dev/ttyUSB0 has no ordinal and is serial all the same. *)
function tGetPortType(const aKind: TPortKind): PortInterface;
(* THE CPU KEYER'S PORT TABLE, created on first use.  Main thread only. *)
function KeyerPortTable: TSerialPortTable;
(* CLOSE ONE KEYER PORT: free it and clear EVERY radio's reference to it.

  aHeld is the object the radio holds (tKeyerSerialPort); when it is nil the
  port is found by aName.  By the HELD object first, because a teardown can run
  after the radio's configured name has already changed.

  BOTH RADIOS ARE CLEARED, not only the caller: both may nominate one keyer
  port, and the other radio's reference would otherwise point at a freed
  object.  That other radio loses its keying line until its ports are next
  opened -- which is what closing a shared port always meant; the difference
  is that it is now nil instead of dangling. *)
procedure ReleaseKeyerPort(const aHeld: TSerialPort; const aName: string);
//procedure testF(uTimerID, uMessage: UINT; dwUser, dw1, dw2: DWORD) stdcall;
(* MAIN THREAD ONLY (issue #132): it swaps radios, sets the op mode and may
  send a CQ.  The keying threads request a job that runs it. *)
procedure BackToInactiveRadioAfterQSO;
(* tSetPriorityClass IS DELETED (2026-09-08). Its ENTIRE BODY was commented
  out -- Windows.SetPriorityClass behind an `if tHighCWPerformance` that was
  also commented -- and it had NO CALLER: both call sites are commented out
  as well. A no-op whose only live content was a DWORD parameter. *)

procedure TurnOnActivePort;

(* ONE CPU KEYER MESSAGE, ONE RADIO (issue 546). All three are MAIN THREAD.

  A message in the ring is keyed by the CW thread on LogRadio.CPUKeyerRadio.
  A message for the OTHER radio may not join it: EndCPUKeyerRun ends the one
  being sent and WAITS for the CW thread to be gone, so its key line and its
  PTT are down before the next radio's go up. *)

(* END THE MESSAGE BEING SENT AND WAIT FOR THE CW THREAD, at most
  CW_RUN_END_WAIT_MS -- in practice what is left of one element. True when no
  CW thread runs, with the held radio's key and PTT lines down; False on a
  timeout (reported at Error), and then nothing more may be keyed: the caller
  refuses. The ended message starts no auto-CQ and swaps no radio.

  Called for a message on the other radio, by Reset Radio Ports, a profile
  change, the program's end, and before the keyer ports are freed. Nothing to
  do, and True, when no message is being sent. *)
function EndCPUKeyerRun(const aWhy: string): boolean;

(* THE HELD RADIO'S PTT, WHEN IT IS NOT THE ACTIVE RADIO. Beside PTTOff in
  LogCW.FlushCWBufferAndClearPTT, which drops the active radio's. *)
procedure ReleaseCPUKeyerPTT;

(* THE NEXT MESSAGE GOES TO THIS SLOT'S RADIO (1 or 2). Only with no CW thread
  running. When it is another radio than the last one, the last one's lines
  are put down first. *)
procedure HoldCPUKeyerRadio(const aSlot: integer);
(* MAIN THREAD ONLY (issue #132): it arms an LCL TTimer.  A keying thread
  requests its own uMainThreadWork job, which runs this. *)
procedure tStartAutoCQ;

(* IS AUTO CALL TERMINATE DUE -- the call has gone out in auto-send and the
  exchange has not.  A QUESTION ONLY, safe on any thread; it was
  tStartAutoCallTerminate, which also ran ReturnInCQOpMode on the asking
  thread (issue #132).  The action is the main thread's: the CW thread
  requests mtCWAutoCallTerminate, the WinKeyer's job asks this itself. *)
function AutoCallTerminateIsDue: boolean;

(* TRUE WHILE THE CW THREAD'S AUTO CALL TERMINATE IS WAITING FOR THE MAIN
  THREAD -- the CW thread keeps PTT up until it is answered.  Gives up, and
  says so in the log, only if the job has not even STARTED within
  CW_AUTO_CALL_TERMINATE_WAIT_MS; a running one is always waited for. *)
function CWAutoCallTerminatePending: boolean;

var
  (* THE CW THREAD IS TO STOP: set by EndCPUKeyerRun, read by CWThreadProc on
    every step, cleared by HoldCPUKeyerRadio with no thread running. The ring
    alone cannot say it -- FlushCWBuffer's write of CWBufferStart can be lost
    under the thread's own step -- and a thread waiting for auto-send text or
    for the main thread would not look at the ring's end. *)
  CWRunSuperseded                       : boolean;

  (* ONE "THE CPU KEYER CANNOT KEY THIS RADIO" WARN PER RADIO (index 1, 2),
    set by uCWKeyerCPU.WarnIfCPUKeyerCannotKey and cleared by InitializeKeyer,
    so a re-applied profile or Reset Radio Ports reports again. Main thread
    only, both sides. *)
  CPUKeyerCannotKeyReported             : array[1..2] of boolean;

  DoingPaddle                           : boolean;
  tDoingFootSwitchEnable                : boolean;

  CWBufferStart                         : integer;
  CWBufferEnd                           : integer;
  tWaitForNextChar                      : boolean;
//  tAllowIncrementCWBufferStart          : boolean = True;
implementation

uses
   uSettingsModel,     // Settings -- the settings that have left CFGCA
   uAppTimers,   (* StartAppTimer / StopAppTimer -- LCL TTimers, not SetTimer *)
   uMainThreadWork, (* mtCWAutoCallTerminate / mtCWMessageEnded -- issue #132 *)
  (* FIRST IN THE CLAUSE, deliberately. Every other unit here then takes
    precedence over it, so adding SysUtils to a unit this old cannot quietly
    re-point an existing unqualified call at a different routine. What this
    unit wants from it -- Format, Exception, FreeAndNil -- is written
    SysUtils.Format explicitly, because TF also exports a Format and it is a
    C-style one taking PChars.

    NOT LISTED HERE ANY MORE. It moved to the INTERFACE clause (see the note
    there -- the port-handle var block needs it), and FPC rejects a unit
    named in both: "Duplicate identifier SYSUTILS". The precedence intent
    above survives unchanged, because an implementation clause is searched
    BEFORE the interface one, so every unit listed here still takes
    precedence over SysUtils. *)
  uMainForm,   { QueueStartSendingKey -- the call field is a control }
  uProcessCommand,
  uTelnet,
  LOGSUBS2,
  uRadioRegistry,
  uRadioPolling,
  uPortHolder,   (* PortHolderDescription -- who in TR4W holds a port (issue 434) *)
  LogCW,
  MainUnit, uAppLogger,
  LogWind,
  LogStuff,
  LOGSUBS1,
  LogRadio,
  uHPTimer,        (* HPTicks -- the CW TIMING LOG's clock *)
  uCWTimingLog,    (* TCWTimingRun and its CSV / summary builders *)
  uKeyerState,     (* NoteKeyingMayHaveChanged *)
  uLogTime,        (* LogUtcNow -- the CW TIMING LOG file's name *)
  uAppPaths,       (* LogFilePath -- the CSV goes beside tr4w.log *)
  uFileText,       (* WriteAllTextUTF8 -- the CSV itself *)
  Classes;   // MainThreadID -- Delphi puts it in System, FPC in Classes

const
  ParallelOutputPullupOffset            = 5;
  ParallelOutputAddressOffset           = 2;
  ParallelInputAddressOffset            = 1;

type
  SendStatusType = (NothingBeingSent, DitBeingSent, DahBeingSent);

  (* CWBufferType moved to the interface and CWBufferPtr is gone, with the
    heap ring they described -- see K1EAKeyer.CWBuffer. *)

var

  CWElementLength                       : integer;

  (* THE CW THREAD RUN'S SPEED -- see CWRunElementLength. CWRunProgramSpeed
    is the CodeSpeed the run last took; CWRunSpeed is that plus the run's
    bumps. 0 means "take CodeSpeed now". CW thread only. *)
  CWRunProgramSpeed                     : integer;
  CWRunSpeed                            : integer;

  (* THE CW THREAD RUN'S TRACE SUMMARY (issue #438). At TRACE the log showed
    every CAT byte and nothing of DTR/RTS keying, so "the keyer was open but
    the radio never keyed" could not be told from "nothing was sent".

    ONE LINE PER CW THREAD RUN, NOT ONE PER ELEMENT: SetDTR/SetRTS sit
    between TurnOnActivePort and tCWSleep, so a log call per element would be
    on the element's own timing path. What the thread does per element is a
    boolean test and, only while CWTraceRun, an increment and a tick read.
    The line is built after PTTOff, when nothing is being timed.

    Written by the CW thread: CWThreadProc, and SendCWBufferStart, whose only
    caller is CWThreadProc. CWTraceRun is decided once, at the start of the
    run. *)
  CWTraceRun                            : boolean;
  CWTraceKeyDowns                       : integer;
  CWTraceFirstDownTick                  : QWord;
  CWTraceLastUpTick                     : QWord;

  (* THE CW TIMING LOG (setting CW TIMING LOG, Settings.Cw.TimingLog; see
    uCWTimingLog for what it measures and what it cannot). Decided ONCE per
    run, like CWTraceRun, so the element path tests one boolean; while it is
    True each element reads HPTicks three times -- before the line call, after
    it, after the sleep -- and stores into CWTimingRecorder's preallocated
    arrays once the sleep has returned. The recorder is created on the first
    run that wants it and kept (freed at finalization): never allocated on the
    element path. CW thread only. *)
  CWTimingRun                           : boolean;
  CWTimingRecorder                      : TCWTimingRun = nil;
  CWTimingAnnounced                     : boolean = False;   (* see StartCWTimingRun *)

  CWLPT1Image                           : Byte = $08;
  CWLPT2Image                           : Byte = $08;
  CWLPT3Image                           : Byte = $08;

  DahMemory                             : boolean;
  DitMemory                             : boolean;
  DelayCount                            : LONGINT; { Used for Wait procedure }
  DoingDVK                              : boolean;

  DVKTimeOut                            : integer;

  FootSwitchState                       : boolean;
  FootSwitchCount                       : integer = 5;

  FrameEscapeFound                      : boolean;

  LPT1Image                             : Byte;
  LPT2Image                             : Byte;
  LPT3Image                             : Byte;

  LastFootSwitchStatus                  : boolean;

  ModemCharacterSentDelayCount          : integer;
  ModemDelayCount                       : integer;
  ModemReceiveMessage                   : Str80;
  ModemPortAddress                      : Word;
//  ModemTestAddress                      : Word;

//  NumberInterruptsConstant              : integer;
//  NumberInterrupts                      : integer;
  PTTDelayCount                         : integer; { When non zero, indicates that
  PTT turn on delay is in progress }

//  PTTAsserted                           : boolean; { Indicates that the PTT signal is asserted.  Comes on Config.PTTTurnOnDelay before CW starts.  }

  PTTFootSwitch                         : boolean; { Indicates that the footswitch wants the PTT
  to be on. }

//  PTTForcedOn                           : boolean = False; { Indicates that someone wants the PTT to stay  on until they turn it off. }

 //    Regs:                 Registers;
  RememberRIT                           : boolean;

  SendStatus                            : SendStatusType;
  SendingADah                           : boolean;
  SerialPort                            : PortType;

function DisplayByte(b: Byte): string;

const
  HexChars                              : array[0..$F] of Char = '0123456789ABCDEF';
begin
  Result := HexChars[b shr 4] + HexChars[b and $F];
end;

procedure DisplayWord(w: Word);

const
  HexChars                              : array[0..$F] of Char = '0123456789ABCDEF';
begin
  Write(HexChars[Hi(w) shr 4],
    HexChars[Hi(w) and $F],
    HexChars[Lo(w) shr 4],
    HexChars[Lo(w) and $F]);
end;


procedure StartDVK(MemorySwitch: integer);

var
  Image                                 : Byte;

begin
  if not DVPOn then Exit;

  case MemorySwitch of
    0:
      begin
        {           IF (Radio1BandOutputPort <> ActiveDVKPort) AND
                      (Radio2BandOutputPort <> ActiveDVKPort) THEN
                         }Image := $1 { Abort message }
        {              ELSE
                          Exit;
                  }
      end;

    1: Image := $2; { Memory one   }
    2: Image := $4; { Memory two   }
    3: Image := $8; { Memory three }
    4: Image := $10; { Memory four  }
    {5: IF EnableSixDVKMessages THEN Image := $20 ELSE Exit; {KK1L: 6.71}{KK1L: 6.72 added IF}{KK1L: 6.73}
    {6: IF EnableSixDVKMessages THEN Image := $40 ELSE Exit; {KK1L: 6.71}{KK1L: 6.72 added IF}{KK1L: 6.73}
    5: Image := $20; { Memory five  } {KK1L: 6.73}
    6: Image := $40; { Memory six   } {KK1L: 6.73}
  else Exit;
  end;

  {WLI}
  {    CASE ActiveDVKPort OF

          Parallel1: BEGIN
                     LPT1Image := (LPT1Image AND DVKClearMessageBits) OR Image;  //KK1L: 6.71 Was $E1 KK1L: 6.72 ClearBits
                     Port [LPT1BaseAddress] := LPT1Image;
                     END;

          Parallel2: BEGIN
                     LPT2Image := (LPT2Image AND DVKClearMessageBits) OR Image;  //KK1L: 6.71 Was $E1  KK1L: 6.72 ClearBits
                     Port [LPT2BaseAddress] := LPT2Image;
                     END;

          Parallel3: BEGIN
                     LPT3Image := (LPT3Image AND DVKClearMessageBits) OR Image;  //KK1L: 6.71 Was $E1  //KK1L: 6.72 ClearBits
                     Port [LPT3BaseAddress] := LPT3Image;
                     END;

          ELSE       Exit;
          END;}

  DVKTimeOut := 40;
end;

(* DRIVE THE LINE THE OPERATOR NOMINATED FOR CW.

  aKeyDown is what the KEY is doing; whether that asserts or releases the line
  is the radio's own invert flag's business (RadioKeyingIsInverted), for a
  keying interface wired the other way up.

  The old code said this by arithmetic on a Win32 escape CODE -- CLRDTR is 6
  and SETDTR is 5, so `dec` turned a release into an assert, and `inc` in the
  other routine turned an assert into a release. It worked and it explained
  nothing; `aKeyDown xor inverted` is the same truth table with the meaning
  left in.

  THE FLAG IS THE KEYED RADIO'S (issue 546). One global, SerialInvert, held the
  flag of whichever radio was set up last, so a line could be driven with the
  other radio's.

  WHICH LINE is LogRadio.CWKeyingLine -- the one rule, also what the main
  window's CW method cell names (RTS wins if both are CW). The line choice
  and the write are LogRadio.DriveCWLineLevel (issue #446, so a test can see
  them); the inversion stays here.

  SERIAL ONLY.  The parallel arm went with the LPT ports (NY4I, 2026-09-13); a
  station keying through a box rather than a radio line uses the YCCC or
  WinKeyer path, neither of which comes through here. *)
function RadioKeyingIsInverted(const aRadio: RadioPtr): boolean;
begin
  if aRadio = @Radio2 then
     begin
     Result := Radio2SerialInvert;
     end
  else
     begin
     Result := Radio1SerialInvert;
     end;
end;

(* THE KEY GOES UP ON THE LINE, THE PORT AND THE SENSE IT WENT DOWN WITH
  (issue 547): LogRadio keeps them from the key-down. *)
procedure DriveCWLine(const aRadio: RadioPtr; const aKeyDown: boolean);
begin
  if aKeyDown then
     begin
     KeyCWLine(aRadio, RadioKeyingIsInverted(aRadio));
     end
  else
     begin
     ReleaseCWLine(aRadio, RadioKeyingIsInverted(aRadio));
     end;
end;

(* THE RADIO THE CW THREAD KEYS. The active one only when no message has ever
  been started through TCWKeyerCPU.SendString. *)
function CWRunRadio: RadioPtr;
begin
  Result := CPUKeyerRadio;
  if Result = nil then
     begin
     Result := ActiveRadioPtr;
     end;
end;

(* KEY UP, EVERYWHERE THE CPU KEYER MAY HAVE KEYED: the active radio, as
  always, and the radio the last message was on when that is another one. *)
procedure TurnOffActivePort;
begin
   DriveCWLine(ActiveRadioPtr, False);
   if (CPUKeyerRadio <> nil) and (CPUKeyerRadio <> ActiveRadioPtr) then
      begin
      DriveCWLine(CPUKeyerRadio, False);
      end;
end;

procedure DVKEnableWrite;

{ This procedure will turn on the fifth bit of the third LPT port which
  will set the DVK up to be written into. }

begin
  //{wli}
  {    CASE ActiveDVKPort OF

          Parallel1:
              BEGIN
              CWLPT1Image := CWLPT1Image OR  $20;
              Port [LPT1BaseAddress + ParallelOutputAddressOffset] := CWLPT1Image;
              END;

          Parallel2:
              BEGIN
              CWLPT2Image := CWLPT2Image OR  $20;
              Port [LPT2BaseAddress + ParallelOutputAddressOffset] := CWLPT2Image;
              END;

          Parallel3:
              BEGIN
              CWLPT3Image := CWLPT3Image OR  $20;
              Port [LPT3BaseAddress + ParallelOutputAddressOffset] := CWLPT3Image;
              END;

          END;
     }
end;

procedure DVKDisableWrite;

{ This procedure will stop the recording process on the DVK. }

begin
  {    CASE ActiveDVKPort OF

          Parallel1:
              BEGIN
              CWLPT1Image := CWLPT1Image AND $DF;
              Port [LPT1BaseAddress + ParallelOutputAddressOffset] := CWLPT1Image;
              END;

          Parallel2:
              BEGIN
              CWLPT2Image := CWLPT2Image AND $DF;
              Port [LPT2BaseAddress + ParallelOutputAddressOffset] := CWLPT2Image;
              END;

          Parallel3:
              BEGIN
              CWLPT3Image := CWLPT3Image AND $DF;
              Port [LPT3BaseAddress + ParallelOutputAddressOffset] := CWLPT3Image;
              END;

          END;
     }
end;

(* THE PADDLE'S KEY-DOWN, on the active radio. A message is keyed on its own
  radio instead -- CWRunRadio, in SendCWBufferStart. *)
procedure TurnOnActivePort;
begin
  { PTT will always be on if Settings.Ptt.Enable. }
  DriveCWLine(ActiveRadioPtr, True);
end;

procedure ReleaseCPUKeyerPTT;
begin
  if (CPUKeyerRadio = nil) or (CPUKeyerRadio = ActiveRadioPtr) then
     begin
     Exit;
     end;
  if ThreadStarted(CWThreadID) or (CPUKeyerRadio^.tPTTStatus = PTT_ON) then
     begin
     PTTOffFor(CPUKeyerRadio);
     end
  else
     begin
     (* Not believed to be transmitting -- the radio's own report writes that
       status too -- so only the line, which is harmless when it is low. *)
     DrivePTTLine(CPUKeyerRadio, False);
     end;
end;

procedure HoldCPUKeyerRadio(const aSlot: integer);
var
  radio                                 : RadioPtr;
begin
  if aSlot = 2 then
     begin
     radio := @Radio2;
     end
  else
     begin
     radio := @Radio1;
     end;
  if (CPUKeyerRadio <> nil) and (CPUKeyerRadio <> radio) then
     begin
     DriveCWLine(CPUKeyerRadio, False);
     DrivePTTLine(CPUKeyerRadio, False);
     end;
  CPUKeyerRadio := radio;
  CWRunSuperseded := False;
end;

const
  (* A dah at 5 WPM is 720 ms, and the wait is for what is left of one element. *)
  CW_RUN_END_WAIT_MS = 2000;

function EndCPUKeyerRun(const aWhy: string): boolean;
var
  started                               : QWord;
begin
  Result := True;
  if not ThreadStarted(CWThreadID) then
     begin
     Exit;
     end;

  logger.Info('[Keyer] CPU keyer: the message on %s is ended -- %s',
              [string(CWRunRadio^.RadioName), aWhy]);
  (* First the flag, then the ring: the thread may keep nothing alive on
    auto-send or on the main thread's answer, which cannot come while the main
    thread stands here. *)
  CWRunSuperseded := True;
  tAutoSendMode := False;
  CPUKeyer.FlushCWBuffer;            (* the key line goes down now *)

  started := GetTickCount64;
  while ThreadStarted(CWThreadID) and
        (GetTickCount64 - started < CW_RUN_END_WAIT_MS) do
     begin
     Sleep(1);
     end;
  Result := not ThreadStarted(CWThreadID);
  if not Result then
     begin
     logger.Error('[Keyer] CPU keyer: the CW thread did not end within %d ms; ' +
                  'nothing is keyed until it does', [CW_RUN_END_WAIT_MS]);
     end;

  (* AGAIN, after the thread: it puts both down itself as it ends, and this
    holds when it did not end. *)
  TurnOffActivePort;
  if CWRunRadio <> ActiveRadioPtr then
     begin
     ReleaseCPUKeyerPTT;
     end
  else
     begin
     PTTOff;
     end;
end;

(* THE SO2R RELAY WAS AN LPT CONTROL LINE AND IS GONE, 2026-09-13.

  It drove one bit of the relay-control parallel port to point the headphones
  and the keyed line at radio one or two.  A YCCC box does the same job over
  OTRSP with YCCCSetActiveRadio, which LogCW already calls beside where this
  used to be -- so the capability stays and only the transport went.

  SWAP RADIO RELAY SENSE went with it: it inverted which way this bit meant,
  a question the box answers for itself. *)

{
procedure K1EAKeyer.PTTForceOn;

begin
//  PTTForcedOn := True;
  TurnOffActivePort;
  //   Frm.PTT . Color := clnavy;
end;
}
{
procedure K1EAKeyer.PTTUnForce;

begin
//  PTTForcedOn := False;
  //   Frm.PTT . Color := clbtnface;
end;
}

function NextRingSlot(Index: integer): integer;
begin
  Result := (Index + 1) mod CWBufferSize;
end;

function PreviousRingSlot(Index: integer): integer;
begin
  Result := (Index + CWBufferSize - 1) mod CWBufferSize;
end;

procedure K1EAKeyer.IncrementBufferEnd;

begin
  CWBufferEnd := NextRingSlot(CWBufferEnd);
//  tAllowIncrementCWBufferStart := True;
end;
{
procedure K1EAKeyer.CheckPTT;

begin
  if not PTTAsserted then
  begin
    PTTAsserted := True;
    if not PTTForcedOn then PTTDelayCount := Settings.Ptt.TurnOnDelay;
    TurnOffActivePort;
  end;
end;
}

procedure K1EAKeyer.Dit;

begin

  //   SpeakerBeep(Config.CWTone, 90);
  //   Sleep(30);

//  CheckPTT;

  CWBuffer[CWBufferEnd].length := 10;
  CWBuffer[CWBufferEnd].Key := True;
  IncrementBufferEnd;

  CWBuffer[CWBufferEnd].length := 10;
  CWBuffer[CWBufferEnd].Key := False;
  IncrementBufferEnd;

//  CheckPTT;

end;

procedure K1EAKeyer.Dat;

begin
{
  if not PTTAsserted then
  begin
    PTTAsserted := True;
    PTTDelayCount := Settings.Ptt.TurnOnDelay;
    TurnOffActivePort;
  end;
}
  CWBuffer[CWBufferEnd].length := 45;
  CWBuffer[CWBufferEnd].Key := True;

  IncrementBufferEnd;

  CWBuffer[CWBufferEnd].length := 10;
  CWBuffer[CWBufferEnd].Key := False;
  IncrementBufferEnd;
{
  if not PTTAsserted then
  begin
    PTTAsserted := True;
    PTTDelayCount := Settings.Ptt.TurnOnDelay;
    TurnOffActivePort;
  end;
}
end;

procedure K1EAKeyer.Dah;

begin

  //   SpeakerBeep(Config.CWTone, 270);
  //   Sleep(30);

{
  if not PTTAsserted then
  begin
    PTTAsserted := True;
    PTTDelayCount := Settings.Ptt.TurnOnDelay;
    TurnOffActivePort;
  end;
}

  CWBuffer[CWBufferEnd].length := Settings.Cw.DitDahRatio * 10;
  CWBuffer[CWBufferEnd].Key := True;

  IncrementBufferEnd;

  CWBuffer[CWBufferEnd].length := 10;
  CWBuffer[CWBufferEnd].Key := False;
  IncrementBufferEnd;
{
  if not PTTAsserted then
  begin
    PTTAsserted := True;
    PTTDelayCount := Settings.Ptt.TurnOnDelay;
    TurnOffActivePort;
  end;
}
end;

function K1EAKeyer.DeleteLastCharacter: boolean;

{ This routine will remove the last character off the keying buffer.  If
  it fouund a letter to remove, it will return TRUE. }

var
  BufferPointer                         : integer;

begin
  (* The walk starts at the last element written and steps BACK with
    PreviousRingSlot. It used to start at CWBufferEnd - 1 written by hand,
    which is -1 when End is 0: a value that can never equal Start, so with
    Start just before End the walk went round the whole STALE ring and could
    make an old gap the new End. FIXED in P6 (NY4I, 2026-10-17); identical
    for every End <> 0. *)
  if CWBufferEnd <> CWBufferStart then
     begin
     BufferPointer := PreviousRingSlot(CWBufferEnd);
     end
  else
     begin
     DeleteLastCharacter := False;
     Exit;
     end;

  while BufferPointer <> CWBufferStart do
     begin
     BufferPointer := PreviousRingSlot(BufferPointer);

     if (CWBuffer[BufferPointer].length = 20) and (CWBuffer[BufferPointer].Key = False) then
        begin
        CWBufferEnd := NextRingSlot(BufferPointer);
        DeleteLastCharacter := True;
        Exit;
        end;
     end;

  DeleteLastCharacter := False;
end;

procedure K1EAKeyer.ClearSerialPortInputBuffer(port: PortType);

begin
  //  SerialPortInputBuffer[Port].ClearBuffer;
end;

procedure K1EAKeyer.AddCharacterToCWBuffer(Character: Char);

begin
{
  if wkActive then
  begin
    wkAddCWMessageToInternalBuffer(UpCase(Character));
    exit;
  end;
}
  logger.debug('[CWThreadProc] AddCharacterToCWBuffer %s',[Character]);

  case UpCase(Character) of
    'A':
      begin
        Dit;
        Dah;
      end;
    'B':
      begin
        Dah;
        Dit;
        Dit;
        Dit;
      end;
    'C':
      begin
        Dah;
        Dit;
        Dah;
        Dit;
      end;
    'D':
      begin
        Dah;
        Dit;
        Dit;
      end;
    'E':
      begin
        Dit;
      end;
    'F':
      begin
        Dit;
        Dit;
        Dah;
        Dit;
      end;
    'G':
      begin
        Dah;
        Dah;
        Dit;
      end;
    'H':
      begin
        Dit;
        Dit;
        Dit;
        Dit;
      end;
    'I':
      begin
        Dit;
        Dit;
      end;
    'J':
      begin
        Dit;
        Dah;
        Dah;
        Dah;
      end;
    'K':
      begin
        Dah;
        Dit;
        Dah;
      end;
    'L':
      begin
        Dit;
        Dah;
        Dit;
        Dit;
      end;
    'M':
      begin
        Dah;
        Dah;
      end;
    'N':
      begin
        Dah;
        Dit;
      end;
    'O':
      begin
        Dah;
        Dah;
        Dah;
      end;
    'P':
      begin
        Dit;
        Dah;
        Dah;
        Dit;
      end;
    'Q':
      begin
        Dah;
        Dah;
        Dit;
        Dah;
      end;
    'R':
      begin
        Dit;
        Dah;
        Dit;
      end;
    'S':
      begin
        Dit;
        Dit;
        Dit;
      end;
    'T':
      begin
        Dah;
      end;
    'U':
      begin
        Dit;
        Dit;
        Dah;
      end;
    'V':
      begin
        Dit;
        Dit;
        Dit;
        Dah;
      end;
    'W':
      begin
        Dit;
        Dah;
        Dah;
      end;
    'X':
      begin
        Dah;
        Dit;
        Dit;
        Dah;
      end;
    'Y':
      begin
        Dah;
        Dit;
        Dah;
        Dah;
      end;
    'Z':
      begin
        Dah;
        Dah;
        Dit;
        Dit;
      end;
    '0':
      begin
        Dah;
        Dah;
        Dah;
        Dah;
        Dah;
      end;
    '1':
      begin
        Dit;
        Dah;
        Dah;
        Dah;
        Dah;
      end;
    '2':
      begin
        Dit;
        Dit;
        Dah;
        Dah;
        Dah;
      end;
    '3':
      begin
        Dit;
        Dit;
        Dit;
        Dah;
        Dah;
      end;
    '4':
      begin
        Dit;
        Dit;
        Dit;
        Dit;
        Dah;
      end;
    '5':
      begin
        Dit;
        Dit;
        Dit;
        Dit;
        Dit;
      end;
    '6':
      begin
        Dah;
        Dit;
        Dit;
        Dit;
        Dit;
      end;
    '7':
      begin
        Dah;
        Dah;
        Dit;
        Dit;
        Dit;
      end;
    '8':
      begin
        Dah;
        Dah;
        Dah;
        Dit;
        Dit;
      end;
    '9':
      begin
        Dah;
        Dah;
        Dah;
        Dah;
        Dit;
      end;
    '.':
      begin
        Dit;
        Dah;
        Dit;
        Dah;
        Dit;
        Dah;
      end;
    ',':
      begin
        Dah;
        Dah;
        Dit;
        Dit;
        Dah;
        Dah;
      end;
    '?':
      begin
        Dit;
        Dit;
        Dah;
        Dah;
        Dit;
        Dit;
      end;
    '/':
      begin
        Dah;
        Dit;
        Dit;
        Dah;
        Dit;
      end;
    '+':
      begin
        Dit;
        Dah;
        Dit;
        Dah;
        Dit;
      end;
    '<':
      begin
        Dit;
        Dit;
        Dit;
        Dah;
        Dit;
        Dah;
      end;
    '=':
      begin
        Dah;
        Dit;
        Dit;
        Dit;
        Dah;
      end;
    '!':
      begin
        Dit;
        Dit;
        Dit;
        Dah;
        Dit;
      end;

    '&':
      begin
        Exit;
        {
                Dit;
                Dah;
                Dit;
                Dit;
                Dit;
        }
      end;

    '-': Dat;

    CHR(197), CHR(229), //wli
      CHR(134), CHR(143):
      begin
        Dit;
        Dah;
        Dah;
        Dit;
        Dah;
      end; {KK1L: NOTE This is A-ring!!}
    CHR(196), CHR(228), //wli
      CHR(132), CHR(142):
      begin
        Dit;
        Dah;
        Dit;
        Dah;
      end; {KK1L: NOTE This is A-umlaut!}
    CHR(214), CHR(246), //wli
      CHR(148), CHR(153):
      begin
        Dah;
        Dah;
        Dah;
        Dit;
      end; {KK1L: NOTE This is O-umlaut!}

    ControlE:
      begin
//        CheckPTT;
        CWBuffer[CWBufferEnd].length := 22;
        CWBuffer[CWBufferEnd].Key := True;
        IncrementBufferEnd;
        CWBuffer[CWBufferEnd].length := 10;
        CWBuffer[CWBufferEnd].Key := False;
        IncrementBufferEnd;
      end;

    ControlDash:
      begin
//        CheckPTT;
        CWBuffer[CWBufferEnd].length := 26;
        CWBuffer[CWBufferEnd].Key := True;
        IncrementBufferEnd;
        CWBuffer[CWBufferEnd].length := 10;
        CWBuffer[CWBufferEnd].Key := False;
        IncrementBufferEnd;
      end;

    ControlK:
      begin
//        CheckPTT;
        CWBuffer[CWBufferEnd].length := 30;
        CWBuffer[CWBufferEnd].Key := True;
        IncrementBufferEnd;
        CWBuffer[CWBufferEnd].length := 10;
        CWBuffer[CWBufferEnd].Key := False;
        IncrementBufferEnd;
      end;

    ControlN:
      begin
//        CheckPTT;
        CWBuffer[CWBufferEnd].length := 34;
        CWBuffer[CWBufferEnd].Key := True;
        IncrementBufferEnd;
        CWBuffer[CWBufferEnd].length := 10;
        CWBuffer[CWBufferEnd].Key := False;
        IncrementBufferEnd;
      end;

    ControlO:
      begin
//        CheckPTT;
        CWBuffer[CWBufferEnd].length := 38;
        CWBuffer[CWBufferEnd].Key := True;
        IncrementBufferEnd;
        CWBuffer[CWBufferEnd].length := 10;
        CWBuffer[CWBufferEnd].Key := False;
        IncrementBufferEnd;
      end;

    ControlP:
      begin
//        CheckPTT;
        CWBuffer[CWBufferEnd].length := 6;
        CWBuffer[CWBufferEnd].Key := True;
        IncrementBufferEnd;
        CWBuffer[CWBufferEnd].length := 10;
        CWBuffer[CWBufferEnd].Key := False;
        IncrementBufferEnd;
      end;

    ControlQ:
      begin
//        CheckPTT;
        CWBuffer[CWBufferEnd].length := 8;
        CWBuffer[CWBufferEnd].Key := True;
        IncrementBufferEnd;
        CWBuffer[CWBufferEnd].length := 10;
        CWBuffer[CWBufferEnd].Key := False;
        IncrementBufferEnd;
      end;

    ControlBackSlash:
      begin
//        CheckPTT;
        CWBuffer[CWBufferEnd].length := 10;
        CWBuffer[CWBufferEnd].Key := True;
        IncrementBufferEnd;
        CWBuffer[CWBufferEnd].length := 10;
        CWBuffer[CWBufferEnd].Key := False;
        IncrementBufferEnd;
      end;

    ControlV:
      begin
        CWBuffer[CWBufferEnd].length := 12;
        CWBuffer[CWBufferEnd].Key := True;
        IncrementBufferEnd;
        CWBuffer[CWBufferEnd].length := 10;
        CWBuffer[CWBufferEnd].Key := False;
        IncrementBufferEnd;
      end;

    ControlL:
      begin
//        CheckPTT;
        CWBuffer[CWBufferEnd].length := 14;
        CWBuffer[CWBufferEnd].Key := True;
        IncrementBufferEnd;
        CWBuffer[CWBufferEnd].length := 10;
        CWBuffer[CWBufferEnd].Key := False;
        IncrementBufferEnd;
      end;

    ControlF: { Speed up command }
      begin
        CWBuffer[CWBufferEnd].length := 0;
        CWBuffer[CWBufferEnd].Key := True;
        IncrementBufferEnd;
      end;

    ControlS: { Slow down command }
      begin
        CWBuffer[CWBufferEnd].length := 0;
        CWBuffer[CWBufferEnd].Key := False;
        IncrementBufferEnd;
      end;

    ControlX: { Decrease Settings.Cw.Weight command }
      begin
        CWBuffer[CWBufferEnd].length := -1;
        CWBuffer[CWBufferEnd].Key := False;
        IncrementBufferEnd;
      end;

    ControlY: { Increase Settings.Cw.Weight command }
      begin
        CWBuffer[CWBufferEnd].length := -1;
        CWBuffer[CWBufferEnd].Key := True;
        IncrementBufferEnd;
      end;

    ' ':
      begin
      (* THE WORD SPACE (NY4I, 2026-12-17). A letter already ends with 30
        tenths unkeyed (its last element's 10 and the 20 added below), so
        this element is what a space adds on top: 40 makes the standard
        7-dit word space, 30 the 6-dit contest ("CT") spacing that CW CT
        SPACING asks for -- and that this arm keyed unconditionally until
        then. Read here, as the space is buffered. ONE element either way:
        DeleteLastCharacter looks for an unkeyed 20 to find a character
        boundary, so splitting this into 20s would make a space retract like
        a letter. *)
      if Settings.Cw.CtSpacing then
         begin
         CWBuffer[CWBufferEnd].length := 30;
         end
      else
         begin
         CWBuffer[CWBufferEnd].length := 40;
         end;
      CWBuffer[CWBufferEnd].Key := False;
      IncrementBufferEnd;
      end;

    '^':
      begin
//        CheckPTT;
        CWBuffer[CWBufferEnd].length := 15;
        CWBuffer[CWBufferEnd].Key := False;
        IncrementBufferEnd;
      end;

  end;

  if (Character > ' ') and
    (Character <> ' ') and
    (Character <> Settings.Cw.StartSendingNowKey) and
    (Character <> '^') then
     begin
     CWBuffer[CWBufferEnd].length := 20;
     CWBuffer[CWBufferEnd].Key := False;
     IncrementBufferEnd;
     end;
end;

procedure K1EAKeyer.AddStringToCWBuffer(Msg: Str160; Tone: integer);

var
  Character                             : integer;
  CommandState                          : boolean;

begin

  { Next two lines to fix bug where somtimes paddle speed gets ignored }

 //    form1.SendCW(tone,msg);
 //    exit;

//  PaddlePTTOffTimer := 0;
//  PaddleActive := False;


  MonitorTone := Tone;
{
  if ActiveKeyerPort <> PortBeingUsed then
  begin
    FlushCWBuffer;
    PortBeingUsed := ActiveKeyerPort;
  end;
}
  CommandState := False;

  if length(Msg) > 0 then
     begin
     for Character := 1 to length(Msg) do
        begin
        if CommandState then
           begin
           CWBuffer[CWBufferEnd].length := Ord('0') - Ord(Msg[Character]);
           IncrementBufferEnd;
           CommandState := False;
           Continue;
           end;

        case UpCase(Msg[Character]) of
          ControlLeftBracket: CommandState := True;

        else
          AddCharacterToCWBuffer(Char(UpCase(Msg[Character])));
        end;

        end;
     end;

end;

function K1EAKeyer.BufferedElement(Index: integer): CWElementRecord;
begin
  Result := CWBuffer[Index];
end;

function K1EAKeyer.BufferEmpty: boolean;

begin
  BufferEmpty := CWBufferStart = CWBufferEnd - 0 {������� -1};
end;

function K1EAKeyer.CWStillBeingSent: boolean;
begin
  Result := ThreadStarted(CWThreadID);
  // CWStillBeingSent := PTTAsserted;
end;

procedure K1EAKeyer.FlushCWBuffer;
begin
//  GetExitCodeThread(CWThreadHandle, lpExitCode);
//  Windows.TerminateThread(CATWTR^.tRadioInterfaceThreadHandle, lpExitCode);

  //  CWBufferStart := CWBufferEnd; ������ ������ ���-�� �� �������� ������ ���� � �����
{
  I := 0;
  if CWBufferEnd > 0
    then I := 1;
  CWBufferStart := CWBufferEnd - I;
}
//  ExitFromCWThread := True;
  (* With the CW thread running, Start goes ONE SLOT BEHIND End, so the
    thread's next step (NextRingSlot) lands on End and it stops. That wrap
    used to be written by hand -- dec, then -1 became CWBufferSize -- and it
    was off by one: the ring's modulus is CWBufferSize, so from End = 0 the
    thread stepped to 1, not 0, and keyed the STALE ring from slot 1 round to
    0 instead of stopping. Fixed in P6 (NY4I, 2026-10-17); identical for
    every End <> 0. *)
  CWBufferStart := CWBufferEnd;
  if ThreadStarted(CWThreadID) then
     begin
     CWBufferStart := PreviousRingSlot(CWBufferEnd);
     end;
  logger.debug('[CWThreadProc] CWBufferStart := CWBuferEnd');
  {$IF tDebugMode}
  AddStringToTelnetConsole('CWBufferStart := CWBufferEnd', tstReceived);
{$IFEND}
//  tAllowIncrementCWBufferStart := False;

//  CWBufferStart := 0;
//  CWBufferEnd := 0;
//if CWThreadID <> 0 then  tCWBufferCleared := True;

  if (MonitorTone <> 0) {and (BeepCount = 0)} then NoSound;

  PTTDelayCount := 0;
//  PTTAsserted := False;

  TurnOffActivePort;
  PortBeingUsed := NoPort;
  // The WinKeyer buffer is deliberately NOT cleared from here.  This is the CPU
  // (port) keyer, and commanding another keyer's hardware meant that
  // LogCW.FlushCWBuffer -- which broadcasts to EVERY keyer -- issued five
  // blocking WinKeyer writes on every function key even when CW was going by
  // CAT and the WinKeyer was sending nothing (task #22).  The clear now lives
  // with the device, in TCWKeyerWinKey.Flush, guarded by wkHasPendingOutput.
end;

procedure CWRunStarts;
begin
   CWRunProgramSpeed := 0;
   CWRunSpeed := 0;
end;

(* Take CodeSpeed when it has changed since the run last took it, dropping the
  run's bumps -- as K1EAKeyer.SetSpeed did when it was the only way in. *)
procedure CWRunFollowProgramSpeed;
var
   programSpeed: integer;
begin
   programSpeed := CodeSpeed;   (* ONE read -- see the interface note *)
   if (programSpeed > 0) and (programSpeed <> CWRunProgramSpeed) then
      begin
      CWRunProgramSpeed := programSpeed;
      CWRunSpeed := programSpeed;
      end;
   if CWRunSpeed <= 0 then
      begin
      (* CodeSpeed has never been a speed: no division by zero. *)
      CWRunSpeed := InitialCodeSpeed;
      end;
end;

function CWRunElementLength: integer;
begin
   CWRunFollowProgramSpeed;
   Result := round(ElementLengthConstant / CWRunSpeed);
end;

function CWKeyDownMillis(aLength, aDitMillis: integer): integer;
begin
   Result := round(Settings.Cw.Weight * (aLength * aDitMillis) / 10.0);
end;

function CWKeyUpMillis(aLength, aDitMillis: integer): integer;
begin
   Result := round(((aLength * aDitMillis) / 10.0) - ((Settings.Cw.Weight - 1.0) * 2 * aDitMillis));
end;

(* THE FARNSWORTH SPEED FOR THE CW TIMING LOG: the setting when Farnsworth is on,
  0 when it is off. *)
function CWTimingFarnsworthWpm: integer;
begin
   if Settings.Cw.FarnsworthEnable then
      begin
      Result := Settings.Cw.FarnsworthSpeed;
      end
   else
      begin
      Result := 0;
      end;
end;

procedure DoABeep(TypeOfBeep: BeepType);

begin
  if not Settings.Operating.BeepEnable then Exit;
  ActiveBeep := TypeOfBeep;
  logger.Info('Calling tCreateThread from DoABeep');
  TR4W_BeepThread := tCreateThread(tDoABeep, TR4W_BeepThreadID);
  logger.Info('Created Beep thread with threadid of %u',[PtrUInt(TR4W_BeepThreadID)] );
  (* Issue #997: asm SetThreadPriority -> Pascal call. The old `push eax` pushed
    a stale handle (clobbered by the preceding logger.Info), so this never
    applied; now set it on the real handle. BEHAVIOR CHANGE: beep thread now
    runs IDLE.

    ThreadSetPriority IS THE RTL'S, AND ON WINDOWS IT IS THE SAME CALL
    (2026-09-08). FPC's SysThreadSetPriority passes the handle straight to
    SetThreadPriority -- rtl/win/systhrd.inc:334 -- so this is byte-identical
    here, and it exists on every target instead of one.

    -15 IS THREAD_PRIORITY_IDLE. The RTL documents its range as {-15..+15,
    0=normal}, which is the Win32 scale unchanged, so the value is the constant
    rather than a translation of it. Off Windows the call may simply fail
    without privileges; a beep that runs at normal priority is the right
    outcome there, and it is not worth a gate. *)
  ThreadSetPriority(TR4W_BeepThread, -15);

end;

function DVKMessagePlaying: boolean;

begin
  DVKMessagePlaying := DVKDelay > 0;
end;

procedure SetDVKDelay(Delay: integer);

begin
  //  if CPUKeyer.SlowInterrupts then
  //    DVKDelay := round(Delay / 3.36)
  //  else
  DVKDelay := round(Delay / 1.68);

end;

(* OPEN THE KEYER PORT A RADIO NAMES, and leave its lines where the operator
  asked for them.

  ONE ROUTINE, TWO CALLERS. Radio1's and Radio2's arms of InitializeKeyer were
  the same forty lines written out twice, differing only in which radio record
  they read -- so a fix to one reached the other only if somebody noticed. The
  open and the idle line states: all of it, twice.

  THE PORT OBJECT IS SHARED, keyed by port, and that is deliberate here: both
  radios may nominate the same keyer port and it can only be opened once. (That
  is a keyer arrangement and not a rotator one -- two rotator controllers cannot
  share a line, and uRotatorControl says so.)

  THE SETTINGS ARE THE ONES Tree.InitializeSerialPort USED, exactly: 8 data
  bits, no parity, two stop bits only when the radio asks for 2 (0, the
  store's default, and 1 both mean one). BOTH LINES ARE OPENED LOW
  (OpenRaw(..., False, False), 2026-12-15); the old raise-then-release made
  a second pulse of its own -- see the note at the call. *)
procedure OpenKeyerPortFor(const aRadio: RadioPtr);
var
  port: TSerialPort;
  stopBits: Byte;
  baud: integer;
  portName: string;
  holder: string;
  openStartTicks: Int64;
  openMicroseconds: Int64;
begin
  (* NO KEYER PORT IS THE COMMON CASE (CAT, a WinKeyer, no CW at all), so it
    is not reported here. A station that sends CW through the CPU keyer with
    no port hears about it from uCWKeyerCPU.WarnIfCPUKeyerCannotKey. *)
  if (aRadio = nil) or (not (aRadio^.KeyerPortKind = pkSerial)) then
     begin
     Exit;
     end;

  portName := EffectiveDeviceName(aRadio^.tKeyerPortName, aRadio^.tKeyerPort);

  (* THE KEYER PORT IS A RADIO'S CAT PORT: key on the radio's own open port,
    never a second handle (issue #427 -- Windows refused the second open, so
    DTR keying did nothing while the radio was connected). It logs its own
    line. *)
  if LogRadio.AttachKeyerToCATPort(aRadio) then
     begin
     CPUKeyer.KeyerInitialized := True;
     Exit;
     end;

  port := KeyerPortTable.Find(portName);

  if (port = nil) or (not port.IsOpen) then
     begin
     (* THE YAESU STOP-BITS ERROR THAT STOOD HERE IS GONE (issue #435). It
       logged '***** Keyer stop bits not set to 0 for a Yaesu radio' at Error
       on every open of a Yaesu radio's keyer port with KEYER STOP BITS <> 0,
       and it named no problem: 0 and 1 have both meant ONE stop bit since D7
       (Tree.InitializeSerialPort: 2 gives TWOSTOPBITS, anything else
       ONESTOPBIT), exactly as the test below still does. A tester's log
       carried it 52 times beside the real cause -- an unopenable keyer port,
       which has its own [Keyer] line below. *)
     if port = nil then
        begin
        (* One rule, one place -- uPortAddress.  This was a copy of it, and
          the comment that used to sit here named the three other copies. *)
        port := KeyerPortTable.Acquire(portName);
        end;

     if aRadio^.RadioKeyerStopBits = 2 then
        begin
        stopBits := 2;
        end
     else
        begin
        stopBits := 1;
        end;

     (* THE CAT BAUD RATE, AS ALWAYS -- a DTR/RTS keying line carries no data,
       so the rate only has to be one the driver accepts. The rendered BAUD
       RATE key is never 0 (BaudRateValue), for a network radio too; this
       guard is for a record nothing has configured, which would otherwise
       fail to open. A serial radio's non-zero rate is untouched. *)
     baud := aRadio^.RadioBaudRate;
     if baud <= 0 then
        begin
        baud := 9600;
        end;

     try
        (* OPENED WITH BOTH LINES LOW, NOT RAISED THEN RELEASED (2026-12-15).
          This was OpenRaw(..., True, True) followed by SetDTR/SetRTS(False),
          which D7's InitializeSerialPort did. Here it made a SECOND pulse of
          our own: SerSetParams builds a fresh DCB with both controls DISABLE,
          which lowers the lines the driver raised at CreateFile. OpenRaw
          raised them AGAIN (two GetCommState/SetCommState round trips), flushed
          both buffers, and only after it returned were they lowered. With DTR
          on CW and RTS on PTT that was a short transmission each time the
          program started or the profile was applied (reported by NY4I).
          What remains is the driver's own raise at CreateFile, which no
          user-mode call can prevent; it ends at SerSetParams' SetCommState. *)
        openStartTicks := HPTicks;
        port.OpenRaw(baud, 8, stopBits, 0, False, False);
        openMicroseconds := HPTicksToMicroseconds(HPTicks - openStartTicks);
        logger.Info('[Keyer] %s keyer port %s opened with DTR and RTS low in %d us',
                    [aRadio^.RadioName, portName, openMicroseconds]);
     except
        on E: Exception do
           begin
           (* WHO HOLDS IT, IF THAT IS TR4W ITSELF (issue 434): an access-denied
             error looks the same whether the port belongs to another program or
             to this one's own CAT connection. Main thread only; this routine
             runs from the radio set-up, which is. *)
           holder := PortHolderDescription(portName);
           if holder <> '' then
              begin
              logger.Warn('[Keyer] %s keyer port %s is not available for keying: %s; %s is already open in TR4W as %s (%s)',
                          [aRadio^.RadioName, portName, E.Message, portName, holder,
                           KeyerLinesText(aRadio^.tr4w_keyer_DTR_state,
                                          aRadio^.tr4w_keyer_rts_state)]);
              end
           else
              begin
              logger.Warn('[Keyer] %s keyer port %s is not available for keying: %s (%s)',
                          [aRadio^.RadioName, portName, E.Message,
                           KeyerLinesText(aRadio^.tr4w_keyer_DTR_state,
                                          aRadio^.tr4w_keyer_rts_state)]);
              end;
           Exit;
           end;
     end;
     end;

  if not port.IsOpen then
     begin
     logger.Warn('[Keyer] %s keyer port %s did not open; CW and PTT on it will not key (%s)',
                 [aRadio^.RadioName, portName,
                  KeyerLinesText(aRadio^.tr4w_keyer_DTR_state,
                                 aRadio^.tr4w_keyer_rts_state)]);
     Exit;
     end;

  aRadio^.tKeyerSerialPort := port;
  (* SAID ON EVERY OPEN, including the second radio adopting a port the first
    already opened -- the line that was missing when a network K4 keyed
    nothing on COM6 (2026-11-26). *)
  logger.Info('[Keyer] %s keyer port %s open: %s',
              [aRadio^.RadioName, portName,
               KeyerLinesText(aRadio^.tr4w_keyer_DTR_state,
                              aRadio^.tr4w_keyer_rts_state)]);

  if aRadio^.tr4w_keyer_DTR_state = RtsDtr_ON then
     begin
     port.SetDTR(True);
     end;
  if aRadio^.tr4w_keyer_DTR_state = RtsDtr_OFF then
     begin
     port.SetDTR(False);
     end;
  if aRadio^.tr4w_keyer_rts_state = RtsDtr_ON then
     begin
     port.SetRTS(True);
     end;
  if aRadio^.tr4w_keyer_rts_state = RtsDtr_OFF then
     begin
     port.SetRTS(False);
     end;

  CPUKeyer.KeyerInitialized := True;
end;

procedure K1EAKeyer.InitializeKeyer;

begin

  DoingDVK := ActiveDVKPort <> NoPort;

  DoingPaddle := ActivePaddlePort <> NoPort;

//  PaddlePTTOffTimerCount := ElementLength * Config.PaddlePTTHoldCount;

//  if BeepCount = 0 then NoSound;

  TurnOffActivePort;

//  NumberInterrupts := 0;
  CWElementLength := 0;
  CWBufferStart := 0;
  CWBufferEnd := 0;
//  PTTAsserted := False;
  PTTDelayCount := 0;
//  TurnOffActivePort;

  (* A NEW CONFIGURATION, SO A NEW REPORT: uCWKeyerCPU warns once per radio
    per keyer initialisation when CW cannot reach a line. *)
  CPUKeyerCannotKeyReported[1] := False;
  CPUKeyerCannotKeyReported[2] := False;

  (* THE SAME FORTY LINES STOOD HERE FOR EACH RADIO. See OpenKeyerPortFor. *)
  OpenKeyerPortFor(@Radio1);
  OpenKeyerPortFor(@Radio2);

  (* The element length is no longer set here: the CW thread takes it from
    Tree.CodeSpeed (CWRunElementLength). This line read the keyer's own copy,
    35 until the first SetSpeed. *)

end;

procedure K1EAKeyer.UnInitializeKeyer;

begin
  (* The CW thread may be keying on a port that is freed below. *)
  EndCPUKeyerRun('the keyer ports are being closed');
  (* IT NEVER ACTUALLY CLOSED ANYTHING. The old body set the array slot to
    INVALID_HANDLE_VALUE and THEN called CloseHandle on the slot it had just
    overwritten -- so every serial keyer port TR4W opened stayed open for the
    life of the process, and the operator found out by not being able to
    reopen it. Two statements in the wrong order, invisible in review because
    both name the right thing. *)
  (* EVERY PORT IN THE TABLE.  The loop this replaces ran Serial1..Serial20
    over a 64-port array, so a keyer on COM21 or above was never closed. *)
  (* PTT may be up for a voice message, which is no run of the CPU keyer. *)
  ReleaseHeldLinesOn(Radio1.PTTHeldPort);
  ReleaseHeldLinesOn(Radio2.PTTHeldPort);
  if CPUKeyer.SerialPortObject <> nil then
     begin
     CPUKeyer.SerialPortObject.FreeAll;
     end;
  Radio1.tKeyerSerialPort := nil;
  Radio2.tKeyerSerialPort := nil;

//  DestroyDlPortio;

end;

procedure SendCWBufferStart;
var
   ElementLength: integer;   (* this element's dit unit, ms -- CWRunElementLength *)
   lineStart: Int64;         (* CWElementSleep's start; macOS only, else 0 *)
   timingBefore: Int64;      (* CW TIMING LOG -- HPTicks before the line call *)
   timingAfter: Int64;       (* CW TIMING LOG -- HPTicks after it returned *)
begin
  CallWinKeyDown := False;  //4.52.4
  lineStart := 0;
  timingBefore := 0;
  timingAfter := 0;
  if CPUKeyer.CWBuffer[CWBufferStart].length = 0 then // Bump speed command
     begin
     (* The bump is on the RUN's speed, never on CodeSpeed: it is a
       message-local change, and the program's speed (and the radio's, under
       CW SPEED SYNC) stays what the operator set. *)
     CWRunFollowProgramSpeed;
     if CPUKeyer.CWBuffer[CWBufferStart].Key then
        begin
        if CWRunSpeed < 98 then
           begin
           inc(CWRunSpeed);
           end;
        if (CWRunSpeed > 25) and (CWRunSpeed < 98) then
           begin
           inc(CWRunSpeed);
           end;
        if (CWRunSpeed > 35) and (CWRunSpeed < 98) then
           begin
           inc(CWRunSpeed);
           end;
        if (CWRunSpeed > 45) and (CWRunSpeed < 98) then
           begin
           inc(CWRunSpeed);
           end;
        end
     else
        begin
        if CWRunSpeed > 49 then
           begin
           dec(CWRunSpeed);
           end;
        if CWRunSpeed > 38 then
           begin
           dec(CWRunSpeed);
           end;
        if CWRunSpeed > 27 then
           begin
           dec(CWRunSpeed);
           end;
        if CWRunSpeed > 2 then
           begin
           dec(CWRunSpeed);
           end;
        end;
     end

  else
    if CPUKeyer.CWBuffer[CWBufferStart].length < 0 then // Command mode
       begin
       case CPUKeyer.CWBuffer[CWBufferStart].length of
         -1:
           if CPUKeyer.CWBuffer[CWBufferStart].Key then
              begin
              Settings.Cw.Weight := Settings.Cw.Weight + 0.03
              end
           else
              begin
              Settings.Cw.Weight := Settings.Cw.Weight - 0.03;
              end;

         -2: Settings.Cw.FarnsworthEnable := not Settings.Cw.FarnsworthEnable;
         -3: Settings.Cw.FarnsworthSpeed := 25;
         -4: Settings.Cw.FarnsworthSpeed := 35;
         -5: Settings.Cw.FarnsworthSpeed := 45;
         -6: Settings.Cw.FarnsworthSpeed := 55;
         -7: Settings.Cw.FarnsworthSpeed := 75;
         -8: Settings.Cw.FarnsworthSpeed := 95;
       end;
       end
    else
       begin
       (* Taken BEFORE the line moves, so nothing new sits between the
         key-down and its sleep. *)
       ElementLength := CWRunElementLength;
       if CPUKeyer.CWBuffer[CWBufferStart].Key then
          begin
          (* CW TIMING LOG: a counter read either side of the line call and
            one after the sleep; the store waits until the sleep returns. *)
{$IFDEF DARWIN}
          lineStart := HPTicks;
{$ENDIF}
          if CWTimingRun then
             begin
             timingBefore := HPTicks;
             end;
          DriveCWLine(CWRunRadio, True);
          if CWTimingRun then
             begin
             timingAfter := HPTicks;
             end;
          if CWTraceRun then
             begin
             if CWTraceKeyDowns = 0 then
                begin
                CWTraceFirstDownTick := GetTickCount64;
                end;
             inc(CWTraceKeyDowns);
             end;
          CWElementLength := CWKeyDownMillis(CPUKeyer.CWBuffer[CWBufferStart].length, ElementLength);

          (* NO SIDETONE IS GENERATED HERE ANY MORE.  NY4I, 2026-09-08:
            "We do not need a sidetone generated by the program at all. It is
            notoriously unreliable on windows and the sidetone comes from the
            radio."

            What stood here was ntBeep(Config.CWTone, CWElementLength) --
            \Device\Beep by IOCTL, which on Windows 10/11 usually does
            nothing at all because beep.sys is disabled and there is no PC
            speaker, and failed silently when it did.

            THE ELEMENT TIMING IS UNAFFECTED, and that is the thing worth
            checking before believing this change is safe: ntBeep issued a
            DeviceIoControl and returned immediately -- it never waited out the
            element.  tCWSleep below has always been the only thing timing a
            dit or a dah, and it is untouched.

            Config.CWTone survives as the CW-ENABLED FLAG it had already become
            (logddx and MainUnit test it against 0), which is a separate
            tangle -- see BENCH_QUEUE.md. *)
          CWElementSleep(CWElementLength, tCW_Event, lineStart);
          if CWTimingRun then
             begin
             CWTimingRecorder.Add(True, CWRunSpeed, CWElementLength,
                                  Settings.Cw.Weight, CWTimingFarnsworthWpm,
                                  Settings.Cw.CtSpacing, Settings.Cw.DitDahRatio,
                                  timingBefore, timingAfter, HPTicks);
             end;
          end
       else
          begin
          SendingADah := False;
{$IFDEF DARWIN}
          lineStart := HPTicks;
{$ENDIF}
          if CWTimingRun then
             begin
             timingBefore := HPTicks;
             end;
          DriveCWLine(CWRunRadio, False);
          if CWTimingRun then
             begin
             timingAfter := HPTicks;
             end;
          if CWTraceRun and (CWTraceKeyDowns > 0) then
             begin
             CWTraceLastUpTick := GetTickCount64;
             end;
          if Settings.Cw.FarnsworthEnable and (CPUKeyer.CWBuffer[CWBufferStart].length >= 15) and (CodeSpeed < Settings.Cw.FarnsworthSpeed) then
             begin
             if CPUKeyer.CWBuffer[CWBufferStart].length = 15 then
                begin
                CPUKeyer.CWBuffer[CWBufferStart].length := CPUKeyer.CWBuffer[CWBufferStart].length + (Settings.Cw.FarnsworthSpeed - CodeSpeed)
                end
             else
                begin
                CPUKeyer.CWBuffer[CWBufferStart].length := CPUKeyer.CWBuffer[CWBufferStart].length + ((Settings.Cw.FarnsworthSpeed - CodeSpeed) * 2);
                end;
             end;
          CWElementLength := CWKeyUpMillis(CPUKeyer.CWBuffer[CWBufferStart].length, ElementLength);
          CWElementSleep(CWElementLength, tCW_Event, lineStart);
          if CWTimingRun then
             begin
             CWTimingRecorder.Add(False, CWRunSpeed, CWElementLength,
                                  Settings.Cw.Weight, CWTimingFarnsworthWpm,
                                  Settings.Cw.CtSpacing, Settings.Cw.DitDahRatio,
                                  timingBefore, timingAfter, HPTicks);
             end;
          end;
       end;
{$IF tDebugMode}
//  Windows.SetWindowTextA(InsertWindowHandle, inttopchar({CWBufferEnd - }CWBufferStart));
{$IFEND}
end;

function CWTraceRunText(const aRadioName, aPortText, aLinesText: string;
                        aKeyDowns: integer;
                        aFirstDownTick, aLastUpTick: QWord): string;
var
   span: string;
begin
   if (aKeyDowns > 0) and (aLastUpTick >= aFirstDownTick) and (aLastUpTick <> 0) then
      begin
      span := SysUtils.Format('first key-down to last key-up %d ms',
                     [Int64(aLastUpTick - aFirstDownTick)]);
      end
   else
      begin
      span := 'no key-down/key-up span';
      end;
   Result := SysUtils.Format('[Keyer] CPU keyer run on %s: %d key-down elements, %s; %s (%s)',
                    [aRadioName, aKeyDowns, span, aPortText, aLinesText]);
end;

(* THE PORT THE RUN KEYED, AS THE CW THREAD SEES IT: the object it wrote to.
  Whether that object is the radio's own CAT port or a separate keyer port is
  said by TCWKeyerCPU.SendString on the main thread -- asking the radio's
  factory object from here would read a radio the main thread may be
  rebuilding. *)
function CWTracePortText(const aRadio: RadioPtr): string;
var
   port: TSerialPort;
begin
   if aRadio = nil then
      begin
      Result := 'no radio, nothing keyed';
      Exit;
      end;

   (* READ ONCE: the main thread may clear the field (a radio rebuild,
     ForgetKeyerPortsLentBy) between two reads of it. *)
   port := aRadio^.tKeyerSerialPort;
   if port = nil then
      begin
      Result := 'no keyer port object, nothing keyed';
      end
   else if CWKeyingLine(aRadio^.tr4w_keyer_DTR_state, aRadio^.tr4w_keyer_rts_state) = cklNone then
      begin
      Result := 'port ' + port.PortName + ' has no line set to CW, nothing keyed';
      end
   else
      begin
      Result := 'port ' + port.PortName + ' open=' + SysUtils.BoolToStr(port.IsOpen, True);
      end;
end;

procedure LogCWTraceRun;
var
   radio: RadioPtr;
   radioName: string;
   linesText: string;
begin
   radio := CWRunRadio;
   if radio = nil then
      begin
      radioName := '(no radio)';
      linesText := 'no lines';
      end
   else
      begin
      radioName := string(radio^.RadioName);
      linesText := KeyerLinesText(radio^.tr4w_keyer_DTR_state, radio^.tr4w_keyer_rts_state);
      end;
   logger.Trace(CWTraceRunText(radioName, CWTracePortText(radio), linesText,
                               CWTraceKeyDowns, CWTraceFirstDownTick, CWTraceLastUpTick));
end;

(* CW TIMING LOG: decide, once, whether this run records -- the setting, and
  a clock that answers (HPTicksToMicroseconds raises if the platform clock
  could not be set up; better to know before the first element than on it). *)
procedure StartCWTimingRun;
begin
   CWTimingRun := False;
   if not Settings.Cw.TimingLog then
      begin
      Exit;
      end;
   try
      HPTicksToMicroseconds(HPTicks);
      if CWTimingRecorder = nil then
         begin
         CWTimingRecorder := TCWTimingRun.Create;
         end;
      CWTimingRecorder.Clear;
      CWTimingRun := True;
      if not CWTimingAnnounced then
         begin
         (* SAID ONCE PER PROGRAM RUN, so a log read later shows the option was
           on and where its files are, before any file exists. Each file is
           then named in its own summary line (WriteCWTimingRun). *)
         CWTimingAnnounced := True;
         logger.Info('[CW timing] CW TIMING LOG is ON: each CPU-keyer message writes a cwtiming-<UTC>.csv in %s',
                     [ExtractFilePath(LogFilePath(CWTimingFileName(LogUtcNow, 1)))]);
         end;
   except
      on e: Exception do
         begin
         logger.Error('[CW timing] CW TIMING LOG is on but cannot record this run: %s', [e.Message]);
         end;
   end;
end;

(* CW TIMING LOG: after PTT has dropped -- nothing is timed now -- one CSV
  beside tr4w.log and one INFO summary. An empty run writes neither. A
  failure is logged and the thread carries on to its end job.

  This runs while the CW thread is still alive, so it lengthens (by one
  string build and one file write) the window in which a newly queued message
  finds the thread running. Only with the setting on. *)
procedure WriteCWTimingRun;
var
   csv: string;
   path: string;
   utc: TDateTime;
   suffix: integer;
   radio: RadioPtr;
   radioName: string;
   linesText: string;
begin
   try
      csv := CWTimingCsv(CWTimingRecorder, HPTicksToMicroseconds);
      if csv = '' then
         begin
         Exit;
         end;

      utc := LogUtcNow;
      suffix := 1;
      path := LogFilePath(CWTimingFileName(utc, suffix));
      while SysUtils.FileExists(path) and (suffix < 100) do
         begin
         inc(suffix);
         path := LogFilePath(CWTimingFileName(utc, suffix));
         end;
      WriteAllTextUTF8(path, csv);
      (* Remembered for the support zip: it bundles the files this run wrote,
        not whatever else is in the directory. *)
      NoteCWTimingFileWritten(path);

      radio := CWRunRadio;
      if radio = nil then
         begin
         radioName := '(no radio)';
         linesText := 'no lines';
         end
      else
         begin
         radioName := string(radio^.RadioName);
         linesText := KeyerLinesText(radio^.tr4w_keyer_DTR_state, radio^.tr4w_keyer_rts_state);
         end;
      logger.Info(CWTimingSummaryText(CWTimingRecorder, HPTicksToMicroseconds,
                                      radioName, linesText, 'file ' + path));
   except
      on e: Exception do
         begin
         logger.Error('[CW timing] CW TIMING LOG could not write this run: %s', [e.Message]);
         end;
   end;
end;

(* Below, with the flag it sets -- see "THE CW THREAD'S AUTO CALL TERMINATE". *)
procedure RequestCWAutoCallTerminate; forward;

(* ONE ELEMENT, AND A FAULT IN IT ENDS THE MESSAGE INSTEAD OF THE THREAD. An
  exception that left CWThreadProc would leave the key down, PTT up and
  CWThreadID set for the rest of the session. *)
function KeyedCWBufferStart: boolean;
begin
  Result := True;
  try
     SendCWBufferStart;
  except
     on E: Exception do
        begin
        Result := False;
        logger.Error('[CWThreadProc] keying stopped by %s: %s',
                     [string(E.ClassName), string(E.Message)]);
        end;
  end;
end;

(* KEY UP AS THE RUN ENDS. A flush can land between the thread's test of the
  ring and its key-down, and the run then ends with the key still down. A fault
  here must not stop the PTT release that follows. *)
procedure ReleaseCWRunKey;
begin
  try
     DriveCWLine(CWRunRadio, False);
  except
     on E: Exception do
        begin
        logger.Error('[CWThreadProc] the key line of %s could not be released: %s',
                     [string(CWRunRadio^.RadioName), string(E.Message)]);
        end;
  end;
end;

function CWThreadProc(aParameter: Pointer): DWORD; stdcall;
label
  SendNext, ExitAndPTTof;
var
  b                                     : boolean;
  failed                                : boolean;
  superseded                            : boolean;
  otherRadio                            : boolean;
begin
  Result := 0;   (* the thread exit code -- see TF.TTR4WThreadStart *)
  failed := False;
//tCWSleep(15, tCW_Event);

{$IFDEF WINDOWS}
  (* Ask Windows for 1 ms scheduler resolution for the life of this thread.
    There is no counterpart elsewhere -- Linux and macOS simply do not let a
    process ask -- so off Windows this is nothing, and tCWSleep's accuracy is
    whatever the platform gives. *)
  timeBeginPeriod(1);
{$ENDIF}
  Sleep(20);

  (* Issue #438: decided ONCE per run, so the element path tests a boolean. *)
  CWTraceRun := logger.IsTraceEnabled;
  CWTraceKeyDowns := 0;
  CWTraceFirstDownTick := 0;
  CWTraceLastUpTick := 0;

  (* CW TIMING LOG: decided once per run, like CWTraceRun. *)
  StartCWTimingRun;

  (* The run's speed is CodeSpeed from the first element; no bump carries
    over from the last run. *)
  CWRunStarts;

//  tSetPriorityClass(REALTIME_PRIORITY_CLASS);

  b := False;
//  Sleep(5);

//  tCWSleep(1, tCW_Event);
  SendNext:
  if CWRunSuperseded then
     begin
     goto ExitAndPTTof;      (* EndCPUKeyerRun is waiting *)
     end;
  if CWBufferStart <> CWBufferEnd then
     begin
     if not KeyedCWBufferStart then
        begin
        failed := True;
        goto ExitAndPTTof;
        end;
     if CWBufferStart <> CWBufferEnd then
        begin
        CWBufferStart := NextRingSlot(CWBufferStart);
        goto SendNext;
        end;

     end;

  (* AUTO CALL TERMINATE: DECIDED HERE, DONE ON THE MAIN THREAD (issue #132).
    ReturnInCQOpMode ran on this thread and drove the call window from it.
    Now the main thread runs it, and this thread stays alive -- PTT up, the
    ring watched -- until it has: CWAutoCallTerminatePending keeps the loop
    below going.  That matters because ReturnInCQOpMode clears tAutoSendMode
    BEFORE it appends the exchange, so without the wait this thread could
    see an empty ring and no auto-send in between, drop PTT and exit with
    the exchange still to come.  The exchange is keyed by this same thread,
    as before, once the ring has it. *)
  if b = False then
    if AutoCallTerminateIsDue then
       begin
       b := True;
       RequestCWAutoCallTerminate;
       goto SendNext;
       end;
//  if tAutoSendMode then goto SendNext;

  if tAutoSendMode or tWaitForNextChar or CWAutoCallTerminatePending then
     begin
     (* CW TIMING LOG: the next element follows a wait for text, so its gap
       is the operator's -- see uCWTimingLog's actual_ms. *)
     if CWTimingRun then
        begin
        CWTimingRecorder.NoteIdle;
        end;
     Sleep(10);
     goto SendNext;
     end;

  ExitAndPTTof:
  logger.debug('[CWThreadProc] ExitAndPTTof');
{$IF tDebugMode}
  AddStringToTelnetConsole('ExitAndPTTof', tstReceived);
{$IFEND}
  CWBufferStart := CWBufferEnd;
  (* THE KEY AND THE PTT OF THE SAME RADIO, whichever is active by now. *)
  ReleaseCWRunKey;
  if not PaddlePTTOn then
     begin
     PTTOffFor(CWRunRadio);
     end;

  (* Issue #438: after the last element and PTT -- nothing is timed now. *)
  if CWTraceRun then
     begin
     LogCWTraceRun;
     end;

  (* CW TIMING LOG: after PTT, beside the trace summary. *)
  if CWTimingRun then
     begin
     CWTimingRun := False;
     WriteCWTimingRun;
     end;

//  ExitFromCWThread := False;
  (* AN ENDED OR FAILED MESSAGE HAS NO "AFTER": what replaces it is already
    being set up on the main thread, speed included, and an auto-CQ re-armed or
    a radio swapped by it would act on the next message. Read once: the main
    thread clears the flag as soon as CWThreadID is clear. *)
  superseded := CWRunSuperseded;
  if not superseded then
     begin
     SetSpeed(DisplayedCodeSpeed);   // 4.50.1
     end;
  (* tStartAutoCQ stood here ("It appears we go here everytime we finish a CW
    buffer no matter if we just CQ'ed or not" -- ny4i 4.44.5).  It arms an LCL
    TTimer, so it runs in mtCWMessageEnded now, requested as this thread's
    LAST statement (issue #132) -- still before BackToInactiveRadioAfterQSO. *)
{$IF OZCR2008}
  CWMessageToNetwork := '';
{$IFEND}

//  if TwoRadioState = SendingExchange then CheckTwoRadioState(ContactDone);

//  tSetPriorityClass(NORMAL_PRIORITY_CLASS);
{$IFDEF WINDOWS}
  timeEndPeriod(1);
{$ENDIF}

  (* CloseThread, NOT CloseHandle -- the RTL's own name for exactly this, and
    on Windows it reaches the same API. It returns a dword rather than a
    boolean, hence the = 0 test: the RTL follows CloseHandle's convention of
    non-zero for success.

    WINDOWS ONLY, AND THE TEST IS MEANINGLESS ANYWHERE ELSE. FPC's Unix thread
    manager implements this as

        function CCloseThread (threadHandle : TThreadID) : dword;
          begin
            result:=0;
          end;

    (cthreads.pp:451) -- a no-op that ALWAYS returns zero. A handle is not a
    thing pthreads has to close, so there is nothing to report.

    Read through the Windows convention that is zero-means-failure, so the
    check fired after EVERY CW message. ShowSysErrorMessage then formatted
    errno, which was 0, so a MODAL DIALOG reading "CW: Success" appeared each
    time and had to be dismissed. NY4I, Linux Mint 2026-09-09, with a
    screenshot -- and in a contest that is not a blemish, it is unusable.

    THE FAILURE MODE IS THE INTERESTING PART: a success being reported as an
    error, in an error reporter, using an error code that says success. Nothing
    about the source reads wrong. Only the platform's answer to the question
    is different, which is the shape most of this sweep takes.

    Gated rather than deleted: on Windows the call really can fail, and a
    handle leak per CW message is worth knowing about. *)
{$IFDEF WINDOWS}
  if CloseThread(CWThreadHandle) = 0 then
     begin
     ShowSysErrorMessage('CW');
     end;
{$ELSE}
  (* Called for its side effect only -- see above. Its result carries no
    information on this platform, so nothing is tested. *)
  CloseThread(CWThreadHandle);
{$ENDIF}

  otherRadio := CWRunRadio <> ActiveRadioPtr;
  superseded := superseded or CWRunSuperseded;   (* asked last thing, see above *)
  ClearThread(CWThreadID);
  if otherRadio then
     begin
     (* The CW method cell named this message's radio while it ran. *)
     NoteKeyingMayHaveChanged;
     end;

  if superseded or failed then
     begin
     Exit;
     end;

  (* THE MESSAGE IS OVER; THE MAIN THREAD DOES WHAT FOLLOWS IT (issue #132).
    tStartAutoCQ and BackToInactiveRadioAfterQSO ran here: the first arms an
    LCL TTimer -- on Windows a SetTimer owned by this thread, which has no
    message loop and is about to exit, so the auto-CQ repeat it armed could
    not fire -- and the second swaps radios, sets the op mode and may send a
    CQ.  mtCWMessageEnded runs both, in that order.

    REQUESTED LAST, AFTER ClearThread, AND THAT IS LOAD-BEARING.  A CQ that
    BackToInactiveRadioAfterQSO sends goes through TCWKeyerCPU.SendString,
    which starts a CW thread only if none is running; requested any earlier,
    the job could put the CQ into a ring this exiting thread then drops. *)
  RequestMainThreadJob(mtCWMessageEnded);

end;

function AutoCallTerminateIsDue: boolean;
begin
  (* The four conditions tStartAutoCallTerminate tested, unchanged.  Its
    AttachThreadInput went with the action: it joined the asking thread's
    input queue to the main thread's so ReturnInCQOpMode's focus calls would
    work from a worker -- and the WinKeyer reader's join was never undone.
    On the main thread there is nothing to join. *)
  Result := (Settings.Cq.AutoCallTerminate = True) and
            (ExchangeHasBeenSent = False)          and
            tAutoSendMode                          and
            (ControlAMode = False);
end;

(* THE CW THREAD'S AUTO CALL TERMINATE, HANDED TO THE MAIN THREAD (issue #132).

  ONE CW THREAD AT A TIME, so one state and one deadline.  THREE STATES:
  NONE, ASKED (set before the job is requested) and RUNNING (set by the job on
  entry); the job puts it back to NONE after ReturnInCQOpMode returns, so
  "none" means the exchange is already in the ring (or was not due).

  THE DEADLINE APPLIES TO ASKED ONLY.  It exists for a job that never runs --
  the program shutting down, the async queue already gone -- because
  RequestMainThreadJob reports that only to the log, and an unbounded wait
  would hold PTT for ever.  A RUNNING job always finishes, and giving up on
  one is the race the wait exists to close: the keep-alive test reaches this
  only once tAutoSendMode is False, which ReturnInCQOpMode does BEFORE it
  appends the exchange -- so after a main-thread stall longer than the
  deadline, a deadline on RUNNING would let this thread drop PTT in exactly
  that gap. *)
const
  CW_AUTO_CALL_TERMINATE_WAIT_MS = 2000;
  CW_ACT_NONE    = 0;
  CW_ACT_ASKED   = 1;
  CW_ACT_RUNNING = 2;

var
  gCWAutoCallTerminatePending: LongInt = CW_ACT_NONE;
  gCWAutoCallTerminateAsked: QWord = 0;

procedure RequestCWAutoCallTerminate;
begin
  gCWAutoCallTerminateAsked := GetTickCount64;
  InterlockedExchange(gCWAutoCallTerminatePending, CW_ACT_ASKED);
  RequestMainThreadJob(mtCWAutoCallTerminate);
end;

function CWAutoCallTerminatePending: boolean;
var
  state: LongInt;
begin
  state := InterlockedCompareExchange(gCWAutoCallTerminatePending, 0, 0);
  Result := state <> CW_ACT_NONE;
  if state <> CW_ACT_ASKED then
     begin
     Exit;      (* none, or running: the job will finish *)
     end;

  if GetTickCount64 - gCWAutoCallTerminateAsked >= CW_AUTO_CALL_TERMINATE_WAIT_MS then
     begin
     (* Stop waiting, and say so -- but only if the job has STILL not
       started; one that started in the meantime is waited for.  If it runs
       later it still returns to CQ, and that path starts its own CW thread. *)
     if InterlockedCompareExchange(gCWAutoCallTerminatePending, CW_ACT_NONE,
                                   CW_ACT_ASKED) <> CW_ACT_ASKED then
        begin
        Exit;    (* it started: Result is True, keep waiting *)
        end;
     logger.Error('[CWThreadProc] auto call terminate: the main thread did not '
                  + 'answer within %d ms; the CW thread stops waiting for it',
                  [CW_AUTO_CALL_TERMINATE_WAIT_MS]);
     Result := False;
     end;
end;

(* mtCWAutoCallTerminate -- on the main thread. *)
procedure RunCWAutoCallTerminate;
begin
  (* RUNNING first: from here the CW thread waits with no deadline. *)
  InterlockedExchange(gCWAutoCallTerminatePending, CW_ACT_RUNNING);
  try
     ReturnInCQOpMode;
  finally
     (* AFTER, never before: the CW thread waits on this, and the exchange
       ReturnInCQOpMode appends is what it is waiting for. *)
     InterlockedExchange(gCWAutoCallTerminatePending, CW_ACT_NONE);
  end;
end;

(* mtCWMessageEnded -- on the main thread.  The CW thread's order. *)
procedure RunCWMessageEnded;
begin
  tStartAutoCQ;
  BackToInactiveRadioAfterQSO;
end;

procedure tStartAutoCQ;
begin
   logger.trace('[CWThreadProc] In tStartAutoCQ');
{$IF tDebugMode}
  AddStringToTelnetConsole('In tStartAutoCQ', tstReceived);
{$IFEND}
  if tAutoCQMode = True then
     begin
     StartAppTimer(atAutoCQ, Settings.Cq.AutoDelay, @AutoCQTick);
     end;

end;

function tDoABeep(aParameter: Pointer): DWORD; stdcall;
var
  OldBeat                               : integer;
begin
  Result := 0;   (* the thread exit code -- see TF.TTR4WThreadStart *)

  case ActiveBeep of
    ThreeHarmonics:
      begin

        SpeakerBeep(300, 60);
        SpeakerBeep(450, 150);
        SpeakerBeep(550, 60);
        SpeakerBeep(350, 150);

      end;

    Warning:
      begin
        SpeakerBeep(1500, 150);
      end;

    Beepsingle:
      begin
        SpeakerBeep(2000, 75);
      end;

    PromptBeep:
      begin
        SpeakerBeep(2000, 100);
        SpeakerBeep(2000, 40);
        SpeakerBeep(2000, 120);
      end;

    BeepCongrats:
      begin
        SpeakerBeep(500, 80);
        SpeakerBeep(400, 80);
        SpeakerBeep(300, 80);
        SpeakerBeep(600, 80);
        SpeakerBeep(800, 80);
      end;

    WakeUp:
      begin

        SixteenthNote(NoteC);
        SixteenthNote(NoteC);
        SixteenthNote(NoteF);
        SixteenthNote(NoteC);
        SixteenthNote(NoteF);
        SixteenthNote(NoteA);
        SixteenthNote(NoteF);
        SixteenthNote(NoNote);
        SixteenthNote(NoteF);
        SixteenthNote(NoteF);
        SixteenthNote(NoteA);
        SixteenthNote(NoteF);
        SixteenthNote(NoteA);
        SixteenthNote(NoteHiC);
        SixteenthNote(NoteA);
        SixteenthNote(NoNote);
        SixteenthNote(NoteF);
        SixteenthNote(NoteA);
        EigthNote(NoteHiC);
        SixteenthNote(NoteA);
        SixteenthNote(NoteF);
        EigthNote(NoteC);
        SixteenthNote(NoteC);
        SixteenthNote(NoteC);
        EigthNote(NoteF);
        SixteenthNote(NoteF);
        SixteenthNote(NoteF);
        Sleep(10);
        EigthNote(NoteF);
      end;

    Congrats:
      begin
        OldBeat := Beat;
        Beat := 400;
        SixteenthNote(NoteC);
        SixteenthNote(NoteE);
        SixteenthNote(NoteG);
        EigthNote(NoteHiC);
        SixteenthNote(NoteG);
        EigthNote(NoteHiC);
        Beat := OldBeat;
      end;

  end;

end;

(* THE AUTO-CQ REPEAT FIRED. A plain procedure now, not a Win32 TIMERPROC:
  it never read any of the four arguments Windows passed it, and a TNotifyEvent
  cannot be handed a callback of the wrong shape. *)
procedure AutoCQTick;
var
  TempChar                              : AnsiChar;   (* a function-key code, by ordinal *)
begin
  (* ONE SHOT. The Win32 timer was killed on entry and re-armed by whoever
    wanted another CQ; that is unchanged. *)
  StopAppTimer(atAutoCQ);
  if OpMode = SearchAndPounceOpMode then
     begin
     TryKillAutoCQ;
     Exit;
     end;
  TempChar := AutoCQMemory;
  if (AutoCQMemory = F1) and Settings.Cq.RandomMode then
     begin
     TempChar := AnsiChar(Random(4) + 112);
     end;
  if GetCQMemoryString(ActiveMode, TempChar) = '' then
     begin
     TempChar := AutoCQMemory;
     end;
  //   Windows.SetWindowTextA(VC.InsertWindowHandle, inttopchar(ord(TempChar)));
  (* A MESSAGE THAT IS REFUSED ENDS THE AUTO-CQ (issue 545). Nothing goes out,
    so nothing would arm the next tick, and the window would say it repeats
    while it is silent. Before the send, whose notice must be the last word. *)
  if MessageNeedsTwoRadioMode(FunctionKeyMemoryText(TempChar, ActiveMode, OpMode)) then
     begin
     TryKillAutoCQ;
     end
  else
     begin
     tDisplayAutoCQStatus;
     end;
  SendFunctionKeyMessage(TempChar, OpMode);
end;

procedure CWElementSleep(aMillis: Cardinal; myEvent: System.THandle; const aLineStart: Int64);
begin
{$IFDEF DARWIN}
  (* No clock, no deadline: fall through to the plain sleep, which keys, a few
    milliseconds long. *)
  if HPTimerUsable then
     begin
     if aMillis > 0 then
        begin
        HPWaitUntil(aLineStart + HPMicrosecondsToTicks(Int64(aMillis) * 1000));
        end;
     Exit;
     end;
{$ENDIF}
  tCWSleep(aMillis, myEvent);
end;

{$IFDEF WINDOWS}
function CreateCWElementEvent: System.THandle;
begin
  Result := CreateEvent(nil, False, False, nil);
end;
{$ENDIF}

procedure tCWSleep(millsec: Cardinal; myEvent: System.THandle);   (* myEvent is a HANDLE -- see the note on tCW_Event *)
var
  t                                     : Cardinal;
begin
  if millsec = 0 then Exit;
{$IF tDebugMode}
  Start := GetCPU;
{$IFEND}

  (* THIS IS THE CW ELEMENT CLOCK, and it is the most timing-sensitive thing
    in the program: millsec is one dit or one dah.

    Windows gets a winmm one-shot with 1 ms resolution and waits on the event.
    The `else` arm below is the EXISTING fallback for when winmm refuses, and
    off Windows it is the only arm -- so CW there is timed by Sleep, whose
    granularity is the scheduler's, not a millisecond.

    IT KEYS. Linux was measured with CW TIMING LOG: about 0.3 ms mean element
    error, worst 1.15 ms, at 23 to 35 WPM (2026-12-19). On macOS every
    element ran about 6 ms long (2026-12-20), so macOS does not time an element
    here any more: see CWElementSleep and
    docs/PLATFORM_CLOCK_ABSTRACTION.md part 2. *)
{$IFDEF WINDOWS}
  t := timeSetEvent(millsec, 1, TFNTimeCallBack(myEvent), 0, TIME_ONESHOT + TIME_CALLBACK_EVENT_SET);
{$ELSE}
  t := 0;
{$ENDIF}
  if t <> 0 then
     begin
     (* GATED WITH THE CALL THAT MAKES IT REACHABLE. t is the timeSetEvent
       handle, which the {$ELSE} above sets to 0 off Windows, so this branch
       cannot run there -- but it still has to COMPILE, and myEvent is a raw
       Win32 event handle created in uProgramMain. The Sleep below is what
       actually happens off Windows, and the note above says what that costs. *)
{$IFDEF WINDOWS}
     WaitForSingleObject(myEvent, INFINITE);
{$ENDIF}
     end
  else
     begin
     Sleep(millsec);
     end;

{$IF tDebugMode}
//  cw_tick_array[cw_tick] := (GetCPU - Start) {div 17000000};
//  inc(cw_tick);
{$IFEND}

end;

(* SAID ONCE, NOT ONCE PER POLL.

  USE CONTROL PORT asks for the paddle and foot switch to come off the radio's
  serial control port. TR4W cannot do that: the legacy CAT port was the only
  route and nothing has opened it since the factory took over the radios on
  2026-08-02. The operator gets one line saying so instead of a silent
  nothing -- or, as before this change, random keying from an uninitialised
  status word. *)
var
   GControlPortWarned: boolean = False;

procedure ReportControlPortUnavailable;
begin
   if GControlPortWarned then
      begin
      Exit;
      end;
   GControlPortWarned := True;
   logger.Error('USE CONTROL PORT is set, but the paddle and foot switch cannot be '
                + 'read from the radio''s control port: TR4W has no control port open. '
                + 'Use an LPT port, or a keyer that provides them.');
end;

function tPaddleFootSwitchThreadProc(aParameter: Pointer): DWORD; stdcall;
label
  Start;
var
  TempByte                              : Byte;
  TempCardinal                          : Cardinal;
  DitContact                            : boolean;
  DahContact                            : boolean;
  CWElementLength                       : Cardinal;
begin
  Result := 0;   (* the thread exit code -- see TF.TTR4WThreadStart *)
  tDispalyPaddleAndFootSwitchStatus;

  tPTTOnCounter := 0;
  PaddlePTTOn := False;

  Start:
  CWElementLength := tPaddleElementLength;
//  sleep(100);

  if PaddlePTTOn = False then
     begin
     Sleep(CWElementLength)
     end
  else
     begin
     tCWSleep(CWElementLength, tCWPaddle_Event);
     end;

  (* THE FOOT SWITCH READ AN LPT STATUS LINE AND IS GONE, 2026-09-13.

    FOOT SWITCH PORT and FOOT SWITCH MODE were withdrawn commands already;
    this was the code behind them, and it had no other transport.  Its
    control-port alternative had been deleted in 2026-09 as worse than dead --
    it tested an uninitialised variable, which is how a foot switch that fired
    at random was produced. *)

  if DoingPaddle then
    if ActiveMode = CW then
       begin

       (* THE PADDLE CONTACTS CAME OFF AN LPT STATUS LINE, and that read is
         gone with the parallel ports (NY4I, 2026-09-13).  A YCCC box reports
         its own paddle through YCCCReadThreadProc, which does not come
         through here.

         BOTH CONTACTS STAY FALSE, so the block below simply does not fire --
         which is what a station with no paddle wired has always seen.

         ITS OTHER ARM WENT IN 2026-09 and was worse than dead: it read the
         modem status lines with GetCommModemStatus on a handle nothing ever
         opened, so the call failed, left the variable UNINITIALISED, and the
         tests were made against whatever was on the stack -- a paddle that
         fired at random. *)
       DitContact := False;
       DahContact := False;

       if (DitContact or DahContact) then
          begin
          tPTTOnCounter := 0;
          CWBufferStart := CWBufferEnd;
          if PaddlePTTOn = False then
             begin
             PaddlePTTOn := True;
             if not CheckPTTLockout then
                begin
                PTTOn;
                end;
             end;
          TurnOnActivePort;

          if DahContact then
             begin
             CWElementLength := tPaddleElementLength * 3;
             end;
          if Settings.Paddle.Swap then
             begin
             if DahContact then
                begin
                CWElementLength := tPaddleElementLength;
                end;
             if DitContact then
                begin
                CWElementLength := tPaddleElementLength * 3;
                end;
             end;

          (* The paddle sidetone, removed with the CW-buffer one above -- see
            that note.  Same reasoning, same guarantee about the timing:
            tCWSleep below did and does the waiting. *)

              //        Sleep(CWElementLength);
          tCWSleep(CWElementLength, tCWPaddle_Event);

          TurnOffActivePort;
          end
       else
          begin
          if PaddlePTTOn then
             begin
             inc(tPTTOnCounter);
             end;
          end;
       if PaddlePTTOn then if tPTTOnCounter = Settings.Paddle.PttHoldCount then
                              begin
                              PaddlePTTOn := False;
                              if CWBufferStart = CWBufferEnd then
                                 begin
                                 PTTOff;
                                 end;
                              end;
       end;

  if tExitFromPaddleFootSwitchThread = False then
     begin
     goto Start;
     end;

end;

procedure tSetPaddleElementLength;
var
  TempSpeed                             : Cardinal;
begin

  TempSpeed := Settings.Paddle.Speed;
  if TempSpeed = 0 then
     begin
     TempSpeed := CodeSpeed;
     end;
  tPaddleElementLength := round(ElementLengthConstant / TempSpeed);
end;

procedure tFootSwitchProcedure;
begin
  {
  FootSwitchModeType = (
      CWGrant,
  -    FootSwitchDisabled,
  -    FootSwitchF1,
      FootSwitchLastCQFreq,
  -    FootSwitchNextBandMap,
  -    FootSwitchNextDisplayedBandMap,
  -    FootSwitchNextMultBandMap,
  -    FootSwitchNextMultDisplayedBandMap,
  -    FootSwitchUpdateBandMapBlinkingCall,
      FootSwitchDupecheck,
  -    Normal,
  -    QSONormal,
      QSOQuick,
  -    FootSwitchControlEnter,
  -    StartSending,
      SwapRadio);
  }
  case FootSwitchMode of

    FootSwitchF1:
      begin
        if OpMode = CQOpMode then
           begin
           SendFunctionKeyMessage(F1, CQOpMode)
           end
        else
           begin
           ProcessExchangeFunctionKey(F1);
           end;
      end;

    //    FootSwitchDisabled:      FootSwitchPressed := False;

    FootSwitchLastCQFreq:
      begin
        scLASTCQFREQ;
      end;

    FootSwitchUpdateBandMapBlinkingCall: UpdateBlinkingBandMapCall;

    FootSwitchDupecheck: DupeCheckOnInactiveRadio(False);

    StartSending:
      if ActiveMode = CW then
         begin
         QueueStartSendingKey(AnsiChar(Settings.Cw.StartSendingNowKey));
         end;

    SwapRadio:
      begin
        SwapRadios;
        //        Str(SpeedMemory[InactiveRadio], SpeedString); {KK1L: 6.73 Used to use a variable CheckSpeed}
      end;

    Normal:
      begin
        if not CheckPTTLockout then
           begin
           PTTOn;
           end;
        //        if TwoRadioState <> TwoRadiosDisabled then          CheckTwoRadioState(FootswitchWasPressed);

        //        FootSwitchPressed := False;
      end;
    QSONormal, FootSwitchControlEnter:
      begin
{$IFDEF WINDOWS}
        (* AttachThreadInput joins this thread's input queue to the main
          thread's -- a Win32 concept with nothing off Windows to map to.
          tFootSwitchProcedure has no caller (the foot switch read went with
          the parallel port), so this is not reached; the CW thread's copy
          went with issue #132. *)
        AttachThreadInput(tPaddleThreadID, MainThreadID, True);
{$ENDIF}
        if FootSwitchMode = QSONormal then
           begin
           ProcessReturn
           end
        else
           begin
           ProcessMenu(menu_ctrl_logqsowithoutcw);
           end;
      end;

  end;

end;

function tGetPortType(const aKind: TPortKind): PortInterface;
begin
  Result := NoInterface;
  if aKind = pkSerial then
     begin
     Result := SerialInterface
     end;
end;

procedure BackToInactiveRadioAfterQSO;
begin
  if (ActiveRadioPtr^.tTwoRadioMode = TR3) then // ny4i Issue 149 This activeradioptr.cwbycat would cause the rigs to swap all the time for CWBC or (activeradioptr.cwbycat) then
     begin
     tClearDupeInfoCall;
     ActiveRadioPtr^.tTwoRadioMode := TR0;
     InActiveRadioPtr^.tTwoRadioMode := TR0;
     SwapRadios;
     SetOpMode(CQOpMode);
      if Settings.AltD.CqEnable then  // 4.89.3
      if OnDeckCall = '' then
         begin
         SendCrypticMessage(GetCQMemoryString(ActiveMode, F1))
         end
      else
         begin
         PutCallToCallWindow(OnDeckCall);
         end;
     end;

//  if ActiveRadioPtr^.tTwoRadioMode = TR2 then
//   if (GetCQMemoryString(InActiveRadioPtr^.ModeMemory, AltF3) <> '') {and (CalledFromCQMode) } then
//      SendCrypticMessage(ControlA + GetCQMemoryString(InActiveRadioPtr^.ModeMemory, AltF3));

end;

function KeyerPortTable: TSerialPortTable;
begin
  if CPUKeyer.SerialPortObject = nil then
     begin
     CPUKeyer.SerialPortObject := TSerialPortTable.Create;
     end;
  Result := CPUKeyer.SerialPortObject;
end;

procedure ReleaseKeyerPort(const aHeld: TSerialPort; const aName: string);
var
  port: TSerialPort;
begin
  port := aHeld;
  if port = nil then
     begin
     port := KeyerPortTable.Find(aName);
     end;
  if port = nil then
     begin
     Exit;
     end;
  ReleaseHeldLinesOn(port);
  if Radio1.tKeyerSerialPort = port then
     begin
     Radio1.tKeyerSerialPort := nil;
     end;
  if Radio2.tKeyerSerialPort = port then
     begin
     Radio2.tKeyerSerialPort := nil;
     end;
  KeyerPortTable.Release(port);
end;

initialization
  (* Issue #132 -- what the CW thread used to do to the UI itself. *)
  RegisterMainThreadJob(mtCWAutoCallTerminate, @RunCWAutoCallTerminate);
  RegisterMainThreadJob(mtCWMessageEnded, @RunCWMessageEnded);

finalization
  (* Frees whatever ports are still in the table -- UnInitializeKeyer has
    normally emptied it already. *)
  FreeAndNil(CPUKeyer.SerialPortObject);
  FreeAndNil(CWTimingRecorder);

end.
