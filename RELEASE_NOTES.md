# TR4W Release Notes

**TR4W (TRLOG 4 Windows)** is a free, open-source contest logger for 64-bit Windows, Linux, macOS and 64-bit Raspberry Pi. It supports CW, SSB and digital operation, contest logging, radio control, POTA, SO2R and multi-operator stations.

Coming from TR4W 4.x? Start with [Why upgrade from 4.x?](https://tr4w.github.io/TR4W-D12/features-since-4.html) for the benefits and the steps to bring your station and logs forward. The notes below cover changes by release; [CHANGES.md](https://github.com/TR4W/TR4W-D12/blob/main/CHANGES.md) has the implementation details.

---

## Contributors

| Call | GitHub | Commits (as of 2026-12-29) |
|--------|--------|---------|
| N4AF — Howie Hoyt | [@n4af](https://github.com/n4af) | 346 |
| NY4I — Tom Schaefer | [@ny4i](https://github.com/ny4i) | 4,499 |
| GM0GAV — Gavin Taylor | [@gm0gav](https://github.com/gm0gav) | 12 |
| K0TI — Dan | [@Dan-K0TI](https://github.com/Dan-K0TI) | 10 |
| Vojtěch Šádek | [@vksadek](https://github.com/vksadek) | 1 |
| Dmitriy Gulyaev UA4WLI | | (Original Author of Win32 Port / Pre-GitHub)|
| N6TR - Tree | [@n6tr](https://github.com/n6tr) | (Original TRLOG (DOS) Author) |

Various contributors along the way

---

<!-- D12-CHANGELOG-BASELINE: 51fd7b6d -->

<!--
The marker above is what /update-changes reads to decide what is already
documented: only commits AFTER that sha are in scope. It lives HERE, near the
top, because that is where the tooling looks for it -- the prose explaining the
D7 boundary now sits immediately above the 4.x history itself, where its claim
is true.
-->

---

## Unreleased

<!--
In-arrears versioning: new user-facing entries accumulate here as work lands; the
version number is assigned later, when a release is cut. To cut a release: rename this
"## Unreleased" to "### X.X.X (YYYY-MM-DD) — HANDLE", move it under the appropriate
month group below, and bump tr4w/src/Version.pas to match. Keep entries
user-facing — no file paths or source-level jargon.
-->

---

## 5.1.x — January 2027

### 5.1.31 (2027-01-01) - NY4I

#### Please read first

- **Rescore a log from before this version** if its score matters to you: a duplicate contact
  could count as a multiplier, and a few callsigns and zones were counted wrongly. The changes are
  described below.
- **Is your log under a callsign from another country?** Import its ADIF file again. TR4W now asks
  whether the contest should use that callsign's country and zones.

#### Scoring

- A duplicate never counts as a multiplier.
- MM/W1AW is portable in Scotland. It was taken for a maritime mobile station. A station at sea or
  in the air keeps its suffix, and W1AW/AM is in no country.
- A zone the contest does not count, such as 0 or 41 in CQ WW, is not a multiplier. The contact
  keeps the zone you received.
- In WPX, a prefix counts even when the country file does not know the callsign.
- A log under a callsign from another country is scored from that country. New Contest fills in
  the country and zones and leaves the state, section and grid for you.

#### Contests

- **New:** the Commonwealth Contest and the UKSMG Summer Es Contest, with the files their sponsors
  ask for. Our reading of a few of their rules awaits confirmation, so check your claimed score.
- **KV prvenstvo ZRS:** 80 meters, CW and SSB only, as the rules say. The license year you send
  counts as a worked multiplier, once in each mode.
- **WAE:** TR4W refuses a QTC with a station on your own side of Europe.
- **Idaho QSO Party** has its 2027 bonus counties. The dates of the IRTS, PCC, NCCC Sprint and Kids
  Day contests are right for 2027.
- **Vermont QSO Party:** the notice about the club list is a message box, so you can read all of it.
- **POTA:** the text you typed beside a park goes into the ADIF file.

#### Logs

- **Restore** in New Contest brings back a log from a backup. It lists the backups of that log, and
  Browse opens one from anywhere. Your present log is renamed and kept.
- **ADIF import** reads files it used to skip, shows its progress, and says why when nothing comes
  in. A file with thousands of contacts takes seconds.
- In a multi-operator station, the other stations are told when a log is not being saved, and again
  when it is.
- A note shows in the log again, with its band, frequency and operator.
- County names in the ADIF file are the official FIPS names.
- The Cabrillo header is kept with the contest. Preferences holds the values a new contest starts
  with, and a blank name, state or postal code comes from the Station page.

#### Operating

- **Tools > Sent Exchange** sets what {EXCHANGE} sends. The message editor shows what a message
  sends.
- **Ctrl-Alt-1** and **Ctrl-Alt-2** open the settings of Radio 1 and Radio 2, as in TR4W 4.x.
- **SEND PARTIAL CALL ONLY**, off by default: in CQ mode, Enter on a call with a ? sends the call
  and not the exchange.
- After **Pause**, the cursor returns to the field you left.
- The auto-send arrow shows when you use one radio.
- The computer's clock is checked every hour, and whenever it jumps. The status line tells you when
  it is off.
- The Stations window opens at once with a large log. On Linux it takes about half a second for 4,000 stations.
- On Linux, a window that opens by itself no longer takes the keyboard from you.

#### DX cluster

- **{MY_STATE_DISTANCE:200}** in a cluster command lists the US states within that distance of your
  grid. The sample commands use it.
- The cluster command menu says which commands file it uses when there are two.
- A command that is too long for the cluster is refused. It was cut and sent.

#### Digital and rotators

- With **fldigi**, each keypress is one transmission. It went back to receive between the call and
  the exchange.
- Rotator presets can have names.

#### Languages and accessibility

- Many more texts are translated in 19 languages. New translations are drafts until someone reviews
  them.
- A screen reader can name most of the boxes in Preferences.

#### Known limits

- A log that is locked when you open it is not reported to the other stations.
- The Nebraska and New Mexico QSO parties have not published their 2027 bonus lists. TR4W pays no
  rare grid or W1AW/5 bonus for 2027 until they do.

---

## 5.1.x — December 2026

### 5.1.30 (2026-12-30) - NY4I

#### Please read first

- **Rescore** a Vermont QSO Party log with both RTTY and FT8 contacts, and an LZ DX log from a
  station in Bulgaria. The changes are described below.

#### Linux

- A WinKeyer or a radio on a USB serial adapter that is unplugged connects again when you plug it
  back in, also when Linux gives it another `ttyUSB` number. You do not have to choose the port
  again. Two adapters of the same model with no serial number still cannot be told apart.
- Changing tabs on the radio page of the setup wizard no longer shows "Cannot focus a disabled or
  invisible window".
- In Preferences, New Contest and Edit QSO, the default button is on the right, as on other Linux
  and Mac programs.

#### macOS

- Left Shift moves the RIT down and right Shift moves it up. Both keys moved it down before.
- The default button is on the right, and buttons and title bars no longer have Windows-style icons.
- The **Spectrum** button in the radio window fits its text.

#### Starting TR4W

- If some of TR4W's own files are missing, a message says which ones and where they belong, before
  the setup wizard opens. You can continue or exit.
- The setup wizard says so when it cannot reach HamDB.org to look up your callsign.
- The country file is the one of December 24, 2026.

#### Radios, CW and voice

- **Elecraft K4:** the Shift keys move the RIT offset also when RIT is off. RIT is not turned on.
- **Phone S&P F1** can play a voice memory in the radio, and with two radios each plays its own.
  A Kenwood TS-890 over the network, and HamLib, now get the right command for it.
  Please report whether it plays on yours.
- FLRig and DXLab Commander get the mode when the band changes.
- The CW box in the main window is gray only when TR4W cannot send CW, not in SSB or digital.
- New message words: `{MY_CNTY}` and `{MY_POWER}`. `{MY_STATE}` is always your state, also in your
  own state's QSO party.
- **List of Commands** says what every command does.
- The warning about two devices on one port also covers rotators.

#### Contests

- **Vermont QSO Party:** RTTY and FT8 contacts are no longer dupes of each other. The grid of a dupe
  does not count. As the rules require, call history and callsign files do not fill in the exchange.
  A DX station's country prefix still comes from its callsign.
- **LZ DX:** a station in Bulgaria counts zones and countries, not districts.
- **WAE:** a QTC series counts as activity for the ten-minute rule.
- A setting that the open contest depends on keeps its value until you restart TR4W. The text
  beside it says so.

#### Your log

- Every contact has an operator. With nobody logged in, or in an import that names none, it is the
  station's callsign. **Verification Checks** lists older contacts that have none.
- When QRZ refuses a contact, TR4W says why in plain words.
- A contact from another station on the network with an unknown band or mode is left out, and TR4W
  tells you how many.

### 5.1.29 (2026-12-29) - NY4I

Version 5.1.28 was not published. This summary includes its changes, for anyone updating
from 5.1.27.

#### Please read first

- **Rescore logs from these contests** made with an earlier version: IARU HF, CQMM, the Idaho
  QSO Party and the New Zealand (Jock White) Field Day. Also rescore a mobile log from the
  Louisiana, Missouri, Oklahoma or Tennessee QSO party. The changes are described below.
- **New Zealand Field Day** now has its own **MY BRANCH NUMBER** setting. A log that kept the
  branch number in MY ZONE is converted when you open it.

#### Icom radios

- **Discover** finds an IC-7110 and shows which of your saved radios each found radio is.
- A network connection keeps trying until the radio answers, logs out when it closes, and says
  **Radio not ready** when the radio does not accept it yet. An IC-7110 no longer drops
  the connection every 70 to 80 seconds after a quick reconnect.
- In split, VFO A keeps its own mode. The filter choice works, and a negative RIT offset is
  sent as negative.
- On the IC-7110 and IC-9700, TR4W follows the MAIN receiver only.
- When an IC-9700 is in satellite mode, TR4W says so and shows no frequency. Set the band and
  mode yourself for those contacts.

#### Elecraft radios and CW by CAT

- With a K4 or K3, a spot on another band always sets the mode. A phone spot could come up in CW.
- With CW by CAT, a pause between two words no longer ends the message early. That affected
  auto-CQ, the return to CQ, and Escape.
- Auto-send ends with the call, whether you press Escape or backspace the call out. By CAT it no
  longer sends a space between letters.

#### YCCC SO2R box

- The box is found on 64-bit Windows, which earlier versions never did. TR4W also finds it when
  you plug it in later.
- The CW keyer in the box works like a WinKeyer, including the speed pot. Choose it in the
  keyer editor, where you choose a COM port.
- A new window shows the transmit and receive radio, and a click changes them. **Hardware > SO2R
  box** has the headphone settings, with Latch and Split Stereo.
- Switching YCCC SO2R on or off in Preferences takes effect at once, with no restart. If TR4W
  can't send a click to the box, it says why.
- The port list in the keyer editor follows what is plugged in, including the YCCC box.

#### Callsign data (TRMASTER.DTA)

- The callsign file has 67,907 calls, 64,211 of them with the operator's name. New sources are
  the Marconi Club member list and [HamDB.org](https://www.hamdb.org).
- **Help > Download TRMASTER.DTA** gets the current file again. It had been getting one from
  September.
- If the downloaded file is older than the one you have, TR4W shows both dates and asks before
  it replaces yours.

#### Editing contacts and recordings

- **Edit QSO** shows the exchange as you copied it. Correct the text, and the contest's own rules
  update the contact.
- State/Prov, ARRL Section and the fields for one contest have their own places.
- **Play QSO** plays the qsorder recording of a contact from the log's right-click menu or Edit
  QSO. qsorder must run on the same computer.
- Contacts keep the submode TR4W shows. Before an export, TR4W lists digital contacts with no
  known submode so you can set them.

#### Contests

- **New:** BARTG Sprint75 and BARTG Sprint PSK63.
- **Vermont QSO Party:** FT8 grids are accepted and count as multipliers. FT8 contacts already in
  a log have no grid until you import them again.
- **Idaho QSO Party:** FT8 and similar modes earn no points, as the rules say.
- **New England QSO Party:** New Contest asks for your county. When you operate in New England, a
  New England contact needs its county, not only the state.
- **IARU HF:** a headquarters station or official no longer counts as a zone multiplier.
- **CQMM** follows the sponsor's current rules. CQMM and South American WW accept `599 NA`.
- **RSGB RoLo:** the exchange is a six-character locator, and each contact sends the one received
  in the contact before. The contest is on 80 meters only.
- **Mobile stations** in the Louisiana, Missouri, Oklahoma and Tennessee QSO parties get credit
  for the counties they operated from.
- Self-spotting is allowed in the QSO parties whose rules permit it.
- When an exchange is refused, the cursor goes to the word that is wrong.
- Several contests sent your state where the rules ask for something else. The Roundup now sends
  a serial number from Alaska and Hawaii.

#### POTA

- A park number typed alone uses your own country's prefix: `1234` is US-1234 for a US station.
- The parks fill in the state when they are all in one state.

#### Band map, windows and settings

- **Windows > Statistics** shows each operator's contacts and the last 60 minutes.
- Sorting the band map by beam heading now goes from 0 to 359 degrees, so stations in the same
  direction stay together.
- Saved spots that are too old no longer appear at startup.
- **F1** shows the whole help for a setting. F1 and the number pad never send CW in a settings
  window.
- The keyer editor has a **Test** button that says which WinKeyer answers.
- On Windows, a message box comes to the front when you return to TR4W. It could stay hidden and
  block the program.
- Large transverter offsets, such as 116 MHz for 2 meters, now reach the radio.

#### ADIF, network and other programs

- ADIF import keeps a county-line contact as one contact with all its counties.
- One bad maritime mobile record no longer stops an ARRL 10 Meter import. TR4W reports it.
- Contacts that WSJT-X and JTDX send to UDP port 2333 are accepted.
- UDP lookup is sent when you accept a call with Enter or F1, as well as Space.
- On a multi-operator network, contacts from another station appear in the log at once, and a
  large backlog no longer freezes the window.

#### Linux

- Enter and Esc work in the Alt-D window, and Alt-D on a function key opens it once.

#### Known limits

- Wisconsin and South Carolina mobile stations do not get credit yet for the counties they
  operated from.
- With two radios, voice messages and MMTTY still use the active radio for a message meant for
  the other one.

### 5.1.27 (2026-12-24) - NY4I

Versions 5.1.24 through 5.1.26 were not published. This summary includes their main changes
for anyone updating from 5.1.23.

#### Please read first

- **Two-radio CW could transmit on the wrong radio.** With DTR or RTS keying, a message meant
  for the inactive radio could go out on the active one. TR4W now keys the intended radio
  throughout the message and does not key both at once.
- **PTT could remain on** after a mode or keying-setting change during transmission, or after
  some voice messages. TR4W now releases PTT on the radio it keyed. Escape stops the message.
- With two radio mode off, a message for the inactive radio is now refused with a notice.
  Earlier versions sent it on the active radio.

#### Two radios (SO2R)

- The station profile's **SO2R enabled** setting now controls two radio mode. Each profile
  keeps its setting, including when you update.
- Each radio uses the CW output named for it in the station profile, so the two radios can
  use different keying methods. **If one WinKeyer keys both radios, set CW output 1 and CW
  output 2 to that WinKeyer.** Set its key ports for the radios in WinKeyer settings.
- `{INACTIVE}` sends a message on the other radio; `{INACTIVE_SWAP}` also switches to it when
  you type a call. Stored messages using the old codes are converted when loaded.
- The band map can tune the inactive radio without clearing the exchange you are typing.
  In Band Lockout applies, and the TX indicators show which radio is transmitting.

#### WinKeyer

- **Check the sidetone in WinKeyer settings.** If you never chose one, earlier versions could
  show and save 4000 Hz. Choose **Keyer's own setting** to use a WinKeyer 3's sidetone. A new
  keyer starts with this choice and its sidetone on.
- The speed pot now sets and shows the correct speed. A WinKeyer that is missing or stops
  responding shows a gray **WK** and a notice; TR4W reconnects when it returns.

#### POTA

- An activator can find parks by name or reference in New Contest or **This contest's values**.
  Parks belong to the contest log, so check the park there before your next activation.
- An N-fer is one contact and one ADIF record listing all your parks. The POTA log also shows
  both signal reports and the state; ADIF carries the state with or without a park.
- **Ctrl-T** repeats the parks and state from the last logged contact. Click the operator
  name to pass the mic, or press **Ctrl-O** to switch back.

#### Contests and exchanges

- QSO parties now use the right DX prefix and default exchange, and ADIF import/export keeps
  a state or county supplied only in the exchange. Search and pounce no longer hangs after
  a report and place in the Texas QSO Party and similar contests.
- ARRL RTTY Roundup import now counts US and Canadian states and provinces as multipliers.
  Field Day accepts class and section in either order; Sweepstakes, Field Day and Winter
  Field Day ask for the section they send, not MY STATE.
- A refused exchange says why. When you change station details while a log is open, TR4W
  warns if that log will keep its original exchange until you restart.
- Croatian DX, UBA DX and several QSO parties have updated sponsor rules. See the dated
  sections below for rule details and which older logs need a rescore.

#### Settings, logs and connections

- Preferences now applies changes only when you save; Cancel undoes them. It names values it
  cannot accept instead of silently dropping them.
- New logs, exports and reports have separate folders. A removed log drive reconnects when
  available again; failed saves and backups state the cause and preserve the previous backup.
- A refused TCI connection shows the server's reason. The TCI server's transmit safety
  cutoff now stops both radios.
- macOS has a light or dark appearance setting; Linux follows the desktop theme. Restart
  TR4W after changing the Linux theme.

#### Known limits

- With two radios, a YCCC box, voice messages and MMTTY still use the active radio for a
  message meant for the other one.
- Dark mode is not available on Windows.

### 5.1.26 (2026-12-22) - NY4I

5.1.24 and 5.1.25 were never published. If you are coming from 5.1.23, read those two
sections below too.

#### POTA

- A state you type in the exchange is now written to the ADIF file as the station's state,
  with a park or without one. World Radio League gets it too.
- Importing an ADIF file now keeps the state of a contact that also has a park.

### 5.1.25 (2026-12-22) - NY4I

#### POTA

- The log shows the report you sent (RST S), the report you received (RST R) and the state,
  beside the parks. The Points column is gone from the POTA log.
- A signal report typed on its own is now the one you received, as in every other contest.
  Until now POTA stored it as the one you sent.
- To log both reports, type sent/received: 559/549. Type 559/ when only the report you sent
  is not the usual 599, or /549 for the one you received. Two reports with no slash are
  refused with a message.
- Ctrl-T (Repeat Last Location, for a second operator) fills in the parks and the state of
  the last contact you logged. It used to bring back parks from an older contact. A line on
  the main window reminds you of the key.
- The totals show how many different parks you have worked, on each band and in all.

#### Operators

- Passing the mic: click the operator name on the main window to log in another operator, or
  press Ctrl+O to switch back to the previous one.

#### CW

- The exchange shown above the call field now gives the report as you send it, 5NN. The log,
  Cabrillo and ADIF still say 599.

#### World Radio League

- A park entered with its state (US-4562@US-CA) is uploaded as the park, with the state in
  its own field.
- World Radio League takes at most 7 parks on each side of a contact. A contact with more is
  uploaded with the first 7, and the logger status says how many were left out.

#### Usability

- A word of digits after a slash in the exchange, such as /549, is no longer taken as the
  call of the next station. Typing /W1AW still puts W1AW in the call field after you log.

### 5.1.24 (2026-12-22) - NY4I

#### POTA

- New Contest: an activator now chooses parks from a searchable list -- search by name or
  reference, add one or several at once, and see each park's name. An invalid reference is
  named and refused.
- A new activation starts with no parks chosen.
- A station in several parks (an n-fer) is now one contact: one log row, one QSO, one point
  and one ADIF record listing every park. Older logs that hold a row per park still export
  one record for them.
- New Contest asks which state you are in when the chosen parks do not settle it. That state
  belongs to the log and never changes your station's state.
- A park that is not in the park list needs you to give the state yourself; a state TR4W had
  filled in is cleared when another park makes it uncertain.
- A park that is not in the state you are in is refused, with a message naming the park and
  its state, in New Contest. Removing the wrong park clears it.
- In New Contest, the "State you are in" row now sits directly under the chosen parks,
  beside the note asking for it, and takes no room while hidden.
- An activator with no park list is asked once whether to download it.
- Export writes MY_STATE, and writes a park listed in several states with its state (for
  example US-4562@US-CA). That form is accepted on import and when typed as a worked park.
- The log's QTH column is headed Park, is two parks wide and wraps the rest.
- Clicking a spot whose comment names parks (in the band map, or a double-click on the
  cluster console) fills the exchange with those parks. A spot's parks win over call history.
- An activator's log file name now carries the parks, for example
  "POTA 2026-12-22 US-3791_US-1880 NY4I.db". A hunter's log keeps the plain name, and a name
  already taken still gets the next number.

#### Contests

- CWT, Marconi Day and FOC Marathon: the received member number is now kept in one member
  number field. Older logs are moved over once, after a verified backup. Cabrillo and ADIF
  output is unchanged. Leading zeros are no longer kept (0123 becomes 123).
- CWT, FOC Marathon and Ten-Ten have a Mem # column in the log (it replaces FOC# for FOC
  Marathon). CWT and Marconi Day refuse a member number of 0 or above 65534.
- Edit QSO: the Ten Ten Number box is now labeled Member number, PCC gains a Club member box,
  and Member number, Club member and Region show only for a contest that uses them.
- Croatian (9A) DX is scored by the sponsor's 2026 rules: DXCC and WAE countries are
  multipliers for every entrant, the night-time bonus applies to everyone, 9A stations score
  correctly for European entrants, and only 160 to 10 m CW and SSB count. Older logs need a
  rescore.
- UBA DX CW and SSB follow the sponsor's 2027 rules: Belgian sections are multipliers for
  Belgian entrants, Mount Athos counts as an EU country, Russia and Belarus score 0, only
  80/40/20/15/10 m and the contest's own mode count, and the CW weekend is the last Saturday
  of February. Older logs need a rescore.
- Colorado QSO Party follows the sponsor's 2026 rules: the exchange is RST and county,
  state, province or DX (no name); 80 to 2 m CW and phone only; Conejos and Mineral counties
  are no longer read as Connecticut and Minnesota. An older log still opens.
- Self-spotting is now allowed in the Colorado, Virginia, Minnesota, Ontario and Atlantic
  Canada QSO parties, as their sponsors' rules say.

#### CW

- CW enable, CW tone, code speed and the stereo pin now take effect as soon as they are saved
  in Preferences, with no restart. Changes made with Alt-K, the speed keys and the sidetone
  toggle during a session still work as before.
- CW SPEED SYNC ignores a speed reading from the radio outside 1 to 99 WPM.

#### Digital modes

- Ctrl+= now resends the last message in Digital mode, as it does in CW.

#### Radio control

- Yaesu radios on a serial ASCII link no longer get a stray carriage return after each
  command, which could make the radio drop the next command (seen on an FT-891 as a frozen
  VFO A). The FT-891 also writes its CAT rate, timeout and RTS settings to the support log.

#### Band map and cluster

- Special calls: keep a list of callsigns, each with an optional note. A spot for one is
  marked with a colored field and a star in the band map and the cluster window. Add or
  remove calls by right-clicking a spot, or in Preferences. The note shows when the mouse is
  over the call and in the right-click menu. An optional setting also marks a contest's bonus
  stations while they still have a bonus to give.
- A spot's dupe flag now follows the log that is open, so a call worked in this log is no
  longer shown as a backup multiplier after switching logs or editing a QSO.
- CALL WINDOW SHOW ALL SPOTS now works: with it on, dupe spots are kept for the call window
  (but stay off the band map), so tuning in S&P shows every callsign TR4W knows.
- NEXTBANDMAP now steps on from the spot you double-clicked, not from the last spot it tuned
  to itself.
- An empty band map now says why it is empty.
- The DX cluster login call now follows the cluster chosen in the list.

#### Logs and files

- New logs go in a databases folder, exports in exports and reports in reports. File > Move
  Older Logs moves existing ones.
- The live log reconnects by itself once a removed drive comes back; until then it says "Log
  unavailable" (drive or folder not found) rather than "read-only". The entry panel shows two
  short lines that fit the window, such as "QSO not saved".
- A failed backup now says, on one readable line, the folder and a simple cause, such as
  "Backup to <folder> FAILED: the disk is full."
- Backup destination: Tools > Verification checks now tests that the destination can be
  written; saving Preferences tests it again; and a backup made while the destination is
  already failing says so and that it will retry.
- A backup is flushed to the drive before it replaces the previous one; if that fails, the
  previous backup is kept.
- Saving settings on a full disk now says the file, the folder and the cause on separate
  lines, and no longer leaves an empty tr4w.json.new behind.
- If the contest log cannot be opened (for example on a full disk), TR4W names the file and
  the cause instead of a misleading "No callsign specified!!" message, and a headless export
  stops with an error code instead of reporting success.
- Edit QSO no longer carries the previous QSO's received number (or age, check, zone,
  prefecture or Ten Ten number) onto a QSO that has none.
- WRL real-time upload turns itself off when a different contest log is opened, since a WRL
  logbook belongs to one contest, and tells you how to turn it back on and resync.
- The Cabrillo header sections of an old tr4w.ini are now carried over only by the
  converter: a station with an existing settings file and an empty Cabrillo header should run
  tr4wconvert once.
- The file viewer's Edit menu has "Copy file path", ready to paste into another program's
  import dialog.

#### Usability

- Windows stay inside the screen's work area: Edit QSO and the Rotator window no longer open
  partly off screen on smaller screens, a saved window size that is implausible (such as 1
  pixel high) is ignored and repairs itself, and a window moved back on screen at start-up no
  longer flips between two saved positions.
- The log grid shows its newest QSO whole at start-up and after a row-height change.
- Preferences search ranks results better (typing "mul" now finds BAND MAP WORKED MULT LIMIT
  near the top), ignores accents, and shows every match with its full place in the settings
  tree. Related words are now translatable per group.
- A Preferences setting changed and then changed back before saving is no longer ignored.
- First-run conversion now says why the converter did not start: the file is missing,
  antivirus software stopped it, or the system refused it, with the reason.
- The serial port list is as wide as its longest name, and the box in the radio editor is
  wider.

#### Linux and macOS

- macOS: Cmd-Q and the Quit menu item now run the normal shutdown, so the radio is stopped
  cleanly and the window layout is saved.
- macOS: CW elements now end on a deadline, to fix every element running about 6 ms long
  (35 WPM went out at about 32). Not yet measured on a Mac.
- macOS: a serial port no longer repeats its own name in the list.
- Linux and macOS: a saved window on a monitor that is gone is moved back on screen, as on
  Windows.
- macOS: the log grid keeps its newest QSO in view.
- The QSO number, call and exchange fields use the system's fixed-pitch font.
- The guides now say DTR CW keying works on Linux and macOS, with the measured timing.

#### Translations

- Italian: both the program and help catalogs now carry a reviewer's corrected translations,
  and menu items, verification check names and log reports that were stuck in English are now
  translatable.
- New text from this release is in every catalog as a draft marked for review.

### 5.1.23 (2026-12-18) - NY4I

- Includes everything listed under 5.1.22, 5.1.21 and 5.1.20 below. None of those three were
  published: 5.1.22's own fix left the binary's embedded language resource out of step with the
  catalogue files, which failed the Linux and macOS builds (and would have shipped those
  platforms with stale translations). Rebuilt and committed here; Windows is unaffected, since it
  rebuilds that resource itself every time.

### 5.1.22 (2026-12-18) - NY4I

- Includes everything listed under 5.1.21 and 5.1.20 below. Both were never published: a second
  internal translation-catalogue check (a caption's wording had changed with no matching catalogue
  update) was still failing the Windows build after 5.1.21's first fix, and is fixed here. Nothing
  else changed.

### 5.1.21 (2026-12-18) - NY4I

- Includes everything listed under 5.1.20 below. 5.1.20 was never published: its Windows build
  failed one internal translation-catalogue check (a new Digital-interface heading had no entry),
  which is fixed here. Nothing else changed.

### 5.1.20 (2026-12-18) - NY4I

#### CW

- Weight and Farnsworth settings now take effect immediately — a change made in
  Preferences no longer requires a restart to take effect.
- A new CW setting, CT Spacing (Preferences > CW Settings > Speed and
  characters), gives the CPU/DTR keyer the shorter 6-dit word space that
  WinKeyer calls "CT spacing"; the standard 7-dit space stays the default.
- Help > Send support files no longer produces a corrupted zip when run while
  TR4W is actively logging.
- The main window's CW indicator now shows a configured-but-unreachable
  keyer port's line (DTR or RTS) in grey, instead of just "CW: none".

#### Contests

- CWT: name and member number now export correctly in ADIF — a member number
  could previously be written into the wrong field.
- CWT: the totals grid's multiplier row is correctly labeled "Calls", not
  "Prefixes".
- CWT and CW Open: a contest with more than one session per day now names its
  log by the session it belongs to, so a second same-day session no longer
  gets an ambiguous "...2.db" file name.
- The time-left display now counts down correctly for contests with more than
  one timed session per day.
- The "tour" bar (minitour row), missing since the 5.x rewrite, is back.
- Turning on call-history download after answering "no" the first time now
  loads the file immediately, with no restart needed.
- Band map: the right-click "Delete" item now names the callsign it will
  delete.

#### Logs and files

- Cabrillo exports no longer write a trailing space after "END-OF-LOG:".

#### Digital modes

- MMTTY gained a real link to the engine for PTT, handshake and status — a
  first working version.
- If an MMTTY you started by hand is found already running, TR4W no longer
  starts a second copy — it reports the conflict instead.

#### Usability

- Serial ports are no longer accidentally held open by other programs: opening
  the log in a text editor no longer locks TR4W out of its own radio's COM
  port afterward.
- Preferences: an entry that gets refused now keeps the dialog open and puts
  the cursor in the field that needs fixing, instead of closing and losing
  your other changes.
- A message box from TR4W no longer gets stuck behind the main window.
- Typing Enter in the Preferences search box no longer sends an unrelated CW
  message to the radio.
- Preferences search can now find the radio list by typing "poll",
  "keyer port", "DTR" or "RTS".

#### macOS

- fldigi and MMTTY are now properly closed when TR4W quits (Cmd-Q or
  "Quit TR4W"); previously they could be left running.
- Preferences no longer loses keyboard focus when switching back to TR4W from
  another app.
- "File > Exit" is hidden, since "Quit TR4W" already lives in the TR4W
  application menu, matching every other Mac app.
- The app icon is now a faithful rendering of TR4W's real icon.

### 5.1.19 (2026-12-16) - NY4I

- Includes everything listed under 5.1.18 below. 5.1.18 was never published: its Apple silicon Mac and Raspberry Pi builds failed one internal check, which is fixed here. Nothing else changed.

### 5.1.18 (2026-12-16) - NY4I

#### Upgrading

- **This release changes the log format (version 17) and the multi-op protocol (version 9). A log
  opened here can no longer be opened by 5.1.16 or earlier. On a multi-op network every station and
  the server must run 5.1.18.** Back up any log you may want to open in an older version.

#### New contests

- **BARTG HF RTTY** and the **BARTG January Sprint**.

#### CW

- CW on DTR or RTS is now even when the radio is polled on the same serial port (K4, IC-9700 and
  others). Before, dots and spaces could vary by up to 20 ms.
- The CPU keyer follows the program's speed. A new CW TIMING LOG setting records each element's timing.

#### Digital (RTTY)

- Digital messages: new RTTY message shapes, and Enter sends them in Digital. A new Digital window
  shows the received text, and a click puts a call or exchange into the entry window. fldigi can be
  the digital engine.
- The RTTY contests now log RTTY correctly, and Cabrillo writes RY. ARRL RTTY Roundup counts 80 to 10 m.

#### Contests

- **ARRL 10 Meter:** a /MM station sends its ITU region, and the region is a multiplier.
- **CWT:** name and member number, or name and state, province or country, are checked; a name-only
  entry from a DX station is accepted.
- **PCC:** the club member's mark is its own field, and cut numbers (5NN) are accepted.
- **Gagarin Cup:** only R3HP can send CG and only U4MIR can send CV; both count double.
- **WW Digi, Stew Perry, Makrothen, European VHF, Tesla:** distances and points follow the sponsor's rules.
- **Croatian DX, WAG, DARC 10 Meter, DARC Christmas, Arktika Spring, RDAC, LABRE, Virginia QSO Party,
  ARRL DX:** exchange checks and multipliers follow the sponsor's rules.
- **Marconi Club QSO Party Day:** Cabrillo follows the club's template; a blank EMAIL makes the export
  wait and ask.
- TOEC is listed as an inactive contest.

#### Logs and files

- A header tag with no value is no longer written to Cabrillo or ADIF. Grid squares are written in
  capitals.
- RI1F and RI1AN calls are no longer counted as Russia.

#### Usability

- Help > Send support files zips your log, settings and CW timing files and opens an email.
- Dialogs are kept on the screen. Radio, profile and cluster lists are sorted.
- A radio or TCI link that goes away is noticed in seconds.
- Program messages can be imported from an earlier contest log.
- Swedish: the translation was reviewed and corrected by Peter SM6FPC.

#### Also new since 5.1.16

5.1.17 was never the download-page release, so its changes are repeated here.

- **Marconi Club A.R.I. Loano QSO Party Day** is a new contest. The log column is headed **Mem #**, and
  each member counts once per band. Download the member list with the Help-menu call history download.
- New station value **MY MEMBER NO**, kept with each QSO and editable in Edit QSO. PCC and Arktika
  Spring send your club number only when it is stated for that contest.
- **ARRL 10 Meter:** a number typed for a W, VE or XE station is refused, because they send a state or
  province.
- A greeting is sent only when the name is known. Correcting a call and pressing Enter refills the
  exchange for the corrected call.
- A read-only tr4w.json is reported at start-up, and TR4W offers to make it writable.

### 5.1.17 (2026-12-11) - NY4I

#### New contest

- **Marconi Club A.R.I. Loano QSO Party Day** (MCD-QSO-PARTY): the exchange is RST and a serial
  number, and a club member sends an MCnnn number. The log column is headed **Mem #**, and each
  member counts once per band. Download the member list with the Help-menu call history download;
  TR4W then turns on USE CALL HISTORY FILE for you.

#### Club member number

- New station value **MY MEMBER NO**, kept with each QSO and editable in Edit QSO. It is sent only
  in a contest that asks for it.
- PCC and Arktika Spring now send your club number only when it is stated for that contest, not
  your everyday MY STATE.

#### ARRL 10 Meter

- A number typed for a W, VE or XE station is refused ("Improper domestic QTH!!"), because they
  send a state or province. A refused entry no longer leaves a bogus DX multiplier on the next
  contact.

#### Keying and entry

- A greeting (the ~ in a message) is sent only when the name is known, so "GA" alone is no longer
  sent.
- Correcting a call in the callsign window and pressing Enter now refills the exchange for the
  corrected call, in CQ and in S&P, even when the first call was unknown. A station you have worked
  before still gets its call history lookup.

#### Settings

- A read-only tr4w.json is now reported at start-up, and TR4W offers to make it writable, instead
  of failing on the first save.

#### Upgrading

- **This release changes the log format (version 15). A log opened here can no longer be opened by
  5.1.16 or earlier.** Back up any log you may want to open in the older version.

### 5.1.16 (2026-12-09) - NY4I

#### First run and the Setup Wizard

- **Find my old settings...** is a new button on the "Convert now" offer and on the first page of
  the Setup Wizard. It opens a file picker, starts in the usual 4.x folders, and converts the
  tr4w.ini you pick, so an old installation in a different folder is no longer a dead end. At
  start-up TR4W also looks in the usual 4.x folders for an ini to offer.
- Radios in an old tr4w.ini are now added to the radio library at start-up, even if you skip the
  conversion.
- The wizard no longer ends in a dead end when there is no profile, and its log now says what it did.
- A radio TR4W cannot connect with, such as a serial radio saved as a network radio, is now named
  at start-up, and Preferences will not save it until it is corrected.

#### Old CFG files

- Opening an old .cfg no longer shows a warning for each of the dozens of function-key memory
  lines. They are not settings; use **Settings > Program messages > Import** to bring them in.

#### CW and serial ports

- The log now says which line keys CW (DTR or RTS), and RTS keying on the same port as CAT is
  logged clearly. At TRACE level each keying line change is logged.
- A serial port that cannot be opened now reports the Windows error number and text, and names the
  program in TR4W that already holds it.
- Removed a false stop-bits error, and an unsupported CW speed is reported once per connection
  instead of on every change.

#### Translations

- Corrected wrong Settings, Tools and Radio captions in Korean, Japanese, Italian, Greek, Mongolian
  and Romanian.

### 5.1.15 (2026-12-08) - NY4I

#### CW

- The main window's CW cell now shows how CW is actually being sent: **WK** (with the WinKeyer
  version) when a WinKeyer is active, **DTR** or **RTS** for the computer keyer, **CAT** when CW is
  sent by the radio, and a dimmed **CW: none** when nothing can key.
- CW can be keyed by DTR on the same serial port that carries CAT (tested on an Elecraft K4).
- Keypad numbers 1 to 9 now play the CW message memories, and the CAT PTT line is no longer raised
  while sending CW.

#### Program messages

- **Import messages from a TR4W (D7) CFG file** is a new button in the Program messages window. It
  reads an old .cfg, shows what it would import in a grid (new, replaces, same) and lets you tick
  what you want. CW and phone memories are imported, and so are the other messages, such as the
  REPEAT S&P exchange and the QSL messages. Nothing else in the file is touched. Cancel is the
  default button.
- A message containing a character code of 128 or higher, such as a prosign, no longer loses it
  when the log is closed and reopened. Messages already damaged cannot be recovered.

#### Rotators and antennas

- New Antennas library, rotators keyed by band, a rotator window selector, and PSTRotator heading
  readback. A portable call such as W4/NY4I now points at the right country.

#### Radio

- Radio commands are sent off the main window, so a slow or switched-off network radio no longer
  stalls the screen. Quitting while a connection is being made no longer waits for it.

#### macOS

- Fixes the macOS builds, which did not compile in the first 5.1.14 attempt (that release was never published).

#### Languages

- Corrected Swedish, Korean, Ukrainian, Russian, Chinese and Finnish wording in the new dialogs.

### 5.1.13 (2026-12-05) - NY4I

#### Raspberry Pi

- TR4W now has a download for 64-bit Raspberry Pi (new, lightly tested).
- Fixed blank windows and repeated access violations seen on the Pi desktop.
- Known problems: some text is cut off with the Pi's larger font, and the Setup Wizard's Cancel
  confirmation may not appear.

#### Radio and network

- On Linux, a network radio that was switched off or unreachable could freeze the window for several
  seconds after Enter. Fixed. Other radio commands are still sent from the window itself; that is
  being changed next.

#### Contests

- A main-window field shows **time left** in a contest with one timed period, and "Starts in" during
  the day before. Turn it on or off in Preferences > Appearance.

#### DX cluster

- The Commands menu shows each command with your values filled in. A command with a missing value is
  not sent, and you are told which one.
- TR4W now ships only a sample commands file and never overwrites yours.

#### Rotator and band map

- The band map outline in beam-heading order follows the rotator.
- Choosing a preset no longer stops the next call from filling the destination.

#### Windows and files

- Minimizing the main window hides TR4W's other windows, and restoring brings them back.
- After **File > Open Log**, the restarted window can come to the front.
- The Windows installer includes the libtailcat license notices again.

#### Preferences

- The help text on the DX Cluster page fits better on Linux.

### 5.1.12 (2026-12-04) - NY4I

#### Contests

- SAC: a Russian or Belarusian station is now logged, as an X-QSO with no credit, instead of the
  typed entry being cleared.
- New Contest: the checkbox reads **I am in North America (+ AK and HI)** where that is what it
  means, and the box it opens is labelled **MY STATE/PROV**.

#### Mac

- The columns of the external logger and colour lists in Preferences now fill the list when the
  scrollbar comes or goes.
- Starting TR4W from a terminal with a relative path no longer risks losing its help text and other
  bundled files.

### 5.1.11 (2026-12-04) - NY4I

#### Rotator

- New **Windows > Rotator** window: turn by azimuth, callsign or prefix, short or long path, with Park
  and station presets. It resizes like the other windows.
- It shows the rotator's current heading, fills in the call from the main window, and has **Stop
  turning** (not on every rotator type).
- A Green Heron RT-21 on the network now retries when a heading reply is missed.

#### Radio

- Elecraft K4, K3 and KX3: **INH** shows while the radio is in TX TEST, not only once you transmit.
- Removed an unneeded command sent to Elecraft serial radios, and the repeated TX TEST query to a
  networked K4.

#### Fixes

- **QSO needs** now shows bands for contests that count a station once per mode or once altogether,
  such as ARRL 10.
- ARRL 10 New Contest asks **I am in North America** again.
- Duplicating a radio or keyer no longer leaves the copy sharing the original's identity; affected
  setups are repaired on load.
- Preferences, the editors and the Setup Wizard ask before Esc or Cancel throws away changes.
- Dupe sheet titles follow a radio change.
- Say Hi accepts the name tokens in messages.
- Several buttons and captions that were clipped now fit.

#### Mac and Linux

- Serial ports can be selected for radios, keyers and rotators (new, lightly tested).
- Linux packages include HamLib.
- A contest file given by full path now opens.
- Mac: CW speed is Control+Up/Down, and the bottom status line is no longer cut off.

### 5.1.10 (2026-12-03) - NY4I

**Multi-op: update every station and tr4wserver together.** The network protocol changed.

#### Correcting a log (new, and still being refined)

- View / Edit Log has a **Change Common Values** button, to change the operator or a station value on
  contacts already logged. The log is backed up first.
- **This Contest's Values** shows what this contest sends, your station default and what the logged
  contacts hold, and lets you change them. Correct Station Facts now opens this window.

#### Rotator

- Green Heron RT-21 over the network: Find your controller, and a message tells you when a turn was not
  sent. The controller accepts only one network connection at a time.

#### General QSO and POTA

- The General QSO exchange can be typed in any order; the report, name, state and grid are recognized.
- A POTA activation from several parks shows and exports every park.

#### ADIF export

- Counties are written as state and county, such as FL,Pinellas.
- A STATE that is not valid for the country is no longer written as a STATE.

#### Multi-op

- A contact or edit is marked sent only when the server confirms it.

#### Radios

- Elecraft K4: no more flipping band indicator when the dial is outside the radio's band.
- Icom IC-7110: the CI-V Transceive setting is read correctly.

#### Band map and DX cluster

- Stepping follows the order shown, and a click waits so you can double click.
- The cluster Commands menu can edit and show your commands file.

#### Usability

- Help > How do I...? finds the key or menu for a typed question, and Preferences search reads a plain
  question.
- A new per-contest choice for where the initial exchange comes from.
- The date and clock no longer stay on the previous day.

#### macOS and Linux

- macOS: an Intel build is added, and contest logs close and read correctly.
- Linux: saving a password now gives up after a time limit where there is no keyring.

## 5.1.x — November 2026

### 5.1.9 (2026-11-28) - NY4I

#### The log window

- **Scrolling no longer garbles the log.** After scrolling with the scrollbar, each row could show only a
  thin slice of itself.

#### Band map and spots

- Clicking a new spot clears the message left from the last one, such as "is a dupe!!".

#### Online score posting

- When the score server does not answer in time, the window now says **Timeout** instead of "Failed to
  connect". Your score may still have arrived.
- **Post now** now tells you when a post is already in progress.

#### External loggers

- **One contact refused by Club Log no longer stops the rest.** An upload answered with error 422 now fails
  that contact only. A refused edit of a contact already sent still pauses Club Log for you to check.
- When an upload does not succeed, the log file now includes the server's reply, with your passwords and
  keys hidden, for Club Log, QRZ, Cloudlog/Wavelog and World Radio League.

#### Usability

- The Program message windows show which messages you are editing (CQ, search and pounce / exchange, or
  other) and CW or SSB.
- The New Contest search also finds a contest by its short name, such as POTA or ARRL SS.

### 5.1.8 (2026-11-28) - NY4I

#### Linux

- **Text now fits its windows on high-resolution screens.** On a 192 DPI Mint desktop, labels and buttons
  were cut off, or text was half size. Windows are now scaled to the screen, including the setup wizard,
  New Contest and Preferences. Not every window has been checked yet.
- **A first start opens the main window at the same size as the dialogs,** with Function Keys under it.
  A size you choose is kept. If you have already run TR4W, your saved size stays; drag the window wider to
  enlarge it. Some tool windows, such as the dupe sheet, still open small.
- The package now includes the DX cluster list.
- **A keyring that does not answer no longer freezes TR4W.** On an account with no keyring, a first start
  could stop for good. TR4W now waits 30 seconds, says the password cannot be saved, and carries on without
  asking the keyring again until you restart it. If a keyring password prompt is on screen, answer it
  within that time.

#### Two radios

- **A radio that is not there no longer takes a band away.** With two radio mode off, or radio 2 switched
  off, band up and down could still skip the band radio 2 was last on.
- Skip active band and in-band lockout now apply only in two radio mode and only while the other radio is
  connected. When it is not, TR4W says so and every band is open.
- QSY inactive radio, the SO2R band map display and Wait for strength also need two radio mode. Preferences
  greys the options under Two radio mode while it is off.

#### External loggers

- **Club Log test mode is now announced.** With a test API key, Club Log accepts a QSO and saves nothing;
  TR4W now says so on screen.
- The log file records the result of every upload, and at DEBUG level the HTTP status number.
- **A replaced API key now takes effect when you save Preferences, with no restart,** for Club Log, World
  Radio League, Cloudlog/Wavelog and QRZ; so do the certificate and Allow insecure boxes. QSOs still waiting
  are sent with the new settings. A new logger, a changed address, account or logbook, any DXKeeper change,
  or a key that is empty or cannot be read still needs a restart, and TR4W now says so in a message when you
  save. Changing the key does not resend QSOs that Club Log accepted in test mode.

#### Radios

- The help for the radio editor's Startup command says it is for radios that take plain text commands.

#### Contests

- **REF CW and SSB accept the exchange again.** Every typed entry was refused. French stations send RST
  and department, everyone else RST and a serial number. More than two words are refused.
- **California, Pennsylvania and Virginia QSO parties, ADIF:** your sent exchange is now written serial
  number first, then your location, as the received exchange is.
- **Contests where only some stations send a location, and the rest a serial number:** if your station
  settings held a state, a station outside the host area sent it instead of its serial number. This covers
  ARI DX, CIS, Hungarian DX, Helvetia, King of Spain, RDAC, SP DX, UN DX, YU DX, OK-OM, PACC, REF,
  Ukrainian DX, WAG and YO DX. If you made a Cabrillo file for one with an earlier 5.x release, check it.
  **If you are in the host area, tick "I am in" in New Contest and enter your code there;** a code kept only
  in your station settings is no longer sent.
- **DARC Christmas Contest and RSGB 1.8 MHz:** your station's everyday state is no longer sent as a DOK or
  a district. A station without one sends a serial number (Christmas) or no district (RSGB). The RSGB
  Cabrillo file writes `--` where there is no district, sent or received, as the sponsor's sample does.
  If you made a Cabrillo file for either with an earlier 5.x release, check it and export it again.

### 5.1.7 (2026-11-27) - NY4I

#### Contests

- **IARU HF now sends your ITU zone.** If your station settings held a state, it was sent in place of the
  zone: in the function keys, the Cabrillo file and the ADIF file. A headquarters or member station is sent
  as before when you enter its abbreviation in New Contest. If you made an IARU HF Cabrillo file with an
  earlier 5.x release, check it and export it again if it shows your state. Messages you edited yourself are
  not changed.
- **ARRL Digital sends a four-character grid square,** as the rules require, even when your station grid has
  six. Your log keeps the full grid.
- **QSO parties: DX contacts export correctly.** Florida, Idaho, Nebraska, New England, the 7th Call Area and
  West Virginia could leave a DX station's location blank in the Cabrillo file; Florida could also write
  something like `DL1`.
- **QSO parties whose DX stations send their country:** TR4W fills in the prefix from the callsign when
  nothing else has filled the exchange, keeps what you log, and refuses another country's prefix or a typo.
  This covers Alabama, Arizona, Florida, Idaho, Illinois, Louisiana, Mississippi, Nebraska, North Dakota,
  Oklahoma, Ontario, South Dakota, Tennessee, Texas, Vermont, Washington (Salmon Run), West Virginia and
  Wisconsin. Alabama and Florida also refuse `DX`. Vermont writes the prefix even when `DX` was logged.
  Wisconsin's Cabrillo still shows `DX`. A state, province or county is accepted from any callsign, and a
  maritime mobile as you type it.
- **A DX entrant in Arizona, Tennessee, Texas or the Salmon Run now sends its own prefix,** not `DX`.
- **ADIF:** entering only the signal report no longer writes it twice. ALL JA's sent exchange now includes
  the report, and the Wisconsin QSO Party's exchanges no longer include one.
- **ARRL Sweepstakes ADIF:** the received exchange is written with its parts spaced and in the
  sponsor's order (`43 M 31 CT`), however you typed it.
- **ARRL DX from outside the US and Canada uses a power, not your state.** New Contest asks `MY POWER` for
  such a callsign (and `MY STATE` for a US or Canadian one). Enter a number or an abbreviation (`100`, `K`,
  `KW`); your everyday state is never sent in its place. A log that held the power in `MY STATE` keeps
  working.
- **ARRL DX: the Cabrillo file of a station outside the US and Canada was missing the state or province you
  received.** If you made one with an earlier 5.x release, export it again.
- **Arktika Spring is now listed as inactive.** New Contest shows it after the active contests, and your
  existing Arktika logs still open.

#### Program messages

- **List of commands:** the rover words are listed without braces, like the other commands, and
  double-clicking adds them. A line under the list reminds you to type the braces when you type a command
  yourself.

### 5.1.6 (2026-11-26) - NY4I

#### ALL JA Cabrillo

- **The Cabrillo file now includes the signal reports.** Each QSO line was missing both the report you sent
  and the report you received. The power letter is now written with the prefecture number, as in `10M`.
  If you made an ALL JA Cabrillo file with an earlier 5.x release, export it again before sending it.

### 5.1.5 (2026-11-26) - NY4I

#### Default exchange messages

- **CW contests send 5NN.** In contests with a zone exchange, such as CQ WW and IARU, the default messages
  sent 599.
- **RTTY contests send 599.** CQ WPX RTTY, the ARRL RTTY Roundup, UR-DX RTTY and the Russian WW Digi sent
  5NN. CQ WW RTTY still sends 599.
- Contests that allow both CW and RTTY use the same messages for both.
- Messages you have edited yourself are not changed.

#### WAE QTCs

- **QSOs sent in a QTC are marked as sent again,** so they are not offered a second time. QSOs already sent
  with an earlier 5.x release are not marked retroactively.
- **A series stopped early** is logged with the number actually transferred.
- **No longer offered:** X-QSOs, zero-point QSOs and QSOs with the station receiving the QTC. A received QTC
  reporting your own call is refused. The limit of 10 per station ignores portable suffixes such as /P.
- **Deleted QTCs** no longer count in the score or appear in the Cabrillo file. Their series numbers are not
  used again.
- **If saving a series fails,** the window stays open so you can try again.

#### Importing old logs

- **Only logs in the current TR4W 4.x format are imported.** An older log is now refused with instructions,
  instead of sometimes being read incorrectly.

#### Scripts

- **`/IMPORTLOG` no longer shows a warning** when another TR4W is running.
- **New `--unattended` switch:** TR4W exits with an error instead of waiting for an answer.

### 5.1.4 (2026-11-26) - NY4I

#### Preferences

- **Missing settings are back.** Since 5.1.1, the lower part of several Preferences pages showed labels with
  no boxes to change them: Band Map, Hardware, SCP, Network (including Computer Name), Audio, Two-radio,
  WSJT-X and Bands, including the band plan **Edit** button. This happened on Windows, Linux and macOS. Your
  saved values were not affected.
- **Network page on Linux:** the explanations no longer overlap the fields below them.
- **CW output** drop-downs on the Radios page are wide enough to show the port.
- **Alert Color** can be set again, at the top of the Colors page.
- **Old settings files:** Paddle Port, Serial Port Debug and Stereo Control Pin are no longer used. A file
  that names them now loads without a complaint.

#### CW keying

- **DTR/RTS keying now works for radios connected over the network,** such as a K4 connected by Ethernet with
  its keying on a COM port. The port was ignored, so CW did nothing. The log now says when the keying port
  opens, and why CW cannot be sent if it does not.

### 5.1.3 (2026-11-25) - NY4I

#### WSJT-X

- **No WSJT-X option is on by default.** Most operators never use WSJT-X, so a new install has all of them
  off. Ticking WSJT-X in the setup wizard switches it on, and it works at once with no restart. A settings
  file that already turns it on keeps it.
- **What WSJT-X sends is kept as sent, in any contest.** A grid such as FN41 stays the grid, not the name,
  and the signal report (-12) stays -12. A contest that needs a field the record lacks, such as a county or a
  zone, still logs the QSO and shows one line saying what to fill in.
- **The call stays through the QSO.** With AUTO S&P on, WSJT-X shifting the dial when it transmits was read
  as you tuning away, so TR4W left CQ and cleared the call. While WSJT-X is driving, that no longer happens.
- **A logged call no longer comes back as a dupe.** After WSJT-X logged a QSO, its next message entered the
  same call again and flagged it. It now stays out until WSJT-X moves on to another station.
- **The exchange window fills from the other station's reply.** In General QSO on a digital mode you see the
  report and grid (`-08 FN41`); other contests get what WSJT-X can supply. Your own typing is never
  overwritten.

#### ADIF export

- **STATE is written from the grid the other station sent**, when that grid lies in one state of that
  station's country. A US call in CN88 is WA, and a Canadian call there is BC. A grid that reaches two
  states gets no STATE rather than a guess. The grid data now comes from the ARRL's list, which corrects
  grids the old table gave one state when they touch two.

#### External loggers

- **A DXKeeper failure says why:** "DXKeeper did not answer: it is not running, or its TCP server is off",
  with the host and port. The QSO is safe in TR4W's log.
- **Resync re-sends DXKeeper's failed QSOs.** It sends only those DXKeeper never received, so pressing it
  twice cannot duplicate. The External loggers window's Resync button now names the logger it acts on.

#### Contests

- **OZCHR scores the same-zone point from your ITU zone,** as the IARU contests do.

### 5.1.2 (2026-11-24) - NY4I

#### Cloudlog and Wavelog

- **Find your station location.** In the Cloudlog editor, **Find...** asks your server for your station
  locations and lets you pick one. The box keeps the number and the name, for example
  `2 - Countryside (NY4I)`; only the number is sent. Cloudlog needs the number: a name makes it refuse the
  QSO with "unauthorized".
- **Errors now say what to change.** A 404 says to end the address with `/index.php` (a Cloudlog that runs
  through `index.php` needs it). An unauthorized answer is split into its real causes: the API key, a
  station location that is not the key owner's, or a callsign that does not match the station location. A key
  without write permission says so.
- **Plain http is said, not hidden.** Typing an `http://` address now tells you, once, that everything sent,
  including the API key, travels unencrypted, and recommends https. If you must use http, tick the new
  **Allow insecure (plain http)** box on the Cloudlog definition (Save, then restart TR4W). When a send is
  refused for plain http, the Connection column and Edit QSO's External loggers window say why, and one
  short, non-modal line appears on screen.
- **A paused logger says why** instead of blaming the credentials every time.

#### External loggers window

- **Windows > External loggers** shows every logger with its state and counts, refreshed while it is open,
  with a **Resync** button for each and **Edit / add...**, which opens Preferences on the External Logger page.
  It does not take focus from the call window.

#### Multi-op network

- **A restarted station gets its own computer ID back.** Restarting TR4W a few minutes after closing it could
  show "Computer ID A is already in use by another station" because the server still held your previous
  session. The server now recognises its own station (same address, same version, same contest) and takes the
  ID over; a second takeover within 30 seconds is refused so two stations cannot fight over one letter. This
  needs the updated TR4WServer or TR4WServerPy, which you start yourself.
- **A quiet retry for older servers.** If a server still refuses the ID, TR4W retries quietly for a minute with
  one status line and shows the dialog only if it persists.
- **A server closing the link is not a crash.** The link to TR4WServer closing, for example on an idle timeout,
  used to write a `[CRASH]` record with a backtrace in `tr4w.log` and delayed the reconnect by several
  seconds. It is now one plain line. Real faults still write `[CRASH]`.

### 5.1.1 (2026-11-24) - NY4I

#### ALL JA

- **Prefecture and power class are their own fields.** The New Contest dialog asks for your prefecture and
  power class, and Edit QSO shows the other station's prefecture and power class in their own boxes. The
  Cabrillo and ADIF output carry them in the columns and tags the sponsor's tools expect.
- **Every refusal says why.** Typing `101 H` and pressing Enter used to do nothing and say nothing. A
  prefecture that is wrong, a missing power letter, or a letter that is not H, M, L or P now each get a
  message that names the problem, and nothing is logged.
- **The multiplier list is exactly the sponsor's:** prefectures 02-47, Ogasawara (48) and Hokkaido's regions
  101-114. Entries that were never part of the contest no longer count toward the possible multipliers.
- **ADIF states.** The other station's prefecture is written as the ADIF `STATE`, and yours as `MY_STATE`:
  Hokkaido's regions all become `01`, Ogasawara is `O`, and nothing is written when no state can be
  determined.

#### External loggers

- **See what happened to each QSO.** Edit QSO has an **External loggers...** button. It lists every
  configured logger for that QSO: delivered, handed off, failed with the reason, or not sent with the reason
  (paused, switched off, not running).
- **One QSO that cannot be sent no longer stops the rest.** A QSO the logger cannot use, for example one with
  no frequency, is marked failed for that logger with the reason. Logging and the other QSOs carry on, and
  you get one short, non-modal line instead of a paused logger.
- **Resync button.** Each logger in Preferences > External logger has a **Resync** button. It sends the QSOs
  the logger does not have yet, and re-sends ones you have fixed since, without creating duplicates.
- **A duplicate at WRL is not a failure.** WRL answering that it already has a contact is now treated as
  delivered.
- **DXKeeper gets the same record the ADIF export writes**, including the contest's own fields, instead of a
  shorter hand-built one.
- **QSOs with no frequency.** When a QSO has a band but no frequency, the ADIF export and the loggers receive
  the band's default frequency (from the Band Plan), marked `APP_TR4W_FREQ_ASSUMED`. Your log still shows no
  frequency, and TR4W's own import restores that.

#### Languages and layout

- **Long translations fit.** Preferences, the Setup Wizard and the radio editor size their labels to the
  language in use instead of cutting text off, and the Preferences tree widens to its longest caption.
- **The Preferences tree captions are translatable** and were English in every language before.
- **Corrections:** about 270 Spanish entries (Reports was a single letter, CW "output" was "production"),
  German port and keyer wording, and "port" read as a harbour and "serial" as a serial number in 17 other
  languages. These are still machine-assisted translations that reviewers can correct online.
- **A language file placed beside the program overrides the built-in translations**, which is how three
  months of fixes went unseen on one machine. TR4W now says so in the log and on screen when that happens.
- The **Open log file** button on the Logging page fits its caption in every language.

#### Data and multi-op

- **TRMASTER.DTA** is downloaded from TR4W's data site first, with the web site as the fallback, so a network
  that blocks one still gets the file.
- **TR4WServer's log** is checked for integrity before anything is written, and a verified backup is made
  before Clear all.
- **Jock White Field Day and ALL JA Cabrillo columns** end with the separating space the sponsors' tools need.

#### Diagnostics

- **Log times are UTC.** Every line in `tr4w.log` (and the start-up trace, crash reports and the Telnet
  trace) now carries a UTC time in 24-hour form with a trailing Z, for example `2026-11-23 02:58:27.466Z`,
  so a log sent from anywhere in the world reads the same. Lines written by earlier versions have no Z
  and were in local time. `hamlib_trace.log` is HamLib's own and keeps its own time.

### 5.1.0 (2026-11-22) - NY4I

#### Before upgrading

- **Multi-op stations.** Upgrade every station to 5.1.0 and use a protocol 5 server. Keep the old
  server log and each station's log. The new server starts with an empty log. Reconnect the stations
  so they can send the contacts they logged.
- **Contest logs.** TR4W verifies a backup before upgrading an older contest log. Keep that copy
  if you need to reopen the contest in an earlier version.

#### Highlights

- **Safer logging.** Unsaved entries stay on screen. If the disk fills, free space and press Enter
  to retry. Automatic backups run in the background.
- **Correct station details.** Use **Tools → Correct Station Facts** to fix a sent value, such as
  your zone, across eligible contacts.
- **Easier multi-op reconnects.** Stations catch up on missing contacts and keep their own operating settings.
- **More room to operate.** Resize the main window in both directions.
- **The exchange you send, above the call field.** The exchange TR4W will send for this contact is
  shown above the call window.
- **Multipliers at a glance.** The remaining-multipliers windows show a worked multiplier as a black
  cell with white text, a multiplier that wants a backup (a second contact) in orange, and how many
  times each has been worked. A spot whose comment names a multiplier is coloured as a needed one
  (CLUSTER SPOT COMMENT MULTIPLIER, off by default).
- **Band map and self-spotting.** The map follows the radio's band and mode and has its own text size
  and colors. Self-spot from the **Control** menu or enable automatic self-spotting.
- **Commands and messages.** Find call-window commands under **Tools → Commands**. Function-key
  messages use braces and can include rover details or another station's frequency. A leading `$`
  inside the braces sends the command to the inactive radio: `{SPAN=+}` widens the panadapter span of
  the radio you are using, and `{$SPAN=+}` widens it on the other radio.
- **Contest updates.** Added RUS-WW-DIGI and the Weekly RTTY Test. Updated Winter Field Day for 2027,
  RU3AX Memorial, and many QSO parties. Use **ROVER** to select your operating locations and log
  county-line contacts together.
- **Radio and digital logging.** Added native FLRig support, improved Flex reconnection, and added
  optional N1MM-style logging and FT2 support.
- **External loggers.** Resend contacts to a selected logger or create a World Radio League logbook
  from its logger row.
- **Callsign and exchange data.** TRMASTER and call history reload without a restart. More contests
  now offer call-history downloads.
- **Windows installation.** Program Files installs save writable files under `%APPDATA%\TR4W`.
  The Start menu opens these release notes.
- **Accessibility and language.** More controls have tooltips, screen readers can read the main
  callsign field in Preferences, and the help translations have been extended with draft text.

Implementation details are in the [developer changelog](https://github.com/TR4W/TR4W-D12/blob/v5.1.0/CHANGES.md).

## 5.0.x — November 2026

### 5.0.44 (2026-11-19) - NY4I

#### Setup wizard

- The WSJT-X page now offers every WSJT-X setting that Preferences does: send callsign highlighting
  to WSJT-X (so it colours dupes and new multipliers), let WSJT-X control the radio through the DX
  Commander interface, and the multicast group (advanced), as well as the on/off switch and the UDP
  port. Switching WSJT-X off greys the rest. Only the settings you change are written.
- When you run the wizard from the Tools menu, a "restart needed" line tells you which WSJT-X changes
  need one.
- Discover now lists every address of a K4 on its own line with the radio's name, for example
  "192.168.73.159 (K4Z-SN00199.local)". A K4 Zero with Wi-Fi and Ethernet both connected reports both
  addresses; they used to be pasted together into the IP field, where neither worked.

### 5.0.43 (2026-11-19) - NY4I

#### Logs move to schema 10 - back up first

- TR4W now records on every QSO whether the contest's own rules refuse it (a band or mode the contest
  does not count, for example CW in the Sweepstakes phone weekend). Cabrillo, ADIF, the log grids and
  Edit QSO all read that recorded answer instead of working it out again when they run, so the log
  window, the Edit QSO window and the exported file always agree.
- Edit QSO now shows such a QSO as an X-QSO: the box is checked and greyed, because the contest made it
  one. Your own X-QSO box still works as before and is kept separate.
- Rescore Log refreshes the answer, so if a contest's rules change, the next rescore releases the old
  QSOs the new rules count.
- A contest log is converted the first time this version opens it, and TR4W 5.0.42 and earlier will
  refuse it afterwards. **Back up your contest log before opening it with this version.**

#### Linux

- The external logger editor and the setup wizard's logger page lay out correctly on Linux. Notes under
  the provider fields were drawn off the bottom of the page.

### 5.0.42 (2026-11-18) - NY4I

#### A full disk no longer loses your log

- If the disk fills while you are logging, TR4W keeps the log open for viewing instead of shutting it
  down. You can still open and read any QSO. The QSO you were typing stays in the call and exchange
  fields, and you are told once, plainly, that the log is not being saved.
- The message says how much to free and where, for example "free 10 MB on D:". After you free the
  space, press Enter: the QSO logs and "The log is writable again" appears. No restart.
- A failed save no longer clears your entry, and the "not saved" line stays on the status line.
  Edit QSO refuses to save while the log is read-only, and says why.
- A failing backup now says it in one short line with the reason, for example "Backup to d:\... FAILED:
  the disk is full." The technical detail goes to tr4w.log.
- Known limit: if the disk is already full when TR4W starts, the log cannot be opened at all.
- On a multi-op network, QSOs a station could not save are still held by the other stations, and the
  station catches them up when it next starts.

#### Contests

- New QSO parties: Illinois, Louisiana, Mississippi, South Dakota, Canadian Prairies and Atlantic Canada.
- Iowa QSO Party accepts only JTTY among the digital modes. JTTY (WSJT-X 3.3's keyboard mode) is now a
  mode TR4W knows. In an ADIF file it is written as MFSK with a TR4W-specific tag, because ADIF has no
  JTTY yet.
- ARRL Sweepstakes: a QSO in the wrong mode (CW in the phone weekend, phone in the CW weekend) is now
  an automatic X-QSO: logged, with no points and no multiplier. FM is not counted as phone, and
  digital is not counted in either, until the sponsor's wording is settled.
- Louisiana offers its own Cabrillo overlay categories (WIRES, TB-WIRES, POTA).
- Mississippi: an FT8 or FT4 QSO with no grid is logged at zero points. The Illinois county LEE is
  accepted as a three-letter code.

#### Setup wizard

- The first-run wizard can now set up an external logger, a rotator and WSJT-X. Each page is optional.

#### macOS

- The macOS package carries the Tailcat library. The 5.0.40 package did not, so Use Tailcat could not
  connect there.

### 5.0.41 (2026-11-17) - NY4I

#### Logging and the QSO record

- Every QSO now records the station facts it was sent with: name, FD class, check, precedence,
  postal code and FOC number join the grid, section and zone it already kept. Correcting a value
  later (for example a Sweepstakes precedence entered wrongly at New Contest) no longer rewrites the
  sent exchange of every earlier QSO. Edit QSO shows and edits these values per QSO.
- Changing a station value that the open contest also states now asks once: "Station default only" or
  "Also this contest", and offers to correct the QSOs already logged. This was only the licence year
  before.
- The Station page shows the open contest's own values (including right after New Contest), and
  says so when they differ from your station defaults.
- Logs move to schema 9. Back up a contest log before opening it with this version; earlier
  versions will refuse a schema 9 log.

#### New Contest

- "Upcoming contests first" sorts the list by when each contest runs next, and every row shows its
  next date and time. Many more contests now state their schedule (Winter Field Day, ARRL 10 m,
  ARRL Digital, ARRL January VHF, CQ WW SSB and about thirty others).
- The Preferences Station page checks each field against its own format when it loses focus.

#### Radios

- DXLab Commander can send CW by CAT (not yet tried on a real rig).
- The bundled HamLib is 4.7.2.

#### Fixes

- The pinned taskbar icon now shows the program as running, and a click activates it.
- Many backlog fixes: QSO parties (Alabama, New Jersey, West Virginia, Arkansas, Kentucky), a QSO
  credits a county and its host state, Phone refuses a 3-digit RST, the first-run setup wizard,
  shutdown order, export write failures, and settings persistence.

### 5.0.40 (2026-11-12) - NY4I

#### Windows

- TR4W for Windows is 64-bit only. There is no 32-bit build of TR4W 5, and there are no plans for
  one; the installer now says so and stops on a 32-bit Windows. If you are on a 32-bit Windows, stay
  on TR4W 4.x from tr4w.net.

#### Multi-op network

- The Tailcat tunnel library (`libtailcat.dll`) is now part of the installer, so the Use Tailcat box
  in Preferences > Network can work. It is still experimental: the link through a tunnel has had
  little testing in a running TR4W. The licences of the code inside the library are installed
  beside it in `libtailcat-NOTICES.txt`.

### 5.0.39 (2026-11-12) - NY4I

#### Windows is now 64-bit

- TR4W for Windows is now a 64-bit program, with 64-bit radio, database and
  SSL libraries beside it. The installer is named `-x64`. This is the first
  64-bit release and it has not had a full bench pass yet: please report
  anything that behaves differently. The 32-bit program is no longer shipped.
- Installing over a 32-bit TR4W replaces it; your settings and logs are kept.
- HamLib radios: TR4W looks for HamLib beside the program first and skips a
  copy of the wrong bitness, instead of refusing to start HamLib.
- A number that is too large for its field (a serial number with eleven digits,
  say) is refused instead of being cut down and accepted. A value outside the
  range of a small field is refused instead of wrapping around.

#### Contests that exchange the year first licensed

- European HF Championship and KVP keep the year as its own field, no longer in
  the CQ-zone slot. The message says "No license year found", the log heading
  reads Year, and the totals count Years.
- There is a License year setting in Preferences and in the New Contest dialog.
  CQ zone is again only a zone. The year you send comes from it, and an
  edited ITU zone no longer changes the year in Cabrillo or ADIF.
- Edit QSO shows the year for these contests. Contests whose year has four
  digits, or that count years licensed, are supported by the same field.
- A log made in an older version moves its year the first time it is opened.
  TR4W 5.0.37 and earlier cannot open a log that this version has opened.
- The multi-op network protocol is now version 3: every station and the
  server must run the same release.

#### Multi-op network

- The link to the multi-op server can go through a Tailcat tunnel
  (Preferences > Network: an address and a Use Tailcat box).
- Preferences no longer cuts a saved setting value at 255 characters.

#### Preferences

- Contest settings are no longer one long page. Contest now has eight pages
  under it: QSO settings, Modes, Initial exchange, Multiplier data, Quick QSL,
  QTC, Contest rules and Cabrillo headings.
- A heading that has no settings of its own (External Software) now lists the
  pages under it as buttons, instead of a blank page.
- CALL HISTORY FILENAME and INITIAL EXCHANGE FILENAME have Browse buttons.

#### Call history

- ARRL Sweepstakes can prefill the check and section from a call history file
  (the N1MM format). Turn on USE CALL HISTORY FILE; a typed call the log does
  not know is filled in from the file. With the name left empty it looks for
  SSCW.txt (CW) or SSSSB.txt (phone).
- The Help menu can download the call history file for the current contest
  from supercheckhistory.com. It only downloads when you ask, never per QSO or
  on a timer. It tells you when the file is already current, and it keeps your
  existing file if the new one looks wrong.

#### DX cluster and band map

- A multiplier you have worked fewer than a set number of times now shows as an
  orange M on the spot, not red. The new setting BAND MAP WORKED MULT LIMIT
  (1 to 9, default 1) says how many workings clear it; at 1 nothing changes.
  Sweepstakes counts a section across all bands, CQ WW counts per band.
- MULTS ONLY keeps orange M spots on the band map.
- The "Mult needs for" strip takes the section from the cluster spot when
  nothing is remembered for a call.
- Pressing Enter once on a spotted call no longer replaces the cluster spot, so
  its M stays until the QSO is logged.
- The QSO needs strip and the totals headings show only the bands the contest
  uses (Florida QSO Party no longer lists 160 and 80).

#### Logging and export

- ADIF now writes the worked station's DXCC with every STATE, as ADIF 3.1.6
  requires. QSO party logs no longer fail an ADIF validator for it.
- ALL JA: the remembered exchange no longer carries a stray invisible
  character into the entry field.
- DXLab PathFinder: when it sends a call, the exchange field is cleared first.
- The category modes DIGI and RTTY were each spelled as the other; they are now
  spelled as what they are. A log or file that says RTTY or DIGI lands on the
  right one. The order in three drop-downs changes to CW, DIGI, RTTY.

#### External logging

- Cloudlog and Wavelog can be added as external loggers. New QSOs are sent;
  neither server can change or delete one, so editing or deleting a QSO that
  was already sent shows as a failed row and the remote log is left for you to
  correct.
- ACLog (N3FJP AC Log) can be added as an external logger, with a host and a
  port (default 127.0.0.1, port 1100; turn on "TCP API Enabled" in AC Log).
  New QSOs are sent; AC Log's interface cannot change or delete one, so editing
  or deleting a QSO that was already sent shows as a failed row. It sends the
  QSO straight to AC Log's log, so AC Log's own contest scoring does not see it.
  Not yet confirmed against a running AC Log.
- Log4OM needs no new logger: it takes TR4W's standard UDP contact broadcast
  (Preferences > UDP). New QSOs work; whether it follows an edit is untested.

#### Radio control

- Kenwood TS-890 over LAN: the transmit-frequency key (-) now splits correctly
  when VFO B is the one you are receiving on. Not yet confirmed on a radio.
- Icom radios over LAN: two threads could take the same packet number; fixed.

#### Data files

- The monthly TRMASTER build rejects junk operator names (for example a name
  that is just "2A" or a callsign in brackets) before they reach the file. The
  next monthly build drops the ones already there.

### 5.0.37 (2026-11-07) - NY4I

#### External logging

- Club Log is now an external logger, beside DXKeeper and World Radio League.
  You can keep several loggers, in the order you choose; each new QSO, edit and
  delete goes to every one that is switched on.
- Preferences > External Logger is now the editor: Add a logger, right-click to
  edit it, drag rows to reorder, and tick Enabled. A Connection column shows
  whether each logger is active.
- Switching a logger on or off, or reordering, takes effect when you press Save,
  with no restart. Changing a key, host or logbook still needs a restart, and
  the row says so.
- The logger editor shows only the rows its provider needs. World Radio League
  asks for a key and a logbook name. The separate World Radio League setup
  window is gone.
- When the certificate bundle needed for secure connections is missing, TR4W
  now says so instead of failing quietly.
- The score posted to online scoring no longer counts each multiplier more
  than once. A one-band CW log of eight grids was reported to the scorer as
  sixteen multipliers; it now sends one row for each band you worked, all
  modes together, and a single summary row, the same shape DXLog sends.
- Grid-square multipliers (RTC and the VHF contests) are now labelled as grid
  squares in the posted score, not as states.
- World Radio League setup: if a key is already saved, your logbooks load as
  soon as the form opens, so you no longer have to press Validate first. If a
  key is rejected, or you edit it, the logbook list is cleared.

#### Contests

- Sweepstakes: a number touching a precedence (A99, 99A) is always read as the
  serial. When an entry cannot be told apart, TR4W refuses it and says how to
  resolve it, and an entry with no check or no section says so.
- NAQP: the QTH and the name may be typed in either order.
- IARU HF: the same-zone point is scored against the contact's own ITU zone,
  never a stated MY ZONE. A remembered zone alone no longer makes a station an
  HQ (this also applies to WRTC).
- Black Sea Cup scores the same-zone point against your ITU zone. Every contest
  that counts ITU zones now sends the ITU zone on the air, in the CQ and S&P
  exchanges and the function-key messages.
- Minnesota QSO Party: the 2027 sponsor rules.
- The "Mult needs" header and strip name the multiplier (the section, the
  county, the call's letter), not the remembered exchange, and a prior contact's
  zone now wins over the zone computed from the call.
- DX cluster spots take their section or state from the spot's comment, and a
  beacon gets no hint.
- New Contest: a QSO party asks "I am in" an area, then a county list. The 7QP
  refuses its own states outside the area.
- WSJT-X: FST4 and FST4W are recognised modes.

#### Radio

- FREQUENCY POLL RATE is now set for each radio, in the radio editor's Advanced
  tab, instead of once for the station.
- Elecraft K4 panadapter: the picture follows the radio's own scale, colour
  range and waterfall height, is cropped to the radio's span, and is held when
  the link reconnects. TR4W never writes the scale to the radio.

#### Credentials

- On macOS and Linux, saved passwords and API keys (World Radio League, radio
  and cluster passwords) are now kept in the system keychain, as they already
  are in Windows Credential Manager, and not in the settings file. On Linux
  this uses the desktop's secret service (GNOME Keyring or KWallet). If none is
  available, or it is locked, TR4W says so in the log rather than storing a
  password in a weaker place.
- If the keychain is locked when TR4W starts (for example, a Linux login
  without the keyring unlocked), a saved key is no longer lost. Before, saving
  settings in that session could delete it. The entry is left alone, and the
  log says it could not be read.

#### Logging

- The periodic backup now counts QSOs logged since the last backup, so a
  Backup Frequency of 5 backs up after every 5 QSOs logged. Before, it
  followed the running QSO total, so deleting a QSO or rescoring the log could
  trigger a backup early. The Backup Log menu item also restarts the count.
- Search Log: with an empty box it lists what the log holds, and the Callsign
  box no longer opens holding the word SEARCH.
- File > Open Log... now shows the same New Contest window as startup, instead
  of a plain file picker. Choosing another contest restarts TR4W into it.
- Edit QSO: the Band and Mode lists no longer double each time the window is
  reopened.

#### Usability

- Grids across TR4W now fill their frame. Drag a column header to resize it;
  the width is remembered for you.
- Preferences: the "More settings" page is gone and every setting now sits on
  the page for its task. Each setting's help text is its tooltip, tab order
  follows reading order, and the restart labels now match what really needs a
  restart (some settings that never took effect have been fixed).
- Edit QSO and the external logger editor are laid out from the measured size
  of their text, so a larger font no longer lets drop-downs cover captions
  (macOS and Linux).
- Coming back to TR4W puts the main window above its tool windows, and the
  startup flashing is reduced.
- The Alt+letter menu mnemonics were removed; they clashed with function keys
  and with other languages.
- DVK volume and recording controls open the operating system's sound settings.
- The window for opening an existing contest or starting a new one now fills
  its left pane, so the Year, Call and Last columns are no longer clipped.
- The main window's status line (radio, cluster and network messages) now uses
  the window's font, sized so the longest connection message fits its panel. It
  was clipped on Linux. On Windows the text is a little smaller, in Arial
  instead of Segoe UI.
- CW Speed Sync and SO2R Enabled are now remembered when you restart. They were
  lost at every start, so the tick box looked saved and the radio went back to
  not syncing its CW speed. An existing configuration keeps the sync its radios
  already had. Saving the radio settings applies a changed CW Speed Sync to the
  running radio at once.
- "Synchronize time on all computers" was removed.

#### Reliability

- The CW thread, the WinKeyer reader and DVK playback no longer touch the
  windows directly, which removes a source of rare freezes.
- Fixed a rare crash on the Icom network radio (shared transmit history).

#### Translations

- Spanish and Portuguese (Brazil) updates from the community reviewers, 115
  duplicate catalogue entries removed, and lost line breaks restored in eleven
  translations. Preferences tooltips now exist in 11 more languages.

---

## 5.0.x — October 2026

### 5.0.36 (2026-10-31) - NY4I

#### External logging

- New external logger: World Radio League. Each new QSO is sent as you log it,
  and edits and deletes follow. Delivery survives a restart or a network outage.
  Pick it in Preferences > External Logger, then restart TR4W.
- Edit QSO shows which external logger a QSO went to and when it was last sent.

#### Reliability

- A locked contest log can no longer crash startup or stop logging. If another
  program holds the log, TR4W offers Retry, Open read-only, or Quit.
- Tools > Run Verification Checks now reports whether the log is locked.

### 5.0.35 (2026-10-27) - NY4I

- No operator-visible change. 5.0.34's macOS build did not compile; 5.0.35 is
  the same program, built on all three platforms.

### 5.0.34 (2026-10-27) - NY4I

#### Contests

- **Five new QSO parties: North Dakota, Oklahoma, New Mexico, Ontario and Quebec.**
  Each follows its sponsor's 2026 rules. That includes New Mexico's power
  multiplier and W1AW/5 bonus, Ontario's 10-point club stations, and Quebec's
  regions with a single "DX" multiplier. Mobile and rover bonuses are not scored
  yet; mobiles score as fixed stations.
- **Missouri, California, British Columbia, Florida and Wisconsin follow their 2026
  sponsor rules.** In Missouri, Missouri itself is no longer a multiplier.
- QSO parties: rovers are duped correctly, DX multiplier caps are applied, and in
  several parties the host state is no longer counted as a multiplier.
- Contests that log the QTH exactly as typed write it to Cabrillo that way again.
- The 3830 score report shows the summary columns each contest asks for, and the
  operator list comes from the log, sorted.

#### Radio Control

- **TR4W warns when you key up and the radio will not transmit**, for example when
  an Elecraft K4 is in TX test mode.
- Exiting TR4W now shuts each radio down cleanly, the way Reset Radio Ports does.
- Network Icom radios set the scope span every time the link comes up.
- Fixed a hang when tuning from the band map to a network radio, and a crash when
  a network radio failed to reconnect.

#### Logging and Backup

- **Backups go to a local backup folder for each log** and are copied to your
  BACKUP DESTINATION in the background. The status line names the destination
  and says when the copy arrived. Clear Log's safety copy goes to the same folder.
- The log backup no longer interrupts the log window.
- The Open dialog shows each log's last QSO and QSO count, newest first.
- Exports are named after the log: `<log>.adi`, `<log>.log` and `<log>.csv` are
  written beside the log.

#### Usability

- **Super Check Partial upload works.** The server accepts the file, and if it ever
  refuses one, TR4W shows the server's reason.
- Logging a QSO no longer pauses the program while UDP, an external logger or the
  multi-op server receives it.
- Fixed a crash at start-up on Windows 7.
- UDP contact records carry the QSO's own frequency.
- In the "needs" windows, a band that is not needed shows an empty cell instead of
  disappearing.

### 5.0.33 (2026-10-24) - NY4I

#### Logging

- **Clear Log saves a copy of your log first.** Before anything is cleared, the
  log is backed up beside itself as your log's name followed by "before clear" and the UTC date and time,
  which opens like any other contest log. If the backup cannot be made, nothing is
  cleared and TR4W tells you why.
- **Clear Log no longer touches the old .TRW file**, and it records in the debug log
  how long each step took.
- **The automatic log backup works again.** It had been failing with "cannot VACUUM
  from within a transaction" during ordinary operation.

#### Contests

- **No more false "domestic country list is EMPTY" error** in contests that have no
  domestic countries, such as CQ WW. It appeared most often after clearing the log
  with spots in the band map.

### 5.0.32 (2026-10-23) - NY4I

- No operator-visible change. 5.0.31's Linux build never finished, because of a
  test that waited on a dialog; 5.0.32 is the same program, built on all three
  platforms.

### 5.0.31 (2026-10-23) - NY4I

The largest release of the 5.x line. Every contest is now a self-contained
definition of its own rules -- bands, modes, points, multipliers, exchange,
dupes, Cabrillo and ADIF -- instead of entries scattered across shared tables.
Most of the work is invisible on the air, and it was checked against a frozen
record of every contest's behaviour. Where scoring did change, it was to follow
the sponsor's current rules. (Version numbers 5.0.27 to 5.0.30 were internal
test builds and were never released.)

#### New contests

- **Georgia QSO Party, Delaware QSO Party, Nebraska QSO Party, the URC DX RTTY
  Contest and IN7QPNE** (the combined Indiana, 7th Area, New England and
  Delaware parties, for stations outside those areas).
- **The Idaho QSO Party is a contest of its own**, with its QRP rule and the
  dormant-county bonus. The bonus county list follows the year of the log, not
  today's date.
- **POTA, UA4W Championship and RSGB 1.8 MHz** are full contests in the new model.

#### Contest rules brought up to date

- **New England QSO Party**: digital QSOs score 2 points, the 14 Canadian
  provinces count, DC counts as Maryland, a digital QSO is a dupe of a CW one, and
  rovers are handled. New England is now listed as NEWEQP. Logs that say NEQP
  still open as New England.
- **Salmon Run** (CW 3, phone 2, county lines up to 2 counties), **New York**
  (county lines up to 2 counties), **North Carolina, Salmon Run and Idaho bonuses**,
  and **Missouri's peak-hour bonus**.
- **Russian DX (2027 rules), the Popov Youth Cup (phone only) and the RTC**
  (each station workable once per band per mode; serial number 0 is refused).
- **CQ WW CW fills in the zone** as its initial exchange, as SSB and RTTY already did.
- **The minimum off time comes from the contest**: 60 minutes for CQ WW, 30 by default.
- **Night-time doubling** (Croatian, UK/EI) uses the time the QSO was made, so a
  rescore at night no longer doubles daytime QSOs.
- **VHF contests and the Stew Perry require the grid.** "599 FN3" is no longer
  logged as a QSO without a grid.
- **A QSO on a band or mode the contest does not use is logged, scores nothing
  and earns no multiplier.** It is marked as an X-QSO automatically.
- **The exchange refusal says why.** "Improper domestic QTH" and Field Day's
  "Invalid ARRL Section" now give a short reason on screen, with the full
  explanation in the debug log. Stations a contest does not allow are refused at
  entry.
- **Field Day has no multipliers**, and a DX station's "DX" is never written as an
  ARRL section.
- **Cabrillo and ADIF contest names follow ADIF 3.1.7 and the sponsors** (for
  example AADX-CW / AADX-SSB, ICWC-MST, EU-HF, NRAU-CW / NRAU-SSB). Logs using the
  old names still import.
- **Retired from the New Contest list**: FISTS, QCWA Golden, WWL, XMAS and Locust.
  An existing log for one of them still opens, rescores and exports.
- **Sponsor data refreshed**: LABRE (Brazil) and EU DX multiplier lists, New
  England counties, and the Cabrillo names of 19 contests.

#### Starting a contest

- **The New Contest window has a search box** over a plain list of full contest
  names. Contests that no longer run are hidden.
- **The "Last Contest" button names the contest and its year**, and the list of
  existing logs is a grid you can open with Enter.
- **The window title shows the TR4W version again.**
- **A new contest is just its log file.** No .cfg file is written; a .cfg is only
  read when importing an old contest.

#### Logging and the log file

- **Each QSO remembers your own station as it was when you logged it** (your
  call, grid, park, zones and so on). Rescores, edits, exports and HamScore use
  that record instead of today's settings, so a rover log or a grid corrected
  mid-contest scores and exports correctly.
- **Edited function-key memories survive a restart.**
- **ADIF import is all-or-nothing**: a failed import leaves the log as it was,
  and the error names the record's band and mode. Tag order no longer matters,
  and a POTA park given only in SIG_INFO imports as a park.
- **TR4W re-imports its own ADIF export.**
- **A log being converted from an old .TRW is never left half-written** if TR4W
  stops partway.
- **Rescoring and loading a large log are much faster.**
- **The category fields (assisted, band, mode, operator) have one home in the
  log**, so an edit in the summary window is no longer lost.

#### ADIF and Cabrillo export

- **ADIF export is valid ADIF 3.1.6.** Modes such as DATA and CW-R are written as
  standard modes, and every export is now checked by an independent ADIF validator.
- **Each contest exports only its own exchange fields**, instead of every field
  that happened to be filled in.
- **Five contests no longer export "Error generating my exchange"** as every QSO's
  sent exchange (the Cup RF contests, CQ WW RTTY and others).
- **POTA export**: the worked station's DXCC comes from its callsign, and your own
  MY_DXCC and MY_STATE come from your park.

#### Integration with other programs

- **N1MM-format UDP broadcasts include your call again** (it had been missing
  since September), and the score message now sends the "all modes" rows and
  correct per-mode totals.
- **UDP broadcasts, N1MM RadioInfo and the DXKeeper link send standard mode names.**
- **WSJT-X decodes are evaluated safely**, which removes a possible crash or wrong
  colouring while QSOs are being logged.

#### Multi-Op / Networking

- **A QSO from a station on a different contest is refused and reported**,
  instead of being scored under the wrong rules.
- **A contest added in this release cannot be used on the multi-op network yet**,
  and TR4W says so.

#### Radio Control and CW

- **Replacing a radio profile clears the old radio's status.** An empty slot no
  longer shows the old radio's "Not connected" for the rest of the session.
- **The TCI server names the TCI radio already using its port**, instead of only
  reporting that it could not bind.
- **CPU (DTR/RTS) keying**: Esc and Backspace no longer replay stale CW.

#### Fixes

- **Super Check Partial**: whether a call containing "JA" was found no longer
  depended on the call looked up before it.
- **WAG and DARC 10 m**: a DOK with no letter no longer shows a random
  need-multiplier hint.
- **A /suffix call is treated as a county rover only in a QSO party.** In other
  contests, calls such as NY4I/7 are ordinary calls.
- **An FM QSO's call is no longer corrupted by a rescore.**
- **The installer ships every domestic multiplier file**, including one New York
  needed that was missing.

#### Translations

- Translations now reach the program on every build, and the catalogues have
  been filled out. New strings arrive as machine-seeded drafts for translators to
  review.

---

## 5.0.x — September 2026

### 5.0.26 (2026-09-28) - NY4I

#### macOS

- **TR4W has a proper icon in Finder and Applications**, matching the one in the Dock.
- **The macOS download notes describe all three downloads** and which one
  includes the multi-op server.

#### Usability

- **The status bar names what each panel is about** -- "DX Cluster" or "Network"
  -- instead of a generic "Connected to host".

### 5.0.25 (2026-09-28) - NY4I

- **The macOS release builds again.** 5.0.24's macOS files were built and then
  discarded because of a missing signing setting.

### 5.0.24 (2026-09-28) - NY4I

#### macOS

- **A signed macOS installer package (.pkg)** is offered beside the .dmg.
- **A macOS crash report names the exact build it came from**, so it can be
  matched to the right debug symbols.

#### Crash reporting

- **Crash reports are actually written to the log.** The crash reporter's own
  lines had never reached the log because of a log-level default. TR4W, its
  server and the unit tests now all install it.

#### Diagnostics

- **The debug log is far quieter.** At DEBUG level TR4W wrote two lines for every
  network packet sent to a radio. With two radios connected that ran to hundreds of
  lines a second and filled 642 MB overnight -- in which the thing being diagnosed
  did not appear at all. Per-packet detail is TRACE now; DEBUG keeps the events that
  explain a fault. If you are asked to run at DEBUG and send a log, it is a
  reasonable size again.

- **A networked Icom's session renewal is visible at DEBUG.** It was logged only at
  TRACE, so the one line proving the radio link is being kept alive could not be seen
  at the level an operator is normally asked to use.

- **If TR4W crashes on your Mac, the report can now be decoded.** Debug symbols for
  the macOS build are published with each release, so a crash report you send is
  resolvable to a source file and line instead of a list of hex addresses. The
  application download itself is unchanged -- the symbols are a separate file that
  only we need.

- **Windows debug symbols can be downloaded on their own** from the release page, so
  a crash report can be decoded without installing that build.

#### Verified since 5.0.23

- **The overnight soak that 5.0.23's notes listed as owed is done, and it passed.** An
  IC-7760 and an IC-9700 ran connected over LAN for 7 hours 52 minutes with two
  logins in total -- one each, in the first three seconds -- and no CI-V dropouts.
  Before 5.0.20 that link failed roughly every 90 seconds.

### 5.0.23 (2026-09-26) - NY4I

#### Radio Control -- Icom over LAN

- **A networked Icom no longer drops CI-V roughly every ninety seconds.** None of
  the transport's six timers had ever fired, so TR4W never renewed its session
  token and never sent a keepalive of its own -- the radio expired the session on
  its own schedule and stopped answering. An IC-7760 on the bench dropped thirteen
  times in ten minutes, every outage 12.3 seconds, on a repeating cycle.
- **A session TR4W is finished with is always handed back to the radio.** A
  rejected password used to leak the connection without telling the radio, which
  then kept the abandoned session alive and refused the next login until its own
  timeout ran out -- the "wait a minute and it works" behaviour.
- **A teardown started by the radio can no longer wedge TR4W.** A disconnect
  packet from the radio, a refused stream request or a rejected password could
  hang shutdown or the next reconnect.
- **A corrected password takes effect without restarting TR4W.** Saving a radio
  that is on the air now re-applies it. Previously the radio library held the new
  value while the running radio kept the one it started with, and the log reported
  success either way; restarting TR4W was the only cure.
- **A rejected login is retried**, once a minute, instead of condemning that radio
  for the rest of the session.
- **A radio that connects after a rejected password stops showing the error.**
  "Auth failed - check credentials" stayed on the main window and on the Radio 1
  panel while the radio was working, so a connected radio looked broken. The cause
  in one sentence: TR4W counted a radio as connected as soon as the network link
  came up, which is before the radio has accepted the password.
- **The sixty-second wait after a rejected login is now actually waited.** It was
  announced and then not applied -- TR4W re-attempted about eight times in nine
  seconds against a radio that holds a session for about ninety.

#### Radio Control -- bands

- **23 cm and 1.25 m contacts are logged on the band you were on.** TR4W's
  internal band list stopped at 70 cm, so an IC-9700 tuned to 1296 MHz kept
  reading 432 -- and the QSO was logged, duped and scored as 432. 222 MHz and
  902 MHz were wrong the same way, with nothing on screen to suggest it. 1.25 m,
  33 cm and 23 cm are now bands TR4W knows.
- **Band up and band down follow the radio's own band plan.** An Icom is asked
  which transmit bands it actually has, so an IC-9700 can be stepped onto 23 cm
  and a radio without 4 m is not stepped onto it. A radio that cannot be asked
  steps exactly as it did before.

#### Menus and the keyboard

- **Menu shortcuts are drawn in a right-aligned column**, as in any other Windows
  application, instead of sitting one tab stop after each item's own label.
- **Ctrl+C, Ctrl+V and Ctrl+A copy, paste and select all in the window that has
  focus** -- the DX cluster window and the dialogs -- rather than firing the menu
  command of the same name.
- **Alt+- (toggle autosend) works.** It had been on the menu for years bound to
  nothing at all.
- **PgUp, PgDn, Pause and Ins work from any tool window**, not only from the call
  and exchange fields. The band map, the log and the cluster console still page
  with PgUp and PgDn, which is the point of the exception.
- **Ten menu items stop showing their shortcut twice** -- Increment Time +1
  through +10.

#### A status strip along the bottom of the main window

- **New: a status strip with its own panel for Radio 1, Radio 2, the DX cluster and
  the multi-op network.** It is empty when all is well. A CONDITION now stays there
  until it ends, instead of vanishing after thirty seconds or being overwritten by
  an unrelated message -- which is what used to happen, because one line carried
  conditions and passing notices alike, and any subsystem could overwrite any other.
- **Cluster connect and disconnect, and the multi-op network state, are visible
  without opening either window.** The cluster ones never reached the main window at
  all before: they went only to the telnet console, invisible with that window shut.
- **The message line still carries passing notices and still clears itself**, and
  four that could previously never be cleared now behave like the rest: the auto-QSL
  interval, the imported-QSO count, the auto-CQ repeat line and the CW clear.
- **The grey "flash" on the message line is gone.** It never worked -- it left the
  line greyed out rather than flashing it.
- **The main window is 23 pixels taller** to make room for the strip. Nothing else
  moved, and a window height saved by an earlier version is adjusted up to fit.
- **The panels fit the window at any font size.** They overran the border slightly
  on Radio 2, for a reason that is not what it looked like: the main window's width
  is PINNED, so the panels were never failing to grow -- their designed widths summed
  to the design-time width while the running width is a font measurement, so they
  either fell short of the right edge or ran past it. The real width is now shared
  out between them.
- **A radio window opened AFTER a failure shows that radio's condition** instead of
  being blank. Radio 1's panel read AUTH FAILED because it was open when the failure
  happened; Radio 2's, opened afterwards, showed nothing. A window now reads the
  current state when it opens.
- **The strip says less, and says it in the space available.** "IC7760: Auth failed"
  is the condition; "check credentials" is the instruction, and it arrives once on
  the message line with the beep. The cluster and network panels say "Connected to
  host" and "Connected to server" rather than embedding an address -- the window that
  owns it has the detail, so nothing on the strip is ever truncated to fit.
- **Known and deliberately left:** the split-frequency warning is at the width limit
  and its trailing "!!!" may clip. It is a translated phrase, and shortening it means
  adding a new one -- NY4I's call, and not a change to make inside a finished release.

#### Diagnostics

- **tr4w.log is one file and is never rolled.** It had a 10 MB limit with a single
  backup, which at TRACE level is about eleven minutes -- so the evidence of a
  problem was routinely overwritten before anyone looked at it. It appends now.
  Keep an eye on its size if you run at TRACE: roughly 100 MB an hour.

#### Upgrading from 4.x

- **The first-run conversion reads the folder your old configuration is actually
  in.** If TR4W had been started with a custom settings location, the converter
  looked beside the new file instead, and reported "there is no old configuration
  to convert" about a station that had one.

#### How much of this has been on a radio

- **The Icom LAN work was done on real radios over the network** -- an IC-9700 and
  an IC-7760. Every defect above was found and diagnosed there, not by reading
  code: the ninety-second dropout came out of a ten-minute soak on the IC-7760
  with a packet capture running (60,719 packets), and the band and credential
  defects were both found on the IC-9700 over LAN. The band enumeration was
  re-run against the IC-9700 after the fix and still reports all three of its
  bands.
- **The teardown and reconnection work was bench-run on the IC-7760**, in the
  scenario it was written for: a bad password, corrected, then Reset Radio Ports.
  The log shows the teardown taken by its new single owner -- "authentication
  rejected by the radio" -- and the radio fully connected with its CI-V stream open
  eighty-one seconds later. The status strip was verified in the same session.
- **One thing is still owed on that hardware:** a fresh soak of the new timer
  thread on the IC-7760. Five keepalive and watchdog handlers inside it are running
  for the first time -- they had never once executed before -- so the thing to watch
  is a "CI-V data timeout" appearing during normal operation.
- **The menu, keyboard and status-strip changes are verified on Windows only.**
  They have not been built or run on Linux (gtk2), and nobody has run them on macOS.

### 5.0.22 (2026-09-24) - NY4I

#### Stability

- **Preferences opens again.** In 5.0.20 and 5.0.21 it failed to open at all,
  reporting an error about reading a button property. The check that was supposed
  to catch that now loads each window the way the program does.

### 5.0.21 (2026-09-24) - NY4I

#### Data files

- **A country file or TRMASTER.DTA you download no longer overwrites the copy TR4W
  shipped.** Downloads go to TR4W's own writable data folder and are preferred
  from then on. The old behaviour could not work at all on macOS, where the
  shipped copy is inside a signed application bundle, or on Linux, where it is
  inside a read-only AppImage.
- **After downloading a country file, the file TR4W reloads is the one it just
  downloaded.** On macOS it reported success having reloaded the old copy.
- **The country file shipped with TR4W is the current one.**

#### DX cluster

- **The console no longer grows without limit.** A contest-length session left six
  figures of lines in the window, which is what made resizing it crawl, and
  beachball on a Mac. TELNET CONSOLE LINES sets the cap -- default 10,000, range
  1,000 to 100,000. Freezing the window still freezes it: nothing is trimmed out
  from under a view you deliberately pinned.
- **Cluster traffic is no longer written to a file every session.** The last 200
  lines are kept in memory and written out only when something has gone wrong. For
  a complete capture, the "log all telnet traffic" setting still does exactly that.

#### macOS

- **The disk image opens with an Applications folder beside TR4W**, so installing
  is a drag from one to the other.

#### Removed

- **The /EXPORTTRW and /EXPORTDB command-line switches are gone.** TR4W reads its
  log from the contest database and there is no longer a second option. Opening a
  4.x binary log still imports it.

### 5.0.20 (2026-09-21) - NY4I

#### macOS

- **The menu bar is there when TR4W starts**, instead of appearing only after you
  move the mouse over it. The menus were always loaded; the bar simply was not
  being redrawn.

#### Usability

- **Buttons size themselves to their labels.** "Save and close" in Preferences was
  cut to "Save and clo" on a Mac, where the system font is wider than on Windows.
  Any translated label -- German's is nearly twice the width -- would have been
  worse. Buttons now fit whatever text they are given, in any language.

### 5.0.19 (2026-09-21) - NY4I

#### Radio Control

- **A serial port that will not open now says why.** If the port exists but your
  account cannot use it, TR4W names the group that owns it and gives you the exact
  command to fix it, including the log-out step that people miss.
- **A serial port that fails to open is now noticed at all on Linux and macOS.**
  It was not: the radio came up looking connected and then never answered.

### 5.0.18 (2026-09-21) - NY4I

#### macOS

- **The Latest config file button shows the file name again.** macOS was silently
  discarding the rest of the label.

#### Languages

- **Translations that have not yet been reviewed now appear**, so they can be seen
  and corrected. Ten languages previously showed two or three translated phrases
  and were English in all but name; they now carry around 1,200 each. This is
  deliberately a testing state -- the text has not been checked by a speaker.

### 5.0.17 (2026-09-21) - NY4I

#### Stability

- **Resizing the DX cluster window on a Mac no longer crashes TR4W.**
- **A crash report now records where the program was loaded in memory**, which is
  what makes a macOS crash report readable afterwards. Without it, the addresses
  in a report cannot be matched to anything.

### 5.0.16 (2026-09-21) - NY4I

#### macOS

- **Downloads work without installing anything else.** CTY.DAT, TRMASTER, POTA
  parks and the version check all failed on a Mac unless you happened to have
  Homebrew's OpenSSL. TR4W now carries its own copy.
- **Browse in the open-contest window opens where your contests are** (`~/tr4w`),
  not inside the application itself, where the list was always empty.

#### Usability

- **"Open log directory" works on Linux and macOS.** It silently did nothing.
- **The DX cluster window can no longer be dragged narrower than its own buttons.**
- **The "no DX clusters are defined" prompt goes away when you define one**, rather
  than staying up until the window is closed and reopened.

#### Stability

- **Quitting with a radio switched off no longer shows "Socket Error # 107"** on
  Linux and macOS.
- **The log file is far quieter.** One routine was writing 85% of it -- around 210
  lines a minute, all saying nothing had changed.

### 5.0.15 (2026-09-20) - NY4I

#### Downloads

- **A release now carries every platform's download.** The macOS files were
  occasionally missing from a release even though they had been built
  successfully.

### 5.0.14 (2026-09-20) - NY4I

#### Contests

- **ARRL DX no longer asks a US station for a state.** If you opened an existing
  ARRL DX log, TR4W decided which exchange to expect before it had read your
  callsign, so a DX station's power was rejected as a bad domestic QTH.

### 5.0.13 (2026-09-20) - NY4I

Build-environment only; nothing an operator sees changed. See `CHANGES.md`.

### 5.0.12 (2026-09-20) - NY4I

#### macOS

- **The Mac application is signed and notarized.** It opens with no Gatekeeper
  warning, and there is no longer any need to strip the quarantine flag by hand.

#### Linux

- **Linux ships an AppImage** -- one file, no installation. Verified on Linux Mint
  22.3 on a machine that did not build it, including a contact with an Elecraft K4
  over Ethernet.

#### Setup -- Windows, upgrading from TR4W 4.x

- **If you are coming from TR4W 4.x, your old settings have to be carried across
  once, and setup tells you how.** TR4W 5 keeps its settings in a new file and no
  longer reads the old `settings\tr4w.ini`, so a 4.x configuration sits there
  unused — untouched, nothing lost — until it is converted. The installer spots
  that file and shows you the one command to run — `tr4wconvert`, now installed
  with TR4W instead of having to be found elsewhere. Run it before starting TR4W
  for the first time and it builds your new settings file from the old one; it
  lists what it would change and then asks whether to apply it, and the answer
  defaults to No, so nothing is written unless you type Yes. A first-time
  installation has nothing to convert and is shown nothing.

### 5.0.11 (2026-09-19) - NY4I

#### Configuration

- **Every station setting has one home.** Settings that were written in two places
  could disagree with each other.
- **Windows installations follow the display language** you have set for Windows.
- **Verifying a backup no longer alters it.**

### 5.0.10 (2026-09-19) - NY4I

#### Languages

- **A Language setting in Preferences**, so the interface language can be chosen
  directly instead of being inferred.
- **macOS follows the language you have chosen** in System Settings.
- **A run in any language other than English no longer crashes on exit.**

### 5.0.9 (2026-09-19) - NY4I

#### Configuration

- **A fresh installation starts with correct settings.** The debug log level had
  two homes and could disagree; COMPUTER ID was not stored or cleared properly.

#### Removed

- **The built-in MP3 recorder is gone.** It had not worked and nothing used it.

### 5.0.8 (2026-09-19) - NY4I

#### Usability

- **The New Contest window keeps the callsign you typed** when you change contest.

#### Stability

- Four memory leaks and buffer overruns fixed.

### 5.0.7 (2026-09-18) — NY4I

#### Configuration

- **A configuration file run with ctrl-V (or the EXECUTE command) now actually
  does something.** Every line of it was being ignored — silently, so the file
  appeared to load and changed nothing.

#### Your log

- **TR4W now checks the contest log can be written to when it opens it**, and
  says so plainly if it cannot, instead of finding out on your first contact.
  A log that is read-only, or sitting in a folder that cannot be written, is
  reported before the contest starts rather than in the middle of it.
- **A headless rescore reports failure instead of claiming success.** If the
  log could not be written during the rescore, TR4W now says so.
- **A batch export or import that meets a damaged log no longer hangs** waiting
  for somebody to dismiss a dialog that nobody can see.

#### Radio Control

- **CW speed sync over TCI is back on.** TR4W now works out for itself whether
  the server on the other end actually accepts a keyer-speed change: it sends
  the speed once, checks whether the radio came back with *your* number, and if
  it did not, stops sending and says so once in the log. Nothing is hard-coded
  about any particular server.

#### Stability

- **Fourteen places where TR4W acted on whatever happened to be in memory** are
  fixed. Three of them could shut the program down outright while loading
  Super Check Partial data; others could mis-count multipliers, corrupt the
  alarm schedule, or put junk into a multi-operator message.
- **A piece of dead code that ran on every keystroke you typed into the call
  window is gone.** It produced nothing, and it contained a loop that could
  spin for seconds on end.

#### For anyone building TR4W

- A tool that reports what TR4W sees on your serial ports. Verified on Linux
  against a real FTDI adapter: it finds the adapter among 32 phantom ports and
  names it properly. Linux ports still cannot be *selected* yet — that needs a
  change to how TR4W stores a port, which is a separate piece of work.

### 5.0.6 (2026-09-17) — NY4I

#### Radio Control

- **CW over TCI now works against standards-compliant servers.** TR4W was leaving
  out the receiver number every TCI server expects, so on some setups pressing a
  CW memory key sent nothing at all — no keying, no error, no clue why. Verified
  on the air against a real K4.
- **Prosigns sent over TCI are correct.** Previously AR, SK, BT and the rest went
  out as stray characters: SK silently changed your sending speed for the rest of
  the message, and SN keyed as **VE** — a different prosign, plausible enough to
  miss. Punctuation in a CW memory (a comma in "TNX, 73") no longer truncates the
  message either.

#### Contest Files and Setup

- **39 of the 126 domestic multiplier files were loading incompletely.** An
  `INCLUDE FILE` line lost its path separator, so the included file was silently
  skipped — affecting section and county lists for many QSO parties. A missing
  include is now reported rather than ignored.
- **CTY.DAT loading is more robust**, including on reload: malformed or unusually
  long entries can no longer corrupt the country table.
- **Long lines in a configuration file no longer misbehave.** A line over 255
  characters could previously corrupt memory instead of being reported.

#### POTA

- **Park references are validated correctly.** Malformed references such as
  `U-1234` or `US-123` were being accepted as valid on some platforms.

#### Logging and Reliability

- **A log file TR4W cannot open no longer stops the program.** It explains the
  problem and keeps running, instead of exiting during a contest.
- **Notes attached to a QSO now survive.** A note's text was not being stored in
  the log.
- **Voice keyer messages no longer pick up stale text.** Re-recording a shorter
  message into a slot could leave the tail of the previous, longer one.
- **Score posting saves the server's reply**, so a rejected upload can be
  diagnosed.
- **Several dialogs were showing only a single character** instead of their full
  text — five configuration dialogs and eight download status messages.

#### Keyboard

- **Ctrl+C, Ctrl+V, Ctrl+X and Ctrl+A can be left to the field you are typing in**
  when you are outside the main window, rather than being taken as program
  shortcuts. Off by default, under Operating settings, so existing muscle memory
  is unaffected.

#### Linux and macOS

- **Linux and macOS builds are now produced automatically** for every release,
  alongside Windows. macOS ships as a disk image (`.dmg`) and a tarball; Linux as
  a tarball.
- **These are builds, not supported releases.** Nobody has run the program
  through a contest on either platform, and the macOS application is **not yet
  signed or notarized** — macOS reports it as "damaged" until the quarantine flag
  is cleared, which the release page explains.

### The 5.0 rebuild — what's new for operators

TR4W 5.0 is a rebuild of the program on a modern toolchain. Most of that work is
invisible by design — the contest engine, scoring and log formats are unchanged,
and your logs carry across. What follows is what you will actually notice.

#### Languages

- **TR4W now speaks 22 languages, up from 11.** New here: Danish, Dutch,
  Finnish, French, Greek, Italian, Japanese, Korean, Portuguese, Brazilian
  Portuguese and Swedish — joining Chinese, Czech, English, German, Mongolian,
  Polish, Romanian, Russian, Serbian, Spanish and Ukrainian.
- **One download, every language.** Earlier versions shipped a separate build
  per language and you had to pick the right one. There is now a single TR4W
  that follows your Windows language automatically. To force one, start it with
  `--lang es` (or `--lang` on its own to list the codes).
- The help file is translated for Czech, Dutch, French, German, Italian, Polish,
  Romanian, Russian, Spanish and Ukrainian.
- Machine-assisted translations are marked "needs review" and are **not shown**
  until a native speaker has checked them, so you will not meet invented wording
  in the middle of a contest.

#### Spectrum display

- **A new spectrum and waterfall window** showing the band around your operating
  frequency, so you can see where the activity is rather than tune across it.
- Works with the **Elecraft K4** and **ten Icom radios**: IC-705, IC-7300 MK2,
  IC-7600, IC-7610, IC-7700, IC-7760, IC-7850, IC-7851, IC-905 and IC-9700.
- **The IC-7110 is included provisionally.** The radio is not released yet and
  no CAT manual is available, so TR4W drives it exactly as an IC-705 — the same
  commands, the same spectrum settings, the same HamLib model. It should work if
  the radio follows the IC-705's behaviour, and it will be revised once the
  manual exists. Reports from anyone who gets one early are welcome.

#### DX cluster

- **The cluster window can be resized**, and the spot text scales with it.
  Widen it and the type grows; narrow it and it shrinks, so a full spot line
  always fits without a horizontal scrollbar. The size is clamped at both ends
  so it stays readable.
- Reconnection is automatic if the node drops you, and the window remembers its
  position between sessions.

#### Settings

- **A new Preferences window** replaces the old configuration-command dialog.
  Settings are grouped into pages with proper controls — drop-downs, checkboxes,
  colour pickers — instead of typing a command name and a value.
- **Settings are searchable.** Type in the search box and TR4W finds the setting
  by its name *or* by the old configuration-command spelling, then jumps to the
  page and highlights the row. If you have years of muscle memory for
  `BAND MAP DECAY TIME`, that still finds it.

#### Your equipment, defined once

- **Build a library of your gear instead of reconfiguring for each setup.**
  Define every radio you own — port, speed, CAT options, CW-by-CAT — and each
  keeps its own settings. The same applies to WinKeyers, DX cluster connections
  and rotators.
- **Profiles then say which of them is live.** A profile names the radio in each
  slot and how CW reaches it. Switching from a single-radio setup to SO2R, or
  from the station rig to a portable one, is one selection rather than a round
  of re-typing ports.
- Because each radio remembers its own keying settings, moving a rig between
  stations no longer means setting up CW again.

> **A note on radio support.** TR4W drives over 100 radio models, but only one
> rig per protocol family has been verified on real hardware. If yours behaves
> oddly, please report it — the driver is likely correct in shape and wrong in
> one detail, which is quick to fix with a log.

---

## The Delphi 7 (4.x) history starts here

**Everything below this point is the Delphi 7 (4.x) history, inherited when this
repository was branched.** It is kept because it is the accurate record of that
line, and it is not maintained here.

The 5.x rewrite -- the FreePascal/LCL port -- is **1,112 commits**, and it is
summarised above as ONE operator-facing section rather than backfilled commit by
commit. Reconstructing 1,112 entries would produce something nobody would read
and nobody could verify; what an operator needs is what changed for them, which
is short.

The technical detail is not lost, it is just not here:

- `CLAUDE.md` -- the architecture and what changed, kept current
- `docs/` -- one document per subsystem, with the reasoning
- the git history itself, whose commit messages carry the detail

**The 5.x line is ABOVE**, from the baseline marker at the top of this file
forward -- one entry for operators here, one for developers in `CHANGES.md`,
both in the same commit.

---

## 4.149.x — July 2026

> 📋 **See [docs/WHATS_NEW_4.149.md](docs/WHATS_NEW_4.149.md) for a consolidated, by-feature view of everything new since the 4.148.0 major release (all of 4.148.x plus 4.149.x).**

### 4.149.00 (2026-07-02) — NY4I

#### Radio Control

- **A powered-off network Icom is now shown as disconnected.** If a network-connected Icom (CI-V over IP, such as the IC-7760) is switched off, the frequency display turns red within a few seconds and TR4W reports the radio as disconnected to other apps — instead of appearing connected indefinitely. It reconnects automatically when you power the radio back on. (#1062)
- **A K4 on a serial connection now shows the correct band when you change bands on the radio.** Previously, turning to a new band updated the frequency but left the band label stuck on the old band (for example, 21.278 MHz still showing as 20m). The band now follows the frequency. (#1067)

#### Logging to DXKeeper

- **Editing a logged QSO now reaches DXKeeper reliably.** When you edit a QSO (for example, correcting the mode), TR4W deletes the old record in DXKeeper and re-logs the corrected one. That re-log was sometimes silently dropped, so the edit never made it across. Edits now apply reliably, and the program no longer briefly freezes when you save an edit. (#957)

#### Contests

- **IARU HQ multipliers updated.** Twelve HQ station abbreviations that stations actually send on the air were added, and two conflicting spellings were removed so each country counts as a single multiplier. (#1066)

---

## 4.148.x — June 2026

> 📋 **See [docs/WHATS_NEW_4.149.md](docs/WHATS_NEW_4.149.md) for a consolidated, by-feature view of the 4.148.x series (rolled into the since-4.148.0 view).**

### 4.148.17 (2026-06-22) — NY4I

#### Window Layout

- **Windows saved on a monitor you've since disconnected now come back on-screen.** If TR4W starts and a window was on a monitor that's no longer there (laptop undocked, second display off, or resolution changed), it's brought back onto an available monitor instead of opening off-screen where you can't reach it. Several recovered windows fan out so they don't stack on top of each other. (#739)
- **Your multi-monitor layout is preserved.** If a window is auto-recovered but you don't move it, TR4W keeps its original spot saved — so when you reconnect that monitor, the window returns to where you had it. Move a recovered window and that new position sticks instead.
- **Windows on a monitor placed to the left of (or above) your main screen now save their position correctly** — previously those could revert to the primary monitor.
- **Plug or unplug a monitor while TR4W is running and your windows keep up.** If a monitor disappears mid-session, any window on it moves onto an active monitor immediately — no restart needed. Plug the monitor back in and an untouched window returns to where you had it on its own; if you'd already moved a recovered window, it stays where you put it. (#1060)

---

### 4.148.16 (2026-06-19) — NY4I

#### Radio Control

- **CW-by-CAT now keys short messages reliably on the Elecraft K3/KX3/K4.** Sending a short CW message like `?` or `AGN` over CAT could silently fail to key on the K3; it now keys consistently. (#1057)
- **The frequency display turns red when a serial radio goes quiet.** If a serial-connected radio stops answering CAT polling (about 3 seconds), the main-window frequency shows in red so you can see at a glance that the rig isn't responding; it clears once it answers again. (#1055)

---

### 4.148.15 (2026-06-18) — NY4I

#### CW

- **The "resend last CW message" key is now Ctrl+= (was `=`).** The plain `=` key collided with Quick QSL Key 2; resend last message is now Ctrl+= while in CW mode in the call/exchange fields. (#1054)

---

### 4.148.14 (2026-06-14) — NY4I

#### ADIF Export

- **Field Day ADIF records no longer carry a duplicate sent-exchange tag.** ARRL Field Day and Winter Field Day exports were writing the sent exchange twice per record; now it appears once. (#1050)
- **More accurate state in exported ADIF.** TR4W no longer guesses a station's state from a two-letter exchange, which previously mislabeled ARRL-section contests (a section like "EB" was wrongly written as state "EB"). Field Day and Winter Field Day now derive the correct state from the section (e.g. WCF → FL) and tag the country. Sweepstakes and ARRL 160 export the section only for now; their state will follow once a related section-naming fix lands (#1052).

---

### 4.148.13 (2026-06-14) — NY4I

#### ADIF Export

- **ADIF export no longer writes "Error generating my exchange" in the sent-exchange field.** Exporting your log to ADIF had been putting that error text into the sent-exchange (`STX_STRING`) of every record. The sent exchange is now exported correctly for all contests. Re-export an affected log after upgrading to clean it up. (#1049)

---

### 4.148.12 (2026-06-14) — NY4I

#### Band Map

- Double-clicking a spot no longer occasionally clears the callsign it just loaded into the call window. (This only showed up with "jump to S&P when you tune" / AUTO S&P enabled.) (#1048)

#### CW

- Setting **`CW ENABLE = FALSE` now actually keeps CW off** from startup — the display and keying agree, with no need to toggle CW off then on (Alt-K) twice. (#1047)

#### Digital / FT8

- In a digital mode (for example FT8 via WSJT-X), **typing a callsign no longer keys CW**. (#1040)

#### Log Window

- The **bottom row of the log window is no longer cut off** — it shows fully with a clean border, at every row-count setting. (#1046)

#### VHF

- ARRL January, June, and September VHF now produce the proper **RST + grid exchange** in the Cabrillo file.

#### Cabrillo

- If a contest's exchange isn't handled by the Cabrillo generator, that line is now **flagged with an error marker (and logged) instead of written blank**, so it can't slip by unnoticed. (#1043)

#### Multi-Op / Networking

- While the network server is unreachable, the log **no longer fills with repeated "trying / failed to connect" messages**. (#1041)

#### Under the Hood

- Continued removal of legacy inline assembly across the radio, formatting, and utility code for the Delphi 12 / 64-bit migration — no on-air change. (#997)

---

### 4.148.11 (2026-06-12) — NY4I

#### Radio Control

- Network radio setup is more reliable: each model now has the correct default network port and discovery behavior, and switching between models (e.g. IC-7760 → K4) no longer leaves a stale port. (#1028)

#### Search & Pounce

- The F1 send-call label shows **"Call" instead of "DE+Call" when DE is disabled** (`DE ENABLE = FALSE`). (#1012)

#### Display

- A **stuck exchange-error message** (for example, an improper Field Day class) now clears once you log the corrected QSO. (#1030)

---

### 4.148.10 (2026-06-12) — NY4I

#### Function Keys

- You can now **right-click a function key to edit that key's message** directly — it picks the right CQ vs Search-and-Pounce message for your current mode. (#1001)
- Right-clicking a function key while holding **Alt or Ctrl** no longer pops up a spurious menu. (#1007)

#### Send From Keyboard

- Fixed a **Send Keyboard Input dialog that could open duplicated or refuse to close**. (#1006)

#### Data Entry

- When an exchange you type **can't be parsed, the cursor now lands right after the part it didn't understand**, so you can correct it without hunting for it. (#1010)

#### CW

- CW enable / disable / toggle now behaves consistently (driven by a single internal switch). (#380)

#### Cabrillo & Log Export (bug fixes)

- **CSV export no longer writes stray duplicate lines** for skipped, deleted, or non-QSO records.

#### Bundled Data

- The **DX cluster list (TRCLUSTER.DAT) is refreshed each monthly build**, and a fresh copy ships with this release. (#391)

---

### 4.148.7 (2026-06-08) — NY4I

#### Crash Recovery

- **The restart file is saved after each QSO again.** The **UPDATE RESTART FILE ENABLE** setting — which had quietly been doing nothing for years — now works and is **on by default**, so after an unexpected shutdown TR4W restores more of your latest operating state. Set `UPDATE RESTART FILE ENABLE = FALSE` if you'd rather it only save on operator change, log load, and exit. (#950)

#### Translations

- **Spanish**: translation refinements. (#992)

---

### 4.148.6 (2026-06-08) — NY4I

#### DX Cluster

- **Copy/paste works in the command field**: Ctrl-V (paste), Ctrl-C (copy), and Ctrl-X (cut) now work while typing a cluster command — previously only right-click → Paste did. (#23)
- **Connecting no longer freezes TR4W**: the cluster connection runs in the background, so connecting to a slow or unreachable host no longer locks up the program. You get immediate feedback — "Connecting to host:port", the Connect button grays out and Disconnect enables — and a clear "Could not connect to host:port" if it fails (the full technical reason is saved to the log).
- **Fixed a crash** that could occur when a long connection-error message was displayed.
- **Polish**: status messages are no longer green, and Freeze turns off each time you connect so you always return to live spots. A new **TELNET DEBUG** setting logs cluster traffic for troubleshooting.

#### Rotator Control

- **PSTRotator support**: a new rotator type, **PSTROTATOR**, points your antenna through PSTRotator over the network. Set ROTATOR TYPE = PSTROTATOR and the PSTROTATOR IP ADDRESS / UDP PORT (defaults 127.0.0.1 : 12000). (#732)
- **Long-path turn**: **Alt-Ctrl-P** turns the rotator to the long path; **Ctrl-P** still turns short path. (#20)
- With debug logging at TRACE, the exact commands sent to the rotator are now logged for troubleshooting. (#989)

#### Radio Setup

- **The radio configuration window's Reset button now fully resets the form** — clearing the IP address and TCP port, setting keyer RTS/DTR to OFF, and restoring the radio name to its default — the **Close button is now labeled Cancel**, and closing with the **X** asks before discarding unapplied changes.

#### Usability

- **Previewed files open in your default text editor**: log/summary/Cabrillo/ADIF previews (and the History file) now open in whatever editor you've set for .txt files — Notepad++, VS Code, etc. — instead of always Notepad. (#986)

---

### 4.148.5 (2026-06-07) — NY4I

#### Cabrillo Categories & Export

- **Category choices match the current Cabrillo spec**: the contest category drop-downs are updated — Transmitter offers **TWO**, Mode adds **FM**, Time adds **8-HOURS**, Overlay drops OVER-50 and adds **YOUTH** and **YL**, and Station adds **DISTRIBUTED**, **ROVER-LIMITED**, **ROVER-UNLIMITED**, and **EXPLORER**. (#976)
- **Station, Time, and Overlay categories now stick**: Station Category is now a drop-down, and your Time and Overlay choices are remembered the next time you open the Cabrillo Summary — previously they weren't saved.
- **OK closes the export dialog**: clicking **OK** in the Cabrillo Summary now finishes the export and closes the dialog. Previously a successful export left the dialog open, so you had to click Cancel to get out.

#### WSJT-X / Digital

- **Band follows WSJT-X when you have no rig connected**: if no radio is set up in TR4W, switching bands in WSJT-X now moves TR4W to the matching band (band indicator, totals row, and band map all update). With a radio connected, nothing changes. (#978)

#### Contests

- **TESLA contest renamed HF-TESLA**: the TESLA Memorial HF CW Contest now appears as **HF-TESLA**, with the correct Cabrillo name. (#745)

#### Exchange Entry

- **Clearer domestic-QTH error**: when an entered section/QTH isn't recognized for a domestic contest, the message now reads **"Invalid ARRL Section"** instead of a generic, misspelled prompt.

---

### 4.148.4 (2026-06-06) — NY4I

#### DX Cluster

- **Insert your station info into cluster commands automatically**: lines in your `cluster_commands.txt` can now contain placeholders like `{MY_CALL}`, `{MY_STATE}`, `{MY_GRID}`, `{BAND}`, `{FREQ}`, `{DATE}` or `{TIME}` (and more). When you pick the command from the cluster window's **Commands** button, the placeholder is replaced with the current value before the command is sent — so one command file works no matter who's operating or what band you're on. Hover over a command to preview exactly what will be sent. To include a literal brace in a command, double it (`{{` or `}}`). (#973)

#### WSJT-X / Digital

- **WSJT-X contacts log again**: a recent change had stopped WSJT-X-logged contacts (FT8/FT4, ARRL-DIGI, etc.) from being recorded in TR4W. They now log correctly. (#975)
- **Operator now recorded on WSJT-X contacts**: WSJT-X QSOs now fill in the operator / computer-ID column just like hand-logged contacts.
- **Operator-mismatch alert**: if the operator set in WSJT-X differs from the operator set in TR4W, you'll get a flashing on-screen warning and a beep when the contact logs, so you can fix whichever one is wrong. A blank operator in WSJT-X won't trigger it. (#977)

---

### 4.148.3 (2026-06-05) — NY4I

#### Radio Mode / SO2R

- **One radio-mode setting**: the old, conflicting "Single Radio Mode" and "Two Radio Mode" options are now a single **TWO RADIO MODE** setting (TRUE = two radios / SO2R, FALSE = single radio). Existing configuration files still load — and if both old settings happen to be present, TWO RADIO MODE now wins, so a stray leftover line can't silently put you in the wrong mode. (#965)
- **Two-radio bandmap highlight restored**: in two-radio mode the bandmap again highlights the inactive (search-and-pounce) radio's band and grays the running radio's band — the SO2R behavior from before 4.147. (#960)

#### Network Radio Setup

- **Find your radio on the network automatically**: a new "Discover" button in the Radio 1 / Radio 2 setup dialog scans your local network and fills in the radio's IP address for you. It works for the Elecraft K4 and Icom network radios, and now finds a radio on any subnet your PC is on. (#853)
- **Correct default network port per radio**: when you choose a network radio type, TR4W pre-fills the right TCP port for that model (K4, FlexRadio, Kenwood TS-890/TS-990, Icom) so you don't have to look it up. (#968)
- **Cleaner setup**: leaving a network port blank no longer throws a confusing "invalid statement" error, and a radio with no address set no longer floods the log with connection retries.

#### Configuration Files

- **`#` now works as a comment**: you can disable a line in a configuration file by starting it with `#` (in addition to the existing `;`). Previously a line beginning with `#` produced a "config file error."

#### Reports & Scoring

- **Friendly contest names**: the summary sheet and score report now show a readable contest name in parentheses next to the contest, for roughly 130 contests. (#967)

---

### 4.148.1 (2026-06-02) — NY4I

#### Parallel-Port (LPT) Keying

- The installer no longer includes inpout32.dll — the component several antivirus engines flagged as a "vulnerable driver," which is what caused some browsers and antivirus tools to block the download. Serial, USB, and network keying and rig control are completely unaffected. If you use direct parallel-port (LPT) keying, footswitch, paddle, or band-data output, you now supply inpout32.dll yourself: download it from highrez.co.uk and place it in the same folder as tr4w.exe. If you have an LPT port configured but the file isn't present, TR4W now shows a reminder and keeps running, instead of failing to start.

---

### 4.148.0 (2026-06-01) — NY4I

#### Radio Control — Kenwood TS-890 over LAN

- The band and mode shown in TR4W now follow the radio. Previously only the frequency tracked the rig — the band display, band table, and mode wouldn't update when you changed bands on the radio (and startup could show NONSSB). (#959)
- The RIT/XIT offset (the actual amount of clarifier shift) is now displayed, not just the on/off state.
- When you switch the radio's operating VFO (A/B), TR4W now follows it correctly — per-VFO modes no longer appear swapped, the main window tracks the receive VFO's frequency/band/mode, and the Radio 1 window highlights the active VFO.
- CW sent to the TS-890 over CAT is no longer zero-padded, which also corrects the reported keying length.
- Connecting to a radio over a VPN no longer times out — the connection window was too short for a VPN's slightly longer handshake, so a rig that worked on the local network would report "Connect timed out" over VPN. (#959)

#### Usability

- Fixed a typo in the QSO Number pop-up (Ctrl-/ → Additional Information): it read "QSO nuber" and now reads "QSO number." (#962)

#### Super Check Partial

- The bundled callsign database (TRMASTER.DTA) has been refreshed again for better Super Check Partial suggestions as you type.

#### For Contributors / Power Users

- The monthly-release script is more robust: a one-step MonthlyBuild command, hardened tagging that can't tag a stale build, and a fix to an internal bug that made the release script hang.

---

## 4.147.x — May 2026

### 4.147.25 (2026-05-31) — NY4I

#### Serial Numbers

- Marking a QSO as X-QSO no longer rolls your sent serial number backward. The next number you send is now based on the highest number you've actually sent, so it only ever moves forward — even after you X-QSO a contact or delete one from the middle of the log. (Previously the count-based number could revert and hand the same serial to two stations.) (#954)
- When you mark a contact X-QSO, it now stays in your external log (e.g. DXKeeper) — it's only removed from the contest score and the real-time score feeds. (#949)

#### Radio Control — Kenwood TS-890 over LAN

- The TS-890 now connects reliably over the network: the login no longer hangs waiting for a message the radio doesn't send, and commands are sent in the exact format its CAT parser expects (a stray line-ending was causing it to reject every command after login).
- Band changes no longer drop the radio into DATA mode or send an empty frequency, and RIT, XIT, Split, and transmit (TX/RX) state toggled on the radio now show correctly in TR4W.

#### Super Check Partial

- The bundled callsign database (TRMASTER.DTA) has been refreshed to 53,281 calls for better Super Check Partial suggestions while you type.

#### In-App Command Help

- The configuration-command help text has been cleaned up and filled in — entries for commands that no longer exist were removed, and descriptions were written for many that had been left blank.

#### For Contributors / Power Users

- New offline tool to rebuild the Super Check Partial database (TRMASTER.DTA) from public sources, plus a one-step release script. Build/CI fix so the release pipeline's malware scan runs correctly on the self-hosted Windows runner.

---

### 4.147.24 (2026-05-29) — NY4I

#### For Contributors / Source Builders

- Follow-up to the bundled-Indy change in 4.147.21: leftover references to a separate `C:\Indy` install have been cleaned out of the Delphi IDE project files and the helper build/test scripts. Opening `tr4w.dpr` in Delphi 7, or running the server/test build scripts, now uses the bundled `tr4w/include` copy with no external Indy install required. (Set `INDY_ROOT` to override.)
- Removed three stray Git submodule pointers (`tr4w/include/Indy`, `tr4w/src/rekor-cli`, `tr4w/src/root-signing`) that produced a harmless but noisy warning at the end of every automated release build.
- The Spanish installer's embedded version info (Properties → Details) is now correctly tagged Spanish (Spain) instead of English — cosmetic; the program UI was already fully Spanish.
- No change to the program itself — these are build/packaging fixes only.

---

### 4.147.23 (2026-05-29) — NY4I

#### Internal / Build

- Release-build infrastructure changes only (CI pipeline now runs entirely on the self-hosted Windows runner, plus a version-number sanity check). No effect on the program itself.

---

### 4.147.22 (2026-05-29) — NY4I / N4AF

#### Language Support

- **Spanish (ESP) is now fully supported**, including translated command help — on par with the other shipped languages.
- Column-width settings saved in a config file now load correctly regardless of the language the config was created in (previously a config saved by an English build wouldn't load in a Spanish/Russian/etc. build).

---

### 4.147.21 (2026-05-29) — NY4I

#### HamScore Score Posting

- TR4W now speaks the HamScore RTC 3.0 protocol. When the server returns a warning ("exchange mismatch") or error ("bad credentials"), that message appears on the Settings status line so you know why a contact wasn't accepted.
- Per-QSO contact uploads (the "moving log" feed on HamScore) are now gated by a new `HAMSCORE SEND CONTACT INFO = TRUE` setting plus a per-contest flag. If you run a contest HamScore doesn't track, TR4W no longer wastes time uploading contacts the server would just reject. The realtime score is still uploaded regardless.
- The score upload now sends your full station profile (club, section/state, grid, continent, country, zones). Most of this is read from the Cabrillo summary you've already filled in — only ITU zone needed a new setting (`MY ITU ZONE`), needed for large countries that span more than one ITU zone.
- Editing a logged QSO now correctly resubmits the corrected version to HamScore. SST and NAQP exchange edits in particular previously didn't reach HamScore, and ALT-Y deletes weren't sent at all.
- New `K1USN-SST` ADIF name and `K1USNSST` Cabrillo name for the K1USN SST.

#### Installer / Antivirus

- The TR4W installer is no longer UPX-compressed by default. UPX is a frequent trigger for false-positive antivirus detections — the prior release hit 8 detections including Microsoft Defender; the same build without UPX dropped to 3. The trade-off: about 2.4 MB larger installer download and ~1 MB more disk space per installed EXE. If you want UPX back, build from source with `FullBuild.ps1 -UseUpx`.
- The installed EXE now reports proper Windows version-info: right-click `tr4w.exe` → Properties → Details to see version and language.

#### For Contributors / Source Builders

- Building from source no longer requires a separate Indy install at `C:\Indy` — the bundled `tr4w/include` copy is used by default. Set `INDY_ROOT` to override.
- New `docs/UPDATING_RUNTIME_DLLS.md` covers refreshing the bundled HamLib / OpenSSL / inpout32 / rigctld binaries.

---

### 4.147.19 (2026-05-26) — NY4I / N4AF

#### Continuous Integration & Release Packaging

- **TR4W is now built automatically when a maintainer tags a release.** GitHub Actions compiles the program on a Windows runner, packages the NSIS installer, uploads it to a draft GitHub Release, and (when the tag carries the `-all` suffix) also builds the 7 non-English language installers. The English-only release path is the normal cadence; the all-languages path is for major releases. You'll find the installer on the project's Releases page once a release is published. (PRs #923, #927)
- **Every CI-built installer is scanned by VirusTotal before release.** The scan report is attached to each draft GitHub Release so you can see exactly which engines (if any) flagged the installer and what they called it. Most flags on unsigned NSIS+UPX-compressed installers are heuristic false positives; the report makes that easy to verify.

#### TS-890 LAN Operation

- **Kenwood TS-890 over LAN is more reliable.** TR4W now sends a keepalive every 5 seconds, waits for the radio's initial time-sync response before sending its setup commands, and parses additional status messages (transmitter band, fine-tune step, RIT, XIT). Reduces intermittent disconnects and fixes cases where band/mode changes on the radio weren't reflected in TR4W. (PR #922)

#### CW-by-CAT (Kenwood & Elecraft)

- **CW-by-CAT now actually sends.** When `RADIO ONE CWByCAT = True` was set and you started typing a callsign, the CW was supposed to be sent via the radio's KY command. A latent uninitialized-variable bug meant the first character was sometimes lost and downstream characters never queued — appearing as "CW just doesn't send." Fixed. (PR #922)

#### Bandmap

- **Bandmap repaint no longer occasionally paints a stray cursor.** A repaint path had an uninitialized variable that produced different cursor behavior across runs; pinned to the no-cursor default unless an active selection actually exists. (PR #922)

#### HamScore Real-Time Scoring — follow-up to 4.147.15

- **RTC `SentExchange` is now `<serial> <grid>`, no RST.** The 4.147.15 work shipped a canonical `RxExchange` that already excluded RST, but `SentExchange` still echoed the operator's CQ-Exchange template — so anyone who customized that template to include `5NN`/`599` for on-air keying was inadvertently sending RST in the HamScore upload too. The HamScore organizers confirmed in May 2026 that RST is intentionally skipped in both fields for RTC; TR4W now builds the canonical SentExchange from your serial number + grid directly, independent of the on-air template. Your on-air keying behavior is unchanged. (PR #929)

#### Language Files

- **Russian, Ukrainian, and other non-English builds compile again** after the constants framework was reworked to derive the language from a compiler flag instead of a hand-edited string. (PR #924)
- **Several leftover English strings in non-English UIs translated** to their respective languages.

#### Building TR4W Locally

- **New `Build.cmd`, `BuildAll.cmd`, and `BuildAllInstallers.cmd`** at the repo root let you build TR4W locally without touching Delphi 7 IDE settings. `Build.cmd` produces the English `tr4w.exe`; `BuildAll.cmd` adds per-language exes for spot-testing; `BuildAllInstallers.cmd` adds NSIS installers for every language. After the first build, subsequent runs are ~30 seconds.
- **The build script works from any clone path.** Whether you put TR4W in `C:\TR4W`, `D:\newsrc\TR4W`, or somewhere else, the script auto-detects the location.
- **New `docs/RELEASE_WORKFLOW.md`** walks through the full lifecycle: PR review → local build → smoke test → English release → all-languages release. Useful for contributors and self-builders.

---

### 4.147.15 (2026-05-21) — NY4I

#### HamScore Real-Time Scoring

- **Sent and received exchange strings posted to HamScore are now canonicalized.** Previously, both `<SentExchange>` and `<RxExchange>` in the RTC submission echoed whatever you typed in the exchange window, so an RTC grid contact you copied as "EL88 343" went to the scoreboard as "EL88 343" instead of the canonical "343 EL88". And `<SentExchange>` always showed the received exchange instead of what you actually sent. Both are now rebuilt: SentExchange comes from your contest's sent template with your real serial number; RxExchange is rebuilt from the parsed fields in the order the contest sponsor expects. Supported contests include CQ WPX (CW/SSB), CQ WW (CW/SSB), IARU, WAE CW, CQ 160 CW, ARRL DX (CW/SSB), All Asian (CW/SSB), CWT, CWOpen, ARRL Field Day, Winter Field Day, and the RTC grid contest itself. Other contests fall back to the operator-typed string (same as before — no regression). (Issue #921)
- **Same canonical exchanges are now emitted in the N1MM-style UDP ContactInfo broadcast.** If you have an external logger (DXKeeper, etc.) consuming TR4W's UDP broadcasts, it will see the same canonical SentExchange and exchange1 fields HamScore sees.
- **New TRACE-level logging of every HamScore POST.** Set `DEBUG LOG LEVEL = TRACE` in `settings/tr4w.ini` and the full XML payload (URL, username, contact bodies) is written to `tr4w.log` before each upload. Useful for diagnosing scoreboard discrepancies.

#### X-QSO

- **The "All" column on the score grid no longer counts X-QSO records.** When you marked a QSO as X-QSO, the per-band column correctly dropped to (e.g.) 13 but the "All" column still showed 14. The "All" total now matches the per-band totals.

---

### 4.147.13 (2026-05-18) — NY4I

#### Multi-Op / Networking

- **New option to skip the "Difference in logs" dialog on reconnect.** During a multi-op contest, every time a client reconnects to TR4WSERVER (server restart, network blip, laptop wake) the client's local log no longer matches the server's, so TR4W pops a "Difference in logs" modal and waits for you to click Synchronize. Most operators just always click Synchronize — the dialog is more obstacle than safeguard. Set `SERVER AUTO SYNCHRONIZE LOG ON CONNECT = TRUE` in your config to skip the dialog: TR4W will download the server log silently and show a brief status-row toast so you know it happened. Default is `FALSE` (existing behavior preserved). Safety net: if the server's contest doesn't match yours, the dialog still appears so you can catch a wrong-server connection. (Issue #912)

#### Reports

- **New File → Reports → 3830 Score report.** Generates a `<logname>_3830Score.txt` file laid out for the 3830scores.com submission form and opens it in your default text editor. The QSO table shows all 8 HF/VHF bands (160/80/40/20/15/10/6/2) with VHF/UHF bands appended when used; mode columns (CW / Ph / Dig) only appear for modes you actually worked. Mults columns adapt to the contest type — per-band columns for CQ-WW / CQ-160, per-mode summary for FQP / NAQP, single total for CQ-WPX. The header (Call Used / Operators / Class / Power) is filled in from your Cabrillo Summary values automatically, no dialog popup. (Issue #914)
- **New Tools → Edit Cabrillo Summary… menu item.** You can now edit your Cabrillo Summary (Operators, Category Operator, Category Power, etc.) any time — previously the only chances were when you created the contest or the next time you generated a Cabrillo file (Ctrl+Alt+B). Useful before running the new 3830 Score report, since the 3830 header reads from these same values.

#### New Contest / Open Config Dialog

- **CATEGORY-OPERATOR and CATEGORY-TRANSMITTER labels are no longer cut off** in the New Contest / Open Config dialog. They previously rendered as `ATEGORY-OPERATOR` (missing C) and `EGORY-TRANSMITTER` (missing CAT). The labels now fit cleanly. The contest folder list on the left is 30 px narrower but still fits typical contest folder names. (Issue #915)

#### ADIF Export

- **`<CONTEST_ID>` is now present in exported ADIF files for all contests.** A regression introduced when ADIF export was refactored into its own module had dropped the `CONTEST_ID` field entirely from 156 of TR4W's contests, including every CQ-WW, CQ-WPX, and ARRL-DX flavor. ADIF exports now correctly include `CQ-WW-CW`, `CQ-WPX-SSB`, `ARRL-DX-CW`, etc. as the contest ID. Re-export an affected log after upgrading to get the field included.

---

### 4.147.12 (2026-05-16) — NY4I

#### Multi-Op / Networking

- **Losing connection to the multi-op server no longer pops a modal dialog mid-contest.** Previously, if the TR4WSERVER connection dropped (server restart, network blip, etc.), TR4W would show a "Connection to TR4WSERVER lost." MessageBox that blocked the call window, exchange window, and every other input until you clicked OK. Now you get a transient status-row toast and the Network window title bar changes to "** DISCONNECTED from LOCALHOST:1061" — logging keeps working uninterrupted. The program auto-reconnects every ~5 seconds in the background and the title returns to "Connected to ..." once the server is back. (Issue #910)

---

### 4.147.11 (2026-05-16) — NY4I

#### Bandmap

- **The bandmap no longer blanks at startup when a second radio is configured.** If you had a second Icom (e.g. an IC-7760) configured but not in two-radio mode, the bandmap would briefly show your spots and then go blank — the second radio's first polling cycle was overwriting the bandmap with an uninitialized band. The bandmap now stays on your active radio and ignores the second radio entirely unless TWO RADIO MODE = TRUE. (Issue #908)
- **In two-radio (SO2R) mode, the bandmap still follows the S&P radio when you tune it** — that intentional behavior is preserved. Only the unintended single-radio side-effect was removed.

---

### 4.147.10 (2026-05-15) — NY4I

#### Icom Network Radios (IC-7610, IC-7760, IC-9700, etc.)

- **Power off your Icom and you'll see the magenta "radio lost" indicator within about 3 seconds** instead of 15. (Issue #907)
- **The magenta indicator no longer flickers off-and-on during reconnect attempts.** If the radio is unreachable, the indicator stays magenta until the radio is actually back up.
- **Recovery on radio power-up now works.** Previously, if the radio was off when TR4W first tried to connect, the program would sit silently forever — turning the radio on did nothing. Now the program retries the handshake every ~9 seconds while the radio is down, and reconnects within seconds once it comes back online.

---

### 4.147.09 (2026-05-14) — NY4I / N4AF

#### HamScore RTC Realtime Scoring

- **TR4W now uploads contacts to hamscore.com in near-realtime** during a contest. Every 2 minutes the program posts new QSOs, edited QSOs, and deleted QSOs to hamscore.com so the live scoreboard reflects your log within minutes. To enable: set HAMSCORE ENABLE = TRUE and HAMSCORE PASSWORD = (your hamscore password) in the configuration. The program logs in with your callsign as the username automatically. (Issue #783)
- **Tools menu → HamScore: Resync log from scratch** wipes the server's copy of your log and re-uploads every QSO. Use this if you started a contest with test QSOs to clear, recreated a lost log, or want to make sure the server is in sync with what's on your screen.
- **Windows menu → HamScore RTC Status** opens a status window showing the URL being posted to, your effective username, the queue depth, and the last cycle's outcome (CFM, server error, etc). A Push Now button triggers an immediate post instead of waiting for the next 2-minute cycle. The window is fully resizable; long server error messages wrap and can be selected/copied for support purposes. The window stays open across restarts if you had it open when you exited.

#### Settings Window (Ctrl+J)

- **Passwords are masked by default.** All password-typed config statements (HAMSCORE PASSWORD, RADIO ONE/TWO NETWORK PASSWORD, SERVER PASSWORD) now show as `********` in the Settings list instead of in the clear. Tick the new "Show passwords" checkbox at the bottom of the dialog to reveal them. The checkbox state resets to off every time you open Settings.
- **Editing a masked password is also masked.** Double-clicking a password field shows asterisks in the edit dialog with `*` characters appearing as you type. If you click OK without changing anything, the real password is preserved. Tick "Show passwords" first if you need to see what's there before editing.
- Note: passwords are still stored as plaintext in tr4w.ini on disk — the masking is a UI-layer hide. Encryption at rest is planned for a future release.

---

### 4.147.08 (2026-05-14) — NY4I / N4AF

#### New Radio Support

- **Kenwood TS-890S — native control over both serial and LAN.** Previously TR4W could only talk to a TS-890 through HamLib. Now select TS-890 from the radio dropdown for either serial CAT (default 4800 baud, raise it in your radio's menu if you want faster) or direct TCP/IP. For LAN control, set the IP address, port (defaults to 60000), and your Admin ID + Password from the radio's LAN menu in the new NETWORK USERNAME / NETWORK PASSWORD fields. RIT/XIT, CW keying, CW speed sync, memory keyer (PB1..PB6), filter slots A/B/C, and split all work natively. (Issue #436)

#### Configuration

- **NETWORK USERNAME / NETWORK PASSWORD** replace the older Icom-specific ICOM NETWORK USERNAME / PASSWORD config statements. The old names continue to work — your existing tr4w.ini files don't need any changes. When you save changes through the radio config dialog, the .ini is automatically migrated to the new names. (Issue #904)

#### Radio Type Dropdown

- **TS890, IC905, and IC7300MK2 now appear alphabetically.** Previously these were at the very bottom of the radio dropdown (below HAMLIB-ANY) so operators couldn't find them. They now sit alphabetically with the rest of the Kenwoods and Icoms.

---

### 4.147.07 (2026-05-14) — NY4I / N4AF

#### New Contest

- **RTC — Real-Time Contest**: a 4-hour mixed-mode (CW + SSB) HF event sponsored by contestonlinescore.com. Exchange is serial number + 4-character Maidenhead grid; scoring is distance-based between grid centers with tiers of 1, 2, 3, or 4 points. TR4W prompts for your 4-character grid when you start a new RTC contest, fills your function-key messages with the rules-spec format, and disables the WARC bands automatically. Note: 160 m, 80 m, and digital modes still let you tune and log, but score 0 and don't count as multipliers per RTC rules.

#### UDP Broadcasts (N1MM-compatible)

- **WARC bands now report the correct MHz label**: prior versions sent meter-band labels (`30` / `17` / `12`) for QSOs on 30 m, 17 m, and 12 m, while every other band reported MHz (`14`, `21`, `28`, etc.). Spotting and scoring tools (N1MM, DXLog, COS) that key off the MHz value were silently dropping every WARC QSO. WARC bands now correctly report `10`, `18`, `24`.
- **X-QSO tag is well-formed XML**: the `<IsClaimedQso>` UDP field's closing tag was case-mismatched in 4.147.06, which strict XML consumers reject. The tag is now correctly closed.

#### Cabrillo / ADIF Export

- **No more garbage characters after short grids**: when your `MY GRID` was 4 characters (e.g. `EL88`), the Cabrillo file and the ADIF `<MyGrid>` field could include random non-printable characters after the grid (uninitialized memory leaking into the output). Affects RTC and any other contest using a 4-character grid. Now correctly terminated; re-export an affected log after upgrading to clean it up.

---

### 4.147.06 (2026-05-13) — NY4I / N4AF

#### Logging — X-QSO Support

- **Mark a QSO as X-QSO**: an X-QSO record stays in your log for NIL-protection purposes (so the other station gets credit if their log is checked against yours) but contributes nothing to YOUR score — no QSO count, no multipliers, no points, no presence in the dupe sheet.
- **How to use**: open the QSO in the edit dialog, tick the X-QSO checkbox after the S&P checkbox. The row is grayed out in the log view so you can see at a glance which contacts are excluded.
- **What it does to exports**:
  - **Cabrillo**: emits `X-QSO:` instead of `QSO:` for that record (per Cabrillo spec).
  - **ADIF**: tags the record so other software knows it's not claimed. TR4W's ADIF import also recognizes the equivalent fields from N1MM+ and DXLog.net, so X-QSO survives round-trips between loggers.
- **Toggle off and rescore** restores the QSO's points based on the normal contest rules.
- **All 11 languages supported**.

#### Log View

- **Column auto-fit on double-click survives restart**: when you double-click the right edge of a column header in the editable log to auto-fit, TR4W now adds a small padding so the content stays fully visible across restarts. Previously, columns auto-fit just barely wide enough would lose a character or two on restart (e.g. `14046.00` becoming `14046...`).
- Manual drag is unchanged — whatever width you drag to is what gets saved.

#### WSJT-X / FT8

- **Cleaner debug log for no-multiplier contests**: ARRL Digital, CQ WPX Digital, and similar QSO-count-only contests no longer generate misleading "Checking if grid X is a multiplier" log lines in `tr4w.log`. No functional change; only the spurious log noise is gone.

---

### 4.147.05 (2026-05-12) — NY4I / N4AF

#### Radio Control

- **K4 over network — connection no longer drops during idle periods**: K4 radios in remote/host mode drops a client that sends nothing for 10 seconds. TR4W's K4 network mode used to sit silent during operator idle periods and would silently lose the connection. TR4W now sends a `PING;` once per second over the network connection to keep it alive. Serial mode is unchanged.

#### ADIF Import/Export

- **Field Day, Sweepstakes, and similar no-RST contests no longer get a bogus `59` in `<SRX_STRING>`**: an earlier fix to add implied RST to state QSO party exchanges was incorrectly applied to contests whose exchanges have no RST. Field Day export was emitting `<SRX_STRING:9>59 1D WCF` with a bogus leading `59`. Each contest now picks the right shape — RST contests still get the implied `599`, non-RST contests get just the exchange.
- **No more `<SRX:5>000-1` garbage in ADIF**: for contests where the received-serial field is unused (e.g. Field Day), the ADIF export was emitting `<SRX:5>000-1` — a malformed numeric field. Export now correctly skips SRX (and symmetrically STX) when no serial was received.

---

### 4.147.04 (2026-05-12) — NY4I / N4AF

#### ADIF Import/Export

- **CQ zone now imported correctly**: importing an ADIF that contained a `<CQZ>` field used to silently drop the CQ zone on every QSO. The CQ zone is now read correctly on import — fixes silent data loss for CQ WW and similar zone-based contests when round-tripping through ADIF.
- **Records without a mode are no longer marked as CW**: importing an ADIF whose records did not include a `<MODE>` field used to silently set every such record to CW. Those records are now imported with no mode set, so incomplete records show up as incomplete and can be reviewed and corrected rather than being misclassified.

---

### 4.147.02 (2026-05-10) — NY4I / N4AF

#### State QSO Party Rover Operations

- **Rover calls (e.g. `KG1S/MON`)**: when a rover sends their call with a `/county` suffix, TR4W now preserves the full callsign in the log and Cabrillo. The county is automatically pre-filled into the exchange when you press Enter so you don't have to retype it.
- **Country lookup**: rover calls like `AF4O/MON` are no longer mislabeled as Great Britain (the `/M` was being read as a GB prefix). This is fixed for entry, import, and rescore.
- **County-line QSOs**: when you log a county-line station (e.g. `PIN/HIL`), the second county is no longer flagged as a duplicate and no longer scores zero points. Both records also share the single transmitted serial number, matching CQ Magazine guidance for the California QSO Party.

#### ADIF Import/Export

- **ADIF STATE field**: for state QSO parties, the STATE field now correctly reports the contest's host state (e.g. `FL` for FQP) when the QTHString is a county code instead of incorrectly emitting the county as the state. Supported for CA, FL, MI, MN, MO, NC, OH, TX, WI, TN, CO, PA, IN.
- **ADIF CNTY field**: state-and-county is now emitted as `<state>,<long-name>` (e.g. `CA,Alameda`) when the long county name is available in the dom file. Currently emitted for CA, MO, OH, PA, WI, IL, TX, MI. FL and TN ship `_cty.dom` files without long names, so CNTY is skipped for those states.
- **Rover call round-trip**: ADIF export records the bare call (`KG1S`) in the standard `<CALL>` field plus the full rover form (`KG1S/MON`) in a TR4W-specific `<APP_TR4W_ROVERCALL>` field. ADIF import recognizes that field and restores the full call.
- **SRX_STRING consistency**: the received-exchange field now always includes the implied RST (e.g. `599 HIL`) regardless of whether you typed it, so it matches the sent-exchange field in CW contests where 599 is implied.
- **Import for state QPs**: importing an ADIF now correctly repopulates county multipliers — verified with California QSO Party and Florida QSO Party.

#### Multi-County / Multi-Park Entry

- **One Enter, N QSOs**: a single Enter press logs one QSO per ref for multi-county and multi-park exchanges.
- **Per-QSO exchange string**: each follow-up record in a multi-county or multi-park entry carries its own SRX_STRING with only its own ref, not the combined operator input.

#### WinKeyer

- **WK3 hardware**: the WinKeyer status field at the bottom of the screen now shows `WK3` for K1EL WinKeyer3 hardware (previously showed `WK2`).
- **COM port error message**: when the COM port for your WinKeyer can't be opened, the error dialog now shows a readable Windows error message instead of garbage characters.

#### Multi-Op / Networking

- **Operator visible in network window**: the network window now shows the active operator's name for each connected station.
- **Score posting over HTTPS**: TR4W can now post scores to score-tracking sites that require HTTPS (Issue #26).
- **Cleaner connect-retry log**: repeated connection retry messages are now logged once per state change instead of once per retry, making the log easier to read when a remote is briefly unavailable.

#### Programmable Messages

- **Double-click to insert at cursor**: in the message editor, double-clicking a command in the command list now inserts the command at the cursor position rather than replacing the whole field.

#### New Contest Setup

- **Clean overwrite**: creating a new contest with the same name as an existing one now removes the old log file as part of the overwrite, so stale records don't bleed into the new log.

---

## 4.146.x — April 2026

### 4.146.14 (2026-04-17) — NY4I

#### POTA Support

- POTA exchanges are now fully free-form — you can type a state, ARRL section, operator name, or any combination and TR4W will figure it out. Exchanges that previously couldn't be saved will now log correctly.
- TR4W now correctly identifies park references (e.g. US-1234 or K-0001), so RST values and other non-park text are no longer mistaken for park numbers.
- Operator name recognition now uses a database of about 1,300 known ham names, giving much more reliable name detection than before.
- Grid squares typed in a POTA exchange are now recognized correctly.

#### POTA ADIF Import/Export

- ADIF export now writes the standard POTA_REF field (in addition to SIG/SIG_INFO), improving compatibility with POTA upload tools and other logging software.
- ADIF import now reads POTA_REF, SIG/SIG_INFO, and several other POTA-related fields from files generated by N1MM+ and other loggers.
- Each QSO is now assigned a unique identifier in the ADIF, which helps with duplicate checking when importing logs from multiple sources.

---

### 4.146.13 (2026-04-17) — NY4I

#### Radio Control

- Added native support for the **Yaesu FTX-1F** transceiver, including C4FM voice modes.

#### Usability

- If you try to open a log file that was saved by a newer version of TR4W, you'll now get a clear error message explaining the situation, rather than a confusing offer to downgrade the log.

---

### 4.146.12 (2026-04-16) — NY4I

#### Log Format

- Each QSO now has a unique ID stored in the log. This improves duplicate detection when editing QSOs in networked or multi-op setups, and makes ADIF exports more compatible with tools like LOTW and Club Log.
- When editing a QSO in a networked session, the corrected QSO is now properly broadcast to other stations on the network.

#### Windows Compatibility

- TR4W now correctly identifies Windows 11 versions (including 24H2/25H2) in its debug log, which helps when reporting problems.

#### Network Logging

- Debug log now shows the server address and thread activity when connecting in multi-op mode, making it easier to diagnose connection issues.

---

### 4.146.11 (2026-04-14) — NY4I

#### CTY.DAT Auto-Update

- TR4W now checks for a newer version of the country data file (CTY.DAT) in the background when it starts up, and shows a hint if an update is available.
- Press **Alt+O** to download and install the latest CTY.DAT without restarting the program.
- You can disable the startup check by adding `CTY UPDATE CHECK ON STARTUP = FALSE` to your config file.

---

### 4.146.10 (2026-04-14) — NY4I

#### Bug Fixes

- Fixed a band map display bug where double-clicking a spot with "QSY Inactive Radio" enabled could show a garbled or combined callsign (e.g. DF9II appearing as DF9IIA3CNO). The callsign buffer is now properly cleared before loading the new call.
- Added detailed CW trace logging to help diagnose an intermittent extra space appearing in sent CW messages. (If you've been seeing this, enable trace logging and send the log to the developers.)

---

### 4.146.7 / 4.146.8 (2026-04-13) — NY4I

#### Band Map Improvements

- Eliminated the flickering/flashing that occurred in the band map when spots arrived rapidly or when tuning the VFO. The band map now redraws smoothly.
- Deleting a spot now removes it from the band map immediately, instead of leaving it visible until the next spot arrival.

#### Radio Control

- **Elecraft K4:** VFO frequency now updates at the configured poll rate (default 10 ms) instead of once per second — the display is now as responsive as the K3.
- **Elecraft K3/K4:** TR4W now shuts down the radio polling thread quickly on exit, instead of waiting up to 3 seconds.
- **Icom IC-7760 (and similar):** VFO B mode/frequency commands now use the correct extended command, matching the behavior of serial-connected radios.
- **DX Cluster:** Fixed a false "split" detection that was triggered by spot comments containing the word "up" as part of another word (e.g. "Pup Emma"). Split detection is now more precise.

---

### 4.146.6 (2026-04-12) — NY4I

#### UI Improvements

- Fixed the QTH/exchange column in the log view being too narrow at startup — columns now auto-size to fit the data, not just the column header.
- Column widths you manually adjust are now remembered across sessions.

#### HamLib / Radio Control

- Improved the HamLib polling cycle to match the approach used by WSJT-X: fewer commands are sent in the fast heartbeat, which prevents menu interference on Icom IC-7610 and IC-7760.
- RIT/XIT on/off state is now read accurately — TR4W no longer shows RIT as active when the IC-7610 has a stored offset but RIT is actually off.
- Added a `HAMLIB TRACE = TRUE` config option that redirects HamLib's internal debug output to `hamlib_trace.log` — useful for diagnosing rig control issues.
- The CAT setup dialog now warns you if you select HamLib for a radio that has native TR4W support, noting the RIT/XIT limitation.
- Added native **Elecraft KX3** support (Kenwood protocol, 38400 baud).

---

### 4.146.5 (2026-04-11) — NY4I

#### POTA — Full Feature Set

- Park names are now automatically fetched from the POTA API and displayed alongside the park reference as you log QSOs.
- Park references are normalized to standard format (e.g. K-1234) before saving and ADIF export.
- **Multi-park (2fer/3fer/Nfer) support:** enter multiple park references in one exchange and TR4W automatically logs a separate QSO for each park. The status display now correctly shows "3fer", "4fer", etc. based on the actual number of parks.
- **Ctrl+T (Repeat Parks):** new shortcut pre-fills the exchange with your last-logged park references, so a second operator can work the same activation without re-typing anything.
- The POTA menu is now hidden entirely when you're not in a POTA contest (no more grayed-out POTA items cluttering other contests).
- Fixed the QTH field incorrectly showing an RST value.
- Fixed exchange acceptance issues in certain conditions.

#### Radio Control

- Fixed SO2R RIT Up/Down commands — they now correctly go to the active radio instead of always going to Radio 1.
- Fixed FlexRadio RIT getting stuck after the first bump.

---

### 4.146.4 (2026-04-09) — NY4I

#### Bug Fixes

- Fixed **Ctrl+End** not reliably moving the cursor to the band map on the second press. You can now use Ctrl+End consistently to jump to the band map.
- Added default CW memories for POTA: F1 sends a CQ POTA call, F2 sends a full CQ message, and a default QSL message is included.

---

### 4.146.3 (2026-04-08) — N4AF

#### New Contests / Contest Updates

- **Michigan QSO Party:** the District of Columbia (DC) is now a valid multiplier for Michigan stations, effective for the April 2026 event.

#### Bug Fix

- Fixed a YCCC SO2R box issue where CW speed change commands were incorrectly being sent to the SO2R box.

---

### 4.146.2 (2026-04-07) — NY4I

#### YCCC SO2R Box

- Rewrote the serial communication with the YCCC SO2R box so commands no longer block the UI. Commands are now sent on a background thread.
- Added OTRSP support for independent RX antenna control: you can now control RX1/RX2/stereo switching via OTRSP function key commands.

---

### 4.146.1 (2026-04-06) — NY4I

#### FlexRadio 6000 / SmartSDR Improvements

- Fixed the split indicator not clearing when SmartSDR closes a slice.
- Fixed VFO B showing VFO A's frequency when split is disabled.
- Fixed VFO B frequency not being preserved when toggling split on and off.
- The frequency display and radio name now turn an alert color (red by default) when the radio is disconnected or when SmartSDR is running but no receive slice exists. The alert color is configurable via `ALERT COLOR` in your config file.
- Fixed the minus key leaving a stray dash in the call window after toggling split.
- Fixed the split warning in the status display appearing/disappearing at the wrong times.

---

## 4.145.x — March 2026

### 4.145.5 (2026-03-22) — NY4I

#### Icom Network Radio Control

- Fixed both VFOs displaying the wrong mode (showing DATA when plain USB/LSB was set) on the IC-7760 and similar radios.
- Fixed the inactive VFO always being queried as VFO B — now TR4W correctly determines which VFO is active and queries the right one.
- Added the IC-7600, IC-7610, IC-7760, and IC-7850 to the list of radios that support independent Main/Sub band selection queries. IC-7300, IC-705, IC-7100, IC-905 use standard VFO A/B queries only.

#### Bug Fix

- Fixed a blocking startup warning dialog that appeared for users who had old, now-removed HamLib config parameters left in their config file. These old settings are now silently ignored.

---

### 4.145.4 (2026-03-21) — NY4I

#### Icom Network Radio Control

- Fixed the frequency and mode display staying blank after connecting to an Icom radio over the network. Frequency and mode are now queried immediately on connection.
- The frequency display is now blanked when the radio disconnects, so you no longer see stale data.

#### HamLib

- Removed the old rigctld-based HamLib option. All HamLib radio control now goes through the direct DLL interface introduced in the January–February 2026 update, which is faster and more reliable.
- Removed four obsolete config parameters related to the old rigctld path.

---

### 4.145.3 (2026-03-19) — NY4I

#### Icom Network Radio Control

- Outbound CI-V commands are now sent through a queued thread with a minimum delay between commands. This prevents TR4W from flooding the radio's input buffer when polling and user actions overlap — eliminating dropped commands and garbled responses.
- PTT and CW-stop commands are prioritized in the queue so they always go out first.
- TR4W now detects when the network link to an Icom radio has gone silent (no ping for 15 seconds) and automatically disconnects and reconnects. This catches WiFi/network dropouts that UDP connections can't otherwise detect.
- Fixed the CW stop command sent over CI-V network — the wrong value was being sent.

#### Contest Support

- **GridFields contests:** multiplier tracking now correctly recognizes any grid in the same field as already worked, while still storing the full 4-character grid for Cabrillo export.

#### WSJT-X Integration

- When TR4W has no radio connected, it now uses the band and frequency from the WSJT-X ADIF record for logging, instead of leaving it blank. Falls back to the radio frequency only when WSJT-X omits it.
- Missouri QSO Party multi-mode flag fixed.

---

### 4.145.2 (2026-03-16) — NY4I

#### Icom Network Radio Control (Ethernet / WiFi)

This is a major new feature: full native CI-V over Ethernet/WiFi for Icom radios, replacing the previous HamLib/rigctld approach. TR4W now speaks the Icom Remote Utility protocol directly, giving you faster and more reliable rig control without needing any third-party software.

**Supported radios:** IC-705, IC-7100, IC-7300, IC-7300 MK2, IC-7600, IC-7610, IC-7760, IC-7850, IC-905, IC-9700

- Full authentication and session management with the radio.
- Automatic reconnection if the network link drops.
- Frequency, mode, TX, RIT/XIT, and split state are all tracked and displayed correctly.
- CW keying over the network, including speed control (6–48 WPM).
- SO2R supported with separate instances for Radio 1 and Radio 2.
- Alert shown immediately if authentication fails (wrong password, etc.).

**Bug fixes in this release:**
- IC-705: Band Up no longer incorrectly tries to step to 4 meters (not supported on IC-705) — it now steps directly from 6m to 2m.
- Fixed data-mode display flickering caused by polling overwriting the DIGI sub-mode state.
- Fixed the HamLib checkbox being hidden in the CAT dialog when Icom TCP/IP is selected.

---

### 4.145.1 (2026-03-04) — N4AF / NY4I

#### New Contests

- **Colorado QSO Party** — full rules and scoring added.
- **Indiana QSO Party (INQP)** — added.

#### Bug Fix

- Fixed a startup crash on clean Windows installs caused by a missing HamLib runtime file. The correct DLL is now included in the installer.

---

## Radio Factory & Icom Support — January–February 2026

This was a major development period (primarily NY4I) that laid the groundwork for the Icom network support above and made radio control significantly more robust overall.

**What changed for users:**

- **HamLib Direct:** TR4W now links directly to the HamLib DLL (updated to version 4.7.0), giving you access to 200+ radio models without needing to run the rigctld daemon separately. Just select your radio model in the CAT dialog and TR4W handles the rest.
- **Automatic reconnection:** If your radio or network logger disconnects, TR4W now automatically tries to reconnect with exponential backoff (starting at 1 second, up to 30 seconds maximum). You no longer need to restart TR4W after a radio power cycle.
- **Elecraft K4 serial support** uses the same modern code path as the network connection.
- **External logger support (DXKeeper, ACLog, HRD):** the same automatic reconnection logic now applies to external loggers.
- **HamLib updated from 4.6.5 to 4.7.0.**

---

## 4.141.x — January–October 2025

### Contest Online Scoreboard (COSB)

- Fixed COSB integration — TR4W now correctly reads the local `tr4w.ini` configuration for online scoreboard posting.
- Online scoreboard support added.

### Bug Fixes

- Fixed the RadioInfo UDP message so external programs (dashboards, network monitors) receive the correct entry window handle.
- Fixed a spacing issue in sent callsigns — at least one space now always follows your callsign in formatted output.
- Radio polling improvements.

---

## 4.140.x — December 2024

### New Contests

- **9A DX** contest support added.

### Radio Control

- Added native **IC-7760** support (based on IC-7610).
- Fixed CW speed tracking for Kenwood and Elecraft radios.

### Contest Updates

- **Winter Field Day:** changed digital mode logging from DI to DG in Cabrillo export, matching the WFD organizers' updated parser.

---

## 4.139.x — November 2024

### Bug Fixes

- Removed the automatic zone fill from callsign lookup via CTY.DAT (was causing incorrect zone entries in some exchanges).
- Fixed QSY not properly clearing the callsign and exchange windows.
- Fixed a manually entered frequency not clearing after a QSY.

---

## 4.138.x — October–November 2024

### New Contests

- **WAG IE** added.

### Data Updates

- Updated TRMASTER and CTY.DAT data files.

### Bug Fixes

- Several fixes for reported issues.

---

## 4.137.x — August 2024

- **Arizona QSO Party:** updated Cabrillo contest name.
- Updated Indy10 networking library used for SCP file uploads.

---

## 4.136.x — June–August 2024

### New Contests

- **LABRE-DX** contest support added.
- **LABRE** contest support added.
- **Arizona QSO Party** rules updated.

---

## 4.135.x — April–May 2024

### Bug Fixes

- Fixed ADIF export incorrectly setting the SUBMODE field in cases where it doesn't apply.
- Fixed QSO party DX multiplier handling for the Florida QSO Party (FQP) and others.
- Fixed a Cabrillo score posting bug affecting QSO parties.
- Various other reported fixes.

---

## 4.133.x — April 2024

### Bug Fixes

- Fixed the SO2R dual display.

---

## 4.132.x — March–April 2024

### POTA

- Added support for **two-letter POTA park code prefixes** (e.g. US-, VE-, DL-), previously only one-letter prefixes were accepted.

### Bug Fixes

- Fixed multiplier fields that were incorrectly set to zero in contest scoring.
- Fixed "Reset Radio Ports" for networked K4 connections.

---

## 4.131.x — January–March 2024

### New Features

- **Delete QSO over UDP:** TR4W now sends a proper delete notification when you remove a QSO, and a delete-then-re-add when you edit one — keeping external loggers and network partners in sync.
- **External logger selection:** you can now choose your external logger (DXKeeper, ACLog, HRD) from a menu. DXKeeper is fully working; others are in progress.

### Contest Updates

- **DARC-10M** and **OKOM** contest rule updates.

### Bug Fixes

- Fixed ADIF export missing the "my exchange" field.
- Fixed the online scoreboard and UDP score posting.
- Fixed UDP port binding conflict with JTAlert (the UDP port was bound even when WSJT-X integration was turned off).
- Fixed VFO bump up/down for FlexRadio (Flex doesn't support the standard UP/DN commands).
- Fixed UDP contact port — a copy-paste error was overwriting the contact port with the lookup port.
- Fixed FOC Marathon import of FOC number.
- Fixed various N1MM log import issues.

---

## 4.130.x — January 2024

- Band map: stopped dupe checking after a match is found (performance improvement for large spot lists).

---

## 4.129.x — December 2023

- Fixed **9ADX** contest multipliers being set incorrectly.
- Added Croatian DOM file to the installer.

---

## 4.127.x — September–October 2023

### New Contests

- **Pennsylvania QSO Party** rules added.

### Bug Fixes

- Fixed a UDP band reporting issue.
- Various other reported fixes.

---

## 4.126.x — August–September 2023

### Bug Fixes

- Fixed the Icom CI-V address missing from rigctld parameters (was preventing rigctld from connecting to Icom radios).
- Fixed a hesitation when calling a spotted station.
- Various spot display and band map fixes.

---

## 4.125.x — August 2023

### HamLib Support (Major New Feature)

TR4W gained initial HamLib support in this release. HamLib is the same radio control library used by WSJT-X and dozens of other ham radio programs, giving TR4W automatic support for a huge range of transceivers.

- HamLib radio selection added to the CAT dialog, with five new config parameters.
- rigctld launches minimized and closes automatically when TR4W exits.
- Added Ctrl+J help entries for HamLib configuration.

### New Contests

- **YO-DX-HF** contest support added.

### Bug Fixes

- Fixed Alt+M on Yaesu radios.
- Fixed Yaesu serial CW keying.

---

## 4.124.x — July 2023

### Bug Fixes

- Fixed WSJT-X contacts being logged with the wrong mode (showing Data/RTTY instead of FT8/FT4).
- Added an OPERATOR field to the QSO edit dialog (all language versions).
- Fixed a format error in the exchange window change handler.
- The TCP server for WSJT-X radio control can now be turned off in settings.
- Fixed NAQP-RTTY import not setting the STATE field correctly.
- Improved N1MM log import for various contest types.
- Network parameter send safeguards: TR4W won't accidentally overwrite a remote station's configuration.

---

## 4.123.x — May 2023

### POTA Support

- Fixed ADIF file generation for POTA activations.
- Allowed a blank exchange for POTA (uses default RST when no park reference is given).

### Bug Fix

- Restored missing TCP/IP options in the Czech-language radio dialog.

---

## 4.122.x — March 2023

- Added Kenwood and Yaesu radio commands for mode and frequency control.
- Fixed the ESC key to properly stop a playing CW or voice message.
- Fixed Winter Field Day log import and network sync commands.

---

## 4.121.x — January 2023

- Fixed a critical bug where the log file was not closed properly after a UDP command, causing subsequent QSOs not to be saved.

---

## 4.120.x — December 2022

- Added Mexico class M and section MX for contests with Mexican domestic exchanges.
- Fixed Winter Field Day ADIF file naming.
- Fixed grid square detection in certain exchange types.

---

## 4.114.x — August 2022

- Bug fix release.

---

## 4.111.x — May–June 2022

### Improvements

- **Separate UDP ports** for app, contact, radio, and score data — makes integration with Node-RED, dashboards, and external loggers much more flexible.
- Added grid locator to the Cabrillo header.
- Fixed random data appearing in Cabrillo exchange fields.
- Fixed ADIF grid square parsing.
- Added a confirmation dialog after Cabrillo upload (or on error), so you know whether the upload succeeded.
- Updated CTY.DAT and TRMASTER data files.

---

## Earlier History (2014–2022)

TR4W was first committed to GitHub on April 25, 2014 at version 4.30.3 by Howard Hoyt (N4AF). Over the following eight years, N4AF continuously expanded the application with new contests, radio support, and bug fixes. Tom Schaefer (NY4I) joined as a major contributor, bringing significant improvements to radio control, UDP/network integration, WSJT-X support, POTA, external logger connectivity, and code reliability. By 2022, TR4W had grown from a straightforward contest logger into a full-featured application supporting dozens of contests, CW/SSB/digital modes, HamLib, multiple radio protocols, online scoreboards, and POTA activations.

---

## Pre-GitHub History (2009–2012) — UA4WLI

> The following release history predates the GitHub repository. It was recorded by
> Dmitriy Gulyaev (UA4WLI), the original author of TR4W, in a history file bundled with the application.
> Versions span 4.162 through 4.247, covering September 2009 through December 2012.

This era established the foundation of TR4W as a Windows application. UA4WLI developed a rich set of features during these years, including:

- **Contest support** for dozens of events: ARRL Sweepstakes, ARRL RTTY, CQ WPX RTTY, NAQP RTTY, WAE DX, DARC-10M, LZ DX, Black Sea Cup, CW Ops, CWOPEN, YO-DX-HF, NA Sprint RTTY, and many others.
- **Radio control** for a wide range of transceivers: Icom IC-705, IC-781, IC-7200, IC-7410, IC-910H, IC-9700 (predecessor models); Yaesu FT-450, FT-857, FT-897, FT-1000MP, FTDX3000; Elecraft K3; Ten-Tec Orion; and more.
- **Winkeyer** support for CW keying, including speed control, PTT, and all major WK2 commands.
- **Band map and DX cluster**: telnet cluster, skimmer spot support, colored spots (new mult = red, dupe = gray), and a band map popup for tuning the inactive radio.
- **ADIF import/export** with support for many standard fields.
- **EDI format export.**
- **Cabrillo export** for all supported contests.
- **Auto-CQ** in both CW and phone modes.
- **SO2R** with a dual dupe sheet window.
- **Network/multi-op** logging with serial number lockout and operator login.
- **DVK (Digital Voice Keyer)** support.
- **MP3 recording** of audio.
- **PC time synchronization.**
- **Rotator control** via the call window (type a bearing and press Ctrl+P).
- Many UI improvements including custom window colors, grid locator prompting, and S&P counter display.

Key individual releases in this period include version 4.195 (February 2010), which introduced Elecraft K3 support and moved Winkeyer settings into the config file; version 4.229 (August 2010), which added "Possible Calls" lookup using TRMASTER.DTA; version 4.231 (December 2010), which added rotator control and ARRL-10 multipliers; and version 4.245 (May 2012), which renamed the DVP function to DVK and added IC-7410 support.

---

*This changelog was generated from the Git commit history of the [TR4W/TR4W](https://github.com/TR4W/TR4W) repository. Repository: [github.com/TR4W/TR4W](https://github.com/TR4W/TR4W)*
