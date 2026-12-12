unit uTestRadioKeepAlive;
{$I ..\..\src\tr4w.inc}

(*
  Issue 6: a network radio's keep-alive and TR4W-side silence detection.

  A Flex (SmartSDR API) that loses power or its cable sends no TCP FIN, so the
  socket stays "open" and TR4W showed a dead radio as connected.  The radio
  now declares a keep-alive interval and a silence limit in its constructor
  (TRadioCapabilities.KeepAliveIntervalMs / .LinkSilenceLimitMs), the Flex
  sends `ping` through the virtual SendKeepAlive, and the base's
  MaintainKeepAlive drops a link that has been silent past the limit so the
  polling thread's reconnect-with-backoff takes over.

  These tests pin:
    - the pure arithmetic, including the cross-thread race where the reading
      thread stamps "heard" after the polling thread read the clock;
    - over the WHOLE REGISTRY (issue #457): every network radio is in exactly
      one liveness classification, the base-trait list is exactly the radios
      that declare a silence limit (asked through DeclareLinkLiveness, so a
      limit declared in Connect is seen without a socket), and no serial link
      declares one -- an unclassified radio or a stale entry fails by name;
    - the Flex pings once a second, and not before its handshake;
    - silence past the limit drops the link, and no ping goes with it;
    - the base guards on the trait, never on the model: a Flex with the two
      numbers cleared neither pings nor drops.

  NO TRANSPORT: the probe overrides SendToRadio and drops the C<seq>| prefix.
  Whether a real radio answers `ping` with keepalive disabled is
  docs/BENCH_QUEUE.md's question, not this file's.
*)

interface

uses
   SysUtils, uTR4WTestFramework, uFactoryRadioBase, uRadioFlexAPI, uRadioRegistry,
   uRadioElecraftK4;

type
   TRadioKeepAliveTests = class(TTestCase)
   protected
      procedure Test_KeepAliveDue_Arithmetic;
      procedure Test_LinkSilence_Arithmetic;
      procedure Test_EveryNetworkRadioHasAClassifiedLiveness;
      procedure Test_NoSerialLinkDeclaresALiveness;
      procedure Test_FlexPingsEverySecondAfterTheHandshake;
      procedure Test_FlexSilencePastTheLimitDropsTheLink;
      procedure Test_RadioWithoutTheTrait_NeitherPingsNorDrops;
      procedure Test_K4NetworkSilenceDropsTheLink_SerialNeverDoes;
   public
      procedure RunAllTests; override;
   end;

implementation

type
   TFlexKeepAliveProbe = class(TFlexAPI)
   public
      sent: string;
      procedure SendToRadio(s: string); overload; override;
      function Tick(nowTick: QWord): boolean;
   end;

   (* THE K4, WITH THE LINK STATED WITHOUT A SOCKET (issue #455). Connect makes
     this call; the test makes it directly. *)
   TK4SilenceProbe = class(TK4Radio)
   public
      procedure DeclareFor(aNetwork: boolean);
      function Tick(nowTick: QWord): boolean;
   end;

   (* The same driver with the two numbers cleared: proves the base acts on
     the declared trait and not on which class it is. *)
   TFlexWithoutKeepAlive = class(TFlexKeepAliveProbe)
   public
      constructor Create;
   end;

procedure TFlexKeepAliveProbe.SendToRadio(s: string);
begin
   sent := sent + Copy(s, Pos('|', s) + 1, Length(s)) + ';';
end;

function TFlexKeepAliveProbe.Tick(nowTick: QWord): boolean;
begin
   Result := MaintainKeepAliveAt(nowTick);
end;

procedure TK4SilenceProbe.DeclareFor(aNetwork: boolean);
begin
   DeclareLinkSilenceLimit(aNetwork);
end;

function TK4SilenceProbe.Tick(nowTick: QWord): boolean;
begin
   Result := MaintainKeepAliveAt(nowTick);
end;

constructor TFlexWithoutKeepAlive.Create;
begin
   inherited Create;
   FCapabilities.KeepAliveIntervalMs := 0;
   FCapabilities.LinkSilenceLimitMs := 0;
end;

procedure TRadioKeepAliveTests.Test_KeepAliveDue_Arithmetic;
begin
   BeginTest('KeepAliveDue: 0 is never, never-sent is now, a whole interval is due');
   CheckFalse(KeepAliveDue(50000, 0, 0), 'an interval of 0 is never due');
   CheckTrue(KeepAliveDue(50000, 0, 1000), 'a keep-alive never sent is due at once');
   CheckFalse(KeepAliveDue(50999, 50000, 1000), 'one millisecond short is not due');
   CheckTrue(KeepAliveDue(51000, 50000, 1000), 'exactly one interval is due');
   CheckTrue(KeepAliveDue(90000, 50000, 1000), 'long overdue is due');
   CheckFalse(KeepAliveDue(49000, 50000, 1000),
              'sent AFTER now is not due -- the subtraction must not wrap');
end;

procedure TRadioKeepAliveTests.Test_LinkSilence_Arithmetic;
begin
   BeginTest('LinkSilenceExceeded: 0 never trips, MORE than the limit trips, a later stamp is not silence');
   CheckFalse(LinkSilenceExceeded(900000, 0, 0), 'a limit of 0 never trips');
   CheckFalse(LinkSilenceExceeded(60000, 50000, 10000), 'exactly the limit is not yet silence');
   CheckTrue(LinkSilenceExceeded(60001, 50000, 10000), 'one millisecond past the limit is silence');
   CheckFalse(LinkSilenceExceeded(55000, 50000, 10000), 'inside the limit is not silence');
   CheckFalse(LinkSilenceExceeded(50000, 50001, 10000),
              'heard AFTER the clock was read (the reading thread won the race) is not silence -- ' +
              'QWord subtraction would otherwise wrap and drop a radio that has just spoken');
end;

(* THE REGISTRY WALK, every id on every link it claims -- FLEX has two
  constructors, so CreateInstanceId alone would build only one of them. *)
(* HOW EACH NETWORK RADIO FINDS OUT ITS LINK IS DEAD (issue #457).  A pulled
  cable does not break a TCP socket (#455, measured), so a network radio needs
  one of these or it never notices.  Every network radio is in EXACTLY ONE
  list, by display name; the walk fails on a radio in none (a new driver must
  be classified on purpose), in two, or a name no network radio answers to (a
  stale entry).  Shape of uTestRadioPTTByCAT.

  Only the first list is checked against the object (a silence limit after
  DeclareLinkLiveness(True), the virtual Connect calls).  The other three are
  driver-internal mechanisms this walk cannot see, so it pins only that they
  do NOT declare the base trait -- a driver that starts declaring one must
  move lists, which is the point.  See .claude/agents/radio-factory.md. *)
const
   // The base trait: TRadioCapabilities.LinkSilenceLimitMs, acted on by
   // MaintainKeepAlive on the polling thread.
   LIVENESS_BASE_TRAIT: array[0..4] of string = (
      'Elecraft K4',                            // 5 s, from Connect (#455)
      'Flex 6000+',                             // the SmartSDR API: ping 1 s, limit 10 s (issue 6)
      'Kenwood TS-890S',                        // 15 s after the LAN login (#457)
      'Kenwood TS-990S',                        // the same LAN base
      'TCI (ExpertSDR / Thetis / AetherSDR)');  // above the 15 s ping (#457 item 1)

   // The driver's own watchdog: the Icom LAN transport's ping timer
   // (ICOM_PING_DEAD_TIMEOUT_MS) plus CivDataFresh gating IsOperational.
   LIVENESS_OWN_WATCHDOG: array[0..10] of string = (
      'Icom IC-705', 'Icom IC-7110', 'Icom IC-7300MK2', 'Icom IC-7600',
      'Icom IC-7610', 'Icom IC-7700', 'Icom IC-7760', 'Icom IC-7850',
      'Icom IC-7851', 'Icom IC-905', 'Icom IC-9700');

   // Request/reply: every poll is a query with its own reply timeout, so a
   // dead peer fails the next poll.
   LIVENESS_REQUEST_REPLY: array[0..1] of string = (
      'DXLab Commander',                        // 0.5 s reply timeout
      'FLRig (XML-RPC)');                       // 1 s reply timeout

   (* KNOWINGLY NONE: only the OS resetting a socket TR4W wrote to, about 30 s
     on Windows, or never.  Each is a reasoned choice, not an omission:
     - (The Flex CAT class, TFlexCAT, has no live registration: its
       RegisterRadio is commented out in uRadioFlexCAT.pas, so it cannot be
       listed here; list it when it is registered.)
     - The HamLib bridges: THamLibDirect has no reading thread and never stamps
       UpdateLastValidResponse, and HamLib picks the transport itself, so a
       limit would also fire on serial rigs.  HamLib reports its own I/O
       errors through rig_* return codes. *)
   LIVENESS_KNOWINGLY_NONE: array[0..5] of string = (
      'TRX-Manager (HamLib bridge)',
      'Expert TCI (HamLib bridge)',
      'N3FJP ACLog (HamLib bridge)',
      'HamLib (any supported rig)',
      'Yaesu FT-736R (via HamLib)',
      'Yaesu FT-757GXII (via HamLib)');

function NameInList(const name: string; const list: array of string): Boolean;
var
   i: integer;
begin
   Result := False;
   for i := Low(list) to High(list) do
      begin
      if list[i] = name then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

function NameInStringList(const name: string; const seen: TArray<string>): Boolean;
var
   s: string;
begin
   Result := False;
   for s in seen do
      begin
      if s = name then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

procedure TRadioKeepAliveTests.Test_EveryNetworkRadioHasAClassifiedLiveness;
var
   ids: TArray<string>;
   seen: TArray<string>;
   id: string;
   name: string;
   r: TFactoryRadioBase;
   lists: integer;
   problems: string;
   i: integer;

   procedure CheckStale(const list: array of string; const listName: string);
   var
      j: integer;
   begin
      for j := Low(list) to High(list) do
         begin
         if not NameInStringList(list[j], seen) then
            begin
            problems := problems + 'STALE in ' + listName + ': ' + list[j] + '; ';
            end;
         end;
   end;

begin
   BeginTest('Registry: every network radio is in exactly one link-liveness list (#457)');
   problems := '';
   SetLength(seen, 0);
   ids := uRadioRegistry.RegisteredIds;
   for id in ids do
      begin
      if not uRadioRegistry.SupportsNetworkId(id) then
         begin
         Continue;
         end;
      r := uRadioRegistry.CreateInstanceForLinkId(id, rlNetwork);
      if r = nil then
         begin
         Continue;
         end;
      try
         name := uRadioRegistry.DisplayNameId(id);
         SetLength(seen, Length(seen) + 1);
         seen[High(seen)] := name;

         lists := 0;
         if NameInList(name, LIVENESS_BASE_TRAIT) then
            begin
            Inc(lists);
            end;
         if NameInList(name, LIVENESS_OWN_WATCHDOG) then
            begin
            Inc(lists);
            end;
         if NameInList(name, LIVENESS_REQUEST_REPLY) then
            begin
            Inc(lists);
            end;
         if NameInList(name, LIVENESS_KNOWINGLY_NONE) then
            begin
            Inc(lists);
            end;

         if lists = 0 then
            begin
            problems := problems + 'UNCLASSIFIED: ' + name + '; ';
            end
         else if lists > 1 then
            begin
            problems := problems + 'IN ' + IntToStr(lists) + ' LISTS: ' + name + '; ';
            end;

         // What Connect would declare, stated without a socket.
         r.DeclareLinkLiveness(True);
         if NameInList(name, LIVENESS_BASE_TRAIT) then
            begin
            if r.Capabilities.LinkSilenceLimitMs = 0 then
               begin
               problems := problems + 'BASE TRAIT BUT NO LIMIT: ' + name + '; ';
               end;
            end
         else
            begin
            if (r.Capabilities.LinkSilenceLimitMs <> 0) or
               (r.Capabilities.KeepAliveIntervalMs <> 0) then
               begin
               problems := problems + 'DECLARES THE BASE TRAIT, LISTED ELSEWHERE: ' + name + '; ';
               end;
            end;
      finally
         r.Free;
      end;
      end;

   CheckTrue(Length(seen) > 0, 'the registry produced no network radios to check');

   CheckStale(LIVENESS_BASE_TRAIT, 'base trait');
   CheckStale(LIVENESS_OWN_WATCHDOG, 'own watchdog');
   CheckStale(LIVENESS_REQUEST_REPLY, 'request/reply');
   CheckStale(LIVENESS_KNOWINGLY_NONE, 'knowingly none');

   // A name repeated within one list would hide a missing classification.
   for i := 0 to High(seen) - 1 do
      begin
      if NameInStringList(seen[i], Copy(seen, i + 1, Length(seen))) then
         begin
         problems := problems + 'DUPLICATE DISPLAY NAME: ' + seen[i] + '; ';
         end;
      end;

   CheckEquals('', problems, 'every network radio says how its dead link is noticed');
end;

(* THE OTHER HALF: a serial link declares no silence limit and no keep-alive
  -- a serial radio's dead link is GetIsConnected's SERIAL_RESPONSE_TIMEOUT
  and MaintainSerialLink, never this trait. *)
procedure TRadioKeepAliveTests.Test_NoSerialLinkDeclaresALiveness;
var
   ids: TArray<string>;
   id: string;
   r: TFactoryRadioBase;
   declared: string;
   checked: integer;
begin
   BeginTest('Registry: no radio declares a keep-alive or silence limit on a serial link');
   declared := '';
   checked := 0;
   ids := uRadioRegistry.RegisteredIds;
   for id in ids do
      begin
      if not uRadioRegistry.SupportsSerialId(id) then
         begin
         Continue;
         end;
      r := uRadioRegistry.CreateInstanceForLinkId(id, rlSerial);
      if r = nil then
         begin
         Continue;
         end;
      try
         Inc(checked);
         r.DeclareLinkLiveness(False);
         if (r.Capabilities.KeepAliveIntervalMs <> 0) or
            (r.Capabilities.LinkSilenceLimitMs <> 0) then
            begin
            declared := declared + uRadioRegistry.DisplayNameId(id) + ' ';
            end;
      finally
         r.Free;
      end;
      end;

   CheckTrue(checked > 0, 'the registry produced no serial radios to check');
   CheckEquals('', declared, 'a serial link declares no liveness trait');
end;

procedure TRadioKeepAliveTests.Test_FlexPingsEverySecondAfterTheHandshake;
var
   r: TFlexKeepAliveProbe;
   t0: QWord;
begin
   BeginTest('Flex: ping once a second, and nothing before the H line');
   r := TFlexKeepAliveProbe.Create;
   try
      CheckEquals(FLEX_PING_INTERVAL_MS, integer(r.Capabilities.KeepAliveIntervalMs),
                  'the Flex declares its ping interval');
      CheckEquals(FLEX_LINK_SILENCE_LIMIT_MS, integer(r.Capabilities.LinkSilenceLimitMs),
                  'the Flex declares its silence limit');

      t0 := GetTickCount64;
      CheckFalse(r.Tick(t0), 'no drop before the handshake');
      CheckEquals('', r.sent, 'no ping before the radio has sent its H line');

      r.ProcessMsg('H2A3B4C5D');
      r.sent := '';

      CheckFalse(r.Tick(t0 + FLEX_PING_INTERVAL_MS), 'a talking radio is not dropped');
      CheckEquals(FLEX_PING_COMMAND + ';', r.sent, 'one ping once the interval has passed');

      r.sent := '';
      r.Tick(t0 + FLEX_PING_INTERVAL_MS + 500);
      CheckEquals('', r.sent, 'half an interval later, nothing');

      r.Tick(t0 + 2 * FLEX_PING_INTERVAL_MS);
      CheckEquals(FLEX_PING_COMMAND + ';', r.sent, 'the next ping a whole interval after the last');
   finally
      r.Free;
   end;
end;

procedure TRadioKeepAliveTests.Test_FlexSilencePastTheLimitDropsTheLink;
var
   r: TFlexKeepAliveProbe;
   t0: QWord;
begin
   BeginTest('Flex: silence past the limit drops the link; a later stamp is not silence');
   r := TFlexKeepAliveProbe.Create;
   try
      r.ProcessMsg('H2A3B4C5D');     // the radio spoke: the silence clock is now
      t0 := GetTickCount64;
      r.sent := '';

      CheckFalse(r.Tick(t0 - 1000),
                 'a clock read BEFORE the last frame is not silence (the cross-thread race)');
      CheckFalse(r.Tick(t0 + FLEX_LINK_SILENCE_LIMIT_MS div 2), 'half the limit: still up');

      r.sent := '';
      CheckTrue(r.Tick(t0 + FLEX_LINK_SILENCE_LIMIT_MS + 1),
                'nothing heard for more than the limit: the radio drops its own link');
      CheckEquals('', r.sent, 'a link declared dead is not pinged on the way down');
   finally
      r.Free;
   end;
end;

procedure TRadioKeepAliveTests.Test_RadioWithoutTheTrait_NeitherPingsNorDrops;
var
   r: TFlexWithoutKeepAlive;
   t0: QWord;
begin
   BeginTest('A radio that declares no keep-alive neither pings nor drops, whatever its class');
   r := TFlexWithoutKeepAlive.Create;
   try
      r.ProcessMsg('H2A3B4C5D');
      t0 := GetTickCount64;
      r.sent := '';
      CheckFalse(r.Tick(t0 + 3600000), 'an hour of silence drops nothing without a declared limit');
      CheckEquals('', r.sent, 'and nothing is sent without a declared interval');
   finally
      r.Free;
   end;
end;

(* THE PULLED CABLE (NY4I, 2026-12-12, issue #455): the K4 answered PING with
   PONG every second until the cable came out and TR4W noticed 30 s later,
   when the OS reset the connection. A network K4 now drops its own link after
   K4_NETWORK_LINK_SILENCE_LIMIT_MS of nothing; a serial one never does, and it
   adds no second PING (the driver sends its own). *)
procedure TRadioKeepAliveTests.Test_K4NetworkSilenceDropsTheLink_SerialNeverDoes;
var
   r: TK4SilenceProbe;
   t0: QWord;
begin
   BeginTest('K4: a network link silent past the limit is dropped; serial and undeclared never are');
   r := TK4SilenceProbe.Create;
   try
      CheckEquals(0, integer(r.Capabilities.LinkSilenceLimitMs),
                  'before Connect states the link, nothing is declared');
      CheckEquals(0, integer(r.Capabilities.KeepAliveIntervalMs),
                  'the K4 sends its own PING; the base is never asked to send another');
      t0 := GetTickCount64;

      CheckFalse(r.Tick(t0 + 3600000), 'undeclared: an hour of silence drops nothing');

      r.DeclareFor(True);
      CheckEquals(K4_NETWORK_LINK_SILENCE_LIMIT_MS, integer(r.Capabilities.LinkSilenceLimitMs),
                  'a network link declares the limit');
      CheckEquals(0, integer(r.Capabilities.KeepAliveIntervalMs),
                  'and still no base keep-alive');
      CheckTrue(K4_NETWORK_LINK_SILENCE_LIMIT_MS < 10000,
                'under the K4 server''s own 10 s');
      t0 := GetTickCount64;   (* declaring restarts the silence clock: the margin at connect *)
      CheckFalse(r.Tick(t0 + K4_NETWORK_LINK_SILENCE_LIMIT_MS div 2), 'half the limit: still up');
      CheckTrue(r.Tick(t0 + K4_NETWORK_LINK_SILENCE_LIMIT_MS + 50),
                'nothing heard for more than the limit: the link is dropped');

      r.ProcessMsg('PONG');   (* every frame, a PONG included, is the radio being heard *)
      t0 := GetTickCount64;
      CheckFalse(r.Tick(t0 + K4_NETWORK_LINK_SILENCE_LIMIT_MS - 100),
                 'a PONG restarts the clock: a tick just inside the limit is not silence');

      r.DeclareFor(False);
      CheckEquals(0, integer(r.Capabilities.LinkSilenceLimitMs),
                  'a serial link declares none, and clears a previous network one');
      CheckFalse(r.Tick(t0 + 3600000), 'serial: silence drops nothing');
   finally
      r.Free;
   end;
end;

procedure TRadioKeepAliveTests.RunAllTests;
begin
   Test_KeepAliveDue_Arithmetic;
   Test_LinkSilence_Arithmetic;
   Test_EveryNetworkRadioHasAClassifiedLiveness;
   Test_NoSerialLinkDeclaresALiveness;
   Test_FlexPingsEverySecondAfterTheHandshake;
   Test_FlexSilencePastTheLimitDropsTheLink;
   Test_RadioWithoutTheTrait_NeitherPingsNorDrops;
   Test_K4NetworkSilenceDropsTheLink_SerialNeverDoes;
end;

end.
