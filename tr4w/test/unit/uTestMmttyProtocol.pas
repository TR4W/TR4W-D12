unit uTestMmttyProtocol;
{$I ..\..\src\tr4w.inc}

(* THE MMTTY REMOTE-MODE INTERFACE (2026-12-17).

  What these pin, with no MMTTY, no window and no mapping:
  - the shared block's size and the offset of every field it is read by (a
    wrong offset reads another field's bytes and nothing complains);
  - the numbering of both message enums at the places the original is easy to
    mis-copy (the missing commas), and the lParam masking;
  - the handshake as a state machine over recorded messages: THREAD, HANDLE,
    START, a repeated HANDLE (answered every time), a HANDLE from another
    program's MMTTY (ignored), a message while idle, the 10 s timeout and a
    late HANDLE after it;
  - the snapshot copy under the flag protocol, on a plain heap block;
  - hostile contents: a string with no NUL, control characters, a smpFreq of
    0, a nil block;
  - the engine's side: the MmttyPostHook pattern for the extras, PTT ownership
    both ways, and the status sentence.

  What they cannot pin: that Windows delivers the broadcast to the window,
  that MMTTY takes 'NONE' as no port, and the shared memory's real traffic.
  Those are in docs/BENCH_QUEUE.md. *)

interface

uses
   uTR4WTestFramework;

type
   TMmttyProtocolTests = class(TTestCase)
   protected
      procedure Test_TheSharedBlockIsTheOriginalsSize;
      procedure Test_EveryFieldIsAtItsOffset;
      procedure Test_TheEnumsAreNumberedAsTheOriginalCounts;
      procedure Test_AnLParamIsMaskedTo32Bits;
      procedure Test_AHandleIsSignExtendedAndComesBackTheSame;
      procedure Test_TheHalvesOfResoAndLpfAreReversedAsDocumented;
      procedure Test_TheOtherPackers;
      procedure Test_AMessageIsClassified;
      procedure Test_HandshakeInTheUsualOrder;
      procedure Test_TheHandleIsAnsweredEveryTime;
      procedure Test_AHandleFromAnotherProgramIsNotAnswered;
      procedure Test_NothingIsDoneWhileIdle;
      procedure Test_NoHandleInTenSecondsFails;
      procedure Test_ALateHandleAfterTheFailureIsAccepted;
      procedure Test_AFreshBlockTakesBothArraysAndClearsBothFlags;
      procedure Test_AnArrayWithoutItsFlagIsNotTaken;
      procedure Test_ASnapshotKeepsTheLastFreshArrays;
      procedure Test_TheStatusFactsAreCopied;
      procedure Test_ANilBlockIsRefused;
      procedure Test_ASampleRateOfZeroIsNeverUsed;
      procedure Test_AStringWithNoNulStopsAtTheField;
      procedure Test_AControlCharacterIsNotKept;
      procedure Test_AShortFieldIsRead;
      procedure Test_WritingATextTruncatesAndTerminates;
      procedure Test_ThePortNamesFollowTheOwnership;
      procedure Test_TheHandleArgument;
      procedure Test_TheEngineAnswersTheCapabilities;
      procedure Test_TheEngineExtrasPostWhatTheOriginalSays;
      procedure Test_TheEngineExtrasRefuseABadValue;
      procedure Test_TheExtrasPostNothingWithoutALink;
      procedure Test_WhenMmttyOwnsThePortTR4WKeysNothing;
      procedure Test_WhenTR4WOwnsThePortMmttysEventsKeyTheRadio;
      procedure Test_TheStatusSentence;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   uMmttyProtocol,
   uMmttyEngine,
   uMmttyLink,
   uMMTTY,         (* MMTTY.mmttyEngine *)
   uDigitalEngine,  (* the capabilities *)
   LogRadio,        (* ActiveRadioPtr *)
   VC,              (* PTT_OFF *)
   uSettingsModel;  (* Settings.Digital *)

(* The offset of a field inside the block: the address difference. *)
function OffsetOf(aBlock: PMMTTYShared; aField: pointer): integer;
begin
   Result := integer(PtrUInt(aField) - PtrUInt(aBlock));
end;

procedure TMmttyProtocolTests.Test_TheSharedBlockIsTheOriginalsSize;
begin
   BeginTest('the shared block is 21716 bytes, the original''s COMARRAY');
   CheckEquals(21716, SizeOf(TMMTTYShared), 'SizeOf');
   CheckEquals(MMTTY_SHARED_SIZE, SizeOf(TMMTTYShared), 'the constant agrees');
end;

procedure TMmttyProtocolTests.Test_EveryFieldIsAtItsOffset;
var
   p: PMMTTYShared;
begin
   BeginTest('every shared field is at the original''s offset');
   New(p);
   try
      CheckEquals(0,     OffsetOf(p, @p^.smpFreq),       'smpFreq');
      CheckEquals(4,     OffsetOf(p, @p^.title),         'title');
      CheckEquals(132,   OffsetOf(p, @p^.comName),       'comName');
      CheckEquals(148,   OffsetOf(p, @p^.smpFFT),        'smpFFT');
      CheckEquals(152,   OffsetOf(p, @p^.flagFFT),       'flagFFT');
      CheckEquals(156,   OffsetOf(p, @p^.arrayFFT),      'arrayFFT');
      CheckEquals(8348,  OffsetOf(p, @p^.flagXY),        'flagXY');
      CheckEquals(8352,  OffsetOf(p, @p^.arrayX),        'arrayX');
      CheckEquals(10400, OffsetOf(p, @p^.arrayY),        'arrayY');
      CheckEquals(12448, OffsetOf(p, @p^.verMMTTY),      'verMMTTY');
      CheckEquals(12464, OffsetOf(p, @p^.RadioName),     'RadioName');
      CheckEquals(12480, OffsetOf(p, @p^.flagLostSound), 'flagLostSound');
      CheckEquals(12484, OffsetOf(p, @p^.flagOverflow),  'flagOverflow');
      CheckEquals(12488, OffsetOf(p, @p^.errorClock),    'errorClock');
      CheckEquals(12492, OffsetOf(p, @p^.smpDemFreq),    'smpDemFreq');
      CheckEquals(12496, OffsetOf(p, @p^.TxBufCount),    'TxBufCount');
      CheckEquals(12500, OffsetOf(p, @p^.ProfileName),   'ProfileName');
      CheckEquals(13524, OffsetOf(p, @p^.dummy),         'dummy');
   finally
      Dispose(p);
   end;
end;

procedure TMmttyProtocolTests.Test_TheEnumsAreNumberedAsTheOriginalCounts;
begin
   BeginTest('both enums are numbered as the original counts them');
   CheckEquals(0,  RXM_HANDLE,      'RXM_HANDLE');
   CheckEquals(2,  RXM_EXIT,        'RXM_EXIT');
   CheckEquals(3,  RXM_PTT,         'RXM_PTT');
   CheckEquals(4,  RXM_CHAR,        'RXM_CHAR');
   CheckEquals(13, RXM_SHOWSETUP,   'RXM_SHOWSETUP');
   CheckEquals(19, RXM_SETLPF,      'RXM_SETLPF');
   (* the original's list has no comma after SETLPF *)
   CheckEquals(20, RXM_SETTXDELAY,  'RXM_SETTXDELAY');
   CheckEquals(21, RXM_UPDATECOM,   'RXM_UPDATECOM');
   CheckEquals(24, RXM_PROFILE,     'RXM_PROFILE');
   CheckEquals(25, RXM_TIMER,       'RXM_TIMER');
   CheckEquals(28, RXM_SETLENGTH,   'RXM_SETLENGTH');
   CheckEquals($8000, TXM_HANDLE,   'TXM_HANDLE');
   CheckEquals($8002, TXM_START,    'TXM_START');
   CheckEquals($8003, TXM_CHAR,     'TXM_CHAR');
   CheckEquals($8004, TXM_PTTEVENT, 'TXM_PTTEVENT');
   CheckEquals($8005, TXM_WIDTH,    'TXM_WIDTH (the old unit called it TXM_HEIGHT)');
   CheckEquals($800B, TXM_LEVEL,    'TXM_LEVEL');
   CheckEquals($800F, TXM_THREAD,   'TXM_THREAD');
   (* the original's list has no comma after THREAD *)
   CheckEquals($8010, TXM_PROFILE,  'TXM_PROFILE');
   CheckEquals($8013, TXM_RADIOFREQ, 'TXM_RADIOFREQ');
   CheckEquals($8015, TXM_SHOWPROFILE, 'TXM_SHOWPROFILE');
end;

procedure TMmttyProtocolTests.Test_AnLParamIsMaskedTo32Bits;
begin
   BeginTest('an lParam is masked to its low 32 bits');
   CheckEquals(IntToStr($12345678), IntToStr(MmttyMaskLParam(PtrInt($12345678))), 'a small one');
   CheckEquals(IntToStr($FFFFFFFF), IntToStr(MmttyMaskLParam(-1)), 'minus one is the 32 bits');
   {$IFDEF CPU64}
   CheckEquals(IntToStr($89ABCDEF),
               IntToStr(MmttyMaskLParam(PtrInt($0123456789ABCDEF))),
               'the upper half of a 64-bit lParam is dropped');
   {$ENDIF}
end;

procedure TMmttyProtocolTests.Test_AHandleIsSignExtendedAndComesBackTheSame;
var
   lp: PtrInt;
   bits: LongWord;
begin
   BeginTest('a window handle crosses as 32 bits, sign-extended, and returns the same');
   CheckEquals(IntToStr($00010234), IntToStr(MmttyHandleFromLParam($00010234)), 'positive');
   lp := MmttyLParamFromHandle(PtrUInt($00010234));
   CheckEquals(IntToStr($00010234), IntToStr(MmttyMaskLParam(lp)), 'round trip');
   (* a handle with bit 31 set must come back as the same 32 bits, not as 2^32 + x *)
   lp := MmttyLParamFromHandle(PtrUInt($80010234));
   CheckEquals(IntToStr($80010234), IntToStr(MmttyMaskLParam(lp)), 'round trip, bit 31');
   bits := $80010234;
   CheckEquals(IntToStr(PtrInt(LongInt(bits))),
               IntToStr(PtrInt(MmttyHandleFromLParam(bits))), 'sign extension');
end;

procedure TMmttyProtocolTests.Test_TheHalvesOfResoAndLpfAreReversedAsDocumented;
var
   a, b: word;
begin
   BeginTest('RESO and LPF halves are reversed between the two directions');
   CheckEquals(IntToStr($00640050), IntToStr(MmttyPackSetReso(80, 100)),
               'RXM_SETRESO: lo = IIR bandwidth, hi = FIR order');
   MmttyUnpackTxmReso($00640050, a, b);
   CheckEquals(100, a, 'TXM_RESO: hi = IIR bandwidth');
   CheckEquals(80,  b, 'TXM_RESO: lo = FIR order');
   CheckEquals(IntToStr($07D00014), IntToStr(MmttyPackSetLpf(20, 2000)),
               'RXM_SETLPF: lo = FIR smoothing, hi = IIR cut-off');
   MmttyUnpackTxmLpf($07D00014, a, b);
   CheckEquals(2000, a, 'TXM_LPF: hi = FIR smoothing');
   CheckEquals(20,   b, 'TXM_LPF: lo = IIR cut-off');
end;

procedure TMmttyProtocolTests.Test_TheOtherPackers;
begin
   BeginTest('the profile, pair, default-frequency and baud packers');
   CheckEquals(IntToStr($00000003), IntToStr(MmttyPackProfile(3, MMTTY_PROFILE_RETRIEVE)), 'retrieve 3');
   CheckEquals(IntToStr($00010005), IntToStr(MmttyPackProfile(5, MMTTY_PROFILE_STORE)), 'store 5');
   CheckEquals(IntToStr($00C8000A), IntToStr(MmttyPackPair(10, 200)), 'lo then hi');
   CheckEquals(IntToStr((170 shl 16) or 2125), IntToStr(MmttyPackDefaultFrequency(2125, 170)),
               'default frequency: hi = shift, lo = mark');
   CheckEquals(4545, MmttyBaudToLParam(45.45), 'baud times 100');
   CheckEquals(7500, MmttyBaudToLParam(75), '75 baud');
end;

procedure TMmttyProtocolTests.Test_AMessageIsClassified;
begin
   BeginTest('a TXM message is classified for the link''s dispatch');
   CheckTrue(MmttyClassifyTxm(TXM_THREAD) = mtkHandshake, 'THREAD');
   CheckTrue(MmttyClassifyTxm(TXM_HANDLE) = mtkHandshake, 'HANDLE');
   CheckTrue(MmttyClassifyTxm(TXM_START) = mtkHandshake, 'START');
   CheckTrue(MmttyClassifyTxm(TXM_LEVEL) = mtkLevel, 'LEVEL');
   CheckTrue(MmttyClassifyTxm(TXM_CHAR) = mtkOther, 'CHAR');
   CheckTrue(MmttyClassifyTxm(RXM_EXIT) = mtkOther, 'an RXM value is nobody''s TXM');
   CheckTrue(MmttyPttEventIsTransmit(1), 'PTT event 1 is transmit');
   CheckFalse(MmttyPttEventIsTransmit(0), 'PTT event 0 is receive');
   CheckFalse(MmttyPttEventIsTransmit($FFFFFFFF), 'a negative lParam is not transmit');
end;

procedure TMmttyProtocolTests.Test_HandshakeInTheUsualOrder;
var
   h: TMmttyHandshake;
begin
   BeginTest('handshake: THREAD, HANDLE (answered), START');
   h := TMmttyHandshake.Create;
   try
      CheckTrue(h.State = mhsIdle, 'idle at first');
      h.Start(1000, 4321);
      CheckTrue(h.State = mhsLaunching, 'launching');
      CheckTrue(h.Receive(TXM_THREAD, $0A0B, 4321) = mhaNone, 'THREAD needs no answer');
      CheckEquals(IntToStr($0A0B), IntToStr(h.ThreadId), 'the thread id is kept');
      CheckTrue(h.Receive(TXM_HANDLE, $00020406, 4321) = mhaReplyHandle, 'HANDLE is answered');
      CheckTrue(h.State = mhsConnected, 'connected');
      CheckEquals(IntToStr($00020406), IntToStr(h.PeerWindow), 'the window is kept');
      CheckTrue(h.Receive(TXM_START, 0, 4321) = mhaNone, 'START is informational');
      CheckTrue(h.StartSeen, 'START was seen');
      CheckTrue(h.State = mhsConnected, 'still connected');
   finally
      h.Free;
   end;
end;

procedure TMmttyProtocolTests.Test_TheHandleIsAnsweredEveryTime;
var
   h: TMmttyHandshake;
begin
   BeginTest('a repeated TXM_HANDLE is answered each time');
   h := TMmttyHandshake.Create;
   try
      h.Start(0, 77);
      CheckTrue(h.Receive(TXM_HANDLE, $1000, 77) = mhaReplyHandle, 'first');
      CheckTrue(h.Receive(TXM_HANDLE, $1000, 77) = mhaReplyHandle, 'second');
      CheckTrue(h.Receive(TXM_HANDLE, $1002, 77) = mhaReplyHandle, 'third, a new window');
      CheckEquals(3, h.Replies, 'three replies owed');
      CheckEquals(IntToStr($1002), IntToStr(h.PeerWindow), 'the newest window');
   finally
      h.Free;
   end;
end;

procedure TMmttyProtocolTests.Test_AHandleFromAnotherProgramIsNotAnswered;
var
   h: TMmttyHandshake;
begin
   BeginTest('a TXM_HANDLE from a process TR4W did not start is not answered');
   h := TMmttyHandshake.Create;
   try
      h.Start(0, 77);
      CheckTrue(h.Receive(TXM_HANDLE, $2000, 99) = mhaIgnored, 'another process');
      CheckTrue(h.State = mhsLaunching, 'the state did not move');
      CheckEquals(0, integer(h.PeerWindow), 'no window was taken');
      CheckEquals(1, h.Ignored, 'counted');
   finally
      h.Free;
   end;
end;

procedure TMmttyProtocolTests.Test_NothingIsDoneWhileIdle;
var
   h: TMmttyHandshake;
begin
   BeginTest('a message while idle changes nothing and is not answered');
   h := TMmttyHandshake.Create;
   try
      CheckTrue(h.Receive(TXM_HANDLE, $3000, 5) <> mhaReplyHandle, 'no reply when nothing was launched');
      CheckTrue(h.State = mhsIdle, 'still idle');
      CheckFalse(h.Tick(999999999), 'idle never times out');
   finally
      h.Free;
   end;
end;

procedure TMmttyProtocolTests.Test_NoHandleInTenSecondsFails;
var
   h: TMmttyHandshake;
begin
   BeginTest('no TXM_HANDLE in 10 seconds is a failure, reported once');
   h := TMmttyHandshake.Create;
   try
      h.Start(5000, 1);
      CheckFalse(h.Tick(5000 + MMTTY_HANDSHAKE_TIMEOUT_MS - 1), 'not yet');
      CheckTrue(h.State = mhsLaunching, 'still launching');
      CheckTrue(h.Tick(5000 + MMTTY_HANDSHAKE_TIMEOUT_MS), 'now');
      CheckTrue(h.State = mhsFailed, 'failed');
      CheckFalse(h.Tick(5000 + MMTTY_HANDSHAKE_TIMEOUT_MS + 1000), 'said once');
   finally
      h.Free;
   end;
end;

procedure TMmttyProtocolTests.Test_ALateHandleAfterTheFailureIsAccepted;
var
   h: TMmttyHandshake;
begin
   BeginTest('a TXM_HANDLE after the timeout is still answered');
   h := TMmttyHandshake.Create;
   try
      h.Start(0, 1);
      h.Tick(MMTTY_HANDSHAKE_TIMEOUT_MS + 1);
      CheckTrue(h.State = mhsFailed, 'failed');
      CheckTrue(h.Receive(TXM_HANDLE, $4000, 1) = mhaReplyHandle, 'answered');
      CheckTrue(h.State = mhsConnected, 'connected after all');
   finally
      h.Free;
   end;
end;

(* A block on the heap, zeroed, with a sample rate. *)
function NewBlock: PMMTTYShared;
begin
   New(Result);
   Result^ := Default(TMMTTYShared);
   Result^.smpFreq := 11025;
end;

procedure TMmttyProtocolTests.Test_AFreshBlockTakesBothArraysAndClearsBothFlags;
var
   p: PMMTTYShared;
   s: TMmttySnapshot;
begin
   BeginTest('both flags set: both arrays are copied and both flags cleared');
   p := NewBlock;
   s := TMmttySnapshot.Create;
   try
      p^.flagFFT := 1;
      p^.flagXY := 1;
      p^.arrayFFT[0] := 11;
      p^.arrayFFT[2047] := 22;
      p^.arrayX[0] := 33;
      p^.arrayY[511] := 44;
      CheckTrue(MmttyCaptureShared(p, s), 'captured');
      CheckEquals(11, s.FFT[0], 'FFT first');
      CheckEquals(22, s.FFT[2047], 'FFT last');
      CheckEquals(33, s.X[0], 'X');
      CheckEquals(44, s.Y[511], 'Y');
      CheckTrue(s.FFTFresh, 'FFT fresh');
      CheckTrue(s.XYFresh, 'XY fresh');
      CheckEquals(0, p^.flagFFT, 'FFT flag cleared');
      CheckEquals(0, p^.flagXY, 'XY flag cleared');
   finally
      s.Free;
      Dispose(p);
   end;
end;

procedure TMmttyProtocolTests.Test_AnArrayWithoutItsFlagIsNotTaken;
var
   p: PMMTTYShared;
   s: TMmttySnapshot;
begin
   BeginTest('an array whose flag is clear is not taken and its flag is not touched');
   p := NewBlock;
   s := TMmttySnapshot.Create;
   try
      p^.flagFFT := 0;
      p^.flagXY := 1;
      p^.arrayFFT[0] := 99;
      p^.arrayX[0] := 5;
      CheckTrue(MmttyCaptureShared(p, s), 'captured');
      CheckEquals(0, s.FFT[0], 'FFT not copied');
      CheckFalse(s.FFTFresh, 'FFT not fresh');
      CheckEquals(5, s.X[0], 'X copied');
      CheckTrue(s.XYFresh, 'XY fresh');
      CheckEquals(0, p^.flagFFT, 'FFT flag stays clear');
      CheckEquals(0, p^.flagXY, 'XY flag cleared');
   finally
      s.Free;
      Dispose(p);
   end;
end;

procedure TMmttyProtocolTests.Test_ASnapshotKeepsTheLastFreshArrays;
var
   p: PMMTTYShared;
   s: TMmttySnapshot;
begin
   BeginTest('a read with nothing new keeps the last fresh arrays, marked stale');
   p := NewBlock;
   s := TMmttySnapshot.Create;
   try
      p^.flagFFT := 1;
      p^.arrayFFT[7] := 70;
      MmttyCaptureShared(p, s);
      MmttyCaptureShared(p, s);
      CheckEquals(70, s.FFT[7], 'still there');
      CheckFalse(s.FFTFresh, 'but not fresh');
   finally
      s.Free;
      Dispose(p);
   end;
end;

procedure TMmttyProtocolTests.Test_TheStatusFactsAreCopied;
var
   p: PMMTTYShared;
   s: TMmttySnapshot;
begin
   BeginTest('version, lost sound, overflow, clock, rates, TX buffer and profile names are copied');
   p := NewBlock;
   s := TMmttySnapshot.Create;
   try
      MmttyWriteAnsiZ(p^.verMMTTY, '1.66G');
      p^.flagLostSound := 1;
      p^.flagOverflow := 1;
      p^.errorClock := -12;
      p^.smpDemFreq := 11028;
      p^.TxBufCount := 42;
      MmttyWriteAnsiZ(p^.ProfileName[0], 'RTTY 45');
      MmttyWriteAnsiZ(p^.ProfileName[15], 'Last');
      CheckTrue(MmttyCaptureShared(p, s), 'captured');
      CheckEquals('1.66G', string(s.Version), 'version');
      CheckTrue(s.LostSound, 'lost sound');
      CheckTrue(s.Overflow, 'overflow');
      CheckEquals(-12, s.ErrorClock, 'clock error');
      CheckEquals(11028, s.DemodRate, 'demodulator rate');
      CheckEquals(42, s.TxBufCount, 'TX buffer');
      CheckEquals('RTTY 45', string(s.ProfileNames[0]), 'profile 0');
      CheckEquals('Last', string(s.ProfileNames[15]), 'profile 15');
      CheckEquals('', string(s.ProfileNames[1]), 'an empty slot');
   finally
      s.Free;
      Dispose(p);
   end;
end;

procedure TMmttyProtocolTests.Test_ANilBlockIsRefused;
var
   s: TMmttySnapshot;
begin
   BeginTest('no mapping: the capture is refused, not dereferenced');
   s := TMmttySnapshot.Create;
   try
      CheckFalse(MmttyCaptureShared(nil, s), 'nil');
   finally
      s.Free;
   end;
end;

procedure TMmttyProtocolTests.Test_ASampleRateOfZeroIsNeverUsed;
var
   p: PMMTTYShared;
   s: TMmttySnapshot;
begin
   BeginTest('a sample rate of 0 (or an absurd one) reads as 11025, so nothing divides by zero');
   CheckEquals(MMTTY_DEFAULT_SAMPLE_RATE, MmttySampleRateOf(0), 'zero');
   CheckEquals(MMTTY_DEFAULT_SAMPLE_RATE, MmttySampleRateOf(-5), 'negative');
   CheckEquals(MMTTY_DEFAULT_SAMPLE_RATE, MmttySampleRateOf(999), 'too low');
   CheckEquals(MMTTY_DEFAULT_SAMPLE_RATE, MmttySampleRateOf(2000000000), 'too high');
   CheckEquals(8000, MmttySampleRateOf(8000), 'a real one');
   p := NewBlock;
   s := TMmttySnapshot.Create;
   try
      p^.smpFreq := 0;
      MmttyCaptureShared(p, s);
      CheckEquals(MMTTY_DEFAULT_SAMPLE_RATE, s.SampleRate, 'the snapshot never holds 0');
   finally
      s.Free;
      Dispose(p);
   end;
end;

procedure TMmttyProtocolTests.Test_AStringWithNoNulStopsAtTheField;
var
   f: array[0..15] of AnsiChar;
   i: integer;
begin
   BeginTest('a field with no NUL is read to its end and no further');
   for i := 0 to 15 do
      begin
      f[i] := 'A';
      end;
   CheckEquals(16, Length(MmttyReadAnsiZ(f)), 'sixteen characters, not more');
end;

procedure TMmttyProtocolTests.Test_AControlCharacterIsNotKept;
var
   f: array[0..7] of AnsiChar;
   i: integer;
begin
   BeginTest('a control character in a field is read as ?');
   for i := 0 to 7 do
      begin
      f[i] := #0;
      end;
   f[0] := 'V';
   f[1] := #7;
   f[2] := #13;
   f[3] := 'x';
   CheckEquals('V??x', string(MmttyReadAnsiZ(f)), 'controls replaced');
end;

procedure TMmttyProtocolTests.Test_AShortFieldIsRead;
var
   f: array[0..1] of AnsiChar;
   none: array[0..0] of AnsiChar;
begin
   BeginTest('a very short field is read without running past it');
   f[0] := 'O';
   f[1] := 'K';
   CheckEquals('OK', string(MmttyReadAnsiZ(f)), 'two bytes, no NUL');
   none[0] := #0;
   CheckEquals('', string(MmttyReadAnsiZ(none)), 'one NUL');
end;

procedure TMmttyProtocolTests.Test_WritingATextTruncatesAndTerminates;
var
   f: array[0..7] of AnsiChar;
   i: integer;
begin
   BeginTest('a text written to a field is truncated, NUL-terminated and the rest zeroed');
   for i := 0 to 7 do
      begin
      f[i] := 'Z';
      end;
   MmttyWriteAnsiZ(f, 'ABCDEFGHIJKL');
   CheckEquals('ABCDEFG', string(MmttyReadAnsiZ(f)), 'truncated to leave one NUL');
   CheckEquals(0, Ord(f[7]), 'the last byte is NUL');
   MmttyWriteAnsiZ(f, 'AB');
   CheckEquals(0, Ord(f[5]), 'the tail is zeroed');
end;

procedure TMmttyProtocolTests.Test_ThePortNamesFollowTheOwnership;
var
   com, radio: AnsiString;
   p: PMMTTYShared;
begin
   BeginTest('the PTT port name: empty when MMTTY owns it, NONE when TR4W keys PTT');
   MmttyPortNames(True, com, radio);
   CheckEquals('', string(com), 'MMTTY owns PTT: its own port');
   CheckEquals(MMTTY_NO_PORT, string(radio), 'the radio port is never MMTTY''s');
   MmttyPortNames(False, com, radio);
   CheckEquals(MMTTY_NO_PORT, string(com), 'TR4W keys PTT: MMTTY opens none');
   CheckEquals(MMTTY_NO_PORT, string(radio), 'radio');
   p := NewBlock;
   try
      MmttyFillPorts(p, 'TR4W', False);
      CheckEquals('TR4W', string(MmttyReadAnsiZ(p^.title)), 'title');
      CheckEquals(MMTTY_NO_PORT, string(MmttyReadAnsiZ(p^.comName)), 'comName in the block');
      MmttyFillPorts(p, 'TR4W', True);
      CheckEquals('', string(MmttyReadAnsiZ(p^.comName)), 'comName cleared when MMTTY owns PTT');
   finally
      Dispose(p);
   end;
end;

procedure TMmttyProtocolTests.Test_TheHandleArgument;
begin
   BeginTest('-h<hex window> is the low 32 bits in hex, and an existing -h is found');
   CheckEquals('-h1A2B', MmttyHandleArgument($1A2B), 'plain');
   CheckEquals('-h80010234', MmttyHandleArgument(PtrUInt($80010234)), 'bit 31');
   CheckTrue(MmttyArgumentsHaveHandle(['-t', '-h1234']), 'present');
   CheckFalse(MmttyArgumentsHaveHandle(['-t', '-s', '-u', '-r']), 'absent');
   CheckFalse(MmttyArgumentsHaveHandle(['-H1234']), '-H is not the option');
end;

(* ---------------------------------------------------------------- the engine *)

var
   PostLog: string = '';
   PttLog: string = '';

procedure RecordPost(Command: integer; lParam: integer);
begin
   PostLog := PostLog + Format('%d:%d;', [Command, lParam]);
end;

procedure RecordPTTOn;
begin
   PttLog := PttLog + 'on;';
end;

procedure RecordPTTOff;
begin
   PttLog := PttLog + 'off;';
end;

(* Runs aBody with the post hook recording and MMTTY "linked" (or not). *)
type
   TEngineBody = procedure(aEngine: TMmttyEngine);

procedure WithRecordedEngine(aLinked: boolean; aBody: TEngineBody);
var
   engine: TMmttyEngine;
   savedPost: TMmttyPostProc;
   savedOn: TMmttyPTTOnProc;
   savedOff: TMmttyPTTOffProc;
   savedLink: THandle;
begin
   engine := TMmttyEngine.Create;
   savedPost := MmttyPostHook;
   savedOn := MmttyPTTOnHook;
   savedOff := MmttyPTTOffHook;
   savedLink := MMTTY.mmttyEngine;
   try
      MmttyPostHook := RecordPost;
      MmttyPTTOnHook := RecordPTTOn;
      MmttyPTTOffHook := RecordPTTOff;
      if aLinked then
         begin
         MMTTY.mmttyEngine := 1;
         end
      else
         begin
         MMTTY.mmttyEngine := 0;
         end;
      PostLog := '';
      PttLog := '';
      aBody(engine);
   finally
      MMTTY.mmttyEngine := savedLink;
      MmttyPTTOffHook := savedOff;
      MmttyPTTOnHook := savedOn;
      MmttyPostHook := savedPost;
      engine.Free;
   end;
end;

(* The bodies run outside the test class (a protected Check is not reachable
  from a plain procedure), so they record what failed here and the test method
  checks it is empty. *)
var
   GExpectFailures: string = '';

procedure ExpectReset;
begin
   GExpectFailures := '';
end;

procedure ExpectTrue(aCondition: boolean; const aMessage: string);
begin
   if not aCondition then
      begin
      GExpectFailures := GExpectFailures + aMessage + '; ';
      end;
end;

procedure ExpectFalse(aCondition: boolean; const aMessage: string);
begin
   ExpectTrue(not aCondition, aMessage);
end;

procedure ExpectEquals(const aExpected, aActual, aMessage: string);
begin
   if aExpected <> aActual then
      begin
      GExpectFailures := GExpectFailures + aMessage + ' (expected "' + aExpected
                         + '", got "' + aActual + '"); ';
      end;
end;

procedure BodyCapabilities(aEngine: TMmttyEngine);
begin
   ExpectTrue(aEngine.HasCapability(decMarkShiftBaud), 'mark / shift / baud');
   ExpectTrue(aEngine.HasCapability(decSetup), 'setup');
   ExpectTrue(aEngine.HasCapability(decProfiles), 'profiles');
   ExpectTrue(aEngine.HasCapability(decPanel), 'panel');
   ExpectTrue(aEngine.HasCapability(decSuspend), 'suspend');
   ExpectTrue(aEngine.HasCapability(decTxDelay), 'TX delay');
   ExpectTrue(aEngine.HasCapability(decPttTimer), 'PTT timer');
   ExpectTrue(aEngine.HasCapability(decLinkStatus), 'link status');
end;

procedure TMmttyProtocolTests.Test_TheEngineAnswersTheCapabilities;
var
   plain: TDigitalEngine;
begin
   BeginTest('MMTTY declares every extra; a plain engine declares none');
   ExpectReset;
   WithRecordedEngine(True, BodyCapabilities);
   CheckEquals('', GExpectFailures, 'expectations');
   plain := TDigitalEngine.Create;
   try
      CheckTrue(plain.Capabilities = [], 'the base engine has none');
      CheckFalse(plain.ShowSetup, 'and refuses the request');
      CheckEquals('', plain.LinkStatusText, 'and has no status');
   finally
      plain.Free;
   end;
end;

procedure BodyExtras(aEngine: TMmttyEngine);
begin
   ExpectTrue(aEngine.SetMarkShiftBaud(2125, 170, 45.45), 'mark / shift / baud');
   ExpectEquals(Format('%d:2125;%d:2295;%d:4545;', [RXM_SETMARK, RXM_SETSPACE, RXM_SETBAUD]),
                        PostLog, 'mark, mark+shift, baud x100');
   PostLog := '';
   ExpectTrue(aEngine.ShowSetup, 'setup');
   ExpectEquals(Format('%d:0;', [RXM_SHOWSETUP]), PostLog, 'RXM_SHOWSETUP, not modal');
   PostLog := '';
   ExpectTrue(aEngine.LoadProfile(3), 'profile');
   ExpectEquals(Format('%d:3;', [RXM_PROFILE]), PostLog, 'RXM_PROFILE slot 3, retrieve');
   PostLog := '';
   ExpectTrue(aEngine.SetPanelBounds(10, 20, 600, 400), 'panel');
   ExpectEquals(Format('%d:%d;%d:%d;', [RXM_WINPOS, (20 shl 16) or 10,
                                                RXM_WIDTH, (400 shl 16) or 600]),
                        PostLog, 'WINPOS then WIDTH');
   PostLog := '';
   ExpectTrue(aEngine.SetPanelVisible(True), 'show');
   ExpectEquals(Format('%d:1;', [RXM_SHOW]), PostLog, 'RXM_SHOW 1');
   PostLog := '';
   ExpectTrue(aEngine.SetTxDelayMs(250), 'tx delay');
   ExpectEquals(Format('%d:250;', [RXM_SETTXDELAY]), PostLog, 'RXM_SETTXDELAY');
   PostLog := '';
   ExpectTrue(aEngine.SetSuspended(True), 'suspend');
   ExpectEquals(Format('%d:1;', [RXM_SUSPEND]), PostLog, 'RXM_SUSPEND 1');
   PostLog := '';
   ExpectTrue(aEngine.SetPttTimerSeconds(30), 'ptt timer');
   ExpectEquals(Format('%d:30;', [RXM_TIMER]), PostLog, 'RXM_TIMER');
end;

procedure TMmttyProtocolTests.Test_TheEngineExtrasPostWhatTheOriginalSays;
begin
   BeginTest('each engine extra posts the message the original defines');
   ExpectReset;
   WithRecordedEngine(True, BodyExtras);
   CheckEquals('', GExpectFailures, 'expectations');
end;

procedure BodyBadValues(aEngine: TMmttyEngine);
begin
   ExpectFalse(aEngine.SetMarkShiftBaud(0, 170, 45.45), 'mark 0');
   ExpectFalse(aEngine.SetMarkShiftBaud(2125, 0, 45.45), 'shift 0');
   ExpectFalse(aEngine.SetMarkShiftBaud(2125, 170, 0), 'baud 0');
   ExpectFalse(aEngine.LoadProfile(-1), 'slot -1');
   ExpectFalse(aEngine.LoadProfile(16), 'slot 16');
   ExpectFalse(aEngine.SetTxDelayMs(-1), 'delay -1');
   ExpectFalse(aEngine.SetTxDelayMs(10001), 'delay too long');
   ExpectFalse(aEngine.SetPanelBounds(0, 0, 0, 100), 'width 0');
   ExpectFalse(aEngine.SetPanelBounds(70000, 0, 100, 100), 'x beyond 16 bits');
   ExpectFalse(aEngine.SetPttTimerSeconds(-1), 'timer -1');
   ExpectEquals('', PostLog, 'nothing was posted for any of them');
end;

procedure TMmttyProtocolTests.Test_TheEngineExtrasRefuseABadValue;
begin
   BeginTest('an out-of-range request is refused and posts nothing');
   ExpectReset;
   WithRecordedEngine(True, BodyBadValues);
   CheckEquals('', GExpectFailures, 'expectations');
end;

procedure BodyNotLinked(aEngine: TMmttyEngine);
begin
   ExpectFalse(aEngine.ShowSetup, 'setup');
   ExpectFalse(aEngine.SetSuspended(True), 'suspend');
   ExpectFalse(aEngine.SetMarkShiftBaud(2125, 170, 45.45), 'mark');
   ExpectEquals('', PostLog, 'nothing posted while MMTTY has not answered');
end;

procedure TMmttyProtocolTests.Test_TheExtrasPostNothingWithoutALink;
begin
   BeginTest('with MMTTY not linked an extra is refused, never posted to nobody');
   ExpectReset;
   WithRecordedEngine(False, BodyNotLinked);
   CheckEquals('', GExpectFailures, 'expectations');
end;

procedure BodyOwned(aEngine: TMmttyEngine);
var
   savedOwns, savedPtt, savedControlA: boolean;
   savedStatus: PTTStatusType;
begin
   savedOwns := Settings.Digital.MmttyOwnsPttPort;
   savedPtt := Settings.Ptt.Enable;
   savedControlA := ControlAMode;
   savedStatus := ActiveRadioPtr.tPTTStatus;
   try
      ControlAMode := False;
      Settings.Digital.MmttyOwnsPttPort := True;
      Settings.Ptt.Enable := True;
      ActiveRadioPtr.tPTTStatus := PTT_OFF;
      aEngine.SendText('A');
      ExpectEquals(Format('%d:%d;%d:%d;%d:%d;',
                           [RXM_PTT, RXM_PTT_SWITCH_TO_TX, RXM_CHAR, Ord('A'),
                            RXM_PTT, RXM_PTT_SWITCH_TO_RX_AFTER_THE_TRANSMISSION_IS_COMPLETED]),
                           PostLog, 'MMTTY owns PTT: only the switch to TX is posted');
      ExpectEquals('', PttLog, 'and TR4W keyed nothing');
      aEngine.PttChanged(True);
      aEngine.PttChanged(False);
      ExpectEquals('', PttLog, 'an MMTTY PTT event keys nothing either');
   finally
      ActiveRadioPtr.tPTTStatus := savedStatus;
      ControlAMode := savedControlA;
      Settings.Ptt.Enable := savedPtt;
      Settings.Digital.MmttyOwnsPttPort := savedOwns;
   end;
end;

procedure TMmttyProtocolTests.Test_WhenMmttyOwnsThePortTR4WKeysNothing;
begin
   BeginTest('MMTTY owns its PTT port: TR4W posts RXM_PTT and never keys the radio');
   ExpectReset;
   WithRecordedEngine(True, BodyOwned);
   CheckEquals('', GExpectFailures, 'expectations');
end;

procedure BodyKeyed(aEngine: TMmttyEngine);
var
   savedOwns: boolean;
   savedStatus: PTTStatusType;
begin
   savedOwns := Settings.Digital.MmttyOwnsPttPort;
   savedStatus := ActiveRadioPtr.tPTTStatus;
   try
      Settings.Digital.MmttyOwnsPttPort := False;
      ActiveRadioPtr.tPTTStatus := PTT_OFF;
      aEngine.PttChanged(True);
      ExpectEquals('on;', PttLog, 'MMTTY went to TX: TR4W keys the radio');
      ActiveRadioPtr.tPTTStatus := PTT_ON;
      aEngine.PttChanged(True);
      ExpectEquals('on;', PttLog, 'already keyed: not keyed twice');
      aEngine.PttChanged(False);
      ExpectEquals('on;off;', PttLog, 'MMTTY went to RX: TR4W drops PTT');
   finally
      ActiveRadioPtr.tPTTStatus := savedStatus;
      Settings.Digital.MmttyOwnsPttPort := savedOwns;
   end;
end;

procedure TMmttyProtocolTests.Test_WhenTR4WOwnsThePortMmttysEventsKeyTheRadio;
begin
   BeginTest('TR4W keys PTT: MMTTY''s own TX / RX events key and drop the radio');
   ExpectReset;
   WithRecordedEngine(True, BodyKeyed);
   CheckEquals('', GExpectFailures, 'expectations');
end;

procedure TMmttyProtocolTests.Test_TheStatusSentence;
begin
   BeginTest('the link status sentence follows the facts');
   CheckEquals('', MmttyLinkStatusFor(mhsIdle, mssNone, False, False, False, 0), 'idle: nothing to say');
   CheckEquals('', MmttyLinkStatusFor(mhsConnected, mssOurs, True, False, False, 0), 'healthy: nothing to say');
   CheckTrue(MmttyLinkStatusFor(mhsLaunching, mssOurs, False, False, False, 0) <> '', 'waiting');
   CheckTrue(MmttyLinkStatusFor(mhsFailed, mssOurs, False, False, False, 0) <> '', 'no answer');
   CheckTrue(MmttyLinkStatusFor(mhsConnected, mssOurs, True, True, False, 0) <> '', 'lost sound');
   CheckTrue(MmttyLinkStatusFor(mhsConnected, mssOurs, True, False, True, 0) <> '', 'overflow');
   CheckTrue(MmttyLinkStatusFor(mhsConnected, mssOurs, True, False, False, 12) <> '', 'TX buffer');
   CheckTrue(MmttyLinkStatusFor(mhsConnected, mssForeign, False, False, False, 0) <> '', 'foreign mapping');
   CheckEquals('', MmttyLinkStatusFor(mhsConnected, mssOurs, False, True, True, 9),
               'flags of a snapshot that was never taken are not shown');
end;

procedure TMmttyProtocolTests.RunAllTests;
begin
   Test_TheSharedBlockIsTheOriginalsSize;
   Test_EveryFieldIsAtItsOffset;
   Test_TheEnumsAreNumberedAsTheOriginalCounts;
   Test_AnLParamIsMaskedTo32Bits;
   Test_AHandleIsSignExtendedAndComesBackTheSame;
   Test_TheHalvesOfResoAndLpfAreReversedAsDocumented;
   Test_TheOtherPackers;
   Test_AMessageIsClassified;
   Test_HandshakeInTheUsualOrder;
   Test_TheHandleIsAnsweredEveryTime;
   Test_AHandleFromAnotherProgramIsNotAnswered;
   Test_NothingIsDoneWhileIdle;
   Test_NoHandleInTenSecondsFails;
   Test_ALateHandleAfterTheFailureIsAccepted;
   Test_AFreshBlockTakesBothArraysAndClearsBothFlags;
   Test_AnArrayWithoutItsFlagIsNotTaken;
   Test_ASnapshotKeepsTheLastFreshArrays;
   Test_TheStatusFactsAreCopied;
   Test_ANilBlockIsRefused;
   Test_ASampleRateOfZeroIsNeverUsed;
   Test_AStringWithNoNulStopsAtTheField;
   Test_AControlCharacterIsNotKept;
   Test_AShortFieldIsRead;
   Test_WritingATextTruncatesAndTerminates;
   Test_ThePortNamesFollowTheOwnership;
   Test_TheHandleArgument;
   Test_TheEngineAnswersTheCapabilities;
   Test_TheEngineExtrasPostWhatTheOriginalSays;
   Test_TheEngineExtrasRefuseABadValue;
   Test_TheExtrasPostNothingWithoutALink;
   Test_WhenMmttyOwnsThePortTR4WKeysNothing;
   Test_WhenTR4WOwnsThePortMmttysEventsKeyTheRadio;
   Test_TheStatusSentence;
end;

end.
