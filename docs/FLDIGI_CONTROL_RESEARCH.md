# Controlling fldigi from TR4W (PSK31): research notes

Date: 2026-12-12. Read-only research; no TR4W code changed. Nothing here was run against a live fldigi.

## Sources actually used (and what failed)

| Short name | Where | Status |
| --- | --- | --- |
| XMLRPC-DOC | https://www.w1hkj.org/FldigiHelp/xmlrpc_control_page.html (fldigi's own method reference) | Fetched. The host is **w1hkj.org**; www.w1hkj.com failed with a TLS certificate mismatch (cert belongs to sundialsoc.org.uk). The fetch tool summarised the page and elided some rows, so the tables below are what was returned, not guaranteed complete. |
| MAN | https://manpages.debian.org/testing/fldigi/fldigi.1.en.html (fldigi man page) | Fetched. |
| WIKI | https://sourceforge.net/p/fldigi/wiki/xmlrpc_howto | Fetched; thin (no HTTP details). |
| SRC-TREE | https://sourceforge.net/p/fldigi/fldigi/ci/master/tree/src/ , `src/network/`, `src/xmlrpcpp/` | Directory listings fetched. `src/network/xmlrpc.cxx` is the method-registration file; the fetch returned it mostly stubbed (method bodies elided by the tool), so **no method body was verified from source**. |
| RIGCFG | https://www.w1hkj.org/FldigiHelp/rig_control_page.html | Fetched; only a frequency-limits page. It does not describe flrig/hamlib setup or serial sharing. |
| ARQ page | https://www.w1hkj.org/FldigiHelp/arq_page.html | 404. Not available. |
| TR4W | `tr4w/src/uWSJTX.pas`, `tr4w/src/uMMTTY.pas`, `.claude/agents/integrations.md` (read only in part: first 605 of 959 lines, with the tool eliding some ranges), `docs/Implementing multiple RTTY Decoders in a Logging Program.md` | Read; see section 6. The decoder doc mentions fldigi only as a comparison, not as an integration. |

## 1. Control interfaces fldigi offers

- **XML-RPC server.** Plain HTTP, client libraries in most languages; default address 127.0.0.1, default port **7362**. (XMLRPC-DOC intro; MAN `--xmlrpc-server-address`, `--xmlrpc-server-port`.) The options exist only if fldigi was compiled with XML-RPC support (XMLRPC-DOC). `--xmlrpc-allow REGEX` / `--xmlrpc-deny REGEX` restrict methods by name (POSIX extended regex; all allowed by default), `--xmlrpc-list` prints the method list. The doc's own example denies `main\.(tx|tune|run_macro)` to stop remote transmit. Environment variables `FLDIGI_XMLRPC_ADDRESS` / `FLDIGI_XMLRPC_PORT` are listed in MAN.
- **ARQ TCP server.** `--arq-server-address` (default 127.0.0.1) and `--arq-server-port` (default **7322**), env `FLDIGI_ARQ_ADDRESS` / `FLDIGI_ARQ_PORT` (MAN). It exists for the flarq/ARQ file-transfer path (`src/flarq-src/` in SRC-TREE). The XML-RPC methods `io.enable_arq`, `io.enable_kiss`, `io.in_use` switch which of ARQ or KISS is active (XMLRPC-DOC). **A KISS TCP port number was not found** in MAN or XMLRPC-DOC; the value 7342 sometimes quoted is UNVERIFIED.
- **Shared-memory IPC.** MAN lists `--rx-ipc-key` (default 9876 / 0x2694) and `--tx-ipc-key` (default 6789 / 0x1a85). What they carry is not described there. UNVERIFIED beyond the names and defaults. Not suited to a cross-platform logger.
- **Notifier / child-process environment.** MAN's ENVIRONMENT section lists `FLDIGI_NOTIFY_CALLSIGN`, `FLDIGI_NOTIFY_TEXT`, `FLDIGI_NOTIFY_AUDIO_FREQUENCY`, `FLDIGI_NOTIFY_EVENT`, `FLDIGI_NOTIFY_COUNTRY`, `FLDIGI_NOTIFY_STRi`, "created in the environment of child processes created by the notifier". So fldigi can launch an external program on an event, with those variables. How the notifier is configured, and which events fire, are UNVERIFIED.
- **`--wfall-only`.** "Hide all main window widgets except the menu bar and waterfall ... meant to be used with external programs that control fldigi with XML-RPC" (MAN). A logger that drives TX/RX itself could embed this look.
- **Recommendation for a logger driving PSK31:** XML-RPC. It is the documented control surface and the only one with modem selection, carrier, text and TX/RX control. ARQ/KISS are data-transfer interfaces, not control.

## 2. Methods that matter (XMLRPC-DOC signatures; format is `return:args`)

Signature key (XMLRPC-DOC): `6` bytes, `A` array, `b` boolean, `d` double, `i` integer, `n` nil, `s` string, `S` struct.

| Need | Method | Signature | Description (XMLRPC-DOC) |
| --- | --- | --- | --- |
| Identify / version | `fldigi.name_version` | `s:n` | program name and version |
| | `fldigi.version`, `fldigi.version_struct` | `s:n`, `S:n` | version as string / struct |
| | `fldigi.list` | `A:n` | list of methods (use to discover what THIS build supports) |
| | `fldigi.terminate` | `n:i` | bitmask of data to save: 0 options, 1 log, 2 macros |
| Select modem | `modem.get_names` | `A:n` | all modem names |
| | `modem.get_name` / `modem.get_id` | `s:n` / `i:n` | current modem |
| | `modem.set_by_name` | `s:s` | sets modem, **returns old name** |
| | `modem.set_by_id` | `i:i` | sets modem, returns old ID |
| | `modem.get_max_id` | `i:n` | highest modem ID |
| Carrier (audio) | `modem.get_carrier` | `i:n` | modem carrier |
| | `modem.set_carrier` | `i:i` | sets carrier, returns old carrier |
| | `modem.inc_carrier` | `i:i` | increments carrier, returns new |
| | `modem.search_up` / `modem.search_down` | `n:n` | search in frequency |
| | `modem.get_quality` | `d:n` | signal quality 0..100 |
| AFC / squelch | `main.get_afc` / `main.set_afc` / `main.toggle_afc` | `b:n` / `b:b` / `b:n` | set returns old state |
| | `modem.get_afc_search_range`, `modem.set_afc_search_range` | `i:n`, `n:i` | AFC search range |
| | `main.get_squelch`, `main.set_squelch`, `main.toggle_squelch` | `b:n`, `b:b`, `b:n` | squelch state |
| | `main.get_squelch_level`, `main.set_squelch_level` | `d:n`, `d:d` | squelch level (set returns old) |
| TX / RX control | `main.tx` | `n:n` | "Transmits" |
| | `main.rx` | `n:n` | "Receives" |
| | `main.abort` | `n:n` | "Aborts a transmit or tune" |
| | `main.tune` | `n:n` | tunes |
| | `main.rx_only`, `main.rx_tx` | `n:n` | disable TX / restore normal switching |
| | `main.get_trx_state`, `main.get_trx_status` | `s:n` | T/R state; transmit/tune/receive status |
| | `main.run_macro` | `n:i` | runs macro by ID; `main.get_max_macro_id` is `i:n` |
| Send text | `text.add_tx` | `n:s` | adds a string to the TX text widget |
| | `text.add_tx_bytes` | `n:6` | adds a byte string |
| | `text.clear_tx`, `text.clear_rx` | `n:n` | clear widgets |
| Read RX text | `rx.get_data` | `6:n` | "all RX data received since last query" (a destructive read) |
| | `tx.get_data` | `6:n` | "all TX data transmitted since last query" |
| | `text.get_rx_length` | `i:n` | characters in the RX widget |
| | `text.get_rx` | `6:i` | "range of characters (start, length)" from the RX widget. The signature lists a single `i`; how the two values are passed is UNVERIFIED. |
| QSO fields (read) | `log.get_call`, `get_name`, `get_qth`, `get_rst_in`, `get_rst_out`, `get_exchange`, `get_serial_number`, `get_serial_number_sent`, `get_locator`, `get_state`, `get_province`, `get_country`, `get_az`, `get_notes`, `get_frequency`, `get_band`, `get_time_on`, `get_time_off` | `s:n` | field contents |
| QSO fields (write) | `log.set_call`, `set_name`, `set_qth`, `set_rst_in`, `set_rst_out`, `set_locator`, `set_serial_number`, and exchange | `n:s` | XMLRPC-DOC rows seen for name, qth, rst_in, rst_out, locator, serial_number; `set_call` and exchange only via a summary, so treat their exact names as UNVERIFIED |
| | `log.clear` | `n:n` | clears the log fields |
| Rig (fldigi's XML-RPC rig) | `rig.set_name` | `n:s` | "Sets the rig name used by the XML-RPC rig" |
| | `rig.take_control` / `rig.release_control` | `n:n` | hand rig control to XML-RPC / return it |
| | `rig.set_frequency` | `d:d` | sets RF carrier frequency, returns old value |
| | `rig.set_mode`, `rig.set_modes`, `rig.set_bandwidth(s)`, `rig.set_smeter`, `rig.set_pwrmeter` | various | the XML-RPC rig is a rig that THE CLIENT feeds: the controlling program calls these to tell fldigi the rig's state |
| | `main.get_frequency` / `main.set_frequency` | `d:n` / `d:d` | RF carrier frequency |
| Waterfall | `main.get_wf_sideband`, `main.set_wf_sideband` | `s:n`, `n:s` | "USB" or "LSB" |
| Status | `main.get_status1`, `main.get_status2` | `s:n` | status fields |
| Spots | `spot.get_auto`, `spot.set_auto`, `spot.toggle_auto`, `spot.pskrep.get_count` | | PSK Reporter autospot |

- **Deprecated** (use the replacement): `main.set_rig_frequency` -> `rig.set_frequency`, `main.set_rig_mode` -> `rig.set_mode`, `main.set_rig_name` -> `rig.set_name`, `main.get_sideband` / `main.set_sideband` -> `main.get_wf_sideband` / `main.set_wf_sideband`, and others (XMLRPC-DOC deprecated table).
- **Modem name strings** such as BPSK31 / QPSK31 are NOT in the fetched docs. Obtain them at run time from `modem.get_names` rather than hard-coding. UNVERIFIED that the names are literally "BPSK31" and "QPSK31".
- **Was a `logbook.*` family seen?** The source file (SRC-TREE `src/network/xmlrpc.cxx`) contained a class for `logbook.all_adif_records`, which is NOT in XMLRPC-DOC's method table as returned. Discover with `fldigi.list`. UNVERIFIED which versions have it.
- **fldigi's own logging.** fldigi has a logbook (`src/logbook/` in SRC-TREE) and a `log.*` field set, and `fldigi.terminate` has a "log" save bit. Whether the operator can turn off fldigi's own ADIF logging so TR4W is the only logger is UNVERIFIED from these sources. Needs a bench check or the fldigi manual's logbook section.
- **Rig interplay and the serial port.** XMLRPC-DOC and RIGCFG confirm that fldigi can use **rigCAT** or **flrig** for rig control, and that the S-meter/power-meter display is "only active if fldigi is configured for xmlrpc control with flrig" (RIGCFG). XMLRPC-DOC says flrig is itself an XML-RPC client of fldigi. **Not verified from any source fetched:** fldigi's hamlib mode, flrig's own XML-RPC port (one search result said it is set under flrig Config->Setup->Server; 12345 appears only as another program's example), and how to stop fldigi and TR4W fighting over the radio's serial port. Principle that follows from the interfaces (an inference, not a documented fact): only one program may own the serial port, so TR4W should own CAT and tell fldigi the frequency through the XML-RPC rig (`rig.take_control`, `rig.set_frequency`, `rig.set_mode`) or fldigi should be set to "no rig control" while TR4W runs CAT. The audio-carrier offset (`modem.get_carrier`) plus the dial frequency TR4W already knows gives the signal frequency. Needs a bench test with a real radio.

## 3. How other loggers integrate (one paragraph each, verifiable only)

- **pyFldigi / fldigi-shell**: Python library and a Perl script (`scripts/fldigi-shell` in the fldigi tarball) that call the XML-RPC methods (XMLRPC-DOC, WIKI, pyfldigi on PyPI via search results). This demonstrates plain method calls over the interface; it is not a logger.
- **logger32, Xlog, flrig**: XMLRPC-DOC states these use the XML-RPC interface. No detail on how.
- **CQRLOG**: a Debian-packaged help page `fldxml.html` exists (search result https://sources.debian.org/src/cqrlog/2.5.2-6/help/fldxml.html). Not fetched; content UNVERIFIED.
- **N1MM+, DXLab, Log4OM, Ham Radio Deluxe**: no documentation was reached that states how, or whether, they drive fldigi. Search results only pointed to a Log4OM forum thread and Log4OM's Remote Control Interface PDF (not read). Nothing is claimed.

## 4. Push versus poll

- XML-RPC is request/response. No method in XMLRPC-DOC subscribes to events or returns a stream. **TR4W must poll.** The documented design for text is `rx.get_data` ("since last query"), which removes the need to track an offset and returns only new bytes. `text.get_rx_length` / `text.get_rx` give an index-based read instead.
- The only push-like mechanism found is the **notifier** with `FLDIGI_NOTIFY_*` variables (MAN); it launches a child process, so it is a poor fit for a persistent logger and its configuration is UNVERIFIED.
- **Polling rate:** no source gives a figure. Suggestion (a guess, label it as such): `rx.get_data` at 4 to 10 Hz while connected (PSK31 is about 31 baud, roughly 4 characters per second); `log.get_call` and friends only when the operator asks or on a slower tick; `main.get_trx_status` at 2 to 4 Hz. Measure on a bench.

## 5. Gotchas

- **Wire format:** XML-RPC is an HTTP POST with an XML body (the XML-RPC standard). XMLRPC-DOC says "plain HTTP"; the method calls on 127.0.0.1:7362 therefore need no TLS. The fetched pages do not spell out the exact request. The fldigi tree has its own XML-RPC implementation in `src/xmlrpcpp/` (XmlRpcClient, XmlRpcServer, XmlRpcValue ...; SRC-TREE), so a standards-conforming client should interoperate. UNVERIFIED by test.
- **Binary values:** `rx.get_data`, `tx.get_data` and `text.get_rx` return type `6` (XML-RPC base64 bytes). The client must decode base64 and treat the payload as bytes, not as a string. `src/xmlrpcpp/XmlRpcBase64.h` exists (SRC-TREE).
- **Threading on the fldigi side:** from `src/network/xmlrpc.cxx` (SRC-TREE): "Methods that change the server state must call XMLRPC_LOCK", with `guard_lock` and a `server_mutex`, and UI changes are marshalled by a `REQ(...)` macro (seen for the waterfall sideband). So the server serialises state-changing calls; a client should still issue requests one at a time from one thread.
- **Security:** the server binds 127.0.0.1 by default. Anything that can reach the port can transmit (`main.tx`) unless denied. If TR4W only needs a subset, the operator can start fldigi with `--xmlrpc-allow`.
- **Dead link:** there is no heartbeat method. A dead fldigi shows as a refused connection or timeout. Use a cheap probe such as `fldigi.name_version` (`s:n`) as the liveness call, with a short request timeout. Not documented as the intended probe; this is an inference.
- **Version differences:** `fldigi.version_struct` exists; deprecated `main.*rig*` names were replaced by `rig.*` (XMLRPC-DOC). `logbook.*` presence varies (see above). Use `fldigi.list` on connect and gate features on what it returns. XMLRPC-DOC is stamped Doxygen 1.9.1 and carries no fldigi version.
- **Another process owns the sound card and CAT.** Starting fldigi is the operator's job (it is an out-of-process GUI). TR4W should not assume it can launch it with specific options on Linux/macOS (UNVERIFIED).

## 6. Mapping onto TR4W

Facts read from TR4W (line numbers from this checkout):

- **MMTTY** (`tr4w/src/uMMTTY.pas`): lines 193-207 state that the whole implementation is Windows-only. "MMTTY is a separate Windows EXE -- launched with WinExec, not loaded as a library -- and every interaction with it is a Win32 window message: PostMessage ... SendMessage to a RichEdit control". Message ids `RXM_*` / `TXM_*` (lines 79-135). Entry points `mmttyProcessMessage`, `PostMmttyMessage` (lines 168-169). On other platforms "the three exported routines do nothing" and `MMTTY.mmttyEngine` stays 0, "which is what every caller already treats as not running" (lines 200-203).
- **WSJT-X** (`tr4w/src/uWSJTX.pas`): `TWSJTXServer` with a UDP listener (`SetUDPPort` line 967, `OnServerRead` line 987); `Start` at 871 deliberately does not set `WSJTXState.Connected` on binding, because "only a heartbeat from WSJT-X proves one" (lines 873-876); the heartbeat arm is at line 1040 and a WSJT-X close message at line 1263. A TCP server exists only if `Settings.Wsjtx.RadioControlEnabled` (lines 806-813). The outbound traffic TR4W sends is a colour/highlight reply (`HighlightCall`, line 1831, `udpServ.SendBuffer('127.0.0.1', PeerPort, ...)` at lines 1921 and 1971). Decodes are evaluated by `EvaluateDecode` (line 1408), `EvaluateCQDecode` (1726), `EvaluateStatus` (1479), `EvaluateLoggedADIF` (1667). I found no routine that sends free text to WSJT-X or sets its mode.
- **`.claude/agents/integrations.md`**: says MMTTY is out-of-process via `WinExec`; WSJT-X is UDP; one QSO dispatcher (`uQsoDispatcher.pas`, `uQsoSinks.pas`) delivers logged QSOs outward; `uInboundQso` (`ParseInboundADIF`, `LogParsedInboundQso`) is the **one path that turns another program's ADIF into a logged QSO**, called by `uWSJTX.EvaluateLoggedADIF` and the N1MM listener, "a future REST POST makes a third caller". That is the seam a fldigi QSO would use if TR4W reads fldigi's logged QSO as ADIF. External loggers live behind `uExternalLoggerFactory` (outbound only).
- **Decoder doc** (`docs/Implementing multiple RTTY Decoders in a Logging Program.md`): it is a Q and A transcript comparing decoders; fldigi appears only as "convenient and cross-platform, but not first choice for RTTY accuracy". It describes no fldigi integration.

Seams a fldigi driver would plug into (names only, not a design):

1. **Link and driver:** a new unit beside `uWSJTX` / `uMMTTY` in the digital-mode layer, started the same way `wsjtx` is (`uProgramMain`, "created at EVERY start and started only when enabled"), with its own settings group in `uSettingsModel`.
2. **Decoded text / callsign into the entry window:** the same pattern as WSJT-X's decode handling (`EvaluateDecode`) and MMTTY's double-click copy (`mmttyProcessChar`), done on the main thread (WSJT-X marshals via `Application.QueueAsyncCall`, per integrations.md).
3. **QSO out:** `uQsoDispatcher` is outbound; fldigi's field values (`log.get_*`) would be read when the operator logs, through `uInboundQso` or the normal `LogContact` path. Not decided.
4. **Macro text:** the CW keyer factory (`uCWKeyerBase`, `LogCW`) is CW only. PSK31 text is not CW. Reuse is limited to the macro/function-key store and token expansion (see `.claude/agents/cw-keying.md`); a send-text sink for digital modes does not exist.
5. **Radio ownership:** the radio factory owns CAT (`uFactoryRadioBase`); a fldigi driver reads `rig.set_frequency` from TR4W's radio state, it does not touch the serial port.

## 7. Comparison checklist: MMTTY, WSJT-X, fldigi

| Item | MMTTY (`uMMTTY.pas`) | WSJT-X (`uWSJTX.pas`) | fldigi (this research) |
| --- | --- | --- | --- |
| Transport | Win32 window messages (PostMessage/SendMessage, RichEdit); lines 193-199 | UDP (Indy server; `SetUDPPort` line 967), optional TCP when radio control is enabled (lines 806-813) | XML-RPC over HTTP, 127.0.0.1:7362 (MAN, XMLRPC-DOC) |
| Send text | Yes, via `RXM_*` window commands (PTT, TX buffer clear; lines 79-102) | Not found in the unit; TR4W only replies with colour highlights (line 1831) | `text.add_tx` (`n:s`) then `main.tx`; `main.abort` |
| Receive text / decodes | Per-character messages `TXM_CHAR` (line 116), `mmttyProcessChar` | Decode, CQ-decode, status and logged-ADIF messages evaluated on the main thread | `rx.get_data` (`6:n`, all since last query); poll |
| Mode select | Not verified in this pass (profile messages exist, `TXM_PROFILE` line 132) | Not found in the unit | `modem.set_by_name` (`s:s`) with names from `modem.get_names` |
| Dead-link detection | Engine handle is 0 when not running (lines 200-203) | Connected only on heartbeat (873-876); close message (1263) | No push; connection failure on a probe such as `fldigi.name_version` (inference) |
| Who owns the radio | TR4W (MMTTY is only a modem; PTT via `RXM_PTT_*`) | Either: WSJT-X controls the radio unless TR4W enables its TCP radio-control path (line 806); `NoteDriving` guards TR4W's own QSY logic against WSJT-X's split moves (integrations.md) | Open: fldigi can use rigCAT or flrig (RIGCFG); a single owner must be chosen (section 2) |
| Cross-platform | No. Windows only by design (193-207) | Yes (UDP) | Yes in principle (HTTP on localhost); no Linux/macOS test has been done |

### Can the three share one seam?

Only partly, and the honest answer is a split.

- A shared **interface** is plausible for four things: link state (connected / not), set mode, send text, and a stream of received text. All three can express those, though they are asymmetric: WSJT-X sends discrete decoded messages with a call and grid in them, not a character stream, and TR4W has no send-text or set-mode code for it (nothing found in `uWSJTX.pas`); MMTTY is a character stream over window messages; fldigi is a polled byte stream with a request/response API.
- The **transport and lifecycle differ enough** that each needs its own unit: MMTTY is Windows messages and has no network at all; WSJT-X is a push UDP listener with threads that marshal to the main thread; fldigi is a pull-based HTTP client that needs its own poll timer and request thread, and a liveness probe.
- Recommendation: **fldigi gets its own unit beside `uWSJTX`** now, with a small class that exposes the four-method surface (link state, set mode, send text, read decodes). Extract the shared interface only when a second implementation (MMTTY or WSJT-X) needs to be called through it by common code; adding the abstraction first would invent behaviour WSJT-X does not have (it never receives free text from TR4W). That matches the house rule of not abstracting before a second caller exists.

## Recommended approach (about 10 lines)

1. Use XML-RPC on 127.0.0.1:7362 only; leave ARQ/KISS alone.
2. On connect call `fldigi.name_version` and `fldigi.list`; gate every feature on the list; show link state from a 1 s probe.
3. Mode: `modem.get_names` then `modem.set_by_name`; carrier: `modem.get_carrier` / `modem.set_carrier`.
4. Receive: poll `rx.get_data` (base64 bytes) around 4 to 10 Hz on a worker thread; hand text to the main thread by `Application.QueueAsyncCall`, as `uWSJTX` does.
5. Send: `text.add_tx` then `main.tx`; abort with `main.abort`; never queue TX the operator did not ask for.
6. Radio: TR4W owns CAT; tell fldigi the dial frequency (`rig.take_control` / `rig.set_frequency`) or set fldigi to no rig control. Bench-test before shipping.
7. Logging: TR4W is the logger; read `log.get_*` into the entry fields on request and log through the existing `LogContact` / `uInboundQso` path. Confirm fldigi's own logbook can be left unused.
8. Keep it a new unit; do not generalise the digital seam until a second consumer exists.

## Open questions for NY4I or a bench test

1. Radio ownership: does TR4W own CAT and feed fldigi the frequency, or does fldigi own the radio (flrig)? Which does the operator want for PSK31 on a K4 or other radio?
2. Is fldigi's own ADIF/logbook left on or off when TR4W logs? Is there a setting to disable it?
3. Operator experience: show fldigi's own window alongside, or render the RX/TX text inside a TR4W window (as the MMTTY form does)?
4. Which PSK modem names does `modem.get_names` return on the fldigi version the operators run? Is the text of PSK31 received with the right case and character set?
5. How should text be framed (auto-CQ, callsign macros, `<RX>` handling) given fldigi's own macro system (`main.run_macro`) exists?
6. Real polling cost and latency of `rx.get_data` on a Windows operator machine; request timeout choice.
7. Does `--xmlrpc-allow` / `--xmlrpc-deny` need to be recommended in the setup wizard?
8. Linux and macOS: where is fldigi installed and is XML-RPC compiled in (package builds vary; MAN says the options exist only if compiled in)?

## UNVERIFIED claims

| Claim | Why unverified | How to verify |
| --- | --- | --- |
| KISS TCP port 7342 | Not in MAN or XMLRPC-DOC | fldigi source (`src/flarq-src/` or `src/misc`), or fldigi manual "Configure ARQ/KISS I/O" |
| `rx.get_data` returns only new bytes since the last call (destructive read) | Only the doc sentence "since last query" | Bench or source `Rx_get_data` |
| Exact argument shape of `text.get_rx` | Signature `6:i` lists one integer for a (start, length) pair | Source or a test call |
| Names `BPSK31`, `QPSK31` in `modem.get_names` | No list fetched | Call `modem.get_names` |
| `log.set_call` and the exchange setter exist under those names | Only seen via a summary row | `fldigi.list` |
| `logbook.*` methods | Only a class name seen in source | `fldigi.list` per version |
| fldigi can disable its own logging | Not in sources fetched | fldigi manual / bench |
| hamlib as fldigi rig option; flrig XML-RPC port; avoiding serial fights | Not in sources fetched | fldigi manual config section, flrig docs, bench |
| Event/push mechanism: the notifier's configuration and events | Only env variable names in MAN | fldigi manual / source |
| `fldigi.name_version` as a good liveness probe | Inference | Bench with fldigi killed |
| Polling rates 4 to 10 Hz | Guess | Bench |
| Wire format exactly standard XML-RPC over HTTP POST | Standard assumption; docs say "plain HTTP" only | Capture one request |
| Shared-memory IPC keys' purpose | Names only in MAN | Source |
| How N1MM+, DXLab, Log4OM, HRD integrate with fldigi | No documentation reached | Their manuals |
| MMTTY mode selection details (`TXM_PROFILE` meaning) | Constant name only read | Read uMMTTY fully |
| WSJT-X TCP server purpose (radio control) | Only the setting name and server creation read | Read `IdTCPServer1Execute` |
