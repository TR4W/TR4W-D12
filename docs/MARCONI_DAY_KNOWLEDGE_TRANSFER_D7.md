# Marconi Club A.R.I. Loano QSO Party Day (MCD) -- knowledge transfer for TR4W D7

Written 2026-12-12 by NY4I's D12 session, for whoever (person or agent) works on
the D7 tree (`C:\TR4W`, 4.x, tag 4.153.1 at the time of writing). It records what
the contest is, what the D12 build learned from the sponsor, and where the work
would land in D7. **It describes D12 as built and tested; it does NOT claim any of
this has been tried in D7.** Where D7 is described, the source is a read of the D7
tree, labelled as such, not a build.

Related: TR4W/TR4W issue 1090 ("Add Marconi Day QSO Party", the Italian
requester's report with the official rules link) and TR4W-D12 issue 450 (the D12
work). Nothing here is a decision to build it in D7; NY4I wants to weigh the
effort first, and the contest is **2027-01-02**, so the calendar is short.

## 1. The contest in one page

Source: the sponsor's English rules, `docs/ContestRules/Marconi Day/
77Hk9N-Regolamento_MCD_2027-ENG-NoIntro.pdf` (2027 edition), transcribed in
`MCD-QSO-PARTY-Rules.txt` beside it. Official page:
https://www.marconiclub.it/en/contest/qso-party-day/rules-qso-party-day

| Item | Rule |
|---|---|
| Date / time | 2027-01-02, 07:00-21:00 UTC (the rules state no recurrence) |
| Bands | 20, 40, 80 m |
| Mode | CW only (anything else is not a valid QSO; D12 marks it an X-QSO) |
| Call | "CQ MCD" |
| Member sends | RS(T) + `MC` + membership number, e.g. `599 MC123` |
| Non-member sends | RS(T) + serial from 001, e.g. `599 001` |
| Points | 5 per valid QSO with a Marconi Club member; 1 per non-member |
| Dupes | each station once **per band** |
| Multiplier | each member station worked counts once **per band** (non-members give none) |
| Score | total QSO points x total multipliers |
| Log | **Cabrillo only**, uploaded at the sponsor's portal; deadline 2027-01-07. A missing required field makes the log a CHECKLOG |

Everyone may work everyone, members and non-members alike.

The member list is published by the sponsor: `https://www.marconiclub.it/List_Members_MC.csv`,
first line `MC number;Call;Name`, semicolon separated. D12 uses it to pre-fill a
member's number when their call is typed.

## 2. How it differs from contests the program already has

* **Not a state QSO party** despite the name: no host area, no counties.
* **The multiplier is a member's number**, per band, not a prefix, zone or state.
  D12 keeps it on its "prefix" (string-key) multiplier sheet, keyed on the digits of
  the number (the South Dakota pattern), and relabels the column "Mem #" and the
  totals row "Members".
* **The exchange differs by station type.** A member and a non-member are both
  contacted, and the received exchange is one of two shapes, decided by whether it
  reads `MCnnn`. Parse `[RST] MCnnn` as a member, anything else as RST + serial.
* **What this station sends depends on whether *we* are a member.** D12 asks the New
  Contest dialog's "I am in club" box and stores the member number; a member sends
  `MCnnn`, anyone else sends the serial. The everyday state field (FL) must never go
  out in the serial's place -- that was a real bug in the first D12 draft.
* **`MC123` must never be taken for a callsign.** A word ending in a digit is not a
  call. D7 has a `LooksLikeACallSign` for this (`trdos/LOGSTUFF.PAS`), which has a
  PCC special case; check that `MCnnn` fails it before anything else.

## 3. The Cabrillo file -- the part with real traps

The sponsor reviewed a log TR4W 5.1.16 produced and compared it with one from
QARTest 15.11.1. The review is filed as `docs/ContestRules/Marconi Day/
TR4W_MCD_Cabrillo_review.pdf`. Its findings, and what D12 now does:

1. **Header.** `CONTEST: MCD-QSO-PARTY` (the rules name no Cabrillo contest; this is
   DXLog.net's `CABRILLO_CONTEST_NAME`, and the sponsor's reference accepts it).
   Leave out any header tag with no value (`CATEGORY-STATION:` etc.). Write
   `CATEGORY-TRANSMITTER: ONE` for a single-op log. Write `GRID-LOCATOR` in capitals
   (`EL88PA`, not `EL88pa`; the RSGB VHF Handbook and ADIF both use capitals).
   Export NAME, EMAIL, ADDRESS and CLUB when set.
2. **QSO line, fixed columns.** Pad to the Cabrillo 3.0 template so the fields start
   at columns **31 / 45 / 49 / 56 / 70 / 74**:
   sent call 13 wide, RST 3, exchange 6 (left-aligned, space-padded), then the same
   for the received side. Example from the sponsor's reference file
   (QARTest):

   ```
   QSO:  7022 CW 2026-01-03 0916 IK2JUB       599 MC883 I4IKW        599 MC984
   ```

   D12's own output for a member and a non-member:

   ```
   QSO:  3524 CW 2026-12-10 0905 NY4I          599 MC4000 IK2PFL        599 MC1020
   QSO:  3524 CW 2026-12-10 0906 NY4I          599 MC4000 N4AF          599 027
   ```

   (Measure it with a script, not by eye. D12's check lists each start column.)
3. **Frequency** is the QSO's real frequency in kHz when the log has one (and the
   "show frequency" setting is on); otherwise the band-edge default. The review's
   `7000` / `3500` values were the band-edge default on QSOs with no frequency.
4. **E-mail.** The sponsor's robot sends its confirmation by e-mail. D12 refuses the
   export while the EMAIL tag is blank *and the summary window is open*, keeps the
   window open so the operator can type it, and writes no file until then. NY4I's
   rule: if something required is missing, wait for the operator or let them cancel;
   do not show the file, ask about uploading it, and only then mention the gap.
   A headless export has nobody to ask and writes the file with a logged warning.
5. **Scoring checks the sponsor asked for.** A non-member QSO is 1 point with no
   multiplier. The same member worked on a second band is a new QSO and a new
   multiplier. D12's test log has 3 QSOs (two members, one non-member): points
   5 + 5 + 1 = 11, times 2 multipliers = 22, which the main window shows. **The
   repeat-call-on-another-band case has not been run on a real log yet.**

## 4. D12's design, for translation

All in `tr4w/src/contestFactory/uContestMarconiClubQP.pas` (a class on the D12
contest factory), tests in `tr4w/test/unit/uTestContestMarconiClubQP.pas`.

* Registered by its string id `MCD-QSO-PARTY`. D12 has no enum entry.
* Dupes by band (`cfQSOByBand`), multipliers by band (`cfMultByBand`).
* `CalculateQSOPoints`: 5 if the received exchange is a member number, else 1.
* Received parse: `[RST] MCnnn` puts the number in the QTH string; otherwise RST and
  serial go in `NumberReceived`. Clear the other field on each branch. The
  multiplier key is set in the parse too, because the engine asks for it earlier.
* ADIF: `CONTEST_ID MCD-QSO-PARTY` (ADIF's list has none), `SRX_STRING` is what was
  received, `STX_STRING` what was sent, `MY_SIG MARCONICLUB` and `MY_SIG_INFO MCnnn`
  for a member station. The sponsor takes Cabrillo only, so ADIF is a courtesy.
* Three small base-class settings were added **for this contest only** and default
  to the old behaviour for every other: the Cabrillo call width (default 7, Marconi
  13), a default `CATEGORY-TRANSMITTER` (default none, Marconi `ONE`), and "this
  sponsor's robot replies by e-mail" (default false).
* The Cabrillo exchange columns re-seat the existing helpers' `RST exchange` text
  into a 3-wide and a 6-wide field (`MarconiRSTAndExchangeColumns`).

## 5. Where the work would land in D7 (a READ of the D7 tree, not a build)

D7 has its own how-to: `C:\TR4W\docs\ADDING_A_NEW_CONTEST.md` (292 lines), with a
worked example, **RTC** (commit `4b919477`, 2026-05-13, issue 902). That commit
touched `VC.pas`, `FCONTEST.PAS`, `LOGGRID.PAS`, `LOGSTUFF.PAS`, `LOGSUBS2.PAS`,
`PostUnit.PAS` and `uNewContest.pas` -- a fair picture of the footprint. For
Marconi, the likely touchpoints:

| D7 file | What Marconi needs |
|---|---|
| `VC.pas` | a new `ContestType` entry (the enum ends `... MST, SST, RTC`), its name string, a `ContestsArray` row and a `ContestsBooleanArray` bit row. `PCC` and `ARKTIKA_SPRING` are the nearest club-member rows |
| `trdos/FCONTEST.PAS` | band/mode limits (20/40/80, CW), `QSOByBand`, `MultByBand`, and whether the exchange memory should be on (PCC turns it off) |
| `trdos/LOGSTUFF.PAS` | the `[RST] MCnnn` versus RST-and-serial parse; the `LooksLikeACallSign` guard |
| `trdos/LOGDUPE.PAS` | the per-band multiplier by member number (PCC has a country-based prefix-mult special case here; this one is by number) |
| `trdos/PostUnit.PAS` | the Cabrillo QSO line. **D7 has the call fixed at `%-7s` and a single line format; only ARKTIKA_SPRING has a narrower one.** Marconi's 13-wide call needs a second exception like ARKTIKA's, plus a 3-and-6 exchange layout |
| `uNewContest.pas` | the "I am in club" checkbox (PCC and ARKTIKA use `TC_ARKTIKACLUB`), or a member-number field |
| `lang/*` | the contest's friendly name and dialog strings |

**Not checked in D7 (verify before estimating):**

* how D7 writes a *blank* header tag. D12 used to write a bare `CATEGORY-POWER:` and
  now leaves blank tags out everywhere; D7 may do either.
* whether D7's Cabrillo summary can refuse an export for a missing field the way D12
  does for LOCATION (the e-mail rule above needs that).
* the grid in capitals on D7's Cabrillo/ADIF output.
* the member list download and pre-fill. D12 built a converter for the sponsor's
  semicolon file; D7's call-history machinery is older and may not take it. Dropping
  this loses only the pre-fill convenience.
* D7 has no unit-test suite of D12's kind, so the checks in section 6 are by hand.

**Effort, as an honest guess:** the contest logic (exchange parse, points, per-band
dupe and multiplier) is a small addition on the pattern of an existing club contest.
The Cabrillo fixed-column layout and the e-mail gate are the work that does not
exist in D7 yet, and they are where the sponsor's review found problems. Nobody has
built or timed any of it in D7.

## 6. Test checklist for whichever tree builds it

1. Exchange: `599 MC123` scores 5 and is a multiplier; `599 001` scores 1 and is not.
   `MC123` typed in the call field is not accepted as a call.
2. Dupe: the same call on the same band again is a dupe; on another band it is not,
   and a member on a second band is a new multiplier.
3. Score: 2 members + 1 non-member on one band = (5+5+1) x 2 = 22.
4. Cabrillo header: no empty tags, `CATEGORY-TRANSMITTER: ONE`, capital grid,
   `CONTEST: MCD-QSO-PARTY`.
5. Cabrillo QSO line: column starts 31 / 45 / 49 / 56 / 70 / 74 on every line; a
   short call and a long portable call both land in the 13-column field. Compare
   against the sponsor's QARTest line in section 3.
6. Frequency: a QSO with a real frequency writes it in kHz (not the band edge).
7. E-mail: a blank EMAIL tag stops the export and waits.
8. Send the file to the sponsor's checker if the Italian requester (issue 1090) can
   run it; the review was the only external check so far.

## 7. Open points

* The repeat-call-on-another-band case and a non-member's serial sequence have not
  been exercised end to end in D12.
* The contest matrix has not been run on D12's Marconi export; the frozen matrix
  records do not include it.
* `docs/BENCH_QUEUE.md` has no entry for the D12 Marconi work.
* WA7BNM's calendar was not consulted (its terms bar automated access).
