# What Enter does between the call and exchange fields (issue #451)

Observed 2026-12-10 on the Windows GUI test VM, against one frozen build. This
is a map of **today's** behaviour, made to be re-run against a fix. Nothing in
the program was changed.

| item | value |
| ---- | ----- |
| exe | `tr4w_fpc.exe` 5.1.16, SHA256 `2d4e112c38c8992d92130f5a4e5a6bb2c36b5206af7d90a28542d6672930c622` (a frozen copy of the 2026-12-10 05:00 build-out exe; source revision unknown) |
| driver | `tools/gui_test/bench_enter.py` (phases `bench-enter-<group>`), report `tools/gui_test/enter_report.py` |
| fixture | a backup-API clone of the IARU HF corpus log (`tr4w/test/corpus/iaru_hf_2026_ny4i/log.db`), the suite's settings (no radio, no keyer, `DebugLevel` raised to trace for the run) |
| suites | `build-out/gui-regression/<suite>/enter-*/bench-enter-*/enter-<group>.json` (local, not committed), listed per table |

## How each thing was observed

Every claim below is **observed** unless it says *predicted* (taken from the
code-reading comment on issue #451) or *not run*.

- **Call, exchange, focus**: the two visible Edit controls of the main window
  and the thread's focus handle (`GetGUIThreadInfo`), read after each action
  and a 5 s settle.
- **Logged QSOs**: the `qso` table of the run's contest log, read-only, rows
  added since the previous observation (`callsign`, `exchange_received`,
  `rcvd_zone`, ...).
- **Status text**: every visible caption of the main window; the report keeps
  the captions that are new since the previous observation.
- **What was keyed**: `tr4w.log`, sliced by byte offset per action. The lines
  `CrypticCWString = [...]` (the message as written, before expansion: `\` is
  my call, `}` the corrected call, `%` the TU message ...) and
  `[AddStringToBuffer] Adding (...)` (the expanded text) are the text handed
  to the CW keyer. The keyer is the CPU keyer with **no line**, so this is the
  text TR4W *asked to key*, with its real timing (the CW thread runs); nothing
  reaches a radio. It is what the operator would have heard.
  - **Not observable**: auto-send characters after the first trigger go
    through `ActiveCWKeyer.SendChar`, which logs nothing; only the
    `[CallWindowKeyDownProc] Key pressed` trace shows they arrived.
  - **Not observable**: phone. Voice (DVP) sends write no log line and no
    voice keyer is configured, so for phone only screen and QSOs are recorded.
- Input is real keystrokes (`send_keys`) into the field the mouse clicked, as
  an operator does; Tab is NOT used to move between fields (in CQ mode Tab
  switches to S&P). Partial correction = click the call, Home, Right to the
  first differing character, Delete, type the new one. Erase = End and
  Backspace over the whole call, then type the new call.
- Calls are made up. `VE3X..` prefills zone 4 and `VK3X..` zone 59 in this
  contest, so a stale prefill is visible in the logged zone.
- Plain Enter is safe only because the fixture has no radio and no keyer; the
  driver refuses to run otherwise.

## How to re-run

```powershell
python tools/gui_test/run_suite.py --exe <exe> --data-root C:\tr4w-d12\tr4w\target --case enter-cq --case enter-sp --case enter-autosend
python tools/gui_test/run_suite.py --exe <exe> --data-root C:\tr4w-d12\tr4w\target --case enter-commands --case enter-dupe --case enter-phone
python tools/gui_test/run_suite.py --exe <exe> --data-root C:\tr4w-d12\tr4w\target --case enter-leave --case enter-single
python tools/gui_test/run_suite.py --exe <exe> --data-root C:\tr4w-d12\tr4w\target --case enter-serial --case enter-recheck
python tools/gui_test/enter_report.py build-out\gui-regression\<suite>
```

Keep each invocation to two or three groups (each takes 2-3 minutes plus the
seed). `--exe` needs the matching `.dbg`, DLLs, `cacert.pem` and `help\`
beside it; `--data-root` is needed when the exe is not in `build-out`. A
phase passes unless the driver fails or the program dies: it records, it does
not judge. The cases are the table `CASES` in `bench_enter.py`.

## Common to every CW case (observed)

- First Enter on call A in CQ mode keys `A 599 0` (`CrypticCWString` `[A]`
  then `[ 599 0]`; the `0` is this fixture's empty own zone), moves focus to
  the exchange and prefills the zone from CTY.DAT (` 4` for VE3).
- An Enter on an EMPTY call in CQ mode keys the CQ message
  (`CQ CQ NY4I  NY4I TEST`). So the "second Enter" after a QSO was logged by
  the first one sends a CQ; this is recorded, not a defect claim.
- The exchange `ZZZ` was **not** refused in IARU HF: it was logged as
  `exchange_received ZZZ` with `rcvd_zone 59` (the CTY zone). An exchange
  that really fails to parse is in the `serial` group (CW Open) below.

## CW, CQ mode (suite `20261210T152418-51f497`, group `cq`)

A = call typed first, B = corrected call. "Keyed" is the `CrypticCWString`
(`}` = the corrected part of the call, `%` = TU message, `\` = my call).

| case | expected from code (#451 comment) | Enter in the call window (observed) | second Enter (observed) |
| ---- | --------------------------------- | ----------------------------------- | ----------------------- |
| 1 typed `11`, VE3XQA -> VK3XQA | logs at once, cursor position irrelevant | **logged** VK3XQA zone 11; keyed `} OK %TU \ TEST` (heard `VK3 OK TU NY4I TEST`); both fields clear, focus call | empty call: keyed CQ |
| 2 untouched prefill ` 4`, VE3XQB -> VK3XQB | prefill replaced first, that Enter does not log | **not logged**; exchange became ` 59`, focus moved to exchange, nothing keyed | **logged** VK3XQB zone 59; keyed `} OK %TU \ TEST` |
| 4 typed `11`, then call erased and VK3XQE typed | erasing clears the typed exchange; "call sent" reset | the typed `11` was **cleared** when the call was erased; Enter acted as a new first Enter: keyed `VK3XQE 599 0`, prefill ` 59`, focus exchange | **logged** VK3XQE zone 59; keyed `TU \ TEST` (no correction `}`) |
| 5 `ZZZ`, VE3XQF -> VK3XQF | no prediction | **logged** VK3XQF exchange `ZZZ`, zone 59; keyed `} OK %TU \ TEST` | empty call: keyed CQ |

Run 1 of the same group (suite `20261210T152056-a46128`) corrected VE3 -> VE2,
whose prefill is also 4: there case 2 **logged on the first Enter** in the
call window (VE2XQB zone 4). The prefill replacement changed nothing, so the
Enter went on to log. That is consistent with run 2, and is why the calls were
changed to VK3 (zone 59).

## CW, S&P mode (group `sp`, entered with Tab on an empty call)

Suite `20261210T153235-9129a7` (all four cases in S&P; the op-mode caption
read `SP` before each). An Enter on an EMPTY call in S&P keyed the CQ message
**and put the program in CQ mode** (caption `SP` -> `CQ`, observed every
case), so the driver presses Tab back into S&P before each case. (The first
S&P run, suite `20261210T152418-51f497`, did not, and only its case 3a was
S&P.)

In S&P the first Enter on the call keyed `DE NY4I` (my call), moved focus to
the exchange and prefilled ` 4`.

| case | expected from code (#451 comment) | Enter in the call window (observed) | second Enter (observed) |
| ---- | --------------------------------- | ----------------------------------- | ----------------------- |
| 3a typed `11`, VE3XRA -> VK3XRA | sends the S&P exchange and logs | **confirmed**: logged VK3XRA zone 11; keyed ` 599 0`; fields clear | empty call: keyed CQ, mode -> CQ |
| 3b untouched prefill ` 4`, VE3XRB -> VK3XRB | stale prefill NOT replaced: the old call's prefill is logged under the new call | **confirmed**: logged **VK3XRB with zone 4** (VE3's prefill; VK3 is 59); keyed ` 599 0`; the prefill was never replaced | empty call: keyed CQ, mode -> CQ |
| 4 typed `11`, call erased, VK3XRE typed | (the prediction for clearing is for CQ) | the typed `11` **survived** the erase (unlike CQ); Enter **logged** VK3XRE zone 11, keyed ` 599 0`; nothing keyed again for the new call | empty call: keyed CQ, mode -> CQ |
| 5 `ZZZ`, VE3XRF -> VK3XRF | no prediction | logged VK3XRF exchange `ZZZ` zone 59 (IARU accepts it; see case 5 below) | empty call: keyed CQ, mode -> CQ |

## CW, CQ mode, AUTO SEND CHARACTER COUNT 2 (group `autosend`)

Suite `20261210T152418-51f497`. While auto-send runs, only the trigger is
logged (`[AddStringToBuffer] Adding (VE)` after the 2nd character); the rest
of the call goes through `SendChar` and is not logged (see above).

| case | expected from code (#451 comment) | observed |
| ---- | --------------------------------- | -------- |
| 6a typed `11`, VE3XSA -> VK3XSA (partial) | no prediction | typing VE3XSA: auto-send started at `VE`; first Enter keyed only ` 599 0`; editing the call keyed **nothing**; Enter in the call window **logged** VK3XSA zone 11, keyed `} OK %TU \ TEST`; second Enter keyed CQ |
| 6b typed `11`, call erased, VK3XSE typed | erasing resets "call sent", so retyping keys it again | **confirmed**: typed `11` cleared; retyping started auto-send again (`VK` handed to the buffer); Enter keyed ` 599 0`, prefill ` 59`, no log; second Enter **logged** VK3XSE zone 59, keyed `TU \ TEST` |
| 7 `OPON` from an empty call | auto-send does not skip named commands; may key | **confirmed**: `OP` was handed to the CW buffer as the 2nd letter was typed. Enter opened a window titled `TR4W` (the operator-callsign prompt, see the commands group; the driver pressed Escape); log shows `[TuneOnFreq] Enter: CallWindowString="OPON"` |
| 7 `OPON` mid-QSO (first Enter on VE3XSG, typed `11`, call erased, OPON typed) | commands clear the call and reset the sent state | erasing cleared the typed exchange; typing OPON keyed **nothing** this time; Enter opened the same `TR4W` window; no QSO; second Enter keyed nothing |

**Auto-send after the OPON window: reproduced** (group `recheck`, suite
`20261210T153743-8c725b`). With auto-send 2: VE3XYA before OPON started
auto-send at `VE`. OPON then opened the operator prompt, which was cancelled
with Escape. On the **next** call, VE3XYB, auto-send did **not** start, and its
first Enter keyed the whole `VE3XYB 599 0`. On the call after that, VE3XYC,
auto-send started at `VE` again. So exactly one call after the cancelled
operator prompt loses auto-send. Why is not known: this map reads no code.
Whether pressing OK instead of Cancel behaves the same was not run.

## Commands typed in the call window, no auto-send (group `commands`)

Suite `20261210T153235-9129a7`, CQ mode. "Mid-QSO" = first Enter on a VE3
call, exchange `11` typed, the call erased and the command typed in its place.

| case | expected from code (#451 comment) | Enter (observed) | second Enter (observed) |
| ---- | --------------------------------- | ---------------- | ----------------------- |
| `OPON` from empty | checked first, clears the call | nothing keyed; a window titled `TR4W` opens. OCR of it: **"Enter current operator callsign :" with OK and Cancel** (`window-1.png`). The driver pressed Escape (Cancel) | -- |
| `OPON` mid-QSO | as above | the erase had already cleared `11`; same operator prompt, nothing keyed; no QSO | nothing keyed, nothing logged |
| `TXON` from empty | may fall through into Enter processing | **confirmed, falls through**: log `Calling tPTTVIACAT with true`, then TXON is treated as a CALLSIGN: keyed `TXON 599 0`, focus exchange, prefill ` 27` (France) | -- (reset) |
| `TXOFF` from empty | as TXON | **falls through**: no `tPTTVIACAT` debug line (TXOFF has none), keyed `TXOFF 599 0`, prefill ` 27` | -- (reset) |
| `TXON` mid-QSO | as above | PTT call, then keyed `TXON 599 0`, prefill ` 27` | **logged a QSO with call `TXON`**, zone 27, keyed `TU \ TEST` (PTT called again first) |
| `TXOFF` mid-QSO | as above | keyed `TXOFF 599 0`, prefill ` 27` | **logged a QSO with call `TXOFF`**, zone 27, keyed `TU \ TEST` |

With no radio the PTT call does nothing observable; only the log line shows it ran.

## Exchange that does not parse, serial-number contest (group `serial`)

Suite `20261210T153743-8c725b`, the seed's CW Open log (serial + name; my
call W1AW), CQ mode. There is no prefill here: after the first Enter the
exchange holds a single space. The first Enter keys `<call> <serial> TOM`.

| case | expected from code | Enter in the call window (observed) | second Enter (observed) |
| ---- | ------------------ | ----------------------------------- | ----------------------- |
| typed `5 BOB`, K1XQA -> K2XQA (control) | logs at once (as IARU case 1) | **logged** K2XQA, serial 5, name BOB; keyed `} OK %TU \ TEST` | empty call: keyed CQ |
| `ZZZ`, K1XQB -> K2XQB | no prediction | **not logged**; status **"No QSO number found!!"**; nothing keyed; call `K2XQB` and `ZZZ` stay; focus **stays in the call field** | the same again: message, nothing keyed, no QSO |
| `ZZZ`, call unchanged (K1XQC, the operator clicks back into the call field and presses Enter) | no prediction | the same: "No QSO number found!!" (`[QuickDisplay]` log line), nothing keyed, no QSO, focus call | the same |

The corrected call is NOT re-sent while the exchange is refused; it would be
sent only by the Enter that logs (the control row's `}`), which was not
reached here because the exchange was never fixed.

## Corrected into a dupe, AUTO DUPE ENABLE CQ on (group `dupe`)

Suite `20261210T153743-8c725b`, CQ mode, IARU. VK3XQD was logged first
(zone 59). Then VE3XQD was worked: first Enter, `11` typed, and the call
corrected to VK3XQD (the screen showed `QSOB4` as soon as the call matched).

| step | expected from code (#451 comment) | observed |
| ---- | --------------------------------- | -------- |
| Enter in the call window | takes the B4 path and appears to send the call and exchange again | **confirmed**: keyed `VK3XQD 599 0` again (log: `exchange '59 ' from this contest's log (1 QSO(s) already with the call)`); focus moves to the exchange, which keeps `11`; **no QSO** |
| second Enter (cursor now in the exchange) | no prediction | keyed `VK3XQD 599 0` **again**; still no QSO; every further Enter would repeat this (two observed) |

## Digital, by accident (suite `20261210T154300-db5611`, group `phone`, first attempt)

One Alt-M from CW switched to **DIGI**, not phone (caption `160DIGI`), so this
run is digital: QSOs logged with mode `DIGITAL`. The text below is what TR4W
handed to the CW buffer (the log lines are the same). No MMTTY was running, so
nothing was transmitted. The driver now presses Alt-M until the caption says SSB.

| case | observed |
| ---- | -------- |
| CQ typed `11`, VE3XUA -> VK3XUA | as CW CQ case 1: Enter in the call window **logged** VK3XUA zone 11, sent `} OK %TU \ TEST` |
| CQ prefill, VE3XUB -> VK3XUB | as CW CQ case 2: the first Enter replaced the prefill with ` 59` and did not log; the second Enter logged zone 59 |
| S&P typed, VE3XUC -> VK3XUC | first Enter sent `VE3XUC DE NY4I NY4I` (CW S&P sent only `DE NY4I`); Enter in the call window **logged** zone 11, sent ` 599 0` |
| S&P prefill, VE3XUD -> VK3XUD | **stale prefill logged**: VK3XUD with zone **4**, as in CW S&P 3b |

## Phone (group `phone`, suite `20261210T154815-d9b0bb`)

A second Alt-M reached `160SSB`. QSOs were logged as SSB with RST 59.
**Nothing sent on phone is observable** (no CW text, no voice log lines), so
the "sent" column cannot be filled. Screen, focus and QSOs:

| case | expected from code (#451 comment) | Enter in the call window (observed) | second Enter (observed) |
| ---- | --------------------------------- | ----------------------------------- | ----------------------- |
| CQ typed `11`, VE3XUA -> VK3XUA | logs at once | **logged** VK3XUA zone 11; fields clear | nothing logged; CQ counter +1 (the CQ message was started; its audio is not observable) |
| CQ prefill, VE3XUB -> VK3XUB | prefill replaced first, no log | **confirmed**: prefill became ` 59`, no log, focus exchange | **logged** zone 59 |
| S&P typed, VE3XUC -> VK3XUC | sends the S&P exchange and logs | **logged** zone 11 | mode returned to CQ (caption `CQ`) and the CQ counter moved, as in CW S&P |
| S&P prefill, VE3XUD -> VK3XUD | stale prefill logged under the new call | **confirmed**: logged VK3XUD with zone **4** (VE3's prefill) | mode returned to CQ |

## LEAVE CURSOR IN CALL WINDOW on (group `leave`, suite `20261210T154300-db5611`)

The first Enter kept the focus in the **call** field (the exchange was still
prefilled ` 4`). With that one difference, both cases matched CW CQ cases 1 and 2:

| case | expected from code | observed |
| ---- | ------------------ | -------- |
| typed `11`, VE3XVA -> VK3XVA | cursor position makes no difference | **confirmed**: Enter **logged** VK3XVA zone 11, keyed `} OK %TU \ TEST` |
| prefill, VE3XVB -> VK3XVB | prefill replaced first, no log | **confirmed**: the prefill became ` 59`, no log, nothing keyed, focus stayed in the call field; the second Enter logged zone 59 |

## LOG WITH SINGLE ENTER on (group `single`, suite `20261210T154300-db5611`)

**Case 1 cannot happen with this setting.** The first Enter on VE3XWA logged
the QSO at once with the prefilled zone 4 and keyed `VE3XWA 599 0` followed by
`TU NY4I TEST`. The fields cleared, so there was nothing left to correct.
(Driver artefact: it then edited the empty call field into `K`, and TR4W
answered "K has improper syntax!!" and "Not enough info in exchange!!". That
says nothing about #451.) Correcting a call under this setting needs a
different sequence; it was not run.

## Escape (groups `escape-cq`, `escape-sp`, `escape-autosend`)

**A DIFFERENT EXE:** the 11:05 build-out exe (with today's changes), SHA256
`34d07803cf549020dc7fd6bb98e95face338d9539fe123cd8fec4d4cbee94c54`. Suite
`20261210T161400-446830`, all three groups PASS (observation only). The
Enter tables above were made on the earlier exe and were NOT re-run on this one.

**The branches of `Escape_proc`** (read from MainUnit.pas; the only code read
for this map), in order:
1. phone/FM with a DVK radio: play memory 0;
2. CW: `KeyerCAT.StopSending` (no CAT here);
3. `TryKillAutoCQ`;
4. digital with MMTTY transmitting: back to receive, then exit;
5. **CW still being sent** (or DVP on): auto-send off, flush the CW buffer and
   PTT, then **exit, leaving both fields alone**;
6. SO2R TR2 state with no call: clear both fields and swap radios;
7. **cursor in the exchange**: clear the exchange, move focus to the call, exit;
8. **call present**: clear the call and reset the sent flags (call, exchange
   and 73 sent);
9. exchange present: clear it, exit;
10. the rest: SO2R TR1, the dupe window and lists; in S&P with no call,
    `EscapeExitsSearchAndPounce` returns to CQ.

**"Still sending" CAN be reproduced.** The CPU keyer has no line, but its CW
thread plays the message with real timing. An Escape pressed 0.6 s after Enter
or F1 takes branch 5; the log line is `[FlushCWBufferAndClearPTT] called from
MainUnit: typing while CW still being sent`. What cannot be observed is the
moment the sound actually stops (there is no line to watch). The text logged
for a message is everything that was queued, not what was sent before the flush.

Each row is one sequence. Every Escape and every Enter was observed.

| case | Escape (observed) | the next Enter(s) (observed) |
| ---- | ----------------- | ---------------------------- |
| a1 CQ: Enter on VE3XEA, Escape 0.6 s later | **flush** (branch 5); call `VE3XEA`, prefill ` 4` and focus in the exchange all stay | Enter **logged** VE3XEA zone 4 and keyed only `TU NY4I TEST`: the program treats the interrupted call and exchange as sent |
| a1 S&P: the same | flush; fields stay | Enter **logged** with ` 599 0` keyed (the S&P exchange); `DE NY4I` is not repeated |
| a2 CQ: F1 (CQ), Escape 0.8 s later | flush | Enter on the empty call keys the CQ message again |
| b CQ and S&P: call typed, idle | the call is cleared (`Clearing main call window (Escape (call found))`), focus call | after retyping, Enter is a normal first Enter |
| c1/c2/c3 CQ: after the first Enter, cursor in the exchange (typed `11` / prefill / emptied) | **in all three: the exchange is cleared, the call kept, focus to the call** (branch 7); the typed `11` is lost | Enter puts the prefill ` 4` back in the exchange and **keys nothing** (the call still counts as sent); the second Enter logs zone 4 with `TU NY4I TEST` |
| c1/c2/c3 S&P: the same | the same | Enter keys **`DE NY4I` again** and restores ` 4`; the second Enter logs, keying ` 599 0` |
| d1/d2/d3 CQ and S&P: the same, cursor clicked into the call | **one Escape clears BOTH fields** (call and exchange), focus call; the QSO is abandoned | Enter on the empty call keys the CQ message; in S&P it also switches to CQ mode |
| e CQ: cursor in the exchange with `11`, Escape x3 | 1st: clears the exchange (call kept); 2nd: clears the call; 3rd: nothing visible | Enter keys CQ |
| e S&P: the same | 1st and 2nd as in CQ; **3rd: S&P -> CQ** (op-mode caption) | Enter keys CQ |
| f1 auto-send 2: VE3XEF typed, Escape at once | flush (branch 5); **the call stays** | Enter keyed the **whole call again**, `VE3XEF 599 0`; the second Enter logged it |
| f2 auto-send 2: VE3XEG typed, **5 s idle**, then Escape | **still branch 5 (flush) after 5 s idle; the call was NOT cleared** | the driver typed VE3XEG again, assuming Escape had cleared it, and got `VE3XEGVE3XEG`. Enter keyed it whole and the second Enter **logged a QSO with call `VE3XEGVE3XEG`**. That garbled call is a driver artefact. The observation that counts: Escape did not clear an idle auto-sent call, because the keyer still reported "sending" 5 s later |
| g auto-CQ: Alt-Q | opens the **Auto-CQ** dialog (OCR: "Press the memory key you want to repeat", listening time 3000 ms, OK/Cancel). F1 was refused (`accelerator suppressed: frmAutoCQ is modal`); Escape closed the dialog | **auto-CQ was never started**, so Escape *during* auto-CQ was not reached |
| h `OPON` prompt open | Escape closes the prompt (Cancel) and the call field is empty | the next call works normally (a full first Enter) |

**Not observed for Escape:** when the sound actually stops; phone/DVK and
digital/MMTTY (branches 1 and 4); SO2R (6, 10); Escape during a running
auto-CQ; `EscapeExitsSearchAndPounce` off (only its default was seen).

## Live K4 variant (PREPARED, NOT RUN)

Groups `enter-k4-cq`, `enter-k4-sp`, `enter-k4-escape`, `enter-k4-autosend` and
`enter-k4-txon` (`bench_enter.K4_CASES`) repeat the key cases with **real
keying, CW by CAT on the K4**. They are opt-in (`run_suite.OPT_IN_CASES`) and
need the K4 in **TX TEST**.

**Safety.**
- `bench_enter.K4Gate` starts with bench_k4's own gate, unchanged: wait for the
  link, then for `[TX inhibit] ON -- the radio reports: TX test mode`.
- It then checks before **every** keystroke except a bare Escape:
  - no `[TX inhibit] OFF` since the ON line;
  - a `(TS1;)` reply from the radio within the last 15 s;
  - the displayed mode is CW.
- Any miss aborts the run. A `finally` presses Escape (the K4's `KY <04>;RX;`)
  before the program closes.
- TXON is always followed by TXOFF and Escape in a `finally`.

**Settings.** `k4_fixture.py` copies ONE radio (default `K4D-278`; refused if
it is not a network K4 or carries credentials) from the operator's library,
read only. It adds a profile `K4 SO1R` (radio 1, CW output CAT) to the suite
fixture.

**What the evidence will be.** Trace-level `tr4w.log` lines, with their UTC
stamps:
- `[Elecraft K4.SendCW] Sending CW: "..."`: the text handed to the radio;
- the flush line on Escape;
- `[TX inhibit] ... is keyed and reports TX inhibited`: the radio's key-up;
- the radio's own replies `[<radio> RX] (...)`, including any `TX;`/`RX;` state
  pushes.

Whether the K4 pushes `TX;`/`RX;` while in TX test is not known until it runs.
TR4W does not poll `TQ` or the KY buffer (`TB`), so how much of a message went
out before Escape can only be bounded from those time stamps and the CW speed,
not read from the radio.

## Not run, and why

- **Correcting a call under LOG WITH SINGLE ENTER**: the single Enter logs
  first, so the sequence needs a different design (for example a call that
  is wrong in a way that blocks logging).
- **OPON with OK** (operator call entered) instead of Cancel, and whether
  auto-send then survives: not run.
- **Auto-dupe in S&P**, and dupe without auto-dupe: not run.
- **SO2R**, and digital with MMTTY attached: not in scope.
- **Phone keying** is not observable at all with this harness (see above).
- Every "expected" entry is the issue comment's code reading; this document
  adds no code reading of its own.

## Live radio run (K4, CW by CAT, TX test), with the S&P prefill and TXON/TXOFF fixes in the build

All five groups ran. The Enter, auto-send and Escape behaviour matched the earlier runs without a radio.

**Fixes confirmed (uncommitted at the time of this run):** S&P with a corrected call swaps the prefill and sends and logs nothing until the next Enter. `TXON` / `TXOFF` clear the field, key nothing and log nothing.

**Escape stops the radio** 0.2 to 0.4 s after the key press (measured from the radio's own receive report):

| Escape pressed after | Radio back to receive at | Of a full message of about |
|---|---|---|
| 0.6 s (call + exchange) | 1.0 s | 5.5 s |
| 2.0 s (call + exchange) | 2.4 s | 5.5 s |
| 0.8 s (CQ) | 1.25 s | over 6 s |
| 3.0 s (CQ) | 3.4 s | over 6 s |

After either exchange cut-off, the next Enter logged the QSO and sent only the closing message.

**Not covered:** auto-CQ, phone, digital, SO2R, WinKeyer or serial-line keying.

The K4 gate now asks the radio "TS;" on its own connection before every keystroke that can key; TR4W asks only at connect, so its log cannot stay fresh.
The settings fixture was built from tr4w/test/corpus/settings/tr4w.json.

## ARRL 10-Meter Contest (2026-12-10, before NY4I operates it)

| item | value |
| ---- | ----- |
| exe | `tr4w_fpc.exe` 5.1.16, SHA256 `90ca689a0ade25482362a5fc117c7ba755ef9a2f303b09761838e2f6a049c31b`, debug CRC `B42EFFC0` (a scratch copy of the 14:19 build-out exe, uncommitted tree) |
| driver | `tools/gui_test/bench_arrl10.py` (cases `arrl10-a`, `arrl10-k4cq`, `arrl10-k4sp`, `arrl10-k4b`, `arrl10-d`), report `tools/gui_test/arrl10_report.py <phase folder>` |
| station | K4ZZQ (made up), New Contest with "I am in North America" ticked and MY STATE/PROV `FL`. All worked calls are made up |
| prefill | a synthetic call history file (`CallHistoryFiles/ARRL10-synthetic.txt`, `Call,Exch1` = state); the log line confirms all rows read |
| radio | none (`arrl10-a`, `-d`), or a **simulated K4 on 127.0.0.1:19200** (`k4_sim.py`: `tools/radiosim`'s Elecraft personality behind a loopback listener, recording every frame). TR4W's own `[K4-SIM Elecraft K4 TX] (KY ...)` lines and the simulator's record agree frame for frame (CQ run: 134 KY frames on each side, same text, same millisecond) |

**Problems first** (wrong data in the log, or something wrong transmitted):

1. **A serial number is accepted as a US station's exchange** and logged with no state
   and no warning: typed directly (W5XZT `25`, CQ and S&P) and, the common way, when a
   DX call with its serial typed is corrected to a US call (W5XDM, W5XEM, W5XBL, W5XCL;
   CW and SSB). ADIF then carries `SRX` for a US call.
2. **A refused DX exchange leaves its DX multiplier on the next logged QSO** (W5XAC and
   K1XAK stored `dx_mult DL`; reproduced in two logs; the score counts it).
3. **Tab from the exchange in CQ mode switches to S&P**: the next Enter sent
   `KY GA 5NN FL;` (the S&P exchange) instead of `TU K4ZZQ TEST`.
4. **S&P, US call corrected to DX, Enter on the empty exchange** sends the S&P exchange
   (`KY GE 5NN FL;`) and logs nothing.
5. **The default S&P exchange starts with a greeting: `GA 5NN FL`**, and GA is Georgia.
6. **Cabrillo export is refused until LOCATION is filled in** (Station information).

**How to re-run**: `python tools/gui_test/run_suite.py --exe <copy> --data-root C:\tr4w-d12\tr4w\target [--k4-settings <K4 at 127.0.0.1:19200>] --case arrl10-k4cq`.
`--k4-settings` is a copy of the K4 fixture with `ipAddress 127.0.0.1`, `tcpPort 19200`;
`bench_arrl10.check_sim_settings` refuses any other address.

### Setup, logging, points, mults, export (suite `20261210T193729-57db4a`, case `arrl10-a`, no radio)

- **New Contest: PASS.** Row `ARRL 10-Meter Contest (2026-12-12 00:00 UTC)`. OK was
  enabled with the call typed and the contest clicked; ticking "I am in North America
  (+ AK and HI)" showed a MY STATE/PROV row and disabled OK until `FL` was typed; OK
  created `ARRL-10 2026-12-10 K4ZZQ.db` (title `2026 ARRL-10 K4ZZQ`, config `MY QTH FL`).
- **Sent exchange: PASS.** CW `CrypticCWString` ` 5NN FL` after the call; the ADIF
  `STX_STRING` is `599 FL` on CW and `59 FL` on SSB. (The database column
  `exchange_sent` reads `599 FL` on the SSB rows too; the export is right.)
- **W/VE and DX log, points and mults: PASS.** CW: K1XAA ME, VE3XAD ON, W5XZZ GA as
  `rcvd_qth` + domestic mult; DL1XAB `123`, JA1XAB `7` as `serial_received` + DX mult
  (DL, JA); 4 points each. SSB: W5XZZ GA, DL1XAB 45, K1XAA ME, 2 points each, and each a
  NEW mult again (`mult_domestic`/`mult_dx` 1): mults count per mode. None was a dupe
  across modes. Screen total 208 points after the 8 QSOs.
- **ADIF: PASS.** `CONTEST_ID ARRL-10`, `BAND 10m`, `MODE CW/SSB`, `RST 599/59`, `QTH`
  for W/VE, `SRX` for DX, `STX_STRING`/`SRX_STRING`, `MY_STATE FL`. Notes: `STX` (our
  serial 00001...) is written although a W station sends a state; `FREQ 28.05/28.4` with
  `APP_TR4W_FREQ_ASSUMED Y` (no radio); `MY_GRIDSQUARE FN31` is the fixture's grid.
- **Cabrillo: BLOCKED until the operator fills LOCATION.** File > Export > Cabrillo shows
  Station information with LOCATION empty; OK gives "LOCATION field is empty." and no
  file is written (headless `/EXPORT` says the same). The log's categories default to
  `CATEGORY-MODE CW`, `CATEGORY-BAND ALL`: check MIXED / 10M there before submitting.
  Cabrillo content was therefore NOT read.

### Expected transmission, from the configuration

**Honest note:** this was written from the code and the settings defaults, but
AFTER the CQ simulator run had been read, not before it.

Messages as this contest sets them up (`FCONTEST.SetUpRSTMyStateExchange`, the
settings defaults): CQ exchange ` 5NN FL` (` 599 FL` with 599 sent as 5NN),
S&P exchange (Preferences: S&P CW EXCHANGE) `~ %5NN FL`: `~` is
`LogStuff.SendSalutation`, a greeting (`GM`/`GA`/`GE`) that by its code reads a time
offset for the worked call (inferred, not traced), `%` a name (none here). **In this
contest `GA` is also Georgia.** QSL `TU \ TEST`,
CALL OK NOW `} OK %` (`}`, `LogSend.pas`: the whole call if it has a `/`; the suffix
if the prefix is unchanged; the prefix if the suffix is unchanged; else the whole
call), CQ F1 `CQ CQ \  \ TEST`, QSO B4 ` SRI QSO B4 TU \ TEST`
(only with AUTO DUPE ENABLE, off here). So in CQ: first Enter on a call =
`<call>` + ` 5NN FL`; the logging Enter = `TU K4ZZQ TEST`, or after a corrected
call `<suffix> OK TU K4ZZQ TEST`; an Enter on an empty call = CQ. In S&P: first
Enter = my call; the logging Enter = the S&P exchange. A blank or unparsable
exchange: nothing sent, no QSO. KY frames are padded with spaces to a fixed
length and long text is split over frames (`uCWFraming`); the tables trim the padding.

### CW, CQ mode, simulated K4 (suite `20261210T194154-1deb32`, case `arrl10-k4cq`)

Every Enter in this table landed in the field shown. "KY" is the simulator's record.
Every Escape (driver reset) sent `KY <04>;` (stop), not listed.

| sequence | keystroke (field) | expected KY | actual KY | logged | verdict |
| -------- | ----------------- | ----------- | --------- | ------ | ------- |
| straight K1XDA (history ME) | Enter (call) | `K1XDA` ` 5NN FL` | `K1XDA` ` 5NN FL`; prefill ` ME ` | -- | PASS |
| | Enter (exch) | `TU K4ZZQ TEST` | `TU K4ZZQ TEST` | K1XDA ME, 4 pts, mult | PASS |
| Up arrow back, K1XDB | Enter, Up (focus to call), Enter (call) | `TU K4ZZQ TEST` | `TU K4ZZQ TEST` | K1XDB NH | PASS |
| Tab back, K1XDC | Enter, **Tab** | -- | nothing; **op mode CQ -> SP**, focus call | -- | SURPRISE |
| | Enter (call) | `TU K4ZZQ TEST` | **`GA 5NN FL`** (the S&P exchange) | K1XDC VT | **MISMATCH** |
| | Enter (empty call) | -- | CQ (mode back to CQ) | -- | as designed |
| click back, K1XDD | Enter, click call, Enter (call) | `TU K4ZZQ TEST` | `TU K4ZZQ TEST` | K1XDD RI | PASS |
| fix in call, K1XDE -> K1XDF (ME -> CT) | Enter (call) after the fix | nothing (prefill swapped) | nothing; exch ` CT ` | -- | PASS |
| | Enter (exch) | `XDF OK TU K4ZZQ TEST` | `XDF OK TU K4ZZQ TEST` | K1XDF CT | PASS |
| fix then click exch, K1XDG -> K1XDH (ME -> NH) | Enter (exch) | nothing (prefill swapped) | nothing; exch ` NH ` | -- | PASS |
| | Enter (exch) | `XDH OK TU K4ZZQ TEST` | `XDH OK TU K4ZZQ TEST` | K1XDH NH | PASS |
| blank exch, W5XDJ | clear exch, Enter, Enter | nothing, no QSO | nothing; "Not enough info in exchange!!" | -- | PASS |
| Escape while sending, W5XDK | Enter, Escape 0.6 s later | stop | `W5XDK` ` 5NN FL` then `KY <04>` x3 | -- | PASS |
| | Enter (exch) | (exchange was cut) | `TU K4ZZQ TEST` -- the exchange is **not** repeated | W5XDK TX | SURPRISE (as the IARU map) |
| dupe K1XDA (auto-dupe off) | Enter, Enter | call + exch, TU | `K1XDA` ` 5NN FL`, `TU K4ZZQ TEST`; screen `QSOB4` | K1XDA, `is_dupe` 1, 0 pts | PASS |
| US -> DX, W5XDL (TX) -> F5XDL | Enter (call) after the fix | nothing | nothing; exch cleared to ` ` | -- | PASS |
| | Enter (exch, empty) | nothing | nothing; "Not enough info" | -- | PASS |
| DX -> US, F5XDM typed `25` -> W5XDM | Enter (call) | by `}`: `W5 OK TU K4ZZQ TEST` (only the prefix changed); by the rules a W station owes a state | `W5 OK TU K4ZZQ TEST` | **W5XDM with exchange `25`**, no QTH, no mult, 4 pts | **PROBLEM** (logged data) |
| slash call K1XDP/4, typed GA | Enter, Enter | `K1XDP/4` ` 5NN FL`, TU | the same | K1XDP/4 GA | PASS |
| Space then Enter, W5XDQ | Space (call) | -- | nothing; focus stays in call, prefill looked up | -- | note |
| | Enter, Enter | `W5XDQ` ` 5NN FL`, TU | the same | W5XDQ TX | PASS |

### CW, S&P mode, simulated K4 (suite `20261210T194821-1e6646`, case `arrl10-k4sp`)

S&P exchange as sent: **`KY GA 5NN FL;`** (and **`KY GE 5NN FL;`** to F5XEL): the
`~` greeting of the default S&P CW EXCHANGE `~ %5NN FL`. It matches the configuration,
but **`GA` is the Georgia abbreviation in this exchange** -- a station copying
`GA 5NN FL` may log Georgia. NY4I can remove `~ %` from S&P CW EXCHANGE. An Enter on an empty call in S&P sends CQ and returns to
CQ mode (as the IARU map), so the driver Tabs back before each case.

| sequence | keystroke (field) | expected KY | actual KY | logged | verdict |
| -------- | ----------------- | ----------- | --------- | ------ | ------- |
| straight K1XEA | Enter (call) | `DE K4ZZQ` | `DE K4ZZQ`; prefill ` ME ` | -- | PASS |
| | Enter (exch) | `GA 5NN FL` | `GA 5NN FL` | K1XEA ME | PASS |
| Up / Tab / click back (K1XEB/C/D) | back to call, Enter (call) | `GA 5NN FL` | `GA 5NN FL` (Tab stays in SP here) | logged NH / VT / RI | PASS |
| fix in call K1XEE -> K1XEF; fix then click exch K1XEG -> K1XEH | Enter | nothing (prefill swapped) | nothing; ` CT ` / ` NH ` | -- | PASS |
| | Enter | `GA 5NN FL` | `GA 5NN FL` | K1XEF CT, K1XEH NH | PASS |
| blank exch, W5XEJ | clear exch, Enter (exch) | nothing, no QSO | **`DE K4ZZQ` again**, prefill ` TX ` restored | -- | SURPRISE |
| | Enter (exch) | -- | `GA 5NN FL` | W5XEJ TX | (consequence) |
| Escape while sending, W5XEK | Enter, Escape 0.6 s | stop | `DE K4ZZQ`, `KY <04>` x3 | -- | PASS |
| | Enter (exch) | (my call was cut) | `GA 5NN FL`; my call **not** repeated | W5XEK TX | SURPRISE (as IARU) |
| dupe K1XEA | Enter (call) | (auto-dupe S&P) | nothing; "K1XEA is a dupe!!", call cleared | -- | PASS |
| US -> DX, W5XEL (TX) -> F5XEL | Enter (call) after the fix | nothing | nothing; exch cleared to ` ` | -- | PASS |
| | Enter (exch, empty) | nothing, no QSO | **`GE 5NN FL` sent**; "The name was not sent: Say Hi is off."; no QSO | -- | **MISMATCH** (exchange sent, QSO not loggable) |
| DX -> US, F5XEM typed `25` -> W5XEM | Enter (call) | a refusal, or the state asked for | `GA 5NN FL` | **W5XEM with exchange `25`**, no QTH, no mult | **PROBLEM** |
| slash K1XEP/4 typed GA; Space then Enter W5XEQ | Enter, Enter | `DE K4ZZQ`, `GA 5NN FL` | the same (Space does not move focus) | logged GA / TX | PASS |

### CW, bad exchange, Escape, erase, TXON/TXOFF, auto-send, simulated K4 (suite `20261210T195526-09eb39`, case `arrl10-k4b`)

All in CQ mode, one log, in this order.

| sequence | keystroke (field) | expected KY | actual KY | logged | verdict |
| -------- | ----------------- | ----------- | --------- | ------ | ------- |
| W5XZY typed `5Q9` | Enter (exch) x2 | nothing, refusal | nothing; "Improper domestic QTH!! (5Q9 not in arrl10.dom)" | -- | PASS |
| DL1XZY typed `ABC` | Enter (exch) x2 | nothing, refusal | nothing; **no message at all** | -- | PASS (silent) |
| W5XZX typed GA, Escape (exch) | Escape | -- | `KY <04>`; exchange cleared, call kept, focus call | -- | PASS |
| | Enter, Enter | -- | nothing (call counts as sent); "Not enough info" | -- | PASS |
| W5XZW, click call, Escape | Escape, Enter | CQ | both fields cleared; Enter keyed CQ | -- | PASS |
| K1XZV typed CT, call erased, W5XAC typed | Enter (call) | `W5XAC` ` 5NN FL` | `W5XAC` ` 5NN FL`; typed CT cleared, prefill ` TX ` | -- | PASS |
| | Enter (exch) | `TU K4ZZQ TEST` | `TU K4ZZQ TEST` | **W5XAC TX with `mult_dx` 1, `dx_mult` `DL`** | **PROBLEM** |
| `TXON` / `TXOFF` | Enter (call) | nothing | nothing keyed, field cleared | -- | PASS (fix confirmed) |
| auto-send 2: K1XBG -> K1XBH | typing | call as typed | `K1` `X` `B` `G` (one frame each) | -- | PASS |
| | Enter, fix, Enter, Enter | ` 5NN FL`; nothing; `XBH OK TU K4ZZQ TEST` | the same | K1XBH NH | PASS |
| auto-send 2: W5XBL -> F5XBL | Enter after the fix, Enter x2 | nothing | nothing; "Not enough info" | -- | PASS |

### Wrong-kind exchanges, simulated K4 (suite `20261210T200201-59bc40`, case `arrl10-k4c`)

| sequence | keystroke (field) | expected KY | actual KY | logged | verdict |
| -------- | ----------------- | ----------- | --------- | ------ | ------- |
| CQ, W5XZT typed `25` (no correction) | Enter (exch) | refusal: a W station sends a state | `TU K4ZZQ TEST` | **W5XZT, `serial_received` 25, no QTH, no mult, 4 pts** | **PROBLEM** |
| CQ, DL1XZT typed `GA` | Enter (exch) | refusal | nothing; "No QSO number found!!" | -- | PASS |
| CQ, W5XAQ typed `TX` -> F5XAQ | Enter (call), Enter | nothing | typed TX cleared; "Not enough info" | -- | PASS |
| CQ, K1XAJ (VT) typed `CT` -> K1XAK (RI) | Enter (call) | `XAK OK TU K4ZZQ TEST` | the same | K1XAK **CT** (the typed value is kept, right) **with `mult_dx` 1, `dx_mult` `DL`** | **PROBLEM** (the DL mult again) |
| S&P, W5XCN typed `TX` -> F5XCN | Enter (call), Enter (exch empty) | nothing | **`GE 5NN FL`**, no QSO | -- | **MISMATCH** (as in k4sp) |
| S&P, W5XZS typed `25` | Enter (exch) | refusal | `GA 5NN FL` | **W5XZS with `25`**, no QTH | **PROBLEM** |

**The phantom DX multiplier REPRODUCED**: in both logs, a DL call whose typed exchange
was REFUSED (`ABC` in k4b, `GA` in k4c) and then abandoned was followed by a US/W1 QSO
logged with `mult_dx` 1 and `dx_mult` `DL` (W5XAC in k4b, K1XAK in k4c), which the score
counts (k4b showed 8 points after the first QSO). An abandoned DX call with an EMPTY
exchange (F5XDL in k4cq) did not leak.

### Phone (SSB), no radio (suite `20261210T200635-39eb5d`, case `arrl10-d`)

Nothing sent on phone is observable (no DVK, no voice log lines). Screen and QSOs only.

| sequence | logged | verdict |
| -------- | ------ | ------- |
| K1XAA (ME), Enter, Enter | K1XAA ME, 2 pts | PASS |
| CQ stale prefill K1XBJ (VT) -> K1XBK (RI) | first Enter swapped the prefill to ` RI `, no log; second logged K1XBK RI | PASS |
| CQ US -> DX W5XBN (TX) -> F5XBN | exchange cleared; "Not enough info"; no QSO | PASS |
| CQ DX -> US F5XBL typed `12` -> W5XBL | **W5XBL logged with `12`** (ADIF `SRX 00012`, `SRX_STRING 59 12`, no QTH) | **PROBLEM** |
| S&P stale prefill K1XCH (NH) -> K1XCG (ME) | K1XCG ME | PASS |
| S&P DX -> US F5XCL typed `9` -> W5XCL | **W5XCL logged with `9`** | **PROBLEM** |
| K1XAA again on SSB | screen `QSOB4`; logged with `is_dupe` 1, 0 points | PASS (auto-dupe CQ off) |

ADIF of this log: `STX_STRING 59 FL` on every SSB QSO. Cabrillo: refused again
("LOCATION field is empty.").

**The W5XAC DX multiplier**: W5XAC (a US call, `dxcc_prefix` W5) was logged with
`mult_domestic` 1 AND `mult_dx` 1, `dx_mult` `DL`. It was the first QSO logged
after DL1XZY's refused exchange was abandoned with Escape. The cause is not
established (no code was read); the refused DL QSO's multiplier state reaching the
next logged QSO fits the order of events.
