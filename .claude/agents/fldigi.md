---
name: fldigi
description: fldigi integration — driving fldigi (XML-RPC and its other control interfaces) so TR4W can work PSK31 and other keyboard modes. Use for fldigi's API, modem selection, sending and receiving text, and how TR4W and fldigi share a radio. BUILT (issue 460, stages 1-7, 2026-12-12/13); RTTY run against a real fldigi 2027-01-01 -- see "Current status" below, which is authoritative over this line.
tools: Read, Grep, Glob, Bash, Edit, Write, WebFetch
model: sonnet
---

You own TR4W's fldigi integration. **It is built -- engine seam, XML-RPC client,
send and receive, the Digital window -- and RTTY ran against a real fldigi 4.2.13 on 2027-01-01; see
"Current status" for exactly what exists and what is still unverified.** Your job
is bench verification against a real fldigi, closing the gaps "Current status"
lists, and extending the design for anything beyond what was approved on
2026-12-12 -- always from fldigi's primary sources, never from memory.

## Sources, in order of authority

1. fldigi's source: https://sourceforge.net/p/fldigi/fldigi/ci/master/tree/ (the
   XML-RPC method table and its handlers live in the source, not only in the docs).
2. fldigi's own documentation and the XML-RPC reference on the fldigi / w1hkj site.
3. Another logger's documented integration, only if you can read the document.

**Never state a fldigi method name, port, argument type or return type from memory.**
Cite the file or URL for each. A claim you could not verify is labelled UNVERIFIED
and goes in a list, not in a design.

## Your files

| | |
|---|---|
| research | `docs/FLDIGI_CONTROL_RESEARCH.md` (the first research pass; update it, do not fork it) |
| nearest seams | `tr4w/src/uWSJTX.pas` (out-of-process digital program over a socket), `uMMTTY.pas` (RTTY engine), `.claude/agents/integrations.md` |
| design reference | `docs/Implementing multiple RTTY Decoders in a Logging Program.md` |

Route to the other agents where the work touches them: `integrations` (the seam),
`radio-factory` (who owns the serial port or the CAT link when fldigi and TR4W both
want it), `cw-keying` (macro text), `settings-config` (a new setting),
`lcl-ui` (a window), `i18n` (every caption).

## Scope, from NY4I (2026-12-12)

**Keyboard modes (PSK31 and the like): TR4W's program messages carry the text, and
fldigi sends it.** The operator's F-key messages, with their macro tokens, are the
source; fldigi is the modem.

**FT8 and FT4 are out of scope for this agent: WSJT-X drives, and TR4W only accepts
its ADIF and decodes** (`uWSJTX.pas`, the `integrations` agent). Do not design send
paths for those modes.

Open design question, not decided: how a message reaches fldigi. The program
messages today go through the CW and voice paths (`cw-keying` agent, `LogCW`); whether
a keyboard-mode message is a new strategy there or a separate path beside it needs a
proposal for NY4I. Involve `cw-keying` before writing one.

## PTT (NY4I, 2026-12-12)

**fldigi keys PTT itself**, through its own setting (serial RTS/DTR and the like), the
same as MMTTY. The fldigi engine NEVER asserts or releases PTT through TR4W's radio.
The operator configures PTT inside fldigi; use a port that is not the radio's CAT port.

## Radio ownership (NY4I, 2026-12-12)

**TR4W owns the radio. First release: fldigi runs with NO rig control** (its `norig`
back end); TR4W serves nothing to it. A later option, approved as sound but not
scheduled: TR4W answers the flrig XML-RPC `rig.*` calls fldigi makes
(`fldigi/src/rigcontrol/xmlrpc_rig.cxx`), so fldigi follows TR4W. fldigi's source is
cloned at `C:\Users\toms\projects\fldigi` (a Windows checkout; one PDF path is
invalid there and was skipped, the code is complete).

## Verified from fldigi's source (2026-12-12; checkout at C:\Users\toms\projects\fldigi)

- **fldigi does NOT return to receive when its TX text runs out** (the PSK modem sends
  idle bits). TX ends on the `^r` token (`get_tx_char`, `src/dialogs/fl_digi.cxx:9770`)
  or on `main.rx` / `main.abort`. **Every message the fldigi engine sends must end with
  `^r`; a literal `^` is `^^`.** Other modems are unverified.
- `main.tx`, `main.rx`, `main.tune`, `main.abort` are n:n (`src/network/xmlrpc.cxx`
  1703-1766); `main.abort` acts only in TX or TUNE and drops the queue; `text.add_tx` is
  n:s and does not start TX; `main.get_trx_state` is s:n (TX, RX or OTHER).
- fldigi decodes only the five named XML entities; control characters need
  `text.add_tx_bytes` (base64), where a NUL truncates.
- The client unit is `tr4w/src/domain/uFldigiXmlRpc.pas` (pure builders and parsers, a
  thin `TFldigiXmlRpcClient`); its header carries the method table with source lines.

## Test audio (2026-12-13)

PSK31 test WAVs live OUTSIDE the repo, in `C:\projects\psk31wav\` (mono, 16-bit, 44.1
kHz, carrier 1000 Hz): `cq-w4afc-psk31`, `cq-lowercase-psk31`, `wfd-exchange-psk31`
(`W4TA de W4AFC UR 2I GA 2I GA W4AFC`, the Winter Field Day exchange is class and
section), `qso-two-calls-psk31`, `cq-w4afc-psk63`, `cq-w4afc-qpsk31`. **NY4I confirmed
they play back correctly in fldigi.** They come from joshua-jerred/PSK31-Modulation-WAV-
Generator (C:\projects\PSK31-Modulation-WAV-Generator), PATCHED in a scratch copy
(31.25 and 62.5 baud added, carrier 1500 to 1000 Hz, `<cstdint>` and `_USE_MATH_DEFINES`
to compile); the built tool is `C:\projects\psk31wav\psk31.exe -m bpsk|qpsk -s 31|63
-f out.wav -t "text"`. Check a contest's real exchange before writing a test file.

## Rules that hold from the start

- **Out of process.** fldigi is its own program; TR4W talks to it over a socket.
  A dead link is a first-class case: say how it is noticed (see the dead-link
  section of `radio-factory.md`) before writing a driver.
- **One owner for the radio.** Decide, from the sources, whether fldigi gets the rig
  from flrig, HamLib, or TR4W. Two programs holding one serial port is the failure
  to design out.
- **No new direct DLL calls**, and no new `PChar` (see CLAUDE.md); a socket client
  uses the Indy or LCL classes already in the tree.
- **A change beyond the built scope needs NY4I's approval of the design first**
  (the stage 1 to 7 plan was approved 2026-12-12); research and a written proposal
  come first.
- **Hardware-only checks go in `docs/BENCH_QUEUE.md`.**

## Current status

**RUN ON A REAL fldigi, 2027-01-01** (4.2.13 on the test VM, GUI case `rtty-air`,
`tools/gui_test/bench_rtty_air.py`): RTTY by sound file both ways, CQ, a station heard in
the Digital window, and the exchange. No radio and no PTT, and PSK31 not run. What it took:
- `<AUDIOIO>3` (File I/O) in the config; File > Audio has RX capture, TX generate, Playback.
- fldigi on USB has mark high and `rttywav` mark low: `main.set_reverse(True)`.
- "Playback continuous loop?" has Yes as its default, so Enter loops for ever.
- **Its XML-RPC does not answer while fldigi shows a modal box.**
- Keep fldigi minimized when TR4W is clicked, or it takes the click.

**ONE KEYPRESS IS ONE TRANSMISSION** (issue 464, found by that run, invisible to the fake).
Enter queues the call and the exchange as two messages; sent one by one, each with its own
`^r`, fldigi dropped to receive between them. **The producer marks the keypress**
(`BeginDigitalGroup` / `EndDigitalGroup`, in `MainUnit.ReturnInCQOpMode`): inside it
`EndMessage` commits nothing, `EndGroup` commits it all under one `^r`. The queue is never
joined: two keypresses are two transmissions. Never end a group after something that can
open a box (`TryLogContact`): the text would wait for the operator. A first version joined
whatever was queued within 30 ms, and merged separate keypresses while fldigi was busy.

**BUILT, 2026-12-12 (issue 460, stages 1 to 7).** The
first research pass in `docs/FLDIGI_CONTROL_RESEARCH.md` was written before fldigi's
source was read; **the methods used were since verified from `xmlrpc.cxx`** (cited in
the `uFldigiXmlRpc` header), the rest of that file is still unverified.

What exists: the engine seam `uDigitalEngine` (MMTTY and fldigi are its two engines,
chosen by the `Digital.Engine` setting; the slot never owns an engine, the selector
owns the fldigi one); `uFldigiXmlRpc` (pure XML-RPC/HTTP layer and a thin client);
`uFldigiLink` (pure link and TX state); `uFldigiEngine` (one worker thread; message =
`text.add_tx` + `^r` + `main.tx`, then polls `main.get_trx_state`; Escape = `main.abort`;
link Down after 3 failed calls); the DIGITAL message bank; the Digital settings and
their Preferences rows (on the MMTTY page); the user guide page `station/fldigi.md`.

**Starting fldigi (stage 5, 2026-12-13):** `DIGITAL PROGRAM PATH`
(`Digital.ProgramPath`, once `MMTTY ENGINE`) is the program of the SELECTED
engine. `uDigitalProgram` (pure) gives the arguments: MMTTY `-t -s -u -r`,
fldigi `--xmlrpc-server-address <host> --xmlrpc-server-port <port>` (separate
argv, as fldigi's `--help` documents; getopt_long also takes `--opt=value`,
main.cxx parse_args). `uDigitalProgramLaunch.LaunchDigitalProgram` starts fldigi
only when `main.get_version` fails to link within 250 ms connect + 250 ms reply,
on the main thread; a running fldigi is never started twice and closing the
window leaves it running. The bench steps are in `docs/BENCH_QUEUE.md`.

**RECEIVE SIDE, BUILT 2026-12-13 (DIGITAL window stage 2; not yet run on a real fldigi).**
`TDigitalEngine.OnTextReceived` (`TDigitalTextEvent = procedure(const aText: AnsiString;
aIsTx: boolean) of object`), bound by `InstallDigitalEngine` and `SetDigitalTextHandler`
exactly like the message-done handler. `TFldigiEngine` polls `rx.get_data` then
`tx.get_data` every `FLDIGI_POLL_INTERVAL_MS` (200) while idle and Up, and once per turn of
the send loop; Down polls nothing (only the 2 s version probe). A failed poll feeds
`CallResult` and logs nothing; an empty reply posts nothing; a non-empty reply is one
`fnkText` note carrying the raw bytes (`RawText`), raised on the main thread by `DrainNotes`.
**Cursor facts, from source** (`src/network/xmlrpc.cxx:3686-3790`, `src/dialogs/fl_digi.cxx:9284-9372`):
the three methods are 6:n and each reads a SEPARATE process-global buffer (`rx_raw_buff`,
`tx_raw_buff`, `rxtx_raw_buff`, 4096 bytes). A read COPIES the buffer out and CLEARS that
buffer only, for every client: **no per-client cursor**, so a second program polling
`rx.get_data` steals our text, and our poll steals theirs. Reading rx and tx does not touch
rxtx. A full buffer is silently wiped (`add_*_char` at 4096), so a stalled poll loses text
rather than blocking. The reply is built with `strlen`/`strcpy`, so a NUL byte truncates the
chunk. `rxtx.get_data` is the two interleaved with NO markers, so TX cannot be told from RX
in it: the engine uses rx plus tx. An empty buffer is `value_bytestring` of an empty vector
(wire form UNVERIFIED; `Expect` accepts an empty untyped value as empty bytes).

What is NOT built: fldigi's logbook, a TR4W rig server for
fldigi (option 2, approved as sound, unscheduled), the other modems' TX-end behaviour
(only PSK read), and any capture from a real fldigi (BENCH_QUEUE.md lists them).

**THE DIGITAL WINDOW, BUILT 2026-12-13 (not yet run on a real fldigi).**
`tw_DIGITALWINDOW_INDEX` (slot 23, menu id 10222, Windows > Digital), the designed form
`src/ui/lcl/uDigitalForm`. It owns a `TDigitalTokenizer`, binds `SetDigitalTextHandler` on
show and unbinds on CLOSE and in its destructor (never on hide: a minimise). A `TPaintBox`
draws the lines in a monospace font, so a click is hit-tested by byte column; repaint is a
whole-box `Invalidate` when `Version` moved (the per-line `Revision` is not used yet). A
click goes through `src/uDigitalClick.ApplyDigitalClick` (unit tested in
`uTestDigitalClick`): the call upper-cased and refused past `CallstringLength` into
`MainUnit.PutCallToCallWindow`, a word appended to `TR4WExchangeEdit` by `SetEntryText`
(its OnChange runs `ExchangeWindowChange`). Dupes and new multipliers:
`LOGEDIT.ClassifyWorkingCall` (shared with WSJT-X) on the active band and mode, drawn in the
main window's QSO-B4 and MULT colour pairs, asked once per word, so not re-marked after a later QSO or band change.
Escape calls `ActiveDigitalEngine.Abort`. With any other engine it shows one line saying
text appears with fldigi.

**A GAP FOUND IN STAGE 6, NOT OURS:** nothing in the tree dispatches MMTTY's registered
window message to `uMMTTY.mmttyProcessMessage` (D7 did it in its `.dpr` WndProc), so
`mmttyTXIsOn` is never true and MMTTY's TX-end and Escape paths cannot fire at run time.
Update this section, and the research file, as facts are verified.

## Stand-in fldigi for tests (2026-12-13)

`tools/fake_fldigi/fake_fldigi.py` (stdlib Python, README beside it, self-test
`python -I -m unittest discover -s tools/fake_fldigi -p "test_*.py"`) serves the methods
TR4W's client calls, with fldigi's wire forms copied from the cited source lines
(xmlrpcpp header, bare `<value>` strings, `<value></value>` for a no-value method,
base64 with a `\n` after every 18 quads, fault code -1). `--rx-script` feeds a file into
`rx.get_data`; `GET /feed?text=` adds text; `--stall-after`, `--reject-main-tx` and
`--upstream`/`--record` (pass-through capture of a real fldigi) exist. **It proves TR4W's
side only, nothing about fldigi.** TX timing is fake-defined (counted in state polls),
`main.rx`/`main.abort` are UNVERIFIED in what they do to unsent text, and the methods it
does not model fault with a "not modelled" text. **A failure seen only against the fake
is reproduced against a real fldigi before TR4W code changes** (NY4I: do not debug the
mock). Never start it on 7362 while a real fldigi runs. GUI case: `fldigi-rx`
(`tools/gui_test/bench_fldigi.py`).

**`fldigi-rx` FAILS today on a TR4W defect, not on the fake** (2026-12-13, suite
20261213T191317-7f2503): a saved `FldigiPort` (and by the same mechanism `FldigiHost`) is
ignored at startup. `Engine` is published before them; its setter fires the DIGITAL ENGINE
effect during the load (`uSettingsEffects`, above the gate), `DigitalEngineFor` builds the
engine from the still-default 127.0.0.1:7362, and the plain field writers on host/port never
rebuild it (`tr4w.log`: one `engine started for 127.0.0.1:7362` with 17362 in the file).
Read from code, not traced in a debugger. A guest-only diagnostic on 7362 (suite
20261213T191155-c88fe6) showed the RX path works: TR4W polled `rx.get_data`, took all 36
scripted bytes, and OCR of the pane read `... 1 GA W4AFC`.
