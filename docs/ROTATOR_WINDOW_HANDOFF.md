# Rotator window turnover

The **Windows → Rotator** window is implemented in the `codex/rotator-window`
worktree at `C:\tr4w-d12\.worktrees\rotator-window`, based on `df4356f5e`.
The changes are in that worktree as an uncommitted diff. The Windows x64 build
is `build-out/app-x86_64-win64/tr4w_fpc.exe` within the worktree.

## Operator flow

(Later, 2026-12-04: readback, call pre-fill and Stop turning were added; see
`ROTATOR_BENCH_STATUS.md`.)

1. Open **Windows → Rotator**. The form shows the active band and the last
   heading commanded through its configured rotators. A dash indicates an
   unknown heading, including after an RT-21 TCP drop clears the last command.
2. Enter a whole-degree azimuth from 0 to 360 or a callsign or prefix such as
   `K4` or `VE3`. A prefix uses the station grid and the existing CTY.DAT
   call-area lookup. The preview shows both bearings. Choose **Turn short path**
   or **Turn long path** to send the displayed heading. 360° is north.
3. **Park at 0 degrees** sends north. **Edit presets** stores up to eight
   destinations. Clicking a filled preset sends its short-path heading.
   Blank slots stay available for later editing. Press Escape to close the tool.

Opening the form, typing, previewing and editing presets leave the antenna in
place. Enter in the destination field also leaves the pending QSO in place.

## Code and settings

- `uRotatorForm` is a native LCL modeless form. The existing managed-window
  table saves its placement under `Rotator`. The visible form refreshes band,
  route availability and last command every 500 ms.
- `uRotatorControl.ResolveRotatorHeading` resolves numeric input or calls
  `ctyGetGrid` and `LogGrid.GetBeamHeading`. It distinguishes an unrecognized
  destination from a recognized prefix that needs a station grid. The existing
  `LogStuff.RotorControl` entry point sends turns to the rotators assigned to the
  active band and publishes the configured UDP rotor broadcast. The factory
  heading is a command record. Physical azimuth requires the controller's own
  readout.
- Presets are a positional string array at `settings.Rotator.Presets` in
  `tr4w.json`. Existing files load with empty presets. A failed save restores
  the previous in-memory values. Prefix presets are resolved against the station
  grid when pressed, so station-grid changes apply to existing presets.
- Labels (issue 462, 2027-01-01) are a second array, `settings.Rotator.PresetLabels`,
  slot for slot. An older TR4W ignores it, and drops it when it saves its settings.
  `uRotatorPresetsForm` edits both; `uRotatorPreset` says what a button shows.
- The focused-control rule in `uEditingKeys` gives Enter, keypad digits and
  standard editing keys to the rotator controls where applicable.
  `uAppInputHooks` asks the same rule before sending a keypad CW memory.
- `uAppStrings` provides the menu and form captions. The 21 catalogues carry the
  new keys with English fallback and the embedded language resource was rebuilt.

## Verification and bench work

- Final Windows x64 application build passed. Menu dispatch, tab order, caption
  fit, CRLF and streaming through the real LCL form loader passed. Build output
  is in `build-out/rotator-app-final.log`.
- The unit suite passed 688,277 assertions with zero failures. It covered the
  heading resolver, numeric limits, call-area lookup, path arithmetic, preset
  JSON and managed menu ID. This run used the source immediately before the
  final keyboard routing change. Output is in `build-out/rotator-unit-tests.log`.
- The Windows GUI harness uses a disposable log and a PstRotator UDP receiver
  on loopback. The first attempt stopped before launch because the stock harness
  referenced an untracked `bench_release_ui.py`. A scratch runner that stages
  only the required drivers is retrying the final binary. Evidence belongs under
  `build-out/rotator-gui-smoke/`.
- On hardware, compare a short-path, long-path, preset and Park command with the
  controller's indication. With two band-assigned rotators, switch bands and
  confirm the same window routes to the expected antenna. See the existing
  [rotator bench status](ROTATOR_BENCH_STATUS.md).
