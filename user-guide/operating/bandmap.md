# Use the band map

The band map organizes spots by operating frequency so you can find stations to work. Its contents depend on incoming spots, age, contest state, and display filters.

## Find and select a station

Open **Band map** from the Windows menu. Connect a [DX cluster](dxcluster.md) or use another configured spot source. Select a spot to inspect it; double-clicking invokes the tune-to-spot action.

![40 m band map showing frequency and call pairs, with N4ZZ selected and K1TTT outlined as the closest spot to the radio](../assets/v5.1.0/bandmap.png)

Each row shows a frequency in kHz and a spotted callsign. In this practice feed, the blue selection is **N4ZZ** on **7020.0 kHz**. On the bottom line you can read its age, country and beam heading, and the spotting station. The outline around **K1TTT** marks the spot nearest the radio's **7025.0 kHz** frequency.

In a two-radio setup, double-click behavior can target the inactive radio when the corresponding SO2R setting is enabled and both radios have frequency information. Two items on the right-click menu sit side by side. **Tune inactive radio to** (followed by the call of the spot under the pointer) tunes the inactive radio to that spot once, whatever the switch below says; it is grayed without two radio mode, without a frequency on both radios, or on a CQ or NEW marker. **Double-click tunes the inactive radio** is the switch (the setting QSY INACTIVE RADIO) that decides what a double-click does. Either way the active radio does not move and the operator stays in CQ on it. Verify which radio moves before relying on this during a contest.

Tuning to a spot does not complete or log a contact. Confirm the station's callsign and exchange on the air.

## Worked-multiplier target

Open **Ctrl+J → Operating → Band Map → Window and tuning** for the **Workings of a multiplier before its spot shows no M** setting.

![Window and tuning Preferences page showing the multiplier target, band map size, and tuning behavior](../assets/v5.1.0/preferences-bandmap-window.png)

**BAND MAP WORKED MULT LIMIT** accepts **1–9**, with **1** as the default. An orange **M** marks a multiplier already worked fewer times than your chosen target. **MULTS ONLY** keeps those spots visible. Sweepstakes counts a section across bands and CQ WW counts the relevant multiplier per band.

A spot needs usable multiplier information, such as a section or state in the cluster comment. Tuning to a spot does not count it as worked; logging the contact changes the count.

## Control what you see

Open **Ctrl+J → Operating → Band Map** for spot expiry, display limit, and the main filters.

![Band Map Preferences page showing spot expiry, guard band, display limit, and band, mode, and duplicate filters](../assets/v5.1.0/preferences-bandmap.png)

Right-click the map for its display controls:

| Control | Purpose |
| --- | --- |
| BAND MAP ALL BANDS | Include spots outside the current band. |
| BAND MAP ALL MODES | Include other modes. |
| BAND MAP DISPLAY CQ | Control display of CQ entries. |
| BAND MAP DUPE DISPLAY | Control whether already-worked stations remain visible. |
| BAND MAP MULTS ONLY | Limit the view to spots classified as multipliers. |
| BAND MAP SO2R DISPLAY | Adjust the two-radio display behavior. |
| Hide digital spots | Filter digital spots from the map. |
| Center on radio frequency | Center the frequency-ordered view around the radio. |
| Sort by beam heading | Sort spots by heading. Centering is unavailable while this sort is active. |
| Text size | Enlarge, shrink or reset band-map text independently of the main window. **BAND MAP SIZE** accepts **−4 to 12**. |
| Delete selected spot / Remove all spots | Remove spot entries, not contacts from the contest log. |

**BAND MAP DISPLAY LIMIT** caps how many spots can display within the available space. The map follows the active radio's band and mode. The nearest spot has an outline, and a spot within the guard band uses the VFO marker color for its frequency. Set the spot, selection and marker colors in **Preferences → Appearance → Colors**.

Enable **BAND MAP CLICK GOES TO EXCHANGE** if you want a single click to move keyboard focus to the exchange field. Its default is off.

Spot decay limits how long entries remain useful. [BAND MAP DECAY TIME](../reference/commands/a-d.md#band-map-decay-time) is used as minutes by the display's age calculation. A station can leave the frequency before the spot expires.

## Special calls

Keep a list of stations you always want to notice: a friend, a club station. Their call is drawn on a field of the **BAND MAP SPECIAL CALL COLOR** (magenta unless you change it on the Colors page), with a small star after it. The same station is picked out in the DX cluster window. The text is black or white, whichever reads better over the color, and a special call does not fade as it ages. Dupe and multiplier flags are untouched: they still show in the flag box beside the call.

**To add or remove one quickly,** right-click a spot in the band map (or a spot line in the DX cluster window) and choose **Add ... to special calls** or **Remove ... from special calls**. **To manage the list,** open **Preferences → DX Cluster → Special calls**. Type a call, and a short note if you like, then press **Add** or Enter. To change a note or remove a station, choose its row in the list first. An entry that is not a callsign is not kept, and the message under the boxes says why.

**To read a note,** rest the mouse on the marked call in either window. Right-clicking it also shows the call and its note.

A listed call matches the station however it is written: `N4AF` also picks out `N4AF/P` and `VE3/N4AF`, but not a longer call that merely contains it. There are no wildcards. The list is empty until you add to it.

Switch on **BAND MAP SPECIAL CALL BONUS STATIONS** (off by default) and a QSO party's bonus stations, the ones the contest itself names, are marked the same way until a contact on that spot's band and mode would add no more bonus.

## Why a spot might disappear

When the map has no spot to show but some are held back, it says how many and why: a filter, named as in Preferences, or spots in the cluster's `SH/DX` reply that are older than BAND MAP DECAY TIME. The cluster window still lists those old spots.

Check band/mode filters, the mult-only filter, dupe visibility, and age before diagnosing a connection failure. A contact you just logged can change how its spot is classified. Compare the raw cluster console with the filtered map to separate reception from display.

## How the display stays separate from the data

The spot list owns the spot data; the LCL form owns selection, filtering, and painting. The view requests refreshes through a small interface, with refresh work coalesced by the timer rather than treating every incoming spot as a separate full redraw. This keeps the display and incoming-data processing distinct.

??? info "Evidence and review status"
    Current controls and tuning behavior: `ui/lcl/uBandMapForm.lfm` and `.pas`. Data/view boundary: `uBandMapView.pas` and `uSpots.pas`. Band-map design history (`docs/BANDMAP_LCL_DESIGN.md`) supplies rationale but predates the implemented LCL form. Two-radio behavior and colors need a running-build walkthrough.
