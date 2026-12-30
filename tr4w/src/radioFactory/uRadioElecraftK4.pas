{
 Copyright Thomas M. Schaefer, NY4I (c) 2024, 2025, 2026.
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
}
unit uRadioElecraftK4;
{$I ..\tr4w.inc}

interface
uses
   uRadioElecraftBase, uFactoryRadioBase, uRadioSendQueue, uRadioBand, StrUtils, SysUtils, Math, TF, Log4D, VC, uRadioRegistry, uCWFraming,
     uElecraftIF,   // shared IF decode -- the K3 uses the same one
     uSpectrumTypes, uK4SpectrumThread,   // the panadapter stream on CAT port + 1
     uK4Discovery,       // DiscoverK4Radios
     uK4DisplayReport,   // the radio's own display settings (#REF, #SCL, #AR ...)
     SyncObjs;           // FDisplayStateLock

const
   (* The most edge bins of one K4 panadapter frame that are padding or
     roll-off rather than signal: 49, the worst left edge in the 2026-11-02
     span sweep (384 kHz frames; 41-46 at the other widths;
     test/unit/fixtures/k4pan-tiers-sample.bin holds the worst frames).  The
     main pan is never drawn with more than 2048 - 2 * 49 bins.  It matters only
     near the top of a frame width: at #SPN 368000 a plain crop to the span
     keeps 1964 of 2048 bins and up to 7 of them are pad.  At every other
     measured span the crop is far narrower and this does nothing.  The
     radio's number, not the window's -- see TK4Radio.HandleSpectrumFrame. *)
   K4_EDGE_GUARD_BINS = 49;

   (* HOW LONG A NETWORK K4 MAY SAY NOTHING BEFORE THE LINK IS DROPPED (issue
     #455).  TR4W sends PING; every second and the radio answers PONG, and it
     also pushes state at AI5, so five silent seconds is five missed answers
     and half the K4 server's own 10 s timeout.  Without it nothing noticed a
     pulled cable until the operating system reset the TCP connection, about
     30 s (tr4w.log, 2026-12-12). *)
   K4_NETWORK_LINK_SILENCE_LIMIT_MS = 5000;

Type TK4Radio = class(TElecraftRadio)
   private
      firstProcessMessage: boolean;

      // SERIAL auto-info level.  NETWORK IS NOT STORED HERE AND IS NOT
      // CONFIGURABLE -- see ApplyAutoInfoLevel for why the two transports are
      // deliberately not unified.
      FAutoInfoLevel: integer;

      // The panadapter socket's reading thread.  nil whenever the stream is
      // stopped, which is also how StartSpectrum/StopSpectrum stay idempotent.
      FSpectrumThread: TK4SpectrumThread;

      (* GUARDS THE FSpectrumThread POINTER, not the thread (issue #456).
        StartSpectrum/StopSpectrum run on the main thread; Connect/Disconnect
        run on the polling thread and hold or resume the pan through it.  Held
        only to read or swap the pointer and to set a flag -- the thread is
        freed OUTSIDE it, so no join ever happens under the lock. *)
      FSpectrumLock: TCriticalSection;

      // When TS; (TX test mode) was last asked -- see AskTXTestIfDue.
      FTXTestAskedTick: QWord;

      (* THE RADIO'S OWN DISPLAY SETTINGS, as it last reported them -- see
        uK4DisplayReport.  WRITTEN on the reading thread (ProcessMessage) and
        READ from any thread (SpectrumRadioState), so guarded by its own lock,
        not SocketLock -- the TX-inhibit pair's pattern.  HELD ACROSS A
        RECONNECT, never cleared (NY4I, 2026-11-03): a value stands until the
        radio reports a new one, and the connect-time queries ask for one.
        Only a new TK4Radio -- a different radio -- starts from nothing.  The
        panadapter reads it, translated, through SpectrumLiveDisplay. *)
      FDisplayState: TK4DisplayState;
      FDisplayStateLock: TCriticalSection;

      // Serial only: ask TS; if K4_TX_TEST_POLL_MS has passed since last asked.
      procedure AskTXTestIfDue;
      procedure AskTXTest;

      procedure RecordDisplayReport(const sMessage: string);

      // Hold (CAT down) or resume (CAT up) a running panadapter link, under
      // FSpectrumLock; nothing when no panadapter is open.  Issue #456.
      procedure SetSpectrumLinkHeld(aHeld: boolean);
   protected
      procedure SelectOperatingVFO(rxVFOIsB: boolean); override;
      function  BandChangeQueries: string; override;

      (* A new link -- Connect, or a serial reopen, which bypasses Connect --
        then the Elecraft base's list.  Re-arms the TX-test clock: the base
        forgets TX inhibit here, and without this a serial reopen waited up
        to K4_TX_TEST_POLL_MS to ask again (Connect asks at once). *)
      procedure ResetPerLinkState; override;

      (* THE SILENCE LIMIT IS A NETWORK-LINK TRAIT (issue #455).  Connect says
        which link this is, so Connect declares it: the limit on a network
        link, none on a serial one (a serial K4 is polled and is not
        silent-by-design).  KeepAliveIntervalMs stays 0 on both: the K4 sends
        its own PING; from PollRadioState and a second one is not wanted.
        Protected so a test can state the link without a socket. *)
      procedure DeclareLinkSilenceLimit(aNetwork: boolean);

      // Handed to the thread as its callback so the Assigned check on
      // OnSpectrumFrame happens per frame -- a window that unsubscribes stops
      // being called immediately, rather than the thread holding a handler it
      // captured at construction.  RAISED ON THE SPECTRUM THREAD.  Protected
      // so a test can hand it decoded frames without a socket.
      procedure HandleSpectrumFrame(const AFrame: TSpectrumFrame);
   private
      //procedure ProcessMessage(sMessage: string);
      procedure Initialize;
      function ModeTypeToInteger(mode: TRadioMode; var dataModeInt: integer): integer;
      //function IsDataMode(mode: TRadioMode): boolean;

   public
      Constructor Create;
      function Connect: integer; override;
      procedure Transmit; override;
      procedure Receive; override;
      procedure ProcessMsg(msg: string); override;
      procedure StopCW; override;
      function CWIsFactoryOwned: Boolean; override;   // The K4 keys CW itself: StopCW sends Chr(4)+";RX;".

      // The K4 serves its panadapter on a SECOND TCP port, CAT port + 1, so a
      // serial-connected K4 has no spectrum stream at all.  The capability
      // (rcSpectrum, declared in the constructor) says the MODEL has a
      // panadapter; this says whether THIS connection can deliver it.
      // Measured protocol and method: docs/PANADAPTER_LCL_DESIGN.md.
      function SpectrumAvailable: Boolean; override;
      procedure StartSpectrum; override;
      procedure StopSpectrum; override;
      procedure SetSpectrumSpan(const aSpanHz: Integer); override;
      function SpectrumSpanHz: Integer; override;
      procedure StepSpectrumSpan(const aDirection: Integer); override;
      function PrimarySpectrumSourceId: string; override;
      function SpectrumDisplayDefaults(const ASourceId: string): TSpectrumDisplayDefaults; override;
      function SpectrumRadioState(const ASourceId: string): TSpectrumRadioState; override;
      function SpectrumLiveDisplay(const ASourceId: string): TSpectrumLiveDisplay; override;
   private
      { What the radio last said #SPN is.  0 until it has answered. }
      FSpectrumSpanHz: Integer;

      (* The main pan's bins after the crop to #SPN -- see HandleSpectrumFrame.
        Owned here, touched ONLY on the spectrum thread, reused frame after
        frame (uSpectrumTypes.SpectrumCropCentred). *)
      FCropBins: TSpectrumBins;
   public
      function SpectrumStreaming: Boolean; override;
      function SpectrumLinkUp: Boolean; override;

      // The network silence limit (issue #455), stated through the base's
      // virtual so a registry walk can see it without connecting (#457).
      procedure DeclareLinkLiveness(aNetwork: boolean); override;

      // Stops the spectrum thread, so it cannot outlive the radio whose
      // method it calls back into.
      Destructor Destroy; override;

      // Base class overrides with VFO parameters
      procedure SetFrequency(freq: longint; vfo: TVFO; mode: TRadioMode); override;
      procedure SetMode(mode: TRadioMode; vfo: TVFO = nrVFOA); override;
      function  ToggleMode(vfo: TVFO = nrVFOA): TRadioMode; override;
      procedure SetCWSpeed(speed: integer); override;
      procedure RITClear(whichVFO: TVFO); override;
      procedure XITClear(whichVFO: TVFO); override;
      procedure RITBumpDown; override;
      procedure RITBumpUp; override;
      procedure StepRIT(const aHz: integer);
      procedure RITOn(whichVFO: TVFO); override;
      procedure RITOff(whichVFO: TVFO); override;
      procedure XITOn(whichVFO: TVFO); override;
      procedure XITOff(whichVFO: TVFO); override;
      procedure Split(splitOn: boolean); override;
      procedure SetRITFreq(whichVFO: TVFO; hz: integer); override;
      procedure SetXITFreq(whichVFO: TVFO; hz: integer); override;
      function  ToggleBand(vfo: TVFO = nrVFOA): TRadioBand; override;
      procedure SetFilter(filter: TRadioFilter; vfo: TVFO = nrVFOA); override;
      function  SetFilterHz(hz: integer; vfo: TVFO = nrVFOA): integer; override;
      function  MemoryKeyer(mem: integer): boolean; override;
      procedure VFOBumpDown(whichVFO: TVFO); override;
      procedure VFOBumpUp(whichVFO: TVFO); override;

      // K4-specific methods
      procedure PollRadioState; override;
      procedure SendToRadio(whichVFO: TVFO; sCmd: string; sData: string); overload;
      procedure ProcessMessage(sMessage: string);
      procedure SetAIMode(i: integer);

      // Auto-info.  SERIAL ONLY -- see the implementations.
      procedure ApplyAutoInfoLevel(level: integer); override;
      procedure Disconnect; override;

      // READ-ONLY, and exposed so the resolved level can be asserted without a
      // radio: "negative means you decide, and serial says 2" is a silently
      // defaulted value of exactly the kind that reads as a legal zero if it
      // regresses.  Write access stays with ApplyAutoInfoLevel, which is where
      // the policy lives.
      property AutoInfoLevel: integer read FAutoInfoLevel;
end;

implementation

// NO 'uses MainUnit' HERE.  Every logger.* call in this unit resolves to the
// `logger` FIELD on TFactoryRadioBase, set per radio in SetRadioModel so the
// category name carries the rig label -- it never referred to MainUnit's global
// at all, and the clause was vestigial.
//
// It was not harmless.  With this clause present, dcc32 died compiling this very
// line and no cold build of TR4W would complete:
//   uRadioElecraftK4.pas(78) F2084 Internal Error: AV62D16BA3(62CB0000)
// Incremental builds hid it because this unit's .dcu already existed.
//
// BE PRECISE ABOUT THE CAUSE.  Removing this one clause did fix the build --
// but re-adding it afterwards, once the other seven radioFactory units had also
// stopped naming MainUnit, compiles cleanly.  So the internal error is a
// compiler bug sensitive to the SHAPE OF THE WHOLE UNIT GRAPH, not to this line
// in isolation.  What makes it stay fixed is that the factory as a whole no
// longer drags the main window in.  That also costs ~60s less on a cold build.
//
// The practical rule stands: a radio has its own logger, so do not reach for
// MainUnit here.  If an internal error ever reappears, suspect the graph, and
// remember the IDE reports it in seconds where msbuild hangs silently.

Constructor TK4Radio.Create;
begin
   inherited Create(ProcessMessage);

   // Before any link exists, so before any reading thread could write it.
   FDisplayStateLock := TCriticalSection.Create;
   FDisplayState := K4DisplayStateUnknown;
   FSpectrumLock := TCriticalSection.Create;

   // Generic logger until rigLabel is set by LOGRADIO after creation

   firstProcessMessage := true;  // Call Initialize on first message received
   // K4 supports auto-info mode - no polling needed
   requiresPolling := False;
   autoUpdateCommand := 'AI5;';     // Enable auto-info mode level 5
   pollingInterval := 0;            // Not used for K4

   // INTENTIONALLY True (the base default, stated here so it is not mistaken for
   // an oversight).  On serial this radio polls 'IF;FB;' -- a direct frequency
   // read -- which is exactly the case FREQUENCY POLL RATE exists to control, so
   // uRadioPolling SHOULD overwrite pollingInterval with the user's setting.
   // Contrast the Icom, Flex and TS-890, which set it False because their poll
   // is a heavy state query or a keepalive rather than a frequency read.
   honorsFreqPollRate := True;
   // Capabilities from LOGRADIO's RadioSupports* lists.  These say what the
   // RADIO can do; the operator's config setting says what they WANT.  Both
   // are required -- a user can enable CW-by-CAT on a radio that cannot do it.
   // rcSpectrum is the MODEL fact -- a K4 has a panadapter.  It is declared
   // unconditionally here even though the stream is reachable only over the
   // network, because which transport carries it is a separate question and is
   // answered by SpectrumAvailable below.  A constructor could not answer it
   // anyway: serialPort is assigned by TRadioFactory after this runs.
   // rcReportsTXInhibit: TS<n>; reports TX TEST mode (issue #97) -- see the
   // TS arm of ProcessMessage.
   FCapabilities.Flags := FCapabilities.Flags +
                          [rcCWByCAT, rcCWSpeedSync, rcPlayDVK, rcSpectrum,
                           rcSplitClearedByModeChange, rcReportsTXInhibit];
   // ---- CW-by-CAT framing --------------------------------------------------
   // Same 22-and-pad rule as the serial Elecrafts: a short KY is swallowed when
   // it follows the keyer abort TR4W sends before every message, and padding
   // gives it enough runway to survive that window (the radio trims the fill
   // rather than keying it).  Stated here rather than inherited because the K4
   // is deliberately NOT a TElecraftSerial -- it is a network+serial radio with
   // an AI push model (see this unit's header).
   FCapabilities.CWFrame := CWFrameRule(22, True);
   // PTT by CAT: "Yes" in the TR4W Feature to Radio Feature Matrix (issue 36).
   FCapabilities.PTTByCAT := pbcConfirmed;
end;

function TK4Radio.SpectrumAvailable: Boolean;
begin
   // Capability first, so removing rcSpectrum from the constructor disables the
   // feature in one edit rather than leaving this override contradicting it.
   //
   // serialPort is NoPort exactly when TRadioFactory built this instance for a
   // network link (CreateRadioNetwork* sets radioAddress/radioPort and leaves
   // serialPort alone; NoPort is portType's first value, VC.pas:46).  It is the
   // same discriminator Connect uses below, deliberately -- two different tests
   // for "am I on the network" would be free to disagree.
   Result := Supports(rcSpectrum) and (not Self.UsesSerialLink);
end;

(* THE MAIN PAN IS DRAWN AT THE RADIO'S OWN SPAN, NOT AT THE FRAME'S.

  The K4 serves its pans at a few fixed frame widths and picks the one that
  covers #SPN (measured 2026-11-02: #SPN 5k/10k -> 24 kHz frames, 20k -> 48k,
  40k/80k -> 96k, 150k -> 192k, 190k..368k -> 384k), and each frame carries
  about 40 bins of padding plus 2-3 of roll-off at both ends.  Drawing all
  2048 bins showed that padding as a flat line at the bottom of the plot and a
  span wider than the operator set.  QK4 draws only the #SPN window, centred,
  and so does this, since NY4I approved it on 2026-11-03
  (docs/PANADAPTER_LCL_DESIGN.md section 10.4).

  ONLY PAN A.  #SPN is the MAIN pan's span (#SPN$ is the sub's and is not
  tracked), so applying it to B would crop the sub pan to the wrong width;
  B, Y and Z pass through as decoded.  Unknown #SPN (0, before the radio has
  answered) passes through too.

  FSpectrumSpanHz is written on the reading thread and read here on the
  spectrum thread with no lock.  It is an aligned Integer, so the read is
  atomic; it is read ONCE per frame so the frame is cropped to one value.  A
  frame that arrives at the old width just after a #SPN change (the radio
  switches 1-3 frames late) is cropped against ITS OWN SpanHz, so it is still
  self-consistent -- or passes through when the new span is wider than it. *)
procedure TK4Radio.HandleSpectrumFrame(const AFrame: TSpectrumFrame);
var
   wantSpanHz: Integer;
   cropped: TSpectrumFrame;
begin
   // The base does the Assigned check.  The indirection exists so that check
   // happens per frame -- see the declaration.
   if AFrame.SourceId <> PrimarySpectrumSourceId then
      begin
      PublishSpectrumFrame(AFrame);
      Exit;
      end;

   wantSpanHz := FSpectrumSpanHz;
   SpectrumCropCentred(AFrame, wantSpanHz, K4_EDGE_GUARD_BINS, FCropBins, cropped);
   PublishSpectrumFrame(cropped);
end;

procedure TK4Radio.StartSpectrum;
var
   thread: TK4SpectrumThread;
begin
   if Assigned(FSpectrumThread) then
      begin
      Exit;                       // already streaming; idempotent by contract
      end;

   if not SpectrumAvailable then
      begin
      // Not an error worth raising: a caller is entitled to drive Start
      // unconditionally, and a serial K4 simply has nothing to offer.
      Exit;
      end;

   if Self.radioAddress = '' then
      begin
      logger.Warn('[K4 spectrum] no address; not starting');
      Exit;
      end;

   // CAT port + 1.  Derived from the live radioPort rather than a constant, so
   // an operator who moved the K4's CAT port keeps a working panadapter.
   thread := TK4SpectrumThread.Create(
      Self.radioAddress,
      Self.radioPort + K4_SPECTRUM_PORT_OFFSET,
      HandleSpectrumFrame,
      logger,
      Self.radioModel);

   (* Published under the lock: Connect/Disconnect read the pointer from the
     polling thread.  The thread starts unheld, so a pan opened before CAT
     connects (startup) still connects on its own, as it always has. *)
   FSpectrumLock.Enter;
   try
      FSpectrumThread := thread;
   finally
      FSpectrumLock.Leave;
   end;

   (* THE SPAN IS NOT ASKED FOR HERE ANY MORE (issue #99).  It was, and the
     panadapter reopens at startup BEFORE the CAT link is up -- the spectrum
     socket (CAT port + 1) connects on its own and earlier -- so the question
     met a closed link and was dropped with an error, and the span buttons had
     nothing to step from until the operator changed the span at the rig.
     Connect asks instead, on every link-up, which also covers a reconnect. *)
end;

{ #SPN -- the display span in Hz, 1..999999, captured from a real K4 and
  documented in docs/PANADAPTER_LCL_DESIGN.md section 11.  #SPN$ is the SUB
  receiver's; this window follows the main pan, so it sends the plain form.

  Clamped to the radio's own range rather than trusted: a value outside it is
  a command the K4 rejects, and a rejected command looks exactly like a broken
  button. }
function TK4Radio.SpectrumSpanHz: Integer;
begin
   Result := FSpectrumSpanHz;
end;

procedure TK4Radio.SetSpectrumSpan(const aSpanHz: Integer);
var
   want: Integer;
begin
   want := aSpanHz;

   if want < 1 then
      begin
      want := 1;
      end;

   if want > 999999 then
      begin
      want := 999999;
      end;

   Self.SendToRadio(Format('#SPN%d;', [want]));
end;

{ ONE kHz PER PRESS, from the RADIO'S setting and never from the drawn width.

  This is the rule uPanadapterForm applied itself until the second
  spectrum-capable family arrived; it moved here unchanged, because it is a
  fact about a K4 rather than about a panadapter.  NY4I: "in qk4, pressing +
  increases the K4 span by 1" -- a fine trim, not a zoom.

  Whether a kHz is the right feel is a judgement, which is why it is one named
  constant.  What is NOT a judgement is stepping from FSpectrumSpanHz: the
  frame reported 384 kHz while the rig reported 368 kHz at the same moment, so
  stepping from the frame asks for a value derived from a number the radio
  never had, and the first press appears to jump (docs/PANADAPTER_LCL_DESIGN.md
  section 10.2).

  A request outside the rig's range costs nothing: the K4 CLAMPS and reports
  what it settled on, so there is no need to know its limits here. }
const
   K4_SPAN_STEP_HZ = 1000;

procedure TK4Radio.StepSpectrumSpan(const aDirection: Integer);
begin
   if (aDirection = 0) or (FSpectrumSpanHz <= 0) then
      begin
      // Nothing to step FROM.  The caller reports that to the operator; saying
      // it twice would put the same sentence in two places.
      Exit;
      end;

   if aDirection > 0 then
      begin
      SetSpectrumSpan(FSpectrumSpanHz + K4_SPAN_STEP_HZ);
      end
   else
      begin
      SetSpectrumSpan(FSpectrumSpanHz - K4_SPAN_STEP_HZ);
      end;
end;

function TK4Radio.PrimarySpectrumSourceId: string;
begin
   { Pan A -- the main receiver.  The K4 interleaves A, B and the Y mini-pan
     down ONE socket, so this is a genuine choice among several and not a
     formality; the window filters on it by string equality.

     This value used to live in uRadioPanelForm as K4_MAIN_PAN_SOURCE, where it
     was handed to every radio regardless of make. }
   Result := 'A';
end;

(* THE K4'S OWN DISPLAY MODEL.  These were constants in uPanadapterForm until
   2026-11-02 and are moved here unchanged:

     80 dB, 10..150   the radio's default #SCL and the range it accepts, so the
                      vertical scaling matches what the operator sees on the rig
                      (QK4 renders minDb = refLevel, maxDb = refLevel + scale);
     10 dB margin     below the reference.  The reference is the packet's noise
                      floor (AutoRef makes #REF track it), and exactly
                      [ref, ref + scale] clips every excursion below the floor
                      -- the bins run to -160 with the floor near -125;
     0.5              the radio reports #WFH 50: half trace, half waterfall;
     calibrated       the K4 sends real dB (int16 / 10).

   THESE ARE THE DEFAULTS, NOT THE LIVE VALUES.  Once the radio has reported
   #WFH, #WBS, #WFC or #REF, SpectrumLiveDisplay (below) states what the
   window follows instead -- the waterfall share, its colour floor, its scheme
   and the reference -- and these numbers stand only for what the radio has
   not said.  With #REF known the trace's bottom IS the reference, as in QK4,
   so the 10 dB margin applies only before the radio has answered.  A CHANGED
   #SCL moves the window's scale slider (NY4I, option (b), 2026-11-03), so 80
   is only the slider's start; TR4W never writes #SCL.  The range is
   uK4DisplayReport's, the one place the K4's 10..150 is written, so the slider
   can hold every #SCL the parser accepts.  They are unchanged, and pinned so
   (uTestSpectrumDisplayDefaults).

   THE SAME FOR EVERY SOURCE, as the window has always drawn them.  The Y
   mini-pan's levels sit near 0 dB rather than -125, but the window scales
   relative to each frame's own floor, so one record serves A, B and Y.
   Whether the mini-pan wants a narrower default is a question for NY4I, not a
   change made in passing. *)
const
   K4_DEFAULT_SCALE_DB = 80;
   K4_MIN_SCALE_DB = K4_SCALE_MIN_DB;   // 10 -- uK4DisplayReport
   K4_MAX_SCALE_DB = K4_SCALE_MAX_DB;   // 150
   K4_REF_MARGIN_DB = 10.0;
   K4_WATERFALL_FRACTION = 0.5;

function TK4Radio.SpectrumDisplayDefaults(const ASourceId: string): TSpectrumDisplayDefaults;
begin
   (* Capability first, so removing rcSpectrum from the constructor withdraws
      this in the same edit -- the reasoning SpectrumAvailable gives. *)
   if not Supports(rcSpectrum) then
      begin
      Result := SpectrumDisplayDefaultsNone;
      Exit;
      end;

   Result := MakeSpectrumDisplayDefaults(K4_DEFAULT_SCALE_DB,
                                         K4_MIN_SCALE_DB,
                                         K4_MAX_SCALE_DB,
                                         K4_REF_MARGIN_DB,
                                         K4_WATERFALL_FRACTION,
                                         True);
end;

procedure TK4Radio.StopSpectrum;
var
   thread: TK4SpectrumThread;
begin
   (* Take the pointer under the lock, free OUTSIDE it: the free joins the
     thread, and the polling thread must never wait on that join for the lock
     (issue #456). *)
   FSpectrumLock.Enter;
   try
      thread := FSpectrumThread;
      FSpectrumThread := nil;
   finally
      FSpectrumLock.Leave;
   end;

   if not Assigned(thread) then
      begin
      Exit;
      end;

   // The destructor terminates, breaks the blocking read and waits, so once
   // this returns no further callback into this object can be in flight.
   thread.Free;
end;

procedure TK4Radio.SetSpectrumLinkHeld(aHeld: boolean);
begin
   FSpectrumLock.Enter;
   try
      if Assigned(FSpectrumThread) then
         begin
         if aHeld then
            begin
            FSpectrumThread.HoldLink;
            end
         else
            begin
            FSpectrumThread.ResumeLink;
            end;
         end;
   finally
      FSpectrumLock.Leave;
   end;
end;

function TK4Radio.SpectrumStreaming: Boolean;
begin
   Result := Assigned(FSpectrumThread);
end;

function TK4Radio.SpectrumLinkUp: Boolean;
begin
   Result := Assigned(FSpectrumThread) and FSpectrumThread.LinkUp;
end;

Destructor TK4Radio.Destroy;
begin
   // BEFORE inherited.  The thread calls HandleSpectrumFrame on this object,
   // so it has to be stopped while the object is still whole.
   StopSpectrum;
   inherited Destroy;

   (* AFTER inherited: the base's BeforeDestruction has stopped the reading
     thread, the only writer, long before this -- but freeing what a thread
     uses only once everything that could run it has gone is the rule
     (radio-factory notes, issue #105), and it costs nothing here. *)
   FreeAndNil(FDisplayStateLock);
   // After inherited too: a Disconnect reached from the base's teardown still
   // takes it (it finds FSpectrumThread nil and does nothing).
   FreeAndNil(FSpectrumLock);
end;

(* ON THE READING THREAD.  The parser is pure and cheap, so it runs under the
  lock; a message that is not a display report changes nothing. *)
procedure TK4Radio.RecordDisplayReport(const sMessage: string);
var
   accepted: Boolean;
begin
   FDisplayStateLock.Enter;
   try
      accepted := ParseK4DisplayReport(sMessage, FDisplayState);
   finally
      FDisplayStateLock.Leave;
   end;

   if accepted then
      begin
      logger.Trace('[K4] display report recorded: %s', [sMessage]);
      end;
end;

(* Pan A is the main receiver and pan B the sub, which is how the K4 names its
  sources (PrimarySpectrumSourceId).  Anything else -- the Y and Z mini-pans
  included -- is a source this radio reports nothing about: whether the
  receiver's settings govern a mini-pan is unknown, so it is not claimed. *)
function TK4Radio.SpectrumRadioState(const ASourceId: string): TSpectrumRadioState;
begin
   Result := SpectrumRadioStateUnknown;

   (* Capability first, as SpectrumDisplayDefaults: removing rcSpectrum from
      the constructor withdraws this in the same edit. *)
   if not Supports(rcSpectrum) then
      begin
      Exit;
      end;

   FDisplayStateLock.Enter;
   try
      if ASourceId = 'A' then
         begin
         Result := FDisplayState.Main;
         end
      else if ASourceId = 'B' then
         begin
         Result := FDisplayState.Sub;
         end;
   finally
      FDisplayStateLock.Leave;
   end;
end;

(* The LCD's #WFH, #WBS and #WFC, the receiver's #REF and the shared #SCL,
  translated (uK4DisplayReport.K4LiveDisplay).
  SpectrumRadioState already takes the lock, gates on rcSpectrum and answers
  nothing for the Y and Z mini-pans -- so the mini-pan keeps the defaults. *)
function TK4Radio.SpectrumLiveDisplay(const ASourceId: string): TSpectrumLiveDisplay;
begin
   Result := K4LiveDisplay(SpectrumRadioState(ASourceId));
end;

procedure TK4Radio.DeclareLinkSilenceLimit(aNetwork: boolean);
begin
   if aNetwork then
      begin
      FCapabilities.LinkSilenceLimitMs := K4_NETWORK_LINK_SILENCE_LIMIT_MS;
      (* THE SILENCE CLOCK STARTS NOW, NOT AT THE TOP OF Connect (radio-factory
        review, 2026-12-12).  ResetPerLinkState stamped it before a socket
        connect that may take up to INDY_LINK_CONNECT_TIMEOUT_MS (5 s), so a
        slow but successful connect (a VPN, a remote K4) was already as old as
        the limit and the first tick dropped the new link. *)
      Self.UpdateLastValidResponse;
      end
   else
      begin
      FCapabilities.LinkSilenceLimitMs := 0;
      end;
end;

procedure TK4Radio.DeclareLinkLiveness(aNetwork: boolean);
begin
   Self.DeclareLinkSilenceLimit(aNetwork);
end;

function TK4Radio.Connect: integer;
begin
   Self.readTerminator := ';';

   (* THE DISPLAY STATE IS NOT CLEARED HERE, ON PURPOSE (NY4I, 2026-11-03).
     It used to be, and a K4 that dropped its link snapped the panadapter
     back to the 0.5 split, the 10 dB margin and the default palette until
     the radio answered.  What the last link reported stands until this one
     reports something new -- the display queries below ask for exactly that
     -- and a value the operator changed while the link was down is replaced
     the moment the radio says so. *)
   Result := Inherited Connect;
   if Self.IsConnected then
      begin
      Self.DeclareLinkLiveness(not Self.UsesSerialLink);

      (* THE PAN FOLLOWS THE CAT LINK (issue #456): a held panadapter link
        reconnects now rather than sitting out its back-off.  Nothing when no
        panadapter is open, and nothing on serial (no spectrum there). *)
      if not Self.UsesSerialLink then
         begin
         Self.SetSpectrumLinkHeld(False);
         end;
      if Self.UsesSerialLink then
         begin
         // Serial: auto-info at the operator's level (default 2), with the
         // poll kept as the backstop.  See ApplyAutoInfoLevel for why serial
         // and network are deliberately not the same setting, and Disconnect
         // for why serial -- and only serial -- has to be put back.
         //
         // This used to be a hard SetAIMode(0).  The pushes cost nothing to
         // consume: ProcessMessage is transport-agnostic, so the code that has
         // always handled the network's AI5 pushes handles these too.
         //
         // requiresPolling stays TRUE even at AI2, and that is not vestigial.
         // Auto-info never reports a T/R transition -- confirmed on a K3S,
         // where keying and unkeying from the front panel produced no message
         // at all while VFO, mode and filter changes all did.  Transmit state
         // is the one thing that still has to be asked for, so PollRadioState
         // keeps asking; it just asks for less.
         Self.SetAIMode(FAutoInfoLevel);
         Self.requiresPolling := True;
         Self.pollingInterval  := 100; // Default; overridden by this radio's FREQUENCY POLL RATE in pFactoryRadio
         end
      else
         begin
         // Network: AI5 pushes state changes -- no polling needed for
         // state.
         //
         // NOTE THE ASYMMETRY WITH SERIAL, because it decides what this path
         // does NOT need: a K4 NETWORK connection always starts at AI0 (per
         // the K4 manual, NY4I).  The level is therefore per-connection, not
         // a radio setting that outlives us -- so it must be set on every
         // connect, as it is here, and needs no restore on disconnect.  The
         // serial side is the opposite and does need one.
         //
         // But the K4 server drops clients that send nothing
         // for 10 seconds (per K4 Programmer's Reference, PING/PONG
         // section -- Issue #897).  Enable a 1 Hz poll that sends
         // PING; as a keep-alive.  ProcessMessage handles the PONG;
         // response explicitly (case 17, 'PO') and at the top calls
         // UpdateLastValidResponse, refreshing the inbound watchdog.
         Self.SetAIMode(5);
         Self.requiresPolling := True;
         Self.pollingInterval := 1000; // 1 Hz keep-alive ping
         end;
      Self.SendToRadio('RT;XT;RO;FT;ID;MD;DT$;IF;');
      (* No IF$: the K4 reference gives IF no '$' form, and the radio answers
        IF$ with a second plain IF for VFO A (issue #412, tr4w.log
        2026-11-30).  No XT$ either: the reference gives XT no '$' form, and
        the radio answers XT$; with 'XT?'. *)
      Self.SendToRadio('RT$;RO$;MD$;DT$;');

      (* ASK WHAT THE SPAN IS, ON EVERY LINK-UP.  The radio pushes #SPN whenever
        it changes, but not unprompted at connect -- so without this the span
        buttons have nothing to step from until the operator happens to change
        it at the rig.  Asked HERE, with the other on-connect questions, and
        not from StartSpectrum: the spectrum socket connects on its own and
        usually first, so a question sent from there met a CAT link that was
        not up yet (issue #99).  Asked whether or not a panadapter is open,
        because one opened later steps from this answer.  Network only: the
        stream needs the network (SpectrumAvailable). *)
      if SpectrumAvailable then
         begin
         Self.SendToRadio('#SPN;');

         (* AND THE DISPLAY SETTINGS, for the same reason: the radio pushes
           them on a change but nothing says it volunteers them at connect.
           QUERIES ONLY -- the K4's read form is the command with no value
           (QK4 k4_cat_commands.json, getFormat).  NEVER a value here, and
           NEVER a #REF set: a client #REF while AutoRef is on is accepted
           silently and FREEZES the radio's own tracking (QK4 quirks section
           13); likewise '#AR0;'/'#AR1;'/'#AR9;' are SETS, so it is '#AR;'.
           A line of its own, not appended to '#SPN;'.  Main receiver only:
           #REF$; is not asked (the sub's REF arrives when AutoRef pushes it). *)
         Self.SendToRadio(K4_DISPLAY_QUERIES);
         end;

      (* ASK WHETHER TX TEST MODE IS ON, ON EVERY LINK-UP (issue #97), for the
        same reason as the span: the base Connect has just forgotten what the
        last session said, and whether the K4 PUSHES TS under auto-info is
        unverified -- so it is asked, here and from the poll, rather than
        waited for. *)
      AskTXTest;
      end;
end;

(* TX TEST MODE -- `TSn;`, n = 0 off, 1 on (K4 Programmer's Reference: "If TX
  test mode is in effect, the TX icon flashes and the transceiver will not put
  out power, though it still keys any downstream gear").

  PUSHED ON THE NETWORK (NY4I, 2026-12-04): the K4 sends TS0; / TS1; by itself
  under auto-info, so a network link, always AI5, asks only at link-up.

  SERIAL STILL ASKS every K4_TX_TEST_POLL_MS as well.  Its auto-info level is
  the operator's and may be 0, where the radio volunteers nothing, and a push
  over serial has not been observed.  One TS; in five seconds, on its own clock
  and not added to every IF;. *)
const
   K4_TX_TEST_POLL_MS = 5000;

procedure TK4Radio.AskTXTest;
begin
   FTXTestAskedTick := GetTickCount64;
   Self.SendToRadio('TS;');
end;

procedure TK4Radio.AskTXTestIfDue;
begin
   if GetTickCount64 - FTXTestAskedTick >= K4_TX_TEST_POLL_MS then
      begin
      AskTXTest;
      end;
end;

procedure TK4Radio.ResetPerLinkState;
begin
   (* THE LAST LINK'S "ASKED" IS NOT THIS LINK'S.  The base clears TX inhibit
     on every new link; 0 makes the next AskTXTestIfDue ask TS; at once, so a
     serial reopen learns the state on its first poll, as Connect does by
     asking directly.  Issue #412 follow-up. *)
   FTXTestAskedTick := 0;
   inherited ResetPerLinkState;
end;
procedure TK4Radio.Transmit;
begin
   Self.QueueToRadio('TX;', skKeyUp);
end;

procedure TK4Radio.Receive;
begin
   // An unkey: with no open link there is nothing to unkey -- see SendStopToRadio.
   Self.SendStopToRadio('RX;');
end;

function TK4Radio.CWIsFactoryOwned: Boolean;
begin
   // The K4 keys CW itself: StopCW sends Chr(4)+";RX;".
   Result := True;
end;

procedure TK4Radio.StopCW;
begin
   // The 'KY ' PREFIX IS REQUIRED and was MISSING here: this sent a bare
   // Chr(4)+';RX;', which is not a command the radio recognises.  The abort is a
   // KY command carrying the abort character.  LOGRADIO's legacy arm -- the
   // authority -- sends the same bytes for K3, KX3 and K4 alike, and the wire
   // form is bench-confirmed on a K3 (tr4w.log 2026-07-31):
   //     KY <04> ; R X ;   ->  4B 59 20 04 3B 52 58 3B
   // Never noticed because Escape was only ever tested on the K3, which is not
   // CWIsFactoryOwned and therefore took the legacy path instead of this one.
   //
   // SendStopToRadio: at startup LogCW clears CW on the radio being left
   // before this radio's CAT link is up, and that is a no-op, not an error
   // (issue #99).
   Self.SendStopToRadio('KY ' + Chr(4) + ';RX;', skAbortUnkey);
end;



procedure TK4Radio.SetFrequency(freq: longint; vfo: TVFO; mode: TRadioMode);
var
   sCmd: string;
   modeStays: boolean;
begin
   case vfo of
      nrVFOA: sCmd := 'FA';
      nrVFOB: sCmd := 'FB';
      else
         begin
         logger.error('[SetFrequency] Invalid VFO passed');
         Exit;
         end;
      end;
   (* ASKED BEFORE THE RADIO IS TOLD: its answer to the new frequency may be read, on
     another thread, before the next line runs, and the band then looks unchanged. *)
   modeStays := Self.ModeStaysSetAt(freq, mode, vfo);
   Self.SendToRadio(Format('%2s%.11d;',[sCmd,freq]));

   (* DO NOT COMMAND A MODE THE RADIO IS ALREADY IN AND WILL STAY IN. On a K4 a
     redundant MD costs a SPLIT: the rig answers a sub-VFO mode command with its
     whole sub-receiver state and resets the transmit VFO while doing it, ~145 ms
     after it has already accepted the split TR4W asked for. See
     rcSplitClearedByModeChange.

     A CHANGE OF BAND ALWAYS COMMANDS THE MODE, because the radio recalls the
     one it last used there (ModeStaysSetAt). D7 sent the mode every time. *)
   if not modeStays then
      begin
      Self.SetMode(mode, vfo);
      end;
end;

procedure TK4Radio.SetMode(mode:TRadioMode; vfo: TVFO = nrVFOA);
var
  // sMode: string;
   modeInt: integer;
   dataModeInt: integer;
  // isData: boolean;

begin
   modeInt := Self.ModeTypeToInteger(mode,dataModeInt);
   if modeInt > 0 then
      begin
      Self.SendToRadio(vfo,'MD',IntToStr(modeInt));
      if dataModeInt >= 0 then
         begin
         Self.SendToRadio(vfo,'DT',IntToStr(dataModeInt));
         end;
      end
   else
      begin
      logger.error('[SetMode] Invalid mode passed Ordinal of mode = %d',[Ord(mode)]);
      Exit;
      end;
end;

function TK4Radio.ToggleMode(vfo: TVFO): TRadioMode;
begin
   // TODO: Implement mode toggling for K4
   Result := rmNone;
end;

procedure TK4Radio.SetCWSpeed(speed: integer);
begin
   if IntegerBetween(speed,8,100) then
      begin
      Self.localCWSpeed := speed;
      Self.SendToRadio(Format('KS%3d;',[speed]));
      end
   else
      begin
      logger.Error ('K4 supports a CW speed of 8 wpm to 100 wpm');
      end;
end;

procedure TK4Radio.RITClear(whichVFO: TVFO);
begin
   Self.SendToRadio(whichVFO,'RC','');
end;

procedure TK4Radio.XITClear(whichVFO: TVFO);
begin
   Self.SendToRadio(whichVFO,'RC','');
end;

const
   K4_RIT_STEP_HZ  = 10;
   K4_RIT_LIMIT_HZ = 9999;   (* RO carries four digits *)

(* THE OFFSET IS SET, NOT STEPPED BY THE RADIO (NY4I, 2026-12-30). RU; and RD;
  were sent here, and a K4 with RIT off answered thirteen of them with
  nothing: the offset stayed +0000. The operator moves the offset with the
  Shift keys whether or not RIT is on, and RIT is not turned on for it. So the
  new offset is worked out from the one the radio reported and sent as RO,
  then asked for, so that what is shown is what the radio holds. *)
procedure TK4Radio.StepRIT(const aHz: integer);
var
   offset: integer;
begin
   offset := Self.RITOffset[nrVFOA] + aHz;
   if Abs(offset) > K4_RIT_LIMIT_HZ then
      begin
      Exit;
      end;
   Self.SetRITFreq(nrVFOA, offset);
   (* At once, not when the answer comes: the next step starts from it. *)
   Self.SetRITOffset(offset);
   Self.SendToRadio('RO;');
end;

procedure TK4Radio.RITBumpDown;
begin
   Self.StepRIT(-K4_RIT_STEP_HZ);
end;

procedure TK4Radio.RITBumpUp;
begin
   Self.StepRIT(K4_RIT_STEP_HZ);
end;

procedure TK4Radio.RITOn (whichVFO: TVFO);
begin
   Self.SendToRadio(whichVFO,'RT','1');
end;

procedure TK4Radio.RITOff (whichVFO: TVFO);
begin
   Self.SendToRadio(whichVFO,'RT','0');
end;

procedure TK4Radio.XITOn(whichVFO: TVFO);
begin
   Self.SendToRadio(whichVFO,'XT','1');
end;

procedure TK4Radio.XITOff(whichVFO: TVFO);
begin
   Self.SendToRadio(whichVFO,'XT','0');
end;

procedure TK4Radio.Split(splitOn: boolean);
begin
   { RECORD THE INTENT BEFORE SENDING.  The K4 can undo this by itself -- a mode
     change clears split as a late side effect -- so the FT arm below needs to
     know whether an incoming "split off" is the radio answering the operator or
     the radio contradicting us.  localSplitEnabled cannot answer that: it is
     what the rig SAID, which is exactly the value in dispute. }
   Self.NoteSplitCommanded(splitOn);

   if splitOn then
      begin
      Self.SendToRadio('FT1;');
      end
   else
      begin
      Self.SendToRadio('FT0;');
      end;
end;
procedure TK4Radio.SetRITFreq(whichVFO: TVFO; hz: integer);
var s: string;
begin
   if (hz > -10000) and (hz < 10000) then
      begin
      if hz >= 0 then
         begin
         s := '+';
         end
      else
         begin
         s := '-';
         end;
      (* Four digits with leading zeros: %4d wrote spaces. *)
      s := s + Format('%.4d',[Abs(hz)]);
      Self.SendToRadio('RO' + s + ';');
      end
   else
      begin
      logger.Error('[SetRITFreq] RIT frequency must be between -9999 and 9999 (%d)',[hz]);
      end;
end;

procedure TK4Radio.SetXITFreq(whichVFO: TVFO; hz: integer);
begin
   Self.SetRITFreq(whichVFO, hz); // Same on K4
end;

function TK4Radio.BandChangeQueries: string;
begin
   (* Both VFOs' state.  No IF$ -- see Connect. *)
   Result := 'BN;BN$;MD;MD$;DT;DT$;FA;FB;IF;FP;FP$;';
end;

procedure TK4Radio.VFOBumpDown(whichVFO: TVFO);
begin
   if whichVFO = nrVFOA then
      begin
      Self.SendToRadio('DN;');
      end
   else if whichVFO = nrVFOB then
      begin
      Self.SendToRadio('DNB;');
      end
   else
      begin
      logger.Warn('[TK4Radio.VFOBumpDown] Invalid vfo passed in whichVFO');
      end;
end;

procedure TK4Radio.VFOBumpUp(whichVFO: TVFO);
begin
   if whichVFO = nrVFOA then
      begin
      Self.SendToRadio('UP;');
      end
   else if whichVFO = nrVFOB then
      begin
      Self.SendToRadio('UPB;');
      end
   else
      begin
      logger.Warn('[TK4Radio.VFOBumpUp] Invalid vfo passed in whichVFO');
      end;
end;

function  TK4Radio.ToggleBand(vfo: TVFO = nrVFOA): TRadioBand;
//var newBand: TRadioBand;
begin
   //newBand := Self.priorBand;
   //Self.priorBand := Self.band;
   //Self.SetBand(newBand, vfo);
   //Result := newBand;
   logger.Warn('ToggleBand not yet implemented');
   Result := rbNone;
end;

procedure TK4Radio.SetFilter(filter: TRadioFilter; vfo: TVFO = nrVFOA);
var filterInt: integer;
begin
   // Convert TRadioFilter enum to K4 filter number (1-5)
   case filter of
      rfNarrow: filterInt := 1;
      rfMid:    filterInt := 3;
      rfWide:   filterInt := 5;
   else
      filterInt := 3;  // Default to middle filter
   end;

   if IntegerBetween(filterInt, 1, 5) then
      begin
      logger.Info('[SetFilter] Setting filter on VFO %s to %d',[VFOToString(vfo),filterInt]);
      if vfo = nrVFOA then
         begin
         Self.SendToRadio(Format('FP%d;',[filterInt]));
         end
      else if vfo = nrVFOB then
         begin
         Self.SendToRadio(Format('FP$%d;',[filterInt]));
         end;
      end
   else
      begin
      logger.error('[SetFilter] filter out of range 1..5 - %d',[filterInt]);
      end;
end;

function  TK4Radio.SetFilterHz(hz: integer; vfo: TVFO = nrVFOA): integer;
begin
   logger.Warn('SetFilterHz is not yet implemented on the K4');
   Result := 0;
end;

function TK4Radio.MemoryKeyer(mem: integer): boolean;
begin
   Result := true; // True is an error...default to that value to fail closed
   if mem = 0 then
      begin
      logger.debug('[K4-MemoryKeyer] Stopping DVK');
      Self.SendToRadio('DA0;');  // DA0; Stops all DVK activity
      Result := false;
      end
   else if IntegerBetween(mem,1,8) then
      begin
      logger.debug('[K4-MemoryKeyer] Playing memory %d',[mem]);
      Self.SendToRadio(Format('DAMP%d00000;',[mem]));  // DAMPmnnnnn; where m is mem number and nnnnn is repeat in ms (set to 00000)
      Result := false;
      end
   else
      begin
      logger.error('Memory value (%d) out of range for a K4 in MemoryKeyer',[mem]);
      Result := true;
      end;
end;

{
Type TRadioMode = (rmNone,rmCW, rmCWRev, rmLSB, rmUSB, rmFM, rmAM,
                   rmData, rmDataRev, rmFSK, rmFSKRev, rmPSK, rmPSKRev,
                   rmAFSK, rmAFSKRev);
                   }

// Helper functions
procedure TK4Radio.ProcessMsg(msg: string);
begin
   // Forward to ProcessMessage to maintain compatibility
   ProcessMessage(msg);
end;

procedure TK4Radio.ProcessMessage(sMessage: string);
var
   sCommand: string;
   sData: string;
  // sMode: string;
   hz: integer;
   i: integer;
   RITSign: integer;
   ritHz : integer;
   sDataMode: string;
   vfo: TRadioVFO;
   vfoBCommand: boolean;
   onOff: boolean;
begin
// This is called by the process that receives data on the socket - Event
// K4 messages are seperated by semi-colons (;) but each message should not have the ; as that is the ReadLn delimiter.
// This is a command that has been parsed into its parts. For example, if the radio
// sends RX;DT5;, this procedure is called once with RX; and once with DT5;
   logger.Trace('[ProcessMessage] Received from radio: (%s)',[sMessage]);
   UpdateLastValidResponse;  // Any message from the radio means it's connected
   { EXTENDED COMMANDS ARE INVISIBLE TO THE DISPATCH BELOW, which keys on the
     first TWO characters -- '#SPN368000' arrives as '#S' and matches nothing.
     That is why the radio's own span reports were being logged and dropped. }
   if (Length(sMessage) >= 5) and (sMessage[1] = '#') then
      begin
      // #SPN<n> is the MAIN pan, #SPN$<n> the sub.  This display follows main.
      if AnsiStartsText('#SPN', sMessage) and (sMessage[5] <> '$') then
         begin
         FSpectrumSpanHz := StrToIntDef(Copy(sMessage, 5, MaxInt), FSpectrumSpanHz);
         logger.Trace('[K4] radio reports spectrum span %d Hz', [FSpectrumSpanHz]);
         end;

      (* #REF, #SCL, #AR, #WFH, #WBS, #WFC, #AVG, #FPS and the
        external-monitor forms: the radio's own display settings.  Recorded
        here; the panadapter follows #WFH, #WBS and #WFC through
        SpectrumLiveDisplay.  #SPN stays above, untouched. *)
      RecordDisplayReport(sMessage);
      end;

   sCommand := AnsiLeftStr(sMessage,2);
   if AnsiMidStr(sMessage,3,1) = '$' then
      begin
      logger.trace('[ProcessMessage] VFO B message received %s',[sMessage]);
      vfoBCommand := true;
      sData := AnsiMidStr(sMessage,4,length(sMessage));
      vfo := Self.vfo[nrVFOB];
      end
   else
      begin
      logger.trace('[ProcessMessage] VFO A message received %s',[sMessage]);
      vfoBCommand := false;
      sData := AnsiMidStr(sMessage,3,length(sMessage));
      vfo := Self.vfo[nrVFOA];
      end;
   if AnsiRightStr(sData,1) = ';' then      // Remove ; at end.
      begin
      SetLength(sData,length(sData)-1);
      end;

   Case AnsiIndexText(AnsiUppercase(sCommand), ['AI','BI','BN','DT','FA','FB','FT','IF','KS','MA','MD','RT','RX','TX','XT','RO','FP','PO','TS']) of
      0: begin                                     // AI
         logger.debug('[ProcessMessage] AI command set to %s',[sData]);
         end;
      1: begin            // BI
         if sData = '1' then
            begin
            Self.bandIndependence := true;
            end;
         end;
      2: begin              // BN
         (* Re-queries on a change and writes NO band: the band comes from
           FA/FB/IF (issue #412 -- see uRadioElecraftBase). *)
         if vfoBCommand then
            begin
            Self.HandleBandReport(nrVFOB, sData);
            end
         else
            begin
            Self.HandleBandReport(nrVFOA, sData);
            end;
         end;
      3: begin             // DT
         // DT updates only the remembered data sub-mode.
         // The K4 sends DT responses even when in SSB/CW — the sub-mode register persists.
         // vfo.mode must NOT be set here; doing so would overwrite a valid SSB/CW mode.
         // The MD handler already applies vfo.datamode → vfo.mode when MD=6 arrives.
         sDataMode := AnsiLeftStr(sData,1);
         case StrToIntDef(sDataMode,-9) of
            0: vfo.datamode := rmData;
            1: vfo.datamode := rmAFSK;
            2: vfo.datamode := rmFSK;
            3: vfo.datamode := rmPSK;
            -9:logger.error('[ProcessMessage] Non-numeric passed with DT command (%s)',[sData]);
            end;
         // If currently in a data mode, sync vfo.mode with the new sub-mode.
         if vfo.mode in [rmData, rmDataRev, rmFSK, rmFSKRev, rmPSK, rmPSKRev, rmAFSK, rmAFSKRev] then
            begin
            vfo.mode := vfo.datamode;
            end;
         end;
      4: begin             // FA
         hz := StrToIntDef(AnsiLeftStr(sData,11),-9);
         if hz >= 0 then
            begin
            Self.vfo[nrVFOA].frequency := hz;
            Self.vfo[nrVFOA].band := FreqToRadioBand(hz);   // keep band in sync with frequency (see ParseIFCommand note)
            end
         else
            begin
            logger.error('[ProcessMessage] non-numeric passed in sData with FA command (%s)',[AnsiLeftStr(sData,11)]);
            end;
         end;
      5: begin             // FB
         hz := StrToIntDef(AnsiLeftStr(sData,11),-9);
         if hz >= 0 then
            begin
            Self.vfo[nrVFOB].frequency := hz;
            Self.vfo[nrVFOB].band := FreqToRadioBand(hz);   // keep band in sync with frequency (see ParseIFCommand note)
            end
         else
            begin
            logger.error('[ProcessMessage] non-numeric passed in sData with FB command (%s)',[AnsiLeftStr(sData,11)]);
            end;
         end;
      6: begin             // FT
         Self.localSplitEnabled := AnsiLeftStr(sData,1) = '1';
         logger.trace('[ProcessMessage] FT (Split) received - Split is %s - localSplitEnabled = %s',[AnsiLeftStr(sData,1),BoolToString(Self.localSplitEnabled)]);

         { THE RADIO JUST CONTRADICTED US.  A mode change clears split on this
           rig, and it does so LATE -- after the split command has been accepted
           and acknowledged -- so wire order cannot prevent it and only a
           re-assert can. HamLib carries the same workaround (rigs/kenwood/k3.c).

           Budgeted to ONE per commanded split, so an operator switching split
           off at the front panel wins, and a rig that will not go into split at
           all cannot turn this into a command loop.

           Logged at WARN, not silently: if this fires every time, the guard in
           SetFrequency has stopped doing its job and somebody should know. }
         if Self.SplitNeedsReassert(Self.localSplitEnabled) then
            begin
            logger.Warn('[ProcessMessage] radio reported split OFF after TR4W commanded it ON -- re-asserting once');
            Self.SendToRadio('FT1;');
            end;
         end;
      7: begin             (* IF -- an IF$ is dropped (issue #412) *)
         if vfoBCommand then
            begin
            Self.HandleIFReport(nrVFOB, sData);
            end
         else
            begin
            Self.HandleIFReport(nrVFOA, sData);
            end;
         end;
      8: begin             // KS
         logger.debug('Received %s in response to KS command',[sData]);
         i := StrToIntDef(AnsiLeftStr(sData,3),-1);
         if IntegerBetween(i,8,100) then
            begin
            Self.localCWSpeed := i;
            end
         else
            begin
            logger.Warn('[ProcessMessage] Invalid CW speed received in KS command (%s)',[AnsiLeftStr(sData,3)]);
            end;
         end;
      9: begin             // MA
         end;
      10:begin             // MD
         // For DATA mode (6), the sub-mode comes separately via DT response.
         // Use the already-known vfo.datamode to avoid a spurious ModeStrToMode error.
         if AnsiLeftStr(sData,1) = '6' then
            begin
            vfo.mode := vfo.datamode
            end
         else
            begin
            vfo.mode := Self.ModeStrToMode(AnsiLeftStr(sData,1),' ');
            end;
         end;
      11:begin              // RT
         vfo.RITState := AnsiLeftStr(sData,1) = '1';
         //Self.RITState := AnsiLeftStr(sData,1) = '1';
         logger.debug('[ProcessMsg] RIT Enabled is %s',[AnsiLeftStr(sData,1)]);
         end;
      12:Self.radioState := rsReceive; // RX
      13:Self.radioState := rsTransmit; // TX
      14:begin              (* XT *)
         (* XT has no '$' form (K4 reference rev D5: global, XTn;), so an XT$
           reply is undocumented and dropped, like IF$; and 'XT?' -- the K4's
           answer to XT$; -- is not "off".  Issue #412. *)
         if vfoBCommand then
            begin
            logger.debug('[ProcessMessage] XT$ reply (%s) ignored -- XT has no VFO B form', [sData]);
            end
         else if ElecraftOnOff(sData, onOff) then
            begin
            vfo.XITState := onOff;
            logger.trace('[ProcessMessage] XIT Enabled is %s',[sData]);
            end
         else
            begin
            logger.debug('[ProcessMessage] XT reply (%s) is not 0/1 -- XIT state unchanged', [sData]);
            end;
         end;
      15:begin    // RO
         RITSign := IfThen(AnsiLeftStr(sData,1) = '-',-1,1);
         {if AnsiLeftStr(sData,1) = '-' then
            begin
            RITSign := -1;
            end
         else
            begin
            RITSign := 1;
            end;}
         ritHz := StrToIntDef(AnsiMidStr(sData,2,4),99999);
         if ritHz = 99999 then
            begin
            ritHz := 0;
            logger.error('[ProcessMessage] Invalid value passed in RO command: %s',[sData]);
            end
         else
            begin
            ritHz := ritHz * ritSign;
            vfo.RITOffset := ritHz;
            vfo.XITOffset := ritHz;
            //Self.localRITOffset := ritHz;
            //Self.localXITOffset := ritHz; // Because on K4, this is the same value
            end;

         end;
      16:begin    // FP
         i := StrToIntDef(AnsiLeftStr(sData,1),-1);
         if i <> -1 then
            begin
            vfo.filter := i;
            end
         else
            begin
            logger.error('[ProcessMessage] For FP command, invalid value in sData (%s)',[sData]);
            end;
         end;
      17:begin    // PO (response to PING -- the full token is PONG;)
         // The K4 server drops clients that send nothing for 10 s.
         // We send PING; at 1 Hz from PollRadioState in network mode
         // (see Connect's network branch and Issue #897).  PONG; is
         // the documented response.  Nothing to do here: the call to
         // UpdateLastValidResponse at the top of ProcessMessage has
         // already refreshed the inbound watchdog, which is the only
         // state PONG carries.  Explicit case branch (rather than a
         // fall-through) so future maintainers can see that PONG is
         // an expected message and is handled, not ignored by accident.
         logger.Trace('[ProcessMessage] PONG keep-alive response');
         end;
      18:begin    // TS -- TX test mode; see AskTXTest
         // Compared as text: SysUtils.StrToIntDef takes an AnsiString in FPC
         // 3.2.2, so converting would narrow the native string for nothing.
         if Copy(sData, 1, 1) = '0' then
            begin
            Self.SetTXInhibited(False, '');
            end
         else if Copy(sData, 1, 1) = '1' then
            begin
            Self.SetTXInhibited(True, ELECRAFT_TX_TEST_REASON);
            end
         else
            begin
            // Neither documented value: say so and leave the state alone,
            // rather than guess which way an unknown answer leans.
            logger.Warn('[ProcessMessage] TS (TX test) with an undocumented value (%s) -- ignored',[sData]);
            end;
         end;
   end; // of case
   if firstProcessMessage then
      begin
      firstProcessMessage := false;
      Initialize;
      end;
end;

procedure TK4Radio.PollRadioState;
begin
   if Self.UsesSerialLink then
      begin
      // IF gives VFO A freq + mode + RIT/XIT/split/TX state in one response.
      // FB gives VFO B frequency.
      //
      // With auto-info on, FB is PUSHED on every change -- including a VFO B
      // change made while the radio is transmitting -- so asking for it costs
      // a command and buys nothing.  IF is still asked for, because auto-info
      // never reports a T/R transition (see Connect), and because it doubles
      // as a re-sync: a push lost to a buffer overrun or a reconnect cannot
      // leave the display stale indefinitely.
      //
      // COUPLED DELIBERATELY: the poll may only be cut BECAUSE auto-info is
      // supplying the rest.  Turning AI off must restore the full poll, or the
      // display silently stops tracking VFO B.
      if FAutoInfoLevel > 0 then
         begin
         Self.SendToRadio('IF;');
         end
      else
         begin
         Self.SendToRadio('IF;FB;');
         end;
      end
   else
      begin
      // Network: AI5 already pushes state changes; just keep the
      // connection alive.  PING; is the documented keep-alive
      // command (Issue #897, K4 Programmer's Reference).  The K4
      // server drops clients that go silent for 10 s, so we send
      // PING; at 1 Hz from Connect's pollingInterval.
      Self.SendToRadio('PING;');
      end;

   // See AskTXTest.  On its own clock, so the IF; above keeps its cadence.
   if Self.UsesSerialLink then
      begin
      AskTXTestIfDue;
      end;
end;

procedure TK4Radio.SetAIMode(i: integer);
begin
   Self.SendToRadio(Format('AI%d;',[i]));
end;

procedure TK4Radio.ApplyAutoInfoLevel(level: integer);
begin
   // SERIAL ONLY, AND THE STORED VALUE IS IGNORED ON THE NETWORK.
   //
   // The two transports are not two settings of one thing, and unifying them
   // would break the path that already works:
   //
   //   NETWORK is AI5, always, set on every connect.  A K4 network session
   //   ALWAYS starts at AI0 (K4 manual, NY4I), so the level is a property of
   //   the connection rather than of the radio -- it cannot be left behind and
   //   there is nothing to restore.  It is also not the operator's to choose:
   //   the network path has no poll to fall back on (PollRadioState sends only
   //   the PING; keep-alive), so an operator who set 0 here would get a radio
   //   that reports nothing at all.  Hence: stored, but never read on network.
   //
   //   SERIAL is the opposite in every respect.  It has a working poll to fall
   //   back on, so 0 is a legitimate answer, and the setting PERSISTS ON THE
   //   RADIO across a disconnect -- which is why Disconnect exists below.
   //
   // A NEGATIVE LEVEL MEANS "YOU DECIDE", AND SERIAL SAYS 2.  Same answer as
   // TElecraftSerial gives the K2/K3/KX3, reached independently rather than by
   // inheriting it: this radio is deliberately not a TElecraftSerial, and the
   // K4 is the one Elecraft where the same field means something different on
   // each transport.  Zero remains the operator saying OFF, which is a
   // different answer from not having chosen.
   if level < 0 then
      begin
      FAutoInfoLevel := 2;
      end
   else
      begin
      FAutoInfoLevel := level;
      end;

   // Stored, not sent.  Connect and Initialize send it at the point in the
   // sequence where the port is actually open; sending here would race it.
   if Self.UsesSerialLink then
      begin
      logger.Debug('[ApplyAutoInfoLevel] serial: requested %d -> auto-info %d%s',
         [level, FAutoInfoLevel,
          IfThen(FAutoInfoLevel > 0, ' -- polling reduced to IF;', ' -- full poll')]);
      end
   else
      begin
      logger.Debug('[ApplyAutoInfoLevel] network: requested %d IGNORED -- ' +
                   'the network path is AI5 per connection', [level]);
      end;
end;

procedure TK4Radio.Disconnect;
begin
   // LEAVE THE RADIO AS WE FOUND IT -- SERIAL ONLY.
   //
   // Auto-info on the serial side is a setting we make ON THE RADIO and it
   // outlives us: measured on a K3S, which still answered AI2; after the port
   // was closed for two seconds and reopened.  Whatever opens the port next --
   // the next TR4W run, WSJT-X in CAT mode, a terminal -- then meets a radio
   // talking unprompted, and a program that cannot tell an unsolicited push
   // from its own reply mis-paces itself badly.  That is measured, not feared:
   // a paced IF; poll collapsed from ~100 ms to 2953 ms purely because the rig
   // was still in AI2 from a previous session (NY4I, 2026-08-09).
   //
   // The network path needs none of this.  Its AI5 dies with the socket.
   //
   // Best effort, and quiet about failing: by the time this runs the radio may
   // already be gone, which is not worth an error on the way out.
   if Self.UsesSerialLink and (FAutoInfoLevel > 0) then
      begin
      try
         logger.Debug('[Disconnect] serial: restoring auto-info to 0');
         Self.SetAIMode(0);
      except
         // The port may already be closed.  Nothing to do and nothing to say.
      end;
      end;

   (* THE PAN FOLLOWS THE CAT LINK (issue #456).  A CAT link dropped for
     silence (MaintainKeepAlive, polling thread) means the cable is probably
     gone, so the panadapter socket is held closed until Connect resumes it.
     Sets a flag only: no join, nothing freed, safe from any thread. *)
   if not Self.UsesSerialLink then
      begin
      Self.SetSpectrumLinkHeld(True);
      end;
   inherited Disconnect;
end;

procedure TK4Radio.Initialize;
begin
   // Now rigLabel is set by LOGRADIO — reinitialize logger with the radio's identity.
   // Inherits root appender and format; category name appears in every log line.
   if Self.rigLabel <> '' then
      begin
      logger := TLogLogger.GetLogger('TR4WDebugLog.K4-' + Self.rigLabel)
      end
   else
      begin
      logger := TLogLogger.GetLogger('TR4WDebugLog.K4-Radio');
      end;

   // Serial takes the operator's level (default 2, set by ApplyAutoInfoLevel).
   // NOT 5: AI5 is the K4's network-side firehose and would flood a serial
   // port.  Network is always 5 and is not the operator's to change.
   if Self.UsesSerialLink then
      begin
      Self.SetAIMode(FAutoInfoLevel)
      end
   else
      begin
      Self.SetAIMode(5);
      end;
   logger.debug('[TK4Radio.Initialize] Sending KS;BN;RT;XT;RO;FT;ID;MD;DT$;IF;FP; to radio');
   Self.SendToRadio('KS;BN;RT;XT;RO;FT;ID;MD;DT;IF;FP;');
   Self.SendToRadio('BN$;RT$;RO$;MD$;DT$;FP$;');   (* no IF$ or XT$ -- see Connect *)
end;

procedure TK4Radio.SendToRadio(whichVFO: TVFO; sCmd: string; sData: string);
begin
   if whichVFO = nrVFOB then
      begin
      Inherited SendToRadio(Format('%s$%s;',[sCmd,sData]));
      end
   else if whichVFO = nrVFOA then
      begin
      Inherited SendToRadio(Format('%s%s;',[sCmd,sData]));
      end
   else
      begin
      logger.error('[SendToRadio] Invalid VFO passed for command %s - data = %s',[sCmd, sData]);
      end;

end;

function TK4Radio.ModeTypeToInteger(mode: TRadioMode; var dataModeInt: integer): integer; // This converts the class mode to the K4 mode MD command
begin
   Result := -1;
   dataModeInt := -1; // So we do not mislead the caller since DATA A is 0.
   case mode of
      rmNone: Result := 0;
      rmCW: Result := 3;
      rmCWRev: Result := 7;
      rmLSB: Result := 1;
      rmUSB: Result := 2;
      rmFM: Result := 4;
      rmAM: Result := 5;
      rmData:
         begin
         Result := 6;
         dataModeInt := 0;
         end;
      rmDataRev:
         begin
         Result := 9;
         dataModeInt := 0;
         end;
      rmFSK:
         begin
         Result := 6;
         dataModeInt := 2;
         end;
      rmFSKRev:
         begin
         Result := 6;
         dataModeInt := 2;
         end;
      rmPSK:
         begin
         Result := 6;
         dataModeInt := 3;
         end;
      rmPSKRev:
         begin
         Result := 9;
         dataModeInt := 3;
         end;
      rmAFSK:
         begin
         Result := 6;
         dataModeInt := 1;
         end;
      rmAFSKRev:
         begin
         Result := 9;
         dataModeInt := 1;
         end;
      end;

end;

{
// Not called for some reason - But reserve for future use
function TK4Radio.IsDataMode(mode: TRadioMode): boolean;
begin
   Result := mode in [rmData,rmDataRev];
end;
}


procedure TK4Radio.SelectOperatingVFO(rxVFOIsB: boolean);
begin
   // DELIBERATELY NOTHING.  The K4 uses the SWAP VFO model: A and B exchange
   // contents, so VFO A is always the operating VFO.  Telling it to switch --
   // which is right on a K3 -- would fight the radio.
   //
   // This one override is the entire difference between the K3's handling of an
   // IF response and the K4's; see TElecraftRadio.ParseIFCommand.
end;

// NAMED unit-level constructors, not anonymous functions.  None of these
// captured anything, so the anonymous form bought nothing and cost a
// closure-capable compiler; TRadioCtor is a plain procedure pointer now.
function CreateK4: TFactoryRadioBase;
begin
   Result := TK4Radio.Create;
end;

initialization
  RegisterRadio(K4,
     CreateK4,
     'Elecraft K4', [rlSerial, rlNetwork], 9200, DiscoverK4Radios,
     // 1 stop bit: Elecraft serial is 8N1 (NY4I 2026-07-30) -- see uRadioElecraftK2.
     SerialParams(38400, 8, PARITY_NONE, 1)
     ,
     2047
     );
  (* Serial only: a network session needs its own level (ApplyAutoInfoLevel). *)
  MarkAutoInfoLevel(K4, [rlSerial]);


end.
