unit uRadioFlexAPI;
{$I ..\tr4w.inc}

{
  SmartSDR Ethernet API driver (TCP 4992) -- one of TWO Flex protocol drivers.

    uRadioFlexAPI (this unit)  TCP 4992          SmartSDR Ethernet API
    uRadioFlexCAT              serial / TCP 5002 CAT: Kenwood 2-char + Flex ZZxx

  These are different PROTOCOLS, not one protocol on two pipes, which is why Flex
  is the only radio in the tree registered with two constructors.  See the header
  of uRadioFlexCAT.pas and docs/ADDING_A_RADIO.md.

  Covers FLEX-6300, 6400, 6600, 6700, 6800 and Aurora — all use the same SmartSDR TCP/IP API.

  Protocol:
    - TCP to port 4992, CRLF-terminated lines.
    - Radio initiates: sends V (version), H (client handle), M (message) before client speaks.
    - Client sends subscriptions once the H line is received.
    - All state is pushed unsolicited; no state polling.  The one thing sent
      on a clock is the keep-alive `ping` (issue 6), which exists so that a
      radio that has died without closing TCP is noticed -- see
      FLEX_PING_COMMAND and TFactoryRadioBase.MaintainKeepAlive.
    - Commands:  C<seq>|<command>CRLF
    - Responses: R<seq>|<result>|<data>   (result=0 is OK)
    - Status:    S<handle>|<type> key=value...

  VFO mapping:
    VFO A (nrVFOA) = slice 0 (primary RX slice)
    VFO B (nrVFOB) = slice 1 (split TX slice)
    The RECEIVE VFO is whichever of the two the radio reports active=1
    (issue 259) -- see ProcessSliceStatus and SplitTransmitVFO.

  Known limitations:
    - CW injection is not supported via TCP; use the radio's hardware keyer jack.
    - Split mode: slice set 0 tx=0 + slice set 1 tx=1. Slice 1 must exist (SmartSDR creates it).
}

interface

uses
   uFactoryRadioBase, uRadioSendQueue, uRadioBand, StrUtils, SysUtils, Log4D, uCWFraming;

const
   (* THE KEEP-ALIVE (issue 6) -- TR4W-SIDE DETECTION ONLY.

     `ping` is sent as an ordinary command (C<seq>|ping) once a second after
     the handshake; the radio answers R<seq>|0|..., and ANY line received
     restarts the silence clock.  After FLEX_LINK_SILENCE_LIMIT_MS of nothing,
     the base drops the link and the poller reconnects with back-off.

     PROVENANCE, AND WHAT IS NOT VERIFIED.  The spelling `ping`, the 1 s
     cadence and `keepalive enable` are taken from AetherSDR
     (c:\projects\AetherSDR, src/models/RadioModel.cpp: sendCmd("ping") on a
     1000 ms timer, force-disconnect after PING_MISS_DISCONNECT = 5 misses,
     15 on a poor link, plus a 5 s grace while a Multi-Flex client connects).
     That is a third-party SmartSDR client, NOT Flex's own documentation, and
     no Flex has been on the bench for this: whether the radio answers `ping`
     while `keepalive disable` is in force is docs/BENCH_QUEUE.md's question.

     10 s, NOT AetherSDR's 5: a false drop here costs a reconnect and a full
     resubscribe in the middle of a contest, and the clock is any traffic, so
     the radio's own status pushes count too.  10 s sits between AetherSDR's
     normal (5) and poor-link (15) thresholds.

     `keepalive disable` IS STILL SENT (NY4I agreed, issue 6): with it enabled
     the RADIO drops a client whose pings stop, so any stall in TR4W's poller
     would become a disconnect mid-contest.  Switch only after a bench. *)
   FLEX_PING_COMMAND          = 'ping';
   FLEX_PING_INTERVAL_MS      = 1000;
   FLEX_LINK_SILENCE_LIMIT_MS = 10000;

type TFlexAPI = class(TFactoryRadioBase)
   private
      FCmdSeq:        integer;   // Monotonically-increasing command sequence counter (C<n>|)
      FClientHandle:  string;    // Hex handle assigned by radio in 'H<hex>' line
      FPanHandle:     string;    // Panadapter handle from slice 0 status (for band changes)
      FHandshakeDone: boolean;   // True once H line received and subscriptions have been sent
      FSlice0TX:      boolean;   // True when slice 0 is the current TX slice
      FSlice1TX:      boolean;   // True when slice 1 is the current TX slice
      FSlice0Valid:   boolean;   // True once slice 0 is confirmed in-use; False on in_use=0
      FSlice1Exists:  boolean;   // True once a slice 1 status push has been received
      FCWBuffer:      string;    // Accumulates characters until SendCW flushes them

      function  NextSeq: integer;
      procedure SendFlexCmd(cmd: string; aKind: TSendKind = skOther);
      // The wire line for a command, sequence number included -- SendFlexCmd
      // sends it, and a stop hands it to SendStopToRadio (issue #99).
      function  FlexCmdLine(const cmd: string): string;
      function  SplitDelimiter(const s: string; delimiter: Char; index: integer): string;
      function  FlexModeToRadioMode(const sMode: string): TRadioMode;
      function  RadioModeToFlexMode(mode: TRadioMode): string;
      function  SliceForVFO(whichVFO: TVFO): integer;
      procedure ParseResponseLine(const line: string);
      procedure ParseStatusLine(const line: string);
      procedure ProcessSliceStatus(const payload: string);
      procedure ProcessInterlockStatus(const payload: string);
      procedure ProcessTransmitStatus(const payload: string);
      procedure SendSubscriptions;
      // Issue 259: the VFO whose slice is transmitting, and split = that VFO
      // is not the receive (active) VFO.
      function  TransmitVFO: TVFO;
      procedure RecomputeSplit;

   protected
      function  GetIsOperational: boolean; override;
      // Issue 6: `ping`, once the handshake is done (polling thread).
      procedure SendKeepAlive; override;

   public
      constructor Create;
      function  Connect: integer; override;
      procedure ProcessMsg(msg: string); override;
      procedure SendToRadio(whichVFO: TVFO; sCmd: string; sData: string); overload; override;
      procedure Transmit; override;
      procedure Receive; override;
      procedure BufferCW(cwChars: string); override;
      procedure SendCW; override;
      procedure StopCW; override;
   procedure DeclareCWProsigns; override;
      // True: this transport keys CW itself (cwx send / cwx clear).
      function CWIsFactoryOwned: Boolean; override;
      procedure SetFrequency(freq: longint; vfo: TVFO; mode: TRadioMode); override;
      procedure SetMode(mode: TRadioMode; vfo: TVFO = nrVFOA); override;
      function  ToggleMode(vfo: TVFO = nrVFOA): TRadioMode; override;
      procedure SetCWSpeed(speed: integer); override;
      procedure RITClear(whichVFO: TVFO); override;
      procedure XITClear(whichVFO: TVFO); override;
      procedure RITBumpDown; override;
      procedure RITBumpUp; override;
      procedure RITOn(whichVFO: TVFO); override;
      procedure RITOff(whichVFO: TVFO); override;
      procedure XITOn(whichVFO: TVFO); override;
      procedure XITOff(whichVFO: TVFO); override;
      procedure Split(splitOn: boolean); override;
      // Issue 259: split transmits on the slice the operator is NOT receiving on.
      function  SplitTransmitVFO: TVFO; override;
      procedure SplitTransmittingOn(txVFO: TVFO); override;
      procedure SetRITFreq(whichVFO: TVFO; hz: integer); override;
      procedure SetXITFreq(whichVFO: TVFO; hz: integer); override;
      procedure SetBand(band: TRadioBand; vfo: TVFO = nrVFOA); override;
      function  ToggleBand(vfo: TVFO = nrVFOA): TRadioBand; override;
      procedure SetFilter(filter: TRadioFilter; vfo: TVFO = nrVFOA); override;
      function  SetFilterHz(hz: integer; vfo: TVFO = nrVFOA): integer; override;
      function  MemoryKeyer(mem: integer): boolean; override;
      procedure VFOBumpDown(whichVFO: TVFO); override;
      procedure VFOBumpUp(whichVFO: TVFO); override;
   end;

implementation

uses uRadioRegistry, VC,   // not MainUnit: the logger is a field, see uRadioElecraftK4
   uFlexRadioUtils;        // FlexParseKeyValue -- the one key=value parser

// ---------------------------------------------------------------------------

constructor TFlexAPI.Create;
begin
   inherited Create(ProcessMsg);
   requiresPolling   := False;
   autoUpdateCommand := '';
   pollingInterval   := 0;
   FCmdSeq           := 0;
   FClientHandle     := '';
   FPanHandle        := '';
   FHandshakeDone    := False;
   FSlice0TX         := True;
   FSlice1TX         := False;
   FSlice0Valid      := False;
   FSlice1Exists     := False;
   FCWBuffer         := '';
   // Capabilities from LOGRADIO's RadioSupports* lists.  These say what the
   // RADIO can do; the operator's config setting says what they WANT.  Both
   // are required -- a user can enable CW-by-CAT on a radio that cannot do it.
   FCapabilities.Flags := FCapabilities.Flags + [rcCWByCAT, rcCWSpeedSync];
   // ---- CW-by-CAT framing --------------------------------------------------
   // The SmartSDR Ethernet API keys with `cwx send`, which has no length limit
   // and no padding requirement -- so no chunking and no fill.  (The serial/CAT
   // side of the same radio is TFlexCAT and DOES pad; see the note there.)
   // Prosign dialect is still Kenwood: cwx carries the same substituted
   // characters the KY path uses, which is what the legacy code did for FLEX on
   // both transports.
   FCapabilities.CWFrame := CWFrameRule(0, False);
   // ---- Keep-alive and silence detection (issue 6) ---------------------------
   // See FLEX_PING_COMMAND.  The base acts on these; it never asks the model.
   FCapabilities.KeepAliveIntervalMs := FLEX_PING_INTERVAL_MS;
   FCapabilities.LinkSilenceLimitMs  := FLEX_LINK_SILENCE_LIMIT_MS;
end;

procedure TFlexAPI.SendKeepAlive;
begin
   (* Not before the H line: the radio speaks first (V, H), and a command
     ahead of the handshake is not what the protocol expects.  The silence
     clock still runs, so a radio that never completes the handshake is
     dropped and retried too. *)
   if not FHandshakeDone then
      begin
      Exit;
      end;
   SendFlexCmd(FLEX_PING_COMMAND);
end;

function TFlexAPI.Connect: integer;
begin
   // Reset handshake state on every connect so reconnection works cleanly.
   Self.readTerminator := #10;   // Indy ReadLn stops at LF; ProcessMsg trims trailing CR
   FHandshakeDone      := False;
   FClientHandle       := '';
   FPanHandle          := '';
   FSlice0Valid        := False;
   FSlice1Exists       := False;
   FCmdSeq             := 0;
   // A new link has reported no active slice yet: receive on A until it does.
   Self.SetActiveVFO(nrVFOA);
   Result := inherited Connect;
   // Do NOT send subscriptions here; the radio sends V/H/M lines first and
   // subscriptions are sent from ProcessMsg once the H line arrives.
   if Self.IsConnected then
      begin
      logger.trace('[FlexAPI.Connect] TCP connected to %s:%d — awaiting radio handshake',
                  [Self.radioAddress, Self.radioPort]);
      end;
end;

// ---------------------------------------------------------------------------
// SplitDelimiter — emulates TStringList with StrictDelimiter=True.
//
// MIGRATION NOTE (Delphi 7 → Delphi 2006+):
//   TStringList.StrictDelimiter was introduced in Delphi 2006.
//   This helper exists only because Delphi 7 lacks it.
//   When upgrading the compiler, replace calls to SplitDelimiter(s, '|', n)
//   with a TStringList using StrictDelimiter := True and Delimiter := '|'.
//
// Returns the Nth (0-based) field of <s> split by <delimiter>.
// Returns '' if the field index is out of range.
// ---------------------------------------------------------------------------
function TFlexAPI.SplitDelimiter(const s: string; delimiter: Char; index: integer): string;
var
   current:  integer;
   startPos: integer;
   endPos:   integer;
begin
   Result   := '';
   current  := 0;
   startPos := 1;
   endPos   := 1;
   while endPos <= Length(s) do
      begin
      if s[endPos] = delimiter then
         begin
         if current = index then
            begin
            Result := Copy(s, startPos, endPos - startPos);
            Exit;
            end;
         Inc(current);
         startPos := endPos + 1;
         end;
      Inc(endPos);
      end;
   // Last field has no trailing delimiter
   if current = index then
      begin
      Result := Copy(s, startPos, Length(s) - startPos + 1);
      end;
end;

// ---------------------------------------------------------------------------
// KEY=VALUE PARSING IS uFlexRadioUtils.FlexParseKeyValue (issue 259).  This
// unit had its own ParseKeyValue, a copy that had DRIFTED: it searched a bare
// Pos(key + '='), so a key inside a longer one -- 'mode=' inside
// 'fm_tone_mode=', 'active=' inside any '..._active=' -- was read as the
// shorter.  The tested utility already matched the key whole ('retx=0 tx=1'
// is pinned in uTestFlexRadioUtils), so the copy is deleted, not fixed.
// ---------------------------------------------------------------------------

function TFlexAPI.NextSeq: integer;
begin
   (* THREE THREADS ASK FOR A SEQUENCE NUMBER: the main thread (operator
     commands), the reading thread (SendSubscriptions, on the H line) and the
     polling thread (the issue-6 ping).  The old comment said "main thread
     only", which had stopped being true when the subscriptions moved to the
     H line.  An atomic increment, so two commands can never share a number.
     Connect's reset to 0 runs on the polling thread before the link is up. *)
   Result := InterlockedIncrement(FCmdSeq);
end;

function TFlexAPI.FlexCmdLine(const cmd: string): string;
begin
   Result := Format('C%d|%s', [NextSeq, cmd]);
end;

procedure TFlexAPI.SendFlexCmd(cmd: string; aKind: TSendKind);
var
   fullCmd: string;
begin
   fullCmd := FlexCmdLine(cmd);
   logger.trace('[FlexAPI TX] %s', [fullCmd]);
   (* Self, not inherited: TFlexAPI does not override SendToRadio(s), so this
     lands on the same base routine -- and a test probe that does override it
     captures the lines (uTestFlexAPISplit).  A command that means something to
     the queue (CW text, a key-up) says so through QueueToRadio. *)
   if aKind = skOther then
      begin
      Self.SendToRadio(fullCmd);
      end
   else
      begin
      Self.QueueToRadio(fullCmd, aKind);
      end;
end;

function TFlexAPI.SliceForVFO(whichVFO: TVFO): integer;
begin
   case whichVFO of
      nrVFOA: Result := 0;
      nrVFOB: Result := 1;
   else
      begin
      logger.Error('[FlexAPI.SliceForVFO] Unknown VFO ordinal %d — defaulting to slice 0',
                   [Ord(whichVFO)]);
      Result := 0;
      end;
   end;
end;

// ---------------------------------------------------------------------------

procedure TFlexAPI.SendSubscriptions;
begin
   logger.trace('[FlexAPI] Sending subscription sequence');
   // sub slice all: frequency, mode, RIT/XIT, split — core VFO state
   // sub tx all:    TX/interlock status (transmitting, PTT)
   // keepalive disable: prevents the radio from disconnecting us on a keepalive timeout
   // Deliberately omitted:
   //   sub pan all  — panadapter/display data; the pan handle we need for SetBand
   //                  is included in the slice status (pan= key), so this is redundant
   //   sub spot all — DX spots handled by TR4W's own cluster connection
   //   client udpport — we do not consume VITA-49 UDP streams
   //   info / meter list — not used by TR4W
   SendFlexCmd('sub slice all');
   SendFlexCmd('sub tx all');
   // keepalive disable: radio will not enforce a ping timeout.  TR4W pings
   // anyway and detects silence itself (issue 6, FLEX_PING_COMMAND); switching
   // to `keepalive enable` waits for a bench.
   SendFlexCmd('keepalive disable');
end;

// ---------------------------------------------------------------------------
// ProcessMsg: main entry point called by the reading thread for each received line.
// ---------------------------------------------------------------------------
procedure TFlexAPI.ProcessMsg(msg: string);
var
   line:   string;
   prefix: Char;
begin
   UpdateLastValidResponse;  // Must be first — prevents spurious 5-second disconnect timeout

   line := TrimRight(msg);   // Strip trailing CR left by ReadLn(#10)
   if Length(line) = 0 then
      begin
      Exit;
      end;

   logger.Trace('[FlexAPI.ProcessMsg] RX: (%s)', [line]);

   prefix := line[1];
   case prefix of
      'V':
         begin
         // V1.4.0.0 — radio firmware version
         logger.trace('[FlexAPI] Radio firmware: %s', [line]);
         end;

      'H':
         begin
         // H<hex> — client handle assigned by the radio
         FClientHandle := Copy(line, 2, Length(line) - 1);
         logger.trace('[FlexAPI] Client handle: %s', [FClientHandle]);
         if not FHandshakeDone then
            begin
            FHandshakeDone := True;
            SendSubscriptions;
            end;
         end;

      'M':
         begin
         // M<code>|<text> — informational message from radio
         logger.trace('[FlexAPI] Server message: %s', [line]);
         end;

      'R':
         begin
         // R<seq>|<result>|<data> — command response (result=0 is OK)
         ParseResponseLine(line);
         end;

      'S':
         begin
         // S<handle>|<type> key=value... — unsolicited status push
         ParseStatusLine(line);
         end;

   else
      begin
      logger.Warn('[FlexAPI.ProcessMsg] Unrecognised message prefix "%s": %s',
                  [prefix, line]);
      end;
   end;
end;

procedure TFlexAPI.ParseResponseLine(const line: string);
var
   resultStr: string;
   resultInt: integer;
begin
   // Format: R<seq>|<result>|<optional data>
   resultStr := SplitDelimiter(line, '|', 1);
   resultInt := StrToIntDef(resultStr, -1);
   if resultInt <> 0 then
      begin
      logger.Debug('[FlexAPI] Command error response: %s', [line]);
      end;
end;

procedure TFlexAPI.ParseStatusLine(const line: string);
var
   payload:  string;
   typeWord: string;
   spacePos: integer;
begin
   // Format: S<handle>|<type> <key=value...>
   payload := SplitDelimiter(line, '|', 1);
   if payload = '' then
      begin
      logger.Warn('[FlexAPI.ParseStatusLine] Missing payload in S-line: %s', [line]);
      Exit;
      end;

   spacePos := Pos(' ', payload);
   if spacePos = 0 then
      begin
      typeWord := payload;
      payload  := '';
      end
   else
      begin
      typeWord := Copy(payload, 1, spacePos - 1);
      payload  := Copy(payload, spacePos + 1, Length(payload) - spacePos);
      end;

   if typeWord = 'slice' then
      begin
      ProcessSliceStatus(payload);
      end
   else if typeWord = 'interlock' then
      begin
      ProcessInterlockStatus(payload);
      end
   else if typeWord = 'transmit' then
      begin
      ProcessTransmitStatus(payload);
      end
   else
      begin
      logger.Debug('[FlexAPI.ParseStatusLine] Ignoring status type: %s', [typeWord]);
      end;
end;

function TFlexAPI.GetIsOperational: boolean;
begin
   // Flex is operational only when slice 0 is valid (in_use=1).
   // TCP may be connected while SmartSDR is gone and slices have been torn down.
   Result := FSlice0Valid;
end;

procedure TFlexAPI.ProcessSliceStatus(const payload: string);
var
   sliceNumStr: string;
   sliceNum:    integer;
   whichVFO:    TVFO;
   vfoObj:      TRadioVFO;
   freqStr:     string;
   modeStr:     string;
   ritOnStr:    string;
   ritFreqStr:  string;
   xitOnStr:    string;
   xitFreqStr:  string;
   txStr:       string;
   activeStr:   string;
   panStr:      string;
   mhzInt:      integer;
   mhzFrac:     integer;
   dotPos:      integer;
   fracStr:     string;
   freqHz:      integer;
   parsedMode:  TRadioMode;
begin
   // Payload: '<sliceNum> RF_frequency=<mhz> mode=<m> rit_on=<0/1> ...'
   sliceNumStr := SplitDelimiter(payload, ' ', 0);
   sliceNum    := StrToIntDef(sliceNumStr, -1);

   if sliceNum = 0 then
      begin
      whichVFO := nrVFOA;
      // Track slice 0 validity — when SmartSDR closes, it pushes in_use=0.
      // IsOperational returns FSlice0Valid; the polling loop uses this to set
      // the alert color even though the TCP connection is still up.
      if FlexParseKeyValue(payload, 'in_use') = '0' then
         begin
         if FSlice0Valid then
            begin
            FSlice0Valid := False;
            logger.trace('[FlexAPI] Slice 0 removed (in_use=0) — radio not operational');
            end;
         Exit;
         end;
      if not FSlice0Valid then
         begin
         FSlice0Valid := True;
         logger.TRACE('[FlexAPI] Slice 0 confirmed in-use — radio operational');
         end;
      end
   else if sliceNum = 1 then
      begin
      whichVFO := nrVFOB;
      // If slice 1 is being removed (SmartSDR closed it), clear split state and exit.
      // The radio pushes 'in_use=0' when a slice is deallocated.
      if FlexParseKeyValue(payload, 'in_use') = '0' then
         begin
         if FSlice1Exists then
            begin
            FSlice1Exists          := False;
            FSlice1TX              := False;
            FSlice0TX              := True;
            Self.localSplitEnabled := False;
            Self.vfo[nrVFOB].frequency := 0;
            Self.vfo[nrVFOB].band      := rbNone;
            // A removed slice cannot be the one receiving (issue 259).
            Self.SetActiveVFO(nrVFOA);
            logger.trace('[FlexAPI] Slice 1 removed — split cleared, VFO B reset');
            end;
         Exit;
         end;
      if not FSlice1Exists then
         begin
         FSlice1Exists := True;
         logger.trace('[FlexAPI] Slice 1 detected — split available');
         end;
      end
   else
      begin
      // Slices 2+ are used in advanced multi-slice setups; ignore silently
      logger.Debug('[FlexAPI.ProcessSliceStatus] Ignoring slice %d (only 0 and 1 handled)',
                   [sliceNum]);
      Exit;
      end;

   vfoObj := Self.vfo[whichVFO];

   // Frequency — Flex sends MHz with 6 decimal places, e.g. '14.156400'.
   // Use integer arithmetic to avoid locale decimal separator issues.
   freqStr := FlexParseKeyValue(payload, 'RF_frequency');
   if freqStr <> '' then
      begin
      dotPos := Pos('.', freqStr);
      if dotPos > 0 then
         begin
         mhzInt  := StrToIntDef(Copy(freqStr, 1, dotPos - 1), -1);
         fracStr := Copy(freqStr, dotPos + 1, 6);
         while Length(fracStr) < 6 do
            begin
            fracStr := fracStr + '0';
            end;
         mhzFrac := StrToIntDef(fracStr, -1);
         if (mhzInt >= 0) and (mhzFrac >= 0) then
            begin
            freqHz           := (mhzInt * 1000000) + mhzFrac;
            logger.trace('[FlexAPI] RF_frequency push: slice %d → %d Hz', [sliceNum, freqHz]);
            vfoObj.frequency := freqHz;
            vfoObj.band      := FreqToRadioBand(freqHz);
            end
         else
            begin
            logger.Warn('[FlexAPI.ProcessSliceStatus] Bad RF_frequency value: %s', [freqStr]);
            end;
         end
      else
         begin
         logger.Warn('[FlexAPI.ProcessSliceStatus] RF_frequency missing decimal: %s', [freqStr]);
         end;
      end;

   // Mode — only store if a real mode was returned; OFF/unknown returns rmNone
   // and must not overwrite the last good mode (OFF is a transient slice state)
   modeStr := FlexParseKeyValue(payload, 'mode');
   if modeStr <> '' then
      begin
      parsedMode := FlexModeToRadioMode(modeStr);
      if parsedMode <> rmNone then
         begin
         vfoObj.mode := parsedMode;
         end;
      end;

   // RIT
   ritOnStr := FlexParseKeyValue(payload, 'rit_on');
   if ritOnStr <> '' then
      begin
      vfoObj.RITState := ritOnStr = '1';
      end;

   ritFreqStr := FlexParseKeyValue(payload, 'rit_freq');
   if ritFreqStr <> '' then
      begin
      vfoObj.RITOffset := StrToIntDef(ritFreqStr, 0);
      end;

   // XIT
   xitOnStr := FlexParseKeyValue(payload, 'xit_on');
   if xitOnStr <> '' then
      begin
      vfoObj.XITState := xitOnStr = '1';
      end;

   xitFreqStr := FlexParseKeyValue(payload, 'xit_freq');
   if xitFreqStr <> '' then
      begin
      vfoObj.XITOffset := StrToIntDef(xitFreqStr, 0);
      end;

   // TX assignment — tracks which slice is transmitting for split detection
   txStr := FlexParseKeyValue(payload, 'tx');
   if txStr <> '' then
      begin
      if sliceNum = 0 then
         begin
         FSlice0TX := txStr = '1';
         end
      else
         begin
         FSlice1TX := txStr = '1';
         // When slice 1 loses TX, TX must be returning to slice 0.
         // FSlice0TX may be stale (e.g. split was enabled externally via SmartSDR
         // without TR4W setting FSlice0TX := False), so force it here.
         if not FSlice1TX then
            begin
            FSlice0TX := True;
            end;
         end;
      RecomputeSplit;
      end;

   // ACTIVE SLICE = THE RECEIVE VFO (issue 259).  SmartSDR marks the slice the
   // operator is working with active=1 (a real line: Hamlib's
   // rigs/flexradio/smartsdr.c quotes "slice 0 in_use=1 ... tx=1 active=1").
   // Only a 1 moves it: the radio clears the old slice and sets the new one in
   // separate pushes, in no promised order, and acting on a 0 would let the
   // order decide.  Slices 2+ returned above, so a third slice made active
   // leaves the last of A/B standing.
   activeStr := FlexParseKeyValue(payload, 'active');
   if activeStr = '1' then
      begin
      if Self.GetActiveVFO <> whichVFO then
         begin
         logger.trace('[FlexAPI] Slice %d active — receive VFO is %s',
                      [sliceNum, VFOToString(whichVFO)]);
         end;
      Self.SetActiveVFO(whichVFO);
      RecomputeSplit;
      end;

   // Pan handle (slice 0 only) — required for SetBand
   if sliceNum = 0 then
      begin
      panStr := FlexParseKeyValue(payload, 'pan');
      if (panStr <> '') and (panStr <> '0x00000000') then
         begin
         FPanHandle := panStr;
         logger.Debug('[FlexAPI.ProcessSliceStatus] Pan handle: %s', [FPanHandle]);
         end;
      end;
end;

procedure TFlexAPI.ProcessInterlockStatus(const payload: string);
var
   stateStr: string;
begin
   stateStr := FlexParseKeyValue(payload, 'state');
   if stateStr = 'TRANSMITTING' then
      begin
      Self.radioState := rsTransmit;
      logger.Debug('[FlexAPI] TX active');
      end
   else if (stateStr = 'READY') or (stateStr = 'RECEIVE') then
      begin
      Self.radioState := rsReceive;
      logger.Debug('[FlexAPI] RX active');
      end
   else if stateStr <> '' then
      begin
      logger.Debug('[FlexAPI.ProcessInterlockStatus] Interlock state: %s', [stateStr]);
      end;
end;

// ---------------------------------------------------------------------------
// ProcessTransmitStatus — handles 'S<handle>|transmit freq=<MHz> ...' pushes.
//
// 'transmit freq=' always carries the TX slice's frequency.
// 'TX_slice_index=' in the same push tells us which slice is TX.
// We parse TX_slice_index directly rather than relying on the cached FSlice0TX,
// which may not yet reflect the new state if this push arrives before the
// corresponding 'slice N tx=' push (e.g. when SmartSDR disables split).
// ---------------------------------------------------------------------------
procedure TFlexAPI.ProcessTransmitStatus(const payload: string);
var
   freqStr:  string;
   dotPos:   integer;
   mhzInt:   integer;
   mhzFrac:  integer;
   fracStr:  string;
   freqHz:   integer;
   txVFO:    TVFO;
begin
   freqStr := FlexParseKeyValue(payload, 'freq');
   if freqStr = '' then
      begin
      Exit;
      end;

   dotPos := Pos('.', freqStr);
   if dotPos = 0 then
      begin
      logger.Warn('[FlexAPI.ProcessTransmitStatus] freq value missing decimal: %s', [freqStr]);
      Exit;
      end;

   mhzInt  := StrToIntDef(Copy(freqStr, 1, dotPos - 1), -1);
   fracStr := Copy(freqStr, dotPos + 1, 6);
   while Length(fracStr) < 6 do
      begin
      fracStr := fracStr + '0';
      end;
   mhzFrac := StrToIntDef(fracStr, -1);

   if (mhzInt >= 0) and (mhzFrac >= 0) then
      begin
      freqHz := (mhzInt * 1000000) + mhzFrac;
      // Route to the TX VFO using FSlice0TX.
      // FSlice0TX is set optimistically in Split() before the radio confirms,
      // so it is always current by the time this push arrives.
      if FSlice0TX then
         begin
         txVFO := nrVFOA;
         end
      else
         begin
         txVFO := nrVFOB;
         end;
      logger.Trace('[FlexAPI] transmit freq push: %d Hz → updating VFO %s',
                  [freqHz, VFOToString(txVFO)]);
      Self.vfo[txVFO].frequency := freqHz;
      Self.vfo[txVFO].band      := FreqToRadioBand(freqHz);
      end
   else
      begin
      logger.Warn('[FlexAPI.ProcessTransmitStatus] Bad freq value: %s', [freqStr]);
      end;
end;

// ---------------------------------------------------------------------------
// Mode mapping
// ---------------------------------------------------------------------------

function TFlexAPI.FlexModeToRadioMode(const sMode: string): TRadioMode;
begin
   // AnsiIndexText is case-insensitive, which makes this robust to firmware variations
   case AnsiIndexText(sMode, ['USB', 'LSB', 'CW', 'CWL', 'AM', 'SAM',
                               'FM', 'NFM', 'DFM', 'DIGU', 'DIGL', 'RTTY',
                               'OFF']) of
      0:  Result := rmUSB;
      1:  Result := rmLSB;
      2:  Result := rmCW;
      3:  Result := rmCWRev;
      4:  Result := rmAM;
      5:  Result := rmAM;      // SAM — Synchronous AM
      6:  Result := rmFM;
      7:  Result := rmFM;      // NFM — Narrow FM
      8:  Result := rmFM;      // DFM — Digital FM
      9:  Result := rmData;
      10: Result := rmDataRev;
      11: Result := rmFSK;     // RTTY
      12:
         begin
         // OFF = slice disabled or transitioning — do not overwrite last good mode
         logger.Debug('[FlexAPI.FlexModeToRadioMode] Slice mode is OFF (transitioning)');
         Result := rmNone;
         end;
   else
      begin
      logger.Warn('[FlexAPI.FlexModeToRadioMode] Unknown Flex mode string: "%s"', [sMode]);
      Result := rmNone;
      end;
   end;
end;

function TFlexAPI.RadioModeToFlexMode(mode: TRadioMode): string;
begin
   case mode of
      rmUSB:     Result := 'USB';
      rmLSB:     Result := 'LSB';
      rmCW:      Result := 'CW';
      rmCWRev:   Result := 'CWL';
      rmAM:      Result := 'AM';
      rmFM:      Result := 'FM';
      rmData:    Result := 'DIGU';
      rmDataRev: Result := 'DIGL';
      rmFSK:     Result := 'RTTY';
      rmFSKRev:  Result := 'RTTY';
   else
      begin
      logger.Warn('[FlexAPI.RadioModeToFlexMode] No Flex mapping for mode ordinal %d — defaulting to USB',
                  [Ord(mode)]);
      Result := 'USB';
      end;
   end;
end;

// ---------------------------------------------------------------------------
// SendToRadio — VFO-aware override (satisfies abstract contract from TFactoryRadioBase).
// Maps (whichVFO, key, value) to a slice set command.
// Most methods call SendFlexCmd directly for cleaner formatting.
// ---------------------------------------------------------------------------
procedure TFlexAPI.SendToRadio(whichVFO: TVFO; sCmd: string; sData: string);
begin
   SendFlexCmd(Format('slice set %d %s=%s', [SliceForVFO(whichVFO), sCmd, sData]));
end;

// ---------------------------------------------------------------------------
// Transmit / Receive
// ---------------------------------------------------------------------------

procedure TFlexAPI.Transmit;
begin
   SendFlexCmd('xmit 1', skKeyUp);
end;

procedure TFlexAPI.Receive;
begin
   // An unkey: a no-op with no open link -- see SendStopToRadio (issue #99).
   // Through the base's own socket, the same path SendFlexCmd takes.
   SendStopToRadio(FlexCmdLine('xmit 0'));
end;

// ---------------------------------------------------------------------------
// Frequency
// ---------------------------------------------------------------------------

procedure TFlexAPI.SetFrequency(freq: longint; vfo: TVFO; mode: TRadioMode);
var
   fracStr: string;
begin
   // Frequency is set via "slice tune <index> <MHz>" — NOT "slice set RF_frequency".
   // RF_frequency is a read-only status key pushed by the radio; slice tune is the
   // write command.
   // Delphi 7 Format('%06d') pads with spaces, not zeros — build the fractional
   // part manually: adding 1000000 guarantees 7 digits, Copy strips the leading '1'.

   // Always update the internal VFO object — this is the desired frequency
   // regardless of whether the backing slice currently exists.
   Self.vfo[vfo].frequency := freq;
   Self.vfo[vfo].band      := FreqToRadioBand(freq);

   // Only send the tune command to the radio if the slice exists.
   // For VFO B: slice 1 may not exist yet (split not active). The stored
   // frequency will be applied by Split(True) when it creates the slice.
   if (vfo = nrVFOB) and (not FSlice1Exists) then
      begin
      logger.trace('[FlexAPI.SetFrequency] VFO B freq %d Hz stored — slice 1 not yet created, will apply on Split', [freq]);
      Exit;
      end;

   fracStr := Copy(IntToStr(1000000 + (freq mod 1000000)), 2, 6);
   SendFlexCmd(Format('slice tune %d %d.%s',
               [SliceForVFO(vfo), freq div 1000000, fracStr]));
   if mode <> rmNone then
      begin
      SetMode(mode, vfo);
      end;
end;

// ---------------------------------------------------------------------------
// Mode
// ---------------------------------------------------------------------------

procedure TFlexAPI.SetMode(mode: TRadioMode; vfo: TVFO = nrVFOA);
begin
   SendFlexCmd(Format('slice set %d mode=%s', [SliceForVFO(vfo), RadioModeToFlexMode(mode)]));
end;

function TFlexAPI.ToggleMode(vfo: TVFO = nrVFOA): TRadioMode;
begin
   logger.Warn('[FlexAPI.ToggleMode] Not yet implemented');
   Result := rmNone;
end;

// ---------------------------------------------------------------------------
// CW — not supported via TCP API
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// CW — SmartSDR CWX subsystem
//
// The radio maintains its own character queue.  TR4W follows the same
// buffer/flush pattern used by TK4Radio:
//   BufferCW  — appends characters to FCWBuffer (no radio contact yet)
//   SendCW    — flushes FCWBuffer to the radio via 'cwx send "<text>"'
//   StopCW    — cancels any queued/in-progress CW via 'cwx clear'
//
// Space encoding: SmartSDR uses ASCII 127 (DEL, \u007f) inside quoted
// cwx send strings to represent word-spaces, because a literal space
// would terminate the quoted token.  Any space in FCWBuffer is replaced
// before the command is sent.
//
// Speed range: SmartSDR accepts 5–100 WPM for 'cwx wpm'.  TR4W typically
// stays within 5–60 WPM, well inside that range.
// ---------------------------------------------------------------------------

procedure TFlexAPI.BufferCW(cwChars: string);
begin
   FCWBuffer := FCWBuffer + cwChars;
   logger.trace('[FlexAPI.BufferCW] Buffered: "%s"  total: "%s"',
               [cwChars, FCWBuffer]);
end;

procedure TFlexAPI.SendCW;
var
   encoded: string;
   i:       integer;
begin
   if FCWBuffer = '' then
      begin
      logger.Warn('[FlexAPI.SendCW] Buffer empty — nothing to send');
      Exit;
      end;

   // Replace spaces with char 127 (SmartSDR word-space encoding inside quotes)
   encoded := '';
   for i := 1 to Length(FCWBuffer) do
      begin
      if FCWBuffer[i] = ' ' then
         begin
         encoded := encoded + #127;
         end
      else
         begin
         encoded := encoded + FCWBuffer[i];
         end;
      end;

   logger.trace('[FlexAPI.SendCW] Sending CW: "%s"', [FCWBuffer]);
   SendFlexCmd('cwx send "' + encoded + '"', skCWText);
   FCWBuffer := '';
end;

function TFlexAPI.CWIsFactoryOwned: Boolean;
begin
   // The SmartSDR Ethernet API owns CW for this transport END TO END: SendCW
   // issues 'cwx send' and StopCW issues 'cwx clear'.  LOGRADIO's legacy CW
   // case has NO arm for a network Flex, so answering False here would send
   // Escape nowhere at all (the same fault the K3 hit on 2026-07-31).
   // NOTE this is per-TRANSPORT, not per-model: TFlexCAT answers False,
   // because on the CAT port LOGRADIO formats and sends KY itself.
   Result := True;
end;

procedure TFlexAPI.StopCW;
begin
   FCWBuffer := '';
   SendStopToRadio(FlexCmdLine('cwx clear'), skAbort);   // a no-op with no open link (issue #99)
end;

procedure TFlexAPI.SetCWSpeed(speed: integer);
begin
   Self.localCWSpeed := speed;
   SendFlexCmd(Format('cwx wpm %d', [speed]));
end;

// ---------------------------------------------------------------------------
// RIT
// ---------------------------------------------------------------------------

procedure TFlexAPI.RITOn(whichVFO: TVFO);
begin
   SendFlexCmd(Format('slice set %d rit_on=1', [SliceForVFO(whichVFO)]));
end;

procedure TFlexAPI.RITOff(whichVFO: TVFO);
begin
   SendFlexCmd(Format('slice set %d rit_on=0', [SliceForVFO(whichVFO)]));
end;

procedure TFlexAPI.RITClear(whichVFO: TVFO);
begin
   SendFlexCmd(Format('slice set %d rit_on=0 rit_freq=0', [SliceForVFO(whichVFO)]));
end;

procedure TFlexAPI.SetRITFreq(whichVFO: TVFO; hz: integer);
begin
   SendFlexCmd(Format('slice set %d rit_freq=%d', [SliceForVFO(whichVFO), hz]));
end;

procedure TFlexAPI.RITBumpDown;
begin
   // Update local state immediately — the Flex does not reliably echo rit_freq
   // back after a slice set command, so we cannot wait for feedback to advance
   // the offset.  When feedback does arrive it will agree with our value.
   Self.vfo[nrVFOA].RITOffset := Self.vfo[nrVFOA].RITOffset - 10;
   SetRITFreq(nrVFOA, Self.vfo[nrVFOA].RITOffset);
end;

procedure TFlexAPI.RITBumpUp;
begin
   Self.vfo[nrVFOA].RITOffset := Self.vfo[nrVFOA].RITOffset + 10;
   SetRITFreq(nrVFOA, Self.vfo[nrVFOA].RITOffset);
end;

// ---------------------------------------------------------------------------
// XIT
// ---------------------------------------------------------------------------

procedure TFlexAPI.XITOn(whichVFO: TVFO);
begin
   SendFlexCmd(Format('slice set %d xit_on=1', [SliceForVFO(whichVFO)]));
end;

procedure TFlexAPI.XITOff(whichVFO: TVFO);
begin
   SendFlexCmd(Format('slice set %d xit_on=0', [SliceForVFO(whichVFO)]));
end;

procedure TFlexAPI.XITClear(whichVFO: TVFO);
begin
   SendFlexCmd(Format('slice set %d xit_on=0 xit_freq=0', [SliceForVFO(whichVFO)]));
end;

procedure TFlexAPI.SetXITFreq(whichVFO: TVFO; hz: integer);
begin
   SendFlexCmd(Format('slice set %d xit_freq=%d', [SliceForVFO(whichVFO), hz]));
end;

// ---------------------------------------------------------------------------
// Split
// ---------------------------------------------------------------------------

procedure TFlexAPI.Split(splitOn: boolean);
var
   fracStr: string;
begin
   if splitOn then
      begin
      // Create slice 1 if it does not yet exist, using the same panadapter as slice 0.
      // If it already exists (from a previous split or SmartSDR), reuse it.
      if not FSlice1Exists then
         begin
         if FPanHandle = '' then
            begin
            logger.Warn('[FlexAPI.Split] Pan handle not yet known — cannot create slice 1');
            Exit;
            end;
         logger.trace('[FlexAPI] Creating slice 1 for split on pan %s', [FPanHandle]);
         SendFlexCmd(Format('slice create pan=%s mode=CW', [FPanHandle]));
         // FSlice1Exists will be set True when the radio pushes the slice 1 status.
         // If a VFO B frequency was stored before the slice existed, apply it now.
         if Self.vfo[nrVFOB].frequency > 0 then
            begin
            fracStr := Copy(IntToStr(1000000 + (Self.vfo[nrVFOB].frequency mod 1000000)), 2, 6);
            logger.trace('[FlexAPI.Split] Applying stored VFO B freq %d Hz to new slice 1', [Self.vfo[nrVFOB].frequency]);
            SendFlexCmd(Format('slice tune 1 %d.%s',
                        [Self.vfo[nrVFOB].frequency div 1000000, fracStr]));
            end;
         end;
      // Update TX state optimistically before the radio echoes back.
      // This ensures ProcessTransmitStatus routes the imminent 'transmit freq='
      // push to VFO B rather than VFO A (the push arrives before the slice tx= confirmation).
      FSlice0TX          := False;
      FSlice1TX          := True;
      Self.localSplitEnabled := True;
      // Assign TX to slice 1; keep slice 0 as the active RX slice
      SendFlexCmd('slice set 1 tx=1');
      SendFlexCmd('slice set 0 tx=0');
      SendFlexCmd('slice set 0 active=1');
      end
   else
      begin
      // OFF PUTS TRANSMIT BACK ON THE RECEIVE SLICE (issue 259).  With slice 0
      // receiving -- the only case before active-slice tracking -- that is
      // exactly the old bytes.  With slice 1 receiving, the old "slice 0 tx=1"
      // would have turned split ON rather than off.
      Self.localSplitEnabled := False;
      if (Self.GetActiveVFO = nrVFOB) and FSlice1Exists then
         begin
         FSlice0TX := False;
         FSlice1TX := True;
         SendFlexCmd('slice set 1 tx=1');
         SendFlexCmd('slice set 0 tx=0');
         end
      else
         begin
         // Update TX state optimistically (same reason as above)
         FSlice0TX := True;
         FSlice1TX := False;
         // Return TX to slice 0; leave slice 1 in place (matches DXCommander behaviour)
         SendFlexCmd('slice set 0 tx=1');
         SendFlexCmd('slice set 1 tx=0');
         end;
      end;
end;

function TFlexAPI.TransmitVFO: TVFO;
begin
   if FSlice0TX then
      begin
      Result := nrVFOA;
      end
   else
      begin
      Result := nrVFOB;
      end;
end;

// Split = transmitting on a slice other than the one receiving.  With slice 0
// receiving this is "not FSlice0TX", the rule this replaced, so A-receiving
// radios report exactly as before.
procedure TFlexAPI.RecomputeSplit;
begin
   Self.localSplitEnabled := (TransmitVFO <> Self.GetActiveVFO);
end;

(* ISSUE 259, THE FLEX HALF OF ISSUE 38.  The receive VFO is the active slice
  (ProcessSliceStatus), so the '-' entry's TX frequency belongs on the other
  one.  With slice 0 active this is B, the base answer, and nothing changes. *)
function TFlexAPI.SplitTransmitVFO: TVFO;
begin
   Result := OtherVFO(Self.GetActiveVFO);
end;

(* The '-' entry's split, transmitting on the VFO it has just tuned.

  B: Split(True), unchanged -- including creating slice 1 when it does not
  exist yet and applying the stored B frequency to it.

  A: slice 1 is receiving, so it exists.  TX moves to slice 0 and slice 1
  STAYS active; Split(True) would have forced slice 0 active, pulling the
  operator's receive onto the transmit frequency.

  A plain Split(True) -- the band map's QSX, WSJT-X, the TCI server, all of
  which have written B -- is NOT routed here and keeps its bytes. *)
procedure TFlexAPI.SplitTransmittingOn(txVFO: TVFO);
begin
   if txVFO = nrVFOB then
      begin
      Self.Split(True);
      Exit;
      end;

   if not FSlice1Exists then
      begin
      logger.Error('[FlexAPI.SplitTransmittingOn] split on VFO A refused -- slice 1 does not exist, so slice 0 is the only receive slice');
      Exit;
      end;

   // Optimistic, as Split does, so the 'transmit freq=' push that arrives
   // before the slice tx= confirmation is routed to VFO A.
   FSlice0TX := True;
   FSlice1TX := False;
   Self.localSplitEnabled := True;
   SendFlexCmd('slice set 0 tx=1');
   SendFlexCmd('slice set 1 tx=0');
   SendFlexCmd('slice set 1 active=1');
end;

// ---------------------------------------------------------------------------
// Band
// ---------------------------------------------------------------------------

procedure TFlexAPI.SetBand(band: TRadioBand; vfo: TVFO = nrVFOA);
var
   bandStr: string;
begin
   case band of
      rb160m: bandStr := '160m';
      rb80m:  bandStr := '80m';
      rb60m:  bandStr := '60m';
      rb40m:  bandStr := '40m';
      rb30m:  bandStr := '30m';
      rb20m:  bandStr := '20m';
      rb17m:  bandStr := '17m';
      rb15m:  bandStr := '15m';
      rb12m:  bandStr := '12m';
      rb10m:  bandStr := '10m';
      rb6m:   bandStr := '6m';
      rb2m:   bandStr := '2m';
      rb70cm: bandStr := '70cm';
   else
      begin
      logger.Error('[FlexAPI.SetBand] Unsupported band ordinal: %d', [Ord(band)]);
      Exit;
      end;
   end;

   if FPanHandle = '' then
      begin
      logger.Warn('[FlexAPI.SetBand] Pan handle not yet received from radio — band change ignored');
      Exit;
      end;

   // Band changes act on the panadapter, not the slice directly.
   // All slices sharing this panadapter will move to the new band.
   SendFlexCmd(Format('display pan set %s band=%s', [FPanHandle, bandStr]));
end;

function TFlexAPI.ToggleBand(vfo: TVFO = nrVFOA): TRadioBand;
begin
   logger.Warn('[FlexAPI.ToggleBand] Not yet implemented');
   Result := rbNone;
end;

// ---------------------------------------------------------------------------
// Filter
// ---------------------------------------------------------------------------

procedure TFlexAPI.SetFilter(filter: TRadioFilter; vfo: TVFO = nrVFOA);
var
   sliceNum: integer;
   loHz:     integer;
   hiHz:     integer;
begin
   sliceNum := SliceForVFO(vfo);
   case filter of
      rfNarrow:
         begin
         loHz := -500;
         hiHz := 500;
         end;
      rfMid:
         begin
         loHz := -1500;
         hiHz := 1500;
         end;
      rfWide:
         begin
         loHz := -3000;
         hiHz := 3000;
         end;
   else
      begin
      loHz := -1500;
      hiHz := 1500;
      end;
   end;
   SendFlexCmd(Format('slice set %d filt_lo=%d filt_hi=%d', [sliceNum, loHz, hiHz]));
end;

function TFlexAPI.SetFilterHz(hz: integer; vfo: TVFO = nrVFOA): integer;
var
   sliceNum: integer;
   halfHz:   integer;
begin
   sliceNum := SliceForVFO(vfo);
   halfHz   := hz div 2;
   SendFlexCmd(Format('slice set %d filt_lo=%d filt_hi=%d', [sliceNum, -halfHz, halfHz]));
   Result := hz;
end;

// ---------------------------------------------------------------------------
// VFO tuning steps — Flex has no single-step bump command, so we read/increment
// ---------------------------------------------------------------------------

procedure TFlexAPI.VFOBumpDown(whichVFO: TVFO);
begin
   SetFrequency(Self.vfo[whichVFO].frequency - 10, whichVFO, rmNone);
end;

procedure TFlexAPI.VFOBumpUp(whichVFO: TVFO);
begin
   SetFrequency(Self.vfo[whichVFO].frequency + 10, whichVFO, rmNone);
end;

// ---------------------------------------------------------------------------
// Memory keyer — not applicable via TCP API
// ---------------------------------------------------------------------------

function TFlexAPI.MemoryKeyer(mem: integer): boolean;
begin
   logger.Warn('[FlexAPI.MemoryKeyer] Not supported on FlexRadio 6000 via TCP API');
   Result := True;  // True = error (fail-closed, matching K4 convention)
end;

// NOTE: this unit registers nothing.  It is a PROTOCOL driver, not a model.
// The FLEX registration lives in uRadioFlex6000.pas, which names this class for
// the network transport and TFlexCAT for serial.  A future Flex whose Ethernet
// API differs subclasses TFlexAPI and only its own model unit changes.




procedure TFlexAPI.DeclareCWProsigns;
begin
   // The API path is NOT a KY radio: CW goes out as a SmartSDR cwx call with
   // #127 for a word space, so this class does not descend from the Kenwood
   // base even though TFlexCAT -- the same radio on a serial port -- does.
   // The spellings match what LOGRADIO sent, stated here rather than inherited.
   FCapabilities.CWProsigns := CWProsigns(' ', '%', '_', '>', '[');
end;

end.
