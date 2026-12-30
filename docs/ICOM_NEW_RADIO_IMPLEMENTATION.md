# Adding a New Icom Radio to TR4W: the CI-V Facts

This document lists what the Icom family base (`tr4w/src/radioFactory/uRadioIcomBase.pas`) sends and
expects, so that a new model can be checked against its CI-V manual.

**The steps for adding a radio are in [`ADDING_A_RADIO.md`](ADDING_A_RADIO.md)**, and that document is
the authority on files, registration and capabilities. This one covers only the CI-V values.

**Checked against `uRadioIcomBase.pas` on 2026-12-30.** Where this document and the code disagree,
the code is right: correct this document.

---

## Step 1: Values to Look Up in the CI-V Manual

### 1.1 CI-V Address (required)
Every model has a factory default CI-V address. The model's unit sets it:
`RadioAddress := $XX;` in the constructor. It must match the address on the unit's own
`RegisterRadio` call (a unit test enforces this).

To find the address of a model TR4W already supports, search for `RadioAddress :=` under
`tr4w/src/radioFactory/`. No table is kept here: it would go stale.

### 1.2 Controller Address (usually $E0)
The controller address identifies TR4W (the PC). The base class uses $E0.
**Exception: the IC-7760 uses $E1.** If frames are ignored without an answer, check this first.

Set via: `ControllerAddress := $XX;` in the constructor (see `uRadioIcom7760.pas`).

### 1.3 CI-V Transceive Menu Item (network radios)
When a **network** link opens, TR4W reads whether CI-V Transceive is on, and warns the operator when
it is off. The read is `$1A $05 <byte1> <byte2>`; the reply carries the same two bytes and then
$00 (off) or $01 (on). **A serial link does not send this read.**

The two bytes are the menu item number, and they differ by model.

| Radio | Menu Item | Where it is set |
|-------|-----------|-----------------|
| base class default | $01 $50 | `TIcomRadio.Create` |
| IC-705 | $01 $31 | its constructor |
| IC-905 | $01 $42 | its constructor |
| IC-7100 | $00 $95 | its constructor |
| IC-7110 | $01 $36 | its constructor |
| IC-7300MK2 | $00 $89 | its constructor |
| IC-9700 | $01 $27 | its constructor |

Every other model takes the default, the IC-7610 and the IC-7760 among them.

**Not verified:** the IC-7850 and IC-7851 take the default $01 $50. An earlier version of this
document gave $01 $55 for them and marked it "to be verified". Check the manual before relying on
either value.

Set via: `FTransceiveMenuBytes := #$XX + #$XX;` in the constructor.
Look up in: SET menu > Connectors > CI-V Transceive. Note the item number in the manual's command
table for `$1A $05`.

### 1.4 Can the Radio Address Each VFO? (`$25` / `$26`)
`$25` and `$26` read and set a named VFO ($00 = selected, $01 = unselected) without changing which
one is selected. The base class uses them when the radio has the `rcReadVFOB` capability.

- `TIcomModernRadio` has `rcReadVFOB`. Descend from it when the manual lists `$25` and `$26`.
- `TIcomReadLimitedRadio` does not. Descend from it when the manual does not list them. The base
  class then selects VFO B (`$07 $01`), sends the plain command, and selects VFO A again (`$07 $00`).

The IC-7760 needs no override for this: the base class accepts a `$25` reply both with the VFO byte
and without it. (The IC-718 overrides `QueryVFOBFrequency` and the IC-9700 overrides
`ProcessCIVFrame`, each for its own reason: read those units.)

---

## Step 2: Commands TR4W Uses (Verify Each on the New Radio)

Every frame is `FE FE <radio> <controller> <command> <data> FD`. The tables give the command and
the data.

### Frequency
A frequency is **5 BCD bytes, least significant byte first, 1 Hz resolution** (ten digits).

| Command | Direction | Purpose |
|---------|-----------|---------|
| `$00 <5 BCD>` | Push from radio | The selected VFO's frequency changed at the radio |
| `$03` | Read | The selected VFO's frequency. Sent only to a radio without `rcReadVFOB` |
| `$05 <5 BCD>` | Set | The selected VFO's frequency |
| `$25 $00` | Read | VFO A (selected) frequency. Reply: `$25 $00 <5 BCD>` |
| `$25 $01` | Read | VFO B (unselected) frequency. Reply: `$25 $01 <5 BCD>` |
| `$25 $01 <5 BCD>` | Set | VFO B frequency |
| `$25 $00 <5 BCD>` | Set | VFO A frequency, on a radio with a SUB receiver (IC-9700) only |
| `$07 $00` / `$07 $01` | Set | Select VFO A / VFO B, on a radio without `rcReadVFOB` |
| `$07 $D2` | Read | Which VFO is active ($00 or $01). Sent only when the model sets `FSupportsActiveVFOQuery` (IC-7760) |

After every frequency set, TR4W reads the frequency back, so a refused frequency is corrected.

### Mode
| Command | Direction | Purpose |
|---------|-----------|---------|
| `$01 <mode> [<filter>]` | Push from radio | The selected VFO's mode changed at the radio |
| `$04` | Read | The selected VFO's mode. Reply: `$04 <mode> [<filter>]` |
| `$06 <mode> <filter>` | Set | The selected VFO's mode and filter |
| `$06 <mode>` | Set | The same, for a radio that refuses the filter byte (IC-718; Omni VI in CW) |
| `$26 $00` / `$26 $01` | Read | VFO A / VFO B mode. Reply: `$26 <vfo> <mode> <data mode> <filter>` |
| `$26 <vfo> <mode> <data mode> <filter>` | Set | A named VFO's mode: VFO B on a radio with `rcReadVFOB`, both VFOs on the IC-9700 |
| `$1A $06` | Read | Data mode. Reply: `$1A $06 <dm> [<filter>]`, dm $00 = off, $01/$02/$03 = D1/D2/D3 |
| `$1A $06 <dm>` | Set | Data mode on (the configured D1/D2/D3) or off ($00) |
| `$1A $03 <n>` | Set | Filter width (`SetFilter`): $01 mid, $02 narrow, $03 wide |

**In the `$26` reply the data mode byte comes BEFORE the filter byte.**

TR4W sends `$1A $06 $00` only when leaving a data mode for a voice mode. Sent when not needed, it
stops the CI-V transceive stream on the IC-7760.

**Mode byte mapping:**

| Byte | Mode |
|------|------|
| $00 | LSB |
| $01 | USB |
| $02 | AM |
| $03 | CW |
| $04 | FSK (RTTY) |
| $05 | FM |
| $06 | WFM (read as FM; never set) |
| $07 | CW-R |
| $08 | FSK-R |
| $12 | PSK |
| $13 | PSK-R |
| $17 | DV (D-STAR) |

AFSK and Data are set as USB ($01) with the data mode on; reverse Data is LSB ($00) with the data
mode on.

### Split
| Command | Direction | Purpose |
|---------|-----------|---------|
| `$0F` | Read | Split state. Reply: `$0F $00` (off) or `$0F $01` (on) |
| `$0F $00` / `$0F $01` | Set | Split off / on |

A radio without `rcReadSplit` (IC-718) refuses the read; TR4W then keeps the state it last set.

### RIT / XIT
| Command | Direction | Purpose |
|---------|-----------|---------|
| `$21 $00` | Read | The offset, shared by RIT and XIT. Reply: `$21 $00 <2 BCD> <sign>` |
| `$21 $01` | Read | RIT state. Reply: `$21 $01 $00/$01` |
| `$21 $02` | Read | XIT state. Reply: `$21 $02 $00/$01` |
| `$21 $00 <2 BCD> <sign>` | Set | The offset |
| `$21 $01 $00` / `$21 $01 $01` | Set | RIT off / on |
| `$21 $02 $00` / `$21 $02 $01` | Set | XIT off / on |

The offset is **2 BCD bytes, least significant byte first, 0 to 9999 Hz, then one sign byte**:
$00 plus, $01 minus. The sign byte is always sent: without it the radio takes the offset as plus
(measured, IC-7110).

Some radios have no `$21 $02` (the IC-7100). TR4W stops asking after the first refusal, until the
link next comes up. A radio declared without XIT (`HasXIT` false) is sent no XIT command at all.

### TX / PTT
| Command | Direction | Purpose |
|---------|-----------|---------|
| `$1C $00` | Read | TX state. Reply: `$1C $00 $00` (receive) or `$1C $00 $01` (transmit) |
| `$1C $00 $01` | Set | Transmit (PTT on) |
| `$1C $00 $00` | Set | Receive (PTT off) |

### CW
| Command | Direction | Purpose |
|---------|-----------|---------|
| `$17 <text>` | Set | Send CW text. **No sub-command byte**: the text follows `$17` directly |
| `$17 $FF` | Set | Stop sending CW |
| `$14 $0C` | Read | Keyer speed. Reply: `$14 $0C <BCD-hi> <BCD-lo>`, a value 0 to 255 |
| `$14 $0C <BCD-hi> <BCD-lo>` | Set | Keyer speed |

The speed value is two BCD bytes: the first holds `value div 100`, the second `value mod 100`.

**Set:** `value = ceiling((wpm - min) * 255 / (max - min))`. Minimum and maximum come from the
radio's capabilities (`CWSpeedMin`, `CWSpeedMax`): 6 and 48 on a modern Icom, 6 and 60 on the IC-718.
It is a ceiling because the radio truncates when it decodes.

**Read:** `wpm = 6 + round(value * 42 / 255)`. This uses 6 and 48 for every radio and does not read
the capabilities.

### Voice Keyer
| Command | Direction | Purpose |
|---------|-----------|---------|
| `$28 $00 <n>` | Set | Play voice memory n (1 to 8) |
| `$28 $00 $00` | Set | Stop playback |

### Transceiver ID
| Command | Direction | Purpose |
|---------|-----------|---------|
| `$19 $00` | Read | Transceiver ID. Reply: `$19 $00 <id>` |

It is sent once per connection, after the first mode reply (`$04` or `$26`), when the bus is quiet.
The id is the model's DEFAULT CI-V address, not the address the operator may have set on the radio.
TR4W only logs it, and logs when it differs from the configured address. **It starts nothing.**

### Band Edges (probes)
| Command | Direction | Purpose |
|---------|-----------|---------|
| `$02` | Read | Band edges. Sent once per connection; the reply is logged |
| `$1E` | Read | TX band count and edges. See [`ICOM_BAND_ENUMERATION.md`](ICOM_BAND_ENUMERATION.md) |

A radio that refuses `$1E` is not asked again until the link next comes up.

### Band Scope
`$27` carries the band scope. It is not covered here: see `TIcomRadio.StartSpectrum` and
`uIcomScope.pas`.

### Replies
`$FB` is "command accepted" and `$FA` is "command refused".

---

## Step 3: What TR4W Asks, and When

**When a network link opens** (`CIVStreamOpened`): `$1A $05 <menu>` (transceive check), `$1A $06`
(data mode, where the radio has one), `$14 $0C` (CW speed), then the band scope commands.

**On every poll** (`PollRadioState`), each one only when the radio has the capability:

| Query | Capability |
|-------|------------|
| `$21 $01`, `$21 $00`, `$21 $02` | `rcReadRIT` |
| `$0F` | `rcReadSplit` |
| `$1C $00` | `rcReadTXStatus` |
| `$07 $D2` | none: the model sets `FSupportsActiveVFOQuery` |

**The selected VFO's frequency and mode are NOT polled here.** They arrive as `$00` and `$01`
pushes, which is why CI-V Transceive must be on. The shared polling thread asks for frequency and
mode when it connects.

---

## Known Radio-Specific Quirks

| Radio | Quirk | Where it is handled |
|-------|-------|---------------------|
| IC-7760 | Controller address is $E1, not $E0 | `ControllerAddress := $E1` in its constructor |
| IC-7760 | Answers `$07 $D2` (which VFO is active) | `FSupportsActiveVFOQuery := True` in its constructor |
| IC-7760 | An unneeded `$1A $06 $00` stops its transceive stream | `TIcomRadio.SetMode` sends it only when leaving a data mode |
| IC-9700 | MAIN and SUB receivers: a push does not say which one it is for | `FMainBandProcessingOnly := True`; both VFOs are read and set through `$25` / `$26` |
| IC-7100 | No `$21 $02` (XIT state) | Learned from the first refusal |
| IC-718 | Refuses `$21`, `$0F` read, `$1C` and `$07 $D2`; `$06` takes no filter byte; speed range 6 to 60 | Its own unit, `uRadioIcom718.pas` |
| IC-7300 | Serial only | Registered with `[rlSerial]` |
