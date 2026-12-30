unit uSerialPort;
{$I tr4w.inc}

(* THE ONE SERIAL PORT OBJECT. One instance per open port, owned by whatever
  opened it -- a radio, a rotator, a keyer.  The one exception is the CPU
  keyer, whose ports both radios may share: those live in a TSerialPortTable
  (below), keyed by device name, and the table owns them.

  IT SPEAKS NO WIN32. The body was CreateFileW / GetCommState / SetCommState /
  SetCommTimeouts / ReadFile / WriteFile / PurgeComm until 2026-09-07, which
  made every serial device in TR4W a Windows-only device. It now calls
  tr4wserial, which is FreePascal's own serial unit vendored so that it also
  exists on macOS -- see the header of tr4w\include\tr4wserial.pas for why a
  unit the RTL already ships had to be copied.

  WHAT CHANGED IN BEHAVIOUR, because two things did and neither is visible:

  1. DTR AND RTS ARE NOT ASSERTED BY OPENING A PORT. The Win32 body set the
     DCB's fDtrControl/fRtsControl bits itself; SerSetParams zeroes the DCB and
     never touches them, so both lines come up LOW. OpenRaw therefore sets them
     explicitly from ARts/ADtr, which is what the caller always passed and what
     the radio factory has always carried per radio. A rig powered or enabled
     off one of those lines would otherwise come up dead, silently.

  2. READS ARE TIMED, NOT NON-BLOCKING. SerRead sets ReadIntervalTimeout to
     MAXDWORD -- return immediately with whatever is buffered -- which would
     spin a reader thread at 100% CPU. UnixReadTimeout is the form that waits,
     and ReadTimeoutMs (10 ms, the value the Win32 body used) is what it waits
     for. Any read here is on a reading thread, so blocking is correct; nothing
     sets tr4wserial's SerialIdle hook and nothing should, because that exists
     for calls made on the main thread.

  GONE, AND NOTHING CALLED THEM (checked across src, test and every .lpr):
  Open and its TSerialBaudRate / TSerialParity / TSerialStopBits enums, the
  untyped Read and Write, and the Handle property. The enums also declared
  Mark and Space parity and 1.5 stop bits, which no caller ever selected and
  which FreePascal's serial unit cannot express -- so they were a promise this
  class could not have kept anyway. *)

interface

uses
  SysUtils,
  SyncObjs,
  (* WIN32 IN THIS UNIT, in two places and for two reasons.

    1. SetDTR/SetRTS: EscapeCommFunction, because FPC's own SerSetDTR costs
    6.2x as much there and this is the CW keying path. The reasoning is beside
    those two methods.

    2. THE PORT IS OPENED OVERLAPPED, and read and written through
    OVERLAPPED calls (issue #427). A synchronous handle runs ONE operation at
    a time, so the radio thread's pending 10 ms read made the keyer's
    EscapeCommFunction on the same handle wait for it to time out: measured
    on a K4 on COM5 with CAT and DTR keying on one port, DTR calls took 4 to 6
    ms on average and up to 20 ms (one or two read timeouts), where a keyer
    alone on the port takes 0.15 ms. At 28 WPM a dot is 43 ms. An overlapped
    handle lets the control call run beside the read. FPC's SerOpen,
    SerReadTimeout and SerWrite are synchronous, so the Windows arm of
    OpenRaw, ReadBytes and WriteBytes does not use them; tr4wserial stays a
    verbatim copy of FPC's.

    The comm-state calls (GetCommState, SetCommState, PurgeComm) still go
    through tr4wserial. *)
  {$IFDEF WINDOWS}
{$IFDEF WINDOWS}
  (* GATED WITH ITS CALLS (2026-09-08). SetDTR and SetRTS already carry an
    {$IFDEF WINDOWS} / {$ELSE} pair -- EscapeCommFunction on Windows, the
    serial units SerSetDTR / SerSetRTS elsewhere -- so the CODE was ready
    and only this clause was not. That is the same trap TF documents: a
    unit whose code is guarded while its imports are not fails on the
    clause and never reaches the code. *)
  Windows,
{$ENDIF}
  {$ENDIF}
  tr4wserial,
  (* Why an open failed, in words an operator can act on. No widget set and
    no platform calls of its own on Windows, so linking it costs tr4wserver
    nothing. *)
  uSerialDiagnosis;

type
  ESerialError = class(Exception);

  TSerialPort = class
  private
    FHandle: TSerialHandle;
    FPortName: string;
    FReadTimeoutMs: integer;
    {$IFDEF WINDOWS}
    (* The overlapped-I/O state (issue #427). One event and one lock per
      direction: a reader and a writer run on different threads and must
      not share an OVERLAPPED. The locks also let Close wait for an
      operation in flight (at most one read timeout) before it closes the
      handle and the events under it. *)
    FReadEvent: THandle;
    FWriteEvent: THandle;
    FReadLock: SyncObjs.TCriticalSection;
    FWriteLock: SyncObjs.TCriticalSection;
    (* The read timeout last given to the driver, so a read asks for it only
      when it changed. -1 = not set since open. *)
    FAppliedReadTimeoutMs: integer;
    function WinReadTimeout(var aBuffer; aCount: integer): integer;
    function WinWrite(const aBuffer; aCount: integer): integer;
    (* ClearCommError, for DriverState and IsPresent. False: no answer. *)
    function AskDriver(out aErrors: DWORD; out aStat: TComStat): Boolean;
    {$ELSE}
    (* What arrives within the read timeout, at most aCount. NOT SerReadTimeout:
      once a USB adapter is unplugged the port is always ready to read and always
      gives nothing, and on Linux that routine then never returned (issue 565). *)
    function UnixReadTimeout(var aBuffer: array of Byte; aCount: Integer): Integer;
    {$ENDIF}
    procedure CheckHandle;
    function DeviceName: string;
    class function OpenFailed(AHandle: TSerialHandle): Boolean; static;
  protected
    (* VIRTUAL FOR THE TEST SEAM SetDTR AND SetRTS HAVE (issue 546): a recording
      port that is never opened must be able to answer that it is, because the
      CPU keyer refuses a message for a radio whose port is not open. *)
    function GetIsOpen: Boolean; virtual;
  public
    constructor Create(const APortName: string);
    destructor Destroy; override;

    (* Open with the numbers the radio registry stores.

      AParity is 0/1/2 -- uRadioRegistry's PARITY_NONE/ODD/EVEN, whose ordinals
      happen to be TParityType's as well, which is why this takes a byte rather
      than the enum. Anything else raises rather than silently opening a port
      with parity the caller did not ask for. *)
    procedure OpenRaw(
      ABaudRate: DWORD;
      ADataBits: Byte;
      AStopBits: Byte;
      AParity: Byte;
      ARts: Boolean = False;
      ADtr: Boolean = False
    ); virtual;
    (* VIRTUAL, like the open, the byte reads and writes, DriverState and
      IsPresent, for uWinKeyerTestPort alone: a WinKeyer that is a test program. *)
    procedure Close; virtual;

    {$IFDEF WINDOWS}
    (* The Windows open itself. PUBLIC ONLY SO A UNIT TEST CAN REACH IT
      (uTestSerialHandleInherit opens NUL through it and asks Windows whether
      the handle is inheritable); OpenRaw is the only caller in the program.
      Answers NO_PORT on failure. *)
    class function OpenOverlapped(const aDeviceName: string): TSerialHandle; static;
    {$ENDIF}

    (* DRIVE DTR AND RTS DIRECTLY, for the CPU keyer.

      These are not I/O -- they assert a modem control line -- and they are the
      keyer's element clock: at 40 WPM a dit is about 30 ms and each one is two
      edges, so what an edge costs is not academic.

      NOT SerSetDTR / SerSetRTS ON WINDOWS, and that is the whole reason these
      exist. FreePascal implements them there as GetCommState + SetCommState
      (serial.pp:334-364): it reads the entire device control block back from
      the driver, flips two bits, and writes baud, parity, byte size and flow
      control back down again -- on every keying edge. Measured on NY4I's
      WinKeyer port, 2000 edges each way:

        EscapeCommFunction   75.10 us per edge
        SerSetRTS           465.78 us per edge   -- 6.2x

      So Windows keeps the single call it has always used and CW timing does
      not change. Every other platform gets FPC's unix arm, which is already
      the right primitive: one fpioctl(TIOCMBIS/TIOCMBIC), not a termios
      round-trip.

      VIRTUAL FOR ONE REASON: a unit test records which line the keyer drives
      on a port it never opens (uTestKeyerPortApply, issue #446). A closed
      port ignores both calls, so without the seam no test can see RTS move.
      One VMT dispatch beside a 75 us EscapeCommFunction is not measurable. *)
    procedure SetDTR(aOn: Boolean); virtual;
    procedure SetRTS(aOn: Boolean); virtual;

    function ReadString(MaxLen: Integer): string;
    procedure WriteString(const S: string);
    (* Byte-exact I/O for binary protocols (e.g. Icom CI-V). A serial port is a
      byte stream: text goes through WriteString (encoded to ASCII bytes here),
      binary goes through WriteBytes/ReadBytes. Never write a UTF-16 string's
      code units as if they were wire bytes. *)
    procedure WriteBytes(const Data: TBytes); virtual;
    function ReadBytes(MaxLen: Integer): TBytes; virtual;
    (* WHAT THE DRIVER SAYS OF THE LINK, for the log when a device stops
      answering: bytes not sent yet, bytes not read, line errors, what holds the
      transmitter, and the lines. ClearCommError is called here because nothing in
      tr4wserial or the RTL answers the first four. '' off Windows. *)
    function DriverState: string; virtual;
    (* IS THE DEVICE STILL THERE? False once a USB adapter is unplugged, and for a
      port that is not open. Sends nothing. On Windows a read of a missing adapter
      looks like a quiet line, and ClearCommError fails (error 5 on NY4I's
      WinKeyer, 2026-12-24). On Linux and macOS the device node goes, or the
      driver answers that the device is gone. *)
    function IsPresent: Boolean; virtual;

    property PortName: string read FPortName;
    property IsOpen: Boolean read GetIsOpen;
    (* How long a read waits for the first byte. Ten milliseconds is what the
      Win32 body's COMMTIMEOUTS asked for and what the reading threads were
      written against. *)
    property ReadTimeoutMs: integer read FReadTimeoutMs write FReadTimeoutMs;
  end;

  (* PORT OBJECTS KEYED BY DEVICE NAME, OWNED BY THE TABLE.

    For the one owner that genuinely shares a port: the CPU keyer, where both
    radios may nominate the same keying line and it can only be opened once.
    It was `array[TSerialPortRange] of TSerialPort`, indexed by the PortType
    ordinal -- and a port on /dev/ttyUSB0 has no ordinal, so the index was
    NoPort, outside the range.  docs\PORT_IDENTITY_PLAN.md step 4.

    THE TABLE OWNS EVERY PORT IN IT.  Release frees one and FreeAll frees the
    rest; a holder of a reference (RadioObject.tKeyerSerialPort) must be
    cleared by whoever releases -- LOGK1EA.ReleaseKeyerPort does that for both
    radios.  Nothing here opens a port: Acquire creates the object closed.

    Names compare through uPortAddress.SameDeviceName -- case-insensitive on
    Windows only, as the OS is. *)
  TSerialPortTable = class
  private
    FNames: array of string;
    FPorts: array of TSerialPort;
    function IndexOfName(const aName: string): Integer;
    function IndexOfPort(const aPort: TSerialPort): Integer;
    procedure RemoveAt(aIndex: Integer);
  public
    destructor Destroy; override;
    (* The port for this name, or nil. *)
    function Find(const aName: string): TSerialPort;
    (* The port for this name, created (closed) if the table has none.  nil
      for an empty name: '' is "no port", never a device. *)
    function Acquire(const aName: string): TSerialPort;
    (* Free this port and drop it from the table.  A port the table does not
      hold is left alone -- it is not ours to free. *)
    procedure Release(const aPort: TSerialPort);
    procedure FreeAll;
    function Count: Integer;
  end;

implementation

uses
  {$IFDEF UNIX}
  BaseUnix, Unix, UnixType, termio,   (* IsPresent's ioctl *)
  {$ENDIF}
  uPortAddress;   // SameDeviceName -- one rule for "the same port"

const
  (* SerOpen answers 0 on failure, NOT INVALID_HANDLE_VALUE -- it maps the
    Windows sentinel onto zero itself so that one test works on both
    platforms. *)
  NO_PORT = TSerialHandle(0);

  READ_TIMEOUT_MS_DEFAULT = 10;

{ TSerialPort }

constructor TSerialPort.Create(const APortName: string);
begin
   inherited Create;
   FHandle := NO_PORT;
   FPortName := APortName;          (* 'COM1', 'COM10', '/dev/ttyUSB0' *)
   FReadTimeoutMs := READ_TIMEOUT_MS_DEFAULT;
   {$IFDEF WINDOWS}
   FReadLock := SyncObjs.TCriticalSection.Create;
   FWriteLock := SyncObjs.TCriticalSection.Create;
   FAppliedReadTimeoutMs := -1;
   {$ENDIF}
end;

destructor TSerialPort.Destroy;
begin
   Close;
   {$IFDEF WINDOWS}
   FReadLock.Free;
   FWriteLock.Free;
   {$ENDIF}
   inherited Destroy;
end;

{$IFDEF WINDOWS}
(* A WINDOWS EVENT FOR ONE OVERLAPPED OPERATION, manual-reset and unsignalled.
  NOT SyncObjs.TEvent: its Handle is a pointer to the RTL's own record, not
  the Windows handle, and an OVERLAPPED needs the real one (measured: with it
  every write failed, "Short write on COM7"). ReadFile and WriteFile reset the
  event themselves when the operation starts, so no ResetEvent is needed. *)
function NewOverlappedEvent: THandle;
begin
   Result := Windows.CreateEvent(nil, True, False, nil);
end;

(* OPEN THE DEVICE OVERLAPPED. FILE_FLAG_OVERLAPPED is the whole point (see the
  note on the uses clause): it is what lets EscapeCommFunction run while a read
  is pending. Read and write and no sharing, as FPC's SerOpen passed; like
  SerOpen, a failure answers 0 so OpenFailed's one test works. NOTHING may run
  between this call and the DiagnoseSerialOpenFailure that reads GetLastError
  after a failure.

  THE HANDLE IS NOT INHERITABLE, and it must never be. SerOpen passed an
  inheritable one and this copied it; nothing in TR4W ever needed that, and it
  cost a port. A program TR4W starts while a port is open (Open in text
  editor, an MP3 player, MMTTY) gets a COPY of an inheritable handle, and that
  copy outlives TR4W. Measured on NY4I's station, 2026-12-17: Notepad++,
  launched by "Open in text editor", still held \Device\VCP2 (COM5, the K4's
  PC1 port) after TR4W exited (handle64; its parent pid was the old TR4W), so
  every later start was refused with "Cannot open COM5 (error 5: Access is
  denied)" until Notepad++ was closed. uPlatformProcess.Launch also starts
  every child with inheritance off; this is the half that does not depend on
  how the child was started. uTestSerialHandleInherit pins it. *)
class function TSerialPort.OpenOverlapped(const aDeviceName: string): TSerialHandle;
var
   security: TSecurityAttributes;
   h:        THandle;
begin
   security.nLength := SizeOf(TSecurityAttributes);
   security.lpSecurityDescriptor := nil;
   security.bInheritHandle := False;   (* see above: never inheritable *)
   h := Windows.CreateFileW(PWideChar(UnicodeString(aDeviceName)),
                            GENERIC_READ or GENERIC_WRITE,
                            0,
                            @security,
                            OPEN_EXISTING,
                            FILE_FLAG_OVERLAPPED,
                            0);
   if h = INVALID_HANDLE_VALUE then
      begin
      Result := NO_PORT;
      end
   else
      begin
      Result := TSerialHandle(h);
      end;
end;

(* A READ THAT WAITS UP TO FReadTimeoutMs, WITHOUT HOLDING THE HANDLE.

  The same driver timeouts SerReadTimeout sets (no interval timeout, a total
  timeout of the wait), so what comes back is what always came back. The
  difference is the OVERLAPPED call: ReadFile answers ERROR_IO_PENDING at
  once, and GetOverlappedResult waits on OUR event, not on the file object,
  so the keyer's EscapeCommFunction is not queued behind it. *)
function TSerialPort.WinReadTimeout(var aBuffer; aCount: integer): integer;
var
   timeouts: TCommTimeouts;
   ov:       TOverlapped;
   got:      DWORD;
begin
   Result := 0;
   FReadLock.Enter;
   try
      if not IsOpen then
         begin
         Exit;
         end;
      if FAppliedReadTimeoutMs <> FReadTimeoutMs then
         begin
         (* GetCommTimeouts / SetCommTimeouts: the two new Win32 comm calls
           here, and why. tr4wserial's only way to set a read timeout is
           SerReadTimeout, which sets it and then reads SYNCHRONOUSLY -- the
           very call that blocks the handle. The driver timeouts have to be
           set from here so the overlapped read can use them. *)
         if GetCommTimeouts(FHandle, timeouts) then
            begin
            timeouts.ReadIntervalTimeout := 0;
            timeouts.ReadTotalTimeoutConstant := FReadTimeoutMs;
            if SetCommTimeouts(FHandle, timeouts) then
               begin
               FAppliedReadTimeoutMs := FReadTimeoutMs;
               end;
            end;
         end;
      ov := Default(TOverlapped);
      ov.hEvent := FReadEvent;   (* ReadFile resets it as the operation starts *)
      got := 0;
      if Windows.ReadFile(FHandle, aBuffer, aCount, got, @ov) then
         begin
         Result := got;
         end
      else
         begin
         if (GetLastError = ERROR_IO_PENDING) and
            GetOverlappedResult(FHandle, ov, got, True) then
            begin
            Result := got;
            end;
         end;
   finally
      FReadLock.Leave;
   end;
end;

(* THE SAME FOR A WRITE: returns when the bytes are accepted (the driver's own
  write timeout, 30 s, set by SerSetParams, still applies). *)
function TSerialPort.WinWrite(const aBuffer; aCount: integer): integer;
var
   ov:      TOverlapped;
   written: DWORD;
begin
   Result := 0;
   FWriteLock.Enter;
   try
      if not IsOpen then
         begin
         Exit;
         end;
      ov := Default(TOverlapped);
      ov.hEvent := FWriteEvent;  (* WriteFile resets it as the operation starts *)
      written := 0;
      if Windows.WriteFile(FHandle, aBuffer, aCount, written, @ov) then
         begin
         Result := written;
         end
      else
         begin
         if (GetLastError = ERROR_IO_PENDING) and
            GetOverlappedResult(FHandle, ov, written, True) then
            begin
            Result := written;
            end;
         end;
   finally
      FWriteLock.Leave;
   end;
end;
{$ENDIF}

function TSerialPort.GetIsOpen: Boolean;
begin
   (* Through OpenFailed, so that the two platforms sentinels are tested in
     one place rather than in two that can drift. *)
   Result := not OpenFailed(FHandle);
end;

procedure TSerialPort.CheckHandle;
begin
   if not IsOpen then
      begin
      raise ESerialError.Create('Serial port not open');
      end;
end;

(* THE PORT NAME THE PLATFORM WANTS.

  On Windows a COM port above 9 can only be opened through the \\.\ device
  namespace -- 'COM10' fails and '\\.\COM10' works -- and the prefix is
  harmless below 10, so it is applied to every COMn name. A name that already
  carries it, or that is not a COMn at all, is passed through untouched.

  Everywhere else the name is a path and there is nothing to decorate. *)
function TSerialPort.DeviceName: string;
begin
   Result := FPortName;
   {$IFDEF WINDOWS}
   if (Pos('\\.\', Result) = 0) and (Copy(UpperCase(Result), 1, 3) = 'COM') then
      begin
      Result := '\\.\' + Result;
      end;
   {$ENDIF}
end;

(* DID THE OPEN FAIL? THE TWO PLATFORMS ANSWER DIFFERENTLY, AND THE VENDORED
  INTERFACE ONLY DOCUMENTS ONE OF THEM.

  tr4wserial.pas's declaration says "Returns 0 if device could not be found",
  and the WINDOWS body makes that true -- it maps INVALID_HANDLE_VALUE onto
  zero itself. The UNIX body does not: SerOpen there is fpopen, and fpopen
  answers -1. So a test of `= 0` is false for every failed open on Linux and
  macOS, and OpenRaw went on to configure and hand out a handle of -1. A radio
  on a port this user cannot open came up looking connected and simply never
  answered.

  This is the same Windows/Unix interface-versus-body split that gave SerBreak
  a default of 250 ms in a header whose Unix body declares 0 -- the vendored
  transport's characteristic failure. It is fixed HERE and not there, because
  that file is a verbatim copy of FreePascal's and a local edit to it is
  invisible to the next person who diffs it. *)
class function TSerialPort.OpenFailed(AHandle: TSerialHandle): Boolean;
begin
   {$IFDEF UNIX}
   (* A file descriptor of 0 is stdin and is never a port we opened, so the
     two sentinels can be tested together. *)
   Result := AHandle <= 0;
   {$ELSE}
   Result := AHandle = NO_PORT;
   {$ENDIF}
end;

procedure TSerialPort.OpenRaw(
  ABaudRate: DWORD;
  ADataBits: Byte;
  AStopBits: Byte;
  AParity: Byte;
  ARts: Boolean;
  ADtr: Boolean);
var
   parity: TParityType;
   why:    string;
begin
   if IsOpen then
      begin
      Exit;
      end;

   if AParity > Ord(High(TParityType)) then
      begin
      raise ESerialError.CreateFmt(
         'Cannot open %s: parity %d is not none, odd or even',
         [FPortName, AParity]);
      end;
   parity := TParityType(AParity);

   (* EXPLICIT, not implicit. tr4wserial is FPC RTL code and compiles without
     the UnicodeStrings modeswitch, so its String is an AnsiString and the
     assignment would narrow silently. A device name is ASCII on every
     platform TR4W runs on -- COMn, /dev/ttyUSB0, /dev/cu.usbserial-A50285BI
     -- so there is nothing to lose, but the conversion is written down. *)
   {$IFDEF WINDOWS}
   FHandle := OpenOverlapped(DeviceName);
   {$ELSE}
   FHandle := SerOpen(AnsiString(DeviceName));
   {$ENDIF}
   if OpenFailed(FHandle) then
      begin
      (* FIRST, BEFORE ANYTHING ELSE: the diagnosis reads errno (POSIX) or
        GetLastError (Windows, issue #434: 'Cannot open COM7 (error 5:
        Access is denied)'), and any intervening system call would overwrite
        it. *)
      why := DiagnoseSerialOpenFailure(FPortName);
      FHandle := NO_PORT;
      if why <> '' then
         begin
         (* Explicit: Exception.Create takes an AnsiString and this unit is
           UTF-16. The OS text can be in the machine's language (Windows'
           FormatMessage, POSIX strerror), so it is not always ASCII; the
           conversion goes through DefaultSystemCodePage, and whether that
           is lossless for a non-English Windows' text is NOT VERIFIED (issue
           #434); the error NUMBER survives either way. Written down rather
           than left to the compiler. *)
         raise ESerialError.Create(AnsiString(why));
         end;
      raise ESerialError.CreateFmt('Cannot open %s', [FPortName]);
      end;

   (* No flow control, which is what the Win32 body asked for: it set fBinary
     and nothing else, so neither CTS output control nor XON/XOFF was ever in
     play on a TR4W serial link. *)
   SerSetParams(FHandle, ABaudRate, ADataBits, parity, AStopBits, []);

   (* EXPLICIT, because SerSetParams leaves both lines low. See the note at the
     top of the unit -- this is the one behaviour that does not survive the
     move on its own. *)
   SerSetDTR(FHandle, ADtr);
   SerSetRTS(FHandle, ARts);

   SerFlushInput(FHandle);
   SerFlushOutput(FHandle);

   {$IFDEF WINDOWS}
   (* Manual-reset, unsignalled: each operation resets its own before it
     starts. SerSetParams just replaced the driver's timeouts, so the next
     read must set its own again. *)
   FReadEvent := NewOverlappedEvent;
   FWriteEvent := NewOverlappedEvent;
   FAppliedReadTimeoutMs := -1;
   {$ENDIF}
end;

procedure TSerialPort.SetDTR(aOn: Boolean);
begin
   if not IsOpen then
      begin
      Exit;
      end;
   {$IFDEF WINDOWS}
   if aOn then
      begin
      Windows.EscapeCommFunction(FHandle, Windows.SETDTR);
      end
   else
      begin
      Windows.EscapeCommFunction(FHandle, Windows.CLRDTR);
      end;
   {$ELSE}
   SerSetDTR(FHandle, aOn);
   {$ENDIF}
end;

procedure TSerialPort.SetRTS(aOn: Boolean);
begin
   if not IsOpen then
      begin
      Exit;
      end;
   {$IFDEF WINDOWS}
   if aOn then
      begin
      Windows.EscapeCommFunction(FHandle, Windows.SETRTS);
      end
   else
      begin
      Windows.EscapeCommFunction(FHandle, Windows.CLRRTS);
      end;
   {$ELSE}
   SerSetRTS(FHandle, aOn);
   {$ENDIF}
end;

procedure TSerialPort.Close;
begin
   {$IFDEF WINDOWS}
   (* Both locks, so a read or write in flight (a read lasts at most
     ReadTimeoutMs) finishes before the handle and the events go. A thread
     that closes the port from inside its own read already holds the lock,
     and a critical section is re-entrant. *)
   FReadLock.Enter;
   FWriteLock.Enter;
   try
      if IsOpen then
         begin
         SerClose(FHandle);
         FHandle := NO_PORT;
         CloseHandle(FReadEvent);
         CloseHandle(FWriteEvent);
         FReadEvent := 0;
         FWriteEvent := 0;
         end;
   finally
      FWriteLock.Leave;
      FReadLock.Leave;
   end;
   {$ELSE}
   if IsOpen then
      begin
      SerClose(FHandle);
      FHandle := NO_PORT;
      end;
   {$ENDIF}
end;

function TSerialPort.ReadString(MaxLen: Integer): string;
begin
   Result := string(TEncoding.ASCII.GetString(ReadBytes(MaxLen)));
end;

procedure TSerialPort.WriteString(const S: string);
begin
   (* Serial is a byte stream. Encode the (ASCII CAT) text to its wire bytes
     rather than writing the string's own code units: with UnicodeStrings,
     Length(S) is a code-unit count and not a byte count, and writing S[1]
     directly sent "F<00>A<00>..." for "FA...", breaking every serial radio. *)
   WriteBytes(TEncoding.ASCII.GetBytes(S));
end;

procedure TSerialPort.WriteBytes(const Data: TBytes);
var
   written: Integer;
begin
   if Length(Data) = 0 then
      begin
      Exit;
      end;
   CheckHandle;
   {$IFDEF WINDOWS}
   written := WinWrite(Data[0], Length(Data));
   {$ELSE}
   written := SerWrite(FHandle, Data[0], Length(Data));
   {$ENDIF}
   if written <> Length(Data) then
      begin
      raise ESerialError.CreateFmt('Short write on %s (%d byte(s))',
                                   [FPortName, Length(Data)]);
      end;
end;

{$IFDEF WINDOWS}
function TSerialPort.AskDriver(out aErrors: DWORD; out aStat: TComStat): Boolean;
begin
   aStat := Default(TComStat);
   aErrors := 0;
   Result := ClearCommError(FHandle, aErrors, @aStat);
end;
{$ENDIF}

function TSerialPort.IsPresent: Boolean;
{$IFDEF WINDOWS}
var
   errors: DWORD;
   stat:   TComStat;
{$ELSE}
var
   lines: cint;
   why:   cint;
{$ENDIF}
begin
   Result := IsOpen;
   if Result then
      begin
      {$IFDEF WINDOWS}
      Result := AskDriver(errors, stat);
      {$ELSE}
      (* The node goes as the adapter does. It may be back within the second,
        and this handle is dead all the same: the driver then answers with one
        of three errors. Any other error is no proof -- a pseudo-terminal has no
        modem lines to ask about. *)
      Result := FileExists(DeviceName);
      if Result and (fpIoctl(FHandle, TIOCMGET, @lines) < 0) then
         begin
         why := fpGetErrno;
         Result := (why <> ESysEIO) and (why <> ESysENXIO) and (why <> ESysENODEV);
         end;
      {$ENDIF}
      end;
end;

function TSerialPort.DriverState: string;
{$IFDEF WINDOWS}
var
   errors: DWORD;
   stat:   TComStat;
{$ENDIF}
begin
   Result := '';
   {$IFDEF WINDOWS}
   if not IsOpen then
      begin
      Result := 'not open';
      Exit;
      end;
   if not AskDriver(errors, stat) then
      begin
      Result := UnicodeFormat('no answer from the driver (error %d)', [GetLastError]);
      Exit;
      end;
   Result := UnicodeFormat('%d byte(s) not sent, %d not read, line errors $%x, ' +
                           'holds $%x, CTS=%s DSR=%s, port flags $%x',
                           [stat.cbOutQue, stat.cbInQue, errors, stat.flag0,
                            BoolToStr(SerGetCTS(FHandle), True),
                            BoolToStr(SerGetDSR(FHandle), True),
                            SerSaveState(FHandle).Flags]);
   {$ENDIF}
end;

{$IFDEF UNIX}
function TSerialPort.UnixReadTimeout(var aBuffer: array of Byte; aCount: Integer): Integer;
var
   ready:   TFDSet;
   started: QWord;
   left:    Integer;
   got:     Integer;
begin
   Result := 0;
   started := GetTickCount64;
   left := FReadTimeoutMs;
   repeat
      fpFD_ZERO(ready);
      fpFD_SET(FHandle, ready);
      if fpSelect(FHandle + 1, @ready, nil, nil, left) <= 0 then
         begin
         Exit;
         end;
      got := fpRead(FHandle, aBuffer[Result], aCount - Result);
      left := FReadTimeoutMs - Integer(GetTickCount64 - started);
      if got <= 0 then
         begin
         (* Unplugged. The wait is kept, so the thread that reads does not spin
           until it finds that out (IsPresent). *)
         if left > 0 then
            begin
            Sleep(left);
            end;
         Exit;
         end;
      Inc(Result, got);
   until (Result >= aCount) or (left <= 0);
end;
{$ENDIF}

function TSerialPort.ReadBytes(MaxLen: Integer): TBytes;
var
   buffer: array[0..1023] of byte;
   want:   Integer;
   got:    LongInt;
begin
   Result := nil;
   CheckHandle;

   want := MaxLen;
   if want > SizeOf(buffer) then
      begin
      want := SizeOf(buffer);
      end;
   if want <= 0 then
      begin
      Exit;
      end;

   (* A read that waits, not SerRead: SerRead returns whatever happens to be
     buffered, immediately, which turns a reading thread into a spin loop. *)
   {$IFDEF WINDOWS}
   got := WinReadTimeout(buffer, want);
   {$ELSE}
   got := UnixReadTimeout(buffer, want);
   {$ENDIF}
   if got <= 0 then
      begin
      Exit;
      end;

   SetLength(Result, got);
   Move(buffer[0], Result[0], got);
end;

(* ---------------------------------------------------------------------------
  TSerialPortTable
  --------------------------------------------------------------------------- *)

destructor TSerialPortTable.Destroy;
begin
   FreeAll;
   inherited Destroy;
end;

function TSerialPortTable.IndexOfName(const aName: string): Integer;
var
   i: Integer;
begin
   Result := -1;
   for i := 0 to High(FNames) do
      begin
      if SameDeviceName(FNames[i], aName) then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

function TSerialPortTable.IndexOfPort(const aPort: TSerialPort): Integer;
var
   i: Integer;
begin
   Result := -1;
   if aPort = nil then
      begin
      Exit;
      end;
   for i := 0 to High(FPorts) do
      begin
      if FPorts[i] = aPort then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

procedure TSerialPortTable.RemoveAt(aIndex: Integer);
var
   i: Integer;
begin
   for i := aIndex to High(FPorts) - 1 do
      begin
      FNames[i] := FNames[i + 1];
      FPorts[i] := FPorts[i + 1];
      end;
   SetLength(FNames, Length(FNames) - 1);
   SetLength(FPorts, Length(FPorts) - 1);
end;

function TSerialPortTable.Find(const aName: string): TSerialPort;
var
   index: Integer;
begin
   Result := nil;
   index := IndexOfName(aName);
   if index >= 0 then
      begin
      Result := FPorts[index];
      end;
end;

function TSerialPortTable.Acquire(const aName: string): TSerialPort;
var
   n: Integer;
begin
   Result := nil;
   if Trim(aName) = '' then
      begin
      Exit;
      end;
   Result := Find(aName);
   if Result <> nil then
      begin
      Exit;
      end;
   Result := TSerialPort.Create(Trim(aName));
   n := Length(FPorts);
   SetLength(FNames, n + 1);
   SetLength(FPorts, n + 1);
   FNames[n] := Trim(aName);
   FPorts[n] := Result;
end;

procedure TSerialPortTable.Release(const aPort: TSerialPort);
var
   index: Integer;
   port: TSerialPort;
begin
   index := IndexOfPort(aPort);
   if index < 0 then
      begin
      Exit;
      end;
   port := FPorts[index];
   (* Out of the table FIRST, so a destructor that raises cannot leave a
     freed object behind in it. *)
   RemoveAt(index);
   port.Free;
end;

procedure TSerialPortTable.FreeAll;
begin
   while Length(FPorts) > 0 do
      begin
      Release(FPorts[High(FPorts)]);
      end;
end;

function TSerialPortTable.Count: Integer;
begin
   Result := Length(FPorts);
end;

end.
