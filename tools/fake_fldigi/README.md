# fake_fldigi: a stand-in fldigi XML-RPC server for testing TR4W

## What this proves and what it does not

It exercises TR4W's side: the XML-RPC client (`uFldigiXmlRpc`), the engine
(`uFldigiEngine`), the RX tokenizer and the Digital window. It proves NOTHING
about fldigi: not its decoding, not its TX timing, not other modems, not its
real quirks.

**A failure seen only against this fake is reproduced against a real fldigi
before anyone changes TR4W code** (NY4I: do not debug the mock).

**Never start it on 7362 while a real fldigi runs on this PC.** Tests use port 0.

## Where each reply comes from

The source is fldigi's (`C:\Users\toms\projects\fldigi\src`); the citations are in
`fake_fldigi.py` beside each reply.

- HTTP: `HTTP/1.1 200 OK`, `Server: XMLRPC++ 0.8`, `Content-Type: text/xml`,
  `Content-length` (XmlRpcServer.cpp generateHeader). The connection is kept
  alive unless the request says `Connection: close` (XmlRpcServerConnection.cpp).
- Envelope: RESPONSE_1 / RESPONSE_2 (XmlRpcServer.cpp:490-496).
- A string is a bare `<value>text</value>`, XML-escaped with the five entities.
- A no-value method (`text.add_tx`, `text.clear_tx`, `main.tx`, `main.rx`,
  `main.abort`) answers `<value></value>`, not `<nil/>`: `value_nil` is a default
  `XmlRpcValue` (xmlrpc.cxx:109).
- base64 (`rx.get_data`, `tx.get_data`) has a bare `\n` after every 18 quads
  (XmlRpcBase64.h put()).
- An unknown method is fault -1, `<name>: unknown method name` (XmlRpcServer.cpp:353).
- One global RX buffer and one TX buffer; a read returns and clears it
  (fl_digi.cxx get_rx_data / get_tx_data).
- `main.get_trx_state` answers `TX` or `RX` (xmlrpc.cxx:2108).
- `^r` in the TX text clears the text and ends the transmission; it is not sent
  (fl_digi.cxx:9938).
- A real session log (`fldigi.files\debug\status_log.txt`, fldigi 4.2.13) confirms
  the call order and the state values only, never wire bytes.

## UNVERIFIED or FAKE-DEFINED (not fldigi behaviour)

- **TX timing** is counted in `main.get_trx_state` polls, not time
  (`--tx-chars-per-poll`, default 64). The first poll after `main.tx` always answers TX.
- **`main.rx` / `main.abort`** go to RX at once and drop unsent text: UNVERIFIED.
- **Methods it does not model** (`fldigi.name_version`, `modem.*`, `main.tune`,
  `rxtx.get_data`) fault with `not modelled by fake_fldigi`. That is NOT what fldigi does.
- **`--stall-after N`** (once, for `--stall-seconds`, default 12) and
  **`--reject-main-tx N`** (answers but never transmits) are fake-only symptoms
  for TR4W's link-down and retry paths.
- **`GET /feed?text=...`** on the same port appends text to the RX buffer. This is a
  test control, not part of fldigi.

## Use

```
python tools/fake_fldigi/fake_fldigi.py --port 17362 --rx-script tools/fake_fldigi/scripts/wfd-exchange.txt
python -I -m unittest discover -s tools/fake_fldigi -p "test_*.py"
```

`--rx-script` bytes are fed exactly as on disk (CR/LF included), `--rx-chunk` bytes
(default 8) every `--rx-interval` seconds (default 0.3), starting at the first
`rx.get_data`. Each call is printed as one line (method, short args, reply);
`--log FILE` appends the same lines. `--upstream HOST:PORT --record FILE` passes
requests through to a real fldigi and records raw request/reply pairs. That has
been tested fake-to-fake only, never against a real fldigi.

Scripts: `wfd-exchange.txt`, `cq-lowercase.txt`, `poor-copy.txt`, `two-callers.txt`.

GUI case: `fldigi-rx` (`tools/gui_test/bench_fldigi.py`, port 17362 on the guest).
On 2026-12-13 it FAILS on a TR4W defect: a saved fldigi port is ignored at
startup (see `.claude/agents/fldigi.md`).
