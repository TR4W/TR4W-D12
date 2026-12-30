{ uYCCCSO2R.pas

  THE YCCC SO2R BOX OVER USB HID: one connection to it, for two uses -- switching the
  radios and the headphones, and the CW keyer in it (uYCCCKeyerPort, which translates;
  issue 547). VID = 0x16C0  PID = 0x065E. The protocol is docs/protocol/SO2R_Box_notes.

  The device is opened with FILE_FLAG_OVERLAPPED, so no I/O call ever blocks, and for
  TR4W alone.

  Any thread   : calls YCCCSendCmd, which enqueues a command and returns.
  Write thread : sends the queue. It empties it before it ends.
  Read thread  : hands every report to HeardFromBox, and that to the keyer. A read that
                 fails means that the box was unplugged: FGone, and the next open
                 starts afresh, with the switching if that was in use.
}
unit uYCCCSO2R;
{$I tr4w.inc}

{$IMPORTEDDATA OFF}

interface

(* THE YCCC SO2R+ BOX IS REACHED OVER USB HID, AND HID HERE IS WINDOWS-ONLY.

  Enumeration is SetupAPI by VID/PID and the transfers are hid.dll plus
  overlapped ReadFile/WriteFile on the device handle -- three Windows APIs with
  no POSIX counterpart at all (Linux is hidraw or libusb, macOS is IOHIDManager).

  So the IMPLEMENTATION is gated and the INTERFACE is not.  Nothing declared
  below is a Win32 type -- the `uses Windows` that stood here was never needed
  -- so every caller keeps compiling, and off Windows ycccActive simply stays
  False.  That is the flag the rest of the program already tests before it
  reaches for this box (uCWKeyerYCCC selects itself on it), so a caller falls
  through to its next keyer instead of believing a fake success.

  THE CROSS-PLATFORM ANSWER IS KNOWN AND DEFERRED (NY4I, 2026-09-07):
  HIDAPI.pas -- https://github.com/dioannidis/HIDAPI.pas -- binds the hidapi
  library, which ships on all three platforms.  It is a real dependency
  decision (a new shared library to ship and name per platform, exactly the
  question the DLL rule in CLAUDE.md exists for), not a mechanical swap, and it
  needs the box on the bench to verify.  Gated today, ported deliberately. *)

(* The commands, for the two users of the box. *)
const
   YCCC_QUERY           = $00;   (* queried itself: the firmware version, BCD *)
   YCCC_PATCH_LEVEL     = $01;
   YCCC_SPECIAL_VERSION = $02;
   YCCC_KEYER_STATUS    = $10;
   YCCC_KEYER_SPEED     = $11;
   YCCC_KEYER_CONFIG    = $12;   (* kept by the box when it is off *)
   YCCC_KEYER_CHAR      = $13;
   YCCC_KEYER_OVERWRITE = $14;
   YCCC_KEYER_ABORT     = $15;
   YCCC_KEYER_CONTROL   = $16;
   YCCC_KEYER_EVENT     = $17;
   YCCC_KEYER_DELTA     = $18;
   YCCC_PTT_BEFORE      = $19;
   YCCC_PTT_AFTER       = $1A;
   YCCC_KEYER_WEIGHT    = $1B;
   YCCC_POT_SPEED       = $1C;
   YCCC_SENDING_CHAR    = $1D;
   YCCC_POT_MINIMUM     = $1E;
   YCCC_POT_MAXIMUM     = $1F;
   YCCC_SO2R_STATE      = $30;
   YCCC_SO2R_CONFIG     = $31;   (* kept by the box when it is off *)
   YCCC_SWITCHES        = $32;
   YCCC_BLEND           = $33;   (* kept by the box when it is off *)
   YCCC_COMPENSATION_1  = $50;
   YCCC_COMPENSATION_2  = $51;
   YCCC_KEYER_CONFIG2   = $54;   (* kept by the box when it is off *)
   YCCC_UNKNOWN_COMMAND = $7F;

type
   (* What the box said, on its reading thread. *)
   TYCCCReport = procedure(aCommand, aValue: Byte) of object;

   (* ylOff: neither the switching nor the keyer has asked for the box. *)
   TYCCCLink = (ylOff, ylConnected, ylNotFound, ylInUse, ylFailed);

   (* What each ear hears; the order is the box's. *)
   TYCCCHeadphones = (yhNormal, yhSymmetric, yhSpatial);

   (* WHAT THE BOX LAST SAID OF ITSELF, for a display. TxRadio and RxRadio are what the
     box does: a switch on its front that is not on AUTO has the last word. *)
   TYCCCStatus = class(TObject)
   public
      Link:       TYCCCLink;
      TxRadio:    integer;      (* 1 or 2, as the next *)
      RxRadio:    integer;
      Stereo:     boolean;      (* both are heard *)
      TxSwitch:   integer;      (* the front switch: 0 is AUTO *)
      RxSwitch:   integer;
      Inhibited:  boolean;      (* YCCCSwitchRefuses *)
      HeadphonesKnown: boolean; (* the box has said the next three *)
      Headphones:      TYCCCHeadphones;
      Blend:           boolean;
      BlendAmount:     integer; (* 0 to 255 *)
      Latch:           boolean; (* this one and the next are TR4W's own *)
      SplitStereo:     boolean;
      procedure ReadBytes(const aState, aSwitches, aConfig, aBlend: byte);
   end;

var
   (* THE BOX SWITCHES RADIOS: YCCC SO2R ENABLE is on and the box is open. It says
     nothing of the keyer, which is a WinKeyer to the rest of the program. *)
   ycccActive: boolean = False;

(* Is a box plugged in? Sends it nothing. False off Windows. *)
function YCCCBoxIsPresent: boolean;
(* The box that was open is not there any more, or none was opened. *)
function YCCCBoxIsGone: boolean;

(* THE BOX SENDS NO CW AND NO PTT FOR THE COMPUTER while its TX switch is on the other radio
  (the box notes, Keyer Status). aTxSwitch: 0 is AUTO. *)
function YCCCSwitchRefuses(const aTxSwitch, aComputerTx: integer): boolean;

(* FOR SWITCHING, once at the start. Logs why when it fails, and goes on looking: a box
  that is plugged in later, or again, is opened within seconds and told which radio is
  active. *)
function YCCCOpen: boolean;
(* No more switching. The headphones go back to radio 1, as in a box that TR4W never
  switched, and the box is closed unless the keyer uses it. *)
procedure YCCCCloseForSwitching;
(* The switching was asked for, whether or not the box is there. What is set below while
  it is not there is what it is told when it comes. *)
function YCCCSwitchingWanted: boolean;
(* Any thread. Sends nothing. *)
procedure YCCCReadStatus(const aStatus: TYCCCStatus);

(* FOR THE KEYER. The box is closed when neither uses it. *)
function YCCCOpenForKeyer(out aReason: string): boolean;
procedure YCCCCloseForKeyer;
(* AT THE END OF THE PROGRAM, after the keyer: what is still to be sent goes out, and
  the box is closed. ExitProcess ends the threads and runs no finalization. *)
procedure YCCCShutDown;
(* Who is told what the box says; nil: nobody. Set before the open. *)
procedure YCCCReportTo(const aReport: TYCCCReport);

(* Never blocks; any thread. *)
procedure YCCCSendCmd(cmd, val: byte);

{ SO2R switching - call from SwapRadios with 1=Radio1 or 2=Radio2 }
procedure YCCCSetActiveRadio(radio: integer);
(* Transmit alone: a message for the inactive radio, while the active is heard. *)
procedure YCCCSetTransmitRadio(radio: integer);
procedure YCCCSetPTT(aOn: boolean);

(* Which radio the box transmits on: 1 or 2, as last sent. 1 off Windows. *)
function  YCCCTxRadio: integer;

{ Stereo RX toggle - call from ToggleStereoPin with current StereoPinState }
procedure YCCCSetStereo(stereo: boolean);

{ OTRSP RX focus - rx2=True means RX radio 2; stereo=True mixes both }
procedure YCCCSetRxMode(rx2: boolean; stereo: boolean);

(* The box keeps these when it is off, so only what differs is written. False when the
  box has not said what it has now. *)
function YCCCSetHeadphones(const aMode: TYCCCHeadphones; const aBlend: boolean;
                           const aBlendAmount: byte): boolean;
(* The configuration byte with these two in it, and all else in it as it was. *)
function YCCCConfigWith(const aConfig: byte; const aMode: TYCCCHeadphones;
                        const aBlend: boolean): byte;

(* LATCH AND SPLIT STEREO, which the box has no command for. The computer sends on aRadio;
  0: it does not. Any thread. *)
procedure YCCCComputerTransmits(const aRadio: integer);
(* Settings.Yccc says something else about the two. *)
procedure YCCCHeadphoneRulesChanged;
(* The state byte for the box, of the one that was asked for. Latch: during a message the
  headphones are on the radio that does not send it. Split stereo: both are heard whenever
  the radio that transmits is not the one that is heard. *)
function YCCCStateToSend(const aWanted: byte; const aTransmitting: integer;
                         const aLatch, aSplitStereo: boolean): byte;

implementation

{$IFDEF WINDOWS}
uses
   Windows,
   SyncObjs,
   Log4D, SysUtils,
   uSettingsModel,
   TF;   { tCreateThread -- guarded worker threads }
{$ENDIF}

const
   SO2R_TX2    = $01;
   SO2R_RX2    = $02;
   SO2R_STEREO = $04;
   SO2R_PTT    = $08;

   SWITCH_TX1  = $01;
   SWITCH_TX2  = $02;
   SWITCH_RX1  = $04;
   SWITCH_RX2  = $08;

   CONFIG_ROUTING = $07;
   CONFIG_BLEND   = $08;

(* 1 or 2 when one of the two bits is set, else 0. *)
function OneOrTwo(const aValue, aOne, aTwo: byte): integer;
begin
   Result := 0;
   if (aValue and aOne) <> 0 then
      begin
      Result := 1;
      end
   else if (aValue and aTwo) <> 0 then
      begin
      Result := 2;
      end;
end;

function YCCCConfigWith(const aConfig: byte; const aMode: TYCCCHeadphones;
                        const aBlend: boolean): byte;
begin
   Result := (aConfig and not (CONFIG_ROUTING or CONFIG_BLEND)) or Ord(aMode);
   if aBlend then
      begin
      Result := Result or CONFIG_BLEND;
      end;
end;

function YCCCStateToSend(const aWanted: byte; const aTransmitting: integer;
                         const aLatch, aSplitStereo: boolean): byte;
var
   transmitsOn2, heardIs2: boolean;
begin
   Result := aWanted;
   transmitsOn2 := (aWanted and SO2R_TX2) <> 0;
   if aTransmitting <> 0 then
      begin
      transmitsOn2 := aTransmitting = 2;
      if aLatch then
         begin
         Result := Result and not (SO2R_RX2 or SO2R_STEREO);
         if not transmitsOn2 then
            begin
            Result := Result or SO2R_RX2;
            end;
         end;
      end;
   heardIs2 := (Result and SO2R_RX2) <> 0;
   if aSplitStereo and (transmitsOn2 <> heardIs2) then
      begin
      Result := Result or SO2R_STEREO;
      end;
end;

function YCCCSwitchRefuses(const aTxSwitch, aComputerTx: integer): boolean;
begin
   Result := (aTxSwitch in [1, 2]) and (aTxSwitch <> aComputerTx);
end;

procedure TYCCCStatus.ReadBytes(const aState, aSwitches, aConfig, aBlend: byte);
begin
   Headphones := yhNormal;
   if (aConfig and CONFIG_ROUTING) <= Ord(High(TYCCCHeadphones)) then
      begin
      Headphones := TYCCCHeadphones(aConfig and CONFIG_ROUTING);
      end;
   Blend := (aConfig and CONFIG_BLEND) <> 0;
   BlendAmount := aBlend;
   TxSwitch := OneOrTwo(aSwitches, SWITCH_TX1, SWITCH_TX2);
   RxSwitch := OneOrTwo(aSwitches, SWITCH_RX1, SWITCH_RX2);
   TxRadio := 1 + Ord((aState and SO2R_TX2) <> 0);
   if TxSwitch <> 0 then
      begin
      TxRadio := TxSwitch;
      end;
   RxRadio := 1 + Ord((aState and SO2R_RX2) <> 0);
   Stereo := ((aState and SO2R_STEREO) <> 0) and (Headphones <> yhSymmetric);
   if RxSwitch <> 0 then
      begin
      RxRadio := RxSwitch;
      Stereo := False;
      end;
end;

{$IFDEF WINDOWS}

(* docs/protocol/SO2R_Box_notes, the designer's own. Every message is a report number,
  always 0, a command and a value. A query names the command whose value is asked for
  and is answered as that command. *)
const
   YCCC_VENDOR_ID  = $16C0;
   YCCC_PRODUCT_ID = $065E;

   HID_PACKET_SIZE  = 3;
   WRITE_QUEUE_SIZE = 256;
   WRITE_TIMEOUT_MS = 100;
   LOOK_AGAIN_MS    = 3000;

{ ---- Windows SetupAPI / HID type declarations --------------------------- }

type
   HDEVINFO = THandle;

   TSP_DEVICE_INTERFACE_DATA = record
      cbSize:             DWORD;
      InterfaceClassGuid: TGUID;
      Flags:              DWORD;
      Reserved:           PtrUInt;   (* ULONG_PTR: eight bytes on 64-bit Windows *)
   end;

   TSP_DEVICE_INTERFACE_DETAIL_DATA = record
      cbSize:     DWORD;
      DevicePath: array[0..511] of AnsiChar;
   end;

   THIDD_ATTRIBUTES = record
      Size:          ULONG;
      VendorID:      Word;
      ProductID:     Word;
      VersionNumber: Word;
   end;

   TWriteEntry = record
      cmd: byte;
      val: byte;
   end;

(* WINDOWS CHECKS cbSize AND REFUSES EVERY OTHER VALUE. The 32-bit sizes stayed
  here when TR4W became 64-bit (2026-11-12), so the first call failed with error
  1784 and no box was ever found (NY4I, 2026-12-25). 8 is what the SDK's structure
  measures there: a DWORD and one character, padded to four. *)
{$IF SizeOf(TSP_DEVICE_INTERFACE_DATA) <> 32}
   {$FATAL SP_DEVICE_INTERFACE_DATA is 32 bytes on 64-bit Windows}
{$IFEND}

const
   DETAIL_DATA_CBSIZE      = 8;
   ERROR_NO_MORE_ITEMS     = 259;
   ERROR_IO_PENDING        = 997;
   ERROR_SHARING_VIOLATION = 32;

   DIGCF_PRESENT         = $00000002;
   DIGCF_DEVICEINTERFACE = $00000010;

function SetupDiGetClassDevsA(ClassGuid: PGUID; Enumerator: PAnsiChar;
   hwndParent: HWND; Flags: DWORD): HDEVINFO; stdcall;
   external 'setupapi.dll' name 'SetupDiGetClassDevsA';

function SetupDiEnumDeviceInterfaces(DeviceInfoSet: HDEVINFO;
   DeviceInfoData: Pointer; var InterfaceClassGuid: TGUID;
   MemberIndex: DWORD; var DeviceInterfaceData: TSP_DEVICE_INTERFACE_DATA): BOOL; stdcall;
   external 'setupapi.dll' name 'SetupDiEnumDeviceInterfaces';

function SetupDiGetDeviceInterfaceDetailA(DeviceInfoSet: HDEVINFO;
   DeviceInterfaceData: Pointer; DeviceInterfaceDetailData: Pointer;
   DeviceInterfaceDetailDataSize: DWORD; var RequiredSize: DWORD;
   DeviceInfoData: Pointer): BOOL; stdcall;
   external 'setupapi.dll' name 'SetupDiGetDeviceInterfaceDetailA';

function SetupDiDestroyDeviceInfoList(DeviceInfoSet: HDEVINFO): BOOL; stdcall;
   external 'setupapi.dll' name 'SetupDiDestroyDeviceInfoList';

procedure HidD_GetHidGuid(var HidGuid: TGUID); stdcall;
   external 'hid.dll' name 'HidD_GetHidGuid';

function HidD_GetAttributes(HidDeviceObject: THandle;
   var Attributes: THIDD_ATTRIBUTES): BOOL; stdcall;
   external 'hid.dll' name 'HidD_GetAttributes';

function CancelIo(hFile: THandle): BOOL; stdcall;
   external 'kernel32.dll' name 'CancelIo';

{ ---- Module state ------------------------------------------------------- }

type
   (* What the open box is for. It is closed when nothing uses it. *)
   TYCCCUse = (yuSwitching, yuKeyer);

var
   (* FOpenLock: one open or close at a time -- the start opens for switching on the
     main thread while the keyer opens on its worker. FLock: the state byte and the
     write queue, which any thread may use. FReportLock: held while the keyer is told
     something, so that it is never told after it has gone. Taken in that order. *)
   FOpenLock:   SyncObjs.TCriticalSection = nil;
   FReportLock: SyncObjs.TCriticalSection = nil;
   FLock:       SyncObjs.TCriticalSection = nil;

   FUses:       set of TYCCCUse = [];
   FHandle:     THandle = INVALID_HANDLE_VALUE;
   FGone:       boolean = False;      (* unplugged: the reading thread saw it *)
   FReport:     TYCCCReport = nil;

   FSO2RState:  byte = 0;             (* the state byte that was asked for *)
   FStateSent:  byte = 0;             (* and what YCCCStateToSend made of it *)
   FTransmitting: integer = 0;        (* the radio of a message of the computer; 0: none *)

   FFirmware:   byte = 0;             (* the reading thread's *)
   FPatchLevel: byte = 0;

   (* For YCCCReadStatus: a byte each, written whole by one thread and read by any. *)
   FLink:         TYCCCLink = ylOff;
   FHeardState:   byte = 0;
   FHeardSwitch:  byte = 0;
   FHeardConfig:  byte = 0;
   FHeardBlend:   byte = 0;
   FConfigHeard:  boolean = False;
   FBlendHeard:   boolean = False;

   (* The thread that looks for a missing box. *)
   FLookStop:     SyncObjs.TEvent = nil;
   FLookThread:   TThreadID;
   FLookThID:     TThreadID = 0;

   FWriteQueue:     array[0..WRITE_QUEUE_SIZE - 1] of TWriteEntry;
   FWriteQueueHead: integer = 0;
   FWriteQueueTail: integer = 0;

   FWriteEvent:  THandle = 0;   { auto-reset: signals write thread there is data }
   FStopEvent:   THandle = 0;   { manual-reset: signals both threads to stop }

   FReadOvl:    OVERLAPPED;
   FWriteOvl:   OVERLAPPED;

   FReadThread:  TThreadID;   (* zero-filled = no thread; see TF.ThreadStarted *)
   FReadThID:    TThreadID   = 0;
   FWriteThread: TThreadID;
   FWriteThID:   TThreadID   = 0;

   logger: TLogLogger;

{ ---- Sending ------------------------------------------------------------ }

(* Never blocks, and any thread may call it. *)
procedure YCCCSendCmd(cmd, val: byte);
var
   nextTail: integer;
begin
   FLock.Enter;
   try
      if (FHandle = INVALID_HANDLE_VALUE) or FGone then
         begin
         Exit;
         end;
      nextTail := (FWriteQueueTail + 1) mod WRITE_QUEUE_SIZE;
      if nextTail = FWriteQueueHead then
         begin
         logger.Error('YCCC: command $%s not sent, the queue is full', [IntToHex(cmd, 2)]);
         Exit;
         end;
      FWriteQueue[FWriteQueueTail].cmd := cmd;
      FWriteQueue[FWriteQueueTail].val := val;
      FWriteQueueTail := nextTail;
      SetEvent(FWriteEvent);
   finally
      FLock.Leave;
   end;
end;

function NextToWrite(out aEntry: TWriteEntry): boolean;
begin
   FLock.Enter;
   try
      Result := FWriteQueueHead <> FWriteQueueTail;
      if Result then
         begin
         aEntry := FWriteQueue[FWriteQueueHead];
         FWriteQueueHead := (FWriteQueueHead + 1) mod WRITE_QUEUE_SIZE;
         end;
   finally
      FLock.Leave;
   end;
end;

function YCCCWriteThreadProc(param: Pointer): DWORD; stdcall;
var
   pkt:      array[0..HID_PACKET_SIZE - 1] of byte;
   written:  DWORD;
   err:      DWORD;
   entry:    TWriteEntry;
   handles:  array[0..1] of THandle;
begin
   handles[0] := FWriteEvent;
   handles[1] := FStopEvent;

   while True do
      begin
      (* The queue first: what was sent before a close still goes out. *)
      while NextToWrite(entry) do
         begin
         pkt[0] := 0;
         pkt[1] := entry.cmd;
         pkt[2] := entry.val;
         logger.Trace('YCCC TX: $%s $%s', [IntToHex(entry.cmd, 2), IntToHex(entry.val, 2)]);
         ResetEvent(FWriteOvl.hEvent);
         written := 0;
         if not WriteFile(FHandle, pkt, HID_PACKET_SIZE, written, @FWriteOvl) then
            begin
            err := GetLastError;
            if err = ERROR_IO_PENDING then
               begin
               if WaitForSingleObject(FWriteOvl.hEvent, WRITE_TIMEOUT_MS) <> WAIT_OBJECT_0 then
                  begin
                  CancelIo(FHandle);
                  GetOverlappedResult(FHandle, FWriteOvl, written, True);
                  logger.Error('YCCC: command $%s was not taken by the box', [IntToHex(entry.cmd, 2)]);
                  end;
               end
            else
               begin
               logger.Error('YCCC: command $%s failed: error %d', [IntToHex(entry.cmd, 2), Integer(err)]);
               end;
            end;
         end;

      if WaitForMultipleObjects(2, @handles[0], False, INFINITE) <> WAIT_OBJECT_0 then
         begin
         Break;
         end;
      end;
   Result := 0;
end;

(* FLock is held. *)
procedure SendState;
begin
   FStateSent := YCCCStateToSend(FSO2RState, FTransmitting,
                                 Settings.Yccc.HeadphoneLatch, Settings.Yccc.SplitStereo);
   YCCCSendCmd(YCCC_SO2R_STATE, FStateSent);
end;

(* Only the rules or the transmitting changed. *)
procedure SendStateIfOther;
begin
   if YCCCStateToSend(FSO2RState, FTransmitting, Settings.Yccc.HeadphoneLatch,
                      Settings.Yccc.SplitStereo) <> FStateSent then
      begin
      SendState;
      logger.Debug('YCCC: headphones, computer transmits on %d (state $%s)',
                   [FTransmitting, IntToHex(FStateSent, 2)]);
      end;
end;

{ ---- Hearing ------------------------------------------------------------ }

procedure ReportToKeyer(const aCmd, aValue: byte);
begin
   FReportLock.Enter;
   try
      if Assigned(FReport) then
         begin
         FReport(aCmd, aValue);
         end;
   finally
      FReportLock.Leave;
   end;
end;

function SwitchesText(const aValue: byte): string;
const
   POSITION: array[0..2] of string = ('auto', '1', '2');
begin
   Result := 'TX ' + POSITION[OneOrTwo(aValue, SWITCH_TX1, SWITCH_TX2)] +
             ', RX ' + POSITION[OneOrTwo(aValue, SWITCH_RX1, SWITCH_RX2)];
end;

procedure HeardFromBox(const aCmd, aValue: byte);
begin
   (* Four reports with every dit and dah that say nothing to us. *)
   if aCmd in [$0A..$0D] then
      begin
      Exit;
      end;
   logger.Trace('YCCC RX: $%s $%s', [IntToHex(aCmd, 2), IntToHex(aValue, 2)]);
   case aCmd of
      YCCC_QUERY:
         begin
         FFirmware := aValue;
         end;
      YCCC_PATCH_LEVEL:
         begin
         FPatchLevel := aValue;
         end;
      YCCC_SPECIAL_VERSION:
         begin
         (* The last of the three asked for as it opens. *)
         logger.Info('YCCC SO2R box connected: firmware %d.%d-%d(%d)',
                     [Integer(FFirmware shr 4), Integer(FFirmware and $0F),
                      Integer(FPatchLevel), Integer(aValue)]);
         end;
      YCCC_SO2R_STATE:
         begin
         FHeardState := aValue;
         end;
      YCCC_SO2R_CONFIG:
         begin
         FHeardConfig := aValue;
         FConfigHeard := True;
         end;
      YCCC_BLEND:
         begin
         FHeardBlend := aValue;
         FBlendHeard := True;
         end;
      YCCC_SWITCHES:
         begin
         FHeardSwitch := aValue;
         logger.Info('YCCC SO2R box switches: %s', [SwitchesText(aValue)]);
         end;
      YCCC_UNKNOWN_COMMAND:
         begin
         logger.Error('YCCC: the box does not know command $%s', [IntToHex(aValue, 2)]);
         end;
   end;
   ReportToKeyer(aCmd, aValue);
end;

function YCCCReadThreadProc(param: Pointer): DWORD; stdcall;
var
   buf:      array[0..HID_PACKET_SIZE - 1] of byte;
   nRead:    DWORD;
   err:      DWORD;
   handles:  array[0..1] of THandle;
   stopped:  boolean;
begin
   handles[0] := FReadOvl.hEvent;
   handles[1] := FStopEvent;
   stopped := False;
   err := 0;

   while True do
      begin
      FillChar(buf, SizeOf(buf), 0);
      nRead := 0;
      ResetEvent(FReadOvl.hEvent);
      if not ReadFile(FHandle, buf, SizeOf(buf), nRead, @FReadOvl) then
         begin
         err := GetLastError;
         if err <> ERROR_IO_PENDING then
            begin
            Break;
            end;
         if WaitForMultipleObjects(2, @handles[0], False, INFINITE) <> WAIT_OBJECT_0 then
            begin
            CancelIo(FHandle);
            GetOverlappedResult(FHandle, FReadOvl, nRead, True);
            stopped := True;
            Break;
            end;
         end;
      (* Asked in both cases: the count is only then sure. *)
      if not GetOverlappedResult(FHandle, FReadOvl, nRead, False) then
         begin
         err := GetLastError;
         Break;
         end;
      if nRead = HID_PACKET_SIZE then
         begin
         HeardFromBox(buf[1], buf[2]);
         end;
      end;

   if not stopped then
      begin
      FGone := True;
      FLink := ylNotFound;
      ycccActive := False;
      logger.Error('YCCC: the box is gone: error %d', [Integer(err)]);
      end;
   Result := 0;
end;

{ ---- HID device enumeration by VID / PID -------------------------------- }

(* THE BOX'S NAME, '' when none is plugged in. Each device is asked who it is with no
  access at all, which works also for one that another program has open. *)
function FindBoxPath: AnsiString;
var
   hidGuid:    TGUID;
   devInfo:    HDEVINFO;
   ifData:     TSP_DEVICE_INTERFACE_DATA;
   detailData: TSP_DEVICE_INTERFACE_DETAIL_DATA;
   attrs:      THIDD_ATTRIBUTES;
   reqSize:    DWORD;
   err:        DWORD;
   idx:        integer;
   h:          THandle;
begin
   Result := '';
   HidD_GetHidGuid(hidGuid);
   devInfo := SetupDiGetClassDevsA(@hidGuid, nil, 0, DIGCF_PRESENT or DIGCF_DEVICEINTERFACE);
   if devInfo = INVALID_HANDLE_VALUE then
      begin
      logger.Error('YCCC: the list of USB devices is not to be had: error %d', [Integer(GetLastError)]);
      Exit;
      end;

   try
      idx := 0;
      while Result = '' do
         begin
         FillChar(ifData, SizeOf(ifData), 0);
         ifData.cbSize := SizeOf(TSP_DEVICE_INTERFACE_DATA);
         if not SetupDiEnumDeviceInterfaces(devInfo, nil, hidGuid, idx, ifData) then
            begin
            err := GetLastError;
            if err <> ERROR_NO_MORE_ITEMS then
               begin
               logger.Error('YCCC: the search for USB devices failed after %d: error %d',
                            [idx, Integer(err)]);
               end;
            Break;
            end;
         Inc(idx);

         reqSize := 0;
         FillChar(detailData, SizeOf(detailData), 0);
         detailData.cbSize := DETAIL_DATA_CBSIZE;
         if not SetupDiGetDeviceInterfaceDetailA(devInfo, @ifData,
               @detailData, SizeOf(detailData), reqSize, nil) then
            begin
            logger.Error('YCCC: USB device %d gave no name: error %d',
                         [idx, Integer(GetLastError)]);
            Continue;
            end;

         h := CreateFileA(detailData.DevicePath, 0, FILE_SHARE_READ or FILE_SHARE_WRITE,
                          nil, OPEN_EXISTING, 0, 0);
         if h = INVALID_HANDLE_VALUE then
            begin
            Continue;
            end;
         FillChar(attrs, SizeOf(attrs), 0);
         attrs.Size := SizeOf(THIDD_ATTRIBUTES);
         if HidD_GetAttributes(h, attrs) and
            (attrs.VendorID  = YCCC_VENDOR_ID) and
            (attrs.ProductID = YCCC_PRODUCT_ID) then
            begin
            Result := detailData.DevicePath;
            end;
         CloseHandle(h);
         end;
   finally
      SetupDiDestroyDeviceInfoList(devInfo);
   end;
end;

{ ---- Opening and closing: FOpenLock is held ------------------------------ }

procedure CloseOneHandle(var aHandle: THandle);
begin
   if aHandle <> 0 then
      begin
      CloseHandle(aHandle);
      aHandle := 0;
      end;
end;

procedure EndThreadOf(var aThread: TThreadID);
begin
   if ThreadStarted(aThread) then
      begin
      WaitForThreadTerminate(aThread, 3000);
      CloseThread(aThread);
      ClearThread(aThread);
      end;
end;

procedure CloseBox;
var
   h: THandle;
begin
   ycccActive := False;
   if FHandle = INVALID_HANDLE_VALUE then
      begin
      Exit;
      end;
   (* The writer first: it empties its queue and then looks at the stop. *)
   SetEvent(FStopEvent);
   EndThreadOf(FWriteThread);
   EndThreadOf(FReadThread);
   FLock.Enter;
   try
      h := FHandle;
      FHandle := INVALID_HANDLE_VALUE;
   finally
      FLock.Leave;
   end;
   CloseHandle(h);
   FLink := ylOff;
   CloseOneHandle(FReadOvl.hEvent);
   CloseOneHandle(FWriteOvl.hEvent);
   CloseOneHandle(FWriteEvent);
   CloseOneHandle(FStopEvent);
   logger.Info('YCCC SO2R box closed');
end;

function OpenBox(out aReason: string): boolean;
var
   path: AnsiString;
   h:    THandle;
   err:  DWORD;
begin
   aReason := '';
   Result := (FHandle <> INVALID_HANDLE_VALUE) and (not FGone);
   if Result then
      begin
      Exit;
      end;
   CloseBox;

   path := FindBoxPath;
   if path = '' then
      begin
      FLink := ylNotFound;
      aReason := 'no YCCC SO2R box is plugged in';
      Exit;
      end;
   (* FOR TR4W ALONE, as a serial port is (NY4I, 2026-12-25: "we do not need to share
     it"): two programs would undo each other's radio and speed. *)
   h := CreateFileA(PAnsiChar(path), GENERIC_READ or GENERIC_WRITE, 0,
                    nil, OPEN_EXISTING, FILE_FLAG_OVERLAPPED, 0);
   if h = INVALID_HANDLE_VALUE then
      begin
      err := GetLastError;
      if err = ERROR_SHARING_VIOLATION then
         begin
         FLink := ylInUse;
         aReason := 'another program has the YCCC SO2R box open';
         end
      else
         begin
         FLink := ylFailed;
         aReason := UnicodeFormat('the YCCC SO2R box could not be opened: error %d', [Integer(err)]);
         end;
      Exit;
      end;

   FWriteEvent := CreateEvent(nil, False, False, nil);
   FStopEvent  := CreateEvent(nil, True,  False, nil);
   FillChar(FReadOvl,  SizeOf(FReadOvl),  0);
   FillChar(FWriteOvl, SizeOf(FWriteOvl), 0);
   FReadOvl.hEvent  := CreateEvent(nil, True, False, nil);
   FWriteOvl.hEvent := CreateEvent(nil, True, False, nil);
   FLock.Enter;
   try
      FHandle := h;
      FGone := False;
      FWriteQueueHead := 0;
      FWriteQueueTail := 0;
      (* A box that went while PTT was on does not come back transmitting. *)
      FSO2RState := FSO2RState and not SO2R_PTT;
      FHeardState := 0;
      FHeardSwitch := 0;
      FConfigHeard := False;
      FBlendHeard := False;
   finally
      FLock.Leave;
   end;

   FWriteThread := tCreateThread(YCCCWriteThreadProc, FWriteThID);
   FReadThread  := tCreateThread(YCCCReadThreadProc, FReadThID);
   if not (ThreadStarted(FWriteThread) and ThreadStarted(FReadThread)) then
      begin
      aReason := 'a thread for the YCCC SO2R box could not be started';
      CloseBox;
      FLink := ylFailed;
      Exit;
      end;

   YCCCSendCmd(YCCC_QUERY, YCCC_QUERY);
   YCCCSendCmd(YCCC_QUERY, YCCC_PATCH_LEVEL);
   YCCCSendCmd(YCCC_QUERY, YCCC_SPECIAL_VERSION);
   YCCCSendCmd(YCCC_QUERY, YCCC_SWITCHES);
   YCCCSendCmd(YCCC_QUERY, YCCC_SO2R_CONFIG);
   YCCCSendCmd(YCCC_QUERY, YCCC_BLEND);
   FLock.Enter;
   try
      SendState;
      FHeardState := FStateSent;      (* the box says the same, a little later *)
   finally
      FLock.Leave;
   end;
   FLink := ylConnected;
   Result := True;
end;

function YCCCBoxIsPresent: boolean;
begin
   Result := ((FHandle <> INVALID_HANDLE_VALUE) and (not FGone)) or (FindBoxPath <> '');
end;

function YCCCBoxIsGone: boolean;
begin
   Result := FGone or (FHandle = INVALID_HANDLE_VALUE);
end;

(* ONLY WHILE THE KEYER DOES NOT USE THE BOX: the keyer opens a box that comes back
  itself and brings the switching with it, and must see that it was gone. *)
function LookAgainProc(param: Pointer): DWORD; stdcall;
var
   reason: string;
begin
   while FLookStop.WaitFor(LOOK_AGAIN_MS) = wrTimeout do
      begin
      if YCCCBoxIsGone then
         begin
         FOpenLock.Enter;
         try
            if (FUses = [yuSwitching]) and OpenBox(reason) then
               begin
               ycccActive := True;
               logger.Info('YCCC: the box is there now, radio switching is on');
               end;
         finally
            FOpenLock.Leave;
         end;
         end;
      end;
   Result := 0;
end;

procedure StopLooking;
begin
   if FLookStop <> nil then
      begin
      FLookStop.SetEvent;
      EndThreadOf(FLookThread);
      end;
end;

function YCCCSwitchingWanted: boolean;
begin
   Result := yuSwitching in FUses;
end;

procedure YCCCReadStatus(const aStatus: TYCCCStatus);
begin
   aStatus.Link := FLink;
   aStatus.Latch := Settings.Yccc.HeadphoneLatch;
   aStatus.SplitStereo := Settings.Yccc.SplitStereo;
   aStatus.HeadphonesKnown := (aStatus.Link = ylConnected) and FConfigHeard and FBlendHeard;
   aStatus.ReadBytes(FHeardState, FHeardSwitch, FHeardConfig, FHeardBlend);
   aStatus.Inhibited := YCCCSwitchRefuses(aStatus.TxSwitch, YCCCTxRadio);
end;

function YCCCSetHeadphones(const aMode: TYCCCHeadphones; const aBlend: boolean;
                           const aBlendAmount: byte): boolean;
var
   config: byte;
begin
   FLock.Enter;
   try
      Result := (FLink = ylConnected) and FConfigHeard and FBlendHeard;
      if not Result then
         begin
         Exit;
         end;
      config := YCCCConfigWith(FHeardConfig, aMode, aBlend);
      if config <> FHeardConfig then
         begin
         YCCCSendCmd(YCCC_SO2R_CONFIG, config);
         FHeardConfig := config;      (* the box says the same, a little later *)
         end;
      if aBlendAmount <> FHeardBlend then
         begin
         YCCCSendCmd(YCCC_BLEND, aBlendAmount);
         FHeardBlend := aBlendAmount;
         end;
   finally
      FLock.Leave;
   end;
end;

function YCCCOpen: boolean;
var
   reason: string;
begin
   FOpenLock.Enter;
   try
      (* Kept also when it fails: a keyer that finds the box later brings the
        switching with it. *)
      Include(FUses, yuSwitching);
      Result := OpenBox(reason);
      ycccActive := Result;
      if not Result then
         begin
         logger.Error('YCCC: radio switching is off until the box is found: %s', [reason]);
         end;
      if FLookStop = nil then
         begin
         FLookStop := SyncObjs.TEvent.Create(nil, True, False, '');
         FLookThread := tCreateThread(LookAgainProc, FLookThID);
         end;
   finally
      FOpenLock.Leave;
   end;
end;

procedure YCCCCloseForSwitching;
begin
   YCCCSetRxMode(False, False);
   FOpenLock.Enter;
   try
      Exclude(FUses, yuSwitching);
      ycccActive := False;
      if FUses = [] then
         begin
         CloseBox;
         FLink := ylOff;
         end;
   finally
      FOpenLock.Leave;
   end;
end;

function YCCCOpenForKeyer(out aReason: string): boolean;
begin
   FOpenLock.Enter;
   try
      Result := OpenBox(aReason);
      if Result then
         begin
         Include(FUses, yuKeyer);
         ycccActive := yuSwitching in FUses;
         end;
   finally
      FOpenLock.Leave;
   end;
end;

procedure YCCCCloseForKeyer;
begin
   YCCCReportTo(nil);
   FOpenLock.Enter;
   try
      Exclude(FUses, yuKeyer);
      if (FUses = []) or FGone then
         begin
         CloseBox;
         end;
   finally
      FOpenLock.Leave;
   end;
end;

procedure YCCCShutDown;
begin
   YCCCReportTo(nil);
   StopLooking;      (* before the lock, which it takes *)
   FOpenLock.Enter;
   try
      FUses := [];
      CloseBox;
   finally
      FOpenLock.Leave;
   end;
end;

procedure YCCCReportTo(const aReport: TYCCCReport);
begin
   FReportLock.Enter;
   try
      FReport := aReport;
   finally
      FReportLock.Leave;
   end;
end;

{ ---- The state byte: radios, stereo, PTT --------------------------------- }

procedure ChangeState(const aClear, aSet: byte; const aWhat: string);
begin
   FLock.Enter;
   try
      FSO2RState := (FSO2RState and not aClear) or aSet;
      SendState;
      logger.Debug('YCCC: %s (state $%s)', [aWhat, IntToHex(FStateSent, 2)]);
   finally
      FLock.Leave;
   end;
end;

procedure YCCCComputerTransmits(const aRadio: integer);
begin
   FLock.Enter;
   try
      FTransmitting := aRadio;
      SendStateIfOther;
   finally
      FLock.Leave;
   end;
end;

procedure YCCCHeadphoneRulesChanged;
begin
   FLock.Enter;
   try
      SendStateIfOther;
   finally
      FLock.Leave;
   end;
end;

procedure YCCCSetActiveRadio(radio: integer);
begin
   if radio = 2 then
      begin
      ChangeState(SO2R_STEREO, SO2R_TX2 or SO2R_RX2, 'radio 2');
      end
   else
      begin
      ChangeState(SO2R_TX2 or SO2R_RX2 or SO2R_STEREO, 0, 'radio 1');
      end;
end;

procedure YCCCSetTransmitRadio(radio: integer);
begin
   if radio = YCCCTxRadio then
      begin
      Exit;      (* told again, the box would stop the message it is sending *)
      end;
   if radio = 2 then
      begin
      ChangeState(0, SO2R_TX2, 'transmit on radio 2');
      end
   else
      begin
      ChangeState(SO2R_TX2, 0, 'transmit on radio 1');
      end;
end;

procedure YCCCSetPTT(aOn: boolean);
begin
   if aOn then
      begin
      ChangeState(0, SO2R_PTT, 'PTT on');
      end
   else
      begin
      ChangeState(SO2R_PTT, 0, 'PTT off');
      end;
end;

function YCCCTxRadio: integer;
begin
   Result := 1;
   if (FSO2RState and SO2R_TX2) <> 0 then
      begin
      Result := 2;
      end;
end;

procedure YCCCSetStereo(stereo: boolean);
begin
   FTransmitting := 0;      (* the operator's choice has the last word for this message *)
   if stereo then
      begin
      ChangeState(0, SO2R_STEREO, 'stereo');
      end
   else
      begin
      ChangeState(SO2R_STEREO, 0, 'stereo off');
      end;
end;

procedure YCCCSetRxMode(rx2: boolean; stereo: boolean);
begin
   FTransmitting := 0;      (* as above *)
   if stereo then
      begin
      ChangeState(0, SO2R_STEREO, 'hear both');
      end
   else if rx2 then
      begin
      ChangeState(SO2R_STEREO, SO2R_RX2, 'hear radio 2');
      end
   else
      begin
      ChangeState(SO2R_STEREO or SO2R_RX2, 0, 'hear radio 1');
      end;
end;

initialization
   logger := TLogLogger.GetLogger('uYCCCSO2R');
   FOpenLock   := SyncObjs.TCriticalSection.Create;
   FReportLock := SyncObjs.TCriticalSection.Create;
   FLock       := SyncObjs.TCriticalSection.Create;

finalization
   StopLooking;
   FreeAndNil(FLookStop);
   FOpenLock.Enter;
   try
      FReport := nil;
      CloseBox;
   finally
      FOpenLock.Leave;
   end;
   FreeAndNil(FLock);
   FreeAndNil(FReportLock);
   FreeAndNil(FOpenLock);

{$ELSE}

(* NO HID OFF WINDOWS YET -- see the note at the top of this unit for what
  replaces this (HIDAPI.pas) and why it is a decision rather than a sweep.

  Every routine is present so callers compile unchanged, and every open says that it
  failed and why: a keyer set to the box shows as not connected. *)
function YCCCBoxIsPresent: boolean;
begin
   Result := False;
end;

function YCCCBoxIsGone: boolean;
begin
   Result := True;
end;

function YCCCOpen: boolean;
begin
   Result := False;
end;

function YCCCOpenForKeyer(out aReason: string): boolean;
begin
   aReason := 'TR4W reaches the YCCC SO2R box on Windows only';
   Result := False;
end;

procedure YCCCCloseForKeyer;
begin
end;

procedure YCCCShutDown;
begin
end;

procedure YCCCCloseForSwitching;
begin
end;

procedure YCCCReportTo(const aReport: TYCCCReport);
begin
end;

function YCCCSwitchingWanted: boolean;
begin
   Result := False;
end;

procedure YCCCReadStatus(const aStatus: TYCCCStatus);
begin
   aStatus.Link := ylOff;
   aStatus.HeadphonesKnown := False;
   aStatus.ReadBytes(0, 0, 0, 0);
end;

function YCCCSetHeadphones(const aMode: TYCCCHeadphones; const aBlend: boolean;
                           const aBlendAmount: byte): boolean;
begin
   Result := False;
end;

procedure YCCCSendCmd(cmd, val: byte);
begin
end;

procedure YCCCSetActiveRadio(radio: integer);
begin
end;

procedure YCCCSetTransmitRadio(radio: integer);
begin
end;

procedure YCCCSetPTT(aOn: boolean);
begin
end;

function YCCCTxRadio: integer;
begin
   Result := 1;
end;

procedure YCCCComputerTransmits(const aRadio: integer);
begin
end;

procedure YCCCHeadphoneRulesChanged;
begin
end;

procedure YCCCSetStereo(stereo: boolean);
begin
end;

procedure YCCCSetRxMode(rx2: boolean; stereo: boolean);
begin
end;

{$ENDIF}

end.
