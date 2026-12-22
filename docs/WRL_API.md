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
record has one. Otherwise, when the `POTA_REF` parks carry a location and EVERY located park
names the SAME US state or Canadian province (`US-4562@US-CA` gives `CA`), that subdivision
(`uPOTAReference.SharedStateOfPOTAReferences`); two different states, or a location that is
not a state, give no state. A guess is never sent. The `@location` itself is dropped from
the references as above.

## Answers

`DUPLICATE_CONTACT` is treated as delivered (the contact is at WRL; its id is unknown, so a
later edit or delete is a no-op). HTTP 401/403 pause delivery; 429 honors `Retry-After`; a
POST whose answer was lost is never retried blindly (uncertain).
