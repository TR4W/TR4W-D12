# The WRL contact API, as TR4W uses it

World Radio League (WRL) receives each contact with `POST /v1/contacts` and later
changes with `PATCH` and `DELETE`. Spec: https://api.worldradioleague.com/v1/openapi.json
(OpenAPI **1.1.0**); reference page https://worldradioleague.com/developer/.

## Where the code is

| What | Where |
| ---- | ----- |
| ADIF contact to WRL JSON | `tr4w/src/uWRLContact.pas` (`WRLContactFromADIF`) |
| Requests, PATCH diff, answers | `tr4w/src/uWRLClient.pas` |
| Durable queue and worker | `tr4w/src/uWRLExternalLogger.pas`, `uWRLWorker.pas` |
| Tests | `tr4w/test/unit/uTestWRLDelivery.pas` |

The JSON is made from the contest's own ADIF record (`ADIFContactForExternal`), so WRL
sees exactly what the ADIF export writes. The adapter knows ADIF and WRL field names and
no contest rules. The ADIF is not changed for WRL.

## Fields sent

| WRL field | ADIF tag |
| --------- | -------- |
| `call` | `CALL` |
| `band` | `BAND` |
| `freq` (MHz, number) | `FREQ` |
| `timestamp.qsoDate`, `timestamp.timeOn` | `QSO_DATE`, `TIME_ON` |
| `mode` | `SUBMODE`, else `MODE` |
| `stationCallsign` | `STATION_CALLSIGN`, else the logging call |
| `operator` | `OPERATOR`, else the station call |
| `rstSent`, `rstRcvd` | `RST_SENT`, `RST_RCVD` |
| `txPwr` | `TX_PWR` |
| `name`, `gridsquare`, `myGridsquare`, `qth` | `NAME`, `GRIDSQUARE`, `MY_GRIDSQUARE`, `QTH` |
| `state` | `STATE`, else the parks' location (below) |
| `notes` | `COMMENT`, then `CONTEST_ID: sent <STX_STRING>, rcvd <SRX_STRING>`, at most 2000 characters |
| `myActivities`, `theirActivities` | `POTA_REF`, `SOTA_REF`, `WWFF_REF`, `IOTA` (mine: the same tags with `MY_`) |
| `logbookId`, `programId` (`TR4W`) | added by the client on a POST only |

A field with no value is `null`; the client removes nulls before sending, and refuses to
clear a field WRL already holds (`FIELD_CLEAR_UNSUPPORTED`).

## Activities

Each side is an array of `{type, ref}`, one per reference, in ADIF order (the first is WRL's
primary by default). `ref` is the reference **as the programme publishes it** (`US-0662`). An
unknown reference refuses the WHOLE contact (`UNKNOWN_ACTIVITY_REFERENCE`).

- **No location.** POTA's ADIF may write a located park, `US-4562@US-CA` (ADIF 3.1.8
  `POTARef`). WRL gets `US-4562`; the location is not part of the reference.
- **At most 7 per side** (the spec's `maxItems`). A side with more sends its FIRST 7, the
  contact is still sent, and the delivery notice says how many were left out
  (`SWRLActivitiesLeftOut`). The payload carries the count in a key of its own,
  `activitiesLeftOut`, which the client reads and removes before the request.
- A PATCH replaces an activity side in full (`[]` clears it).

## State

`state` is the contacted station's state or province. TR4W sends the ADIF `STATE` when the
record has one; POTA writes the state typed in the exchange there (`599 OH`,
`599 US-1880 FL`). Otherwise, when the `POTA_REF` parks carry a location and EVERY located park
names the SAME US state or Canadian province (`US-4562@US-CA` gives `CA`), that subdivision
(`uPOTAReference.SharedStateOfPOTAReferences`); two different states, or a location that is
not a state, give no state. A guess is never sent. The `@location` itself is dropped from
the references as above.

## Pointing TR4W at a mock WRL server

`--wrl-api <url>` (or `--wrl-api=<url>`) on the command line replaces the API base
address for every WRL request: contacts, the key check, the logbook list and Create
logbook. It is **command line only** (NY4I, 2026-12-22): no setting, no Preferences
field, nothing written to `tr4w.json`, so an operator cannot change it by accident.
File > Open Log passes it to the relaunched program, as it passes `--settings`.

```
tr4w_fpc.exe --wrl-api https://localhost:8443/v1
```

- **The mock must serve https.** The shared HTTP layer sends a bearer token over https
  only (`hfAuthPolicy`), and NY4I kept that check: an `http://` address is accepted as
  an address, but delivery to it is refused with `WRL_AUTH_POLICY` before anything is
  sent. Serve https on localhost with a self-signed certificate and turn the WRL
  logger's **Verify server certificate** box off.
- **It is never invisible.** At startup `tr4w.log` carries a warning naming the
  address, and the WRL row's status text ends with `[API address: <url>]`.
- **An invalid value** (no scheme, not http/https, no host, `user:password@`, a space)
  is refused with an error in `tr4w.log`, and the real address is used.
- One function answers the address: `uExternalLoggerActions.WRLApiBase`; the real one
  is `WRL_API_DEFAULT_BASE`. Details: `docs/EXTERNAL_LOGGERS_DESIGN.md`.

## Probe: TR4W's WRL code against a mock, without the window

`tr4w/test/bench/bench_wrl.lpr` (built by `tr4w\build\Build-Bench.ps1`) runs the real
`WRLContactFromADIF` and the real `TWRLClient` over the real shared HTTP layer against a
mock WRL server and prints, per case, the request, the JSON body, the status, the answer
and the operator notice, with a PASS/FAIL line. The cases: their two-fer, a located park
(state from the location), my two-fer, 8 parks (7 sent and the notice), an edit (a PATCH of
the changed side only) and a delete; then it reads each contact back from the mock. Exit
code 0 only if every check passed. It takes `--wrl-api` the way the application does and
refuses to run without it, so it cannot reach the real service.

```
openssl req -config NUL -x509 -newkey rsa:2048 -nodes -keyout mock-key.pem -out mock-cert.pem -days 7 -subj "/CN=localhost" -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
python mock_wrl.py --host 127.0.0.1 --port 8766 --db probe.sqlite3 --certfile mock-cert.pem --keyfile mock-key.pem
bench_wrl.exe --wrl-api https://127.0.0.1:8766/v1 --key any-token --no-verify
```

Copy `libeay32.dll` and `ssleay32.dll` (`tr4w\redist\x86_64-win64`) beside the exe, and use a
new database file for each run (the mock calls a repeated call, band, mode and time a
duplicate). `--no-verify` is the WRL logger's "Verify server certificate" box turned off.

## Answers

`DUPLICATE_CONTACT` is treated as delivered (the contact is at WRL; its id is unknown, so a
later edit or delete is a no-op). HTTP 401/403 pause delivery; 429 honors `Retry-After`; a
POST whose answer was lost is never retried blindly (uncertain).
