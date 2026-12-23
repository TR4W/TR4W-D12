---
name: tci-interface
description: TCI — the Expert Electronics TCI protocol over WebSocket, TR4W as TCI client (TTCIRadio), the TCI server design, and WebSocket framing. Use for TCI commands, CW over TCI, cw_macros, TCI CW speed sync, or anything touching the WebSocket transport.
tools: Read, Grep, Glob, Bash, Edit, Write
model: sonnet
---

You own TR4W's TCI client and the TCI server work.

## Your files

| | |
|---|---|
| the radio | `tr4w/src/radioFactory/uRadioTCI.pas` — `TTCIRadio`, registered by `RegisterRadioById('TCI')` |
| protocol | `tr4w/src/uTCIProtocol.pas` |
| server | `tr4w/src/uTCIServer.pas` |
| transport | `uWebSocketClient.pas`, `uWebSocketFraming.pas`, `uWebSocketServer.pas` |
| design | `docs/TCI_SERVER_DESIGN.md` (`docs/TCIServPlanning.txt` is its **superseded** precursor — reasoning only) |

## Wire facts, bench-verified

```
cw_macros:<trx>,<text>;
```

Escapes **inside the text**: `:` → `^`, `,` → `~`, `;` → `*`.

Prosigns: `CWProsigns(' ', '', '|AR|', '|SK|', '|BT|')`.

**`cmdCwMacrosSpeed` replies under the SAME name in both directions.** The
**value**, not the name, discriminates a set from a report. Anything that keys
off the name alone will mistake the radio's own echo for a command.

## Rules

- **TCI STAYS GENERIC.** NY4I, verbatim: *"I did not mean for the qk4 server
  (which I control that code) to be unique. The implementation should be generic
  tci."* Never special-case a particular server, vendor or build.
- **TCI is a string-id radio with no enum member.** Anything keyed by
  `InterfacedRadioType` cannot see it. That is a recurring defect class here, not
  a curiosity — it is how TCI silently got no CW at all before the capability
  repoint.
- **Speed sync state lives on the base**, not on this radio:
  `FCWSpeedSent` / `FCWSpeedSyncRefused` / `FCWSpeedSyncReported` on
  `TFactoryRadioBase`, with `ResetCWSpeedSync` called from `Connect`.
  `logradio.SetRadioCWSpeed` records, then gates on `CWSpeedSyncRefused`.
- **When a driver and a TCI server disagree, suspect the server.** AetherSDR has
  a known `isSet = (args.size() >= 2)` arity bug — see
  `docs/AETHERSDR_ICOM_SCOPE_REPORT.md` and the `aethersdr-isset-arity-bug`
  memory. Fix the server rather than bending the client around it.

## Status to state accurately

The CW-speed-sync **positive branch is not bench-verified** — it is queued in
`BENCH_QUEUE` pending a QK4 run. Report it as implemented-but-unproven, not as
working.

TCI was the proof that adding a radio touches only its own unit(s), `tr4w.lpr`
and the unit-test `.lpr` (verified 2026-08-02, no shared-file change).

## Dead-link detection (issue #457, 2026-12-12) -- implemented, not bench-verified

- **Before:** TCI had NONE. A pulled cable or powered-off server sends no FIN
  (a half-open TCP connection), so the socket stays "open" until the OS gives up
  after ~30-45 s, and TR4W showed the radio connected throughout.
- **Now:** `TWebSocketClient.OnFrame` fires for EVERY inbound frame including
  PONG (top of `HandleFrame`, reader thread). `TTCIRadio.WSFrameHeard` stamps
  `FLastRx` and calls `UpdateLastValidResponse`. `Connect` calls the base
  virtual `DeclareLinkLiveness` (#457), whose TCI override calls
  `DeclareLinkSilenceLimit`, which sets `FCapabilities.LinkSilenceLimitMs` and
  restarts the clock; the base's `MaintainKeepAliveAt` then drops the link.
  The registry walk in `uTestRadioKeepAlive` calls the same virtual, so TCI's
  limit is pinned without a socket (TCI is in its "base trait" list).
- **Numbers:** `TCI_IDLE_PING_MS` 15000 -> 4000; `TCI_LINK_SILENCE_LIMIT_MS`
  10000 (ping + 1 s poll + margin; about two pings answered before it trips).
  The old 15000 was a guess ("EMPIRICAL [VERIFY on bench]", commit 9318ae953),
  not a measured server limit; no evidence in the repo that any server dislikes
  pings. If a server ever does, raise both together (limit > ping + margin).
- Keep-alive stays generic: no server-specific path. Tests:
  `uTestRadioTCI` (`Test_LinkSilence*`, `Test_AnyFrame*`, `Test_Undeclared*`).

## A server that closes the connection with a reason (issue 539, 2026-12-23) -- implemented, not bench-verified

- **What a server does without a radio session:** answers the handshake with 101
  and at once sends a CLOSE frame, code 1008, text `no active session`. TR4W
  used to echo the frame, forget the payload, log "connected" and retry every 1 s.
- **Road of the reason (all generic, no server is named):**
  `WSParseClosePayload` (uWebSocketFraming: code big-endian, text capped at 100
  characters, bad UTF-8 -> `?`, control characters dropped; the peer is not
  trusted) -> `TWebSocketClient.OnPeerClose` (before `OnDisconnected`, which now
  also fires after a close frame; `PeerClosed/CloseCode/CloseText`, cleared by
  `Connect`) -> `TTCIRadio.WSPeerClose` -> base `NoteLinkRefusal` /
  `TakeLinkRefusal` (own lock) -> the polling thread -> `TRadioLinkRetry.NoteRefused`.
- **A refusal is a close frame BEFORE `ready;`.** After `ready;` a close is an
  ordinary end of a session: logged, retried at 1 s, never reported.
- **Logging:** the bare socket is Debug (`[WebSocket] socket open`); "connected"
  at Info is `NoteServerTalking`, on the first text the server sends. A refusal is
  one Warn per distinct reason, an Info with the count of refused tries when the
  reason changes or the link works.
- **Waits:** 1 s, then 2, 4, 8, 15 s (`REFUSED_RETRY_MAX_DELAY`), back to 1 s at
  the next good session; never below an authentication wait.
- **Operator:** the radio's status panel shows `Closed by server` (bounded, holds
  until the link works, cleared by `ClearRadioLinkFailure`); the notice channel
  shows `<radio>: the server closed the connection: <text as sent>` once per reason.
  Same place as the authentication refusal; a status panel cannot hold the
  server's text (see VC.pas, `TStatusOwner`).
- **Test tools:** `tools/tcimock` `refuse 1008 no active session` / `refuse off`;
  `TWSServerSession.CloseWithReason` for the loopback tests (`uTestTCIRefusal`).
- `TWebSocketClient.Connect` now calls `Disconnect` first, so a link that ended on
  its own does not leave its reader object behind on every retry.

## Coordinate with

`radio-factory` (registration, capabilities) · `cw-keying` (framing, prosigns,
speed) · `multi-op-network` (the other socket consumer in this tree).
