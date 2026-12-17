(*
 Copyright Thomas M. Schaefer, NY4I (c) 2026.

 This file is part of TR4W  (SRC)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.

 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General
     Public License along with TR4W in  GPL_License.TXT.
If not, ref:
http://www.gnu.org/licenses/gpl-3.0.txt
 *)
(* THE MMTTY REMOTE PROTOCOL, AS DATA AND AS PURE FUNCTIONS.

  Source: JE3HHT's "Using the MMTTY Engine with your programs" (last updated
  2003-01-31; docs\Using the MMTTY Engine with your programs.md).  THIS UNIT
  HOLDS NO WINDOW, NO PROCESS AND NO PROGRAM STATE: it compiles on every
  platform, links nothing from the application, and is what the unit tests and
  the bench drive.  uMmttyLink owns the window and the shared memory; uMMTTY
  reacts to the messages; uMmttyEngine is the TDigitalEngine.

  WHERE THE ORIGINAL AND THE SPEC WRITTEN FROM IT DISAGREE, THE ORIGINAL WINS.
  The numbers below are the original's C enums counted from 0 (RXM) and $8000
  (TXM).  The original has TWO missing commas (after RXM_SETLPF and after
  TXM_THREAD), which is why a reader of the prose alone loses a number:
    RXM_SETTXDELAY follows RXM_SETLPF            = 20
    TXM_PROFILE    follows TXM_THREAD            = $8010
    TXM_RADIOFREQ  $8013, TXM_SHOWSETUP $8014, TXM_SHOWPROFILE $8015
  (uMMTTY used to carry TXM_RADIOFREQ = $8000 in a comment: wrong.)
  RXM_ENBSHARED is described in the prose and is NOT in the enum at all, so its
  number 29 (the next after RXM_SETLENGTH = 28) is INFERRED:
  TODO(verify) against a real MMTTY 1.64 or later.

  THE HANDSHAKE REPLY IS RXM_HANDLE.  The original contradicts itself: its
  sample line posts wParam TXM_HANDLE, its message table says RXM_HANDLE.  The
  D7 tree (tr4w.dpr dispatch, uMMTTY) posted RXM_HANDLE and worked on the air,
  and so does this tree.  TODO(verify) on the bench: MMTTY must survive 10 s.

  THE LPARAM IS 32 BITS, because MMTTY is a 32-bit program and the value it
  posted was a 32-bit LPARAM.  Every message is masked to 32 bits before it is
  split into halves or used as a handle, and a handle is SIGN-EXTENDED from
  32 bits (the way Windows moves a handle between 32 and 64 bits) -- a window
  handle is a 32-bit significant value on both.

  THE SHARED MEMORY LAYOUT (TMMTTYShared) is 21716 bytes; every member is a
  32-bit LONG or a byte, so a 32-bit MMTTY and a 64-bit TR4W see the same
  layout.  This record is the one an outside program defines (NY4I's "records
  only at a boundary" rule): the layout IS the interface.  The sum of the
  offsets is checked in uTestMmttyProtocol.

  EVERYTHING IN THE BLOCK IS UNTRUSTED: another program, or an older MMTTY at
  a smaller size, may have written it.  A string is read with a bounded scan
  (no NUL means the end of the field, not the end of memory); a sample rate of
  0 never reaches a division; the block is copied ONCE into local memory and
  only the copy is parsed, never validated and then read again. *)
unit uMmttyProtocol;

{$I tr4w.inc}

interface

const
   (* THE NAME OF MMTTY'S REGISTERED WINDOW MESSAGE and of its shared memory.
     The message id is never a constant: RegisterWindowMessage hands it out. *)
   MMTTY_MESSAGE_NAME = 'MMTTY';
   MMTTY_SHARED_NAME  = 'MMTTY';

   (* App -> MMTTY (wParam).  Counted from 0 in the original's enum. *)
   RXM_HANDLE                            = $0000;
   RXM_REQHANDLE                         = $0001;
   RXM_EXIT                              = $0002;
   RXM_PTT                               = $0003;
   RXM_CHAR                              = $0004;
   RXM_WINPOS                            = $0005;
   RXM_WIDTH                             = $0006;
   RXM_REQPARA                           = $0007;
   RXM_SETBAUD                           = $0008;
   RXM_SETMARK                           = $0009;
   RXM_SETSPACE                          = $000A;
   RXM_SETSWITCH                         = $000B;
   RXM_SETHAM                            = $000C;
   RXM_SHOWSETUP                         = $000D;
   RXM_SETVIEW                           = $000E;
   RXM_SETSQLVL                          = 15;
   RXM_SHOW                              = 16;
   RXM_SETFIG                            = 17;
   RXM_SETRESO                           = 18;
   RXM_SETLPF                            = 19;
   RXM_SETTXDELAY                        = 20;
   RXM_UPDATECOM                         = 21;
   RXM_SUSPEND                           = 22;
   RXM_NOTCH                             = 23;
   RXM_PROFILE                           = 24;
   RXM_TIMER                             = 25;
   RXM_ENBFOCUS                          = 26;   // MMTTY 1.63A and later
   RXM_SETDEFFREQ                        = 27;   // 1.63B and later
   RXM_SETLENGTH                         = 28;   // 1.63B and later
   RXM_ENBSHARED                         = 29;   // 1.64 and later; TODO(verify): INFERRED, not in the original's enum

   (* RXM_PTT's lParam. *)
   RXM_PTT_SWITCH_TO_RX_IMMEDIATELY      = $00000000;
   RXM_PTT_SWITCH_TO_RX_AFTER_THE_TRANSMISSION_IS_COMPLETED = $00000001;
   RXM_PTT_SWITCH_TO_TX                  = $00000002;
   RXM_PTT_CLEAR_THE_TX_BUFFER           = $00000004;

   (* RXM_PROFILE's upper 16 bits (the lower 16 are the slot, 0..15). *)
   MMTTY_PROFILE_RETRIEVE = 0;
   MMTTY_PROFILE_STORE    = 1;
   MMTTY_PROFILE_DELETE   = 2;
   MMTTY_PROFILE_LOAD     = 3;   // file dialog: never with a stay-on-top window
   MMTTY_PROFILE_SAVE     = 4;   // file dialog
   MMTTY_PROFILE_ASSIGN   = 5;   // dialog
   MMTTY_PROFILE_SLOTS    = 16;

   (* MMTTY -> app (wParam).  Counted from $8000. *)
   TXM_HANDLE                            = $8000;
   TXM_REQHANDLE                         = $8001;
   TXM_START                             = $8002;
   TXM_CHAR                              = $8003;
   TXM_PTTEVENT                          = $8004;
   TXM_WIDTH                             = $8005;   // was spelled TXM_HEIGHT here
   TXM_BAUD                              = $8006;
   TXM_MARK                              = $8007;
   TXM_SPACE                             = $8008;
   TXM_SWITCH                            = $8009;
   TXM_VIEW                              = $800A;
   TXM_LEVEL                             = $800B;
   TXM_FIGEVENT                          = $800C;
   TXM_RESO                              = $800D;
   TXM_LPF                               = $800E;
   TXM_THREAD                            = $800F;
   TXM_PROFILE                           = $8010;
   TXM_NOTCH                             = $8011;
   TXM_DEFSHIFT                          = $8012;
   TXM_RADIOFREQ                         = $8013;   // 1.62C and later; kHz
   TXM_SHOWSETUP                         = $8014;
   TXM_SHOWPROFILE                       = $8015;

   (* The seconds MMTTY waits for our reply to TXM_HANDLE before it quits itself
     ("5 to 10 seconds"); ours is the longer end. *)
   MMTTY_HANDSHAKE_TIMEOUT_MS = 10000;

   (* THE PORT NAME THAT MEANS "OPEN NO PORT".  THE ORIGINAL NEVER SAYS WHAT IT
     IS: its prose defines only the empty name (MMTTY uses the port the user
     configured) and its one code sample writes 'NONE' into both port fields,
     with the older, smaller layout.  TODO(verify) on the bench that MMTTY takes
     'NONE' as no port and raises no dialog. *)
   MMTTY_NO_PORT = 'NONE';

   MMTTY_SHARED_SIZE = 21716;
   MMTTY_FFT_COUNT   = 2048;
   MMTTY_XY_COUNT    = 512;
   MMTTY_PROFILE_NAME_LENGTH = 64;
   (* MMTTY's initial FFT sample rate; what a 0 or an absurd value is read as. *)
   MMTTY_DEFAULT_SAMPLE_RATE = 11025;

type
   TMmttyFFTArray = array[0..MMTTY_FFT_COUNT - 1] of LongInt;
   TMmttyXYArray = array[0..MMTTY_XY_COUNT - 1] of LongInt;

   (* THE SHARED MEMORY "MMTTY" -- COMARRAY in the original, field for field,
     #pragma pack(1).  Offsets, in the comments, are checked by a unit test. *)
   TMMTTYShared = packed record
      smpFreq:       LongInt;                                  // @0     FFT display sample rate (-> app)
      title:         array[0..127] of AnsiChar;                // @4     panel / task bar title (-> MMTTY)
      comName:       array[0..15] of AnsiChar;                 // @132   PTT / FSK port (-> MMTTY)
      smpFFT:        LongInt;                                  // @148   0 = 11025 Hz base, 1 = 8000 Hz
      flagFFT:       LongInt;                                  // @152   FFT update flag (both ways)
      arrayFFT:      TMmttyFFTArray; // @156
      flagXY:        LongInt;                                  // @8348  XY update flag (both ways)
      arrayX:        TMmttyXYArray; // @8352
      arrayY:        TMmttyXYArray; // @10400
      verMMTTY:      array[0..15] of AnsiChar;                 // @12448
      RadioName:     array[0..15] of AnsiChar;                 // @12464 radio command port (-> MMTTY)
      flagLostSound: LongInt;                                  // @12480
      flagOverflow:  LongInt;                                  // @12484
      errorClock:    LongInt;                                  // @12488 ppm
      smpDemFreq:    LongInt;                                  // @12492
      TxBufCount:    LongInt;                                  // @12496
      ProfileName:   array[0..MMTTY_PROFILE_SLOTS - 1,
                           0..MMTTY_PROFILE_NAME_LENGTH - 1] of AnsiChar; // @12500
      dummy:         array[0..2047] of LongInt;                // @13524 reserved
   end;
   PMMTTYShared = ^TMMTTYShared;

   (* WHAT THE PROGRAM MAY KNOW OF THE SHARED MEMORY: a private copy, taken
     under the flag protocol.  Nothing in it points into the mapping.  The
     arrays keep the LAST fresh copy; FFTFresh / XYFresh say whether the most
     recent read took new ones. *)
   TMmttySnapshot = class
   public
      FFT:           TMmttyFFTArray;
      X:             TMmttyXYArray;
      Y:             TMmttyXYArray;
      FFTFresh:      boolean;
      XYFresh:       boolean;
      Version:       AnsiString;
      LostSound:     boolean;
      Overflow:      boolean;
      ErrorClock:    LongInt;
      SampleRate:    integer;      // the FFT display rate, never below 1000
      DemodRate:     LongInt;      // smpDemFreq as MMTTY wrote it
      TxBufCount:    LongInt;
      ProfileNames:  array[0..MMTTY_PROFILE_SLOTS - 1] of AnsiString;
      constructor Create;
      procedure Clear;
      procedure Assign(aSource: TMmttySnapshot);
   end;

   TMmttyTxmKind = (
      mtkHandshake,   // TXM_THREAD, TXM_HANDLE, TXM_START: the link answers them
      mtkLevel,       // TXM_LEVEL: the tick on which the shared memory is read
      mtkOther        // everything else: the program's own business
      );

   TMmttyHandshakeState = (
      mhsIdle,        // nothing launched
      mhsLaunching,   // process started, window and mapping ready, 10 s running
      mhsConnected,   // TXM_HANDLE answered
      mhsFailed       // no TXM_HANDLE within MMTTY_HANDSHAKE_TIMEOUT_MS
      );

   TMmttyHandshakeAction = (
      mhaNone,          // nothing to do
      mhaReplyHandle,   // post RXM_HANDLE with OUR window to the peer
      mhaIgnored        // not ours (another program's MMTTY): no reply, no state change
      );

   (* THE HANDSHAKE AS A STATE MACHINE, DRIVEN BY RECORDED MESSAGES.  Time is
     passed in (milliseconds from any monotonic clock), never read here.
       TXM_THREAD   stores the thread id
       TXM_HANDLE   stores the MMTTY window and asks for a reply, EVERY time
       TXM_START    informational (first run)
       no TXM_HANDLE in 10 s: Failed -- reported by the owner, the process is
                    never killed here
     A TXM_HANDLE that comes from a process other than the one we launched
     (aSenderProcessId known, aExpectedProcessId known, and different) is not
     ours: MMTTY started by another program would otherwise be taken over by
     the first broadcast it sent.  A TXM_HANDLE after Failed is accepted (MMTTY
     may merely have been slow). *)
   TMmttyHandshake = class
   private
      FState:       TMmttyHandshakeState;
      FStartMs:     Int64;
      FExpectedPid: LongWord;
      FPeerWindow:  PtrUInt;
      FThreadId:    LongWord;
      FStartSeen:   boolean;
      FReplies:     integer;
      FIgnored:     integer;
   public
      constructor Create;
      (* Launching; the process id we started (0 if unknown). *)
      procedure Start(aNowMs: Int64; aExpectedProcessId: LongWord);
      (* Idle again; forgets the peer. *)
      procedure Stop;
      function Receive(aWParam: PtrUInt; aLParam32: LongWord;
                       aSenderProcessId: LongWord): TMmttyHandshakeAction;
      (* True exactly once, when this call moved Launching to Failed. *)
      function Tick(aNowMs: Int64): boolean;
      property State: TMmttyHandshakeState read FState;
      property PeerWindow: PtrUInt read FPeerWindow;
      property ThreadId: LongWord read FThreadId;
      property StartSeen: boolean read FStartSeen;
      property Replies: integer read FReplies;
      property Ignored: integer read FIgnored;
   end;

(* The lParam as MMTTY posted it: its low 32 bits. *)
function MmttyMaskLParam(aLParam: PtrInt): LongWord;
(* A window handle from such an lParam: sign-extended from 32 bits. *)
function MmttyHandleFromLParam(aLParam32: LongWord): PtrUInt;
(* The lParam that carries our window to MMTTY: the same 32 bits, signed. *)
function MmttyLParamFromHandle(aHandle: PtrUInt): PtrInt;
function MmttyLoWord(aLParam32: LongWord): word;
function MmttyHiWord(aLParam32: LongWord): word;
function MmttyMakeLParam(aLo, aHi: word): LongWord;

(* RXM_SETRESO / TXM_RESO: the original REVERSES the halves.  Kept apart and
  TODO(verify) against a real MMTTY (the reversal may be a documentation slip). *)
function MmttyPackSetReso(aIirBandwidth, aFirOrder: word): LongWord;
procedure MmttyUnpackTxmReso(aLParam32: LongWord; out aIirBandwidth, aFirOrder: word);
(* RXM_SETLPF / TXM_LPF, the same. *)
function MmttyPackSetLpf(aFirSmoothing, aIirCutoff: word): LongWord;
procedure MmttyUnpackTxmLpf(aLParam32: LongWord; out aFirSmoothing, aIirCutoff: word);
(* RXM_SETDEFFREQ: hi 16 = default shift, lo 16 = default mark. *)
function MmttyPackDefaultFrequency(aMarkHz, aShiftHz: word): LongWord;
(* RXM_PROFILE: lo 16 = slot, hi 16 = the action. *)
function MmttyPackProfile(aSlot: integer; aAction: word): LongWord;
(* RXM_WINPOS / RXM_WIDTH: lo 16 = X or width, hi 16 = Y or height. *)
function MmttyPackPair(aLow, aHigh: integer): LongWord;
(* RXM_SETBAUD: the baud rate times 100 (45.45 -> 4545), rounded. *)
function MmttyBaudToLParam(aBaud: double): integer;

(* Which kind of message TXM_x is, for the link's dispatch. *)
function MmttyClassifyTxm(aWParam: PtrUInt): TMmttyTxmKind;

(* A Pascal unsigned compare would turn a negative lParam into a huge one; the
  PTT event is 0 or 1 and nothing else. *)
function MmttyPttEventIsTransmit(aLParam32: LongWord): boolean;

(* ---- the shared memory ---- *)

(* The text of a NUL-terminated field, bounded by the field: the scan ends at
  the first NUL or at the end of aField, whichever comes first.  A control
  character is read as '?'; a byte of 128 and up is kept. *)
function MmttyReadAnsiZ(const aField: array of AnsiChar): AnsiString;
(* Write aText into a field: truncated to leave one NUL, the rest zeroed. *)
procedure MmttyWriteAnsiZ(var aField: array of AnsiChar; const aText: AnsiString);
(* The FFT display rate from smpFreq: a 0 or a value below 1000 or above
  192000 reads as MMTTY_DEFAULT_SAMPLE_RATE, so nothing divides by zero. *)
function MmttySampleRateOf(aSmpFreq: LongInt): integer;

(* Take a snapshot of aShared into aSnap, by the flag protocol: when flagFFT is
  set, copy arrayFFT and clear the flag; the same for flagXY with arrayX and
  arrayY.  The flags are read BEFORE the copy (MMTTY writes an array only
  while its flag is 0), the block is copied once and only the copy is parsed,
  and a flag is cleared only for an array that was taken.  aShared nil is
  refused (False).  aShared is the MAPPED pointer: this routine does not keep
  it and returns nothing that points into it. *)
function MmttyCaptureShared(aShared: PMMTTYShared; aSnap: TMmttySnapshot): boolean;

(* Fill the three fields TR4W owns: the title, the PTT port and the radio
  port.  aOwnsPttPort True leaves comName EMPTY (MMTTY opens the port the
  operator configured in MMTTY); False writes MMTTY_NO_PORT (TR4W keys PTT
  itself).  The radio port is always MMTTY_NO_PORT: TR4W holds the CAT port. *)
procedure MmttyFillPorts(aShared: PMMTTYShared; const aTitle: AnsiString;
                         aOwnsPttPort: boolean);
(* The two port names, for a test and for the log. *)
procedure MmttyPortNames(aOwnsPttPort: boolean; out aComName, aRadioName: AnsiString);

(* ---- the command line ---- *)

(* '-h' and the window's low 32 bits in hex, as MMTTY reads it. *)
function MmttyHandleArgument(aWindow: PtrUInt): string;
(* Is a -h argument already there?  (-h is case-sensitive: -H is not an option.) *)
function MmttyArgumentsHaveHandle(const aArgs: array of string): boolean;

implementation

uses
   SysUtils;

(* ---------------------------------------------------------------- 32 bits *)

function MmttyMaskLParam(aLParam: PtrInt): LongWord;
begin
   Result := LongWord(Int64(aLParam) and $FFFFFFFF);
end;

function MmttyHandleFromLParam(aLParam32: LongWord): PtrUInt;
begin
   (* LongInt() of the 32 bits, then the widening sign-extends. *)
   Result := PtrUInt(PtrInt(LongInt(aLParam32)));
end;

function MmttyLParamFromHandle(aHandle: PtrUInt): PtrInt;
begin
   Result := PtrInt(LongInt(LongWord(Int64(aHandle) and $FFFFFFFF)));
end;

function MmttyLoWord(aLParam32: LongWord): word;
begin
   Result := word(aLParam32 and $FFFF);
end;

function MmttyHiWord(aLParam32: LongWord): word;
begin
   Result := word((aLParam32 shr 16) and $FFFF);
end;

function MmttyMakeLParam(aLo, aHi: word): LongWord;
begin
   Result := (LongWord(aHi) shl 16) or LongWord(aLo);
end;

function MmttyPackSetReso(aIirBandwidth, aFirOrder: word): LongWord;
begin
   (* lower 16 = IIR BW, upper 16 = FIR order *)
   Result := MmttyMakeLParam(aIirBandwidth, aFirOrder);
end;

procedure MmttyUnpackTxmReso(aLParam32: LongWord; out aIirBandwidth, aFirOrder: word);
begin
   (* upper 16 = IIR BW, lower 16 = FIR order: the original's reversal *)
   aIirBandwidth := MmttyHiWord(aLParam32);
   aFirOrder := MmttyLoWord(aLParam32);
end;

function MmttyPackSetLpf(aFirSmoothing, aIirCutoff: word): LongWord;
begin
   (* lower 16 = FIR smoothing, upper 16 = IIR-LPF cut-off *)
   Result := MmttyMakeLParam(aFirSmoothing, aIirCutoff);
end;

procedure MmttyUnpackTxmLpf(aLParam32: LongWord; out aFirSmoothing, aIirCutoff: word);
begin
   (* upper 16 = FIR smoothing, lower 16 = IIR LPF: the original's reversal *)
   aFirSmoothing := MmttyHiWord(aLParam32);
   aIirCutoff := MmttyLoWord(aLParam32);
end;

function MmttyPackDefaultFrequency(aMarkHz, aShiftHz: word): LongWord;
begin
   Result := MmttyMakeLParam(aMarkHz, aShiftHz);
end;

function MmttyPackProfile(aSlot: integer; aAction: word): LongWord;
begin
   if aSlot < 0 then
      begin
      aSlot := 0;
      end;
   if aSlot >= MMTTY_PROFILE_SLOTS then
      begin
      aSlot := MMTTY_PROFILE_SLOTS - 1;
      end;
   Result := MmttyMakeLParam(word(aSlot), aAction);
end;

function MmttyPackPair(aLow, aHigh: integer): LongWord;
begin
   Result := MmttyMakeLParam(word(aLow and $FFFF), word(aHigh and $FFFF));
end;

function MmttyBaudToLParam(aBaud: double): integer;
begin
   Result := Round(aBaud * 100.0);
end;

function MmttyClassifyTxm(aWParam: PtrUInt): TMmttyTxmKind;
begin
   case aWParam of
      TXM_THREAD,
      TXM_HANDLE,
      TXM_START:
         begin
         Result := mtkHandshake;
         end;
      TXM_LEVEL:
         begin
         Result := mtkLevel;
         end;
      else
         begin
         Result := mtkOther;
         end;
   end;
end;

function MmttyPttEventIsTransmit(aLParam32: LongWord): boolean;
begin
   Result := aLParam32 = 1;
end;

(* ---------------------------------------------------------------- strings *)

function MmttyReadAnsiZ(const aField: array of AnsiChar): AnsiString;
var
   i: integer;
   n: integer;
begin
   n := 0;
   while (n <= High(aField)) and (aField[n] <> #0) do
      begin
      Inc(n);
      end;
   SetLength(Result, n);
   for i := 0 to n - 1 do
      begin
      if aField[i] < #32 then
         begin
         Result[i + 1] := '?';
         end
      else
         begin
         Result[i + 1] := aField[i];
         end;
      end;
end;

procedure MmttyWriteAnsiZ(var aField: array of AnsiChar; const aText: AnsiString);
var
   i: integer;
   n: integer;
begin
   for i := 0 to High(aField) do
      begin
      aField[i] := #0;
      end;
   n := Length(aText);
   if n > High(aField) then
      begin
      n := High(aField);   (* one byte is left for the NUL *)
      end;
   for i := 0 to n - 1 do
      begin
      aField[i] := aText[i + 1];
      end;
end;

function MmttySampleRateOf(aSmpFreq: LongInt): integer;
begin
   if (aSmpFreq < 1000) or (aSmpFreq > 192000) then
      begin
      Result := MMTTY_DEFAULT_SAMPLE_RATE;
      end
   else
      begin
      Result := aSmpFreq;
      end;
end;

(* ---------------------------------------------------------------- snapshot *)

constructor TMmttySnapshot.Create;
begin
   inherited Create;
   Clear;
end;

procedure TMmttySnapshot.Clear;
var
   i: integer;
begin
   FFT := Default(TMmttyFFTArray);
   X := Default(TMmttyXYArray);
   Y := Default(TMmttyXYArray);
   FFTFresh := False;
   XYFresh := False;
   Version := '';
   LostSound := False;
   Overflow := False;
   ErrorClock := 0;
   SampleRate := MMTTY_DEFAULT_SAMPLE_RATE;
   DemodRate := 0;
   TxBufCount := 0;
   for i := 0 to MMTTY_PROFILE_SLOTS - 1 do
      begin
      ProfileNames[i] := '';
      end;
end;

procedure TMmttySnapshot.Assign(aSource: TMmttySnapshot);
var
   i: integer;
begin
   FFT := aSource.FFT;
   X := aSource.X;
   Y := aSource.Y;
   FFTFresh := aSource.FFTFresh;
   XYFresh := aSource.XYFresh;
   Version := aSource.Version;
   LostSound := aSource.LostSound;
   Overflow := aSource.Overflow;
   ErrorClock := aSource.ErrorClock;
   SampleRate := aSource.SampleRate;
   DemodRate := aSource.DemodRate;
   TxBufCount := aSource.TxBufCount;
   for i := 0 to MMTTY_PROFILE_SLOTS - 1 do
      begin
      ProfileNames[i] := aSource.ProfileNames[i];
      end;
end;

function MmttyCaptureShared(aShared: PMMTTYShared; aSnap: TMmttySnapshot): boolean;
var
   fftWasSet: boolean;
   xyWasSet:  boolean;
   block:      PMMTTYShared;
   slot:      integer;
begin
   Result := False;
   if (aShared = nil) or (aSnap = nil) then
      begin
      Exit;
      end;

   (* THE FLAGS FIRST: MMTTY writes an array only while its flag is 0, so an
     array whose flag was already set before the copy starts is not being
     written during it, whatever order the copy runs in. *)
   fftWasSet := aShared^.flagFFT <> 0;
   xyWasSet := aShared^.flagXY <> 0;

   (* ONE COPY, then only the copy is read.  On the heap: 21 KB is not a stack
     frame this routine should take on every message. *)
   New(block);
   try
      block^ := aShared^;

      if fftWasSet then
         begin
         aSnap.FFT := block^.arrayFFT;
         end;
      aSnap.FFTFresh := fftWasSet;
      if xyWasSet then
         begin
         aSnap.X := block^.arrayX;
         aSnap.Y := block^.arrayY;
         end;
      aSnap.XYFresh := xyWasSet;

      aSnap.Version := MmttyReadAnsiZ(block^.verMMTTY);
      aSnap.LostSound := block^.flagLostSound <> 0;
      aSnap.Overflow := block^.flagOverflow <> 0;
      aSnap.ErrorClock := block^.errorClock;
      aSnap.SampleRate := MmttySampleRateOf(block^.smpFreq);
      aSnap.DemodRate := block^.smpDemFreq;
      aSnap.TxBufCount := block^.TxBufCount;
      for slot := 0 to MMTTY_PROFILE_SLOTS - 1 do
         begin
         aSnap.ProfileNames[slot] := MmttyReadAnsiZ(block^.ProfileName[slot]);
         end;
   finally
      Dispose(block);
   end;

   (* MMTTY may write the next array only after the flag is cleared, which is
     after our copy is complete. *)
   if fftWasSet then
      begin
      aShared^.flagFFT := 0;
      end;
   if xyWasSet then
      begin
      aShared^.flagXY := 0;
      end;
   Result := True;
end;

procedure MmttyPortNames(aOwnsPttPort: boolean; out aComName, aRadioName: AnsiString);
begin
   if aOwnsPttPort then
      begin
      aComName := '';
      end
   else
      begin
      aComName := MMTTY_NO_PORT;
      end;
   aRadioName := MMTTY_NO_PORT;
end;

procedure MmttyFillPorts(aShared: PMMTTYShared; const aTitle: AnsiString;
                         aOwnsPttPort: boolean);
var
   com:   AnsiString;
   radio: AnsiString;
begin
   if aShared = nil then
      begin
      Exit;
      end;
   MmttyPortNames(aOwnsPttPort, com, radio);
   MmttyWriteAnsiZ(aShared^.title, aTitle);
   MmttyWriteAnsiZ(aShared^.comName, com);
   MmttyWriteAnsiZ(aShared^.RadioName, radio);
end;

(* ---------------------------------------------------------------- handshake *)

constructor TMmttyHandshake.Create;
begin
   inherited Create;
   FState := mhsIdle;
end;

procedure TMmttyHandshake.Start(aNowMs: Int64; aExpectedProcessId: LongWord);
begin
   FState := mhsLaunching;
   FStartMs := aNowMs;
   FExpectedPid := aExpectedProcessId;
   FPeerWindow := 0;
   FThreadId := 0;
   FStartSeen := False;
   FReplies := 0;
   FIgnored := 0;
end;

procedure TMmttyHandshake.Stop;
begin
   FState := mhsIdle;
   FPeerWindow := 0;
   FThreadId := 0;
   FExpectedPid := 0;
   FStartSeen := False;
end;

function TMmttyHandshake.Receive(aWParam: PtrUInt; aLParam32: LongWord;
                                 aSenderProcessId: LongWord): TMmttyHandshakeAction;
begin
   Result := mhaNone;
   if FState = mhsIdle then
      begin
      (* We launched nothing, so this is somebody else's MMTTY. *)
      Result := mhaIgnored;
      Inc(FIgnored);
      Exit;
      end;
   case aWParam of
      TXM_THREAD:
         begin
         FThreadId := aLParam32;
         end;
      TXM_START:
         begin
         FStartSeen := True;
         end;
      TXM_HANDLE:
         begin
         if (FExpectedPid <> 0) and (aSenderProcessId <> 0) and
            (aSenderProcessId <> FExpectedPid) then
            begin
            Result := mhaIgnored;
            Inc(FIgnored);
            Exit;
            end;
         FPeerWindow := MmttyHandleFromLParam(aLParam32);
         FState := mhsConnected;
         Inc(FReplies);
         Result := mhaReplyHandle;
         end;
   end;
end;

function TMmttyHandshake.Tick(aNowMs: Int64): boolean;
begin
   Result := False;
   if (FState = mhsLaunching) and (aNowMs - FStartMs >= MMTTY_HANDSHAKE_TIMEOUT_MS) then
      begin
      FState := mhsFailed;
      Result := True;
      end;
end;

(* ------------------------------------------------------------ command line *)

function MmttyHandleArgument(aWindow: PtrUInt): string;
begin
   Result := '-h' + IntToHex(Int64(aWindow) and $FFFFFFFF, 1);
end;

function MmttyArgumentsHaveHandle(const aArgs: array of string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := Low(aArgs) to High(aArgs) do
      begin
      if Copy(aArgs[i], 1, 2) = '-h' then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

end.
