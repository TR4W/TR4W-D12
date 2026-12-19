# RBN self-spot propagation alert: an idea, reviewed, not yet scheduled

**Status: conversation only. No code, no issue, no design proposal yet.** Written
2026-12-18 to capture a scoping discussion before it is lost -- the idea changed
shape twice in the conversation, and the final shape is meaningfully different
from, and cheaper than, the one first proposed.

## The idea, as first proposed

Reverse Beacon Network (RBN) skimmer nodes report, in near-real-time, the SNR at
which they hear a station calling CQ. If NY4I's signal is read by this evidence
to be dropping into one region (say Italy) while rising into another (say Japan
or South America), that is a live signal that propagation is shifting, and worth
redirecting a CQ frequency or beam heading toward -- especially when the
strengthening region holds a needed multiplier. The ask: some way to see "RBN
says this region is opening, and you still need mults there" live, during a
contest.

## First review: what stood, what didn't

- **CW/RTTY only.** RBN has no SSB coverage; this only ever applies to those
  modes. NY4I confirmed this is a physical fact about RBN, not a TR4W
  deficiency, and not in dispute.
- **Single-skimmer samples are noisy**, and **a skimmer's receive quality is not
  a proxy for whether a human operator can work you** -- both still true, not
  blockers, just interpretive caveats on how directly actionable any one reading
  is.
- **"It only updates while you're CQing" -- raised as a weakness, retracted.**
  NY4I's correction: the decision this feature supports (keep CQing here, or
  redirect) is itself only ever made while CQing. The data dependency and the
  decision it feeds are the same activity, not two separate things coupled
  badly. Not a design flaw to work around.
- **The real scoping question**: a passive trend display undersells the ask.
  To do what NY4I described, it has to cross-reference the live RBN read
  against the *current contest's* remaining multiplier need -- that is a
  materially bigger thing than a side panel.

## Data gathered

- An RBN main-site query for NY4I's own callsign (CW/RTTY, 10 months) initially
  came back "no spots found" via an automated fetch -- this turned out to be a
  **fetch-tool failure, not a real empty result**: NY4I's own browser showed
  real data the automated fetch could not retrieve.
- A real sample (RTTY, 40m, a ~15 minute CQ run, screenshot from NY4I's phone):
  **15 distinct skimmers, re-spotted every 1-3 minutes**, confirming the
  update cadence is fine while actively running. Domestic (NA) density was
  strong. DX reach was thin: only 2 non-NA skimmers (Ireland, Canary
  Islands/Spain prefix) in the whole window, one of which swung from 1 dB to
  13 dB within about 8 minutes -- a real, large, fast swing, and also a
  reminder of how noisy one distant node's reading is run to run.
- **Zero JA / Pacific / South American skimmers appeared in this one sample.**
  That proves nothing either way -- it is one 15-minute window on one band --
  but it means the specific use case NY4I described (catching a JA or SA
  opening) is still completely unvalidated by any data gathered so far. This
  remains the single open item from the whole conversation: it can only be
  answered by watching a real contest run, not by further research.

## Existing tools checked, so nothing here gets rebuilt by accident

- **The RBN's own site** (reversebeacon.net) already serves exactly this
  per-callsign query, live.
- **`hamradio.shaneburrell.com/rbn-explorer`** ("RBN Spot Explorer ... KJ4WLC Ham
  Dashboard") is an existing, apparently-maintained web dashboard: callsign
  query, configurable time range (1d-90d), per-band breakdown, and a stated
  "best operating hours" analysis -- plus a wider suite (`/live`,
  `/propagation`, `/dx-cluster`, `/satellites`, `/compare/openhamclock` and
  more) that already positions itself against OpenHamClock. Its results are
  client-rendered (no API endpoint found by a raw fetch; query-string guesses
  all returned the same empty shell), so getting real numbers out of it needs
  a human in a real browser, not an automated fetch.
- **`github.com/N7DR/rbn-analysis`** -- **flagged per this project's standing
  rule against unmaintained dependencies: last commit April 2021, no license
  file.** Not to be adopted or copied from without resolving that. What it
  actually does, for the record: offline/batch R + Python + bash analysis over
  RBN's full historical daily-dump dataset (~50GB) -- confidence-interval
  comparisons between two stations' signals, SNR trend by CQ zone, signal
  ranking against everyone else on a continent. Genuinely more statistically
  rigorous than anything likely to get built quickly for this.
- **These confirm a clean split into two different features:**
  1. *Offline/retrospective propagation analysis* ("historically, when does
     JA open for me on 20m") -- already well covered by the dashboard site and
     (in spirit, if not in current maintenance) by N7DR's tooling. Not a live
     need, does not belong in TR4W, and explicitly **out of scope** for this
     idea (NY4I: "the analysis after the fact is not our task").
  2. *Live, in-contest, multiplier-aware alerting* -- the actual ask, and still
     unserved by anything found. Everything below is about this one.

## The architecture question, and how it resolved

**First framing: build it inside TR4W** -- a new RBN telnet client, a new spot
parser, a new LCL window, routed through `dx-cluster` / `contest-scoring` /
`lcl-ui`, needing a design proposal and NY4I's approval as a new subsystem.

**NY4I's reframe: it doesn't have to live in the program at all.** TR4W already
broadcasts a UDP `<contactinfo>` message per logged QSO
(`uUDPBroadcaster.pas` / `uN1MMMode.pas` / the payload built in
`src/trdos/logsubs2.pas`), in the N1MM-compatible format many third-party tools
already consume. A standalone companion program could listen to that broadcast
plus RBN's own live feed, independently of TR4W's own process, with its own
release cycle and no LCL/FullBuild gating -- the same pattern as this tree's
existing `tools/radiosim` and `tools/netprobe`.

**First gap found in that reframe:** the `<contactinfo>` broadcast carries
per-QSO `<ismultiplier1/2/3>` booleans ("this QSO was a new mult"), not the
contest's multiplier *definition* and not a forward-looking needed list. An
external tool working from that alone would have to reimplement each contest's
multiplier rules itself -- exactly the duplicate-source-of-truth problem this
codebase avoids everywhere else. The resolution, if this is ever built: TR4W
would need to broadcast its *already-computed* need-state (the multiplier
sheets `logsubs2.pas` already tracks internally), not raw rules -- so the
external tool only ever does a geography lookup (skimmer callsign to
country/zone, e.g. via `CTY.DAT`) against an already-resolved list, never
contest-rule logic of its own.

**Second gap found, and the one that actually settled it:** NY4I already runs
`n1mm_view` on a pi400, which *already* consumes the standard N1MM contactinfo
broadcast and *already* tracks multipliers. So the need-state problem above is
not a new TR4W-side broadcast to design after all -- it is already solved,
externally, today. **The one piece n1mm_view does not have is the RBN
analysis itself.**

**Display path, checked against the actual code:** NY4I's idea was to post a
result as a message the TR4W operator can see, like the existing intercom
window. Checked: `AddMessageToIntercomWindow` (`src/uIntercom.pas`) has exactly
one caller in the whole tree -- `src/uNet.pas:1378`, fed from the TR4WServer
network-receive path -- so **today this display only works when connected to a
multi-op TR4WServer session**; there is no local/standalone way to post into it
for a solo operator. The function itself is already a plain, decoupled call
(`AnsiString` + sender byte), not entangled with network parsing, so adding a
second, local caller -- a small UDP listener modeled on the existing WSJT-X UDP
receiver already in the tree -- would be a narrow addition, not a new window.

## Where this landed

- **n1mm_view (pi400, existing):** consumes TR4W's contactinfo UDP broadcast,
  already tracks multipliers.
- **New work, entirely outside TR4W:** an RBN-watching layer added to (or
  alongside) n1mm_view -- live RBN telnet ingestion, cross-referenced against
  n1mm_view's existing need-state, composing a recommendation.
- **New work, small, inside TR4W:** a local UDP listener that takes that
  recommendation and feeds the existing `AddMessageToIntercomWindow` display
  path as a second caller -- no new window, no contest-rule duplication, no
  new telnet client inside the Pascal codebase.

## Still open

- **DX-zone RBN density for the regions that actually matter** (JA, South
  America, and whichever specific multipliers a given contest needs) --
  completely unmeasured. The one real sample gathered had none of these. This
  can only be settled by watching it live during a real contest, not by
  further desk research.
- **The RBN ingestion and trend logic itself** -- parsing RBN's telnet feed,
  deciding how aggressively to call something a "trend" versus noise -- has not
  been designed at all. NY4I is working on this piece separately.
- No GitHub issue exists for any part of this yet. NY4I initially recalled a
  pending issue about an HTTP/REST endpoint to attach a note to; that issue
  does not exist (checked by search, confirmed mistaken). If this moves
  forward, it would want its own issue at that point, per this project's usual
  practice for future work.
