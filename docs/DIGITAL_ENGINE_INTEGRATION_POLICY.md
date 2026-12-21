# Digital-mode DSP engines: integrate, don't embed (policy)

Status: DECIDED, 2026-12-18 (NY4I). Not scheduled for reversal; see "When this
should be revisited" before re-raising it. Written after the question came up
by name for RTTY and was rejected, so the next time it comes up -- for RTTY
again, or for FT8/FT4/FT2/MSK144 -- it is answered once instead of re-argued
from scratch.

## The question

Should TR4W carry its own in-process decoder/demodulator for a digital mode
(RTTY first; the same question applies to any WSJT-X mode), instead of driving
an existing program that already decodes it?

## What TR4W does today

Three digital-mode integrations, all external to TR4W's own process:

- **MMTTY** (`src/uMmttyEngine.pas`, `uMMTTY.pas`, `uMmttyLink.pas`,
  `uMmttyProtocol.pas`) -- RTTY, via MMTTY's own Win32 window-message plugin
  protocol (`RXM_CHAR`, `RXM_PTT`, `TXM_PTTEVENT`...) into a loaded
  `MMTTY.DLL`. Windows-only by construction; nothing here can run on Linux or
  macOS.
- **fldigi** (`src/uFldigiEngine.pas`, `uFldigiLink.pas`,
  `src/domain/uFldigiXmlRpc.pas`) -- RTTY and PSK31/keyboard modes, via XML-RPC
  to a separately running fldigi process. Cross-platform in principle (fldigi
  itself runs on all three), but see `.claude/agents/fldigi.md`: built, never
  run against a real fldigi.
- **WSJT-X** (`src/uWSJTX.pas`) -- FT8/FT4/etc., via UDP to a separately
  running WSJT-X process. TR4W sends colorization hints and receives
  decodes/QSOs; it does not decode anything itself.

Both MMTTY and fldigi sit behind the same seam, `TDigitalEngine`
(`src/domain/uDigitalEngine.pas`), selected by
`Settings.Digital.SelectedEngine` (`src/uDigitalEngineSelect.pas`). Nothing
downstream of that seam asks which engine it is talking to.

## What was considered and rejected: an embedded engine

Raised 2026-12-18 against `~/projects/Nexus` (a Rust ham-radio contesting
app, `github.com/kd9taw/nexus`, GPL-3.0-only), which hosts its own RTTY
demodulator in-process (`crates/tempo-core/src/rtty/`: `demod.rs`,
`baudot.rs`, `scope.rs`, `seq.rs`). An embedded engine looked attractive next
to MMTTY's Windows-only DLL coupling and fldigi's untested external-process
path. Three findings killed it:

1. **The demodulator isn't a novel asset.** Nexus's own doc comment on
   `demod.rs` calls it "a Rust port of the fldigi RTTY demodulator" -- a
   second-generation translation of code TR4W can already reach directly
   (fldigi is GPL and TR4W already integrates with it). Porting the Rust copy
   instead of the original adds a translation generation for no gain.

2. **The real blocker is audio I/O, which TR4W doesn't have, and which the
   DSP source's license or language doesn't change.** An embedded demodulator
   needs continuous cross-platform real-time sound-card capture (what Nexus
   gets from `crates/tempo-audio`, built on `cpal`/`alsa`/`rustfft`). TR4W's
   only sound code, `src/utils/uAudio.pas`, plays whole WAV files and short
   beep tones and says so explicitly: *"nothing here is timing-critical"*.
   Real-time ALSA/CoreAudio/WASAPI streaming was raised and explicitly
   deferred (NY4I, 2026-09-08: *"fate for Mac... or write a unit to handle it
   all"* -- the unit that exists handles only the non-real-time half). TR4W's
   CW keying -- a strictly easier real-time-timing problem than streaming
   demodulation -- still has only a Windows `winmm` backend; elsewhere it is
   a plain `Sleep` (good enough for keying, see `docs/MODERNIZATION_ROADMAP.md`
   4.3, and far from good enough for audio). Porting a demodulator into a program that cannot
   yet feed it live audio on two of its three platforms solves the wrong
   problem.

3. **License is a secondary concern here.** MMTTY/MMVARI/MMSSTV are LGPL,
   released by their author JE3HHT through FlexRadio's MM-Open project (see
   References). But **TR4W is never a cost/commercial product** -- it already
   discloses its own source under GPL -- so the LGPL-vs-GPL distinction, whose
   whole purpose is letting proprietary software link against free code
   without disclosure, is close to moot for TR4W specifically; either license
   would be usable the same way here.

   This raised, then settled, a real but smaller header inconsistency found
   while checking it: 12 of TR4W's 827 Pascal files -- all from the same
   fldigi/digital-engine work (issue 460) -- were headed "version 3 of the
   License, or (at your option) any later version" where the other 815 say
   "version 2 ... or (at your option) any later version." Both forms already
   grant "or later," so neither blocked anything and there was never a hard
   incompatibility (a v2-or-later file already permits combining under v3 by
   exercising that option) -- it was copy-paste drift in one editing burst,
   not a decision. **Fixed 2026-12-18**: the 12 outliers were brought back to
   the tree's established "version 2 ... or any later version" wording, via
   `tools/srcfile.py` so each file's CRLF/BOM was preserved exactly; see the
   commit for the file list. This adds no restriction (both forms still
   permit v3), it only restores the option to read a file under GPLv2 terms,
   matching every other file in the tree.

A fourth point, procedural rather than substantive: embedding via a compiled
Rust (or C) shared library reopens the exact question `CLAUDE.md` already
answers for Windows DLLs -- *"NO NEW DIRECT CALLS INTO A DLL... a new binding
is a decision, not a detail"* and *"PREFER THE FPC/LAZARUS CLASS... a raw
call carries its justification."* Swapping MMTTY.DLL for a Rust `cdylib`
doesn't remove that class of problem, it renames it, and it adds a second
build toolchain (Cargo, on top of FPC, across four release targets) with no
offsetting win.

## The decision

**TR4W does not embed third-party digital-mode DSP engines (RTTY,
FT8/FT4/FT2/MSK144/etc.) in-process.** It integrates with existing, actively
maintained programs through their own interfaces -- fldigi over XML-RPC,
WSJT-X over UDP, and historically MMTTY over its DLL plugin protocol on
Windows.

**Where an existing program's interface falls short of what TR4W needs, the
answer is a PR to that program, not a parallel reimplementation inside TR4W.**
NY4I: time is better spent strengthening the interfaces TR4W already depends
on -- as an upstream open-source contributor would -- than re-deriving their
DSP in Pascal to eliminate a process boundary.

## When this should be revisited

Only if a *different* feature creates a real, independent reason for TR4W to
own continuous cross-platform real-time audio capture -- for example, a native
FT8/FT4 decoder proposed on its own merits. At that point the audio-I/O cost
is being paid regardless, and the marginal cost of also carrying a native
RTTY/Baudot decoder drops sharply, so the calculus changes. Until then, no
single mode justifies building that layer.

**Do not re-open this on "but the engine's source is right there."** That was
the actual argument made for RTTY on 2026-12-18 and it's the one this
document rejects. It will very likely resurface for WSJT-X's own modes --
several other open-source projects host decoders derived from WSJT-X's
GPL-3.0 code (e.g. `ft8_lib`, and Nexus's own `crates/ft8`) -- and the answer
is the same: the missing piece has never been decoder source, it is TR4W's
audio I/O.

## References

- MMTTY / MMVARI / MMSSTV, LGPL, JE3HHT via FlexRadio's MM-Open project:
  <https://github.com/n5ac/mmtty>, <https://github.com/n5ac/mmvari>
- ARRL's notice of the MM applications' open-source release:
  <https://www.arrl.org/news/popular-mm-applications-released-for-open-source-development>
- fldigi integration: `src/uFldigiEngine.pas`, `uFldigiLink.pas`,
  `src/domain/uFldigiXmlRpc.pas`; design notes in `.claude/agents/fldigi.md`
- WSJT-X integration: `src/uWSJTX.pas`
- Nexus, the project that prompted this review:
  <https://github.com/kd9taw/nexus> (GPL-3.0-only). Its RTTY demodulator
  (`crates/tempo-core/src/rtty/demod.rs`) documents itself as a Rust port of
  fldigi's demodulator; its real-time audio (`crates/tempo-audio`) is the
  piece TR4W lacks.
- TR4W's current (deliberately non-real-time) sound layer and why:
  `src/utils/uAudio.pas`
- CW timing's unsolved real-time gap off Windows, the nearest comparison
  point: `docs/PLATFORM_CLOCK_ABSTRACTION.md` part 2
