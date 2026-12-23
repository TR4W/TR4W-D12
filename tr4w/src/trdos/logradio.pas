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
unit LogRadio;
{$I ..\tr4w.inc}

{$IMPORTEDDATA OFF}

{ This unit has the RadioObject in it, which is used to do everything
  associated with radio interface.  It relies on LogK1EA for sent and
  received data buffer support, but nothing else.  LogWind pulls data
  out of this unit without using any other interface to the radio (I
  hope. }

interface

uses
  uConfigValues,
   (* TPortKind and the port-name rules. In the INTERFACE clause
     because CATPortKind and KeyerPortKind below return TPortKind.
     A leaf over VC, which this unit already names. *)
   uPortAddress,
   Classes,
   Math,
   SysUtils,
   TF,
   Tree,
   VC,
   (* WINDOWS IS GONE (2026-09-08). What it was here for:

        InterlockedIncrement     System.InterLockedIncrement -- same intrinsic
        WaitForSingleObject      the RTL's WaitForThreadTerminate; the handle
        CloseHandle              is a TThreadID from BeginThread, not a HANDLE
        WriteFile                a port nothing has opened since 2026-08-02
        DWORD, THandle           LCLType and the RTL declare both

      InitializeCriticalSection / DeleteCriticalSection on CATSerialLock still
      carry their Win32 spellings and still resolve: on Windows from the
      Windows unit, elsewhere from Log4D, which adapts those two names to the
      RTL's InitCriticalSection / DoneCriticalSection. *)
   LCLType,
   utils_text,    // StrLen over PAnsiChar -- WriteBufferToCATPort
   (* TSerialPort -- a serial keyer port on the radio record. *)
   uSerialPort,
   ExtCtrls,    (* TTimer -- the CW-by-CAT busy window.

                    This was VCL's ExtCtrls.TTimer, then uWinTimer.TWinTimer --
                    a hand-rolled SetTimer against a message-only window, added
                    in August because linking ExtCtrls dragged the whole VCL in
                    for one timer, and because SetTimer needs no widget set
                    while TR4W still owned its own message loop.

                    Neither reason survives: the framework is the LCL and it is
                    linked anyway, and the loop is Application.Run. LCL's TTimer
                    IS SetTimer against a message-only window, so this is the
                    same mechanism with the hand-rolling removed. *)
   uFactoryRadioBase,
   uRadioElecraftK4,
   uRadioFactory,
   uRadioRegistry,
  uTR4WStrings;

var
   Icom_Filter_Width: integer;     // n4af 4.43.4

const

   // The CI-V command vocabulary that used to live here is GONE from the
   // interface.  Track E deleted the per-model Icom code that spoke it; these
   // constants outlived their only callers and nothing outside this unit had
   // referenced them since.  The factory owns CI-V now -- see uIcomCIV.pas and
   // uRadioIcomBase.pas, where the commands sit beside the code that sends them.
   // Five that this unit still uses internally moved to the implementation
   // section below; do not promote them back without a caller to justify it.

   ICOM_END_OF_MESSAGE_CODE = #$FD;

   ICOM_CONTROLLER_ADDRESS   = #$E0;

type
   tr4w_RTSDTRType = (RtsDtr_Nothing, RtsDtr_OFF, RtsDtr_ON, RtsDtr_CW, RtsDtr_PTT);
   (* WHICH KEYER LINE CARRIES CW -- the answer of CWKeyingLine. *)
   TCWKeyingLine = (cklNone, cklDTR, cklRTS);
   TEventHandlers = class
      procedure OnTimerTick(Sender : TObject);
   end;

// var EventHandlers : TEventHandlers;
const

   // Live: uCFG.pas CommandsArray uses this as the lpArray for the four
   // RTS/DTR state commands, so it is read by the config parser, not by radio
   // code.  Its type tr4w_RTSDTRType is a RadioObject field type and stays too.
   tr4w_RTSDTRTypeSA: array[tr4w_RTSDTRType] of string =
      (
      'NONE',
      'OFF',
      'ON',
      'CW',
      'PTT'
      );


type
   ActiveVFOStatusType = (vfoUnknown, VFOA, VFOB, vfoMem);

   //  SplitType = (NoSplit, SplitOn);
   //  RITType = (NoRIT, RITOn);

   TRMode = (
      TR0,
      TR1, //spacebar Settings.So2r.TwoRadioMode = false
      TR2, //spacebar Settings.So2r.TwoRadioMode = true
      TR3
      );

   // PollingStatusType (NoPollStatus, PollStatus1..5) is GONE.  It described the
   // legacy poller's state machine; its only field, RadioObject.PollStatus, was
   // written once and never read after Track E deleted that state machine.  The
   // factory tracks link state on the radio (see TFactoryRadioBase.MaintainSerialLink
   // and the connect/settle gate), not in an enum on a shared record.

   VFOStatusType = record
      {04}Frequency: longint;
      {04}RITFreq:   integer;
      {01}Band:      BandType;
      {01}Mode:      ModeType;
      {01}Split:     boolean;
      {01}RIT:       boolean;
      {01}XIT:       boolean;
       ExtendedMode: ExtendedModeType;
   end;

   RadioStatusRecord = record
      //    {24}VFOA: VFOStatusType;
      //    {24}VFOB: VFOStatusType;
      VFO:           array[ActiveVFOStatusType] of VFOStatusType;
      previousVFO:   array[ActiveVFOStatusType] of VFOStatusType;
      {04}Freq:      longint; // This is the active frequency for the radio
      {04}Split:     longbool;
      {04}RIT:       longbool;
      {04}XIT:       longbool;
      {04}RITFreq:   integer;
      {04}PrevRITFreq: integer;
      {01}Band:      BandType;
      {01}Mode:      ModeType;
      ExtendedMode:  ExtendedModeType;
      {01}VFOStatus: ActiveVFOStatusType;
      {01}PrevVFOStatus: ActiveVFOStatusType;
      {01}TXOn:      boolean;
      (* THE RADIO WILL NOT RADIATE WHEN KEYED, and why, in its own words
        (issue #97; K4: "TX test mode").  Always False/'' for a radio that does
        not declare rcReportsTXInhibit.  Copied from the driver by
        CaptureTXInhibit; read by the program through RadioTXInhibited.
        The reason is a ShortString, not a string -- see TTXInhibitReason for
        why a managed field cannot live in this record. *)
      TXInhibited:     boolean;
      TXInhibitReason: TTXInhibitReason;
        //  ModeActual:ExtendedRadioModeType; // tom
   end;

   RadioObject = object
      (* THIS RADIO'S DUPE SHEET, or nil when it is closed.

        It was tDupeSheetWnd: HWND -- the window handle -- and it did two jobs
        with it: nil-vs-zero told the caller whether the sheet was open, and
        the value was a key to look the form back up by. Holding the FORM does
        both directly, and removes a search over every dupe-sheet form that
        existed only to undo the conversion to a handle.

        TObject rather than TfrmDupeSheet so this unit does not have to use an
        LCL form unit; uCallsigns, which is the only reader, casts. *)
      tDupeSheetForm:    TObject;
      tDisableCIVTransceive: boolean;
      tPTTStatus:        PTTStatusType;
      tTwoRadioMode:     TRMode;
      RadioOnTheMove:    boolean;
      LastDisplayedFreq: integer;
      tCommandedQSYFreq: integer;  // Issue #795 vs bandmap: last app-commanded VFO-A freq; auto-S&P treats a QSY landing here as commanded (don't clear the entry), not a manual dial tune
      SpeedMemory:       integer;
      BandMemory:        BandType;
      ModeMemory:        ModeType;
      tFactoryObject:          TFactoryRadioBase;  // Factory creates K4 or HamLibDirect
      { WHICH MAIN-WINDOW ELEMENTS THIS RADIO OWNS.  Was a pair of HWNDs, which
        the polling thread wrote with SetWindowTextW -- and those rows are LCL
        controls now, so a handle write updates the window and leaves the
        control's Caption property holding the old text.  The element travels
        instead; see uPanelUpdate.PostElementText. }
      FreqElement:         TMainWindowElement;
      NameElement:         TMainWindowElement;
      RadioDisconnected:   Boolean;
      (* QWord, NOT Cardinal, and the width is load-bearing.

        This holds a millisecond tick and every reader writes
        `GetTickCount64 - tLastValidResponse`. A 32-bit tick wraps after
        49.7 days; the subtraction survives ONE wrap by unsigned
        arithmetic, but only while both operands are the same width.
        Storing a 64-bit tick in a Cardinal truncates it and puts the
        wrap back -- and a shack PC is not rebooted weekly. *)
      tLastValidResponse:  QWord;   // GetTickCount64 of last good serial read; drives the serial liveness indicator
      RadioName:        Str20;
      StartupCommand  : Str50;
      HamLibID:          integer;
      //    lpOverlapped: TOverlapped;
      //    pOver: POverlapped;

      //    ICOM_COMMAND_B1: Str80;
      //    ICOM_COMMAND_SET_MODE: string[8];
      //    ICOM_COMMAND_SET_FREQ: string[11];
      //    ICOM_COMMAND_B2: Str80;
      //    ICOM_COMMAND_CUSTOM: Str80;

      //    ICOM_COMMAND_PTT: Char;
      //    ICOM_SET_PTT: array[0..7] of Char;
      //    ICOM_SET_SPLIT: array[0..7] of Char;


      tRadioInterfaceThreadID: TThreadID;
      tRadioInterfaceThreadHandle: TThreadID;
      PollingStopRequested: Boolean;
      (* "THE POLLING THREAD IS STILL IN BeginPolling", so a shutdown wait has
        something to wait ON that is not a platform handle.

        Set True by SetUpRadioInterface immediately BEFORE tCreateThread -- not
        by the thread itself, which would race: a main thread that looked
        before the thread had run would read False and call the wait satisfied.
        Cleared in BeginPolling's finally, so every exit path clears it.

        WaitForPollingThreadWithMessages (logsubs2) polls this off Windows.
        The Win32 arm cannot: it must wake on a MESSAGE, not on a flag, so the
        peek can release a SendMessage the polling thread is blocked in. *)
      PollingThreadRunning: Boolean;
      tPollCount: integer;
      (* WHICH RADIO PANEL THIS RIG DRAWS ON: 1, 2, or 0 for none open.

        Was tRadioInterfaceWndHandle: HWND -- the panel FORM's window handle,
        stored here so uRadioPolling could post updates against it, which
        uPanelUpdate then used as an opaque cache key and uRadioPanelForm
        searched back to the form by comparing handles. The identity carried
        all the way round that loop is "radio 1 or radio 2"; a slot says it.

        FIVE MORE HANDLES SAT HERE AND ARE GONE. RITWndHandle, XITWndHandle
        and SplitWndHandle were written and NEVER READ. ModeVFOAWndHandle and
        ModeVFOBWndHandle were read only as `<> 0` -- an "is the panel open"
        test -- and were assigned the same value as the panel handle on the
        line above. All six were `:= h` in one block. *)
      tRadioPanelSlot: integer;
      tBuf: array[1..512] of AnsiChar;
      active : boolean;
      CurrentStatus:   RadioStatusRecord; { Last reading taken }
      PreviousStatus:  RadioStatusRecord; { Reading before Last }
      FilteredStatus:  RadioStatusRecord; { Updated if Current = Previous }
      FilteredStatusChanged: boolean;

      // Seqlock version guarding CurrentStatus + FilteredStatus as a pair.
      // ODD while the polling thread is mid-update, EVEN when the two records
      // are coherent.  Read through ReadRadioStatus / ReadRadioCurrentStatus;
      // see the note on BeginStatusPublish for why this exists and why not
      // every reader needs converting.
      StatusVersion: cardinal;
      BandOutputPort:  PortType;
      (* TLPTBaseAddress -- an I/O port address, never a handle. This field
        and tKeyerPortHandle below were the two that made the mistyping
        VISIBLE, because logradio names LCLType and so got a 64-bit THandle
        where uIO had a 32-bit one. See the type's note in VC.pas. *)
      tBandOutputPortBaseAddress: TLPTBaseAddress;
      FrequencyAdder:  longint;
      FT1000MPCWReverse: boolean;
      CWByCAT:         boolean;                    // ny4i 4.44.5
      CWSpeedSync:     boolean;
      CWByCAT_Sending: boolean;                    // ny4i Issue 129
      // True once a poll has actually SEEN this radio transmitting since the
      // current CW-by-CAT message was handed over.  uRadioPolling treats
      // "TX off" as end-of-message, which races the radio: the keyer abort we
      // send first is 'KY <abort>;RX;' -- it puts the radio in RECEIVE -- and the
      // message follows within milliseconds, before the rig has keyed up.  A
      // poll landing in that gap sees TX off and declares a message finished
      // that has not started.  Requiring a TX-ON sighting first closes it.
      // Radios that cannot report TX status (no rcReadTXStatus) never set this
      // and fall back to tmrCWByCAT, which is what they already relied on.
      CWByCAT_SawTX: boolean;
      CATSerialLock:   TRTLCriticalSection;        // serialize a poll cycle vs a CW-by-CAT write on this radio's serial port
      UseHamLib:       boolean;
      WideCWFilter:    boolean;
      IcomFilterByte:  byte;
      IDCharacter:     AnsiChar;
      IPAddress:       str50;
      NetworkUsername: str50;  // Network radio username (Icom CI-V/IP, Kenwood TS-890, etc.) -- Issue #904
      NetworkPassword: str50;  // Network radio password -- Issue #904
      IcomDataModeID: Byte;        // Icom data sub-mode: 1=D1 (default), 2=D2, 3=D3
      CWByCATBuffer:   string;                  // ny4i 4.44.5
      //    PartialRadioResponse: string;
      PollingEnable:   boolean;
      // Auto-info level this radio should run at, 0 = off.  Owned by
      // Preferences (the radio library), rendered into 'RADIO n AUTO INFO'.
      // Handed to the driver through ApplyAutoInfoLevel, because what a level
      // MEANS is the radio's business -- an Elecraft AI2 and a K4 AI5 are not
      // the same thing and this record must not know the difference.
      AutoInfoLevel:   integer;
      (* This radio's FREQUENCY POLL RATE, in ms, from its definition
        (TRadioDefinition.FrequencyPollRate, issue 235 step 3). Assigned by
        uRadioConfigApply.ApplyRadioToSlot before the radio is rebuilt, read
        by the polling thread. May be 0 in a slot the applier never reached,
        so every reader goes through uRadioConfigStore.ClampFrequencyPollRate. *)
      FrequencyPollRate: integer;
      { TWO FIELDS FOR ONE FACT, which is why so much of this unit was spent
        reconciling them.

        A radio with an enum member set RadioModel and left FactoryId empty; a
        string-id radio (RegisterRadioById) set FactoryId and left RadioModel
        at NoInterfacedRadio. So 'no radio configured' was not RadioModel =
        NoInterfacedRadio -- it was that AND FactoryId = '' -- and every site
        that asked which radio this is had to know the rule.

        RadioId below is the single answer. Prefer it: the registry is keyed by
        id and has an ...Id form of every lookup, so a caller never needs to
        know which of the two fields carried the identity. RadioModel is kept
        because uCFG still parses 'RADIO ONE MODEL =' into it by writing the
        enum ordinal through a pointer, and uCAT still puts Ord(model) in its
        combo item data. Those are the last two, and when they are gone the
        field goes with them. }
      RadioModel:      InterfacedRadioType;
      FactoryId:       Str50;   // non-empty => a string-id factory radio (RadioModel is NoInterfacedRadio)
      RadioBaudRate:   cardinal;
      RadioNumberBits: integer;
      RadioStopBits:   integer;
      RadioKeyerStopBits: integer;
      RadioParity:     ParityType;
      SerialFormat:    Str50;   // 'RADIO n SERIAL FORMAT' ('8N2'); '' = use the
                                // radio's registered defaults (SerialParamsFor)
      RadioTCPPort:    integer;
      ReceiverAddress: integer; { Used for Icom interfaces }

      tCATPortType:   PortType;

      (* THE CAT PORT'S DEVICE NAME -- 'COM7', '/dev/ttyUSB0' -- or '' when
        nothing has supplied one, which is every station until the store does.

        IT SITS BESIDE THE ORDINAL RATHER THAN REPLACING IT, deliberately:
        43 sites ask tCATPortType only WHAT KIND of port this is, and those
        keep working unchanged.  Only the four sites that ask WHICH port read
        this, through uPortAddress.EffectiveDeviceName.  Step 1 of
        docs\PORT_IDENTITY_PLAN.md; the ordinal goes at step 6. *)
      tCATPortName:   string;

      tKeyerPort:       PortType;

      // The CW keyer's port, same rule as tCATPortName above.
      tKeyerPortName:   string;
      (* THE LPT BASE ADDRESS, and since 2026-09-07 only that.

        It used to hold a COM handle as well, for a serial keyer, so one field
        meant two unrelated things depending on tKeyerPort -- an LPT port
        address for the parallel arms and a file handle for the serial ones. A
        serial keyer's port is tKeyerSerialPort below. *)
      (* NOT A HANDLE EITHER, despite the name -- it holds LPTBaseAA[port].
        The name is left alone on purpose: renaming it touches MainUnit's
        keying paths and logk1ea, and that is a separate change from fixing
        the width. *)
      tKeyerPortHandle: TLPTBaseAddress;

      (* THE SERIAL KEYER'S PORT, nil unless tKeyerPort is a serial one.

        The CW and PTT lines are driven through this -- SetDTR / SetRTS -- and
        the object is owned by CPUKeyer.SerialPortObject, not by the radio: two
        radios may nominate the same keyer port.

        OR IT IS LENT BY A RADIO (issue #427): when the keyer port is a radio's
        own CAT port, this is that radio's TSerialPort
        (TFactoryRadioBase.LentSerialLinkPort) and the radio owns it -- see
        AttachKeyerToCATPort. Either way the holder never frees it. *)
      tKeyerSerialPort: TSerialPort;

      (* TRUE WHILE A CAT TX HAS BEEN SENT TO THIS RADIO BY tPTTVIACATForRadio
        AND NO RX YET. The RX is sent when this is set even if the mode rule
        would refuse it now -- a mode change in the middle of a transmission
        must not strand the rig in TX -- and is not sent when it is clear and
        the rule refuses. See CATPTTAllowed. *)
      CATPTTKeyed: boolean;

      (* WHAT RAISED PTT IS WHAT DROPS IT (issue 547). The line and the port
        object PTT went up on, written by DrivePTTLine and by nothing else;
        cklNone when no PTT line is up. Dropping it uses THESE, not the
        settings, which may have changed since. The port is never dereferenced
        after it is freed: ReleaseHeldLinesOn is called before. *)
      PTTHeldLine: TCWKeyingLine;
      PTTHeldPort: TSerialPort;
      (* MainUnit.PTTOn raised PTT here by a CAT TX, so PTTOff owes the RX. Not
        CATPTTKeyed, which a TCI client's or WSJT-X's TX sets as well. *)
      PTTHeldByCAT: boolean;
      (* MainUnit.PTTOn was for this radio and PTTOff has not been since: PTTOff
        looks here too when another radio is active by then. *)
      PTTRaisedHere: boolean;

      (* THE SAME FOR THE KEY: the line and port the key went down on, and the
        level that puts it up again. Written by KeyCWLine / ReleaseCWLine. *)
      CWHeldLine: TCWKeyingLine;
      CWHeldPort: TSerialPort;
      CWHeldUpLevel: boolean;

      tr4w_keyer_rts_state: tr4w_RTSDTRType; //keyer RTS
      tr4w_keyer_DTR_state: tr4w_RTSDTRType; //keyer DTR
      tr4w_cat_rts_state:   tr4w_RTSDTRType; //CAT RTS
      tr4w_cat_dtr_state:   tr4w_RTSDTRType; //CAT DTR

      tYaesuFreq5Bytes: array[0..4] of byte;


      tIcom6Bytes: array[0..5] of byte;
      tIcom7Bytes: array[0..6] of byte; //ny4i  // 4.44.5
      tIcom11Bytes: array[0..10] of byte; //ny4i
      tIcomFilterWidth: integer;


      CommandPause: integer;
      nextExtendedMode : ExtendedModeType;
      tmrCWByCAT: TTimer;
      EventHandlers : TEventHandlers;
      function  CheckAutoCallTerminate: boolean;
      function DeleteLastCWCharacter: boolean;
      procedure PutRadioIntoSplit;
      procedure PutRadioOutOfSplit;
      // The VFO letter a split transmit frequency is written to: the radio's
      // own answer (TFactoryRadioBase.SplitTransmitVFO), 'B' with no radio.
      function SplitTransmitVFOLetter: char;
      // Split on, transmitting on the VFO named by that letter.  Take the letter
      // ONCE and pass the same one to SetRadioFreq and here, so an A/B press
      // between the two calls cannot split them.
      procedure PutRadioIntoSplitTransmittingOn(VFOLetter: char);
     { procedure SendIcomExtendedVFO(bVFO: boolean);
     }
      function MemoryKeyer(mem: integer): boolean;
     // procedure SendIcomClearRITCommand;
    //  function CalculateIcomFilterWidth: integer;
      function HasCapability(cap: TRadioCapability): boolean;
      procedure SetRadioCWSpeed(speed: longint);
      procedure SetRadioFreq(Freq: longint; Mode: ModeType; VFO: char); overload;
      procedure SetRadioFreq(Freq: longint; Mode: ModeType; VFO: char; extendedMode: ExtendedModeType); overload;
      // Hand a newly built factory radio everything it needs to own about
      // itself, in ONE place.  Call immediately after construction and BEFORE
      // Connect: the drivers re-key their logger from rigLabel during
      // Initialize, which runs on the reading thread once Connect starts.
      { WHICH RADIO THIS SLOT IS, as the registry's own id, or '' for none.
        The one identity: see the note on RadioModel/FactoryId above. }
      function RadioId: string;
      procedure AdoptFactoryObject;

      (* WHAT KIND OF PORT EACH LINK IS ON -- ask these, not the ordinal.

        `CATPortKind = pkSerial` is FALSE for a radio on /dev/ttyUSB0,
        because a device node has no ordinal.  These consider the name as
        well, so a real port is never reported as absent.  See
        uPortAddress.PortKindOf and docs/PORT_IDENTITY_PLAN.md. *)
      function CATPortKind: TPortKind;
      function KeyerPortKind: TPortKind;
      procedure SetUpRadioInterface;
      // Stops the polling thread and frees the factory object, leaving the slot
      // genuinely empty.  Split out of SetUpRadioInterface because CLEARING a
      // slot needs exactly this and nothing else -- see the call in
      // CheckAndInitializePorts_ForThisRadio.
      //
      // AProgramExit: the program is closing, not the radio being replaced.
      // The only difference is the panadapter -- DETACHED, not closed, so the
      // saved layout still says it was open and it comes back next run.
      procedure ShutDownRadioInterface(const AProgramExit: Boolean = False);
      // Starts uRadioPolling.BeginPolling for this radio.  The ONE place that
      // does it, so the flag-before-thread rule (PollingThreadRunning) is
      // written once; CheckAndInitializePorts_ForThisRadio and the unit tests
      // both come through here.
      procedure StartPollingThread;
      procedure StopSendingCW;
      //    procedure StartNextPoll;
      //    function TimeToGiveUp: boolean;
      procedure UpdateBandOutputInfo(Band: BandType; Mode: ModeType);

      procedure ResolveSerialFrameSettings;
      // Dumps this radio's operator-settable configuration to the log at DEBUG.
      // Called before anything can bail out, so a radio that is NOT set up still
      // says so and says why.
      procedure LogRadioConfiguration;
      procedure CheckAndInitializePorts_ForThisRadio;
      procedure EnableCWBYCATTimer(ms: integer);
      procedure AddTimeToCWByCATTimer(ms: integer);

      //    property fddd;
   end;
   RadioPtr = ^RadioObject;

var
   IcomResponseTimeout:    integer;
   // newIcomResponseTimeout is the target of the "ICOM RESPONSE TIMEOUT"
   // config command (uCFG.pas CommandsArray takes its address), so it is live
   // even though no radio code reads it.  cmdIcomResponseTimeout,
   // newIcomResponseTimeoutAuto and icomCIVTransceiveEnable are GONE: they
   // configured the deleted per-model Icom poller and had no reader left.
   newIcomResponseTimeout: integer = 60;

   Radio1:           RadioObject;
   Radio2:           RadioObject;
   //  RITCommandTimeStamp              : Cardinal {TimeRecord};
   ActiveRadioPtr:   RadioPtr = @Radio1;
   InActiveRadioPtr: RadioPtr = @Radio2;
   // RadioSupportsCWByCAT / RadioSupportsCWSpeedSync / RadioSupportsPlayDVK are
   // GONE.  They were hand-maintained model lists competing with the registry's
   // rcCWByCAT / rcCWSpeedSync / rcPlayDVK, and two sources of truth for "can
   // this radio do X" is a bug generator: it produced the Q9 CW-by-CAT split,
   // and the same style of list in this file silently omitted the KX3 from the
   // Elecraft prosign table.  Ask the radio instead -- RadioObject.HasCapability.
   // The equivalence is pinned by test/unit/uTestRadioSupportsCaps.pas, which
   // still carries all three legacy sets transcribed independently.
   // The manufacturer/transport taxonomy sets (ICOMRadios, KenwoodRadios,
   // YaesuRadios, HamLibONLYRadios) are RETIRED.  The registry answers those
   // questions now: uRadioRegistry.IsHamLibOnly (native = registered),
   // uRadioRegistry.ManufacturerOf (first word of the display name), and the
   // legacy table's own rt field for protocol grouping.

type
   RigType = (rtUnknown, rtICOM, rtKenwood, rtYaesu1, rtYaesu2, rtYaesu3, rtYaesu4, rtJST, rtOrion, rtHamlib);

   BaudRateType = (BR1200, BR2400, BR4800, BR9600, BR19200, BR38400, BR57600, BR115200);
{
const
  Baud_Rate_Array                       : array[BaudRateType] of integer =
    (
    1200, 2400, 4800, 9600, 19200, 38400, 57600 , 115200
    );
}
// RadioParametersArray STAYS, and is not dead code.  Nothing in the running
// program reads it any more -- but test/unit/uTestIcomRegistry.pas does, as the
// ORACLE for the Icom migration: it builds each Icom through the registry and
// compares its CI-V address against RadioParametersArray[m].RA, so a mistake in
// the 28 hand-transcribed addresses fails a test instead of looking like a bad
// cable.  Deleting the table would delete the proof.  It goes when that test
// does, and not before.  To ADD a radio, do not touch this table -- it is no
// longer a registry.  Read docs/ADDING_A_RADIO.md.
type
   TRadioParameters = record
      //    Name: PChar;
      br:   BaudRateType; //Baud Rate
      p:    byte; //Polling
      c:    byte; //ShiftInCQMode
      s:    byte; //ShiftInSPMode
      t:    byte; //PTTViaCommand
      RA:   byte; //ReceiverAddress
      SW:   byte; //Swap
      SFOC: byte; //SetFreqOpCode
      SMOC: byte; //SetModeOpCode
      SPOC: byte; //SetPTTOpCode
      RX:   byte; //RXOpCode
      TX:   byte; //TXOpCode
      mb:   byte; //PositionOfModeByte

      CW:   byte; //CWLOpCode
      //    CWU: Byte; //CWLOpCode
      LSB:  byte; //LSBOpCode
      USB:  byte; //USBOpCode
      FM:   byte; //FMOpCode
      AM:   byte; //AMOpCode
      DIGL: byte; //DigLOpCode
      DIGU: byte; //DigUOpCode

      hamlibID: integer;
      rt: RigType;
   end;

//const
//  YaesuReplyRigs                        : array[0..1] of InterfacedRadioType = (FT857, FT897);
{ RadioParametersArray LIVED HERE AND IS GONE (2026-08-28).

  A 101-row array[InterfacedRadioType] of the D7 program's per-model radio
  parameters. NOTHING in the running program had read it for months -- every
  reference left in src is a comment -- but because it was indexed by the enum,
  the COMPILER demanded a row for every radio anyone added, and the unit tests
  then compared the new radio against a row someone had just invented for it.

  That is a second, competing definition of what a radio is, which is the exact
  shape of the defect found the same day: the sibling name table had drifted one
  position from the enum and four Kenwoods had been selecting the wrong driver.

  The factory is the definition now. The tests that used this ask the factory
  instead -- whether a radio BEHAVES as CI-V (r is TIcomRadio) rather than what
  a table said it was, and whether the address the driver sets matches the one
  its registration declares, which is an invariant between two live things
  rather than a comparison against a copy.

  NY4I, 2026-08-28: "if I wanna add a new radio, the only thing I really need
  to do is add a new radio factory class." }

{ InterfacedRadioTypeSA LIVED HERE AND IS GONE (2026-08-28).

  It was an array[InterfacedRadioType] of the name each model is written as in
  tr4w.ini, maintained by hand beside the enum in VC.pas -- two copies of one
  list, which drifted exactly as CLAUDE.md warns. It was missing TS140 and
  carried a TS530 the enum never had, so from that point on it was off by one:
  a config saying TS440 selected the TS-140 driver, TS450 selected the TS-440,
  and TS140 could not be selected at all. Nothing failed; the names simply
  lined up against the wrong radios.

  The factory owns this now -- uRadioRegistry.RadioTypeToken builds the token
  from the enum itself, so it cannot fall out of step, and the few models the
  file spells differently declare that with MarkConfigToken. Adding a radio no
  longer requires touching this unit at all, which was the point (NY4I). }


 {
    const
    Radio_Type_Array: array[InterfacedRadioType] of PChar = (
    'NONE',
    'K2',
    'TS850',
    'FT100',
    'FT450',
    'FT736R',
    'FT767',
    'FT817',
    'FT818',
    'FT840',
    'FT847',
    'FT857',
    'FT890',
    'FT897',
    'FT900',
    'FT920',
    'FT950',
    'FT990',
    'FT1000',
    'FT1000MP',
    'FT2000',
    'FTDX9000',
    'IC706',
    'IC706II',
    'IC706IIG',
    'IC707',
    'IC718',
    'IC725',
    'IC726',
    'IC728',
    'IC729',
    'IC735',
    'IC736',
    'IC737',
    'IC738',
    'IC746',
    'IC746PRO',
    'IC756',
    'IC756PRO',
    'IC756PROII',
    'IC756PROIII',
    'IC761',
    'IC765',
    'IC775',
    'IC781',
    'IC7000',
    'IC7800',
    'OMNI6',
    'JST245',
    'ORION');
}


// Has the radio's status changed since the last poll?
//
// This replaces a raw byte scan over SizeOf(RadioStatusRecord) in
// uRadioPolling.UpdateStatus.  The byte scan worked, and it is not being
// replaced because it was failing -- it is being replaced because it compares
// something other than what it claims to.
//
// WHAT A BYTE SCAN ACTUALLY COMPARES.  RadioStatusRecord's declared fields sit
// in a larger aligned footprint: VFOStatusType packs two longints and six
// one-byte enums, so the compiler pads it, and the two arrays of it multiply
// that padding.  Padding is memory no field owns.  It reads equal today only
// because ClearRadioStatus zeroes the whole record and every later write goes
// through a named field, so the pad bytes are set once and never touched again.
//
// That is a property of today's code, not an invariant.  Give this record a
// managed field -- a string, a dynamic array, an interface -- and Delphi stops
// copying it as a block: `PreviousStatus := CurrentStatus` becomes field-wise,
// the padding in the two records diverges, and the byte scan then reports a
// change on EVERY poll forever.  The symptom is a display and a UDP stream that
// never stop repainting, with nothing in the diff to explain it.
//
// Comparing named fields cannot fail that way, and it is what the routine was
// always trying to express.  test/unit/uTestRadioStatus.pas pins it field by
// field in both directions, so a field added to the record but not added here
// fails a test rather than becoming silently invisible to change detection.
function RadioStatusDiffers(const a, b: RadioStatusRecord): boolean;

// ---------------------------------------------------------------------------
// Coherent status snapshots (a seqlock).
//
// THE PROBLEM.  The polling thread fills CurrentStatus one named field at a
// time and then copies it into FilteredStatus, while the main thread reads
// those records whenever it repaints, logs, or retunes.  There is no
// synchronisation of any kind between the two.
//
// MOST READS ARE SAFE ANYWAY, and it is worth being precise about why rather
// than pretending otherwise: nearly every consumer reads ONE field --
// `.Freq`, `.Mode`, `.Split` -- and a naturally-aligned 32-bit read is atomic
// on x86.  Those cannot tear and gain nothing from a snapshot.
//
// THE READS THAT ARE NOT SAFE are the ones that take several fields and expect
// them to describe the same instant.  uProcessCommand.scExchangeRadios is the
// clearest: it CopyMemory's the whole 160-byte record out of a live one and
// then RETUNES BOTH RADIOS from it, so a copy that straddles a poll can QSY the
// operator to a frequency from one cycle with a mode from another.
//
// HOW IT WORKS.  The writer brackets its whole update -- the CurrentStatus fill
// AND the FilteredStatus copy, which happen back to back on the same thread --
// between BeginStatusPublish and EndStatusPublish.  The version is odd while a
// write is in progress and even when the pair is coherent.  A reader takes the
// version, copies, and takes it again; if it changed or was odd, the copy may
// have straddled a write and is retried.
//
// WHY A SEQLOCK RATHER THAN A LOCK.  There is exactly one writer and it is a
// real-time-ish poll loop; readers must never be able to stall it, and a reader
// that is descheduled must not hold anything.  Readers pay a retry only when
// they genuinely collide.
//
// WHY PARTIAL ADOPTION IS LEGITIMATE HERE.  Converting a reader is opt-in and
// local: a reader that uses ReadRadioStatus gets a coherent snapshot, and one
// that still touches the field directly is exactly as safe as it was before --
// no worse.  That is a property of a seqlock specifically; with a mutex,
// leaving some readers unconverted would be a broken invariant rather than an
// unfinished migration.  So these are being converted where multi-field
// coherence is actually required, not swept through mechanically.
procedure BeginStatusPublish(rig: RadioPtr);
procedure EndStatusPublish(rig: RadioPtr);

// A coherent copy of the settled (filtered) status.  Use this whenever more
// than one field is read and the fields must agree with each other.
function ReadRadioStatus(rig: RadioPtr): RadioStatusRecord;

// The same, for the live (unsettled) status.
function ReadRadioCurrentStatus(rig: RadioPtr): RadioStatusRecord;

(* COPY THE DRIVER'S TX-INHIBIT CONDITION INTO A STATUS RECORD (issue #97).
  The polling thread calls this with the rest of its CurrentStatus fill, so the
  condition rides the same change detection, seqlock and filtering as TXOn.
  A nil radio clears it.  One routine, so the poll loop and the tests copy it
  the same way. *)
procedure CaptureTXInhibit(var aStatus: RadioStatusRecord; aRadio: TFactoryRadioBase);

(* IS THIS RADIO INHIBITED FROM RADIATING, AND WHY -- THE READ FOR THE PROGRAM.

  Issue #97 phase 2 calls this, typically as RadioTXInhibited(ActiveRadioPtr,
  why), to decide whether a key-up deserves a warning.  It names no radio and
  needs no radio-specific code: the radio's own words come back in aReason
  ("TX test mode" from a K4), ready to show.

  READS THE SETTLED STATUS (ReadRadioStatus -> FilteredStatus), the same record
  PTTStatusChanged takes TXOn from, so "is it transmitting" and "will it
  radiate" are answered from one coherent snapshot of one poll.  Main-thread
  safe: the seqlock snapshot, no driver call, no lock on the radio.

  False with aReason '' for a nil rig, an empty slot, a radio that cannot
  report the condition (no rcReportsTXInhibit), and a radio that has not said
  anything since its link came up. *)
function RadioTXInhibited(rig: RadioPtr; out aReason: string): boolean;

// Key or unkey a SPECIFIC radio.  aRadio nil means "whichever is active",
// which is what an operator-driven action wants.
//
// THE EXPLICIT FORM EXISTS BECAUSE A CALLER CAN MEAN A PARTICULAR RADIO.  A
// TCI client addresses a receiver by number -- trx:1,true means radio 2 --
// and the active-radio form keys whatever happens to be active instead, so a
// client working the second radio keys the first.  This is the same lesson as
// CWByCATSend, which was given the radio explicitly for exactly this reason:
// SO2R and the interlock nominate a radio, and assuming the active one is a
// guess dressed as a default.
function tPTTVIACATForRadio(aRadio: RadioPtr; PTTOn: boolean): boolean;
function tPTTVIACAT(PTTOn: boolean): boolean;

(* MAY PTT GO TO THE RADIO AS A CAT COMMAND IN THIS MODE?  Pure.

  NEVER IN CW (NY4I, issue #427): the key line or the radio's break-in keys a
  CW transmission, and a CAT TX; ahead of it put a K4 into transmit with no
  key line at all. Every other mode -- phone, FM, digital -- follows PTT VIA
  COMMANDS and nothing else, because a station playing voice files through a
  sound card in SSB sets that option and relies on it. *)
function CATPTTAllowed(const aMode: ModeType; const aViaCommands: boolean): boolean;

(* THE MODE A CAT PTT FOR THIS RADIO IS KEYING. The active radio (or nil) is
  ActiveMode -- the program's mode, which the operator sets even with no
  radio polled; the other radio is the mode it last reported (its settled
  status), or ActiveMode while it has reported nothing. *)
function CATPTTModeFor(const aRadio: RadioPtr): ModeType;

// Put EVERY radio back into receive.  Call it before anything is torn down.
//
// WHY IT LIVES HERE.  It was first written inside MainUnit's implementation,
// which meant ExitProgram -- in LOGSUBS2, and the place it actually has to be
// called from -- could not see it.  It is about radios; it belongs with them.
//
// UNCONDITIONAL BY DESIGN.  It does not ask who keyed the radio, whether we
// believe it is transmitting, or whether PTT VIA COMMANDS is set: an RX to a
// receiving radio is a no-op, and "we thought it was not transmitting" is
// exactly how a rig gets left on.  It also bypasses tPTTVIACAT, which answers
// only for ActiveRadio -- the second radio can be the one transmitting.
procedure PutAllRadiosIntoReceive;

// THE RADIOS' HALF OF ExitProgram (issue #107).  Every slot goes through
// RadioObject.ShutDownRadioInterface -- interrupt the link, wait for the
// poller, free only a radio whose poller stopped, leak and log an ERROR
// otherwise -- so exit and Reset Radio Ports cannot drift apart again.  Here,
// not in LOGSUBS2, so the unit tests can drive the exit path itself.
procedure ShutDownRadiosForExit(const ARigs: array of RadioPtr);
//function GetRadioFromString(RadioName: ShortString): InterfacedRadioType;
procedure TestRadioInterface;


{ Old style function calls supported here }

{ Works on the radio specified  (Radio1 or Radio2) }

procedure PutRadioIntoSplit(Radio: RadioType);
procedure PutRadioOutOfSplit(Radio: RadioType);
procedure SetRadioFreq(Radio: RadioType; Freq: longint; Mode: ModeType; VFO: char);


{ These work on the ActiveRadio }

//procedure CheckRITKeys;

procedure RITClear;
procedure RITBumpDown;
procedure RITBumpUp;

procedure VFOBumpDown;
procedure VFOBumpUp;

// The Yaesu poll strings that used to close this interface (FT767/FT847/
// FT747GX/FT1000MP/FT100 and the two 847 CAT-enable strings) are GONE.  They
// were the wire vocabulary of the per-model pollers Track E deleted, and after
// that deletion nothing -- in this unit or any other -- referenced them.  The
// Yaesu families own their own framing now: uRadioYaesuBinary.pas,
// uRadioYaesuASCII.pas and the FT-817 group.

(* Drive this radio's PTT line. See the body for why it lives here.
  ON puts up the line the settings name and remembers it; OFF puts down the one
  that is remembered, on the port it is up on (issue 547), and with none the
  one the settings name. Any thread. *)
function DrivePTTLine(const aRadio: RadioPtr; const aOn: boolean): boolean;

(* KEY DOWN on the line CWKeyingLine names, remembered, and KEY UP on exactly
  that line, port and level whatever the settings are by then; with no key down
  the key-up goes to the line the settings name, as it always did. aInverted is
  the radio's keying invert flag. Any thread. *)
procedure KeyCWLine(const aRadio: RadioPtr; const aInverted: boolean);
procedure ReleaseCWLine(const aRadio: RadioPtr; const aInverted: boolean);

(* BEFORE aPort IS FREED OR FORGOTTEN: every key and PTT line held on it goes
  down, and no record of it is left. nil is nothing. *)
procedure ReleaseHeldLinesOn(const aPort: TSerialPort);

(* PUT aRadio's CW LINE AT aLevel -- the line CWKeyingLine names, on whatever
  port object the radio's keyer holds: its own, or the CAT port it borrowed
  (AttachKeyerToCATPort). False, touching nothing, with no port or no CW
  line. The ELECTRICAL level: LOGK1EA.DriveCWLine applies that radio's invert
  before calling. Here, beside DrivePTTLine, so a unit test can drive a recording
  port (issue #446); LOGK1EA's implementation is not reachable from one. *)
function DriveCWLineLevel(const aRadio: RadioPtr; const aLevel: boolean): boolean;

var
   (* THE RADIO tPTTVIACAT LAST SENT A TX TO -- TXON, or WSJT-X -- so that the
     RX goes to it after a radio swap. nil when none is outstanding. *)
   GActiveCATPTTRadio: RadioPtr = nil;

   (* THE RADIO THE CPU KEYER'S MESSAGE IS ON (issue 546) -- the one whose CW
     line and PTT line it drives, decided once, when the message starts, and
     kept until the message has ended and its PTT is down. A radio swap, or
     KeyersSwapped changing, in between does not move the lines.

     WRITTEN BY THE MAIN THREAD, AND ONLY WHILE NO CW THREAD RUNS
     (LOGK1EA.HoldCPUKeyerRadio); the CW thread only reads it. That is what
     makes it safe to read without a lock: tCreateThread comes after the write
     and the next write waits for the thread to have gone. It keeps its value
     after the message, so that Escape can still put that radio's lines down.
     nil until the first message. *)
   CPUKeyerRadio: RadioPtr = nil;

(* THE LEVEL A KEYER LINE RESTS AT, for a line the keyer configures. Pure.
  False for RtsDtr_Nothing (the keyer leaves that line alone, so aLevel is not
  set). ON is high, OFF and PTT are low, and a CW line rests at key-up, which
  is aInvert -- DriveCWLine asserts the key state xor the radio's invert. *)
function KeyerLineIdleLevel(const aState: tr4w_RTSDTRType; const aInvert: boolean;
                            out aLevel: boolean): boolean;

(* WHICH LINE THE CPU KEYER KEYS, from the two line settings. Pure, and the ONE
  statement of the rule: LOGK1EA.DriveCWLine keys the line it names, and the
  main window's CW method cell (TCWKeyerCPU.MethodLabel) names the same line.
  RTS WINS IF BOTH ARE CW -- the original tested DTR and let RTS overwrite it. *)
function CWKeyingLine(const aDtrState, aRtsState: tr4w_RTSDTRType): TCWKeyingLine;

(* THE KEYER LINES AS EVERY [Keyer] LOG LINE STATES THEM (issue #446). Pure.
  'DTR=CW RTS=OFF, CW on DTR' -- the two settings as configured, then the line
  CW actually keys, which is CWKeyingLine's answer and nothing else, so the
  text cannot disagree with DriveCWLine: with both set to CW it says
  'CW on RTS', and with neither 'CW on no line'. *)
function KeyerLinesText(const aDtrState, aRtsState: tr4w_RTSDTRType): string;

(* WHICH PORT OBJECT A KEYER KEYS ON (issue #438), since #427 made it either
  a radio's own CAT port or a separate keyer port. Pure: aCAT1/aCAT2 are the
  ports Radio1/Radio2 lend (nil when they lend none). The answer is decided
  by OBJECT identity -- the object DriveCWLineLevel writes to -- not by name.
  KeyerPortObjectText is the same for aRadio, asked of Radio1 and Radio2;
  main thread only (it asks each radio's factory object). *)
function KeyerPortRoleText(const aKeyerPort: TSerialPort;
                           const aCAT1: TSerialPort; const aName1: string;
                           const aCAT2: TSerialPort; const aName2: string): string;
function KeyerPortObjectText(const aRadio: RadioPtr): string;

(* THE NAME A RADIO'S [<name> config] LOG BLOCK GOES UNDER (issue #439). Pure.
  An empty slot is rendered with NAME = '' (uRadioConfigLegacyMap.
  RenderEmptySlot), so the block used to read '[ config] radio=NONE ...' and
  looked like a second, unconfigured radio. aRadioName when it has one,
  else 'Radio <aSlot>'. *)
function RadioConfigLogLabel(const aRadioName: string; const aSlot: integer): string;

(* A KEYER WHOSE PORT IS A RADIO'S CAT PORT KEYS ON THE RADIO'S OPEN PORT
  (issue #427). True when aRadio's keyer port is the serial CAT link of
  Radio1 or Radio2 -- by NAME, from the configuration. In that case
  aRadio^.tKeyerSerialPort is that radio's lent TSerialPort (nil if the radio
  has not created one yet) and nothing is opened. False otherwise, and the
  caller opens a keyer port of its own as before.

  NEVER A SECOND HANDLE ON THAT PORT: Windows refuses it, and a keyer that
  holds the port first locks CAT out. The keyer's resting levels for the lines
  it configures become the radio's serialDtr / serialRts, so every Connect and
  ReopenSerialPort opens the port with them; a line set to Nothing keeps the
  CAT setting. MAIN THREAD. *)
function AttachKeyerToCATPort(const aRadio: RadioPtr): boolean;

(* AFTER A RADIO IS REBUILT: every serial keyer with no port object borrows
  again (AttachKeyerToCATPort). Opens nothing. Reset Radio Ports rebuilds a
  radio without re-initialising the keyer, so this is what gives a lent port
  back. MAIN THREAD. *)
procedure ReattachKeyersToCATPorts;

(* BEFORE A RADIO IS FREED: clear every keyer reference to the port it lent
  (both radios -- either keyer may have borrowed it). Its Destroy frees the
  object. MAIN THREAD. *)
procedure ForgetKeyerPortsLentBy(const aRadio: TFactoryRadioBase);

(* WHICH STATUS PANEL THIS RIG WRITES.  ONE PLACE, AND IT BELONGS HERE.

  "Which radio is this" is this unit's question -- Radio1 and Radio2 are its
  variables -- and answering it anywhere else would be a second copy of the
  answer.  NOT rig^.tRadioPanelSlot, which is 0 when no radio panel is OPEN: a
  radio that cannot connect is exactly the case where that panel may not be on
  screen, and the status strip must say so anyway.

  A pointer that is neither Radio1 nor Radio2 cannot exist today; it answers
  Radio 1 rather than raising, because a diagnostic message is not worth an
  exception on the polling thread. *)
function RadioStatusOwner(rig: RadioPtr): TStatusOwner;

(* THIS RADIO'S CONDITION, ON BOTH SURFACES THAT SHOW IT, FROM ONE PLACE.

  The main window's status panel for this radio gets "<name>: <condition>"; if
  the radio's own panel is open, its status label gets the SAME condition in the
  panel's short voice.  Two renderings, ONE fact -- and one function, because
  the alternative was every caller posting both and the two spellings being free
  to disagree.  RadioPanelStatusText is the rendering, and it is the same
  routine a panel opened LATER asks, so there is no second wording to keep in
  step.

  TRUE IF THE STATUS ACTUALLY TRAVELLED -- see uPanelUpdate.PostStatusText.  An
  unchanged condition coalesces away and returns False, which is what lets a
  caller beep and raise a notice ONCE per run of failures without keeping a flag
  to remember it by.

  THE CONDITION MUST BE SHORT.  No remedy, no host name, no reason code -- the
  rule and the two bench reports behind it are beside VC.TStatusOwner. *)
function SetRadioStatus(rig: RadioPtr; const aCondition: string): boolean;

(* WHAT THIS RADIO'S OWN PANEL SHOULD SHOW RIGHT NOW.

  A STATUS IS A CONDITION, SO A PANEL READS IT WHEN IT OPENS rather than relying
  on having been open when it changed.  NY4I, 2026-09-26: "i opened radio 2
  window AFTER I stated the program and received the status message. The newly
  opened radio 2 window does not have the AUTH FAILED like radio 1 which was
  open."  A view that is only ever pushed to is blank if it missed the push, and
  that is the same root shape as the stale-banner defect 62e6781b fixed.

  READ FROM uPanelUpdate's CACHE, NOT FROM A FIELD ON THE FORM.  A boolean
  beside a control saying what the control could be asked is
  RadioObject.LinkFailureShown, which was deleted for exactly that.

  A STATUS WITH NO "<name>: " PREFIX IS NOT THIS PANEL'S, AND THAT IS
  DELIBERATE.  The split warning writes the radio's status panel without one,
  because the radio panel already shows split as an INDICATOR (its SPLIT flag)
  and a 34-character sentence does not fit a 100 px label.  Returning empty for
  it keeps a panel opened later showing exactly what an open one shows. *)
function RadioPanelStatusText(rig: RadioPtr): string;

implementation


uses
   uAppStrings,        // SRadioPTTByCATNotSupported (issue 36); no name in it clashes here
   uSettingsModel,     // Settings -- the settings that have left CFGCA
   LogK1EA,
   LogWind,
   MainUnit, uRadioPolling,
   uPanelUpdate,    (* PostStatusText / CurrentStatusText / PostPanelText --
                      a radio's own status panel, and its panel's label *)
   uTelnet,
   LogStuff,
   LogSUBS2,
   LogCW,
   uRadioHamLibDirect,
   uRadioIcomBase,
   uRadioKenwoodLAN,  // Issue #436 -- TKenwoodLAN base (TS-890S / TS-990S)
   uCWFraming,        // per-model CW length/padding rules (shared with the factory)
   uRadioConnectionCheck,  // RadioStartupConnectionMessage -- issue 437; called qualified
   uCWKeyerBase,      // KeyerCAT -- owns the cross-radio CW-by-CAT interlock
   uKeyerState,       // KeyingMayHaveChanged -- the CW method cell re-asks
   uPanadapterForm,   // PanadapterRadioGoingAway -- a window may hold this radio
   uRadioPanelForm;   // RadioPanelsRefreshActive -- the Spectrum button follows the radio

// ---------------------------------------------------------------------------
// IMPLEMENTATION-ONLY SURFACE
//
// These were declared in the interface but nothing outside LOGRADIO referenced
// them.  Narrowing the interface is the point: this unit is the last legacy
// radio unit standing, and every public symbol it keeps is a symbol some future
// change can bind to by accident.
//
// The routines are FORWARD-declared rather than simply moved, because the
// interface declaration was also what let their bodies be called from anywhere
// in this 3,000-line implementation regardless of definition order.  Dropping
// the declaration without `forward` would make call-order load-bearing.
// ---------------------------------------------------------------------------

const
   ICOM_XMIT_SETTINGS   = #$1C;
   ICOM_GET_RIT_FREQ    = #$21;
   ICOM_STATE           = #$1A;
   ICOM_STATE_DATA_MODE = #$06;
   ICOM_PREAMBLE_CODE   = #$FE;

function IntegerToBCD(Value: DWORD): integer; forward;      // ny4i  // 4.44.5
function Integer4ToBCD(Value: DWORD): integer; forward;     // ny4i  // 4.44.5
function ModeTypeToNetMode(mode: ModeType): TRadioMode; forward;
procedure InitRadios; forward;
function GetRadioParameters(Radio: RadioType; RadioInfoString: string;
   var Freq: longint; var Band: BandType; var Mode: ModeType;
   Polling: boolean; Debug: boolean): boolean; forward;

// ---------------------------------------------------------------------------
// Parity ordinal conversion.  Tree.ParityType and the Win32 DCB (which the
// registry's TSerialParams.parity and the factory's serialParity use) disagree
// on the middle ordinals:
//
//     Tree.ParityType:  tNoParity = 0,  EvenParity = 1,  OddParity = 2
//     Win32 / registry:  NOPARITY = 0,  ODDPARITY  = 1,  EVENPARITY = 2
//
// Passing Ord() straight across therefore SWAPS odd and even.  Unobservable
// for as long as every radio ran no-parity, but 'RADIO n SERIAL FORMAT' makes
// parity configurable, so the conversion is now explicit in both directions.
// ---------------------------------------------------------------------------
// NOTE the Tree. qualification throughout: the Windows unit declares ODDPARITY
// and EVENPARITY as INTEGER constants (1 and 2), and Pascal's case-insensitive
// scope resolution makes a bare OddParity/EvenParity here resolve to THOSE, not
// to Tree.ParityType's members -- E2010 at best, a silent wrong ordinal at worst.
function Win32ParityToParityType(w: Byte): ParityType;

begin
   case w of
      uRadioRegistry.PARITY_ODD:  Result := Tree.OddParity;
      uRadioRegistry.PARITY_EVEN: Result := Tree.EvenParity;
   else
      Result := Tree.tNoParity;
   end;
end;

function ParityTypeToWin32(p: ParityType): Byte;
begin
   case p of
      Tree.OddParity:  Result := uRadioRegistry.PARITY_ODD;
      Tree.EvenParity: Result := uRadioRegistry.PARITY_EVEN;
   else
      Result := uRadioRegistry.PARITY_NONE;
   end;
end;



procedure TEventHandlers.OnTimerTick(Sender : TObject);
var callInactive: boolean;
begin
  DebugMsg('TimerTick event fired');
  (* WAS NEVER INITIALISED, so a tick with neither radio sending -- the poller
    had already ended the message -- called BackToInactiveRadioAfterQSO on
    whatever the stack held.  It
    matters more since issue #108: the poller's stop of this timer now runs a
    main-loop turn later, so that tick is more likely. *)
  callInactive := False;
  TTimer(Sender).Enabled := false;
  if IsCWByCATActive(ActiveRadioPtr) then
     begin
     if ActiveRadioPtr.CWByCAT_Sending then
        begin
        ActiveRadioPtr.CWByCAT_Sending := false;
        callInactive := true;
        end;
     end;

  if IsCWByCATActive(InActiveRadioPtr) then
     begin
     if InActiveRadioPtr.CWByCAT_Sending then
        begin
        InActiveRadioPtr.CWByCAT_Sending := false;
        callInactive := true;
        end;
     end;

  if callInactive then
     begin
     BackToInactiveRadioAfterQSO;
     end;
end;

function IntegerToBCD(Value: DWORD): integer;
const
   Dividers: array[1..8] of integer = (1, 10, 100, 1000, 10000, 100000, 1000000, 10000000);
var
   j: integer;
begin
   Result := 0;
   for j := 8 downto 1 do //8 digits
      begin
      Result := (Result shl 4) or ((Value div Dividers[j]) mod 10);
      end;
end;//IntegerToBCD

function Integer4ToBCD(Value: DWORD): integer;
const
   Dividers: array[1..8] of integer = (1, 10, 100, 1000, 10000, 100000, 1000000, 10000000);
var
   j: integer;
begin
   Result := 0;
   for j := 2 downto 1 do //4 digits
      begin
      Result := (Result shl 4) or ((Value div Dividers[j]) mod 10);
      end;
end;//Integer4ToBCD

function ModeTypeToNetMode(mode: ModeType): TRadioMode; // TRadioMode is the Network mode type
begin
{Type TRadioMode = (rmNone,rmCW, rmCWRev, rmLSB, rmUSB, rmFM, rmAM,
                   rmData, rmDataRev, rmFSK, rmFSKRev, rmPSK, rmPSKRev,
                   rmAFSK, rmAFSKRev);
                   }
   case mode of
      CW: Result := rmCW;
      Digital: Result := rmData;
      Phone: Result := rmUSB;
      FM: Result := rmFM;
   else
      // Both / NoMode have no specific radio mode. Without this else the
      // function Result was left UNINITIALIZED -> garbage TRadioMode (often
      // rmData), which made a band change shove the radio into DATA. Return the
      // "none" mode so the caller sends no mode command and the radio keeps its
      // mode. (Use Low(TRadioMode), which is rmNone.)
      Result := Low(TRadioMode);
   end;
 //  ModeType = (CW, Digital, Phone, Both, NoMode, FM); { Use for TR }
           //AM, CW, CW-R, DATA-L, DATA-U, FM, LSB, USB, RTTY, RTTY-R, WBFM
  //ExtendedRadioModeType = (rNoMode, rCW, rLSB, rUSB, rAM, rFM, rRTTY, rRTTY_R, rAFSK, rDATA_U, rDATA_L, rDIGITAL, rCW_R);


end;


//------------------------------------------------------------------------------
procedure LinkToActiveRadio(IntRadioType: InterfacedRadioType;
   SerialPort: PortType);
begin
   if ActiveRadio = RadioOne then
      begin
      //      IntRadioType := Radio1.RadioModel;
      //      SerialPort := Radio1.tCATPortType;
      end
   else
      begin
      //      IntRadioType := Radio2.RadioModel;
      //      SerialPort := Radio2.tCATPortType;
      end;
end;




procedure RITClear;

var
   ActiveNetObj: TFactoryRadioBase;

begin
   if ActiveRadio = RadioOne then
      begin
      ActiveNetObj := Radio1.tFactoryObject
      end
   else
      begin
      ActiveNetObj := Radio2.tFactoryObject;
      end;

   if ActiveNetObj <> nil then
      begin
      ActiveNetObj.RITClear(nrVFOA);
      end
   else
      begin
      // No factory driver -- not connected, or construction was refused.  That
      // is the same situation as having no radio, so doing nothing is correct;
      // it is logged only so a dead RIT key can be told apart from a broken one.
      logger.warn('[RITClear] No radio driver -- RIT clear not sent');
      end;
end;

procedure RITBumpUp;

var
   IntRadioType: InterfacedRadioType;
   ActiveNetObj: TFactoryRadioBase;
//   SerialPort: PortType;

begin
   if ActiveRadio = RadioOne then
      begin
      ActiveNetObj := Radio1.tFactoryObject
      end
   else
      begin
      ActiveNetObj := Radio2.tFactoryObject;
      end;

   if ActiveNetObj <> nil then
      begin
      ActiveNetObj.RITBumpUp;
      end
   else
      begin
      // No factory driver: same as no radio.  See RITClear.
      logger.warn('[RITBumpUp] No radio driver -- RIT bump not sent');
      end;
end;

procedure RITBumpDown;

var
   IntRadioType: InterfacedRadioType;
   ActiveNetObj: TFactoryRadioBase;
//   SerialPort: PortType;

begin
   if ActiveRadio = RadioOne then
      begin
      ActiveNetObj := Radio1.tFactoryObject
      end
   else
      begin
      ActiveNetObj := Radio2.tFactoryObject;
      end;

   if ActiveNetObj <> nil then
      begin
      ActiveNetObj.RITBumpDown;
      end
   else
      begin
      // No factory driver: same as no radio.  See RITClear.
      logger.warn('[RITBumpDown] No radio driver -- RIT bump not sent');
      end;

end;

procedure VFOBumpUp;

var
   ActiveNetObj: TFactoryRadioBase;

begin
   if ActiveRadio = RadioOne then
      begin
      ActiveNetObj := Radio1.tFactoryObject
      end
   else
      begin
      ActiveNetObj := Radio2.tFactoryObject;
      end;

   if ActiveNetObj <> nil then
      begin
      ActiveNetObj.VFOBumpUp(nrVFOA);
      end
   else
      begin
      // No factory driver: same as no radio.  See RITClear.
      logger.warn('[VFOBumpUp] No radio driver -- VFO bump up not sent');
      end;

   // The per-model `case IntRadioType of` that sent 'UP;' here is DELETED.
   // Both branches above delegate to the driver and Exit, so this was only
   // reachable when construction failed -- already a logged ERROR from
   // SetUpRadioInterface.  Each driver's VFOBumpUp owns its own command.
   //
   // This also retires the LAST callers of RadioObject.AddToOutputBuffer,
   // whose (PAnsiChar, length) signature is the shape NY4I wants gone from
   // the main data path: the program should hand around strings and let the
   // transport worry about bytes.
end;

procedure VFOBumpDown;

var
   ActiveNetObj: TFactoryRadioBase;

begin
   if ActiveRadio = RadioOne then
      begin
      ActiveNetObj := Radio1.tFactoryObject
      end
   else
      begin
      ActiveNetObj := Radio2.tFactoryObject;
      end;

   if ActiveNetObj <> nil then
      begin
      ActiveNetObj.VFOBumpDown(nrVFOA);
      end
   else
      begin
      // No factory driver: same as no radio.  See RITClear.
      logger.warn('[VFOBumpDown] No radio driver -- VFO bump down not sent');
      end;

   // The per-model `case IntRadioType of` that sent 'DN;' here is DELETED.
   // Both branches above delegate to the driver and Exit, so this was only
   // reachable when construction failed -- already a logged ERROR from
   // SetUpRadioInterface.  Each driver's VFOBumpDown owns its own command.
   //
   // This also retires the LAST callers of RadioObject.AddToOutputBuffer,
   // whose (PAnsiChar, length) signature is the shape NY4I wants gone from
   // the main data path: the program should hand around strings and let the
   // transport worry about bytes.
end;




function GetRadioParameters(Radio: RadioType; RadioInfoString: string;
   var Freq: longint; var Band: BandType; var Mode: ModeType;
   Polling: boolean; Debug: boolean): boolean;

begin
   //  GetRadioParameters := true;

   case Radio of
      RadioOne:
         begin
         with Radio1 do
            begin
            Freq := FilteredStatus.Freq;
            Band := FilteredStatus.Band;
            Mode := FilteredStatus.Mode;
            GetRadioParameters := {true} FilteredStatus.Freq <> 0; //wli
            end;
         end;

      RadioTwo:
         begin
         with Radio2 do
            begin
            Freq := FilteredStatus.Freq;
            Band := FilteredStatus.Band;
            Mode := FilteredStatus.Mode;
            GetRadioParameters := {true} FilteredStatus.Freq <> 0; //wli
            end;
         end;
      end;
end;

procedure PutRadioIntoSplit(Radio: RadioType);

begin
   case Radio of
      RadioOne:
         begin
         Radio1.PutRadioIntoSplit;
         end;
      RadioTwo:
         begin
         Radio2.PutRadioIntoSplit;
         end;
      end;
end;

procedure PutRadioOutOfSplit(Radio: RadioType);

begin
   case Radio of
      RadioOne:
         begin
         Radio1.PutRadioOutOfSplit;
         end;
      RadioTwo:
         begin
         Radio2.PutRadioOutOfSplit;
         end;
      end;
end;

procedure SetRadioFreq(Radio: RadioType; Freq: longint; Mode: ModeType; VFO: char);

{ Backwards compatable routine to the pre TR680 days }

begin
   case Radio of
      RadioOne:
         begin
         Radio1.SetRadioFreq(Freq, Mode, VFO);
         end;
      RadioTwo:
         begin
         Radio2.SetRadioFreq(Freq, Mode, VFO);
         end;
      end;
end;

(* THE LEGACY CAT PORT IS DELETED (2026-09-08).

  NY4I: "delete any unused legacy code including the CAT port."

  tCATPortHandle was assigned in exactly two places in the whole tree, both
  `:= INVALID_HANDLE_VALUE`, and NOTHING EVER OPENED IT -- there was no
  CreateFile, and there has been none since the legacy radio path was deleted
  on 2026-08-02. Every radio's serial link belongs to its factory driver.

  So everything that hung off it was inert: WriteToCATPort's WriteFile always
  failed, a bare `except` swallowed the failure, and the caller got a result
  computed from an UNINITIALISED lpNumberOfBytesWritten. WriteBufferToCATPort
  and SetK3ExtendedCommandMode (which had no caller of its own) went the same
  way, and so did the paddle/foot-switch-over-control-port path, which read
  modem status from the same never-open handle. *)

// Effective data bits / parity / stop bits for this connection, in priority:
//   1. 'RADIO n SERIAL FORMAT' (e.g. 8N2) when configured and valid;
//   2. else the radio's registered defaults (uRadioRegistry.SerialParamsFor) --
//      the same values the dialog shows when the model is picked;
//   3. else (an unregistered, HamLib-only model) 8-N-2 -- exactly what the old
//      hardcoded test produced for those models.
//
// This replaces `if RadioModel in [IC78..IC9700, FT100, Orion] then 1 else 2`,
// which ran on EVERY connect and so silently clobbered any configured stop
// bits -- and disagreed with the radio's own documentation in one case: the
// Omni VI (Model 563 manual section 5.2: 1 stop bit) sits outside the range
// and was forced to 2.  The registered default now takes effect.
// The BAUD RATE is deliberately not touched here: it has been config-driven
// ('RADIO n BAUD RATE') all along.
procedure RadioObject.ResolveSerialFrameSettings;
var
   db, par, sb: Byte;
   sp: uRadioRegistry.TSerialParams;
begin
   if uRadioRegistry.TryParseSerialFormat(string(SerialFormat), db, par, sb) then
      begin
      RadioNumberBits := db;
      RadioParity     := Win32ParityToParityType(par);
      RadioStopBits   := sb;
      Exit;
      end;
   if SerialFormat <> '' then
      begin
      logger.Warn('[%s] SERIAL FORMAT ''%s'' is not valid (expected e.g. 8N2) -- using the radio''s defaults',
         [RadioName, SerialFormat]);
      end;
   if uRadioRegistry.IsRegisteredId(Self.RadioId) then
      begin
      sp := uRadioRegistry.SerialParamsForId(Self.RadioId);
      RadioNumberBits := sp.dataBits;
      RadioParity     := Win32ParityToParityType(sp.parity);
      RadioStopBits   := sp.stopBits;
      end
   else
      begin
      RadioNumberBits := 8;
      RadioParity     := tNoParity;
      RadioStopBits   := 2;
      end;
end;

{ The initializtion of BeginPolling is in this procedure so if we are not using serial ports, it has to be setup somewhere else.}
// Issue: a misconfigured radio used to fail in silence -- no setup, no thread,
// nothing in the log to say which radio the program thought it was driving.
// NY4I 2026-08-02: dump what we believe, at DEBUG, so an operator can compare
// it against what they intended, and so a user bug report carries it.
procedure RadioObject.LogRadioConfiguration;
var
   what:   string;
   how:    string;
   parity: string;
   blockName: string;
   slotNumber: integer;

   function OrElse(const s, fallback: string): string;
   begin
      if s = '' then
         begin
         Result := fallback;
         end
      else
         begin
         Result := s;
         end;
   end;

begin
   // No IsEnabledFor guard: logger.Debug already no-ops below DEBUG, and this
   // runs twice at startup (and on Reset Radio Ports), so the string building
   // is not worth a level test that could go stale.

   (* UNDER WHICH NAME (issue #439): an empty slot has NAME = '', and the
     block read '[ config] radio=NONE ...' -- a second radio that is not
     there. Name the slot instead, and say an empty slot in ONE line: it is
     still worth saying (it is how a configured IC-7100 that came up as NONE
     was seen, uCFG.pas), but its polling and credential lines are noise. *)
   if @Self = @Radio2 then
      begin
      slotNumber := 2;
      end
   else
      begin
      slotNumber := 1;
      end;
   blockName := RadioConfigLogLabel(string(Self.RadioName), slotNumber);

   if (Self.RadioId = '') and (Self.FactoryId = '') then
      begin
      logger.Debug('[%s config] radio=NONE: no radio is configured in this slot',
                   [blockName]);
      Exit;
      end;

   // WHICH radio.  A string-id radio has NO enum member, so report whichever
   // actually identifies it -- that distinction is what hid the TCI bug.
   if Self.FactoryId <> '' then
      begin
      what := 'factory-id ' + string(Self.FactoryId) + ' (' +
              uRadioRegistry.DisplayNameId(string(Self.FactoryId)) + ')';
      end
   else
      begin
      what := uRadioRegistry.DisplayNameId(Self.RadioId);
      end;

   // HOW it is wired.
   if Self.UseHamLib then
      begin
      how := Format('HamLib (rig_model %d)', [Self.HamLibID]);
      end
   else if Self.CATPortKind = pkNetwork then
      begin
      how := Format('network %s:%d', [string(Self.IPAddress), Self.RadioTCPPort]);
      end
   else if Self.CATPortKind = pkNone then
      begin
      how := 'NO PORT SET';
      end
   else
      begin
      case Self.RadioParity of
         Tree.OddParity:   parity := 'O';
         Tree.EvenParity:  parity := 'E';
      else
         parity := 'N';
      end;
      how := Format('COM%d %d baud %d%s%d',
                    [Ord(Self.tCATPortType), Self.RadioBaudRate,
                     Self.RadioNumberBits, parity, Self.RadioStopBits]);
      end;

   logger.Debug('[%s config] radio=%s  connection=%s',
                [blockName, what, how]);
   logger.Debug('[%s config] polling=%s  CW-speed-sync=%s  serial-format=%s  startup-command=%s',
                [blockName,
                 BoolToStr(Self.PollingEnable, True),
                 BoolToStr(Self.CWSpeedSync, True),
                 OrElse(string(Self.SerialFormat), '(radio default)'),
                 OrElse(string(Self.StartupCommand), '(none)')]);
   // Credentials: report only WHETHER one is set, never the value.
   logger.Debug('[%s config] network-username=%s  Icom-data-mode=D%d',
                [blockName,
                 OrElse(string(Self.NetworkUsername), '(none)'),
                 Self.IcomDataModeID]);
end;

procedure RadioObject.CheckAndInitializePorts_ForThisRadio;
begin
   LogRadioConfiguration;
   // Reset data-mode capability for this connection: assume no data mode until
   // the radio proves it by answering a valid $1A06. This lets an old Icom put
   // on a slot previously held by a data-mode radio commit its mode via $04.
   // "No radio configured" is RadioId = "", and that is the whole test now.
   // It used to be two conditions -- the enum AND FactoryId -- because identity
   // lived in two fields, and testing the enum alone silently skipped setup for
   // every string-id radio: no SetUpRadioInterface, no polling thread, and not
   // one line in the log to say why.  TCI was the first such radio, so that path
   // went unexercised until 2026-08-02.  One identity, one test, no rule to know.
   if Self.RadioId = '' then
      begin
      // "No radio configured" must also mean "STOP whatever was here".  A
      // profile that CLEARS a slot lands exactly here, and returning early
      // skipped SetUpRadioInterface -- the only thing that frees the old
      // factory object and stops its polling thread.  NY4I switched from the
      // K4/K3 profile to a K4-only one and the K3 kept polling from 14:16:56
      // until the program closed at 14:22:10, so the main window went on
      // showing its frequency (2026-08-08).
      Self.ShutDownRadioInterface;
      ClearRadioStatus(@Self);
      (* The keyer port this radio lent is gone: the CW method may differ. *)
      NoteKeyingMayHaveChanged;
      Exit;
      end;
   ResolveSerialFrameSettings;
   SetUpRadioInterface;
   (* A keyer on this radio's CAT port lost its lent port in the shutdown
     above; the new radio lends its own (issue #427). *)
   ReattachKeyersToCATPorts;

   { Was `(tCATPortHandle <> INVALID_HANDLE_VALUE) or (tFactoryObject <>
     nil)`. The first half could never be true -- see the note further down --
     so a radio with no factory object never started a polling thread, and
     still does not. }
   if Self.tFactoryObject <> nil then
      begin
      if PollingEnable then
         begin
         StartPollingThread;
         end;
      end;

   (* A new radio: new capabilities (rcCWByCAT) and a new keyer port, lent or
     opened -- the CW method cell asks ActiveCWKeyer again. *)
   NoteKeyingMayHaveChanged;
end;

procedure RadioObject.StartPollingThread;
begin
   tPollCount := -1;
   (* BEFORE the thread exists, deliberately -- see the field. *)
   PollingThreadRunning := True;
   tRadioInterfaceThreadHandle :=
      tCreateThread(BeginPolling, tRadioInterfaceThreadID, False, @Self);
   if not ThreadStarted(tRadioInterfaceThreadHandle) then
      begin
      (* Nothing will ever clear the flag if nothing ever ran. *)
      PollingThreadRunning := False;
      end;
   logger.Info('Created Radio %s thread with threadid of %u',[Self.RadioName, PtrUInt(tRadioInterfaceThreadID)] );
end;

function FrequencyFromFourBytes(FreqStr: string): longint;

var
   F1, F2, F3: longint;

begin
   F1 := Ord(FreqStr[1]);
   F1 := F1 * 256 * 256 * 256;
   F2 := Ord(FreqStr[2]);
   F2 := F2 * 256 * 256;
   F3 := Ord(FreqStr[3]);
   F3 := F3 * 256;
   FrequencyFromFourBytes := F1 + F2 + F3 + Ord(FreqStr[4]);
end;

//------------------------------------------------------------------------------
 //------------------------------------------------------------------------------
//---------------------------------------------------------------------------
function RadioObject.MemoryKeyer(mem: integer): boolean;
begin
   // The per-model `case RadioModel of` that played DVK memories here is DELETED
   // (2026-07-31): every selectable model has a factory driver, so it was the
   // silent fallback for a construction failure, which SetUpRadioInterface now
   // reports as an ERROR.  Each driver's MemoryKeyer owns its own commands.
   if Self.tFactoryObject <> nil then
      begin
      Result := Self.tFactoryObject.MemoryKeyer(mem);
      Exit;
      end;

   // No factory object: the radio is misconfigured (already logged at setup).
   // True is the answer the deleted code gave for "nothing was keyed" -- both
   // its unsupported-radio guard and its else arm returned True -- so callers
   // see no change.
   logger.Warn('[MemoryKeyer] No factory driver for this radio; memory %d not played', [mem]);
   Result := True;
end;


procedure RadioObject.PutRadioIntoSplit;

begin
   //TLogger.GetInstance.Debug(Format('      In PutRadioIntoSplit: %s',[RadioName]));
   // The per-model `case RadioModel of` that used to follow is DELETED
   // (2026-07-31).  Every selectable model has a factory driver -- the enum was
   // diffed against the registry and only NoInterfacedRadio is unregistered --
   // so this arm was reachable only when construction failed, which
   // SetUpRadioInterface now reports as an ERROR instead of silently running a
   // second implementation here.  The split commands live in each driver's
   // Split(), where they are per-family and bench-tested.  (Kenwood especially:
   // a bare FR CANCELS SPLIT on a TS-570, which is why the old line wrote
   // 'FR0;FT1;' as ONE command -- a fact now owned by the Kenwood driver.)
   if Self.tFactoryObject <> nil then
      begin
      Self.tFactoryObject.Split(true);
      end;
end;

procedure RadioObject.PutRadioOutOfSplit;

begin
   //TLogger.GetInstance.Debug(Format('      In PutRadioOutOfSplit: %s',[RadioName]));
   // Per-model `case RadioModel of` DELETED -- see PutRadioIntoSplit above for
   // why (every model has a driver; this arm was the silent fallback for a
   // failed construction, which is now an ERROR from SetUpRadioInterface).
   if Self.tFactoryObject <> nil then
      begin
      Self.tFactoryObject.Split(false);
      end;
end;

(* Issue 38.  'B' is what the transmit-frequency entry always wrote, so a slot
  with no radio, and every radio that keeps the base answer, are unchanged. *)
function RadioObject.SplitTransmitVFOLetter: char;
begin
   Result := 'B';
   if Self.tFactoryObject <> nil then
      begin
      if Self.tFactoryObject.SplitTransmitVFO = nrVFOA then
         begin
         Result := 'A';
         end;
      end;
end;

procedure RadioObject.PutRadioIntoSplitTransmittingOn(VFOLetter: char);
begin
   if Self.tFactoryObject = nil then
      begin
      Exit;
      end;
   if VFOLetter = 'A' then
      begin
      Self.tFactoryObject.SplitTransmittingOn(nrVFOA);
      end
   else
      begin
      Self.tFactoryObject.SplitTransmittingOn(nrVFOB);
      end;
end;

procedure RadioObject.EnableCWBYCATTimer(ms: integer);
begin
{ Updating the time in a timer does not work properly. Need to come up up with a better way for that. NY4I
   if Self.tmrCWBYCAT.enabled then
      begin
      // Add the time
      DebugMsg('Adding ' + IntToStr(ms) + ' mS to tmrCWByCAT timer - Interval now = to ' + IntToStr(Self.tmrCWByCAT.interval) + ' mS.');
      Self.tmrCWByCAT.interval := Self.tmrCWByCAT.interval + ms;
      end
   else }
      begin
      logger.trace('Setting tmrCWByCAT timer to %d ms',[ms]);
      Self.tmrCWByCAT.interval := ms;
      Self.tmrCWByCat.enabled := true;
      end;
end;
{-------------------------------------------------------------------------------}
procedure RadioObject.AddTimeToCWByCATTimer(ms: integer);    // ny4i Issue 159 - Added procedure
begin
   if Self.tmrCWBYCAT.enabled then
      begin
      Self.tmrCWByCAT.interval := Self.tmrCWByCAT.interval + ms;
      end
   else
      begin
      DebugMsg('[AddTimerToCWByCATTimer] Trying to add ' + IntToStr(ms) + ' ms but timer is disabled');
      end;
end;

//------------------------------------------------------------------------------
function RadioObject.DeleteLastCWCharacter: boolean;  // ny4i Procedure added Issue149
begin
   Result := false;
   if length(Self.CWByCATBuffer) > 1 then
      begin
      SetLength(Self.CWByCATBuffer,length(Self.CWByCATBuffer)-1); // Remove one byte from end of string
      Result := true;
      end
   else if length(Self.CWByCATBuffer) = 1 then
      begin
      if Copy(Self.CWByCATBuffer,1,1) <> CWByCATBufferTerminator then
         begin
         SetLength(Self.CWByCATBuffer,length(Self.CWByCATBuffer)-1); // Remove one byte from end of string
         Result := true;
         end;
      end;
end;
//------------------------------------------------------------------------------
//------------------------------------------------------------------------------
// CW-by-CAT send.  ONE path for every radio -- the `case rt of` with separate
// Kenwood/Elecraft, Icom and Orion arms is gone.  What differed between them is
// now owned by whoever should own it:
//
//   prosign spellings   uCWFraming.CWProsignFor   (three dialects, unit-tested)
//   length + padding    uCWFraming.CWFrameRuleFor
//   busy-window factor  the frame rule (Icom needs 1.25, the KY radios 1.0)
//   the command itself  the driver's BufferCW/SendCW (KY, CI-V, Orion per-char)
//   two-radio interlock TCWKeyerCAT.EnsureSoleTransmitter
//
// What stays here is the part that is genuinely NOT per-radio: the buffer, the
// terminator/speed-change trigger, and the busy flag -- which must be set
// BEFORE the driver writes, so the poll thread pauses before the command
// reaches the wire.  Set it after and a short message can be stepped on by an
// interleaved IF; poll and never key.
//------------------------------------------------------------------------------
procedure RadioObject.StopSendingCW;
begin
   // Every per-model abort is now in its own driver's StopCW: the Elecraft
   // 'KY <abort>;RX;' (TElecraftSerial, with TK2Radio overriding the abort
   // character), the Kenwood 'KY0;'+'RX;', the Flex 'ZZSS;' and the Icom CI-V
   // $17 $FF.  Nothing here knows what radio it is talking to.
   //
   // The CWIsFactoryOwned test stays and is NOT redundant: it asks "does this
   // driver really key CW", and for a radio that does not, StopCW is a no-op we
   // should skip rather than a command to send.  It also earns its keep as the
   // guard that caught a real bug -- delegating to ANY factory object once
   // swallowed Escape entirely, because most drivers' StopCW was inert and the
   // legacy abort below was never reached (NY4I, K3, 2026-07-31).
   if (Self.tFactoryObject <> nil) and Self.tFactoryObject.CWIsFactoryOwned then
      begin
      Self.tFactoryObject.StopCW;
      end;
end;
//------------------------------------------------------------------------------
function RadioObject.RadioId: string;
begin
   { A string-id radio carries its id directly. An enum radio's id IS its enum
     name -- uRadioRegistry.ModelId is the registry's own RTTI lookup, so the
     two identities cannot drift the way a hand-maintained name table did.
     NoInterfacedRadio has no registration and ModelId answers '', which is
     exactly the "no radio configured" case the callers used to spell out. }
   if Self.FactoryId <> '' then
      begin
      Result := string(Self.FactoryId);
      end
   else
      begin
      Result := uRadioRegistry.ModelId(Self.RadioModel);
      end;
end;

function RadioObject.CATPortKind: TPortKind;
begin
   Result := PortKindOf(Self.tCATPortName, Self.tCATPortType);
end;

function RadioObject.KeyerPortKind: TPortKind;
begin
   Result := PortKindOf(Self.tKeyerPortName, Self.tKeyerPort);
end;

(* PTT BY CAT: SAY ONCE WHAT IS KNOWN ABOUT THIS RADIO (issue 36).

  NY4I's ruling ("Agree with recommend"): when the operator has asked for PTT
  by CAT, a radio that is NOT CONFIRMED to take it gets one log line, and a
  radio KNOWN TO LACK it gets a notice on the main window.  A confirmed radio
  gets nothing.  What kind of report is due is the pure
  uFactoryRadioBase.PTTByCATReportFor; the knowledge is the radio's own
  declaration, never a model test here.

  NOTHING IS REFUSED OR CHANGED.  tPTTVIACATForRadio still sends the command;
  this only tells the operator what the feature matrix says.

  ONCE PER SESSION PER RADIO.  A radio is REBUILT on every Reset Radio Ports and
  every profile save, so without the memory the notice would repeat on each.
  The key is the registry's display name PLUS the knowledge, so the same model
  driven through HamLib (whose generic driver knows nothing, so "not
  confirmed") and then natively (perhaps "known absent") still reports the
  second time.  Two slots holding the same model report once.

  MAIN THREAD ONLY, which is why this is called at SET-UP and not at key-up:
  AdoptFactoryObject runs from SetUpRadioInterface, which startup,
  ApplyProfile and ResetRadioPorts drive on the main thread.  tPTTVIACATForRadio
  is also called from the WSJT-X and TCI server threads, and the unlocked
  memory below would race there. *)
var
   PTTByCATReported: string = '';   // '|<display name>=<knowledge>|' per radio reported

procedure ReportPTTByCATKnowledge(rig: RadioPtr);
var
   ro: TFactoryRadioBase;
   knowledge: TPTTByCATKnowledge;
   report: TPTTByCATReport;
   modelName: string;
   key: string;
begin
   ro := rig^.tFactoryObject;
   if ro = nil then
      begin
      Exit;
      end;
   knowledge := ro.Capabilities.PTTByCAT;
   report := PTTByCATReportFor(knowledge, Settings.Ptt.ViaCommands);
   if report = pbrNothing then
      begin
      Exit;
      end;

   (* The registry's name for the model the operator chose -- not radioModel,
     which a family base may leave as a placeholder ('Icom (legacy CI-V)') and
     which a HamLib driver does not know. *)
   modelName := '';
   if rig^.RadioId <> '' then
      begin
      modelName := uRadioRegistry.DisplayNameId(rig^.RadioId);
      end;
   if (modelName = '') or (modelName = 'Unknown') then
      begin
      modelName := ro.radioModel;
      end;

   key := '|' + modelName + '=' + PTTByCATKnowledgeText(knowledge) + '|';
   if Pos(key, PTTByCATReported) > 0 then
      begin
      Exit;
      end;
   PTTByCATReported := PTTByCATReported + key;

   case report of
      pbrNothing:
         begin
         (* Returned above; stated so the case names every value. *)
         end;
      pbrLogOnly:
         begin
         logger.Info('[%s] PTT via CAT is enabled but not confirmed for %s',
                     [rig^.RadioName, modelName]);
         end;
      pbrNotice:
         begin
         logger.Warn('[%s] PTT via CAT is enabled but %s is known NOT to support it -- ' +
                     'the command is still sent; telling the operator',
                     [rig^.RadioName, modelName]);
         (* The same channel, beep included, as the other radio set-up
           problems (SetRadioConfigurationStatus). *)
         QuickDisplayError(UnicodeFormat(SRadioPTTByCATNotSupported, [modelName]));
         end;
   end;
end;

procedure RadioObject.AdoptFactoryObject;
begin
   // Five construction sites (HamLib, serial x2, network x2) all need the same
   // two facts handed over.  StartupCommand was already duplicated at all five;
   // rigLabel was set at exactly ONE of them -- inside the network branch --
   // which is why every serial radio logged "[]" instead of its name.  One
   // helper so a sixth construction site cannot reintroduce the same gap.
   if Self.tFactoryObject = nil then
      begin
      Exit;
      end;
   Self.tFactoryObject.rigLabel := Self.RadioName;          // e.g. "K3S-15"
   Self.tFactoryObject.StartupCommand := string(Self.StartupCommand);

   // Auto-info, HERE and not in a branch.  It was added next to
   // ApplyDataModeID, which lives inside the NETWORK arm -- so it was never
   // called for a serial radio, and the K3S it was written for silently kept
   // level 0.  That is the exact gap the comment above describes for
   // rigLabel: a fact handed over at one construction site instead of all of
   // them.  Adopt runs before Connect at every site, which is the ordering
   // this needs -- the level has to be known before the driver sends AI.
   Self.tFactoryObject.ApplyAutoInfoLevel(Self.AutoInfoLevel);

   // The transverter offset, for the same reason everything else is handed over
   // here rather than at a construction site. Zero for every radio without one.
   Self.tFactoryObject.FrequencyOffset := Self.FrequencyAdder;

   (* THE CAT PORT'S DEVICE NAME, and this routine is why it is one line.
     Adopt runs before Connect at every construction site, and Connect is
     where the name is read -- so handing it over here reaches all five
     without four factory entry points growing a parameter that is empty at
     every call today.  Empty until the store supplies one; see
     docs/PORT_IDENTITY_PLAN.md step 1. *)
   Self.tFactoryObject.serialPortName := Self.tCATPortName;

   (* PTT by CAT (issue 36): HERE because Adopt is the one routine every
     construction site passes through, on the main thread, before Connect. *)
   ReportPTTByCATKnowledge(@Self);
end;

(* HOW LONG THE POLLING THREAD GETS TO STOP before its radio is leaked rather
  than freed.  Longer than the longest step the thread can be in that
  InterruptLink cannot cut short: a network Connect that had not yet opened
  its socket when the link was interrupted -- Sleep(100) plus the 5000 ms
  ConnectTimeout in TFactoryRadioBase.Connect (uIndyLink's
  INDY_LINK_CONNECT_TIMEOUT_MS; raise this if that is raised).  Every other wait in the loop
  is a slice of 250 ms or less that re-tests PollingStopRequested, and the
  error back-off sleeps 1000.  The old figure, 3000, was shorter than that
  connect, so a Reset Radio Ports while a switched-off network radio was
  mid-reconnect freed it under the thread (issue #104). *)
const
   POLLING_THREAD_STOP_TIMEOUT_MS = 6000;

(* STOP THE POLLER, AND FREE THE RADIO ONLY ONCE IT HAS STOPPED (issue #104).

  This used to wait 3 s, ignore the answer and free the radio anyway, so a
  poller still inside a call on the radio carried on in freed memory.  It runs
  on every rebuild -- Reset Radio Ports, applying or saving a profile -- not
  only at exit.  Now, in order:

  1. PollingStopRequested, which the loop tests at the top of every pass and
     inside its back-off sleep.
  2. ro.InterruptLink: close the radio's link, so a call blocked on it
     returns.  It closes and frees nothing else, because the poller may be
     inside the radio at this moment -- Disconnect would free the reading
     thread under it.
  3. Wait, PUMPING SENT MESSAGES.  The poller used to write LCL controls --
     DisplayCodeSpeed on a CW speed sync was the example -- and on Windows each
     such write is a cross-thread SendMessage that a non-pumping wait
     deadlocks against.  Since issue #108 NO poller path writes a control: it
     publishes state and requests uMainThreadWork jobs.  THE PUMP IS KEPT ANYWAY,
     on purpose: the guard that keeps it that way (uCrashLog.ReportOffMainThread,
     an ERROR) REPORTS a stray write, it does not stop it, so a future one would
     turn a log line into a 6 s stall and a leaked radio.  Pumping costs
     nothing here.  WaitForPollingThreadWithMessages is the routine.
  4. Stopped: Disconnect and Free, as before.  NOT stopped: log an ERROR and
     LEAK the radio on purpose.  A leak is harmless; a use-after-free is not.

  WHY BOUNDED AND NOT FOR EVER.  InterruptLink cannot unblock everything: a
  serial WriteFile is bounded only by its own 30 s write timeout, and a HamLib
  call by HamLib's.  An unbounded wait would freeze the main window for that
  long, or for good if something hangs.

  THE LEAKED THREAD CANNOT BECOME A SECOND POLLER.  The slot's tFactoryObject
  is cleared BEFORE PollingStopRequested is cleared, and pFactoryRadio leaves
  its loop once the slot no longer holds the radio it started with -- so when
  the stuck call finally returns, the old thread finishes its pass and exits
  instead of polling the leaked radio beside the new thread.  What it can still
  do in that last pass is write this slot's status once, and its exit clears
  PollingThreadRunning, which by then may describe the new thread.  Both are
  confined to the case this branch exists for and both are logged. *)
procedure RadioObject.ShutDownRadioInterface(const AProgramExit: Boolean = False);
var
   ro: TFactoryRadioBase;
   pollerStopped: Boolean;
begin
   if Self.tFactoryObject = nil then
      begin
      Exit;
      end;
   ro := Self.tFactoryObject;

   logger.Info('[%s.ShutDownRadioInterface] Stopping polling thread', [Self.RadioName]);
   Self.PollingStopRequested := True;
   (* AN UNKEY QUEUED A MOMENT AGO MUST REACH THE RADIO BEFORE THE LINK IS CUT.
     PutAllRadiosIntoReceive runs just before this on the way out, and a queued
     RX; that is dropped here is a K3 left keyed (the defect that file records).
     Bounded: it ends at once when the queue is empty, and costs the full wait
     only when the link is dead. *)
   ro.FlushSendQueue(DISCONNECT_FLUSH_MS);
   ro.InterruptLink;

   pollerStopped := True;
   if ThreadStarted(Self.tRadioInterfaceThreadHandle) then
      begin
      pollerStopped := WaitForPollingThreadWithMessages(@Self, POLLING_THREAD_STOP_TIMEOUT_MS);
      (* CloseThread releases the handle, not the thread, so it is right on
        both paths: a thread that is still running keeps running. *)
      CloseThread(Self.tRadioInterfaceThreadHandle);
      ClearThread(Self.tRadioInterfaceThreadHandle);
      ClearThread(Self.tRadioInterfaceThreadID);
      end;

   (* A PANADAPTER MAY BE HOLDING THIS RADIO, and it does not own it.

     BEFORE Disconnect and before Free, while the object is still alive: the
     window's teardown calls StopSpectrum, which terminates and JOINS its
     reading thread, and neither is possible against freed memory.

     The comment at the top of SetUpRadioInterface already warns about "the old
     thread accessing freed memory (dangling pointer AV)".  The panadapter is a
     second holder of exactly that kind, added long after that comment was
     written, and it crashed for exactly that reason on 2026-08-26 when NY4I
     switched a K4 profile to FT1000/K3 -- see PanadapterRadioGoingAway.

     AT EXIT THE WINDOW IS DETACHED, NOT CLOSED: closing records visible=False,
     which would stop the panadapter reopening next run. *)
   PanadapterRadioGoingAway(ro, not AProgramExit);

   (* A KEYER MAY BE BORROWING THIS RADIO'S PORT (issue #427), and Destroy frees
     it. Both radios' references go before the radio does -- on the leak path
     too, since the object is no longer this slot's. ReattachKeyersToCATPorts
     gives the rebuilt radio's port back. *)
   ForgetKeyerPortsLentBy(ro);

   (* The slot lets go of the radio BEFORE the stop request is withdrawn --
     see the header: that order is what keeps a leaked poller from resuming. *)
   Self.tFactoryObject := nil;
   if pollerStopped then
      begin
      logger.Info('[%s.ShutDownRadioInterface] Freeing radio object', [Self.RadioName]);
      ro.Disconnect;
      ro.Free;
      end
   else
      begin
      logger.Error('[%s.ShutDownRadioInterface] The polling thread did not stop within %d ms -- ' +
                   'the radio object is deliberately LEAKED, not freed, so that thread cannot ' +
                   'run on freed memory.  It exits when its blocked call returns.',
                   [Self.RadioName, POLLING_THREAD_STOP_TIMEOUT_MS]);
      end;
   Self.PollingStopRequested := False;

   (* THE SLOT'S STATUS DESCRIBED THE RADIO JUST FREED, so it goes with it.
     The status is owned by the SLOT (stoRadio1/stoRadio2), not the radio, and
     only a later SetRadioStatus on that slot ever replaced it -- so a profile
     that leaves the slot EMPTY left "FT1000: Not connected" on the status bar
     for the rest of the session (NY4I, 2026-10-23).  A rebuilt radio posts
     its own condition from SetUpRadioInterface; an empty slot has none. *)
   SetRadioStatus(@Self, '');
end;

(* THE "<name>: " A RADIO'S STATUS CARRIES, IN ONE PLACE, because
  RadioPanelStatusText has to take it off again and a second spelling of it
  would be a second spelling of the whole convention. *)
function RadioStatusPrefix(rig: RadioPtr): string;
begin
   Result := string(rig^.RadioName) + ': ';
end;

function RadioPanelStatusText(rig: RadioPtr): string;
var
   full: string;
   prefix: string;
begin
   Result := '';
   full := CurrentStatusText(RadioStatusOwner(rig));
   prefix := RadioStatusPrefix(rig);

   if Copy(full, 1, Length(prefix)) <> prefix then
      begin
      (* Not this panel's -- see the interface note.  Empty rather than the
        whole sentence, so an open panel and one opened later agree. *)
      Exit;
      end;

   (* UPPER CASE because that is the voice this label has always spoken in
     ("AUTH FAILED"), and because it is a two-word alert beside a red bevel
     rather than a sentence. *)
   Result := UpperCase(Copy(full, Length(prefix) + 1, Length(full)));
end;

const
   (* lblStatus.  The dialog's control id, unchanged: uRadioPolling posts these
     ids and uPanelUpdate's cache is keyed on them. *)
   RADIO_PANEL_STATUS_ID = 130;

function SetRadioStatus(rig: RadioPtr; const aCondition: string): boolean;
var
   status: string;
begin
   if aCondition = '' then
      begin
      (* A CLEARED STATUS IS EMPTY, not a bare "<name>: ".  Blank is what every
        other radio state change shows when it recovers. *)
      status := '';
      end
   else
      begin
      status := RadioStatusPrefix(rig) + aCondition;
      end;

   Result := PostStatusText(RadioStatusOwner(rig), status);

   (* AFTER the status post, so RadioPanelStatusText reads the NEW condition out
     of the cache rather than the one being replaced. *)
   if rig^.tRadioPanelSlot <> 0 then
      begin
      PostPanelText(rig^.tRadioPanelSlot, RADIO_PANEL_STATUS_ID,
                    RadioPanelStatusText(rig));
      end;
end;

(* A RADIO THAT COULD NOT BE SET UP -- ON ITS OWN PANEL, AND IT STAYS THERE.

  THIS IS A CONDITION, NOT AN EVENT.  Nothing about it changes until an operator
  edits the radio, which rebuilds it -- so a message that auto-wipes after 30 s
  tells an operator with a misconfigured rig nothing at all thirty-one seconds
  later, which is what these five sites did through QuickDisplayError.

  THE PANEL SAYS "Not connected" AND NOTHING ELSE; aWhy GOES TO THE NOTICE.
  It used to be "<name>: not connected - could not be created -- check its
  configuration", which is 60-odd characters into a panel a quarter of the
  window wide -- the same overrun NY4I reported for "Auth failed - check
  credentials", and worse.  The reason is WHY rather than WHAT, so it belongs on
  the event channel with the beep: the operator sees it once, in full, at the
  moment it happens, and the panel keeps holding the condition afterwards.

  THE NOTICE IS UNCONDITIONAL, unlike the link-failure path's.  Every one of the
  five callers is reached from radio SET-UP -- startup, Reset Radio Ports, or
  saving a profile -- so it runs once per operator action rather than on a retry
  timer, and suppressing the second one would mean an operator who pressed Reset
  Radio Ports twice got no answer the second time. *)
procedure SetRadioConfigurationStatus(rig: RadioPtr; const aWhy: string);
begin
   SetRadioStatus(rig, 'Not connected');
   (* Beeps, and arms the 30 s wipe: a remedy is an event and expires. *)
   QuickDisplayError(string(rig^.RadioName) + ' not connected - ' + aWhy);
end;

function RadioStatusOwner(rig: RadioPtr): TStatusOwner;
begin
   if rig = @Radio2 then
      begin
      Result := stoRadio2;
      end
   else
      begin
      Result := stoRadio1;
      end;
end;

procedure RadioObject.SetUpRadioInterface;
var
//   TempCardinal: cardinal;
   dwFlagsAndAttributes: DWORD;
   EvtChar: char;
begin
   // If a radio object already exists, stop the polling thread and free it before creating a new one.
   // This prevents the old thread from accessing freed memory (dangling pointer AV).
   Self.ShutDownRadioInterface;

   // INVARIANT: a HamLib-only radio always uses HamLib.  TR4W has no native CAT
   // implementation for these models, so the serial path would start a polling
   // thread that can never read anything.
   //
   // The CAT dialog already forces the flag and greys the checkbox, but that only
   // covers configs that went through the dialog.  'RADIO ONE USE HAMLIB' is a
   // config-file command (uCFG), so a hand-edited .cfg -- or one written before a
   // model became HamLib-only -- can arrive here with the flag clear.
   // Enforce it where the interface is actually chosen, not only where it is edited.
   // "HamLib-only" is now derived from the registry: a real model with no factory
   // registration has no native driver (uRadioRegistry.IsHamLibOnly).
   if uRadioRegistry.IsHamLibOnlyId(Self.RadioId) then
      begin
      if not Self.UseHamLib then
         begin
         logger.Info('[%s.SetUpRadioInterface] Forcing UseHamLib -- this radio has no native CAT support in TR4W',
            [Self.RadioName]);
         Self.UseHamLib := True;
         end;
      end;

   // Check if we should use HamLib Direct (works with both serial and network)
   if Self.UseHamLib then
      begin
      logger.Info('[%s.SetUpRadioInterface] Using HamLib Direct', [Self.RadioName]);

      // Create HamLib Direct radio via factory
      Self.tFactoryObject := TRadioFactory.CreateHamLibDirect(nil);
      // The radio owns its name and startup command from birth;
      // SendStartupCommand fires the latter once the link is actually up.
      Self.AdoptFactoryObject;

      if Self.tFactoryObject <> nil then
         begin
         if Self.tFactoryObject is THamLibDirect then
            begin
            with THamLibDirect(Self.tFactoryObject) do
               begin
               // THE OPERATOR'S OVERRIDE NOW ACTUALLY WORKS.  RADIO n HAMLIB ID
               // has had a config command and a dialog row, but NOTHING read it
               // at connect -- this line always took the table value -- so
               // typing a rig number for a generic HamLib radio was silently
               // ignored and HAMLIBANY always came up as rig_model 1.
               //
               // Honoured for EVERY radio driven through HamLib since
               // 2026-11-17 (NY4I: an IC-7100 driven through HamLib must be
               // able to name its rig_model), not for HAMLIBANY alone. The
               // rule is uRadioRegistry.HamLibModelFor: the operator's value
               // when > 0, else the REGISTRY's per-model default -- every enum
               // registration carries its own, pinned by
               // test/unit/uTestHamLibIDs, because a wrong number does not fail
               // to connect, it makes the rig behave as some OTHER radio. A
               // stale value from an earlier model choice is guarded in the
               // editor, which blanks the box when the radio type changes and
               // shows it whenever the radio is HamLib-driven.
               HamLibModelID := uRadioRegistry.HamLibModelFor(Self.RadioId, Self.HamLibID);
               if (Self.HamLibID > 0) and
                  (Self.HamLibID <> uRadioRegistry.RegisteredHamLibIDId(Self.RadioId)) then
                  begin
                  logger.Info('[%s] HamLib rig_model %d (operator override)',
                              [Self.RadioName, HamLibModelID]);
                  end
               else
                  begin
                  logger.Info('[%s] HamLib rig_model %d (per-model default)',
                              [Self.RadioName, HamLibModelID]);
                  end;

               // Check if using network or serial connection
               if CATPortKind = pkNetwork then
                  begin
                  // Network connection
                  logger.Info('[%s] HamLib via network: %s:%d',
                              [Self.RadioName, Self.IPAddress, Self.RadioTCPPort]);
                  UseIPAddress := True;
                  IPAddress := Self.IPAddress;
                  IPPort := Self.RadioTCPPort;
                  end
               else if CATPortKind = pkSerial then
                  begin
                  // Serial connection
                  COMPortName := EffectiveDeviceName(Self.tCATPortName,
                                                    Self.tCATPortType);
                  BaudRate := Self.RadioBaudRate;
                  logger.Info('[%s] HamLib via serial: %s at %d baud',
                              [Self.RadioName, COMPortName, BaudRate]);
                  UseIPAddress := False;
                  end;

               if Self.ReceiverAddress > 0 then
                  begin
                  CIVAddress := IntToStr(Self.ReceiverAddress);
                  end;
               end;
            end;

         // Connect the radio
         Self.tFactoryObject.Connect;
         logger.Info('[%s.SetUpRadioInterface] HamLib Direct connected', [Self.RadioName]);
         end
      else
         begin
         logger.error('[%s.SetUpRadioInterface] Failed to create HamLib Direct radio', [Self.RadioName]);
         end;
      end
   else if CATPortKind = pkSerial then
      begin
      // Check if we should use modern radio class (e.g., K4, Icom) or legacy serial code
      // A string-id factory radio (no InterfacedRadioType member) takes precedence.
      if (Self.FactoryId <> '') and uRadioRegistry.IsRegisteredId(string(Self.FactoryId)) and
         uRadioRegistry.SupportsSerialId(string(Self.FactoryId)) then
         begin
         logger.Info('[%s.SetUpRadioInterface] Setting up %s serial via factory id: Port=%s, Baud=%d',
                     [Self.RadioName, uRadioRegistry.DisplayNameId(string(Self.FactoryId)),
                      EffectiveDeviceName(tCATPortName, tCATPortType), RadioBaudRate]);
         Self.tFactoryObject := TRadioFactory.CreateRadioSerialById(
            string(Self.FactoryId),
            tCATPortType,
            RadioBaudRate,
            RadioNumberBits,
            RadioStopBits,
            ParityTypeToWin32(RadioParity),   // serialParity is the Win32 value; Ord() would swap odd/even
            tr4w_cat_rts_state = RtsDtr_ON,
            tr4w_cat_dtr_state = RtsDtr_ON
         );
         // The radio owns its name and startup command from birth;
         // SendStartupCommand fires the latter once the link is actually up.
         Self.AdoptFactoryObject;
         if Self.tFactoryObject <> nil then
            begin
            Self.tFactoryObject.Connect;
            end
         else
            begin
            // A factory radio has no legacy fallback -- if the factory could not
            // build it, surface it to the operator and do NOT connect.
            logger.Error('[%s.SetUpRadioInterface] Factory could not create serial radio "%s" (id) -- not connecting',
                        [Self.RadioName, uRadioRegistry.DisplayNameId(string(Self.FactoryId))]);
            SetRadioConfigurationStatus(@Self, 'could not be created -- check its configuration');
            end;
         Self.EventHandlers := EventHandlers;
         Self.tmrCWByCAT := TTimer.Create(nil);
         Self.tmrCWByCAT.Enabled := false;
         Self.tmrCWByCAT.OnTimer := Self.EventHandlers.OnTimerTick;
         with FilteredStatus do
            begin
            Band := NoBand;
            Mode := NoMode;
            Freq := 0;
            end;
         if Self.tFactoryObject <> nil then
            begin
            Self.tFactoryObject.SendStartupCommand;
            end;
         Exit;
         end
      else if uRadioRegistry.IsRegisteredId(Self.RadioId) and
         uRadioRegistry.SupportsSerialId(Self.RadioId) then
         begin
         // Registered serial-capable radio -> build it through the factory.
         logger.Info('[%s.SetUpRadioInterface] Setting up %s serial via factory: Port=%s, Baud=%d, DataBits=%d, Parity=%d, StopBits=%d',
                     [Self.RadioName, uRadioRegistry.DisplayNameId(Self.RadioId),
                      EffectiveDeviceName(tCATPortName, tCATPortType),
                      RadioBaudRate, RadioNumberBits, Ord(RadioParity), RadioStopBits]);
         Self.tFactoryObject := TRadioFactory.CreateRadioSerialById(
            Self.RadioId,
            tCATPortType,
            RadioBaudRate,
            RadioNumberBits,
            RadioStopBits,
            ParityTypeToWin32(RadioParity),   // serialParity is the Win32 value; Ord() would swap odd/even
            tr4w_cat_rts_state = RtsDtr_ON,
            tr4w_cat_dtr_state = RtsDtr_ON
         );
         // The radio owns its name and startup command from birth;
         // SendStartupCommand fires the latter once the link is actually up.
         Self.AdoptFactoryObject;
         if Self.tFactoryObject <> nil then
            begin
            // ASK WHETHER IT WORKED.  Connect's result was discarded and
            // success logged unconditionally, so a port that could not be
            // opened produced "serial radio connected via factory" in the
            // log while the radio was dead -- and the operator, reasonably,
            // went looking anywhere but here (NY4I: COM15 came back
            // "Cannot open (error 5)" and the next line said connected).
            // Connect returns an integer whose meaning is not documented, so
            // ASK THE RADIO instead -- which is the idiom the K4 driver
            // already uses after calling inherited Connect.
            Self.tFactoryObject.Connect;
            if Self.tFactoryObject.IsConnected then
               begin
               logger.Info('[%s.SetUpRadioInterface] %s serial radio connected via factory',
                          [Self.RadioName, uRadioRegistry.DisplayNameId(Self.RadioId)]);
               end
            else
               begin
               logger.Error('[%s.SetUpRadioInterface] %s did NOT connect -- ' +
                            'serial port %d is in use or unavailable',
                            [Self.RadioName, uRadioRegistry.DisplayNameId(Self.RadioId),
                             Ord(tCATPortType)]);
               SetRadioConfigurationStatus(@Self, 'could not open its port');
               end;
            end
         else
            begin
            // A factory radio has no legacy fallback -- if the factory could not
            // build it, surface it to the operator and do NOT connect.
            logger.Error('[%s.SetUpRadioInterface] Factory could not create serial radio "%s" -- not connecting',
                        [Self.RadioName, uRadioRegistry.DisplayNameId(Self.RadioId)]);
            SetRadioConfigurationStatus(@Self, 'could not be created -- check its configuration');
            end;

         // Initialize timer and event handlers — must happen for all radio paths
         Self.EventHandlers := EventHandlers;
         Self.tmrCWByCAT := TTimer.Create(nil);
         Self.tmrCWByCAT.Enabled := false;
         Self.tmrCWByCAT.OnTimer := Self.EventHandlers.OnTimerTick;
         // Reset filtered status
         with FilteredStatus do
            begin
            Band := NoBand;
            Mode := NoMode;
            Freq := 0;
            end;
         // Send startup command if configured
         if Self.tFactoryObject <> nil then
            begin
            Self.tFactoryObject.SendStartupCommand;
            end;
         // Exit to prevent any legacy serial code from executing
         Exit;
         end
      else
         begin
         // NO LEGACY FALLBACK.  This used to open the COM port by hand and let
         // BeginPolling dispatch to a per-model poller in uRadioPolling.  Every
         // selectable radio is now built by the factory (100 registrations; the
         // only enum member without one is NoInterfacedRadio), so reaching here
         // means the operator put a radio on a transport it does not support --
         // a hand-edited .cfg, since the dialog will not offer it.
         //
         // Opening a port we cannot then poll is worse than not opening it: the
         // rig looks connected and silently does nothing.  Fail loudly instead,
         // exactly as the by-id branch above already does.
         logger.Error('[%s.SetUpRadioInterface] %s does not support a serial connection -- not connecting. Check RADIO n TYPE / PORT.',
                      [Self.RadioName, uRadioRegistry.DisplayNameId(Self.RadioId)]);
         SetRadioConfigurationStatus(@Self, 'is not a serial radio -- check its configuration');
         end;
      end
   else if CATPortKind = pkNetwork then
      begin
      // Non-HamLib network radio (e.g., K4, Icom with native network protocol)
      logger.Info('[%s.SetUpRadioInterface] Setting up non-HamLib network radio: IP=%s, Port=%d',
                  [Self.RadioName, Self.IPAddress, Self.RadioTCPPort]);

      // Build the radio through the factory.  A string-id factory radio (no
      // InterfacedRadioType member) takes precedence over the enum gate.
      if (Self.FactoryId <> '') and uRadioRegistry.IsRegisteredId(string(Self.FactoryId)) and
         uRadioRegistry.SupportsNetworkId(string(Self.FactoryId)) then
         begin
         Self.tFactoryObject := TRadioFactory.CreateRadioNetworkById(
            string(Self.FactoryId),
            Self.IPAddress,
            Self.RadioTCPPort
         );
         // The radio owns its name and startup command from birth;
         // SendStartupCommand fires the latter once the link is actually up.
         Self.AdoptFactoryObject;
         logger.Info('[%s] Using %s network protocol (id)', [Self.RadioName, uRadioRegistry.DisplayNameId(string(Self.FactoryId))]);
         end
      else if uRadioRegistry.IsRegisteredId(Self.RadioId) and
         uRadioRegistry.SupportsNetworkId(Self.RadioId) then
         begin
         Self.tFactoryObject := TRadioFactory.CreateRadioNetworkById(
            Self.RadioId,
            Self.IPAddress,
            Self.RadioTCPPort
         );
         // The radio owns its name and startup command from birth;
         // SendStartupCommand fires the latter once the link is actually up.
         Self.AdoptFactoryObject;
         logger.Info('[%s] Using %s network protocol', [Self.RadioName, uRadioRegistry.DisplayNameId(Self.RadioId)]);
         end
      else
         begin
         (* NAME THE CONNECTION, NOT THE RADIO (issue 437): a serial-only
           FT-857 saved as network logged "Unknown network radio" here, and
           the operator went looking at the radio. *)
         logger.Error('[%s] %s',
                      [Self.RadioName,
                       uRadioConnectionCheck.RadioStartupConnectionMessage(
                          string(Self.RadioName),
                          Self.RadioId,
                          Self.UseHamLib,
                          True,
                          string(Self.IPAddress),
                          Self.RadioTCPPort)]);
         end;

      if Self.tFactoryObject <> nil then
         begin
         // rigLabel and StartupCommand are handed over by AdoptFactoryObject at
         // each construction site above, so the network path no longer sets
         // rigLabel here -- it was the only path that ever did.

         // E-2: ASK THE RADIO, do not type-test it.  This used to be two
         // `if tFactoryObject is TIcomRadio / TKenwoodLAN` blocks that reached in
         // and set properties -- per-family knowledge in the construction site
         // the factory exists to keep clean, and a silent gap for any future
         // radio that also needs credentials.  Both are no-ops on a radio that
         // does not authenticate.
         Self.tFactoryObject.ApplyNetworkCredentials(string(Self.NetworkUsername),
                                                     string(Self.NetworkPassword));
         Self.tFactoryObject.ApplyDataModeID(Self.IcomDataModeID);

         // Connect is deferred to the polling thread (pFactoryRadio).  Running
         // it synchronously here blocked the main thread for up to 10 s
         // (Indy ConnectTimeout) whenever the radio was off or unreachable.
         // The polling thread's existing reconnect-with-backoff path now
         // handles the very first connect as well.  Issue #436.
         logger.Info('[%s.SetUpRadioInterface] Network radio %s:%d configured; Connect deferred to polling thread (main thread not blocked)',
                     [Self.RadioName, Self.IPAddress, Self.RadioTCPPort]);
         end
      else
         begin
         // A factory radio has no legacy fallback -- if the factory could not
         // build it, surface it to the operator and do NOT connect.
         logger.Error('[%s.SetUpRadioInterface] Factory could not create the network radio -- not connecting', [Self.RadioName]);
         SetRadioConfigurationStatus(@Self, 'could not be created -- check its configuration');
         end;
      end;

   { Initialize the radio variables }

   Self.tmrCWByCAT := TTimer.Create(nil);
   Self.tmrCWByCAT.Enabled := false;
   Self.EventHandlers := EventHandlers;
   Self.tmrCWByCAT.OnTimer := Self.EventHandlers.OnTimerTick;


   with CurrentStatus do
      begin
      Band := NoBand;
      Mode := NoMode;
      Freq := 0;
      VFO[VFOA].Frequency := 0;
      VFO[VFOB].Frequency := 0;
      end;

   with PreviousStatus do
      begin
      Band := NoBand;
      Mode := NoMode;
      Freq := 0;
      end;

   with FilteredStatus do
      begin
      Band := NoBand;
      Mode := NoMode;
      Freq := 0;
      end;
   logger.debug('[RadioObject.SetUpRadioInterface] Startup command length = %d, startup command = %s',[length(Self.StartupCommand),Self.StartupCommand]);
   // The startup command is the RADIO's business now: it is handed the string at
   // construction and sends it from SendStartupCommand once the link is up.
   // Nothing to do here.
   //
   // The per-model `case rt of` that used to sit in the no-factory branch is
   // DELETED, and with it the LAST read of RadioParametersArray.  It was
   // reachable only when construction failed -- already a logged ERROR -- and
   // it never worked for Icom anyway: that arm was
   //     logger.Warn('Startup command not yet implemented for Icom').
   // ------------------------------------------------------------------
   // NO FACTORY DRIVER WAS BUILT for a radio the operator actually selected.
   //
   // Every model in InterfacedRadioType has a factory registration (verified
   // 2026-07-31: the only unregistered member is NoInterfacedRadio, the "no
   // radio" sentinel).  So reaching here with a configured radio does not mean
   // "this rig has no driver" -- it means construction was REFUSED or FAILED:
   // the transport guards above require IsRegisteredId/IsRegistered AND
   // SupportsSerial/SupportsNetwork, so a radio configured on a transport it
   // does not support lands here, as does a driver that failed to build.
   //
   // Until now that was SILENT, and the legacy `case RadioModel of` tails
   // scattered through this unit quietly became the implementation -- a
   // different code path from the one every other user of that rig runs, with
   // no clue in the log.  Legacy was acting as the error handler.  Say so
   // instead: this is the diagnostic that has to exist BEFORE those tails can
   // be deleted, or removing them would replace a silent fallback with silence.
   //
   // ISSUE 437: there is no legacy path to fall back to any more, and every
   // branch above (HamLib, serial, network) now logs its own ERROR naming
   // what failed. This line said "falling back to the legacy radio path" and
   // printed the port's ORDINAL as "port 65", so it is said only for a radio
   // that reached none of those branches, and says what is true.
   if (Self.tFactoryObject = nil) and
      (Self.RadioId <> '')        and
      (not Self.UseHamLib)        and
      (Self.CATPortKind <> pkSerial) and
      (Self.CATPortKind <> pkNetwork) then
      begin
      logger.Error('[%s] %s is not connected: it has no serial port or network address. ' +
                   'Open Preferences, Radios, and choose its connection.',
                   [Self.RadioName, uRadioRegistry.DisplayNameId(Self.RadioId)]);
      end;

   { Enable polling }

   //  PollingEnable := True;

   { THE SPECTRUM BUTTON FOLLOWS THE RADIO.

     A new radio object means a new answer to "can this produce a spectrum",
     and the panel's button is the only way an operator reaches the panadapter.
     UpdateSpectrumButton already re-reads tFactoryObject and asks BOTH gates
     (Supports(rcSpectrum) and SpectrumAvailable), so it needs no argument --
     it just has to be CALLED, and nothing called it on a profile change.

     NY4I, 2026-08-26: "when changing to an active profile the capability
     should indicate the radio window add or removes the spectrum button as the
     case may be."

     Cheap and idempotent: two forms, two property writes.  It runs here rather
     than at each of CATDlgProc's several apply paths, because this is the one
     routine every one of them goes through. }
   RadioPanelsRefreshActive;

end;

//------------------------------------------------------------------------------
// Does THIS radio have a capability?  ONE place asks, so a hand-maintained
// model list can never disagree with what the radio itself declares -- the
// defect that produced the Q9 CW-by-CAT split and, in the same file, a
// prosign table that silently omitted the KX3.
//
// The live factory object is preferred over the registry because it also
// answers for STRING-ID radios: those have RadioModel = NoInterfacedRadio, so
// the enum-keyed registry lookup can never find them and would report every
// capability as absent.
function RadioObject.HasCapability(cap: TRadioCapability): boolean;
begin
   if Self.tFactoryObject <> nil then
      begin
      Result := Self.tFactoryObject.Supports(cap);
      end
   else
      begin
      Result := uRadioRegistry.SupportsForId(Self.RadioId, cap);
      end;
end;

procedure RadioObject.SetRadioCWSpeed(speed: longint);
begin
   // Was `RadioModel in RadioSupportsCWSpeedSync` -- a hand-maintained typeset
   // competing with the registry's rcCWSpeedSync, whose own comment says it
   // replaces exactly this.  The typeset ran BEFORE the factory delegation
   // below, so a radio the factory knows can sync speed but that was missing
   // from the list exited here and never synced at all.
   if not Self.HasCapability(rcCWSpeedSync) then
      begin
      DebugMsg('Current radio model does not support CWSpeedSync');
      exit;
      end;

   (* AND HAS THIS LINK ACTUALLY HONOURED ONE?  The capability says the RADIO
     accepts a speed push; it cannot say whether the SERVER in front of it
     does.  A radio reached through a server is the same protocol with two
     possible answers, and only the wire settles which -- so the base watches
     the value that comes back and latches a refusal.  See
     TFactoryRadioBase.NoteCWSpeedFromRadio.

     Asked HERE because this is the one place a speed is pushed, so one test
     covers both callers -- the operator's PgUp (LogCW.SetSpeed) and every
     CW-by-CAT message (uCWKeyerCAT), which is the one that made the wasted
     traffic per-keystroke rather than per-change. *)
   if (Self.tFactoryObject <> nil) and Self.tFactoryObject.CWSpeedSyncRefused then
      begin
      exit;
      end;

   // The per-model `case rt of` that formatted KS/CI-V speed commands here is
   // DELETED (2026-07-31) -- unreachable for any correctly constructed radio,
   // and each driver's SetCWSpeed owns its own encoding (which matters: the
   // Icom wpm->level mapping is per-model, 6..60 on the IC-718 family against
   // 6..48 elsewhere, and that fact belongs with the radio, not here).
   if Self.tFactoryObject <> nil then
      begin
      (* RECORD IT BEFORE SENDING IT.  The reply is the only evidence that the
        push took, and it is worthless without knowing what was asked for --
        so the value goes on the radio first, then the command goes out. *)
      Self.tFactoryObject.NoteCWSpeedSent(speed);
      Self.tFactoryObject.SetCWSpeed(speed);
      end;
end;
//------------------------------------------------------------------------------
procedure RadioObject.SetRadioFreq(Freq: longint; Mode: ModeType; VFO: char; extendedMode: ExtendedModeType);
begin
   Self.nextExtendedMode := extendedMode;
   Self.SetRadioFreq(Freq, Mode, VFO);
end;

// Returns mode adjusted for frequency: if mode is SSB, selects LSB below 8 MHz
// and USB at or above 8 MHz (standard ham radio sideband convention).
// Non-SSB modes are returned unchanged.
function AdjustSSBModeForFreq(mode: TRadioMode; freq: longint): TRadioMode;
begin
   if mode in [rmLSB, rmUSB] then
      begin
      if freq < 8000000 then
         begin
         Result := rmLSB;
         end
      else
         begin
         Result := rmUSB;
         end;
      end
   else
      begin
      Result := mode;
      end;
end;

// CW on the reverse sideband is a MODE, not a per-radio flag.
//
// The operator's 'RADIO ONE FT1000MP CW REVERSE' setting used to be carried to
// the FT-1000MP driver as its own boolean, which then picked mode byte $03
// instead of $02 -- a second path to a value the driver already produced for
// rmCWRev. Except the boolean was never passed: it reached
// Radio1.FT1000MPCWReverse and stopped there, so the setting did nothing at
// all from the port until 2026-08-28. D7 acted on it (JCtrl1.pas:890).
//
// Asking for the mode TR4W actually wants is both the fix and the
// simplification. rmCWRev is a general mode that Elecraft, Flex, HamLib, Icom,
// Kenwood, TCI and Yaesu drivers all already encode, so this works for any
// radio whose operator wants reverse CW -- not only the one the setting is
// named after.
function AdjustCWForReverse(mode: TRadioMode; reverse: boolean): TRadioMode;
begin
   Result := mode;
   if reverse and (mode = rmCW) then
      begin
      Result := rmCWRev;
      end;
end;

procedure RadioObject.SetRadioFreq(Freq: longint; Mode: ModeType; VFO: char);

var
   tNetMode: TRadioMode;

begin
   logger.debug('[SetRadioFreq] set frequency to %u',[freq]);

   if Freq <= 0 then
      begin
      logger.debug('[SetRadioFreq] freq <= 0 (no band memory or default for this band/mode) -- skipping tune');
      Exit;
      end;

   // Issue #795 vs bandmap double-click: record the app-commanded VFO-A
   // frequency so the auto-S&P "QSY clears the entry" logic (uRadioPolling) can
   // tell a COMMANDED QSY (bandmap/spot/typed freq -- a call may have been
   // placed deliberately) from a MANUAL dial QSY (which #795 wants to clear).
   if VFO = 'A' then
      begin
      Self.tCommandedQSYFreq := Freq;
      end;

   // The ~600-line `case rt of` that used to follow -- every family's own
   // frequency/mode encoding, and 12 of this unit's 22 per-model tests -- is
   // DELETED (2026-07-31).  It was unreachable for any correctly constructed
   // radio, and a construction failure is now an ERROR from SetUpRadioInterface
   // instead of a silent fall-through to a second implementation.  Each driver's
   // SetFrequency owns its own encoding, where it is per-family and testable.
   if Self.tFactoryObject <> nil then
      begin
      tNetMode := AdjustSSBModeForFreq(ModeTypeToNetMode(mode), freq);
      tNetMode := AdjustCWForReverse(tNetMode, Self.FT1000MPCWReverse);

      // THE OTHER HALF OF THE TRANSVERTER OFFSET, and it must be subtracted.
      //
      // freq here is the frequency TR4W means -- 144.200 from a band map click on
      // a 2m spot. The radio is a 28 MHz rig behind a transverter and has never
      // heard of 144, so it is sent 28.200. GetFrequency adds the offset on the
      // way back, which closes the loop: click 144.200, radio tunes 28.200,
      // TR4W reads 28.200 and reports 144.200.
      //
      // Mode is decided BEFORE this, from the frequency TR4W means, which is the
      // right way round: SSB above/below 10 MHz is a property of the real band,
      // not of the transverter's IF.
      if Self.FrequencyAdder <> 0 then
         begin
         freq := freq - Self.FrequencyAdder;
         end;

      if VFO = 'B' then
         begin
         Self.tFactoryObject.SetFrequency(freq, nrVFOB, tNetMode);
         end
      else
         begin
         Self.tFactoryObject.SetFrequency(freq, nrVFOA, tNetMode);
         end;
      end;
end;

(* THE BAND DECODER OUTPUT WENT WITH THE PARALLEL PORT, 2026-09-13.

  It wrote a band-coded byte to an LPT data port and had no other transport.
  THIS IS THE ONE CAPABILITY IN THE LPT REMOVAL WITH NO YCCC EQUIVALENT
  TODAY: the box exposes YCCCSetActiveRadio and YCCCSetStereo but nothing for
  band data, so an operator driving a band decoder or an amplifier's band
  input loses it until OTRSP AUX is wired.  Stated here rather than left for
  someone to discover from a decoder that stopped switching. *)
procedure RadioObject.UpdateBandOutputInfo(Band: BandType; Mode: ModeType);
begin
end;


procedure TestRadioInterface;

{ This procedure will display the data coming back from the interfaced
  radios }

var
   RadioOneLastDisplayedCurrentStatus:  Str80;
   RadioOneLastDisplayedPreviousStatus: Str80;
   RadioOneLastDisplayedFilteredStatus: Str80;

   RadioTwoLastDisplayedCurrentStatus:  Str80;
   RadioTwoLastDisplayedPreviousStatus: Str80;
   RadioTwoLastDisplayedFilteredStatus: Str80;

//   TempStatusString: Str80;
//   TempValue: real;

begin
   //{WLI}    Window (1, 1, 80, 25);

   //{WLI}    TextBackground (Black);
   //{WLI}    NoCursor;

   ShowMessage(TC_TESTRADIOINTERFACE);

   //{WLI}    WriteLn ('This procedure will display the data coming back from the interfaced radios');
   //{WLI}    WriteLn ('Press the ESCAPE key to exit and halt TR.');
   //{WLI}    WriteLn;

   RadioOneLastDisplayedCurrentStatus  := '';
   RadioOneLastDisplayedPreviousStatus := '';
   RadioOneLastDisplayedFilteredStatus := '';

   RadioTwoLastDisplayedCurrentStatus  := '';
   RadioTwoLastDisplayedPreviousStatus := '';
   RadioTwoLastDisplayedFilteredStatus := '';


end;

function RadioObject.CheckAutoCallTerminate: boolean;
begin
  Result := False;
  if Settings.Cq.AutoCallTerminate then
     begin
     if not ExchangeHasBeenSent then
        if tAutoSendMode then
           if not ControlAMode then
              begin
              //ReturnInCQOpMode;
              Result := True;
              end;
     end;
end;
// Field-by-field, in declaration order.  See the note on the declaration for
// why this is not a byte compare.
//
// The two VFO arrays are compared over their FULL index range -- vfoUnknown and
// vfoMem included, not just VFOA/VFOB.  pFactoryRadio only ever fills A and B
// today, so the other two slots are always zero and the extra comparisons are
// free; but a byte scan covered them, and quietly narrowing what counts as a
// change while claiming to preserve behaviour is exactly the kind of silent
// difference this whole exercise exists to avoid.
function VFOStatusDiffers(const a, b: VFOStatusType): boolean;
begin
   Result := (a.Frequency    <> b.Frequency)    or
             (a.RITFreq      <> b.RITFreq)      or
             (a.Band         <> b.Band)         or
             (a.Mode         <> b.Mode)         or
             (a.Split        <> b.Split)        or
             (a.RIT          <> b.RIT)          or
             (a.XIT          <> b.XIT)          or
             (a.ExtendedMode <> b.ExtendedMode);
end;

function RadioStatusDiffers(const a, b: RadioStatusRecord): boolean;
var
   v: ActiveVFOStatusType;
begin
   Result := True;

   if (a.Freq          <> b.Freq)          or
      (a.Split         <> b.Split)         or
      (a.RIT           <> b.RIT)           or
      (a.XIT           <> b.XIT)           or
      (a.RITFreq       <> b.RITFreq)       or
      (a.PrevRITFreq   <> b.PrevRITFreq)   or
      (a.Band          <> b.Band)          or
      (a.Mode          <> b.Mode)          or
      (a.ExtendedMode  <> b.ExtendedMode)  or
      (a.VFOStatus     <> b.VFOStatus)     or
      (a.PrevVFOStatus <> b.PrevVFOStatus) or
      (a.TXOn          <> b.TXOn)          or
      (a.TXInhibited   <> b.TXInhibited)   or
      (a.TXInhibitReason <> b.TXInhibitReason) then
      begin
      Exit;
      end;

   for v := Low(ActiveVFOStatusType) to High(ActiveVFOStatusType) do
      begin
      if VFOStatusDiffers(a.VFO[v], b.VFO[v]) then
         begin
         Exit;
         end;
      if VFOStatusDiffers(a.previousVFO[v], b.previousVFO[v]) then
         begin
         Exit;
         end;
      end;

   Result := False;
end;

// InterlockedIncrement, not Inc.  Two reasons, and the second is the one that
// bites: it is a full memory barrier, so neither the compiler nor the CPU may
// move the record writes outside the odd/even window -- without that the whole
// scheme is decoration, because a reader could observe an even version while
// the field stores are still in flight.
procedure BeginStatusPublish(rig: RadioPtr);
begin
   System.InterLockedIncrement(integer(rig^.StatusVersion));   // -> odd: writing
end;

procedure EndStatusPublish(rig: RadioPtr);
begin
   System.InterLockedIncrement(integer(rig^.StatusVersion));   // -> even: coherent
end;

// Seqlock read.  Copy, then check the version did not move under us.
//
// The retry is bounded rather than a bare `repeat until`: the writer is a poll
// loop that touches this a few times a second, so a reader that has spun this
// many times is not losing a race, it is looking at a stuck or never-published
// version.  Spinning forever on the UI thread would hang the program; returning
// the last copy is what the caller would have got before this existed.
function ReadStatusSnapshot(rig: RadioPtr; const aFiltered: boolean): RadioStatusRecord;
const
   MAX_ATTEMPTS = 64;
var
   before, after: cardinal;
   attempts: integer;
begin
   attempts := 0;
   repeat
      before := rig^.StatusVersion;
      if aFiltered then
         begin
         Result := rig^.FilteredStatus;
         end
      else
         begin
         Result := rig^.CurrentStatus;
         end;
      after := rig^.StatusVersion;
      Inc(attempts);
      // Stable when the version did not move AND was not mid-write to begin
      // with.  Testing Odd(before) alone would accept a copy that started
      // during a write and finished after the next one began.
      if (before = after) and ((before and 1) = 0) then
         begin
         Exit;
         end;
   until attempts >= MAX_ATTEMPTS;
   // Fell through: hand back the last copy taken.  No worse than a direct field
   // read, which is what every unconverted caller still does.
end;

function ReadRadioStatus(rig: RadioPtr): RadioStatusRecord;
begin
   Result := ReadStatusSnapshot(rig, True);
end;

function ReadRadioCurrentStatus(rig: RadioPtr): RadioStatusRecord;
begin
   Result := ReadStatusSnapshot(rig, False);
end;

procedure CaptureTXInhibit(var aStatus: RadioStatusRecord; aRadio: TFactoryRadioBase);
var
   reason: TTXInhibitReason;
begin
   if aRadio = nil then
      begin
      aStatus.TXInhibited := False;
      aStatus.TXInhibitReason := '';
      Exit;
      end;

   aStatus.TXInhibited := aRadio.ReadTXInhibit(reason);
   aStatus.TXInhibitReason := reason;
end;

function RadioTXInhibited(rig: RadioPtr; out aReason: string): boolean;
var
   snap: RadioStatusRecord;
begin
   aReason := '';
   Result := False;

   if rig = nil then
      begin
      Exit;
      end;

   snap := ReadRadioStatus(rig);
   Result := snap.TXInhibited;

   if Result then
      begin
      aReason := string(snap.TXInhibitReason);
      end;
end;

procedure PutAllRadiosIntoReceive;

   procedure Unkey(rig: RadioPtr; const aWhich: string);
   begin
      if (rig = nil) or (rig^.tFactoryObject = nil) then
         begin
         Exit;
         end;

      // REPORT WHAT ACTUALLY HAPPENED.  The first version logged "returning
      // radio 1 to receive" and then called SendToRadio on a radio that had
      // already been disconnected -- which drops the command SILENTLY, with no
      // open port and no error.  The log claimed the rig had been unkeyed
      // while it was still transmitting, which is worse than saying nothing
      // (NY4I exited mid-transmission and the K3 stayed keyed).
      if not rig^.tFactoryObject.IsConnected then
         begin
         logger.Warn('[Unkey] %s is already disconnected -- CANNOT return it to receive',
                     [aWhich]);
         Exit;
         end;

      try
         logger.Info('[Unkey] returning %s to receive', [aWhich]);
         rig^.tFactoryObject.Receive;
      except
         on E: Exception do
            begin
            logger.Error('[Unkey] could NOT return %s to receive: %s - %s',
                         [aWhich, E.ClassName, E.Message]);
            end;
      end;
   end;

begin
   Unkey(@Radio1, 'radio 1');
   Unkey(@Radio2, 'radio 2');
end;

(* ExitProgram used to carry its own copy of the stop sequence -- stop
  request, a 3 s wait whose answer it ignored, then Disconnect -- with no
  InterruptLink.  A switched-off network radio therefore held exit for the
  whole 3 s (NY4I, 2026-10-26 10:23:58, K4 off), and a poller still inside a
  5 s Connect when the wait gave up ran on while Disconnect freed its reading
  thread; tr4w_ShutDown then freed the radio itself under it (issue #107).

  EVERY STOP REQUEST GOES UP FIRST, so the second radio's poller is not
  starting new work while the first radio is waited for.  Only an occupied
  slot is flagged: ShutDownRadioInterface returns at once on an empty one and
  would leave the flag set behind it.

  AFTERWARDS THE SLOTS ARE EMPTY -- tFactoryObject is nil, freed or leaked --
  so tr4w_ShutDown's later PanadapterRadioGoingAway and FreeAndNil find
  nothing, and a leaked radio is never freed under its thread. *)
procedure ShutDownRadiosForExit(const ARigs: array of RadioPtr);
var
   i: Integer;
begin
   for i := Low(ARigs) to High(ARigs) do
      begin
      if (ARigs[i] <> nil) and (ARigs[i]^.tFactoryObject <> nil) then
         begin
         ARigs[i]^.PollingStopRequested := True;
         end;
      end;

   for i := Low(ARigs) to High(ARigs) do
      begin
      if ARigs[i] = nil then
         begin
         Continue;
         end;
      logger.Info('[ExitProgram] Shutting down %s', [ARigs[i]^.RadioName]);
      ARigs[i]^.ShutDownRadioInterface(True);
      end;
end;

function CATPTTAllowed(const aMode: ModeType; const aViaCommands: boolean): boolean;
begin
   Result := aViaCommands and (aMode <> CW);
end;

function CATPTTModeFor(const aRadio: RadioPtr): ModeType;
var
   snap: RadioStatusRecord;
begin
   Result := ActiveMode;
   if (aRadio = nil) or (aRadio = ActiveRadioPtr) then
      begin
      Exit;
      end;
   (* NOT ModeMemory: it is zero until the poller writes it, and ordinal 0 of
     ModeType is CW, so a radio never polled would read as CW and lose CAT PTT.
     A radio that has reported (a frequency) is believed; one that has not
     takes the program's mode. *)
   snap := ReadRadioStatus(aRadio);
   if (snap.Freq <> 0) and (snap.Mode <> NoMode) then
      begin
      Result := snap.Mode;
      end;
end;

function tPTTVIACATForRadio(aRadio: RadioPtr; PTTOn: boolean): boolean;

var
   ro: TFactoryRadioBase;
   rig: RadioPtr;
const

   FT890PTTOn =
      CHR($00) + CHR($00) + CHR($00) + CHR($01) + CHR($0F);
   FT890PTTOff =
      CHR($00) + CHR($00) + CHR($00) + CHR($00) + CHR($0F);

   FT817PTTOn =
      CHR($00) + CHR($00) + CHR($00) + CHR($00) + CHR($08);
   FT817PTTOff =
      CHR($00) + CHR($00) + CHR($00) + CHR($00) + CHR($88);

begin
   Result := False;
   if aRadio <> nil then
      begin
      // The caller named a radio.  Use it.
      rig := aRadio;
      end
   else if ActiveRadio = RadioOne then
      begin
      rig := @Radio1;
      end
   else
      begin
      rig := @Radio2;
      end;

   (* AN RX THAT IS OWED GOES, WHATEVER THE SETTINGS SAY NOW (issue 547): both
     tests stood first and refused it, so a setting changed while the rig was
     transmitting left it transmitting. *)
   if PTTOn or (not rig^.CATPTTKeyed) then
      begin
      if not Settings.Ptt.ViaCommands then
         begin
         logger.debug('**** tPTTVIACAT called but tPTTViaCommand is false');
         Exit;
         end;
      if Settings.Ptt.NoPollDuring then
         begin
         Exit;
         end;
      end;

   (* THE MODE RULE, ON AND OFF ALIKE (issue #427): no TX; in CW, so no RX;
     either -- unless this path sent the TX, when the RX always goes, so that
     a mode change mid-transmission cannot leave the rig keyed. False here is
     what lets PTTOn / PTTOff fall through to the keyer's PTT line. *)
   if (not CATPTTAllowed(CATPTTModeFor(rig), Settings.Ptt.ViaCommands)) and
      (PTTOn or (not rig^.CATPTTKeyed)) then
      begin
      logger.Debug('[tPTTVIACAT] %s PTT %s skipped: CW is keyed on its own line',
                   [string(rig^.RadioName), BoolToStr(PTTOn, True)]);
      Exit;
      end;

   ro := rig^.tFactoryObject;
   if ro <> nil then
      begin
      if PTTOn then
         begin
         ro.Transmit;
         end
      else
         begin
         ro.Receive;
         end;
      rig^.CATPTTKeyed := PTTOn;
      Result := true;
      end
   else
      begin
      // No factory driver: same as no radio, so PTT is not sent.
      logger.warn('[tPTTVIACAT] No radio driver -- PTT %s not sent',
                  [BoolToStr(PTTOn, True)]);
      end;


   // The per-model `case` above built TempString and this sent it.  Both are
   // gone: with the case commented out nothing assigns TempString, and a local
   // Str80 is NOT initialised -- its length byte is whatever was on the stack,
   // so this line would have pushed 0..255 bytes of stack contents at the CAT
   // port and then returned True as though PTT had been keyed.
end;

// The historic form: whichever radio is ACTIVE.  Correct for anything driven
// by the operator, because that is what "the radio" means to them.
//
// THE RX GOES TO THE RADIO THE TX WENT TO, AS WELL (issue 547).  With a radio
// swap between TXON and TXOFF, or between WSJT-X's CmdTX and CmdRX, it went to
// the other radio only and the first one stayed in transmit.
function tPTTVIACAT(PTTOn: boolean): boolean;
var
   rig: RadioPtr;
begin
   if ActiveRadio = RadioOne then
      begin
      rig := @Radio1;
      end
   else
      begin
      rig := @Radio2;
      end;
   if (GActiveCATPTTRadio <> nil) and (GActiveCATPTTRadio <> rig) then
      begin
      if GActiveCATPTTRadio^.CATPTTKeyed then
         begin
         tPTTVIACATForRadio(GActiveCATPTTRadio, False);
         end;
      GActiveCATPTTRadio := nil;
      end;
   Result := tPTTVIACATForRadio(rig, PTTOn);
   if Result then
      begin
      if PTTOn then
         begin
         GActiveCATPTTRadio := rig;
         end
      else
         begin
         GActiveCATPTTRadio := nil;
         end;
      end;
end;


//function RadioObject.CalculateIcomFilterWidth: integer;
//begin
//   Result := 0;
//   case tIcomFilterWidth of             // Not set in CFG so send current value
//      0: begin
//         if Icom_Filter_Width > 0 then     // this is the module global stored fromthe rig message in uRadioPolling
//            begin
//            Result := Icom_Filter_Width;  // n4af 4.43.4    tIcomFilterWidth
//            end
//         else
//            begin
//            Result := 1;       // Default to 1 if no CFG set and we do not have a value from the radio. We cannot send 0 to some radios as they reject the command. Others handle the zero though.
//            end;
//         end;
//      1..3: Result := tIcomFilterWidth;
//      else
//         begin
//         Result := 0;
//         end;
//      end; // case
//end;


procedure InitRadios;
var
   TempRadio: RadioPtr;
   i: integer;
const
   ra: array[1..2] of RadioPtr = (@Radio1, @Radio2);
begin
   // The three RadioSupports* typesets that were built here are retired -- the
   // radios declare rcCWByCAT / rcCWSpeedSync / rcPlayDVK themselves.  See the
   // note at their old declarations, and uTestRadioSupportsCaps for the proof
   // that the capabilities cover exactly the models these lists did.
   // Icoms whose $0F is set-only (no readable split status; the read NAKs with FA).
   // Confirmed on the IC-718 (bench + CI-V manual). Add other older Icoms here as
   // each is confirmed on the bench.
   // Icoms whose $06 set-mode takes the mode byte ONLY (no trailing filter byte).
   // The IC-718 NAKs a "06 <mode> <filter>" frame (confirmed on the bench + its
   // CI-V manual: the set-mode frame is "FE FE ra E0 06 <mode> FD"). Add other
   // older Icoms here as each is confirmed on the bench.
   // Icoms that cannot report TX/RX status over CI-V. The IC-718 NAKs the $1C read on
   // BOTH sub-command 00 and 01 and never broadcasts PTT via transceive (bench-confirmed;
   // its manual lists "1C 01" as read/write but the firmware only honors the write).
   // Skip the TX-status poll for these. Add other older Icoms as confirmed on the bench.
   // Icoms whose CW keyer speed spans 6..60 wpm. Every OTHER legacy Icom is 6..48 --
   // the long-standing mapping that matches the modern factory path; forcing 6..60 on
   // a 6..48 radio runs it ~11% slow. Only the bench-confirmed IC-718 is 6..60 so far.
   // The taxonomy sets that were initialized here (ICOMRadios, KenwoodRadios,
   // YaesuRadios, HamLibONLYRadios) are retired -- see the note at their old
   // declaration site.  The FT736R history (an unfinished driver in both trees,
   // routed to HamLib instead of carrying the stub into the factory) is
   // preserved in uTestRegistryTaxonomy alongside the pinned HamLib-only list.
   for i := 1 to 2 do
      begin
      TempRadio := ra[i];

      TempRadio.RadioNumberBits := 8;
      TempRadio.RadioStopBits  := 2;

      TempRadio.tKeyerPortHandle := LPT_NO_PORT;
      TempRadio.tKeyerSerialPort := nil;
      TempRadio.tr4w_keyer_rts_state := RtsDtr_PTT;
      TempRadio.tr4w_keyer_DTR_state := RtsDtr_CW;
      TempRadio.tr4w_cat_rts_state := RtsDtr_OFF; //CAT RTS
      TempRadio.tr4w_cat_dtr_state := RtsDtr_OFF; //CAT DTR
      TempRadio.PollingEnable := True;
      //    TempRadio.ICOM_COMMAND_PTT := #255;
      TempRadio.SpeedMemory := InitialCodeSpeed;
      TempRadio.tIcomFilterWidth := 2;
      { THE RTL'S OWN NAMES, on all platforms. InitializeCriticalSection and
        DeleteCriticalSection are the Win32 spellings and came from the Windows
        unit; InitCriticalSection / DoneCriticalSection are what the RTL calls
        the same operations on the same TRTLCriticalSection record, everywhere. }
      InitCriticalSection(TempRadio.CATSerialLock);

      end;
   Radio1.RadioName := TC_RADIO1;
   Radio2.RadioName := TC_RADIO2;
   Radio1.active := true;
   Radio2.active := false;

   // Create CWByCATTimer

end;



(* WHAT EACH HELD-LINE RECORD AND ITS WRITE STAND UNDER. The CW thread and the
  main thread both put these lines up and down, and a record that did not match
  the line would leave it up. Held for one write to the driver. *)
var
  GHeldLinesLock: TRTLCriticalSection;

procedure SetKeyerLine(const aPort: TSerialPort; const aLine: TCWKeyingLine;
                       const aLevel: boolean);
begin
  case aLine of
     cklDTR:
        begin
        aPort.SetDTR(aLevel);
        end;
     cklRTS:
        begin
        aPort.SetRTS(aLevel);
        end;
  end;
end;

(* Under GHeldLinesLock. True when a line was up. THE RECORD GOES FIRST: a port
  that fails must not be tried for ever. *)
function DropHeldPTTLine(const aRadio: RadioPtr): boolean;
var
  line: TCWKeyingLine;
  port: TSerialPort;
begin
  line := aRadio^.PTTHeldLine;
  port := aRadio^.PTTHeldPort;
  Result := (line <> cklNone) and (port <> nil);
  aRadio^.PTTHeldLine := cklNone;
  aRadio^.PTTHeldPort := nil;
  if Result then
     begin
     SetKeyerLine(port, line, False);
     end;
end;

(* Under GHeldLinesLock, like the one above. *)
function DropHeldCWLine(const aRadio: RadioPtr): boolean;
var
  line: TCWKeyingLine;
  port: TSerialPort;
begin
  line := aRadio^.CWHeldLine;
  port := aRadio^.CWHeldPort;
  Result := (line <> cklNone) and (port <> nil);
  aRadio^.CWHeldLine := cklNone;
  aRadio^.CWHeldPort := nil;
  if Result then
     begin
     SetKeyerLine(port, line, aRadio^.CWHeldUpLevel);
     end;
end;

procedure ReleaseHeldLinesOn(const aPort: TSerialPort);

   procedure OneRadio(const aRadio: RadioPtr);
   begin
      if aRadio^.CWHeldPort = aPort then
         begin
         DropHeldCWLine(aRadio);
         end;
      if aRadio^.PTTHeldPort = aPort then
         begin
         DropHeldPTTLine(aRadio);
         end;
   end;

begin
  if aPort = nil then
     begin
     Exit;
     end;
  EnterCriticalSection(GHeldLinesLock);
  try
     OneRadio(@Radio1);
     OneRadio(@Radio2);
  finally
     LeaveCriticalSection(GHeldLinesLock);
  end;
end;

procedure KeyCWLine(const aRadio: RadioPtr; const aInverted: boolean);
var
  line: TCWKeyingLine;
  port: TSerialPort;
begin
  if (aRadio = nil) or (aRadio^.KeyerPortKind <> pkSerial) then
     begin
     Exit;
     end;
  EnterCriticalSection(GHeldLinesLock);
  try
     port := aRadio^.tKeyerSerialPort;
     line := CWKeyingLine(aRadio^.tr4w_keyer_DTR_state, aRadio^.tr4w_keyer_rts_state);
     if (port = nil) or (line = cklNone) then
        begin
        Exit;
        end;
     if (aRadio^.CWHeldLine <> cklNone) and
        ((aRadio^.CWHeldLine <> line) or (aRadio^.CWHeldPort <> port)) then
        begin
        DropHeldCWLine(aRadio);
        end;
     aRadio^.CWHeldLine := line;
     aRadio^.CWHeldPort := port;
     aRadio^.CWHeldUpLevel := aInverted;
     SetKeyerLine(port, line, not aInverted);
  finally
     LeaveCriticalSection(GHeldLinesLock);
  end;
end;

procedure ReleaseCWLine(const aRadio: RadioPtr; const aInverted: boolean);
begin
  if aRadio = nil then
     begin
     Exit;
     end;
  EnterCriticalSection(GHeldLinesLock);
  try
     if (not DropHeldCWLine(aRadio)) and (aRadio^.KeyerPortKind = pkSerial) then
        begin
        DriveCWLineLevel(aRadio, aInverted);
        end;
  finally
     LeaveCriticalSection(GHeldLinesLock);
  end;
end;

(* DRIVE THE LINE NOMINATED FOR PTT. True when it actually drove one.

  IT LIVES HERE, not with the keyer, because everything it reads belongs to the
  radio: which line the operator nominated, and the serial port that radio's
  keyer is on. MainUnit is the caller, from both the PTT-on and PTT-off paths,
  and it uses the True/False answer to decide whether to redraw the PTT label
  -- exactly as the old `handle <> INVALID_HANDLE_VALUE` test did.

  It replaces two copies of: build a Win32 escape code (SETRTS / SETDTR or
  CLRRTS / CLRDTR), test a raw handle, push the code at it. Choosing the LINE
  and choosing the DIRECTION are separate decisions and read as such now.

  DTR WINS IF BOTH LINES ARE MARKED PTT, because both call sites tested RTS
  first and then let the DTR test overwrite the answer. Almost certainly a
  configuration nobody has -- but it is behaviour, and it is preserved.

  The keying invert flag is deliberately NOT consulted: it never was on this
  path. It is a CW-keying inversion, and PTT does not use it.

  A LINE THAT IS UP COMES DOWN AS IT WENT UP (issue 547): OFF drops the line and
  port in PTTHeldLine / PTTHeldPort, and only without one asks the settings. ON
  after a change of settings drops the old line first, so no line is ever up
  without a record. *)
function DrivePTTLine(const aRadio: RadioPtr; const aOn: boolean): boolean;
var
  line: TCWKeyingLine;
  port: TSerialPort;
begin
  Result := False;
  if aRadio = nil then
     begin
     Exit;
     end;

  EnterCriticalSection(GHeldLinesLock);
  try
     if (not aOn) and DropHeldPTTLine(aRadio) then
        begin
        Result := True;
        Exit;
        end;

     port := aRadio^.tKeyerSerialPort;
     line := cklNone;
     if aRadio^.tr4w_keyer_DTR_state = RtsDtr_PTT then
        begin
        line := cklDTR;
        end
     else if aRadio^.tr4w_keyer_rts_state = RtsDtr_PTT then
        begin
        line := cklRTS;
        end;
     if (port = nil) or (line = cklNone) then
        begin
        Exit;
        end;

     if aOn then
        begin
        if (aRadio^.PTTHeldLine <> cklNone) and
           ((aRadio^.PTTHeldLine <> line) or (aRadio^.PTTHeldPort <> port)) then
           begin
           DropHeldPTTLine(aRadio);
           end;
        aRadio^.PTTHeldLine := line;
        aRadio^.PTTHeldPort := port;
        end;
     SetKeyerLine(port, line, aOn);
     Result := True;
  finally
     LeaveCriticalSection(GHeldLinesLock);
  end;
end;

function DriveCWLineLevel(const aRadio: RadioPtr; const aLevel: boolean): boolean;
var
  line: TCWKeyingLine;
begin
  Result := False;
  if (aRadio = nil) or (aRadio^.tKeyerSerialPort = nil) then
     begin
     Exit;
     end;

  line := CWKeyingLine(aRadio^.tr4w_keyer_DTR_state, aRadio^.tr4w_keyer_rts_state);
  if line = cklNone then
     begin
     Exit;
     end;

  if line = cklDTR then
     begin
     aRadio^.tKeyerSerialPort.SetDTR(aLevel);
     end
  else
     begin
     aRadio^.tKeyerSerialPort.SetRTS(aLevel);
     end;
  Result := True;
end;

function KeyerLineIdleLevel(const aState: tr4w_RTSDTRType; const aInvert: boolean;
                            out aLevel: boolean): boolean;
begin
   Result := True;
   case aState of
      RtsDtr_ON:
         begin
         aLevel := True;
         end;
      RtsDtr_OFF, RtsDtr_PTT:
         begin
         aLevel := False;
         end;
      RtsDtr_CW:
         begin
         aLevel := aInvert;
         end;
   else
      begin
      Result := False;
      end;
   end;
end;

function CWKeyingLine(const aDtrState, aRtsState: tr4w_RTSDTRType): TCWKeyingLine;
begin
   if aRtsState = RtsDtr_CW then
      begin
      Result := cklRTS;
      end
   else if aDtrState = RtsDtr_CW then
      begin
      Result := cklDTR;
      end
   else
      begin
      Result := cklNone;
      end;
end;

function KeyerLinesText(const aDtrState, aRtsState: tr4w_RTSDTRType): string;
var
   keyed: string;
begin
   case CWKeyingLine(aDtrState, aRtsState) of
      cklDTR:
         begin
         keyed := 'DTR';
         end;
      cklRTS:
         begin
         keyed := 'RTS';
         end;
   else
      begin
      keyed := 'no line';
      end;
   end;
   Result := 'DTR=' + tr4w_RTSDTRTypeSA[aDtrState] +
             ' RTS=' + tr4w_RTSDTRTypeSA[aRtsState] +
             ', CW on ' + keyed;
end;

function KeyerPortRoleText(const aKeyerPort: TSerialPort;
                           const aCAT1: TSerialPort; const aName1: string;
                           const aCAT2: TSerialPort; const aName2: string): string;
begin
   if aKeyerPort = nil then
      begin
      Result := 'no keyer port object';
      end
   else if aKeyerPort = aCAT1 then
      begin
      Result := 'port ' + aKeyerPort.PortName + ', ' + aName1 + '''s own CAT port (shared)';
      end
   else if aKeyerPort = aCAT2 then
      begin
      Result := 'port ' + aKeyerPort.PortName + ', ' + aName2 + '''s own CAT port (shared)';
      end
   else
      begin
      Result := 'port ' + aKeyerPort.PortName + ', a separate keyer port';
      end;
end;

function RadioConfigLogLabel(const aRadioName: string; const aSlot: integer): string;
begin
   if aRadioName <> '' then
      begin
      Result := aRadioName;
      end
   else
      begin
      Result := 'Radio ' + IntToStr(aSlot);
      end;
end;

function KeyerPortObjectText(const aRadio: RadioPtr): string;
var
   cat1, cat2: TSerialPort;
begin
   if aRadio = nil then
      begin
      Result := 'no radio';
      Exit;
      end;
   cat1 := nil;
   cat2 := nil;
   if Radio1.tFactoryObject <> nil then
      begin
      cat1 := Radio1.tFactoryObject.LentSerialLinkPort;
      end;
   if Radio2.tFactoryObject <> nil then
      begin
      cat2 := Radio2.tFactoryObject.LentSerialLinkPort;
      end;
   Result := KeyerPortRoleText(aRadio^.tKeyerSerialPort,
                               cat1, string(Radio1.RadioName),
                               cat2, string(Radio2.RadioName));
   if aRadio^.tKeyerSerialPort <> nil then
      begin
      Result := Result + ', open=' + BoolToStr(aRadio^.tKeyerSerialPort.IsOpen, True);
      end;
end;

(* The radio whose serial CAT link is on aDeviceName, or nil. Radio1 first. *)
function CATRadioOnPort(const aDeviceName: string): RadioPtr;
begin
   Result := nil;
   if (Radio1.tFactoryObject <> nil) and
      Radio1.tFactoryObject.SerialLinkIsOn(aDeviceName) then
      begin
      Result := @Radio1;
      end
   else if (Radio2.tFactoryObject <> nil) and
           Radio2.tFactoryObject.SerialLinkIsOn(aDeviceName) then
      begin
      Result := @Radio2;
      end;
end;

function AttachKeyerToCATPort(const aRadio: RadioPtr): boolean;
var
   portName: string;
   owner: RadioPtr;
   ro: TFactoryRadioBase;
   port: TSerialPort;
   invert: boolean;
   level: boolean;
begin
   Result := False;
   if (aRadio = nil) or (aRadio^.KeyerPortKind <> pkSerial) then
      begin
      Exit;
      end;

   portName := EffectiveDeviceName(aRadio^.tKeyerPortName, aRadio^.tKeyerPort);
   owner := CATRadioOnPort(portName);
   if owner = nil then
      begin
      Exit;
      end;
   Result := True;
   ro := owner^.tFactoryObject;

   (* A KEYER-OWNED OBJECT OF THE SAME NAME -- left in the table by an earlier
     open, failed or not -- goes first: it is a second handle on the radio's
     port, or would become one. *)
   ReleaseKeyerPort(nil, portName);

   if aRadio = @Radio2 then
      begin
      invert := Radio2SerialInvert;
      end
   else
      begin
      invert := Radio1SerialInvert;
      end;

   (* THE KEYER'S RESTING LEVELS BECOME THE RADIO'S OPEN-TIME LEVELS, so a
     Connect or ReopenSerialPort puts the lines where the keyer wants them
     rather than where CAT RTS / CAT DTR said. Written on the main thread and
     read by the poller's reopen: a boolean, and the next reopen reads the
     new value. *)
   if KeyerLineIdleLevel(aRadio^.tr4w_keyer_DTR_state, invert, level) then
      begin
      if level <> ro.serialDtr then
         begin
         logger.Warn('[Keyer] %s: CAT DTR and keyer DTR disagree on shared port %s; ' +
                     'the keyer setting (%s) is used: %s',
                     [string(aRadio^.RadioName), portName,
                      tr4w_RTSDTRTypeSA[aRadio^.tr4w_keyer_DTR_state],
                      KeyerLinesText(aRadio^.tr4w_keyer_DTR_state,
                                     aRadio^.tr4w_keyer_rts_state)]);
         end;
      ro.serialDtr := level;
      end;
   if KeyerLineIdleLevel(aRadio^.tr4w_keyer_rts_state, invert, level) then
      begin
      if level <> ro.serialRts then
         begin
         logger.Warn('[Keyer] %s: CAT RTS and keyer RTS disagree on shared port %s; ' +
                     'the keyer setting (%s) is used: %s',
                     [string(aRadio^.RadioName), portName,
                      tr4w_RTSDTRTypeSA[aRadio^.tr4w_keyer_rts_state],
                      KeyerLinesText(aRadio^.tr4w_keyer_DTR_state,
                                     aRadio^.tr4w_keyer_rts_state)]);
         end;
      ro.serialRts := level;
      end;

   port := ro.LentSerialLinkPort;
   aRadio^.tKeyerSerialPort := port;
   if port = nil then
      begin
      logger.Warn('[Keyer] %s keyer port %s is %s''s CAT port, which that radio has ' +
                  'not opened; CW and PTT on it will not key until it does: %s',
                  [string(aRadio^.RadioName), portName, string(owner^.RadioName),
                   KeyerLinesText(aRadio^.tr4w_keyer_DTR_state,
                                  aRadio^.tr4w_keyer_rts_state)]);
      Exit;
      end;

   (* NOW, on an open port; a closed one takes them from serialDtr/serialRts
     when it opens (SetDTR/SetRTS do nothing while it is closed). *)
   if aRadio^.tr4w_keyer_DTR_state <> RtsDtr_Nothing then
      begin
      port.SetDTR(ro.serialDtr);
      end;
   if aRadio^.tr4w_keyer_rts_state <> RtsDtr_Nothing then
      begin
      port.SetRTS(ro.serialRts);
      end;

   logger.Info('[Keyer] %s keyer port %s is %s''s CAT port: keying on the radio''s ' +
               'port (open=%s), no second handle: %s',
               [string(aRadio^.RadioName), portName, string(owner^.RadioName),
                BoolToStr(port.IsOpen, True),
                KeyerLinesText(aRadio^.tr4w_keyer_DTR_state,
                               aRadio^.tr4w_keyer_rts_state)]);
end;

procedure ForgetKeyerPortsLentBy(const aRadio: TFactoryRadioBase);
var
   lentPort: TSerialPort;
begin
   if aRadio = nil then
      begin
      Exit;
      end;
   lentPort := aRadio.LentSerialLinkPort;
   if lentPort = nil then
      begin
      Exit;
      end;
   (* The port is still open here: what is up on it goes down. *)
   ReleaseHeldLinesOn(lentPort);
   if Radio1.tKeyerSerialPort = lentPort then
      begin
      Radio1.tKeyerSerialPort := nil;
      end;
   if Radio2.tKeyerSerialPort = lentPort then
      begin
      Radio2.tKeyerSerialPort := nil;
      end;
end;

procedure ReattachKeyersToCATPorts;
begin
   if Radio1.tKeyerSerialPort = nil then
      begin
      AttachKeyerToCATPort(@Radio1);
      end;
   if Radio2.tKeyerSerialPort = nil then
      begin
      AttachKeyerToCATPort(@Radio2);
      end;
end;

initialization
   InitCriticalSection(GHeldLinesLock);
   InitRadios;

finalization
   DoneCriticalSection(Radio1.CATSerialLock);
   DoneCriticalSection(Radio2.CATSerialLock);

end.
