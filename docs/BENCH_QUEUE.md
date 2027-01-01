# Bench queue — what is waiting for a real run

## Added 2027-01-01 -- CLOCK, PAUSE, A LOG THAT IS NOT SAVED, QTC (issues 416, 1, 340, 388)

- [ ] **Clock off while TR4W runs (416).** Set the computer's clock a minute off: within seconds, or at the hourly check, the status line says so; set right, the line stops. No box after start-up.
- [x] **Log not saved, two stations (340).** Make one station's log read-only while both run: the OTHER station shows "My log is NOT being saved" with the station's letter, and later "is being saved again". Done 2027-01-01 with TR4W on Windows, TR4W on Linux and TR4WServerPy (`multiop-peer`), both ways.
- [ ] **Two monitors (1).** Main window on the second monitor behind other programs; Pause in a TR4W tool window brings it forward with the caret where it was.
- [ ] **WAE, QTC with a station on our own side (388).** From the US, the QTC key with a US call: one status line, and nothing is sent.

## Added 2027-01-01 -- THE COMMONWEALTH CONTEST AND THE UKSMG SUMMER ES CONTEST (issues 359 and 166; contest-factory)

- [ ] **RSGB Commonwealth, New Contest.** A contact typed as `801 HQ` shows HQ in the log's QTH column. The score rises by 30 for the first contact with a VE3 station on a band from a UK call (10 points and the bonus of 20), and by 10 from the fourth.
- [ ] **UKSMG Summer Es, New Contest.** Tick the member box: the dialog asks for a member number, and F2 sends it after the grid square. Not ticked: nothing is sent in its place.
- [ ] **UKSMG, EDI export.** The sponsor asks for an EDI log. Export one: it holds the member numbers sent and received and the claimed score lines. `PExch` is the grid and the member number, as the sponsor's notes say; the sponsor's example has the number alone.

## Added 2027-01-01 -- A LABEL FOR EACH ROTATOR PRESET (issue 462; lcl-ui)

- [ ] **Windows > Rotator, Edit presets**: give one preset a label and a value (`Australia`, `VK`), one a value only, one a very long label. EXPECT: `Australia (VK)`; the value alone; a shortened label with its value whole, and the full text when the mouse rests on it. Make the window larger: more of the long label shows. Press each: it turns to its value. Restart: the labels are still there.
- [ ] **The same window's keys**: Tab goes label, value, label; the number pad types digits and sends no CW; Enter is OK and logs nothing; Escape after typing asks whether to save.
- [ ] **macOS and Linux**: no preset button runs past the right edge of the Rotator window, and OK is the last button of the presets window.

## Added 2026-12-30 -- THE SHIFT KEYS, THE K4'S RIT STEP AND THE SPECTRUM BUTTON (lcl-ui, radio-factory)

- [x] **macOS, K4**: in CQ mode left Shift moves the RIT offset down and right Shift up, 10 Hz a press, with RIT off; in S&P they move the VFO. NY4I, 2026-12-30. Before, both keys sent "RIT down".
- [x] **macOS, radio window made large**: the Spectrum button fills its cell and its caption is inside it. NY4I, 2026-12-30.
- [ ] **Windows and Linux, any radio**: left Shift down and right Shift up, in CQ mode (RIT) and in S&P (VFO). The key is now asked of `uShiftKeys`; only the macOS arm has been run.
- [ ] **K4 on Windows, RIT off**: the Shift keys move the offset shown in the radio window. EXPECT: the same as on the Mac. It sent RU; and RD; before, which a K4 with RIT off did not answer.
- [ ] **Windows and Linux**: the Spectrum button in the radio window is a speed button now. EXPECT: it looks like a button, opens the spectrum, and does not take the keyboard from the call window.

## Added 2026-12-28 -- ENTER AND ESC IN THE ALT-D WINDOW ON LINUX (issue 583; lcl-ui)

- [ ] **Linux, two radio mode.** Alt-D from the keyboard and from a function key, type a call, Enter. EXPECT: the window closes and the box under the score shows the call and "Space bar for" the other radio's band. Esc closes it and that box is empty. Neither key sends CW.
- [ ] **The same with Alt-D on a function key and a call of five characters or more** (issue 584). EXPECT: the window opens once; Space then swaps radios and puts the call in the call window. Every other function key message goes out as before, F1 to F12 with Ctrl and Alt.

## Added 2026-12-28 -- A LARGE RESTOCK NO LONGER STOPS THE KEYBOARD (issue 381; multi-op-network)

- [ ] **Two machines, a log of a few thousand QSOs, a server with no log** (move SERVERLOG.tr4wsrv aside), then connect and accept the send. EXPECT: you can type and log while it goes; one notice with the whole count when the last row has gone; the server holds every QSO once.
- [ ] **The same, and pull the network half way, then reconnect.** EXPECT: what was left is offered or sent again, and the server ends with every QSO once.

## Added 2026-12-28 -- THE TRANSVERTER OFFSET REACHES THE RADIO (issue 345; radio-factory)

- [ ] **A radio with offset 116000000** (a dummy load will do; no transverter is needed): on 28.200 TR4W shows 144200.00 on 2 m; a 2 m spot click tunes 28 MHz; a 20 m spot is refused with "cannot be reached" and nothing else changes: the radio, a typed exchange, split; a contact is logged on 2 m. With the box empty everything is as before.

## Added 2026-12-28 -- THE SUB RECEIVER IS IGNORED, AND TR4W LOGS OUT OF AN ICOM (IC-7110; radio-factory)

- [x] **IC-7110, SUB selected**: it transmits on MAIN; VFO A and B stay MAIN's, a spot click tunes MAIN, and exchanging MAIN and SUB is followed. "those worked" -- NY4I, 2026-12-28.
- [x] **IC-7110, TR4W closed and started again at once**: one session of over three minutes, no drop; Discover while connected left it up. Before, the radio ended the session every 70 to 80 s.
- [x] **IC-7110 held by a killed program**: wfview ended with pskill, TR4W started at once. "Radio busy", one notice, connected on the second try 13 s later; one drop of 1.3 s when wfview's login ran out. Then 5 min 38 s with no drop and no red frequency. NY4I, 2026-12-28.
- [ ] **The same on another network Icom**, and with the other program still running. EXPECT: "Radio not ready" (it said "Radio busy" before), a try at most every 5 s, one notice in all.
- [ ] **IC-9700, satellite mode OFF, first**: frequency and mode come up at once after connecting. They now wait for the radio's answer about satellite mode ($16 $5A), so without that answer there would be none.
- [ ] **IC-9700, satellite mode on**: EXPECT one notice, and the frequency empty within a second; a spot click changes nothing; Alt-B and the mode key change the band and mode in TR4W and they stay; a contact is logged with those and without the old frequency; off again, both VFOs are read. Also start TR4W with it on.
- [ ] **IC-9700, SUB selected**: the same, and which band transmits. It is taken to be MAIN; not measured.
- [ ] **Any other network Icom (IC-7610, IC-7760, IC-9700, IC-705)**: close TR4W, start it at once, leave it three minutes. EXPECT: no drop.

## Added 2026-12-27 -- AN ICOM ON A WIFI LINK THAT DROPS PACKETS (radio-factory)

- [x] **IC-7110, network over WiFi**: connects in under a second, and connects again by itself after a dropout. NY4I, 2026-12-27.
- [ ] **The same radio on a better access point**: EXPECT few or no "no answer yet" lines and no red frequency. Look for a login that is accepted, sends no CI-V data and is then ended by the radio: seen once, cause unknown.

## Added 2026-12-27 -- AN ICOM IN SPLIT, ITS FILTER, THE SHIFT KEYS (IC-7110; radio-factory)

- [x] **IC-7110, serial**: VFO A keeps its mode and frequency while transmitting in split, the warning for a VFO B not in CW, the filter chosen in the radio's settings (FIL3), the Shift keys. "all work" and "FIL3 works" -- NY4I, 2026-12-27.
- [ ] **IC-7610, IC-7760 and IC-7100, split, VFO B in another mode**: send a CW message. EXPECT: VFO A's box never shows B's mode or frequency. They share the code; what they push at key-down is not measured.

## Added 2026-12-27 -- THE EXCHANGE CORRECTED IN EDIT QSO (issue 580; contest-scoring, lcl-ui)

- [x] **The window on NY4I's screen**: the exchange box, the gray boxes. "all work" -- 2026-12-27.
- [ ] **GUI suite**: the case `edit-qso-571` was written for the State box, which is gray now when the exchange gives it. It is to be rewritten to correct the exchange, then run.

## Added 2026-12-24 -- THE WINKEYER'S OWN SIDETONE (issue 560; cw-keying)

- [x] **A keyer with no sidetone chosen.** Done by NY4I the same evening on a WinKeyer 3, version 31: 500 Hz set in WK3Tools, read as 500 Hz (288 bytes), shown as "Keyer's own: 500 Hz", heard. Unplugged at start: a gray WK. Unplugged in use: gray WK and the notice. Plugged in, also after a start without it: connected by itself, and CW went out.
- [ ] **Choose another and save**: that one is heard, and it is still there after a restart. TR4W does not read the keyer's memory again.
- [ ] **A WinKeyer 2**, if there is one: opens as before, 800 Hz when none is chosen.
- [x] **On macOS** (Intel, 15.8.3): done by NY4I, 2026-12-25, a WinKeyer 3 on /dev/cu.usbserial-*, no driver installed. The Test button, its own numbers, CW, Escape, the pot; unplugged: a gray WK and the notice; plugged in: connected by itself.
- [x] **The same unplugging on Linux** (Debian 13, x86_64): done by NY4I, 2026-12-30, with the build of issue 565. A WinKeyer 3 and a K4/0's USB serial port, each pulled out and put back while TR4W ran: both connected by themselves, the WinKeyer 2 seconds and the radio 4 seconds after Linux saw them again. The same day, unplugged in software, the WinKeyer came back as ttyUSB0 instead of ttyUSB3 and TR4W followed it. A virtual machine passes on only the USB sockets it was given: in another one, Linux itself sees no adapter.
- [ ] **Unplugging on the Raspberry Pi**, the same way. **On Linux, still to do:** unplug, restart TR4W, plug in; and a rotator.
- [ ] **A keyer whose pot is being turned while it opens.** Save, then Activate at once, turning the pot. EXPECT: WK3 v31 again, never a gray WK. (The bytes are pinned by `uTestWinKeyWire`; the double open was not repeated on the keyer.)

## Added 2026-12-25 -- THE YCCC KEYER WITH A RADIO ON THE BOX (issue 547; cw-keying)

Run with the box alone: messages, the pot, Page Up and Down, Escape, a radio swap, unplugging. Still to do:

- [ ] **The paddle in the middle of a message**, by ear: does it stop as fast as Escape, or as a real WinKeyer? And the first
  dit or dah of the paddle: is it whole? TR4W now sends the box an abort when it reports the paddle.
- [ ] **A message for the inactive radio, without a swap**: it is keyed there, and the box goes back to the active radio.
- [ ] **The TX switch of the box on the other radio**, then a message: nothing is sent, and the notice line says why.
- [ ] **PTT**: it is held for the whole message on the radio that is keyed, and drops at the end and at Escape.
- [ ] **Weight and speed by ear**: TR4W's normal weight is the box's 128 (NY4I's stood at 32).

## Added 2026-12-24 -- THE YCCC BOX STARTS IN THE SAVED STEREO STATE (issue 487; cw-keying)

- [ ] **STEREO PIN HIGH on, then start TR4W** with a YCCC box: both radios are heard at once from the start. (Read from the code: a radio swap switches stereo off in the box, as it did before.)

## Added 2026-12-24 -- A DEFAULT EXCHANGE IN EVERY QSO PARTY (issue 557; contest-factory)

- [ ] **On the air or side tone**, a new log each: Texas in state keys `5NN ANDE`; Virginia and Pennsylvania the serial number and the county, or the state (Pennsylvania: the section); Idaho `5NN` and the county or state; Arizona in state now has the report too. An existing log keeps the messages stored in it. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe a3468606: the eight logs named here have the message, keep what was sent in the contact, and `tr4w.log` says it was keyed (the serial number as 001). Nobody heard it.

## Added 2026-12-24 -- EACH RADIO KEYED BY ITS OWN CW OUTPUT; WINKEYER KEY PORTS (issue 550; cw-keying)

- [x] **WinKeyer on radio 1, DTR on radio 2**: F1 and `{INACTIVE}`, both ways round, the method box, Escape. "that all looks good" -- NY4I, 2026-12-24, Windows, two K4s. The log also has CAT on radio 1 with DTR on radio 2.
- [ ] **Key port 2 of a WinKeyer.** Both radios on one WinKeyer, port 1 and port 2: each message on its own radio; then the two ports exchanged in the keyer's settings. (The port on NY4I's unit is shorted.)
- [ ] **WinKeyer on one radio and CAT on the other**, both ways round: F1, `{INACTIVE}`, Escape in the middle, and each radio at its own speed.
- [ ] **PTT.** Radio 2 by DTR with RTS = PTT, WinKeyer on radio 1: RTS goes up and down with a message on radio 2, and nothing is left on.

## Added 2026-12-24 -- THE WINKEYER'S SPEED POT, AND A KEYER THAT DOES NOT ANSWER (issue 551; cw-keying)

- [x] **Pot turned between and during messages; messages interrupted.** "no issues with winkeyer. The speed display when I turned the pot was much smoother" and "interrupting messages works fine" -- NY4I, 2026-12-24, WK3 v31.
- [ ] **If "The WinKeyer is not responding" ever shows**: wait three seconds, keep `tr4w.log`, note the time. The cause of the silence is not known.
- [ ] **A speed set by hand, then the pot.** Set a speed from the keyboard, send, turn the pot: it takes over again.

## Added 2026-12-24 -- SELF-SPOTTING IN THE RAC CONTESTS (issue 188; dx-cluster)

- [ ] **The refusal by category.** In a RAC Winter log, Control > Self-spot with the category not assisted: it is refused, and the notice fits the status line. Assisted, on a live cluster in CQ mode: a real spot goes out.

## Added 2026-12-23 -- THE TX BOX IN EACH RADIO WINDOW, AND TOOLTIPS (issue 549; lcl-ui)

- [x] **The TX boxes, two K4s keyed by DTR.** "tx boxes are good" -- NY4I, 2026-12-23, Windows. The log: the active radio keyed with nothing inhibited, then the inactive one keyed while in TX test mode (INH).
- [ ] **Radio 2 transmitting while it is the inactive radio, not in TX test.** Its window alone turns red, and the main window's box says TX on yellow.
- [ ] **Alt-R while transmitting.** The main window's box keeps the color of the radio that transmits.
- [ ] **Tooltips.** Point at each box at the bottom of the main window and at the TX box in a radio window: each says what it is. In S&P the mode box says "Search & pounce mode", with one &.

## Added 2026-12-23 -- MESSAGES FOR THE INACTIVE RADIO: {INACTIVE} AND {INACTIVE_SWAP} (issue 545; cw-keying)

Tested with stand-in radios only. Two real radios, two radio mode on, both in CW, low power. After each press look at which radio transmits, which is active, CQ or S&P, and the call and exchange boxes.

- [ ] **Each row of "Messages for two radios"** in the user guide (station/cw-messages.md), put on spare keys.
- [ ] **By keyer.** CW by CAT, a WinKeyer and a DTR/RTS keyer key the other radio (issues 546 and 550). Read from the code, a YCCC box still keys the radio it was last switched to.
- [ ] **`{INACTIVE_SWAP}CQ \`, then a call.** Type it while the CQ goes out, and after it ended, then Enter; once with auto-send on. Reading the code, auto-send after the CQ has ended may swap twice.
- [ ] **The two radios in different modes** (one CW, one SSB): `{INACTIVE}` takes the other radio's mode for the message. Does the main window go back to the active radio's mode?
- [ ] **Two radio mode off**: the key sends nothing on either radio, a CW message going out goes on, and the notice is readable to its end on the status line. Start Auto-CQ on such a key: it does not start.
- [ ] **An old message** with `<01>` in Alt-P: it now shows `{INACTIVE}`. List of commands offers INACTIVE and INACTIVE_SWAP, and no `<05>`.

## Added 2026-12-23 -- PTT IS DROPPED BY WHAT RAISED IT (issue 547; cw-keying). NEVER RUN ON A RADIO

**The transmitter on a dummy load, low power, and a hand on its power switch.** One radio, keyer port with DTR = CW and RTS = PTT, PTT ENABLE and PTT VIA COMMANDS both on.

- [ ] **The mode changes during a message.** Start a long CW message and turn the radio to USB by hand while it is sent. When the message ends the radio goes back to receive, and stays there. Before, RTS stayed on. The log has `[PTT] ... was dropped after a change` only if something was left to drop. (Some radios refuse a mode change while transmitting; then switch PTT VIA COMMANDS or PTT ENABLE instead.)
- [ ] **The same, and Escape** in the middle: CW and PTT stop at once.
- [ ] **CW switched off (Alt-K) and Reset Radio Ports** in the middle of a message: back to receive.
- [ ] **A voice message with PTT VIA COMMANDS**: transmits, and is back in receive at its end. Again with PTT VIA COMMANDS switched off while it plays. **Again on a radio whose CW output is CAT, an Icom above all**: it is expected to have stayed in transmit before this change.
- [ ] **Ordinary use is as before**: F1 in CW, a voice message, Ctrl-PTT on and off, WSJT-X transmit and receive, TXON and TXOFF. No click or flash of transmit that was not there.
- [ ] **Two radios**: a voice message on radio 1, Alt-R while it plays: radio 1 is back in receive at its end. The same with TXON, Alt-R, TXOFF.

## Added 2026-12-23 -- TWO RADIOS BY DTR: A MESSAGE FOR THE INACTIVE RADIO (issue 546; cw-keying). NEVER RUN ON A RADIO

**Both transmitters on dummy loads, low power, before anything else.** Radio 1 and radio 2 each with its own keyer port, DTR = CW and RTS = PTT, two radio mode on, no WinKeyer. Know how to switch each radio off by hand.

- [ ] **The other radio, and only it.** Radio 1 active. Send a function key whose message starts with the inactive-radio mark (Ctrl-A). Radio 2 transmits, radio 1 does not. The CW method cell and, with the log level at TRACE, the line `CPU keyer run on <name>` name radio 2. An ordinary function key next: radio 1. Alt-R, and the same two again: the other way round.
- [ ] **One after the other.** Start a long message on radio 1 and, while it is sent, press the function key for radio 2. Radio 1 stops and is back in receive, then radio 2 starts. Never both. The same from radio 2 to radio 1. How long is the pause (it is what is left of one element), and does the window feel stuck?
- [ ] **Escape** in the middle of a message on radio 2: key and PTT go down on radio 2 at once. Again with radio 1 in SSB. Again with Alt-R instead of Escape, and with Reset Radio Ports, a change of station profile, and closing TR4W in the middle of a message.
- [ ] **A radio that cannot be keyed.** Take radio 2's keyer port out of its settings (or pull its cable before the start) and send it a message: nothing is keyed on either radio, and the notice line says `CW not sent: <name> cannot be keyed`, once per message.
- [ ] **Speed and weight.** Different speeds on the two radios: each message at its own radio's speed. With CW SPEED SYNC on for radio 1, radio 1 keeps its own speed (issue 550).
- [ ] **A keyer on the CAT port** (DTR and RTS of the port the radio is polled on), as radio 2: the first two items again, and radio 2's frequency keeps following while it is keyed.
- [ ] **Typed text after a message for radio 2**: auto-send of a callsign, the CW window and a QTC go to radio 1.
- [ ] **One radio, two radio mode off**: F1, a chain of messages, Escape, auto-CQ, auto-send: as before.

## Added 2026-12-23 -- A TCI SERVER THAT CLOSES THE CONNECTION WITH A REASON (issue 539; tci-interface, radio-factory)

- [ ] **A real TCI server with no radio session, then start one.** Radio set to TCI at that server. Expected: Radio panel status `Closed by server`, ONE notice `<radio>: the server closed the connection: <its text>` with a beep, ONE Warn in `tr4w.log` naming the reason, and the tries spaced 2, 4, 8, then 15 s apart (not one a second, not one "connected" line each). Then start a session on the server: within 15 s the radio connects, the status clears, `tr4w.log` says the server now accepts the connection with the count of refused tries, and a normal drop in the middle of a session still retries at 1 s. Unit-pinned on loopback (`uTestTCIRefusal`) and by `tools/tcimock` (`refuse 1008 no active session`); NOT SEEN ON SCREEN, so also check that `Closed by server` fits the status panel.

## Added 2026-12-23 -- band map: "Tune inactive radio to <call>" and the renamed switch (issue 544; dx-cluster, lcl-ui). BUILT, NEVER RUN ON TWO REAL RADIOS

- [ ] **The item, switch off and on.** Two radios connected, two radio mode on. Right-click a spot: "Tune inactive radio to <call>" sits above "Double-click tunes the inactive radio". Choose it with the switch OFF and then ON, and with BAND MAP SO2R DISPLAY on, once with the spot on the active radio's band: the INACTIVE radio goes to the spot every time; the active radio does not move; whatever is typed in the call and exchange fields stays; the mode stays CQ; Alt-D shows the call and, for a dupe, says so on the inactive radio's band. The switch's check mark and its stored value (QSY INACTIVE RADIO) are as they were.
- [ ] **Grayed, and the lockout.** The item is gray with two radio mode off, with a radio that has no frequency, on a CQ or NEW marker, and with no spot under the pointer. With IN BAND LOCKOUT on and both radios connected, a spot on the band the active radio is on is refused with the usual notice and the inactive radio does not move, from the item AND from a double-click with the switch on (a double-click was never refused before: see dx-cluster.md).
- [ ] **A double-click with the switch on** still tunes the inactive radio, loads the Alt-D call and keeps CQ; the exchange the operator had typed is no longer cleared by it.

## Added 2026-12-23 -- TWO RADIO MODE IS THE STATION PROFILE'S (issue 538; settings-config)

- [ ] **On a station with two radios and two profiles.** First start on the present settings file: Alt-R does what it did before, and "SO2R enabled" of the profile in use agrees with Preferences > Operating > Two Radio Mode. Tick either box: the other follows at once; Save: Alt-R works, and the radios were not disconnected. Activate a profile with the box clear while radio 2 is active: radio 1 becomes active and Alt-R says where the setting is. Activate the first profile again: Alt-R works. On radio 2, clear either box and Save: radio 1 becomes active, its frequency and mode on the main window, and no radio disconnects. Restart: as left. The same text is shown for SWAPRADIOS in a message, and it fits the status line.

## Added 2026-12-23 -- LINUX: TR4W'S COLORS ON A DARK DESKTOP (issue 408; lcl-ui)

Photographed on a virtual display with a dark theme written for it. Not seen on a desktop.

- [ ] **Linux Mint, a dark theme** (System Settings > Themes, for example Mint-Y-Dark), then start TR4W: main window, log grid, radio windows, function keys, DX cluster, band map with spots. No black text on gray, no white boxes. `tr4w.log` says "TR4W starts with its dark colors".
- [ ] **A light theme**, start again: exactly as before.
- [ ] **Entry fields**: the call and exchange boxes are the same dark gray from the start as after Escape and a change between CQ and S&P; in S&P the exchange box is dark green. The text cursor can be seen in them.
- [ ] **Preferences > Colors**: "In Dark (macOS/Linux)" after Sample, on both kinds of theme. Sample looks light on a dark desktop too. With a long color name such as LIGHT MAGENTA in Text or Background, the second sample is partly cut there until a column is dragged narrower. Is that acceptable?
- [ ] **A color of your own** on a dark desktop: it is kept, and the text on it reads.
- [ ] **Switch the theme while TR4W runs**: buttons and menus are expected to turn at once, TR4W's own colors at the next start (read from the code, not tried). Is that good enough?
- [ ] **Raspberry Pi desktop, dark**: the same look.

## Added 2026-12-23 -- THE OPEN LOG KEEPS ITS EXCHANGE (issue 535; settings-config)

- [x] **ARRL 160 log open, MY COUNTRY clear and a US callsign that is the station's own** (not one New Contest stated for this log). In Preferences > Station change the callsign to a DX one and Save: ONE box names Callsign, says the log keeps its exchange, and says to close TR4W and start it again. Save again: nothing. Put the callsign back and Save: nothing. Change it to the DX one, restart on the log: the DX exchange is in use and the contacts already logged are as they were. The Setup Wizard's result page says the same after the same change. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe 68063e55: the boxes, the silence on a second Save and on going back, the restart both ways and the wizard are as said. NOT RIGHT then: the log did not keep its exchange for what it TAKES (`599 DL` from a German station was refused straight after the change). NY4I, 2026-12-24: it must. Fixed that day; to be run again. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe a3468606: right in every part. `599 DL` is taken until the restart and, the other way round, refused until it; the contact after the change records the new station (DL).

## Added 2026-12-23 -- PARKS OF THIS LOG (issue 524; lcl-ui)

Tools > This contest's values, in a POTA log. The rules are unit tested; the windows were only drawn off the screen.

- [x] **The "..." buttons**: one at the end of the Park cell and one at the end of the State cell, there before the cell is clicked. Both open "Parks of this log" with the parks and the state the grid shows. Make the window narrow and scroll the grid sideways: each button goes and comes with its cell. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe 68063e55.
- [x] **Type in the Park cell**, then press its button without leaving the cell: the picker has what you typed. What is no park stands in the Add box. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe 68063e55.
- [x] **Choose a park of another state, OK**: both cells change, "Follow the station" is cleared on the State row, and nothing is saved until OK in This contest's values, which asks as before. Cancel or Escape changes neither cell. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe 68063e55.
- [x] **The list of matches**: type part of a name: eight rows show under the box. Choosing one fills the box; Enter or Add adds it; Enter with the box empty is OK. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe 68063e55.
- [x] **Remove every park, OK**: the Park cell is empty and the State cell is as it was. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe 68063e55.
- [x] **New Contest, POTA, Activator**: as before. Its state row and its note now come from the same code. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe 68063e55 (the cases parks-list, -create, -state, -prefill and park-setup).
- [ ] **Linux and macOS**: the buttons stand over the grid, the state row is between the chosen parks and the search, and at 150% nothing is cut.

## Added 2026-12-23 -- WHAT A DX STATION SENDS IN A QSO PARTY (issue 481; contest-factory, cw-keying)

- [ ] **We are the DX station**: a German call, New Contest, Texas QSO Party. The CQ and S&P exchanges in Alt-P hold `5NN {MY_DXCC_PREFIX}`. On CW the radio or side tone sends `5NN DL`. Change the callsign to a Puerto Rico one: it sends `KP4`, with the message untouched. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe 68063e55: the Texas log could not be created, TR4W crashed (issue 555). With exe a8bc3c53 the same day it is created, holds both messages, and keys DL and then KP4 after a change in Preferences. A Florida log: the messages, `5NN DL` and `5NN KP4` keyed, by `tr4w.log`; nobody heard it.
- [x] **The macro in the list**: Alt-P, List of commands: `MY_DXCC_PREFIX` is there, and choosing it puts `{MY_DXCC_PREFIX}` in the message. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe 68063e55.
- [x] **We are in the state**: a Texas station works DL1ABC. Erase the prefilled `DL`, type `599 DX`, Enter: the log shows `DL`. `599 F` is logged as `F`; `599 ZZZ` is refused and says what a DX station sends. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe 68063e55. The log holds the received exchange as the sent one there (issue 557).
- [x] **California, in state**: `123 DX`, `123 DL` and `123` from DL1ABC are all taken; `123 ZZZ` is refused. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe 68063e55.
- [x] **Virginia, in state**: `12 DX` and `12` from DL1ABC are taken; `12 DL` is refused. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe 68063e55. The log holds the received exchange as the sent one there (issue 557).

## Added 2026-12-23 -- STEREO PIN AT START-UP ON A YCCC BOX (issue 487; cw-keying)

- [ ] **Needs a YCCC box; NY4I has one to set up, no date.** Save STEREO PIN HIGH on, restart TR4W, and look at the box before touching the setting: is the pin high? Then off, restart: is it low? Reading the code, the box may be told only when the setting changes later.

## Added 2026-12-23 -- macOS: CLOSING A WINDOW STRAIGHT AFTER IT OPENS (lcl-ui)

- [ ] **On a Mac with scroll bars always shown** (System Settings > Appearance): open and close Preferences, New Contest, Log Search and the radio editor quickly, a few times each. EXPECT no error box and no exit. The cause was found and fixed with the unit tests only.

## Added 2026-12-23 -- FOUR SETTINGS THAT DID NOTHING (issue 528; settings-config, integrations)

- [ ] **ALERT COLOR**: choose another one in Preferences > Colors and Save: a disconnected radio's name on the main window changes at once. Restart: it is kept, and New Contest's refusal box and frame are in it too. Is white or black text on it readable? -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59: a disconnected radio's name changes at Save and is kept after a restart. New Contest's refusal box in that color, and whether text on it is readable, were not judged.
- [x] **AUTO QSO NUMBER DECREMENT**: switch it: the star before the QSO number comes and goes at Save. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59.
- [ ] **N1MM log listener**: with JTDX or JTAlert, tick the box and Save: a QSO it logs arrives with no restart. Another Save of something else does not disconnect it. An address that is not this computer's is named on the status line. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59: the listener opens, moves and closes at Save, another Save keeps the link, and an address that is not this computer's is named. JTDX or JTAlert itself, and a logged QSO, were not tried.
- [x] **Band map colors**: change one with the band map open and no new spots coming in: the map is redrawn at Save. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe 68063e55: two changes.

## Added 2026-12-23 -- SETTINGS THAT NOW APPLY AT SAVE (issue 487; settings-config, integrations)

- [ ] **WSJT-X port**: WSJT-X running and its box green. Change the Broadcast port in Preferences and Save, then the UDP port in WSJT-X: the box goes red at Save and green again at WSJT-X's next heartbeat, with no restart. Decodes and logged QSOs arrive. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59 with test datagrams: red at Save, green at the next heartbeat on the new port. WSJT-X itself, decodes and logged QSOs were not tried.
- [x] **WSJT-X on and off**: untick "Exchange data with WSJT-X", Save: the box goes. Tick it, Save: the box is back and WSJT-X is heard, with no restart. This never worked before; it always needed a restart. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59 with test datagrams.
- [x] **A port another program holds**: Save it: the status line names the port, and nothing listens until a port that can be opened is saved. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59.
- [x] **QTC ENABLE**: in a WAE log, change it in Preferences: the log's QTC column goes and comes back at once. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59.
- [ ] **CODE SPEED in a contest's .cfg**: open that contest's log with the .cfg gone: CW starts at the .cfg's speed.
- [x] **Both zones (issue 530)**: with an ITU-zone contest open and no zone typed, Preferences > Station shows CQ 5 and ITU 8 for NY4I, and so does "Station default" in Tools > This contest's values. Change the callsign: both follow. Type a CQ zone, save, empty the box and leave it: the country file's is back. -- GUI suite, Windows VM at 96 DPI, 2026-12-23, exe 53247fe0: Preferences > Station shows 5 and 8 as opened, CW Open log, and looking stores no zone. The rest was not tried. GUI suite, exe b83bba59, 2026-12-24: all of it, with a CW Open and with a CQ WW log.
- [x] **Nothing before Save (issue 529)**: Preferences, type 35 in Code speed, then tick SO2R in Station Profile: the speed on the main window does not change. Cancel, No: it is still the old one, and Preferences opened again shows the old one. Once more with Save: the speed changes, once (with CW SPEED SYNC the radio too). -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59. CW SPEED SYNC was not tried (no radio).
- [x] **Country cleared (issue 533)**: Preferences > Station, type DL in Country, Save, empty the box, Save: the box shows K again. After a restart it still follows the callsign. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59.
- [x] **A refused value (issue 532)**: Preferences > Network, type letters in the port, change something on another page too, Save: one box names SERVER PORT and what you typed, the window stays open on that page with the text still there, and the other change is saved. Correct it, Save: no box. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59: SERVER PORT, WSJT-X BROADCAST PORT, BAND MAP DECAY TIME and BACKUP LOG FREQUENCY.
- [x] **Log level (issue 529)**: choose another level: `tr4w.log` changes only after Save. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59.
- [x] **Another station profile (issue 529)**: type something on another page, then choose another profile: what you typed is still there. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59.

## Added 2026-12-23 -- A PARK THE LIST DOES NOT HOLD (issue 516; lcl-ui)

- [x] **New Contest, Activator**: add `IS-2710`. EXPECT the pale yellow note with the sign, naming IS-2710, for as long as it is in the list; OK still works. Remove it: the usual tip again. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59.
- [x] **Tools > This contest's values, Park row** of a POTA log: type `US-3791,US-0663,IS-2710`. EXPECT a pale yellow line under the grid naming IS-2710; OK still works. It shows on opening too. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59.

## Added 2026-12-23 -- THE DXLAB LINK ON ITS OWN THREAD (issue 252) AND CLEARING tr4w.log (issue 523; integrations)

- [x] **Start with SpotCollector enabled**: the main window appears at once, also while another program is not responding. `tr4w.log` still has the two `DdeConnect took` lines. -- NY4I, 2026-12-23, Windows.
- [ ] **DXLab SpotCollector**: double-click a spot; the call goes into the call window and the exchange is cleared first. Tested only with a stand-in for SpotCollector.
- [x] **Clear the log**: Preferences > Logging > Open log file, delete everything, save, keep using TR4W. The next lines start the file; no blanks before them. -- NY4I, 2026-12-23, Windows.

## Added 2026-12-23 -- FUNCTION KEY COLORS, AND "IN DARK" ON THE COLORS PAGE (issue 408; lcl-ui)

Seen as pictures only, drawn on Windows. The Mac column has not been built on a Mac.

- [ ] **Function keys** (any platform): Preferences > Colors, the last two rows. Change one color with the function key window open and Save: the keys change at once. Restart: kept. Back to BLACK on WHITE and BLACK on YELLOW: exactly as before.
- [ ] **In Dark** (Mac, Linux): a second sample after Sample; no sideways scroll bar and no cut text as the window opens. It follows a color while the list is open.
- [ ] **It tells the truth** (Mac): switch to Dark; the main window and the keys look like In Dark, and Sample still looks like Light, the BTNFACE rows included.
- [ ] **Drag Sample wider** (Mac), close, reopen: kept.

## Added 2026-12-23 -- macOS: TR4W'S OWN COLORS IN DARK (issue 408 step 2; lcl-ui)

Photographed on mac-ci with a practice log; no radio, no spots, nothing typed.

- [x] **Is it pleasant?** Preferences > Appearance > Dark. Main window, radio window, function keys, DX Cluster, band map. -- NY4I, 2026-12-23, on a Mac. Good enough to merge.
- [ ] **In use**: type a new multiplier and a dupe: MULT is amber, QSO B4 red, the needs strips dark with amber bands. S&P: the exchange box is dark green.
- [ ] **Spots coming in**: the band map's flags (M, S, D), a selected spot, the outline at the radio's frequency; the cluster's red, orange and gray lines.
- [x] **Two radios**: the active one's window is dark teal, the other gray. Is the teal enough? -- NY4I, 2026-12-23, on a Mac. Yes.
- [ ] **Switch Dark to Light and back in Preferences** with every window open: all follow at Save, and nothing keeps the old color.
- [ ] **System, and switch the Mac while TR4W runs**: everything follows within a second or two. Not tested at all.
- [ ] **A color of your own** (Preferences > Colors), in Dark: it is kept, and the text on it reads.
- [ ] **Remaining multipliers**: a worked one is gray in Dark, not the white block the Light rule would give. Right?

## Added 2026-12-23 -- macOS: LIGHT OR DARK MODE (issue 408 step 1; lcl-ui)

Needs a Mac build.

- [ ] **It compiles and starts** on Intel (`uMacAppearance.pas`; Apple silicon does, 2026-12-23).
- [ ] **Mac set to Dark, fresh settings**: the New Contest dialog, its lists and the main window open light, with no dark flash first.
- [ ] **Preferences > Appearance, "Light or dark mode"** is under "Show time left in contest" and can be searched. Dark, then Save: open windows change at once, the Preferences window included; Light changes them back.
- [ ] **Dark, then restart**: New Contest itself opens dark. **System** follows the Mac at start.
- [ ] **Windows and Linux**: no such row. Windows looks as it did; Linux goes with the desktop.

## Added 2026-12-22 -- WHAT NY4I FOUND IN 5.1.25: CLUSTERS, SEARCHABLE LISTS, PARKS (issues 514, 515, 516, 517, 519, 521, 522; lcl-ui)

- [x] **Clusters (514)**: Preferences > DX Cluster: Add a second cluster and type the first one's name over the one it was given: one row keeps the mark, the name is refused beside the box, and Save goes back to it. A cluster with a password, renamed and saved, still logs in after a restart. -- NY4I, 2026-12-23, Windows.
- [x] **Searchable lists (519)**: the Server box there (`dx`, then a name of your own) and Radio type in the radio editor and in the setup wizard (`890`): arrows, Enter, Escape, Tab, mouse, wheel, the arrow button. -- NY4I, 2026-12-23, Windows.
- [ ] **All other drop-downs (519, second stage)**: search in each of Edit QSO (band `15`, mode `psk`), the radio, keyer and logger editors, the setup wizard, Change Common Values, Log Search (band, mode), New Contest's county list, and the Preferences pages. Escape closes the list and not the window; Enter in Log Search's list chooses and logs nothing; leaving without a choice changes nothing and does not ask to save.
- [ ] **A list at the bottom of a small window** opens upwards; at 150% scaling its rows are whole.
- [x] **GUI scripts (519)**: every script drives the searchable drop-downs through `tools/gui_test/search_box.py`; the cases that use them were run on the Windows test VM, 2026-12-23. Changed but not run: `radio_workflow.py` (needs a live K4) and `wizard-keyer` (a live WinKeyer). `parks-list` is ported too and passes, exe 7e5b9346.
- [ ] **A screen reader names every drop-down (519)**: Preferences > Station, Continent, with Narrator: "Continent". Then one each in Edit QSO, the radio editor and New Contest. Off Windows nothing is named yet; the widget sets offer no way. -- GUI suite, Windows VM at 96 DPI, 2026-12-23, exe 7e5b9346: UI Automation reads "Continent" on opening, after a change of page and after reopening. Narrator itself and the other windows were not tried.
- [ ] **Preferences > External logger (527)**: the grid ends inside the page and Connection shows whole, with no logger and with several. On Appearance the two gray hints end inside the page too. -- GUI suite, Windows VM at 96 DPI, 2026-12-23, exe 7e5b9346: seen with no logger, and both hints on Appearance. Several loggers were not judged. Exe 53247fe0, the same day: with no logger the row draws no button and no check box.
- [ ] **Log Search (526)**: `K6R`, band 20, then `K1` typed over it: Band goes back to All and the K1 on 80 is listed; the same with Mode. The line under the list shows the whole count, also after resizing. -- GUI suite, Windows VM at 96 DPI, 2026-12-23, exe 7e5b9346: the Band half is seen, and the count as opened. Mode and resizing were not tried.
- [ ] **Setup Wizard, CQ zone (525)**: open a log of a contest that uses ITU zones (CW Open), then Tools > Setup Wizard: CQ zone 5 and ITU zone 8 for NY4I, as opened and after the callsign is typed again. -- GUI suite, Windows VM at 96 DPI, 2026-12-23, exe 7e5b9346: 5 and 8 once the callsign is typed. AS OPENED, on a station with no zone of its own, the box still shows 8 (issue 530). Exe 53247fe0, the same day: 5 and 8 as opened too. With NO callsign stored the CQ zone box still opens with the contest's 8, until a callsign is typed.
- [ ] **New Contest, Activator, at 150% scaling (516)**: search `honeymoon`: the matches drop down over the fields below, whole rows, no sideways bar.
- [x] **Choosing a park waits for Add (516, 2026-12-23)**: click a match, or press Enter on one: it stands in the box and nothing is added. Add, or Enter again, adds it. OK with a park still in the box adds it first. -- NY4I, 2026-12-23, Windows.
- [x] **New Contest (517)**: one park in several states (US-3791): pale yellow with the sign, no frame. Add a park that shares no state with it: red box, white text, framed state. Remove it: pale yellow at once. With another Alert Color, from File > Open Log. -- NY4I, 2026-12-23, Windows.
- [x] **POTA exchange (515)**: `1880 4345`: the line names the second park; Left and Home go back to the first. Point at each number in the box, and at each park of a two-line Park cell in the log. -- NY4I, 2026-12-23, Windows.
- [x] **Port lists (521)**: at 150% scaling, the setup wizard's Keyer output port and the radio editor's: is the open list as wide as its longest line? -- NY4I, 2026-12-23, Windows.
- [x] **Italian main window (522)**: "Tutti:" beside the multiplier bands, clear of the first band. Does it read naturally to an Italian operator? -- NY4I, 2026-12-23, Windows.
- [ ] **Linux and Mac**: all of the lists above. They are drawn by the LCL, and were only run on Windows.

## Added 2026-12-22 -- POTA: Ctrl-T REPEATS THE CONTACT AS CORRECTED (issue 510; log-database)

- [x] **Edit, then Ctrl-T**: log a contact with two parks, correct one in Edit QSO, press Ctrl-T: the corrected parks are filled in. The same for a corrected state. -- NY4I, 2026-12-23, Windows.
- [ ] **Delete, then Ctrl-T**: delete the last contact (Alt-Y), press Ctrl-T: the status line says it has been deleted, and the exchange box is unchanged.

## Added 2026-12-22 -- A REFUSED EXCHANGE ALWAYS SAYS WHY (issue 509; contest-scoring)

- [x] **Sweepstakes**: `59A DP1 80` and `59A DX 80` name the section ("Invalid ARRL Section (DP1 not in arrlsect.dom)") with the cursor right after it; `A 92 WCF` says the serial is missing. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59, with Enter and with Ctrl-Enter.
- [ ] **An empty exchange** in CQ and in S&P behaves as before: no new message on the first Enter. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59: seen with Ctrl-Enter only.

## Added 2026-12-22 -- FIELD DAY: CLASS AND SECTION IN EITHER ORDER (issue 513; contest-scoring)

- [x] **Winter Field Day**: `WPA O3`, `WPA 3O`, `O3 WPA` and `3O WPA` all log class 3O, section WPA. `WPA 3A` gives the class message, not the section one. -- NY4I, 2026-12-23, Windows.

## Added 2026-12-22 -- SWEEPSTAKES: THE PREFILL TAKES THE SERIAL IN FRONT (issue 518; contest-scoring)

- [x] **A station already in the log** (`1A WCF 92` on one band, worked again): the exchange holds `A WCF 92` with the cursor right before the A; type `28`, Enter: logged as serial 28, precedence A, check 92, section WCF. In CQ and in S&P. -- NY4I, 2026-12-23, Windows.
- [ ] **A call history file with precedences**: the same for a station not yet worked. One with no precedence in the file is offered `WCF 92`, cursor at the start: type `28A` and it reads `28A WCF 92`.
- [ ] **The Mult needs strip** still names the section alone.

## Added 2026-12-22 -- WORLD RADIO LEAGUE: PARKS, AND THE MOCK SERVER (integrations)

The WRL code has been run against a mock WRL server over https (`tr4w/test/bench/bench_wrl.lpr`, 30 checks passed, hand-written contacts). The program itself has not. How to run the mock: `docs/WRL_API.md`.

- [ ] **From the program, against the mock** (`--wrl-api https://127.0.0.1:8765/v1`, Verify server certificate off): log a two-fer, a located park (`US-4562@US-CA`), 8 parks, then edit one and delete one. The mock holds each as logged; 8 parks says 1 was left out; `tr4w.log` and the WRL row's status name the mock's address.
- [ ] **File > Open Log with `--wrl-api` in force**: the relaunched program still names the mock's address.

## Added 2026-12-22 -- POTA: REPORTS AS TYPED, NO POINTS COLUMN, PARKS WORKED (issues 505, 506, 507)

- [x] **CW reports**: `/579 FL` and `579 FL` log 599 sent and 579 received; `559/ CA` logs 559 sent and 599 received; `559/549 US-1880` logs both. -- NY4I, 2026-12-22, Windows.
- [x] **An on-deck call in POTA**: `579 FL /W1AW`, Enter: the contact logs and W1AW is in the call field. -- NY4I, 2026-12-22, Windows.
- [x] **The log grid has no Pts column; the totals grid has a Parks row; the Ctrl-T strip ends at the All column.** -- NY4I, 2026-12-22, Windows.
- [ ] **ADIF export** of a log holding `599 OH` and `599 US-1880 FL`: each record has its `STATE`.
- [ ] **ADIF import** of that file, or of another logger's record with a park and a `STATE`: the log shows the park and the state.
- [ ] **Two plain reports** (`559 549 US-1880`): refused, and the message shows the slash form.
- [ ] **The Parks row** after an edit that changes a park and after a delete: the count follows.
- [ ] **Any other contest** keeps its Pts column and its totals rows.

## Added 2026-12-22 -- POTA: THE LOG GRID SHOWS BOTH REPORTS AND THE STATE (issue 506; lcl-ui, contest-factory)

POTA's log grid gains three columns before Park: `RST S` (token `RSTS`), `RST R` (`RSTR`) and `State` (`STATE`). No other contest shows them. The cells are unit-pinned through `LogRowTextFor` and the real entry (`uTestPOTALogColumns`).

- [x] **A park, then a hunter**: log `57 US-1880`, then a station in no park with `55 OH` (on CW, `579` and `559`: a two-digit word is not a CW report and is kept as a note). The first row shows its park and no state. The second shows OH and NO park. -- NY4I, 2026-12-22, Windows.
- [x] **Say whether the report columns read right.** They did not: the first report typed was stored as sent. NY4I ruled, 2026-12-22, that a report alone is the one RECEIVED (`57 OH` shows 57 under RST R) and `559/549` is sent/received; rebuilt that way.
- [ ] **An imported hunter** (ADIF with STATE, no POTA_REF): the state shows under BOTH State and Park. Say whether Park should be empty.
- [ ] **A WSJT-X FT8 QSO in POTA**: State is expected EMPTY. POTA uses no domestic file, so `uWSJTX.DeriveStateFromWSJTXGrid` does not take a state from the grid, and POTA's import reads only a STATE tag. This was read from the code, not run.
- [ ] **Widths**: drag the three columns wider and reopen the log; the widths are kept. Any other contest (ARRL DX, a QSO party) shows none of them.
- [ ] **A translated build**: `RST S` and `RST R` are untranslated drafts; `State` uses the existing catalogue entry.

## Added 2026-12-22 -- POTA: A STANDING Ctrl-T REMINDER ON THE MAIN WINDOW (issue 507; lcl-ui)

- [x] **A POTA log**: under the totals grid, left of the contest time left, the main window reads "Ctrl-T: repeat the last contact's location (2nd op)". -- NY4I, 2026-12-22, Windows.
- [ ] **The smallest window size** (ws 13: 13 px text in a 13 px row, measured for width only): the strip is readable.
- [ ] **Any other contest**: that strip is empty.
- [ ] **Preferences > Colors** has a PARK REMINDER row, and changing its colors changes the strip.

## Added 2026-12-22 -- PASSING THE MIC: THE OPERATOR PANEL AND SWAP OPERATOR (issue 508; lcl-ui)

- [ ] **A click on the operator panel** (bottom right) opens the same login prompt as Control > Login, and the cursor is a hand over it.
- [ ] **Log in A, then B, then press Ctrl+O** (Control > Swap operator): A is logged in. Ctrl+O again: B. The panel follows each time.
- [ ] **A fresh start with nobody before**: Ctrl+O opens the login prompt.
- [ ] **On macOS**: the key and the menu row (the accelerator count there is arithmetic only, not compiled on Darwin).

## Added 2026-12-22 -- POTA: THE STATE ROW STANDS UNDER THE PARKS (issue 501; lcl-ui)

- [ ] **New Contest, POTA, Activator, US-4562 (CA, OR, WA)**: "State you are in" is directly under the chosen parks, beside the note asking for it, and above "Add a park"; its label and box line up with the CATEGORY rows.
- [x] **Remove it and add US-1234 (FL alone)**: the row shows FL. With no park the row is gone and leaves no gap. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59. (US-1234 is in CO: the row showed CO.)
- [x] **Tab** from the chosen parks goes to the state row, then to the search box. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59.
- [ ] **On Linux and macOS** (gtk2, Cocoa): the same, since the row is moved into the list at run time.

## Added 2026-12-22 -- POTA: THE LOG'S FILE NAME CARRIES THE PARKS (issue 503; log-database, contest-factory)

- [x] **New Contest, POTA, Activator, parks US-3791 and US-1880**: the log is `POTA <UTC date> US-3791_US-1880 <call>.db`. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59, with another pair of parks.
- [x] **The same again**: the dialog offers `... US-3791_US-1880 <call> 2.db`, the existing log, or Cancel. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59.
- [x] **A hunter POTA log (no park)**, and any other contest: the name is as before. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59.

## Added 2026-12-22 -- POTA: A CLICKED SPOT FILLS THE EXCHANGE WITH ITS PARKS (issue 500; dx-cluster, contest-factory)

- [x] **POTA log, a spot whose comment names a park** (`US-3014 Garner State P`): double-click it in the band map: the call goes in and the exchange reads `US-3014`. The same from a double-click on the cluster console line. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59: seen on the cluster console line; the band map click runs the same routine and was not made. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe a3468606: the band map click too.
- [x] **An n-fer spot** (`US-0663 US-1234`): both, in that order. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59.
- [ ] **A station call history knows at another park**: the spot's park is what the exchange shows. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe a3468606: the spot's park wins over the park of an earlier contact in this log. No call history file was used: POTA declares no call history fields.
- [x] **A spot with no park, and any other contest**: the exchange is as before. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59: a spot with no park is seen; another contest was not tried. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe a3468606: CQ WW takes nothing from a comment that names a park.

## Added 2026-12-22 -- POTA: A PARK NOT IN THE STATE YOU ARE IN IS REFUSED (issue 502; contest-factory, lcl-ui)

- [x] **New Contest, POTA, Activator: US-3791, GA, then add US-1880**: the line under the fields says US-1880 Honeymoon Island State Park is in FL, not GA, and OK stays disabled. Remove US-1880: OK is enabled again with GA. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59.
- The Preferences > Station half of this went with issue 512: see "POTA PARKS BELONG TO THE LOG".

## Added 2026-12-22 -- MAC: THE BACKUP SNAPSHOT IS FLUSHED BEFORE IT IS PUBLISHED (issue 504; log-database)

The full steps are in issue 504's description. The macOS build passes and the app links; this is the run.

- [ ] **Throwaway log, a few QSOs, then File > Backup Log**: the backup succeeds and `tr4w.log` shows exactly one `[Flush]` line. `F_FULLFSYNC: written files reach the drive's storage` is expected on the internal disk.
- [ ] **The backup file** opens in TR4W, or `PRAGMA integrity_check` answers `ok`.
- [ ] **Optional: a FAT USB key or an SMB share as the backup folder**: the backup still succeeds. The line may be `F_FULLFSYNC refused (errno N): fell back to fsync`, a Warn.

## Added 2026-12-21 -- POTA: THE STATE YOU ARE IN, AND THE PARK COLUMN (issue 400; contest-factory, file-formats, lcl-ui)

- [ ] **New Contest, POTA, Activator, US-4562**: "State you are in" offers CA, OR and WA, and OK waits. Add a California park: CA is filled in. Take both out and add a park in one state: it is filled in.
- [ ] **ADIF of that log**: `MY_STATE CA`, `MY_POTA_REF US-4562@US-CA`, `MY_SIG_INFO US-4562`. Upload it to POTA: does the site take the `@` form, and does it still ask for the state?
- [ ] **No park list**: ticking Activator asks once whether to download it. No: it never asks again. Yes: the names and states appear when the list arrives. A hunter's log and other contests never ask.
- [ ] **The Park column**: a 4-fer is two lines at the default width. Drag the edge both ways: the lines follow. The newest contact stays wholly in view, and scrolling back stays where it is.
- [ ] **Other contests**: the QTH column looks as it did.
- [ ] **A hunter types `59 US-4562@US-CA`**: one contact; `POTA_REF` keeps the state and `SIG_INFO` does not.

## Added 2026-12-21 -- MAC: QUIT, CW ELEMENT LENGTH, SERIAL PORT NAMES (issues 498, 497; lcl-ui, cw-keying, serial-port-io)

Compiled 2026-12-21 (run 50846091229). Apple Silicon passed every test; on the Intel build machine `TestADitIsOnTime` missed its 1 ms limit by 0.05 ms.

- [ ] **Quit** with Cmd-Q, with TR4W > Quit, and from the Dock, a radio connected: TR4W asks as File > Exit does elsewhere; `tr4w.log` shows the ExitProgram lines and no `[CRASH]`; window places are kept. Then with Preferences open.
- [ ] **CW TIMING LOG** at 8, 20 and 35 WPM, PARIS five times: mean element error under 1 ms at 35 WPM (it was about 6 ms). Listen for uneven elements while a contact is logged.
- [ ] **Serial port names**: the radio editor, the keyer page and CW output show the whole `/dev/cu...` name, closed and open.

## Added 2026-12-21 -- LOGS, EXPORTS AND REPORTS HAVE FOLDERS (issue 499; log-database, file-formats, lcl-ui)

- [ ] **New Contest**: the log is in `databases`. Open Log lists it with the older logs; both open.
- [ ] **ADIF, Cabrillo and a report** of each: in `exports` and `reports`. A log opened from another folder keeps its files beside it.
- [ ] **File > Move Older Logs**, on a COPY of a real folder: the list and the reasons read well, No changes nothing, Yes moves, and Last Contest still opens.
- [ ] **Installed under Program Files, and on Linux and macOS**: the folders appear in the per-user place.

## Added 2026-12-21 -- POTA: ONE CONTACT IS ONE RECORD, HOWEVER MANY PARKS (issue 399; contest-scoring, log-database, file-formats, lcl-ui)

A station in several parks was a row per park. It is one row, one QSO and one point now. Unit-pinned through the real entry, the log, the wire and the ADIF (`uTestReceivedParks`); the items below need the program.

- [x] **A two-fer**: `59 US-1234 US-3432`, Enter. ONE line in the log, QTH column showing both parks; the QSO count goes up by one. -- NY4I, 2026-12-21, Windows, with a 4-fer.
- [ ] **A long list**: the exchange box takes a report and ten parks (it stopped at 35 characters).
- [ ] **Edit QSO**: Parks worked, under Contest specific, holds both parks and the QTH box is empty and grey. Take one out and save; the line shows one. Clear the box: the QTH box can be typed in again. `US-12` is refused in words.
- [x] **Repeat Last Location (2nd Op)**, Ctrl-T, fills in the parks and the state of the last contact LOGGED, and no report: type the second operator's call and report (the report may go before or after the parks). After a contact that gave neither it fills nothing and says so (issue 505: it repeated an older contact's park). -- NY4I, 2026-12-22, Windows.
- [ ] **ADIF export** of a log that also has contacts from 5.1.23 or earlier: one record for each contact, `POTA_REF` the comma list.
- [ ] **Two networked stations, one of them 5.1.23 or earlier**: the older one holds ten characters of a QTH. Do not edit a two-fer there: what it sends back may be one park.

## Added 2026-12-22 -- POTA PARKS BELONG TO THE LOG, NOT THE STATION (issue 512; settings-config, lcl-ui)

Preferences > Station has no parks and no park check. A park counts only in a POTA log that states it. Unit-pinned (`uTestStationFactOverrides`, `uTestContestValues`, `uTestPrefsPages`); no window has been seen by eye.

- [ ] **Look at Preferences > Station**: no park list; the red line is back under both columns, with the note and Main Callsign below it. Say whether it suits you.
- [ ] **Winter Field Day (or any other contest) with parks saved by 5.1.25 or 5.1.26**: change MY STATE, Save: it saves. `tr4w.log` says once at the start that MY PARK is ignored; after a save and a restart it does not. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe a3468606: the line about MY PARK comes at the start. The change of MY STATE, and the start after a save, were not tried.
- [ ] **A contact in that contest**: its ADIF has no `MY_SIG`, `MY_SIG_INFO` or `MY_POTA_REF`. Contacts logged BEFORE this version keep the park they recorded, and still export it. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe a3468606: a new Winter Field Day contact, exported from the menu, has none of the three. A contact logged there before this version was not tried.
- [x] **An open POTA log: Tools > This contest's values**. The Park row holds the log's parks, its Follow the station cell is empty, and its Source is "this contest" or "(none)". Type a park in another state: the cell is red and the line names the park and its state. Correct the State row or the park, OK. The next contact carries the new parks. Restart: they are still there. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe b83bba59: a park in another state is refused and named, the corrected one is stored. A contact with the new parks and a restart were not tried. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe a3468606: the next contact has the new park, the one before keeps its own, and after a restart both are so and the park is still there.
- [ ] **Clear the Park row, OK**: the question reads `Park: US-1234 -> (none)` and the log is a hunter's.
- [ ] **A POTA log made before this version whose parks came only from Preferences**: it has no park now. State it in Tools > This contest's values. -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe a3468606, on a log made to look so: it opens with no word on the screen, `tr4w.log` says that the station's park is ignored, the old contact keeps and exports its parks, a new one has none. Stating the park afterwards was not tried.

## Added 2026-12-21 -- PREFERENCES: THE SPECIAL CALLS LIST FOLLOWS A RIGHT-CLICK (lcl-ui)

- [ ] **Special calls**: with Preferences open on DX Cluster > Special calls, right-click a spot and add it, then remove it. The open list follows at once and half-typed text in the boxes stays.

## Added 2026-12-20 -- NEW CONTEST: AN ACTIVATOR'S PARKS ARE A LIST (issue 398; lcl-ui)

File > New Contest, POTA, tick Activator: `uParkListFrame` stands where the MY PARK box was. The dialog has been driven on the Windows test machine (`bench-parks-list`, 2026-12-20, English, 96 DPI). Linux, macOS, other languages and higher DPI have not been seen.

- [ ] **Layout**: headings, the three-row list, the search box, the matches and the three-line status are all readable and none is cut. The CATEGORY rows follow with one empty row between ("State you are in", issue 400), and OK is visible. Untick Activator: the window goes back to its height.
- [ ] **A short screen (1280x800 or less)**: the window stays on the screen and the matches list gets shorter instead.
- [ ] **Search**: type `cumberland gap`, pick the row by double-click, then again with Down and Enter. Typing keeps up.
- [ ] **Enter in the search box adds the park and does NOT create the contest.** Enter in the empty box presses OK.
- [ ] **Several at once**: `US-1234 US-3432`, then `US-0001,US-0002`. Each becomes a line. The same park again is refused in words.
- [ ] **A bad one**: `US-12` is named in the status line and stays in the box; OK does not go on while it is there.
- [ ] **No park list** (rename `pota_parks.csv` in the settings folder): the status says so, adding by reference works, Download list fetches it, and the names appear beside the parks already added. Close the dialog during a download: nothing happens.
- [ ] **What is stored**: the new log's MY PARK reads `US-1234,US-3432`, and an ADIF export carries both.
- [ ] **Starts empty** (NY4I, 2026-12-21): ticking Activator shows an empty list, and OK waits for a park.
- [ ] **gtk2 and cocoa**: the list heights, and that Enter in the search box does not press OK.

## Added 2026-12-20 -- SPECIAL CALLS: A LISTED CALL IN A COLOR WITH A STAR, BAND MAP AND CONSOLE (dx-cluster, lcl-ui, i18n)

Logic is unit-tested (`uTestSpecialCalls`); the marks, both right-click menus and the Preferences editor have been driven on the Windows test machine (`bench-special-light`, 2026-12-20, English, 96 DPI). How it LOOKS is still for a person to judge, and Linux, macOS, other languages and higher DPI have not been seen.

- [ ] **Light and dark theme, band map**: add a call, watch a spot for it arrive. The call field is magenta with a star after the text. The text (white over the default magenta) must read on both themes. Try BAND MAP SPECIAL CALL COLOR set to a light color (YELLOW, WHITE): the text must turn black; and a dark one (BLUE): white.
- [ ] **A long call at the default BAND MAP ITEM WIDTH**: say whether the star is clipped by the next column. (The column width was NOT widened for the star.)
- [ ] **Selected cell**: select a special spot. It keeps the selection colors and shows the star only.
- [ ] **Age**: a special spot older than two minutes does NOT fade. Say whether that looks right beside faded ordinary spots.
- [ ] **Dupe and mult**: a special spot that is a dupe shows the yellow D in the flag box and a special call field. A multiplier shows its M. The three read separately.
- [ ] **Console**: the same call in the DX cluster window is on a magenta field with a star, and the rest of the line shifts right by the star's width on that line only. Check a line from a long-spotter cluster and an SH/DX line.
- [ ] **Right-click, band map**: right-click a spot that is NOT selected. The menu offers "Add CALL to special calls" for THAT spot (it becomes selected). Choose it: the status bar says so and the spot repaints. Right-click again: "Remove ...". On a CQ or NEW marker the item is disabled.
- [ ] **The note** (2026-12-21): rest the mouse on a marked call with a note, in each window: the note appears; moving to another marked call changes it; a call without a note shows none. Right-click: the first line reads `Special call: CALL (note)`.
- [ ] **Columns** (2026-12-21): in the console a marked line's date and comment stand under the other lines'. In the band map the marked field is as wide as the black ones.
- [ ] **An empty band map says why** (2026-12-21): with spots arriving that a filter hides, or a SH/DX reply older than BAND MAP DECAY TIME, the empty band map names the settings that hide them. The message goes when a spot shows.
- [ ] **The login follows the drop-down** (2026-12-21): on real clusters, connect to one, Disconnect, choose another whose Preferences entry has its own login call, Connect: it logs in with that call. Then go back to the first one: it connects again, without a restart.
- [ ] **Right-click, console**: the same on a spot line. On a line that is not a spot (a banner) the item is disabled.
- [ ] **Preferences, DX Cluster > Special calls** (moved 2026-12-21 from the Band Map window page; typing `special` in the Preferences search lists it first): type `K1ABC`, Tab, `friend`, Enter: it is listed with its note. Type `hello`, Enter: it is NOT kept and the message under the boxes names it. Choose a row to change its note or remove it. Close and reopen Preferences after a right-click add: the list shows the new call.
- [ ] **Colors page**: "Special call color" appears under the band map colors and a change shows at once.
- [ ] **BAND MAP SPECIAL CALL BONUS STATIONS** (Preferences, DX Cluster > Special calls): with it on, in Missouri QP W0MA is marked until it is worked, then plain. In British Columbia QP VA7ODX is marked per band and mode until worked there.
- [ ] **A translated build**: the right-click captions and the editor's labels come from the catalogue (machine-seeded entries are "Needs work" until reviewed).

## Added 2026-12-20 -- THE LOG GRID'S MEM # COLUMN (issue 486; lcl-ui). NOTHING COMPILED OR RUN

A new log column, `Mem #` (token `MEM#`), shows the received member number (`TenTenNum`, `rcvd_member_no`) beside `FOC#`. It is stated by CWOPS, FOC MARATHON, MCD-QSO-PARTY and TEN TEN only. CWT, Marconi Day and FOC fill it only once their parsers move the number into that field (issue 486 step 5).

- [ ] **Ten-Ten**: log `JOE CT 1234`. The `Mem #` column, after QTH, reads `1234`. A QSO with no number shows a blank cell, not `0` or `65535`.
- [ ] **CWT (CWOPS)**: the `Mem #` column follows `QTH` and shows the member number. A non-member's QSO is blank.
- [ ] **FOC Marathon**: `FOC#` and `Mem #` sit side by side. Say which one holds the number after the parse change. Once the number leaves Power, `FOC#` is expected to go blank.
- [ ] **Marconi Day (MCD-QSO-PARTY): TWO COLUMNS ARE HEADED `Mem #`**. The multiplier column (`PX`, headed by `GetPrefixColumnHeading`) and the new one both use that heading. Say whether this is acceptable or whether one must go.
- [ ] **Any other contest** (e.g. ARRL DX, CQ WW): no `Mem #` column.
- [ ] **Width**: drag `Mem #` wider, then reopen the contest. The width is kept (token `MEM#`). The heading reads in full and a 5-digit number fits.
- [ ] **A translated build**: the heading comes from the catalogue (`uappstrings.slogcolumnmembernumber`; Italian `N. socio`).

## Added 2026-12-20 -- WRL IS SWITCHED OFF WHEN A DIFFERENT CONTEST LOG OPENS (integrations)

At start, if the contest file differs from the one recorded by the previous start (`latestConfigFile` in `settings\tr4w.json`) and a WRL definition is active, every active WRL definition is switched off, saved, a `[WRL]` Warn line is logged and ONE modal says so after the main window exists. Rule and store step unit-pinned (`uTestExternalLoggers.WrlLogSwitchTests`); the start-up wiring and the message are NOT SEEN.

- [ ] **Real WRL account.** Open log A with a WRL definition active (and a Cloudlog/Club Log one active too, if you have it). Exit, relaunch into log B (File > Open Log, or a new contest). EXPECT: the message appears once, the External Logger page shows WRL off and the other logger still on, `tr4w.log` has `[WRL] a different contest log is open`. Relaunch log B again: no message. Turn WRL on with B's logbook, QSOs flow; Resync sends the ones logged while it was off.
- [ ] **No message when nothing changed or nothing was on:** relaunch into log A (WRL off) and back; a first run with no `latestConfigFile`; a start with `--unattended` (log line only, no dialog); `/EXPORT` leaves `tr4w.json` untouched.

## Added 2026-12-19 -- PREFERENCES SEARCH: THE RESULT LIST IS A SCROLLING GRID WITH NO CAP (lcl-ui)

The owner-drawn `TListBox` (cut at 12 rows, no sign of the cut, silent on no match) is a `TStringGrid` in a panel with a footer line: two columns (the setting, and its page's path in the tree), every ranked row, scrolling past what fits below the box. Footer: "N settings match -- type more letters to narrow" past that, "No setting matches..." for none. Keys from the box: Down/Up/PgUp/PgDn/Home/End move the row, Enter opens it, Escape closes; Down reopens a closed list. The list closes when focus leaves the box and on a click on the tree or a page. Also: the Log level, Continent and TCI "Stop transmitting after" boxes are searchable, and each Station field is listed once (it was twice). Unit-pinned (`uTestPrefsPlacement`); NOT SEEN ON SCREEN.

- [ ] **Windows.** Type `mul`: the list is as tall as fits, a scroll bar is shown, the footer gives the count, the Where column is grey and readable, the highlighted row is coloured while the caret stays in the box. Click a row: the setting is focused. Click the scroll bar and turn the wheel over the list: the caret stays in the box (`csNoFocus`, `TabStop False`) and the list stays open. Type `zzzz`: "No setting matches" shows.
- [ ] **gtk2 and cocoa: does a click on the grid or its scroll bar move the focus?** `csNoFocus` stops `TCustomGrid.MouseDown`; whether the widget set focuses on its own is unmeasured. If it does, the box's OnExit keeps the list (ActiveControl is the grid) and typing goes to the grid.
- [ ] **gtk2 and cocoa: `Row` moved from the box scrolls the row into view** (Down past the last visible row, PgDn, End).
- [ ] **Where-column truncation** in German and with the Linux fonts: the path is cut at the column edge (no ellipsis); the column is at most half the list.
- [ ] **The overlay's height at Linux scale** (`Application.Scaled`): the panel stays above the form's bottom edge in the 620 px designed form, the footer line is not clipped.
- [ ] **Cocoa: the overlay stays above the tree** (it is `BringToFront`-ed on every search).
- [ ] **Clicks that do NOT close the list:** a click on a page's label or on a placed block's panel (only the page's own scroll box, `layContent` and the tree have the handler); a click elsewhere that moves focus closes it through OnExit.
- [ ] **GUI CASES THAT WILL BREAK (gui-test).** `tools/gui_test/linux_pilot.py` (`select_setting`) finds the result as an AT-SPI "table cell" named like the term, and `mac_preferences.py` as an `AXTable`/`AXCell`; both read the old list box. A custom-drawn grid probably exposes no cells to AT-SPI, AX or UIA (unmeasured), so those drivers -- and a screen reader -- may no longer see the rows. There is no Windows GUI case for the Preferences search box; one is wanted (type, read the footer, choose a row by keyboard and by mouse).

## Added 2026-12-19 -- YAESU ASCII SERIAL SENDS NO CR; THE FT-891 LOGS ITS CAT MENU SETTINGS (radio-factory, serial-port-io)

Every ASCII serial command used to be followed by a CR. The Yaesu ASCII family (`TYaesuSerial` and every model under it) now sends the bare `;`-terminated command, as the FT-891 CAT manual specifies. The FT-891's connect prime is now its poll text (`IF;OI;ST;TX;`, no `FT;`). Unit-pinned (`uTestSerialTerminator`); TR4W with this change has not been run on a radio.

**Why, measured** (a scripted field test on an FT-891, 2026-12-19, 9600 8N1, CAT TOT set by CAT with `EX0507<digit>;` and read back): the radio answers a lone CR `?;` within about 3 ms at every TOT, then silently discards the NEXT command if it arrives inside the CAT TOT window (only that one command). TOT 10 msec: nothing eaten at a 100 ms gap. TOT 1000 msec: IF, FA and OI each eaten at a 100 ms gap; IF answered 2 s after the CR. TOT 3000 msec: eaten at 100 ms and at 2 s. Without the CR every command was answered at all three TOT values. Set commands (FA/FB, mode, `TX0`, KS) are as exposed as the poll, and TOT 10 msec is no full cure.

- [ ] **FT-891 with radio menu 05-07 CAT TOT at 1000 msec AND at 3000 msec** (the settings that failed before). PASSES when IF is answered on every poll at both. Also expect, at each: VFO A following the dial, no `?;` reply per write in a TRACE log (the TX `Hex:[ ]` now shows exactly what is written: no `0D`), band-map tuning (FA/FB) taking effect, KS speed changes applying, and the radio unkeying on Receive (`TX0;`). Once per link, after the first IF reply, `tr4w.log` shows three INFO lines: `[Yaesu FT-891] radio menu 05-06 CAT RATE = ...`, `... 05-07 CAT TOT = ...`, `... 05-08 CAT RTS = ...`.
- [ ] **Unmeasured: does a `?;` from a refused COMMAND (not from a CR) also open the discard window?** The field test produced `?;` only with a CR. If a refused command does the same, the command after it can be lost too -- which matters for the EX reads (a radio that refuses one) and for any command the radio refuses.
- [ ] **Unmeasured: the 21-byte `EX0506;EX0507;EX0508;` burst sent straight after a poll, with no gap.** It goes out after the first IF reply on a link. Check all three answers arrive and the next poll's IF is still answered.
- [ ] **Open: Kenwood, Elecraft and Flex serial still send CR** (unchanged, bench-run that way). Whether they need it is not established.
- [ ] **Open: TS-890/990 over SERIAL** get the CR; the LAN path does not (`bAddTermination`). Unrun on serial.
- [ ] **Open: the Ten-Tec Orion sends TWO CRs** (its own plus the base's). Unchanged.
- [ ] **Follow-up: the seven rtYaesu2 models (FT-450, FT-950, FT-1200, FT-2000, FTDX-3000, FTDX-5000, FTDX-9000) still prime with `IF;OI;FT;TX;`** although their poll asks neither `FT;` nor `TX;`. Priming with each model's own poll text (`Connect` calling `PollRadioState`) would change their connect bytes and wants a bench on one of them first.

## Added 2026-12-19 -- THE QSO NUMBER AND ENTRY FIELDS USE THE MACHINE'S FIXED-PITCH FONT (lcl-ui)

The private `LUCONSZ.TTF` ("Lucida Console SZ") is gone: it shipped nowhere, so its load always failed and the fields were already Lucida Console on Windows. They now take `uPlatformFonts.MonospaceFontName`. Windows: no visible change expected (Lucida Console, plain zero).

- [ ] **gtk2 and cocoa.** The call and exchange fields and the QSO number are DejaVu Sans Mono (Linux) / Menlo (macOS), bold, and the text still fits its box at every WINDOW SIZE. Before this they asked for 'Lucida Console', which those systems substitute.

## Added 2026-12-20 -- EDIT QSO'S STATED CONTEST SPECIFIC GROUP (issue 486 step 4; lcl-ui)

Built and unit-tested (`uTestContestSpecificStated`, `uTestITURegionDisplay`, `uTestEditQSOLayout`); NOT SEEN ON SCREEN.

- [ ] **Each contest shows only its own boxes.** Edit QSO on a CWT, FOC Marathon, Marconi Club or Ten-Ten QSO: the Contest Specific group holds Member number alone. A PCC QSO: the Club member box alone. An ARRL 10 QSO: Region alone. Any other contest (CQ WW): no Contest Specific group, the Our station group sits right under the fields, and the window is shorter. Open a CWT QSO, then a CQ WW QSO, then an ARRL 10 QSO in turn: no box is left over from the previous one, nothing overlaps, and the window resizes each time. Edit and save a CQ WW QSO: its member number, club mark and region are unchanged in the log.

## Added 2026-12-19 -- WINDOWS OPEN INSIDE THE WORK AREA (issue 492, 465, 483; lcl-ui)

Built and unit-tested (`uTestWindowSnap`, 5 new cases); NOT SEEN ON SCREEN until the GUI VM retest below passes.

- [ ] **Edit QSO at 1280x800 (work area 1280x752).** Open it from the log: the title bar is at or below the top edge and nothing is clipped. `tr4w.log` has a `[Display] ... moved inside the work area` line only if it actually moved.
- [ ] **Rotator window.** Windows > Rotator: the whole window, including Edit presets, Rotator (by band) and Stop turning, is above the taskbar.
- [ ] **Flush against an edge.** A tool window snapped flush to the left, right or bottom edge is not nudged inward when reopened.
- [ ] **Two monitors.** A window straddling both is left where it is.
- [ ] **The log grid at startup (2026-12-19, lcl-ui).** With a log longer than the view, the newest QSO is fully visible when the main window first appears, and stays so after a WINDOW SIZE / scale step. For a 14-record log in a 175 px grid the `scrolled:` line in `tr4w.log` shows `topRow=10` (asked before the window exists), and the grid then re-scrolls to row 11 when its window is created (`TLogGrid.CreateWnd`); no log line records that second scroll.
- [ ] **The same on a real Mac (2026-12-20, lcl-ui; macOS CI failed `uTestLogGridFollowsEnd` before the fix, unverified after).** Cocoa reports the bordered client only after the window is created, so the re-scroll now comes from `TLogGrid.DoOnResize` (carried `FWasAtEnd`, plus a grid re-measure before the scroll). On both Macs: with a log longer than the view the newest QSO is whole when the main window first appears, and stays whole after dragging the window shorter.
- [ ] **NO CAPTION on.** Frameless windows still open fully on screen.
- [ ] **Export dialogs (issue 483).** ADIF, Cabrillo and EDI exports open with the title bar on screen on SM6FPC's screen size and scaling.
- [ ] **gtk2 and cocoa.** Same checks; the frame measurement from `ClientOrigin` is unproven there. An `(allowance)` tag in the `[Display]` line means it could not be measured.
- [ ] **Saved window on an absent monitor, gtk2 and cocoa (2026-12-19).** `EnsureRectOnScreen` now asks `Screen.MonitorFromRect` instead of user32, so off Windows it relocates for the first time. Save a layout with a tool window on a second monitor (or edit `tr4w.pos` to put one at x=5000), start TR4W: an Info `[EnsureRect] <window> ... RELOCATED to (...)` line and the window in the top-left of the work area, below any top panel / menu bar. A window that is on screen must NOT move (Trace `... KEPT`). Windows: same check, behaviour should be unchanged.
- [ ] **Relocated window does not flip-flop (2026-12-19).** With a window relocated as above and left alone, `tr4w.log` (DEBUG LOG LEVEL = TRACE) shows no repeating `[SaveRect]` / `[Layout] ... moved` lines every 5 s, and `tr4w.json` keeps the ORIGINAL off-screen rect while the window is untouched. Close it and reopen it: it opens where TR4W put it, on screen. Move it by a few pixels: the next save writes the new rect and the window is no longer relocated. The stamp of where a relocated form landed (`NoteRelocatedPlacement`) is unproven on gtk2 and cocoa.

## Added 2026-12-17 -- MMTTY REMOTE MODE: the window, the handshake, the shared memory (integrations, settings-config)

NOTHING OF THIS HAS RUN against a real MMTTY. Units pin the structure sizes, message numbering, the handshake state machine, the snapshot rules and the engine's posts (`uTestMmttyProtocol`). What only MMTTY on a Windows desk can say. `tr4w\test\bench\bench_mmtty.lpr` (receive only; it never sends RXM_PTT or RXM_CHAR) logs the sequence for items 1, 2, 5 and 6; **it starts MMTTY, which may open its configured PTT port, so run it with the radio safe.**

- [ ] **1. The handshake.** Digital engine MMTTY, open the Digital window: tr4w.log shows the link window, then `TXM_THREAD`, `TXM_HANDLE` answered (RXM_HANDLE with TR4W's window, not the main window's), `TXM_START`, and MMTTY stays up. MMTTY must have been started with `-h<hex>` after `-t -s -u -r`. The window must be a top-level one: a message window (HWND_MESSAGE) would not get a broadcast; if MMTTY still broadcasts, check that it took the `-h`. **Log lines to find, in this order (INFO, tag `[MMTTY]`):** `TXM_THREAD received: MMTTY thread id N`, `TXM_START received: MMTTY has started (nothing to answer)` (it may come before or after the handle), `TXM_HANDLE received: MMTTY window $X; answering with RXM_HANDLE, TR4W window $Y`, then the existing `linked: MMTTY window $X, thread N, reply number 1`. At DEBUG only: a repeat `TXM_HANDLE received again ...`, a handshake message out of order (`... arrived out of order (state ...)`), and one that arrives with nothing launched (`... ignored: no MMTTY was launched by TR4W`). WARN `a message from a program that is not the one TR4W started was ignored` means a handle from another process.
- [ ] **2. An MMTTY started by hand is already running.** Start MMTTY by hand (same file name as DIGITAL PROGRAM PATH), then open the Digital window. EXPECT: NO second MMTTY starts; one message says TR4W cannot connect to the MMTTY it did not start and to close it and open the window again; the status line says the same; tr4w.log has ONE Warn `[Digital] MMTTY is already running (pid N) and TR4W did not start it -- TR4W cannot connect to it ...`; the hand-started MMTTY is untouched (not closed, not messaged). Close that MMTTY, close and reopen the Digital window: TR4W starts its own and links (item 1). (Decided by NY4I 2026-12-17; detection is a process-list match on the configured program's file name, Windows only; unrun.) The old "nothing answers within 10 s" case now needs an MMTTY TR4W started that never sends TXM_HANDLE: the log says once (ERROR) `no TXM_HANDLE arrived within 10 seconds of its start and MMTTY was not killed; the link failed ...`.
- [ ] **3. Receive.** Tune an RTTY signal: characters appear in the Digital window (TXM_CHAR) and `mmttyTXIsOn` stays False.
- [x] **4. A CQ macro transmits and returns to receive.** F1 in Digital mode: the radio keys, the text goes out, the radio returns to receive when MMTTY says so (TXM_PTTEVENT 0); auto-CQ repeats after that; Escape stops at once (RXM_PTT immediate) and the next message goes out normally.
- [ ] **5. PTT ownership, both ways.** DIGITAL MMTTY OWNS PTT PORT off (default): TR4W keys the radio's PTT from MMTTY's TX / RX events, MMTTY opens no PTT port (**the original never defines "no port"; TR4W writes the text `NONE` -- confirm MMTTY accepts it and shows no error, and that pressing TX in MMTTY's own panel also keys the radio**). On: MMTTY opens and keys its own configured port, TR4W keys nothing. Toggle it while MMTTY runs: RXM_UPDATECOM takes effect (the original says MMTTY re-reads the port names then; whether it closes a port it has open is not stated). **Log lines to find (INFO, once per over):** with the setting off, `TXM_PTTEVENT: MMTTY is transmitting; PTT on by TR4W` then `TXM_PTTEVENT: MMTTY is receiving; PTT off by TR4W`; with it on, `TXM_PTTEVENT: MMTTY is transmitting|receiving; PTT left to MMTTY (DIGITAL MMTTY OWNS PTT PORT is on)`. TR4W's own requests: `RXM_PTT sent: switch to TX | switch to RX immediately | switch to RX after the transmission is complete | clear the TX buffer (posted: TRUE)` (Escape sends RX immediately).
- [ ] **6. Shared memory.** `verMMTTY` is read; lost-sound and input-too-high show in the Digital window's status line when forced (unplug the sound input; overdrive it); the TX buffer count appears during a long message; `smpDemFreq` and `errorClock` are plausible. **RXM_ENBSHARED's number (29) is INFERRED** (the original's enum does not list it): confirm MMTTY's reply; if the number is wrong it may do something else.
- [ ] **7. Another program already owns the mapping.** (A hand-started MMTTY no longer reaches this: see item 2. This needs a differently named MMTTY copy, or another program holding the block.) Then start TR4W's: the log says the shared memory is foreign and unused; TR4W runs without spectrum or flags and does not touch the other's block.
- [ ] **8. Quitting.** Close the Digital window (TR4W-started MMTTY): RXM_EXIT, MMTTY quits within 3 s, no orphan in Task Manager; MMTTY started by hand is left running. Log: `[Digital] asking MMTTY to quit (RXM_EXIT)` then `[MMTTY] RXM_EXIT sent to MMTTY window $X (posted: TRUE)`, or, when MMTTY's window never reached TR4W, `RXM_EXIT sent to MMTTY thread N (its window never reached us; ...)`. Quit TR4W with it open: the same. **Killing TR4W from Task Manager cannot be covered: no message is sent, and MMTTY is left running.**
- [ ] **9. The RESO / LPF halves.** The original writes the upper and lower 16 bits in the opposite order for RXM_SETRESO and TXM_RESO (and for LPF); the code follows that. If MMTTY's panel shows the wrong values after a `SETRESO`, the original had a slip. Nothing in TR4W sends them yet; this matters only to the code that will.
- [ ] **10. Older call sites.** `uMainForm` ShowWindow of MMTTY's window and `uSendKeyboardForm`'s RXM_PTT on close still use the stored MMTTY window (now the link's peer window). Open and close the send-keyboard window with MMTTY running.
- [ ] **11. The Digital window's "Digital program setup..." item (right-click menu, only for MMTTY)** opens MMTTY's setup window without blocking TR4W.

## Added 2026-12-17 -- CW CT SPACING FOR THE CPU (DTR/RTS) KEYER (cw-keying, settings-config)

The CPU keyer keyed a 6-dit word space always; it now keys the standard 7 unless CW CT SPACING is on. The buffered element lengths are unit tested (`uTestCPUKeyerRing.Test_WordSpaceFollowsCtSpacing`); what goes on the air is not.

- [ ] **DTR (or RTS) keying, CW CT SPACING off (the default):** send `CQ TEST` with CW TIMING LOG on. The key-up between `Q` and `T` is 7 dits (7 x 1200/WPM ms; 336 ms at 25 WPM); between letters 3 dits. By ear, words sit slightly further apart than before.
- [ ] **Preferences > CW Settings > Speed and characters: tick "CT spacing".** Same message: the word gap is 6 dits (288 ms at 25 WPM), as 5.x keyed it until now. Untick and send again without restarting: 7 dits again.
- [ ] **WinKeyer / CW by CAT** are unchanged by the setting (the WinKeyer keeps its own WK CT SPACING).

## Added 2026-12-16 -- THE MINITOUR ROW, YELLOW ON BLACK, AND MINITOUR DURATION EDITABLE (issue 484; lcl-ui, settings-config)

Nothing here has been seen on screen. The earlier item "Minitour row ... do the tour progress bar and its readout appear at all?" was right: they could not (hidden controls have no window, and every accessor demanded one).

- [ ] **A minitour contest (MINITEST or MINI80) at startup:** below the call/exchange fields, at the right of the quick-command line, a bar with a BLACK background filled YELLOW to minute/duration (minute 04 of 10 = 4/10 of its width), and "New tour 4/10" to its right. Compare with the 4.150 screenshot on the issue. Windows, then Linux and the Mac.
- [ ] **A tour's first minute:** at :00, :10, ... a yellow block sweeps across the black bar for that minute, then the bar is empty and fills a step a minute. With DUPE SHEET AUTO RESET on, a station worked in the last tour is not a dupe after the rollover.
- [ ] **Preferences > Contest > Contest rules > Minitour Duration is editable** on a contest with none (e.g. a QSO party): the drop-down offers 0 and 5..60 only. Pick 15 and Save: the row appears at once and the quick-command line narrows; pick 0 and Save: the row goes and the line is full width again. Close and reopen the log: 15 is still set (it is a contest statement, kept in the log).
- [ ] **Startup in a tour's first minute no longer clears the dupe sheet** (5.x's startup called the tick's routine). Only the minute tick does now. NY4I to say if the old startup clear is wanted back.

## Added 2026-12-16 -- SERIAL PORTS ARE OPENED OVERLAPPED, SO DTR/RTS KEYING ON A POLLED CAT PORT IS EVEN (serial-port-io, cw-keying)

Measured on a K4 (COM5) and an IC-9700 (COM7), CAT and `Keyer DTR = CW` on one port, polling on at 10 ms, CW TIMING LOG on: DTR call time dropped from 4-6 ms mean (up to 20 ms) to 0.1-0.25 ms, key-down and key-up error from 4-5 ms mean to about 0.5 ms. Not unit tested (an overlapped serial port needs hardware).

- [ ] **A WinKeyer, a Kenwood, a Yaesu and a HamLib radio on a serial port:** connects, polls, and a CAT command (band change, mode change) still goes through. Every serial radio now reads and writes through the overlapped calls.
- [ ] **Unplug the USB-serial adapter while connected, then plug it back:** the radio reports the loss and reconnects as before; no hang on exit.

## Added 2026-12-15 -- CW TIMING LOG FOR THE CPU (DTR/RTS) KEYER (cw-keying, settings-config)

Unit tested for the CSV/summary builders and the setting (`uTestCWTimingLog`); the element path and the file write are not.

- [ ] **Preferences > CW Settings > Speed and characters: tick "Record CW element timing".** Send a CQ on DTR (or RTS) keying. A `cwtiming-<UTC date>-<time>.csv` appears beside tr4w.log with one row per key-down and key-up, and tr4w.log has one INFO `[Keyer] CW timing on <radio> (...)` line. At 25 WPM a dit's requested_ms is 48; actual_ms should sit near it, call_ms is the SetDTR/SetRTS call. The last four columns are `weight`, `farnsworth_wpm` (0 = Farnsworth off), `ct_spacing` (1 = CT spacing on: a word-space gap is 6 dits, not 7) and `dit_dah_ratio` (3..6: a dah is that many dits): set Weight to 1.2 in Preferences with no restart, send again, and a dit should now request about 1.2 times as long down (58 ms at 25 WPM) and shorter up, with `weight` reading 1.200. Untick it: no file, no line. Confirm the CW sounds no different with it on.
- [ ] **Auto-send.** With it on, type a call slowly under auto-send: rows after a typing pause are timed by their own sleep, not by the pause (no huge actual_ms).
- [ ] **WinKeyer / CW by CAT** with it on: no file (only the CPU keyer records).

## Added 2026-12-14 -- NEW CONTEST: CATEGORY-MODE STARTS FROM THE CONTEST (contest-factory, lcl-ui)

- [ ] **The CATEGORY-MODE row follows the contest chosen.** File > New Contest: with no contest chosen the CATEGORY-MODE row is blank. Choose the Weekly RTTY Test: RTTY. ARRL RTTY Roundup, CQ WW RTTY: RTTY. WW Digi: DIGI. CQ WW CW (or ARRL SS CW): CW. CQ WW SSB: SSB. A contest of several modes (Salmon Run, Winter Field Day) and a contest that does not yet state its modes (CQ WPX CW, ARRL DX CW, IARU HF ...): blank -- pick one. Pick a value, then choose another contest: the row resets to that contest's value. Pick a value and press OK: the new log's Cabrillo header says CATEGORY-MODE: that value; leave it blank: `CATEGORY-MODE:` with no value. The other five CATEGORY rows still start at their first item.

## Added 2026-12-14 -- THE WPM CELL GREYS OUTSIDE ITS MODE; THE CW METHOD CELL NO LONGER DOES (lcl-ui, cw-keying)

Unit tested for the WPM cell only (`uTestStatusAndNotice.Test_TheCodeSpeedCellIsGreyInDigital`). Changed 2026-12-30 (NY4I): the CW method cell is gray only when it cannot key.

- [ ] **Switch the main window between CW, Phone and Digital** (the mode key, and by turning the radio's mode with CAT polling on). In Digital the WPM cell keeps its last speed but is greyed; in Phone/FM it shows the DVK text, live; back in CW it is live. The CW method cell (CAT / WK / CPU ...) keeps its caption and stays black in every mode while it can key. Keying itself must not change. Also open a contest that starts in Digital: the WPM cell is grey from the first paint.

## Added 2026-12-14 -- WW DIGI: A WSJT-X QSO WITH NO GRID IS LOGGED ZZ00 (contest-factory, integrations)

Unit tested (`uTestContestWWDigi`) through the inbound ADIF path, not through a real WSJT-X UDP message.

- [ ] **A real FT8 QSO with a station that sent no grid.** Open a WW Digi log with WSJT-X connected and work a station that answers with a report (no grid), so WSJT-X's Log QSO has an empty grid. The QSO is logged with grid ZZ00, scores 1 point, and the grid-field multiplier count does not move. The Cabrillo QSO line's received grid is ZZ00; the ADIF export has no GRIDSQUARE (and no ZZ00) for it. A QSO with a grid is unchanged. JTDX / MSHV records (another PROGRAMID) are NOT given ZZ00 -- say if they should be.

## Added 2026-12-14 -- GRID-DISTANCE CONTESTS ON ONE SPHERE (contest-scoring)

- [ ] **Stew Perry: points and the power factor.** Log a few 160 m QSOs with MY GRID set (e.g. FN42 working CM48: 10 points, not 11). Set CATEGORY-POWER LOW: each QSO's points are unchanged and the score is the total x 1.5, rounded down; QRP is x 3. The Cabrillo CLAIMED-SCORE agrees with the window.
- [ ] **Tesla, RTC, RU3AX, ARRL Digital rescore.** /RESCORE an existing log of each: points move only at the edges (Tesla KN04->MN20 is now 24, was 28). Expected; existing logs keep their stored points until rescored.
- [ ] **RADIUS OF EARTH changes no points.** Set RADIUS OF EARTH to a different value and /RESCORE a WWL or European VHF log: the score is the same. The distance shown beside a call still follows the setting.

## Added 2026-12-28 -- BARTG SPRINT75 AND BARTG SPRINT PSK63 (issue 466; contest-factory, fldigi)

The same exchange, points and multipliers as the January Sprint; `uTestContestBARTG` holds them. Nothing has been seen live.

- [ ] **PSK63 is logged as PSK63.** Open a BARTG Sprint PSK63 contest with the radio in DATA (or PSK) and fldigi on its PSK63 modem. Log a contact: it earns 1 point and its Cabrillo line says `PS`. The operator sets the modem in fldigi; TR4W does not.
- [ ] **Sprint75 with a real RTTY engine at 75 baud.** The operator sets 75 baud in MMTTY or fldigi; TR4W does not.

## Added 2026-12-14 -- BARTG HF RTTY AND THE BARTG JANUARY SPRINT, TWO NEW CONTESTS (contest-factory, cw-keying, file-formats)

Two contests registered by id (`BARTG-RTTY`, `BARTG-SPRINT`; rules in `docs/ContestRules/BARTG/`). The unit tests (`uTestContestBARTG`) hold identity, schedule, bands, call areas, parse routing, export columns, score and the stated Digital messages; nothing has been seen live.

- [ ] **The HF time is keyed live.** Open a BARTG HF RTTY contest with an RTTY engine (MMTTY or fldigi). Run: Enter on a call sends `599 NNN NNN HHMM HHMM` -- the serial twice and the current UTC time twice, the SAME minute both times (the exchange holds LogSend's `,` then `.`). F6 (repeat) sends the serial and the time already sent. Check `,` and `.` are expanded in a Digital send (they are LogSend's CW cryptic characters; only the code was read).
- [ ] **The received time is required and kept.** Type `599 156 1749` in the exchange window: logged, serial 156; the Cabrillo QSO line's received column ends `1749`. Type `599 156`: refused with "The exchange ends with the four-figure UTC time". The sent column's time is the QSO's LOGGED time, not the one keyed -- check a QSO logged across a minute change.
- [ ] **The Sprint sends no RST.** Enter sends `NNN NNN` only; `156` alone is logged.
- [ ] **Multipliers.** W1AW then W0XXX/5 on 20 m: two call areas (K1, K5) and one country (K); HF counts them again on 40 m, the Sprint does not. The score shown = points x (countries + call areas) x continents (max 6).

## Added 2026-12-13 -- IMPORT PROGRAM MESSAGES FROM AN EARLIER CONTEST LOG (issue #461 part 1; lcl-ui, log-database, i18n)

Settings > Program message has a fifth button, "Import messages from an earlier contest log..." (`&L`). It opens a list of the other `.db` logs in the contest folder (`uPriorLogChooserForm`): file, contest, call, last QSO, QSO count; this contest under your call first, newest first. Next (or a double-click) reads the chosen log; Browse... picks any `.db`. Only the messages you CHANGED in that contest (`edited = 1`) and its stated "other" messages are offered, in the same preview as the `.cfg` import. Unit tests cover the reading, the order, the cells and the preview's group words (`uTestMessageImportDatabase`); no window has been seen.

- [ ] **The happy path.** Open a contest that has an earlier log of the same contest under your call in the contest folder (change a CQ, an EX and a DIGITAL message in the earlier one first, and the QSL message). Settings > Program message > Import messages from an earlier contest log. That log is listed FIRST; the open contest is not listed. Next: the preview shows only the messages you changed there, with Group "CQ CW", "EX phone", "CQ digital" (not "phone") and "Other message". Tick some, untick one, Import selected. Reopen Alt-P / the function-key window: the ticked ones are in force, the unticked one is as it was. Close and reopen the contest: the imported ones are still there.
- [ ] **Cancel changes nothing.** Cancel (and Escape) in the list, and Cancel in the preview: no message changes and nothing is shown (`tr4w.log` says "cancelled, nothing changed").
- [ ] **A log that cannot be read stays in the list.** Browse to a `.db` that is not a TR4W log (or an old log from before schema 4): a message box says why (the reason is English in every language for now), and the list is still open to choose another. Choose a log in which no message was changed: a message box says so and the list stays. Browse to the contest that is open now: refused, saying so.
- [ ] **Browse starts where the file dialog last was** -- that is the dialog's normal behaviour, not a defect.
- [ ] **The look.** The Memory program box's new button below the import one (box 30 px taller), the list's column widths (fitted to the text), "No other contest log was found..." under an empty list, on Windows, Mac and Linux, and in a language whose captions are wider (the new captions are untranslated in every catalogue).

## Added 2026-12-13 -- DIGITAL WINDOW: DUPES AND NEW MULTIPLIERS IN THE PROGRAM'S COLOURS (issue 460; lcl-ui, integrations)

Never drawn on screen; the token classes are unit tested (`uTestDigitalText`), the app builds. The rule is `LOGEDIT.ClassifyWorkingCall`, now shared with the WSJT-X decode colouring.

- [ ] **A worked call is in the dupe colour.** Log a call on this band and mode, then receive it again in the Digital window: it is drawn in the main window's dupe pair (the QSO-B4 status box's background behind it, its text colour on top), underlined, NOT struck out -- and a click still puts it in the call window.
- [ ] **A new multiplier is in the mult colour.** In a contest with call-derived multipliers (CQ WW: a new country or zone; WPX: a new prefix), receive a call that would be a new one: it is drawn in the new-multiplier status box's pair. A call that is both a dupe and a mult shows as a dupe. Section and grid multipliers are NOT marked here (no exchange or grid is known when the call arrives).
- [ ] **Readable on every background.** The coloured call reads on an RX line, a TX (sent, tinted) line and inside an exchange box.
- [ ] **A contest that ignores dupes marks none** (Internet Sprint, Youth Championship RF): a worked call is not in the dupe colour. **WSJT-X changed with it**: in those two contests its decodes are no longer highlighted as dupes either (the gate is in the shared rule); check that is wanted.
- [ ] **OPEN: your own call.** Nothing excludes MY CALL, so it may show in the mult colour on TX lines and in replies (WSJT-X only ever classifies the CQ caller). Say whether it should be excluded.
- [ ] **Marked once.** A call drawn before it was logged is NOT re-coloured after the QSO; only calls received afterwards are (known limit).

## Added 2026-12-13 -- DIGITAL WINDOW: A BOX REPLACES THE EXCHANGE; RIGHT-CLICK CAN BE ENTER (issue 460; lcl-ui, settings-config)

Never run on screen; the two rules are unit tested (`uTestDigitalClick`), the app builds.

- [ ] **A box replaces, a word appends.** Winter Field Day, the `2I GA 2I GA` audio: click the first box, then the second -- the exchange field reads `2I GA`, not `2I GA 2I GA`. Clear it; plain-click `2I` outside a box (or Ctrl+click), then `GA`: `2I GA`, appended word by word.
- [ ] **Right-click sends Enter.** Right-click the Digital pane: the menu opens with "Right-click sends Enter to the main window" unticked. Tick it (check `settings\tr4w.json` holds `RightClickSendsEnter: true`). With a call and exchange entered, a plain right-click in the pane does exactly what Enter in the main window does (sends the message / logs the QSO, focus back in the entry field the operator was in). Shift+right-click and Ctrl+right-click open the menu instead; untick it there; a plain right-click opens the menu again. Also try it from S&P with the exchange field empty: the same as Enter there.
- [ ] **The hint fits.** The label now ends `Shift+right-click: menu.` -- read it at the default window width and in German; say if it wraps badly or clips.
- [ ] **Preferences.** The MMTTY page's digital group shows "Right-click in the Digital window sends Enter", and ticking it there agrees with the menu's tick.

## Added 2026-12-13 -- DIGITAL WINDOW: THE CONTEST'S RECEIVED EXCHANGE HIGHLIGHTED (issue 460; lcl-ui, contest-factory)

Never drawn on screen; the run finder is unit tested (`uTestDigitalText`), the app builds.

- [ ] **Winter Field Day.** A WFD contest open, DIGITAL ENGINE = FLDIGI, PSK31. Play `C:\projects\psk31wav\wfd-exchange-psk31.wav` into fldigi (text `W4TA de W4AFC UR 2I GA 2I GA W4AFC`): `2I GA` is boxed (highlight-colour frame on the button face) TWICE, and the box reads clearly beside the underlined calls in the light AND a dark Windows theme. A plain click on `2I` or on `GA` of either box puts `2I GA` in the exchange field (one write, one space between); Ctrl+click on `GA` takes `GA` alone; a click on a call is unchanged.
- [ ] **No other contest highlights.** The same audio with a non-Field-Day contest open (e.g. CQ WW): nothing is boxed, and a click on `GA` takes `GA` alone.

## Added 2026-12-13 -- WINDOWS > DIGITAL: FLDIGI'S TEXT, CLICKABLE (issue 460; lcl-ui, integrations)

Never opened on screen; the form streams (Lint-LFMLoad) and the app builds.
With DIGITAL ENGINE = FLDIGI and fldigi running, open Windows > Digital and check:

- received text appears as lines; sent text in a differently tinted band; calls underlined in the highlight colour, a dupe call (this band and mode) in the dupe colours (see the entry above; no longer grey and struck out);
- the view follows new text; scrolled up (bar or wheel) it stays put while text arrives and the ring trims; scrolled back to the bottom it follows again;
- click a call with the call window empty: the call, UPPER-CASED, goes in the call window; with a call there, a plain click replaces it, Ctrl+click appends it to the exchange; a plain word goes to the exchange (one space between words, the exchange field's lone ' ' treated as empty); focus returns to the entry fields;
- Escape in the window stops fldigi transmitting (main.abort) and does not close it;
- with DIGITAL ENGINE = MMTTY the window shows the same hint line as for fldigi (the old "is shown when the engine is fldigi" line is no longer set) and, from 2026-12-17, MMTTY's decoded text;
- the window's position and open state come back after a restart;
- on Linux/macOS: the monospace font's hit-test (column = x div char width) lands on the word clicked.

## Added 2026-12-12 -- FLDIGI AS THE DIGITAL ENGINE (issue 460, stage 5; integrations, cw-keying)

Needs a real fldigi (PSK31, output to a dummy load or the radio off the air), with fldigi's rig control set to NONE (norig) and Settings.Digital.Engine = FLDIGI. **fldigi's own PTT setting keys the radio; TR4W does not** (NY4I, 2026-12-12), so set fldigi's PTT (serial RTS/DTR, or the radio's own VOX) inside fldigi.

- [ ] **A digital message goes out and fldigi returns to receive by itself.** In Digital mode press an F-key: fldigi shows the text in its TX pane, transmits it, and goes back to RX with no further action (the message ends with the `^r` token). Try a message holding a `^` (it must appear once on the air) and one with `&` and `<`.
- [ ] **Escape stops at once.** Press F-key with a long message, then Escape (stage 6 wires it): fldigi stops transmitting immediately, drops the rest, and the next F-key sends normally.
- [ ] **Kill fldigi mid-use.** Close fldigi: within a few seconds the notice line reads "fldigi is not answering..." and tr4w.log has ONE Warn; an F-key shows "Message not sent: fldigi is not answering" and queues nothing. Start fldigi again: "fldigi is answering again" and ONE Info line, and the next message goes out.
- [ ] **PTT is fldigi's.** During a send TR4W's PTT indicator stays off and no PTT line appears in tr4w.log; the radio keys only through fldigi's own setting.
- [ ] **No second program holds the radio.** TR4W owns the CAT port and fldigi has none (norig): confirm both run with the port open.
- [ ] **Each stage-4 method, against a real fldigi.** Capture the real reply of each and attach it to #460: `fldigi.version`, `fldigi.name_version`, `modem.get_name`, `modem.set_by_name`, `modem.get_carrier`, `modem.set_carrier`, `main.tx`, `main.rx`, `main.tune`, `main.abort`, `main.get_trx_state` (RX, TX, and TX during main.tune), `text.add_tx` (also with a control character, which goes as `text.add_tx_bytes`), `text.clear_tx`, `rx.get_data`, `tx.get_data`, `rxtx.get_data`. Check the parser accepts each.
- [ ] **The 5 s start guess.** `FLDIGI_TX_START_TIMEOUT_MS` (how long main.tx may take to show TX) is a guess: on a slow PC a good message must not be reported as never started.

## Added 2026-12-12 -- the digital engine in Escape, chaining, auto-CQ and the end-of-message job (issue 460, stage 6; cw-keying, integrations)

Run with fldigi as the engine, in Digital mode. NOT RUN. **The MMTTY half has its own list below** ("MMTTY remote mode", 2026-12-17): `uMmttyLink` now owns a window that receives MMTTY's registered message and hands it to `uMMTTY.mmttyProcessMessage`, so `mmttyTXIsOn` can become True. Nothing of it has run against a real MMTTY.

- [ ] **Auto-CQ repeats after each COMPLETED send.** Start auto-CQ: the next CQ starts AUTO CQ DELAY after fldigi returns to receive, not after a CW-timing estimate. tr4w.log shows `[Digital] message done; end-of-message job` once per CQ.

- [ ] **Escape stops at once and does not re-arm.** During an auto-CQ or a long F-key message, Escape: transmission stops immediately, and no further CQ starts (an aborted message runs no end job). Escape with nothing sending does its ordinary call/exchange clearing.

- [ ] **A failed fldigi message does not loop.** Close fldigi during auto-CQ: no repeating "not sent" every AUTO CQ DELAY.

- [ ] **SO2R: the swap at the end of a digital message.** With the SO2R swap-after-QSO setting on, the swap to the inactive radio happens when the digital message ENDS (the engine's done), in the same order as CW (auto-CQ arm, then the swap).

- [ ] **Chaining.** ALL MESSAGES CHAINABLE on: a second F-key during a send follows the first with a space. Off: the second message stops the first and goes out alone. (The rule is a GUESS mirroring CW; NY4I to confirm.)

- [ ] **K4 panadapter survives a pulled cable (#456, 2026-12-12; radio-factory, NOT RUN).** Network
  K4, panadapter open. Pull the Ethernet cable: within about 5 s tr4w.log reads `[... spectrum] link
  lost: no data for more than 5000 ms`, and the CAT link drops for silence too (#455), after which the
  log reads `CAT link down; holding the panadapter link`. Plug it back: the CAT link reconnects and the
  pan resumes WITHOUT reopening the window and without a 30 s wait. Also: key the radio (CW and SSB)
  and turn its display off with the pan open -- if the K4 stops sending frames then, the 5 s limit
  (`K4_SPECTRUM_SILENCE_LIMIT_MS`, a GUESS from `#FPS` 1..30) trips falsely and must be raised.

- [ ] **Kenwood TS-890/TS-990 over LAN drop a silent link (#457, 2026-12-12; radio-factory, NOT
  RUN).** Connected over LAN, pull the cable: within about 15 s tr4w.log WARNs the silence limit and
  the reconnect back-off starts; plug it back and the link (login included) returns, and the main
  window follows a VFO turned on the radio (AI2 is re-sent on every new link now). Also confirm a
  TS-990 answers `PS;` over LAN every 5 s (the limit is reasoned from it; only the TS-890 docs say so).

- [ ] **Open Log comes back in front (2026-12-04; lcl-ui, NOT RUN, Windows only).** With another
  program's window behind TR4W: File > Open Log, then New Contest. The restarted window is in front with
  the caret in the call field, and tr4w.log reads `[Startup] main window in the foreground: True`. If it
  reads False, look for `[OpenLog] Windows would not let the new copy take the foreground`.

- [ ] **Minimising the main window hides the other windows (#422, 2026-12-04; lcl-ui, NOT RUN, no unit
  test).** With the band map, dupe sheet, function keys, a radio panel, the rotator and a panadapter
  open, some overlapping: (1) minimise the main window: every TR4W window goes, one taskbar button stays.
  (2) Restore: the same windows return in the same places and stacking, one that was closed beforehand
  stays closed, and typing goes to the call field. (3) Quit from the taskbar while minimised and start
  again: they all reopen. (4) Wait over a minute minimised (the layout autosave) before (3). (5) Use
  Win+D and Show Desktop. (6) The rotator window's heading updates again after a restore. (7) Linux and
  macOS: the same, each window manager.

- [ ] **Contest time left panel (#243, 2026-12-04; lcl-ui, NOT RUN).** The decision is unit-tested
  (`uTestContestTimeLeft`); the panel has never been seen. It sits in the top band on the beam heading row
  (columns 24..31, row 6, left of the JA heading line) and exists only for a contest whose schedule is ONE timed period (CQ WW CW: yes;
  a QSO party, General QSO: no panel). (1) Open CQ WW CW with the PC clock (UTC) inside its weekend: the
  panel reads e.g. `12h 00min left` in the operator's own colours and steps once a minute; its tooltip
  reads `Ends 0000Z Mon` (the real end instant, not 2359Z Sun). (1b) Within the last hour: `42min left`
  on AMBER (palette ORANGE) with readable text; under 10 minutes `9:59 left` on RED (the ALERT COLOR),
  stepping EVERY SECOND; at the end `Contest over` back in the operator's colours, for one hour, then
  blank. While amber or red, change a colour in Preferences > Colors and Save: the warning stays; after
  the end, the panel is in the new operator colours. (2) Set the clock to the Friday before, within
  24 h: `Starts in 5h 30min` (tooltip `Starts 0000Z Sat`), never amber or red; more than 24 h before:
  blank. (3) A Georgia QP log: no panel. (4) Open LAST
  YEAR's CQ WW CW log during this year's running: it counts down (the log's dates play no part). (5) The text fits at the smallest and largest
  window scale and in a long translation (`Starts in` in German). The longest English text is
  `Starts in 24h 00min`: estimated (PIL, Arial Bold, not the LCL) at about 154 px in the 136 px cell at
  ws 17 (one fewer hour digit is still over the cell), so the panel is expected to SHRINK its font
  for the whole hours part of the lead-in (24 h to 1 h before the start) -- judge whether that reads. Running texts (`48h 00min left`, about 112 px) are estimated to fit. (6) SHOW CONTEST TIME LEFT
  (Preferences > Appearance, "Show time left in contest", default on): with (1) showing, untick and
  Save -- the panel goes at once, no restart; tick and Save -- it is back with the current text. With
  it unticked, restart TR4W: no panel. With a Georgia QP log, ticking it shows nothing.

- [ ] **Rotator window: current heading, call pre-fill, Stop turning (2026-12-04).** Unit tests only
  (loopback and byte tests); no controller and no window has been seen. Per rotator type on hand
  (table in `ROTATOR_BENCH_STATUS.md`): (1) Open Windows > Rotator: "Current heading" matches the
  controller's display and follows a hand turn; power the controller off: a dash within a few seconds,
  one log line, no repeats; power on: it comes back. (2) Turn, then press Stop turning mid-travel: the
  antenna stops. RC2800 especially (two commands sent back to back); DCU-1 `AS1;`. (3) RT-21 TCP:
  turn while the window is polling, then Stop within half a second of Turn; Find RT-21 while the
  window is open. (4) Type a call in the main window: the destination fills, nothing turns; clear the
  call: it clears; type your own text first: it is kept; open the window with a call already entered.
  (5) Orion and PstRotator: dash and a disabled Stop button. (6) The window's layout at its minimum size.

- [ ] **DX cluster window: server list and commands file (#415, #404, 2026-12-02).** Needs a real
  cluster and a window to look at; the leaves are unit-tested, and (2026-12-23) so is the real form's
  box while DISCONNECTED (`uTestClusterHostForm`); the live link, (3) and (4) are not.
  (1) One defined cluster with a name, current server the same address: the drop-down shows ONE entry,
  the named one. (2) Correct the address in Preferences and save while DISCONNECTED: the window selects
  the new address, Connect dials it, and tr4w.log shows no attempt at the old one. (3) Same while
  CONNECTED: the combo keeps the old address, the link stays up; then Disconnect (or let it drop): the
  combo switches to the new address before the retry, and tr4w.log has `no longer a defined cluster`.
  (4) Type a name that does not resolve: tr4w.log shows `Link reported: could not resolve '...'` before
  the `no socket error reported` line. (5) Commands menu: the two items at the bottom below a separator;
  Edit commands file makes `cluster_commands.txt` in the settings folder (never in the program folder)
  and opens it in the text editor; Show commands file in folder reveals the file in use; an edit appears
  the next time Commands is clicked; the two captions are never sent to the cluster. (6) A station
  with no country (MY CALL not placeable): picking a `{MY_CTY}` or `{MY_CONT}` line sends nothing and
  the console says why. On macOS and the Linux AppImage the first Edit must succeed (read-only shipped
  file). (7) THE SAMPLE ONLY SHIPS: with no `cluster_commands.txt` in the contest, settings or program
  folder, the first Commands click asks whether to use the sample. Yes: the copy appears in the settings
  folder and the menu pops with it (watch that it pops after the question, on gtk2 and macOS too). No:
  four built-in commands, no second question until restart, and Edit commands file still makes the copy.
  With the sample removed too, the console names `cluster_commands.txt.sample`. This source tree never
  asks while the untracked `tr4w/target/cluster_commands.txt` is there. (8) Installer: an upgrade leaves
  an existing `cluster_commands.txt` byte for byte and lays down the `.sample`. Neither the installer nor
  the Unix package has been built.

- [ ] **INITIAL EXCHANGE SOURCE (#391, 2026-12-02).** Unit tests drive FCONTEST's writer and the log
  replay; the window was never seen. (1) Preferences > Contest > Initial exchange: the last row is
  "Initial Exchange Source" under the bold note "Normally set automatically by the contest", the
  drop-down offers CONTEST DEFAULT, NONE ... CUSTOM, and the tooltip shows the help. (2) In a QSO party,
  type a DX call with CONTEST DEFAULT and with NONE: the DX prefix is filled in both times. (3) Change it
  MID-SESSION to NAME (with TRMASTER.DTA present) and type a call TRMASTER knows: the name is filled
  without reopening the log; tr4w.log has one `[FCONTEST] INITIAL EXCHANGE SOURCE = NAME` line. (4) Close
  and reopen the log: still NAME. (5) CUSTOM with a CUSTOM INITIAL EXCHANGE STRING such as `NAME QTH`.
  The contest matrix must run before release (it should move no contest: the default is untouched).
  -- GUI suite, Windows VM at 96 DPI, 2026-12-24, exe 68063e55: steps (1) to (5), in a Texas log. In (5) the call used has a name and no
  QTH in TRMASTER.DTA, so only the name was filled in. OPEN: the contest matrix.

- [ ] **K4 band display outside the band setting (#412, 2026-11-30).** Unit tests play the log's
  sequence with no radio. **NY4I, 2026-11-30: verified on the K4, "works as I expected"; the numbered
  steps he ran were not itemized.** On the K4 (network, AI5): (1) select 30m, then tune VFO A out of the band to
  about 12.9 MHz: the band display reads 20m and stays there, and tr4w.log shows ONE
  `[HandleBandReport] BN04 -- band setting changed` line and one `BN;BN$;...` re-query, not thousands.
  (2) Change band on the radio a few times, both VFOs: each change re-queries once and the display follows
  the frequency. (3) Reset Radio Ports: the band is right without touching the radio, and VFO B's band
  shows (on a new radio object it now comes from the FB the first BN$ re-query asks, not from BN$).
  Separately, pull the network cable for a reconnect: the band is still right afterwards (a reconnect
  asks no BN and no FA/FB -- `RT;XT;RO;FT;ID;MD;DT$;IF;` and the `$` set -- because Initialize runs
  once per object).
  (4) The same on a K3/K3S over serial, with AI0 and AI2. (The SetBand fix has no bench step: nothing
  in the program calls an Elecraft SetBand today; a band change goes by frequency.)
  (5) **Follow-up, committed in `633151e5c`: IF$ and the serial reopen.** The K4 no longer
  asks `IF$;` (the reference gives IF no `$` form; the log showed it answered by a second plain IF for
  VFO A), and an `IF$` reply, if one ever came, is dropped. On the K4: the connect and band-change
  lines in tr4w.log carry no `IF$` and no `XT$` (the K4 answered every `XT$;` with `XT?`, which
  switched VFO A's XIT off; `XT?` and `XT$` replies now change nothing), no `XT?` appears, and VFO A/B,
  RIT, XIT and split still show right after a connect -- turn XIT on at the radio, reconnect, and it
  stays on.
  On a K3/K3S over serial (the only path that still sends `IF$;`, from Initialize): note what the
  radio answers to `IF$;` and to `XT$;` (`IF$...`, a plain `IF...`, or `?`) and that VFO A is not
  overwritten by it -- if the K3 answers either with `?`, drop it from the serial Initialize string too.
  Then power-cycle the K3 with TR4W running: after `[ReopenSerialPort] ... reopened`, the radio's
  first BN logs `[HandleBandReport] BN.. -- band setting changed` and one re-query. Also whether the K3
  still answers `$` commands after the power cycle -- a reopen does NOT re-send `K31;` or the AI level
  (only the operator's startup command, if one is set, goes again).
  (6) **K4 on serial, TX test across a reopen (2026-12-02).** Put the K4 in TX test, power-cycle it with
  TR4W running: after `[ReopenSerialPort] ... reopened`, the next poll sends `TS;` at once (not up to
  5 s later), and the TX-inhibited state is back as soon as the radio answers. (Hamlib's Kenwood and
  Elecraft backends and `tools/radiosim` carry no `IF$` or `XT$`, so step 5's K3 question is still
  only the radio's to answer.)
  (7) **Auto-info across a power cycle, serial K3/K3S and K4 (2026-12-02).** With AI on (AI2), the serial
  poll is cut to `IF;` because auto-info supplies VFO B, and a reopen does NOT re-send the AI level.
  Power-cycle the radio with TR4W running, then turn VFO B on the radio: if the display does not follow,
  the radio came back with AI off and the reopen must re-send it (a decision for NY4I, not made here).

- [ ] **The server confirms each QSO: two machines (#407, 2026-11-29). BOTH ENDS MUST BE PROTOCOL 7**
  (deploy TR4WServerPy from branch confirm-407, or the in-tree tr4wserver of the same build). Unit tests
  use a stub link; netprobe uses loopback. Unrun in the program: (1) log, edit and delete with the link
  up: the Network window's "Not confirmed by the server" returns to 0 within a second or so, and
  tr4w.log shows no "did NOT store". (2) THE 11-29 CASE: with two stations connected, block station A's
  traffic to the server without closing the connection (a firewall drop rule on the Pi, or pull the
  Pi's side of a switch), log QSOs and one edit, wait. EXPECT: within about 10 to 15 s tr4w.log says
  "no reply from the server ... dropping the link"; the count shows what is owed; restore the traffic:
  A reconnects, resends them as new and edit messages, station B receives every one LIVE, the count
  returns to 0, the server holds each once. (3) A server with a full disk: the count stays up, the link
  does NOT cycle, and after space is freed and the link is reconnected the rows go. (4) A large resend
  (log a few hundred offline, then connect) and a restock of an emptied server, on the Pi: no drop in
  the middle, and say how long each takes (#381). (5) Over RF or Tailcat during CW transmission: count
  the drops the 10 s limit causes, and whether any was on a link that would have recovered.
  (6) Look at the status line in the Network window on Windows and gtk2, also in a long language.

- [ ] **Double-click on the band map (#403, 2026-11-29).** With spots arriving, double-click entries,
  including one in a partly visible column at the right edge: the map must not move between the two
  clicks and the spot clicked is the one tuned. After a single click the map resumes within about half
  a second. Arrow keys still scroll the selection into view.

- [ ] **NEXTBANDMAP as shown, and the beam outline (#406, #405, 2026-11-29).** Unit tests cover the
  list and the row choice only. With a live band map: (1) frequency order, press repeatedly: each press
  goes to the next entry shown, wraps at the end, and a spot arriving between two entries comes next.
  (2) Beam order with a turned rotator: the same, down the columns; the red outline sits on the spot
  closest to the beam and moves when the rotator is turned (by TR4W, by hand or from its controller;
  the order never changes with the beam, and the selection and scroll never change). With the rotator
  window closed the outline still follows. On the RT-21 TCP link, note that the map now holds the
  controller's one connection while visible; on a serial rotator it follows only if the port is open
  (startup or a turn). With the controller off, the outline falls back to the commanded heading. (3) Work a station with dupes hidden, press
  again: it goes on, not back to the top. (4) Window closed: the command still steps. (5) Two radios:
  plain NEXTBANDMAP with QSY inactive uses radio 2's band AND mode; `NEXTBANDMAP_ACTIVE` and
  `_INACTIVE` tune the radio named, also with BAND MAP SO2R DISPLAY on; the inactive one leaves the call
  window to OnDeck as before. Also check what the operating mode (CQ or S&P) is afterwards.
  (6) Plain `NEXTBANDMAP` with BAND MAP SO2R DISPLAY on: that setting can send the spot to the other
  radio and flips QSY INACTIVE RADIO, while the remembered place stays with the radio first chosen;
  check that repeated presses still advance. (7) Two Radio Mode off: `NEXTBANDMAP_INACTIVE` says it
  needs Two Radio Mode and nothing changes.

- [ ] **External logger key change with no restart (#393, 2026-11-28).** With a Club Log test key and one
  QSO delivered, save the real key without restarting: the row must not read stalled or Restart, and the
  next QSO must reach Club Log. Repeat after a rejected key has paused the logger: delivery resumes after
  Save. Check that the status line on the External Logger page and the longer note in the logger editor fit.

- [ ] **External logger: a new logbook or a new logger with no restart (#511, 2026-12-22).** Unit-tested
  with stub services only; never run against a real service. With a real WRL (or Club Log test) logger
  on: Save with a DIFFERENT logbook chosen. No restart message appears; the row reads Idle or Sending, not
  "Restart TR4W to apply"; the next QSO goes to the NEW logbook, and none of the old logbook's queued
  work does (look at both sites). Change the logbook back: the old queue resumes by itself. Add a
  second logger and Save: it takes the very next contact. Add a logger whose key is wrong: it says
  "Not sending" or pauses with its reason, never a plain "On". Open the External loggers window on a
  row that cannot Resync: the button is grey and its hint says why.

- [ ] **Resync on demand while a logger is switched off (#520, 2026-12-22).** Unit-tested with stub
  services and a temporary log; NEVER run against a real service, and the dialogs are bench-only. With a
  real WRL (or Club Log test) logger switched OFF and a few contacts that were never sent: Resync (the
  button, or the row's popup) asks first, naming the contest log file, the logbook (its name for WRL),
  and the count. Cancel: nothing is sent, nothing is queued, the row stays Disabled. Agree: the row
  reads "Resyncing (logger stays off)", the contacts arrive at THAT logbook and nowhere else, and the
  row returns to Disabled by itself. A contact logged meanwhile is not sent. Make the destination refuse
  (a wrong key): the row reads "Disabled (resync stopped: ...)" with the reason, and what was not sent
  stays queued. Close the log mid-batch: nothing resumes at the next start. DXKeeper and AC Log: Resync
  is grey while off, and the hint says why. Check the status colors (teal for resyncing) read apart
  from the others.

- [ ] **Linux keyring time limit in the app (#392, 2026-11-28).** The unit was measured on its own with an
  unanswered keyring prompt (30 s, then later calls at once) and with a working keyring. Not run: a true
  first start of the program on an account with no keyring. The original hang did not recur that day.

- [ ] **A first start asks the keyring nothing (#392, 2026-12-02; settings-config).** The settings save
  no longer stores a secret that is empty or still its built-in value (Server.Password's `TR4WSERVER`),
  and the load reads the vault only for a secret whose `<Name>Ref` the file carries. Unit tests use an
  in-memory vault; no real keyring has run this. (1) Linux, an account with no keyring (only the
  `session` collection; `ReadAlias default` answers `/`), no `settings/tr4w.json`: start TR4W, OK in New
  Contest. The log is created, the program continues at once, no prompt, and `tr4w.log` has no
  `[Keychain]` line. (1b, 2026-12-02) Same account, no `settings/tr4w.json` again: in the setup wizard
  add a radio with NO password, and a cluster and an external logger with none; finish. No wait, and no
  `[Keychain]` line: an empty library password no longer asks the keyring to delete an entry unless the
  file carried its `...Ref` or this session stored it (`uKeychain.SecretMayBeStored`). (1c) On an account
  WITH a working keyring: give a radio a network password, save, restart, clear the password, save; the
  entry `TR4W/...` is gone from Seahorse ("Passwords and Keys"). (1d) If a remove ever times out, the
  wait is 10 s (a store or read 30 s) and the `[Keychain]` line says `did not answer a remove request
  within 10 seconds`. (1e) With a stored password and the keyring LOCKED, clear the password and save: if
  an unlock prompt appears, is 10 s enough to answer it? A remove that runs out of time turns the keyring
  off for the rest of the session, stores included (the latch is shared). (2) Same account: set a Hamscore password in Preferences and save. Expect at most 30 s
  once, then one `[Keychain] ... cannot be saved` warning in the log and no dialog. (3) A Mac with the
  current `tr4w.json`: start twice; the second start logs no `could not be read back ... holds no such
  secret`. (4) Any platform: set SERVER PASSWORD to something other than `TR4WSERVER`, restart, and
  check that Preferences and a server connection use the changed password (before this change it came
  back as `TR4WSERVER`). Then set it back to `TR4WSERVER`, restart, and check it stays.

- [ ] **Two radio rules with real radios (2026-11-28).** Unit tests cover the rule with no radio only.
  (1) Two radio mode off, both skip boxes ticked: Alt-B and Alt-V reach every band. (2) Mode on, both
  radios connected, radio 2 on 20 m: Alt-B skips 20 m. (3) Switch radio 2 off: within the serial reply
  timeout 20 m comes back and the quick command line says radio 2 is not connected. (4) In-band lockout:
  the same three steps by clicking a spot on radio 2's band. (5) Preferences > Operating > Two radio:
  the options are grey with the mode off and live when it is ticked; Save is enabled by the tick. Not yet
  seen on a screen.

- [ ] **REF exchange in the entry window (2026-11-28).** REF CW and SSB: `599 75` for F5ABC logs
  department 75; `599 005` for a station outside France logs serial 5; a bare `75` logs too.

- [ ] **Linux windows not yet looked at (2026-11-28).** On a high-DPI screen: the Cabrillo summary
  window (it doubles to 1320 px tall), the other Preferences pages, the radio editor and Edit QSO opened
  on their own, the message editor and List of commands, About, Zones. Function Keys labels stay blank
  until the first click (as before the change). Dupe sheet and other tool windows still open small.

- [ ] **Club Log test mode notice (2026-11-28).** With a test API key: one on-screen notice, and one
  result line per upload in tr4w.log.

- [ ] **ARRL DX power, on the air side (2026-11-27).** Unit and export tests cover the files; nothing has
  sent or edited it in the app. With a DX call (say DL1xx) in ARRL DX CW and `MY POWER` = `KW`: (1) the CQ
  exchange and F-key memories send `5NN KW`; (2) the sent-exchange line in the main window shows `KW`;
  (3) Edit QSO on a logged contact: change the power box to `100`, save, export: Cabrillo sends `100`;
  (4) change `MY POWER` mid-contest: later contacts and messages follow, earlier ones keep their power;
  (5) in ALL JA, Edit QSO refuses `100` as a power class.

- [ ] **QSO parties, DX entry in the entry window (2026-11-27).** The same rule now covers the other
  parties whose DX stations send a country (release notes); try one that accepts `DX` (Illinois: `DX`,
  `DL` and the prefilled value all log) and Florida: The exports and the refusal are
  tested; the prefill has been seen only by a unit test (the headless entry skips it). In a Florida log
  with a Florida station: (1) type `DL1ABC` and move to the exchange: it holds `DL`; Enter logs it. (2)
  `KP4ABC` gives `KP4`; `W1AW`, `VE3ABC`, `KH6ABC`, `DL1ABC/MM` and `KG1S/MON` get no country. (3) Replace
  `DL` with `DX`, then Enter: refused with `A DX station sends its country prefix: DL`, the entry kept.

- [ ] **TRMASTER.DTA and call history reload with no restart (2026-11-20).** Unit-tested
  (`uTestLiveDataSwap`) and nothing seen on a screen. (1) Open a contest, type a call so SCP has
  used the file (`W1AW`, partials show), then Help > Download TRMASTER.DTA. The status line says
  `TRMASTER.DTA downloaded -- Super Check Partial is using it now` and the entry window keeps
  working; type a call you know the new file changed (or one it added) and the partials/name
  reflect it WITHOUT a restart. On Windows this is also the first time a download replaces a file
  SCP already read: it must succeed (before, the open handle blocked the replace). (2) With a QSO
  half typed (call and exchange in the boxes), run the download: nothing in the boxes changes.
  Log the QSO; it saves normally. (3) SS CW or SSB with USE CALL HISTORY FILE on: log a QSO with a
  call the history file has, then Help > Download call history. The message ends `; it is in use
  now (N calls)`. The logged call still prefills with what you LOGGED, a never-worked call from the
  new file prefills with the new text, and a call only the old file had no longer appears in the
  possible-call strip. (4) A failed download (cut the network) says
  `TRMASTER.DTA download failed` and SCP keeps answering. (5) `tr4w.log` has
  `TRMASTER.DTA reloaded from <path> (<n> bytes)` and `[CallHistory] ... stored`.

- [ ] Radio editor, HamLib model ID and the HamLib version tooltip (2026-11-17). (1) Edit an
  IC-7100, Advanced tab: with "Drive through HamLib" clear the HamLib model ID box is greyed; tick
  it and the box enables, empty, with greyed prompt text naming the registered id ("3070 (default)"
  or similar) -- confirm the prompt is not clipped in the widened 90 px box, also in a non-English
  UI. (2) Type a different rig_model, save, and connect: `tr4w.log` should say
  `HamLib rig_model <n> (operator override)`; clear the box and reconnect: `(per-model default)`.
  (3) Change the type to another radio: the typed id is cleared. (4) Hover "Drive through HamLib":
  the tooltip names the HamLib version (e.g. 4.7.2). On a station that never used HamLib this is
  the first load of libhamlib-4.dll -- note whether the first hover is noticeably slow. Rename or
  remove the DLL and hover in a fresh run: the tooltip says the version is "not available".

- [ ] DXLab Commander as a radio (issue 172, 2026-11-16). `uRadioDXLabCommander` is written from
  DXLab's "Commander TCP/IP Messages" (2019-07-11) and tested only against a fake peer. Set up
  Commander driving a real rig, then pick "DXLab Commander" with host 127.0.0.1 and port 52002 (the
  third port of the Net Serv block). Set `DEBUG LOG LEVEL = TRACE` so `[Commander TX]` and
  `[Commander RX]` are logged. The document leaves these open, and the driver was built to survive
  either answer to each:
  (1) **Does Commander keep a connection open after it answers?** The log says so once per connect:
  "keeps the connection" or "closes after each reply". DXKeeper closes after every command.
  (2) **Does a message need a terminator?** None is sent (`COMMANDER_MESSAGE_TERMINATOR = ''`). If
  Commander never answers the first `CmdGetFreq` (the log shows "no answer from"), try CR/LF there.
  (3) **Does a set command draw a reply?** Any reply would show as a `[Commander RX]` line for a field
  nobody asked for.
  (4) **CmdSendTX on your rig.** After three unanswered queries the driver stops asking for the
  session, and the log says "this rig does not report TX". Key from the radio and check the TX
  indicator follows.
  Then check the program's behaviour. Frequency and mode follow the rig, including a VFO knob turn,
  within about 250 ms. A band-map click tunes the RX VFO, and it does not reset split
  (`CmdSetFreq`/`CmdSetMode`, never `CmdSetFreqMode`). A QSX click puts the TX on VFO B and turns
  split on, and the RX frequency must NOT move: this is `CmdQSXSplit` with Dual and the TX mode left
  alone. Split shows on and off. PTT works (`CmdTX`/`CmdRX`), and Escape unkeys. Close Commander:
  the callsign goes to the alert colour, and it recovers when Commander is restarted. Switch the rig
  off while Commander runs: Commander should then answer `.000`, and the alert colour stays on.
  On a machine whose Windows decimal separator is a comma, tune to a non-whole-kHz frequency
  (14025.5): it is sent as "14025,500". Confirm Commander puts the rig on 14.025.500 and not
  somewhere else.
  **CW by CAT through Commander (2026-11-17).** Pick "CW by CAT" as the profile's CW output for the
  Commander radio, then send CW from TR4W on a real rig. Each message goes out as one
  `<command:7>cwchars<parameters:N><text>` (look for it in the `[Commander TX]` lines). Confirm:
  (a) the text keyed is the text sent; (b) a long message (a full function-key memory, well past 30
  characters) is not cut short -- TR4W sends it whole because the document states no limit; (c)
  Commander's own keyer speed is used -- TR4W cannot set it (there is no speed message), so moving
  TR4W's WPM changes nothing on the rig; (d) there is no way to abort -- Escape withdraws a message
  only if it has not left TR4W's queue yet (the log says "withdrawn" or "keyed to the end"); (e)
  press a second function key in the middle of a message: TR4W cannot interrupt the first, so expect
  the second to be keyed after it, not instead of it -- say which it is. Also
  note what the rig keys for the prosign tokens (`+ < = ! ^`, sent as literal characters because
  the document says nothing about prosigns), and whether a `<` inside the text upsets Commander.
  Check that TR4W's "sending" state does not end long before the rig stops keying (the busy window
  is estimated from TR4W's speed, not Commander's).

- [ ] Bundled HamLib 4.7.0 -> 4.7.2 (issue 46, 2026-11-16). Only libhamlib-4.dll changed; the other
  three DLLs are byte-identical. Unit tests pass and all 36 symbols uHamLibDirect binds are exported,
  but nothing has talked to a radio. With a HamLib-backed radio (not a native driver), serial AND
  network (rigctld-style host:port) if one is available: connect, confirm the log shows version
  "Hamlib 4.7.2", frequency/mode follow the radio, set frequency and mode, PTT if used, split if the
  radio has it, and a clean disconnect/reconnect (Reset Radio Ports). Check the CI-V address,
  serial speed and timeout still take effect (rig_set_conf paths in uRadioHamLibDirect). Confirm the
  model numbers of the radios you use still match the list (4.7.x renumbers nothing known, unverified).
  Also launch from the 64-bit installer build and confirm the DLL resolves with the three support DLLs.

- [ ] A shared setting too long for the network is told at entry, link up or down
  (issue 315, 2026-11-16). `uCFG.ShareWithPeers` now shows the existing notice
  ("<NAME> was not sent to the other stations: it is N bytes and the network carries
  255.") on the status line with a beep whenever a SHARED setting's value is over 255
  UTF-8 bytes, whether or not the multi-op link is up; `SendParameterToNetwork` no
  longer shows it (it still refuses and logs). **No ordinary window reaches it today:**
  the only routes that share are `SetCFGCommandValue` (Auto-CQ delay, a function-key
  macro's boolean toggle in `uProcessCommand`) and the Cabrillo summary's CATEGORY-* values, none of which can be that
  long, and Preferences does not share at all (see the issue). So the check is a
  regression check: with two stations linked, change CATEGORY-POWER in Tools > Edit
  Cabrillo Summary and confirm the peer still receives it and NO notice appears; and
  toggle a shared boolean (FARNSWORTH ENABLE) from a function-key macro with the link
  down and confirm only the usual `NAME=TRUE` line is shown.

- [ ] New Contest checks MY CALL against the "I am in ..." box (issue 167, 2026-11-15).
  At startup, choose ARRL 10 with MY CALL W1AW and the box CLEARED: OK asks once
  ("You did not tick ..."); Yes (the default, Enter) creates the contest as entered,
  No, Escape and closing the question each go back to the dialog as it was left,
  box unchanged. Then Canada Day with a VE call cleared, and New England with a VE
  call ticked (asked) and a W4 call cleared (NOT asked). tr4w.log shows
  `[NewContest] country file for the "I am in" check: ... loaded` once at startup and
  the `asking the operator` line. Repeat one case from File > Open Log (no country-file
  line: the running table is used). On gtk2, confirm the buttons may be in the other
  order and Yes still creates. A contest with no stated region (IARU, POTA) never asks.

- [ ] New QSO parties #114/#124/#131/#115/#110: create Alabama, New Jersey, West Virginia,
  Arkansas and Kentucky logs for
  in-state, out-of-state and DX entrants; check setup prompts and typed
  county-line refusal on screen. **Since #317 (2026-11-13) the host state is a
  DOMESTIC multiplier, not a separate totals row:** in state, Alabama's first
  county must add TWO to the domestic count per mode (county + AL), WV's and
  Kentucky's two once overall, Vermont's two per mode; the state must show as
  worked on the remaining-multipliers list, no "AL"/"WV" prefix row may
  appear, and reopening the log (and a /RESCORE) must give the same totals.
  Since #318 the UDP `<ismultiplier2>` (live, after Edit QSO, and after the
  full-log resend) and the hourly report's Mults column must show TWO on that
  first county QSO of each scope, and the hourly Mults column must add up to
  the totals window's domestic count.
  A second band/mode must not repeat either multiplier. Check two-county
  entry creates two separate records and W8WVA pays once per band/mode,
  K4KCG (Kentucky) once per band/mode, and WR5P (Arkansas) 200 for every
  valid QSO.
  County-suffixed bonus-call matching is fixed by the shared state-party matcher (#111); confirm on screen.

- [ ] New QSO parties Kansas #121, Iowa #120 and South Carolina #111 (built 2026-11-15,
  matrix records not yet frozen): in-state and out-of-state logs. Kansas: 105 county
  multipliers out of state, 64 in state with every county counting once as KS, FT8
  an X-QSO, KS0KS 100 once. Iowa: 99 / 162, the first in-state county adds two
  (county + IA), DC typed is Maryland, FT8 an X-QSO, JS8 counts. South Carolina:
  an SC entrant scores 2 with an SC county and 4 with anyone else, county + SC per
  band and mode, WW4SF/CHAR pays its bonus once per band and mode, Cabrillo PH/CW/RY.

- [ ] Export 3830 reports for Alabama, New Jersey, West Virginia, Arkansas and Kentucky and compare multiplier
  columns with the events' real 3830 forms. Direct form retrieval was refused;
  the classes currently use the base combined Mults column.

- [ ] Function-key Ctrl/Alt banks follow the keyboard wherever the focus is (issue #3,
  2026-11-15). The press is now `uAppInputHooks.KeyDownBefore`; the release is a 75 ms
  timer on the function-key window that runs only while a Ctrl or Alt bank is shown.
  With the function-key window open, and focus in turn in the call field, the band
  map, the function-key window itself and the log grid: hold Ctrl (Ctrl labels
  appear), release (plain labels back within a blink); same for Alt; hold Ctrl then
  add Alt (Ctrl labels stay -- Ctrl wins, as the key sends), release Ctrl with Alt
  still held (Alt labels). Press Ctrl-F1 and Alt-F1 from the band map and confirm the
  message sent matches the label. Hold Alt and Alt-Tab away and back (plain labels
  on return, not stuck on Alt). **Open question from the original report:** tap Alt
  alone (the menu bar arms on Windows), then press Ctrl -- note whether the labels
  move and whether Fn keys work before Esc/click; and open and close a menu, then
  repeat. Linux gtk2: the same, plus a bare Alt tap. Right-double-click an F-key with
  Ctrl and Alt both held now opens the Ctrl row (it opened the Alt row before).
  AltGr arrives as Ctrl+Alt on Windows, so typing `@` or a euro sign on a European
  layout now flashes the Ctrl labels in ANY window (the cluster console, a
  Preferences field), not only in the call and exchange fields; judge if that bothers.

A **living list**, not a log. An item goes in when a change lands that no
automated gate can check, and comes **out** when NY4I confirms it. Items that
pass are deleted from here; if the result is interesting it goes into the
document that owns the area (`RADIO_BENCH_STATUS.md`, `D12_HARDWARE_TEST_PLAN.md`,
`CW_Keyer_Factory_Plan.md`) rather than accumulating here.

**Triage, 2026-11-01.** All 423 open items were classified against the tree and the
git history for the 5.x release (`RELEASE_ROADMAP_5X.md`). Nothing was ticked: no open
item has citable confirmation from NY4I. Four were found stale and are marked `[-]`
(withdrawn, with the reason on the line); delete them when you next edit this file.
The list of what NY4I still has to check, by release gate, is
`BENCH_CHECKLIST_NY4I.md`. Plain-bullet items were converted to `- [ ]` checkboxes afterwards (2026-11-01), so every item can be ticked.

**"Does it open" is meant to be covered by a gate.** `Invoke-MenuSmoke.ps1`
drives the converted dialogs and is meant to fail when one does not produce a
window -- but see the DISTRUST item below: on 2026-08-29 it reported success
for runs in which Preferences never opened. So nothing below is asking whether
a dialog appears; every item is about whether what appears is CORRECT, which is
the part no gate reaches.

**Windows UI triage, 2026-11-11.** [GUI_BENCH_TEST_PLAN.md](GUI_BENCH_TEST_PLAN.md)
identifies screen/form and local-data batches the Python tester can perform;
[GUI_BENCH_RESULTS.md](GUI_BENCH_RESULTS.md) records exact-build evidence.
NY4I selected the frequently updated main executable, not a worktree build.
Available equipment is the K4 and DX cluster only. A Windows-only sub-result
does not close a checkbox that also requires Linux/macOS, 150% scaling,
saved-value verification, another device or a real external service. The older
claim below that an agent cannot review screenshots is superseded by this
Python-plus-reviewed-captures workflow; a window merely opening still is not a pass.

**Why this exists.** Every defect NY4I found during the Phase 3/4 conversions was
invisible to the lints, the unit tests and the golden corpus: a
swallowed menu, invisible entry fields, a double caret, a window collapsed to
400×200, the "most recent configuration" button vanishing, `K3Sio 2` for a radio
named `K3S`, Escape not closing a dialog, a settings field accepting letters, and
a message key written with four bytes of garbage on the end. The gates are good
at what they cover; this is the list of what they cannot see.

---

## Added 2026-12-10 -- ENTER AFTER CORRECTING THE CALL; NEW CONTEST BOX UNTICKED; CALL HISTORY SWITCHED ON (lcl-ui, contest-factory)

- [ ] **Enter after a correction.** CQ mode, type a wrong call, Enter, arrow up, correct it, Enter. The cursor goes to the exchange window, prefilled when the call is known, with no "Not enough info" message and nothing sent. Enter in an empty exchange window still gives the message.
- [ ] **Backspaced call.** CQ mode, Enter on a call, then backspace the call out (no Escape). Type another call and Enter: the call and exchange are sent again.
- [ ] **Stale prefill.** With a call history file, Enter on a known call, change it to another known call before logging, Enter. The exchange changes to the new call's and nothing is logged until the next Enter. An exchange you typed yourself is never replaced.
- [ ] **S&P stale prefill; TXON/TXOFF.** S&P: Enter on a known call, correct it to another known call, Enter. The exchange changes and nothing is sent or logged until the next Enter. TXON then TXOFF in the call field switch PTT, clear the field, key nothing and log nothing.
- [ ] **Read-only settings file.** Mark settings\tr4w.json read-only and start TR4W. A warning names the file. "Make it writable" clears the flag and changes save. "Continue without saving" leaves the file alone and no second warning appears.
- [ ] **Unknown call, then corrected.** CQ and S&P: Enter on a call that is in no list, correct it to a known one, Enter. The known call's exchange appears; nothing is sent or logged until the next Enter.
- [ ] **A worked station is still looked up.** Marconi Day: work a member, change band, type the same call: the MC number is prefilled.
- [ ] **ARRL 10 and the greeting.** A W5 with a number is refused with a message; a DL with a number logs. After a refused DL exchange, the next W5 earns no DL multiplier. With no name known, a message with ~ sends no greeting.
- [ ] **Box ticked and cleared.** New Contest, a contest with an "I am in" box: tick it, leave the row empty, clear it. OK is enabled again.

## Added 2026-12-10 -- MARCONI CLUB A.R.I. LOANO QSO PARTY DAY, A NEW CONTEST (issue #450; contest-factory, file-formats)

Unit tests cover the class and the real engine's parse and multiplier sheet. No contest-matrix record has been frozen yet. Nothing has been checked on screen, against a real export, or against the sponsor's real member list.

- [ ] **Non-member.** New contest, Marconi Club QSO Party Day, "I am in club" UNTICKED. Log 20 m CW `599 001`, then 40 m `MC260` from another call. F2 sends `5NN <serial>`, never your everyday state. The first QSO scores 1 and the second 5. The second is a multiplier.
- [ ] **Member.** New contest, box ticked, `MC123` in MY MEMBER NO. F2 sends `5NN MC123`. Typing `FL` in that row keeps OK disabled.
- [ ] **Cabrillo.** `CONTEST: MCD-QSO-PARTY`. Each QSO line reads freq, mode, date, time, my call, sent RST, `MC123` or the serial, call, received RST, `MC260` or the serial.
- [ ] **ADIF.** Run adifmt on the export. For a member there is no `MY_STATE` at all, and STX_STRING is `599 MC123`. For a non-member, SRX holds the received serial and SRX_STRING is what was typed. No `APP_TR4W_NONCOMPLIANT_*` tag appears.
- [ ] **Multipliers and score.** The same member counts once on 20 m and again on 40 m, never twice on one band. The score is points x members.
- [ ] **Member list download.** Help > Download call history for this contest fetches https://www.marconiclub.it/List_Members_MC.csv into the writable `CallHistoryFiles\MCD-QSO-PARTY.txt`. The file reads `!!Order!!,Call,Exch1`, then `CALL,MCnnn` rows, and holds NO names. tr4w.log says how many rows were kept and how many refused.
  - A second download straight after answers "current" (304), or reports it.
  - With USE CALL HISTORY FILE on, typing a member's call pre-fills `MCnnn`; a non-member's call pre-fills nothing.
  - With the network off, the download fails and the old file is unchanged.

## Added 2026-12-08 -- RTS KEYING ON A PORT SHARED WITH CAT; EVERY [Keyer] LINE NAMES THE KEYED LINE (issue 446; cw-keying, serial-port-io)

Issue 427 was bench-confirmed for DTR on one radio. RTS on a shared port has only a unit test (`uTestKeyerPortApply.Test_ASharedPortKeysRTSOrDTRAndRTSWins`, a recording port that is never opened). Every `[Keyer]` open, shared-attach, failure and `CW will not key` line now ends with `DTR=<setting> RTS=<setting>, CW on <DTR|RTS|no line>`, the last part from `CWKeyingLine`.

- [ ] **K2 (or any serial radio whose keying cable uses RTS), CAT and keyer on the same COM port, keyer RTS = CW, keyer DTR = OFF, polling on.** Start TR4W. EXPECT one `[Keyer] ... is ...'s CAT port: keying on the radio's port (open=True), no second handle: DTR=OFF RTS=CW, CW on RTS` and NO `Cannot open COMn`. F1 in CW: EXPECT the rig keys the CQ by RTS, the frequency display keeps updating, and the rig is not left keyed after the message.
- [ ] **The same, keyer DTR = CW as well.** EXPECT the line ends `CW on RTS`, and the rig keys exactly as above (RTS wins; DTR stays where the keyer put it at attach).
- [ ] **The same with the port held by another program at start.** EXPECT the attach line with `open=False` and `DTR=OFF RTS=CW, CW on RTS` (or, if the radio had not created its port object yet, `... will not key until it does: DTR=OFF RTS=CW, CW on RTS`). Record what F1 logs: `CPUKeyerCannotKeyReason` tests only for NO port object, so a borrowed port that is closed is NOT reported as `CW will not key` today (read from the code, not run).
- [ ] **Reset Radio Ports, then F1.** EXPECT RTS still keys with no restart (the rebuilt radio lends its port again).

---

## Added 2026-12-07 -- THE MAIN WINDOW'S "WK" CELL NAMES THE CW METHOD THAT WILL KEY (cw-keying, lcl-ui)

The cell (`mweWinKey` / `pnlWinKey`) now shows what `ActiveCWKeyer` will key with -- each adapter's `MethodLabel` -- instead of only the WinKeyer. `tr4w.log` gets one `[CW] method is now <label>` line per change.

- [ ] **K4 on COM5, keyer DTR = CW, RTS = PTT, no WinKeyer, CW BY CAT off.** EXPECT the cell reads `DTR`, not dimmed, and `[CW] method is now DTR` in the log. Set the keyer DTR to PTT and RTS to Nothing, Save: EXPECT `CW: none`, dimmed.
- [ ] **WinKeyer connected.** EXPECT `WK3 v31` (or your keyer's family/version) once it opens; unplug it / disable it and Save: EXPECT the cell falls back to the CPU keyer's line (or `CW: none`), matching what F1 actually keys.
- [ ] **CW BY CAT on (K4).** EXPECT `CAT`.
- [ ] **SO2R: radio 1 CW BY CAT, radio 2 DTR keying.** Swap radios: EXPECT the cell follows (`CAT` <-> `DTR`) at each swap.
- [ ] **The cell is about four characters wide.** EXPECT `CW: none` and `WK3 v31` to be readable, not clipped -- and in a translated catalogue too. If clipped, the cell needs widening in `VC.TWindows[mweWinKey]` (lcl-ui).
- [ ] **Reset Radio Ports.** EXPECT the cell keeps (or regains) the right label with no restart.

---

## Added 2026-12-07 -- DTR KEYING ON THE CAT PORT WHILE THE RADIO IS POLLED; NO CAT PTT IN CW (issue 427; cw-keying, radio-factory)

The keyer now borrows the radio's open port when its keyer port IS the CAT port (`LogRadio.AttachKeyerToCATPort`), and `tPTTVIACATForRadio` sends neither TX; nor RX; in CW.

- [ ] **K4 serial, CAT and keyer both on COM5, keyer DTR = CW, RTS = PTT, polling on.** Start TR4W. EXPECT in `tr4w.log` one `[Keyer] ... keyer port COM5 is ...'s CAT port: keying on the radio's port (open=True)` line and NO `Cannot open COM5`. F1 in CW: EXPECT the K4 keys the CQ by DTR, the frequency display keeps updating, and NO `TX;` / `RX;` in the CAT trace around the message.
- [ ] **PTT VIA COMMANDS on, CW.** Same as above. EXPECT a Debug `PTT ... skipped: CW is keyed on its own line` per send, and RTS (PTT) drives the rig.
- [ ] **PTT VIA COMMANDS on, SSB with a voice file (DVK).** EXPECT `TX;` before and `RX;` after, as before this change.
- [ ] **Reset Radio Ports, then F1.** EXPECT CW still keys with no restart (the rebuilt radio lends its port again).
- [ ] **Power-cycle the K4 mid-session** (the port reopens after silence). EXPECT CW keys after it recovers, and PTT/CW lines are not left asserted.
- [ ] **FT-857D (the tester's case), DTR keying on the CAT cable, polling on.** EXPECT the frequency shows AND DTR keys.

---

## Added 2026-12-04 -- EDITING DIALOGS ASK BEFORE LOSING CHANGES, ON ESC, CANCEL AND X (lcl-ui)

One question, `uLCLFormHelpers.MayCloseWithChanges`: "Save your changes before closing?", Yes (default) / No / Cancel, titled with the dialog's own caption. Run each check by Escape, by the Cancel button and by the window's X.

- [ ] **Untouched closes at once.** Open each of: Preferences > Radios Add and Edit, CW keyers Add and Edit, UDP Add and Edit, the external logger editor (Add and Edit), Band plan, Edit Message (Alt-P, a row), Tools > This Contest's Values. Close without touching anything. EXPECT no question. In particular an untouched NEW radio (no type) and NEW keyer (no port) must not ask.
- [ ] **Changed asks.** Change one field in each and close. EXPECT the question. Cancel: the dialog stays with the change. No: it closes and the change is gone (reopen to see). Yes: saved as OK would save; a value OK would refuse (keyer with no port, UDP port 0, Edit Message with an unknown {word}) shows OK's message and the dialog STAYS open.
- [ ] **Changed back is not a change.** Type a character and delete it, then close. EXPECT no question.
- [ ] **OK never asks.** OK / Save in each dialog closes without the question.
- [ ] **A grid with a cell open** (Band plan, This Contest's Values). Type in a cell and, WITHOUT leaving it: (a) press Esc ONCE -- EXPECT the cell edit is undone and the dialog stays (no question); (b) press Esc a SECOND time -- EXPECT the dialog closes with no question if the cell was put back; (c) type again and click the X with the cell open -- EXPECT the question, and Yes stores the typed value. Record what Esc once vs twice actually does on Windows, gtk2 and cocoa.
- [ ] **External logger: a logbook list loading.** Edit a logger with a key so the drop-down loads; close while it loads without changing anything. EXPECT no question, and the window closes when the load ends. Change a field, close, answer No while it loads: EXPECT ONE question, not a second when the load ends.
- [ ] **Preferences: Add/Edit while an editor is showing.** Open the radio editor (Edit), change a field, then press Edit (or Add) in Preferences again. EXPECT the question; Cancel keeps the editor in front with the change; No reloads it with the new choice; Yes saves the first edit and then opens the new one. Same for CW keyers and UDP. With the editor UNCHANGED, Add/Edit reopens it on the new choice with no question.
- [ ] **This Contest's Values, Yes in the question** runs OK's own confirmations; answering its "Also correct contacts already logged?" with Yes leaves the window on the correction step. The correction step itself does not ask on close (it changes nothing until its button).
- [ ] **NOT DONE: the setup wizard** still closes without asking (Save has no meaning mid-wizard; it needs its own wording -- see the report).

---

## Added 2026-12-03 -- TOOLS > THIS CONTEST'S VALUES (issues 241, 300, 401, 418; lcl-ui, settings-config, log-database)

- [ ] **The window, SS.** New Contest ARRL SS with MY PREC = M, station default B; log one QSO. Tools > This Contest's Values. EXPECT: MY PREC shows M, Source "this contest", Station default B, Logged contacts M, a drop-down of Q A B U M S; MY CALL and the categories read-only below, Edit Cabrillo Summary opens its window and the line updates after it. Tick Follow the station on MY PREC, OK: one confirmation naming M -> follow the station (B), then "Also correct contacts already logged?" with No the default (Enter and Esc both No). Log a second QSO; close and reopen: EXPECT the window shows MY PREC "follows the station" (B), the FIRST QSO still exports M, the second B.
- [ ] **The correction step.** Change MY PREC to U, OK, answer Yes. EXPECT MY PREC ticked, "Only contacts holding" defaulting to the value sent before (M), From log record 1; Change the QSOs: the confirmation lists counts and says the log is backed up first; after it, a backup in `settings\backup`, one audit line per value in tr4w.log, Club Log / WRL replace the contacts.
- [ ] **Operator.** In the window type a new Operator (and a bad one: red, named under the grid, OK refused). EXPECT the main window's operator panel changes as Login does; the correction offers only the old operator call, never "every contact". In a multi-op log a peer's rows are untouched.
- [ ] **Tools > Correct Station Facts** opens the same window on its correction step; an UNEDITED wrong MY ZONE can be ticked and corrected there (the old dialog's job).
- [ ] **View / Edit Log > Change Common Values** (never opened on screen): change Operator on contacts holding one call, after the backup and confirmation; EXPECT only those rows change and the grid reloads. Check on macOS too.
- [ ] **Edit QSO, right-click Operator.** EXPECT the menu shows "Change in all records..." (and NO cut/copy/paste: the popup replaces the native one -- judge whether that is acceptable); with an unsaved edit it refuses with a message; otherwise the window opens on the Operator row, and Edit QSO closes if a correction ran.
- [ ] **Preferences.** Open Preferences > Station, press "This contest's values...", change a value: EXPECT the page shows the new value after the window closes; the button sits under the contest note without overlap at 100% and at 14 pt.
- [ ] **Layout on gtk2 and cocoa** (column widths are 96-dpi fixed; the checkbox column and pick-list editor were never seen there).

---

## Added 2026-12-02 -- HELP > HOW DO I...?: KEYS AND MENU COMMANDS FROM A QUESTION (issue 396 stage 4; lcl-ui, i18n)

The search is unit-tested over the real menu and key tables (`uTestHowDoI`), and the window is streamed and driven through its edit box there, but it has never been SHOWN.

- [ ] **Open it.** Help > How do I...? is the first row of the Help menu. EXPECT a window titled "How do I...?", the caret in the box, an empty grid with the headings Command / Key / Menu, and the hint under it saying nothing here runs a command. Escape and Close both close it.
- [ ] **The CW speed question.** Type `how do I change my CW speed`. EXPECT CW speed (Alt+S), CW Speed Up (PgUp), CW Speed Down (PgDn) among the first rows, each with its menu path (Alt- / Commands). PgUp and PgDn typed in the box move the caret and do NOT change the CW speed (the window is modal).
- [ ] **Other questions.** `export cabrillo` (Tools > Commands > CAB first, File > Export > Cabrillo with Ctrl+Alt+B close behind), `pgup`, `band up`, and a nonsense sentence (grid empties; the line says keys with no menu entry are not listed).
- [ ] **Layout.** The Menu column takes the window's width and the grid fills to the right edge with its vertical bar; widen and narrow the window; read the wrapped hint at the bottom beside Close at 100% and on the Linux runner's scaled fonts. Report any clipped column.
- [ ] **A translated UI** (German): the window's captions follow the language once the catalogues carry them. This window searches the TRANSLATED menu captions and paths plus the key text -- unlike Preferences, there is no English command name per row -- so an English question finds a command only where its translation kept the English words (German `CW speed` does today). Say whether English questions must work in every language.
- [ ] **Typing towards a question.** Type `how do I` slowly: say whether the window's own row (Help > How do I...?) showing as the only answer mid-typing reads as noise, and whether it should be left out of its own results.

## Added 2026-11-26 -- WAE: QSOs SENT IN A QTC ARE MARKED IN THE LOG AND NOT OFFERED AGAIN (issue 385; log-database, contest-scoring, multi-op-network)

The mark was written through the old `.TRW` file, which this build does not write, so on a new log no QSO was ever marked sent and the next QTC offered the same ones again. It now goes to the SQLite log by row, in one transaction. Unit-tested on a real log; never run in the program.

- [ ] **Non-European station (QTC sender), new WAE log, no `.TRW` in the contest folder.** Log at least 15 QSOs with EU stations. Put a further EU call in the call window and press the QTC key. EXPECT "QTC 1/10" and a send window listing the first ten QSOs. Send all ten (Enter through the book) and answer Yes to "QSL 1/10 ?". Then call a different EU station and ask for a QTC again. EXPECT the book to start with the 11th QSO, none of the first ten.
- [ ] **The mark survives a restart:** close TR4W, reopen the log, and ask for a QTC. EXPECT the same as above: none of the first ten. Edit QSO on one of them: nothing in it changed, and tr4w.log has no "[QTC] ... NOT saved" line.
- [ ] **A stopped book:** start a book, send three, press Stop, answer that QTC 3 was confirmed. EXPECT the next book to start with the 4th QSO of the stopped one.
- [ ] **Multi-op (two stations, TR4WServer):** send a QTC book on station A. EXPECT no error on B, and on B the same ten QSOs not offered in B's next QTC book (B received the marks as edits).
- [ ] **A log with a `.TRW` left beside it** (a log migrated from 4.x): the QTC works as above and the `.TRW`'s date does not change.

## Added 2026-11-26 -- WAE QTC: THE CONFIRMED COUNT IS LOGGED, A SERIES SAVES ALL OR NOTHING, WHO MAY BE REPORTED (contest-scoring, log-database, multi-op-network)

A stopped series is logged as `n/<confirmed>` (was the offered count); a series and the marks on its QSOs are one transaction, counted and sent only after it commits; a book no longer offers X-QSOs, zero-point QSOs or the receiving station's own QSO by base call (DL1AA/P = DL1AA); the receive window refuses a line naming our own station; a deleted QTC record counts nowhere; a second book in a session starts at nothing sent (the LCL form had dropped the reset). Unit-tested on a real log, including the Cabrillo `QTC:` lines; never run in the program.

- [ ] **Stopped send:** non-EU station, ask an EU station for a QTC (QTC 1/10 offered), send 6, press Stop, confirm message 6. EXPECT six rows in the log each showing `1/6`, the Cabrillo's six `QTC:` lines carry `1/6`, and the next book is `QTC 2/...` starting at the 7th QSO.
- [ ] **Second book, same session:** right after a saved book, ask another EU station. EXPECT the send window starts at line 1 with nothing marked sent.
- [ ] **Short receive:** EU station, receive `2/10`, enter 4 lines, save and say Yes to saving a short series. EXPECT four rows logged `2/4`, and the QSL on the air is `QSL 2/4 TU`.
- [ ] **Own QSO refused on receive:** type our own call (or our call with `/P`) in a received line. EXPECT the status line "That QSO is with us: a QTC may not report it back" and the caret stays on the call.
- [ ] **Not offered:** mark a QSO X-QSO, log one on 160 m, log one with the receiving station's call plus `/P`. EXPECT none of them in the next book.
- [ ] **A refused save (full disk, D:):** fill the disk, send a book to the end and say QSL. EXPECT the status line says not saved, the window stays open, the QTC count and score do not move, and no QSO is marked; free space, press Next (or Stop): EXPECT it saves once, without asking about message N again.

## Added 2026-11-26 -- PREFERENCES: PLACED ROWS NO LONGER CLIPPED, NETWORK HINTS FLOW, CW OUTPUT WIDER, ALERT COLOR HAS A CONTROL (lcl-ui)

A placed block (`uPrefsForm.NewGeneratedBlock`) is now as wide as its page by anchors; in 5.1.3 it copied a 150 px width from a page that had not been shown, and every row control at x=330 was cut off. `uTestPrefsLayout` measures it on a shown form; it had not been run when this item was written.

- [ ] **The nine pages on Windows, Linux and macOS:** Band Map, Hardware, Station, SCP, Network, Audio, Two-radio, WSJT-X, Bands. EXPECT each page's lower rows to show their captions AND their controls (check box, drop-down, text box) inside the page, with no sideways scroll. The last row on each can be scrolled to. On Bands, the band plan's Edit... button shows and opens the editor.
- [ ] **Network page on Linux (gtk2):** the Tailcat hint, the "a single letter" hint and the TR4WServer note do not overlap the rows below them. Each row moves down as far as its hint needs.
- [ ] **Hardware > Radios > Station profile:** CW output 1 and 2 show `Radio keyer port (COM6)` whole, and a long `WinKeyer [...]` entry too. The open list shows whole items on Windows and Linux. The drop-downs end inside the group box.
- [ ] **Appearance > Colors: "Alert Color"** is a drop-down above the band map colours. Pick another colour and Save. EXPECT a disconnected radio's name and frequency to take the new colour at once, and the "QSO not saved" / "Log read-only" panel to use it the next time it shows. An inhibited key-up's `INH` box uses it too. Restart: the choice is kept.

## Added 2026-11-26 -- A NETWORK RADIO KEYS CW ON ITS OWN SERIAL KEYER PORT (cw-keying, radio-factory)

`uRadioConfigApply.SlotPortNamesFor` gives a radio of ANY transport its keyer port; only the CAT port is serial-only. Before, a network radio never got one and F1 keyed nothing, in silence. Unit-pinned (`uTestKeyerPortApply`); no line has been seen to move.

- [ ] **Network K4 (K4D-278), keyer port COM6, keyer DTR = CW, keyer RTS = PTT, profile CW output RADIOPORT, no WinKeyer, CW by CAT off.** Start TR4W (or Activate the profile). EXPECT in `tr4w.log`: `[Keyer] Radio 1 keyer port COM6 open: DTR=CW RTS=PTT`. Press F1: the rig keys the CQ on DTR, and PTT asserts on RTS before the first element and drops after the last (PTT VIA CAT must be OFF for the K4, or `PTTOn` uses CAT and RTS never moves). Check the PTT delay and the hang time by ear.
- [ ] **The same with COM6 unplugged or held by another program.** EXPECT `[Keyer] Radio 1 keyer port COM6 is not available for keying: <reason>` at start, and on F1 ONE `[Keyer] CPU keyer: CW will not key Radio 1 -- keyer port COM6 is configured but not open ...`; a second F1 logs nothing more. Reset Radio Ports or Activate: it may say it once again.
- [ ] **Keyer DTR and RTS both set to something other than CW.** F1 logs ONE `... neither DTR nor RTS is set to CW`.
- [ ] **A serial radio with a keyer port** (any station that keyed DTR before): unchanged, plus the new `open` Info line.
- [ ] **SO2R, two radios naming the same keyer port.** Both lines say `open`; each radio keys its own DTR/RTS role on the shared port.

## Added 2026-11-22 -- TOOLS > CORRECT STATION FACTS: A WRONG MY ZONE FIXED ON QSOs ALREADY LOGGED (issue 223; log-database, lcl-ui, integrations, multi-op-network)

Built in an edit-only session: the store and its transaction are unit-tested (`uTestLogStore`), the dialog and what follows the commit (rescore, UDP, server, the edit events) are NOT. Use a COPY of a real log with Club Log and/or WRL configured (a test logbook), and a CQ WW log -- NOT EUHFC/KVP: there MY ZONE is the licence year, which is `year_sent` and is not in this tool; the CQ zone column there holds MY CALL's CTY zone.

- [ ] **CQ WW, wrong MY ZONE, every QSO.** Log 10 QSOs with MY ZONE = 4 (you are in 5), let Club Log / WRL deliver them. Tools > Correct Station Facts..., CQ zone, 5, record 1. EXPECT: the question says it CHANGES ALL PRIOR CONTACTS, names 10 QSOs, says "4" now, says the log is backed up first, and Cancel is the default (Enter and Esc both cancel). Answer Change: EXPECT `settings\backup\<log> before correction <UTC>Z.db` holding the zone-4 log, ONE `STATION CORRECTION:` Info line in tr4w.log (field, old, new, count), the log rescored (points of same-zone QSOs change), and Club Log / WRL each show the 10 contacts REPLACED (not duplicated) with MY_CQ_ZONE 5.
- [ ] **From record n.** Repeat with record 6: only records 6 on change; the question says "every contact from log record 6 on". Check that the record number matches what the operator would count in the log window (notes and deleted QSOs are counted).
- [ ] **UDP and the multi-op server.** With UDP contact broadcast on (N1MM-style listener) and a server connected: one `contactreplace` per changed QSO; the server's log carries the edits. With the server DISCONNECTED: connect later and EXPECT the resend (rows are `server_dirty`).
- [ ] **A multi-op peer's QSOs** in the log (assumed rows): corrected locally, NOT sent from this station (the confirmation says how many).
- [ ] **A read-only log** (locked log opened read-only): the command refuses with "the contest log is read-only" and asks nothing.
- [ ] **A large host-state party log** (a second domestic key, e.g. a party with two-county keys): time the announce after the commit -- the second key is replayed per row (O(n^2)); say whether it is acceptable.

## Added 2026-11-22 -- RESTORING THE LOG FROM A BACKUP: THE ENGINE ONLY (issue 242 stage 1; log-database)

There is NO menu item or button yet: the chooser is stage 2 (lcl-ui), waiting on NY4I's ruling on the UX. The engine is `uLogRestore` (`ListRestoreCandidates`, `RestoreLogFromBackup`) behind `uLogStore.LogStoreRestoreLog`, unit-tested on temporary logs. These items need a real run once stage 2 exists, or a small test harness calls the engine on a copy of a real contest log. Use a COPY, never a live log, and close TR4W first.

- [ ] **Restore from the periodic backup after deliberately corrupting the log.** Log 20 QSOs with BACKUP LOG FREQUENCY = 5, close TR4W, overwrite a few KB in the middle of the `.db` (not the first 100 bytes). Restore from `settings\backup\<log> periodic.db`. Expect: the log opens with the backup's QSOs (up to the last backup); `<log>.db.damaged-<UTC>Z` holds the corrupted file byte for byte, with its `-wal`/`-shm` beside it under the same name; no `-wal` is left beside the restored log; tr4w.log has `[LogRestore]` lines for every step.
- [ ] **Restore an OLDER backup** (a `before schema <n> to <m>.db` from an earlier build, or a `before clear` one). Expect: the restore is accepted, the next open upgrades it (and takes its own `before schema` backup first), and the QSO count matches what the backup held.
- [ ] **External loggers configured (WRL or Club Log)**: restore a backup taken after some QSOs were delivered. Expect the warning (`SLogRestoreDeliveryNotice`) and NO automatic change to what is sent; say whether the wording is right, and whether a backup taken BEFORE the first delivery (no warning today) should warn too.

## Added 2026-11-22 -- FLRIG IS A NATIVE RADIO, OVER XML-RPC (issue 5; radio-factory)

The radio type "FLRig (XML-RPC)" (config token `FLRIG`, unchanged, so an existing FLRig profile loads it) now talks to FLRig's XML-RPC server directly instead of through HamLib. Nothing here has touched FLRig: method names were read from the `flrig.exe` 2.0.12 string table, argument and answer types from Hamlib's `rigs/dummy/flrig.c`, and the tests use constructed responses (`uTestFLRigXmlRpc`). Setup: start `C:\radio\flrig-2.0.12\flrig.exe` driving the K4, confirm its XML-RPC server is on (default port 12345), then in TR4W pick "FLRig (XML-RPC)" on the network link with host 127.0.0.1 and port 12345, "Drive through HamLib" UNTICKED. Set `DEBUG LOG LEVEL = TRACE` to see `[FLRig TX]` / `[FLRig RX]`.

- [ ] **Connects.** `tr4w.log` shows `[FLRig] answering at 127.0.0.1:12345, driving "<rig name>"` and `[FLRig] rig modes: ...`. Paste that modes line into the issue: it is the K4's real `rig.get_modes` list, and the write mapping depends on it.
- [ ] **Capture one real answer of each kind** (TRACE lines): `rig.get_vfoA`, `rig.get_modeA`, `rig.get_ptt`, `rig.get_split`, `rig.get_AB`, `rig.get_modes`. In particular: does `rig.get_vfoA` come back as plain text or as a `<double>`? Both decode; the capture should become a golden test.
- [ ] **Frequency and mode follow the K4** on VFO A and VFO B, including CW-R and DATA / DATA-R if the K4's list has them.
- [ ] **Band-map click tunes the K4** (`rig.set_vfoA`), and a mode change sends the K4's own spelling (`rig.set_modeA`).
- [ ] **Split** from the `-` entry and from a band-map QSX: VFO B gets the TX frequency (`rig.set_vfoB`), split goes on (`rig.set_split 1`), and the split indicator follows `rig.get_split`.
- [ ] **PTT by CAT** (`rig.set_ptt`): keys and un-keys the K4. Classified NOT CONFIRMED until this passes; if it does, move "FLRig (XML-RPC)" to the confirmed list (constructor plus `uTestRadioPTTByCAT`).
- [ ] **Un-key after a dropped link:** key by CAT, kill FLRig, un-key in TR4W (nothing happens: no link), restart FLRig. On reconnect the log says `the rig was keyed when the link was lost -- sending rig.set_ptt 0` and the K4 is in receive.
- [ ] **Connection reuse:** TR4W asks for HTTP/1.1 keep-alive (`hoKeepOrigProtocol`). While connected, run `netstat -an | findstr 12345` twice a few seconds apart: ONE `ESTABLISHED` line that stays is reuse; a growing pile of `TIME_WAIT` lines means FLRig closes after each answer and every poll (seven requests every 250 ms) opens a new connection. Indy reconnects silently in that case, so the log will NOT show it -- report what netstat shows.
- [ ] **Switch the K4 to VFO B inside FLRig.** The log should say `FLRig reports VFO B active`. TR4W still treats A as the receive VFO; report what the main window showed, so following B can be designed.
- [ ] **FLRig with no rig connected:** TR4W shows the radio connected but not operational (`rig.get_vfoA` answers 0), and recovers when FLRig reaches the rig.
- [ ] **CW is NOT offered by CAT** for this radio, on purpose: FLRig's `cwio_*` methods drive FLRig's own DTR/RTS keyer, not the K4's CAT text. If NY4I wants CW through FLRig's cwio, that is a design question (it has no stop method in the 2.0.12 method list).

---

## Added 2026-11-22 -- PTT BY CAT: "NOT CONFIRMED" IS LOGGED, "NOT SUPPORTED" IS SHOWN (issue 36; radio-factory)

Each radio now carries what the wiki "TR4W Feature to Radio Feature Matrix" says about PTT by CAT: confirmed (K4, K3, KX3, TS-590 and sixteen Icoms), known absent (IC-746 and IC-718), or not confirmed (everything else). Nothing is refused: the PTT command is still sent exactly as before. With "Key the transmitter with a CAT command" ON, a not-confirmed radio gets one `PTT via CAT is enabled but not confirmed for <radio>` line in `tr4w.log`, and a known-absent radio gets a notice on the main window, with a beep. Each radio is reported once per session. Unit-pinned in `uTestRadioPTTByCAT`.

- [ ] **IC-746 or IC-718 (or the IC-746 chosen with no radio attached), PTT via CAT on:** at startup the notice line reads `Icom IC-746: PTT via CAT is not supported by this radio...`, and `tr4w.log` has the matching WARN. Press Reset Radio Ports: NO second notice.
- [ ] **A not-confirmed radio (for example a TS-480, an FT-991 or an IC-7300MK2), PTT via CAT on:** no notice; `tr4w.log` has exactly one `not confirmed for` line per session.
- [ ] **A confirmed radio (K4, K3, IC-7300...):** neither a notice nor a log line, and PTT by CAT still keys the radio.
- [ ] **PTT via CAT off:** nothing for any radio.
- [ ] **IC-7000 keys by CAT** (`$1C $00 $01`). The matrix says Yes and it is declared confirmed, but `uRadioIcomLegacy`'s header says the family's `$1C` TX-status READ NAKs. If the set NAKs too, it moves to known absent.
- [ ] **If a "not confirmed" radio keys correctly by CAT on the bench**, report the model: it moves to the confirmed list (its own constructor, plus `uTestRadioPTTByCAT`) and the wiki matrix should get a Yes.

---

## Added 2026-11-22 -- THE FLEX (SMARTSDR API) PINGS, AND TR4W DROPS A SILENT LINK (issue 6; radio-factory)

The SmartSDR API driver (Radio Control Port = TCP 4992) now sends `ping` once a second after the radio's `H` line, and the base drops the link after 10 s with NOTHING received, then reconnects through the normal back-off. `keepalive disable` is STILL sent, so the radio never drops TR4W. Nothing here has touched a radio: the spelling `ping` comes from AetherSDR (a third-party client), not from Flex's documentation. Unit-pinned in `uTestRadioKeepAlive`. Set `DEBUG LOG LEVEL = TRACE` to see `[FlexAPI TX] C<n>|ping` and the reply.

- [ ] **The radio answers the ping with keepalive disabled:** connect, idle on one frequency for a minute. `tr4w.log` shows a `ping` about once a second and an `R<n>|0|` reply to each. An `R<n>|<non-zero>|` (logged as `Command error response`) still counts as traffic, but report it: it means the spelling or the state is wrong.
- [ ] **Pull the Ethernet cable from the radio (or power it off) with TR4W connected:** within about 10 s the log says `has sent nothing for ... treating the link as down and reconnecting`, the radio panel goes to the alert colour and the frequency blanks. Put the cable back: it reconnects on its own and the frequency returns. Before this change the radio stayed "connected" with a frozen frequency.
- [ ] **No false drops:** an hour of normal operating, including a SmartSDR GUI connecting and disconnecting as a second Multi-Flex client, gives NO `treating the link as down` line. AetherSDR grants a 5 s grace while a Multi-Flex client connects because ping replies can stall; if a drop appears at that moment, report it.
- [ ] **Only after all three pass, and as a separate decision:** whether to switch `keepalive disable` to `keepalive enable`.

---

## Added 2026-11-22 -- THE TOTALS SHOW BOTH MODES' MULTIPLIERS IN ONE CELL (issue 55, NY4I's option (a); lcl-ui, contest-scoring)

Where a contest counts multipliers BY MODE (ARRL 10 Meter and most QSO parties), the totals grid used to show only the ACTIVE mode's multipliers (`Ph Dom`, `Ph DX`). Now each multiplier row shows every mode that is active or has QSOs, in the QSO rows' order: label `CW/Ph Dom`, cell `12/6` (CW first). A zero beside a count is written (`0/6`); all zeros are blank, as one zero always was. With ONE such mode the row is exactly as before (`CW Dom` / `Ph Dom`, one number). One deliberate change: with DIGITAL the active mode, a by-mode contest used to write NO multiplier label (the numbers slid up a row); it now says `Dig Dom` -- or `CW Dom` in the Louisiana QSO Party, which counts digital multipliers with CW. Contests that do not count multipliers by mode are untouched. Rules: `uTotalsModeText` (unit tested, including a measured fit of `123/456` in the All column at the smallest WINDOW SIZE); which modes: `uTotal.ChooseTotalsMultModes`.

- [ ] **ARRL 10, both modes worked:** log a few CW and SSB QSOs with new domestic and DX multipliers on each. The four rows read `CW - ` / `SSB QSOs` / `CW/Ph Dom` / `CW/Ph DX`, the All column `n/m` with CW first, and the numbers match the multiplier windows for each mode. Switch the radio between CW and SSB: the labels and numbers do NOT change with the active mode.
- [ ] **ARRL 10, one mode only:** a fresh log on CW: the rows read `CW Dom` / `CW DX` and one number each, as before. Switch to SSB with no SSB QSO yet: `CW/Ph Dom` `n/0`.
- [ ] **Narrow window:** shrink the main window to its narrowest (the smallest scale). `CW/Ph Dom` and a two- or three-digit pair are whole, not clipped. If a cell had to shrink its font, `tr4w.log` says so (`had to shrink to fit`) -- note which and by how much. Repeat at FONT SIZE 2 and with 150% Windows scaling.
- [ ] **A QSO party that counts by band AND mode** (a by-band one, if any is open): the pair appears in each band column, the narrowest cells. Is `12/6` readable there at the smallest scale?
- [ ] **A digital QSO in ARRL 10** (if one is ever logged; the contest does not exclude digital today): a third number appears, `CW/Ph/Dig Dom` `n/m/k`. Say if that is wanted.
- [ ] **Linux / macOS:** the substituted font is wider than Arial; check the narrow-window case there.

## Added 2026-11-22 -- THE LOG GRID: BOLD CALLSIGNS, RIGHT-ALIGNED NUMBERS, SOFT VERTICAL RULES (UI refresh proposal, "Band strip and log grid"; lcl-ui)

Every log grid (the main log, the B4 list, View/Edit Log, Log Search) changed in four ways, all in `uLogGrid`. The callsign column is BOLD (other columns, and every heading, keep the window's font weight); the column is measured in the bold font too, so it may be a few pixels wider than before. The serials (QsS, QsR), the QSO POINTS and the FREQUENCY are right-aligned, heading and value alike (points and frequency were centred). Column order, headings and the row height are unchanged. **A finding, not a softening:** before this, a data row drew NO grid lines at all -- the paint never reached the LCL's line drawing -- so SHOW GRIDLINES only ever affected the heading row. With SHOW GRIDLINES on (and always in View/Edit Log and Log Search, whose grids keep the option), each data row now has a 1 px VERTICAL rule in a colour derived from the window colour (`LogSoftRuleColor`: a light grey on white, a dark grey on a dark window). Horizontal lines on data rows are still absent, as they were. The rules are `uLogGrid`'s `LogSoftRuleColor`, `LogCellFontStyle`, `LogColumnAlignment` and `LogRowColors`, unit tested in `uTestLogGridStyle`.

- [ ] **Ordinary, deleted and X-QSO rows, selection off:** a log holding all three. Ordinary black, deleted red, X-QSO grey -- all three tell apart at a glance, including the bold callsign in red and in grey.
- [ ] **The same three, SELECTED:** select each in turn (click it in View/Edit Log; on the main log the newest QSO is selected while typing). The pale-blue band moves; red stays red and grey stays grey. Is grey on the pale blue still readable (it measures 2.9:1)? Red and grey are the same LIGHTNESS and differ only in hue -- say if they are hard to tell apart, which is a colour-vision question for the defaults, not something this change altered.
- [ ] **Clear selection while typing:** type in the call field after logging; the newest row's band is the pale blue, not a saturated focus colour, and nothing else in the log is highlighted.
- [ ] **Vertical rules:** Preferences, SHOW GRIDLINES on, then off. On: thin light rules between columns down every data row, visible but quieter than the heading's lines. Off: none on the main log. Check View/Edit Log and Log Search too (rules always shown there).
- [ ] **Nothing clips, 100% and 150% scaling:** a long callsign (e.g. `VP2V/W1AW/P`) in bold is whole, not ellipsised, at the default window width and at the narrowest the window allows. Repeat with Windows display scaling at 150% and at a large main window text size. The number of visible log rows at the same window size is the same as before.
- [ ] **Right-aligned numbers:** points and frequency line up on their last digit down the log; the points and frequency headings sit over the right edge of their values. Say if a heading reads as crowded against the column to its right.
- [ ] **A long translated heading:** run with `--lang ru` and `--lang de`; a right-aligned heading longer than its column ellipsises from the right like the others.
- [ ] **Custom colours:** set a dark log background and light text (Preferences > Colors, the log window). The rules are a slightly lighter shade of the background and still visible; deleted red and X-QSO grey still read.

## Added 2026-11-22 -- THE RADIO PANEL SAYS "ACTIVE", AND THE RIG'S VFO IS BOLD (UI refresh proposal, "Radio display"; lcl-ui, i18n)

The Radio 1 / Radio 2 windows gained a fourth row: a bold `Active` label, shown on the ACTIVE radio's window only, beside the cyan tint (the tint and its colour are unchanged). The other window keeps an empty row, so the window is about 22 px taller than before. The VFO readouts now right-align, and the VFO the RIG names (A or B) keeps the bold while the other drops to regular weight (it was already greyed); an unknown VFO leaves both bold, as before. The frequency text, RIT, XIT and SPLIT are unchanged. Rules: `uRadioPanelState`, unit tested.

- [ ] **Two radios, SO2R:** open Radio 1 and Radio 2. `Active` and the cyan sit on the same window. Swap the active radio (the usual SO2R swap key, and focus-follows-radio if used): both move together, at once, and the other window's row goes blank.
- [ ] **One radio:** with only Radio 1 configured, its window says `Active`; with no radio active at all, neither does.
- [ ] **Not the VFO:** with the rig on VFO B, the `Active` label does not move or change; only the readouts' weight does. Switch A/B on the rig: the bold follows within a poll.
- [ ] **Right-aligned readouts:** the last digits of VFO A and VFO B line up. Does the text sit too tight against the panel's right bevel? (No inner padding was added, so the readout keeps exactly the width it had.)
- [ ] **Smallest size, 100% and 150% scaling:** shrink each window to its minimum. `Active`, both frequencies (a VHF frequency included) and the status text are whole. Repeat with Windows display scaling at 150%.
- [ ] **A saved window position from before:** a window restored at its old, shorter size grows to the new minimum on open rather than clipping the new row.
- [ ] **A longer translation:** run with `--lang ru` and `--lang de` (the new entries are untranslated, so they show English today; check again once Weblate has a word). The label spans the whole row, so it should fit; say if it clips.
- [ ] **Accessibility:** the label's AccessibleName is `Active radio`; it reaches nothing on win32 today (lcl-ui, issue 278). Nothing to see, recorded so it is not mistaken for done.

## Added 2026-11-22 -- THE BAND STRIP AND SCORE CELLS ARE FLAT; THE POINTS TOTAL IS BOLD (UI refresh proposal, "Band strip and log grid"; lcl-ui)

The totals grid's cells, its IDLE band headers and the `0 Pts` cell lose the recessed (grooved) edge for a flat 1 px rule. The rule's colour is the cell's own background blended a fifth of the way toward its own text (`uScoreCellStyle.FlatRuleRGB`, unit tested): `$C0C0C0` on the default Windows button face, lighter than the background on a dark palette. It is drawn by the LCL's own `TCustomPanel.BevelColor` (`TElementPanel.FlatRule`), so no bound, bevel width, font face or size changed and the columns sit exactly where they did. The ACTIVE band's header is untouched: solid blue, white text, the widget set's own edge. `0 Pts` is bold (`PointsTotalBold`); with BOLD FONT already on, nothing changes. Two abutting cells each draw their own frame, so the line BETWEEN cells is 2 px and the outer edge 1 px -- the one thing to judge hardest, because NY4I rejected a fixed-colour 1 px rule on the Mac ("I see no lines at all") and a 2 px one ("hideous") in 2026-09 (`uElementPanel`'s bevel note).

- [ ] **Idle versus active, 100%:** change band a few times. The blue header moves with the band and looks exactly as before; the other headers and every totals cell read as flat cells with light lines, and a number still ties to its band column at a glance.
- [ ] **150% Windows scaling:** the same check. Do the 2 px lines between cells look heavy or uneven next to the 1 px outer edge?
- [ ] **`0 Pts` bold:** the total is visibly heavier than its neighbours but not shouting. Log a large score (or a contest with a 7-digit total) at the smallest WINDOW SIZE: is the bold total shrunk or clipped? A shrink is logged in `tr4w.log` as `[Layout] pnlTotalScore had to shrink to fit` -- say if one appears.
- [ ] **Custom colours:** give WHOLE SCREEN (the totals cells' role) a yellow or light blue background and restart: the lines are a darker shade of that colour, not grey. (The totals cells take their colours once, at startup, in `uMainGrids.BindMainGrids`; whether a change shows WITHOUT a restart was not traced -- say what you see. Each panel re-derives its line whenever its own colour changes, so a live path would carry the line with it.)
- [ ] **Dark theme:** a dark background with light text (custom colours, or a dark gtk2 theme on Linux): the lines are a little LIGHTER than the cells and still visible.
- [ ] **macOS:** the Mac was where the earlier rule failed. Are the lines visible, and not heavy?
- [ ] **MAIN WINDOW NO BORDER on:** `0 Pts` has no frame at all (as before); the totals grid keeps its light lines (it never followed that setting).
- [ ] **Undo if it is wrong:** `FlatRule := False` on those panels in `uMainGrids.BindMainGrids` / `HighlightTotalsColumn` puts the groove back; say which.

## Added 2026-11-22 -- THE MULTIPLIER WINDOWS ARE FLAT (UI refresh proposal, "Multiplier and related grids"; lcl-ui)

The remaining-multiplier windows (the generic one and DX / domestic / zone / prefix) no longer gradient a worked cell. In HIGHLIGHT mode: a NEEDED multiplier is the window's own text (black on white by default), no fill; a WORKED one is a FLAT BLACK cell with white text (the window's text colour under the window's colour -- NY4I's ruling of 2026-11-22, the pre-refresh black without its fade; it replaced a first muted-grey treatment); a BACKUP WANTED one (worked fewer than BAND MAP WORKED MULT LIMIT times, issue 357) is a FLAT fill of BAND MAP WORKED MULT COLOR (orange by default) under black or white text, whichever reads on that colour. The `Oh 2` count is unchanged. The worked cell's old colour (indexed by the multiplier type's ordinal, item 36) is gone. The grid now draws its own text (`OnPrepareCanvas`; the draw handler is deleted), so the text sits where the LCL puts it rather than 2 px in. The rule is `uRemMultWorkState.RemainingMultCellStyle`, unit tested with a contrast check.

- [ ] **Empty:** a new contest, nothing worked. Every cell is plain black on white in all five windows; no black cell, no orange.
- [ ] **Partly worked:** work a few. Worked cells turn to flat black cells with white text, as in the pre-refresh window without the fade. Needed ones stay plain.
- [ ] **Fully worked** (a small domestic list, or a band where everything is worked): the whole window black cells with white text; say whether that is too heavy.
- [ ] **Limit 3:** a multiplier worked once or twice is a flat orange cell with black text (`Oh 2` on the second); the third working turns it black.
- [ ] **A dark custom colour:** set BAND MAP WORKED MULT COLOR to BLUE or BROWN. The backup cells are flat blue/brown with WHITE text. Try BTNFACE and HIGHLIGHT too (system colours).
- [ ] **ERASE mode:** only needed multipliers, all black text on white; no black cell, no orange.
- [ ] **Clipping:** the grid clips text to its cell now (the old draw code wrote past it). Look for cut-off text in the 49-px column: `VP2E 12`, a long domestic name with SHOW DOMESTIC MULTIPLIER NAME on.
- [ ] **A focus mark:** with the grid drawing itself, click into a window. Is there a focus rectangle or a highlighted cell at the top left that was not there before? Say whether it bothers you.
- [ ] **A dark Windows / gtk2 theme:** the worked fill follows the window's text colour, so on a dark window a worked cell is LIGHT with dark text; say whether that reads (below 4.5:1 the text becomes black or white, whichever reads on the fill).
- [ ] **The fade:** the pre-refresh worked cell faded black to white; this one is flat. Say if you want the fade back (a follow-up, not built).
- [ ] **Bold for needed?** Weight is wired but off (a bold name may not fit 49 px). Say if you want to try it.
- [ ] **Related grids checked together:** dupe sheet, SCP and the band map's orange M beside these windows. They were NOT changed (the band map's mult flag still has its own gradient). Say whether they now look out of step.

## Added 2026-11-22 -- THE PERIODIC BACKUP RUNS OFF THE ENTER PATH (issue 350; log-database)

The periodic backup (VACUUM INTO snapshot, verification, publish, the outbox copy for BACKUP DESTINATION) used to run inside Enter on the QSO that made it due. It now runs on one backup worker thread with its own read-only connections (`uLogBackupWorker`, glue `uPeriodicBackupService`), when the log is in WAL; a rollback-journal log (a share that refused WAL) still backs up on Enter as before. The Backup Log menu takes the same path. Clear Log, catch-up and schema-upgrade backups are unchanged and still finish before their step.

- [ ] **Measure first:** build the benches and run `tr4w\test\bench\bench_enter_latency.exe 20000 200 20` with `sqlite3.dll` copied beside it from `tr4w\redist\x86_64-win64`. Send the printed table: phase B "ready" against phase C "ready" is the case for the change; "C commit while worker busy" against "A commit only" says whether the worker costs the writer anything. Try a large real log size too (`50000`).
- [ ] **BACKUP LOG FREQUENCY = 5, a large log:** log QSOs quickly. Enter returns at once on the 5th; "Log backed up to ..." (or "copying to <folder>") arrives on the status line a moment later. No second backup starts while one is running.
- [ ] **With BACKUP DESTINATION set:** "Backup copied to ..." still follows, as before.
- [ ] **A broken backup folder** (make `settings\backup` a file): the failure line, the beep and "Last log backup FAILED" after each QSO as before (issue 351), with retries five minutes apart.
- [ ] **Close TR4W while a backup runs** (a big log, frequency 1): the program waits for the run, then closes; `settings\backup` holds `<log> periodic.db` and NO `.new`.
- [ ] **A log on a network share** (journal not WAL; the startup line says so): the backup still runs, on Enter, as before.

## Added 2026-11-21 -- THE MULTIPLIER WINDOWS SHOW HOW MANY TIMES (issue 357; lcl-ui, contest-scoring)

The remaining-multiplier windows (Stations > multipliers, DX / domestic / zone / prefix) in HIGHLIGHT mode. A worked multiplier now shows its count after its name from the SECOND working on the window's band and mode (`Oh 2`, `05 3`); once looks as it always did. With BAND MAP WORKED MULT LIMIT above 1 (Preferences > Band Map > Window and tuning), a multiplier worked at least once but fewer than that many times fades from BAND MAP WORKED MULT COLOR (orange by default) with black text (since 2026-11-22 a FLAT fill of that colour, black or white text by contrast -- see "THE MULTIPLIER WINDOWS ARE FLAT"), the same "backup wanted" the band map shows as an orange M. The rule is `uRemMultWorkState` (unit tested); the count is the sheet's `mo.WorkedCount`, the band map's.

- [ ] **Limit 1 (default):** no orange anywhere; a multiplier worked twice on the current band reads `Name 2`; change band and the count follows that band (a contest counting mults per band).
- [ ] **Limit 2:** a multiplier worked once is orange; work it again and it goes to the usual worked look with `Name 2` (since 2026-11-22: flat, grey text, no fade).
- [ ] **Change the limit or the colour in Preferences** with a window open: the window redraws at once (no QSO needed).
- [ ] **Does the count fit the cell?** The base column is 49 px, the prefix / domestic-name column 104 px. Look at long names with two-digit counts (`VP2E 12`, a domestic name with SHOW DOMESTIC MULTIPLIER NAME on). Unmeasured.
- [ ] **ERASE mode is unchanged:** a worked multiplier still leaves the list, so a backup-wanted one is not shown there. Say whether that is what you want.
- [ ] **Domestic grid-field contests** (the count is keyed on the two-character field): a field worked twice shows `FN 2`.

## Added 2026-11-21 -- THE MAIN WINDOW'S TEXT SIZE FOLLOWS ITS WIDTH (width plan stage e4; lcl-ui)

Drag the main window wider and everything on it grows a step at a time (ws 13..27); narrower and it shrinks. The rule is `uMainLayout.ScaleForClient`: down at once below `46 * ws`, up only `WS_STEP_UP_SLACK` (8 px) past `46 * (ws + 1)`, and never a step whose bands plus three log rows would not fit the window's height. It starts after the window is shown (`ArmMainWindowScaling`, last in `RestoreToolWindows`). Set DEBUG LOG LEVEL = DEBUG for the `[Layout] scale a -> b in n ms` lines.

- [ ] **Drag across several steps, on Windows and on Mint**, both wider and narrower: each step lays the whole window out at once; nothing is cut off at the right edge at any width (the 2026-09-09 gtk2 clipping must not come back).
- [ ] **Flicker** while dragging across a step, and while sitting right on a step boundary (the 8 px slack should stop it toggling).
- [ ] **Time per step** in the DEBUG log (`[Layout] scale 17 -> 18 in N ms`). Under about 30 ms is the guess; say if a step is visibly slow.
- [ ] **A short window**: make the window as short as it goes, then drag it wider. The text must not grow past what three log rows allow; make it taller and it should catch up.
- [ ] **Log Search follows live**: open Search, then drag the main window across a step. Its rows and text change size with the main window's.
- [ ] **The band map does NOT change**: its text size is BAND MAP SIZE (`grdSpots.Font.Height := 10 + Settings.BandMap.Size`); it takes only the face and weight from the main window. NY4I asked for it to follow the scale too -- that needs his decision on what BAND MAP SIZE then means (not changed in e4).
- [ ] **The scale is restored**: drag to a new size, exit, restart. It opens at the same text size and width (`"scale"` in the `Main` entry of the `windows` section of `settings\tr4w.json`). A `tr4w.json` from before this build (no `"scale"`) opens at ws 17 (`uMainLayout.WS_FIRST_RUN`) and then takes the scale its saved width holds.
- [ ] **WINDOW SIZE is retired (e6).** Preferences > Appearance has no "Main window text size" box; the Font size step box is followed directly by the restart hint, with no gap. A fresh install (no `settings\tr4w.json`) opens the main window at the same size as before (782 px of client at 96 dpi, ws 17). A `tr4w.json` that still has `"WindowSize"` under `MainWindow` loads with no error in `tr4w.log`, and the next save drops it. An old `.cfg` line `WINDOW SIZE = 10` logs one retired-command line and raises no "invalid statement" dialog.
- [ ] **Maximize and restore** on a wide screen: maximized takes the largest scale the screen allows (at most 27), with any width left over in the log; restore returns to the previous scale.

## Added 2026-11-21 -- THE MAIN WINDOW IS THREE BANDS AND THE LOG, AND IT WIDENS (width plan stages e5 + e3; lcl-ui)

Every main-window control is now a child of one of three panels:

- `pnlTopBand` (alTop): the seven rows above the log.
- `pnlNeedsBlock` (alRight inside the top band): the need headers, Beam Heading and the need strips.
- `pnlBottomBand` (alBottom, above the status strip): everything below the log.

The log is alClient. The anchors are gone. At the old window size nothing should move: `uTestMainLayout` holds every control to its old position in the window at WINDOW SIZE 1 and 5, but only on a form shown off screen in the unit tests. Nothing here has been seen on a running program.

- [ ] **The same window, at the old size.** Set DEBUG LOG LEVEL = DEBUG. Start the build before this change (a815719a) and the new one, each at WINDOW SIZE 1, 5 and 15, on Windows and on Mint, and compare by eye. The `[Layout]` dump now names each control's parent and gives its position in the window as `(window x,y)`. Those window positions must equal the old build's `L=`/`T=` values.
- [ ] **Drag wider, on Windows and on Mint.** The corner and the right edge show the two-way and left-right resize cursors. Drag the right edge out about 200 px:
  - the log and its columns widen, and so do the possible-call strip (type a partial call) and the status strip;
  - the need strips and their headers (top right) and Beam Heading move with the right edge;
  - the clocks, the totals grid, Total Score, Dupe Info, the entry fields and every panel below the log stay where they were.
- [ ] **Drag narrower.** The window stops at its old width (the layout width) and nothing is cut off at the right.
- [ ] **Drag taller and shorter.** Taller: the log gains rows and everything below it rides the bottom edge, as before. Shorter: the window now stops at **three** whole log rows, not five, and the band below the log and the status strip stay intact.
- [ ] **The status strip is the bottom.** Check at WINDOW SIZE 1, 5 and 15, at startup and after a resize. The status strip is at the very bottom and the panels below the log sit directly above it. It must never be above them: two bottom-aligned panels are ordered by where they are, and `uMainForm.PlaceMainBands` is what holds the order.
- [ ] **gtk2 sizes.** On Mint, at startup at WINDOW SIZE 15, is the minimum height right? Drag it as short as it goes and count three whole log rows. The floor is computed before the window is shown, and on gtk2 the menu bar's height may not be known yet. If the floor comes out short, the log shows two rows.
- [ ] **Flicker while dragging** in either axis, on Windows and on Mint: the bands and the log should repaint without the panels jumping or the need strips smearing.
- [ ] **Saved width.** Widen the window, close TR4W, start it: it opens at the wider width. Then raise WINDOW SIZE so the layout is wider than the saved width, and restart. The window opens at the new layout width, not narrower.
- [ ] **Dragging the window by its background** (a gap between panels, above or below the log) still moves it, without a jump on the first move.
- [ ] **Possible-call strip.** Type a partial call that has matches. The strip appears directly above the status strip with a 6 px gap, across the full width, at the height it had before.

## Added 2026-11-21 -- THE MAIN WINDOW IS PLACED BY ONE ROUTINE (width plan stage e2; lcl-ui)

`CreateMainWindow` now creates the controls, and `LayOutMainWindow` places them and sets their fonts. The result should be identical, pixel for pixel. `uTestMainLayout` pins it on a streamed form against the `.lfm` at ws 17 and against hand-worked literals at ws 13. Nothing here has been seen on a running program.

- [ ] **The same window, measured.** Set DEBUG LOG LEVEL = DEBUG and start the build from before this change (d689fef9) and the new one, each at WINDOW SIZE 1, 5 and 15, on Windows and on Mint. Diff the `[Layout]   <class> <name> L= T= W= H=` lines (DumpMainWindowChildren) between the two builds. They must match line for line. The `[Layout] main window: client WxH, outer ...` line must match too.
- [ ] **Captions fitted as before.** MASTER, MULT, QSOB4, `CQ` in OP MODE, `OFF` in PTT and `WK` look as they did, and none is smaller. The WSJT-X indicator's `WSJTX` is in its smaller font, and the QSO number is in Lucida Console bold. The need-strip labels (`CW:`/`SSB:`/`Both:`) share one font size.
- [ ] **The test that decides plan risk d2** -- superseded the same day (lcl-ui's note; NY4I to remove): the band containers (e5) replaced the anchors, so the risk no longer exists and the test is now `MainLayout`'s "the bands follow the window" (see the e5 section above).
- [ ] **Two overlaps the new test found, both in the arithmetic BEFORE this change** (pinned as known in `uTestMainLayout.KnownOverlap`):
  - **Roving:** the ROVER panel (row 10, columns 15-25) covers the lower part of the exchange field at every WINDOW SIZE. Start roving (`ROVER`) and look at the exchange field.
  - **WINDOW SIZE 3, 7, 11 or 15:** the totals grid's "All" column runs 3 px under TOTAL SCORE and DUPE INFO CALL.
- [ ] **Minitour row (MINITOUR DURATION set, e.g. 30):** do the tour progress bar and its readout appear at all? From reading the code, probably not, and this was true before the change too. Their setters require a window handle, and both controls are hidden in the `.lfm`, so they have none when the setters run.

## Added 2026-11-21 -- APPEARANCE: A FONT PICKER, "MAIN WINDOW TEXT SIZE", ROW COUNT RETIRED (lcl-ui, settings-config, i18n)

Nothing here has been seen on screen.

- [ ] **Preferences > Appearance reads top to bottom**: Main window (Font, Font size step, Main window text size, the restart note, Language), then Windows and log (four check boxes). No "Layout" heading, no note about the Settings menu. Tab moves in that order.
- [ ] **Font summary and Choose...**: the box shows e.g. `Arial, Bold` IN that typeface; Choose... opens the system font dialog at the current face and weight. On Windows it has no size list (`fdNoSizeSel`); on gtk2/cocoa a size list may show and is ignored -- say whether that confuses. Pick another face and Regular: the box changes, Save un-greys, Save, restart: the main window uses the new face, not bold. Cancel in the dialog changes nothing.
- [ ] **Font size step 0..2 and Main window text size 1..15** are up/down boxes; typing a letter does nothing, typing 9 in the step box clamps to 2. Change the text size, restart: the whole main window is larger/smaller.
- [ ] **Window height** (ROW COUNT retired): a station with a saved main window position restores its height exactly as before, and can now drag it SHORTER than a 12-row layout, down to five log rows (three since stage e5, the same day). A first run (delete the main window's saved position) opens with about twelve log rows. Toggle Draw gridlines in the log in a window dragged tall: the log stays filling the window (it used to snap back to the ROW COUNT height -- read from the code, never observed).
- [ ] **Ctrl-W** sends the newest QSO's name, whatever the window height (it used to send the 8th-newest at ROW COUNT 12 -- read from the code).
- [ ] **An old config line `ROW COUNT = 12`** loads without the invalid-statement dialog, and `tr4w.log` says it is withdrawn.

## Added 2026-11-21 -- EVERY RADIO EDITOR FIELD HAS A TOOLTIP (lcl-ui, i18n)

Wired in `uRadioEditForm.ApplyFieldHelp` from `i18n/help_en.po` (`TC_HELP_RADIO_EDITOR_...`, agent-written, each starting "AGENT WRITTEN: " until reviewed). Nothing here has been seen on screen.

- [ ] **Hover each field and its caption** on the Serial, Network and Advanced tabs and below them: every input shows a tooltip, and the caption beside it shows the same one. "Drive through HamLib" still shows its HamLib version tooltip.
- [ ] **A greyed field** (CI-V on a K3, the Icom fields on a Kenwood, User name on a K4): say whether the tooltip shows at all; the LCL may not show hints on disabled controls.
- [ ] **Another UI language** shows the English text until that catalogue is seeded (the English fallback in `uCommandHelp`). Check the same tooltips on the setup wizard's radio page, which hosts this form's panel.

The other editor forms followed the same day (`ApplyFieldHelp` in each, `ApplyUnboundFieldHelp` in Preferences; `Lint-ControlHints` is 0 everywhere except Preferences' search box). Where a field edits what a real command sets it wears that command's existing help; the rest are new "AGENT WRITTEN: " entries. Hover each field and its caption:

- [ ] **Keyer editor** (Preferences > CW keyers > Add/Edit, and the setup wizard's keyer page): Name, Keyer type, Port, and every WinKeyer setting (these show the `WK ...` commands' text).
- [ ] **UDP destination editor** (Preferences > UDP > Add/Edit): Address, Port and the six stream boxes. The App info box is disabled: say whether its tooltip shows.
- [ ] **External logger editor** (Preferences > External loggers, and the wizard's logger page): Name, Provider, Active. The provider's own rows are not covered.
- [ ] **Preferences**: the station-profile row (profile, Radio 1/2, CW output 1/2, speed sync, SO2R, connect at startup), Station's continent, DX clusters (name, server, login, password, after connecting), Rotators (all seven fields), TCI server (enable, port, network, stop after), Logging (log level and the five detail boxes), UDP (Broadcast UDP data, all QSOs). The search box deliberately has none.
- [ ] **Setup wizard**: the station boxes, the six checklist boxes, CW by CAT and speed sync on the radio page, the cluster page, the rotator page, the WSJT-X page and Show details on the result page.

## Added 2026-11-20 -- INSTALLED UNDER C:\Program Files: THE WRITABLE FILES MOVE TO %APPDATA%\TR4W (issue 165; settings-config)

`uAppPaths` decides once per run where the program folder's (the working directory's) written files go.
Under the shell's Program Files folders: the per-user folder, ALWAYS (policy, even elevated). Elsewhere it
probes whether the folder accepts a new file. Writable (C:\tr4w, C:\radio\tr4w): nothing changes.
Refused: every WRITTEN file moves under the Roaming AppData folder (asked of the shell, not the `APPDATA`
variable) `+ \TR4W\` and the shipped data is still read from the install folder. The decision, the
seed, the notice latch and the refused-save handling are unit-tested (`uTestWritableRoot`); a real
read-only folder cannot be made in a unit test. Repeat NY4I's 2026-11-20 test on a Windows account
that is a STANDARD user (not elevated):

- [ ] **Fresh install, first run.** Install with the default folder (`C:\Program Files\TR4W`). Start TR4W
  from the Start-menu shortcut (its "Start in" must be the install folder). Expected: ONE notice, "TR4W
  is installed under Program Files, which Windows protects ... kept here instead, however TR4W is started
  (including Run as administrator): C:\Users\<you>\AppData\Roaming\TR4W\". (The other wording, "TR4W
  cannot save files in the folder it is installed in", is now only for a refused folder OUTSIDE Program
  Files.)
  NO "could not open its log file" message, and NO "Press OK to ignore and risk data corruption" dialog
  at any point. Second start: no notice (the folder holds `WHY TR4W FILES ARE HERE.txt`).
- [ ] **Where each file lands** -- under `%APPDATA%\TR4W\`: `tr4w.log` and `tr4w-early.log` (top),
  `settings\tr4w.json` (written by the setup wizard and Preferences), `settings\tr4w.pos` (after a
  clean exit), `settings\backup\` (a log backup), the downloaded `settings\CTY.DAT` (Alt-O) and
  `settings\TRMASTER.DTA` (Help menu), `settings\CallHistoryFiles\`, `bandmap.bin`, `dvk\`,
  `dxcluster\`. **The contest `.db` (and its `-wal`/`-shm`) is created in `%APPDATA%\TR4W\` itself**
  when you make a New Contest; File > Open lists the contests there; ADIF / Cabrillo / summary
  exports land beside that `.db`. NOTHING new appears in `C:\Program Files\TR4W`.
- [ ] **The log says so.** `tr4w.log` has `[Paths] the program folder is under Program Files; settings,
  logs and contests are written under C:\Users\...\AppData\Roaming\TR4W\ whoever runs TR4W` on every
  start (a refused folder outside Program Files logs `the program folder does not accept new files`
  instead).
- [ ] **Shipped data still read from the install folder.** A contest with a domestic file (e.g. a
  state QSO party) loads its `dom\` file; the country file is found (CTY.DAT shipped, unless one was
  downloaded); Preferences tooltips show (help\ from the install folder).
- [ ] **An upgrade over an old install.** If `C:\Program Files\TR4W\settings\tr4w.json` exists from an
  older install (or the installer's 32-bit migration), the FIRST redirected run copies it (and
  `tr4w.ini`, `tr4w.pos`) into `%APPDATA%\TR4W\settings\` and the notice says "Copied from the install
  folder's settings: ...". The install folder's copy is not touched. If `.db` files are in the install
  folder, the notice says they were left where they are.
- [ ] **tr4wconvert under Program Files.** From a Command Prompt in `C:\Program Files\TR4W`, run
  `tr4wconvert`: its header must name `C:\Users\...\AppData\Roaming\TR4W\settings\tr4w.json` (not the
  install's `settings\`). Then start TR4W: it reads the converted settings.
- [ ] **A refused settings save, separately.** On a WRITABLE install, make `settings\tr4w.json` read-only
  (file Properties) and change a Preferences value. Expected: ONE plain notice "TR4W could not save your
  settings to: ... The settings file on disk was not changed", TR4W keeps running, `tr4w.log` has
  `[Config] could not save` once per failed save, and the file's contents are unchanged. Clear the
  read-only flag afterwards.
- [ ] **Normal AND elevated must agree (NY4I's rule, 2026-11-20).** An install under the shell's Program
  Files folders (`C:\Program Files\...` or `C:\Program Files (x86)\...`) now uses the per-user folder BY
  POLICY, whoever runs it -- the probe is not asked there. Run TR4W once normally and once with
  right-click > **Run as administrator** (same Windows account): BOTH must use
  `C:\Users\<you>\AppData\Roaming\TR4W\`, NOT the install folder. Nothing new may appear in
  `C:\Program Files\TR4W` after the elevated run, and `tr4w.log` (in the per-user folder) must show
  `[Paths] the program folder is under Program Files; ... whoever runs TR4W` on both starts. The one-time
  notice (on whichever run is first) now reads "TR4W is installed under Program Files, which Windows
  protects ... however TR4W is started (including Run as administrator)". Also run
  `tr4wconvert` from an ELEVATED Command Prompt in `C:\Program Files\TR4W`: its header must name the
  per-user `settings\tr4w.json`, not the install's `settings\`.
  **Run as administrator with a DIFFERENT account's credentials** (a standard user typing an admin's
  password) lands in THAT account's Roaming folder -- the shell answers the token's own folder. That is
  correct, but it is a third place to look; note it if you see it.
- [ ] **The per-user folder comes from the shell, not `%APPDATA%`.** From a Command Prompt run
  `set APPDATA=C:\nowhere` and then start `C:\Program Files\TR4W\tr4w.exe` from that prompt (with the
  install folder as the current directory). Expected: files still go to
  `C:\Users\<you>\AppData\Roaming\TR4W\`, and `tr4w.log` has NO `[Paths]` error about the APPDATA
  variable (it is only the fallback when the shell does not answer).
- [ ] **An install outside Program Files is unchanged.** `C:\radio\tr4w` (writable): no notice, no
  per-user folder, every file beside the program, normal or elevated.
- [ ] **A Windows user name with non-ASCII letters** (e.g. a Cyrillic account). Every redirected path now
  contains the profile name (`C:\Users\<name>\AppData\Roaming\TR4W\`). Repeat the fresh-install check on such
  an account: settings save, `tr4w.log` opens, a contest `.db` is created, and `tr4wconvert` (a console
  program) finds and writes the same `settings\tr4w.json`. Several paths still pass through AnsiString;
  a failure here would look exactly like the original defect.
- [ ] **No change on a normal install.** On `C:\tr4w`: no notice, no `%APPDATA%\TR4W` folder created,
  every file where it always was.

---

## Added 2026-11-19 -- CLUB LOG, WRL AND CLOUDLOG REPEAT A REDIRECTED POST (issue 255 follow-up; integrations)

The decision (`DecideRepost`) and the repeat are unit-tested over loopback http for both transports and over
a fake transport for https; no real service has redirected an upload to us.

- [ ] **A real https redirect.** If a Club Log, WRL or Cloudlog/Wavelog address ever answers 301/302/307/308
  (for example a Cloudlog base address typed without the final slash or with `http://`), the QSO should
  arrive once and the log show `repeating the same request at`. With WinHTTP selected (`network.httpTransport`
  `platform`) it must behave the same as the default.
- [ ] **A Cloudlog address that redirects to another host or to http.** The upload must fail visibly (Cloudlog
  `CLOUDLOG_REDIRECT`), the key must not be sent to the new address, and `tr4w.log` names the reason.

---

## Added 2026-11-19 -- SELF-SPOTTING (issue 188; dx-cluster)

The decision (contest answer, S&P, interval, 300 Hz) is unit-tested (`uTestSelfSpot`); nothing below has been seen against a real cluster or on screen.

- [ ] **A real cluster accepts the spot.** In an ARRL SS log, in CQ mode, on a connected cluster: Control > Self-spot. EXPECT the status line `Self-spot sent: <call> on <kHz>.` and a `DX de <you>: <freq> <call> <contest id>` line from the cluster. Immediately again: refused, "less than 10 minutes ago", nothing sent. After 10 minutes, with the VFO moved under 300 Hz: refused "has not moved 300 Hz"; moved 300 Hz or more: sent.
- [ ] **SPOTME in a function key.** Put the SPOTME command (Messages list, the command picker) in a CQ F-key message of an SS log. Press it: the same spot, and the status line must show the spot or the refusal AFTER `"SPOTME" command is executed.` In another contest (any that is not Sweepstakes) it must refuse with "rules do not allow", and the cluster must see nothing.
- [ ] **S&P.** In Search & Pounce mode the menu, the macro and the automatic trigger all refuse; nothing is sent.
- [ ] **The automatic trigger.** Turn CLUSTER AUTO SELF SPOT on (Preferences, or a config line), run in SS: the FIRST spot goes about a second after it is on and you are in CQ mode with a frequency, then one every 10 minutes while the radio stays on the frequency. It must stay silent when refused. It is off by default.
- [ ] **No link.** With the cluster and the network both down: Control > Self-spot says neither is connected and nothing queues.
- [ ] **Help text.** CLUSTER AUTO SELF SPOT and CLUSTER SELF SPOT INTERVAL: check they have a `help_en.po` entry (the test pin is zero since 2026-11-21, so a missing one fails `uTestCommandHelp`; their text is in the property comments in `uSettingsModel`).

## Added 2026-11-19 -- NEW CONTEST "I SEND A STATE OR PROVINCE"; QSL AND LOG KEEPS THE TYPED TEXT (issues 167, 274; contest-scoring)

The rules are unit-tested (`uTestNewContestHome.Test_TheSendingBoxesNameWhatIsSent`, `uTestARRL10MexicanStates`, `uTestQSLAndLogEntry`); the dialog and the logged QSO have not been seen.

- [ ] **Issue 167: the caption fits.** New Contest, choose ARRL 10, RTTY Roundup, CQ 160 CW/SSB and CQ WW RTTY: the box reads "I send a state or province"; ARRL 160 "I send an ARRL/RAC section". The box is 180 px wide at design size, anchored left and right, and the new captions are 27 characters where "I am in North America" was 21: check neither is clipped at the default size and at 14 pt, and that Alt+I still ticks it.
- [ ] **Issue 167: the question.** ARRL 10 with MY CALL KP4ABC and the box ticked: OK asks once, quoting "I send a state or province" and naming Puerto Rico, with Yes the default (creates the contest) and No back to the dialog. Nothing about North America. XE1ABC ticked in ARRL 10: no question (XE sends a state). XE1ABC ticked in CQ 160: asked. W1AW with the box cleared in RTTY Roundup: asked (the cleared wording). The RSGB IOTA and POTA boxes: never asked.
- [ ] **Issue 167: Mexico City.** In ARRL 10, an XE1 station sending `599 CMX` logs; `DF` and `DFE` log as the same multiplier, CMX; the Cabrillo received column says CMX. An existing ARRL 10 log holding a `DFE` QSO keeps DFE (the rescore does not re-derive the domestic QTH), so a new CMX QSO in that log counts Mexico City twice -- expected for an old log, not for a new one.
- [ ] **Issue 274 item 7: QSL AND LOG.** Set QSL MODE = QSL AND LOG, CQ WW CW, work a station and type `599 45`: the QSO is logged with NO zone (blank, not 45 and not an earlier zone), and the typed text `599 45` is stored with it -- the log row's `exchange_received`, and the ADIF export's SRX_STRING. Edit QSO does NOT show that text (it has no field for it), so the correction is made from the export or the row. No message is shown when the zone is dropped (asked of NY4I). With `599 5` the zone is 5 and the text kept.

## Added 2026-11-19 -- THE FLOW GRIDS PAINT THEMSELVES; MAIN CALLSIGN HAS A NAME (issues 216, 278; lcl-ui)

Unit-tested against the grids' own `Cells` and the Station page's windows; nothing here has been seen on screen.

- [ ] **Issue 216: the dupe sheet, Super Check Partial and the remaining-mults windows.** Each is a `TStringGrid` now and draws its own text. Compare with 5.0.x side by side: the dupe sheet's district colours, SCP's dupes (SCP dupe colour, white text), and in the remaining-mults windows a worked multiplier in highlight mode still fading to white. The text may sit a pixel or two lower than before (the grid centres it in the 16 px cell; the old code drew at the top) -- say if it clips or looks wrong. Click a cell: no selection colour and no focus rectangle should appear. Log a QSO that works a zone, a country and a prefix: each remaining-mults window updates at once (erase mode drops it, highlight mode fades it). Resize each window: the cells reflow down then across.
- [ ] **Issue 278: the Main Callsign box on the Station page.** It now sits under the hint, captioned "Main Callsign:", with the heading above it. Check the layout at the default font and at 14 pt, that Tab goes Postal code -> Main Callsign -> Check, and with the GUI suite or Narrator that the box is named "Main Callsign". -- GUI suite, Windows VM at 96 DPI, 2026-12-23, exe 7e5b9346: the Tab order and the name are asserted and pass. The layout at 14 pt was not tried.

## Added 2026-11-19 -- THE BAND MAP SHOWS WHERE THE RADIO IS, AND ITS LIMIT FOLLOWS THE WINDOW (issue 65; lcl-ui)

The rules are unit-tested (`uTestBandMapOrder`, `Test_Count_DisplayLimitIsPassedIn`); nothing here has been seen on screen. Design: `BANDMAP_LCL_DESIGN.md` section 9.

- [ ] **The outline on the nearest spot.** With a radio connected and the band map open, tune between spots: one spot, the nearest, has a thin outline in the VFO marker colour (red by default), and it moves as the VFO moves without moving the selection. Judge whether a one-pixel outline is visible enough during a contest, on every fill (fresh black call, aged call, selected call, red M, yellow D). With no radio connected, or an empty map, nothing is outlined and nothing fails.
- [ ] **The red frequency field.** Set BAND MAP GUARD BAND to, say, 500 Hz: every spot within 500 Hz of the radio has its frequency field red instead of blue/silver. At the default 0 only a spot exactly on the radio's frequency turns red. Change the VFO marker colour on Preferences > Colors: both the field and the outline follow.
- [ ] **The display limit follows the window.** With more spots than fit, resize the band map: after the next refresh tick (about 250 ms) it shows exactly what fits, centred on the radio, with no horizontal scroll bar. Make the window larger than BAND MAP DISPLAY LIMIT spots: it shows the limit and no more. Watch for the map flickering between two sizes when a horizontal scroll bar appears and disappears (a scroll bar changes how many rows fit). **A question for NY4I:** with a small fitted limit the window of spots is re-chosen round the radio on every VFO move past a spot, and focus (`FFrozen`) only stops the sideways scroll, not that re-choice -- so with the band map focused, spots can slide under the mouse while the VFO moves. With the old 164 limit few maps ever reached that branch. Is that acceptable, or should focus also hold the window?

## Added 2026-11-19 -- DUPE SHEET OR BAND MAP BY CATEGORY, IN7QPNE'S PARTY HINT, BAND MAP COLOUR ROLES (issues 201, 86, 59; lcl-ui)

The rules are unit-tested (`uCategoryWindow`, `TContestIN7QPNE.PartyScore`, `uSpots.BandMapRoleColor`); nothing here has been seen on screen.

- [ ] **Issue 201: the window a contest opens with.** Open a log whose CATEGORY-ASSISTED is NON-ASSISTED with the band map closed and the dupe sheet closed: the dupe sheet (radio 1's) opens with the other restored windows, the call window still has the focus, and `tr4w.log` says `CATEGORY-ASSISTED is NON-ASSISTED: opening the ... window`. Do the same with ASSISTED: the band map opens. A blank category opens neither, and the saved layout stands. Close the chosen window, change CATEGORY-ASSISTED in the Cabrillo summary mid-contest: no window moves. Note that NON-ASSISTED is the default, so a contest whose category was never set opens the dupe sheet; the other window is never closed for you.
- [ ] **Issue 86: IN7QPNE's score hint.** In an IN7QPNE log with QSOs in several parties, hover the score panel: four lines, Indiana, 7QP, New England, Delaware, each "QSOs, points, mults, score". Check the hint is readable and not clipped, and that another contest's score panel shows no hint. The Cabrillo `CLAIMED-SCORE:` of an out-of-area entrant is unchanged (the combined score).
- [ ] **Issue 59: the band map's colours.** Preferences > Colors shows a "Band map colors" block under the main-window grid with six drop-downs. With the defaults, the band map must look exactly as before: blue and silver frequency fields, red-to-white M, yellow D, the system highlight on the selected spot. Pick another colour for each of the first five, save, and check the band map repaints with it (the VFO marker colour is checked by the issue 65 item below). Check the grid above still scrolls and the block is not clipped at the default window size and at 14 pt. A light selection colour makes the selected call hard to read: its text is still the system's highlight text.

## Added 2026-11-22 -- ONE ENTER, ONE TRANSACTION: A COUNTY LINE, PARKS OR A ROVER BOUNDARY (issue 348, plan commit 5; contest-scoring, log-database, multi-op-network, lcl-ui)

A county line, a multi-park POTA entry and a rover at a boundary are now ONE entry: every leg is written in one store call, all of them or none, and nothing of the entry is published until it has committed. `TryLogContact` makes one `LogEntry`; `MainUnit.TEntryLegs` builds each further leg just before it is prepared, from the legs before it (the old drain's order). A refused entry of several legs reloads the log (`LoadinLog`) to take its earlier legs back off the sheets, and the store's failure modal is shown only after that reload. The unit tests read the source and drive the order with stubs; only a run proves it. Use an isolated contest, a UDP listener, a DXKeeper-style logger, HamScore and a two-station network (plan section 5c). To refuse a LATER leg, fill the disk so the entry's write needs a new page (as in the full-disk section below), or hold the log's write lock from another process.

- [ ] **County line PIN/HIL, refused.** In a QSO party (Florida, say) enter `PIN/HIL` and make the write fail. Expected: ZERO rows for the entry, no UDP, logger, HamScore or QSOINFO for either leg; the call and exchange windows still hold `PIN/HIL`; the status line says not saved; the disk-full modal appears AFTER the totals and multiplier windows are back to what they showed before the Enter (no PIN or HIL multiplier left on them). `tr4w.log`: "a refused entry of 2 legs: the score is rebuilt from the log".
- [ ] **County line PIN/HIL, retried.** Free the space, press Enter once: exactly two rows, ONE `qso_set_id`, one sent serial on both, the second leg not a dupe; the server and the peer hold two QSOs under two new network keys; ADIF export links the legs; Cabrillo shows two QSO lines.
- [ ] **A two-park POTA entry**, refused and then retried: nothing logged or published on the refusal, then ONE row with both parks (issue 399).
- [ ] **A rover at a boundary** (two places, one received county; then a received county line): refused, zero rows and nothing published; retried, one row per place per received leg, all in one set, each copy with its own `ceRoverQTH` and its own points.
- [ ] **The success path is unchanged.** A county line and a rover boundary logged normally: the same rows, multipliers, points and published events (UDP text, `<ismultiplierN>`, logger command, HamScore id per leg, QSOINFO per leg in leg order) as a build before this change.
- [ ] **The reload's cost.** On the largest log at hand (a few thousand QSOs), time a refused county-line Enter (plan decision 7): note the pause before the modal.
- [ ] **A single QSO is unchanged**: one refused Enter still shows its modal straight away and keeps the entry typed (no reload).

## Added 2026-11-22 -- A QSO IS PUBLISHED ONLY AFTER IT IS IN THE LOG (issue 347, plan commit 4; contest-scoring, log-database, multi-op-network, integrations)

`LogContact` now builds the multi-op packet and the UDP / external-logger / HamScore message before the log's write and posts them only after it has committed. A refused QSO posts nothing. The unit tests read the source; only a run proves the order. Use an isolated contest with a UDP listener, a DXKeeper-style (command-queue) external logger, HamScore and a two-station network (plan section 5c). Single-row entries only: county-line, multi-park and rover entries are commit 5.

- [ ] **Forced write failure** (a full disk, as in the section below): for the refused Enter, no UDP contact, no logger command, no HamScore upload, no QSOINFO packet at the server or the peer; the entry stays typed; after freeing space one Enter logs it once, with a new network key.
- [ ] **Held lock** (another process holding the log's write lock past the busy wait): refused, nothing published, then logs once.
- [ ] **Kill before commit** (a debugger break at the append): reopen; the QSO is absent and nobody saw it; retype it once: one row everywhere.
- [ ] **Kill after commit, before release**: reopen; the QSO is present with `sent_to_server = 0`; on link-up it is resent once and the peer holds it once.
- [ ] **Compare a normal QSO** with a pre-change build: the packet's keys, the UDP `contactinfo` text (including `<ismultiplierN>` for a #317 second key, e.g. a Kentucky in-state county), the logger command and the HamScore id are the same.
- [ ] **A peer's QSO this station cannot store** (fill the receiving station's disk, `BROADCAST ALL QSOS` on): no UDP broadcast and no HamScore upload for it; and (commit 6, built 2026-11-22) `tr4w.log` has an Error line `a QSO from the network did NOT commit ... (network key n/n) ... left to catch-up / Synchronize` for EACH refused QSO, the operator sees the notice "A QSO from another station could NOT be saved to this log ..." ONCE (not once per QSO; again only after a reconnect), the windows are not redrawn as for a saved QSO, and the entry window of the receiving station is untouched. After freeing space, Net > Synchronize (or the next link's catch-up) adds each refused QSO once; a QSO the station DID store before the disk filled is not duplicated.
- [ ] **Peer refused, the full-disk modal**: with the disk full the store's own notice (a modal on the first refusal, then the read-only status line) is separate from the peer notice; confirm a burst of peer QSOs does not stack modals (the store's once-latch) and the peer notice appears once.
- [ ] **QTC and note** (commit 7, built 2026-11-22): with a full disk, enter a note (Ctrl-J) and a QTC book; the refused records are NOT sent (the peer's log and the server's `SERVERLOG.TRW` lack them), `tr4w.log` has `did NOT commit to the contest log; it was not sent to the network`. After freeing space the same actions log and send once. Normal QTC send/receive books on a two-station link: every record reaches the peer once, and the pacing (a short pause between records) is as before.
- [ ] **WSJT-X**: a logged FT8 QSO still logs once and is published once.

## Added 2026-11-18 -- A FULL DISK: THE LOG GOES READ-ONLY, AND A REFUSED QSO STAYS TYPED (log-database)

When the disk is full, the log now becomes read-only instead of being disabled (`uLogStore.Disable`). After that, a QSO the log refuses keeps its call and exchange on screen (`LogContact` now returns a Boolean, and `TryLogContact` stops when it is False). The unit tests read the Enter path's source. Only a real run can show the windows, the status line and the beep. Put the contest log on a small drive or a nearly full USB stick, not on the system drive. `BEEP ENABLE` must be on, because `DoABeep` does nothing when it is off.

- [ ] **The first failure.** Log QSOs until one fails. Expected: the modal says "The contest log is not being saved (disk full)", that QSOs can still be viewed, "Free at least 10 MB on D:, then press Enter again." (the log's own drive), and the log file. Every refused Enter after that shows "Log is read-only (disk full): free 10 MB on D:, then Enter." Check that this fits the status panel without being clipped. A log on a UNC share names its `\\server\share` instead of a letter. `tr4w.log` should show code 13, the transaction rolled back, and the log READ-ONLY.
- [ ] **Click OK: the QSO is still typed.** After you click OK, the call window and the exchange window still hold the QSO, and the focus has not moved. The status line reads "Log is read-only (disk full): not saved." and it is not wiped straight away. Try both CQ mode and S&P.
- [ ] **Enter again.** The short read-only line and a beep, with no modal. Nothing is cleared. `tr4w.log` should say "REFUSING ... before it is posted anywhere". No UDP contact and no external-logger delivery happen for it: watch a UDP listener or the logger.
- [ ] **A county-line entry (a QSO party).** It is refused as a whole. Press Enter a second time. Each leg is queued once (no doubled legs in the log after the restart below).
- [ ] **Double-click a QSO in the grid.** Edit QSO opens with the QSO in it. Save is refused with the read-only line and a beep, and the window stays open. Escape closes it without asking "Save changes?". Alt-Y says the read-only line and does not claim the QSO was deleted.
- [ ] **Free space, press Enter: no restart (`LogStoreTryRecoverWrites`).** With TR4W still running and the QSO still typed, free at least the 10 MB the message names and press Enter. A free of a few KB is expected to fail again (NY4I measured 16 KB): it is refused quietly, with no second modal. The SAME QSO logs. The status line says "The log is writable again." and no modal appears. `tr4w.log` says "a probe write committed: the log is WRITABLE again". The windows clear as after any logged QSO, and the QSO goes to UDP, the loggers and the network once. Do the same with Edit QSO's Save and with Alt-Y. The log holds every QSO acknowledged before the failure, the recovered one, and none that was refused.
- [ ] **Full again after a recovery.** Fill the drive again and log until a QSO fails. There is no second modal, only the read-only line and a beep, and the entry stays typed.
- [ ] **A locked log does not recover.** Open a log that another program holds and choose "Open read-only". Pressing Enter on a QSO still gives "Log is read-only (locked): not saved." and never "writable again".

## Added 2026-11-18 -- A CONTEST'S OWN CABRILLO OVERLAYS (issue 122, Louisiana QSO Party)

The Cabrillo summary's CATEGORY-OVERLAY row is refilled each time the window opens, from the open contest's `CabrilloOverlayCategories` (`uCbrSum.OverlayValuesWith`). The composed list is unit-tested; the refill in the running window is not.

- [ ] **Louisiana offers WIRES and POTA.** In a Louisiana QSO Party log, open the Cabrillo summary. The overlay list is CLASSIC, ROOKIE, TB-WIRES, YOUTH, NOVICE-TECH, YL, WIRES, POTA, then the blank. TB-WIRES appears once.
- [ ] **A saved POTA comes back.** Choose POTA, press OK, and reopen the window: POTA is still selected. The Cabrillo header reads `CATEGORY-OVERLAY: POTA`.
- [ ] **Another contest does not offer them, and keeps its own overlay.** In the same session, open another contest's log (CQ WW, say) and open the summary. WIRES and POTA are gone. Since 2026-11-19 (NY4I: Cabrillo header fields are "a contest item seeded by the station default") the overlay is the contest-scoped CATEGORY-OVERLAY: this log shows the station default (Preferences > Contest > Cabrillo), not Louisiana's POTA. Choose CLASSIC here and press OK, then reopen the Louisiana log: it still says POTA, and its Cabrillo header reads `CATEGORY-OVERLAY: POTA`. `tr4w.log` shows `CATEGORY-OVERLAY = ... for this contest only`.
- [ ] **The blank choice sticks across a reopen.** In a log whose station default overlay is not blank, choose the blank item, press OK, close and reopen the log. The header must read `CATEGORY-OVERLAY:` (bare). Unit tests prove the edit takes a blank; whether the stored blank row survives the reopen when the station default is not blank is not tested.
- [ ] **An old saved overlay is not carried over.** An overlay saved before 2026-11-19 lived in the global header store (`_CATEGORY-OVERLAY` in `settings\tr4w.json`); it is now inert, as `_CATEGORY-MODE` became at Q61. Set the station default once in Preferences.

## Added 2026-11-20 -- CATEGORY-STATION IS THE CONTEST'S; PA SECTIONS (state-party audit; contest-factory)

CATEGORY-STATION is now the contest-scoped `Settings.Contest.CategoryStation` (CATEGORY-STATION), like the overlay. Unlike the overlay, an old `_CATEGORY-STATION` in the global header store is still READ, as the station default, when the contest states none (`uCbrSum.StationCategoryInForce`). The Florida QSO Party offers only its specification's four values. The composition and the header read are unit-tested; the window is not.

- [ ] **An old FIXED survives.** On a station that chose FIXED in the summary window before today, open any contest and export Cabrillo: `CATEGORY-STATION: FIXED`.
- [ ] **Florida offers four.** In a Florida QSO Party log, open the Cabrillo summary: the station list is FIXED, MOBILE, EXPEDITION, SCHOOL, then the blank. Choose MOBILE and press OK; the header reads `CATEGORY-STATION: MOBILE`, and `tr4w.log` has `CATEGORY-STATION = MOBILE for this contest only`. Open another contest: it shows the station default, not MOBILE, and offers the full list.
- [ ] **A blank sticks.** Choose the blank station item and press OK, close and reopen the log: the header reads `CATEGORY-STATION:` (bare). Whether a stored blank row survives the reopen when an old `_CATEGORY-STATION` exists is not tested.
- [ ] **PA outside: a section.** New Contest, Pennsylvania QSO Party, box unticked: the row is labelled MY SECTION and is prefilled with the station's MY SECTION (e.g. WCF). `FL` is refused ("not an ARRL or RAC section"), `EPA` and `PA` are refused as inside PA, `DX` is taken. The Cabrillo sent column is `WCF`.
- [ ] **PA inside: county and section.** A PA station (box ticked, a county chosen) works ALL (WPA) then BUX (EPA): the totals count four domestic multipliers (two counties, WPA, EPA); a third county in WPA adds one.

## Added 2026-11-19 -- VERMONT CLUB STATIONS FROM THE OPERATOR'S FILE (issue 270; contest-factory)

The club-station multiplier reads `vtqp_club_stations.txt` from the writable data directory (the settings folder; on Windows `target\settings\`), else beside the program: one call a line, a `YEAR 2027` line, `#` comments. The parser, the notice text and the sheet are unit-tested; the notice on screen and the file lookup in a real install are not.

- [ ] **A current file counts.** Put a file with `YEAR` = this year and one call in the settings folder, open a Vermont QSO Party log and work that call: the totals grid's prefix row reads Clubs and counts 1; the same call again on another band in the same mode adds nothing, on the other mode adds one. `tr4w.log` has `[VTQP] club stations: 1 calls for <year>, from <path>`.
- [ ] **Last year's file is said.** Change the file's `YEAR` to last year and reopen the log: a notice says the list "appears to be last year's" and names https://www.ranv.org/vtqso.html, and `tr4w.log` has the same text as a Warning. No club counts.
- [ ] **No file is quiet.** Remove the file and reopen: no notice; `tr4w.log` has the Info line that no club-station file was found.

## Added 2026-11-19 -- SETUP WIZARD: EVERY WSJT-X SETTING (issue 334, NY4I's bench; lcl-ui)

NY4I's run: the wizard's WSJT-X page lacked callsign highlighting and radio control. The page now offers the five settings Preferences > WSJT-X offers. **Use WSJT-X with TR4W** and **UDP port** were already there. New: **Send callsign highlighting to WSJT-X**, **Let WSJT-X control the radio** (with a note about the DX Commander compatible interface on TCP port 52002), and **Multicast group** (marked Advanced). Switching WSJT-X off greys the rest of the page, and nothing greyed is written. Only a setting the operator changed is written (`uSetupWizard.SetupWsjtxChanges`, unit-tested), through `ApplyAndStoreCommand` like before. The rows below the port hang from the row above, and the notes are auto-sized labels anchored on both sides. `uTestSetupWizardForm.TestShownWSJTXPageFitsItsNotes` measures the shown page. **The GUI case `wizard-extras` now asserts the new defaults, ticks radio control and unticks highlighting, then judges `tr4w.json` and the Done page. It HAS NOT BEEN RUN.**

- [ ] **Run `wizard-extras`.** Check `wsjtx-page.png`: no clipped note and no row overlapping another. The Done page says "WSJT-X can control the radio through TCP port 52002." `settings.Wsjtx` has `RadioControlEnabled` true and `SendHighlights` false. `MulticastGroup` stays empty.
- [ ] **Linux (gtk2) and a 14 pt font.** Open Tools > Setup Wizard, tick WSJT-X, and look at its page. The radio control note wraps, and the multicast row sits below it, not on top of it. The page is 306 px tall at the default font. At a large font the last note may run off the bottom; record it if it does.
- [ ] **Radio control from the Tools menu.** With TR4W running and WSJT-X on, tick radio control in the wizard and Create. The Done page says the change takes effect at the next start. Restart TR4W. In WSJT-X, choose DX Commander as the radio (the WSJT-X menu wording is UNVERIFIED -- record what it is called) and point it at 127.0.0.1:52002. WSJT-X moves the radio. The DX Commander listener is made only at startup, and only while radio control is on (`TWSJTXServer.Create`).
- [ ] **Highlighting applies at once.** From the Tools menu, untick highlighting and Create. No restart is asked for, and WSJT-X stops colouring dupes and new multipliers.

## Added 2026-11-18 -- SETUP WIZARD: EXTERNAL LOGGER, ROTATOR, WSJT-X (issue 334)

The setup wizard's checklist has three more items, all unticked at first: **An external logger**, **An antenna rotator** and **WSJT-X**. Each adds its page only when ticked, in that order after the DX cluster. The external logger page hosts the existing editor (`TExternalLoggersForm`, now with a `pnlContent` the way the radio and keyer editors have one), with Active ticked. The rotator page offers the type and the port as Preferences > Rotators does. The WSJT-X page shows the stored switch and UDP port (superseded 2026-11-19: it now shows all five WSJT-X settings, see the section above). Create saves the logger after startup's own seed (`SeedExternalLoggers`), with its key handed to the OS credential store. The rotator is made the active one. WSJT-X is written only if it changed. The plan, the staging and the hosted pages are unit-tested (`uTestSetupWizard`, `uTestSetupWizardForm`), and the editor's own layout test still passes with the panel. **The GUI cases `wizard-extras` and `wizard-extras-secret` (opt-in: it writes a credential on the guest) are written and HAVE NOT BEEN RUN.** They capture every page for the user guide: `checklist-extras.png`, `logger-page.png`, `logger-filled.png`, `rotator-empty.png`, `rotator-page.png`, `wsjtx-page.png` and the Done page.

- [ ] **Run `wizard-extras` and review the captures.** The checklist fits six items with nothing clipped. The logger page is one window, wider than the other pages if the editor needs it, and inside a 1280x800 work area. Back and Next stay visible. Changing the provider (try Club Log, then Cloudlog/Wavelog) re-fits the window.
- [ ] **Run `wizard-extras-secret`.** `tr4w.json` holds `apiKeyRef` for the QRZ definition, never the key. The key is in Windows Credential Manager under `ExternalLoggers/<id>/ApiKey`. Remove it from the guest afterwards.
- [ ] **An upgrader's legacy logger survives.** On a settings file that has the old single `EXTERNAL LOGGER` (for example DXKeeper, enabled) and no `externalLoggers` section, run Tools > Setup Wizard, tick the external logger, and pick Club Log. After Create, `externalLoggers` holds BOTH the seeded DXKeeper and the new Club Log.
- [ ] **From the Tools menu.** Run the wizard with TR4W open on a contest and set up a serial rotator. Does it turn on the next heading command without a restart? The wizard calls `ConfigureRotators`, as a Preferences save does, so both should behave the same; the port is opened on demand, which is unverified. The new external logger's Done line says it starts sending at the next start.
- [ ] **WSJT-X from the Tools menu.** With WSJT-X switched off at startup, tick WSJT-X and switch it on: WSJT-X decodes arrive with no restart (issue 487); only radio control waits for the next start, and the Done page says so.
- [ ] **Preferences > Rotators still reads and saves the type.** Its type list now carries the registry id in each row (`FillRotatorTypeCombo`), not an index into the registry. Open an existing rotator: the type shows correctly. Change it and save: `rotatorId` changes in `tr4w.json`.

---

## Added 2026-11-17 -- EDIT QSO SHOWS THE SIX NEW STATION VALUES; PREFERENCES CORRECTS A CONTEST'S (log schema 9, phase 2)

Edit QSO's "Our station for this QSO" group has two more rows' worth of boxes: Check, Precedence and FD class beside Year sent, then Name, Postal code and FOC number. A box can be edited only when the QSO's contest uses that value (its New Contest dialog asks for it). Otherwise it is greyed and shows what the row holds. Preferences > Station now asks "Also this contest / Station default only" for every station value the open contest uses, not only the license year. It asks once per Save, listing the values. The rules, the repository write and the form's show/read are unit-tested (`uTestStationFactChange`, `uTestEditQSOLayout.Test_OurStationShowsAndReadsBack`, `uTestLogMyFacts`). Nothing below has run on a screen. **A GUI case (gui-test agent) should be written** for the first two items.

- [ ] **The group fits.** Open Edit QSO on any QSO. Nothing overlaps or is clipped, the window is not much wider than before, and the delivery line (if shown) sits under the group. Repeat at a larger font, and on the Mac if you can.
- [ ] **An old Sweepstakes log.** Open a Sweepstakes log, then Edit QSO on a QSO logged since schema 3. Check and Precedence show the row's values and are editable; Name, FD class, Postal code and FOC number are greyed. Change the precedence and save. The Cabrillo line for that QSO shows the new precedence, and every other QSO keeps its own.
- [ ] **A never-recorded QSO keeps its sent line.** On a QSO whose group says "(not recorded)" (a log from before schema 3, or a migrated .TRW), change only the grid and save. Export Cabrillo: that QSO still shows the precedence and check it showed before the edit, not blanks.
- [ ] **A bad value is refused.** In Edit QSO type `X` into Precedence (Sweepstakes) and save. A warning names Precedence and the reason, and nothing is saved. An old one-digit check on a QSO does not stop you saving a grid change.
- [ ] **A Cyrillic name round-trips.** In a contest that sends a name (NAQP, a Sprint), with a Cyrillic MY NAME, log a QSO, open Edit QSO: the name reads correctly; save without touching it and reopen: unchanged.
- [ ] **Correcting a precedence stated at New Contest.** Start a Sweepstakes contest stating precedence B at New Contest; log three QSOs. In Preferences > Station change MY PREC to A and Save. One question lists "Precedence: A (this contest: B)". Answer **Station default only**: new QSOs still send B. Repeat, answer **Also this contest**: a second question says 3 QSOs sent B; answer **No** -- new QSOs send A, the three old ones still show B in Cabrillo. Repeat with **Yes** -- all show A. Check that Enter and Escape on each question give the default (station only; No).
- [ ] **NY4I's ARRL-SS-SSB scenario, step by step.** In the contest created with MY PREC U and MY CHECK 80 (station default precedence B, no check): (1) open Preferences > Station -- Precedence shows **U** and Check **80**, and a note under the contest column says these are the contest's and lists "Precedence B; Check (none)" as the station defaults. (2) Press OK without touching anything: no question, and the station default is still B (reopen Preferences: still U/80 with the note). (3) Change Precedence to **B**, OK: one question appears listing "Precedence: B (this contest: U)" and saying "Station default only" keeps the contest's value. (4) Answer **Also this contest**. (5) The correction question lists the QSOs that sent U; answer **Yes**. (6) Edit QSO on an old QSO shows Precedence **B**; a new QSO sends B; the Cabrillo export shows B on all. (7) Repeat (3) with **Station default only**: the box goes back to U and the note stays. (8) Escape on each question gives the default.
- [ ] **Another contest shows its own.** Open a contest that stated nothing: the Station page shows the station defaults and no note. Go back to the Sweepstakes contest: U/80 again.
- [ ] **One question for two values.** Change MY PREC and MY CHECK in one Save during Sweepstakes: a single question lists both. Change MY NAME during Sweepstakes: no question at all (Sweepstakes does not use a name).
- [ ] **The license year alone still reads as before.** In the European HF Championship, change only MY LICENSE YEAR: the question keeps its license-year wording (issue 300).

---

## Added 2026-11-16 -- A TASKBAR BUTTON BEFORE THE MAIN WINDOW (startup dialogs)

Until the main window shows, the LCL's Application window is shown and carries TR4W's one taskbar button (`uLCLApplication.StartupTaskBarBehavior`, `Application.TaskBarBehavior = tbSingleButton`); the main window takes it back when it shows. The GUI case `taskbar` checks the window structure on the VM: with New Contest up the process has one taskbar-candidate window, titled `TR4W`; with the main window up the main window is the only one. The pre-fix build fails that case. The checks below need a real desktop with TR4W pinned to the taskbar.

- [ ] **The pinned icon shows running.** Pin TR4W to the taskbar and start it to the New Contest dialog. The icon has its "running" underline, and there is no second TR4W button beside it.
- [ ] **A click raises the dialog, not a second copy.** Put another program in front, then click the pinned icon. The New Contest dialog comes forward and no "already running" warning appears. Repeat with the setup wizard and the legacy-ini question if either can be reached.
- [ ] **Minimize and restore.** Click the icon twice with the dialog active (minimize, then restore). The dialog comes back and still takes typing. A modal that stays hidden would block the operator. The VM case approximates this by posting SC_MINIMIZE and SC_RESTORE; that failed until `uLCLApplication.TStartupRestorer` was added, because the LCL re-shows the windows only when `Application.MainForm` is set. The real taskbar click has not been tried.
- [ ] **One button after.** Create or open a contest. Exactly one TR4W button remains (the main window's), and a click on it raises the main window as before.
- [ ] **Hover thumbnail.** Hovering the icon while the dialog is up probably shows an empty thumbnail, because the Application window has no size. Note whether that is acceptable.

---

## Added 2026-11-16 -- NEW CONTEST: "UPCOMING CONTESTS FIRST" (Q99 step B)

A check box under the New Contest list, default unticked. Ticked, the list shows a contest on the air first (`running now`), then the soonest to start, each with its next start after the name (`2027-03-28 00:00 UTC`, or just the date for a date-only schedule). After those come the contests with no date, alphabetically. The order, the hints and keeping the selection are unit-tested on a streamed form; nothing below is.

- [ ] **It worked.** Tick the box: the first rows are this weekend's and next weekend's contests, and the dates read right against the sponsors' calendars. Scroll to the end: undated contests, alphabetical.
- [ ] **The choice is kept.** Pick a contest and type into its rows, then tick and untick: the same contest stays highlighted (it moves) and the typed rows are not cleared. OK creates the same contest as before.
- [ ] **No clipping.** The list is now measured WITH the hints, so the dialog may open a little wider than before even unticked; check that is acceptable. Shrink the dialog to its minimum: the two check boxes under the list are not cut off, and the longest hinted name scrolls sideways rather than clipping.
- [ ] **Search with the box ticked.** Typing still matches the NAME only; the dates are not searched.
- [ ] **Remembered for the session only.** It is remembered from the startup dialog to File > Open Log. A restart opens it unticked, because the dialog runs before the settings load. Say whether that is enough.
- [ ] **gtk2 / cocoa / a translated UI.** The two check boxes stack correctly and the hint's spacing reads cleanly. The caption is an empty fuzzy entry, so English is expected for now.

---

## Added 2026-11-16 -- BAND MAP: CENTER ON THE RADIO, AND SORT BY BEAM HEADING (issues 246, 82)

Two settings in `Settings.BandMap`, both default OFF, each a Preferences > Band Map check box AND a right-click item on the band map: BAND MAP CENTER ON RADIO and BAND MAP SORT BY BEAM HEADING. The arithmetic (the order, ties, which spots the limit keeps, the centring column) and the spot store's ordering are unit-tested; the scroll itself and the beam source are not.

- [ ] **Centring, the scroll.** Fill the map with more spots than fit across (shrink the window, or a busy band). Turn CENTER ON RADIO on. Tune the radio: the column holding the first spot above the radio frequency should sit in the middle of the visible columns, and the view should follow at the refresh tick (about 4 a second), not jitter on every poll. At the low or high end of the band it should stop at the first or last column rather than leave blank space. Turn it off: the view stays where it is.
- [ ] **Centring is held while the map has focus.** Click in the band map: tuning must NOT move the view while it has focus (the selection is frozen the same way). Press back into the callsign window: centring resumes. NOTE the menu toggle itself is made with the map focused, so the first re-centre after ticking it comes when focus returns to the entry window.
- [ ] **The grid's own scroll bar and `LeftCol`.** `grdSpots.LeftCol` was set from code for the first time. Check the horizontal scroll bar thumb follows, a hand scroll is not undone while focused, and the selected spot stays selected after a re-centre. goSmoothScroll is on: confirm it lands on a column boundary, not between two.
- [ ] **SO2R.** With two radios, centring follows `BandMapCursorFrequency`, the radio the map is showing: swap radios (and the map's band) and the view follows that radio, not the other.
- [ ] **Sort by beam heading, with a rotator.** Set MY GRID, define a rotator (Preferences, Rotator) and turn it toward a spot the usual way. With SORT BY BEAM HEADING on, the spots run by their own headings, 0 to 359, as the country panel shows them (issue 186), so each direction is together (NY4I's ruling, 2026-12-25). Turning the rotator must not change the order; the red outline moves to the spot the beam is on. A spot with no grid, and the CQ / NEW markers, go to the end.
- [ ] **Sort by beam heading, with NO rotator command yet.** The order is the same, 0 to 359. Only the display limit differs: with no beam to be near, it keeps the lowest headings.
- [ ] **Display limit in beam order.** Set BAND MAP DISPLAY LIMIT to the minimum (30) with more than 30 spots: the map shows the 30 nearest where the beam was last told to point, in heading order. Turn the rotator: other spots come in. NEXTBANDMAP steps down the order shown.
- [ ] **The two items together.** With SORT BY BEAM HEADING on, the CENTER ON RADIO menu item is greyed and the view stays at the first column. Turn the sort off: frequency order returns and, with centring on, the view re-centres.
- [ ] **Persistence.** Tick both from the menu, quit, restart: both still ticked (and still ticked in Preferences). Untick from Preferences, Save: the menu follows.
- [ ] **Captions.** Switch language: the two menu items and the two Preferences check boxes show their translation (the catalogue entries are empty fuzzy entries until reviewed, so English is expected until then).

---

## Added 2026-11-16 -- QRZ LOGBOOK EXTERNAL LOGGER (issue 310)

New, changed and deleted QSOs go to a QRZ logbook through `POST https://logbook.qrz.com/api` (`uQRZLogbookClient`, provider `QRZ`). The unit tests (`uTestQRZLogbook`) run the real request path against a scripted transport with a made-up key; **nothing here has talked to QRZ**. The reply shapes (`RESULT=OK|REPLACE|FAIL|AUTH`, `LOGID`, `COUNT`, `REASON`) are from QRZ's API guide, not observed. Needs a QRZ logbook API access key (QRZ XML/logbook subscription); never put the key in a ticket, log or screenshot.

- [ ] **Editor and vault.** Preferences > External Software > External Logger > Add > QRZ Logbook: callsign, API key (masked, eye works), certificate box. Save, restart: the key is still there (OS vault) and `tr4w.json` does not contain it.
- [ ] **A new QSO.** Log one: it appears in the QRZ logbook, the row reads Idle, no failures. `tr4w.log` (DEBUG) shows `POST https://logbook.qrz.com/api` with `KEY=********` and the key nowhere else.
- [ ] **The wire.** QRZ accepts the form body and the User-Agent `TR4W/<version> (CALL)`. Confirm QRZ returns `LOGID` for an insert and that the `COUNT` / `RESULT` spellings match what `QRZParseReply` expects (a `RESULT=OK` with no `LOGID` pauses the logger as QRZ_LOGID_REQUIRED).
- [ ] **A duplicate.** Log the same call/band/mode/time twice: what does QRZ answer (`FAIL` expected)? Since the M18 change a plain insert whose `REASON` contains the word "duplicate" (assumed from the guide: `Unable to add QSO to database: duplicate`) is DELIVERED with the marker id `qrz:duplicate` (the row shows no failure); any other `FAIL` shows "Failed: QRZ_REJECTED". Confirm the real reason text and that the next QSO still goes. Editing or deleting such a QSO shows "Failed: QRZ_LOGID_UNKNOWN" and sends nothing.
- [ ] **QRZ reply shapes, unobserved (M18).** Confirm against a live logbook: an insert answers `RESULT=OK&LOGID=<n>&COUNT=1` (is it `LOGID=` or `LOGIDS=`?); an edit's `OPTION=REPLACE` answers `RESULT=REPLACE`; the duplicate refusal above; and the delete reply for a present LOGID (`RESULT=OK`, which field names the id).
- [ ] **Edit a delivered QSO** (change the call, then the band): the old row is gone from QRZ and one new row exists, no duplicate. Check the real `ACTION=DELETE` reply is `RESULT=OK`, and what QRZ answers when the LOGID is already gone. **M18, NOT FIXED:** the code treats ANY delete `FAIL` as QRZ_DELETE_REJECTED and the edit does not insert, so an edit of a QSO that was removed from QRZ by hand never reaches QRZ. Once the real "LOGID absent" reply text is observed, recognise exactly that text as delete-succeeded in `TQRZLogbookClient.Remove`; no such text is documented, so none was guessed.
- [ ] **Delete a delivered QSO**: it leaves the QRZ logbook.
- [ ] **A wrong key**, and **a key without a QRZ subscription**: `RESULT=AUTH` pauses the logger (Paused, QRZ_AUTH_REQUIRED) and the QSO stays queued; fixing the key and restarting delivers it.
- [ ] **STATION_CALLSIGN.** QRZ ties a key to one logbook. Log as a different operator (TR4W writes STATION_CALLSIGN only then) and see whether QRZ refuses it.
- [ ] **Rate limit / outage.** Whether QRZ answers HTTP 429 and with what Retry-After is unknown; a 5xx is treated as uncertain and pauses.

---

## Added 2026-11-14 -- A PROFILE APPLY OPENS, CLOSES AND MOVES THE WINKEYER (cw-keying)

`uRadioConfigApply.ApplyProfile` never touched the WinKeyer: it opened only at
startup and from the Alt menu re-open, so one added in the setup wizard or
Preferences waited for a restart, and one moved to another port kept its old
port and reader thread while CW silently fell back to the CPU keyer. Now
`ApplyProfile` calls `uWinKey.wkStop` (waits for the open and the reader, then
closes and frees the port) before the keyer settings are rewritten, and
`wkStart` (open on a worker thread) after the radios reopen. Saving an edited
keyer that an active slot uses now re-applies the profile. Unit-tested
(`uTestRadioConfigStore.Test_AppliedSnapshotSeesAChangedKeyer` /
`Test_ActiveSettingsChangedSeesAMovedWinKeyer`) and source-guarded
(`uTestStatusAndNotice.Test_ApplyProfileStopsAndReopensTheWinKeyer`); the port
itself has never been opened this way. Oracle: the gui-test case `wizard-keyer`
on the VM, which has a live WinKeyer on COM3.

- [ ] **Tools > Setup Wizard, add a WinKeyer on COM3, finish -- no restart.**
  EXPECT: the WK panel shows `WK<n> v<n>` within a second or two, F1 keys
  through the WinKeyer, and `tr4w.log` shows `Calling tCreateThread from
  WinKeyer` after `[ApplyProfile] phase 3`.
- [ ] **Preferences, the profile using that WinKeyer, Activate.** EXPECT: the
  WinKeyer closes and reopens (the WK panel greys, then comes back) and
  keys F1; no `[WinKey] stop:` Error in the log.
- [ ] **Move it: edit the keyer from COM3 to another port, Save (not
  Activate), with the keyer on the new port.** EXPECT: the log names the
  keyer as changed and re-applies the profile; the WinKeyer opens on the
  NEW port and keys. Move it back to COM3 and Save: it opens on COM3.
- [ ] **Switch the profile's CW output from the WinKeyer to CAT, Activate.**
  EXPECT: COM3 is released (another program can open it) and CW goes by CAT.
- [ ] **Alt-menu WinKeyer re-open twice in quick succession.** EXPECT: it
  reopens once; at most a `[WinKey] not opening: an open is already in
  progress` warning, never two readers (keying and the speed pot still work).

## Added 2026-11-13 -- EACH QSO STORES THE LICENSE YEAR IT SENT (issue 300, log schema 8)

Unit-tested (`uTestLogYearSent`, `uTestLogMyFacts.TestTheStoreRecordsTheYearOurQSOSent`,
`uTestLicenseYearScope.Test_ALoggedQSOKeepsTheYearItSent`). SUPERSEDES the
second item of the 2026-11-12 entry below: "Also this contest" no longer
changes logged QSOs. The Preferences question has TWO buttons ("Also this
contest", "Station default only"), and after "Also this contest" a second
question offers to correct the logged QSOs (issue 300 step 7; the gate is
`uTestLicenseYearScope.Test_TheCorrectionIsAskedOnlyAfterAlsoThisContest`, the
dialogs have never been on a screen).

- [ ] **EUHFC with year 64 and two QSOs logged. Preferences > Station, License
  year 05, Save.** The first box has two buttons; Enter and Escape choose
  "Station default only". Choose "Also this contest": a second box, "Correct
  logged QSOs?", says 2 QSO(s) sent 64 and asks to change them to 05.
  Enter, Escape and X all answer No: the export still sends `64` for both.

- [ ] **The same, answering Yes.** Both QSOs export `05`; a third QSO logged
  afterwards sends `05` too.

- [ ] **No QSOs logged, or "Station default only", or 1964 -> 64 (the same year
  sent).** No second box.

- [ ] **EUHFC with year 64, log a CW and an SSB QSO, then change the year to 05
  ("Also this contest").** Export ADIF and Cabrillo: the two old QSOs send
  `599 64` / `59 64`; a QSO logged after the change sends `05`.

- [ ] **Edit QSO on one of them.** The "Year sent" box (our-station group, third
  row) shows `64`; type `05`, Save: that QSO now exports `05`, the other
  `64`. Type `1985` or `x`: refused with "Improper license year sent!!".
  In CQ WW the box is empty and greyed.

- [ ] **A log made by 5.0.40 (schema 7) with QSOs**, opened by this build: the
  log says "schema 8: N QSO(s) given the licence year this contest sends";
  the export is unchanged; change the contest's year and the old QSOs keep
  theirs. 5.0.40 refuses the log afterwards (expected).

## Added 2026-11-12 -- PREFERENCES ASKS WHERE A NEW LICENSE YEAR GOES (issue 300)

Unit-tested (`uTestLicenseYearScope`, `uTestStationFactOverrides`
`Test_OneFactIsWrittenTheMomentItChanges`); the question itself has never been
on a screen. "Also this contest" and "This contest and its existing QSOs" do
the SAME thing today -- a logged QSO stores no sent year, so its export always
sends the contest's current year (that pin was flipped by schema 8 on
2026-11-13 -- see the entry above).

- [ ] **European HF Championship (or KVP) open, created with year 64. Preferences
  > Station, License year: type 05, Save.** A question titled "License year"
  > appears with two buttons (three until issue 300 step 7). Enter AND Escape both choose "Station default
  > only"; closing the box with X does too. Export ADIF: the STX_STRING still
  > sends `599 64`.
- [ ] **The same, choosing "Also this contest".** Export ADIF and Cabrillo: every
  QSO now sends `05`, including the ones logged before the change. Close and
  reopen the log: it still sends `05` (the choice is written to the log at
  once, `MY LICENSE YEAR` row source `contest`), and Preferences shows 05.
- [ ] **A contest that never stated a year** (the year came from the Station
  page, not New Contest): change the Station year, choose "Station default
  only". The contest keeps sending the OLD year after a close and reopen.
- [ ] **CQ WW (no year exchanged): change the License year.** No question.
- [ ] **Type letters in License year and Save.** The usual "these entries were
  not accepted" message; the contest's year is unchanged whatever was
  answered.
- [ ] **The default CW exchange memory** of a year contest after "Also this
  contest": does F2 / the CQ exchange send the new year at once, or only
  after a reopen? Set-up writes those memories; this change does not rewrite
  them. Report which.
- [ ] **gtk2 / cocoa:** the three captions fit and the default button is the
  station-only one.

## Added 2026-11-12 -- ENTER ON AN EMPTY EXCHANGE, AND THE STATION TOOLTIPS (issues 292, 280, 279)

Unit-tested (`uTestEmptyExchangeNotice`, `uTestPrefsPlacement`); none of it seen
on a screen.

- [ ] **CW Open, CQ mode: type a call, Enter (call and exchange go out), clear
  the exchange box if it was pre-filled, Enter again.** The notice line says
  "Not enough info in exchange!!" with the warning beep, and nothing is
  logged. The FIRST Enter is silent as before, and with LOG WITH SINGLE ENTER
  on, the first Enter is still silent. Search and pounce is unchanged.
- [ ] **General QSO (or POTA / BWQP), the same two Enters** with an empty
  exchange: no message -- the QSO logs, as before.
- [ ] **Preferences > Station, hover over Grid square** with help\help_en.po
  installed: the setting's help appears as a tooltip. The unit test proves
  the Hint is assigned; if nothing appears on screen, the defect is in the
  display, not the assignment -- say which other Preferences boxes show one.
- [ ] **Preferences > Web Server** reads "There are no settings on this page
  yet." and no longer points at "existing configuration screens".

## Added 2026-11-12 -- MY LICENSE YEAR: THE SENT YEAR HAS ITS OWN SETTING, BOX AND ROW (issue 298)

Unit-tested (`uTestLicenseYearSetting`, `uTestStationFactOverrides`); nothing
below has been seen on a screen. No schema change (still 7). The year you SEND
was the MY ZONE setting relabelled; it is now `MY LICENSE YEAR`.

- [ ] **Preferences > Station information has a License year box**, in the
  Contest exchange column under Park, with its own tooltip (it describes the
  year, four digits or two). The CQ zone box is still labelled CQ zone in
  EVERY contest -- open Preferences with an EUHFC log and with a CQ WW log
  and confirm the zone box never changes its words.
- [ ] **Type 1985 (or 85) in License year, Save, open a new EUHFC contest.** The
  New Contest row reads MY LICENSE YEAR and is pre-asked; the default CQ
  message and the Cabrillo/ADIF sent exchange carry `85`. KVP the same.
- [ ] **Your EUHFC log from before this build** (`EUROPEAN HFC 2026-11-11
  NY4I.log` -- copy it first, do not open the only copy): its year, which
  the log stored as MY ZONE, is moved to MY LICENSE YEAR when the contest
  opens, so the Cabrillo and ADIF sent exchange show the year you stated
  (not `08`/`8`, not your ITU zone). Preferences shows the STATION's
  License year (the default), not this contest's, so it may read empty
  there. If the sent year is missing, say what the log's MY ZONE held.
- [ ] **A zone contest is untouched**: CQ WW still sends its CQ zone, and the
  License year box being filled changes nothing in it.
- [ ] **An EUHFC contest with no License year** warns at startup ("MY LICENSE
  YEAR is empty ...") and sends no year, rather than your CQ zone.

## Added 2026-11-12 -- THE RECEIVED YEAR ON SCREEN AND IN EVERY EXPORT (issue 298, stage 3)

Unit-tested (`uTestReceivedYearDisplay`); nothing below has been seen on a
screen. No schema change (still 7).

- [ ] **The log grid shows the year as typed.** In an EUHFC or KVP log the
  column headed Year shows `05`, not `5` (a CQ WW log still shows its
  zone under `Zn`).
- [ ] **Edit QSO names the year.** Open an EUHFC QSO in Edit QSO: the box that
  said Zone is labelled Year and holds two digits. Then open a CQ WW QSO in
  the same session: it says Zone again (the form is reused). The "Our
  station for this QSO" CQ zone box on a NEW EUHFC QSO shows your CALL's
  CQ zone (e.g. 15 for an S5), not your licence year -- an EUHFC QSO logged
  before this build still shows the year it recorded (80 in NY4I's log);
  nothing rewrites it.
- [ ] **Edit the year, then export.** Change a QSO's year in Edit QSO and save:
  the ADIF `SRX_STRING` and the Cabrillo received column both carry the
  NEW year (the ADIF used to carry the typed one). A QSO typed `5` exports
  `SRX_STRING` `599 05` now.
- [ ] **ADIF MY_CQ_ZONE.** Export ADIF from a NEW EUHFC log: `MY_CQ_ZONE` is
  your call's CQ zone, never your licence year.
- [ ] **UDP.** With UDP broadcast on, an EUHFC QSO's contact carries the year
  in `<zone>` (5 for 05, as before) and `599 05` as its exchange.

## Added 2026-11-12 -- LOG SCHEMA 7: THE RECEIVED YEAR IS READ FROM ITS OWN FIELD (issue 298, stage 2)

Unit-tested (`uTestLogReceivedYear`: the kinds, the parser, Edit QSO's save
rule, the ADIF import through `ParseADIFRecord`, the v7 re-carry, a QSO
received live through the NET_QSOINFO arm); nothing below has been seen on a
screen. **Keep a copy of the log first: a log this build opens is refused by
5.0.37 and earlier.**

- [ ] **Edit QSO keeps the year and the zone together.** In an EUHFC log, open
  a QSO in Edit QSO: the zone box shows its year as two digits (`05`, not
  `5`). Change it (e.g. 85 to 84), save, then: the log grid's Year column
  shows 84, a Rescore counts 84 (not 85) on that band, and Cabrillo's
  received column reads `599 84`. Empty the box and save: the grid shows no
  year and the QSO earns no year multiplier. Type `1982` or `8A`: the save
  is refused with "Improper license year!!" and the form stays open.
- [ ] **An existing EUHFC/KVP log migrates.** Open an EUHFC log last saved by
  a stage-1 build (or 5.0.37): nothing visible changes -- years, score and
  export are what they were -- and the log is now schema 7.
- [ ] **ADIF import carries the year.** Export ADIF from an EUHFC log, start a
  new EUHFC log, import that file: every QSO keeps its year (grid Year
  column, Cabrillo received column, the score's multipliers). Before this
  change it came back with none. An ADIF from another logger whose year is
  only in `CQZ` imports that value as the year.
- [ ] **Multi-op.** Two stations on EUHFC (TR4WServerPy moved to protocol 3,
  see stage 1 below): a QSO logged on one shows the right year on the
  other, in the grid and in its Edit QSO.

## Added 2026-11-13 -- NETWORK PROTOCOL 4: THE PEER'S SENT YEAR (issue 300)

The QSO record also carries the year its SENDER sent (bytes 327..329, from the
same reserved bytes); sizes unchanged, no schema change. What only a real run can
judge:

- **TR4WServerPy (the pi400) must be on protocol 4**, or every station of this
  build is refused ("server older"); a protocol-3 station meeting a protocol-4
  server is refused ("server newer"). Deploy the master change first.
- Two stations on EUHFC with DIFFERENT MY LICENSE YEARs (say 64 and 85): log a
  QSO on each; the OTHER station's log row holds the logger's year in `year_sent`
  (not its own), and its ADIF/Cabrillo export shows that year in the sent
  exchange. A catch-up after a restart keeps it. Restock an empty server and
  catch up from it: the years survive. A record logged before this change
  (year none) exports the session's year, as before.

## Added 2026-11-12 -- NETWORK PROTOCOL 3 AND LOG SCHEMA 6: THE RECEIVED YEAR (issue 298, stage 1)

The QSO record carries the received year in bytes that were reserved; packet and
record sizes are unchanged. What only a real run can judge:

- **TR4WServerPy must be moved to protocol 3** (it judges the version as equal),
  or every station of this build is refused with "protocol mismatch". The in-tree
  `tr4wserver` builds from this tree and is already 3. Then two stations: log an
  EUHFC QSO on one, check the other's log row has `rcvd_year` (and a catch-up
  after a restart keeps it).
- Opening an existing EUHFC or KVP log migrates it to schema 7 (6 was stage
  1's; stage 2's 7 re-copies the years) and copies each
  QSO's year out of the zone column; **5.0.37 cannot open it afterwards** --
  keep a copy before trying. A log of any other contest gets an empty column.

## Added 2026-11-12 -- THE DEFAULT IS NOW 64-BIT: WHAT TO CHECK AT THE FLIP (issue 299)

You ruled the 64-bit build the default and the 32-bit DLLs out of `tr4w\target`. The tree now
builds, tests and packages x86_64: `FullBuild.ps1` stages `tr4w\target\tr4w.exe`, and `tr4w\target`
holds the x64 DLLs (the 32-bit set was deleted from the tree later the same day, see
`docs/64_BIT_TASKLIST.md`). Nothing below has been run by anyone:

- [ ] **Launch from `tr4w\target`**: after a `FullBuild.ps1`, `tr4w\target\tr4w.exe` opens your contest
  log with no error box and `tr4w.log` says `HamLib DLL = ...\target\libhamlib-4.dll, x64 (64-bit)`.
  (A 32-bit `libhamlib-4.dll` is no longer anywhere a 64-bit exe looks.)
- [ ] **Install the x64 installer OVER a 32-bit 5.0.x install on a 64-bit Windows** (a test machine/VM,
  as in the installer item below): `tr4w_setup_<version>-x64.exe` is the only installer the release
  builds; the 32-bit one no longer exists.
- [ ] **A HamLib radio** loads the 64-bit `libhamlib-4.dll` from the install folder and connects.
- [ ] **K4 (or any LAN radio) exit time**: exit is prompt and `tr4w.log` shows
  `[WaitForPollingThread] Thread exited cleanly` -- the fix is in, the unit tests pin it, a real
  radio has not shown it since.
- [ ] **A big QSO number**: type `99999999999 TOM` as a number-and-name exchange; it must be refused (it is
  now, in the unit tests and the corpus, on x64 -- `Val` was not range-checked on Win64).

## Added 2026-11-12 -- THE 64-BIT (x64) WINDOWS BUILD (issue 299)

32-bit Windows is retired (NY4I: no plans to ever support it). Step 1 (rebuild, headless export
identical to the old 32-bit build, GUI starts) is recorded at the top of `docs/64_BIT_TASKLIST.md`.
Nobody has used the x64 app for anything real. **Run:** `C:\tr4w-d12\build-out\app-x86_64-win64\tr4w_fpc.exe` (rebuild first with
`.\tr4w\build\Build-App.ps1`; its 64-bit DLLs are staged beside it). Use a
copy of your station settings, not the live ones, for the first pass.

- [ ] It starts, opens your contest log, and shows the main window with no error box
- [ ] Preferences opens, every page loads, a change saves and is still there after a restart
- [ ] A new contest, a QSO logged, edited and deleted; the log grid and score update
- [ ] A SERIAL radio (an Icom CI-V and a Yaesu or Kenwood if you have them): connects, frequency and
  mode follow the dial, a band change from TR4W reaches the radio
- [ ] A LAN radio (K4 or an Icom LAN radio): connects, credentials are sent, reconnects after a drop
- [ ] A HamLib radio (this is the first time the 64-bit `libhamlib-4.dll` is actually loaded)
- [ ] CW from the function keys: CW-by-CAT, a WinKeyer, and DTR/RTS keying; speed changes; Esc stops it
- [ ] DX cluster login, spots in the band map, click-to-tune
- [ ] WSJT-X: decodes arrive, a logged QSO is accepted
- [ ] An external logger (WRL or Club Log), which exercises the 64-bit OpenSSL pair
- [ ] A multi-op station against `tr4wserver` (the 64-bit server now builds and is in the x64
  installer, but it has never been RUN)
- [ ] SO2R with two radios; the intercom/voice (winmm) functions if you use them
- [ ] ADIF and Cabrillo export from the GUI; compare with what the released 5.0.37 (the last
  32-bit build) gives for the same log
- [ ] **The 64-bit INSTALLER (nothing has ever run it).** Built by `FullBuild.ps1
  -BuildInstaller` into `tr4w\build\release\tr4w_setup_<version>-x64.exe`. On a TEST machine or VM
  that has a 32-bit TR4W in `C:\Program Files (x86)\TR4W` with real settings and contest logs
  (copy a station's folder there; do not use the live PC): close TR4W, run the x64 installer.
  Expected: a message names the old and new folders; TR4W lands in `C:\Program Files\TR4W`;
  `settings\tr4w.json`, every contest folder and loose `.db` (with `-wal`/`-shm`) are in the new
  folder and open with their QSOs; the old folder keeps its data and loses `tr4w.exe`, its DLLs
  and `tr4wconvert.exe`; the Desktop and Start Menu shortcuts start the 64-bit exe;
  `HKCU\Software\TR4W` names the new folder; a second run of the installer does NOT overwrite the
  new settings. Also: `setup /S` over the old install (no dialog, same result); the installer on a
  machine with a custom 32-bit folder such as `C:\TR4W` (upgrades in place, no stale
  `libgcc_s_dw2-1.dll`); a fresh machine (no old install); and a **32-bit Windows refuses it** (added
  2026-11-12, `.onInit`: the message says TR4W 5 needs a 64-bit Windows and to stay on TR4W 4.x from
  tr4w.net -- the installer is a 32-bit NSIS program, so it starts there; nobody has run it on a
  32-bit OS, and it cannot be tested on this PC). The installer manifest is `requireAdministrator` (measured), so a UAC prompt must
  appear; run it as an account that is also the operator's own, because HKCU, `$DESKTOP` and the
  Start Menu belong to whoever elevates (true of the 32-bit installer too).
- [ ] Start-up time: the first x64 start took 11.5 s to the main window against 2.7 s for i386, almost all of
  it a `DdeConnect` to DXLab Pathfinder -- is that repeatable on your PC?
- [ ] **Exit with the K4 connected is prompt (2026-11-12).** Your first x64 exit took 6 s and logged
  `[WaitForPollingThread] TIMED OUT after 6000ms ... deliberately LEAKED`. The poller had in fact
  exited in milliseconds: the shutdown wait passed a 4-byte thread id where Win64 reads an 8-byte
  handle, so every wait FAILED and it spun to the deadline (reproduced in an x64 unit-test build
  with no radio: 6016 ms; 5/5 checks pass after the fix). Expected now: exit closes the window in
  well under a second, and `tr4w.log` shows `[WaitForPollingThread] Thread exited cleanly` then
  `Freeing radio object` right after `Stopping polling thread`. A line `the wait on the polling
  thread FAILED (error n)` would mean the wait still cannot see the thread -- report it.
- [ ] **HamLib loads from beside the x64 exe (2026-11-12).** Start the x64 exe with the working
  directory at `tr4w\target` (as you did). The startup line must read
  `HamLib DLL = C:\tr4w-d12\build-out\app-x86_64-win64\libhamlib-4.dll, x64 (64-bit), not loaded...`
  -- the copy beside the exe, whatever the working directory holds. Then select a HamLib radio and
  confirm it connects (the first real load of the 64-bit DLL and its `libgcc_s_seh-1`/`libusb`/
  `libwinpthread` dependents).

## Added 2026-11-11 -- EUROPEAN HF CHAMPIONSHIP AND KVP SAY "YEAR", NOT "ZONE"

Unit-tested (`uTestLicenceYearEntry`, `uTestContestDisplay.Test_TotalsDisplay` / `Test_ZoneColumnHeading` / `Test_MyZoneLabel`); nothing below has been seen on a screen.

- [ ] **A lone report.** An EUHFC log on CW: type a call and `599` alone, Enter. The message reads `No license year found!!`, not `Improper zone number!!`. `599 1982` or `599 CT` reads `Improper license year!!`. `599 85` logs as before. Same in a KVP log.
- [ ] **The log column.** The main log's and Edit Log's column over the year reads `Year`, wide enough to read in full; in CQ WW (or any zone contest) it still reads `Zn`. A saved COLUMN WIDTH for that column still applies in both.
- [ ] **The totals rows.** EUHFC's totals grid shows a `Years` row where it showed `Zones`; KVP (multipliers by mode) shows `CW Years` / `Ph Years`. Every other zone contest still shows `Zones` / `CW Zone` / `Ph Zone`.
- [ ] **Preferences > Station information.** In an EUHFC (and a KVP) log the label beside the MY ZONE box reads `License year:`, not cut off; in CQ WW (or any other contest) it reads `CQ zone:`. Searching `MY ZONE` still lands on the box. Hovering the label or the box in EUHFC/KVP shows the year's help ("The last two digits of the year you were first licensed..."), not the CQ-zone help; in CQ WW both show the MY ZONE command's usual help (`Values: Integer. Normally, your zone is determined by your callsign...`).

## Added 2026-11-10 -- EUROPEAN HF CHAMPIONSHIP: A REMEMBERED YEAR MARKS A CALL OR SPOT AS A NEW MULTIPLIER (issue 70)

Unit-tested through the real parser and the sheets (`uTestStatusAndNotice.Test_EUHFCYearNeedFollowsTheRememberedExchange`); nothing below has been seen on a screen. The year comes only from what the program remembers for the call -- INITIAL.EX, a call history file, or a logged QSO -- never from the call itself.

- [ ] **INITIAL.EX with years marks spots.** An EUHFC log, INITIAL.EX holding `S51B 85` (and a line with the RST, `S52C 599 73`). With 85 not yet worked on 20 m, a spot of S51B on 20 m shows the band map's multiplier `M`; after a QSO with any station giving 85 on 20 m, the S51B spot on 20 m loses its `M` and a 40 m spot of it keeps one. A spot of a call INITIAL.EX does not know shows no `M`, as before.
- [ ] **The call window agrees.** Type S51B: the MULT flag and the "Mult needs for S51B" strip follow the same answer (20 empty once 85 is worked on 20, 40 still shown). Year 00 (`S54E 00`) behaves like any other year.

## Added 2026-11-09 -- THE PER-DESTINATION "VERIFY THE SERVER'S CERTIFICATE" BOX (issue 256)

Written with no screen and no network: unit tests pin the rule (global AND destination) for every destination through a fake transport, the definition and settings round trips, the editor's controls on an unshown form, and the Test button. What is below needs a screen, or a server whose certificate TR4W will not accept.

- [ ] **Preferences > Online scoring fits and reads right.** The page has two new check boxes, "Verify the server's certificate": one under the HamScore Service URL (below its Test result) and one under the score Posting URL. Nothing overlaps, nothing is clipped at the page's 572 px, and the Score board hint and the new red warning line at the bottom still fit (the Posting URL block moved up 8 px and the Reading URL block down 10 px; the test-result labels are 32 px high, were 34). Look at it at 100% and 150% scaling, and in a translated language.
- [ ] **Both boxes start ticked, and Save is armed by them.** A fresh settings file, and a settings file saved before this change, show both ticked. Untick one: Save un-greys. Cancel, reopen: ticked again.
- [ ] **Unticking shows the warning, ticking hides it.** HamScore: the sentence "The server's identity is not checked; anyone between you and it can read what you send." appears in the slot under the box (the same label that carries the plain-http note); the Posting URL row shows it as a red line at the bottom of the page. Over a plain `http://` URL the box is greyed (it keeps its value) and the HamScore slot shows the plain-http note instead; a plain http:// Posting URL shows no warning.
- [ ] **The Test button follows its row.** With the global `network.verifyServerCertificates` ON, a server with a self-signed certificate: Test with the box ticked answers `No answer: the server's certificate was not accepted ...`; untick the box, Test again: `Answered 200` (or what it answers), and `tr4w.log` has `server certificate checking is OFF for HamScore by its own setting` (or `score posting`) naming the URL and no password. Ticking the box blanks the old result. The Reading URL Test has no box and obeys the global setting only.
- [ ] **A real self-signed destination, end to end.** A Wavelog or Cloudlog on a LAN with a self-signed certificate: add it in Preferences > External Logger, untick the box in the editor, Save (the row says a restart is needed; restart). A QSO delivers; `tr4w.log` has the Warn naming the definition and its URL. The same box ticked fails closed with a certificate refusal and the delivery retries, it never goes unverified. Club Log and WRL, left ticked, are verified in the same session.
- [ ] **The external logger editor.** Open a Cloudlog, a Club Log and a WRL definition: a "Verify the server's certificate" box row sits last, the caption column beside it is empty, the box fits its caption, and unticking shows the red warning under the rows and lays the dialog out again (taller by one wrapped line, buttons still on screen). A plain `http://` Cloudlog address greys the box and hides the warning. WRL's logbook Refresh uses the box's current state. A DXKeeper or ACLog definition shows no such row.
- [ ] **Global OFF still wins.** With `network.verifyServerCertificates` false in `settings\tr4w.json`, a ticked destination is NOT verified (the log has the existing "OFF by setting" line, not the per-destination one).

---

## Added 2026-11-08 -- ACLOG EXTERNAL LOGGER (issue 33)

Needs a real AC Log (N3FJP) with "TCP API Enabled" ticked (default port 1100). The unit
tests only prove the bytes against a loopback server; nobody has run this against AC Log, and
no reply to `ADDADIFRECORD` is documented.

- [ ] Add an ACLog logger in Preferences > External Logger; the port starts at 1100 when you
  switch the provider from DXKeeper; host `127.0.0.1` (or the AC Log machine's address).
- [ ] Log a QSO: it appears in AC Log's log AND its recent-contacts list.
- [ ] The call, date, time (UTC), band spelling, mode and RST/exchange fields are right in
  AC Log; a phone QSO and a CW one; a QSO whose call or name has an accent (UTF-8).
- [ ] A QSO with `<`, `>` or `&` in a note/comment is stored whole and does not break AC Log.
- [ ] Close AC Log (or untick TCP API) and log QSOs: the row reads Retrying (ACLOG_NOT_REACHABLE),
  logging is not slowed; reopen AC Log and the waiting QSOs drain within about a minute.
- [ ] Log the same call twice in the same minute: note what AC Log does (duplicate row, refusal).
- [ ] Edit a delivered QSO and delete one: each shows Failed with `ACLOG_EDIT_UNSUPPORTED` /
  `ACLOG_DELETE_UNSUPPORTED`, AC Log is untouched, and later QSOs still deliver.
- [ ] An old settings file with `EXTERNAL LOGGER = ACLOG` becomes an ACLog definition on first
  start (host kept, port 1100 unless one was set).

## Added 2026-11-08 -- SPLIT BY '-' WITH VFO B RECEIVING ON A TS-890S (issue 38)

The transmit-frequency entry (the `-` key) always wrote the TX frequency to VFO B and the LAN Kenwood always sent `FT1;`. With VFO B receiving that made TX = RX = B: no split. The radio now names its split TX VFO (`SplitTransmitVFO`); only the TS-890S changes its answer, to the VFO it is NOT receiving on (tracked from `FR`), and the `-` entry splits through `SplitTransmittingOn` with that VFO. With A receiving the bytes are exactly as before (`FB<freq>;` then `FT1;`, off `FT0;`). With B receiving it sends `FA<freq>;` then `FT0;`, and off sends `FT1;`. Split OFF from ANY path now puts TX back on the receive VFO (with B receiving it used to send `FT0;`, which turned split ON). The band map's QSX, WSJT-X and the TCI server still write B and send `FT1;` -- unchanged on purpose, still A-centric for B receiving. Unit-pinned in `uTestKenwoodLANSplit`; what the radio does with it is not. Hamlib agrees with `FT0` for "on, B receiving"; the "off" spelling is reasoned from FT = "TX VFO" (Hamlib's own off arm sends `FT0` regardless, which would leave B-receiving in split). Also still open from before: does `FT` alone make a real TS-890 report `TB1` (the comment in `TKenwoodLAN.Split`)? Watch `tr4w.log` at TRACE for `ParseTBResponse`, `ParseFTResponse`, `ParseFRResponse`.

- [ ] **TS-890S over LAN, VFO A receiving.** Press `-`, enter a TX frequency. Split comes on (radio and TR4W's split indicator), RX stays on A at its frequency, VFO B shows the entered frequency and transmits there. Press `-` again: split off, TX back on A.
- [ ] **TS-890S over LAN, VFO B receiving** (press A/B on the radio first). Press `-`, enter a TX frequency. Split comes on, RX stays on B and B's frequency is NOT changed, VFO A shows the entered frequency and transmits there (key briefly into a dummy load, or watch the TX VFO indicator). Press `-` again: split OFF (not on), TX back on B, and the radio reports `TB0`.
- [ ] **Band-map click with B receiving does not split.** With B receiving and split off, double-click an ordinary (non-QSX) band-map spot: the radio must NOT go into split (it used to, because the tune's split-off sent `FT0;`). Known and unchanged: that tune writes VFO A, not the receive VFO.
- [ ] **Mode with B receiving.** After the B-receiving entry, say whether VFO A's mode changed. Known, not new: `OM` sets the mode of the receive VFO whatever VFO is named, so TR4W can only set the mode of the receive VFO.
- [ ] ~~**FlexRadio: unchanged.**~~ Superseded 2026-11-15: the Flex now tracks the active slice -- see "SPLIT BY '-' ON A FLEX WITH SLICE B ACTIVE (issue 259)" below.
- [ ] **TS-990S (if one is to hand): unchanged.** It shares the LAN base but keeps "B transmits" (`FT1;`/`FT0;`) whatever VFO receives, because its split works differently (Hamlib: TB, RX main / TX sub).

---

## Added 2026-11-08 -- DXLAB PATHFINDER CLEARS THE EXCHANGE (issue 48)

The DDE message from PathFinder used to put the call in the call field and leave whatever was in the exchange field. It now clears the exchange first (`tCleareExchangeWindow`, which hands the clear to the main thread when it is called from another one), as the band map's tune path does. Not unit-testable: it needs DXLab's DDE client and the live window.

- [ ] **Clear and prefill.** With DXLab PathFinder running and enabled, type some text in the exchange field, then send a call from PathFinder. The exchange field empties, the call appears in the call field with the caret at the end, and a call-history or remembered-exchange prefill follows for that call. No `entry-field guard` complaint in `tr4w.log`.

---

## Added 2026-11-08 -- PREFERENCES: THE CONTEST PAGE IS SPLIT INTO LEAVES; A HEADING WITH NO PAGE LISTS ITS PAGES

The Contest page was one long list. Its settings now sit on eight leaves under Contest, beside Printed log: **QSO settings, Modes, Initial exchange, Multiplier data, Quick QSL, QTC, Contest rules, Cabrillo headings**. Contest itself keeps the rest (Contest, Contest Name, Contest Title, Auto-CQ Delay Time, Grid Map Center, the RST and message rows, ...). Only where a control sits changed: keys, scope and stored values are untouched. `uTestPrefsPlacement` pins every key's leaf and builds the real window to prove each setting has exactly one control. Separately, a heading with no page of its own (today only **External Software**; Operating has its own page) now shows its sentence plus one button per page under it.

- [ ] **The Contest leaves.** Open Preferences with a contest log open. Contest has the eight children above plus Printed log. Each holds only its rows: **QSO settings** -- QSO By Band, QSO By Mode, QSO Number By Band, the four QSO Points rows (QSO By Band/Mode and the points greyed "(set by the contest)"); **Modes** -- Digital Mode Enable, Multiple Modes; **Initial exchange** -- Initial Exchange Filename (Browse...), Use Call History File, Call History Filename (Browse...), Custom Initial Exchange String, Initial Exchange Cursor Pos, Initial Exchange Overwrite, Reverse Initial Ex, Exchange Memory Enable; **Multiplier data** -- Domestic Filename and the three MULT BY / MULT SHEET rows greyed, Mult Report Minimum Bands, Remaining Mult Display Mode, Count Domestic Countries, Show Domestic Multiplier Name, Literal Domestic QTH; **Quick QSL** -- the five Quick QSL rows, QSL Mode, Auto QSL Interval; **QTC** -- QTC Enable, Extra Space, Minutes, QRS; **Contest rules** -- Minitour Duration (greyed), R150S Mode, RFOBL Mode, Sprint QSY Rule, Ten Minute Rule, Single Band Score, Multiple Bands; **Cabrillo headings** -- the seven CATEGORY rows. Nothing appears twice and the Contest page no longer shows any of them.
- [ ] **Search and Ctrl-J land on the leaf.** Search `QTC MINUTES`, `CATEGORY-POWER`, `SPRINT QSY RULE`, `CALL HISTORY FILENAME`: each hit names its new leaf and opens it with the control focused. The same for ShowPreferencesForCommand (any route that opens Preferences at a command, e.g. from a setting's help).
  - Windows search PASS: all four hits opened their leaf and focused the control. Direct ShowPreferencesForCommand routes remain untested.
- [ ] **Save round trip.** Change one value on three leaves, Save, reopen the log: the values held, contest-scoped ones in the log, station ones in `settings\tr4w.json` under their OLD keys. `tr4w.log` has no `editor(s) in Preferences` Error.
  - Windows contest PASS: QTC MINUTES, CATEGORY-POWER and SPRINT QSY RULE survive Save/restart under their original SQLite keys; Cancel and restoration passed. Station JSON Save/Cancel passed, but Radius Of Earth reopens blank: [#295](https://github.com/TR4W/TR4W-D12/issues/295). Parent remains open for complete station round trip.
- [ ] **German.** The five new leaf names (QSO settings, Quick QSL, QTC, Contest rules, Cabrillo headings) are English until translated (fuzzy, empty); nothing is clipped in the tree.
- [ ] **External Software overview.** Click External Software: under "Choose one of the pages listed under this heading." are buttons WSJT-X, External Logger, DXLab, MMTTY. Tab reaches them; Enter or a click opens that page and selects it in the tree. Click Operating: its own page shows as before, no buttons. Click a leaf, then External Software again: the buttons are there once (not doubled).
  - Later 47-page audit verified Operating has its own page, with no overview buttons (tag 21); previous wrong-page assertion is superseded. Enter failure #297 still keeps this parent open.
  - Windows partial 2026-11-12: Tab reaches all four; mouse clicks open all four leaves; returned overview has no duplicate buttons. Enter fails on all four: [#297](https://github.com/TR4W/TR4W-D12/issues/297). Operating-page assertion rejected after screenshot review; remains untested.

---

## Added 2026-11-08 -- CALL HISTORY DOWNLOAD (supercheckhistory.com)

Help > Download call history for this contest (SS CW and SS SSB only). Manual only: nothing downloads by itself. NO test touches the site; the one real fetch is yours, by hand, and the site blocks hammering, so do it ONCE and then once more for the 304 -- do not repeat it. (`uCallHistoryDownload`, `uHTTPDownload.DownloadFileConditional`; rules in the supercheckhistory-download-rules memory.)

- [ ] **First download (200).** Open an SS CW log (or SS SSB). Help > Download call history for this contest. The status line shows `Downloading call history...` and then `Call history updated (N entries, <date>); it is in use now (N calls)` (it used to say it takes effect the next time the contest is opened; the running contest reads the new file at once). `target\settings\CallHistoryFiles\ARRL-SS-CW.txt` exists (the writable folder, NOT beside the program) next to `ARRL-SS-CW.txt.meta` (four lines: the ETag, Last-Modified, a UTC time, the file's size in bytes), and no `.tmp`. `tr4w.log` has `[CallHistory] GET https://supercheckhistory.com/downloads/N1MM/ARRL-SS-CW.txt (If-None-Match "", ...)` then `updated: <rows> rows, <usable> usable`, and the `[HTTP] request` DEBUG line shows `User-Agent: TR4W/<version>`. **If it says "the file has too few usable rows"** the 50 % yield threshold (rows that give BOTH check and section) is wrong for the site's real file: tell the agent the numbers on the `[CallHistory] the download was not kept` line; the thresholds are unattended guesses.
- [ ] **Second download (304).** Immediately again: `Call history already current`. `tr4w.log` shows `If-None-Match "<the ETag>"` and `is current (304)`. The file is unchanged (same size and time).
- [ ] **A hand-edited file is not answered 304.** Append a comment line to `ARRL-SS-CW.txt` and download again: the log shows `If-None-Match ""` (no condition: the size no longer matches the sidecar) and the file is replaced.
- [ ] **It takes effect at once, and only if it is the file in use.** Tick USE CALL HISTORY FILE with CALL HISTORY FILENAME blank, download: the message says it is in use now and `[CallHistory]` names `ARRL-SS-CW.txt`; the prefill works (`N6TV`) without reopening the log (reopening still loads it). With CALL HISTORY FILENAME set to another file, the download message adds that the downloaded file is not the one in use and nothing is reloaded.
- [ ] **The legacy file still works.** With only `SSCW.txt` in `tr4w\target\CallHistoryFiles\` and no `ARRL-SS-CW.txt` anywhere, blank CALL HISTORY FILENAME: the log says `reading the legacy file`. Once the downloaded `ARRL-SS-CW.txt` exists it wins.
- [ ] **A contest with no site file.** In any other contest (CQ WW) the menu item says `This contest has no call history download` and nothing is requested.
- [ ] **No network / blocked.** With the network off: `Download failed (<reason>); the previous file was kept`, and the old file and `.meta` are unchanged. (Never provoke a 429 or a block on purpose.)
- [ ] **Replace while open.** Download while the SS log is open and reading the file is not needed (it is read at open only); confirm the replace succeeds on Windows with the file open in an editor or in Explorer's preview.
- [ ] **The Help menu caption and the five messages in another language** (German): the caption is an English fallback until the `.po` entries are translated (they are added as fuzzy, empty). Check nothing is clipped on the status line.

---

## Added 2026-11-07 -- CALL HISTORY FILE PREFILLS SWEEPSTAKES' CHECK AND SECTION

A call history file (N1MM format) is read at contest open into the initial-exchange store; Sweepstakes takes Exch1 (the precedence), Sect and CK from each row (`uCallHistory`, `TContestBase.CallHistoryFields`). Off by default.

- [ ] **Load.** Put `SSCW.txt` in `tr4w\target\CallHistoryFiles\` (beside the program). With the SS log OPEN (the two settings are contest-scoped, so they are stored in that log), Preferences > Contest > Initial exchange: tick USE CALL HISTORY FILE and set CALL HISTORY FILENAME to `SSCW.txt`. Reopen the log. `tr4w.log` has a `[CallHistory]` Info line: rows, entries added, rows skipped for a missing field, and the time taken (expect well under a second), plus a line naming `!!`directives that are ignored, if any.
- [ ] **Browse picks the file.** Preferences > Contest > Initial exchange: the CALL HISTORY FILENAME row has a Browse... button at its right, inside the page (the edit box is shorter to make room; in German the button reads "Durchsuchen..." and must not be clipped). Blank, the box shows the contest's default greyed (`ARRL-SS-CW.txt` in an SS CW log, `ARRL-SS-SSB.txt` in an SS SSB log; changed 2026-11-08, the old `SSCW.txt` / `SSSSB.txt` are the fallback). Browse opens in the `CallHistoryFiles` folder; pick `SSCW.txt`: the box reads `SSCW.txt` (a BARE name, not a path). Pick a file in any other folder: the box holds its full path. Save, reopen the log: the `[CallHistory]` line names the picked file. INITIAL EXCHANGE FILENAME's Browse... stores the full path of the `.ex` picked. The DVK recorder and MMTTY Browse buttons still work (they now share the same picker).
- [ ] **The contest's default file.** Leave CALL HISTORY FILENAME blank with `SSCW.txt` in the `CallHistoryFiles` folder: SS CW reads it by itself through the LEGACY fallback (the default is now `ARRL-SS-CW.txt`; SS SSB falls back to `SSSSB.txt` -- N1MM's names, NY4I 2026-11-07), and `tr4w.log` says `reading the legacy file`. Then set CALL HISTORY FILENAME to supercheckhistory.com's `ARRL-SS-CW.txt` (its column order differs: `Call,Exch1,CK,Sect,UserText`): same prefill for a call in both files.
- [ ] **Prefill.** Type `N6TV` and move to the exchange: it holds `SCV 72`. `NY4I` gives `WCF 80`, `N4AF` gives `NC 58` (the order since issue 518). A station whose file row has a one-digit check (e.g. `AA1RB,VA,VA,8`) gives `VA 08`.
- [ ] **Mult needs strip.** Typing `N6TV` names SCV in the "Mult needs for" header, with no check in it.
- [ ] **A spot comment outranks the file.** With CLUSTER SPOT COMMENT MULTIPLIER on and a spot for N4AF whose comment says `WY`, type N4AF: the strip names WY, not the file's NC (the exchange window still offers `NC 58`). Log a QSO with N4AF as NC: the strip then shows NC whatever the spot says.
- [ ] **Nothing changes when off.** Untick USE CALL HISTORY FILE and reopen: no `[CallHistory]` line, no prefill for N6TV.
- [ ] **A missing file** (a misspelt name) gives one `[CallHistory]` Warning in `tr4w.log` and no dialog.
- [ ] **FLUSH INITIAL EX** does NOT write the history entries into INITIAL.EX (only what the log remembers).

---

## Added 2026-11-07 -- THE "MULT NEEDS FOR" STRIP TAKES A SPOT'S SECTION (issue 12 follow-up)

For a typed call the program remembers nothing about, the strip now uses the section/state/county a cluster spot for that call carries in its comment -- the same answer the band map gives that spot. Needs CLUSTER SPOT COMMENT MULTIPLIER on.

- [ ] **ARRL Sweepstakes.** With a spot on the band map for a call you have never worked, comment carrying a section (e.g. `CQ NTX`), type that call: the "Mult needs for" header names the section and the band cells show where it is needed, and it matches the spot's red `M`. Turn the setting off: the strip no longer names it (and the spot's `M` goes too).
- [ ] **What the program remembers wins.** Type a call the LOG or INITIAL.EX holds with a different section than its spot comment: the strip shows the remembered section. (A CALL HISTORY FILE's entry does NOT win: the comment outranks it -- see the call history item above.)
- [ ] **A QSO party** (a county or state in the comment) behaves the same.

---

## Added 2026-11-07 -- ALT-P AND STATIONS OPEN WITH THEIR ROW SELECTED, ON LINUX TOO

On gtk2 a list-view selection written before the list has its window is lost when the window is made (measured on the Linux CI runner; Windows and macOS keep it). Every TR4W list-view selection now goes through `uLCLFormHelpers.SelectListViewRow`, which makes the window first and then writes the row into it. `uTestListViewSelection` shows both real forms off screen and asks the WIDGET which row is selected, with no Linux exception. It passes on Windows; the Linux CI run is its first real test. A screen is still needed to see the highlight.

- [ ] **Linux (gtk2), Alt-P.** Open Alt-P: one row is highlighted, F1 (or the key you right-clicked on the function-key bar). Edit F6, close, open Alt-P again: F6 is highlighted. Change the bank: the first row of the new bank is highlighted. Enter / double-click edits THAT row.
- [ ] **Linux (gtk2), Stations.** With the Stations window open, log or enter a call: its row is highlighted and scrolled into view. Enter a second call: the highlight moves, and only one row is highlighted.
- [ ] **Windows and macOS.** The same two checks, to confirm nothing changed.

---

## Added 2026-11-07 -- THE NEEDS STRIPS AND THE TOTALS GRID SHOW ONLY THE CONTEST'S BANDS (NY4I, Florida QP)

"QSO needs for <call>" listed 160 and 80 in the Florida QSO Party, whose class uses 40/20/15/10 only (the Mult strip already left them blank). The QSO strip's mask now goes through `CreditedBands`, as the Mult strip's does; the totals grid's 160 and 80 headers are blank for such a contest. Columns do not move: an unused band is an empty cell / unnamed column in its usual place. Pinned by `uTestStatusAndNotice` (`Test_TheQSONeedsStripOffersOnlyTheContestsBands`, `Test_TheTotalsHeadersNameOnlyTheContestsBands`) on the streamed form; nothing has looked at a running window.

- [ ] **Florida QSO Party, a call typed.** Both QSO-needs rows (CW and SSB) show 40 20 15 10 and nothing under 160 or 80; the Mult-needs rows as before. The empty 160/80 cells are plain background, no stripes.
- [ ] **The totals grid (top left) in Florida.** The 160 and 80 columns have no header and no numbers; 40-10 and All are named where they always were, and the active band's header is still highlighted.
- [ ] **CQ WW (or any all-band contest).** All six bands still show in both strips and in the totals headers.

## Added 2026-11-07 -- CLOUDLOG / WAVELOG EXTERNAL LOGGER (issue 204)

New contacts go to a Cloudlog or Wavelog instance through `POST <address>/api/qso` (the key is in the JSON body). The unit tests (`uTestCloudlog`) run the real request path against a scripted transport; they cannot talk to a real server. Both programs' behaviour below was read from their source (Api.php, Logbook_model.php), never run. **Neither has an edit or delete call**, so editing or deleting a contact that was already delivered fails visibly instead (decision for NY4I, see `EXTERNAL_LOGGERS_DESIGN.md`).

- [ ] **A real Wavelog and a real Cloudlog.** Preferences > External Software > External Logger > Add > Cloudlog / Wavelog. Address is the site as the browser opens it (add `/index.php` if the site needs it), the API key (a READ AND WRITE key), the Station profile ID (the number in the station locations list). Log a QSO: it appears in the site's log, the row reads Idle, no failure counts.
- [ ] **A real Cloudlog 404 -> /index.php cure, and the 401 words (2026-11-24).** On an instance served through index.php: with the plain address the External loggers window must read "Paused: The server answered 404 ... end the address with /index.php."; after the address ends in /index.php the 404 is gone. A station profile typed as a NAME ("Home-EL88") must show the "normally a number" note in the editor and, on delivery, the "does not belong to the owner of the API key" sentence (needs the server's JSON `reason`; unbenched). The log line reads "Delivery paused (CODE): words".
- [ ] **The station callsign.** Cloudlog answers 401 (the worker halts, "Paused") when the ADIF's STATION_CALLSIGN does not match the station profile's callsign. TR4W only writes that tag when the operator differs from the station call. Log as a different operator and see what the server does.
- [ ] **A duplicate.** Log the same call, band and mode in the same minute twice (dupe logging on). The second is refused by the server: the row shows "Failed: CLOUDLOG_IMPORT_REJECTED", the destination keeps sending the next QSO. Cloudlog reports it as a 201 with imported_count 0; Wavelog as a 400.
- [ ] **A read-only key** (Wavelog): 403, Paused, the QSO stays queued, and fixing the key plus a restart sends it.
- [ ] **A wrong station profile id**: 401, Paused.
- [ ] **A self-hosted https site with a private certificate**: refused (certificates are checked; there is no per-destination "do not verify" yet, issue 224 question 13). An `http://` address is refused too (the key travels in the body; question 12). Confirm the Connection column says so rather than "Idle".
- [ ] **Edit a QSO that was delivered**: the row shows "Failed: CLOUDLOG_EDIT_UNSUPPORTED" and nothing is changed or duplicated on the server. **Delete one**: "Failed: CLOUDLOG_DELETE_UNSUPPORTED", the server keeps it. Neither halts later QSOs.
- [ ] **The log** (DEBUG LOG LEVEL = DEBUG): the `[HTTP] request POST` line shows `"key" : "********"` and the key appears nowhere in tr4w.log.
- [ ] **Rate limit** (Wavelog): if the server answers 429 the row says Retrying, and the QSO is sent after the Retry-After seconds. Needs a server with the limit turned low.

---

## Added 2026-11-07 -- THE SPOT'S M BY WORKED COUNT: RED, ORANGE, NONE (issue 12)

NY4I's ruling replaced the orange `B` built earlier the same day. A cluster spot's multiplier indicator now follows how many times its multiplier is WORKED (credited, non-dupe QSOs), against the new setting BAND MAP WORKED MULT LIMIT (N, 1..9, default 1): 0 worked is the red `M`; 1 up to N-1 is the same `M` in BAND MAP WORKED MULT COLOR (orange: a backup wanted), with orange text in the Telnet window; N or more shows no `M`. A dupe stays yellow `D`. **At the default N = 1 there is no orange state; set N = 2 for the items below.** Both settings are in Preferences > Band Map > Window and tuning. The unit tests pin the counting (Sweepstakes across bands, CQ WW per band, a dupe and an X-QSO not counted, a delete rebuilding the count); they cannot see the screen. For Sweepstakes the section reaches TR4W from the call history or the spot comment, so turn CLUSTER SPOT COMMENT MULTIPLIER on if the spots carry sections.

- [ ] **ARRL Sweepstakes (CW), N = 2.** Take a spot in a section you have not worked (e.g. `CQ WY`): red `M`. Work a station in that section (W7WYS): the spot's `M` turns orange, on every band (a section counts once). Work a second station in that section (K7OWY): the `M` disappears. Delete the second QSO (Alt-Y on the last entry, or delete it in the log): the orange `M` comes back. Delete the first too: the red `M` comes back.
- [ ] **Default N = 1.** The same first working removes the `M` altogether, as before issue 12.
- [ ] **MULTS ONLY keeps the orange M.** With N = 2, one station worked in a section, and BAND MAP MULTS ONLY on: the spot for that section stays on the band map with its orange `M` (as it does in the cluster window); a spot with no `M` is hidden; a CQ spot stays.
- [ ] **A dupe does not count.** With N = 2 and one station worked in the section, log a dupe of that station: the spot stays orange.
- [ ] **A spot with no section** (no comment, no call history) shows no `M`.
- [ ] **A per-band contest** (CQ WW, N = 2): a country worked once on 20 m is an orange `M` on 20 m and still the red `M` on 40 m.
- [ ] **Reopen the log.** With N = 2 and a section worked once, close and reopen the contest: the spot is still orange (the count is rebuilt from the log).
- [ ] **The colour.** Change BAND MAP WORKED MULT COLOR: the orange `M` and the Telnet lines change colour. Is orange readable on your band map background?
- [ ] **Multi-op.** Two stations sharing spots: each shows the state from ITS OWN log, not the sender's.

---

## Added 2026-11-06 -- A DROP-DOWN ROW CARRIES ITS OWN TAG (issue 216, stage A)

Every tagged drop-down and list in Preferences, the radio editor and the keyer editor kept its stored values (a radio id, a COM port, a profile name, a keyer kind) in a second list beside the control. Each row now carries its value in the control's own per-row slot (`Items.Objects[]`). `uTestComboTags` checks this on the Windows widget set, with and without a window. What it cannot check is the other widget sets, or the real dialogs end to end.

- [ ] **Radio editor.** Open the editor and pick a radio type, a CAT port and a keyer port. Click Discover if a radio is attached. Save, then reopen. Each choice is the one you saved, not its neighbour in the list.
- [ ] **Keyer editor.** Change Kind, WinKeyer mode and sidetone. Save and reopen: the same three values come back. Open the editor twice in a row: no list has doubled.
- [ ] **Preferences.** Switch the station profile, then add a new profile and select it. The profile list follows your choice. The same goes for the rotator port and the CW output list.
- [ ] **macOS and Linux (gtk2).** The same three checks. Those widget sets keep a row's value in their own lists, and no test reaches them.

---

## Added 2026-11-06 -- THE EXTERNAL LOGGER EDITOR LAYS ITSELF OUT FROM MEASUREMENT (issue 232)

The editor's rows used fixed 96-dpi pixels (captions 190 wide, boxes at 200, 42 px rows, Refresh 90 wide). `TExternalLoggersForm.FitLayout` now runs on every show and provider change. The caption column is as wide as the widest caption. Refresh is as wide as its caption needs. Every row is as tall as its tallest control, and the eye is square at its box's height. The status and note lines are as tall as their wrapped text, and the dialog grows (or shrinks back to its designed width) about its centre.

`uTestExternalLoggerEditorLayout` opens every registered provider off screen at the default font, at 14 pt, and on a form adjusted to 144 ppi. It checks for overlap, for controls outside their parent, and for clipped captions and buttons. That is on the Windows widget set only.

TR4W's Windows manifest declares no DPI awareness. At 150% Windows therefore stretches the window as a bitmap, and the layout is the 100% one, enlarged.

**The dialog is shorter at 100% by design.** It used to keep empty room for four provider rows, and it is now as tall as the rows the provider has. Every provider has two rows, so the dialog measures 710x358 where it was 710x510. The widths and the left edges are unchanged.

- [ ] **Windows at 150%.** Open the editor for WRL, Club Log and DXKeeper. Check that nothing is cut off and Refresh and the eye are inside the dialog. Also say whether the text is blurry: that comes from the manifest, not this change, but it is worth knowing.
- [ ] **macOS.** Open the editor for each provider and check these things:
  - no caption is cut off;
  - the Logbook drop-down shows its name clear of its arrows;
  - Refresh, Save to Preferences and Cancel show their whole captions;
  - the eye sits beside the key box at the box's height;
  - the note under the check box shows all its lines.
- [ ] **Linux (gtk2).** The same checks as macOS, on DejaVu Sans.
- [ ] **Provider change while open.** Switch DXKeeper -> WRL -> Club Log -> DXKeeper. The rows re-fit each time and the dialog does not walk across the screen.

---

## Added 2026-11-06 -- EDIT QSO LAYS ITSELF OUT FROM MEASURED WIDTHS (NY4I, macOS screenshot)

On the Mac, Band and Mode showed only `10` and `C`, with the up/down arrows over the text. The Date control's drop-down button covered the Zone label, so it read `ne`. `Frequency, Hz`, `Number Sent` and `Number Rcvd` were clipped.

The window now lays its fields out in `TfrmEditQSO.FitLayout`, which runs on every open:

- Each label column is as wide as its widest caption.
- Each field column is as wide as its widest need. For a drop-down that is its longest item plus a stated chrome allowance (`DROPDOWN_CHROME_96` = 40 px at 96 dpi), held as a `MinWidth`. For the date picker it is the picker's own measured width.
- The check-box column is as wide as its widest check box or button.
- Rows are as tall as their tallest control.
- The window may grow, and it keeps its centre.

`uTestEditQSOLayout` shows the real form off screen and checks it, **on Windows only**, at the default font and at 14 pt. It checks for overlap, for clipping and for the drop-down widths, and that a second layout moves nothing. **It cannot see cocoa.** Win32 reports no preferred width for a drop-down, so the test proves the width is set and held, not that an NSPopUpButton draws its text clear of its arrows. The 40 px allowance is a guess until the Mac answers. With `DEBUG LOG LEVEL = DEBUG` each open logs `[EditQSO] layout: columns a/b/c/d/e, form WxH (was WxH)`.

On the Mac, open Edit QSO from the log, once at the default window text size and once at a larger one. Not verified: whether macOS's own text-size setting reaches an LCL window at all. If it does not, say so; that is itself a finding.

- [ ] **Band and Mode**: the whole value is readable (`160`, `CW`, `DATA-FM`, `D-STAR`) and the arrows sit to the right of the text, not over it. Open each list; every item reads in full.
- [ ] **Date**: the date and time read in full. The drop-down button sits inside the field column and clear of the Zone label.
- [ ] **Labels**: `Frequency, Hz`, `Number Sent`, `Number Rcvd`, `RST received`, `Member number` (was `Ten Ten Number`, issue 486), `Computer ID`, and the our-station `CQ zone` / `ITU zone` / `Section` all read in full.
- [ ] **Check boxes**: `Domestic Mult`, `Inhibit Mults` and the others read in full in the right-hand column. `Club member` (issue 486) sits on the `Member number` row, is NOT greyed, and Tab reaches it after `X-QSO`. On a PCC QSO, ticking or unticking it and saving changes the QSO's points; reopening shows the box as saved.
- [ ] **Save and Cancel** are visible and fully inside the window. So are the our-station group and, on a QSO with an external-logger row, the delivery line.
- [ ] **Position**: the first open is centred over the main window. Move it, close it, and reopen it in the same session: it is where you left it and has not jumped. Edit QSO saves no position across a restart, and it never did.
- [ ] **Windows at 150%**: the same look, nothing clipped or overlapping. Only a font change was simulated on Windows, never a real DPI change.

## Added 2026-11-06 -- PREFERENCES: "MORE SETTINGS" IS GONE; EVERY SETTING HAS A TASK PAGE (issue 235)

Every setting that was on **More settings** is now on a task page, and so is the band plan's Edit... button. More settings itself is removed. The Operating page's one CW-only box, AUTO CALL TERMINATE, moved with the CW settings. Stored keys and command names did not change, so an existing `settings\tr4w.json` loads unchanged. A placement table in `uPrefsForm` decides where each control goes. `uTestPrefsPlacement` builds the real window against an empty settings folder and checks three things: every one of those settings has exactly one control, no page carries the old tag, and the band plan button is on the Bands page. What no test sees is geometry, scaling, and whether a search lands on the control. Each time Preferences builds its pages, it logs an Error for a setting with no control or with two: `[Prefs] "<key>" has N editor(s) in Preferences; it must have exactly one`.

- [ ] **The tree.** There is no **More settings** entry; **Files and updates** is in its place.
  - Operating has **Entry and dupe checking** and **Messages**, and no **CW**.
  - Operating > Band Map has a child, **Window and tuning**.
  - CW Settings has **Paddle and PTT**, **While operating** (the page that was Operating > CW) and **Speed and characters**.
  - DX Cluster has **Spots and console**.
  - Appearance has **Log display**.
  - Contest has **Printed log**.
- [ ] **New pages, one look each** (headings, no overlap, every row reachable by scrolling):
  - **Entry and dupe checking**: Dupe checking / Search and pounce / Typing / What a QSO records / Entering a log by hand.
  - **Messages**: De Enable.
  - **Speed and characters**: the speed, cut-number, character and auto-send settings, including *Auto call terminate (send the exchange when the call has been sent)*.
  - **Window and tuning**: the band map size and split settings, plus the QZB offset.
  - **Spots and console**: Ask For Frequencies, QSX Enable, the spot-comment multiplier, packet broadcast, console lines.
  - **Log display**: Rate display / Log window / Information shown under the call window.
  - **Files and updates**: country file, CTY update check, unknown-country file name.
  - **Printed log**: Log Sub Title and Contacts Per Page, under a note that the log is not printed and they have no effect yet.
- [ ] **Blocks on designed pages.** Each sits below the page's last designed control, with nothing overlapping and nothing cut off at the bottom:
  - Station: your own callsign for New Contest.
  - SCP: the four suggested-call keys.
  - Network: computer name, status interval, stations mask, show typed callsign, allow auto update.
  - Audio: Alerts (dupe sound, wake-up time-out, beep) and Voice keyer (missing-callsigns file).
  - Two Radio Mode: Tune Alt-D Enable.
  - Band Map: Ie Switch.
  - Hardware: YCCC box (Stereo Pin High). ~~**Radio polling - one rate for every radio** (Frequency Poll Rate)~~ -- moved to each radio's definition (issue 235 step 3, 2026-11-06); Hardware no longer has a polling block. See the entry below.
  - Bands: band, mode, frequency memory, and the **band plan Edit... button**, which opens the same editor with its own save.
- [ ] ~~**Contest page**: after the contest's own rows come *Digital Mode Enable*, *Initial Exchange Filename*, and *Domestic Filename*, which is greyed with "(set by the contest)" and cannot be edited.~~ -- the Contest page was split into leaves on 2026-11-08; those three are on Contest > Modes, > Initial exchange and > Multiplier data. See the 2026-11-08 entry.
- [x] **Advanced**: Radius Of Earth is at the end. — Windows GUI checked 2026-11-12; see [follow-up results](GUI_BENCH_RESULTS.md#follow-up-2026-11-12). Exchange entry used Ctrl+Enter to avoid sending CW.
- [x] **The Operating page** has no *Stop sending when the call window changes* box; the boxes below it moved up with no gap, and Tab still moves down in order. Its introduction says CW is under CW Settings and fits in two lines.
  - Windows e1e4 GUI PASS 2026-11-12; focus cycle/screenshot reviewed. Current footer captions are Save and close / Cancel / Save; disabled Save is skipped. [Audit results](GUI_BENCH_RESULTS.md#preferences-focus-audit-e1e4-build).
- [ ] **Search and deep link.** Search for a few old command names: `DE ENABLE`, `FREQUENCY POLL RATE`, `POSSIBLE CALL MODE`, `TELNET CONSOLE LINES`, `BAND MAP SIZE`, `DIGITAL MODE ENABLE`, `MAIN CALLSIGN`. Each hit names its NEW section and lands on its control. (Since issue 235 step 3 `FREQUENCY POLL RATE` is NOT a Preferences setting -- it is in the radio editor -- so it should find nothing in Preferences; drop it from this list once confirmed.)
- [ ] **Save and Cancel.** Change one moved value on each of three pages and press Cancel: nothing changes on disk. Change them again and Save: `settings\tr4w.json` holds them under their OLD keys (`operating.ctrlj.*`, `cw.ctrlj.*`, ...).
  - Windows partial: DE ENABLE, SCP MINIMUM LETTERS and RADIUS OF EARTH Cancel unchanged, Save to typed JSON keys confirmed; first two reload correctly. Radius reload FAIL [#295](https://github.com/TR4W/TR4W-D12/issues/295). Original fixture values restored.
- [ ] **150% scaling.** The blocks still sit below their pages' last designed control. They are anchored to it, but their own rows are 96-dpi pixels, like every generated row.
- [x] **tr4w.log after opening Preferences** has no `editor(s) in Preferences` Error and no `placement ... refused` line. — Windows GUI checked 2026-11-12; see [follow-up results](GUI_BENCH_RESULTS.md#follow-up-2026-11-12). Exchange entry used Ctrl+Enter to avoid sending CW.

## Added 2026-11-06 -- FREQUENCY POLL RATE IS PER RADIO (issue 235 step 3)

The station-wide `FREQUENCY POLL RATE` (Preferences > Hardware, temporarily) is gone; each radio definition carries its own `frequencyPollRate` (10..1000 ms, default 10), edited on the radio editor's **Advanced** tab. For every native driver it is the polling loop's tick -- how often what the driver knows reaches the program -- and for a serial driver declaring `honorsFreqPollRate` (K4 over serial, Ten-Tec Orion, and the others that keep the base default) it is also the CAT poll interval; HamLib keeps its own 50 ms tick. The store, the copy/compare paths, the applied-radio comparison, the clamp, the old-value precedence and the one-time seed are unit-tested (`uTestRadioConfigStore`, `uTestSettingsModel`); what no test does is a real editor, a real radio and a real upgrade.

- [ ] **The editor control.** Open a radio in the radio editor, Advanced tab: a *Frequency Poll Rate* row under the transverter offset shows the radio's rate (10 on a new radio), its tooltip is the FREQUENCY POLL RATE help and says the rate is per radio, Tab reaches it last on that tab, and the row is not cut off. Tick *Drive through HamLib*: the row greys; untick: it comes back with its value. A HamLib-only type greys it too. Type 5 or 5000 and Save: an error names 10 and 1000 and nothing is saved; blank saves the default.
- [ ] **A changed rate reaches a LIVE radio after Save.** With a serial K4 (or K3) active at 10 ms, set its rate to 500, Save: `tr4w.log` shows the radio torn down and rebuilt, `[ApplyProfile] radio 1 frequency poll rate 500 ms`, and `[pFactoryRadio] Serial polling interval set to 500ms` after it reconnects; turning the VFO updates the display about twice a second rather than continuously. Set it back to 10 and Save: smooth again, without a restart.
- [ ] **An old station's value survives the move.** With a `settings\tr4w.json` from a build before this one whose `Operating.FrequencyPollRate` is NOT 10 (say 100), start this build once: `tr4w.log` has `[Radios] the station's FREQUENCY POLL RATE (100 ms) is now set on N radio definition(s)`, every radio in the file gains `"frequencyPollRate" : 100`, the `Operating` group no longer carries it after the next Preferences save, and a second start logs no seed line. With the old value at 10 nothing is written and every radio reads 10.
- [ ] **A contest `.cfg` naming FREQUENCY POLL RATE** loads with no "invalid statement" dialog and no radio's rate changes. Expect TWO log lines: "is read from the settings store, not from this file", and -- misleadingly, the same for every store-owned name such as the WK and UDP ones -- `LogCfg`'s "overrides the stored value for this contest", although nothing is overridden.

## Added 2026-11-06 -- A DRAGGED GRID COLUMN IS REMEMBERED -- PER USER, AND THE MAIN LOG PER CONTEST (issue 234)

Column widths an operator drags are kept in a new `columns` section of `settings\tr4w.json` (grid name -> column token -> width at 96 dpi), for the B4 list, View/Edit Log, Search, the Server log, the External logger grid and the Colours grid. **The main log is the exception (NY4I): its widths are kept per contest, in the contest database** -- `COLUMN WIDTH <token>` rows of its config table, the rows older builds wrote -- because the columns it shows depend on the contest. The store, the file section, the database round trip, the 96-dpi conversion, the clamp and a drag-then-restore on a fresh grid are unit-tested (`uTestColumnWidthStore`, `uTestExternalLoggerGrid`); what no test does is a real mouse, a real restart and a real translated header. A per-user drag is written when its window closes, at exit, and by the 5-second layout autosave; a main-log drag is written into the contest database when the log closes (exit, or File > Open Log), so a crash loses it, as it loses any contest setting changed in that session.

- [x] **Main log, per contest.** With a `.db` contest open, drag the Callsign column's divider wider, exit TR4W, restart into the same contest: the column comes back at the dragged width. `settings\tr4w.json` gains NO `"MainLog"` entry. Then open a different contest (File > Open Log): its main log has its own widths, not the first contest's. (A `"MainLog"` entry a build from earlier on 2026-11-06 wrote into `tr4w.json` is now ignored and carried through untouched.)
- [x] **The corpus-era rows are read now.** Open a contest whose database already holds `COLUMN WIDTH` rows (the ARRL FD 2026 and CQ WPX CW 2026 logs do): the main log opens at those widths, and `tr4w.log` no longer says `"COLUMN WIDTH CALLSIGN" is an action, not a setting -- ignored`. AGENT - I opened ARRL FD 2026 but no message so this passes.
- [x] **B4 list (previous dupes).** Bring the B4 list up (a dupe), drag a column, let it go away, exit, restart, bring it up again: the dragged width is back. It is kept apart from the main log's (`"PreviousDupes"`).
- [x] **View/Edit Log.** Open it, drag a column, close it, reopen: same width; restart TR4W and reopen: same width (`"ViewEditLog"`). AGENT - Not retained after restart.
- [x] **Search Log.** Same check (`"SearchLog"`).
- [ ] **Server log (Net > Synchronize with the server).** Open it, drag a column, close, reopen after a restart: same width (`"ServerLog"`).
- [x] **External logger grid.** In Preferences > External logger, drag the Logger, Provider and Enabled dividers, close Preferences (Save or Cancel -- a width is kept either way), restart, reopen: same widths, and the Connection column still fills to the right edge with no gap. Connection itself and the hidden columns are never saved (`"ExternalLoggers"` holds only `Logger`, `Provider`, `Enabled`).
- [x] **Colours grid.** Preferences > Colours: drag a column, close, restart, reopen: same width (`"Colors"`).
- [x] **Colours grid fills to its right edge.** Preferences > Appearance > Colors: Sample reaches the grid's right edge (against the vertical scrollbar) with no white band, at the designed size, after widening Preferences and after dragging Element/Text/Background; a narrowed window clips Sample at its measured width (no horizontal bar). `"Colors"` never gains a `Sample` entry. Measured on Win32 in `uTestExternalLoggerGrid` only.
- [ ] **A translated header wider than the saved width.** Drag a log column (say UTC) narrow, exit, switch the display language to one whose header for it is longer, restart: the column opens at least as wide as its header text, never cutting it off.
- [ ] **An old contest database with COLUMN WIDTH rows** (written by a much older build): the MAIN LOG opens with those widths (read as 96-dpi pixels -- those builds were not DPI-aware, so that is what they saw), a column you drag afterwards keeps the new width, and a row too narrow to read opens at its header's width. The other log grids no longer read those rows; they are the main log's.
- [ ] **150% scaling.** Drag at 100%, restart at 150%: the columns come back one and a half times as wide, not the same pixel count.
- [x] **Every log grid fills to its right edge, with no white band.** On the main log, B4 list, View/Edit Log, Search and Server log: the last column reaches the grid's right edge (in the main log that is Op), at startup, after dragging a divider narrower (the other columns widen at once), and after resizing the window. Measured on Win32 in `uTestColumnWidthStore` only (`LogGridFill`); not yet seen on screen or on gtk2.

## Added 2026-11-05 -- HTTP TRANSPORT SEAM, NOTHING SHOULD LOOK DIFFERENT (issue 224, S1a)

The FPC + OpenSSL client moved out of `uHTTPDownload` into `uHttpTransportGeneric` with no intended change. The unit suite (425,000+ checks, including a loopback contract suite) is green; what it cannot do is talk to a real server over TLS.

- [x] **A real Club Log (or WRL) send, and a real download.** With the real DLLs and `cacert.pem` beside the program, log a QSO to a throwaway Club Log account and see it confirmed; Alt-O (CTY) and Help > version check complete. `tr4w.log` shows one `[HTTP] transport: generic` line at the first request (it is an Info line: set `DEBUG LOG LEVEL` to INFO or lower to see it).
- [ ] **`test\integration\tls-verify-probe` still rejects the four bad certificates** (expired, wrong host, self-signed, untrusted root) and accepts a good host. It goes to badssl.com, so it is hand-run only.

## Added 2026-11-06 -- ITU-ZONE CONTESTS SEND THE ITU ZONE; BLACK SEA CUP SCORES IT (issue 225)

The default CW exchange messages FoundContest writes, and the default CQ exchange of IARU, both OZCHR and LZ DX, send the zone the export prints: the ITU zone (stated MY ITU ZONE, else CTY.DAT's for MY CALL), never a stated CQ MY ZONE. The Black Sea Cup's same-zone point is the QSO's ITU zone (as IARU's). Unit-tested (`uTestITUZoneContests`); nothing drives the message windows or keys a radio.

- [ ] **IARU, CQ zone stated.** From a K/W4 station state MY ZONE 5, leave MY ITU ZONE unset, open a new IARU HF log with no MY STATE. The CQ EXCHANGE and S&P EXCHANGE messages read `599 8`, not `599 5`; the CQ F3 memory and the exchange F4/F5 memories carry `8`. The Cabrillo sent column also says 8.
- [ ] **MY ITU ZONE stated.** Same, with MY ITU ZONE 7: the messages and the export both say 7.
- [ ] **CQ WW unchanged.** A CQ WW log at the same station still sends `599 5`.
- [ ] **Black Sea Cup.** With MY ZONE 5 stated, log W1AW `8`: 1 point; VE3 `4`: 3; F4HQ `27`: 5; LZ1AAA `28`: 10.

## Added 2026-11-05 -- IARU: THE SAME-ZONE POINT IS THE QSO'S OWN ITU ZONE (issue 222)

Scoring asks the QSO's recorded my_itu_zone, or for the QSO being typed now the session's ITU zone (stated MY ITU ZONE, else CTY.DAT's for MY CALL), and never the stated MY ZONE. Unit-tested (`uTestIARUScoring`) and checked headless (the iaru_hf fixture with `Zone: 5` rescores to 12). What no gate drives is typed live entry.

- [ ] **Typed, with a CQ zone stated.** In an IARU HF log from a K/W4 station, state MY ZONE 5 (leave MY ITU ZONE unset). Log W1AW with exchange `8`: the QSO scores 1 point (log window and Edit QSO). Log F4HQ `27`: 5 points. Log a VE3 `4`: 3 points. Log W1AW `ARRL`: 1 point.
- [ ] **Rescore agrees.** Run the rescore (or reopen the log): every point above is unchanged, and the total matches the claimed score in the Cabrillo.

## Added 2026-11-05 -- PREFERENCES > EXTERNAL LOGGER GRID EDITING (issue 220)

The External Logger grid is the editor now; the separate "Configure external loggers..." dialog is gone. The order/toggle/remove logic is unit-tested (`uTestExternalLoggerGrid`, the drag driven through the grid's own `MoveColRow`); what no test can do is a mouse and a popup.

- [x] **Add each provider.** Press Add..., choose DXKeeper, then World Radio League, then Club Log, fill the fields, "Save to Preferences". Each appears as a new row (inactive: Order "-", Send new QSOs "No"). The Club Log field captions work in the one-definition editor.
- [x] **Right-click edit / toggle.** Right-click a row (not the one already selected): the row under the pointer becomes selected and the menu offers Edit..., Send new QSOs (a tick when on), Move up, Move down, Remove.... Edit changes the name and the row follows. Send new QSOs ON gives it the next Order number; OFF moves the row below the active ones and its Order becomes "-". Double-click the Send new QSOs cell toggles; double-click elsewhere opens Edit. Switching ON a logger whose required field is blank is refused with the message.
- [x] **Drag to reorder.** Press on the ORDER cell (the grey left column) of an active row, drag it above/below another active row, release. Order numbers renumber, the moved row stays selected. Drop an inactive row among the active ones: it springs back to the inactive group and nothing else changes. Pressing on the Logger/Provider cells must NOT drag (that is expected; it only selects).
- [x] **Move up / Move down** in the popup do the same as the drag and are disabled at the edge of the group.
- [x] **Remove.** Remove... asks; Yes drops the row, No keeps it. The wording says pending deliveries stay in the contest log and are not redirected.
- [x] **Cancel discards.** Make several grid edits, press Cancel in Preferences: reopen and the grid is as it was. The page still says to Save and restart.
- [x] **Save, restart, order kept, delivery order honoured.** Make two loggers active, reverse them by dragging, Save, restart TR4W, reopen: same order. Log one QSO with a contest open and check the order the two destinations were handed it (tr4w.log; both loggers' first line for that QSO).
- [x] **First definition on a clean station.** On a settings file with no external-logger section, Add... on the legacy page creates the first definition and the page switches to the grid.
- [ ] **Layout.** The grid, Add... button and the hint line below do not overlap at 100% and 150% scaling. The Order column is visibly a fixed (header-coloured) column.

## Added 2026-11-06 -- NO WRL SETUP DIALOG, AND THE EYE SITS BESIDE ITS BOX (issue 231)

TR4W no longer creates WRL logbooks (NY4I: use the WRL website or app), so the "Set up World Radio League..." button and its dialog are gone. The eye was a fragment in the editor because the editor's rows were anchored to the right edge of a panel that is stretched after they are built; `uTestPasswordRevealLayout` now SHOWS the editor (and the generic input prompt) off screen and measures the eye, the Logbook drop-down and Refresh. What it cannot see is the drawing and the real DPI.

- [x] **WRL editor.** Edit a WRL logger: an API key row with a visible eye, a "Logbook" row with a drop-down showing a NAME and its arrow, a Refresh button to the right of it inside the dialog, and no "Setup" or "Set up World Radio League..." button anywhere. Refresh loads the names; Save to Preferences works.
- [x] **The eye, everywhere.** Type something in the WRL key box and in the Club Log token box: the eye is a complete eye (lids and pupil, not a bracket), sits right of the box at the box's height, and clicking it shows and hides the text. Same in Preferences (cluster password, network password, HamScore password), the radio editor's password and the generic password prompt.
- [ ] **150% scaling.** Open the External logger editor at 150%: the rows still fit inside the dialog (the row captions and heights are fixed pixel values and were not measured at 150%).
- [ ] **Preferences > External logger, legacy single-logger page.** On a settings file with no external-logger section, the type list no longer offers WRL (it is chosen through Add...); a station whose stored type is already WRL still shows it.

## Added 2026-11-06 -- THE EXTERNAL LOGGER EDITOR SHOWS WHAT EACH PROVIDER NEEDS (issue 227)

The one-definition editor builds its rows from the provider's own declaration (`uExternalLoggerRegistry`). The descriptors, the start-up check, the JSON and the editor's behaviour on a streamed form are unit-tested (`uTestExternalLoggerFields`); the real WRL drop-down, the look of the rows and the modal flow are not.

- [x] **WRL edit shows a key and a logbook NAME, no UUIDs.** Edit an existing WRL logger. There is an API key (masked, with the eye) and a "Logbook" drop-down showing a NAME. No "Email / account ID" box and no box holding an id appears anywhere. With a key present the drop-down fills by itself (the status line says Loading... then clears) without freezing the dialog.
- [x] **An old WRL definition opens and keeps working.** A WRL logger saved BEFORE this change (no name stored): the drop-down opens on "Saved choice (refresh to see its name)". Press Save to Preferences without touching it, restart, log a QSO: it still goes to the same logbook (`[WRL]` lines in tr4w.log, same account and logbook). After the list loads the name appears; saving again keeps the same logbook.
- [ ] **Offline.** Unplug the network and open a WRL logger: the saved logbook name is still in the drop-down, Refresh reports "The list could not be loaded: ... The saved choice is kept.", Save to Preferences still works.
- [ ] **Pick another logbook, replace the key.** Choose a different logbook, Save, reopen: the new name shows. Type a different API key: the drop-down empties; Save is refused for an ACTIVE logger until a logbook is chosen again (Refresh first).
- [ ] **Club Log.** The editor shows "Club Log callsign" (plain text) and "Club Log API token" (masked) and nothing else; Save/restart/log a QSO still reaches Club Log.
- [ ] **DXKeeper.** The editor shows Host / IP address and Port only. Change provider DXKeeper -> Club Log -> DXKeeper: the host and port you typed are still there.
- [ ] **Layout.** The rows, the Refresh button and the status lines do not overlap at 100% and 150% scaling.

## Added 2026-11-05 -- THE TNC PACKET OBJECT IS A CLASS (pointer audit 6.6, Issue 89)

`logpack.PacketObject` was an old-style `object` and is a `class` now, created and freed by the unit. The ring and line-buffer logic is unit-tested (`uTestLogPack`); a serial port is not.

**Bench: TNC packet over a serial port still connects, receives spots, sends commands.** Needs a TNC (or a null-modem loop with a spot generator). IMPORTANT, read before benching: in this tree the serial calls inside `PacketObject` (`SetUpPacketPortAndBuffer`, `SendPacketMessage`, the `CheckPacketBuffer` reader) are commented out and `CheckPacket` is empty, so this tree may never have driven a TNC; D7 fed telnet spots to `Packet.ProcessPacketSpot` directly. If the bench shows no TNC traffic at all, that is the existing state, not this change; compare against a build from the commit before it.

## Added 2026-11-05 -- A REMAINING MULTIPLIER IS A TYPE, NOT TWO PACKED HALVES (pointer audit P9, 5.1c)

Each cell of the remaining-multiplier windows (the generic one and the DX,
domestic, zone and prefix ones) was a (kind, index) pair packed into two 16-bit
halves of one integer in the flow grid's `Objects[]`, and unpacked with
`LoWord`/`HiWord` -- `WIN32_ARTIFACT_SWEEP.md`'s worked example. It is a
`TRemainingMult` the grid owns now. **Also changed in the same paint handler**: the
faded fill of a worked multiplier is `TCanvas.GradientFill` (as the band map's mult
flag already is) instead of `uGradient.GradientRect` on the canvas's HDC -- same two
colours, same left-to-right direction. `uTestFlowGridCells` pins the kind and index
of every cell; the text, the worked test and the colours are BENCH only.

- [ ] **A contest with DX and zone multipliers (CQ WW), a few multipliers worked.**
  Open Remaining Mults (DX) and (Zone). EXPECT: every country prefix and every
  zone number shows, as before. With `REMAINING MULT DISPLAY MODE = HILIGHT`, the
  worked ones are faded from their colour to white with white text, left to
  right, and the unworked ones plain black. With `ERASE`, worked ones are gone.
- [ ] **A domestic-multiplier contest (a state QSO party).** Open Remaining Mults
  (Domestic), with `SHOW DOMESTIC MULTIPLIER NAME` both off and on. EXPECT: the
  abbreviations, then the names. Work one; EXPECT it to fade or vanish on the
  next refresh. Change band; EXPECT the window to follow the band.
- [ ] **A prefix-multiplier contest (WPX).** Open Remaining Mults (Prefix), work a
  new prefix, change band. EXPECT the same prefixes, in the same colours, as a
  build before this change shows for the same log.
- [ ] **Clean sweep.** Where practical (a small domestic list), work them all.
  EXPECT the congratulations text at the top left, as before.

## Added 2026-11-05 -- AN SCP CELL CARRIES ITS DUPE FLAG AS A TYPED CELL (pointer audit P9, 5.1b)

Each cell of the Super Check Partial window knew whether its call is a dupe
through the flow grid's `Objects[]` as `Ord(isDupe)`. It is a `TMasterCell` the grid
owns now. `uTestFlowGridCells` pins the flag, the "show only what fits" refusal and
(under `-Checked`) that a refused cell is freed; what it cannot see is the paint.

- [ ] **SCP window open, a contest with some QSOs logged.** Type a partial call
  that matches both worked and unworked calls (e.g. `K1`). EXPECT: the worked ones
  in the dupe colour with white text, the rest plain, as before. Keep typing and
  deleting letters. EXPECT: the window refills on each keystroke with the right
  calls coloured.
- [ ] **A partial that matches more calls than fit (e.g. `W`), then shrink the
  window.** EXPECT: it shows as many as fit and no more, no error, and growing
  the window then typing again shows more.

## Added 2026-11-05 -- A DUPE SHEET CELL CARRIES ITS DISTRICT AS A TYPED CELL (pointer audit P9, 5.1a)

Each dupe-sheet cell knew its call district (the digit that picks its colour)
through the flow grid's `Objects[]` as `Ord(digit)`. It is a `TDupeSheetCell` the
grid owns now. `uTestFlowGridCells` pins the round trip and, under `-Checked`, that
a rebuild frees the cells it replaces; what it cannot see is the paint.

- [ ] **Dupe sheet 1 and 2, in a log with contacts in several call districts.**
  Open the dupe sheet (both radios if SO2R). EXPECT: each call's cell is filled
  with its district's colour, as before -- W1, K3, N6 and VE3 calls in their own
  colours. Change band, then mode. EXPECT: the sheet redraws with that band and
  mode's calls, colours still right. Log a new contact. EXPECT: it appears in its
  district's colour.
- [ ] **Leave the dupe sheet open through a session of band changes, then exit
  TR4W with it open.** EXPECT: no access violation and no crash record in
  `tr4w.log` at exit.

## Added 2026-11-05 -- A DX CLUSTER CONSOLE LINE CARRIES ITS KIND AS AN OBJECT (pointer audit P9, 5.3)

Each line of the DX cluster console knew its kind (sent, received, dupe, mult,
error, alert -- what colours it) through `Items.Objects[]` as `Ord(kind)`. It
points at one of seven `TConsoleLineKind` objects the form owns now.
`uTestTelnetConsoleKinds` pins the kinds through adds, the scrollback trim and
Clear on a streamed form; what it cannot see is the paint.

- [x] **DX cluster window, connected, a few minutes of traffic.** EXPECT the
  colours as before (`TelnetStringColor`): a command you send in blue,
  received lines and status lines black, a spot for a dupe light grey, a spot
  for a new multiplier red, errors red, an alert black on a yellow band.
- [ ] **Scrollback trim.** Set `TELNET CONSOLE LINES` to its minimum, 1000, and
  let it run past that (SH/DX 50 a few times, or a busy evening). EXPECT: the oldest lines leave from the top and every line
  that stays keeps its colour -- an alert keeps its yellow band after the lines above it
  are trimmed. Then Clear, and new lines take their own colours.
- [ ] **Close TR4W with the cluster window open and full.** EXPECT: no access
  violation and no crash record in `tr4w.log` at exit.

## Added 2026-11-05 -- THE SEARCH LOG FILTERS KNOW THEIR ROWS BY A TYPED ARRAY (pointer audit P9, 5.2)

Which band or mode a row of the Search Log's Band and Mode drop-downs means rode
in `Items.Objects[]` as `Ord(value) + 1`. It is a typed array the form builds in
the same pass as the rows now (`FBandRows`, `FModeRows`). `uTestLogSearchFilters`
pins the mapping on a streamed form; what it cannot see is the window in use.

- [ ] **Search Log, in a log with QSOs on at least three bands and two modes.**
  Clear the main call entry, then open Search. EXPECT (issue 230): the Band
  drop-down lists exactly the bands the LOG holds -- not the contest's bands --
  Mode exactly the log's modes (never `NON`), and Operator the log's operators;
  `tr4w.log` has `[LogSearch] the log holds N band(s), M mode(s) ...`. An empty
  box searches nothing, so the grid stays empty. Now type a partial call that
  was worked on several bands and pick each band in turn. EXPECT: the grid
  shows only that band's QSOs, and the Band column agrees with the drop-down.
  Do the same for Mode. Then type a partial call (e.g. `N6`) with 20 m chosen.
  EXPECT: 20 m stays chosen while the list of bands narrows to those the matches
  contain. Still on 20 m, change the call to one never worked on 20 m. EXPECT:
  Band falls back to All. Pick All on both. EXPECT: every QSO the call
  matches.
- [ ] **Log a QSO on a new band with Search open and its box empty.** EXPECT:
  the new band appears in the Band drop-down (the log is read again after a
  QSO, once, not on every keystroke).
- [ ] **The Callsign box's placeholder (issue 230).** Type `SEARCH` (or `CQ`, or
  a frequency such as `14025`) into the main call entry and open Search.
  EXPECT: the Callsign box is EMPTY and shows the grey hint `Call or part of
  one`; `tr4w.log` reads `seeded with "" (call entry "SEARCH", ...)`. The box
  is focused at once, so note whether the hint stays visible while the caret
  is in the empty box (the Win32 cue banner may hide on focus -- that is the
  LCL's behaviour, report it either way). Type a letter: the hint goes. Close
  it, put `N6` in the call entry, reopen. EXPECT: the box opens holding `N6`.

## Added 2026-11-05 -- AN ALT-P ROW CARRIES ITS KEY AS A TYPED FIELD (pointer audit P9, 5.4)

Each row of the Alt-P list knew its function key through `TListItem.Data`, as
`Pointer(key + 1)`. The list now makes its own rows as `TAltPItem` (the LCL's
`OnCreateItemClass`, wired in the `.lfm`) with a `Key` field. `uTestAltPRows` pins
the round trip on a streamed, never-shown form; what it cannot see is the window
the operator opens.

- [ ] **Alt-P, CQ messages, CW.** Select the Standard bank, double-click F3, change
  the text, save. Switch to the Control bank, double-click CONTROL-F3, change it,
  save. EXPECT: each edit lands on the key double-clicked (F3 and CONTROL-F3 are
  different memories). Close Alt-P and reopen it: it shows the Control bank
  again with CONTROL-F3 selected. Switch to the Standard bank: F1 is selected
  (the last key edited is not in that bank).
- [ ] **Alt-P, Exchange messages.** Double-click F1, then F2. EXPECT: neither
  opens the editor (they are derived from MY CALL and S&P EXCHANGE). Then switch
  to the Control bank and double-click CONTROL-F1. EXPECT: the editor opens --
  CONTROL-F1 is an ordinary memory.

## Added 2026-11-05 -- THE HAMLIB COMMAND QUEUE HOLDS VALUES (pointer audit P13, 2.8)

`THamLibDirect`'s urgent queue (frequency, mode, PTT, RIT/XIT, split, posted from
the main thread and run on the polling thread) was a `TList` of `New`'d records
and is a dynamic array of the record now. No test reaches it: every setter returns
at once without a live rig. HamLib as a family is unproven on the bench.

- [ ] **Any HamLib-driven radio (HAMLIB ANY, or FLRig), connected.** Click a band-map
  spot, change mode, key and unkey, toggle split, set RIT. EXPECT: each reaches the
  radio once, in the order made, and no access violation when TR4W exits or the
  radio is rebuilt (Reset Radio Ports) straight after a burst of changes.

## Added 2026-11-05 -- THE ICOM LAN TX HISTORY IS A LOCKED RING (pointer audit P13, 2.8)

The packets an Icom LAN link keeps for the radio's retransmit requests were a
`TList` of `New`'d records with no lock, written by the sending threads and read by
the socket listener; a threaded unit test crashed it. It is a fixed ring under its
own lock now (`TIcomTxHistory`, pinned by `uTestIcomTxHistory`). What no test
reaches is a real radio asking for a resend: the 2026-09-24 IC-7760 capture
records how rarely that happens.

- [ ] **An Icom LAN session (IC-7760 or IC-9700) on a lossy link, then a long
  soak.** Run the radio over Wi-Fi or a busy switch for an hour while tuning and
  keying. EXPECT: no access violation and no hang; with DEBUG logging,
  `Retransmitted seq N (single request)` / `(multi request)` lines whenever the
  radio asks, and the link stays up. A clean soak with no retransmit lines at all
  is also a pass for "nothing broke", but says nothing about the resend path.

## Added 2026-11-05 -- NETWORK RADIO DISCOVERY RETURNS A VALUE ARRAY (pointer audit P13, 2.7)

The K4, Flex and Icom discoveries returned a `TList` of `New`'d records that
`uCAT.DiscoverNetworkRadios` freed one cast at a time; each now returns a dynamic
array of its record and the caller frees nothing. Unit-pinned: the Flex datagram
parser (`uTestFlexDiscovery`, unchanged). Not driven by any test: the collecting
loops, which need a socket and a radio on the subnet.

- [ ] **The radio editor's Discover button, for a K4, a Flex and an Icom LAN radio**
  (each powered on, on the same subnet). EXPECT: each radio's IP address is offered
  once, as before; with two radios of a kind, both; with the radio off, nothing
  found and no access violation. `tr4w.log` (DEBUG) says
  `[RadioEdit] Discovery worker finished -- N address(es)` with the right N.

## Added 2026-11-05 -- THE WAE QTC COUNTS LIVE IN A PLAIN ARRAY (pointer audit P13 part 2, 2.5)

Unit-pinned: the per-station counting, lookup, decrement and the 500-station edge
(`uTestQTCCounts`). Not driven by any test: the two QTC windows and the reset of the
counts on a new log. The table used to be a heap pointer and is now a zeroed static
array, so nothing is expected to differ; the item below is the QTC windows' normal
run, which `QTC_BENCH_HANDOFF.md` scripts in full.

- [ ] **WAE QTC send and receive, and the per-station count** (WAE contest, with
  `QTC ENABLE` both on and off). Send a QTC book to a station and receive one. EXPECT:
  no access violation; the QTC count shown for the station rises by the book's size,
  answering No at the confirm steps it back, and a second station's count is its own.
  With `QTC ENABLE` on, start a new log or reset the dupe sheet: the counts return to
  zero. (With it off the dupe-sheet reset leaves the counts alone, as it always did --
  the reset is inside that setting's test -- so do not expect zero there.)

## Added 2026-11-05 -- THE LINE-FILE CALLBACK, THE EDIT-MESSAGE ROW AND THE PARK LIST ARE TYPED (pointer audit P16, 5.5, 5.6)

Unit-pinned: what `TF.EnumerateLinesInFile` hands its loaders (line breaks,
blank lines, the 255-byte cut, high bytes, in-place edits) and the HELLO.DAT
reader (`uTestEnumerateLines`); the park list handed over by the startup load
(`uTestContestPOTA`). `.dom` and `.cfg` loading are under the matrix and the
corpus. The compiler type-checks every change here, and nothing is expected to
differ on screen. These are the loaders and windows with no test:

- [ ] **DX cluster alert list and cluster commands** (`uTelnet`). With
  `DXCLUSTER_ALERT_LIST.TXT` and `CLUSTER_COMMANDS.TXT` beside the program,
  open the Telnet window. EXPECT: the command popup lists every
  non-`;` line of `CLUSTER_COMMANDS.TXT`, upper-cased as before, and a spot of a
  call on the alert list alerts as before.
- [ ] **Intercom** (`uIntercom`). With an `INTERCOM.TXT`, open the Intercom
  window. EXPECT: its lines are listed as written (case kept).
- [ ] **Stations** (`uStations`). With a `STATIONS.TXT`, open the Stations
  window. EXPECT: every non-`;` line is a column call, upper-cased.
- [ ] **Alt-P -> Edit Message** (5.5). Select a function-key memory in Alt-P
  and press Enter (or double-click). EXPECT: the editor opens on THAT row's
  key name and text, for a row near the top and one near the bottom of the
  list. OK saves it to that key.
- [ ] **POTA park list** (5.6). In a POTA log, start TR4W with a downloaded
  `pota_parks.csv`. EXPECT: park names resolve as before (the startup load's
  list is the one in use). Then Help -> download the park list: it loads and
  reports the count as before.

## Added 2026-11-05 -- A PRIOR CONTACT'S ZONE TRUMPS THE CALL'S (issue 213, NY4I bench)

The zone the "Mult needs for" strip, the call-window MULT flag and the spot
hint use for a call is now the zone it was most recently LOGGED with; the
call's CTY.DAT zone only when it has none. Every CQ/ITU zone-multiplier contest
(about 15: CQ WW CW/SSB/RTTY, IARU HF, JIDX x2, Croatian, LZ DX, CW Open ...).
A unit test reproduces NY4I's bench case and passes; nobody has looked at the
window.

- [ ] IARU HF: log W1AW on 160 m CW with zone 7 (CTY.DAT says 8). Retype W1AW
  on 80 m: the 160 cell of "Mult needs for W1AW" is EMPTY (zone 7 worked on
  160); it showed 160 needed before. The yellow MULT flag agrees.
- [ ] Same log: a call never worked (W2XYZ, zone 8): 160 shows needed.
- [ ] Log W1AW again on 40 m with zone 6, retype: the strip follows zone 6 (the
  most recently logged), so 160 shows needed.
- [ ] A cluster spot of W1AW on 160 is not coloured as a new multiplier.
- [ ] Reopen the log: the same answers (the loader feeds the same store).

## Added 2026-11-05 -- A ONE-CHARACTER MULTIPLIER SHOWS IN "MULT NEEDS FOR" (issue 209)

The header and needs strip refused any multiplier shorter than two characters
(D7, 2016, no reason given). The contest now says what is a multiplier
(`TContestBase.IsValidDomesticMultiplier`): anything non-empty, two characters
or more for a grid contest. Unit tests drive the header panel through the
remembered-exchange path for every one-letter key (SP DX, King of Spain, MWC's
file) and the routine itself for MWC; nobody has looked at the window.

**MWC (a second change, the same day, after NY4I's ruling that a multiplier
computed from the call is what the header and strip use, as CQ WW's zone
is):** MWC now answers `DomesticMultiplierFromCall` with the letter it scores.
The header names the CALL, as CQ WW's does; the strip shows whether the call's
letter is needed. Measured before: the strip was empty for every MWC call.

- [ ] MWC (OK1WC Memorial), MULT BY BAND on, 80 m: type `OK1W` -- the header
  reads `Mult needs for OK1W :` and the 80 m cell shows (W needed). Log it:
  the cell empties. Type `OK5W`: empty (W worked). Type `OK1Z`: shown (Z
  needed). Retype `OK1W`: empty.
- [ ] MWC: a spot or WSJT-X decode of a call with an unworked letter is
  coloured as a new multiplier, a worked letter is not (it never was before).
- [ ] SP DX, out of Poland: log an SP station sending a one-letter province
  (`B`): the header names `B`; retype the call later, still `B`.
- [ ] King of Spain (CW or SSB): an EA station sending a one-letter province
  (`M`): the header names `M`.
- [ ] A grid contest through WSJT-X (WW Digi): a decoded station with a grid
  shows its field as before (`FN`); one with no grid shows no header.
- [ ] IARU HF and WRTC (NY4I: the ITU zone comes from the call, as in CQ WW):
  log K1ABC sending zone 8 and no HQ on 40 m. Afterwards, and when the call is
  retyped, the header reads `Mult needs for K1ABC :` (it read `8`) and the
  40 m cell is empty (zone 8 worked); it showed every band needed. An HQ
  station (`ARRL`) or a state (`CT`) still heads with its HQ or state.
- [ ] Worth a look, NOT changed: in IARU HF the ARRL header's 40 m cell still
  showed needed after ARRL was logged on 40 m in the unit probe (WRTC showed it
  worked); it did before this change too.
- [ ] A FIELD THAT IS NOT A MULTIPLIER NO LONGER HEADS THE STRIP (option 1,
  NY4I): in a domestic-file contest, a station logged with no QTH heads with
  its CALL, not its zone, name or class. CQ WW RTTY / CQ 160: a DX station
  that sent only zone 6 -- `Mult needs for XE1ABC :` (was `6`). NAQP: a
  station logged with a name and no state -- the call (was `TOM`). Field Day
  with no section -- the call (was `2A`). 29 contests measured.
- [ ] YOTA unchanged: a station of age 9 still heads `Mult needs for 9 :`.
- [ ] Michigan QP out of state: a county typed `PRES` still heads `PRESQ`.
- [ ] Not changed: typing a lone `W` into the MWC exchange window shows
  nothing (`logsubs2`'s two-character gate before the typed lookup).

## Added 2026-11-04 -- SWEEPSTAKES: "MULT NEEDS FOR" NAMES THE SECTION, NOT THE CHECK (NY4I, bench)

The header read `Mult needs for 18 UT :` after W7ST (33M 18 UT) was logged. The
QSO and the Mults window were right; the header showed the remembered exchange
(check + section) whole. Unit tests drive the header panel; nobody has looked
at the window.

- [ ] ARRL SS (CW or SSB): log `W7ST` with `33M 18 UT`. Afterwards the header
  reads `Mult needs for UT :`, never `18 UT`.
- [ ] Type a call you have already worked (a station logged with check 32,
  section IN): the header reads `Mult needs for IN :`, not `32 IN`.
- [ ] ~~A section whose file spelling differs from what you typed (`WF`, filed
  as `WcF`): the header shows what you typed (`WF`), and its needs strip may
  show it as needed. Not changed by this fix -- issue 207.~~ Changed by issue
  207 (2026-11-05) -- see the next entry.

## Added 2026-11-05 -- "MULT NEEDS FOR" NAMES THE MULTIPLIER IN EVERY DOMESTIC-FILE CONTEST (issue 207)

The header was the remembered exchange whole (`TOM CA`, `2A CT`, `123 CT`) or
the alias as typed (`WF`, `VE7`, `KALA`), and the needs strip looked that text
up, never found, so every band read needed. It now shows the MULTIPLIER, upper
case (`CA`, `CT`, `WCF`, `BC`, `KZOO`). Measured on 58 contests through the
matrix; unit tests drive the header panel and the strip cells. Nobody has
looked at the window.

- [ ] NAQP (any mode): log a station with `TOM CA`. Afterwards the header reads
  `Mult needs for CA :`, never `TOM CA`; the strip cell for the band you
  worked goes empty.
- [ ] NAQP: type the same call again later: the header still reads `CA`.
  A name that is also a state (`DE CA`, Del in California): the header reads
  `CA`.
- [ ] A state QSO party, out of state (e.g. Michigan): log a county typed as an
  alias (`KALA`, filed as `Kzoo`): the header reads `KZOO`, and the cell for
  that band goes empty. Retype the call: still `KZOO`.
- [ ] Field Day: log `2A CT`: the header reads `CT`, not `2A CT`.
- [ ] ARRL SS: log a station with section `WF`: the header reads `WCF`, and the
  needs strip shows it WORKED afterwards (it showed it needed before).
- [ ] ARRL SS: type a call whose remembered exchange is a check alone (`18`):
  the header names the CALL, not the previous call's section.

## Added 2026-11-04 -- SWEEPSTAKES: A PRECEDENCE JOINED TO DIGITS IS ALWAYS THE SERIAL (NY4I)

NY4I: *"a check would NEVER be entered with the precedence next to it without
a space."* Unit tests drive `ParametersOkay`; nothing has looked at the window.

- [ ] ARRL SS (CW or SSB), call `W1AW`: type `U12 W1AW 80 CT`. It logs serial
  12, precedence U, check 80, section CT (it used to read check 12).
- [ ] **`A99CT` is always precedence A, serial 99, section CT** (NY4I: "a
  number next to a prec. was the serial"). With **CALLSIGN UPDATE ENABLE =
  TRUE** (the default) type `A99CT 32`: it does not log, and the notice reads
  `Ambiguous entry - A99CT may be a callsign or an exchange. For the
  exchange, enter 99A CT; for the call, type it in the call window`. Then
  type `99A CT 32`: it logs serial 99, check 32. `A99CT 32 W1AW` (the call
  typed last) logs serial 99, check 32 with no question.
- [ ] With **CALLSIGN UPDATE ENABLE = FALSE**: `A99CT 32` logs serial 99,
  check 32; `A99CT 123` does not log and the notice reads
  `Check must be two digits (123)`.
- [ ] Type `A 99CT 32`. It does not log; the notice reads
  `Ambiguous exchange - enter 99A or 32A to resolve`. With the number BEFORE
  the check and section it logs in the base order: `32 A 99CT` is serial 32,
  check 99, and `42 M W1AW 31CT` is serial 42, check 31 (as before `fce7be16`).
- [ ] **A missing section or check says so** (NY4I's bench: these were refused
  with no message). Type `A99 32`: it does not log, and the notice reads
  `Missing section`. With CALLSIGN UPDATE ENABLE = FALSE type `A99CT`, and
  with either setting `123 A CT`: neither logs, and the notice reads
  `Missing check (two digits)`. `A99CT 5` still reads
  `Check must be two digits (5)`. A missing serial (`M 31 CT`) is still
  refused with no message (not changed).

## Added 2026-11-04 -- OLD TR4W/TR4W ISSUES CLOSED AS FIXED, NEEDING A REAL RUN (NY4I)

Nine issues from the Delphi 7 repository were closed as fixed in this tree on
the strength of the code. Each is only proven by a run on the real thing. If
one fails, open a TR4W-D12 issue; the old number is given for the history.

- [ ] **Old #144, FTDX5000:** click a band-map spot that carries no split
  frequency. The radio must come out of split (and not go into split by itself).
- [ ] **Old #315, IC-9100:** switch the radio to a data mode (USB-D). TR4W shows
  the data mode, and a mode change from TR4W sets it.
- [ ] **Old #623, Ten-Tec Omni VI (model 564):** connect and read frequency and
  mode; change band from TR4W.
- [ ] **Old #703, Elecraft K4 over the network:** with the K4 in split, click a
  band-map spot that has no split. The K4 leaves split.
- [ ] **Old #680, radio setup:** with CW keying on a COM port also used by the
  radio, press Apply in Preferences twice. No "port already open" error, and
  the radio and keyer come back.
- [ ] **Old #602, scoreboard:** post a score with an overlay category chosen
  (for example Classic). The scoreboard accepts it and shows the overlay.
- [ ] **Old #730, ContestOnlineScore:** post a score in a contest with several
  modes. The band rows show every QSO of the band, not half.
- [ ] **Old #788, band map:** delete a spot, then press the next-band-map key.
  The deleted spot is not offered.
- [ ] **Old #434, WW Digi:** log grids in several fields (for example DM, FN,
  JO). Each new two-letter field counts as a multiplier; check against the WW
  Digi rules that the field, not the 4-character locator, is the multiplier.

## Added 2026-11-04 -- THE KEYING THREADS HAND THE END OF A MESSAGE TO THE MAIN THREAD (issue #132)

The CW thread, the WinKeyer reader and the DVK playback thread no longer arm the
auto-CQ timer, swap radios, return to CQ or draw the speed panel themselves; each
asks the main thread, in its old order. The unit tests run the shipped CW thread
and DVK body to their end; nothing here has keyed a rig. **Expect one visible
change:** on Windows a timer armed from those threads could never fire, so the
auto-CQ repeat after a CPU-keyed or WinKeyer-keyed CQ may now work where the
previous 5.x build stopped after one CQ. If it repeated before, say so -- that
would mean something else was re-arming it.

- [ ] **CPU keyer (DTR/RTS), AUTO-CQ.** Start auto-CQ on F1. EXPECT the CQ to
  repeat after AUTO-CQ DELAY TIME, every time, with PTT dropping between CQs as
  before, and the element timing unchanged by ear.
- [ ] **CPU keyer, AUTO CALL TERMINATE.** AUTO CALL TERMINATE on, auto-send on,
  CQ mode: type a call so auto-send keys it. EXPECT the exchange to follow the
  call WITHOUT PTT dropping in between, the cursor to land in the exchange
  window as before, and no gap you can hear beyond the usual one. Then press
  Esc the instant the call finishes: EXPECT sending to stop. (The exchange is
  now appended by the main thread a moment later, so an Esc caught in that
  moment is handled before the exchange exists -- say if the exchange still
  goes out.)
- [ ] **WinKeyer, AUTO-CQ and AUTO CALL TERMINATE.** The same two checks with a
  WinKeyer. EXPECT the same.
- [ ] **SO2R TR3 (either keyer).** A QSO that ends with the radios swapped back
  (`BackToInactiveRadioAfterQSO`): EXPECT the swap back and, with ALT-D CQ
  enabled, the CQ on the other radio, exactly as before.
- [ ] **DVK.** Phone, DVK enabled, AUTO-CQ on, a .WAV in F1. EXPECT the message
  to play, PTT to drop when it ends, the speed panel to read `DVK OFF` after
  playback, and the CQ to repeat after the delay.
- [ ] **Nothing in the log.** After the session, search `tr4w.log` for
  `NOT the main thread`. `app timer start` / `app timer stop` lines are NEW
  reports (uAppTimers checks now) and each names a caller still to move --
  report them.

## Added 2026-11-03 -- WINDOW TITLES CARRY NO "&"

Menu-row text is reused as a window title (`uCaptionText.DisplayedText` strips the markers). Only a screen can judge it.

- [ ] Open Windows > Beacons, Send spot, QTC, Radio 1 and Radio 2 (and a panadapter from the radio panel) in English and in `--lang sr` (Serbian carries `&` markers in its captions). No title shows a literal `&`, and `&&` shows as a single `&`.

## Added 2026-11-03 -- THE PANADAPTER FOLLOWS THE K4'S WATERFALL HEIGHT, COLOUR RANGE AND COLOUR MODE

The K4 radio object now reports to the panadapter what its LCD says about the
waterfall: `#WFH` (height), `#WBS` (colour range, WTR CLRS) and `#WFC` (colour
mode). The window follows them live
(`docs/PANADAPTER_LCL_DESIGN.md` section 10.5). It follows the **LCD values
only**. The external monitor's `#HWFH`, `#HWBS` and `#HWFC` must not move it.
The parse, the translation and the "unknown means today's look" rule are
pinned by `uTestK4DisplayReport` and `uTestSpectrumRadioState`. What no test
can see is whether the radio PUSHES these on a front-panel change, and what the
screen looks like. Use a network K4 with the panadapter open (pan A, then
pan B), and keep `tr4w.log` at TRACE.

- [ ] **Waterfall height.** Change it on the front panel (e.g. 50, 30, 70, then
  0 and 100). EXPECT the window's split to follow within a tick. At 0 the
  window shows the trace only. At 100 it shows the waterfall only, with the
  VFO markers and the cursor still drawn over it. The log should show
  `[K4] display report recorded: #WFH...`. If no line appears, the K4 does
  not push `#WFH`, and the window only learns it at the next connect.
- [ ] **The history survives a height change.** EXPECT the newest rows to stay
  when the split moves (they used to be cleared). The oldest rows are lost
  when it shrinks.
- [ ] **Colour range (WTR CLRS).** The floor is REF - TR4W's slider value x
  WBS / 40, and the slider now follows the rig's SCALE when it changes, so
  do not drag TR4W's slider during this check (if you have, turn SCALE at
  the rig once to bring it back). Then step WTR CLRS from 5 to 30. EXPECT the whole
  waterfall, history included, to get brighter as the number rises. With
  the slider at 80 dB, 5 should look exactly as TR4W always has. **Compare
  against the rig's own screen at 5, 14 and 30.** The mapping is QK4's
  photographic fit and is unverified away from 14. Say whether it looks
  right.
- [ ] **Colour mode.** Step it through gray, color, teal, blue and sepia. EXPECT
  the combo and the waterfall to follow: Grayscale, Heat Map, Blue-Green,
  **Blue**, Sepia. Fire-Ice is never selected by the rig (it is the
  operator's only).
- [ ] **The Blue palette against the K4's own blue tone** (added later
  2026-11-03). Blue is a NEW palette and **TR4W's own design**: QK4 draws
  one colour table whatever `#WFC` says, so there was nothing to copy. It is
  Sepia's tone curve moved to blue: black, then dark blue, rising to a pale
  blue-white. Put the rig on WTR BLUE and compare the two screens side by
  side, noise and strong signals both. Say what differs (the dark run, the
  hue, the top end).
- [ ] **The operator's choice still works.** Pick a palette in the combo. EXPECT
  it to stay until the colour mode is changed at the rig. A reconnect alone
  should not undo it.
- [ ] **REF is followed, AutoRef ON.** (Added later 2026-11-03.) With AutoRef
  on, the trace's bottom edge is now the rig's `#REF` exactly, with no 10 dB
  margin, as QK4 and the rig draw it. EXPECT the noise to sit on the bottom
  edge as on the LCD, and to stay put while AutoRef steps (a few `#REF`
  lines a second in the log at TRACE). EXPECT the waterfall NOT to flash or
  re-colour its history on a REF step: a new REF reaches new rows only.
  **Say whether losing the 10 dB margin under the floor looks worse** -- the
  margin used to keep the noise texture visible below the floor.
- [ ] **REF is followed, AutoRef OFF.** Turn AutoRef off and turn the REF knob
  (pan A, then pan B). EXPECT the trace to move up and down with REF, and
  the dB labels to follow. Pan B: TR4W does not ASK `#REF$;` at connect, so
  with AutoRef off pan B keeps the noise-floor scaling until the sub's REF
  is changed at the rig. Say whether pan B needs it asked.
- [ ] ~~**SCALE is NOT followed yet.**~~ **SCALE IS FOLLOWED, NEVER WRITTEN**
  (NY4I's option (b), later 2026-11-03; design doc 10.6). Change SCALE on
  the K4's front panel (e.g. 80, 50, 25, 120). EXPECT TR4W's scale slider
  and its caption to jump to the rig's value within a tick, and the trace
  height and the waterfall colours (history included) to follow, on pan A
  and pan B. The log should show `[K4] display report recorded: #SCL...`;
  if no line appears, the K4 does not push `#SCL` and TR4W learns it only
  at the next connect -- record which.
- [ ] **TR4W's slider sends nothing.** Drag TR4W's scale slider. EXPECT the
  picture to change, **nothing to be sent to the K4** (no `#SCL` in the
  log's outbound lines at TRACE) and **the K4's own SCALE not to change**.
  EXPECT TR4W to keep the dragged value until SCALE is changed at the rig
  again -- and a reconnect alone not to undo it. Also EXPECT no waterfall
  flash while the rig sits on one SCALE.
- [ ] **The Y mini-pan's slider is TR4W's alone.** With the Y source shown,
  change SCALE at the rig. EXPECT no change in TR4W.
- [ ] **A reconnect keeps the picture.** Set a split, WTR CLRS and colour mode
  that are NOT the defaults (e.g. 30 %, 20, sepia). Then **power-cycle the
  K4**, and separately **pull the network cable** and put it back. EXPECT
  the window to keep that split, colour range and palette throughout, never
  snapping to 0.5 / 10 dB / Heat Map, and to take any value changed while
  the link was down as soon as the radio answers. A PROFILE switch or Reset
  Radio Ports builds a new radio object and DOES start from the defaults
  until the radio answers: say whether that brief reset is acceptable.
- [ ] **The external monitor does not move it.** Change the EXTERNAL monitor's
  waterfall height, colour range and colour mode. EXPECT no change in the
  window.
- [ ] **Does the K4 answer `#WFC;` at connect?** The connect line is now
  `#REF;#SCL;#AR;#WFH;#WBS;#WFC;#AVG;`. EXPECT `#WFC<n>` in the log within a
  second of connecting.

## Added 2026-11-03 -- THE K4 MAIN PAN IS DRAWN AT #SPN, NOT AT THE FRAME WIDTH

The K4 radio object now cuts pan A down to the radio's own `#SPN`, centred,
before the panadapter sees it. The frames' ~40 pad bins per edge used to show
as a flat line at the bottom of the plot at both ends
(`docs/PANADAPTER_LCL_DESIGN.md` section 10.4). The arithmetic and both
captures are pinned by `uTestK4SpectrumCrop`. What no test can see is the
screen. Use a network K4 with the panadapter open, and set each span at the
rig or with the +/- buttons.

- [ ] **No flat line at either edge** at #SPN 5, 20, 40, 80, 150, 190 and 250
  kHz, **and at the 368 kHz maximum**. The trace should run edge to edge as
  ordinary noise.
- [ ] **At 368 kHz the axis spans about 365 kHz** (the edge guard) while the
  `Span` label still says 368. Is that acceptable, or should the label say
  what is drawn? Labelling the drawn span makes +/- look dead near the top
  (366, 367 and 368 all draw 365.25).
- [ ] **The axis, the label and a click agree.** At 20 kHz and at 150 kHz,
  click a carrier near each edge and one in the middle. The radio should
  tune onto it, and the axis frequency under the cursor should match the
  VFO. Elsewhere the label and the axis width should agree to within 375 Hz
  (e.g. 5 kHz draws 5.25).
- [ ] **The waterfall across a span change.** Step the span several times.
  Old rows are NOT cleared when the span changes, so for a while rows
  drawn at the old span sit under the new axis. Is that visible enough to
  fix? (Proposed: clear the history when the drawn span changes.) Also
  watch the 1-3 frames at the old width that the K4 sends just after a
  change upward: they pass through whole, pad included, for one or two
  rows.

## Added 2026-11-02 -- PREFERENCES CONTROLS SHOW THEIR COMMAND HELP ON HOVER

Every control bound through `TSettingBindings.Bind`, and every hand-wired one
listed in `AddHandWiredToSearchIndex`, now has a tooltip: the
setting's help text from `help\help_<code>.po` for the UI language, over
`help\help_en.po` (`src/uCommandHelp.pas`). Wrapped at 70 columns, capped at
600 characters with ` ...`. The catalogues are only in an INSTALLED tree (or a
tarball/.app) -- a developer run from `tr4w/target` has no `help\` folder and
shows no tooltips; the log line `[Prefs] Setting tooltips: ...` names the
files it loaded (`""` = none). To try it from a dev tree, copy
`i18n/help_*.po` into `tr4w/target/help/` by hand and do not commit them.

- [ ] Hover CW Tone and Say Hi Enable (bound) and Band Map Decay Time
  (hand-wired) on an installed build: each shows its description, wrapped,
  and the hint goes away normally.
- [ ] A long one (Always Call Blind CQ, bound) is cut with ` ...` and stays on
  screen.
- [ ] A bound control with no help (No Border, Show Gridlines on Appearance)
  shows no tooltip, not an empty box.
- [ ] `--lang es`: the same controls show the Spanish text; `--lang ja` falls
  back to English.
- [ ] macOS and Linux: the `.app` / tarball finds `help/` (Contents/Resources,
  beside the binary) -- read the log line.

## Added 2026-11-02 -- TAB MOVES IN READING ORDER ON EVERY PREFERENCES PAGE (NY4I)

Tab on almost every Preferences page followed the order the controls were
CREATED, not where they sit (Network went Server, This station, a checkbox,
Port). Only `TabOrder` values in `uPrefsForm.lfm` changed: down the page in
rows, left to right in a row. The Station page goes down the Station column,
then the Contest column. At the window level the order is search box, tree,
page, then OK / Cancel / Apply. `Lint-TabOrder` now fails a form whose order
disagrees (`tools/lfm_taborder.py`; columns and the ratchet for forms not yet
reviewed are in `tr4w/build/lint-taborder.txt`).

- [ ] **Windows.** Open each leaf page, click its first field and Tab to the
  end. Expect: the caret moves down the page in reading order, and stops
  only on what can be edited. Pages: Station, Radios, Rotators, DX
  Cluster, Operating, Band Map, Bands, CW, Online Scoring, Two Radio
  Mode, SCP, UDP Broadcast, Network, Appearance, Logging, Backup, Audio,
  CW Settings, Paddle and PTT, TCI Server, WSJT-X, External Logger,
  MMTTY.
  - Mechanical Windows PASS across 47 pages: complete Tab/Shift+Tab cycles, exact reverse order and no hidden/disabled stop. Full semantic order review remains open; Station, Appearance and Operating sequences reviewed separately.
- [ ] **Station** reads down the left column (Call ... Postal code), then the
  right one (Check ... Park). NY4I to judge whether that is right, or
  whether it should go row by row.
  - Observed Windows sequence matches left column then right column; screenshot/focus rectangles preserved. NY4I preference judgment remains open as requested by this item.
- [x] From the search box: Tab goes to the tree, then into the page, then
  OK, Cancel, Apply. Shift-Tab reverses it.
  - Windows e1e4 GUI PASS 2026-11-12; focus cycle/screenshot reviewed. Current footer captions are Save and close / Cancel / Save; disabled Save is skipped. [Audit results](GUI_BENCH_RESULTS.md#preferences-focus-audit-e1e4-build).
- [x] **Appearance**: the generated "Layout" block below the designed
  controls comes after Show gridlines.
  - Windows e1e4 GUI PASS 2026-11-12; focus cycle/screenshot reviewed. Current footer captions are Save and close / Cancel / Save; disabled Save is skipped. [Audit results](GUI_BENCH_RESULTS.md#preferences-focus-audit-e1e4-build).
- [ ] **Linux (gtk2)**: the same walk on two pages. gtk2 takes the order
  from the same `TabOrder`, but it has not been seen there.
- [ ] **The other forms** (same fix, `.lfm` only): Tab through the UDP
  destination editor (Address, Port, streams, Test, OK, Cancel), Server
  log (Close last), the Radio editor (all four tabs, OK before Cancel),
  the radio panel, and **Edit QSO** (field columns row by row, My Station,
  then the multiplier and flag checkboxes, then Save and Cancel -- NY4I
  accepted this order 2026-11-02).

---

## Added 2026-11-01 -- COMING BACK TO TR4W PUTS THE MAIN WINDOW ON TOP (NY4I, bench)

Clicking any TR4W window from another program used to bring the tool windows
forward as one group and leave the main window behind the tool window that
partly covered it. Cause: the main window is unowned (`stAlways`), and every
tool window is owned by the LCL's hidden application window, so Windows raises
the tool windows together and the main window keeps its old place. Now
`Application.OnActivate` (once per switch INTO TR4W, never between TR4W's own
windows) queues a raise: every showing tool window, bottom first in the LCL's
activation order, then the main window last (`uMainForm.TActivationRaiser`).
Every platform, not only Windows.

- [ ] **Windows.** Open three tool windows, one partly covering the main
  window. Click another program, then click the CORNER of that tool
  window. Expect: every TR4W window in front of the other program, the
  main window above all the tool windows, the caret in the call field.
- [ ] Same, but come back by clicking the MAIN window, and by Alt-Tab. Expect
  the same: no tool window is left behind the other program.
- [ ] **Click to type in a tool window from another program** (Telnet's command
  field, say). The main window comes up over it and takes the caret; a
  second click on the tool window brings it forward again. NY4I to judge
  whether that cost is acceptable.
- [ ] **A modal up** (Preferences, Edit QSO): switch away and back. The modal
  is in front and nothing else moves.
- [ ] **No flicker worth mentioning**: each tool window is raised in turn,
  so their title bars may flash active for an instant.
- [ ] **Linux (gtk2)** and **macOS**: the same first check. gtk2 gives each
  form its own taskbar entry and the window manager may raise them
  differently; this is a behaviour change there and has not been seen.

---

## MULTI-OP PHASE 1: ONE BENCH SESSION, IN THIS ORDER (2026-10-27)

The four multi-op sections below (C6, C5, the link, protocol 2) are one
piece of work and run best as one session. This block is only the ORDER;
the expectations live in the items, so nothing here can drift from them.
Tick items in their own sections.

**Build both stations from `main` at or after the catch-up commit
(`02fa68d9`).** A released 5.0.35 station cannot connect: it sends no
HELLO and both servers drop it. Windows: `build-out\app-x86_64-win64\tr4w_fpc.exe`.
Mint: the Linux artifact of a `release.yml` dispatch run on that commit.
Servers: `tr4wserver` built from the same commit (`Build-Server.ps1`; it can
also run on Mint, which has a display), and TR4WServerPy at `master`
(`python tr4wserver.py --display`). **One server at a time**; delete its
`SERVERLOG.TRW` between runs. Same password on both ends (the default
`TR4WSERVER`: a non-default one is lost on restart on Linux, issue #143).
Both stations: `DEBUG LOG LEVEL = DEBUG`, distinct COMPUTER IDs (A = Windows,
B = Mint), NETWORK AUTO CONNECT off, a throwaway log of the contest.

1. **The link** (section "THE MULTI-OP LINK BELONGS TO THE PROGRAM"): nothing
   connects by itself; Connect with the window closed; QSOs cross; open the
   window mid-session; close it; Disconnect; Reconnect; auto-reconnect.
2. **Protocol 2** (section "NETWORK PROTOCOL 2"): a by-id contest connects
   and a QSO crosses; a contest change; a peer on another contest; an old
   server (TR4WServerPy at tag `d7-protocol`); a duplicate id.
3. **Offline resend** (section C5): drop, log 5 and edit 1, reconnect; the
   reboot variant; nothing owed afterwards.
4. **Late catch-up** (section C6): the reboot scenario; the question with
   the setting off; Net > Add missing QSOs from the server; the backup file.
5. **Repeat 1-4 against TR4WServerPy**, then with `tr4wserver` on Mint.
6. **The long outage and the cable pull** (C5 and C6), last, because they
   leave the logs large.

Capture for any failure: `tr4w.log` from both stations (the `[Net]` lines),
the server's log (`tr4wserver.log` or the Python `--log-file`), and the time.

**Added 2026-10-27 after the first live link: DX SPOTS, TIME SYNC, INTERCOM AND
SPOT-VIA-NETWORK (a defect found on the bench, fixed in the tree, UNPROVEN
LIVE).** From 2026-08-25 until this fix the client sent all four with an id of
ZERO, so a server (Python: "unknown or zero-size message ID 0"; `tr4wserver`
since `429de246`) dropped the link on every one, and the reconnect, resend and
catch-up ran once per spot. The unit tests (`uTestNetClientPackets`) now read
the first Word and length of what the client's own senders write, but only a
real link says the server keeps the connection. Run this with BOTH servers, after
item 1:

- [x] **A spot crosses and the link stays up -- CONFIRMED 2026-10-29, NY4I**
  (Mint on the cluster, AF4O 14234: six `RX NETWORKDXSPOT (0x0406) 106B`
  lines in the server's output, the AF4O one 6 ms after the cluster line; no
  drop, no unknown id, `clients=2/26` throughout; and AF4O shows on the
  Windows band map). With a cluster connected at A
  (or a spot added at A), watch B's band map. EXPECT the spot on B, no
  `unknown or zero-size message ID` line in the server log, no
  `Disconnecting client` after the spot, and `tr4w.log` at A with no
  reconnect following it. 20 spots in a minute must not flap the link.
- [ ] **Intercom and spot form.** Net > Send message from A (EXPECT it
  at B), and the Send Spot form with no cluster connected at A (EXPECT B's
  cluster command gets the text). (The time-sync menu row that used to be here
  was REMOVED 2026-11-03; see the next item.)
- [ ] **AN OLDER STATION'S TIME SYNC IS SKIPPED (2026-11-03, needs an OLDER
  5.x build with the menu row as station A).** "Synchronize time on all
  computers" was removed -- a station may not set another's clock (NY4I). Every
  5.x build released before that still has the row, speaks protocol 2 and is
  admitted, so it can still send message id 1070. With the NEW build as B and
  the new tr4wserver (and, separately, TR4WServerPy, which relays 1070 blindly
  and is not changed here): on A choose Net > Synchronize time on all computers.
  EXPECT on B: still responsive, the link stays up, B's clock UNCHANGED, and at
  most ONE `[Net] time-sync packet from an older station ignored` Debug line
  per link in `tr4w.log` (no Warn or Error, no `Unrecognised message id`).
  EXPECT on the new server: one `[Net] time-sync packet from an older station
  skipped, not relayed` Debug line per packet, no `not one the server handles`
  warning, and A and B both still connected. The unit test
  (`uTestNetClientPackets`) and `tools/netprobe --case time` cover the parsing;
  only a real older build covers the rest.
- [ ] **Nothing refused.** `tr4w.log` at either station has no
  `REFUSED to send a malformed packet` line. If one appears it names the id
  and size of a record that would have broken the link; capture it.

---

## Added 2026-10-29 -- EVERY CATEGORY-* MAY BE BLANK (NY4I)

NY4I: none of the CATEGORY-* fields is required. Every category drop-down, in
the New Contest dialog (six rows) and the Edit Cabrillo Summary window (nine
rows), now ends in a BLANK item. Choosing it exports the bare tag, e.g.
`CATEGORY-OVERLAY:` with nothing after it. The blank item has an EMPTY caption;
no gate can judge whether that is visible enough on each widget set.

- [ ] Windows, Linux (gtk2) and macOS: open each drop-down. Is the blank item at
  the END of the list visible and selectable (not a zero-height row)? If it
  is not usable, the fallback is a visible `(none)` caption mapped back to
  `''` -- say so, that is a small change plus a translatable string.
- [ ] Edit Cabrillo Summary: choose blank for OVERLAY, TIME and STATION, close,
  reopen. Each still shows blank (it used to keep the previous value).
- [ ] Same window: choose blank for POWER with QSOs logged. The log rescores
  (blank power scores as HIGH in every power-multiplier contest), and the
  notice names an empty power -- does it read acceptably?
- [ ] New Contest: choose blank for CATEGORY-POWER and CATEGORY-ASSISTED,
  create the contest, export Cabrillo: `CATEGORY-POWER:` and
  `CATEGORY-ASSISTED:` lines, no trailing space. Close and reopen the
  contest, then export again: they are still blank.
- [ ] A contest whose header stated `CATEGORY-OVERLAY: CLASSIC` before this
  build still writes it.
- [ ] Note: a station that never stored STATION, TIME, TRANSMITTER or OVERLAY
  in the summary window now gets bare lines for them. Absent and "none"
  are the same thing in the header store. Acceptable to sponsors' robots?

---

## Added 2026-10-29 -- SHARE DX SPOTS AROUND THE NETWORK (NETWORK SHARE SPOTS)

NY4I: one computer on the internet gets the cluster, the rest sit on a private
network. New checkbox Preferences > Network, "Share DX spots around the network"
(`Settings.Network.ShareSpots`, command `NETWORK SHARE SPOTS`), default ON (what
every connected station already did). OFF = this station neither posts its
cluster spots to the network nor accepts the network's. Read at each spot: no
restart. It is NOT shared between stations (not in SHARED_WITH_PEERS).
Needs two or three stations on one server (Windows, Mint).

What the code gives, per station (post = own setting ON and own cluster
connected; accept = own setting ON):

| gateway (has the cluster) | peer (no cluster) | result                                                               |
| ------------------------- | ----------------- | -------------------------------------------------------------------- |
| ON                        | ON                | gateway posts, peer's band map gets the spots                        |
| ON                        | OFF               | gateway posts, peer drops them (one Debug line per link in tr4w.log) |
| OFF                       | ON                | gateway keeps its spots to itself, peer gets none                    |
| OFF                       | OFF               | both independent                                                     |

- [ ] Gateway ON, peer ON: a spot from the gateway's cluster appears in the
  peer's band map within a second; the peer does not post it back (the
  gateway's band map shows it once).
- [ ] Turn the PEER's box off while connected, no restart: the next gateway
  spot does not reach the peer's band map; `tr4w.log` at Debug has
  `spot from the network ignored: sharing is off` once for the link. The link
  stays up and QSOs still flow (the packet is consumed, not an error).
- [ ] Turn it back on: the next spot arrives.
- [ ] Gateway OFF, peer ON: spots from the gateway's cluster do not reach the
  peer; the gateway's own band map still shows them.
- [ ] Both stations on their own cluster, both ON: each spot arrives twice at
  each station (its own and the other's). Expected, not a bug: the spot store
  merges by frequency, so the band map shows one row.
- [ ] The Preferences > Network page: the new checkbox sits under "Connect to
  the multi-op server when TR4W starts", the grey hint and the "Radio
  sharing" heading moved down, nothing overlaps or clips.
- [ ] LEFT ALONE, decide: the spot form's "send this spot to a station with a
  cluster" (spot-via-network) is not governed by the checkbox. It is an
  explicit operator action; the server hands it to the FIRST other station
  whose status says it has a cluster, and that station posts it to its own
  cluster whatever its own checkbox says.

## Added 2026-10-28 -- A SERVER THAT LOST ITS LOG (the restock; Phase 1 gap found on the bench)

NY4I moved TR4WServerPy to another machine and it had NO log. His Windows TR4W held
83 QSOs, all already sent to the old server (`sent_to_server = 1`), and nothing
would ever send them again: the resend only sends rows still owed, and the late
catch-up only asked which of the SERVER'S QSOs this log lacks. The same state
follows the server's Clear-server-log or any restart that lost
`SERVERLOG.TRW`. **Now the catch-up is two-way.** The server log it already
downloads each link also says which of THIS log's QSOs the server lacks (a row
whose `(ceQSOID1, ceQSOID2)` is not in the image; imports and still-owed rows are
left out and counted), and they are sent as **OFFLINEQSO** -- both servers store
it and acknowledge it but do NOT relay it, so the stations that are connected are
not flooded; a station that lacks some catches up from the server's log on its
next connect. No flag is written (the rows were already sent). The menu row and
window are now **Net > Synchronize with the server...** (they were "Add missing
QSOs from the server..." and "Server log" in the two sections below -- read those
names as these). Unit tests: `uTestNetRestock` (the 83-row plan, idempotence, a
partial server, rows received from other stations, the one question, the posting
over a stub writer, the window's button following the link, its layout read from
the `.lfm`); `tools/netprobe --case restock` proves both real servers. They cannot
show the question, run two programs, or see a real server restart on a machine.
**WHAT YOU NEED:** as the sections below -- stations A (Windows) and B (Mint),
`DEBUG LOG LEVEL = DEBUG`, NETWORK AUTO CONNECT off, same LEGACY contest -- and a
server you can empty and restart; **delete `SERVERLOG.TRW` first** (or start the
Python server in a new directory) for the first item. Expect the in-tree
`tr4wserver` to take MINUTES to store a large restock (about 40-85 ms a QSO, so
5,000 is about 3.5 minutes; TR4WServerPy takes about 1 ms a QSO).

- [x] **NY4I's scenario -- OUTCOME CONFIRMED 2026-10-29, NY4I** (Windows A to an
  empty TR4WServerPy on a Raspberry Pi, then Mint B: "it worked, mint has the
  83 qsos"). Not reported, so still worth a look in `tr4w.log` on the next run:
  the notice wording, the two `[Net] restock:` lines, no Error or Warn, and
  NO notice on a second connect. At A alone, log 83 QSOs while connected to server S1 (so
  all are marked sent), then Disconnect. Start a FRESH EMPTY server S2 (no
  `SERVERLOG.TRW`), point A at it, **SERVER AUTO SYNCHRONIZE LOG ON CONNECT on**,
  Net > Connect. EXPECT: no question; a notice "Sent to the server: 83 QSO(s) it
  did not have."; `tr4w.log` at A has `[Net] restock: 83 to send; 0 imported
  (no network identity) skipped; 0 still owed (the resend sends them) skipped`
  and `[Net] restock: 83 QSO(s) the server did not have were posted (OFFLINEQSO:
  stored, acknowledged, not relayed)`, no Error and no Warn; the server's
  log shows 83 records (the display on the server window, or a download); A's log
  is unchanged (83 rows, none gained, none lost, **no `sent_to_server` change** --
  nothing to settle). Disconnect and Connect again: NO notice, `restock: 0 to
  send`.
- [x] **Then B joins and catches up all 83 -- CONFIRMED 2026-10-29, NY4I** (Mint,
  the Linux AppImage of CI run 40755408814, server `pi400.local`: it holds the
  83). Start B (Mint) on the same contest with
  an empty log, connect with the setting on. EXPECT: "Caught up from the server:
  83 QSO(s) added."; B's log holds the 83, once each, and its score equals A's.
  The restock did not push them to B live (B was not connected during it, and an
  OFFLINEQSO is never relayed) -- if B WAS connected during the restock, EXPECT B to
  show nothing then and to get the 83 on its next connect.
- [ ] **The question, one only (setting OFF).** Repeat the first item with the setting
  off. EXPECT: ONE question, "The server lacks 83 QSO(s) of yours. Send them to the
  server now? ..."; nothing is sent until Yes; No leaves everything alone, logs that
  the operator declined, and asks again on the next connect. Then make BOTH apply:
  with the server holding 10 QSOs A lacks (logged at B while A was away) and A
  holding 83 the server lacks, connect A. EXPECT ONE dialog covering both
  ("The server holds 10 QSO(s) this log lacks and lacks 83 of yours. ...");
  never two dialogs; Yes does both (check both logs afterwards), No does neither.
  When both sides are complete (a second connect): no dialog, no notice.
- [ ] **The server's log is cleared while the stations keep theirs.** With A and B
  connected and holding the same 20 QSOs, clear ONLY the server's log (the
  server's own Clear server log, or the Python server's clear; NOT the Clear all
  logs message, which clears every station's log too). Then at A, Net >
  Synchronize with the server, Get server log: the server holds 0 and the window's
  second button reads "Send 20 QSO(s) to the server". EXPECT the button enabled
  only while the link is up (drop the link with the window open: it greys; bring
  it back: it comes on), and clicking it sends at once (the window stays open,
  the button goes grey, the notice "Sent to the server: 20 QSO(s) it did not have."
  appears); Get server log again shows 20 and the button stays grey. B's log is
  unchanged and shows nothing (an OFFLINEQSO is not relayed). Then Net > Clear all
  logs and confirm every station still clears as before.
- [ ] **A mid-send drop repairs itself.** With 1,000+ QSOs at A and a fresh empty server,
  Connect and pull the cable (or stop the server) while it sends. EXPECT a Warn
  `restock: the link went down after N of M QSO(s)`; on the next link A sends only
  the rest (the plan is made again from the server's log): no duplicates, the server's
  log ends at exactly the 1,000.
- [ ] **The server keeps them across a restart.** After the first item stop S2 and start
  it again in the same directory (both servers). EXPECT the log still holds the 83
  and a station connecting now catches up all of them.
- [ ] **Imports and owed rows are left alone.** Import an ADIF of 5 QSOs at A (no
  network identity), log 2 QSOs with the link down, then connect to an EMPTY
  server. EXPECT `restock: <n> to send; 5 imported ... skipped; 2 still owed ...
  skipped` -- the 2 owed go as QSOINFO through the ordinary resend ("Resent to the
  server what was logged while disconnected: 2 QSO(s)") and a second station sees
  them live; the 5 imports are NOT on the server.
- [ ] **Mint.** Repeat the first, third and sixth items with the Mint build as the
  station holding the QSOs (B in that item), against `tr4wserver` and TR4WServerPy.
  LOOK AT THE WINDOW LAYOUT on gtk2 (the wider font, issue 142): the Send button's
  caption "Send 83 QSO(s) to the server" must not be clipped, and no two buttons
  may overlap.
- [ ] **The in-tree server stays up under a large restock.** One of five in-tree runs
  on 2026-10-28 lost the server process about 7 s into a 5,000-QSO restock (no
  crash line, no Windows error event; four later runs did not repeat it). Restock
  5,000 into `tr4wserver` and read whether it is still running afterwards; if it
  went, capture `tr4wserver.log` and the process exit code. ALSO EXPECT, and
  write down: (a) many `write took over 250 ms` Warns in `tr4w.log` at the
  restocking station (the real writer pushes the whole set into a server that
  stores one every 40-85 ms; the unit tests and netprobe used writers that never
  block); (b) that station's OWN live QSOs and status packets queue behind the
  backlog on the same stream, so other stations see them minutes late with
  `tr4wserver` and seconds late with TR4WServerPy; and (c) the operator is not
  frozen meanwhile (the writes are off the main thread). No prompt and no pacing
  for a large restock is deliberate (NY4I).
- [ ] **What the counts mean.** The log's `restock:` line counts only rows the
  server LACKS: a row the server already holds is never read, so an owed row the
  server has an older copy of (edited offline) is not in "still owed ... skipped";
  the resend sends its edit as before.

---

## Added 2026-10-27 -- A STATION THAT COMES UP LATE CATCHES UP FROM THE SERVER (Phase 1, C6)

NY4I: *"Late catch-up has to be supported as it was ... to handle a station that
comes up (reboots) in the middle of the contest."* D7 CRC32'd the `.TRW` at both
ends and REPLACED the local log with the server's file. This build keeps no
`.TRW`, so it does something different with the same operator-facing shape: once
per link, after the server's HELLO, it **downloads the server's log on the second
port and ADDS the QSOs it lacks -- insert only, after a verified backup, in one
transaction, then a rescore**. With `SERVER AUTO SYNCHRONIZE LOG ON CONNECT` on it
just does it; with it off the operator is asked, with the count. Net > Add missing QSOs from the server
opens the window that shows the server's log and adds the same way. The unit tests
drive the merge over a scratch SQLite log and the download against an in-process
socket; `tools/netprobe --case catchup` (`--burst 200 --timeout 12`) proves the
sync port of both real servers. They cannot run two programs, show the question,
or see the log change under an operator. **WHAT YOU NEED:** `tr4wserver` (then
TR4WServerPy, one at a time), stations A and B on the same LEGACY contest,
`DEBUG LOG LEVEL = DEBUG`, **NETWORK AUTO CONNECT off**, a throwaway `SERVERLOG.TRW`
deleted between runs, and a backup folder you can look in (the line
`[Net] catch-up: log backed up to ...` names it).

- [ ] **The reboot (the NY4I scenario).** Connect A and B; log 2 QSOs at A so both
  have them. QUIT TR4W at B. Log 20 QSOs at A. Start B, open the same
  contest, and at B log 2 QSOs with the link down (Net > Disconnect first if
  it connected by itself), then Net > Connect. With the setting ON at B.
  EXPECT: B's log holds 24 QSOs (2 + 20 + its 2), none twice, its QSO count and
  score are A's plus its own; a notice "Caught up from the server: 20 QSO(s)
  added."; B's own two reach A (the step-4 resend: "Resent to the server what
  was logged while disconnected: 2 QSO(s), 0 edit(s)." -- the two notices share
  one line, so read `tr4w.log`); `tr4w.log` at B has `[Net] catch-up: 20 to add`
  and `[Net] catch-up: 20 QSO(s) added from the server`, no Error line.
  A's log has B's two and 22+2 in all; the server's log has all of it once.
- [ ] **Nothing owed afterwards.** `tr4w.log` at B (DEBUG): `still owed to the
  server: 0 QSO(s), 0 edit(s)` -- the 20 arrived marked sent and clean, so
  the resend never sends them back. Net > Disconnect and Connect at B again:
  NO notice, `[Net] catch-up: 0 to add; 22 already in this log`, nothing sent.
- [ ] **The question (setting OFF).** Repeat the reboot with the setting off.
  EXPECT: B is ASKED "The server holds 20 QSO(s) that this log does not have.
  Add them to this log now? ..." and nothing is added until Yes. Answer No: the
  log is unchanged, `tr4w.log` says the operator declined, and the question
  comes again on the next connect. Net > Add missing QSOs from the server afterwards still works
  (next item).
- [ ] **Net > Add missing QSOs from the server (the window).** At B, Net > Add missing QSOs from the server. EXPECT: a window
  titled Server log; Get server log fills the Received bytes / records /
  QSOs counters and the grid with the server's QSOs (greyed if deleted); the
  second button reads "Add 20 missing QSOs" and is enabled; clicking it closes
  the window and the 20 appear in B's log with the notice. Get server log again
  with nothing missing: the button stays grey. LOOK AT THE LAYOUT on Windows,
  Mint and macOS: the window was widened to 860 and the buttons re-spaced; the
  "Add ... QSOs" caption must not be clipped (the Spanish/German/Russian
  catalogues have not been written for the two new captions yet).
- [ ] **The backup, and that nothing is replaced.** After a catch-up, the backup
  folder holds a NEW file `<log> before catch-up <date time>Z.db` (one per
  catch-up that added something; never rotated), and `<log> periodic.db` and its
  `.bak` are exactly as they were (check their times) -- also with BACKUP LOG
  FREQUENCY = 0. Open the new file (Open Contest, or any SQLite viewer on a COPY)
  and check it holds B's log as it was BEFORE the 20 were added. B's own two QSOs, logged offline, are still in B's
  log with their original times and exchanges. Make the backup folder
  unwritable (a file where the folder should be) and repeat: EXPECT a warning
  "Nothing was added to the log: the backup of the log taken first failed ..."
  and the log unchanged.
- [ ] **A server log that was not cleared.** Run CQ WW CW on A and B, log 5 QSOs at
  A. Without clearing the server, both stations change the contest to ARRL DX
  CW (both announce the new contest). Restart B, connect. EXPECT: the 5 CQ WW
  QSOs are NOT added; `tr4w.log` says `5 for another contest (first: <call>)`;
  NOTHING is shown on screen (a complete log is silent), and the
  notice "N QSO(s) on the server belong to another contest and were not added."
  follows the "Caught up" one only when something else WAS added.
  Then repeat with a by-id contest on both (a QSO party): with A connected its
  QSOs are added (A announced the contest); stop A, restart B, connect: the
  records of a departed author are added when their byte equals B's handle
  (same build) -- and report what happens with two DIFFERENT builds (Windows
  and Mint), where the byte differs and the QSOs are skipped as "contest not
  known". That last one is the documented limit, ACCEPTED FOR NOW (NY4I,
  2026-10-27); the fix is the contest's ADIF name in the shared record,
  issue #146.
- [ ] **A long outage.** Log 200+ QSOs at A while B is down, start B. EXPECT: B's
  window does not freeze during the download (3.76 MB for 10,000 QSOs, a
  fraction of a second on a LAN), the add and the rescore finish in a few
  seconds, the count is right. Note how long the rescore takes on a big log.
- [ ] **An edit made while B was away.** At A, edit the exchange of a QSO
  B also holds while B is down; restart B and catch up. EXPECT (by design): B's
  copy is NOT updated -- catch-up only adds. Live edits while B is up still
  arrive. D7 picked up such an edit because it replaced the whole file.
  DECIDED (NY4I, 2026-10-27): acceptable until the redesign, issue #146.
- [ ] **The server is reachable but the sync port is not.** Block port+1 at the
  server (firewall), connect B. EXPECT: the link stays up; a notice "Could not
  read the server's log to catch up: could not connect to host:port ..." and an
  Error line; Net > Add missing QSOs from the server shows a warning and the Get server log button
  comes back.
- [ ] **TR4WServerPy and Mint.** Repeat the first item against `python
  tr4wserver.py --display`, and with B on Linux Mint (its backup folder is under
  `~/.config/tr4w/backup`).

---

## Added 2026-10-27 -- A STATION THAT LOST THE LINK CATCHES UP (Phase 1, C5)

NY4I: a station that reboots or loses the link mid-contest must catch up --
required. The QSOs and edits made while it was down used to be sent by a loop
that read the binary `.TRW` this build no longer keeps, so they were never sent
and nothing said so. They are rows in the SQLite log now (`sent_to_server = 0`,
`server_dirty = 1`) and go to the server -- as QSOINFO, which both servers relay
-- once the server's own HELLO has arrived on the new link. A QSO is marked sent
when the writer thread has handed its bytes to the socket, not when it was
posted. Both servers and the receiving client ignore a QSO they already hold.
The unit tests drive all of this through the real queue and writer thread, to a
stub with no socket, on a scratch SQLite log; `tools/netprobe --case resend`
(`--burst 200 --timeout 10`) proves the duplicate rules against both real servers.
They cannot pull a cable, run two programs, or see the QSOs arrive in the other
station's log. **WHAT YOU NEED:** `tr4wserver` (then TR4WServerPy, one at a time),
stations A and B on a LEGACY or by-id contest (both work now), same contest, empty
logs of that contest, **NETWORK AUTO CONNECT off**, `DEBUG LOG LEVEL = DEBUG`.
Delete each server's `SERVERLOG.TRW` between runs.

- [ ] **Drop the link, log 5 QSOs, edit 1, reconnect.** Connect A and B (Net >
  Connect). At A: Net > Disconnect. Log FIVE QSOs at A, then edit one of
  them (change its exchange). A's Network status reads disconnected. Net >
  Connect at A. EXPECT: within a few seconds B's log holds ALL FIVE QSOs and the
  edited exchange on the one that was edited, nothing twice (B's QSO count and
  score moved by five); a notice at A reads "Resent to the server what was
  logged while disconnected: 5 QSO(s), 1 edit(s)." (the edited QSO was never
  sent either, so it travels as a QSO AND as an edit); B shows "Server log
  changed: 5". `tr4w.log` at A: `[Net] resending
  what was logged while disconnected: 5 QSO(s), 1 edit(s)`, no `[NetSend]`
  Warn or Error. The server log shows five `NET_QSOINFO` and one `NET_EDITEDQSO`.
- [ ] **Nothing is owed afterwards.** `tr4w.log` at A (DEBUG) ends the catch-up
  with `[Net] still owed to the server: 0 QSO(s), 0 edit(s)` (no window shows
  the two numbers any more). Net >
  Disconnect and Connect again at A. EXPECT: NO second notice, nothing resent
  (`tr4w.log` has no `resending` line for the second link).
- [ ] **Reboot variant.** With A connected log nothing; Net > Disconnect at A;
  log 3 QSOs and edit one; QUIT TR4W at A; start TR4W at A, open the same
  contest; Net > Connect. EXPECT: the same as above for three QSOs: B gets them
  all, once each, and the edit lands. (The flags are in the log file, so they
  survive the restart. Check that A did NOT resend anything it had sent before
  it was disconnected: `tr4w.log` counts only the three.)
- [ ] **A QSO is not "sent" until it is written.** With both connected, log a QSO
  at A and at once pull A's network cable (or kill the server) so the write
  cannot finish. EXPECT: after the link is reported lost the QSO is counted as
  unsent at A (`still owed ... 1 QSO(s)` in `tr4w.log`), and when the link is back it reaches B exactly once.
  If the cable was pulled just AFTER the write and B already had it, A may
  send it again: B must not log it twice (`[Net] QSO ... is already in the
  log; the copy that just arrived is ignored` at B).
- [ ] **An import is never sent.** Open a contest log that has imported QSOs
  (ADIF or an old `.TRW`), Net > Connect. EXPECT: NO resend notice, nothing
  reaches the server from the imported rows (`still owed ... 0 QSO(s)`).
- [ ] **A refused station does not push.** Start A with COMPUTER ID the same as
  B's (B connected). EXPECT: A is refused (8320), A's QSOs logged while
  disconnected stay UNSENT and no resend notice appears. Change A's id to
  another letter and Connect: now they go.
- [ ] **A long outage.** Disconnect A and log a few hundred QSOs at A with the
  link down (only QSOs LOGGED at A count; an ADIF import does not travel),
  then reconnect. EXPECT: the main window never freezes while they go, all
  arrive at B, and the notice names the count. In-tree `tr4wserver` relays
  about 34 QSOs a second (200 in about 6 s), so B's log fills in over that long.
- [ ] **Python server.** Repeat the first item against TR4WServerPy
  (`python tr4wserver.py --display`). EXPECT the same, and the server log says
  `QSOINFO already in the server log - not stored, not relayed` for anything
  sent twice.

---

## Added 2026-10-28 -- A .local (mDNS) HOST NAME RESOLVES THROUGH THE C LIBRARY (issue 148)

Every host name the operator types now goes through `uHostResolve`. On Linux
and macOS it asks the C library (`gethostbyname`: /etc/hosts, DNS, mDNS, the
machine's own configuration) and Indy is handed the IPv4 address; on Windows
the name is passed on untouched. Only a machine with avahi and a real `.local`
host can show the first two items.

1. **Linux Mint, multi-op.** Server address `pi400.local` (the Pi that answers
   `getent hosts pi400.local`), Net > Connect. The link comes up and the station
   list fills in, as it does with the IP.
2. **Linux Mint, a bad name.** Server address `nosuch.local`. `tr4w.log` shows
   one Error line `[Net] could not resolve 'nosuch.local': ...` naming the
   name, then only Debug lines on the retries; the Network window never says
   Connected. Net > Connect again logs it once more.
3. **Linux Mint, the other users of a name.** A DX cluster, a TCI radio, a K4 or
   Kenwood LAN radio and an Icom LAN radio addressed by a `.local` name each
   connect. A radio that will not resolve logs the name in its usual connect
   failure line (the Icom and K4 spectrum paths log it once per run of failures).
4. **Windows, unchanged.** The same server, cluster and radio entered by name
   or IP behave as before; the log shows no resolver lines.
5. **macOS, if a Mac is at hand.** `pi400.local` connects. This is the arm that
   declares `gethostbyname` itself (cnetdb is not built for Darwin) and was not
   compiled until the release workflow ran.
6. **UDP destinations (Preferences, UDP).** A destination entered as
   `pi400.local` delivers on Mint (the Test button says so, and a listener on
   the Pi sees the datagram). A dead name (`dead.local`) logs
   `[UDP] Send to dead.local:<port> failed: EHostResolveError - could not resolve
   'dead.local': ...` and the next destination is still sent to; the only
   stall is the lookup itself. Resolved at every send on purpose, never cached.
   The Test button with a dead name shows "Could not send to dead.local:<port>
   -- could not resolve 'dead.local': ...". On Windows the same destinations
   behave as before.
7. **A name with only an IPv6 address** (no A record) fails with "no IPv4
   address" in the log rather than connecting; nothing here dials IPv6.

---

## Added 2026-10-27 -- THE MULTI-OP LINK BELONGS TO THE PROGRAM, NOT THE NETWORK WINDOW

NY4I: *"I never liked the idea that we only connected when the Network window
was up."* Until now the link was connected by showing the Network window and
dropped by closing it. Now the program owns it: the **Net menu** has Connect,
Disconnect, Reconnect and Show Network window, `NETWORK AUTO CONNECT` (Preferences

> Network; default OFF) connects at startup, and the window is only a view.
> The unit tests reach the state table, the menu rows in every state, the refusal
> latch, the observer list and the window drawing the stations it was not open to
> see. They cannot connect. **WHAT YOU NEED:** `tr4wserver` (or the Python server)
> and TWO stations, A and B (Windows and Mint), both with a COMPUTER ID and the
> server address set, on the same contest. Start with NETWORK AUTO CONNECT off.

- [ ] **Nothing connects by itself.** Start A. EXPECT: no connection attempt in
  `tr4w.log` (`[Net] not connecting at startup (NETWORK AUTO CONNECT is off ...)`),
  the status strip's Network panel is empty or "Disconnected from Network",
  and the Net menu offers Connect and Show Network window only (Disconnect,
  Reconnect, Set time, Send message, Add missing QSOs and the clear rows are grey).
- [ ] **Connect with the Network window CLOSED.** Net > Connect at A and at B,
  never opening the window. EXPECT: the strip reads "Connected to Network";
  Connect greys, Disconnect and Reconnect and the sending rows light.
- [ ] **QSOs cross with the window closed.** Log at A, then at B, then the same
  call on the same band and mode at both. EXPECT: each arrives at the other, and
  the second is flagged a dupe. The Network window has not been opened once.
- [ ] **Open the window mid-session.** Net > Show Network window (and again from
  Windows > Network). EXPECT: BOTH stations are in the list at once with name,
  id, band and frequency, QSO count and call, the title reads
  `Network : Connected to <address>:<port>` -- without waiting for either
  station to do anything. Log a QSO at B: A's row count moves.
- [ ] **Closing the window drops nothing.** Close it (Escape and the close box).
  EXPECT: still connected, QSOs still cross, the strip still says connected.
  Reopen: the list is right again. Show Network window while it is open
  brings it forward and does not close it.
- [ ] **Disconnect.** Net > Disconnect at B. EXPECT: B's strip reads
  "** DISCONNECTED from Network", B's list is empty, A's row for B clears,
  and B does NOT reconnect by itself. Connect, Disconnect and the rest of the
  menu keep their greying right. Log at B while disconnected: nothing
  reaches A until B connects again, and then it is resent (C5, below).
- [ ] **Reconnect.** Net > Reconnect at B while connected. EXPECT: a clean drop
  and a new link, both rows back, no dialog.
- [ ] **Auto-reconnect without the window.** With the window closed and B
  connected, stop the server, wait ten seconds, start it again. EXPECT: B
  reconnects by itself within the retry interval (`NET STATUS UPDATE
  INTERVAL`, 5 s by default), the strip goes disconnected, "Connecting" and
  connected, with no dialog and no storm of log lines. Then Net > Disconnect
  during an outage: the retries stop.
- [ ] **A server that is not there.** Net > Connect with the server stopped.
  EXPECT: the Disconnect item is lit while it retries (it stops the
  retrying), one "Failed to connect" line in the log, not one per attempt.
- [ ] **The refusal latch is re-armed by Connect.** Point B at an old server
  (before protocol 2) or give B a computer id already in use. EXPECT: the
  dialog ONCE, then silence (no retry every five seconds), the Net menu
  offering Connect and Reconnect. Fix the cause and choose Net > Connect:
  it is tried again and works. (Before this change the way back was
  closing and reopening the Network window.)
- [ ] **NETWORK AUTO CONNECT.** Turn it on in Preferences > Network, restart
  B with the server up. EXPECT: connected a moment after the main window
  appears, with the Network window never opened. Restart with the server
  down: the retries run quietly and it connects when the server comes up.
  With COMPUTER ID blank: no attempt at startup; Net > Connect opens
  Preferences at COMPUTER ID instead of connecting.
- [ ] **Restore.** Leave the Network window open, quit, relaunch with AUTO
  CONNECT off. EXPECT: the window comes back showing the disconnected title and
  an empty list, and nothing connects until you ask.
- [ ] **Preferences > Network layout.** The new checkbox ("Connect to the
  multi-op server when TR4W starts") sits above the grey hint text without
  overlapping it or the "Radio sharing" heading below, and (issue #142) the
  Network panel in the status strip is not clipped.
- [ ] **Quit while connected and while retrying.** Exit from each: no hang, no
  error. Exit now disconnects first (`NetLinkShutdown` from `ExitProgram`):
  after a quit while connected, the server logs the departure and the other
  stations clear this station's row at once, not after a timeout.

---

## Added 2026-10-27 -- THE QUEBEC QSO PARTY (issue #128)

A new by-id contest (`QC-QSO-PARTY`), the third Canadian host on the party
base. Unit-tested (`uTestContestQuebecQP`, including a real-engine run for
both entrants); nothing sees the screen, the multiplier windows or a written
file.

- [ ] **The New Contest dialog.** Choose the Quebec QSO Party: EXPECT the
  MY STATE comment asks for the administrative region code (e.g. MTL),
  not "if you are in QC state". With MY STATE `MTL` the session is in
  province; with `QC` it is OUTSIDE Quebec (no guard refuses it -- the
  prompt is the only one).
- [ ] **In Quebec** (MY STATE `MTL`). `599 QUE` is Capitale-Nationale (a
  region), not Quebec; `599 QC` and `599 VE2` are refused. `599 NF` then
  `599 LB`: TWO multipliers; `599 NL`: refused. `599 NT` then `599 NWT`:
  one. `599 DC` then `599 MD`: two. DL1xxx `599 DX` then JA1xxx `599 DX`
  on 20 m: ONE new multiplier; DX again on 40 m: a new one. `599 DL` is
  refused ("must be logged as DX").
- [ ] **Out of Quebec** (MY STATE `NY`). `599 MTL` takes; `599 NY` and a DX
  station's `599 DX` are refused with "work QC stations only".
  `W2ABC/VE2 599 GIM` takes and is located as Canada; `VE2xxx/LVL` is
  VE2xxx in Laval.
- [ ] **A region line.** `599 MTL/LVL` logs two QSOs; `599 MTL/LVL/LNS` is
  refused (two regions -- the French rules' "deux zones"; the English
  says "2 or more", open on #128).
- [ ] **No 160 m.** A 160 m QSO is logged as an X-QSO (`X-QSO:` in the
  Cabrillo), scoring nothing.
- [ ] **The Cabrillo file.** CONTEST: `QC-QSO-PARTY`; a DX entrant (no MY
  STATE) sends `599 DX` (not its prefix); FM is `FM`. The ADIF carries
  STATE `QC` for a region, `NL` for NF and for LB, and no CNTY.
- [ ] **File > Reports > 3830 Score** from a real log: one `Mults` column (no
  3830 form was found for this contest).
- [ ] **NOT BUILT (#133)**: a mobile entrant's re-work from a new region is
  a dupe, its multipliers are one sheet, and there is no 300-point region
  bonus. Expect a mobile's claimed score low.

## Added 2026-10-26 -- THE ONTARIO QSO PARTY (issue #127)

A new by-id contest (`ON-QSO-PARTY`), the second Canadian host on the party
base. Unit-tested (`uTestContestOntarioQP`, including a real-engine run for
both entrants); nothing sees the screen, the multiplier windows or a written
file.

- [ ] **The New Contest dialog.** Choose the Ontario QSO Party: EXPECT the
  MY STATE comment asks for the Ontario county code (e.g. TOR), not "if
  you are in ON state". With MY STATE `TOR` the session is in province;
  with `ON` it is OUTSIDE Ontario (no guard refuses it -- the prompt is
  the only one).
- [ ] **In Ontario** (MY STATE `TOR`). Type `599 MAN` for VE3xxx: EXPECT the
  multiplier is Manitoulin (MAN), not Manitoba; `599 MB` is Manitoba, a
  second multiplier. `599 DC` then `599 MD`: TWO multipliers. `599 NF`
  then `599 LB`: one (NL). `599 ON`: refused. Work DL1xxx `599 DL` on 20
  and on 40 m: a new DX multiplier on EACH band; the remaining-countries
  window lists DXCC countries but not K, VE, KH6 or KL.
- [ ] **The club stations.** VE3CCO, VA3CCO, VE3ODX, VA3RAC, VE3RHQ score
  10, also as `VE3CCO/TOR` (the rover strip); `VE3CCO/M` scores 2.
- [ ] **A county-line junction.** `599 TOR/YRK/PEL/DUR/HTN` logs five QSOs,
  one per county; nothing is refused (no maximum).
- [ ] **The Cabrillo file.** EXPECT the writer refuses to start without
  LOCATION (the sponsor scores in/out of province from ARRL-SECTION:
  ONN, ONS, ONE or GH; DX outside North America); an FM QSO's mode is
  `FM`; a DX entrant (no MY STATE) sends its own prefix (`599 DL`); the
  ADIF carries STATE `ON` for a county and no CNTY.
- [ ] **File > Reports > 3830 Score** from a real log: one `Mults` column (no
  3830 form was read for this contest).
- [ ] **NOT BUILT (#133)**: a rover's claimed score is a fixed station's --
  one multiplier sheet, no 300-point area bonus. Expect it low.

## Added 2026-10-26 -- THE NEW MEXICO QSO PARTY (issue #125)

A new by-id contest (`NM-QSO-PARTY`). Unit-tested (`uTestContestNewMexicoQP`,
including a real-engine run for both entrants); nothing sees the screen, the
multiplier windows or a written file.

- [ ] **In New Mexico** (New Contest, MY STATE `BER`). Type `599 DC` for W3DC:
  EXPECT the multiplier shown is **MD**; `599 NM`: a new multiplier (NM is
  one of the 50 states). Work LY2ZZ `599 LY`: a new **DX** multiplier, and
  the remaining-countries window lists DXCC entities but not K, VE, KH6 or
  KL (KP4 is listed).
- [ ] **The Cabrillo file** (summary window: CATEGORY-POWER, LOCATION `NM`).
  EXPECT the writer refuses to start without LOCATION; LY2ZZ's line ends
  `599 DX`, not `599 LY` or blank; an FT8 QSO's mode column is `RY`; an FM
  QSO's is `PH`; `CLAIMED-SCORE` is points x multipliers x the power
  multiplier (QRP 5, LOW 2, HIGH 1), plus 250 if W1AW/5 was worked.
- [ ] **A DX entrant** (MY CALL LY2xxx, no MY STATE): EXPECT the CQ exchange
  is `5NN LY` (what goes on the air), the ADIF `STX_STRING` carries `LY`,
  and the Cabrillo sent column is `DX`.
- [ ] **W1AW/5.** Work `W1AW/5` from two counties on one band and mode: two
  QSOs, the bonus 250 once. Logged as `W1AW/5/BER` it now pays through the
  shared county matcher (#111), preserving the district `/5`.
- [ ] **A county line of two.** `599 SOC/SIE` logs two QSOs; three counties
  are refused.

## Added 2026-10-26 -- THE OKLAHOMA QSO PARTY (issue #126)

A new by-id contest (`OK-QSO-PARTY`). Unit-tested (`uTestContestOklahomaQP`,
including a real-engine run for both entrants, and
`uTestContestStateQSOPartyBase` for the DX entrant's sent prefix, now shared
with North Dakota); nothing sees the screen, the multiplier windows or a
written file.

- [ ] **In Oklahoma** (New Contest, MY STATE `MUS`). Type `599 DC` for W3DC:
  EXPECT it is taken and the multiplier shown is **MD** ("DC counts as
  Maryland"); `599 MD` afterwards is no new multiplier. Type `599 OK`:
  a new multiplier (NY4I: OK stays a state). Work DL1xxx `599 DL`: a new
  **DX** multiplier, and the remaining-countries window lists DXCC
  countries but not K, VE, KH6 or KL.
- [ ] **A mobile on a four-county line.** In Oklahoma, enter
  `599 PIT/LAT/HAS/LEF` for one call: EXPECT FOUR QSOs in the log, one per
  county, each scored. `599 PIT/LAT/HAS/LEF/MCU` is refused
  ("too many counties", maximum 4) and nothing is logged.
- [ ] **A DX entrant** (MY CALL DL1xxx, no MY STATE): EXPECT the CQ exchange
  is `5NN DL`, and the Cabrillo QSO lines and the ADIF `STX_STRING` carry
  `DL`, not `DX` (North Dakota the same -- its code moved to the party
  base).
- [ ] **Digital.** A JS8 or PSK QSO scores 3; an FT8 or FT4 QSO is a greyed
  X-QSO. CW and PSK with the same station on one band are two QSOs.
- [ ] **The Cabrillo header.** The rules ask for one custom
  `CATEGORY: OKLAHOMA MOBILE ...` line; TR4W writes `CATEGORY-*` tags.
  Check okqp.contesting.com accepts the file as written (NY4I: bench).
- [ ] **File > Reports > 3830 Score** from a real log: one `Mults` column,
  as the 3830 form has (checked against the 2026 breakdown page).

## Added 2026-10-26 -- THE RADIO POLLER WRITES NO CONTROL (issue #108)

The poller now sets state and asks the main thread to draw it. The unit test
runs the real polling thread over a probe radio; a real rig, the CW-by-CAT end
of message and the band map's call-on-frequency have not been run.

- [ ] **A CW speed change at the rig updates the WPM panel.** K4 (or a network
  Icom), CW, CW SPEED SYNC on for that radio. Turn the rig's keyer speed knob.
  EXPECT the WPM panel to follow within a poll, and an F-key message to go out
  at the new speed. Then switch to radio 2 and back: the speed it remembers is
  the one you set at the rig.
- [ ] **The WinKeyer speed pot updates it too.** With a WinKeyer and its pot
  enabled, turn the pot. EXPECT the WPM panel to follow.
- [ ] **CW-by-CAT, end of message.** K4 CW-by-CAT, AUTO-CQ on: F1 CQ. EXPECT the
  CQ to repeat after the auto-CQ delay (the resume used to arm its timer from the
  poller). With AUTO CALL TERMINATE, type a call and send: EXPECT the return to
  CQ mode exactly as before.
- [ ] **The band map still fills the call window.** S&P with spots on the band
  map; tune the active radio onto a spot. EXPECT the spot's call in the call
  window, as before. SO2R with TUNE ALT-D: tune the inactive radio onto a spot,
  EXPECT the Alt-D dupe check as before.
- [ ] **Nothing in the log.** After the session, search `tr4w.log` for
  `NOT the main thread`. Any line is now an ERROR and names the caller; report
  it (the CW thread, the WinKeyer reader and DVK playback were moved by issue
  #132 -- see that section above).

## Added 2026-10-26 -- THE CABRILLO IS NAMED AFTER THE LOG (NY4I)

The name rule is unit-tested (`uTestLogDatabase`, `TestExportNames*`) and the
corpus checks the bytes; the menu route and the SCP upload have not been run.

- [ ] **The three names sort together.** Open a real contest log, e.g.
  `CQ-WW-SSB 2026-10-19 NY4I.db`. File > Export ADIF, then Create Cabrillo.
  EXPECT `CQ-WW-SSB 2026-10-19 NY4I.adi` and `CQ-WW-SSB 2026-10-19 NY4I.log`
  beside the `.db`, in the log's folder, and no `NY4I.LOG`. Export a second
  contest: it gets its own `.log`, the first is untouched.
- [ ] **SCP uploads the new file.** Answer Yes to the upload prompt after
  Create Cabrillo. EXPECT the log line `...NY4I.log file uploaded to SCP`
  naming the new file.

A sponsor that wants the call as the file name (Georgia QP, Russian DX) gets a
manual rename by the operator. NY4I, 2026-10-26: no export option for it.

## Added 2026-12-04 -- K3 / KX3 TX TEST FROM `IC`

Unit-tested from constructed bytes only; no real radio has answered.

- [ ] **K3, KX3 (and KX2 set up as KX3).** Toggle TX TEST at the rig while
  receiving: EXPECT `INH` in the PTT box within a poll, `OFF` when it goes.
  Key in test mode: red `INH` and the status message.
- [ ] **The radio otherwise behaves as before** -- these two now read replies
  byte for byte: frequency, mode, split, CW by CAT, DVK.

## Added 2026-10-26 -- K4 TX TEST MODE IS SHOWN ON A KEY-UP (issue #97 phase 2)

Unit-tested: the decision (`uTestTXInhibitAlert`), a CW message through the
keying facade on an inhibited radio, SO2R and a down link included
(`uTestCWKeyer`), and the PTT indicator and status panel on the streamed main
window (`uTestStatusAndNotice`). What no test can see is a real K4 and a real
screen. Put the K4 in TX TEST mode (`TS1`) and keep tr4w.log open.

- [x] **The INH display -- CONFIRMED 2026-10-26, NY4I** ("INH works nicely",
  K4 in TX test mode, uncommitted phase 2 build). The split stands: `INH`
  in the three-cell PTT box, the sentence on the status panel. The items
  below that he did not report on stay open.
- [ ] **Does a K4 in TX TEST report TX at all while its icon flashes?** Watch a
  TRACE log during a long CQ (20 s or more) in test mode: does `TX;` (AI4
  and up), `IF` with the TX flag, or a `TQ` answer say TRANSMITTING? If it
  does NOT, a key-up TR4W started is never confirmed by the radio, and the
  alert DROPS 3 s after the CQ starts (the wait in uTXInhibitView) while
  the CQ is still going. Report which, network and serial.
- [ ] **F1 CQ turns the indicator red AT ONCE.** CW, F1. EXPECT the PTT box
  (between USER INFO and OP MODE) to read `INH` on the alert colour, and
  the radio's status panel (bottom strip, radio 1's quarter) to read
  `TX INHIBITED: TX test mode`, as the CQ starts -- not a poll later. One
  line in tr4w.log: `[TX inhibit] <radio> is keyed and reports TX
  inhibited (TX test mode) -- no RF is going out`. Repeat on SSB with a DVK
  message (F1 on a .WAV).
- [ ] **The footswitch does too.** Key from the K4's footswitch or mic PTT (TR4W
  did not start it). EXPECT the same box and panel within about a poll.
  Serial K4 at AI2: TX is learned from the poll, so note the delay.
- [ ] **It clears on unkey.** When the CQ ends, or the footswitch is released,
  EXPECT the box back to `OFF` on its normal colour and the status panel
  empty. Also take the K4 OUT of test mode mid-transmission: EXPECT it to
  clear at once.
- [ ] **One log line per key-up.** Send CQ three times (or AUTO-CQ). EXPECT
  exactly three `[TX inhibit]` lines -- not one per poll.
- [ ] **The beep, when enabled.** Preferences, PTT: tick *Beep when keying a
  radio that will not transmit* (`PTT TX INHIBIT BEEP`). BEEP ENABLE must
  also be on -- it is the master cue every beep obeys. EXPECT one warning
  beep per key-up and none with the box unticked.
- [ ] **No dialog, ever.**
- [ ] **INH while receiving (NY4I, 2026-12-04).** Switch TX TEST on at the rig
  without keying: EXPECT the PTT box to read `INH` on its NORMAL background and
  nothing on the status panel. Key: red, as above. TX TEST off: `OFF`. SO2R:
  the box follows the active radio when you switch.
- [ ] **SO2R, keyers swapped (issue #97 review).** Two radios on CW-by-CAT,
  radio 2 in test mode, send to the inactive radio (Ctrl-A or a dueling
  CQ), then press SPACE in S&P with nothing in the call window (it sends
  MY CALL through SendStringAndStop). EXPECT radio 2 to key it -- it used
  to sit in radio 2's buffer unsent -- and the warning on radio 2's
  status panel, not radio 1's.
- [ ] **Out of test mode, nothing changes.** F1 CQ: `ON ` on radio 1's red, as
  before, no status text, no log line.

## Added 2026-10-26 -- K4 TX TEST MODE REACHES THE STATUS (issue #97 phase 1)

Unit-tested: the `TSn;` parse, a reply split across reads, the connect-time
`TS;` against a loopback server, the status change detection
(`uTestTXInhibit`, `uTestRadioSocketNoRead`). These items need no key-up, so
the evidence is the log (what a key-up SHOWS is the phase 2 entry above). Set DEBUG LOG LEVEL = DEBUG (TRACE for
the second item's raw lines).

- [ ] **Does a SERIAL K4 push `TS`?** The network K4 does (NY4I, 2026-12-04),
  so the network poll no longer asks. Serial still asks `TS;` every 5 s. With
  auto-info on, toggle TX TEST at the rig at TRACE: a pushed one shows
  `Received from radio: (TS1)` with no `TS;` sent just before it.
- [ ] **How fast does the K4 report TX state?** Matters only for phase 2's
  second trigger (keying from a footswitch or mic PTT, which TR4W did not
  start). Key the K4 from the front panel / PTT, network and serial. At
  TRACE, measure from the key-down to the `TX` line in `tr4w.log`, and
  from key-up to `RX`. (Serial auto-info never reports a T/R transition
  on a K3S, so on serial expect it to arrive only with the next `IF;`
  poll -- note the delay you see.)
- [ ] **No change to the frequency poll.** Serial K4 at a fast FREQUENCY POLL
  RATE: EXPECT the VFO display to track the knob as before, and one `TS;`
  roughly every 5 s in a TRACE log -- not one per `IF;`.

## Added 2026-10-26 -- THE NEEDS STRIPS AFTER A QSO IS LOGGED (issue #100)

Unit-tested on the real form and sheets
(`uTestStatusAndNotice.Test_LoggingAQSOTakesItsBandOutOfTheNeedsStrips`); the
live LogContact path has not been run.

- [ ] **A new multiplier drops its band from both strips.** CQ WW, S&P: type a
  station in a country not yet worked, press Enter, log it on 20 m. EXPECT
  "QSO needs for <call>" and "Mult needs for <call>" both to lose 20 at once,
  before anything else is typed, and the other bands to stay.
- [ ] **Tail-ending keeps the NEXT call.** In a run, tail-end: with the next
  station's call already in the strips, let the previous QSO log. EXPECT both
  strips to keep naming the NEXT call, not the one just logged.

## Added 2026-10-26 -- EXIT AND THE ICOM SPAN AT LINK-UP (issues #106, #107)

Unit-tested with a blocking fake radio and a real IC-9700 whose wire is a list
(`uTestRadioDestructors.Test_Exit*`, `uTestIcomScopeSeam.Test_SpanIsAskedOnEveryLinkUp`);
not yet run against a radio.

- [ ] **Exit with a network radio switched off: no 3 s pause.** K4 (or any
  network radio) off, wait for its reconnect attempts in the log, then
  exit. EXPECT TR4W to close at once; in `tr4w.log` EXPECT
  `[ExitProgram] Shutting down` and `Freeing radio object` for that radio
  within a fraction of a second, and NO `did not stop within` ERROR.
  (NY4I's 2026-10-26 10:23:58 exit with the K4 off waited exactly 3 s.)
- [ ] **The panadapter still comes back after exit.** Panadapter open, exit,
  restart. EXPECT it to reopen: exit detaches it, it does not close it.
- [ ] **Icom panadapter span known after startup.** Network IC-9700 (or
  IC-7610/IC-705), panadapter open at shutdown. Start TR4W. EXPECT
  `radio reports scope span <n> Hz` (TRACE) after the CI-V stream opens,
  and the span buttons work at once, before the span is changed at the rig.
- [ ] **Again after a reconnect.** Pull the radio's network cable and restore
  it (or power-cycle). After it reconnects, EXPECT the span read again in
  the log, once.

## Added 2026-10-26 -- K4 STARTUP SENDS AND RADIO REBUILD (issues #99, #104)

Unit-tested against a loopback server and a blocking fake radio
(`uTestRadioSocketNoRead`, `uTestRadioDestructors`); not yet run against a K4.

- [ ] **The span is known without touching the rig.** Network K4, panadapter
  open at shutdown. Start TR4W. EXPECT no `Cannot send command (#SPN;)` and
  no `Cannot send command (KY ;RX;)` error in `tr4w.log`; EXPECT
  `radio reports spectrum span <n> Hz` (TRACE) shortly after
  `Network Radio connected`; and the span +/- buttons work at once, before
  the span is changed at the rig.
- [ ] **Again after a reconnect.** Power-cycle the K4 (or pull its network
  cable and restore it). After it reconnects, change the span AT THE RIG
  while TR4W is disconnected if you can, then press a span button: EXPECT it
  to step from the rig's current span.
- [ ] **Reset Radio Ports with the K4 switched off.** Turn the K4 off, wait for
  the reconnect attempts in the log, then Reset Radio Ports several times.
  EXPECT no crash and no `did not stop within` ERROR; each reset logs
  `Freeing radio object`. (The old 3 s wait was shorter than a 5 s connect
  attempt, so this freed the radio under its polling thread.)

## Added 2026-10-25 -- THE PERIODIC BACKUP AND BACKUP DESTINATION (issue #98 step 2)

Unit-tested with real files and a fault-injecting file layer (`uTestBackupCopier`,
`uTestLogStore`); nothing has run against a real share.

- [ ] **The local backup moved.** With BACKUP LOG FREQUENCY = 5, log five QSOs.
  EXPECT `settings\backup\<log> periodic.db` (beside `tr4w.json`), the status
  line saying so, and NOTHING new beside the logs -- the Open dialog must not
  list a backup. A second five gives `<log> periodic.db.bak`. Old
  `logback.db` files are left where they are.
- [ ] **Your setting carried over.** Your `tr4w.json` says `BackupFileName:
  "logback.db"`. EXPECT Preferences' "Copy to:" EMPTY (a bare name meant
  beside the logs, which is now the local folder). Put `\\NAS2\Backups` (or a
  Dropbox folder) there and press OK. EXPECT within a few seconds, on the
  status line: "Backup destination ... is reachable.", and `tr4w.log`
  `[BackupCopy] ... reachable`.
- [ ] **A copy arrives.** Five more QSOs. EXPECT `<log> periodic.db` in the
  share, and no `.partial` left there; then `.bak` beside it after the next.
- [ ] **The status line says where it went** (2026-10-25, after NY4I read the
  local file's name as "the destination was ignored"). With the destination
  set, press Backup Log (Alt-F). EXPECT first "Log backed up; copying to
  <the destination folder> ..." (the folder, not the local file), then within
  a few seconds "Backup copied to <the file in the share>.", with no beep,
  and `[BackupCopy] copied and verified:` at INFO in `tr4w.log`. The same two
  lines on a periodic backup. With "Copy to:" empty, EXPECT the old "Log
  backed up to ..." and nothing after it.
- [ ] **The share goes away.** Unplug or unshare it, log five QSOs. EXPECT ONE
  status-line message and a beep ("Backups are NOT reaching ..."), one Error
  line in `tr4w.log`, logging uninterrupted, and NO further message on later
  backups. Restore the share and wait up to a minute WITHOUT logging. EXPECT
  "Backups are reaching ... again".
- [ ] **A hung share at exit.** With a copy in progress to a slow or hanging
  share, close TR4W. EXPECT it to close within about two seconds, with
  `[BackupCopy] shutdown: still copying ...` in `tr4w.log` if the copy was cut.
- [ ] **Caught up at start.** Make the share unreachable, log five QSOs, close,
  restore the share, start TR4W. EXPECT the periodic backup copied at start
  with no new QSO.

## Added 2026-10-23 -- MODE NAMES SENT TO OTHER PROGRAMS (UDP, RADIOINFO, DXKEEPER)

Unit-tested (`uTestN1MMMode`, `uTestUDPContactXml`); nothing sees a listener.

- [ ] **UDP contact broadcast.** With a UDP listener (N1MM-format: Log4OM,
  GridTracker, a scoreboard) log an SSB QSO on 40 m and one on 20 m with
  the radio in plain SSB, and a QSO with the K4 in DATA A. EXPECT
  `<mode>LSB</mode>`, `<mode>USB</mode>` and `<mode>RTTY</mode>` -- never
  `SSB` or `DATA` -- and the listener logs each in the right mode.
- [ ] **N1MM RadioInfo.** Watch the RadioInfo packet while the radio is in
  CW-R, FM-N or DATA. EXPECT `CW`, `FM` and `RTTY` (it sent `CW-R`, `FM-N`,
  `DATA`, and `NoMode` for a radio with no extended mode).
- [ ] **DXKeeper external log.** Log an FT4 QSO and a DATA A QSO with the
  external logger on. EXPECT DXKeeper records MODE MFSK / SUBMODE FT4, and
  MODE RTTY; before, a DATA QSO went as MODE `DATA`.

## Added 2026-10-23 -- RTC 2026 RULES AND THE CLEARER IMPROPER-QTH MESSAGE

Unit-tested (`uTestContestRTC`, `uTestContestGeorgiaQP`,
`uTestContestReadiness`); the matrix sees the parse result and the error text,
nothing sees the window.

- [ ] **RTC, same station twice on one band.** Work DL1xxx on 20 m CW, then on
  20 m SSB. EXPECT the SSB QSO is NOT a dupe and earns its distance
  points, but its grid is NOT a new multiplier (grids count per band).
  Work it again on 20 m CW: a dupe. A QSO on 80 m, or in FM or a digital
  mode, is a greyed X-QSO.
- [ ] **Georgia, as an out-of-state entrant** (MY STATE outside GA), type
  `599 CT` for W1AW. EXPECT the message reads
  `Improper domestic QTH!! (CT: work GA stations only)` and **fits** the
  main-window element (52 characters; the old longest form was 45). Type
  `599 HARX`: `(HARX not in georgia_cty.dom)`.
- [ ] **A stated MY COUNTRY no longer shows on screen** in a refusal (it did as
  `(MY COUNTRY = K)` in several QSO parties); it is still in `tr4w.log`. An
  EMPTY MY COUNTRY in ARRL DX still shows `(MY COUNTRY is empty)`.
- [ ] **ARRL Field Day, a bad section.** Type `2A WSX` for W1AW. EXPECT
  `Invalid ARRL Section (WSX not in arrlsect.dom)` (46 characters), the
  caret after `WSX` as before (issue #1010). `2A` alone:
  `Invalid ARRL Section (no QTH)`. Winter Field Day the same.
- [ ] **RTC, serial 0 is refused everywhere.** Type `0 FN31`: EXPECT
  `QSO number 0 is not valid in this contest.`, the caret after `0`, and
  nothing logged. In Edit QSO, set a QSO's received (or sent) number to 0
  and save: the same warning, the window stays open, nothing changes.
  Import an ADIF with one RTC record whose SRX is 0: EXPECT the import
  stops, names that record, and imports NOTHING.
- [ ] **Q119, an out-of-area QSO that reaches the log is an X-QSO.** With
  MY STATE outside Georgia, import (or receive from a peer) a GA QSO Party
  QSO with W1AW `CT`. EXPECT it greyed as an X-QSO, scoring nothing, and
  `X-QSO:` in the Cabrillo. A Georgia county QSO stays a plain `QSO:`.
- [ ] **Opening a log uses ITS OWN MY STATE.** With the station's MY STATE
  FL, open a QSO party log made at a host county (the Michigan corpus log,
  MY STATE `WAYN`). EXPECT it opens IN STATE: QSOs with DC/MD/VA/OH are
  plain QSOs and score. Until this fix it opened out of state.

## Added 2026-10-23 -- HAMSCORE RE-EMITS A STORED QSO FROM ITS RECORD (issue 95, review R6, Q13)

Unit-tested only (`Test_HamScoreStoredQsoReadsItsRecord`,
`Test_HamScoreStoredQsoGridIsTheFinalExportsGrid`,
`TestTheSentExchangeReadsBackWithTheFacts`). The corpus never sees HamScore, and
nothing automated reaches the uploader. What changed: the one-QSO Cabrillo line
HamScore receives no longer reads today's MY CALL and CQ exchange when it
describes a QSO that is already in the log. Edit QSO, the Tools -> HamScore
resync and Alt-Y's undelete now pass the row's recorded station
(`my_call`, grid) and its `exchange_sent`; a QSO being logged right now passes
the session's values, which are the ones being recorded.

Needs a HamScore account (or the status window's queue count, if posting is
off) and a contest HamScore accepts (RTC, or any RTC-capable contest).

- [ ] **Just-logged is unchanged.** HAMSCORE ENABLE on. Log three QSOs as
  your call and grid. In the HamScore window the queue grows by three and
  the server shows each with your call and exchange, as before this change.
- [ ] **A changed session does not rewrite old QSOs.** Change MY CALL (or add
  a /P) and MY GRID, and edit the CQ exchange (`CQ EXCHANGE CW`, e.g. add a
  word). Log one more QSO: it carries the NEW call and exchange.
- [ ] **Edit one OLD QSO** (Edit QSO, change only its callsign or its RST,
  Save). HamScore shows that QSO still sent from the ORIGINAL call and grid
  -- not the new ones -- with your correction applied. If you
  change the "my station" fields in the editor and save, those corrections
  are what HamScore shows.
- [ ] **Tools -> HamScore resync** (it wipes the server log and re-sends all
  QSOs). Every QSO appears with the call and exchange it was logged with:
  the first three as the original station, the fourth as the new one.
- [ ] **Alt-Y twice** on the newest QSO (delete, then undelete). After the
  undelete it reappears with its own recorded station.
- [ ] **A log from before this build** (a QSO row that never recorded its
  station -- a log written before schema 3, or migrated from a `.TRW`): resync sends today's call and exchange for it, as before. That is
  the deliberate fallback, not a regression.
- [ ] **Edit a SENT serial** (Edit QSO, change the sent number of one QSO,
  Save). HamScore shows the NEW serial in that QSO's sent exchange (NY4I,
  2026-10-23), and a Tools resync afterwards still shows it. The sent
  exchange is rebuilt from the QSO's record and its recorded grid, as the
  Cabrillo file does; the CQ exchange template is today's. An IMPORTED QSO
  is the exception: it shows the sent text its file stated.

## Added 2026-10-22 -- RUSSIAN DX 2027 RULES AND THE POPOV YOUTH CUP (Q97, Q131-Q136)

Unit-tested and matrix-classified only; the corpus has no log of either
contest, and the matrix's call roster has no WAE-only, UA2, FJL, RI1AN or
/MM station, so nothing has scored one of these end to end.

- [ ] **RDXC, as a DL station:** log IT9xxx (a new multiplier, 3 points),
  4U1VIC (multiplier, 3), RI1ANx (10 points, Antarctica multiplier, exchange
  AN accepted), RI1FJx (10, FJL multiplier, FJ), UA2Fxx (10) and DL1xxx/MM
  (5 points, no multiplier). The CTY country list is now CQ's -- check the
  country display for IT9/TA1/JW/4U1V calls and that MY COUNTRY is right.
- [ ] **RDXC, as a UA3 station:** UA2Fxx and RI1ANx score 2; a call-window
  pre-fill of RI1ANx is AN and of RI1FJx is FJ; DO/HE/LU/ZP are accepted as
  oblasts (also now in the five other contests that share russian.dom).
- [ ] **RADIO-YOC:** MY STATE = the age; the CQ/S&P exchange sends it with the
  serial (check the function-key messages -- the class states none); typing
  `15001` logs age 15 serial 1; a station worked at 07:10 is a new QSO at
  07:40 on the same band (the call window still shows DUPE -- information,
  not a gate) and a dupe at 07:20; 80 m scores 0; a Russian call's
  multiplier is its subject (RFOBL MODE needs a restart after choosing the
  contest, as for SRR-JR). Check the Ermak/Cabrillo QSO line against
  ua9qcq's Ermak example: TR4W prints the SRR-JR layout.

## Added 2026-10-22 -- THE AUTOMATIC X-QSO (Q98 S1) AND CQ WW'S BANDS AND MODES

Unit-pinned (`uTestAutomaticXQSO`, the ratchet in `uTestContestStatesItsRules`)
and seen by the contest matrix (scoring, both exports, import, totals). What no
gate reaches is the live window, the log grids, the summary sheet and the far
end of HamScore. Design 8.2v "S1 as built". Run in a CQ WW SSB log:

- [ ] **A CW QSO in CQ WW SSB** (switch the radio or mode to CW, log a DX
  station on 20 m). EXPECT: it is logged; its row in the log window is
  GREYED as an X-QSO; 0 points; no multiplier is shown as new; the totals
  window does not count it (the per-minute rate still does -- it counts
  contacts); the NEXT QSO's sent serial is
  one higher (it advances). Then work the SAME station on 20 m SSB:
  EXPECT it is NOT called a dupe and DOES count as a new multiplier if
  the country/zone was new.
- [ ] **An off-band QSO** (log a phone QSO on 17 m, 12 m or 6 m). EXPECT the
  same: greyed, 0 points, no multiplier, not a dupe of anything, no "new
  multiplier" hint while on that band.
- [ ] **Edit the band of that QSO to 20 m** (Edit QSO). EXPECT the row turns
  ordinary and the score includes it after the rescore -- nothing was
  stored. Edit QSO's X-QSO checkbox stays UNCHECKED throughout: it is the
  operator's statement only (the read-only "X-QSO by rule" caption is NOT
  built -- 8.2v decision 8).
- [ ] **Export**: the Cabrillo writes `X-QSO:` for those lines and the
  CLAIMED-SCORE leaves them out; the ADIF carries
  `<APP_TR4W_CLAIMEDQSO:1>0` on them only.
- [ ] **Summary sheet** (post-contest): QSO totals and points leave them out.
- [ ] **Reopen the log**: totals, multipliers and the greyed rows are the
  same as before closing.
- [ ] **HamScore**: an X-QSO goes up as an `X-QSO:` line -- does hamscore.com
  leave it out of its counts? (design 8.2v question 7)
- [ ] **FM in CQ WW SSB is an X-QSO** (Q120(a) proposal, unanswered) -- say
  if that is wrong.

## Added 2026-10-19 -- THE NEW CONTEST DIALOG: LAST CONTEST BUTTON AND THE LOG GRID

No window is shown by any test; all of this is compiled and unit-tested only.

- [ ] **Last Contest button** shows the contest's display name and year on its
  second line and the call / FULL PATH on the third (issue 311: the drive and
  folder, shortened from the middle when long); hovering shows the full
  path. Check it at 100% and 150% scaling, with a long name (e.g. the
  IN7QPNE composite) -- the year must survive any shortening.
- [ ] **The existing-log list is a grid** (Contest, Year, Call, File), newest
  year first, undescribable files (old `.cfg`, damaged `.db`) last by file
  name. Check: layout at 100%/150%; header and row height and the sideways
  scroll bar on Windows, GTK and Cocoa; the full-path hint; a double-click on
  a HEADER opens nothing, on a row opens that log.
- [ ] **Enter on a log row opens it and does NOT also create a new contest**
  (the OK default button). With no logs listed, Enter still presses OK. Key
  routing differs by widget set -- check Windows, GTK and Cocoa.
- [ ] **Fill time on a real contest directory, cold disk** -- 100 warm logs take
  ~160 ms; antivirus scanning each `.db` may be slower.
- [ ] **The peek never touches a log:** opening the dialog while the same log is
  open in another TR4W leaves that log working, and no `-wal`/`-shm` files
  appear beside a closed log.

## Added 2026-10-19 -- SMALL PUNS AND TERMINATORS (pointer audit P10: 3.3, 3.4, 3.6, 6.14)

Unit-pinned: the CQ / NEW marker test (`uTestDXSpotParse`, `Test_Marker_*`),
the country prefix table's add, replace and growth (`uTestCTYDAT`), and the
two server handshake slices (`uTestUtilsText`). What no gate reaches is the
screen, the keyer and the multi-op handshake.

- [ ] **CQ and NEW markers in the band map** (3.3). With the band map open and
  a radio on a band: tune to a frequency and press the key that drops a CQ
  marker (or call CQ so `CQ/ <number>` is created). EXPECT: a `CQ/ n` row
  appears at that frequency, is NOT sent to the multi-op network
  (`uSpots.AddSpot`), and clicking it tunes the radio but does NOT fill the
  call window (`uBandmap`). A `NEW ` flag row behaves the same on click. A
  normal spot beside it still fills the call window and still sends. The
  Alt-D / VFO-spin call window ignores a CQ marker inside the guard band
  (`DisplayCallsignOnThisFreq`, `TuneDupeCheck`, on the polling thread) and
  shows the real spot next to it.
- [ ] **Multiplier refresh skips markers** (3.3). Change the multiplier mode
  (or log a QSO that makes a spotted station a dupe) with a CQ marker on
  the map: the marker row is untouched, ordinary spots change colour.
- [ ] **WinKeyer opens** (3.4, `cw-keying`). Plug in a WinKeyer, start TR4W
  with it enabled. EXPECT: the main window shows `WK2` / `WK3` and the
  keyer's firmware version exactly as before (the version byte is read
  into `wkREADBuffer[0]` after the buffer's first byte is cleared). A
  WinKeyer that does not answer the host-open must still end with the
  keyer reported closed, not a stale version.
- [ ] **Server password handshake** (3.4, `multi-op-network`; automated only
  for the slicing). With `tr4wserver` running with a password, connect a
  client with the right password: it joins. Connect with a wrong one: it
  is refused ("password" reply) and the server stays up. If a browser or
  a `GET xxPASS...` style client is in use, the 11-byte offset form still
  authenticates.
- [ ] **A command with an argument** (3.6, `uProcessCommand`). Put a command
  with an `=` argument in a CW memory (a ctrl-C ... ctrl-D command such as
  the `EXECUTE` one naming a config file, or one that sends text to the
  cluster) and play it. EXPECT: the argument reaches the command intact.
  The removed line wrote a NUL one byte past the argument; no live consumer
  read it (the one that did is commented out), so nothing should differ.

## Added 2026-10-18 -- UNTYPED BYTE BUFFERS ARE OPEN ARRAYS (pointer audit P12)

`GetCRC32`, `GetCRC16X25`, `SHA256Update`, `NextNetMessage`, the hex dumpers
and the WinKeyer writer take `const aData: array of Byte` now, not an untyped
buffer and a count (`docs/POINTER_AUDIT.md`, P12). Every hash and framing pin
was written first and passed unchanged after; what no test reaches is a real
keyer and a real two-station link. **The wire bytes are meant to be identical
-- anything that behaves differently is a defect, not a new behaviour.**

**WinKeyer** (cw-keying). `wkWriteRaw` takes an open array, the admin
commands are a two-byte type, and the 16-byte LOAD DEFAULTS value list is
built field by field by `wkValueListBytes` instead of being sent as the
record's memory (pinned by `uTestWinKeyWire`). Set `DEBUG LOG LEVEL = TRACE`.

- [ ] **Enable the WinKeyer and let it open.** EXPECT: `tr4w.log` shows
  `[wkSendAdminCommand] B1=$00 B2=$04` (ECHO TEST) and then
  `B1=$00 B2=$02` (HOST OPEN), and the main window names WK2/WK3 and its
  version. No answer to the echo test means an admin command's bytes
  changed.
- [ ] **The settings sent at open take effect before any change is made.**
  Send a message straight away. EXPECT: the TR4W speed, the configured
  sidetone pitch, and the configured paddle mode and swap. A wrong speed
  or pitch at open (and right after a manual change) is a value-list
  field out of order.
- [ ] **Send a message; change speed during it; PTT; Escape to clear.**
  EXPECT: all as before (`wkSendByte`, `wkSendTwoBytes`, `wkTurnPTT` and
  `wkClearBuffer` now pass `[b]` / `[B1, B2]`).
- [ ] **Disable and re-enable the keyer.** EXPECT: `B1=$00 B2=$03` (HOST
  CLOSE), then a clean re-open.

**Multi-op link** (multi-op-network). Two stations and `tr4wserver`. The
server's `SendToClient` turns the record into bytes once and both writes and
traces those; the wire format is unchanged (V1 is not being touched).

- [ ] **Connect two clients and log a QSO on one.** EXPECT: it reaches the
  other; neither `tr4w.log` nor `tr4wserver.log` reports an unrecognised
  id or a desync.
- [ ] **Server at TRACE.** EXPECT `[Net] rx <ip>:` and `[Net] tx <ip>:` lines
  in the same shape as before: two upper-case hex digits and a space per
  byte, at most 64 bytes, then `... (N more)`.

**Single-instance lock** (serial-port-io; no hardware). The mutex name is a
CRC of the install path's UTF-16 bytes, now taken with
`TEncoding.Unicode.GetBytes` instead of read out of the string (pinned by
`uTestCRC32.Test_UnicodeBytesAreTheCodeUnits`).

- [ ] **Start the PREVIOUS release's exe, then this build's, from the SAME
  directory.** EXPECT: the second is refused as a second instance. That
  proves the name did not change between builds, which a test cannot.

---

## Added 2026-10-18 -- AN ADIF IMPORT GIVES QSOs THIS CONTEST'S STATION, AND ASKS WHEN THE FILE NAMES ITS OWN (log schema 3)

NY4I's ruling: *"I start a contest, then import. Therefore you apply the set my
fields as if it were a new QSO. If the import has its own my fields, we should
report that and ask the user if they should override the contest."* A headless
`/IMPORT` keeps the file's values (the round trip pins that); the QUESTION only
appears in the GUI, so nothing automated has seen it.

Set up: an ARRL Digi log with MY GRID `EL88`. Two ADIF files: one with no MY_
tags, and one whose records carry `<MY_GRIDSQUARE:4>JO65`.

- [ ] **Import the file with no MY_ tags.** EXPECT: no question; the final
  report ends "N QSO(s) named no station of ours and were given this
  contest's." Edit QSO on one shows grid `EL88`; the claimed score is the
  one EL88 gives.
- [ ] **Import the JO65 file.** EXPECT: before anything is written, a Yes/No
  naming "MY_GRIDSQUARE", the record count, and a line
  `MY_GRIDSQUARE: N QSO(s), e.g. JO65 (this contest: EL88)`. The wording
  and line breaks must read right; it is new text.
- [ ] **Answer Yes.** EXPECT: Edit QSO shows `JO65`, and the score is the one
  JO65 gives (measured headless: 522 against 231 for ARRL Digi's
  reference).
- [ ] **Answer No (on a fresh log).** EXPECT: Edit QSO shows `EL88`.
- [ ] **A file whose MY_ values match the contest's.** EXPECT: no question,
  only "...the same as this contest's." in the report.

---

## Added 2026-10-18 -- A STATE QSO PARTY: A NEW COUNTY FROM THE SAME PLAIN CALL IS A NEW QSO (Q118, `91d6bc34`)

NY4I's ruling: in a state QSO party a logged QSO whose received county differs
is NOT a dupe, live and on rescore (`QSOIsADupe`, `AddQSOToDupeSheets`). The
call window, deliberately, still checks the CALL alone -- *"If we consider it a
dupe until that second contact with a new county comes in, that is a
reasonable compromise."* `uTestNYQPRover` pins the rule; nothing automated
types into the entry window or watches the call window say DUPE.

Set up: a New York QSO Party log, MY STATE out of state (e.g. `FL`), CW on
20 m. A station that does NOT sign `/county`.

- [ ] **Log plain `W2TZ` sending `KIN`.** It logs and scores.
- [ ] **Type `W2TZ` again, same band and mode.** EXPECT: the call window shows
  DUPE -- that is the ruling, not a defect.
- [ ] **Enter `STE` as the exchange and log it.** EXPECT: it is accepted, is
  not marked a dupe, and scores (2 points on CW).
- [ ] **`W2TZ` with `KIN` again.** EXPECT: a dupe, scoring 0.
- [ ] **Rescore** (Tools > Rescore). EXPECT: the same marks -- KIN and STE
  counted once each, the second KIN a dupe -- and the same score.
- [ ] On 40 m, `W2TZ` is not a dupe in the call window at all.

## Added 2026-10-18 -- AN FM QSO NO LONGER CORRUPTS ITS CALL ON RESCORE (pointer audit P8 part A, `433c047f`)

The sorted list, the multiplier object and the callsign list are classes now.
The defect found on the way: the RESCORE passed a QSO's stored mode, which can
be FM, and the dupe bits were indexed past their array into the entry's
callsign (K1AR on 20 m FM became garbage). One rule now, `DupeSlot`: FM counts
as Phone. The unit tests pin it; the commit itself asks for a real-contest
check.

Set up: a log that holds FM QSOs -- a VHF contest (e.g. ARRL VHF) with a few
FM contacts among SSB and CW ones. Note the score and the multiplier counts
before you start.

- [ ] **Rescore** (Tools > Rescore).
- [ ] **Open the dupe sheet (Alt-D)** on the band and mode the FM QSOs were
  made on, and on phone. EXPECT: every call reads exactly as logged -- no
  garbled or truncated callsigns -- and the FM QSOs are listed as PHONE.
- [ ] **Open the remaining-multiplier windows.** EXPECT: the multipliers
  worked and needed are what they were before the rescore.
- [ ] EXPECT: the score and multiplier counts are unchanged, and working an
  FM-logged station again on phone, same band, is a dupe.
- [ ] Exit TR4W: nothing in `tr4w.log` at Error level from the rescore.

## Added 2026-10-17 -- THE CPU KEYER'S ELEMENT RING IS A FIELD (pointer audit P6, defect D4)

`uTestCPUKeyerRing` pins every element the DTR/RTS keyer's text-to-element
translation writes, and it passed unchanged across the change -- so what
reaches the ring is the same. What the tests cannot see is the CW THREAD
keying it: `SendCWBufferStart` now reads `CPUKeyer.CWBuffer[...]` instead of
`CWBuffer^[...]`, including the Farnsworth arm that rewrites an element's
length in place, and the thread and Esc (`FlushCWBuffer`) step the ring
through `NextRingSlot` / `PreviousRingSlot` -- with one deliberate change,
the Esc wrap fix in the long-run item below. Set up: CW through the **CPU keyer** -- keyer port on a
serial adapter with DTR (or RTS) = CW, no WinKeyer, CW-by-CAT off, a radio
or a sidetone monitor you can hear. **A YCCC box's autosend characters go
this way too**, so the same checks cover it.

- [ ] **A message keys exactly as before.** F1 (CQ) and the exchange memory:
  every character correct by ear, letter spacing and word spacing
  unchanged, PTT drops at the end. Include a memory with `^` (half space)
  and one with a speed change (Ctrl-F / Ctrl-S inside the memory) if you
  use them.
- [ ] **Autosend, starting from a FRESH start of TR4W.** Before keying
  anything else, put the call window in autosend and type a call: it
  keys as you type. (The D4 crash needed the very first character into
  the keyer to be a space, `^`, a control character or an unmapped one,
  which the UI does not readily produce -- the unit test reached it and
  reproduced the access violation; this checks the ordinary path.)
- [ ] **Farnsworth** (if you use it: FARNSWORTH ENABLE with a code speed
  below FARNSWORTH SPEED): the character and word gaps stretch as before.
- [ ] **Backspace while autosending** retracts the last unsent character, as
  before -- and only that: it never brings back CW that was already sent
  or flushed. **FIXED in this packet (NY4I, 2026-10-17):** when the ring
  stood at slot 0, the retraction walk used to go round the whole OLD
  ring and could resume keying stale CW. Rare for the same reason as
  the Esc item below, so a clean run does not prove it -- the unit test
  does -- but stale CW after a Backspace is now a defect: note the time
  and send `tr4w.log`. **Esc** stops sending mid-message.
- [ ] **A long run, with Esc.** Send forty or more CQs/exchanges in one
  session -- the ring holds 2,047 elements and wraps, so this crosses the
  wrap several times -- and press **Esc mid-message on a good number of
  them**. Every message keys clean, and **every Esc stops sending
  cleanly**: at most the element in progress finishes, then silence and
  PTT off. **FIXED in this packet (NY4I, 2026-10-17):** `FlushCWBuffer`
  used to wrap to `CWBufferSize`, not `CWBufferSize - 1`, so an Esc at
  the moment the ring stood at slot 0 replayed up to 2,046 OLD elements
  instead of stopping. That moment is rare (once per 2,047 elements), so
  a clean run does not prove the fix -- the unit tests do -- but **a
  burst of old CW after an Esc is now a defect**: note the time and send
  `tr4w.log`.
- [ ] Exit TR4W: no `worker thread` exception line in `tr4w.log`.

## Added 2026-10-17 -- THE SPOT STORE IS A CLASS OVER A GENERIC LIST (pointer audit P8, part B)

`uTestSpotStore` pins the store itself (add, same-frequency replace, order,
find, delete, clear, 600-spot growth, ageing and the minutes-versus-seconds
decay, dupe and repaint bookkeeping). It cannot reach the band map window, the
cluster, or the radio polling thread, which now takes the store's lock.

- [ ] **Spots arrive, age and leave.** Connect to a cluster (Telnet window)
  with the band map open. EXPECT: spots appear, in frequency order, within
  a repaint tick of arriving; with `BAND MAP DECAY TIME` set to 2 they fall
  off one at a time about two minutes after THEY arrived, not all in one
  tick. The band map's delete removes the right row; its clear empties
  the map and new spots still arrive afterwards.
- [ ] **Click-to-tune.** Click a spot: the radio tunes to that spot's
  frequency and the call window fills (search-and-pounce). Spin the VFO
  across a spot's frequency with the band map open: the call window shows
  that spot's call inside the guard band and clears outside it. With
  the Tune Alt-D option on and a second radio, tuning the INACTIVE radio onto a
  spot fills the Alt-D call. These last two run on the radio polling
  thread and are the paths that gained the lock -- watch for a stall or an
  exception in `tr4w.log` while spots are arriving and being deleted.
- [ ] **Persistence.** Close and reopen TR4W with spots on the map: they come
  back (SaveBandMap / LoadBandMap), still ordered, with their ages kept.

---

## Added 2026-10-17 -- BATCH C RULINGS (Q9, Q32, Q37, Q73, Q81)

The unit tests reach each rule (`uTestOperatorCQMemory`, `uTestContestTotals.
Test_MissouriPeakHourBonus`, `uTestMalformedGrid`, `uTestRoverDupeKey`,
`uTestContestIN7QPNE` / `uTestContestExport` for the New England files) and the
contest matrix reaches the scoring; nothing reaches a live entry window or the
running program's contest re-selection, and the corpus is blind to points.

- [ ] **An edited CQ memory survives re-selecting the contest (Q9).** Open a
  CQ WPX (or any serial-number) log; Alt-P, edit CQ F3 to something of
  your own; then re-select the SAME contest the way an operator does
  (a peer's CONTEST line, or the CONTEST setting applied again). EXPECT:
  CQ F3 keeps your text, while the other memories set-up writes are
  written as before. Then open a log of a DIFFERENT contest: its own CQ F3
  default appears (your edit is not carried over). **Known, separate:** an
  edited memory is still lost when TR4W restarts -- the log's `message`
  table is written at close and never read back (reported with Q9).
- [ ] **Missouri's peak-hour bonus survives reopening (Q32).** In a Missouri
  log, log a few 40 or 80 m QSOs with a logged time between 1400 and 1959
  UTC (edit the time if it is not contest day), note the score, close and
  reopen the log: the score is the SAME (it used to drop by the tally).
  `/EXPORT`'s `CLAIMED-SCORE` matches the window.
- [ ] **A malformed grid has no distance (Q37).** In WWL or the Stew Perry, a
  logged QSO whose grid is not a grid (import one, or edit one to `FN3`)
  scores the no-distance points (1 in both) every time it is rescored, and
  the beam-heading display shows nothing for it. A real grid still shows
  its heading and distance.
- [ ] **A county rover is its own station (Q73).** In the Florida QSO Party,
  work `NY4I/PIN`, then type `NY4I/HIL`: the call window does NOT say
  dupe, and it logs. Type `NY4I/PIN` again on the same band and mode: it
  IS a dupe. The same with `K1AR/NHHIL` then `K1AR/NHMER` in New England.
- [ ] **New England's county spellings (Q81).** Out of New England, the
  New England QSO Party accepts `MEAND`, `CTCAP` and the old `ANDME`; of
  the eight old Connecticut counties only the three in7qpne_cty.dom maps
  onto a planning region are still typed (`HARCT` and `TOLCT` give
  Capital, `NHVCT` Naugatuck) and `FAICT`, `LITCT`, `MIDCT`, `NLNCT`,
  `WINCT` are refused; the remaining-multiplier window lists 68 counties
  under the state-first names. Inside New England (MY STATE `ME`),
  `MEAND` counts Maine.

---

## Added 2026-10-17 -- BATCH B SCORING RULINGS (Q38, Q45, Q49, Q71, Q84, Q85, Q104)

The unit tests reach every rule (`uTestContestRulings2026Oct`) and the contest
matrix reaches the scoring; NOTHING reaches the New Contest dialog's window or a
live entry window, and the corpus is blind to points.

- [ ] **IN7QPNE is refused at New Contest for an in-area station (Q104).** Pick
  IN7QPNE and type each of `IN`, `UT`, `ME`, `DE` (and one county, e.g.
  `INADA`) into MY STATE. EXPECT: OK stays DISABLED and the comment under the
  rows reads *"IN7QPNE is for stations outside Indiana, the 7th call area,
  New England and Delaware. From UT, choose the 7th Call Area QSO Party
  instead."* -- the 7QP for every 7th-area state, Indiana / New England /
  Delaware QSO Party for the others. Then type `KS`: the prompt text comes
  BACK in the comment and OK enables. Check the message fits the comment
  area without clipping (it is longer than the prompt).
- [ ] **The UA4W Championship's prompt (Q71).** Pick it: the comment is the
  translated `TC_ENTERYOURRDAIDORGRID` ("Enter your RDA ID (for UA1A
  stations) or four digit grid square:" in English); in Russian it should be
  the existing Russian text.
- [ ] **A 160 m contest scores nothing off 160 m (Q71).** In RSGB 1.8 MHz, ARRL
  160 or CQ 160, log one QSO on 80 m: it is logged, scores 0, earns no
  multiplier and is not a dupe on 160 m; the need-multiplier hint on 80 m
  says nothing is needed.
- [ ] **Winter Field Day shows no DXCC multipliers (Q38).** The remaining-DX
  window and the multiplier totals show none; the score is unchanged.
- [ ] **EUDX from outside the EU (Q45).** A W station working a European who
  sends a ZONE scores 5 (3 on our continent, 2 for our own country), not
  10; one who sends a region scores 10.

---

## Added 2026-10-27 -- NETWORK PROTOCOL 2: HELLO, AND EVERY CONTEST TRAVELS

Replaces the Q108 S4 items (a contest with no legacy number was REFUSED on
multi-op; it is not any more). Nothing automated drives a real client against a
real server: the unit tests reach the HELLO, the judgement and the receive arms,
and `tools/netprobe --case hello` speaks the protocol to `tr4wserver` and to
TR4WServerPy, but no gate has seen a TR4W station do it. **WHAT YOU NEED:** two
machines (Windows and Mint), one running `tr4wserver` or the Python server, both
stations on a contest registered BY ID (any QSO party, e.g. `GA-QSO-PARTY`) and
then on a legacy one.

- [ ] **Connect, both stations, a by-id contest.** Select the same QSO party on
  both, choose Net > Connect on each (the link no longer needs the Network
  window; see the section above). EXPECT: connected; each station's
  row on the other; `tr4w.log` has `[Net] server hello: network protocol 2`
  and `[Net] station B announced contest "GA-QSO-PARTY"` (the other letter on
  the other station). NO dialog.
- [ ] **A QSO crosses and is logged.** Log one at A. EXPECT at B: it appears in
  B's log, scores, and the dupe sheet knows it -- ON A BY-ID CONTEST. Edit it
  at A and Alt-Y delete another: both arrive. (`tr4w.log` at B: no
  `REFUSED`.) The same on a legacy contest.
- [ ] **The two builds do not agree on the handle byte, and it does not matter.**
  If the two stations' by-id handles differ (compare `handle` in a debug
  build, or just link a different set of contests on one), the QSO still
  arrives and carries B's own contest.
- [ ] **A contest change is announced.** With both connected on contest X, change
  A to contest Y (Preferences, or New Contest). EXPECT at A: `[Net] sent
  hello` with Y; at B: `station A announced contest "Y"`. Log a QSO at A:
  B refuses it (below). Change B to Y: the next QSO arrives.
- [ ] **A peer on another contest is refused and reported, once** (this is Q110,
  now by announcement). EXPECT at B: the QSO is NOT logged; one panel notice
  "Station A is on Y, this station is on X -- ..."; one `REFUSED` Error line
  per QSO; no second notice for the same station and contest until the link
  is re-established.
- [ ] **A server from before protocol 2.** Point the station at an old
  `tr4wserver.exe` (any build before this change) or the Python server at
  tag `d7-protocol`. EXPECT: the connection closes at once, and ONE dialog
  "The multi-op server closed the connection without answering. It is
  probably older than this TR4W ..." -- not repeated every five seconds.
  Net > Connect (or Reconnect) tries again; it is not retried by itself.
- [ ] **A station from before protocol 2** (or the probe's `--case hello`)
  against the NEW server: refused, the server log says `first message was not
  HELLO ... a 4.x client?`.
- [ ] **A mismatched protocol number** (hand edit, or run `netprobe` against a
  patched server): the dialog says which end is behind and what to update.
- [ ] **Duplicate computer id**, as before: the second station gets the
  "Computer ID is already in use" dialog; the first is undisturbed. Then
  stop the first and reconnect the second: accepted.
- [ ] **A station that leaves is forgotten.** Net > Disconnect at B; at A the
  row clears (this was broken against the Python server), and a QSO
  forged under B's id is refused ("has not announced a contest").
- [ ] **`<contestnr>` on the wire.** With a UDP listener (N1MM-format) on the
  contact stream and a by-id contest selected, log a QSO: the datagram
  carries a `<contestnr>` that is NOT a byte value (the id's derived number);
  a legacy contest still carries its legacy number (the `ContestType`
  ordinal -- compare with a capture from before this change).

---

## Added 2026-10-18 -- Q110: PEERS ON DIFFERENT CONTESTS

Two machines, one `tr4wserver`, two contests (e.g. ARRL DX CW and CQ WW CW). Since
2026-10-27 the judgement is by what the SENDER announced in its HELLO, not by the
record's contest byte (the first item above covers it for by-id contests too).
Unit tests feed the real receive arms but cannot log a QSO or show a panel.

- [ ] **A QSO from a peer on another contest is refused and reported.** Station
  A on contest X, station B on contest Y, both connected; log a QSO at B.
  EXPECT at A: the QSO is NOT in A's log or totals; the quick-command panel
  shows "Station B is on Y, this station is on X -- its QSOs are NOT being
  logged here. ..." ; `tr4w.log` has one `[Net] NET_QSOINFO from station B
  REFUSED` Error line naming both contests and the call. Log three more at
  B: three more log lines, NO second panel notice. Edit one at B: a
  `NET_EDITEDQSO ... REFUSED` line, still no second notice.
- [ ] **Same contest on both is unchanged**, and a reconnect re-arms the notice.

## Added 2026-10-16 -- 5.0.28 AND AFTER: WHAT THE GATES CANNOT SEE

Every item below passed every automated oracle; each is "same as before",
not "right". Check on a real run:

- [ ] **DX vs domestic in a domestic contest** (pointer audit P5): the domestic
  country list is a class now (`TDomesticCountryList`). Log a few in-country
  and DX contacts in a contest that uses it (e.g. a state QSO party from out
  of state, ARRL DX from W) and confirm each is DX or domestic as before.
- [ ] **County files** (`TDomQTHTable`, the logdom rewrite): a QSO party's county
  abbreviations still resolve, including an INCLUDE FILE (New York in-state:
  a Canadian province counts).
- [ ] **Nebraska QSO Party** (new): out of state, only NE counties score; in
  state, counties + states + provinces + countries, NE itself not a state;
  KA0BOJ bonus 100.
- [ ] **Out-of-area QSOs score 0** (Q107): as an out-of-state entrant, import an
  ADIF holding a contact with another out-of-state station; it should log
  but score 0 -- and Rescore from the menu keeps it 0.
- [ ] **Polish UI** shows "Polski", the About box credits SP2EWQ, M0GIM and
  G0DVJ; a machine-translated language credits LibreTranslate.
- [ ] **N1MM listener** receives `<mycall>` again (UDP contact broadcast).
- [ ] **The installer** (`dom\*.dom` wildcard): an installed copy has all 124
  files in `dom\`, including `prov13.dom` (it was `prov12.dom` until 2026-11-19).
- [ ] **Every worker thread has a new signature** (pointer audit P1, defect D2).
  `tCreateThread` is typed now, and eleven thread bodies changed from
  parameterless procedures to `function(aParameter: Pointer): DWORD;
  stdcall`. Before, each of them, ON EXIT, wrote nil into its own SEH chain
  head and restored three registers from the wrong stack slots -- so a
  crash or hang AT THE END of one of these is what to watch for, not at the
  start. For each: use the feature, let the thread finish (or exit TR4W),
  and check `tr4w.log` holds no `worker thread ... ` exception line:
  - **The dupe / new-multiplier beep** (`tDoABeep`).
  - **The paddle/foot-switch thread** (`tPaddleFootSwitchThreadProc`).
    Its LPT reads are gone (2026-09-13), so all it has to do is start and
    exit cleanly.
  - **DVP voice playback** -- play a `.wav` memory to its end, and stop one
    mid-message (`tDVPPlayThreadproc`).
  - **WinKeyer** -- open at startup with WINKEYER ENABLE on, key a message,
    exit (`wkOpenThreadProc`, the new entry for `wkOpen`, and
    `wkReadThreadProc`).
  - **Any CAT radio** -- polling starts, frequency and mode follow, and
    Reset Radio Ports rebuilds it (`BeginPolling`, which now receives its
    RadioObject as the thread parameter).
  - **Multi-op** -- connect to `tr4wserver`, including a retry while the
    server is down (`ConnectThread`), and **Synchronize** the server log,
    both from the Network window and with SERVER AUTO SYNCHRONIZE LOG ON
    CONNECT (`RunSyncThread`).
  - **Post / Get Scores** upload (`CreateConnectionAndSendReportToGetScores`).
  - **The NTP check at startup** (`NTPStartupCheck`).
- [ ] **The CW-memory command table** (pointer audit P1): its handler column is a
  typed procedure now and every row names its routine bare. No row changed
  its target, and the compiler checked all 81; still, run two or three
  memory commands (e.g. `SWAPRADIOS`, `BANDUP`, `CQMODE` in a function-key
  message) and confirm each does what it did.
- [ ] **MMTTY RTTY text** (pointer audit P2, defect D3): with MMTTY running,
  received characters appear in the RTTY window in Lucida Console, in
  colour, and the callsign grab still works. Three `SendMessage` addresses
  are `LPARAM` instead of `integer` -- identical on i386; on x86_64 the
  `integer` form handed RichEdit half an address (the 64-bit image is based
  at `$100000000`).

---

## Added 2026-10-15 -- THE MINIMUM OFF TIME IS THE CONTEST'S (Q60)

NY4I's answer: a break is 60 minutes in CQ WW and 30 in every other contest,
IARU HF included. `TContestBase.MinimumOffTimeMinutes` states it and
`PostUnit.CalculateTotals` reads it; the summary sheet no longer reads it from
the contest NAME. The values and the gap rule are unit-pinned
(`uTestContestUI`); the summary sheet is in no oracle.

**The main window's on-screen times are NOT affected.** Its 60-for-IARU copy
wrote a variable nothing read (the reader was inside a comment in D7 too), and
is deleted. The on-air counter is wall time since the first entry, with no
break rule at all -- so there is nothing to see change there.

- [ ] **IARU HF**: log two QSOs 45 minutes apart (edit the second QSO's time)
  and write the summary sheet. `OPERATING TIME` does NOT include the 45
  minutes. Before this change it did not either, unless a stated `CONTEST
  NAME` held `CQ-WW`.
- [ ] **CQ WW CW**: the same two QSOs -- `OPERATING TIME` DOES include the
  45 minutes. The CT1BOH window's per-band times agree with it.
- [ ] **CQ WW CW with `CONTEST NAME = MY TEST`** in the `.cfg`: still 60
  minutes (before this change, 30).

## Added 2026-10-14 -- THE EXCHANGE RULES ASK THE CONTEST (M11 S7)

Five rules the engine decided by testing the session's exchange shape are now
each contest's own answer. The answers are unit-pinned for every contest at
six stations, but the sites that USE them are entry-window paths no gate runs.
Nothing should look different:

- [ ] **Rover call, Michigan QSO Party** (out of state): type `KG1S/MON` and
  Enter with the exchange empty. The county `MON` is copied into the exchange
  and the QSO logs as a USA contact (not country G).
- [ ] **Rover call, ARRL DX CW from a non-W/VE call** (e.g. `MY CALL` DL1xx):
  the same `/county` strip happens; from a W or VE call it does NOT (the
  exchange there is power).
- [ ] **Two QTHs in one S&P entry** (Michigan, out of state): `MON WAY` logs
  exactly as it did before this change (`ReturnInSAPOpMode`'s re-entry).
- [ ] **A blank exchange** logs in BWQP, General QSO and POTA, and is refused
  (nothing logged) in, say, CQ WW CW.
- [ ] **POTA**: typing a park reference in the exchange shows its name.
- [ ] **CQ WW RTTY** with `MY STATE` set: the F3 exchange memory is
  `599 <zone> <state>`; CQ WW CW's has no state.

## Added 2026-10-14 -- THE ADIF IMPORT IS ALL OR NOTHING, AND SAYS SO

NY4I's ruling: an ADIF import is one transaction -- one record that will not
go in, and none does -- "with ample notification". `File > Import ADIF`
(`MainUnit.ImportFromADIF`) now reads the whole file, then writes it in one
transaction (`uLogStore.LogStoreAppendQSOs`). Headless `/IMPORT` is proven
(exit 2 on failure, the `qso` rows unchanged, the report in
`tr4w-early.log`); what the OPERATOR sees is not. Make a bad file by adding a
line holding only `<EOR>` after a few records of any ADIF -- a record with no
CALL, which the log refuses (`callsign` is NOT NULL).

- [x] **Import the bad file into a log that already has QSOs.** A warning
  dialog says NOTHING was imported, names the record (`record N of M (no CALL,
  no QSO_DATE)`), the reason (`NOT NULL constraint failed: qso.callsign`) and
  that the contest log is unchanged; the quick-command line reads `ADIF import
  FAILED -- nothing was imported` behind it. The log window, totals and score
  are exactly what they were. Is it unmissable, and is it clear?
  - Windows PASS 2026-11-12, SHA256 363a9b550b17: warning reviewed (record 3 of 3, no CALL, NOT NULL, unchanged); contact digest and 6-point score unchanged. Python `--case import`; [turnover/evidence](GUI_TEST_HANDOFF.md).
- [x] **Then log a QSO by hand.** It logs: a rolled-back import no longer stops
  the log (only a rollback that itself fails does -- see
  `docs/SQLITE_LOG_SCHEMA_PLAN.md` 9c). There is no second dialog saying THE
  CONTEST LOG IS NOT BEING SAVED.
  - Windows PASS in the same import case: later N0GUI stored, then two valid imports and six-record re-export. Large-file import performance remains untested.
- [ ] **Import a good file.** The quick-command line shows `N Qs imported.` as
  before, the log window fills once, and on a large file (a few thousand
  records) the wait is noticeably shorter than before -- the progress count
  every 100 records is GONE, because nothing is in the log until the end.
- [ ] **Import a file with a stray non-record line after the header** (any text
  with no `<EOR>`). It imports, and a warning names how many lines were
  skipped. Those lines were always dropped; now the operator is told.

---

## Added 2026-10-14 -- WSJT-X MESSAGES ARE EVALUATED ON THE MAIN THREAD

`uWSJTX` ran the dupe and new-multiplier test for a CQ decode on Indy's UDP
listener thread, racing the main thread's sheet and `ActiveContest`. The
evaluation and the `HighlightCall` reply now run on the main thread, queued by
the listener. The unit tests pin the hand-off; only a live WSJT-X proves the
colours still land. The server's destructor also runs now (it had been hidden
from `Free` for as long as the unit existed), so the shutdown path is new.

- [ ] **Run WSJT-X FT8 against TR4W in a digital contest with a few logged QSOs.**
  A CQ decode from a station already worked on that band is coloured as a dupe
  in the WSJT-X decode list; a new multiplier (call or grid) is coloured as a
  mult; an ordinary station is not coloured.
- [ ] **Log a QSO from WSJT-X while decodes are arriving** and confirm the next
  decode of that station turns dupe-red. (The sheet is read after the QSO is
  logged because both are now on the main thread's queue order.)
- [ ] **Turn WSJT-X off and on in Preferences, then exit TR4W** with WSJT-X
  still sending. No crash, nothing in `tr4w.log` from `[uWSJTX]` at Error level.
- [ ] **Look for `called off the main thread` from `[uWSJTX]` in `tr4w.log`.**
  It should never appear.

The STATUS, CLEAR and LOGGED-ADIF messages followed (same day), so a QSO WSJT-X
logs is now parsed, checked and LOGGED on the main thread, in arrival order with
everything else WSJT-X sent. The unit tests pin the marshalling for all four
kinds and cannot log a QSO (no booted contest):

- [ ] **Log a QSO in WSJT-X (FT8, a contest that accepts it).** TR4W logs it
  EXACTLY ONCE, with the right call, band, mode, and exchange (grid or state as
  the contest wants), and the log window, score and rate update.
- [ ] **Work two stations back to back while decodes are scrolling.** Each QSO
  is logged once and in order; the call window does not show the previous
  station's call or lose the next one (the clear after QSO 1 must land BEFORE
  QSO 2's call is placed).
- [ ] **While WSJT-X is calling a station,** that call appears in the call
  window and its grid in the station display; stepping the dial with no radio
  defined still follows the band.
- [ ] **Log a QSO from WSJT-X and, at the same moment, type one yourself.** Both
  are logged, neither is lost or doubled.
- [ ] **Disable WSJT-X in Preferences right after WSJT-X logs a QSO, and the QSO
  must be in the log.** Stop logs any QSO still queued, in order, before it lets
  go. Do the same by quitting TR4W immediately after a WSJT-X QSO (the exit path
  stops the server before the log store closes). A line in `tr4w.log` reading
  `LOST QSO` is a failure of this fix: report it with the ADIF text it carries.

NOT CHANGED, AND RECORDED: the WSJT-X TCP command handler
(`IdTCPServer1Execute`) still runs on Indy's TCP thread. It reads the radio
status record unsynchronised and writes `Settings.Ptt.ViaCommands`. It is
request/response against a roughly one-second WSJT-X deadline, and CmdTX / CmdRX
are PTT, so queuing it to the main thread is the wrong fix; the assessment is in
a comment above the procedure. It belongs with the radio-status snapshot work.

## Added 2026-10-14 -- COUNTY-LINE IMPORT ASKS THE CLASS (M10 S7)

`MainUnit`'s ADIF import clears the dupe flag on a repeat of (call, band, mode)
with a different QTH when the contest's CLASS allows a county line. That
changed for six parties, and `ceClearDupeSheet` is set inside the import
routine, which no unit test reaches:

- [ ] **Import a real Michigan QSO Party ADIF holding a repeat** (same call,
  band and mode, a DIFFERENT county). Since Q118 (`4c5c0a6b`, kept in
  `91d6bc34`) a state-party QSO whose received county differs is NOT a dupe --
  live and on the post-import rescore -- so the repeat is NOT flagged. A
  repeat from the SAME county IS flagged.
- [ ] **Import a county-line ADIF for one of Arizona, BC, Virginia, the Salmon
  Run or New York** (same call/band/mode, two counties). The second contact is
  now NOT flagged as a dupe; it used to be.

## Added 2026-10-14 -- SEVEN CONTEST SETTINGS RETIRED (M10 S2, NY4I's Q4)

`QSO POINT METHOD`, `EXCHANGE RECEIVED`, `INITIAL EXCHANGE`, `DOMESTIC
MULTIPLIER`, `DX MULTIPLIER`, `PREFIX MULTIPLIER` and `ZONE MULTIPLIER` are
names in `uCFG.RETIRED_COMMANDS` now: accepted, reported once per name per
session, no effect. They are gone from Preferences. Unit tests pin the read,
the capture and the no-modal path; the corpus never captures, so **an
interactive open and close of an old log is what no gate runs**:

- [ ] **Open a contest log written before 2026-10-01** (any corpus `log.db`
  copied somewhere writable will do). `tr4w.log` carries ONE line
  `[LogStore] 7 stored contest setting(s) are retired commands -- ...`
  naming each with its value, and **no** "invalid statement" dialog. Close
  it cleanly, reopen it: that line is gone, because the close deleted the
  seven rows.
- [ ] **A contest `.cfg` that still says `QSO POINT METHOD = ...`** (or any of
  the seven) loads with no dialog and one
  `[Config] QSO POINT METHOD = ... is a withdrawn command` line, once, however
  many times the file is read in the session. The contest scores by its class.
- [ ] **Preferences, Contest page:** the seven rows are gone, and nothing else
  on the page moved or lost its caption.

## Added 2026-10-14 -- IN7QPNE JUDGES EACH QSO BY ITS PARTY (design 7.14, 8.2r)

IN7QPNE is no longer one merged rule: `uContestIN7QPNE` hands each QSO to the
Indiana, 7QP, NEQP or Delaware class, by the worked station's county. Unit
tests pin the routing and each party's points; **no real IN7QPNE session has
been logged with it**, and the contest matrix record changes by design. To
exercise, log a short session from an IN7QPNE `.cfg`:

- [ ] **Outside all four areas** (`MY STATE` e.g. KS): an Indiana county scores
  2 on any mode; a 7QP county 3 CW / 2 phone; a New England county 2 CW /
  1 phone; a Delaware county 20 CW / 10 phone, and **0 on 30, 17 or 12 m**.
  A station sending a state or DX is refused with "Out of state: work IN,
  7th area, NE or DE stations only" (only if the exchange lets you type one).
- [ ] **Inside one** (`MY STATE` a county, e.g. `INADA` or `KDE`): a station in
  another party scores by THAT party's rules (a DE entrant working an
  Arizona county: 7QP's 3 on CW); a state, province or DX station scores by
  your own party's (a DE entrant: 2 CW, 1 phone).
- [ ] **Multipliers**: a Delaware county worked on 30 m earns none; an Indiana
  entrant's DX contact -- see Q84.
- [ ] **The score shown** is points x multipliers over the whole log: no
  sponsor's score (Q77). Check it is not mistaken for one party's.
- [ ] **Cabrillo**: `CONTEST: IN7QPNE-QSO-PARTY`, one file for all four sponsors.
- [ ] **No score posting**: Post Scores is greyed; with `HAMSCORE ENABLE` on, the
  HamScore window's status reads "Score posting is not permitted for this
  contest" and nothing is sent. (WRTC now behaves the same -- Q83.)

---

## Added 2026-10-14 -- THE DELAWARE QSO PARTY IS A NEW CONTEST

`DELAWAREQSOPARTY` is a new contest type with its own class
(`uContestDelawareQP`, design 8.2q). Unit tests pin the class; **nothing
automated types a Delaware exchange or loads its `.dom` files**, and the
contest matrix shows it unfrozen. To exercise, create it from the New Contest
dialog (the template `.cfg` was deleted 2026-10-15):

- [ ] **In-state** (`MY STATE` a county: NDE, KDE or SDE): states, provinces and
  DX countries are multipliers **per band**; working another DE county counts
  the ONE multiplier "Delaware". Points CW 2, digital 2, phone 1.
- [ ] **Out-of-state** (`MY STATE` e.g. PA): NDE, KDE and SDE are the only
  multipliers, per band; a non-DE station is refused with "Out of state: work
  DE stations only". Points CW 20, digital 20, phone 10.
- [ ] **Bands**: a QSO on 30, 17 or 12 m is logged and scores 0; 6 m and 2 m score.
- [ ] **Score**: CATEGORY-POWER LOW doubles, QRP triples, and 50 is added.
- [ ] **Cabrillo**: `CONTEST: DE-QSO-PARTY`, an FT8 QSO's mode is `RY`, and the
  file is refused until the summary window has a LOCATION.

---

## Added 2026-10-13 -- A STATION FACT CHOSEN AT NEW CONTEST IS THAT CONTEST'S ONLY (design 7.12)

What the New Contest dialog asks for, such as MY ZONE, MY STATE, MY SECTION
and MY FD CLASS, is now **this contest's override**. It is stored in the
log. It is **never** written into the station's settings. Before this
change, the next settings save carried it into `settings\tr4w.json`. A save
happens on any Preferences edit or on the insert-mode toggle. Unit tests pin
the rule; only a run shows the dialog and the windows agree.

Before you start, note the station's **MY ZONE** and **MY STATE** in
Preferences > Station (zone 5 and FL here).

- [ ] **New Contest > European HFC.** Its row is labelled `MY ZONE`, because
  that contest sends the year licensed in the zone's place. Enter `3`.
  OK. The CQ message (F1/F3) sends `599 3`.
- [ ] **During that contest, Preferences > Station > MY ZONE still shows the
  station's zone (5).** Change something harmless on another page and
  save, or toggle INSERT. Close TR4W. Open `settings\tr4w.json`:
  `"Zone"` is still `"5"`.
- [ ] **Log one QSO, close, and reopen the European HFC log.** Export
  Cabrillo. The sent column carries `3`, because the log carries the
  override. Also look at what F1/F3 send after the reopen. The contest
  is set up before the log's rows are applied (Q68), so a message built
  at set-up may show the station's 5. Note which one you see.
- [ ] **New Contest > CQ WW (any mode).** Its exchange sends the
  **station's** zone (5), not 3. That is NY4I's case: zone 3 was
  for that one contest.
- [ ] **New Contest > CQ WW RTTY.** Its row is MY STATE; enter `UT`. The CQ
  exchange is `599 5 UT`, the same text it always built. In Preferences,
  MY STATE is still `FL`.
- [ ] **During the European HFC contest, change MY ZONE in Preferences to
  4.** The contest still sends `599 3`, because its override wins for
  that contest. Preferences does not say so; that is Q66. A later new CQ
  WW contest sends 4.

---

## Added 2026-10-13 -- POTA IS A CONTEST CLASS. LOG AN ACTIVATION.

NY4I ruled design Q6; `TContestPOTA` now owns everything POTA did through
shared code (`CONTEST_OWNERSHIP_DESIGN.md` §8.2o). **Nothing below should look
different** except the one line marked. The contest matrix proved set-up,
scoring and export unchanged -- but its QSOs carry **no park**, so the park,
n-fer and state/grid branches are proven only by `uTestContestPOTA`, which
cannot press a key. One live activation covers all of it.

- [ ] **New Contest**: the drop-down line now reads *"Parks on the Air(r)
  Logging"* -- **a deliberate change** (it said *"POTA"*; design Q64). Choose
  it: the box reads *"Activator"*; tick it -- the MY PARK row with the
  comment *"Enter your POTA Park Reference Designator (WITH DASH e.g.
  K-1234)"*; enter `US-0663`, OK. The log opens as POTA.
- [ ] **Set-up**: CW F1 is `CQ^POTA \ \ `, F2 `CQ^POTA CQ^POTA \ \ FD`, the
  QSL message `73 \ EE`; WARC bands step; working the same call twice is
  allowed (no dupe warning). The **Download POTA Parks** and **Repeat POTA
  Parks (2nd Op)** menu rows are **visible**; open any other contest and
  both are **hidden**.
- [ ] **Park entry**: type a call and `57 US-1234`; the park's NAME shows as
  you type (with the park list loaded) and the QSO logs with QTH
  `US-1234`. Abbreviations still normalise -- `1274` becomes `US-1274`
  from MY PARK.
- [ ] **The n-fer**: `57 US-1234 US-5678 US-9012` logs **one** row with the
  three parks (issue 399, 2026-12-21; it was a row per park). Then **Repeat
  POTA Parks (2nd Op)** pre-fills the three parks for a new call.
- [ ] **A hunter not in a park**: `57 PA` logs with the state; `57 FN31` with
  the grid; a bare call with an empty exchange still logs.
- [ ] **ADIF export** (File > Export ADIF), **with the POTA park list
  loaded** (Download POTA Parks): every record has `<MY_SIG:4>POTA`,
  `MY_SIG_INFO` and `MY_POTA_REF` = MY PARK, `MY_DXCC` (and `MY_STATE`
  for a single-subdivision park) from MY PARK's row in the list -- a park
  not in the list writes `MY_DXCC` from its reference's prefix where that
  names one entity (US-, CA-, DE-, AU-, JP- ...), no `MY_STATE`, and warns
  once -- and **no
  `CONTEST_ID`**. A park QSO: `SRX_STRING`, `SIG`, `SIG_INFO` and
  `POTA_REF` = the park, or the comma list of an n-fer. **`DXCC` is the
  WORKED CALL's country** (Q62, `d6dd0208`), never the shape of what it
  sent: a W hunter sending `PA` writes `<DXCC:3>291` and `<STATE:2>PA`; a
  VE3 hunter writes `<DXCC:1>1`; `NY4I/VE7` is Canada. A grid QSO:
  `<GRIDSQUARE:4>FN31`. No exchange field the POTA class does not declare
  (`df4f028a`) -- no PRECEDENCE, CHECK, TEN_TEN, AGE or NAME.
- [ ] **ADIF import**: re-import that file into a new POTA log; the parks come
  back as each QSO's QTH, and a record carrying only `SIG=POTA` and
  `SIG_INFO` (as another logger writes it) reads its park from there.

---

## Added 2026-10-02 -- THE NEW CONTEST DROP-DOWN SHOWS DISPLAY NAMES, AND CATEGORY-POWER IS ONE VALUE (M9b)

The UI itself (`CONTEST_OWNERSHIP_DESIGN.md` §8.2n). `uTestContestUI` pins the
list the drop-down is built from and the power decision; **nothing sees the
windows**. The first two groups are DELIBERATE changes; the rest should look
exactly as before.

- [ ] **The New Contest drop-down** (`uNewContestForm.FillContests`,
  `uContestChoices`):
  - it lists **display names**, sorted by them -- *"ARRL Inter. DX Contest,
    CW"*, *"CQ Worldwide DX Contest, SSB"*, *"General QSO/DX Logging"* -- and
    a contest with no human name yet still shows its token (design Q53;
    Batch A, `fba681fa`, named more of them);
  - **WRTC** reads *"World Radiosport Team Championship"* and **IARU-HF**
    reads *"IARU HF World Championship"*, both bare -- no brackets on either,
    since WRTC took its own name (NY4I, 2026-10-16, design Q58);
  - the **last two lines** are *"Locust QSO Party (inactive)"* and
    *"SA-SPRINT (inactive)"*, after every active contest;
  - choose a contest and press OK: **the log's file name and the contest that
    opens are what they were** (the file is still named by the token, e.g.
    `CQ-WW-CW`, not the display name). Check one QSO party, Field Day and
    General QSO;
  - **type-ahead**: the list is a drop-down list -- typing a letter should jump
    to display names starting with it;
  - **long names**: a 30-plus-character name (*"RAEM Ernst Krenkel Memorial
    Contest"*) -- is it readable in the closed combo and the open list, or
    clipped? Widen the dialog: the combo is right-anchored and should grow;
  - the prompts per contest (M9a's list below) are unchanged.
- [ ] **CATEGORY-POWER is one value** (`uCabrilloSummaryForm.CommitCategoryPower`,
  design 7.6):
  - open a contest with a few QSOs, power HIGH. Start the **Cabrillo** export
    (its station-information window opens), choose **QRP**, OK: a Cabrillo
    file is written whose
    header says **CATEGORY-POWER: QRP** and whose **CLAIMED-SCORE** is the QRP
    score -- Winter Field Day (power factor), Idaho (QRP points) or Stew Perry
    show the difference; a plain contest's score does not move;
  - the main window's notice strip shows *"CATEGORY-POWER is now QRP -- the
    scoring category changed and the log was rescored."* and the score display
    updates **without** using Tools > Rescore;
  - reopen it (Tools > Edit Cabrillo Summary...): the row shows QRP. Choose
    LOW and OK -- no file is written (no export), but the notice shows and the
    score moves. Close it **without** changing it --
    no notice, no rescore (re-saving the same power does nothing);
  - **Cancel** and the window's close button save it too (every exit has always
    saved the summary);
  - a **brand-new contest** (no QSOs): choosing a power in the New Contest
    dialog, or later in the summary, shows **no** notice;
  - restart TR4W and reopen the log: the power is the one chosen last.
  - **headless /EXPORT**: a log whose `.cfg` says LOW now writes
    `CATEGORY-POWER: LOW` in the Cabrillo header (the golden corpus's
    `arrl_digi` and `winter_fd` sets did write HIGH, from the header store's
    copy; the corpus compares only QSO lines and CLAIMED-SCORE, so it cannot
    see this).
- [ ] **Call entry, General QSO** (`ShowsContestStatus`): in a General QSO log,
  typing a call shows **no** multiplier/QSO status, station information or
  possible calls, as before; in any contest they show as before.
- [ ] **Band up/down, General QSO** (`BandStepIncludesWARC`): steps onto 30, 17 and
  12 m (with WARC enabled); a contest skips them, as before.
- [ ] **The summary sheet's ten-date warning** (`MaximumContestDates`): a contest
  log spanning more than ten dates warns; General QSO never does -- as before.
- [ ] **The FOC Marathon log** (`PowerFieldIsFOCNumber`): the member number shows
  under **FOC#**, and there is no PWR column; any contest with a power exchange
  shows PWR as before.
- [ ] **WAG** (`CallEntryFrequencyWarning`): with the radio at 3.675 MHz, typing a
  call shows *"Warning: Out of WAG allowed frequency range"*; at 7.080 MHz
  exactly it does **not** (between two windows, as before); in any other
  contest no warning.

## Added 2026-10-02 -- THE DIALOG, THE TOTALS, THE REPORTS AND HAMSCORE ASK THE CONTEST (M9a)

What each contest shows and reports moved onto its class as data the UI renders
(`CONTEST_OWNERSHIP_DESIGN.md` §8.2m). **Every item below should look exactly
as it did before** -- the change is where the answer comes from, not the answer.
`uTestContestDisplay` pins the data; **nothing sees the windows or the files
below but the golden corpus's Cabrillo header** (Winter Field Day, General QSO).
One deliberate change is listed last.

- [ ] **The New Contest dialog** (`uNewContest` renders
  `TContestBase.DescribeNewContestPrompts`; its two 240-line `case`s are gone).
  Choose, and check the rows, their labels, the comment and the "I am in" box:
  - a state QSO party (Florida): one MY STATE row, comment *"Enter your county
    if you are in FL state ..."*; **7QP** says *"7th area"*; **Minnesota** adds a
    MY NAME row after it; **British Columbia** shows only its VE7 district
    comment;
  - **NAQP CW**: MY STATE (comment *name and state*) then MY NAME; **CWops**:
    MY NAME first, then MY STATE -- the order is the point;
  - **Sweepstakes**: MY PREC (comment), MY CHECK, MY SECTION; **ARRL Field
    Day**: MY FD CLASS, MY SECTION;
  - **Russian DX**: the box reads *"I am in Russia"*; tick it -- MY STATE row,
    comment *"Enter your oblast ID:"*; untick -- the rows clear;
  - **IOTA**: the box reads *"Island station"* (its own caption, not "I am in");
    **WW PMC**: *"I am in PMC"*;
  - the three still named in the dialog: **POTA** (box *"Activator"*, tick for
    MY PARK -- its class's since 2026-10-13, checked in the POTA item above),
    **RSGB 1.8 MHz** (*"I am in UK"*, tick for the district), the
    **UA4W Championship** (MY QTH, the RDA/grid comment);
  - **IN7QPNE** (its composite class since 2026-10-14; the base's prompt): the county-or-state comment naming *IN7QPNE*.
    OK must still enable only when every offered row is filled.
- [ ] **The totals window** (`uTotal` reads `TotalsDisplay`): **IARU** labels the
  domestic row *HQ Mults* (by mode: *CW HQ* / *Ph HQ*); **Russian DX** and
  **RU3AX** *Oblasts*; **OZCHR teams** (QSO by mode, CW and phone both worked)
  shows *CW: nn%* / *PH: nn%* in place of the per-mode QSO rows. Every other
  contest *Dom Mults*, *CW Dom*, *Ph Dom* as before.
- [ ] **The summary sheet** (PostUnit reads `SummarySheet`): **Winter Field Day**'s
  multiplier columns show 1 per band/mode row and the row count on the total
  line; **ARRL Field Day**'s claimed score is the QSO point total, one column
  further in; every other contest states `Claimed Score = <score>`.
- [ ] **The hour-by-hour report** (`ReportsRunningScore`): no SCORE column for the
  Cup RF CW/SSB, Ural Cup, Ukraine Championship, RF Championship CW/SSB and
  RU3AX; every other contest keeps it.
- [ ] **The Cabrillo header**: ARRL 10 and Winter Field Day still refuse to start
  without a LOCATION (`TC_LOCATIONFIELDEMPTY`); Winter Field Day's
  `ARRL-SECTION:` and `X-EXCHANGE:` lines still precede `LOCATION:`; General
  QSO's `CONTEST:` is the title, else the contest name.
- [ ] **HamScore / the UDP contact broadcast / the log's `exchange_sent`**
  (`uExchangeBuilder` asks `CanonicalReceived/SentExchange`): with HamScore on,
  log one QSO each in **CQ WW** (`599 5`), **ARRL DX** from a W and from a DX
  station (`599 CT` / `599 100`), **NAQP** (`JOE CT`), **CW Open** (`123 JOE`),
  **RTC** (`123 EM17` received, `7 EM17` sent -- no RST either way) and **Field
  Day** (`2A CT`); every other contest sends the exchange as typed.
- [ ] **WRTC**: the master-file, Telnet and post-scores menu rows are greyed, the
  three windows do not open, and Super Check Partial shows nothing -- now from
  `PermittedOperatingAids`. The **WAE** runnings still offer the QTC menu; every
  other contest greys it.
- [ ] **Score posting XML** (UDP score broadcast, Q109, `a5afe844`; **rows
  changed 2026-11-02**): the local UDP `dynamicresults` carries the same rows as
  the HamScore post -- ONE row per band in the all-modes column (`mode="ALL"`)
  for the QSOs, the points and each multiplier, then ONE `total`/`ALL`
  summary; no per-mode rows and no total per mode (CW 5 on 20 m and PH 3 on
  15 m reads 20 ALL 5 / 15 ALL 3 / total ALL 8). A multiplier is typed by the
  contest: `state`, `country`, `zone`, `prefix`, and `gridsquare` for a grid
  contest (RTC, the VHF contests). **WRTC posts its HQ and country multipliers**
  on every band row and the total (Q55). Check with a real N1MM-format score
  listener, if you have one, that it reads the all-modes rows.
- [ ] **THE ONE DELIBERATE CHANGE -- design 7.11, MY STATE IS NEVER WRITTEN BY A
  CONTEST.** As a **K or DL station**, open **Canada Day** (or Canada Winter,
  Russian DX, RU3AX) or the **Cup RF**: the CW messages, the `&` macro, the
  Cabrillo and ADIF sent columns and HamScore send what they always did (no
  state; the grid for the Cup RF) -- **but Preferences' MY STATE still shows
  YOUR state**, and after exiting and opening another contest MY STATE is what
  you set, not blank or a grid. Before M9a the contest wrote its value into MY
  STATE and a save carried it out. A MY STATE edit made mid-session no longer
  reaches those contests' sent exchange (the contest's rule stands for the
  session; design Q56).

---

## Added 2026-10-02 -- OFF-BAND QSOs LEAVE THE DUPE SHEET AND THE NEED-MULT HINTS (M8)

Multipliers and dupes became contest-declared rules over the shared sheet
(`CONTEST_OWNERSHIP_DESIGN.md` §8.2l), and NY4I's off-band ruling (§7.4,
*"off-band should not impact need multiplier. It is really a one-off with no
impact on the contest at all"*) now reaches the dupe sheet and the hints.
**Only the Idaho QSO Party states its bands today**, so only Idaho can move;
every other contest credits every band and is unchanged by construction. The
unit tests pin the logic; **nothing sees the windows**. Open an Idaho log
(160/80/40/20/15/10 m only) and work one station on 20 m CW, then the same
station on 30 m CW:

- [ ] **Dupes**: the 30 m QSO is **not** shown or logged as a dupe, and a second
  30 m QSO with it is not either. A 20 m repeat still is.
- [ ] **Displays that read the dupe sheet** -- a deliberate consequence, Q51:
  the 30 m dupe sheet does not list the station, and the Stations window
  shows no `+` for an off-band band it shows (6 m and up, in its VHF view).
  The possible-calls strip does not mark it a dupe on 30 m.
- [ ] **Need-multiplier hints** on 30 m: typing a DX call that is a needed
  country on 20 m shows **no** "new multiplier" indicator, the mult-needs
  strip shows no off-band band as needed, and the band map does not flag a
  30 m spot as a multiplier.
- [ ] **A defect that went with it**: in Idaho (multipliers not counted per
  band) typing a county the log does not have now shows it **needed** while
  on an Idaho band -- before M8 the county strip said "not needed" for every
  county, always.
- [ ] **Everything else is as before** -- the score, the multiplier counts and
  the Cabrillo `CLAIMED-SCORE` (the golden corpus and the contest matrix
  hold those).

---

## Added 2026-10-02 -- EACH CONTEST OWNS ITS FINAL SCORE (M6), AND THREE BONUSES ARE NEW

The final score moved onto the contest classes (`TContestBase.FinalScore` =
`CombineScore` + `BonusPoints`), and `LogEdit.TotalScore` -- what the score
display, the summary sheet, Cabrillo `CLAIMED-SCORE`, the XML report and the
posting clients read -- asks it. The golden corpus and the matrix's `totals`
section prove the formulas did not move; **no gate sees the score ON SCREEN,
and none sees a bonus pay**: the matrix's synthetic QSOs trigger none of them,
so `uTestContestTotals` is their only proof. To exercise, watching the main
window's score after each QSO and the `CLAIMED-SCORE` of an exported Cabrillo:

- [ ] **North Carolina, the Rarest-of-NC sweep (NEW)**: log stations in four of
  CAB, GRM, VAN, MAC, DAV, CUR, PAM, ALL, PER, CAS -- no bonus; the fifth adds
  **500 once**, after the multiplication (the score is points x mults + 500).
  A sixth county adds nothing more.
- [ ] **Salmon Run, W7DX (NEW)**: CATEGORY-MODE MIXED -- a W7DX CW contact adds
  500, a W7DX phone contact another 500, a second CW band nothing. Set
  CATEGORY-MODE CW and the phone contact stops paying (the score drops 500).
  **An operator who never chose a CATEGORY-MODE is a CW entry** -- that is the
  setting's default and what the Cabrillo header says.
- [ ] **Idaho, the dormant county (NEW; one table per contest YEAR since Q35,
  `b6e7d19b`)**: the year comes from the LOG -- today its QSO dates -- and
  only 2026 has a table. In a log dated 2026, an in-state station with MY
  STATE `BUT` (Butte) -- nine valid QSOs, no bonus; the tenth adds **1000**.
  `ADM` pays 500; `ADA` and `WAS` are not in the 2026 table and pay nothing.
  A dupe or a 30 m QSO is not a valid QSO. A log dated another year pays no
  county bonus, and `tr4w.log` carries one error naming the year.
- [ ] **The moved formulas -- spot-check one each against a hand calculation**:
  WAE (weighted multipliers, QTCs as points), Winter Field Day (band-modes x
  points x 2 for LOW / 5 for QRP), RF Cup / ALRS / RF Championship / Ukraine
  Championship / OZHCR (points PLUS 100 / 300 / 50 / 10 / 1000 per
  multiplier), Ural Cup (prefixes are 10 points each, after the
  multiplication).
- [ ] **A score-posting client** (HamScore / getscores.org) posts the score the
  main window shows -- off the main thread it now reads the last score the
  window computed.

---

## Added 2026-10-02 -- EACH CONTEST PARSES ITS OWN EXCHANGE (M5b), AND TWO NEW REFUSALS

Exchange parsing moved onto the contest classes
(`TContestBase.ParseReceivedExchange`). The contest matrix types 66 exchanges
through `ParametersOkay` for every contest and proved nothing else moved; **no
gate types into the real window**, so nothing has seen a refusal's message on
screen or a valid exchange log from the entry fields. To exercise:

- [ ] **Sweepstakes, no precedence** (NY4I, design 7.10): type `123 99 CT` and
  Enter -- NOT logged, and the notice line says `Missing precedence (Q A B U M S)`.
  It used to refuse silently. `123 A 99 CT` logs as before.
- [ ] **A QSO party, out-of-state station** (NY4I, design 7.10) -- Florida, MY
  STATE `KS`: a DX station `DL1ABC` with `599 DL` is NOT logged and the notice
  says `Out of state: work FL stations only`; a Florida county logs. With MY
  STATE a Florida county (in state), the DX station logs.
- [ ] **NC QSO Party**: out of state, `599 GA` from `K4ABC` is now refused (an
  improper domestic QTH -- `nc_cty.dom` is the hundred counties); a county logs.
  A VE station with MY STATE `ON` is now OUT of state for NC. In state, states,
  provinces, DC and DX are still accepted.
- [ ] **Field Day DX**: log `DL1ABC` with `1D` (or `1D DX`), export ADIF -- the
  record carries `CLASS 1D`, `SRX_STRING 1D DX`, and no `ARRL_SECT`. Import that
  file back: the QSO's QTH is DX and it is NOT a section.
- [ ] **Unchanged, but moved -- spot-check one each**: RAC Canada Day `VE0ABC 599 123`
  logs a serial; PCC `599 GR` a QTH and `599 123` a serial; IARU `ARRL` alone
  logs with the station's zone filled; UK/EI `G3ABC` with only `123` is refused
  `Invalid Entry`; SAC with `UA3ABC` in the call window clears the entry; LABRE
  `PY2ABC 599 SP` logs SP as the state.
- [ ] **CQ WW RTTY `599 14` from a DX station** now answers the same every time --
  REFUSED, by the shape's own later test of a first word over two characters.
  The fields it left behind used to differ run to run (an uninitialised word
  handed to `ValidRST`, also in D7). Whether `RST zone` should log at all for
  CQ WW RTTY is a question, not a regression: it never did reliably.

---

## Added 2026-10-01 -- NIGHT-TIME RULES READ THE QSO'S TIME, NOT THE CLOCK

Croatian (23:00-04:59 UTC adds 2 points; it doubled until 2026-12-20) and
UK/EI (01:00-04:59 UTC for a UK/EI station) used to read the PC's clock at SCORING time, so a rescore at night
doubled daytime QSOs. Both now read `ContestExchange.tSysTime`, and live entry
(`MainUnit.ParametersOkay`) stamps the QSO's time BEFORE scoring it -- without
that, a fresh record scored as hour 00, inside both windows. Unit tests pin
the rules; nothing automated drives live entry. To exercise:

- [ ] Log a Croatian QSO by day and one at night (or with the clock set): day
  points by day, 2 more at night.
- [ ] Rescore a Croatian log made before 2026-12-20, from a station outside
  9A: countries appear as multipliers per band and mode, and the score moves.
- [ ] Rescore the log at the other time of day: points do NOT change.
- [ ] Same for UK/EI from a G station.

---

## Added 2026-10-01 -- THE IDAHO QSO PARTY HAS ITS OWN CONTEST

`IDAHOQSOPARTY` is a new contest type with its own class (`uContestIdahoQP`); the
template `Idaho QSO Party.cfg` no longer borrowed `CONTEST = NEQP` (and was deleted
2026-10-15; create the contest from the New Contest dialog). Unit tests pin
the class; **nothing automated types an Idaho exchange**, and the multiplier
lists come from `.dom` files no gate loads. To exercise:

- [ ] **In-state** (`MY STATE` an Idaho county, e.g. ADA): states, Canadian
  provinces and DX countries are multipliers, and every Idaho county counts as
  the ONE multiplier "Idaho". Before this change in-state got the 44 counties
  and no states or provinces at all -- `IDAHO.DOM` wrote `INCLUDE S50.DOM`
  without the word `FILE`, which `logdom` silently skips.
- [ ] **Out-of-state**: each of the 44 counties is its own multiplier; nothing else.
- [ ] **Points**: CW 2, phone 1, digital 2, FM 1 -- the old `.cfg` scored CW 4 and
  phone 2 through the rotated spelling table.
- [ ] **County line**: a third county in one exchange is refused; two are accepted.
- [ ] **Export**: Cabrillo `CONTEST: ID-QSO-PARTY`, ADIF `CONTEST_ID` `ID-QSO-PARTY`.

---

## Added 2026-09-11 -- WHAT NY4I'S "WERE THEY REFERENCED?" QUESTION FOUND

He asked whether each deleted `csRem` row had been checked for references. It
had not been, individually -- the argument was structural (a `csRem` row
returned True and exited BEFORE applying, so it could not affect what any code
read). That argument holds, and `uCFG.pas:2096` is the code that proves it.

**But the search he asked for found a real defect next to them, and a second
one underneath.** Doing the check was worth it; the reasoning was not a
substitute.

### FIXED -- Preferences read blank and then saved the blank

Seven hand-wired controls in `uPrefsForm` reach their setting by command NAME:
external logger address / enabled / port, MMTTY engine, radio TCP server port,
spot collector enabled, YCCC SO2R enable. They read through
`CFGCommandValueAsString` and write through `SetCFGCommandValue`.

All seven had moved to `uSettingsModel`. The WRITE path resolved the name; the
READ path did not, and returned `''`. So the panel showed unchecked or empty
whatever the setting actually was, and OK stored what the control was showing.

**Broken since 2026-09-10, not by the row deletions** -- those rows had been
stubs with `crAddress: nil` since then, so the read was already failing.

Fixed, with a test that was verified to FAIL without the fix. **Worth checking
on the bench anyway**: open Preferences, confirm the external logger and spot
collector checkboxes show the state the program is actually in, press OK, and
confirm they are unchanged afterwards.

### ALSO OBSERVED -- the external logger port is read once at startup

`uProgramMain:1682` copies `Settings.ExternalLogger.Port` into the logger
object when it is created. Changing the port in Preferences mid-session
updates the setting but not the running object. That predates this work (the
global was read once too) and is not a regression; it is worth knowing before
anyone reports "changing the port does nothing".

---

## Added 2026-09-11 (overnight) -- 122 CONFIG ROWS GONE, AND THE RULINGS THAT WERE OWED

Six commits moved 122 rows out of `CFGCA` (508 -> 386). Everything below is
green on this machine -- FullBuild, 24,787 unit tests, the corpus at
24/0/2 -- and **none of it proves a radio keys or a band map redraws**, which
is what this queue is for.

### To exercise on the bench

1. **The band map filters, from BOTH directions.** The eight display filters
   (all bands, all modes, dupes, CQ, mults-only, SO2R, call-window, GHz) are
   properties now and their SETTER asks for the repaint. Previously a config
   file repainted and a menu toggle only worked because the window remembered
   to ask.

   - toggle each from the band map's own context menu, and with B / M / D
   - then change one from Preferences and confirm the map redraws WITHOUT
     reopening it -- that half is the new behaviour
   - and from a second position over multi-op, which never repainted before

2. **HF / VHF / WARC band enables.** These are not display filters: they also
   refuse a band change. Confirm a WARC band is still refused with WARC off,
   and that selecting a contest still sets them (five contests in `fcontest`
   assign them).

3. **PTT, on real hardware, and this is the one that matters.** Five settings
   moved off the `Config` record: PTT ENABLE, PTT LOCKOUT, PTT TURN ON DELAY,
   PTT VIA COMMANDS, NO POLL DURING PTT. The defaults are pinned by a test,
   but **nothing here can prove the transmitter keys**. `PTT TURN ON DELAY`
   defaults to 15 ms and is what stops CW starting before an amplifier is
   keyed.

4. **The paddle**, through a WinKeyer or a YCCC box -- the LPT paddle input
   is gone (2026-09-13): SWAP PADDLES, PADDLE SPEED (0 = follow the keyboard
   speed), PADDLE PTT HOLD COUNT (13 dit counts -- a 0 here is hot switching
   on an amplifier), and PADDLE MONITOR TONE, the paddle sidetone -- KEPT by
   NY4I's ruling below.

5. **An OLD config file.** 98 `csRem` rows were deleted and 91 withdrawn
   command NAMES replace them. Open a `tr4w.ini` or contest `.cfg` from 4.x
   that names a withdrawn feature and confirm **no "invalid statement in
   config file" dialog** appears. That dialog is the entire reason those
   hollow rows existed.

6. **Band map item height / width / size** now refuse an out-of-range value
   rather than accepting it. They still say "restart required", which is real:
   the grid geometry is computed once.

### The ruling recorded

- [ ] **`PADDLE MONITOR TONE` -- RULED 2026-10-18 (NY4I): *"Keep it."*** The
  setting stays. Its check is bench item 4 above: the WinKeyer / YCCC paddle
  sidetone, now that the LPT paddle is gone.

### One thing NOT done on purpose

`Config.DVKPath` and `Config.DVKRecorder` are `FileNameType` buffers read
through `GetRealPath(Path, FileName, AddFolder: PAnsiChar): PAnsiChar`. Making
them `string` properties is right and is what took two `PChar`s out of the tree
when `MMTTY ENGINE` moved -- but it means converting `GetRealPath` and its
seven callers, which is the `PChar` audit, not a settings batch. Casting at the
call sites instead would ADD `PChar`s.

---

## Added 2026-09-10 (overnight) -- MULTI-OP: SETTINGS SYNC, AND A SERIAL RADIO ON WINDOWS

The first item needs TWO POSITIONS AND A SERVER, which is the one shape
of test nothing here can stand in for.

### 1. A SETTING CHANGED AT ONE POSITION SHOULD NOW REACH THE OTHER

**This was BROKEN and nobody knew** (`41229eec`). Nothing in this build filled a
`TParameterToNetwork` or put one on the wire; the record was declared, never
used, and its message id was never set -- and `tr4wserver` discards a message
with the wrong id without a word.

**The RECEIVE side survived**, which is why it lasted: TR4W has been obeying its
peers while telling them nothing, so a two-position station drifts in ONE
DIRECTION ONLY and the operator who made the change sees it take effect.

It is a port regression, not a missing feature -- D7 has all three pieces
(`JCTRL2.PAS:1817`, `uOption.pas:919`, and `uNet.pas:217` setting the id inside
the network window's `WM_INITDIALOG`). All three went with the Win32 windows.

**What to try, with two positions connected to `tr4wserver`:**

1. Change a shared setting in Preferences at position A -- `CQ EXCHANGE` and any
   `MY ...` row are `crNetwork:1`, so those are the ones to use.
2. Position B should take the change without being touched.
3. Then the OTHER DIRECTION, because only one direction was ever broken.
4. With `DEBUG LOG LEVEL = DEBUG`, position A's log should carry
   `[Net] sent "<command>" = "<value>" to the other positions`, and B's should
   report the command it applied.

**A value that is REFUSED must not be announced.** Type something the row
rejects at A; B must not change, and A's log should say it was refused rather
than sent.

**Single-operator stations cannot be affected either way** -- the send is
guarded on `NetIsConnected` -- but it is worth one start with no server to
confirm nothing new appears in the log.

### 4. WINDOWS: A SERIAL RADIO STILL OPENS

Nothing above is a Windows feature, and that is exactly why this is here. The
port work moved what the store holds from `SERIAL n` to the device name
(`269b99ea`), and a careless step there leaves a Windows station whose radio
silently stops opening.

- [ ] One serial rig, from an EXISTING configuration, so the `SERIAL n` a saved
  station already holds is exercised on the upgrade path.
- [ ] Then change the port in Preferences, restart, and confirm it sticks.

---

## 2026-09-05 overnight -- the main window has no Win32 children left

**Two commits plus follow-on work.** `839aeb1f` replaced the last sixty-seven raw
Win32 STATICs on the main form with designed LCL panels; `d568e5e3` made the
window resizeable. Everything below is a LOOK-AT-IT item -- lints 31/31, unit
tests 22513/0 and the corpus 24/0/2 were all green while the four regressions in
the second group were on screen.

### Already confirmed by NY4I, not waiting

- [ ] The form is correct again after the border-style fix (title bar, menu,
  close-quits, and the un-compressed bottom).

### KNOWN BAD, and NY4I is deciding how it should behave

1. **The log grid does not grow when the window is dragged taller.** The window
   resizes and the lower band follows the bottom edge, but the grid keeps its
   height. NY4I: *"it does not really make much sense to resize the form if the
   log grid is not resized"* -- and then *"hold on that as I need to think about
   how I want it to work."* **Do not 'fix' this before that decision.** The grid
   carries `Anchors = [akLeft, akTop, akRight, akBottom]`, so the anchor is not
   the whole story and the cause is still open.

### Waiting for a bench run

2. **The score totals grid (top left).** Eight columns by four rows under seven
   band headers, all designed panels now. Check: the numbers land in the right
   cells; the CURRENT BAND's header is highlighted and the others are not; the
   highlight MOVES with a band change and leaves nothing behind. That last part
   is a fixed defect worth confirming -- the Win32 version repainted headers 1
   to 6 of seven, so the "All" column's highlight could go stale.

3. **The QSO-need and mult-need strips (top right).** Type a callsign that is
   needed on some bands and not others. Check: only the needed bands appear;
   the CW/SSB rows appear only in a by-mode contest and read `CW:` / `SSB:`;
   a non-by-mode contest shows one row reading `Both:` for mults and a blank
   label for QSOs. The mult strip takes its colours from `mweNewMultStatus`
   (yellow-on-black by default) and the QSO strip from `mweWholeScreen`; if
   either is the wrong colour, `uMainGrids.ApplyElementColors` is where.

4. **A one-pixel column shift, top left.** The band columns used to start one
   pixel INSIDE the label column (label is `ws * 5` = 85, the columns began at
   `2 * round(ws * 2.5)` = 84). They now start after it. Nobody should be able
   to see this; it is here because it moved every totals column by a pixel and
   an operator comparing screenshots might notice.

5. **The Last-hour and Rate progress bars.** Now `TProgressBar`. They should
   fill as before. THEY WILL BE THE THEME COLOUR, not red and blue: the code
   asked for those with `PBM_SETBARCOLOR`, which comctl32 v6 ignores under
   visual styles, so they have not been red or blue for as long as the app has
   shipped a v6 manifest. Confirm you are happy with that before it is called
   done -- restoring the colours means owner-drawing the bar.

6. **Tour duration (needs `MINITOUR DURATION` non-zero).** The readout and its bar
   appear on the quick-command row, the bar tracks the minutes, and at the top
   of the tour it switches to MARQUEE and back. The marquee used to be driven by
   `SetWindowLong(GWL_STYLE)` rewriting the window style wholesale -- the same
   move that blanked the log grid for three sessions -- and is now
   `Style := pbstMarquee`.

7. **The window's height across a restart.** Drag it taller, quit, relaunch.
   The height should come back. EXPECT ONE ODDITY THE FIRST TIME: the saved rect
   was written by the old code as an OUTER rect and is now read as LCL bounds,
   so the first launch after this change may come up slightly shorter than you
   left it. It self-corrects on the next save. If it is still wrong on the
   SECOND restart, that is a real defect.

8. **The Network window title.** Connect to a TR4WServer. The title should read
   `Network : <operation> <address>:<port>`. It is `Format` + a `Caption`
   property now instead of a wsprintf shim writing through a cached HWND.

9. **Both radio panel titles.** Open Radio 1 and Radio 2. Each should read
   `Radio 1`/`Radio 2` plus the rig name when one is configured, and just
   `Radio 1`/`Radio 2` when none is. Same conversion as the item above.

---

## 2026-09-03 overnight -- Log Edit converted, and what it turned up

**Everything here needs a bench run; none of it is checkable from a script.**

### Confirmed by NY4I during the session, not waiting

- [ ] Logging works again after the CONTEST fix. The title bar shows the contest.
- [ ] The main editable log renders again after the column-width unit bug.
- [ ] Log Edit columns are measured and distributed, and the grid no longer
  visibly redraws -- the third attempt was the right one (a row cache; the
  cost was two database reads per row per paint, not the column arithmetic).

### Waiting for a bench run

1. **View / Edit Log, converted to an LCL virtual list.** Open it on a contest
   log and check: the columns are readable and fill the window; X-QSO rows are
   grey and deleted rows red -- *neither was ever true in this window*; a
   double click opens the QSO you clicked; Escape closes it; resizing
   redistributes without flicker. Then scroll a LONG log: past 512 rows the
   cache stops helping and `LogSourceReadAtIndex` does the work again.

2. **THE OWNER GAP IS NOT ONLY THIS WINDOW.** `ShowModalOverWin32Parent`
   disables the parent but never sets an owner, so switching to another program
   and back raises the MAIN window and leaves the modal behind it -- still
   modal, now invisible. NY4I hit it on Log Edit and it is fixed there with
   `PopupParent`. **Every other dialog shown through that helper has the same
   gap.** Fixing it inside the helper would fix all of them at once, but the
   helper takes an HWND and would have to find the form behind it. Worth doing;
   worth doing deliberately.

3. **Column widths now live in the log, not a `.cfg`.** Drag a divider, close
   the contest cleanly, reopen it, and confirm the width came back -- and that
   a column you did NOT drag still sizes itself. Only a width the operator set
   is captured, which is what the `.cfg` used to hold.

### Added later the same night -- Win32 removal, inside out

11. **The main window still draws everything.** `CreateMainElement` no longer
    returns a window handle, and the element loop no longer stores one in
    `wh[]`. That array was written for all 110 panels and READ BY NOTHING (its
    only live readers are the server log's list view), and storing a handle
    forced `TWinControl.Handle`, which CONSTRUCTS the window -- so 110 windows
    were being created at startup to fill a dead array. The LCL now builds each
    handle when the form is shown. **Check the main window looks unchanged and
    nothing is blank**; the headless corpus exercises form creation and passed,
    but it does not look at pixels.

12. **The multi-op station list.** Connect two stations. Rows should appear and
    fill as before. `AddNewClient` used to insert a row into `wh[mweNetwork]` --
    a handle never assigned since that list became a `TListView` -- so the
    insert did nothing; rows are created on demand by `SetCell`. Also gone: a
    `ListView_RedrawItems` against the same zero handle after a PTT change.
    **If a row is ever missing, or a PTT change does not repaint, this is why.**

13. **The DX-cluster callsign alert list.** Put a call in
    `DXCLUSTER_ALERT_LIST.TXT`, open Telnet, and let that call be spotted. It
    should still beep and show "New DX Cluster spot: ... ". The list was a
    HIDDEN Win32 LISTBOX created at 0,0,0,0 and searched with
    LB_FINDSTRINGEXACT -- a data structure built out of a window. It is a sorted
    TStringList now. **Also worth one deliberate negative test**: a call that is
    NOT in the file must not alert. The old lookup handed a ShortString where a
    NUL-terminated pointer was wanted and could match on trailing bytes from the
    rest of the spot record, so a false positive was possible; that is now
    unreachable rather than guarded.

---

14. **The time sent to the multi-op network was uninitialised stack.** Fixed
    in `8149ebb1`. `TF.GetTime` had its entire body commented out, so all four
    `var` parameters came back as whatever was on the stack -- and nothing could
    warn, because `var` parameters are assumed to be written by the callee. Two
    live callers in LOGEDIT (the *"send time to computers on the network?"*
    prompt) formatted those values with a correct date from `GetDate` and put
    them on the wire.

    **THE COMMIT MESSAGE OVERSTATES THE CONSEQUENCE, and this note is the
    correction.** It says receiving stations set their clocks from the message.
    They do not, for two independent reasons NY4I pointed out and the tree
    confirms:

    * `MultiTimeMessage` is declared in `logstuff.pas:86` as
      `{ TR6.75 - Reception only from CT Network }` -- TR4W SENDS it and has no
      handler that receives it. The garbage went onto the wire and nothing in
      TR4W consumed it.
    * The real clock sync is a DIFFERENT path -- `uNet.pas:418`,
      `Windows.SetSystemTime(NetTimeSyncPtr.tsTime)`, driven by the TR4WServer
      time-sync record and not by `GetTime` at all. NY4I: *"since we are not
      running as admin, changing it is not possible"* -- and that call already
      reports the failure (`ShowSysErrorMessage('SET SYSTEM TIME')`), so it is
      not a silent downgrade.

    So this was a real defect -- uninitialised memory formatted and transmitted
    -- with a much smaller blast radius than the commit claims. It is worth a
    check, not a panic.

    **TEST (revised):** two stations networked, answer Y to that prompt, and
    confirm the time in the transmitted message is the correct UTC time rather
    than nonsense. Do NOT expect the receiving station's clock to change; it
    will not, and that is correct.

15. **Radio configuration, after 468 lines came out of `uCAT.pas`.** The
    per-slot CAT dialog was deleted on 2026-08-29 but ~465 lines of its
    supporting machinery were left orphaned -- port combos, radio-type combo,
    default-network-port helpers -- with no callers. Deleted now. What SURVIVES
    and is used by Preferences: `DiscoverNetworkRadios`,
    `CloseCATAndKeyerForThisRadio`, `GroupRadioIniKeys`, `CATWTR`.
    **TEST:** open Preferences, add/edit a radio, check the COM-port drop-down
    still lists and greys ports correctly, that a network radio discovers, and
    that the settings survive a restart.

## Added 2026-09-01 -- BOTH WAE QTC WINDOWS, AND NOBODY HAS RUN THEM

### [ ] Hand `docs/QTC_BENCH_HANDOFF.md` to N4AF

Both QTC windows converted from raw Win32 to LCL on 2026-08-31/09-01 -- the
receive window had **thirty-two subclassed edit controls** and none of them
survive -- plus fixes on top: button captions that could not fit, a stray glyph
in the QRV caption, a minimum size that ratcheted down on every reopen, and an
access violation saving a completed book.

**Every one of those was found from a screenshot, and three of them took more
than one attempt.** NY4I, 2026-09-01: *"I have to look up how to operate QTCs
honestly. That is Howie's area."*

So this is the ONLY part of the conversion with neither an automated harness nor
an operator who can judge it. It cannot get a harness for a good reason: a QTC
window opens only in a DARC WAE contest with QSOs available to send, and there
is no WAE set in the golden corpus. Building one would prove the windows open,
which is not the part in doubt.

`docs/QTC_BENCH_HANDOFF.md` is the script -- what to do and what correct looks
like, taken from what the Win32 code did. Three items in it are DECISIONS rather
than checks and are marked as such:

- [ ] the per-line resend buttons (Alt+1..Alt+0) **now work**; in the Win32 version
  they never did, because they were created with the wrong control id. Wiring
  them was a judgement call and is one line to undo;
- [ ] the receive window's **OK button is gone** -- it did nothing, and its handler
  still carries an N4AF 04.32.3 note beside the commented-out save;
- [ ] the Cabrillo **transmitter id** diverges from the specification in two ways
  and has NOT been touched. See Part 4 of the handoff.

Nothing here blocks anything else. It is on this list so it does not quietly
become "converted, therefore done".

## Added 2026-08-28 (night) -- FOUR KENWOODS CHANGE DRIVER ON UPGRADE

### [ ] This one needs a release note, not just a bench run

`InterfacedRadioTypeSA` -- the table `RADIO ONE MODEL = ...` was matched against
-- had drifted one row from the enum in `VC.pas`. It was missing `TS140` and
carried a `TS530` the enum never had, so from that point on it was off by one:

| the config said | the operator actually got | after the fix                             |
| --------------- | ------------------------- | ----------------------------------------- |
| `TS440`         | TS-140 driver             | TS-440 driver                             |
| `TS450`         | TS-440 driver             | TS-450 driver                             |
| `TS480`         | TS-450 driver             | TS-480 driver                             |
| `TS530`         | TS-480 driver             | **no match** -- TR4W has no TS-530 driver |
| `TS140`         | no match at all           | TS-140 driver                             |

**Existing configs will behave differently after upgrading**, and for these four
that means correctly rather than as before. Two things follow:

- [ ] somebody with a TS-440/450/480 should confirm on hardware that the *correct*
  driver actually works -- they have been running the neighbouring one, possibly
  for years, and nobody has exercised the right one;
- [ ] `TS530` was never a real TR4W model. Anyone whose config says that was getting
  a TS-480 driver by accident and will now get no radio at all. If that spelling
  should keep working it needs a deliberate `MarkConfigToken` alias -- ask before
  adding one, because preserving it means preserving a bug.

### [ ] Icom IC-7110 CI-V bench

The IC-705-derived profile was checked against Icom's A7894-4J guide. CI-V
Transceive is read with `1A 05 01 36`. The old query at `01 31` read the USB
CW keying setting, so its response could be reported as the wrong Transceive
state. The guide confirms the `BA` address, CAT CW, 6–48 WPM, voice memories,
PTT, split and RIT/XIT commands. [Icom CI-V guide, pp. 5–18](https://www.icom.co.jp/support/manual/9102/)

- **Connection and coverage.** Icom specifies RS-BA1 over Wi-Fi. TR4W
  requests a CI-V stream, so AetherSDR's Wi-Fi AF setting is for its audio
  path. Check CAT over Wi-Fi and both USB-C ports.
  Set the controller USB port to serial mode. With the REMOTE jack, match
  the radio's CI-V baud rate. Verify the existing `1E 00/01` startup probe
  supplies the radio's TX ranges, including 4 m on the EUR model. The static
  fallback still omits 4 m. HamLib ID 3085 selects the IC-705 profile. Use the
  native driver for the bench. [Icom CI-V guide, pp. 4–5, 16, 18](https://www.icom.co.jp/support/manual/9102/) · [Icom regional model specifications](https://www.icomjapan.com/news/4765/) · [Hamlib model list](https://github.com/Hamlib/Hamlib/blob/master/include/hamlib/riglist.h)
- **MAIN and SUB.** `25/26 00/01` address MAIN's selected and unselected VFOs.
  `07 D2` reports MAIN/SUB focus. Compare TR4W's frequency and mode display
  and tuning with both front-panel focus settings: done 2026-12-28 (top of
  this file). TR4W reads and sets MAIN with `25/26` and ignores SUB. [Icom CI-V guide, pp. 6, 16, 29](https://www.icom.co.jp/support/manual/9102/) · [AetherSDR implementation](https://github.com/aethersdr/AetherSDR/pull/7507)
- **DATA mode.** Check entry into and exit from DATA. The IC-7110 uses the
  binary DATA flag `00/01`, while the shared driver accepts configured IDs
  2 and 3. Icom documents DATA off as `1A 06 00 00`. TR4W's shared legacy
  write sends one zero. [Icom CI-V guide, pp. 24, 29](https://www.icom.co.jp/support/manual/9102/)
- **Scope.** Verify a live 475-point Wi-Fi sweep with levels 0–160. The radio
  streams one receiver selected by `27 12`. Choose MAIN on the radio for
  TR4W's panadapter. If the radio streams SUB, the window filters those
  frames out. Icom documents 11 divisions over USB. TR4W exposes Icom
  spectrum over the network. AetherSDR tested MAIN/SUB selection with a
  loopback fixture. [Icom CI-V guide, pp. 16, 29–30](https://www.icom.co.jp/support/manual/9102/) · [AetherSDR bring-up](https://github.com/aethersdr/AetherSDR/issues/7506)

---

## Added 2026-08-28 (night) -- I18N: ONE THING TO SEND, ONE THING TO DISTRUST

### [ ] Send the Chinese catalogue to BA4WI, and ask for his original file

`i18n\tr4w_zh_CN.po` now exists. It holds 73 strings recovered from his
`tr4w_consts_chn.pas` plus 536 machine drafts, every one of them fuzzy.

**Ask him for the original file.** `tr4w_consts_chn.pas` is UTF-8 damaged at
the BIT level and only partly invertible -- 144 of his strings cannot be
recovered at all, and of the 73 that came back, roughly half have one character
wrong (`其闭` where it must be `关闭`). A wrong hanzi looks exactly like a right
one, so those are suggestions for him to confirm, never translations. If he
still has the file he wrote, all 254 come back cleanly instead.

### [ ] DISTRUST: does `Invoke-MenuSmoke` really fail when a window does not open?

The preamble to this document says it does -- "fails if any of them does not
produce a window". Evidence from 2026-08-28 says otherwise: in one sweep run the
Preferences window never opened (294 captions measured against another
language's 744, and no `PrefsForm` line in the log at all) and the runner
reported no failure. If `ExpectsWindow` can miss, then every "the conversion is
fine" result it has ever produced is weaker than it reads, which is worth
knowing before the next conversion leans on it.

Not yet chased -- flagged because the claim is load-bearing and is written into
this file. `Sweep-TextFit.ps1` now keeps the runner's own output per language in
`build-out\textfit-logs\<lang>-menusmoke.txt`, so the next occurrence is
diagnosable rather than gone.

**MEASURED 2026-08-29, and it is worse than "in one sweep run".** A full sweep of
21 languages was run after the machine-seed, and **9 of the 21 measured 59-72
captions against a best of 536** -- Preferences never opened, and
`Invoke-MenuSmoke` reported success for every one of them. Re-running the nine
fixed six; re-running the remaining two fixed one; the last needed a third run.

| pass | languages run | invalid |
| ---- | -------------:| -------:|
| 1    | 21            | 9       |
| 2    | 8             | 2       |
| 3    | 2             | 1       |
| 4    | 1             | 0       |

**So the first-pass failure rate is about 40%, it is load-dependent rather than
language-dependent** -- Spanish measured 59 in the bulk run and 523 alone, with
no change to its catalogue -- and `ExpectsWindow` did not catch a single one.
That confirms the DISTRUST above with numbers: the runner's window check is not
detecting a window that fails to appear.

The `SUSPECT` floor in `Sweep-TextFit` is what caught it, and it only works
because several languages run together and give it a yardstick. **A single-language
sweep has no floor and would silently report a partial measurement as a pass.**

Two things are owed, in this order:

1. Find out why `ExpectsWindow` misses. It compares visible top-level window
   counts before and after; the likely culprit is that Preferences is slow enough
   under load that the `AfterMs` window closes before it appears, so the count
   never rises and the check passes on a window that was merely late rather than
   absent.
2. Once that reports honestly, have `Sweep-TextFit` **re-run a language that
   lands under the floor** instead of printing SUSPECT and leaving it to a human.
   Today that took four passes by hand.

---

## Added 2026-08-28 (evening) -- FIXED FROM NY4I'S NOTES, UNRUN

Worked from the [AGENT ...] notes as instructions. Each of these is a change he
reported and has not re-tested, except where marked confirmed.

- [x] **Edit QSO wrote the operator as its first letter only** (`1e53f410`).
  CONFIRMED as a defect from his log; the fix itself wants a look: edit a QSO,
  change Operator to something longer than one character, save, reopen.

- [x] **Check for Updates is off the Help menu** (`2366f099`). Verified by
  dumping the live menu. **Still yours:** an endpoint that returns a version
  string, and a static link to the latest.

- [x] **Edit QSO tab order** (`9792b795`) -- RST received -> Operator ->
  Deleted -> X-QSO -> Save -> Cancel.

- [x] **Picking a window from the Windows menu always shows it** (`9792b795`).
  Was: an item shown UNCHECKED could still take the close branch. Applies to
  every tool window, so worth a pass over several.

- [x] **The call and exchange fields use the main font** (`9adffbeb`). They were
  still being handed an HFONT, which an LCL control ignores, so they kept the
  form default while everything beside them did not.

- [x] **One config log line per CHANGE, not two per save** (`53921ce2`), and it
  now says what the value was.

- [x] **Renaming a profile no longer empties the radio combos** (`ca1eb59a`).
  CONFIRMED by NY4I. Took four attempts; the first three fenced the capture
  side when the fault was on the display side.

### Stable ids -- three stores changed, NONE bench-verified

`875c71b6` radios, `aacf6571` keyers, `79cda4c5` rotators. Profiles and the
active-device references are ids now, not names. Migration from a file without
ids is covered by unit tests, including one built from the shape of his own
settings/tr4w.json.

- [ ] **Rename a radio** in Preferences and confirm the active profile keeps it.
  This is the case that failed and started all of it.
- [ ] **Rename a keyer** and confirm the profile's CW output still names it.
- [ ] **Rename the active rotator** -- type over its name a character at a time.
  It used to deactivate after the first letter.
- [ ] **Open an existing station** and confirm nothing moved: the migration runs
  once, silently, on the first load with this build.

### Still open from his notes

- [ ] **The beacon monitor tunes the radio just by opening.** "I should have to
  take an overt act to start changing the radio frequency."
- [ ] **The colours table could show a sample** of the text and background.
- [ ] **Escape closes the DX cluster with no confirmation.** Escape closes every
  converted window, so this is a decision about all of them, not one.

---

## What the agent can check without you  (audit, 2026-08-28)

NY4I asked: "confirm there are not any of the steps you added to this document
for me to check that you could have checked."

**The honest answer is that some of them were.** The harness in `test/ui` can
launch TR4W, enumerate every window and control, drive menu commands, type into
fields and read the log back. Anything in the list below should be run by the
agent BEFORE it reaches this file.

| Question                                  | Tool                                                       | Verified tonight                         |
| ----------------------------------------- | ---------------------------------------------------------- | ---------------------------------------- |
| Does a dialog open at all?                | `Invoke-MenuSmoke.ps1`                                     | 8 commands, 7 windows                    |
| Do Edit QSO's fields round-trip?          | `Invoke-FieldCheck.ps1`                                    | 69/69                                    |
| Is a menu caption, id or shortcut right?  | `Dump-Menu.ps1`                                            | caught About reading "Check for Updates" |
| Do accelerators collide?                  | `uTestAccelerators.Test_NoDuplicateKeystroke` (unit tests) | --                                       |
| Did a window lose a control, or its size? | `Dump-WindowTree.ps1` + `Compare-WindowTree.ps1`           | --                                       |
| Does a translated caption still fit?      | `Test-TextFit.ps1`                                         | --                                       |
| Does typing reach the right field?        | `Test-Typing.ps1`                                          | --                                       |
| Does Preferences show every section?      | `Test-PreferencesSections.ps1`                             | --                                       |
| Did the program write what it claims?     | read `target/tr4w.log`                                     | proved the Spanish menu is not ours      |

**What the agent still cannot do**, and what therefore belongs here: judge a
COLOUR or a layout by eye; confirm a caret is visible; see flicker or timing;
anything needing a radio (`tools/radiosim` or the TCI simulator can stand in for
some of it); anything needing a second station; and any question about whether
what appeared is CORRECT rather than merely present.

That distinction is the point. `Invoke-MenuSmoke` proves a window OPENS and says
so in its own output -- "Still NOT a check that any window is CORRECT" -- and
that gap is exactly what the rest of this file is for.

---

## Added 2026-08-28 (overnight) -- UNRUN

Everything below was built, linted, unit-tested and corpus-checked. None of it
has been on screen.

### A. New Contest dialog is now an LCL form  (`16ffc284`)

**This is the first thing the operator sees, and it changed shape** -- it
replaced 494 lines of `NewContestDlgProc`.

- [x] **The `.CFG` list** shows the TR4W directory, and **Browse...** opens the
  standard file picker and can reach a config somewhere else.

- [x] **Latest config file** still reopens the last one.

- [x] **OK stays disabled** until the callsign and every shown field are filled.
  Pick a contest and watch the prompt panel and any extra field appear.

- [x] **A contest that asks for a field** -- `NEWENGLANDQSO`, `WAG`, `POTA` --
  shows one row with the right label.

- [x] **The "I am in" box** on a QSO-party contest changes the prompts.

- [x] **The six `CATEGORY-*` drop-downs have labels.** They shipped unlabelled in
  the first pass; this is the fix.

- [ ] **Resize the window** -- list and fields follow, buttons stay bottom-right.

- [ ] **DECISION: should `ARRL10/160/DXCW/RTTY_ROUNDUP` pre-tick something?**
  Those four arms called `SendMessage(107, BM_SETCHECK, ...)`, and 107 is a
  control ID, not an HWND, so it addressed nothing and never worked. Dropped
  rather than reinvented: giving it a meaning now is a new decision, not a port.

### B. YesOrNo lost its HWND at 16 call sites  (`384d1895`)

- [ ] **Every Yes/No prompt still defaults to No.** Press Enter on "do you really
  want to clear the log" and it must NOT clear. This is the one to check
  because the failure is silent and one keystroke wide: `MessageDlg` focuses
  the FIRST button, so a naive port would have moved every destructive prompt's
  default to Yes. Confirmed once on the exit prompt; the other fifteen are
  unverified.

### D. Decisions waiting on NY4I, not bench items

- [ ] **The main window's start-up paint is still unexplained** -- grid lines,
  then data. The `WM_SETREDRAW` bracket was tried, made no visible difference,
  and was reverted when the lint showed it added three `wh[]` references to a
  surface being retired. Cause unknown; likely the control's own first paint
  before any rows exist, which redraw suppression cannot touch.

- [-] **15 unreferenced routines in `TF.pas` and `uDialogs.pas`** --  **[WITHDRAWN 2026-11-01: SelectColor/SelectFolder/SaveFileDlg/TR4W_OFNHookProc gone: rg finds none; uDialogs.pas:30-42 records removal.]**
  `SelectColor`, `SelectFolder`, `SaveFileDlg`, `TR4W_OFNHookProc` (referenced
  only from a commented-out `lpfnHook` assignment, so the hook is never
  installed) and others. Two automated attempts to remove them broke on a
  multi-line declaration and on an assembly block; they need a hand pass.

---

## Added 2026-08-26 (overnight) -- UNRUN

Five changes landed while NY4I was away. Three are visible and want an eye; two
are diagnostics that cost nothing to leave on.

- [ ] **The Windows menu and its accelerator now CLOSE a converted window.**
  Previously the second press did nothing: the toggle called
  `CloseTR4WWindow` directly, which destroys the handle behind the LCL's back
  on a form that is still Visible, so the widget set recreated it. Try it on
  **every** converted window, not just Stations -- the fix is shared
  (`RequestCloseTR4WWindow`). Also **Escape in the Stations window**, which had
  the same bug and appeared to do nothing.

- [ ] **Menu items no longer show their shortcut twice** -- File > Export >
  Cabrillo and Settings > Winkeyer. They read `Ctrl+Alt+B Ctrl+Alt+B` and so
  on. Check the keys still WORK as well as reading right.

- [x] **The WSJT-X indicator's font is smaller** so its text fits its cell --
  see the item in section 40. The layout is unchanged. [AGENT: But after that change, the font size of the call window is now smaller. That should be the same size as other items on the form like band, date, time, etc.]

- [x] **`DEBUG LOG LEVEL = DEBUG` now logs every configuration change**, both
  storage paths, and logs REJECTED values too. Change a few settings in
  Preferences and confirm the lines match what you did: [AGENT: Note this worked but I see two messages in the log as if we are going through this code twice: `28 Aug 2026 13:49:23.846 700244 [27180] debug TR4WDebugLog  - [Config] BAND MAP SIZE = 4 (stored in tr4w.json)`
  `28 Aug 2026 13:49:23.846 700244 [27180] debug TR4WDebugLog  - [Config] BAND MAP SIZE = 4 (stored in tr4w.json)`

        [Config] BAND MAP DECAY TIME = 20 (stored in tr4w.json)

- [x] **`DEBUG LOG LEVEL = TRACE` now logs every MODIFIED keystroke the
  accelerator hook sees.** This is the instrument for the Ctrl+Shift+0
  question in section 34 -- press it and look for
  `[InputHooks] key $30 ctrl=1 alt=0 shift=1`. **No line means Windows took the
  key before TR4W saw it.**

**Not in the bench queue because a gate now covers it:** the menu itself.
`test\ui\Dump-Menu.ps1` captures the live menu and `baselines\menu.json` is the
committed reference, so a menu row that changes caption, shortcut, position or
id shows up as a diff rather than needing to be noticed by eye.

---

## Waiting now (as of 2026-08-24)

**Sections 31-42 were added 2026-08-24 and are UNRUN.**  Section 37 is the
biggest of them: the entire main window display changed. NY4I confirmed
the dupe sheet window, the Stations window and the entry-field colours on the
bench that day, but was remote when the captions, the resize behaviours and
the band-change message landed -- so those are recorded here rather than
counted as tested.

**STILL UNRUN AND THE OLDEST ITEM HERE: the radio bench test (section 10).**
The 2026-08-20 commits were held for it and then pushed on 2026-08-21 without
it having happened, at NY4I's instruction. Nothing in the radio panel seam has
been exercised on hardware, and it had NEVER delivered an update before that
fix -- so section 10 is new behaviour, not a regression check.

**Bench run 2026-08-20 (NY4I).** Items 2 and 6 passed in full and are gone; the
numbering keeps its gaps on purpose, because commit messages cite these numbers.
Everything NY4I found is in **Findings** at the foot of this file -- seven of
them, F1 to F7, and F7 lands on a change from the same sitting.

### 1. Program message editor — Alt-P, pick a memory, Edit  (`d036b949`, `feb180f0`, `bede4637`)

Ctrl+P / Ctrl+A / Ctrl+C / Ctrl+D all insert their control characters, the saved
`.cfg` key is clean, and the Caption field greys for the "other messages" bank.
**Still open:**

- [ ] **&Edit** is enabled only in Phone mode, and only acts on a message naming
  a `.WAV`. [AGENT: Given the comment below, is this still a viable task to test. Also, you headline has test steps rather than a tasklist under the heading. This needs some more explanation.]
  **NEEDS REWRITE -- NY4I:** *"Given the comment below, is this still a
  viable task to test ... This needs some more explanation."*

~~An empty Caption REMOVES the key.~~ **Struck 2026-08-20 (NY4I):** "I see no
evidence of this nor would I want it to work that way." It was written from
reading the old code, not from behaviour, and it is not wanted -- so it is not a
defect and not a requirement. See finding F1, which is the real issue in this
area.

### 3. Window control dialog — Ctrl+Alt+M  (`f11a1093`)

It opens and lists the windows, and Cancel / Escape / the window button correctly
move nothing. The flash-on-selection check became **finding F2**, which is now
answered: the system menu NY4I saw is the accept path doing what it was always
meant to do, and it is the mechanism behind the item still open below. Still
open:

- [x] **OK** then lets you move the chosen window -- it pops the chosen window's
  SYSTEM MENU at its top-left corner (`WM_POPUPSYSTEMMENU`), and Move from that
  menu is how the repositioning happens. That is the design, in D7 too. ~~[AGENT - There is a weird artifact from Spanish. The move menu (or if I click on any TR4W top-left icon, shows me the choices in Spanish. I am NOT running in Spanish mode)]~~
  **RESOLVED 2026-08-28 -- not TR4W.** That is the WINDOWS system menu, and the
  log proves TR4W translated nothing on that run: `UI language: "en" from the
  operating system locale (en_US); that is the compiled-in language, so no
  catalogue is loaded`, then `UI language: none loaded`. With no catalogue
  applied the program cannot be the source of a Spanish word. Move / Size /
  Close come from Windows and follow the WINDOWS DISPLAY LANGUAGE, so the place
  to look is Settings > Language, not us.

- [ ] Moving the selection with the ARROW KEYS, without accepting, flashes the
  window and does nothing else. This is the half of F2 that is still a question. [AGENT: There is no way to move with arrow keys as when I press OK, the window control daughter menu appears and the arrow keys navigate in that menu (up and down).]
  **NEEDS REWRITE -- NY4I:** *"There is no way to move with arrow keys as
  when I press OK, the window control daughter menu appears and the arrow keys
  navigate in that menu (up and down)."*

### 4. Band plan editor — Preferences, More settings, the Edit... button  (`uBandPlanForm`)

**UNBLOCKED 2026-08-21.** The way in is an "Edit..." button on the two
band-plan rows in **Preferences -> More settings** -- captioned *Band Map Cutoff
Frequency* and *Frequency Memory*. Note it is NOT in Ctrl-J Settings, which is
where it used to be and where it was looked for; finding F3 records why.
Confirmed opening on the bench (NY4I).

**MOVED 2026-11-06 (issue 235):** More settings is gone. The button is now on
**Preferences -> Operating -> Bands**, below the band and mode rows, captioned
*Band plan (cutoff frequencies and memories)*. It opens the same editor, which
still saves its own whole section.

Converted from 33 generated edit boxes to a single `TStringGrid`.

**Confirmed 2026-08-21 (NY4I):** it opens from Preferences, it is resizable, the
headings are readable, the grid fills the window, and the position is remembered
across openings. **What is still unrun is everything that WRITES:**

- [x] It **opens** and shows one row per band with the three current values.

- [-] ~~Editing a cell and pressing **OK** writes `[BAND PLAN]` in `tr4w.ini` and  **[WITHDRAWN 2026-11-01: Struck-through; ANSWERED at 2870: band plan lives in tr4w.json, ini step out of date.]**
  the new values survive a restart.~~[AGENT: Nothing is suppose to write to the .ini so validate this is meant to be .json. You should also consider if this is something you can automatically test now that we figured out how you can run the program to test. IN fact, confirm there are not any  of the steps you added to this document for me to check that you could have checked.]~~

  **ANSWERED 2026-08-28 -- it is JSON, and this step is out of date.** The band
  plan lives in `uRadioConfigStore` (`settings/tr4w.json`); the ini's
  `[BAND PLAN]` section is READ once, by `uRadioConfigApply`, to migrate a
  station upgrading from an older build, and `uBandPlanForm` guards against
  falling back to writing it. So the check is: edit a cell, OK, and confirm the
  values land in **tr4w.json** and survive a restart -- nothing should appear in
  tr4w.ini.

- [ ] **Cancel changes nothing.**

- [ ] A cell left **empty or non-numeric is skipped** — that band keeps its old
  value rather than becoming 0.

**DECIDED 2026-08-19 (NY4I): the grid stays.** It cost **295 KB of binary**
(4734 -> 5029 KB, ~6%) because `Grids` is linked for the first time and nothing
else in TR4W uses it. Two standing rules pointed opposite ways — "limit
hand-coding of LCL components" against "assume every dependency has a cost" —
and the first wins here: one designed control instead of 33 generated ones, and a
dialog that keeps working when a band is added to `BandType`. Recorded so the
size is not re-litigated, and so the next unit that wants `Grids` knows it is
already paid for.

**Also worth knowing while testing:** the ROW does not decide the band — the
FREQUENCY does. Both loaders call `CalculateBandMode` on the value, so typing a
20m frequency into the 80m row updates 20m. That is pre-existing behaviour, not
new, and it surprised me enough while reading that it is worth surprising you
deliberately rather than accidentally.

### 8. Beacon monitor  (`uBeaconsForm`)

The NCDXF/IBP schedule window. **Opening it QSYs Radio 1 to 14100 kHz CW.**

The grid, the stepping diagonal, the ten mutually-exclusive buttons, the 14100
default and Escape all confirmed. **Still open -- both need a radio:** [AGENT - Simply the act of opening the beacons monitor window changes the radio frequency to the first monitor. That should not work that way--even though it may have in D7 too). I should have to take an overt act to start changing the radio frequency]

- [x] The highlighted beacon should agree with the schedule table at the foot of
  `src/uBeacons.pas` for the current UTC time.
- [x] **Pressing a button tunes Radio 1** to that frequency in CW.

### 9. Edit QSO  (`uEditQSOForm`) -- THE ONE THAT WRITES TO THE LOG

Double-click a QSO in the editable log, or reach it from Log Edit / Log Search.
**Work on a copy of a log.**

Confirmed 2026-08-20: it opens over its parent from all three routes, the date
field carries a full date and time, every field edits and lands, the four mult
flags / Name Sent / Inhibit Mults / Dupe are greyed, S&P / Deleted / X-QSO edit
and save, X-QSO still exports with its Cabrillo prefix, callsign typing updates
country / prefix / DX QTH, and note and skipped records behave.

~~[AGENT - Editing a QSO is changing the Operator field to just the first
character.]~~ **FIXED and verified by reading, 2026-09-03.** `uEditQSO` converts
through `WinAnsi`, zero-fills the array, bounds the copy and leaves room for the
terminator; the comment there records the original failure (`'NY4I'` stored as
`'N',#0,'Y',#0,...` and read back at the first `#0`). The commented-out
`GetDlgItemTextA` attempts left beside it are deleted -- NY4I: "I do not want
code that is commented so you trip on it and find it next time."

**THE SECOND HALF OF THAT NOTE IS STILL OPEN AND IS THE BIGGER ASK.** We have to
add a mechanism to check the fields in the qso record upon entry to the edit field is the exact same as when we leave except for the dirty field. In  the test log, I changed the contact for W1SSB and it updated operator to just N. The sanctity of a QSO is paramount] 
**FIXED 2026-08-28 (`1e53f410`).** `ceOperator` is `array[0..10] of AnsiChar`,
and the save did `Move(tempOperator[1], ..., length * sizeof(char))` with `char`
two bytes wide under `{$MODESWITCH UnicodeStrings}` -- so 'NY4I' was written as
`N`,#0,`Y`,#0,... and read back at the first #0 as `N`. Two more faults in the
same three lines: the zero-fill measured the value ALREADY in the record, so a
shorter name left the old tail behind, and nothing bounded the copy, so an
11-character operator wrote past the field. Worth knowing:
`Invoke-FieldCheck.ps1` reported 69/69 both before and after -- it proves a
value survives the CONTROL, and this was the write to the RECORD.

**Two defects came out of that pass -- F4 (the dialog is dirty before you touch
it) and F5 (a bad callsign is accepted). Still open:**

- [x] **Round-trip with no edits**: open a QSO, press Save, reopen. Every field
  should read back identically. Still the single most valuable check here, and
  **F4 has to be fixed before it means anything** -- a dialog that thinks it is
  dirty on open is not testing a clean round trip.
- [ ] **A LONG CALLSIGN SURVIVES.** **Cannot be tested by TYPING** (NY4I,
  2026-08-20: "It is not possible to enter a callsign greater than 12
  characters") -- and that is the design: `MaxLength` limits typing exactly as
  `EM_SETLIMITTEXT` did. The regression was on the LOAD path, so load one the
  dialog did not type: **import an ADIF holding a callsign longer than twelve
  characters** (e.g. `VP2E/W1ABCDE`), open the QSO, press Save, reopen, and
  confirm it is not shortened. Worth the trouble because it was silent log
  corruption.
- [x] **Deleted still sends a contactdelete** to UDP / the external logger.
- [x] **Cancel and Escape discard everything.** See F6 -- NY4I found Escape
  after a change does not prompt, and whether it SHOULD depends on the
  `CONFIRM EDIT CHANGES` question below, so treat these two as one item.
- [x] `CONFIRM EDIT CHANGES = TRUE` still prompts before saving.
- [x] ~~**Play** is enabled only when the QSO has an MP3 and the file exists;
  with no MP3 player configured it prompts to set one.~~ **WITHDRAWN
  2026-09-07: THE BUTTON IS GONE.** NY4I had already reported it could not be
  tested -- *"I do not even know where these would go or the name of one to
  test it"* -- and that turned out to be the answer rather than a gap: the
  built-in MP3 recorder is removed and recording moves to QSOCapture, so
  nothing writes the file this button expected. MakeMP3Filename built a path
  from the QSO's call, band and time -- a naming convention belonging to
  TR4W's own recorder, describing nothing an external recorder produces. See
  the commit that removed it for the future path (QSOCapture returning a
  filename for the contactinfo GUID).

**Not a defect, do not report:** the RST fields still refuse a minus sign. That
is deliberate and now has a written reason -- a negative "RST" is a WSJT-X dB
report, and the fix is separate received/sent SNR fields when the log moves to
contest.sqlite, not a wider RST. See the `uEditQSOForm.pas` header.

### 10. Radio panel updates now go through a posted message  (`uPanelUpdate`)

**NEEDS A RADIO.** No UI changed and no control moved -- what changed is HOW the
radio's reading thread reaches the Radio 1 / Radio 2 panels. It used to call
`SetDlgItemTextA` and `EnableWindow` directly across the thread boundary; it now
posts to the main thread, and identical consecutive values are dropped.

Everything below should look exactly as it did. The point of the list is that
"looks the same" is the pass condition, and any DIFFERENCE is the finding.

- [x] Open the Radio 1 panel (and Radio 2 on an SO2R setup). **VFO A and VFO B
  read the right frequencies and keep up while you tune.**
- [x] **RIT, XIT and SPLIT light up and go out as you toggle them on the rig**,
  with no lag you did not have before. These are the three that used to be
  written on every single poll; they are now only written when they change,
  so a stuck indicator is the thing to report.
- [x] **The active VFO highlight follows the radio** when you switch VFO A/B.
- [x] **Disconnect the radio** (pull the cable or stop the network rig): both VFO
  fields should clear.
- [x] **Close the panel and reopen it.** Everything should repopulate. This is
  the one genuinely new failure mode: the coalescing cache remembers what it
  last sent, and a panel that reopens BLANK and stays blank would mean the
  cache was not cleared with the window. It is cleared in `CloseTR4WWindow`.
- [x] Leave it open for a while with the rig idle. Nothing should flicker.
- [x] **THE PANEL'S TITLE NAMES THE RIG** -- "Radio 1 K4", not just "Radio 1"
  (NY4I, 2026-08-20). The label is `TC_RADIO1`/`TC_RADIO2` so it follows the
  UI language; the rig comes from `RadioName`, which the radio library sets
  when a definition is applied. **With NO radio configured it must read just
  "Radio 1"** -- `RadioName` is initialised to `TC_RADIO1` itself, so an
  unguarded concatenation would say "Radio 1 Radio 1", and that is the state
  the panel is most often opened in while setting a radio up. Check both.
- [ ] **Known limitation, not a defect:** the title is set when the panel OPENS.
  Changing the radio in the CAT dialog while the panel is up leaves the old
  caption until it is closed and reopened. Say so if that is worth fixing --
  There is no polling-thread restart -- a configuration change rebuilds the radio (`SetUpRadioInterface`), and that rebuild is where a refresh would go. [AGENT: While testing, I ran into an issue here... I changed the name of the K4Z to K40 in My radios. When I did that, the radio was removed from the active profile. I then selected the new name K4) from the drop-down for Radio 2, but received this error message - ![image-20260828141727836](C:\Users\toms\AppData\Roaming\Typora\typora-user-images\image-20260828141727836.png) So there are at least two issues. First, when I change the name of a radio in MY radios, that name should also be updated in the saved (and active profile). It would appear you are using the radio name as an id when it would make more sense to say use a GUID and reference it by index so these changes will just flow through once you just do an update on the profile drop-downs.  The second issue of course is the error dialog but the prior statement about a guid or some index besides the name could address that. On the subject of what this item discussed specifically, stale data is never good and should be updated as we change it so yes the name in the radio window and the main window should change.]
- [x] **The MODE labels beside each VFO still show the mode** (CW / USB / …).
  They moved house in the same sitting: they used to be created by the
  generic window opener in `MainUnit` with runtime geometry arithmetic, and
  are now built by `uRadio12` with the rest of the panel and found by
  control id. Verified structurally identical by `Dump-WindowTree` -- same
  197/36 and 197/61, same 55x23 -- so this is confirming they still get
  TEXT, which no dump can show.

**Worth knowing:** the radio thread no longer blocks waiting for the UI on these
writes -- `SetDlgItemTextA` across threads is a synchronous `SendMessage` and
held the poll thread until the main thread serviced it. It should if anything
poll more evenly now. That is a side effect of the change, not its purpose.

### 11. Window positions now live in `settings/tr4w.json`, not `settings/tr4w.pos`

**Why this needs a bench run at all:** the store itself is covered by unit
tests, but the part that reads and writes `tr4w_WindowsArray` is in `MainUnit`
and only runs in the real application. Nothing in the build exercises it.

**Do this in order -- the first step is the migration and it happens once.**

- [x] **Before starting, note where a few windows are** (Band Map, Telnet, the
  two radio panels) and confirm `settings tr4w.pos` exists and is 550 bytes.
- [x] Start TR4W. **Every window should come up exactly where it was.** This is
  the seed from the old binary file; if anything moved, the seed is wrong
  and nothing after this is worth testing.
- [x] **Move two windows somewhere obvious**, then exit TR4W normally.
- [x] **Open `settings  tr4w.json`.** There should be a `"windows"` section with
  one entry per window, keyed by NAME (`"BandMap"`, `"Telnet"`, `"Radio1"`
  ...), each with `left`/`top`/`right`/`bottom`/`visible`. The two you moved
  should show their new positions.
- [x] **The rest of the file must be intact** -- `radios`, `profiles`, `keyers`,
  `udpBroadcast`, the Cabrillo header sections. This is the one that would
  be expensive to get wrong: exit-save is the first caller in the program
  that saves ONE tenant, and the read-modify-write change exists to stop it
  wiping the others. Check the radio library is still there.
- [x] **`settings   tr4w.pos` should still exist, unchanged.** It is deliberately
  left in place and simply stops being read. Nothing writes it any more.
- [x] Start TR4W again. The two windows should be where you left them -- read
  from the JSON this time, not the `.pos`.
- [x] **Open Preferences, change something small, save.** Exit. The `windows`
  section must still be there afterwards: that is the same guarantee from
  the other direction.
- [x] **Minimise a window and exit.** Its saved rect should not become the
  `-32000` sentinel -- `FindAndSaveRectOfAllWindows` skips iconic windows
  and that logic is untouched, so this is confirming it still is.
- [ ] **Optional, if you have a second monitor:** put a window on it, exit,
  disconnect the monitor, start TR4W. Issue #739's recovery (clamp onto the
  nearest monitor, cascade) runs on the array after loading and is unchanged
  by this work, so it should behave exactly as before.

**Two things a failure here would look like.** A window at the top-left corner
means a rect read as (0,0,0,0) -- which is a LEGAL saved value, so nothing will
report it. A window back at its default position means its name did not match:
`WindowNames` in `VC.pas` is now the on-disk key, and a rename orphans a saved
entry silently.

### 15. Launching other programs now goes through one unit  (`07c55fa4`)

`WinExec`/`ShellExecute` were replaced by `uPlatformProcess` -- `RunProgram`
(TProcess, no guard) for programs the operator chose or we ship, and
`RunWindowsUtility` (the only WinExec left, inside a WINDOWS conditional) for
Windows programs. **Behaviour on Windows should be identical**; the point of the
list is that "identical" is the pass condition.

**THE THREE THAT CHANGED SHAPE, and so are worth trying with a path that has a
SPACE in it** -- they used to build `'"%s" "%s"'` by hand and now pass the file
as an argument, so quoting is no longer their problem:

- [x] ~~**Play** on a QSO in Edit QSO starts the configured **MP3 player**
  with the recording.~~ **WITHDRAWN 2026-09-07** -- same reason as the Edit QSO
  item above: the button no longer exists.
- [ ] The **DVK recorder** starts from the program-message editor with the file
  to record.
- [x] **Open in editor** (file preview, history.txt) opens the operator's
  `.txt`-associated program -- and still falls back to Notepad when there is no
  association.

**The rest should be unremarkable:**

- [ ] **Run server** starts `tr4wserver.exe`; **Ping server** pings it. [ AGENT: Confirm how you are pinging the server. When I did it, it tried ::1 so it grabbed the IPv6 address. We should ping the address set in the server address in the config.]
- [x] Calculator, Volume control, Recording control, Device manager, the
  date/time applet, a command prompt, and "show the log folder" all still open.
- [x] **MMTTY** starts with its `-t -s -u -r` switches. It stays Windows-only by
  decision (NY4I, 2026-08-21: not on macOS, and not on Linux either).
- [x] The **WINEXEC** function-key command still runs an operator command line,
  minimised as before.

**A FAILURE NOW SAYS SO.** WinExec's "less than 32 means it failed" was checked
at two of the seventeen old sites, so a mistyped path in the MP3 Player setting
used to do nothing at all with nothing in the log. Both routines log now -- so if
one of these does not start, `tr4w.log` should say why, and that line is worth
reporting.

**The decision that was here is DONE (NY4I, 2026-08-21):** `K6VVA_WK_DEBUG`
and the WinKeyer HTML debug facility are deleted -- *"we now have a wk_debug
extra flag"* -- and the program's last `wsprintf` went with them
(`fb26b49b`). Nothing to test: none of it had ever compiled.

### 16. One callsign validator: IsAGoodCall  (`d3d4d5b3`)

The three callsign REGEXES are gone -- `RX_CALLSIGN`, `RX_US_PREFIX`,
`RX_US_CALLSIGN` -- replaced by hand-written tests in `uCallSignRoutines`.
Measured over 234,467 real callsigns: four times faster than the pattern it
replaced and a strict SUPERSET of it (131 real calls it accepts that the regex
refused, none the other way). 254 of those callsigns are now a test fixture.

- [x] **Operator login** -- confirmed 2026-08-21 (NY4I). The only path whose
  behaviour genuinely changed: lower-case `w1aw` now takes the STRICT US check
  it used to skip, because the old `RX_US_PREFIX` had 'a' twice and no
  lower-case 'w'.
- [ ] **WSJT-X CQ decoding** (`uWSJTX.pas:557`) -- swapped from
  `IsValidCallsign` to `IsAGoodCall`. Marginal calls in the decode list are
  where a difference would show.

**If something looks wrong, the benchmark diagnoses it faster than a symptom
will:** `build\Build-Bench.ps1`, then run `test\bench\bench_callsign.exe` over
any list of callsigns -- it reports exactly which ones are accepted and refused,
rather than leaving us to infer it from behaviour.

### 17. The YCCC box -- the LPT half of this item is gone

The parallel port left TR4W on 2026-09-13 (`f2839f8c`). The YCCC SO2R+ box
(`uYCCCSO2R.pas`, a USB **HID** device) is a different transport and stays.

- [ ] **The YCCC SO2R+ box opens and switches.** HID, so a separate check.

### 18. Upgrading a 4.x station -- its settings arrive from `tr4w.ini`, once

Every setting lives in `settings\tr4w.json`. A 4.x `tr4w.ini` is read ONCE,
through the first-run conversion offer (`uLegacyIniPrompt`, which runs
`SeedMigratedCommandsFromIni` and `SeedBandPlanFromIni` in
`uRadioConfigApply`), and never consulted again. Run this on a machine with a
POPULATED 4.x `tr4w.ini` you can restore -- an empty ini proves nothing.

- [ ] **Accept the conversion, then restart.** Settings you had are in force
  and survive the restart -- try a drop-down (`ROW COUNT`), an integer
  (`AUTO-CQ DELAY TIME`), a check box and `DE ENABLE`.

- [ ] **`HOUR DISPLAY`, `RATE DISPLAY`, `DUPE CHECK SOUND`**: set each in
  Preferences, confirm it takes effect and survives a restart. [AGENT (NY4I,
  earlier): I am changing these but do not see any evidence of a change on the
  main window]

- [ ] **The band plan.** `tr4w.log` reads `[BandPlan] seeded N band(s) from
  tr4w.ini`, and the seeded values land on the RIGHT bands -- the seed
  re-derives each band from its frequency, the one thing that could put a
  memory on the wrong band. Then change one cutoff in the band plan editor, OK,
  restart: it sticks and shows under `bandPlan` in `tr4w.json`; a band with no
  values is ABSENT rather than three zeros. The band map still splits CW from
  phone on each band.

- [ ] **A contest wins over the station.** A contest `.cfg` carrying
  `FREQUENCY MEMORY` lines, or naming a Cabrillo category such as
  `CATEGORY-POWER`, is in force over the station's value.

- [ ] **Load a few real old contest `.cfg` files**: no "Invalid statement in
  config file" dialog, and no new `[Config] ... was REFUSED` lines.

- [ ] **Hand-edit one setting in `settings\tr4w.json`** and confirm TR4W
  honours it on the next start.

- [ ] **`tr4w.log` should be quiet.** `[ApplyStoredCommands] CFGCA refused "X"
  = "Y"` names a stored value TR4W would not accept. Worth one grep after a
  session.

- [-] **ACCENTED TEXT, IN A NON-ENGLISH CATALOGUE, AFTER TF.Format BECAME  **[WITHDRAWN 2026-11-01: TF C-sprintf facade/uCFormat gone 2026-09-14 (TF.pas:332 note); premise of WinAnsi->Format doubt removed. Spanish glance optional.]**
  PASCAL (2026-09-07). UNVERIFIED, AND I INTRODUCED THE DOUBT.**

  73 call sites in 27 units pass `PAnsiChar(WinAnsi(TC_SOMETHING))` as the
  FORMAT STRING to TF.Format. WinAnsi produces bytes in the machine ANSI code
  page, which was exactly right while TF.Format was Win32 wsprintfA.

  TF.Format is Pascal now, and uCFormat does `AnsiString(aFormat)` -- which
  tags those cp1252 bytes with DefaultSystemCodePage, i.e. UTF-8, before
  SysUtils.Format sees them. Whether the accented characters survive to the
  screen is NOT something the corpus or the unit tests can see: this is UI
  text, and the corpus compares ADIF and Cabrillo.

  **This is the exact bug class WinAnsi was written for** -- NY4I saw
  "Ultimo archivo de configuracion" with every accented letter doubled in
  Spanish on 2026-08-27.

  TO CHECK: run with a non-English catalogue (Spanish is the most complete)
  and look at any status line built with TF.Format -- the rate display, the
  QTC counter, the Telnet connect message. If they are mangled, the fix is
  probably that WinAnsi is now the WRONG call at those sites and they should
  pass the string straight through; that is a 73-site change and wants
  deciding, not guessing.

**Not a bench check, recorded so it is not lost:** serial-number padding is
DECIDED and NOT BUILT (NY4I, 2026-09-07) -- the width is the digit count of the
log's highest serial, so 142 QSOs export `001` to `142`. It changes exported
Cabrillo and ADIF and needs the corpus in front of it -- now issue #91.

### 22. Colors moved to JSON, and Ctrl-J is GONE

`uOption.pas` is deleted -- 960-odd lines, the last Win32 settings dialog. What
kept it alive was the Colors editor, which was never a Ctrl-J filter at all: it
was a different dialog wearing the same window, built from
`TWindows[TMainWindowElement]`, two rows per element, saved to `[COLORS]` in
`tr4w.ini`. Preferences now has a **Colors** page under Appearance.

**Why `[COLORS]` in the ini ever worked, which is worth knowing:** the config
loader is SECTION-BLIND. It reads every line of `tr4w.ini` in order regardless
of which `[SECTION]` heading it sits under. That is also what made the migration
exact -- the seed copies out of `TWindows` AFTER the load, so whatever the ini
said is already in force and there is no second parser to disagree with.

- [x] **Appearance -> Colors.** Fifty elements, each with a Text and a
  Background drop-down from the 18-color palette. Change one, OK, and check it
  repaints. Restart and check it stuck.
- [x] **Look at `settings\tr4w.json`** -- a `colors` object keyed by element
  name, values as SPELLINGS (`"YELLOW"`, not `15`).
- [x] **Your existing colors must survive.** On first run with an old
  `tr4w.ini`, the log should say `[Colors] seeded 50 element(s) from the loaded
  configuration` and the window should look exactly as it did.
- [x] **Ctrl-J.** Every menu route that used to open the old list -- Ctrl-J
  itself, Appearance, Colors, WinKeyer -- must open Preferences and nothing
  else. Nothing should open an empty list, and nothing should fail to open.
- [ ] **`QuickEditResponse` prompts still parent correctly.** They used to
  prefer `settingswindowhandle`, which only existed while the old dialog was
  open; that branch is gone and they parent to the main window. Trigger one
  (any prompt that asks for a value) and confirm it appears where it should.

**A stranding check that came out clean:** measured against comment-stripped
source there are ZERO live `csOld`/`csNew` rows -- every live row is `csOwned`,
`csJSON` or `csRem`. So no setting lost its only editor when Ctrl-J went. Six
rows LOOK like csOld in the raw file (`DISPLAY REFRESH`, `MULTIPLIER ITEM
WIDTH`, four `TAIL END *`), and all six are commented out.

**Counts that fell as a result:** ini writes 7 -> 6, ini reads 10 -> 8, Win32 UI
call sites 245 -> 236, non-UI platform 110 -> 107.

**What still touches `tr4w.ini`, and it is now only the seed path:** the
one-time readers that migrate an existing installation, plus three CFGCA rows --
`CLEAR DUPE SHEET` (an action trigger that must never persist) and `BAND` +
`SINGLE BAND SCORE` (contest-owned, going to the SQLite contest file).

### 23. TR4W offers to remove tr4w.ini -- once -- and the first resourcestring

Every station setting is in `settings\tr4w.json`. What remains of `tr4w.ini` is
a file read ONCE per installation to carry an existing configuration across, and
never again. So TR4W now asks, one time, whether to remove it.

**The wording states what has already happened before it asks for anything.** An
operator told "may I delete your configuration" reasonably says no; an operator
told "your settings have already been copied, this file is no longer read" can
answer the question actually being asked.

- [ ] **On a station WITH a `tr4w.ini`:** start TR4W. The prompt should appear
  once, after the window is up -- **and only when the first-run conversion
  offer was not declined in that run** (`FirstRunConversionDeclined`,
  `uProgramMain`): declining it leaves a `tr4w.json` of defaults, and offering
  to remove the ini then would offer to delete the only copy of the 4.x
  configuration. Say **No** -- it must not ask again on the next start, and
  `settings\tr4w.json` should carry `"keepLegacyIni": true`.
- [ ] **Then flip that back to `false` by hand, restart, and say Yes.** The file
  should be gone and a confirmation shown. **No `.bak` is made** -- that is
  deliberate ("There should not be any backups of the ini or anything else").
- [ ] **Restart again with everything you had set** -- radios, colors, band
  plan, DE ENABLE, auto-send count. All of it must survive the ini being gone.
  This is the real test of the whole migration and the reason to do it on a
  station you can restore.
- [ ] **Make the ini read-only and say Yes.** It should report that it could not
  remove it and carry on -- the file is ignored either way.
- [ ] **A station with no `tr4w.ini` must never see the prompt.**

**The corpus is the automated half of this.** The prompt sits AFTER the
`/EXPORT` Halt in `uProgramMain` for exactly that reason: a modal dialog in
headless mode would HANG every corpus run rather than fail it.

**First `resourcestring` in the program** (`src\uAppStrings.pas`). New dialogs
and message boxes declare their text there from now on, not as a `TC_` constant
in the nine per-language files. Nothing existing was converted -- that sweep
belongs with the translation work, not a feature commit.

### 24. WinKeyer -- the menu now lands on it, and an upgrading station gets its keyer back

**"Where did all those WinKeyer options go?" (NY4I, 2026-08-21).** Two separate
faults, and neither had lost a setting.

**1. The menu did not go anywhere in particular.** `RunOptionsDialog` has taken
a `CFGFunc` filter since Ctrl-J, and once every filter routed to Preferences the
parameter was ignored -- so Settings > WinKeyer opened Preferences wherever it
was last left. Every filter that names a page now maps to one:

| menu              | page                                         |
| ----------------- | -------------------------------------------- |
| Colors            | Appearance > Colors                          |
| Appearance        | Appearance                                   |
| WinKeyer          | **CW Settings** -- the keying-device library |
| Radio 1 / Radio 2 | Radios                                       |

- [ ] Settings > WinKeyer must land on **Hardware > CW keyers** (issue 264),
  with the keying devices list at the top. Pick the keyer, **Edit...**, and all
  seventeen options are there.
- [ ] Preferences search: type `winkey`. "WinKeyer and YCCC SO2R+ keyers" is
  listed with "CW keyers" at the right; choosing it opens Hardware > CW keyers
  with the list focused. Same for `WK`, `YCCC`, `keyer`, `switchpoint`.
- [ ] The nav tree shows Hardware > Radios, Rotators, CW keyers. CW Settings
  opens with the grey pointer line first, then Sending (Send CW ... key number)
  with no gap and nothing clipped. The CW keyers page shows its hint, then the
  pointer back to CW Settings.
- [ ] The Hardware page's longer introduction fits its 40 px label above the
  YCCC checkbox, including in a language where it wraps to three lines.
- [ ] Settings > Colors, Appearance, and the radio items likewise.

**2. The keyer LIBRARY was never seeded from the legacy settings, and this is
the real one.** The seventeen `WK` rows are `csJSON`, so an upgrading station's
WinKeyer settings were carried into the store and applied into `WinKeySettings`
-- the keyer KEYED correctly. But the editor does not read `WinKeySettings`; it
reads the device library, and nothing ever populated it. So every option was in
force and none could be seen or changed. Rotators already had this seed; keyers
did not.

- [ ] **On a station that had a WinKeyer configured before today:** start TR4W
  and look for `[Keyers] seeded "WinKeyer" from the legacy WinKeyer settings` in
  `tr4w.log`. CW Settings should then list one device.
- [ ] **Open it and check every value against what you had** -- port, keyer
  mode, sidetone frequency, weight, dit/dah ratio, lead-in, tail, first
  extension, key compensation, paddle switchpoint, and the six switches.
- [ ] **It seeds ONCE, into an EMPTY library only.** Restart again: there must
  still be exactly one keyer, not two.
- [ ] **A station that never enabled a WinKeyer must get an empty list** -- not
  a phantom device it has to work out how to delete.
- [ ] **Then key some CW.** The seed writes the device; `ApplyKeyerToWinKey`
  reads it back on the next start, so this is the round trip that matters.

**Note:** there is no "enabled" flag on a keyer DEVICE, deliberately -- whether
the WinKeyer is in use is a property of the PROFILE (`SetWinKeyerEnabled`). The
seed describes the device on the desk and nothing more.

### 26. The function-keys window is an LCL form -- TEST THIS ONE PROPERLY

**This window sends CW.** It is the first `tw_` tool window converted, two of the
three message-loop arms blocking `Application.Run` went with it, and none of it
is provable by build. Please give it a real session.

- [x] **F1 through F12 send.** Click each button and confirm the right message
  goes out -- this replaced `WM_COMMAND` / `BN_CLICKED` with `OnClick`, and the
  key code now comes from the panel's `Tag` rather than the control id.
- [x] **The CQ and S&P banks both show the right text.** Toggle mode and watch
  the captions change. `ShowFMessages` drives them now by setting `Caption`
  instead of invalidating an owner-draw.
- [ ] **AN AMPERSAND IN A CW MESSAGE.** Put `&` in an F-key message and check it
  shows as one `&`, not none and not two. `ShowFMessages` deliberately doubles
  it; a `TPanel` caption treats `&` the same way the owner-draw did, so the
  doubling had to stay. This is the single most likely thing to be wrong.
- [x] **Right-click a key** -> the one-item context menu, opening the editor on
  the RIGHT row. Do it while holding Ctrl and again holding Alt: the bank is read
  before the menu pops, precisely so releasing the modifier to click the menu
  does not change the answer (Issue #1001).
- [x] **Right-DOUBLE-click a key** -> the Alt-P editor straight to that row.
- [x] **The layout.** Twelve buttons across the width, with a wider gap after F4
  and after F8, resizing with the window. That arithmetic was copied unchanged
  from the Win32 `WM_SIZE` handler.
- [x] **Colours.** F1-F4 white, F5-F8 yellow, F9-F12 as before -- straight from
  the same `ButtonsColor` table the owner-draw read.
- [x] **The window still docks and remembers its place**, and closing it from the
  menu still works. It goes through the same `WndRect` / `WndVisible` /
  `CloseTR4WWindow` path as before; only the creation changed.
- [x] **Escape still belongs to the callsign field** while this window is open --
  it must NOT close the F-key row.

**What is left before `Application.Run` can replace the message loop:** the band
map's `WM_KEYUP` arm, and nothing else. That is the next piece of item 1.

### 27. Band map step 1: the model, before any form exists

**No UI change.** The band map is still the Win32 window; what changed is
underneath it. Design at `docs/BANDMAP_LCL_DESIGN.md` -- these are the three
defects that were provable by reading and did not need the new form.

- [x] **THE BIG ONE -- spots no longer vanish while the band map has focus.**
  Connect to a cluster, click INTO the band map list and leave it focused
  for a minute or two on a busy node, then click away (or into the callsign
  window). **Every spot that arrived while you were looking should now be
  there.** Before this change they were gone for good: `AddSpot` returned
  before inserting, and the buffer that was supposed to replay them was
  never filled by anything -- `InsertSpotBuffer` was declared, defined and
  never called. Cross-check against the telnet console, which always showed
  the lines.
- [x] **The rows still hold still while you have focus.** That half was
  deliberate and is kept -- the freeze now applies to the VIEW only. If the
  list starts re-sorting under the mouse, that is a regression.
- [x] **Ordinary spot flow is unchanged** -- new spots appear within about a
  quarter second, no more flashing than before, no less.
- [x] **The VFO cursor line still tracks the radio.** `uRadioPolling` used to
  set a global flag; it now calls `SpotsList.RequestRepaint`.
- [ ] **A logged QSO still turns its spot into a dupe**, and clearing the dupe
  sheet still un-dupes them.
- [x] **Deleting a spot** from the band map's context menu still works and the
  list is intact afterwards -- `Delete` had `try ... finally
  CriticalSection.Leave` with **no matching `Enter`**, so it released a lock
  it never took. Fixed here. This is the one item where a latent
  intermittent (two threads in the list at once) becomes less likely rather
  than visibly different, so there is nothing to see -- just confirm delete
  behaves.

**Added after the first bench attempt (NY4I, 2026-08-22 evening) -- the band map
showed nothing at all.** Three separate things, and the log settled all of them.

- [x] **BAND MAP ENABLE is RETIRED. Opening the window is what enables it.**
  `settings\tr4w.json` held `"BAND MAP ENABLE" : "FALSE"`, so
  `DisplayBandMap` refused every spot at the gate -- the log showed
  `BandMapEnable=0, BandMapWindowExists=1, FCount=49`: the spots were
  arriving and being thrown away. The cause is that one boolean was both the
  persisted setting AND the window's runtime flag, and `WM_DESTROY` wrote
  False to it -- so **closing the band map turned the feature off and the
  next settings save persisted that.** Opening Preferences to change the
  cluster re-applied the stored FALSE over the live TRUE.
  `BandMapEnable` is now a function returning
  `tWindowsExist(tw_BANDMAPWINDOW_INDEX)`, the command is `csRem`, and the
  Preferences checkbox is gone. **Test: open the band map -- spots should
  appear. Close it and reopen it, repeatedly, including with a trip through
  Preferences in between. It must never go dead again.** The stale FALSE
  still in your json is now ignored rather than obeyed.

- [x] **The Preferences band map page lost a row.** "Show the band map" is gone
  and everything below it moved up 38px. Check the page still reads
  properly and nothing is clipped or overlapping.

- [ ] **The log should be readable again.** 1,287 of the 9,810 lines in that
  run were `[DisplayBandMap]` trace, ~2,600 of them before the window even
  existed -- my regression: the repaint token stays raised until Display
  actually paints (deliberately, so spots that arrive while the window is
  shut are drawn when it opens), but with no window it never paints, so the
  250 ms timer called `DisplayBandMap` forever. The timer now returns early
  when there is no band map window, WITHOUT consuming the token. **Test:
  run for a few minutes with the band map CLOSED and confirm `tr4w.log` is
  not full of `[DisplayBandMap]` lines.**

- [x] **Minimise TR4W with the band map open and a busy cluster running.** The
  tool windows are owned popups, so Windows hides the band map with its
  owner -- and until now that hidden window still cost a full render four
  times a second. The refresh timer now skips a window that is not visible.
  **Restore TR4W and every spot that arrived while it was down should be
  there immediately**, because the skip does not consume the repaint token.
  Watch for a stale or empty list on restore; that would mean the token
  logic is wrong.

- [ ] **Leave it minimised over a decay boundary** (a minute or more). Spot ages
  must still advance -- `DecrementSpotsTimes` is model work and still runs;
  only its repaint waits. Restore and check the age colours are right, not
  a minute behind.

- [x] **DX cluster logging was never broken** -- 56 `[Telnet RX]` lines were in
  that log, buried under the flood above. Nothing to fix; noted so it is
  not re-reported.

**What did NOT change, deliberately.** `UpdateSpotsMultiplierStatus` still runs
on the paint path -- a CTY prefix resolution per spot per repaint. Moving it
needs the full list of places the LOG changes, and `UpdateWindows` demonstrably
covers QSO-logged, log-load, network QSO and WSJT-X but **not** an in-place log
edit. A stale multiplier flag shows up as WRONG SCORING, not as an error, so it
is carved out into its own change rather than guessed at here.

### 30. Application.Run -- THE PIVOT.  Test this harder than anything before it

**TR4W no longer owns its message loop.** `Application.Run` does. Nothing in
this section is provable by a build, a lint or the corpus -- the corpus runs
headless `/EXPORT`, which halts before any GUI init, so it says nothing at all
about this change. Branch `phase3c-application-run`.

**If something feels wrong that is not listed here, say so before rationalising
it.** Four things that used to be answered by one loop are now answered by four
different LCL mechanisms, and the failure mode of each is "a key does nothing"
rather than a crash.

- [x] **EVERY MENU SHORTCUT.** All 101 rows of `ACCELERATORS` are now matched in
  an `AddOnKeyDownBeforeHandler` instead of by `TranslateAccelerator`. Work
  down the menus and try the ones you actually use -- Alt+X, Ctrl+J,
  Ctrl+Alt+B, Ctrl+W, the Ctrl+Shift+digit window shortcuts. A shortcut that
  does nothing is the signature failure of this change.

- [ ] **The same shortcuts with a TOOL WINDOW focused.** The handler is
  application-wide by design, so Ctrl+Shift+1 should open the dupe sheet
  whether the callsign field or the band map has focus.

- [ ] **Ctrl-C / V / X / A / Z in the DX cluster command field** must still
  paste and copy, NOT fire Execute Config File or Clear Mult Sheet
  (issue #23). This is now a focus test rather than a message test. [AGENT - ESCAPE closes the dxcluster without confirmation - That is too drastic a step. We should confirm. Also note that after this, when I selected the now unchecked DX Cluster from the Windows menu, the window did not appear. But looking at the menu again, it was checked. I had to select a now-checked DX cluster option for it to appear. Selecting the unchecked DX cluster in the window should ALWAYS show the window - goes for all others too]

- [ ] **The numeric keypad as CW memories**, if you use them
  (`KEYPAD CW MEMORIES`). They fire whatever has focus.

- [ ] **F10 does nothing**, as before -- it must not open the menu bar.

- [ ] **QUICK QSL -- and a deliberate narrowing.** `\` and `=` still QSL while
  you are typing a callsign. They no longer fire while a TOOL WINDOW has
  focus: type a call, click into the band map, press `\` -- nothing happens,
  where it used to QSL. There is no application-wide KeyPress hook, and
  QuickQSL does nothing unless the call window has text, so it moved onto
  the entry fields. **If that edge case matters to you, say so** -- it can
  come back, at the cost of a `VkKeyScan` and a keyboard-layout assumption.

- [ ] **A fault must not take the session down.** The recovery wrapper is an
  `AddOnExceptionHandler` now, same 10-faults-in-a-minute limit. Hard to
  provoke deliberately; what to watch for is the OPPOSITE failure -- a
  dialog appearing for an exception that used to be swallowed and logged.
  `grep AppException tr4w.log`.

- [ ] **Shutdown.** `HamScoreShutdown` moved into `tr4w_ShutDown`. It was a
  `finally` below the message loop, which **could never have run**: TR4W
  exits through `ExitProcess`. So this is the first build in which the
  HamScore uploader is actually stopped cleanly -- watch for a hang or a
  delay on exit that was not there before.

- [x] **Long soak.** Leave it running for a session with a cluster connected.
  The loop had its own fault recovery for a reason.

**Still Win32, deliberately, and not blocked by any of this:** the main menu is
a raw `HMENU` of ~181 items attached with `SetMenu`, and it stays one. The
accelerator handler reads the same `ACCELERATORS` table the menu captions are
drawn from, so there is still ONE source of truth and the menu can convert on
its own schedule rather than being dragged into the pivot.

### 31. The dupe sheet is a form and a TDrawGrid  (`uDupeSheetForm`)

NY4I confirmed the window itself on 2026-08-24 -- both sheets open, refill on a
worked station, follow band and mode, resize and close on Escape. **What is
below was changed AFTER that sitting and he was remote when it landed, so none
of it has been seen.**

- [ ] **The title, on a REOPEN.** Open a dupe sheet, close it, open it again.
  Both times it must read `Radio 1 Dupesheet - 10m-CW`. The first open was
  always right; it was the second that showed the bare menu text (NY4I:
  "it just states Radio 1"), because `OpenTR4WWindow` wrote the native title
  with `SetWindowTextW` behind the LCL's back and left `Caption` stale, so
  the form's own later assignment of the SAME string was compared, found
  equal, and dropped.
- [ ] **The stations window title, on a reopen** -- same fix, same mechanism,
  and it had the identical latent bug: "Stations in CW mode" is likewise the
  same string every time it is set. Must not revert to the menu text.
- [ ] **Every other converted tool window still gets its caption.** The fix is
  in the GENERIC opener, so the band map and the function-keys window take
  the new path too. They must still be titled from the menu.
- [ ] **Two dupe sheets at once, both correct.** This is the first converted
  window with more than one instance. Open both, work a station on each
  radio's band, and check each sheet shows ITS radio's calls with ITS radio
  in the title.
- [ ] **Retirement of `COLUMN DUPESHEET ENABLE`.** Setting it in a `.cfg` or
  `tr4w.ini` must still LOAD WITHOUT AN ERROR (it is a retired command, `uCFG.RETIRED_COMMANDS`)
  and must have no effect. It must not appear in Preferences. `tr4w.json`
  may still hold the key from before the retirement; that is inert.

**Not asking whether it opens** -- see the note at the head of this file.

### 35. Super Check Partial is a form, and the dupe sheet moved under it  (`uMasterForm`, `uCallGrid`)

**Neither has been seen since this change.** The dupe sheet WAS confirmed on
2026-08-24 (section 31) and was then refactored onto the shared grid -- now
`TFlowGrid` (`uFlowGrid.pas`) -- so its confirmation no longer covers the code
that runs. Re-check both. The SCP cell buffer underneath was rebuilt on
2026-10-17 (pointer audit P7, `24f336c2`), which "SCP fills as you type" now
covers too.

- [x] **SCP fills as you type.** Type three or more characters of a callsign
  with the SCP window open; partial matches appear. Fewer than
  `SCP MINIMUM LETTERS` shows nothing, and the window hides itself when the
  callsign is too short, exactly as before.
- [x] **Dupes are painted and the text inverts.** A partial match already
  worked on this band and mode must show in `SCP DUPE COLOR` with white
  text; everything else plain on the window background.
- [ ] **IT STOPS AT WHAT FITS AND DOES NOT SCROLL.** That is the old behaviour
  (`MaxItemsInMasterListBox`), now `TFlowGrid.LimitToVisible`. Make the
  window small with a common partial like `K1` and confirm it fills and
  stops rather than growing a scrollbar. Then make it BIG and confirm more
  matches appear -- the capacity is asked for, not cached, so a resize must
  change how many the next keystroke shows.
- [ ] **Opening SCP with `SCP MINIMUM LETTERS` at 0 still sets it to 3.** A
  config write from a window-open; kept as it was, flagged as a shape not to
  copy.
- [ ] **The dupe sheet still behaves as it did in section 31** -- both sheets,
  refill on a worked station, follow band and mode, reflow on resize.
- [ ] **The two windows read the same way.** SCP, the dupe sheet and the band
  map all flow DOWN THEN ACROSS now. Confirm none of them reads across-then-
  down, which would be the one arithmetic slip this extraction could hide.

### 36. All five remaining-multiplier windows are forms  (`uRemMultsForm`)

One dialog procedure served `tw_REMMULTSWINDOW_INDEX` and the four fixed-type
windows; there are five instances of one form class now. **None seen.**

- [x] **Open all five.** Remaining mults, and the DX / zone / domestic / prefix
  windows. Each must show ITS OWN multiplier type, and the generic one must
  follow `RemainingMultDisplay` when you swap it (Alt-M or the menu).
- [ ] *(2026-11-22: worked cells no longer fade -- a flat black cell, white text;
  see "THE MULTIPLIER WINDOWS ARE FLAT". The ERASE and NONE halves stand.)*
  **Worked multipliers fade, needed ones are plain.** In `HILIGHT` mode all
  multipliers are listed and worked ones are gradiented to white with white
  text. In `ERASE` mode only NEEDED ones are listed at all. `NONE` empties
  the window.
- [ ] *(2026-11-22: the fade and this question are SUPERSEDED -- the worked
  cells are a flat black fill with white text; see "THE MULTIPLIER WINDOWS
  ARE FLAT" near the top. Left for you to remove.)*
  **THE FADE COLOUR IS A QUESTION FOR YOU.** The original picks it with
  `tr4wColorsArray[tr4wColors(Ord(rmt))]` -- the MULTIPLIER TYPE's ordinal
  used as a colour index, so a faded prefix and a faded zone differ for no
  stated reason. It is reproduced exactly rather than "fixed" unseen. Say
  whether the colours are meaningful to you or whether they should become
  one deliberate colour.
- [ ] **Clean sweep.** When every multiplier is worked, the congratulations
  message takes the window.
- [ ] **Column width follows SHOW DOMESTIC MULTIPLIER NAME** on the generic
  window (wider when names are shown or the contest does prefix mults).
  **It does NOT on the other four** -- they were given the base width once
  at creation and never followed the setting. That inconsistency is
  preserved; tell me if it should not be.
- [x] **Work a multiplier and watch it fade without reopening the window.** The
  text and the worked flag are resolved at PAINT time, not at rebuild, so
  this is the check that the resolution seam is wired.
- [ ] **The zone window numbers from 1, except EUHFC which numbers from 0.**

### 37. THE MAIN WINDOW'S FORTY-TWO ELEMENTS ARE LCL CONTROLS — test this like section 30

The single largest visible change of the conversion. Every static on the main
window -- band, mode, frequency, rate, totals, the status indicators, the radio
rows -- was a Win32 STATIC painted by TR4W's own WM_CTLCOLORSTATIC handler.
They are LCL TPanels now and they paint from their own properties. **Nothing
below has been seen.**

**If something on the main window is the wrong color, blank, mispositioned or
the wrong size, this is the change that did it.**

- [ ] **Everything is there, in the right place, at the right size.** Compare
  against a screenshot of the previous build if you have one. The positions
  come from the same TWindows[] table and the same `ws` arithmetic; the
  FONT is now built from the same three numbers instead of an HFONT, and a
  wrong sign on the height would show as visibly larger text.
- [ ] **The sunken borders.** defStyle carries SS_SUNKEN and that is
  `BevelOuter = bvLowered`. With `NO BORDER = TRUE` they should be flat, as
  before.
- [ ] **The QSO number's bigger font.** It is the one element with its own --
  Lucida Console, ws+3. FW_EXTRABOLD has no LCL counterpart and is now
  fsBold; say if it reads lighter.
- [x] **The auto-send arrow.** Down arrow, and it MOVES as the character count
  changes. Set `AUTO SEND CHARACTER COUNT` above 0 in CW.
- [x] **THE FIVE LIVE COLOURS.** These were re-evaluated on every repaint by
  DrawWindows and are now pushed when the state changes. Each needs
  exercising:
  - **PTT** goes red on radio 1, yellow on radio 2, while transmitting.
  - **WSJT-X** green when connected, red when not, and the element hides
    when WSJT-X goes away.
  - **Dupe info** takes its state colour when Alt-D reports a dupe, and
    clears.
  - **Radio 1 / radio 2 rows** turn the alert colour when that radio
    disconnects and back when it reconnects. **This one has no text write
    behind it** -- it rides on a new main-thread job (mtRadioAlertColors),
    so it is the most likely of the five to be missed.
- [x] **The frequency display tracks the radio.** It is written from the
  POLLING THREAD and now travels through uPanelUpdate's coalescing queue
  (puElement) rather than SetWindowTextW on a handle -- because an LCL
  control paints from a property and a handle write would leave it stale.
  Watch it follow the VFO continuously, and go blank on disconnect.
- [x] **Colour scheme changes still reach the main window** (Preferences ->
  colours). RefreshMainWindowColors pushes the elements now.
- [x] **THE INITIAL EXCHANGE FILLS.** With `INITIAL EXCHANGE` set to Zone, type
  a callsign and the zone must appear in the exchange field. Found broken on
  the bench 2026-08-24 (NY4I: "I enter AF4O, the zone in the exchange is
  not displayed... That was working earlier") and fixed the same evening:
  `SetMainWindowText(mweExchange, ...)` reached a nil panel, because the
  creation loop skips `mweiStyle <= 2` and the entry fields are TEdits, not
  panels. Two siblings were dead the same way and are worth checking too:
- [ ] **The exchange field CLEARS when the operating mode changes** (Ctrl-Enter
  between CQ and S&P with something typed in it).
- [ ] **WAE QTC puts the callsign into the call field** (`LOGWAE:177`), if you
  run WAE.
- [x] **Greying still works:** the inactive radio's row in two-radio mode, the
  WinKey indicator, and the quick-display FLASH (which is
  still an enable/disable toggle -- see LOGWIND).

### 38. Injected keystrokes are deferred calls now

Each was a PostMessage into an entry field, and the POST was doing real work --
deferring the action until the current message finished. That deferral is kept
through Application.QueueAsyncCall; what went away is the synthetic keystroke.

- [ ] **The trailing space in the exchange field** (space bar at the end of an
  exchange that does not already end in one).
- [ ] **MMTTY double-click pastes a callsign into the call field AND FOCUSES
  IT.** The focus half never worked: the old code posted WM_SETFOCUS, which
  tells a window it has gained focus rather than giving it focus. If the
  caret now lands in the call field where it did not before, that is the
  fix, not a regression.

### 39. The WSJT-X indicator is driven by domain state  (`uWSJTXState`, `uStateBridge`)

First slice of the domain layer -- one boolean, one writer, one indicator,
chosen because it proves the whole path with almost nothing to get wrong. The
listener thread no longer names a widget.

- [x] **Start WSJT-X: the indicator appears and goes green.**

- [x] **Stop WSJT-X and the box stays RED. FIXED 2026-08-26, wants a look.**
  It used to disappear entirely, which NY4I reported and which was the same
  defect as the box staying red while the link was up: the indicator tracked
  the LINK when it should track the SETTING.

  **The rule now: `WSJT-X ENABLED = TRUE` shows the box, always. Its COLOUR
  says whether the link is live -- green connected, red not.** Disabled
  hides it. NY4I settled it: *"the normal user is not in development mode --
  wouldn't the red indicator show that. We should put WSJTX in that box
  regardless if it is red or green."*

  That also closes the old open question of how long red shows before it
  hides: while enabled, it does not hide.

  **It earns its keep immediately.** A wrong multicast group in WSJT-X
  reaches TR4W as complete silence -- the join succeeds and nothing ever
  arrives (this is exactly what happened on 2026-08-26). Under the old
  behaviour the only sign was a box that was not there, which is
  indistinguishable from the feature being off. Red says it.

  **Check:** enabled with WSJT-X down -> red box; start WSJT-X -> green
  within a heartbeat (~15 s) with no radios needed; untick WSJT-X ENABLED
  in Preferences -> box goes immediately, not at the next heartbeat.

- [x] **Start TR4W with WSJT-X ALREADY RUNNING.** A heartbeat can arrive before
  the main form exists; InstallStateBridge brings the view into line once at
  install for exactly that case, and it is the half most likely to be wrong.

- [ ] **It does not flicker.** A heartbeat arrives every few seconds and setting
  the state to what it already holds must notify nobody.

- [x] **DISABLE WSJT-X IN PREFERENCES AND THE BOX GOES OUT. CONFIRMED
  2026-08-24 (NY4I): "restarted it, box goes out now."** First bench
  confirmation of the domain layer -- state object, notification, bridge and
  view, end to end.
  Original report and fix: Found on the bench
  2026-08-24 and fixed the same evening: `Stop` closed the sockets without
  telling `WSJTXState`, so the indicator stayed GREEN with nothing behind
  it. The state is cleared in `Stop` now, before the sockets close and
  outside the `started` guard. **Re-enable and confirm it comes back green
  when the first heartbeat arrives -- not the moment the server binds.**

- [x] **Saving Preferences with WSJT-X disabled no longer logs
  `JoinMulticastGroup called but UDP server not active`.** It fired on every
  Save. A warning that appears during correct operation is one people learn
  to ignore.

  - [x] **DONE 2026-08-26 -- config changes are logged at DEBUG.** NY4I:
    *"it would help if we are running DEBUG or higher to log when a command
    is changed."* Both storage paths report, which matters because they are
    not one path: `SetCFGCommandValue` covers the ini rows and
    `TStoredSetting.TrySetText` the 226 in `tr4w.json`. A line in only one
    would have answered the question for a fraction of the settings and
    said nothing about the rest.

        [Config] BAND MAP DECAY TIME = 20 (stored in tr4w.json)
        [Config] SCP MINIMUM LETTERS = 99 REJECTED -- not applied, not stored

    **The rejection line is the half worth having.** A value CheckCommand
    refuses was previously discarded with nothing anywhere to say why, so a
    setting the operator typed could simply vanish. DEBUG rather than INFO
    because one OK on a Preferences page can write dozens of rows.

- [x] **The WSJT-X indicator was too narrow for its own text. FIXED
  2026-08-26, WANTS A LOOK.** NY4I: *"The WSJTX letters are too big for the
  field."*

  Not the font -- the FIELD. `mweWSJTX` was declared `mweiWidth: 03` and the
  text written into it is the literal `'WSJTX'`, five characters
  (`uStateBridge.pas:106`). It never fitted.

  **SMALLER FONT, NOT A WIDER CELL** -- NY4I's call, 2026-08-26. Widening it
  (tried first, reverted) pushed `QSO B4` from x=11 to x=13, and moving a
  row of the main window that is otherwise exactly where it has always been
  is a bigger change than the defect. **The geometry is untouched.**

  The size is DERIVED, not picked: the same base every other element gets,
  scaled by cells-over-characters (3/5), with a floor of 8. So it tracks
  the operator's FONT SIZE setting and the window scale rather than being
  right at one size and wrong at every other.

  **Confirm by eye**: start with WSJT-X running so the indicator shows.
  Check it fits, that it is still readable, and that it still looks right
  at a different FONT SIZE. No automated gate covers main-window element
  geometry -- `Lint-FormOverlap` only sees designed `.lfm` forms, and these
  elements are a table in `VC.pas`.

### 40. Two multi-op message-loop defects fixed, and the silent drop now reports

`uNet.pas`. Multi-op only -- **not** the DX cluster; those are unrelated
subsystems and the only place they touch is the spot-forwarding call fixed
below. Needs a real multi-op session; nothing automated reaches any of it (there
is no `uNet` test at all).

- [ ] **A spot announced by another operator still reaches the cluster**, and
  **the QSO behind it in the same segment still arrives.** The spot arm
  advanced by 264 bytes for a 48-byte message -- an overshoot of 216 -- so
  one network-forwarded spot desynchronised the rest of that buffer. This is
  the fix most likely to be observable.
- [ ] **When one station drops off the network, the others' QSOs still arrive.**
  The disconnect arm overwrote the recv byte count with a client index, so
  the loop exited early and discarded whatever followed the notice.
- [ ] **Watch `tr4w.log` for `[Net] Unrecognised message id`.** New. If it never
  appears, the framing is holding. **If it does, capture the log** -- it
  names the id and the offset, and it is the first evidence this program has
  ever produced for a class of loss that was previously invisible.
  **Not a defect, do not re-report:** `NET_MESSAGESTATE_ID` is sent and received
  only under `{$IF OZCR2008}`, and that is `False` -- so no shipping TR4W emits it
  and the missing receive arm cannot fire. It was briefly reported as live during
  this session and that was wrong: the `SetTimer` that would arm it is inside the
  same conditional (`uCWKeyerCPU.pas:87`). The residual hazard is cross-build
  only -- `tr4wserver` relays the id ungated, so a client compiled WITH the switch
  would feed standard clients something they cannot advance past.

### 42. Accelerators no longer reach past a modal dialog

Found on the bench 2026-08-24 (NY4I): with a dialog open, ESC did not close it
and the main window reacted instead; TAB turned the exchange field green, which
is search-and-pounce.

ESC and TAB are both accelerators (`uAccelerators.pas:170` -> `menu_escape`,
`:174` -> `menu_spmode_ortab`), and `Application.NotifyKeyDownBeforeHandler`
fires for EVERY `TWinControl` in the application -- so the hook matched them on
a dialog's controls, posted `WM_COMMAND` to the main window, and swallowed the
key. Suppressed now while a modal form is active.

- [ ] **ESC closes a dialog** and the main window does NOT react. Try several:
  Preferences, Edit QSO, Send Spot, the message editor.
- [ ] **TAB moves between controls inside a dialog** and does NOT put the main
  window into search-and-pounce.
- [ ] **ACCELERATORS STILL WORK FROM A MODELESS TOOL WINDOW.** This is the half
  that must not have been broken by the fix: with focus in the band map,
  stations, a dupe sheet, SCP or a remaining-mults window, Alt-B / Alt-V and
  the other accelerators must still fire. The guard is on MODAL forms
  specifically, not on "any form that is not the main window", because tool
  windows are separate forms too.
- [ ] **And they still work from the main window itself.**

---

### 44. The radio panels are LCL forms -- and colour used to mean state

Converted 2026-08-25.  Everything here needs a rig on the bench; none of it is
provable by the unit tests, the lints or the corpus.

- [ ] **Both VFO rows track the rig**, on Radio 1 and Radio 2, and the
  **RIT figure** and **both mode labels** with them.  These five writes were
  raw cross-thread `SetDlgItemText` / `SetWindowText` until the commit
  before this one; they now travel through `uPanelUpdate`.
- [ ] **The INACTIVE VFO row is greyed.**  102/104 really do mean
  enabled/disabled, and a `TLabel` greys natively.
- [ ] **RIT / XIT / SPLIT go YELLOW when the rig has them on.**  THIS IS THE
  ONE TO WATCH.  The dialog got the colour by returning a yellow brush from
  `WM_CTLCOLORSTATIC` for an ENABLED control, so `EnableWindow` was doing
  two jobs at once -- recording the rig state AND colouring the label.  An
  LCL label has no such coupling, so the flag is explicit state now and the
  colour follows from it.  Behaviour-preserving, and no compiler can check
  that claim.
- [ ] **The ACTIVE radio's panel is tinted light blue**, and the tint MOVES when
  the active radio changes.  That was two `InvalidateRect` calls in
  `LOGSUBS1` making `WM_CTLCOLORDLG` run again; it is
  `RadioPanelsRefreshActive` now.
- [ ] **The status line still shows connection failures in red** -- the
  `AUTH FAILED` path in `uRadioPolling`.
- [ ] **Both panels remember their position** across a close and reopen, and
  across a restart (the `BoundsRect` fix, section 43).
- [ ] **Escape closes each panel**, which a `DialogBox` gave away free.

**Watch the poll cost.**  `PostPanelEnable` coalesces on (panel, control id) and
the RIT/XIT/SPLIT posts run on EVERY poll, at rates down to 10 ms.  A steady
state should cost nothing.  If the UI feels heavy with two rigs polling fast,
that is the first place to look.

---

### 45. The multi-op link runs on Indy -- NEEDS A SECOND STATION

Converted 2026-08-25.  **This is the one section in this file that cannot be
tested solo**, and the one where a regression costs somebody else's log.

- [ ] **Connect to TR4WServer**, with the right password.  The handshake moved
  into TNetClient.Connect: ten bytes of password, then a four-byte
  acknowledgement.  The `Sleep(200)` that used to sit between them is gone --
  a blocking read waits properly.
- [ ] **A WRONG password still says so.**  The server answers 'PASS' and the
  operator gets TC_CONNECTTOTR4WSERVERFAILED, as before.
- [ ] **Two stations logging at once**: QSOs, mults, serial numbers, the station
  status list, intercom messages and spot forwarding.  Every message arm is
  byte-for-byte the code that ran before; what changed underneath is only how
  the bytes arrive.
- [ ] **Pull the network cable.**  The link drop now arrives as an EVENT from the
  reader thread rather than as a zero-length recv, and auto-reconnect still
  runs off the window's WM_TIMER.  Confirm it reconnects.
- [ ] **Close the network WINDOW while connected, and keep logging.**  This is
  the whole point of the change: the window used to BE the socket's event
  sink (WSAAsyncSelect posted WM_SOCK_NET to it), so it could not be closed
  or converted.  The link must now be entirely independent of it.
- [ ] **Watch tr4w.log for `[Net] stream desynchronised`.**  It should never
  appear.  If it does, the buffer was discarded to resynchronise and
  something upstream sent an id this build does not know.

**What to watch hardest: partial records.**  A read can end mid-message, and the
tail is now KEPT and completed by the next read instead of being logged and
dropped (bench queue 40 asked for exactly this).  That is a fix, but it is the
kind of fix that shows up as a rare, weird QSO if it is wrong.

---

## Findings — bench run 2026-08-20 (NY4I)

Defects found while working the list above. **A finding is not a checklist item.** They
are written down here rather than in the checklists because a checklist item is
a question and these are answers.

### F1 — a stray character appears before a message with a blank caption — **ANSWERED: the command delimiters; PARKED behind the JSON/F-key rewrite**

**Seen:** F5 saved with the command `EXCHANGERADIOS` and **no caption**. The
function-key display shows *"a random character before the word
EXCHANGERADIOS"*. With a caption present the command is fine.

Screenshot: `C:\Users\toms\Pictures\Screenshots\Screenshot 2026-08-20 112902.png`

**ANSWERED 2026-08-21: it is the command delimiters, drawn raw. It is NOT the
length-byte bug, and it is NOT new.** The suspicion below was that "a random
character" is the signature of a length byte read as text, because this area had
produced exactly that once (`CQ CW MEMORY F5<A4><AE>6w=`, an unterminated
`ShortString` read past its length). It is not the same defect.

A message is STORED with its control characters in it. A command is bracketed by
`ControlC`/`ControlD` -- `<03>EXCHANGERADIOS<04>` is how `tr4w.ini` spells it,
and `CfgCmd.SniffOutControlCharacters` turns that spelling into the two real
bytes on load, which is what `uProcessCommand.FoundCommand` then parses.
`uFunctionKeys.ShowFMessages` puts the STORED string on the button
(`uFunctionKeys.pas:319`/`:323`), so both delimiters are drawn, each as a
missing-glyph box. The screenshot shows one before the word and one after.

A caption hides it because the caption is displayed INSTEAD of the message, so
the blank-caption path is not a length-zero read going wrong -- it is simply the
only path that shows the message itself. The D7 tree's `uFunctionKeys.pas` does
the identical thing, so this is original behaviour, not a port regression.
`uAltP`'s message column (`uAltP.pas:312`/`:316`) has it too.

**PARKED, deliberately, and not fixed (NY4I, 2026-08-21):** the function-key
messages are moving to JSON and the way commands are processed is being redone.
The control characters ARE the storage format, so a display-side strip written
now is thrown away by that work -- and worse, it would hide the question the
rewrite has to answer, which is how a command should be represented once the
message is no longer a byte string with markers in it. Park it there.

Note this also settles the struck checklist item in section 1 -- the question was
never whether a blank caption should REMOVE the key; the character it renders was
typed, just not by the operator.

### F2 — the window control dialog opens a system menu instead of flashing — **ANSWERED: that menu is the accept path, by design**

**Seen:** *"Selecting a window here activates the window but opens the menu with
maximize, minimize, close, etc."*

**ANSWERED 2026-08-21: the system menu is the ACCEPT path, and it is the
original design.** It does not come from the dialog and it is not the flash.
Once a window is chosen, `MainUnit.pas:4429` sends the chosen window `$313` --
`WM_POPUPSYSTEMMENU` -- at its own top-left corner. That IS the mechanism behind
section 3's remaining checklist item "OK then lets you move the chosen window":
the operator is meant to pick Move from that menu. The D7 tree has the same line
at `MainUnit.pas:3965`, so nothing about it came from the LCL conversion.

The selection-change handler is correct as written --
`uWinManagerForm.lstWindowsSelectionChange` calls `Windows.FlashWindow`, which
inverts the target's caption and does not activate anything. So there is no
defect proven here, and the reading is that the menu was seen after ACCEPTING a
row (double-click, OK or Enter) rather than after merely moving the selection.

**Not closed, because one half is still a bench question:** does moving the
selection with the arrow keys, without accepting, flash the window and nothing
else? If it does, F2 is a misreading of intended behaviour and can be deleted.
If a system menu appears on selection alone, the diagnosis above is wrong and
that is worth knowing.

**NEEDS REWRITE -- NY4I** (section 3): *"There is no way to move with arrow
keys as when I press OK, the window control daughter menu appears and the arrow
keys navigate in that menu (up and down)."*

### F4 — Edit QSO is dirty before you touch it — **FIXED, needs a bench pass**

**Seen:** *"I opened the edit dialog but made no changes. Save was already
enabled upon dialog open and I was prompted to save upon close even though I
changed nothing."*

**Cause, and it is one line.** `uEditQSOForm.pas` enabled Save unconditionally in
`OnShow`, directly contradicting the comment sitting above it:

```pascal
// Save starts disabled and every field's OnChange turns it on, exactly as
// the WM_COMMAND EN_CHANGE / CBN_SELCHANGE / BN_CLICKED arm did.
btnSave.Enabled := True;        // <-- said True
```

D7 enables it **only** from that message arm --
`EnableWindowTrue(hwnddlg, FLD_SAVE_BUTTON)`, `C:\TR4W\tr4w\src\uEditQSO.pas:439`.
So this was a port regression, not a design choice.

**It matters more than a spare button**, which is why it is written up rather
than just fixed: in D7's design the Save button's enabled state **is the dirty
flag**. The dialog keeps no other record of whether anything changed. Enabling it
on open did not merely offer a pointless Save -- it destroyed the only
change-tracking the dialog has, which is exactly why F6 could not work.

The second symptom had a second cause: the "Save changes?" prompt lived inside
`SaveQSOToEditableLog` and was never guarded by whether anything had changed. It
has moved to the UI layer -- see F6.

### F6 — Escape after a change does not prompt — **IMPLEMENTED as NEW behaviour**

**Seen:** *"Hitting ESC after a change does not prompt for saving"*, and then
*"I do have edit confirm enabled so when I change a field and hit esc, I should
be prompted."*

**Said plainly: D7 did not do this either.** Its `WM_CLOSE` was a bare
`EndDialog(hwnddlg, 0)` and discarded silently. So this is a REQUESTED FEATURE,
not a restored regression, and it is recorded that way so nobody later reads it
as a port defect.

**What the manual says, and it is right.** `CONFIRM EDIT CHANGES` is documented
against editing "one of your five most recent QSOs (i.e., the QSOs in the
editable log) using the alt-E command". The Edit QSO dialog **is** that editor
today -- `MainUnit.pas:6026` opens it from the editable log via
`IndexOfItemInLogForEdit`. The DOS-era in-place line editor that used to serve
Alt-E, `EditWindowEditor` in `help.pas`, has its whole body inside a 387-line
block comment (lines 1225-1612) and both of its callers are commented out too,
so `uEditQSO.pas` is the only live reader of the setting. (The manual's "five" is
the array bound `NumberEditableLines`, not the selectable row count; NY4I's note
that it should read "the number of most recent QSOs to show" applies to the
DISPLAY, and see the roadmap note about replacing that setting with a resizable
log window.)

**How it is wired.** The confirmation moved out of `SaveQSOToEditableLog` and
into the form: `ConfirmSave` is asked once by `btnSaveClick`, and
`HandleCloseQuery` covers Escape, Cancel and the window's X together (Escape
reaches it because `btnCancel` has `Cancel = True`). A routine that writes 340
lines of binary into the contest log should not also be deciding whether to ask a
question, and with two ways to reach a save it would otherwise have prompted
twice for one action.

Behaviour now, all gated on `CONFIRM EDIT CHANGES`:

| Action              | Nothing changed            | Something changed                                                |
| ------------------- | -------------------------- | ---------------------------------------------------------------- |
| Save button         | unreachable (disabled)     | "Save changes?" -> Yes writes, No returns to the dialog          |
| Escape / Cancel / X | closes silently, as before | "Save changes?" -> Yes writes and closes, No discards and closes |

A save that FAILS does not close -- the operator would otherwise lose the edit to
a validation refusal they never saw resolved.

**To verify on the bench:** all six cells of that table, plus
`CONFIRM EDIT CHANGES = FALSE` giving the old silent behaviour on every one.

### F7 — RIT, XIT and SPLIT show yellow with no radio attached

**Seen:** *"While testing and no radio attached, when the radio window is
opened, the RIT XIT and SPLIT panels are highlighted yellow as if they were
on."*

**This is the one that lands on a change from the same sitting, and I think it is
a regression from the marshalling seam (`9d3a9f79`) -- but I have not proved it
and it needs the bench to confirm.**

The mechanism, as far as the code shows: `uRadio12` creates controls 121-123 with
`CreateStatic`, and a STATIC is created **enabled**. `WM_CTLCOLORSTATIC` paints
ids 121-123 yellow *when the control is enabled* (`uRadio12.pas`, the
`IsWindowEnabled` test). What used to make them grey was
`DisplayCurrentStatus(Radio)`, called from `OpenTR4WWindow` immediately after the
panel is built, which called `EnableWindow(..., False)` **synchronously** -- so
the controls were already disabled before the panel first painted.

**THAT DIAGNOSIS WAS WRONG, and NY4I's test is what killed it.** The prediction
was that forcing a repaint would turn them grey, proving the disable had arrived
and only the paint was stale. Measured on the bench: *"No change when I forced a
repaint and the problem remains."* So they are not stale -- they are **genuinely
still enabled**, and the `EnableWindow(False)` never happened at all.

**THE REAL CAUSE, and it is provable by reading rather than inferred.**
`CloseTR4WWindow` calls `ForgetPanel` **BEFORE** `DestroyWindow`
(`MainUnit.pas:5341`), deliberately and with a comment saying so. But
`ForgetPanel` cleared child entries with `not IsWindow(Target)` -- and at that
moment the children are still perfectly good windows, so that test is false for
every one of them. Its own comment claimed the line *"is what actually clears the
RIT/XIT/SPLIT statics"*. It never did.

So the three `puEnable` entries SURVIVED the close, holding `Enabled = False`.
Windows reuses handles; a freshly created static landing on a remembered HWND
makes `PostControlEnable(h, False)` match the cache and **skip the post** -- while
the new control was created ENABLED. Hence yellow, and hence no repaint could fix
it: the control really is enabled.

It also explains why it shows up **with no radio attached**. With a rig
connected, polling eventually posts a different value and the panel self-heals;
with nothing polling, that one suppressed post is the only one there was.

NY4I confirmed the sequence: *"I closed the radio windows then reopened in same
session (no radio attached) and still RIT XIT and SPLIT are yellow."* On a
genuine first open the cache is empty and they come up grey, which is why this
survived the original bench pass.

**FIXED** in `uPanelUpdate.ForgetPanel` by asking `IsChild(aPanel, Target)` while
the panel still exists, instead of waiting for the children to stop being
windows. The `IsWindow` arm stays as a backstop.

**NOT fixed by moving the call after `DestroyWindow`**, which was the tempting
one-liner: a freed HWND can be reused immediately, so `IsWindow` can be true
again for an unrelated window and the stale entry survives anyway. `IsChild`
answers the question actually being asked, and only works BEFORE the destroy --
so the existing call order was right and only the test was wrong.

**THAT WAS ALSO WRONG.** NY4I rebuilt with the `ForgetPanel` fix and the panels
were still yellow (screenshot 2026-08-20 14:33, caption reading "Radio 1
K4D-278" so it was demonstrably the new binary). Two confident diagnoses, both
refuted by one bench run each. The third was found by stopping at the question
both had assumed away: **does the posted message arrive at all?**

**IT NEVER DID, AND IT NEVER HAD.** The main window is an LCL form subclassed by
`TR4WFormSubclassProc` (`uMainForm.pas`), which asks `IsTR4WsOwnMessage` whether
TR4W wants a message and chains everything else to the LCL. That was a
hand-written list of literal integers, with a comment noting this avoided
"depending on five more units for four integers". **`WM_PANEL_UPDATE`
(`WM_APP + 230`) was not in it.** Every panel update ever posted chained to the
LCL, which has never heard of it, and `RunQueuedPanelUpdate` was never called
once. The seam from `9d3a9f79` had not delivered a single update since the day
it was written -- which is also why bench item 10 has nothing to report yet.

**AND THREE MORE MESSAGES WERE BEING DROPPED THE SAME WAY**, two of them from
long before this work:

| Message                         | The list said  | Actually               | Consequence                                                                                                                |
| ------------------------------- | -------------- | ---------------------- | -------------------------------------------------------------------------------------------------------------------------- |
| `WM_CTY_VERSION_CHECKED`        | `WM_APP + 213` | `WM_APP + 210`         | CTY.DAT version-check result discarded                                                                                     |
| `WM_TRAYBALLON`                 | `WM_APP + 100` | `WM_SOCK + 3` = `$5F7` | tray icon clicks never handled                                                                                             |
| `WM_PANEL_UPDATE`               | absent         | `WM_APP + 230`         | the whole radio-panel seam                                                                                                 |
| `WM_USER_HEADLESS_SYNC_REPLACE` | absent         | `WM_USER + 200`        | **multi-op log replace never ran**, and it is `SendMessage`d, so the requesting thread blocked to be told nothing happened |

Four of eight. Not one of them produced an error, a log line or a compiler
diagnostic: the post SUCCEEDS, and the work simply does not happen.

**FIXED** by naming the constants instead of their values -- `uMainForm` now has
an implementation-section `uses` for the six units that declare them. A list of
integers that must agree with constants declared elsewhere cannot be checked by
anything; a list of the constants cannot be wrong about a value at all.

**GATED** by `Lint-AppMessages` (`build/Lint-AppMessages.ps1`, wired into
`Run-Lints`), which fails when a message `WindowProc` handles is not claimed by
`IsTR4WsOwnMessage`. It was tested by deleting `WM_PANEL_UPDATE` from the list
again and confirming it fails with that name and the line number.

The `ForgetPanel` fix above stays: it is a real bug on its own -- the entries
genuinely did survive a close -- it just was not this symptom, because nothing
was reaching the panel to be suppressed in the first place.

**To verify on the bench:**

- [x] Open Radio 1 with no radio attached. **RIT, XIT and SPLIT must be GREY.**
  **CONFIRMED 2026-08-20 (NY4I): "rit xit and split appear gray now."** That
  is the first update the marshalling seam has ever delivered.

- [x] Close and reopen it a few times. Still grey every time (that is the
  `ForgetPanel` half, a separate bug from the message routing).
  **CONFIRMED 2026-08-20 (NY4I): "closed and reopened the radio panel, still
  gray."** Both halves of F7 are now verified: the message reaches the panel
  at all, and the coalescing cache no longer suppresses the first update
  after a reopen.

- [x] **Taskbar button:** the main window has one again, and clicking it
  restores/minimises normally. **CONFIRMED 2026-08-20 (NY4I).** This is the
  `ShowInTaskBar := stAlways` fix, not a message-routing one: the window had
  had no taskbar button at all since it became an LCL form, because
  stDefault means "show if this is the application's MAIN form" and TR4W has
  none -- `Application.CreateForm` is never called.

- [ ] **CTY.DAT version check** should report a newer version when there is one.

---

## Added 2026-09-02 -- THE .TRW IS GONE. NOTHING BELOW HAS BEEN RUN BY AN OPERATOR.

**TR4W now logs a contest entirely to SQLite.** No `.TRW` is written, created, or
read except once, to migrate an existing log in. Every gate is green -- 28 lints,
22,624 unit tests, corpus 24/0/2, plus three new suites -- and **not one of them
puts a human in front of the program**. The corpus exports; it never logs a QSO,
edits one, deletes one, or opens a log window.

### DECISIONS FIRST -- these are yours, not bench runs

- [-] **MULTI-OP SYNCHRONISATION DOES NOT WORK, ON PURPOSE.** Log comparison  **[WITHDRAWN 2026-11-01: Question answered: no log comparison now, catch-up is insert-only from server log (CLAUDE.md sec 6; commit 02fa68d9; memory next-multi-op-network-revival).]**
  CRC32'd the raw bytes of the `.TRW` at both ends. There is no `.TRW` here, and
  **`tr4wserver` still keeps one**, so even a new digest computed at this end
  would have nothing to agree with. It now REPORTS, once per session, that
  nothing was compared -- explicitly not a claim the logs match. Reporting
  "identical" would skip a sync an operator needed; reporting "different" would
  resync on every connect against a log this build cannot read.
  **The question for you: does the server move to SQLite, or does the new
  protocol have to speak to a binary-log server?**

- [ ] **THE LOG NOW OVERRIDES `settings\tr4w.json` FOR CONTEST SETTINGS.**
  `csJSON` means the JSON store owns a row, which is right for a STATION
  setting. `CONTEST` and the `CATEGORY-*` tags are properties of a CONTEST, so
  the log applies them as a trusted caller. That is a precedence change and it
  is the one in this batch most likely to surprise you.

- [ ] **A CONFIG CHANGE MADE MID-CONTEST IS WRITTEN AT LOG CLOSE, NOT WHEN IT IS
  MADE.** Kill TR4W and the settings changed that session are not in the log --
  though every QSO is, because QSOs commit as they are made. Recording changes as
  they happen belongs with the settings work; say if it should come sooner.

- [ ] **DOES TR4W REFUSE A QSO ITS CONTEST DOES NOT ALLOW, OR LOG IT AT ZERO?**
  A contest-factory decision, surfaced by comparing against TR4QT. TR4QT's
  ARRLDXBase says "W/VE stations may ONLY work DX stations" and means it
  literally -- NY4I: *"when TR4QT says we do not work them... we will not allow
  it to be logged. But they would be zero points as TR4W does today."*

  TR4W logs the contact at zero points and sets `InhibitMults`. The factory
  preserves that exactly, and `test-contest-factory.sh` holds it there. Changing
  it alters what an operator can do at the keyboard, so it is a decision rather
  than a port detail -- and the kind that has to be right in a contest rather
  than discovered in one. TR4QT expresses the refusal through `isValidQSO`,
  which is on the list of virtuals `TContestBase` grows into, so there is
  somewhere for it to go.

### BENCH RUNS -- no automated gate reaches any of this

- [ ] **An Icom NETWORK radio -- IC-7610/IC-705/IC-9700 over LAN.** Connect,
  leave it connected for several minutes, work a few QSOs, then disconnect and
  reconnect. What is being checked is that the link STAYS up: the six protocol
  timers (are-you-there, ping, idle, token renewal, CI-V watchdog, login retry)
  are `TTimer`s now instead of `SetTimer` ids against a hidden window.

  **They already fired on the main thread**, which is why this is a swap rather
  than a redesign -- the transport has no message pump of its own, so `WM_TIMER`
  was only ever dispatched by `Application.Run`. NY4I, 2026-09-06: *"If the
  TTimer has to fire on the main thread, so be it. We can test to see if there
  is any consequence and if so, investigate some third party timers."* So the
  thing to watch for is a keepalive arriving LATE while the UI is busy --
  scrolling the band map or opening Preferences while connected is the way to
  provoke it. A disconnect after ~30 s of idle is what a missed token renewal
  looks like.

  **Icom LAN is on the unproven list already** (`docs/RADIO_BENCH_STATUS.md`),
  so this is the same run, with one more thing to watch.

- [ ] **CW BY CAT, on a radio that keys over the control link** (Elecraft,
  Kenwood, Icom, Flex). Send a few F-key messages at different speeds and check
  the busy window still ends when the message does -- particularly a message
  whose length is EXTENDED mid-send, which is `EnableCWBYCATTimer`.

  **What changed.** `tmrCWByCAT` was a `TWinTimer` -- a hand-rolled `SetTimer`
  wrapper written in August because linking VCL's `ExtCtrls` for one timer
  meant linking the VCL. The framework is the LCL now and is linked anyway, and
  `uWinTimer`'s own header said the swap was gated on the message loop moving,
  which it has. It is an `ExtCtrls.TTimer`.

  **The seven unit tests moved with it** (`uTestCWByCATTimer`) and one of them
  failed on the swap, which is why they were repointed rather than deleted:
  `TWinTimer` was born DISABLED and `TTimer` is born ENABLED with a 1000 ms
  interval. Harmless here -- all three LOGRADIO constructions disable it before
  assigning `OnTimer` -- but it is exactly the class of difference that shows
  up as CW timing being subtly wrong on the air and nowhere else.

  **And one thing NOT fixed, deliberately.** `uRadioPolling:935` sets
  `rig.tmrCWByCAT.Enabled := False` from the POLLING THREAD. `KillTimer` works
  from the thread that owns the timer, so that call was already reaching across
  threads under `TWinTimer` and still does. Not a regression and not made
  worse; it is a threading question about CW timing rather than a Win32 one,
  and it wants a decision, not a patch.

- [ ] **The server-log SYNCHRONIZE window -- NEEDS A SECOND STATION.** Its
  QSO list was the last hand-built Win32 window in the program and is a
  `TLogGrid` now (2026-09-06). Connect to a multi-op server, open it from the
  menu (**Ctrl+Alt+S**, get server log), tick "show server log content", and
  press Get Log. Check that rows appear AS THE DOWNLOAD RUNS rather than all at
  the end, that the columns match the main window's log, and that X-QSO and
  deleted rows are visually distinct. **"Create a new log" is UNPROVEN against
  the SQLite log** -- the server still sends its binary log -- so check whether
  it replaces the local log at all, and what the log holds afterwards.

  **What changed and why it needs an operator.** The rows used to be inserted
  one at a time by the download WORKER THREAD with `ListView_InsertItem` --
  safe by accident, as every raw Win32 call from a worker was. An LCL control
  cannot be touched off the main thread, so the worker now fills a
  preallocated array and the grid asks for the rows it is painting. The count
  the grid may read is published through `ReportSyncProgress`, which is
  already a `SendMessage`. **Nothing automated exercises this path** -- it
  needs a real server with a real log, which is why it sits with item 45.

- [ ] **The two file choosers are TOpenDialog now.** Open a contest
  configuration (Commands -> Execute configuration file) and import an ADIF.
  Check that the filter drop-down reads sensibly, that the chosen path comes
  back complete -- a long path is the case to try, since it is copied into a
  MAX_PATH `FileNameType` buffer -- and that Cancel still leaves everything
  alone.

  What changed: `OpenFileDlg` was a hand-rolled `GetOpenFileNameA` reached
  through `LoadLibrary('comdlg32.dll')`, taking `PAnsiChar` and a
  `#0`-separated filter. It is `TOpenDialog` now, and the filter is written
  `'Description|mask'` at both call sites. **No automated gate opens a file
  dialog**, so nothing here was proved by the build.

- [ ] **`NO CAPTION = TRUE`, on any tool window.**

  **THE PREFERENCES LABEL WAS WRONG, AND IS FIXED (2026-11-21).** It read
  *"Main window has no title bar"* (`RS_APPEARANCE_NOCAPTION`, found
  2026-09-07), and the setting does NOT touch the main window: it is applied
  in `MainUnit.OpenTR4WWindow`, so it reaches the TOOL windows only. The main
  form's BorderStyle is `bsSizeable` in its `.lfm` and nothing overrides it at
  run time. The label now reads *"Tool windows have no title bar"* (NY4I
  approved the wording); every catalogue kept its translation of the old
  sentence, flagged fuzzy with the old English as its `#|` previous msgid, so
  a translated build may still say "main window" until a reviewer corrects
  it. Either way, "the main window still has its title bar" is not a defect.

  Set it in Preferences
  (Appearance), open the band map and the function keys window, and check that
  the title bars are gone, that the windows still land where they were saved,
  and that they are still movable and closable. Then set it back to FALSE and
  check the captions come back on the next open.

  **This has almost certainly never worked.** Until 2026-09-06 the setting ran
  `SetWindowLong(h, GWL_STYLE, GetWindowLong(h, GWL_STYLE) - WS_POPUP)` --
  SUBTRACTION from a style word rather than `and not`, taking away a bit
  ($80000000) that an LCL top-level form does not have set, so the DWORD wrapped
  and the remaining style bits were whatever the borrow left. It also named the
  wrong bit: a caption is WS_CAPTION. A second block then shrank the outer
  height by `SM_CYSMCAPTION` to compensate for a caption that had not been
  removed.

  It is `lclForm.BorderStyle := bsNone` now, applied before the saved
  `BoundsRect`, with the handle re-read because changing BorderStyle recreates
  the window. The compensation block is gone. **The setting defaults to False
  and no automated gate touches it**, so this is the only way to find out
  whether the new behaviour is the one an operator wants -- and whether the
  windows are still usable without a title bar to drag.

  **A borderless tool window now moves by ALT + LEFT-BUTTON DRAG anywhere
  inside it** (2026-11-21, `uAltDragMove`, installed by `OpenTR4WWindow`; the
  arithmetic and the clamp are unit tested, the drag itself is not). With NO
  CAPTION on, check each kind of tool window: a log grid window (View/Edit
  Log), the Network list, the Stations list, the band map, and the telnet
  window. For each:

  - Alt + drag moves it, smoothly, from a grid cell, a list row, a label and
    an empty area alike;
  - a plain click and a plain drag without Alt still do what they did (select
    a cell, select a row, place the caret) and never move the window;
  - an Alt + click on a native list or edit may still select the row or place
    the caret -- the LCL cannot stop the native control seeing the press on
    Win32; note it, it is expected;
  - dragged hard against every edge, at least 40 pixels stay on a monitor;
  - after the drag, releasing Alt leaves no window in menu mode, and the next
    keystroke goes where it should;
  - the position survives a restart (the 5-second layout autosave reads the
    form's bounds; nothing else saves it).
    Repeat on a multi-monitor setup, including a monitor left of the primary
    (negative X) and the dead corner beside a shorter monitor. On Linux gtk2, if
    available: many window managers (Cinnamon on Mint, Xfce) take Alt + drag for
    themselves before the program sees it. The window still moves and the
    position is still saved, so that is not a failure -- record which one moved
    it.

- [ ] **Log a contest, properly.** Work a run of QSOs, watch the editable log
  fill, check the totals and the dupe sheet. The whole write path changed: the
  binary write is gone from `tAddQSOToLog` and `riTotalRecordsInLog` now follows
  the append rather than a byte count.

- [ ] **Alt-Y, twice.** Delete the last contact and restore it. It reads the
  newest QSO through the seam instead of seeking back one record, and writes
  through the repository.

- [ ] **Edit a QSO in a log LONGER than the editable-log window.** This is the
  one I would run first. The editable-log selection arithmetic was broken by B4
  and fixed in the same session, and *it needs a log longer than the window to
  reach* -- no fixture has one. Separately, an edit used to write to the QSO
  AFTER the one selected (a `div` that returned index+1 because the header and a
  record are both 376 bytes). Both are fixed and pinned by a unit test; neither
  has been seen by a person.

- [ ] **Open the log window twice in one session.** A reload used to append to
  the list instead of rebuilding it -- caught by `Lint-Win32Dialogs` counting
  `wh[]` uses, not by any test.

- [ ] **Search the log, then edit a result.** Search results carry a record
  INDEX now, not a byte offset.

- [ ] **Migrate a real 4.x log.** Point this build at a contest whose `.TRW` you
  care about and confirm every QSO arrives. It happens ONCE, silently, on first
  open. The corpus does this thirteen times, but with logs I chose.

- [ ] **CREATE A NEW CONTEST.** The highest-risk item in this batch, because
  contest creation has NO automated coverage of any kind -- the corpus is handed
  ready-made logs and never makes one, and no harness drives the new-contest
  dialog. What changed:

  **No folder.** A contest was `target\<year> <contest> <call>\` holding eight
  files; it is now one `.db` in one directory. NY4I: *"There is really no reason
  for a folder for each one anymore."*

  **The name follows TR4QT** -- `CONTEST YYYY-MM-DD CALL.db`, so a logs
  directory sorts by contest then date. TR4QT drops the callsign; TR4W keeps it,
  because an operator who runs one contest as two calls otherwise gets one name
  for two logs. `uLogNaming` is a pure function with six unit tests, including
  that a `/` in a callsign separates rather than vanishing (W1AW/4 must not
  become W1AW4, which is a different real station) and that `..\` in a typed
  contest name cannot climb out of the logs directory.

  **No `.cfg` is written.** The dialog's settings are applied straight into the
  config layer and captured into the log, which is the same journey with the
  file taken out. The ordering is preserved deliberately: `CONTEST` is applied
  LAST, as it was the last line of the file, because its hook builds the
  contest's state from the values set above it.

  **The POTA special case is gone** -- it existed to put the date in the folder
  name, and every log's name carries its date now.

  Worth checking specifically: that a created contest appears in the list next
  time, that the name reads well for a POTA activation, and that two contests
  created on the same day with different calls do not collide.

- [ ] **OPEN AN EXISTING .cfg CONTEST AND CONFIRM IT MIGRATES.** The dialog
  lists `.db` files, plus any `.cfg` that has no `.db` beside it -- which is how
  an upgrading operator still sees the contests they already have. Opening one
  builds the database from the `.TRW`, after which it is listed as a `.db` and
  the `.cfg` stops appearing, because the same contest must not show twice.

### AND ONE THING THE GATES DID CATCH, WORTH KNOWING

The corpus ran a **14-hour-old binary for an entire session**. It executes
`tr4w/target/tr4w.exe`, which is where `FullBuild.ps1` puts the app;
`Build-App.ps1` writes `build-out/` and does not touch `target/`. Every green
corpus result reported before that discovery measured code that never ran -- and
the run that finally used the new binary turned 22/0/4 into 24/0/2 on the spot.
**A regression would have hidden exactly as well.** The script now REFUSES to run
against a stale binary rather than warning, because a warning above a 30-line
pass list is a warning nobody reads.

---

## 2026-09-08 -- THE MULTI-OP LOG SYNC MOVED TO INDY. NOBODY HAS RUN IT.

**This one IS a bench test**, and it is the only change in today's sweep that
code review cannot settle: it needs a running `tr4wserver` and a second
station, which this machine does not have.

`uGetServerLog.RunSyncThread` downloaded the server's log through a raw
WinSock socket -- `utils_net.GetConnection`, `WSAEventSelect`,
`WSAWaitForMultipleEvents`, `recv`. It is `TIdTCPClient` now
(`FetchServerLog`), which was the last raw socket in TR4W and let
`utils_net.pas` be deleted outright.

**WHAT TO RUN:** on a multi-op setup, *Get server log* (the synchronize
window), against a server holding a log of a few hundred QSOs.

**WHAT TO WATCH, in the order it can go wrong:**

- [ ] **The byte count on the progress display climbs and finishes.** If it
  sticks at 0, the password write or the size header is wrong.
- [ ] **The record and QSO counts match what the server reports.** The size
  check is `LogSize <> TotalBytes`; a mismatch shows *"failed to receive
  server log"* and is the loudest symptom of a framing error.
- [ ] **A log LARGER than 4096 bytes** -- that is one old `recv` buffer, so a
  single-chunk transfer would prove almost nothing about the loop.
- [ ] **The window does not hang for a station that is off.** Connect failures
  are now REPORTED (`[SyncLog] connect to <host>:<port> failed`) where the
  old path returned a bare False, so a wrong address and a refused
  connection no longer look identical. Check `tr4w.log`.

**TWO CHANGES THAT ARE NOT TRANSLATIONS**, because if this misbehaves they are
the first places to look:

1. **The 4-byte size header is read as a header** (`ReadInt32(False)`) instead
      of being skipped off the front of whatever the first `recv` returned.
      The old form was correct only while that first segment carried at least
      four bytes, which TCP does not promise.
2. **`AConvert := False` is load-bearing.** Indy converts from NETWORK byte
      order by default and the old code read those bytes natively. Left at the
      default on a little-endian machine, a 25,000-byte log reads as
      3,347,644,416 and every size check fails.

The transfer still ends on **two seconds of silence or a close**, exactly as
the old 2000 ms wait did -- there is no framing past the size field.

## 2026-09-08 -- THE RADIO FACTORY TESTER DOES NOT COMPILE, AND HAS NOT FOR A WHILE

**Found by the Windows-dependency sweep, and it is a bench-work problem rather
than a portability one** -- which is why it is here and not in the sweep doc.

`tr4w/test/RadioFactoryTester.lpr` + `uTestMain.pas` + `uTestMain.dfm` is an
interactive harness for driving radio commands at real hardware. **NO BUILD
SCRIPT IN THIS TREE BUILDS IT** -- it is in no `.lpi`, no `.ps1`, and no CI
step -- so nothing has told anyone it stopped working.

**Compiled by hand on 2026-09-08 it fails with 11 errors**, and they are drift
against the factory it is supposed to test:

```
uTestMain.pas(378,8)  Wrong number of parameters for "CreateRadioNetwork"
uRadioFactory.pas(104) Found declaration:
                       CreateRadioNetwork(InterfacedRadioType; UnicodeString; LongInt)
uTestMain.pas(768,19) Identifier not found "rb20m"
uTestMain.pas(774,19) Identifier not found "rb40m"
```

So the signature it calls has changed and the band enum members it names no
longer exist. It is also a **DELPHI VCL FORM with a `.dfm`**, not an `.lfm`,
which is the other half of why it cannot come back cheaply.

**WHY THIS MATTERS MORE THAN AN UNCOMPILED FILE USUALLY WOULD:** it is a
RADIO test harness. The bench work is the one thing CI cannot buy (the runner
proves the tree builds, not that a radio keys), so an operator sitting down
with a rig is exactly the person who would reach for this -- and lose an hour
discovering it has rotted.

**THE DECISION IS NY4I'S, and there are three real options:**

1. **DELETE IT.** This is the same shape as the FMX twins, which CLAUDE.md
   records were deleted precisely because they were "units no build compiled,
   and they had already drifted". The precedent is established and the
   argument is the same one.
2. **FIX AND BUILD IT.** Three call-site errors is not much work, but the
   `.dfm` has to become an `.lfm` and it needs a build script, or it will rot
   again the same way -- which is the real cost, not the eleven errors.
3. **LEAVE IT AND SAY SO IN THE FILE.** Cheapest, and only acceptable if the
   header states plainly that it does not build, so the next person finds out
   in ten seconds instead of an hour.

**Nothing blocks on this** -- it is not in any build, so it cannot break one.
It stays out of the Windows-dependency sweep's count for the same reason: an
ungated `uses Windows, Messages` in a file no compiler reads is not a
portability problem yet.

## 2026-09-08 -- THE WARNING BEEPS SHOULD BE AUDIBLE AGAIN. LISTEN.

**One thing to check, and it takes ten seconds: WORK A DUPE AND LISTEN.**

`BeepUnit` drove `\Device\Beep` through a DOS device alias it defined for
itself (`QueryDosDeviceA` / `DefineDosDeviceA` / `CreateFileA` /
`DeviceIoControl`). **On most Windows 10/11 machines that did nothing at all**:
beep.sys is commonly disabled and there is no PC speaker, so `CreateFile`
failed, the handle stayed invalid, and every alert was silent WITH NOTHING
LOGGED. If you have not heard a dupe beep in years, that is why.

It is `uAudio.BeepAlert` now, which calls `Windows.Beep` -- synthesised
through the SOUND CARD, no driver and no speaker hardware involved.

**WHAT TO LISTEN FOR** -- each is a different call in `tDoABeep`, so hearing
one does not prove the rest:

- [ ] **a dupe** -- `Single`, 2000 Hz for 75 ms
- [ ] **a new multiplier / congratulations** -- `BeepCongrats`, a five-tone
  run from 500 Hz down to 300 and up to 800
- [ ] **a warning** -- `Warning`, 1500 Hz for 150 ms
- [ ] **a prompt** -- `PromptBeep`, three pulses at 2000 Hz
- [ ] **`QuickBeep`** -- 1000 Hz for 300 ms

**AND ONE THING TO WATCH RATHER THAN HEAR: TIMING.** `Windows.Beep` BLOCKS for
the duration, and so did the old path -- `ntBeep` returned immediately and
`SpeakerBeep` then called `Sleep(Duration)`. **That Sleep is removed**, because
keeping both would double every alert. If a beep now feels twice as long, or
the log window stutters on a run of dupes, that is the place to look.

**IF THEY ARE STILL SILENT**, the log will say why -- `uAudio` reports a
refused tone with its frequency and duration, which the old code never did.
`[Audio]` is the prefix.

**NOT A PORTABILITY ITEM.** This is a Windows behaviour change on Windows; the
cross-platform half (aplay/paplay/afplay, and no tone generator on macOS) is
in `uAudio`'s header and needs a Linux box rather than a bench.

## 2026-09-08 -- peeling MainUnit for a Linux compile: DECISIONS OWED

Compiling `MainUnit.pas` for x86_64-linux, unit by unit, to find what still
binds this program to Windows (`tools/Compile-Linux.ps1`). Most blockers were
dead `uses` entries or one-line RTL swaps and were simply fixed. **These are
the ones that are NY4I's call, not mine** -- each is legacy code that is
provably inert today, so deleting it is safe in the compiler's eyes and is
still a decision about what the program is.

Nothing here is a bench test. They need an answer, not a radio.

- [ ] **THE SIDETONE IS GONE. THREE THINGS WEARING THE SAME NAME ARE NOT --
  and two of them need your call.** NY4I, 2026-09-08: *"We do not need a
  sidetone generated by the program at all. It is notoriously unreliable on
  windows and the sidetone comes from the radio. You can remove any references
  to sidetone."*

  **DONE, and it was two lines.** The program's generated CW sidetone was
  exactly two `ntBeep` calls in `logk1ea` -- one for the CW buffer, one for the
  paddle monitor. Both are deleted. **CW element timing is untouched and that
  is checkable rather than asserted**: `ntBeep` issued a `DeviceIoControl` and
  returned immediately, so `tCWSleep` was always the only thing timing a dit.

  Searching for "sidetone" turns up two OTHER things, and deleting either would
  be me deciding something you did not:

  1. **THE WINKEYER'S OWN SIDETONE** -- `WK SIDETONE ENABLE`, `WK SIDETONE
     FREQUENCY`, `WK PADDLE ONLY SIDETONE`. This is the KEYER'S HARDWARE
     generating the tone, not the program, so your reason for removing the
     other one does not obviously apply: it is neither unreliable nor
     Windows-bound, it is a setting we send over the keyer link. **Kept.** Say
     if you want it gone too.
  2. **THE WARNING BEEPS** -- `tDoABeep` (dupe, new multiplier, prompt,
     congratulations), `QuickBeep`, and tree's note player. Not sidetones, but
     they share the same generator: `SpeakerBeep` calls `ntBeep`, so they go
     through `\Device\Beep` too, **and therefore have the same reliability
     problem you just described** -- beep.sys is disabled on most Windows 10/11
     machines, there is no PC speaker, `CreateFile` fails, and every beep
     silently does nothing. **Kept, because you asked about the sidetone.** If
     these go as well, `BeepUnit` is deleted outright and the
     `QueryDosDevice`/`DefineDosDevice`/`DeviceIoControl` block leaves the tree
     with it -- which is the whole reason the sweep listed audio as a blocker.

  **And one piece of cleanup that follows either way, listed so it is not
  forgotten:** `Config.CWTone` is no longer a tone. It is threaded through
  `AddStringToBuffer(Msg, Tone)` into the keyer factory as a dead parameter,
  and `logddx` and `MainUnit` now test it against 0 as a CW-ENABLED FLAG --
  which is also what `Alt-=` toggles. Removing it means separating the flag
  from the frequency across the keyer API, so it is a refactor with real reach,
  not a deletion. Not started.

- [ ] **BENCH: the Icom LAN transport is back on Indy -- find the deadlock.**
  NY4I, 2026-09-08: *"we have to switch back to indy and we will bench test to
  determine the issue. Using WinSock is no longer an option."* Done, and
  **instrumented on purpose** (*"instrument the code around the icom change so
  get us a leg up on detecting the issue"*).

  `SendRawPacket` had imported `sendto` from `ws2_32.dll` with a hand-built
  `sockaddr_in`, because of a REAL fix for a REAL hang:

      Use direct WinSock sendto() to avoid TIdUDPServer.SendBuffer deadlock
      when called from the main thread while Indy read threads are active.

  It now calls `Socket.SendBuffer`. **So the hang may come back** -- that is
  the point of the bench run, not a risk that slipped through.

  **What the log will show, and what to look for.** A deadlock never returns,
  so nothing logged after the send survives it. Every send therefore logs
  BEFORE it, carrying everything a diagnosis needs:

      SEND ENTER port=50001 -> 192.168.1.50:50001 len=16 thread=27312
                 mainthread=True inflight=1 active=True

  | what you see                                          | what it means                                                                                                                          |
  | ----------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------- |
  | an `ENTER` with no matching `EXIT`, and the log stops | the deadlock. The line names the thread, whether it is the main one, and how many sends were already inside Indy                       |
  | `SEND OVERLAP`                                        | two or more threads inside the send at once -- the shape the original comment blamed                                                   |
  | `mainthread=True` on the stuck one                    | exactly the case that comment named                                                                                                    |
  | `SLOW SEND: N ms`                                     | Indy blocked but survived. The same contention, and far likelier to be caught than a full hang -- threshold is 20 ms, deliberately low |

  `FSendInFlight` is maintained with an interlocked increment and NOT under
  `FSendLock`, because the lock is what a deadlock would be waiting on: the
  counter has to be readable without taking it.

  **Also converted in the same pass, and also unproven:** `GetLocalIPForRoute`
  (the UDP-connect routing trick) now uses `TIdSocketHandle` instead of seven
  raw WinSock calls, and it REPORTS failure instead of swallowing it -- without
  a local IP the session id is wrong and the radio rejects the login, which
  looks like a password problem. Two `setsockopt(SO_RCVBUF)` calls became
  `TIdSocketHandle.SetSockOpt`.

  **Nothing here is checkable by any gate we have** -- Icom LAN is the one
  radio family `RADIO_BENCH_STATUS.md` lists as UNPROVEN. Build, tests and
  lints are green and prove only that it compiles.

- [ ] **CW speed sync over TCI: the detector's POSITIVE branch has never fired
  against a real server.** Restored 2026-09-18 with a behaviour detector in
  `TFactoryRadioBase` — TR4W remembers the speed it pushed, compares it with
  the speed the radio reports back, and stops sending after one log line if
  they differ. The refusing path is the one we have evidence for (AetherSDR,
  measured: ten pushes, ten replies carrying its own unchanged 30). **The
  "it worked" path is pinned by unit tests only.**

  **The run:** QK4 as the server, TR4W as the client, a K4 on the other end.
  Change speed with PgUp/PgDn and watch the wire for three things —

  1. Does QK4 accept a **one-argument** `cw_macros_speed:NN;` as a set, or
     does it require two? (AetherSDR's `isSet = (args.size() >= 2)` makes a
     global one-argument command unreachable as a set for *any* client; that
     is a limitation of that server, not of TCI.)
  2. Which name comes back — `cw_macros_speed` or `cw_keyer_speed` — and does
     it carry **our** number or the server's old one? Reading AetherSDR's
     source showed it replies under the **same name in both directions**, so
     the value is the discriminator and the name is worthless. Confirm that
     holds on a conforming server.
  3. That the radio's own keyer speed actually moves.

  Also settles the `[VERIFY]` at `uRadioTCI.pas` on whether speed
  notifications are receiver-addressed.

  **Do NOT probe at connect** — a set to the value already in force changes
  nothing, so a server may broadcast nothing and a working server would read
  as refused. Only a genuine operator speed change is a valid sample.

- [ ] **`cw_macros_stop;` on AetherSDR — and the hypothesis has changed.** It
  works on QK4 (confirmed on air 2026-09-17, cuts mid-message on a K4). The
  suspicion was that AetherSDR's argument-count parse swallowed a
  zero-argument command. **Reading its source says no:** line 463 dispatches
  `cmdCwMacrosStop()` with no args and no `isSet` at all, so it never reaches
  that logic. Its body is `if (!model->hasRadioSideCwKeyer()) return;
  sendCmdPublic("cwx clear")`.

  So the question to answer at the bench is narrower: on NY4I's AetherSDR,
  **does the attached radio report a radio-side CW keyer?** Key a long message,
  press Escape. If it does not cut, that test is why, and it is a capability
  question rather than a protocol one.

---

## Contest factory -- state QSO parties (added 2026-09-29)

**None of this is covered by any automated gate.** ADDING_A_CONTEST.md section 4
is explicit: the golden corpus is blind to scoring, `test-contest-factory.sh`
sees only the factory-versus-legacy A/B, and **nothing in this tree types an
exchange**. The unit tests added alongside this work pin the contest classes'
ANSWERS; they cannot press a key.

- [ ] **Florida QSO Party now refuses a three-county exchange.** Type
  `599 PIN/HIL/CIT` into the exchange window in FQP. Expected: the exchange
  is refused with "Too many counties for this contest (maximum 2)!!" and
  nothing is logged. Two counties (`599 PIN/HIL`) must still log TWO QSOs
  sharing one serial number. **This is NEW behaviour** -- TR4W has never
  enforced a county limit; NY4I chose it ("knowing and setting a limit makes
  our edit checking of the exchange more robust").

- [ ] **Michigan QSO Party now refuses ANY county-line exchange.** `599 WAYN/OAK`
  must be refused; `599 WAYN` must log normally. Michigan's rules: "No
  station may claim simultaneous operation in more than one county, state,
  or province." Also new behaviour.

- [ ] **California QSO Party now refuses a FIVE-county exchange.** NY4I set the
  maximum at four -- "4 since that is the intersection of 4 counties with
  common 90 degree angle borders". `599 SLUI/MONT/ALAM/STAN` must log FOUR
  QSOs sharing one serial; a fifth county must be refused. Also new
  behaviour.

- [ ] **Indiana QSO Party now refuses a THREE-county exchange.** Maximum two,
  per NY4I. Two must still log two QSOs sharing one serial.

  **California was this list's "unchanged" canary until 2026-09-29 and is
  no longer usable as one** -- it now has a limit of its own. Use a party
  that states NO maximum instead: Colorado, Minnesota, Missouri, Ohio,
  Wisconsin, Tennessee, Texas or Arizona. All eight inherit
  `CountyLineCountiesUnlimited`.

- [ ] **Every QSO party WITHOUT an established maximum must be UNCHANGED.**
  Spot-check one of the eight above with four counties; it must log four,
  exactly as before. If it is refused, the unlimited default has been lost
  -- which is the defect fixed on 2026-09-29, where a class of any kind
  made the base answer 0 from ContestsArray's boolean and refuse a second
  QTH.

- [ ] **A contest that is NOT a QSO party must not be asked at all.** Arktika
  Spring, ARRL Digital and ARRL Field Day each have a class now and none is
  a QSO party; a multi-QTH exchange in any of them must behave exactly as
  it did before they were moved. The unit tests assert they accept two;
  only the bench can say what the operator sees.

- [ ] **ADIF STATE is the WORKED station's, decided per QSO by the contest
  class** (Q76/Q89, `35986731`): a party county gives its state, a
  state or province code gives itself where ADIF allows it, DX gives
  none. Export from NYQP: an in-state county QSO carries `<STATE:2>NY`
  and its `<CNTY>`; an out-of-state W station that sent `PA` carries
  `<STATE:2>PA`; a DX QSO carries no STATE. **No corpus log covers
  NYQP.**

- [ ] **An edited memory survives a restart** (Q113, 5.0.29). Open a
  contest, edit a CQ memory, an EX memory and an Alt-key memory (Alt-P),
  change one button caption; close TR4W and reopen the same contest. All
  four edits are back; an unedited key shows the contest's default.
  Change MY STATE and reopen: the unedited defaults follow it, the edits
  do not. The log says `function-key memory(ies) the operator edited
  restored`. Then open the log in 5.0.28: it is refused (schema 4) --
  expected, keep a copy if an older build must read it.

---

## Decisions owed from NY4I -- contest factory

- [ ] **Eleven flagged parties have no established county limit** and are left
  unlimited (today's behaviour). 7QP is known to be 4 on NY4I's geometric
  argument -- four counties is the most that can meet at a point with
  right-angle borders. 7QP has a class now (`uContestSevenQP`), and it states
  no county-line limit of its own.

---

## Known and accepted — no action, listed so they are not re-reported

- [ ] **CW-by-CAT keys one character per `KY` command** when typing into the
  send-from-keyboard box (Ctrl+A) or during autosend. Staccato, inherent, and
  better than D7 (which sent nothing until Enter). Full explanation and three
  untried directions in `CW_Keyer_Factory_Plan.md`.
- [ ] **Preferences collapses the Hardware branch** after visiting another section.
  That is the one-branch-at-a-time rule working. The pane arithmetic behind it
  was recounted 2026-08-18 and two branches now overflow; NY4I is rearranging the
  sections first, then it gets revisited.

---

## Issue #1 -- tool windows are no longer owned by the main window (2026-10-29)

Every MODELESS tool window now calls `LeaveFormUnowned`
(`uLCLFormHelpers`) instead of `OwnFormByMainWindow`: Telnet, band map,
remaining mults, dupe sheet, stations, radio panel, panadapter, function
keys, network, intercom, MMTTY, master, HamScore, post scores,
Preferences and Log Search. Modal dialogs (Log Edit, About, the band
plan, every `ShowModalOverWin32Parent` caller) keep `OwnFormByMainWindow`.
Windows keeps an owned window above its owner at all times, which is why
clicking the main window could not bring it forward. Not built or run when
this was written.

- [ ] **Click the main window and it rises.** Overlap the band map,
  Telnet and a radio panel with the main window, then click the main
  window. It comes to the front, above all three.
- [ ] **Click a tool window and it rises** above the main window and
  above the other tool windows.
- [ ] **Minimize and restore the main window.** EXPECTED CHANGE: the
  tool windows no longer minimize with it. They stay where they are.
  Say whether that is acceptable on a contest desk.
- [ ] **THE TRADE: switch to another program and back** (Alt-Tab, and
  the taskbar button separately). Ownership was added to Preferences on
  2026-08-23 and to Log Search for exactly this: unowned, coming back
  raised only the main window and left the tool window buried behind it.
  EXPECTED, from the code: the taskbar button raises only the main window
  and the tool windows stay behind the other program. Confirm, and weigh
  it against the click-to-raise fix. If it needs fixing, the follow-up is
  an `Application.OnActivate` that brings the visible tool windows up
  beneath the main window. That is NY4I's call, not part of this change.
- [ ] **A modal stays above the main window.** Open the band plan from
  Preferences (and Edit QSO from Log Search), switch to another program
  and back. The modal is on top and not stranded behind the main window.
  Also check whether the MAIN window jumps in front of Preferences or
  Log Search when the modal opens. The modal is owned by the main window,
  and activating it may raise its owner too (not verified). If it does,
  the native follow-up is a modal owned by the form that opened it
  (`Screen.ActiveForm`, which is what `pmAuto` resolves to).
- [ ] **Panadapter auto-open does not take the caret.** Bring up the
  spectrum link. Typing still goes to the call field. NOTE:
  `ShowWithoutTakingFocus` brings the main window back to the front, so
  an unowned panadapter that overlaps it now opens BEHIND the main
  window. EXPECTED: it has no taskbar button and no Alt-Tab entry, so
  one wholly behind the main window is reached only by moving the main
  window or through TR4W's window list. Say whether that is acceptable.
- [ ] **One taskbar entry for TR4W, and what Alt-Tab lists.** From the
  LCL source, no extra buttons are expected on Windows. An unowned tool
  window's real owner is the hidden Application window
  (`win32wsforms.pp`, CreateHandle: stDefault with MainFormOnTaskBar
  False), and that window is never shown because TR4W has no
  `Application.MainForm`. So nothing sets `ShowInTaskBar`. Confirm there
  is one taskbar button, and record what Alt-Tab shows. **On Linux
  (gtk2)** every stDefault form already asks for a taskbar entry. Some
  panels hide windows that are transient-for another window, so dropping
  the transient-for may add entries there. Check on Mint.

## Added 2026-10-29 -- HAMSCORE "RE-SEND LOG" ASKS BEFORE IT DELETES (NY4I, RTC test)

The Tools item formerly "HamScore: Resync log from scratch" sent `<deletelog>`
with no warning. It is now **Tools -> Re-send Log to HamScore...** and opens a
three-button dialog; the status window's button (same caption) opens the same
dialog. Before this, that button queued ONLY the `<deletelog>` and never
re-uploaded. Needs a HamScore account (or the queue count with posting off).

- [ ] **Dialog look and buttons** on Windows, Mint (gtk2) and macOS: buttons
  "Re-send only", "Delete and re-send", Cancel; the body reads as two
  paragraphs and the long text wraps without clipping. GTK draws the buttons
  in the other order -- the answer must follow the caption, not the position.
- [ ] **Enter and Escape both Cancel.** Open the dialog, press Enter: nothing is
  queued and the status line does not say "queueing". Same for Escape and for
  closing the window.
- [ ] **Re-send only**: the queue grows by one per QSO and no `<deletelog>` goes
  out (tr4w.log / the HamScore mock `tr4w/test/hamscore_mock.py`). Against the
  REAL server: does a re-sent QSO replace the existing one or duplicate it?
  The code only shows the QSO carries its original `<ID>`; nothing in the repo
  says what the server does. Record the answer here and in the dialog text.
- [ ] **Delete and re-send**: `<deletelog>` first, then every QSO; the contest
  named in the dialog is the contest id in the `<deletelog>` body.
- [ ] **Delete a QSO locally, then "Re-send only"**: it stays on the server
  (the dialog says so); "Delete and re-send" removes it.
- [ ] **Button caption** in the status window reads "Re-send Log to HamScore..."
  and fits its button (width 250) in a non-English language.

## Added 2026-10-31 -- EDIT QSO SHOWS WHERE AN EXTERNAL LOGGER STANDS (WRL)

REWORKED 2026-11-23: the one-line label is gone (it named the logger by its
delivery key, which overflowed the window, and showed one logger of several).
Edit QSO has an "External loggers..." button above Save when the QSO has an
`external_delivery` row; it opens a read-only window, one row per destination:
the logger's NAME (as given in Preferences), its status, and when it last
answered (UTC). Hidden when the QSO has none. Needs a log with external
delivery set up (or rows written by hand).

- [ ] **The button and window look right on Windows, Mint (gtk2) and macOS**:
  the button fits its caption above Save; the window's columns fit their text;
  Escape and Close both close it; it opens over Edit QSO, not behind it.
- [ ] **Three loggers, three rows.** A QSO sent to three loggers lists all
  three, each by its definition's name. A logger removed since shows its
  provider's name (e.g. `World Radio League`).
- [ ] **It follows the QSO.** Open a delivered QSO, close, open a QSO with no
  row: the button is gone. A failed delivery shows its code, e.g.
  `failed (BAD_CALL)`; a never-answered one says `Not sent yet`.
- [ ] **It does not dirty the dialog.** Open and Escape: no save prompt, and
  Save stays disabled.
- [ ] **The time is UTC** and matches when WRL last answered (`tr4w.log`).

## Added 2026-10-31 -- A LOCKED CONTEST LOG: THE STARTUP DIALOG, READ-ONLY, AND THE WATCHDOG

Both failures in tr4w.log of 2026-10-31 (the startup crash at 10:39:27 and
"the configuration could not be recorded on close" at 10:43:25) were a write
from a stale sqldb read snapshot after the WRL worker committed
(SQLITE_BUSY_SNAPSHOT, which no busy timeout cures). The unit tests pin that
(uTestLogLocking, uTestLogStore). What only a real run can judge:

- [ ] **No crash, no lost QSO with WRL enabled.** Start TR4W on a log with WRL
  delivery set up and log a dozen QSOs quickly. tr4w.log has no
  `database is locked`, no `THE LOG WAS LOCKED`, and the WRL worker starts AFTER
  the log is loaded (its first `[WRL]` line follows the `[EditableLog]` lines).
  Close: no `could not be recorded on close`.
- [x] **The startup dialog on a really locked log.** Lock the log from outside
  (e.g. open the `sqlite3` shell on `<log>.db`, run `BEGIN IMMEDIATE;` and
  leave it open), then start TR4W. After about 2 s a warning box titled "Contest log is
  locked" names the file and the likely causes, with three buttons.
  - Windows PASS 2026-11-12, SHA256 363a9b550b17, real Python SQLite BEGIN IMMEDIATE connection; actual warning text/choices captured. `--case locked`; [turnover/evidence](GUI_TEST_HANDOFF.md).
- [x] **Retry** with the lock still held asks again; release the lock, Retry
  again: the log opens normally and QSOs log.
  - Windows PASS in the same locked case: held lock asks again, rollback releases it, N0GUI is stored as contact four.
- [ ] **Open read-only (no logging)**: the log shows and can be exported; trying
  to log a QSO shows "QSO NOT LOGGED" with a beep, and ONE box saying the log
  is read-only (not one per QSO). The WRL worker does not start. Close: nothing
  is written (no `recorded on exit` line).
  - Windows partial: read-only export, unchanged contact digest, logging refusal and one warning verified. No live WRL setup, beep or complete no-write assertion; full checkbox remains open. Current quick-display wording is NOT LOGGED, observed in runtime log.
- [x] **Quit TR4W** ends the program cleanly (exit code 1, `operator chose Quit`
  in tr4w.log). Escape and the window's close button also Quit.
  - Windows PASS for all three paths in suite 20261112T144826-bb589e; actual exit code 1 and operator chose Quit log marker asserted.
- [ ] **The box on gtk2 (Mint) and Cocoa (macOS)**: the body wraps without
  clipping and the three captions fit. GTK draws the buttons in the other
  order -- the action must follow the caption, not the position.
- [ ] **Nothing ever offers to delete the -wal or -shm**, and after any of the
  above they are still beside the log until TR4W closes it.
- [ ] **Tools > Run Verification Checks** has "Contest log is not locked": it
  passes on an ordinary session and reports the -wal/-shm as expected; with
  the outside lock held it FAILS and says another program holds the write
  lock; the watchdog intervention count is 0 in a normal session.
- [ ] **The watchdog under real WRL traffic.** A normal session logs no
  `[LogWatchdog]` line at all. (A stalled worker cannot be provoked without a
  debugger; if one is ever seen, the lines go: asked to roll back, interrupted,
  stopping its owner, then "starting a new one" -- and logging carries on.)
- [ ] **The WRL editor loads logbooks on open and drops them with the key.** (The separate WRL setup form is gone, issue 231; this is the editor's own behaviour.) Open a WRL logger with a saved key: the Logbook list fills with no button press, the UI stays responsive, and the saved logbook is selected. Disconnect the network and open it: the saved name stays, the status line reports the failure. Close it immediately after opening (Cancel while loading): it closes once the request ends, no crash. Edit one character of the key: the list empties. Type a wrong key and press Refresh: the failure code shows and the list stays empty.

## Added 2026-10-31 -- THE OS VAULT ON macOS AND LINUX (WRL key, HamScore and server passwords)

`uKeychainMac` (Security.framework, login keychain) and `uKeychainLinux`
(libsecret, loaded at run time) are new. Nothing on Windows can compile them
for real, let alone run them, so everything here is unverified. Each entry is
service `TR4W/v1`, account the setting's path UPPER-CASED, label
`TR4W/<setting>`. Use `DEBUG LOG LEVEL = DEBUG`; the lines to read are
`[Convert]   secret store  :` (startup) and any `[Keychain]` warning.

**Mint (gtk2), GNOME Keyring or the desktop's own Secret Service**

- [ ] **Store, restart, read.** Enter a WRL API key, save, quit. The startup
  line says `libsecret1 (available)`. Restart: the WRL logger editor shows the
  key without asking, and `settings/tr4w.json` has `ApiKeyRef` and no `ApiKey`.
  Seahorse ("Passwords and Keys") lists `TR4W/<path>` under Login.
- [ ] **Change and clear.** Change the key and restart: the new one is read.
  Clear it and save: the entry is gone from Seahorse.
- [ ] **A locked collection.** Lock the Login keyring in Seahorse, then save a
  changed key. The desktop asks to unlock. Unlock: it stores. Dismiss: tr4w.log
  has `[Keychain] ... the secret store is locked`, nothing is in Seahorse, and
  the key is asked for again next session. **Record exactly what was logged**:
  the code assumes a dismissed prompt comes back as "failed, no error" or as
  G_IO_ERROR_CANCELLED. If it comes back as "not found" instead, a locked read
  cannot be told from a missing entry, and the unit header says so.
- [ ] **Autologin (keyring locked at start).** With a key stored, log in
  through autologin so the Login keyring stays locked, and start TR4W. The
  settings load reads the key BEFORE the main window, so an unlock prompt may
  appear with no TR4W window behind it -- note whether it does, on every
  start. Dismiss it, then change any setting (a save): **check Seahorse that
  the stored key is still there**, that `settings/tr4w.json` still has
  `ApiKeyRef`, and that tr4w.log has `[Keychain] ... was not removed: it
  could not be read this session`. Unlock and restart: the key is read.
  (Fixed 2026-11-01 in `uKeychain`: a name whose read failed is not deleted
  by an empty save. It relies on the dismissed prompt reading as locked or
  failed -- if the read came back as "not found", the key IS deleted, and
  that is the finding to record.)
- [ ] **Headless / no Secret Service.** Run from an ssh session with no
  `DBUS_SESSION_BUS_ADDRESS` (or with gnome-keyring stopped). TR4W must start,
  log one `[Keychain]` warning naming the Secret Service error, and say
  `unavailable` rather than crash or hang. **Time the first save**: a D-Bus
  activation timeout could block the UI for ~25 s, and that would need fixing.
- [ ] **No libsecret at all** (a VM without `libsecret-1-0`): one warning naming
  `libsecret-1.so.0`, the startup line says `UNAVAILABLE`, and nothing else
  changes.
- [ ] **The AppImage and the tarball both.** The AppImage bundles glib; check
  that the HOST's libsecret loads beside it (the startup line says
  `available`). If it says `lacks <symbol>` or `could not be loaded`, the
  bundling decision in the build-release report applies.

**macOS (Developer ID signed bundle, then an ad-hoc local build)**

- [ ] **Store, restart, read** as above. Keychain Access -> login ->
  Passwords lists `TR4W/<path>`. No prompt from the signed build.
- [ ] **Update to the next signed release and read.** Store with release N,
  install N+1, start: the key is read with NO "wants to use your confidential
  information" prompt (same Developer ID). An ad-hoc build DOES prompt; that is
  macOS asking and is expected.
- [ ] **A locked keychain.** Lock the login keychain (Keychain Access ->
  File -> Lock Keychain "login"), then save a changed key. macOS asks to
  unlock. Cancel: tr4w.log has `[Keychain] ... is locked` and
  `macOS keychain status -128` (or -25308); nothing is stored.
- [ ] **Clear removes it** from Keychain Access.

## Restart audit fixes (2026-11-01)

- [ ] **WSJT-X BROADCAST PORT.** Set it to something other than 2237 (say 2345), restart, enable WSJT-X, point WSJT-X at that port: decodes arrive. Default 2237 still works.
- [ ] **BAND MAP SIZE / ITEM HEIGHT / ITEM WIDTH apply on Save, no restart.** With the band map open, change each in Preferences and Save: the spot text size (Size 0..8 = 10+n pixel cells, main-window face and bold) and the row/column geometry change at once. Check the text still fits the default row height at Size 8 (raise ITEM HEIGHT if not).
- [ ] **Preferences > Appearance** no longer has "Color the dupe sheet columns" (retired; nothing read it); an old config line naming it is ignored quietly.
- [ ] **Restart notes read true.** HamLib, WSJT-X, External Logger, Online scoring and Appearance pages: the sentence under each names only what really waits for a restart.

## Added 2026-11-02 -- THE K4'S OWN DISPLAY SETTINGS ARE PARSED (stages 1-2, nothing drawn yet)

TR4W now decodes `#REF`, `#REF$`, `#SCL`, `#WFH`, `#HWFH`, `#WBS`, `#HWBS`, `#AVG`, `#FPS` and `#AR` from the K4 and stores them on the radio (`uK4DisplayReport`, `TK4Radio.SpectrumRadioState`). The panadapter does NOT use them yet. At every network link-up it asks `#REF;#SCL;#AR;#WFH;#WBS;#AVG;` (reads only). Before stage 3 makes the window follow the rig, these questions need a real K4. Network K4, TR4W connected, `DEBUG LOG LEVEL = TRACE` in Preferences (every inbound message is logged as `[ProcessMessage] Received from radio: (...)`, and an accepted one also as `[K4] display report recorded: ...`).

- [ ] **The link-up answers.** Right after connect, tr4w.log shows one `#REF<v>`, `#SCL<v>`, `#AR<8 chars>`, `#WFH<v>`, `#WBS<v>` and `#AVG<v>` reply, each followed by `display report recorded`. Note whether values carry leading zeros (`#AVG02` or `#AVG2`, `#WFH050` or `#WFH50`) -- the parser accepts both because nobody knows which.
- [ ] **AutoRef survives the bare `#REF;` read.** With AutoRef ON, connect TR4W, then watch for 30 s or more: `#REF` pushes keep arriving and keep moving as the noise changes. A client `#REF<value>` is known to freeze AutoRef silently (QK4 quirks section 13); a bare read should not, but nobody has shown it. If REF stops moving after TR4W connects, that is a defect -- report it at once.
- [ ] **Front-panel capture, in this order, noting the clock time of each step** (so the log lines can be matched to the action):
  1. change SCALE a few steps;
  2. AutoRef OFF, then change REF a few steps;
  3. AutoRef ON, then OFF, then ON;
  4. change the AutoRef OFFSET (menu, -8..+8);
  5. change the waterfall height;
  6. change the waterfall colours (WTR CLRS);
  7. change averaging;
  8. change FPS.
     For each, record whether the radio PUSHES a `#` report unprompted. The quirks doc says `#AR` is pushed on every change and `#REF`/`#HREF` are pushed under AutoRef; **whether `#SCL`, `#WFH`, `#WBS` and `#AVG` are pushed is unknown** and decides whether stage 3 can rely on pushes or must ask. Also note any `#` report the parser does not know (it is logged and ignored).
- [ ] **The `#AR` debounce field.** Read the two digits after the averaging in each `#AR` line (`#AR12dd+oom`). QK4's command table says 4..9; captures have shown `01` and `06`. Record the values seen, and whether a menu changes them.
- [ ] **The sub receiver.** With SUB RX on, does `#REF$` arrive at link-up without being asked (TR4W does not ask `#REF$;`), or only under AutoRef? If only then, stage 3 needs `#REF$;` in the link-up queries.
- [ ] **The same, from outside TR4W.** With TR4W disconnected: `python tools/k4catwatch.py --host <ip> --ai 5 --query --seconds 60`, repeat the front-panel steps above inside the 60 s, and keep the output. `--query` now also asks `#WBS`, `#HWBS` and `#HREF`; it sends only bare reads.
- [ ] **Does `#AVG` average the STREAM, or only the radio's screen?** With the panadapter open on a quiet band, set averaging to 1 at the rig and watch the trace's noise jitter in TR4W for 20 s, then set it to 20 and watch again (a screenshot of each helps). If TR4W's trace smooths when the rig's does, the stream is already averaged and TR4W must not average again on top; if it does not change, `#AVG` is the radio's screen only and following it would mean TR4W doing its own averaging.

## 2026-11-03: line breaks in the New Contest comment label

The `\r` escape in eleven TC_ messages was shipping as the letter "r" (LazUtils does not decode it). The build now rewrites it to `\n` in the shipped copy. Only a screen can judge it.

Start the test build in German: `cd tr4w\target`, then `..\..\build-out\app-x86_64-win64\tr4w_fpc.exe uitest.cfg --lang de`. Open New Contest and select each contest. The comment label above the field should sit on two lines (the old build ran the halves together with an "r").

1. NA Sprint CW: "Gib dein QTH ein, das du senden willst" / "und den Namen:" (old: "...willstrund den Namen:").
2. ARRL Sweepstakes: two lines, no stray "r" before "(die".
3. RAEM: "Gib deine geografischen Koordinaten ein" / "(z. B. 55N37O fuer Moskau):".
4. New England QP with the "I am in" box ticked: "...New England Staat ein" / "(ME, NH, VT, MA, CT, RI):".
5. Optional: `--lang ru` for steps 1 and 2. Russian sweepstakes is one of four reviewed translations written on one line, so it shows one line with no stray "r".

Check on Windows and on Linux (gtk2). Windows breaks these with CRLF where the English uses a bare CR; no doubled blank line is expected. Not benched: TC_INVALIDSTATEMENTIN (no reliable trigger found). (TC_FOLDERALREADYEXISTSOVERWRITE, also listed here, was retired with issue 276.)

**Periodic HamScore score tick (2026-11-04):** `HamScoreScoreTick` calls `CalculateTotals`, which walks the WHOLE log on the main thread (every 5 s after a change, 30 s heartbeat). Not measured. Needs a latency measurement on a large contest log (tens of thousands of QSOs); watch for operator-visible stalls on Enter. Also confirm that with the log source unreadable the last posted score is kept and one warning is logged.

## Added 2026-11-05 -- STARTUP WINDOW FLASHING (issue 219)

Two changes; neither can be judged without a screen. (1) The tool-window restore no longer hands the keyboard back to the main window after EACH window (`OpenTR4WWindow(i, False)`); it does so once, at the end. Each window still activates as it is shown: the LCL has no way to show a form without activating it. (2) The "raise every window when you switch back to TR4W" handler (b8f4125c) is armed only AFTER the restore, so it can no longer raise everything a second time at start-up.

Set `DEBUG LOG LEVEL = TRACE` (the per-window `[Startup] restored ...` lines are Trace; the new raiser lines are Debug). "The previous build" means v5.0.36 from the release page or a build of `b4b92ef4`: `build-out\app-x86_64-win64\tr4w_fpc.exe` is already this build. Use the same contest and the same `settings\tr4w.pos` with many tool windows left open (band map, function keys, master, radio 1, telnet, the remaining-mults windows, HamScore, a panadapter).

- [ ] **Compare with the previous build.** Start the previous build (or v5.0.36) three times, then this build three times. Watch for these and note them for each start:
  - title bars switching between active and inactive colour, back and forth;
  - windows popping up, and then popping up AGAIN after they are all on screen (a second wave is the raiser);
  - the taskbar buttons blinking or highlighting in turn.
    Expected: about half the title-bar switching while the windows open (one per window, not two), and no second wave. The windows still appear one after another.
- [ ] **The caret ends in the call window**, and the main window is in front of the tool windows when start-up finishes.
- [ ] **In `tr4w.log` after start-up**, find `[Windows] activation raise armed, after the tool-window restore`. It should come after the last `[Startup] restored ...` (or `restoring the ... window took`) line. A `[Windows] activation raise:` line during start-up means the raiser still fired then; send that log.
- [ ] **The raiser still works later.** Click another program, then click a TR4W tool window. Every TR4W window should come forward with the main window on top, and the log should show `[Windows] activation raise: ... raised N tool window(s)`.
- [ ] **Opening a window from the Windows menu** still returns the caret to the call window (that path keeps the hand-back).

## Added 2026-11-05 -- FILE > OPEN LOG... (issue 218 S0; the New Contest dialog since issue 228, 2026-11-06)

File > Open Log... (the first item on the File menu, no keystroke) switches to another contest by RESTARTING: TR4W exits the way File > Exit does (radios unkeyed and shut down, restart file saved, score to UDP, backup copier stopped, network left, log closed) and starts a new instance on the chosen contest. The new instance is given `--wait-for-instance=<pid>` and retries the single-instance lock for up to 10 s while the old one finishes. Nothing is reset in place; that is S1-S6. **Since issue 228 the choice is the startup New Contest dialog, not a file picker.** Use `build-out\app-i386-win32\tr4w_fpc.exe` with two contests' `.db` files in the contest folder, radios connected, `DEBUG LOG LEVEL = DEBUG`.

- [x] **The dialog shows.** File > Open Log opens the same window as at startup (grid of logs, Browse, New Contest side), titled "TR4W ... - Switch to another contest (TR4W restarts on the one you choose)".
  - Windows PASS 2026-11-12, e1e4 build: reviewed dialog/title and no Last Contest button; Cancel and physical X retain same PID/session. Both expected diagnostic lines found. [Results](GUI_BENCH_RESULTS.md#open-log-cancellation-e1e4-build).
- [x] **No Last Contest button mid-session.** The last contest is recorded at startup, so it is the one open; the button is hidden and `tr4w.log` has `[NewContest] the last contest is the one open, so its button is hidden`. (The recorded file IS the one this session was started on, so from the menu the button is always hidden; Last Contest still shows at startup as before.)
  - Windows PASS 2026-11-12, e1e4 build: reviewed dialog/title and no Last Contest button; Cancel and physical X retain same PID/session. Both expected diagnostic lines found. [Results](GUI_BENCH_RESULTS.md#open-log-cancellation-e1e4-build).
- [x] **Cancel does nothing.** Cancel, or close the window: TR4W keeps running on the same contest, nothing restarts; `tr4w.log` has `[OpenLog] the dialog was cancelled`.
  - Windows PASS 2026-11-12, e1e4 build: reviewed dialog/title and no Last Contest button; Cancel and physical X retain same PID/session. Both expected diagnostic lines found. [Results](GUI_BENCH_RESULTS.md#open-log-cancellation-e1e4-build).
- [ ] **The same contest does nothing.** Double-click the open contest's row: the notice line says "That log is already open." and TR4W keeps running.
- [ ] **An existing contest restarts on it.** Double-click (or select and Enter) another row, or Browse to another `.db`: TR4W closes and comes back on that contest (checks below).
- [ ] **A New Contest restarts on it.** Fill in the New Contest side (a contest, your call, its rows) and OK. TR4W closes and comes back on a NEW log named as at startup, with the contest, call, exchange rows and categories you chose (check the title, the exchange prompt and Cabrillo categories). `tr4w.log`: the old session has `[OpenLog] the new contest is handed over in <settings>\open-log-new-contest-<pid>.txt`; the new one has `[OpenLog] the new contest handed over in ... is queued` and `[NewContest] applied N of N setting(s)`. The hand-off file is gone afterwards. A club call typed here wins over the station call, as at startup.
- [ ] **Not a contest TR4W can open is refused before anything closes.** Browse with "All files" to a `.png` or another program's `.db`: the notice line says "Not a TR4W contest log, so it was not opened: ..." and TR4W keeps running. A `.cfg` is now ACCEPTED (the grid lists an un-migrated `.cfg` itself): TR4W restarts and imports it as a first start would.
- [ ] **Another contest closes cleanly and comes back on it.** Pick the other `.db`. TR4W closes (no exit question) and reopens on that contest within a few seconds, with its own QSOs, score and title. In `tr4w-early.log` beside the binary: `startup: started by File > Open Log -- waiting up to 10000 ms for instance <pid> to exit`, then `startup: instance <pid> has exited (waited N ms)`. There should NOT be an "already running" dialog. `tr4w.log` shows the old session's `[ExitProgram] Step SaveRestartFile` and `[OpenLog] starting ... on <file>` before `Program shutdown`.
- [ ] **The previous contest's restart file was saved.** Open the first contest again with File > Open Log: its QSO count, mult totals and serial number continue where they were.
- [ ] **The radios reconnect** in the new instance (both slots, serial and network), and nothing stays keyed across the switch. A network radio (K4, IC-9700 LAN) must accept the new session without a power cycle.
- [ ] **The DX cluster, WSJT-X and TCI reconnect** in the new instance: the cluster logs in with your call without "already connected", and WSJT-X / a TCI client find their ports free. (The child is started with no inherited handles, so it holds none of the old instance's sockets.)
- [ ] **Refused while transmitting.** Key the radio (PTT, a voice message, or WSJT-X TX) and choose File > Open Log: the notice says "Open Log was not done: a radio is transmitting...", and the dialog does not open. With a long CW message playing: "...a CW message is still being sent...". Also key WSJT-X while the dialog is open and then choose a contest (or OK a New Contest): it should still refuse, and TR4W keeps running on the same contest.
- [ ] **Started with `--settings` or `--lang`**, the new instance uses the same settings file and language (both are carried forward).
- [ ] **Multi-op (if a server is up).** The old instance leaves the network normally and the new one reconnects and catches up as at an ordinary start. Not refused on purpose in S0.
- [ ] **Linux / macOS:** there is no single-instance lock off Windows, so the new instance does not wait. Check it starts and opens the log (the old one has closed the log before starting it). On Linux run it FROM THE APPIMAGE: the relaunch starts the `.AppImage` file (`$APPIMAGE`), not the binary inside the old instance's mount, which goes away when the old instance exits. macOS relaunches the binary inside the bundle and is untested.

## Added 2026-11-05 -- NEW CONTEST: QSO PARTY IN-STATE COUNTY (issue 217)

New Contest, for a US QSO party, now shows an "I am in <area>" box above the party's row. Ticked: the row reads MY COUNTY and is a drop-down of the party's county codes (Texas shows "ANDE - Anderson"; Florida shows the bare code). Unticked: the row reads MY STATE and takes a US state, a Canadian province or DX. Anything else is refused, with the reason shown in the notice line and OK greyed. The value saved is MY STATE either way, with the same text as before (ALC chosen = ALC typed). The unit tests drive this on a form that is never shown; only a screen can judge the layout. Use `build-out\app-i386-win32\tr4w_fpc.exe` from a full `.\build\Build-App.ps1`. That build reports BUILD FAILED on the narrowing ceiling (1207 vs 1201; HEAD `fc20d3c9` measures the same without this change), but it links the exe first. Check the exe's timestamp is from that run.

- [ ] **Florida QSO Party, in Florida.** Choose it. The box reads "I am in FL", unticked, and the row reads MY STATE. Tick it: the row becomes a list labelled MY COUNTY, the notice reads "You are in FL: choose your county from the list.", and OK stays grey until a county is chosen. OK must enable THE MOMENT a county is clicked in the list (the unit test raises the list's OnChange itself; whether a real click raises it is only visible here). Choose ALC, create the contest, and in the new log check that MY STATE is ALC and the session is "(in state)" (title bar or `tr4w.log` `[FCONTEST]`). A QSO's sent exchange is your county.
  - Windows partial PASS: blank county disables OK, physical ALC click enables it, MY STATE saves ALC and title says in state. Sent exchange has not been exercised.
- [x] **Florida, out of state.** Leave the box unticked and type GA: OK enables. Type XX: the notice says it is not a state, province or DX, and OK greys. Type ALC or FL: the notice says to tick the box. Type DX and ON: both accepted.
  - Windows GUI PASS 2026-11-12 on e1e4 build; Python input, reviewed screenshots and saved county values in [results](GUI_BENCH_RESULTS.md#qso-party-forms-e1e4-build).
- [x] **Another party with named counties (Texas QSO Party).** Tick the box: the list shows "CODE - Name". Choose one: the saved MY STATE is the code alone (ANDE, not "ANDE - Anderson").
  - Windows GUI PASS 2026-11-12 on e1e4 build; Python input, reviewed screenshots and saved county values in [results](GUI_BENCH_RESULTS.md#qso-party-forms-e1e4-build).
- [x] **A party that asks for a name too (Colorado or Minnesota).** Type MY NAME, then tick and untick the box. The name must still be there, and only the state/county row changes.
  - Windows GUI PASS 2026-11-12 on e1e4 build; Python input, reviewed screenshots and saved county values in [results](GUI_BENCH_RESULTS.md#qso-party-forms-e1e4-build).
- [x] **The 7QP.** The box reads "I am in 7th area" and the list is the 7th-area county codes (AZAPH ...). Typing AZ (or any of the eight 7th-area states) while unticked is refused with "tick the box"; CA is accepted.
  - Windows GUI PASS 2026-11-12 on e1e4 build; Python input, reviewed screenshots and saved county values in [results](GUI_BENCH_RESULTS.md#qso-party-forms-e1e4-build).
- [ ] **Unchanged parties.** British Columbia, Ontario, Quebec and IN7QPNE show NO box: the same free-entry row and notice as before.
  - Windows no-box/free-entry PASS for all four listed parties. Ontario instruction is clipped: [#301](https://github.com/TR4W/TR4W-D12/issues/301); full presentation remains open.
- [ ] **Layout.** The MY COUNTY drop-down sits exactly where the box does, the same width, and the label is not clipped. The drop-down list scrolls for Texas (254 entries). Check the box caption and notices in a second language (`--lang de`): the new strings are untranslated until the resourcestring harvest, so English is expected there today.
- [ ] **Linux (gtk2).** The same, once: the drop-down list is a real list (no typing into it).

## Added 2026-11-05 -- CA BUNDLE MISSING (issue 221)

`cacert.pem` is now looked for in the data directory (the working directory on Windows) and then in the folder the program is in. If it is in neither, Club Log and World Radio League uploads are held back (nothing is sent), retried every 5 minutes, and the operator gets ONE notice per service. The unit tests drive the lookup order, the classification and the once-only text; only a screen can judge the notice. Use `build-out\app-i386-win32\tr4w_fpc.exe` (it has the OpenSSL DLLs and no `cacert.pem`), a Club Log or WRL logger enabled with a valid key, and `DEBUG LOG LEVEL = DEBUG`.

- [ ] **Started from the build-out folder with no `cacert.pem` anywhere.** Log a QSO. A warning box appears within a few seconds: "<service>: The certificate file cacert.pem was not found (looked in: <two paths>); uploads to <service> are paused until it is available." It must name BOTH places and appear once, not on every retry or every QSO.
- [ ] **`tr4w.log`** has one `[TLS] The certificate file cacert.pem was not found ...` line and one `[HTTP] REFUSING ...` Error line per service/episode, not one per retry; no key or token anywhere. The delivery shows `CLUBLOG_CA_BUNDLE_MISSING` / `WRL_CA_BUNDLE_MISSING` and the QSO stays pending (not failed, not "needs review").
- [ ] **Copy `target\cacert.pem` beside `tr4w_fpc.exe`** (leave the working directory elsewhere). Within about 5 minutes the pending QSOs upload, and `tr4w.log` shows `[TLS] CA bundle: <path> (beside the program)`. Start from `target\` instead: the line says `(data directory)`.
- [ ] **A second service** (enable both Club Log and WRL with no bundle): each gets its own notice, once.
- [ ] **Linux AppImage / macOS bundle:** with the bundle present the log names the tier that answered; macOS reports the bundle's Resources folder as the data directory.
- [ ] **HamScore with no `cacert.pem`** (https URL, HamScore enabled): the HamScore status window reads "Not sent: cacert.pem not found (looked in: <places>) -- N QSO(s) retained", the pending count does not fall, and `tr4w.log` has one `[TLS]` warning for HamScore. Rename the file back: the next cycle (about 2 minutes) uploads them.
- [ ] **Rename `cacert.pem` away, then Alt-O (CTY download)**: the dialog names the missing certificate file and where it looked, and the existing `cty.dat` is untouched.

## Added 2026-11-06 -- EXTERNAL LOGGER GRID: ENABLED CHECKBOX AND CONNECTION STATE (issue 226)

Preferences > External Software > External Logger. The grid now has an Enabled checkbox column and a Connection column; Enabled is the same flag as Order (a dash = off) and the popup's Send new QSOs. A change applies after Save and restart; the Connection column is read from the running program and re-read every 5 seconds while the page shows. Colour repeats the text and is never the only signal; the selected row keeps the theme colours.

- [ ] **Toggle a row off, then on.** Click the Enabled box of an active logger: the box clears, Order becomes a dash, the row drops to the inactive group, the status line says Save Preferences and restart, Preferences shows as changed. Click it again: it returns to the end of the active order. A double-click on the box toggles ONCE (not three times) and does not open the editor. Space on the selected row toggles it. Cancel discards the change; Save keeps it across a restart.
- [ ] **Disabled.** A switched-off logger that was also off at start-up reads "Disabled" in grey.
- [ ] **Restart needed.** (Changed by issue 233: Enabled and Order now apply on Save with no restart, see the 2026-11-06 section below.) Tick a logger that was off at start-up, or untick one that was on: "Applies on Save" in violet until Save, then Idle or Disabled with no restart. "Restart TR4W to apply" in amber now means a logger ADDED since start-up, or one whose key/host was edited.
- [ ] **Idle.** With a log open and a working destination (Club Log, WRL or DXKeeper), the row reads "Idle" in green. A DXKeeper row has no last result, only a queue depth.
- [ ] **Sending.** Stop DXKeeper (or take the network down for WRL/Club Log), log two or three QSOs: the row reads "Sending (n pending)" in blue (DXKeeper) or "Retrying: <code>" in amber (WRL/Club Log, with the destination's own error code); the count falls to Idle when it recovers.
- [ ] **Paused with a notice.** Start with no `cacert.pem` (see the CA bundle item above): the row reads "Retrying: ..._CA_BUNDLE_MISSING" (a retry, not a pause). Give Club Log or WRL a refused credential (401/403) or an http:// URL: "Paused: <code>" in orange-brown; it stays paused until the log is reopened or TR4W restarts.
- [ ] **Old failures.** A log with earlier failed or uncertain deliveries but a healthy destination reads "Idle (n uncertain, m failed)", not Failed.
- [ ] **The click does not fight the drag.** Drag a row by its Order cell while the timer ticks (wait 5 s mid-drag); the row lands where dropped and the selection stays on it.
- [ ] **No loggers configured.** With an empty library the placeholder row shows "No loggers configured" and the LCL draws an indeterminate (grey) checkbox in the Enabled cell. Cosmetic; clicking it does nothing. Say if it should go.
- [ ] **Layout.** All five columns are readable at the page's width (the State text is not clipped for "Retrying: WRL_VERIFICATION_UNAVAILABLE"); the checkbox is centred; the hidden columns are not visible; Linux (gtk2) draws the same.
- [ ] **The columns fill the grid (follow-up).** No gap between the Connection column's right edge and the grid frame, at the page's designed width and after widening the Preferences window. The vertical scrollbar is ALWAYS there (disabled while the loggers fit) -- an automatic one left a 17 px gap or clipped Connection by 17 px when the logger count crossed what the grid holds, and failed the CI runner -- so adding loggers until it scrolls, and removing them again, must not move Connection's edge. Say if a permanent disabled bar looks wrong on this page. Only Connection changes width; Order, Logger, Provider and Enabled keep 60/190/110/70. Measured off screen on Windows: Connection 199 px beside the bar at the designed width. Below ~580 px of grid the Connection column stops at 150 px and the row is clipped (no horizontal scrollbar with AutoFillColumns) -- say if that ever happens at a real window size.
- [ ] **Header dividers drag (goColSizing).** Drag the dividers between Logger, Provider, Enabled and Connection headers: the column follows the pointer and Connection takes up or gives back the difference, leaving no gap. The Order divider does not drag. Drag Connection's right edge (the grid's edge) to the right: nothing changes, and no extra column or digits appear -- they may FLASH during the drag and must vanish on release (the LCL resizes the hidden ordinal column there; `OnHeaderSized` puts it back to 0). Widening Logger until Connection reaches 150 px clips the row with no horizontal scrollbar (AutoFillColumns). Dragged widths for Logger, Provider and Enabled are kept (issue 234); Connection is never saved. Measured off screen by a real LCL mouse drag in `Test_Grid_HeaderDragResizesAndHiddenColumnsStayHidden`; Linux (gtk2) unmeasured.

## Added 2026-11-06 -- EXTERNAL LOGGERS APPLY ENABLED AND ORDER ON SAVE, NO RESTART (issue 233)

Save in Preferences now switches each running logger on or off and sets the delivery order immediately. The rule, the composite and the durable worker park/restart are unit-tested (`uTestExternalLoggers`, `LiveApplyTests`, including a dispatcher held open mid-delivery); what no test can do is the real dialog, a real destination and a real log. Use Club Log or WRL in TEST mode (or DXKeeper) and a contest open. Watch `tr4w.log` for `[ExternalLoggers] Destination ... switched on/off without a restart` and the provider's own lines.

- [ ] **Enable live.** With two loggers configured and one Enabled, tick the other's Enabled box: its Connection cell reads "Applies on Save". Save (Save and close, or Apply). Without restarting, log a QSO: tr4w.log shows the delivery for BOTH loggers for that QSO, and the second one's Connection cell leaves "Applies on Save" (Idle, then Sending/Idle) within 5 s if Preferences is still open.
- [ ] **No backfill.** QSOs logged BEFORE the enable are not sent to the logger just enabled (nothing in its queue for them), only QSOs logged after Save.
- [ ] **Disable live.** Untick Enabled, Save, log a QSO: the disabled logger shows no delivery line for it, the other one does. Edit or delete one of the QSOs that logger already holds: that edit IS still sent to it (existing bindings keep following edits), as before.
- [ ] **Queued work survives a disable.** Take a logger offline (no network), log two QSOs so they sit pending, untick it, Save: the pending count in its Edit dialog is unchanged. Tick it again, Save, restore the network: the two QSOs are delivered once each (no duplicates at the destination).
- [ ] **Quick off/on while a request is out.** With a slow or blocked destination, untick, Save, tick, Save at once: no second worker (one `[ExternalDelivery]` worker per logger in the log), no freeze of the Preferences dialog.
- [ ] **Order.** Drag two active loggers into the reverse order, Save, log a QSO: the lines for the two loggers appear in the new order.
- [ ] **A changed key or host is NOT applied live.** Edit an active logger's API key (or the DXKeeper host), Save: the status line says N logger(s) apply after you restart, its Connection cell reads "Restart TR4W to apply", and the next QSO still goes with the OLD settings. Restart: the new settings are used. Untick a logger whose key was edited, Save: it stops at once.
- [ ] **Remove live.** Remove an active logger's definition, Save: it receives nothing new. Add a brand-new logger and tick it, Save: its row reads "Restart TR4W to apply" until restart.

## Added 2026-11-09 -- THE WINDOWS (WinHTTP) HTTP TRANSPORT, NETWORK HTTP TRANSPORT (issue 224, S2)

Needs a Windows 11 machine (Windows 10 may work and is unsupported). The transport is built and its plain-HTTP
loopback contract suite is green; the default stays `generic`. Everything below is what no loopback test can
prove (docs/HTTP_TRANSPORT_DESIGN.md, "S2, as built" and section 5). Set Preferences > Network > "How downloads
and uploads connect" to `auto`, Save, and read `tr4w.log`.

- [ ] **It is selected, and OpenSSL is not.** After the first request the log has `[HTTP] transport: winhttp (setting: auto)`. With `cacert.pem` deliberately absent from beside the exe (and from the data directory), no `[TLS] CA bundle` line and no OpenSSL load appear, and a version check, a CTY download and a TRMASTER download succeed. (This is the failure class of issue 221 gone.)
- [ ] **Switching live.** Change the setting to `generic`, Save, make a request: a second `[HTTP] transport: generic (setting: generic)` line; back to `auto`: `winhttp` again. No restart. Setting `platform` on this machine selects winhttp; there is no Warn.
- [ ] **A good host.** `https://tr4w.net/version.json` (the Help menu's version check) works; note the TLS version in a capture if one is handy.
- [ ] **Club Log and WRL.** A Club Log test-mode create and a WRL create against throwaway accounts each settle confirmed.
- [ ] **A bad certificate is refused, and nothing was sent.** badssl.com's expired, wrong.host, self-signed and untrusted-root hosts, through an external-logger style caller that does not follow redirects: each settles with a `*_NOT_SENT` retry code and the request is absent from the server's log. (A caller that follows redirects reports "may have been sent" for the same failure by design.)
- [ ] **Verify off.** With `network.verifyServerCertificates` false, the self-signed host proceeds and the Warn line says checking is OFF.
- [ ] **Timeouts.** A black-holed address (for example `http://10.255.255.1/`) with the callers' 5 s connect timeout: record the real return time and the failure kind. The IO timeout was measured to be rounded up to a multiple of about 4 s (so 5 s gives 8 s); the connect timeout was NOT measured and may do the same. A timeout is `hfIOTimedOut` ("may have been sent"), never a not-sent kind.
- [ ] **A proxy.** With a real system proxy configured (and, separately, a PAC file): the request goes through it. On a network with no WPAD server, a request does not stall (the loopback tests did not, but they bypass the proxy). Record what `WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY` honours: the user's Internet Options or the machine's WinHTTP setting.
- [ ] **An https to http redirect is refused.** A URL that answers 302 from https to http: the request fails, the log shows `ERROR_WINHTTP_REDIRECT_FAILED`, nothing is followed. (The plain-HTTP loopback suite cannot test this.)
- [ ] **A plain `http://` URL: what the transport does, and what the program says (HSTS).** Measured with `curl` on 2026-11-09, NY4I's two sites: `http://uparc.org` answers `200 OK` directly over plain http, with no redirect (the site sends `strict-transport-security: max-age=31536000; preload; includeSubDomains` only on https, so a browser upgrades the URL from its own preload list and a client without that list never does); `http://ny4i.com` answers `301 Moved Permanently` with `Location: https://ny4i.com/`. Neither WinHTTP nor FPC's client is believed to carry an HSTS cache or preload list (unverified), so request both URLs through the WinHTTP transport and through the generic one, with a caller that follows redirects and one that does not, and RECORD each result here: the status, the final URL, whether any request left as plain http, and the exact error text or log line when a request is refused (plain-http not allowed without `AllowInsecure`, or a refused redirect). Expected: `uparc.org` returns its plain 200 with no upgrade; `ny4i.com` is followed to https when redirects are followed and ends at the 301 (not an error) when they are not. A caller that sends Basic credentials must not send them in that first plain request. Whether to add an explicit upgrade-to-https for credentialed destinations is a decision after this record.
- [ ] **HamScore, contest score post, SCP upload.** HamScore over `https://` (the default since issue 250) and, deliberately, over plain `http://` with its Basic credentials; the contest score post; the SuperCheckPartial upload of a large Cabrillo body. Each completes, and the version check (main thread) does not freeze the window for longer than its timeouts.
- [ ] **The Preferences row.** On the Network page, "How downloads and uploads connect" under "Internet downloads and uploads": the caption fits, the drop-down offers generic, auto and platform, and the tooltip shows the help text (needs `help\` staged beside the exe).

## Added 2026-11-09 -- THE TEST BUTTON BESIDE EACH ONLINE SCORING URL (issue 251)

Written with no screen and no network: unit tests pin the wording, the request (a fake transport) and the worker; the layout, the real answers and the live control are below.

- [ ] **The page fits at its design size.** Preferences > Online scoring: a **Test** button right of each of Service URL, Posting URL and Reading URL (edit boxes are 380 wide now, were 420), a one-or-two-line result under each, the plain-http note under the HamScore result, and nothing overlapping or clipped (the form was re-laid by hand: everything below the HamScore row moved down 36 px, the score board rows by 72 px; the last hint ends near y 547 of 572). Check at 100% and at 150%, and that Tab goes URL, Test, next field.
- [ ] **Each button asks its own box, and only that.** Type an address that is not saved, click Test: the label shows `Asking...`, then the answer for the TYPED text; Save stays as it was (greyed if nothing else changed; a Test never arms Save). Editing the box clears the result. Closing Preferences while it is asking neither waits nor crashes.
- [ ] **Real answers, both transports** (Network > How downloads and uploads connect: generic, then platform). Record the exact label text for: `https://hamscore.com/postxml/` (a POST endpoint: expect a status, perhaps 405 or 200), `http://uparc.org` (plain 200), `http://ny4i.com` (a 301 followed: `Answered 200 from https://ny4i.com/`), a path that is 404, a host that does not exist, a closed port, a host that never answers (timeout 10 or 15 s, WinHTTP rounds up to about 4 s), `https://expired.badssl.com/` and `https://self-signed.badssl.com/` (certificate rejected), and with `cacert.pem` hidden (the trust sentence). Put the results in `docs/HTTP_TRANSPORT_DESIGN.md` section 11, which says which kinds each transport is expected to produce. `FinalURL` from WinHTTP (`WINHTTP_OPTION_URL`) has never run: confirm it shows the redirected address and nothing for a bare host.
- [ ] **No credentials leave.** With a packet capture or the HamScore server log: the test request carries no Authorization header, no username or password, and no body (the generic transport sends `Content-Length: 0` on the GET, as `THttpRequest.Send` always does).

## Added 2026-11-09 -- ARRL 10: THE NEEDS STRIPS AND TOTALS HEADERS SHOW 10 M ONLY (issue 56)

`TContestARRL10` now states `UsesBand` (10 m only). Unit tests drive the strips and headers on the streamed form; the screen and a real log are below.

- [ ] **Mult needs for a state.** ARRL 10 on 10 m CW, type a W/VE call, enter `AZ`: "Mult needs for AZ" shows 10 on the CW and SSB rows and nothing under 160-15. Log it on CW: the CW row clears and SSB still shows 10. Switch to SSB and repeat.
- [ ] **The totals grid.** The 160-15 column headers are blank, 10 and All are named, and the numbers sit under 10 and All.
- [ ] **An off-band QSO** (log one on 20 m by mistake): it scores 0, earns no multiplier, is not a dupe, and the Cabrillo writes it as `X-QSO:`. A rescore of an existing ARRL 10 log zeroes any such QSO.

### 2026-11-10 Band map: Hide digital spots (issue 73)

- [ ] Preferences > Band map: the **Hide digital spots** checkbox sits under "Show GHz"; the note and the last two checkboxes are not overlapped or clipped.
- [ ] Searching "filter out digital" in Preferences finds the checkbox.
- [ ] With a live cluster, turning it on makes FT8, FT4 and RTTY spots disappear from the band map at once, no restart; CW and SSB stay. Turning it off brings them back; the setting survives a restart.
- [ ] A bare spot at 14.074 to 14.077 MHz is hidden (frequency rule); a spot commented "CW" at 14.074 MHz stays visible; a CQ marker on an FT8 frequency stays visible.
- [ ] Ask NY4I whether a band map right-click toggle is wanted too (the issue asked only for the Preferences setting).

## Added 2026-11-10 -- THE VERMONT QSO PARTY (issue #130)

A new by-id contest (`VT-QSO-PARTY`), built from the sponsor's 2027 rules
(`docs/ContestRules/QSOParties/Vermont/`). Unit-tested
(`uTestContestVermontQP`, including a real-engine run for an out-of-state and
an in-state entrant); nothing sees the screen, the multiplier windows or a
written file.

- [ ] **In Vermont** (New Contest, tick "I am in VT", county `CHI`). Type
  `599 NY` on 20 m CW, then `59 NY` on 40 m SSB: EXPECT both are new
  multipliers (once PER MODE), and `599 NY` on 40 m CW is not. `599 DC` is
  multiplier **MD**. `599 CHI` for another Vermont station is the county
  multiplier.
- [ ] **A county does NOT also give VT** (NY4I's ruling is not built): after a
  `CHI` QSO, a station sending `599 VT` is still shown as a new multiplier.
  Confirm that is what the screen says, so the gap is visible.
- [ ] **A DX station sends RST only.** In Vermont, work DL1xxx and type just
  `599`: EXPECT it is taken, scores 3 on CW, is a new **DX** multiplier, and
  the Cabrillo received column reads `599 DL` (the DXCC prefix, not `DX`).
  With the exchange EMPTY it is refused today (pinned): the operator must
  type the RST. Ask NY4I whether a blank DX exchange should be taken.
- [ ] **FT8 and FT4.** A WSJT-X FT8 QSO logged from WSJT-X scores 2 and earns
  no county, state or DXCC multiplier. Its GRID counts (issue 268), over the
  whole log: in Vermont, different grids divided by three, rounded down;
  outside, FN32 FN33 FN34 FN35 FN44, one each. EXPECT the total score to
  include them; the totals window does not list them. Outside Vermont, a
  WSJT-X QSO with one of the five is credited and shows its grid as the QTH;
  any other grid is an X-QSO (typed, it is refused).
- [ ] **WARC.** A 30, 17 or 12 m QSO in any mode, FT8 included, is a greyed
  X-QSO (the rules allow FT8/FT4 there; TR4W cannot say so yet).
- [ ] **A county line.** In Vermont, `599 LAM/ORL` logs two QSOs; `599
  LAM/ORL/FRA` is refused ("too many counties", maximum 2).
- [ ] **A DX entrant** (MY CALL DL1xxx; New Contest, MY STATE `DX`, and once
  more with MY STATE empty): EXPECT the CQ exchange is `5NN` alone, the ADIF
  `STX_STRING` is `599` alone, and the Cabrillo sent column is `599 DL` --
  never `DX`.
- [ ] **The power multiplier.** Set CATEGORY-POWER to LOW on a log whose points
  x multipliers is odd: EXPECT the CLAIMED-SCORE is x1.5 rounded half to
  EVEN (13.5 -> 14, 22.5 -> 22). QRP doubles; HIGH and unset are x1.
- [ ] **The Cabrillo header.** Export with LOCATION empty: EXPECT the
  "location field empty" warning (the rules reject a log without one). Check
  b4h.net/vtqp accepts the file as written. A log that holds FT8 QSOs writes two
  files, the Cabrillo without them and an ADIF of them alone (issue 272): EXPECT
  the sponsor's page takes both.
- [ ] **WA7BNM and 3830.** The class states WA7BNM 0 (not found). Look the
  contest up on the calendar and on 3830scores.com; if 3830's form breaks
  the multipliers out, the class needs a `Get3830Summary`.

## Added 2026-11-10 -- THE NEW HAMPSHIRE QSO PARTY (issue #112)

A new by-id contest (`NH-QSO-PARTY`), built from the sponsor's 2026 rules
(`docs/ContestRules/QSOParties/NewHampshire/`). Unit-tested
(`uTestContestNewHampshireQP`, including a real-engine run for an
out-of-state and an in-state entrant, each with its own MultByBand); nothing
sees the screen, the multiplier windows or a written file. NOT the New
England QSO Party.

- [ ] **Out of New Hampshire** (New Contest, MY STATE `NY`). Type `599 BEL` on
  20 m CW, then on 40 m CW, then `59 BEL` on 20 m SSB: EXPECT Belknap is a
  new multiplier on 20 and on 40 m (once PER BAND), and the SSB QSO is no
  dupe but no new multiplier (not per mode). The multiplier window and the
  summary count 2, not 1. `599 NY` is refused ("work NH stations only").
- [ ] **In New Hampshire** (New Contest, tick "I am in NH", county `HIL`).
  `599 NY` on 20 m CW is a new multiplier; on 40 m CW and on 20 m SSB it is
  NOT (every multiplier counts ONCE). Check the session really came up with
  multipliers not by band: the in-state answer comes from the class's
  `DescribeSession`, and nothing but the unit test has seen it applied.
- [ ] **`599 NH` in state** is taken and scores, but shows NO multiplier (an
  NH station sends its county). `599 DC` is multiplier **MD** (a question
  on #112).
- [ ] **A DX station sends DX.** In New Hampshire, work DL1xxx and type
  `599 DX`: EXPECT 2 points on CW, a new DX multiplier, and the Cabrillo
  received column `599 DX`. Work more than 10 DXCC countries: EXPECT the
  multiplier window and sheet keep counting them, but the CLAIMED-SCORE
  counts only 10 ("up to 10 DXCC country") -- decide whether the display
  should say so.
- [ ] **A DX entrant** (MY CALL DL1xxx; New Contest, MY STATE `DX`, and once
  more with MY STATE empty): EXPECT the CQ exchange is `5NN DX`, the ADIF
  `STX_STRING` is `599 DX` and the Cabrillo sent column is `599 DX` both
  times.
- [ ] **Bands and modes.** A 160 m, 6 m, WARC or RTTY/FT8 QSO is logged as a
  greyed X-QSO (0 points, no multiplier). FM on 10 m scores 1 and is the
  same dupe as SSB on 10 m.
- [ ] **A county line** (a question on #112: the rules are silent; built as
  two). `599 GRA/COO` logs two QSOs; `599 GRA/COO/CAR` is refused ("too many
  counties", maximum 2).
- [ ] **Between the sessions.** A QSO stamped 0400-1200 UTC Sunday still
  scores (the contest period is not built); confirm the operator sees no
  warning, so the gap is visible.
- [ ] **The Cabrillo file.** `CONTEST: NH-QSO-PARTY` (DXLog's name; the rules
  give none). Check https://w1wqm.org/submit-log.php accepts the file as
  written.
- [ ] **WA7BNM and 3830.** The class states WA7BNM 0 (not found). Look the
  contest up on the calendar and on 3830scores.com; if 3830's form breaks
  the multipliers out, the class needs a `Get3830Summary`.

## Added 2026-11-11 -- SECTION ALIASES ON IMPORT AND THE ERASE-MODE YEAR WINDOW (issues 265, 266, 267)

- [ ] **Import a D7 ADIF into Sweepstakes or Field Day.** The file carries ARRL_SECT EM (or QTH WF, SN, NY). EXPECT the log shows EMA (WCF, SNJ, NLI), the multiplier window counts it once beside a typed EMA, and a re-export writes the resolved ARRL_SECT. Work a real section contest's import before relying on it.
- [ ] **Field Day / Winter Field Day ADIF STATE.** Log a QSO with an alias section (WF, SN, ST, NY, LOS). EXPECT the exported ADIF has the STATE of the resolved section (WF is WCF, state FL; SN is SNJ, NJ; ST is STX, TX) and ARRL_SECT is the resolved section.
- [ ] **DXKeeper hand-off in a section contest.** Log EM or WF with DXKeeper connected. EXPECT DXKeeper receives EMA or WCF in ARRL_SECT, never the typed alias.
- [ ] **EUHFC or KVP, remaining multipliers in erase mode.** Work year 85, then look at the multiplier window. EXPECT 85 is gone and 84 and 86 remain (it used to hide 84 and keep 85). Year 00 is listed until worked.
- [ ] **A refused CQ zone.** In CQ WW CW type 599 45, then 599 55. EXPECT both refused with Improper zone number, and the zone field does not keep the typed value. CQ zones above 40 are no longer accepted (50-59 used to get through).

## Added 2026-11-11 -- THE CQ WW RTTY EXCHANGE PARSER (issue 274)

- [ ] **CQ WW RTTY, type the exchange the way an operator does.** On RTTY or CW: `599 5`, `599 14`, `599 5 CT` and `599 CT 14` are accepted with the zone and QTH read; `14 CT` (no RST) is accepted too. EXPECT the Exchange window shows the zone and the multiplier needs correctly and the Cabrillo line carries the typed exchange.
- [ ] **Refusals show a message.** Type `599 CT` (no zone), `599 45` (above 40), `599 14 ZZZ` and `JOE 10 CT`. EXPECT a message each time (Not enough info in exchange, Improper zone number, Improper domestic QTH naming the file, Invalid Entry) and no zone or QTH left in the entry fields. In QSL AND LOG mode a refused entry now logs no zone or QTH.
- [ ] **ARRL RTTY Roundup** uses the same parser without a zone: `599 CT` and `599 GA` are accepted with no zone needed.

## Added 2026-11-11 -- THE EUHFC AND KVP YEAR PARSER (issue 281)

- [ ] **EUHFC and KVP, type the licence year.** On CW: `599 85`, `85 599`, `599 5`, `599 00`; on Phone: `59 85`, `59 00`. EXPECT each is accepted with the year shown as the received exchange and counted once per band regardless of mode. `599 123`, `599 1982` and `599 CT` are refused with a message (it still says Improper zone number, which is awkward wording for a year). In the call window of a booted contest, also check `599 00` on Phone is refused WITH a message (the engine path returned an empty one in the unit test).

## Added 2026-11-11 -- A WORD BEFORE THE NUMBER IS NO LONGER TAKEN AS THE QTH (issue 263)

- [ ] **RSGB-IOTA.** Type `5NN 12 EU5`, then `EU5 12` and `599 12 EU5`. EXPECT the first refused with Improper domestic QTH (5NN not known) and nothing left in the entry; the other two accepted with island EU-005 and the multiplier needs header naming the call. Typing the canonical `EU-005` is still refused (3-5 characters, as in D7).
- [ ] **UBA-DX, RSGB-160, UK/EI, DARC 10 m.** `CT 123` or `JOE 123` (word first) is refused with a message naming the contest's domestic file where that file does not list the word; DARC 10 m still takes any word.

## Added 2026-11-11 -- AUTO-SEND NO LONGER KEYS THE POSSIBLE-CALL KEYS (issue 258)

A DEPARTURE FROM D7, which keyed them. `MainUnit.AutoSendKeysCallWindowKey`.

- [ ] **Each keyer: WinKeyer, CPU (DTR/RTS), and CW-by-CAT on a KY radio (K3/K4 or a Kenwood) and on an Icom.** In CQ mode on CW, with AUTO SEND CHARACTER COUNT 3, type `W1A`, then while it is keying press `,` `.` `;` (or the remapped POSSIBLE CALL keys), then finish the call. EXPECT none of the three is heard (no comma, period, AA or extra gap), the possible-call selection still moves and `;` still accepts, and letters typed after them are still keyed. On a KY radio, EXPECT no `?;` error reply from the radio after `;` (a keyed `;` used to end the `KY` command early).
- [ ] **Accept key mid-auto-send (NOT changed, ruling needed).** Press `;` to accept a possible call while auto-send is keying the partial call. Note what is keyed: the call in the window is replaced, but only the characters typed so far went out. Read from code (issue 29 trace), not observed: `ReturnInCQOpMode` does not resend the call while auto-send ran, so the accepted call may never be keyed in full.

## Added 2026-11-11 -- A TAKEN NEW-CONTEST LOG NAME ASKS THREE WAYS, NEVER "OVERWRITE" (issue 276)

The numbering is unit-tested (`uTestLogNaming`: free, taken, two taken, a gap, a sanitised call, the disk). The dialog and the re-shown New Contest window are not: nothing drives them. `uNewContest.AskAboutATakenLogName`, `SaveNewContest`, `RunNewContestDialog`.

- [ ] **The question.** Create CWOps CW Open as W1AW, log nothing, close. Start again, choose CW Open, same call, OK. Expect a box titled "This contest already has a log" naming `CWOPEN <date> W1AW.db` and `CWOPEN <date> W1AW 2.db`, with three buttons: **Create new log** (the default: Enter picks it), **Open existing log**, **Cancel** (Escape and the close box are Cancel). The word "Folder" and "Overwrite" appear nowhere. Windows and Linux (gtk2: the button order is the desktop's, which is expected).
  - Windows PASS: three choices, default Enter creates numbered log, Escape and physical title-bar X cancel. Linux remains untested.
- [x] **Create new log.** A new empty log `CWOPEN <date> W1AW 2.db` opens, serials from 1; the first log is untouched (its QSO is still there when opened later). A third session gives ` 3.db`. — Windows GUI checked 2026-11-12; see [follow-up results](GUI_BENCH_RESULTS.md#follow-up-2026-11-12). Exchange entry used Ctrl+Enter to avoid sending CW.
- [x] **Open existing log.** The existing log opens with its QSOs; no new file appears in the logs folder. — Windows GUI checked 2026-11-12; see [follow-up results](GUI_BENCH_RESULTS.md#follow-up-2026-11-12). Exchange entry used Ctrl+Enter to avoid sending CW.
- [x] **Cancel.** The New Contest window comes back as it was left (contest, call and fields still filled in); choosing another contest and OK proceeds normally, and nothing from the cancelled pass is applied. No file is created. — Windows GUI checked 2026-11-12; see [follow-up results](GUI_BENCH_RESULTS.md#follow-up-2026-11-12). Exchange entry used Ctrl+Enter to avoid sending CW.
- [ ] **File > Open Log, same three.** From a running contest, File > Open Log, New Contest for a name that is taken: Create new log relaunches on the numbered log; Open existing log relaunches on the existing one (or says it is already open, if it is the running log); Cancel returns to the dialog and the session continues if that is then cancelled.

## Added 2026-11-11 -- THE LICENCE-YEAR ROW IS LABELLED FOR WHAT IT HOLDS (European HF Championship, KVP)

The row beside "Enter the last two digits of the year of your first official amateur radio license:" read MY ZONE (a D7 artifact). The contest now names the row (`TNewContestPrompt.RowLabel`, `uAppStrings.SNewContestLicenseYearLabel`); the command queued is still MY ZONE. Unit-tested on a never-shown form (`uTestNewContestHostArea.Test_ALicenseYearRowQueuesMyZone`); not seen on a screen.

- [ ] **European HF Championship.** New Contest, choose European HF Championship. Expect the row beside the year prompt to read **MY LICENSE YEAR**, and no row to read MY ZONE. Type `64`, OK. Expect the new log's MY ZONE to be `64` (Preferences, or the sent exchange's year). Windows and Linux (gtk2): the label fits beside its field.
  - New main 4d244c6f3d26 probe: stored year 64 still reopens as 8 in Preferences; #300 remains reproducible. Broader export passes remain scoped to e1e4.
  - Windows 100% label/input PASS: MY LICENSE YEAR fits and 64 was entered. Saved-year storage is 64, but reopened Preferences displays 8: FAIL [#300](https://github.com/TR4W/TR4W-D12/issues/300), tested e1e4 build. Linux remains open. [Evidence](GUI_BENCH_RESULTS.md).
- [ ] **KVP.** The same with KVP.
  - Windows 100% label/input PASS using the visible name KV PRVENSTVO ZRS; saved-year storage is 64, but reopened Preferences displays 8: FAIL [#300](https://github.com/TR4W/TR4W-D12/issues/300), tested e1e4 build. Linux remains open. [Evidence](GUI_BENCH_RESULTS.md).
- [ ] **Another contest is unchanged.** Choose NAQP CW: its rows still read MY STATE and MY NAME.
  - Windows 100% PASS: NAQP CW shows MY STATE / MY NAME, with FL / TOM entered. Other platforms not checked. [Evidence](GUI_BENCH_RESULTS.md).

## Added 2026-11-11 -- THE CWT'S QTH-OR-MEMBER ROW IS LABELLED FOR WHAT IT HOLDS; SUBMIT ARRL LOG IS GREYED OUTSIDE AN ARRL CONTEST

The CWT's row beside "Enter your name and QTH (US state, Canadian Province or DX country) or member number:" read MY STATE. The contest now names the row (`uAppStrings.SNewContestQTHOrMemberLabel`); the command queued is still MY STATE. Tools > Submit ARRL Log opens the ARRL's portal and was enabled for every contest; it is now greyed unless the contest says `SubmitsLogToARRL` (the ARRL DX, Sweepstakes, 160, 10 m, Digi, three VHF runnings, RTTY Roundup and Field Day). Unit-tested (`uTestNewContestHostArea.Test_ACWTMemberRowQueuesMyState` on a never-shown form, `uTestContestUI.Test_OnlyARRLContestsOfferTheARRLLogPortal`); neither seen on a screen.

- [ ] **CWT row label.** New Contest, choose CWops Test (CWT). Expect two rows: MY NAME, then **MY QTH OR MEMBER NO** beside the QTH/member prompt; no row reads MY STATE. Type a name and `1234`, OK. Expect the new log's MY STATE to be `1234`. Windows and Linux (gtk2): the 19-character label fits the 160-pixel label column (CATEGORY-TRANSMITTER, 20 characters, already does).
  - Windows 100% label/input PASS: MY NAME / MY QTH OR MEMBER NO fit, TOM / 1234 entered. Saved MY STATE and Linux remain open. [Evidence](GUI_BENCH_RESULTS.md).
- [ ] **Locust QSO Party / NCCC Sprint unchanged.** Their rows still read MY NAME and MY STATE (they take a QTH, not a member number).
  - NCCC Windows 100% PASS: MY NAME / MY STATE. Locust NOT RUN: the visible list marks it inactive and New Contest has no exchange fields; clarify whether a legacy log is intended. [Evidence](GUI_BENCH_RESULTS.md).
- [ ] **Submit ARRL Log greyed for the CWT.** Open a CWT log: Tools > Submit ARRL Log is greyed. Windows, Linux and macOS (one menu, built once).
- [ ] **Submit ARRL Log enabled for an ARRL contest.** Open an ARRL DX CW (or Sweepstakes, Field Day) log: the row is enabled and opens contest-log-submission.arrl.org.
- [ ] **NY4I's call: does Field Day belong on that portal?** The row is enabled for Field Day, but the agent that built it believes Field Day entries go through a separate Field Day web form, not contest-log-submission.arrl.org. Left unset (greyed) and unverified: IARU HF (probably the same ARRL portal) and ARRL Kids Day (probably an online form). Say which of the three should be on or off.

## Added 2026-11-11 -- A REFUSED CW OPEN EXCHANGE SAYS WHAT IS MISSING

Pressing Enter in CW Open with the serial or the name missing used to do nothing. `ProcessQSONumberAndNameExchange` now sets the message (CW Open, the four EU Sprints and MST share it): **No QSO number found!!**, **No name found!!** or **Not enough info in exchange!!**; an all-digit serial too large for the field gives the first. Unit-tested (`uTestQSONumberAndNameEntry`, including the engine path); the contest matrix moved only the `err=` field of 93 parse lines in each of those six contests (re-frozen with the reason recorded). 34 other parsers still refuse silently: not changed (issue to follow).

- [ ] **CW Open, serial missing.** Call W7SP, type only a name (`WOODY`), Enter: the status line under the entry fields (QUICK COMMAND, black by default) reads **No QSO number found!!** and the caret is left alone. Nothing is logged.
  - Windows behavior PASS with Ctrl+Enter: exact message, focus retained, zero contacts. Screenshot shows BLACK text; this line said red until 2026-11-15, and NY4I agreed black is right ([#296](https://github.com/TR4W/TR4W-D12/issues/296); D7 never drew it red). Its colour is the QUICK COMMAND row of Preferences > Colors.
- [x] **CW Open, name missing.** Type only `234`, Enter: **No name found!!**. — Windows GUI checked 2026-11-12; see [follow-up results](GUI_BENCH_RESULTS.md#follow-up-2026-11-12). Exchange entry used Ctrl+Enter to avoid sending CW.
- [x] **CW Open, a good exchange.** `234 WOODY`, Enter: logs as before, no error text left over from the earlier attempts. — Windows GUI checked 2026-11-12; see [follow-up results](GUI_BENCH_RESULTS.md#follow-up-2026-11-12). Exchange entry used Ctrl+Enter to avoid sending CW.
- [x] **Empty Enter still shows nothing in CW Open** (known gap: it exits before any parser runs; follow-up). — Windows GUI checked 2026-11-12; see [follow-up results](GUI_BENCH_RESULTS.md#follow-up-2026-11-12). Exchange entry used Ctrl+Enter to avoid sending CW.

## Added 2026-11-11 -- "CONNECT RADIOS AT STARTUP" IS ON THE PROFILE, AND STARTUP OBEYS IT (issue 286)

The old station-wide box was read by nothing: every start connected the active profile's radios whatever it said. The setting is now the profile's (`connectAtStartup`, a missing key reads as on, so nothing changes on upgrade) and `LogCfg` skips the two radio connects when the active profile says off. The old `general.autoConnect` is not migrated (it never did anything) and is dropped on the next save. Note for the earlier report: deleting a RADIO does not change the box now; it follows the selected PROFILE.

- [ ] **Radios page layout.** The box sits inside the Station profile group beside "SO2R enabled", does not overlap it, follows the profile combo, and is greyed with no profiles. Tab order goes SO2R, Connect at startup, Activate. Windows and Linux (gtk2).
- [ ] **Off means no connect.** Untick it on the active profile, Save, restart: tr4w.log shows `[Startup] profile "..." does not connect its radios at startup` and `radios not connected`, and no `Created Radio ... thread` line. F1 (CW), clicking a band-map spot and typing a frequency must not crash with no radio.
- [ ] **Activate and Reset Radio Ports still connect** with the box off.
- [ ] **On connects as before** after ticking it again and restarting. An old `tr4w.json` with `general.autoConnect` loads with no ERROR line about an unknown key.
- [ ] **Caption question.** The box shows the profile selected in the combo, but startup uses the ACTIVE profile. Should the caption say "when this profile is active"? (New string if yes.)

## Added 2026-11-11 -- DX LAB PATHFINDER DDE TIMING LINES (issue 252, on hold)

`uDXLabPathfinder` now logs how long each DDE connect takes (debug level). One start with SpotCollector enabled showed 47 ms (Pathfinder probe) and 16 ms (SpotCollector). A slow start recurred on 2026-12-23 (20.9 s) and the work moved to its own thread; see the top of this file.

- [ ] **Collect the lines whenever a start feels slow** (DEBUG LOG LEVEL on, SpotCollector enabled): `rg -a --no-ignore -g "*.log*" "DdeConnect took"` from the repo root (cmd.exe: double quotes; `-a` because tr4w.log can hold a NUL byte). Seconds = the DDE call is the cause; near zero = machine load, close the issue.

## Added 2026-11-11 -- THE CW OPEN'S MULTIPLIER ROW SAYS CALLS (issue 277)

The totals grid's prefix-multiplier row is now the contest's label (`TTotalsDisplay.PrefixMultsCaption`, beside the domestic captions IARU and the Russian contests already state). The CW Open says **Calls**, because its multiplier is each different callsign worked (the sponsor: "each different call sign is a multiplier the first time it is worked in that session"). Every other contest still says **Prefixes**. A label only: no count or score changes. Unit-tested (`uTestContestDisplay.Test_TotalsDisplay`). The Zones row is NOT changed -- see the last item.

- [ ] **CW Open totals block.** Open (or create) a CWOps CW Open log. The left column reads QSOs, **Calls**, Zones; it no longer says Prefixes. Log one QSO (e.g. K6RB): the Calls row counts 1 on its band and in the All column. Windows and Linux (gtk2): "Calls" fits the left column.
- [ ] **Another contest unchanged.** Open a contest with a real prefix multiplier (CQ WPX CW): the row still reads **Prefixes**.
- [ ] **Wording.** Is "Calls" the word you want (the issue suggested "Callsign multipliers" or "Unique calls"; the grid's left column is narrow)? It is one resourcestring, `uAppStrings.STotalsCallsignMults`.
- [ ] **Live score check for the CW Open's Zones row (feeds a follow-up stage).** The class still counts CQ zones as a multiplier (carried from the D7 row); the sponsor's current rules name only callsigns, so removing it is a separate stage. The frozen contest matrix counts zones into the score -- 15 x (11 calls + 10 zones) = 315 -- and its QSO 16, which carries NO zone (0), still counted one zone on 80 m. Whether a live CW Open log does the same is unverified: log two QSOs and read the Zones row and the score (the issue saw 1 Pts after one QSO). Removing it is a rule change (zone pins, kind pin, matrix re-freeze), for NY4I to rule on (a follow-up issue), not done here.

## Added 2026-11-11 -- A NEW CONTEST NAMED LIKE THE OPEN LOG DOES NOT OFFER "OPEN EXISTING"

From File > Open Log, New Contest for the same contest, date and callsign as the log already running used to offer Open existing, and choosing it did nothing visible (only the quick line "That log is already open."). Now, when the taken name is the open log (`uNewContest.IsOneOfOpenContestFiles`, the same `IsSameLogFile` comparison `[OpenLog]` makes), the question says it is the log you have open and has two buttons: Create new log and Cancel (`SNewLogNameTakenOpenBody`, translations fuzzy-empty). The answer is read by modal result (`TakenLogOutcome`, unit tested). tr4w.log says `[NewContest] the log name is taken by the log already open, so Open existing is not offered: <file>`.

- [ ] **Same contest as the open log.** With a CWOps CW Open log for today open, File > Open Log > New Contest, choose CW Open with the same callsign, OK. The question names the open log, says it is the log you have open, and shows **Create new log** and **Cancel** only (no Open existing). Read the wording on Windows, and the button order on gtk2 if you can.
  - Windows wording/two-choice PASS on e1e4 build: question names the open log and offers Create new log / Cancel only. Cancel preserves form/session. Gtk2 remains open. [Evidence](GUI_BENCH_RESULTS.md#already-open-name-e1e4-build).
- [ ] **Create new log.** From that question: TR4W restarts on `... NY4I 2.db` (or the next free number), a new empty log; the old one is unchanged.
- [ ] **Cancel and Escape.** Each returns to the New Contest window as you left it; nothing is created and the running log is untouched.
  - Windows Cancel-button PASS with preserved form/session; Escape in this in-session two-choice question remains untested.
- [ ] **A taken name that is NOT the open log still has three buttons.** At startup (nothing open), New Contest with a name that exists shows Create new log / Open existing log / Cancel, and Open existing opens it. Likewise from File > Open Log when the taken log is a different one from the running log.

## Added 2026-11-11 -- THE CW OPEN COUNTS NO ZONES (issue 277)

The CWOps CW Open no longer has a zone multiplier. Its sponsor's current rules (cwops.org/cwops-tests/cw-open) name one multiplier, "each different call sign ... the first time it is worked in that session", and never mention zones; DXLog's CWOpen.txt agrees. The class had carried the D7 row's 40 CQ zones. Its score is now QSO points x different callsigns. **This replaces two items in the "MULTIPLIER ROW SAYS CALLS" section above:** the left column is now QSOs and **Calls**, with no Zones row, and the live score check there is answered by this section. Unit-tested (`uTestZoneMultiplier`); the contest matrix moves for CWOPEN only (the zone flag, zones.max, the zone counts, the ADIF CQZ tag, the score 315 -> 165). Points (1 a QSO, a dupe per band) are unchanged.

- [ ] **No Zones row.** Open (or create) a CWOps CW Open log. The totals block's left column reads QSOs and **Calls** only; no Zones row. Windows and Linux (gtk2).
  - Windows 100% PASS on the main-executable snapshot 98db42069823: QSOs / Calls only. Linux remains open. [Evidence](GUI_BENCH_RESULTS.md).
- [x] **Two QSOs, the score.** Log two QSOs with different callsigns on one band (e.g. K6RB 1 ROB, W1AW 2 JOE on 20 m CW). Calls reads 2 and the score reads **2 x 2 = 4** (before this change it would have counted their zones too). Work K6RB again on 40 m: a new QSO (points 3), no new multiplier, score **3 x 2 = 6**.
  - Windows UI PASS, 2026-11-11: K6RB / W7SP on 20 m -> 2 QSOs, 2 Calls, 4 Pts; K6RB on 40 m -> 3 QSOs, 2 Calls, 6 Pts. Main executable SHA256 98db42069823..., debug CRC 51ADCB58; Ctrl+Enter, no hardware/CW. [Screenshots and full build identity](GUI_BENCH_RESULTS.md).
- [x] **The remaining-multipliers window** opens on callsigns/prefixes rather than zones (its default was zones, because LogCfg asks for zones before prefixes); it shows no zone list for this contest.
  - Windows GUI PASS 2026-11-12, pinned e1e4 build: actual local exports/Default window reviewed; no external submission. [Evidence](GUI_BENCH_RESULTS.md#cw-open-exports-and-remaining-multipliers-e1e4-build).
- [x] **ADIF export.** File > export ADIF from that log: the records carry no `<CQZ:..>` tag. Cabrillo is unchanged (serial + name).
  - Windows GUI PASS 2026-11-12, pinned e1e4 build: actual local exports/Default window reviewed; no external submission. [Evidence](GUI_BENCH_RESULTS.md#cw-open-exports-and-remaining-multipliers-e1e4-build).
- [ ] **An existing CW Open log** opened after the update. Expected (by reading, not measured): on open the score STILL counts the zones, because loading trusts the zone flags stored in each QSO; after a Rescore (or `/RESCORE`) the flags are re-derived, the zones drop out, and the score is points x calls. Report whether opening alone already shows the lower score.

## Added 2026-11-12 -- EUROPEAN HF CHAMPIONSHIP AND KVP EXPORT THE STATED YEAR, NOT A CAPTURED ZONE

Unit-tested (`uTestLogMyFacts.TestALicenceYearIsNeverReplacedByACapturedZone`, through the same rule PostUnit asks); not yet seen in a real export. The fault was in NY4I's own log (`EUROPEAN HFC 2026-11-11 NY4I`): MY ZONE (the year) 80, captured ITU zone 8, Cabrillo sent `08`; editing the QSO's ITU zone to 42 sent `42`.

- [x] **Cabrillo sends the year.** In that log (or a new EUHFC log with MY ZONE = your licence year), export Cabrillo: every QSO's sent column is `599 80` (your year), not your ITU zone.
  - Windows e1e4 PASS: new EUHFC and KVP test logs with year 64 each export 599 64. Local file verified, upload declined. [Results](GUI_BENCH_RESULTS.md#license-year-exports-and-preferences-edit-e1e4-build).
- [ ] **ADIF sends the year.** Export ADIF: every `STX_STRING` is `599 80`; `MY_CQ_ZONE` and `MY_ITU_ZONE` still carry the captured zones, unchanged.
  - Sent-year Windows PASS for EUHFC and KVP: STX_STRING=599 64; MY_ITU_ZONE=8. MY_CQ_ZONE is absent in these fixtures, so the complete captured-zone requirement remains open. Captured-CQ metadata discrepancy now filed as [#305](https://github.com/TR4W/TR4W-D12/issues/305).
- [x] **An edited ITU zone moves nothing.** Edit QSO, change "ITU zone" to 42, save, export both again: the sent year is still 80.
  - Windows e1e4 PASS: EUHFC keeps sent year 64 after ITU=42; IARU sends ITU 42 after the same edit. Both actual ADIF and Cabrillo verified. [Comparison](GUI_BENCH_RESULTS.md#captured-itu-zone-edits-e1e4-build).
- [ ] **Changing MY ZONE changes the year.** Set MY ZONE to another year (e.g. 05), export: every sent column reads `05`, in both files. Same in a KVP log.
  - Windows FAIL on both EUHFC and KVP: editing visible Preferences License year to 05 and saving leaves stored MY ZONE=64 and ADIF STX_STRING=599 64. [#300 follow-up](https://github.com/TR4W/TR4W-D12/issues/300#issuecomment-6817167958).
- [x] **A real zone contest unchanged.** In a CQ WW or IARU log, edit a QSO's captured CQ (CQ WW) / ITU (IARU) zone and export: that QSO's sent zone follows the edit, as before.
  - Windows e1e4 PASS: EUHFC keeps sent year 64 after ITU=42; IARU sends ITU 42 after the same edit. Both actual ADIF and Cabrillo verified. [Comparison](GUI_BENCH_RESULTS.md#captured-itu-zone-edits-e1e4-build).

## Added 2026-11-12 -- THE LINK THROUGH A TAILCAT TUNNEL (issue 293)

The forwarder is measured outside TR4W (`tools/netprobe` through it, same result as the plain port). The link INSIDE a running TR4W has not been seen. Needs the 64-bit build with `libtailcat.dll` beside the executable, and a TR4WServerPy on network protocol 4 started with `--tailcat`.

- [ ] **Connects.** Preferences > Network: paste the address, tick Use Tailcat, leave Server as it is, Save. Net > Connect. The status line reads connected to `Tailcat:1061`; `tr4w.log` has `the Tailcat tunnel is up: the server answered in N ms` and never the address.
- [ ] **Catch-up.** With QSOs in the server log that this log lacks, the catch-up runs through the tunnel (the server log shows a second connection, on the sync port).
- [ ] **QSOs pass both ways** with a second station on the LAN side.
- [ ] **Unticked** goes back to Server/Port with the address still stored.
- [ ] **Ticked with an empty address:** one warning saying so, no connection to Server.
- [ ] **Wrong address** (change a character): one warning after about 15 s that there was no answer through the tunnel; the retries stay silent.
- [ ] **Server stopped mid-session:** the link drops and retries; restart the server and it reconnects without touching Preferences.
- [ ] **Net > Disconnect, then exit:** no long wait at exit.
- [ ] **Two separate networks** (station on a phone hotspot, server at home).
- [ ] **The checkbox** sits right of the Tailcat address on the same row and does not overlap the reveal button; Tab goes address, Use Tailcat, This station.

## Added 2026-11-12 -- NEW CONTEST PROMPTS, LOG NAME, RST/NUMBER/QTH PARSER (issues 290, 287, 284, 282)

- [ ] **Locust QSO Party and NCCC Sprint prompt (290).** New Contest, Show inactive contests, choose Locust QSO Party; then NCCC Sprint. Beside the second row the prompt reads `Enter your name and QTH (US state, Canadian Province or DX country):` with no "or member number"; the row reads MY STATE. CWops Test (CWT) still says "... or member number:" beside MY QTH OR MEMBER NO.
- [ ] **Jock White Field Day branch number (287, 320).** New Contest, Jock White Memorial Field Day: the row beside "Enter your Branch number:" reads **MY BRANCH NUMBER** and takes 00 to 99. Enter 07 and log a contact: the exchange sent and the Cabrillo line end in 07, and MY ZONE is not changed. Preferences > Station information has a Branch number box. Open an OLD Jock White log that stated its branch as MY ZONE: Tools > This contest's values shows it as MY BRANCH NUMBER.
- [ ] **A new log is named by the UTC date (284).** On a US evening after 00:00 UTC (e.g. 20:00 EST), create any new contest. The default file name carries the UTC date (tomorrow's local date), e.g. `CWOPEN 2026-11-13 NY4I.db` at 20:00 EST on 2026-11-12. An existing log keeps its name when opened.
- [ ] **RSGB IOTA, reference first with RS(T) (282).** Type `EU5 599 12` for a G station: logged with island EU-005, RST 599, number 12 (it logged number 599 before).
- [ ] **RSGB IOTA, unknown reference in the standard order (282).** Type `599 123 XYZ`: refused, the status line says `Improper domestic QTH!! (XYZ not known)` (it was refused with no message before), and the QSO keeps no QTH or number. `123 JOE CT`: refused with `No QSO number found!!`.
- [ ] **UK/EI, same (282).** As a G station, `599 123 ZZZ` is refused naming uk-ei.dom; `AB 599 12` logs district AB, number 12.

## Added 2026-11-12 -- A SETTING'S VALUE IS NO LONGER CUT OR RE-ENCODED (issue 302)

`CheckCommand` takes strings, the contest `.cfg` is read as whole lines, and the settings object reads and writes a string property without an AnsiString hop. Unit-tested in `uTestSettingValueWidth` (45 checks); none of it has been seen in a running program. Use a name with an accent, a Cyrillic and a Chinese character, e.g. `José Ж 中`.

- [ ] **Preferences, accented MY NAME.** Station page, Name `José Ж 中`, Save. Reopen Preferences: the field shows exactly `José Ж 中`. Exit, restart: still exact. `settings\tr4w.json` holds it (as UTF-8 or a `\u` escape), not `Jos?` or `JosÃ©`.
- [ ] **Where the name is SENT.** In a contest that sends MY NAME (CWops CWT, NA Sprint), the name appears on the main window and in a sent CW/SSB message as stored. Note what a CW keyer does with the non-ASCII characters (expected: not keyed); that is outside this change, but record it.
- [ ] **A contest .cfg import, accented name.** Import an old contest whose `.cfg` (saved as UTF-8) has `MY NAME = José Ж 中`. In the opened contest the name reads `JOSé Ж 中` -- the .cfg reader upper-cases a..z only, as it always has -- and the station's own name in Preferences is unchanged. Close and reopen the contest: the same.
- [ ] **A .cfg saved in Windows-1252** (an old D7 file) with `MY NAME = José`: record what TR4W shows. Expected and NOT changed by this work: the byte is decoded as UTF-8 and the é is lost. If that matters, it is a separate import question.
- [ ] **A long value.** Preferences > Network, a Tailcat address of 300+ characters: saved and shown whole after a restart. The message editor (Alt-P, edit a memory) with more than 255 bytes of text: OK shows a warning box ("The message is N bytes long and a message holds 255. Shorten it and press OK again."; the caption has its own); after it the dialog stays open with the field focused, nothing is saved, and `tr4w.log` has an `[EditMessage] ... not saved` line.
- [ ] **Multi-op.** Two positions: change a shared setting whose value is more than 255 bytes (or 128+ Cyrillic characters). The sender's status line reads "<SETTING> was not sent to the other stations: it is N bytes and the network carries 255." with a warning beep, `tr4w.log` has `[Net] ... NOT sent`, and the other position keeps its value; a short value is still shared as before.

## Added 2026-11-14 -- THE SETUP WIZARD (docs/SETUP_WIZARD_DESIGN.md)

The rules and the page order are unit-tested (`uTestSetupWizard`, `uTestSetupWizardForm`) and the window streams; nothing below has been seen in a running program. Start a brand-new install with `--settings <empty folder>`.

- [ ] **Opens once, by itself.** New Contest first (callsign typed there), then the wizard over the main window with that callsign filled in and zone, ITU zone, country and continent filled from it. No MY GRID question as well. Cancel, restart with the same settings folder: no wizard, no grid question. Tools > Setup Wizard... opens it again.
- [ ] **Keyboard focus at startup.** Note whether the wizard or the main window has the keyboard when it first appears (the main window is promoted after startup). If it is the main window, record it -- a typed callsign would go to the log.
- [ ] **Derived fields.** Change the callsign to another country's: the four derived boxes follow after a short pause. Type your own CQ zone, then change the callsign again: your zone stays. A callsign CTY.DAT does not know (e.g. `ZZ9ZZ`) says so beside the box and changes nothing.
- [ ] **Radio.** Tick A radio, Next, Set up the radio...: the same radio editor Preferences uses opens, and the wizard's buttons are disabled until it closes. OK in the editor shows a one-line summary. Create configuration: the radio connects without a restart, Preferences > Radios lists it, the active profile has it in slot 1.
- [ ] **WinKeyer.** Tick A WinKeyer, set its port, Create: CW from F1 keys through the WinKeyer without a restart. Give it the radio's port on purpose: Create configuration asks Preferences' "Port conflicts ... Apply anyway?" with No as the default; No stays on the page with nothing written, Yes creates it and the result page lists the ports. With Preferences open mid-wizard, Create configuration refuses with a message and writes nothing.
- [ ] **DX cluster.** The Server list is the public directory (TRCLUSTER.DAT). Pick one, leave the login blank, Create: the DX cluster window connects to it and logs in as MY CALL.
- [ ] **Preferences open.** With Preferences showing, Tools > Setup Wizard... refuses with a message. Close Preferences, run the wizard and add a radio, then reopen Preferences and Save without changes: the wizard's radio is still there.
- [ ] **Second run.** Run it again with the same radio name: a second radio "Radio (2)" is added and put in slot 1; nothing fails.
- [ ] **Layout on Linux (gtk2) and macOS.** Captions and the bottom buttons fit; "Create configuration" is not clipped.

## Added 2026-11-15 -- SPLIT BY '-' ON A FLEX WITH SLICE B ACTIVE (issue 259)

The SmartSDR API driver (Radio Control Port = TCP 4992) now reads each slice's `active=1` and treats that slice as the receive VFO (slice 0 = A, slice 1 = B). The `-` entry puts the TX frequency on the OTHER slice. With slice 0 active the commands are exactly as before. With slice 1 active it tunes slice 0, then sends `slice set 0 tx=1`, `slice set 1 tx=0`, `slice set 1 active=1`. Split OFF returns TX to the active slice. Split is now reported as "TX slice is not the active slice". Unit-pinned in `uTestFlexAPISplit`; nothing has been run against a radio. The serial / TCP 5002 CAT driver (`TFlexCAT`) is NOT changed. Watch `tr4w.log` at TRACE for `[FlexAPI] Slice n active` and `[FlexAPI TX]`.

- [ ] **Slice A active (regression).** Press `-`, enter a TX frequency. Slice B is created if needed and tuned there, TX moves to B, receive stays on A, and TR4W shows split. Press `-` again: split off, TX back on A.
- [ ] **Slice B active.** Click slice B in SmartSDR so it is active. Press `-`, enter a TX frequency. Slice A is tuned to it, the TX flag moves to A, slice B stays active and its frequency is NOT changed, and TR4W shows split. Press `-` again: split off, TX back on B (not on A).
- [ ] **The main window follows the active slice.** NEW BEHAVIOUR: with slice B active, TR4W's frequency display shows slice B's frequency (the poller publishes the active VFO). Say whether that is wanted.
- [ ] **Known, not a regression: with slice B active, a band-map click, a band change or Alt-M still tunes slice A** (they write VFO A, the same "tune writes A" limit as the TS-890 above). Because the display now shows slice B, the displayed frequency will not move on such a click. Report what you see.
- [ ] **Band-map QSX with slice B active.** Unchanged on purpose: it writes slice B, puts TX on B and makes slice A active (the old commands). Report what the radio does.
- [ ] **Close slice B in SmartSDR while it is active.** TR4W goes back to receiving on A and reports no split.

## Added 2026-11-15 -- THE SPAN FUNCTION-KEY COMMAND (issue 192)

A function-key message can now carry `SPAN=<kHz>` (decimals allowed, e.g. `SPAN=2.5`), `SPAN=+` or `SPAN=-`, between CTRL-C and CTRL-D like any other command; CTRL-A in front sends it to the inactive radio. A width is a REQUEST (the K4 clamps, an Icom snaps to its nearest rung); `+`/`-` is the radio's own step (1 kHz on a K4, one rung on an Icom). A radio with no panadapter logs a warning and does nothing. The syntax is unit-tested; nothing has been sent to a radio. The status line always reads `"SPAN" command is executed.` -- a refusal is in `tr4w.log`, not on screen.

- [ ] **K4 over the network.** Program F-keys with `SPAN=24`, `SPAN=+`, `SPAN=-`. Each changes the K4's span (on the radio and in the panadapter window).
- [ ] **IC-7610 / IC-9700 / IC-7760 over LAN.** `SPAN=50` gives 50 kHz; `SPAN=60` snaps to the nearest rung; `SPAN=+` / `SPAN=-` move one rung.
- [ ] **A radio with no panadapter.** The key does nothing and the log has `[SPAN] ... has no panadapter span control`.
- [ ] **SO2R.** CTRL-A in front of the command changes the inactive radio's span, not the active one's.

## Added 2026-11-15 -- ALT-M ON A TEN-TEC ORION AND OMNI VI (issue 181)

Orion: no change; Alt-M already sends `*AF..` then `*RMM<d>` (pinned now in `uTestTenTecModeSet`). Omni VI: the CW mode set is now `$06 $03` with NO filter byte, as D7 sent it (`(RadioModel = OMNI6) and (Mode = CW)`); other modes keep `$06 <mode> $01`. Watch `tr4w.log` at DEBUG for `[Orion` and `SetMode] Sending $06`.

- [ ] **Orion.** Alt-M from CW to SSB and back: the radio changes mode each time (USB above 10 MHz, LSB below).
- [ ] **Omni VI.** Alt-M from SSB to CW: the radio goes to CW (it used to receive a filter byte it rejects in CW). Alt-M back to SSB: it goes to USB/LSB. Note any NAK in the log.

## Added 2026-11-15 -- THE WATERFALL EMPTIES ON A SPAN CHANGE (issue 159)

The panadapter's waterfall used to keep rows captured at the old span and draw them across the new one. A span change now empties it (black) and it refills from the new span; a VFO move (centre change) keeps it. Unit-pinned in `uTestSpectrumRadioState`.

- [ ] **K4.** Press SPAN on the radio (or `#SPN` from TR4W): the waterfall goes black and refills; no band of old rows stretched across the new width. Turn the VFO: the waterfall is kept and scrolls as before.
- [ ] **Pause, change span, resume.** The waterfall empties on resume, not before.
- [ ] **Note it if the waterfall blanks twice in quick succession on one SPAN press** (the header-before-bins frames noted in the issue would do that); the cure is the larger fix (keep each row's span and re-map).

## Added 2026-11-15 -- K4 SPLIT WHEN VFO B IS IN A DIFFERENT MODE (issue 34)

No code change: this is the case `6c7580c7` (2026-08-25) was written for and never benched. `TK4Radio.SetFrequency` sends `MD$` only when VFO B's mode differs (`ModeAlreadySet`), and when the K4 then drops split as a late side effect of that mode change, the `FT` arm re-asserts `FT1;` ONCE and logs a WARN (`rcSplitClearedByModeChange`, pinned in `uTestSplitReassert`). The 2026-08-25 bench had B already in CW, so the re-assert never had to fire. Watch `tr4w.log` at DEBUG for `MD$`, `FT1;` and `re-asserting once`.

- [ ] **K4, B in a different mode.** Put VFO A in CW and VFO B in SSB on the radio. In TR4W press `-` and enter a CW transmit frequency. EXPECT: B goes to CW at that frequency, the K4 shows SPLIT and stays in split, TR4W shows split, and no error. Note whether the log shows the re-assert WARN (expected at most once).
- [ ] **The reverse.** A in SSB, B in CW, enter a phone transmit frequency: same expectations.
- [ ] **If any error appears, copy its exact text** (screen and `tr4w.log`) into issue 34 -- the original report did not say what the error was.

## Added 2026-11-15 -- IC-7700, EITHER LINK (issue 31)

Registered `[rlSerial, rlNetwork]` since `03935174`; never run. The driver header (`uRadioIcom7700.pas`) lists what to watch.

- [ ] **Connect** over LAN (and serial if to hand). Frequency and mode of VFO A and VFO B follow the radio. If VFO B never updates, or the log shows `$25`/`$26` NAKs, say so: Hamlib assumes those commands fail on this model.
- [ ] **CI-V transceive item.** Note whether the log says `CI-V Transceive confirmed ON` or `is OFF` while the radio's CI-V Transceive menu is ON. A false OFF (or neither line) means the `$1A $05` menu item is wrong for this model; read the item number from the radio's set-mode menu and report it.
- [ ] **RIT, split, PTT, CW-by-CAT** each once; note the firmware version shown by the radio (RIT remote control arrived with firmware 2.x).

## Added 2026-11-15 -- THE PREFILL FOLLOWS AN EDITED OR IMPORTED QSO (issue 267 item 3)

D7's `IntitialExLoaded` latch is deleted: every log reload (`RescoreLog`, Alt-Y, Clear Mult Sheet) now feeds the initial-exchange history, so a call's prefill is its latest logged QSO's text. Nothing headless drives `LoadinLog`; the unit tests pin only the store's overwrite and the latch's absence.

- [ ] **Edit QSO.** In a contest that prefills (NAQP, ARRL SS, CQ WW), log a call with one exchange, open Edit QSO and change the exchange, save. Type the call again: the exchange window offers the EDITED text, not the original, without a restart.
- [ ] **ADIF import.** Import an ADIF holding a call not yet logged. Type that call: the prefill shows the imported QSO's exchange.
- [ ] **INITIAL.EX / call history file still win where the log has nothing.** With an INITIAL.EX entry for a call never logged, edit some other QSO (forcing a reload) and type that call: the INITIAL.EX text is still offered.
- [ ] **Known residual, note only:** delete (Alt-Y) the only QSO with a call and retype it -- the deleted QSO's text is still offered until restart.

## Added 2026-11-16 -- THE SERVER LOG CANNOT BE WRITTEN, AND A TORN LOG IS OFFERED A REPAIR (issues 314, 312; review H9)

`tr4wserver` now counts a failed store or edit, shows it (red line in the window, `LOG NOT SAVING` in the title), tells every station ONCE by an intercom line from sender `#`, and says again once when a write succeeds. A QSO the log could not store is STILL RELAYED (no ack exists on the wire, so the sender would never resend it; the next station to link pushes what the server lacks). The 30-slot memory buffer is gone. A log ending in part of a record with the CURRENT header is offered a backup-then-trim at start; any other wrong-size log is still refused. Unit tests pin the decision, the backup-before-trim and the texts; the live server and two stations are not driven.

- [ ] **Full disk (the issue 311 small-VHD plan).** Put `SERVERLOG.TRW` and `tr4wserver.log` on a nearly full volume, start `tr4wserver`, link two stations, log QSOs until the volume fills. Expect: the server window shows the red line and the title suffix; BOTH stations get ONE intercom line `SERVER LOG NOT SAVING (...): QSOs relayed, NOT stored` (the intercom window opens); the QSOs still appear on the other station; the file size stays a multiple of 376. No "Disk Full / risk data corruption" dialog on the server.
- [ ] **Space freed.** Free space, log one more QSO: the red line clears and each station gets ONE `Server log saving again...` line. Then Net > Reconnect on one station: it pushes the QSOs the server lacks (the restock) and the server's QSOs-in-log count rises by the number missed.
- [ ] **tr4wserver.log itself unwritable** (fill only the volume holding the log): the red line names `tr4wserver.log not writable (N lost)`.
- [ ] **Torn tail.** Append 100 junk bytes to a copy of `SERVERLOG.TRW`, start the server: the Yes/No box names the byte count; Yes leaves `SERVERLOG.TRW.torn-<stamp>.bak` beside it (the whole original) and the server starts with the same QSO count; No leaves the file alone and the server refuses as before. A log with a different header and a wrong size must still be refused, untouched.
- [ ] **TR4WServerPy parity** (other repository): it still relays and logs as before; it has no equivalent notice yet.

## Added 2026-11-16 -- A WINKEYER THAT DOES NOT OPEN IS REPORTED; A RENAME DOES NOT RESTART THE RADIOS; PHONE ENTER WITH THE DVK OFF (review H5, H6, M10, M12; cw-keying)

A failed WinKeyer open used to be silent and CW fell through to the next keyer (DTR/RTS). Every failure now logs one Error with the reason and the keyer CW goes to (`[WinKey] the WinKeyer on <port> did not open: <reason>. CW now goes to the <keyer>`) and shows one notice, `WinKeyer on <port> did not open (see tr4w.log)`; the modal for a port that will not open is gone (one report, not two). The keyer precedence is NOT changed. Writes from any other thread are refused while the keyer is being opened (they could break the echo test); a port a timed-out stop left behind is freed before the next open. The CW output is compared by keyer Id, so renaming a keyer no longer re-applies the profile. Enter on phone S&P with the DVK off sends nothing again, as in D7. Unit-tested where it can be (`Test_ActiveSettingsChangedIgnoresAKeyerRename`, `Test_PhoneEnterWithTheDVKOffSendsNothing`); the open itself needs the keyer.

- [ ] **Keyer powered off (or unplugged from its adapter), TR4W started.** EXPECT: within about a second, the notice `WinKeyer on COM3 did not open (see tr4w.log)`; the log line names `no reply to the echo test` and the keyer CW now goes to. No modal. NOTE: a notice is latest-wins with a 30 s wipe, so a radio-link notice at the same moment can overwrite it -- the greyed WK panel is the only lasting sign; report whether the notice was actually seen.
- [ ] **Change band or mode on the radio while the WinKeyer is opening** (start TR4W with the radio connected and turn the band). EXPECT: afterwards the keyer keys the RIGHT output with the right sidetone -- a pin configuration refused during the open is no longer cached as sent.
- [ ] **Keyer profile pointing at a port with no WinKeyer** (a radio's CAT port is fine, or a free USB serial adapter). EXPECT: the same notice; the log reason is either no reply or `the echo test returned $xx`.
- [ ] **Keyer on a port that does not exist** (COM99). EXPECT: the notice, and the log reason `the port COM99 could not be opened: ...`; no modal dialog.
- [ ] **Good keyer, open normally.** EXPECT: no notice, no `[WinKey] ... not sent: the keyer is being opened` warning in an idle start; F1 keys, the speed pot works.
- [ ] **Turn the speed knob / change band-mode during the open** (start TR4W and immediately press PgUp/PgDn a few times). EXPECT: the open still succeeds; the log may show `[WinKey] N byte(s) from another thread not sent: the keyer is being opened`, never a failed open.
- [ ] **Rename the keyer in Preferences (no other change), Save, mid-session.** EXPECT: no `[ApplyProfile]` lines, the radios do not reconnect, the WK panel does not grey, CW keeps working.
- [ ] **Phone, S&P, DVK ENABLE off, SO2R with a pending switch: type a call, Enter.** EXPECT: nothing is transmitted and the pending switch still happens as before Enter. With DVK ENABLE on, MYCALL.WAV plays as before.
- [x] **Linux, a WinKeyer on /dev/ttyUSB0** (macOS: done, 2026-12-25). Done 2026-12-30 on Debian 13: a WinKeyer 3 opens as WK3 v31.

## Added 2026-11-16 -- FUNCTION-KEY BANK AFTER A SWITCH AWAY; COPY SPOT ON A MARKER; WIZARD CALLBOOK; NET CONNECT NOTICE; SEND SPOT COMMENT (review M9, M11, M15, issues 3, 183, 316, 175; lcl-ui)

Losing the application now marks held modifiers STALE (`uFunctionKeys.NoteFunctionKeyModifiersStale`): every send (a key, a click on a panel, a keypad memory) and the editor row use the plain bank the labels already show, until this program sees Ctrl or Alt pressed again or the keyboard reports none held. Copy Spot and the band-map country panel no longer look a CQ/NEW marker row up as a callsign. A callbook reply that arrives after the wizard's Station page was left fills nothing. A failed Net > Connect (or Reconnect) shows the short `Connection to the TR4WServer is not available` notice again, and it now covers a plain server address as well as Tailcat. A typed Send Spot comment is never overwritten. Unit-tested where it can be; these need the running program.

- [ ] **Windows, Alt-Tab back.** Hold Alt, Tab to another program, release Alt there, Alt-Tab back (or click TR4W's title bar). The function-key window shows F1..F12. Press F1, then click the F2 panel. EXPECT: plain F1 and plain F2 are sent (not AltF1/AltF2). Then hold Alt and press F1: AltF1 is sent and the labels show the Alt bank.
- [ ] **Windows, a modifier held THROUGH the switch back** (hold Ctrl while clicking TR4W's taskbar button, keep holding). EXPECT: plain labels and a plain send (click the F1 panel at once: plain F1) until the held key auto-repeats (about half a second); from then the Ctrl bank in BOTH the labels and the send. Releasing and pressing Ctrl again does the same at once.
- [ ] **gtk2 (Linux Mint).** Hold Ctrl: the labels switch to the Ctrl bank and STAY while Ctrl is held (read from code: the LCL's app-wide key snooper adds the pressed key itself, so the 75 ms timer sees it held); release: back to plain within a blink. Ctrl-click a panel in the function-key window: CtrlFn is sent (moving focus between TR4W's own windows must not count as losing the application -- gtk2 deactivates only after 50 ms with no TR4W window focused).
- [ ] **macOS (Cocoa).** Alt is Option. Hold Option: the Alt bank shows and returns to plain on release (read from code: `GetKeyState` there is `NSApp.currentEvent.modifierFlags`, and a release is a `flagsChanged` event). Note Ctrl-F1..F8 and some Option-F keys can be taken by System Settings > Keyboard shortcuts; if a key does nothing, check there first.
- [ ] **Copy Spot on a CQ marker.** Log a QSO in CQ mode so a `CQ/ <n>` row appears in the band map; right-click it > Copy spot; paste. EXPECT: `CQ/ <n> <freq> ...` with NO `[country]`; the status bar's country panel is empty for that row. A real spot still copies with its `[country]`.
- [ ] **Setup wizard, late callbook reply.** Type a callsign on the Station page and press Next immediately (before the name fills). EXPECT: the boxes on the Station page are still empty when you go Back, and Create does not save a name or grid you never saw. Typing on the Station page and waiting still fills empty boxes, as before.
- [ ] **Exit while a callbook lookup or a version check is in flight** (Help > Check for updates, then exit at once). EXPECT: no "you are using the latest version" box or download question over the closing program; a clean exit.
- [ ] **Net > Connect to a server that is down, plain address (no Tailcat).** EXPECT: one short notice on the main window, no modal. Connect again: the notice again. The retry timer's later attempts show nothing. With NETWORK AUTO CONNECT on and the server down, ONE notice at startup (new for a plain address).
- [ ] **Send Spot.** Open it, type `UP 2` in the comment, tick and untick both boxes, edit the callsign. EXPECT: `UP 2` stays. Reopen (fresh comment) in Sweepstakes with Exchange ticked, then change the callsign to another logged station: the section in the comment follows the new call.
- [ ] **Hosted editors still centred** (shared `HostPanelIn`): the wizard's Radio and WinKeyer pages show the editor at the top, centred, as before.
- [ ] **Default names in another language** (Preferences > Language, e.g. German): a new radio, keyer or cluster from Preferences' New button and from the wizard starts with the same translated name once a translation exists (until then, English in both).

## Added 2026-11-17 -- THE HAWAII QSO PARTY (issue 118)

A new by-id contest (`HI-QSO-PARTY`), built from the sponsor's rules NY4I
saved in `docs/ContestRules/QSOParties/Hawaii/`. Unit-tested
(`uTestContestHawaiiQP`, including a real-engine run for an out-of-state and
an in-state entrant, each with its own MultByBand); nothing sees the screen,
the multiplier windows or a written file.

- [ ] **Outside Hawaii** (New Contest, MY STATE `CA`). Type `599 HON` on 20 m
  CW, then on 40 m CW, then `59 HON` on 20 m SSB: EXPECT Honolulu is a new
  multiplier on 20 and on 40 m (per band), the SSB QSO is no dupe and no new
  multiplier. `599 CT` from W1AW is refused ("work HI stations only").
- [ ] **In Hawaii** (New Contest, tick "I am in HI", district `KON`). Work
  W1AW `599 CT` on 20 and 40 m, KH6AA `599 HON`, DL1AAA `599 DX`, VO1AA
  `599 NF`: EXPECT CT, HON, DL (DXCC) and NL each count ONCE, on any band;
  `599 HI` is refused. The New Contest box reads MY DISTRICT and "choose your
  district from the list".
- [ ] **An FT8 QSO from WSJT-X** (both entrants). EXPECT the received grid
  (or a typed `ZZ00`) is logged as the QTH, scores 3 points, earns no
  multiplier and is no X-QSO; outside Hawaii only with a KH6 station. A
  QSO logged with a blank QTH scores 0.
- [ ] **FM.** A 10 m FM QSO is an X-QSO (0 points); SSB is the only phone.
- [ ] **The Cabrillo file.** `CONTEST: HI-QSO-PARTY` (DXLog's name), digital
  QSOs written `DG`, a grid QSO's grid in the received QTH column, NF/LB as
  NL. The report columns are numeric (an FT8 SNR converted to an RST, not
  the sponsor example's raw -04) -- check hqp.contesting.com accepts that.
- [ ] **The ADIF file.** A district QSO writes `STATE:HI` and `CNTY` with its
  county (`HI,Honolulu` for HON/LHN/PRL/WHN, `HI,Hawaii` for HIL ...).
- [ ] **WA7BNM and 3830.** The class states WA7BNM 0. Look the contest up on
  the calendar and on 3830scores.com; if 3830's form breaks the multipliers
  out, the class needs a `Get3830Summary`.

## Added 2026-11-18 -- THE SOUTH DAKOTA QSO PARTY (issue 129)

A new by-id contest (`SD-QSO-PARTY`) from the sponsor's page saved in
`docs/ContestRules/QSOParties/SouthDakota/`, with NY4I's split score:
(CW/phone points x counties, states, provinces, DXCC) + (digital points x
four-character grids worked digitally) + W0OJY's 100. Unit-tested
(`uTestContestSouthDakotaQP`, real-engine runs for an out-of-state and an
in-state entrant; the engine seam, `TScoreTotals.DigitalQSOPoints`, in
`uTestDigitalQSOPoints`); nothing sees the screen, the totals window or a
written file, and no matrix record or corpus log covers it yet.

- [ ] **Outside South Dakota** (New Contest, MY STATE `PA`). Type `599 MINN` on
  20 m CW, then `59 MINN` on 40 m SSB: EXPECT Minnehaha is a new multiplier
  once (not per band or mode), CW 2 points, phone 1. `599 CT` from W1AW is
  refused ("work SD stations only").
- [ ] **FT8 from WSJT-X** (both entrants). EXPECT the received grid is logged
  as the QTH (four characters), scores 1 point, counts on the totals window's
  `Grids` row (once overall), earns no county, state or DXCC, and is no
  X-QSO -- also with a station outside South Dakota (NY4I: no host-area test
  for digital).
- [ ] **The score** (Ctrl-? / the status line). With some CW/phone and some
  FT8 QSOs, EXPECT (CW/phone points x (counties+states+DXCC)) + (digital
  points x grids) (+100 after W0OJY) -- check against a hand count. Then
  Rescore (it must not change) and reopen the log (it must not change).
- [ ] **In South Dakota** (tick "I am in SD", county `MINN`). Work W1AW
  `599 CT`, DL1AAA `599 DL`, W3AA `599 DC`, VE4AA `599 MB`: EXPECT CT, DL
  (DXCC), MD (DC is counted as Maryland -- a decision awaiting NY4I) and MB
  each count once.
- [ ] **The Cabrillo file.** `CONTEST: SD-QSO-PARTY`, digital QSOs written
  `DG`, a grid QSO's grid in the received QTH column, the sent column your
  county/state. The report columns are numeric (an FT8 SNR converted to an
  RST) -- check the sponsor's checker (w0ej@arrl.net) accepts that.
- [ ] **The ADIF file.** A county QSO writes `STATE:SD` and `CNTY:SD,<county>`
  (`SD,Oglala Lakota`, `SD,Bon Homme` ...); a grid QSO writes no STATE.
- [ ] **WA7BNM and 3830.** The class states WA7BNM 0. Look the contest up on
  the calendar and on 3830scores.com; the 3830 report's one `Mults` column
  adds the grids to the geographic multipliers -- if the form breaks them
  out, the class needs a `Get3830Summary`.

## Added 2026-11-18 -- THE ILLINOIS QSO PARTY (issue 119)

A new by-id contest (`IL-QSO-PARTY`) from the sponsor's 2026 announcement
saved in `docs/ContestRules/QSOParties/Illinois/`, with NY4I's rulings (an
Illinois entrant's county QSO earns the county only -- NOT IL, 2026-11-19,
reversing 2026-11-18 -- and a station sending IL is IL;
DC is Maryland; third full weekend of October; FM is phone). Unit-tested
(`uTestContestIllinoisQP`, real-engine runs for an out-of-state and an
in-state entrant); nothing sees the screen or a written file, and no matrix
record or corpus log covers it yet.

- [ ] **Outside Illinois** (New Contest, MY STATE `PA`). Type `599 COOK` on
  20 m CW, then `599 COOK` on 20 m RTTY: EXPECT the RTTY QSO is a dupe
  ("phone and CW/digital"), `59 COOK` on 20 m SSB is not; Cook is a new
  multiplier once. `599 CT` from W1AW is refused ("work IL stations only").
- [ ] **FT8 from WSJT-X.** EXPECT the QSO is logged as an X-QSO (0 points,
  no multiplier, `X-QSO:` in the Cabrillo): "FT4 and FT8 contacts will
  receive no contact credit".
- [ ] **In Illinois** (tick "I am in IL", county `COOK`). Work W9AAA
  `599 PEOR`, then W9IL `599 IL`, W3AA `599 DC`, W3AB `599 MD`, and six DX
  entities: EXPECT Peoria earns the county only (NY4I, 2026-11-19: not IL),
  so W9IL's IL IS a new multiplier; DC counts as Maryland so MD is not new;
  the score counts at most 5 DXCC while the multiplier window may show all
  six. In a fresh log, `599 IL` FIRST is the IL multiplier and a county
  after it earns only the county.
- [ ] **The schedule.** New Contest's "Upcoming contests first": EXPECT the
  Illinois QSO Party dated Sunday October 17, 2027, 1700 UTC (the third full
  weekend of October).
- [ ] **The bonus.** Work W9AWE and W9OAB, each twice: EXPECT +200 once.
- [ ] **The Cabrillo and ADIF files.** `CONTEST: IL-QSO-PARTY`; ADIF
  `CONTEST_ID:12>IL QSO PARTY` (the enumeration's spelling); a county QSO
  writes `STATE:IL` and `CNTY:IL,<county>` (`IL,Rock Island`,
  `IL,St. Clair`) -- check the ADIF validator accepts them.
- [ ] **WA7BNM and 3830.** The class states WA7BNM 0. Look the contest up on
  the calendar and on 3830scores.com; if 3830's form breaks the multipliers
  out, the class needs a `Get3830Summary`.

## Added 2026-11-18 -- THE LOUISIANA QSO PARTY (issue 122)

A new by-id contest (`LA-QSO-PARTY`) from the sponsor's rules page saved in
`docs/ContestRules/QSOParties/Louisiana/`, and a new engine seam for rule 9.1
("CW/Digital and Phone contacts count as separate multipliers"):
`TContestBase.MultiplierModeOf`, applied to every write to and read of the
multiplier sheet through `LOGDUPE.MultiplierSlotMode`. Unit-tested
(`uTestContestLouisianaQP`, real-engine runs for both entrants and a
rescore-style replay; the seam for every contest in `uTestMultiplierMode`);
nothing sees the screen or a written file, and no matrix record or corpus log
covers it yet.

- [ ] **Outside Louisiana** (New Contest, MY STATE `PA`). Type `599 ACAD` on
  20 m CW, then `599 ACAD` from another call on 20 m RTTY: EXPECT the RTTY QSO
  scores 4 but Acadia is NOT a new multiplier; `59 ACAD` on 20 m SSB IS new,
  and so is `599 ACAD` on 40 m RTTY. The same call on 20 m RTTY after CW is a
  dupe. `599 CT` from W1AW is refused ("work LA stations only").
- [ ] **The remaining-multipliers window and the band map's M** in RTTY:
  EXPECT a parish worked on 20 m CW shows as worked while the radio is in RTTY
  on 20 m (the display reads the same slot; `LOGWIND`'s `MultMode`). The
  totals window's per-mode multiplier rows show digital multipliers under
  CW -- check that reads sensibly.
- [ ] **Rescore and reopen** a log with CW, RTTY and phone QSOs: the score and
  the multiplier count must not change.
- [ ] **In Louisiana** (tick "I am in LA", parish `ORLE`). Work W5LA `599 LA`
  (no multiplier, 4 points), W3AA `599 DC` then W3AB `599 MD` (MD not new),
  VO1AA `599 NF` (NL), DL1AAA `599 DL` on CW and DL2BBB `599 DL` on RTTY on one
  band (one DXCC multiplier).
- [ ] **FT8 from WSJT-X.** EXPECT an X-QSO (0 points, no multiplier): FT8
  cannot send the exchange (rule 3.3).
- [ ] **The bonus.** Work N5LCC twice: EXPECT +100 once.
- [ ] **The Cabrillo and ADIF files.** `CONTEST: LA-QSO-PARTY`; ADIF
  `CONTEST_ID:12>LA-QSO-PARTY`; a parish QSO writes `STATE:LA` and
  `CNTY:LA,<parish>` -- `LA,St John the Baptist` for SJB; check the ADIF
  validator accepts them. The summary's CATEGORY-OVERLAY list lacks WIRES and
  POTA (rule 5.4) -- a question on issue 122.
- [ ] **3830.** Look the contest up on 3830scores.com; if its form breaks the
  multipliers out, the class needs a `Get3830Summary`.

## Added 2026-11-18 -- THE MISSISSIPPI QSO PARTY (issue 123)

A new by-id contest (`MS-QSO-PARTY`) from the sponsor's 2026 rules PDF saved in
`docs/ContestRules/QSOParties/Mississippi/`, with NY4I's rulings on the issue.
Unit-tested (`uTestContestMississippiQP`, real-engine runs for an out-of-state
and an in-state entrant, and the four dupe modes); nothing sees the screen, the
totals window or a written file, and no matrix record or corpus log covers it.

- [ ] **Outside Mississippi** (New Contest, MY STATE `PA`). On 20 m work W5XX
  `599 HIN` on CW, `59 HIN` on SSB, `599 HIN` on RTTY, then FT8 from WSJT-X
  with grid EM42: EXPECT four QSOs, none a dupe (the call window may say DUPE
  before the RTTY and FT8 exchanges -- information only), Hinds a multiplier
  once, EM42 a multiplier once on the `Grids` row; SSB 1 point, the others 2.
  An FT8 QSO with a grid outside EM41-44/EM50-54 is refused when typed and an
  X-QSO from WSJT-X. An FT8 QSO logged with `HIN` and no grid scores 0 points
  (NY4I: "NO grid is a zero point qso").
- [ ] **In Mississippi** (tick "I am in MS", county `HIN`, MY GRID set). Work
  W1AW `599 CT`, DL1AAA `599 DL`, W3AA `599 DC`, a station sending `MS`, and
  five FT8 grids: EXPECT CT, DL (DXCC), MD (DC as Maryland) count, MS does
  not, and the score is points x (counties + states + provinces + DXCC +
  ceil(5/4) = 2). Rescore and reopen: unchanged.
- [ ] **No FM, no AM.** An FM or AM QSO is logged as an X-QSO.
- [ ] **The Cabrillo file.** `CONTEST: MS-QSO-PARTY`; RTTY `RY`, FT8 `DG`; an
  FT QSO sends your four-character grid and shows the received grid in the QTH
  column; the report columns are numeric.
- [ ] **The ADIF file.** A county QSO writes `STATE:MS` and `CNTY:MS,<county>`
  (`MS,DeSoto`, `MS,Jefferson Davis`, `MS,Pearl River`); an FT QSO writes no
  STATE.
- [ ] **3830.** Look the contest up on 3830scores.com; if its form breaks the
  counties and grids out, the class needs a `Get3830Summary`.

## Added 2026-11-18 -- THE CANADIAN PRAIRIES QSO PARTY (issue 117)

A new by-id contest (`CP-QSO-PARTY`) from the sponsor's rules and district
table saved in `docs/ContestRules/QSOParties/CanadianPrairies/`, and the first
party whose host is several provinces (`HostState` `AB SK MB`; ADIF STATE per
district from `cpqp_cty.dom`). Unit-tested (`uTestContestCanadianPrairiesQP`,
real-engine runs for an outside and a prairie entrant); nothing sees the
screen or a written file, and no matrix record or corpus log covers it yet.

- [ ] **New Contest, outside** (MY STATE `PA`). EXPECT the prompt names a
  federal electoral district; typing `AB` with the box unticked is refused.
  Work VE6AAA `599 AIR` on 20 m CW, then `59 AIR` on 20 m SSB: EXPECT one
  multiplier (per band, not per mode), 1 point each. W1AW `599 CT` refused.
- [ ] **New Contest, inside** (tick "I am in AB/SK/MB", district `RGQ`).
  EXPECT the drop-down lists the 65 districts. Work VE6AAA `599 AIR` then
  VE6BBB `599 BOW` on 20 m: EXPECT the Alberta multiplier once; VE5 `599 RGW`
  (own province) counts; W3AA `599 DC` counts as MD; DL1AAA `599 DX` scores 1
  and no multiplier.
- [ ] **The ADIF file.** EXPECT `<CONTEST_ID:12>CP-QSO-PARTY`, a district's
  STATE its province (AIR AB, RGW SK, WPC MB), no CNTY. adifmt warns on the
  CONTEST_ID (not in ADIF's enumeration) -- expected.
- [ ] **The Cabrillo file.** `CONTEST: CP-QSO-PARTY`, modes CW/PH (an FM QSO
  PH), sent RST + district/state/DX, received RST + district/state/province/DX.
- [ ] **Freeze its matrix record** (`freeze-contest-matrix.sh --reason "new
  contest CP-QSO-PARTY" CP-QSO-PARTY`) and read the us-host variant's lines.

## Added 2026-11-18 -- ARRL SWEEPSTAKES STATES ITS MODES (off-mode is an automatic X-QSO)

NY4I saw CW QSOs (`160CW`, `40CW`) score 2 points in an ARRL-SS-SSB log on a
Mac. Each running now states its mode (`UsesMode`): SS CW credits CW only, SS
Phone credits Phone only (SSB/USB/LSB/AM; FM NOT credited -- the sponsor's
rules do not define Phone, NY4I to rule). Sponsor rule 2.4, saved in
`docs/ContestRules/ARRL/ARRL-SS-Rules.txt`. Unit-tested
(`uTestAutomaticXQSO.Test_SweepstakesCreditsOnlyItsOwnMode`); nothing sees the
screen.

- [ ] **CW in SS Phone.** In an ARRL-SS-SSB log, log a QSO on 40 m CW.
  EXPECT it logged and greyed as an X-QSO, 0 points, no section multiplier,
  not a dupe for a later phone QSO with the same station; Cabrillo `X-QSO:`,
  ADIF `APP_TR4W_CLAIMEDQSO` 0. Reopen an existing SS-SSB log holding CW
  QSOs: EXPECT those become X-QSOs at load with the score dropping.
- [ ] **Phone in SS CW.** The reverse in an ARRL-SS-CW log (20 m USB): the
  same X-QSO, 0 points, no multiplier.
- [ ] **FM and digital.** An FM or RTTY QSO in SS Phone is an X-QSO. If NY4I
  rules FM is Phone, `TContestARRLSSSSB.UsesMode` changes.
- [ ] **Open follow-up, bands NOT in this change.** Rule 2.3 allows only
  160/80/40/20/15/10 m; both SS ids are still in `BANDS_NOT_YET_STATED`, so
  a 30 m, 6 m or 2 m QSO still scores today.

## Added 2026-11-19 -- A ROVER'S CABRILLO, ONE FILE PER ACTIVATION (issues 133, 87; rover step F)

The Hawaii QSO Party's rules ask a mobile for "a separate log for each
activation". One TR4W log covers the event; the Cabrillo export splits it by
the place each QSO was sent from (its ROVER place, else the MY STATE it sent).
Unit-tested (`uTestCabrilloActivation`, the real export over a small Hawaii
log); nothing sees the preview window or the message.

- [ ] **Hawaii, a rover.** MY STATE `HIL`, log a QSO; ROVER `KOH`, log two;
  ROVER `KOH KON` on a boundary, log one (two rows); ROVER `KON`, log one.
  File > Cabrillo. EXPECT three files beside the log, `<log>-hil.log`,
  `<log>-koh.log`, `<log>-kon.log`, and NO `<log>.log` (an older one is NOT
  deleted -- do not submit it); a message names the three; the preview
  shows the first. EXPECT `CALLSIGN: AH7RF` (HIL, before roving),
  `AH7RF/KOH`, `AH7RF/KON`; every QSO line in a file signs that call; the
  boundary QSO is one line in KOH and one in KON at the same time, sent KOH
  and KON; every file's `CLAIMED-SCORE` is the whole log's (the score
  window's). No SuperCheckPartial upload is offered for a split log.
- [ ] **Hawaii, a rover in one place only** (ROVER `KOH` the whole time):
  ONE file, `<log>.log`, its `CALLSIGN: AH7RF` (the base call, never a
  roving call) while its QSO lines sign `AH7RF/KOH`.
- [ ] **Submit** the split files to hqp.contesting.com: EXPECT each accepted
  as its own entry. NOT RULED by the sponsor: the CALLSIGN of a file for a
  place logged before roving (plain AH7RF here), and whether a log that
  roved should also give its home QSOs a `/HIL` -- ask the sponsor. ALSO
  UNRULED: when the home district is the first rover place (MY STATE `KOH`,
  then ROVER `KOH`) the QSOs logged before roving share the KOH file and are
  written `AH7RF/KOH`, though they went out as plain `AH7RF` -- a log
  checker may call those busted.
- [ ] **A failed file** in a split set leaves the earlier ones on disk and
  shows no listing message: check the warning names the file.
- [ ] **Any other QSO party with a rover** (Georgia, ROVER `APPL`, then
  `BACO`): ONE file as before, `CALLSIGN` MY CALL (the lines carry two
  calls); with only `APPL`, `CALLSIGN: NY4I/APPL`.
- [ ] **The ADIF** stays one file with every row.

## Added 2026-11-20 -- found on the Program Files install (60e2cb8a)

- [ ] **TRMASTER.DTA download from an install under `C:\Program Files`.** Help > Download TRMASTER.DTA used
  to fail with `Unable to create file ...\TRMASTER.DTA.tmp: Access is denied` because the shipped copy was
  updated in place. It now saves to `%APPDATA%\TR4W\settings\TRMASTER.DTA`: the message line should say it
  was downloaded and is in use now (no restart since 2026-11-20), and after a restart the log still says `Call history file: ...\settings\TRMASTER.DTA
  (downloaded)`. An install in a writable folder still updates the file beside the contest in place.
- [ ] **Cabrillo window with a required LOCATION empty** (ARRL 10, Winter Field Day). OK shows "LOCATION field is
  empty." and the Cabrillo window STAYS OPEN with the fields as typed, so LOCATION can be filled in; OK again
  writes the file. (The cursor is not moved to the LOCATION field yet.) Cancel still saves and closes.
- [ ] **Continent List report.** Columns are only the contest's own bands (ARRL 10: just 10), the header and every
  row line up, and the Total row ends in the ALL total. A QSO logged on a band the contest does not use is not
  in this report. Try a multi-band contest and check 160 to 10 plus the WARC bands it allows.

## Added 2026-11-21 -- external logger Resend QSOs and Open web site (issue 356; NOT BUILT when written)

- [ ] **Resend QSOs... against a real Club Log, WRL and QRZ test account.** Log two QSOs with Send new QSOs OFF, switch it on,
  Save, restart. Right-click the logger > Resend QSOs... > Not yet delivered: the box says 2 queued (2 new), the two
  contacts arrive once, and the same action again says 0 queued (2 delivered). Then Resend all: Club Log and QRZ replace
  (no second copy at the site), WRL reports nothing changed. A contact whose create was refused queues again.
- [ ] **Resend on Cloudlog / Wavelog and AC Log.** Resend all must NOT create a delivered contact a second time (it says
  delivered, 0 sent again). A contact logged while off IS created.
- [ ] **Refusals read right.** On a logger that is switched off, one added since start, DXKeeper, and with no contest
  log open, the box names the reason (not a code) and nothing is queued.
- [ ] **Open web site.** The popup item opens WRL and Club Log in the default browser (placeholder addresses until the
  owner supplies the real ones); DXKeeper and ACLog grey it. A `siteUrl` of `file:///...` in the settings file is refused
  with the address shown. The QuestionDlg buttons and Resend all's second question look right on Windows and GTK.
- [ ] **WRL Create logbook** is not built (issue 358): needs the owner to confirm `POST /logbooks`.

## Added 2026-11-21 -- log durability readiness (issue 351; NOT BUILT when written)

- [ ] **The SQLite line at startup, on all three platforms.** tr4w.log shows `[LogStore] SQLite <version>; journal_mode
  wal; synchronous 2` right after `log database:`, and no `[LogStore]` Warn line after it. Record the version each
  platform loads: Windows the shipped `sqlite3.dll`, the AppImage its bundled `libsqlite3.so.0`, the Linux tarball and
  macOS the system library. A log on a network share should say `journal_mode delete` and one Warn line saying so.
- [ ] **Periodic backup by age.** BACKUP LOG FREQUENCY 50, a log whose `<log> periodic.db` in the backup folder is over
  30 minutes old (or absent): the FIRST QSO of the session backs up. Then make the backup fail (a file named `backup`
  in the settings folder's place, or a full D:): the failure line and beep come once, every later QSO's status line
  says "Last log backup FAILED: retried every 5 min", the next try is 5 minutes later (not every QSO), and the line
  stops after a backup succeeds.
- [ ] **A full volume at STARTUP.** Fill D: so the log on it cannot take the startup write check, then start TR4W on
  it. Expected: the "not being saved (disk full)" dialog once, the log loads and can be viewed and edited-for-viewing,
  Enter on a QSO is refused with the read-only status line. Free the space, press Enter again: the QSO is logged with no
  restart and "The log is writable again." shows. Watch whether a read-only connection to the WAL log can open at all on
  the full volume (it may need to create `-shm`); if not, the store stands down as before -- record which. Also watch
  for the integrity check's checkpoint failing on the full disk and being reported as damage.

## Added 2026-11-22 -- THE ENTRY AREA'S LOG STATUS PANEL (UI refresh proposal, first pass; lcl-ui; NOT BUILT when written)

`pnlEntryStatus` (uEntryStatus) sits in bottom-band rows 3-4, columns 4..11 -- below the second radio's name, left of
MASTER and MULT. It shows "QSO not saved" plus the store's reason after a refused Enter, and "Log read-only" plus the
reason while the log is read-only. Fill: ALERT COLOR, black or white text.

- [ ] **A refused save, then background noise.** Fill D: (as above) and press Enter on a QSO. The panel shows
  "QSO not saved" and the reason, and the call and exchange stay typed. Let a cluster disconnect or a backup message
  reach the quick-command line: the panel must NOT go. Free the space and press Enter: the QSO is logged and the
  panel goes. Repeat the refusal, then press Escape until both fields are empty: the panel goes (read-only remains if
  the log still is).
- [ ] **A log opened read-only** (answer "Open read-only" to a locked log): "Log read-only" shows from the first moment
  and stays between entries.
- [ ] **100% and 150% Windows scaling**, and the **smallest window** (ws 13, 91 x 26 px): the headline must be readable
  in full; the reason wraps or clips (the Hint carries all of it). Record whether two lines fit at ws 13.
- [ ] **A longer translation** of `SEntryStatusQsoNotSaved` (German, Polish): does the headline wrap onto the
  reason's line, and is it still read at a glance?
- [ ] **Custom colours**: set ALERT COLOR to a light colour (YELLOW, WHITE) and a dark one: the text flips between
  black and white and stays readable; set a monochrome-ish scheme and confirm the WORDS carry the state.
- [ ] **Not built in this pass, for NY4I's judgement on screen**: the "Call" / "Exchange" captions, the shared
  background and the focus outline. No cell beside the fields is free (see uMainLayout.EntryStatusRect), and an
  outline inside a field takes text height (18 px field, 16 px font at ws 13).

## Added 2026-11-22 -- THE EUHFC / KVP YEAR MULTIPLIER IS COUNTED FROM THE YEAR FIELD (issue 298 stage 4)

The received licence year is no longer copied into the zone slot; the multiplier sheet keys on rcvd_year. The corpus
has no EUHFC or KVP log, so only a real log can show the scoring did not move.

- [ ] **An existing EUHFC log, rescored.** Open a European HF Championship log made before this build, note the
  totals (QSOs, Years, score), run /RESCORE (or Edit QSO and save one row). EXPECT the same Years count and score.
- [ ] **New QSOs count their year.** In that log (or a new one) log 599 85 on 20 m CW, 59 85 on 20 m SSB, 599 85 on
  40 m CW, 599 00 on 20 m CW. EXPECT Years goes up by 3 (85 and 00 on 20 m, 85 on 40 m; the 20 m SSB 85 is not new),
  the remaining-years window drops 85 and 00 on 20 m, and the new rows' rcvd_zone is NULL in the .db (rcvd_year holds
  the year).
- [ ] **KVP counts per mode.** In a KVP log on 80 m: 599 85 CW, then 59 85 SSB. EXPECT both are new multipliers (the
  totals rows show CW Years / Ph Years, one each).
- [ ] **Mixed network (if a pre-2026-11-22 station is on the net).** A QSO logged here reaches the older station with
  no zone; EXPECT that station NOT to count the year (known; the older build keys its sheet on the zone slot).

## Issue 355: the exchange about to be sent, above the call field

- [ ] **Sweepstakes.** Open ARRL SS CW with MY PREC U, MY CHECK 99, MY SECTION CT. EXPECT `#1 U <call> 99 CT` above the call field (columns 17..23 of the entry row), and `#2 ...` after the first QSO is logged.
- [ ] **CQ WW.** EXPECT `599 <zone>` on CW and `59 <zone>` after switching to SSB.
- [ ] **A state QSO party.** EXPECT RST and the state or county the contest exports as STX_STRING; a party whose export has no layout shows nothing (the box is hidden).
- [ ] **Narrow window (ws 13).** EXPECT the font to shrink to fit; the hint shows the whole line if it still clips.
- [ ] **Auto-send arrow.** CW, run mode, AUTO-SEND CHARACTER COUNT 4 or more: the arrow travels over this box; EXPECT the arrow drawn ON TOP (the box is sent to the back).
- [ ] **Long translation / long call.** A long call (VE3ABCD/VE9) in Sweepstakes: judge whether six columns is enough, or whether NY4I wants the box moved.
- [ ] **Station facts.** Change MY PREC in Preferences; EXPECT the box to show it at the next QSO number or band/mode change (not at the save itself -- not wired yet).

## Added 2026-11-22 -- WRL "Create logbook..." (issue 358; integrations)

Built edit-only: the body, the envelope decode and the error words are unit-tested; the request has NEVER been sent to the real service, and the popup, the dialogs and the thread hand-off are not covered.

- [ ] **Create a real logbook on the WRL test account.** Preferences > External logger, a WRL row with a key: right-click shows "Create logbook..." (not on a Club Log or DXKeeper row; greyed with no key). The name box is pre-filled `YYYY <ADIF contest id> <MODE>` for the open contest. OK: the window does not freeze, then a message names the logbook and its id; the new logbook is on the WRL site, with the station call as its default call sign. Save Preferences, restart, and confirm the row delivers to it (edit the row: the Logbook box shows the new name).
- [ ] **A duplicate name.** Create the same name twice. Say what WRL answers (the code and message) and whether a second logbook appears: the code maps `CONFLICT` and `LOGBOOK_NOT_EMPTY` to "a logbook with that name may already exist" and nothing else is known.
- [ ] **A row that already has a logbook** asks before replacing it; say whether the wording is right and whether contacts already queued for the old logbook behave as the text says (they are not moved).
- [ ] **Bad key and no network.** A revoked or wrong key shows the key sentence (no key text anywhere, check `tr4w.log`); unplug the network: the "may have been created, look on the WRL site" sentence, and no second automatic try.
- [ ] **The suggested name.** For a CW-only, an SSB-only and a mixed contest, say whether CW / SSB / MIXED is right (the modes come from `UsesMode`, and a contest that states nothing reads MIXED); DIGI is the word used for a digital-only contest.
- [ ] **DXKeeper takes the export-shaped record (2026-11-24).** The `externallog` command now carries the ADIF export's record (`ADIFContactForExternal`), not the old hand-built one. Needs a real DXKeeper: log a QSO in an ALL JA run, a state QSO party and a plain contest, with Edit and Delete. Check (1) the QSO appears with call, band, mode, date and time right (it now also carries TIME_OFF, QTH, PRECEDENCE, STATE, MY_ fields and APP_TR4W_* user-defined tags); (2) DXKeeper does not reject the command (no "command in progress"/parse error in `tr4w.log`, `DeliverCommand] sent` lines show one record with no line break inside); (3) Edit still deletes and re-logs; (4) BAND 70cm/23cm are spelled as the export spells them (it rewrites 432 and 1GH); DXKeeper must accept both.

## Added 2026-11-24 -- Setup Wizard and radio editor fitted to translations (lcl-ui)

Label columns are measured from the widest caption (`uLCLFormHelpers.FitCaptionColumn`), the wrapped notes hang from the row above, and the header is as tall as its description wraps. English should look as before; judge it in German (and one more long language) on gtk2 AND Windows. Not run on screen yet.

- [ ] **Every wizard page, the header.** The description under the title shows whole on every page (no sentence cut at the bottom); the step counter stays right-aligned; the window grows down rather than shrinking the page.
- [ ] **Station page.** Every caption (Rufzeichen ... Kontinent) whole; the edits line up in one column after the widest; the lookup / country-file notes and the Download button sit right of the edits, wrap inside the window, and the derived-fields note does not run off the bottom.
- [ ] **Checklist page.** Each item's note wraps under its box and the next item follows it; say whether the last item (WSJT-X) still fits above the buttons in German (the window grows by the measured wrapped height).
- [ ] **Radio page (and Preferences > Radios > Edit).** Keyer Output Port, CI-V-Adresse (hex), the keyer RTS/DTR lines and the keyer Stoppbits caption whole, the Stoppbits box after its caption; Serial, Network and Advanced tabs: every caption whole, CAT RTS/DTR, the Icom data mode, auto-info and the Advanced check boxes not overlapping; the Network password eye beside its box. The standalone dialog widens with its content (OK/Cancel follow the right edge). Note: the radio Stop bits (Serial tab) and the keyer Stop bits (under the tabs) are two different settings with the same caption -- an i18n/wording question, not a layout one.
- [ ] **DX Cluster page.** Server box, then Port caption whole ("Hafen", not "Hafer") and its box; the server note wraps under the server box and the Login, Password and After-connecting rows move down below it; "Nach dem Verbinden" whole.
- [ ] **Rotator and WSJT-X pages.** Captions whole, inputs in one column.
- [ ] **External loggers: Resync (2026-11-24).** Preferences > External logger: each row has a Resync button (LCL button column; look and click unbenched, and the page may now need a wider grid). With a WRL test logbook: log a QSO with no frequency (radio off) and see the one-line notice and Edit QSO > External loggers listing WRL as "failed: no frequency"; log more QSOs and see they still send; add the frequency in Edit QSO and see it go out; then Resync and read the summary. Check WRL shows no duplicate contacts, a changed QSO is patched not re-created, and a logger switched off or paused reads "not sent: ..." in the window. Never against a live contest logbook.

## Added 2026-11-24 -- plain http for a Cloudlog / Wavelog, and the External loggers window (integrations, lcl-ui)

- [ ] **Allow insecure, on a real http Cloudlog / Wavelog (NY4I's docker server).** Preferences > External logger > add or edit a Cloudlog row with `http://...`: the grey note under the rows appears at once ("This address is plain http. Everything sent, including your API key, travels unencrypted. Use https ... tick Allow insecure."), the "Allow insecure (plain http)" box stays tickable, the certificate box greys out; Save is never blocked. With the box clear, log a QSO: ONE line on the quick-command panel ("<logger>: nothing was sent: the address is plain http ..."), the Connection column reads "Paused: plain http not allowed (tick Allow insecure or use https)", Edit QSO > External loggers reads "failed: plain http not allowed (...)". Then tick the box, Save, RESTART TR4W (the row says "Restart TR4W to apply" until then: the box is a connection setting), and Resync: the QSOs go out and read confirmed. Never against a live contest logbook.
- [ ] **The Windows > External loggers window.** Opens non-modal from the Windows menu, takes no focus from the call window while you log, remembers its position and size across a restart (a first open is about 560 x 240), closes with Escape and with the program. Look: columns Order, Logger, Provider, Enabled, Connection, the Connection text coloured like Preferences' and filling the width; the buttons line up and read whole in German. Refresh: leave it open, log QSOs and watch the Connection text change within five seconds; kill the server and see Paused / Retrying; edit a logger in Preferences, Save, and see the list follow without reopening. Resync...: same dialogs and summary as the Preferences button, and a switched-off, not-running or not-yet-applied logger is refused first with its reason. Edit / add...: Preferences opens on the External Logger page with the selected logger's row selected; double-clicking a row does the same.

## Added 2026-11-24 -- Cloudlog / Wavelog "Find..." beside the Station profile (integrations, lcl-ui)

Built edit-only: the URL, the answer parser, the outcome words and the key masking are unit-tested through the fake transport (`uTestCloudlog`); the button, the pick list and the real answers are NOT. The request has never been sent to a real server.

- [ ] **Find against a real Cloudlog.** Edit a Cloudlog row: address, key, leave Station profile empty. Click Find... beside the Station profile: the button greys, the grey status line reads "Looking up the station locations...", the window does not freeze, then a drop-down list "2 - Home-EL88 (NY4I)" opens (an inactive location ends "[inactive]"). OK puts the NUMBER in the box and the advice note under the rows goes away; Cancel changes nothing. Save, restart if asked, and a QSO delivers. Say what Cloudlog really returns for `station_active` and whether `station_id` is a number or a string there.
- [ ] **Find against a real Wavelog.** Same. Wavelog adds fields to each station; the list must still read the same. Say whether a key without read permission gives the 401 sentence.
- [ ] **The failure sentences, one by one.** A wrong key (401 sentence, no key text in the sentence); a wrong address path on an index.php site (404 sentence naming /index.php); an `http://` address with Allow insecure clear (the plain-http sentence, nothing sent) and then ticked (it works); a host that is down ("no answer"); a key owner with no station locations ("no station locations were found"); an address that is a web page, not an API ("not a list of station locations"). Unplug the network mid-Find: the window stays usable and the button comes back.
- [ ] **No key in tr4w.log.** After the runs above, search `tr4w.log` for the key: it must appear nowhere; the request line reads `GET <base>/api/station_info/********`. (Pinned by a unit test with a fake transport; this confirms it with the real transport, WinHTTP and generic, on Windows.)
- [ ] **Layout.** The Find... button sits at the right end of the Station profile row, the box narrowed to make room; judge it in German on Windows and gtk2 (the dialog grows about 100 px wider for the Cloudlog rows). The list dialog is the LCL's own `InputCombo`: check its OK / Cancel captions follow the language.

## Added 2026-11-24 -- a restarted station takes its computer id back (multi-op-network)

NY4I's restart within minutes was refused "Computer ID A is already in use" by the server still holding his previous session. Two fixes, unbenched: the servers take over a stale session of the SAME station (same peer address; host name, version and contest not disagreeing; a second takeover of the letter inside 30 s is refused), and the client retries a refusal quietly for 60 s before showing the modal. Unit tests pin the decisions (`uTestComputerID`, `uTestNetLink`), not the sockets.

- [ ] **Restart within a minute, in-tree tr4wserver.** Connect station A, kill TR4W (no clean exit) or pull the cable, start it again within a minute and connect. EXPECT: no refusal, tr4wserver.log `Computer ID A taken over from the stale session of <ip>`, the old client line gone from the server window, the other stations see A leave and come back. Say whether the old connection's thread closed cleanly (no exception line in tr4wserver.log; the close is done from another connection's parse).
- [ ] **The same on TR4WServerPy** (the reference): same sequence, same INFO line.
- [ ] **A second station really using the letter.** From a DIFFERENT machine claim A while A is up: refused as before (modal after the quiet minute). From the SAME machine (two TR4W instances, two settings folders): the second takeover inside 30 s is refused with the WARN `two stations on <ip> are using the same ID`; the two do not evict each other for ever.
- [ ] **The quiet retry against a server WITHOUT the rule** (an older tr4wserver or TR4WServerPy build): restart A within a minute. EXPECT: one main-window line "The server still holds computer ID A from your last session, retrying...", no modal, the link comes up on its own within a minute or so (retry is the Net timer, Network.StatusUpdateInterval, 5 s by default). Then keep a real second station on A: after 60 s the old modal appears once and retries stop. Net > Disconnect and exiting during the retry must stop it.
- [ ] **A Tailcat station (when the in-tree server serves tunnels):** the in-tree server records the real TCP peer address (`Binding.PeerIP`), so a tunnel gateway that shows one address for every station is protected only by the 30 s flap guard. Not testable until the Pascal server is a tunnel end.
- [ ] **DXKeeper down, then Resync (2026-11-25).** Stop DXKeeper (or turn its TCP server off), log a QSO. EXPECT: one line at the bottom "DXKeeper: QSO <call> not sent. DXKeeper did not answer at host:port ...", Preferences > External logger shows `Idle (0 uncertain, 1 failed: DXKeeper did not answer ...)`, Edit QSO > External loggers shows the full sentence, the External loggers window row says the same. Start DXKeeper with its TCP server on, select its row in the External loggers window (the button now reads "Resync <name>..."; with nothing selected "Select a logger to resync"; hover shows the hint), press it, confirm "Send failed QSOs". EXPECT: the QSO arrives in DXKeeper, the row becomes "handed off (not confirmed)", the failed count drops. Press Resync a second time: "no QSO is waiting", and DXKeeper has no duplicate. Also: Resync while DXKeeper is still down returns at once (UI not frozen) and the line appears a few seconds later; edit a QSO while it is down, then Resync (REPLACE_NOT_SENT: original replaced, not doubled).

## Added 2026-11-25 -- WSJT-X keeps the call, and fills the exchange from the decodes (integrations)

Written from a log and a capture, unrun: the build is clean, the unit tests (`uTestWSJTXExchangeText`, the `D` kind in `uTestWSJTXThreading`) were not run.

- [ ] **The call stays.** General QSO (or any contest), WSJT-X on, a K4 (or any radio) with AUTO S&P ENABLE on, Enable Tx on. Double-click a station. EXPECT: its call goes into the call window and STAYS through several TX / RX cycles (the 06:00-06:08Z session lost it every cycle). In tr4w.log, `[AutoSAP] dial moved N Hz while WSJT-X is running a QSO: not leaving CQ, call kept` where the dial shifts; with the old build that moment was `Clearing main call window`. If the call still clears, the new line `Clearing main call window (<reason>)` names who did it; send the lines before it.

- [ ] **Not WSJT-X: AUTO S&P still works.** WSJT-X closed (or Enable Tx off for a minute), tune the radio 1 kHz: TR4W switches to S&P and clears as before.

- [ ] **A logged call does not come back (2026-11-25).** WSJT-X logs a QSO and keeps sending (its DX call stays the logged call). EXPECT: the call window stays empty, no `is a DUPE` line every 30 s, `[uWSJTX] ... was logged by WSJT-X and is still its DX call` in tr4w.log. Double-click another station: its call fills. Re-work the logged call (its grid/plain report arrives): the call fills again.

- [ ] **General QSO digital exchange (2026-11-25).** Double-click a station in General QSO on a digital mode. EXPECT: the exchange window shows `-08 FN41` (WSJT-X's sign and report, then the grid). Press Enter: the logged QSO has RST received -8, QTH FN41, empty Name, and matches what WSJT-X's own record gives. Type `599 TOM FL` on digital and `59 TOM FL` on phone: unchanged. Non-digital mode with WSJT-X: only the converted report (539 style).

- [ ] **The exchange fills.** Double-click a station, let two transmissions pass. EXPECT: in General QSO on a digital mode the signed report and grid (`-08 FN41`; the grid alone until a report arrives; NY4I's 2026-11-25 test showed the grid not yet appearing in General, so look for it), and off digital the converted report (519 style); in a contest with RST + grid/QTH, `519 JN06` once both messages arrived; Field Day (`R 3A ENY` decode) `3A ENY`; a contest with a serial gets no text. Type over it: WSJT-X does not overwrite your text. A repeated decode does not flicker. Let WSJT-X log: the QSO logs from its record (-15 as before), both windows clear.

- [ ] **A cleared call comes back.** With WSJT-X still transmitting to the station, empty the call window with the mouse (not Escape): the call returns at the next TX. Escape: it does not. After the QSO is logged it does not return within 90 s.

- [ ] **STATE from the received grid (2026-11-25).** ARRL Digital (or any grid contest): export ADIF. EXPECT: a QSO whose grid lies in one state (e.g. DM78 from a K call) carries `<STATE:2>CO` and `<DXCC:3>291` before the QTH; a grid in several states (EN61, or one whose edge touches a second state: DM37 is AZ and UT), an unknown grid, or a KP4/DX call in a border grid carries neither. The table is the ARRL's `vuccgrids.dat`, per DXCC entity of the call: CN88 from a K call is `WA`, from a VE call `BC`; a VE call in EN29 (MB and ON) gets none; a Newfoundland or Quebec grid writes `NL`/`QC`. Same STATE in the DXKeeper/Club Log payload. UNRUN: the unit tests (`uTestGridLookup`, `Test_ADIFStateFromTheReceivedGrid`) were written, not run.

## Added 2026-11-28 -- CQ WW CW field fixes and issues 394, 395

Unit tests pass; none of this has been seen in the running program.

- [ ] **A new spot clears the old notice.** Click a dupe spot ("... is a dupe!!"), then a spot that is not one (band map double-click, Next in band map, console double-click). EXPECT: the old line goes at once. A spot that is itself a dupe shows ITS line, and the two radio warnings still show.
- [ ] **Score post words.** With a slow or silent score server: "Timeout" after 30 s, `Score post: timeout after N ms` in tr4w.log. A wrong host name still says "Failed to connect". Press Post Now while one is waiting: "A score post is already in progress"; the timer never raises that line.
- [ ] **A refused logger send says why.** A real refusal from Club Log (or QRZ, Cloudlog, WRL): the `[ExternalDelivery]` line ends `; server said: ...`, with no key in it.
- [ ] **Club Log 422.** After one contact is refused with 422, the next logged contact is still sent; the Connection column reads `Idle (... 1 failed: Club Log did not accept this contact ...)`.
- [ ] **Message window titles (394).** Settings > Program message, each of C, E, O, in CW and SSB: both the list and the editor title name the set and the mode. Also from a function key button's right-click, in CQ and S&P. Nothing is cut off.
- [ ] **New Contest search (395).** Type `POTA`, `ARRL SS`, `WAG`, `QSO`: the expected contests are listed.
- [ ] **The log stays whole while scrolling.** A log longer than the window: down arrow ten times from the top, drag the thumb slowly both ways, mouse wheel. EXPECT: every row whole; no strip under the last QSO at the end of the log. Linux (gtk2): still no grey band under the last row, with a short log and a long one.

## Added 2026-11-30 -- the main window's date, clock and minute work follow the clock (issue 413; lcl-ui)

Unit tests pin the minute/hour decision (`uTestClockChange`); nothing here has been seen running.

- [ ] **The date rolls at 00:00 UTC.** Leave TR4W running across 00:00 UTC on each platform. EXPECT: the date panel shows the new UTC date within a second of midnight, and HH:MM and the full time agree with it on every tick.
- [ ] **A Mac asleep across midnight (the report).** On the Mac, start TR4W before 00:00 UTC, close the lid (or let it sleep) and wake it after 00:00 UTC, ideally after 01:00. EXPECT: within a second of waking the date, HH:MM and full time are all current; the hourly reset happened once (the rate/hour display starts the new hour); no repeated beeps or reminders. Also leave a Mac running, awake, across 00:00 UTC with App Nap possible (TR4W in the background behind another app).
- [ ] **A clock set by hand.** With TR4W running, set the system clock forward an hour, then back. EXPECT: the three clock panels follow on the next tick; the minute work runs once for each change (band map spots age by one step, not by the gap). Windows, Linux and macOS.
- [ ] **Per-minute work runs once a minute.** Over ten minutes with QSOs logged: the rate display updates once a minute; with a MINITOUR DURATION set, the tour display updates each minute (it was second 1); a REMINDER set for a minute fires once. The packet / auto-CQ loops that call the tick many times a second do not make it fire more.
- [ ] **Hand-log mode.** HAND LOG MODE = TRUE: the clock panels show the hand-log time, the Alt increment-time rows move it and repaint the three panels, and a system clock change no longer replaces the hand-log time (on Windows it used to).
- [ ] **A logged QSO's date and time.** Log a QSO a few seconds before and after 00:00 UTC: the log row's date and time are one reading (never the new date with the old day's time, or the reverse).

## Added 2026-11-30 -- less bold on the main window: labels regular (lcl-ui)

`uMainLayout.MainTextBold` decides the weight: a label is regular, a value keeps BOLD FONT, the points total and the QSO number stay bold. Labels are the two needs-strip titles (QSO / MULTIPLIER INFORMATION), the needs-strip row captions, the totals grid's band headings and its row captions (column 0), and the column headings of every log grid (main log, previous-dupes list, Log Search). Unit tests pin the rule; it has been seen only on Windows (before/after captures, one radio).

- [ ] **Mac (Cocoa).** Default settings: the headings and captions above are regular; callsigns, frequencies, counts, the score and the QSO number still bold. Nothing clipped or ellipsised that was whole before; no column of the log moved.

- [ ] **Linux (gtk2).** The same, on the Mint machine.

- [ ] **BOLD FONT off.** Everything regular except the points total and the QSO number, exactly as before this change.

- [ ] **Two radios.** SO2R view: the radio names and frequencies and the active-radio tint read as before.

- [ ] **The active band heading** (blue) is still clearly the active one now that it is regular.

- [ ] **Headings that met at one edge are apart (separate change, same day).** A right-aligned column followed by a left-aligned one (QsS then Callsign, Freq then Op) gives each heading one more cell pad on its facing side (`uLogGrid.LogHeadingsFace`, `TLogGrid.HeadingInsets`; every heading floor is `HeadingFloor`). EXPECT on Windows, Mac and Linux, in the main log, Log Search and the previous-dupes list, at a small and a large window: "QsS" and "Callsign" read as two words, each still sits over its own values, no heading is cut with an ellipsis. A grid that fits its columns to their contents (the main log is one) may widen a column for its heading, so values and later columns can shift a few pixels; a dragged column keeps its width. Seen on Windows only, main log, three window sizes.

- [ ] **Entry fields (NOT CHANGED this round).** Judge whether the call and exchange fields stand out enough from the regular-weight labels around them. No focus cue is planned.

- [ ] **macOS: the TRMASTER.DTA download stays out of the bundle.** On a signed, notarized /Applications/TR4W.app that you own, Help > download TRMASTER.DTA. EXPECT tr4w.log to say `[TRMaster] downloading to` a path under ~/Library/Application Support/TR4W (not Contents/Resources), the file to be there, `codesign --verify --deep --strict /Applications/TR4W.app` to print nothing and exit 0, and Super Check Partial to answer from the new file. The primary URL tr4w.github.io/TRMASTER.DTA returned 404 on 2026-12-02 and only the tr4w.net fallback worked; that is not changed here.

- [ ] **POTA activation from several parks (issue 397).** Set MY PARK to `US-0663,US-0664` (or any two). EXPECT: the sent-exchange line above the call window shows both parks and is not cut; if three or more parks do not fit the label, say how it looks.

## Added 2026-12-04 -- setup wizard discard question, RT-21 retries, dupe sheet titles

Unit tests only; no window and no controller has been seen.

- [ ] **Setup wizard discard question.** Tools > Setup Wizard, touch nothing: Esc, Cancel and the X each close at once. Type something (or tick an item): each of the three asks; Enter and Esc on the question keep the wizard with what was typed; "Discard setup" closes it. Also on the first-run (startup) wizard, and with Esc while a radio or logger page is showing. After "Create configuration" nothing asks. Closing TR4W with the wizard open does not hang or ask.
- [ ] **RT-21 TCP missed reply (hardware).** Leave the rotator window open for a session and turn a few times: tr4w.log shows `no heading reply; attempt 2 of 3` at most now and then, without `heading readback failed` after it; Stop during a turn is still immediate. Power the controller off: the dash still appears within several seconds.
- [ ] **Dupe sheet titles follow the radio.** Open both dupe sheets (SO2R), then activate another profile, and separately change a radio in an active slot in Preferences and save: both titles name the new radio, like the radio panels.

## Added 2026-12-07 -- import messages from an old .cfg (issue #429 item 3; cw-keying, lcl-ui)

Settings > Program message has a fourth button, "Import messages from a TR4W (D7) CFG file..." (`uProgramMessageForm`, `uMessageImport`). Only the `CQ ... MEMORY` / `EX ... MEMORY` lines (and their `CAPTION` lines) and the O list's other messages (QSL CW MESSAGE, REPEAT S&P CW EXCHANGE and the rest, by the settings' own alias table) are taken; every other line in the file is ignored. Unit tests cover the reading and the apply (`uTestOperatorCQMemory.Test_429_Import*`); the dialog has not been seen.

- [ ] **A D7-era .cfg that defines Ctrl-F1..F9.** Choose it: the PREVIEW opens (title names the file), one row per message with Status, Group, Key, New text, New caption and Stored now, all ticked, and "N of N selected" under it. Press Import selected: the status line says `Imported N messages; M skipped; K not selected`. EXPECT: the messages show in Alt-P (CQ and EX banks, CW and, if the file has them, SSB), the function-key window's captions with Ctrl held show them, and keypad 1-9 send them.
- [ ] **Restart keeps them.** Close TR4W and open the same contest: the imported messages are still there (they are saved as edited memories in the contest's log at once). A message with a `<84>`-style byte of 128 and up should come back as that byte too since f8d714f97 (issue 432): note what the keyer sends for one after the restart.
- [ ] **The other messages (O list) come in too (added later the same day).** NY4I's `C:\radio\tr4w\2025 ARRL-FD W4TA\ARRL-FD.CFG`: the preview lists 15 messages (12 function-key rows, 3 "Other message" rows). After Import selected, Settings > Program message > O shows QSL CW MESSAGE `>TU \ FD`, QUICK QSL CW MESSAGE `>TU` and REPEAT S&P CW EXCHANGE `3A 3A WCF WCF`; they key as expected in S&P; they are still there after a restart; and an O-list message the file does not define is unchanged. With the O list open behind the box, it redraws after the import.
- [ ] **Cancel is the preview's default (NY4I's screenshot of the old OK/Cancel question showed OK as the default; that question is gone).** EXPECT Cancel outlined and focused when the preview opens; Enter and Esc both cancel (nothing imported, log `cancelled, nothing changed`). Untick some rows: "M of N selected" follows, Import selected imports only the ticked ones, and an unticked message is unchanged in Alt-P / the O list. Select none disables Import selected; Select all ticks every row but the greyed ones. Check on Windows, Linux and Mac.
- [ ] **The box's new look.** A thin line and extra space now separate the three C/E/O buttons (unchanged) from the import button, captioned "Import messages from a TR4W (D7) CFG file...". Check the line spans the buttons' width on Windows, Mac and Linux, and in a language whose captions widen the box.
- [ ] **A memory the file does not define is unchanged** -- edit, say, CQ F5 in Alt-P first; after the import it is still your text.
- [ ] **Cancel changes nothing**: no memory, no status line, nothing in Alt-P.
- [ ] **Nothing else in the file is applied**: MY CALL, ports, CONTEST and the like in that .cfg leave Preferences and the contest as they were.
- [ ] **A line that cannot be taken** (a message longer than 255 bytes, or a mistyped key such as `CQ XX MEMORY F1`): the preview shows it greyed and unticked, with the reason in Status, and it cannot be ticked; tr4w.log has one `[MessageImport] skipped line N: NAME: reason` per line and a summary.
- [ ] **Text is upper-cased, as D7's loader did**, captions included. Say if that is unwelcome.
- [ ] **The button's caption fits** on Windows, Mac and Linux, and Alt-I (or I) chooses it like C, E and O.

## Added 2026-12-08 -- keyer and radio log lines (issues #435, #438, #439; cw-keying)

Log text only; no keying behaviour changed. Unit tests pin the text (`uTestKeyerPortApply`, `uTestYaesuBinary`); no log from a real station has been read.

- [ ] **#438, DTR/RTS keying at TRACE.** DEBUG LOG LEVEL = TRACE, CPU keyer (DTR or RTS = CW), send F1. tr4w.log has, per message, `[Keyer] CPU keyer message for <radio> keys on port COMn, <radio>'s own CAT port (shared), open=True (...)` -- or `a separate keyer port` when the keyer has its own port -- and when the CW thread ends `[Keyer] CPU keyer run on <radio>: N key-down elements, first key-down to last key-up M ms; port COMn open=True (DTR=... RTS=..., CW on ...)`. EXPECT N = the number of dits and dahs in the text, M close to the message length at the displayed speed. **And listen: keying at 35-40 wpm sounds the same at TRACE as at INFO** (the element path only adds a boolean test, an increment and a tick read while tracing).
- [ ] **#438, a keyer that keys nothing says so.** Same at TRACE with the keyer port unplugged or no line set to CW: the run line says `no keyer port object, nothing keyed` or `has no line set to CW, nothing keyed`.
- [ ] **#435.** A Yaesu radio with a keyer port that will not open: no `***** Keyer stop bits not set to 0` line any more; the `[Keyer] ... did not open` / `is not available for keying` line is still there.
- [ ] **#439, empty slot.** One radio configured, the other slot empty, DEBUG: after each radio setup the empty slot logs ONE line, `[Radio 2 config] radio=NONE: no radio is configured in this slot` (or `Radio 1`), not a `[ config]` block of three.
- [ ] **#439, FT-857 speed.** FT-857 (or any binary Yaesu), CW SPEED SYNC off: `[SetCWSpeed] not supported by Yaesu FT-857 (... said once per connection)` once per link-up. NOTE: the only caller that reaches it is the poller's speed push at link-up, so this was ALREADY once per connection; if the tester's 27 lines were 27 link-ups, the count does not fall. Count the `Radio connected` lines beside them.
- [ ] **Club member number out of MY STATE (PCC, Arktika Spring, Marconi Club QSO Party).** New Contest for each: tick the club box and the row reads the member number and queues MY MEMBER NO (not MY STATE); Marconi refuses a value that is not MC and digits. Edit QSO: the MY MEMBER NO box is editable in all three. With a member number set and MY STATE FL, the sent-exchange display, the F2 CQ/exchange messages and the Cabrillo/ADIF sent column carry the number (PCC: the serial with /M), never FL; with no number, the serial. Open an OLD PCC or Arktika database (number in MY STATE): it still sends the number. ADIF export of a member QSO writes MY_SIG PCC / ARKTIKA / MARCONICLUB with MY_SIG_INFO the number, and no MY_STATE for an old row's number.

## Added 2026-12-12 -- radio writes off the UI thread (issue 425, stages 1-3; radio-factory)

Unit tests pin the queue (uTestRadioSendQueue, 22 tests, incl. Test_EnqueueNeverWaitsOnABlockedWrite); no radio has been run with it. The original fault was a Raspberry Pi with a switched-off network K4.

- [ ] **A dead network radio no longer freezes the entry window (issue 425, radio send queue).** K4 (or Flex / IC-7760) over the network, CW by CAT. Switch the radio off or pull its network cable, press Enter on a call. The window keeps answering keystrokes at once; tr4w.log shows the send queued and the write failing on the send thread, not on the main thread (no "radio write on the MAIN thread" error line).
- [ ] **CW by CAT still keys in order on each bench radio.** K4 serial and network, Flex, IC-7760 serial and network, TS-590, IC-718: send F1 then F2 back to back; both go out in order with the usual gap. ESC mid-message stops it and the text queued behind it does not go out after the stop.
- [ ] **Unkey is never lost.** Send a long CW message, press ESC, then close TR4W at once: the rig is not left keyed.
- [ ] **A reconnect after the radio returns.** With the radio switched off for a minute, switch it on: the link comes back and the first command after it goes out (no stale queued CW is sent late; if one is, say so on issue 425, point 3).

## Added 2026-12-12 -- a pulled cable on a network K4 is noticed in about 5 s (issue 455; radio-factory)

Unit tests pin the declaration (`uTestRadioKeepAlive`): a network K4 declares a 5 s silence limit from `Connect`, a serial one none. The log of the 2026-12-12 test showed 30 s before the change. Nothing has run on the radio since.

- [ ] **#455, K4 on the network.** TRACE on. Pull the K4's network cable with TR4W connected. The frequency turns red within about 5 s of the last PONG, and tr4w.log has a silence/link-lost line at about that time, not a `Socket Error # 10054` 30 s later. Plug it back in: it reconnects without a restart.
- [ ] **#455, a slow link must not drop.** K4 over Wi-Fi or a loaded network for ten minutes: no link-lost line while the radio is answering. If it drops with the radio healthy, the 5 s limit (`K4_NETWORK_LINK_SILENCE_LIMIT_MS`) is too short for that network.
- [ ] **#455, serial K4 unchanged.** A K4 on USB serial: pull the USB cable; the existing serial liveness (3 s) still turns the frequency red, nothing new is logged.

## Added 2026-12-12 -- a pulled cable on a TCI radio is noticed in about 10 s (issue 457 item 1; tci-interface)

Unit tests pin the declaration and the clock (`uTestRadioTCI`): the silence limit is 10 s once connected, any frame (a PONG included) restarts the clock, and the idle ping is now 4 s (it was 15 s, a guess made before any server was observed). No real TCI server has been tried: ExpertSDR, Thetis, AetherSDR and QK4 are all unchecked for how they answer a WebSocket ping.

- [ ] **#457, TCI pulled cable.** TRACE on, TCI radio connected. Pull the network cable. The frequency turns red and tr4w.log shows a link-lost line within about 10 s, not about 45 s. Plug it back in: it reconnects without a restart.
- [ ] **#457, a quiet server must not drop.** Leave TR4W idle with the radio healthy for ten minutes on each TCI server you use: no link-lost line. A drop with a healthy server means it does not answer the 4 s ping with a PONG; say which server, and the interval or limit moves.

## Added 2026-12-13 -- fldigi received text (issue 460, DIGITAL window stage 2; integrations)

- [ ] **fldigi receive, PSK31.** fldigi running, PSK31 modem on, TR4W Digital engine set to fldigi. Play `C:\projects\psk31wav\cq-w4afc-psk31.wav` (BPSK31 at 1000 Hz, text `CQ CQ de W4AFC W4AFC K`) into fldigi. TR4W's log (or the Digital window once stage 3 lands) shows the text as received chunks, in order, with no duplicated or missing characters. Send an F-key message: the echo arrives tagged as sent.
- [ ] **fldigi poll cost.** With fldigi idle and the link Up, TR4W idle CPU stays near 0 and tr4w.log gains no line per poll (about 5 polls a second, two calls each). Stop fldigi: one link-down warning, then no poll storm (only the 2 s probe); start it again: one recovery line and text flows again.
- [ ] **fldigi receive, a second client.** Note: fldigi keeps ONE buffer per method for all clients (no per-client cursor). With another program polling `rx.get_data` as well, each loses text to the other; confirm nothing else on the bench polls fldigi.

## Added 2026-12-13 -- the Digital program starts per engine (issue 460, DIGITAL window stage 5; settings-config)

Preferences > MMTTY: the row is now "Digital program" (DIGITAL PROGRAM PATH; MMTTY ENGINE still works in a config file, and an old settings file's path is read into it). Unit tests pin the arguments and the decision (`uTestDigitalProgram`); nothing has been started for real.

- [ ] **fldigi starts once, with its XML-RPC port.** Digital engine FLDIGI, Digital program `C:\radio\Fldigi-4.2.03\fldigi.exe`, fldigi NOT running. Open the MMTTY window: fldigi starts with no "error while parsing command line", and tr4w.log shows `[Digital] starting fldigi: "..." --xmlrpc-server-address 127.0.0.1 --xmlrpc-server-port 7362`. In fldigi, Configure > Misc > TCP-IP sessions shows that port.
- [ ] **Opening again does not start a second fldigi.** Close and reopen the MMTTY window with fldigi still running: no second fldigi; the log says `fldigi already answers at ... -- not started again`. Opening the window must not freeze TR4W visibly (the probe waits at most about 0.5 s). Closing the window leaves fldigi running.
- [ ] **A refused port is quick.** fldigi not running: time how long the window takes to open (the probe of a closed loopback port on Windows); say so on issue 460 if it is over half a second.
- [ ] **MMTTY unchanged.** Digital engine MMTTY, Digital program = MMTTY.EXE: opening the window starts MMTTY as before (`-t -s -u -r`, and since 2026-12-17 a `-h<hex window>` after them), and RTTY works as before.
- [ ] **Empty path.** Clear the Digital program row: opening the MMTTY window goes to Preferences at that row, as before.

## Added 2026-12-13 -- Digital Enter messages and RTTY contest defaults (issue 464; integrations, contest-factory)

Unit tests pin the text each RTTY contest states and what the send path renders, through a stand-in engine. What only a running fldigi or MMTTY can say:

2027-01-01: `rtty-ru`, `rtty-wrt` (simulated fldigi) and `rtty-air` (the real fldigi 4.2.13, sound files instead of a radio) pass on the test VM: the default messages, and the call and the exchange of one Enter as ONE transmission. MMTTY, a real radio with PTT, and the listening below are still open.

- [ ] **#464, a fresh line.** Digital messages begin with CR LF (the FRESH_LINE in uDigitalContestMessages) and end with a space. Send an F-key and an Enter-driven message on RTTY through MMTTY and through fldigi: does each start on a new line, with no blank line doubled and no stray character from the end marker? fldigi adds ^r once at the end of a message; MMTTY adds nothing. If a doubled blank line shows, say so on #464 and the CR LF moves.
- [ ] **#464, Enter in CQ mode on RTTY.** ARRL RTTY Roundup, run: Enter after the exchange sends the call (as before) then the exchange text with no RST repeated; confirm what goes out is the Digital CQ exchange, not the CW one, in both engines.
- [ ] **#464, Enter in S&P on RTTY.** Enter sends the S&P call line from the Digital exchange F1 (and the hard-coded `CR LF call DE mycall mycall` only when that is empty and DE ENABLE is on); the second Enter sends the S&P exchange. Check both engines.
- [ ] **#464, the 73 / QSL and QSO-before messages in Digital.** Log a QSO on RTTY with the QSL message on: the Digital QSL goes out, not the CW one.
- [ ] **#464, the 2026-12-14 doubled shapes on air (fldigi and MMTTY).** WRT, then CQ WW RTTY: Enter in CQ mode sends the call and then `599 EXCH EXCH CALL` as TWO engine messages, each with its own end-of-message marker -- confirm they reach the air back to back with no gap or lost characters; Enter in S&P sends `CALL 599 EXCH EXCH MYCALL` with the exchange doubled and no DE; the QSL `CALL TU MYCALL CQ` still names the caller (sent before the call window clears). Also: Makrothen's grid and WFD's class/section render as expected from MY GRID / MY FD CLASS / MY SECTION. And a CORRECTED call: Send73Message prefixes the call-ok-now text (`@ `) to the QSL, which now starts CR LF `@`, so expect `K1ABC ` CR LF `K1ABC TU NY4I CQ ` -- the call twice; NY4I to judge.

## Added 2026-12-14 -- Preferences lists sorted (radios, profiles, cluster servers; lcl-ui)

- [ ] **Radios, profiles and the cluster Server drop-down are sorted.** Open Preferences > Hardware > Radios: "My radios" is alphabetical by radio name, case ignored. The Station profile drop-down is alphabetical and still shows the ACTIVE profile selected, with "Active profile:" unchanged. DX cluster > Server drop-down: host names first, alphabetical, then IP addresses in numeric order (9.x before 10.x before 104.x; 192.168.73.9 before 192.168.73.108). TRCLUSTER.DAT itself is not rewritten. The setup wizard's cluster page shows the same order.
- [ ] **Selection follows the item.** Select a radio, edit it (no rename) and OK: the same radio stays selected. Rename it so it sorts elsewhere: the renamed row is selected in its new place. Add a radio: it lands in its sorted place and is selected. Remove the selected radio: a neighbouring row is selected. New profile: it is selected in its sorted place.

## Added 2026-12-14 -- the Digital window: enable prompt, font scaling, send line, RX/TX, program start and stop (issue 460; integrations, lcl-ui). NOTHING COMPILED OR RUN

Run on Windows, Linux and macOS, with fldigi and (Windows) MMTTY.

- [ ] **Enable prompt.** With DIGITAL MODE ENABLE off, open Windows > Digital: "Enable it now?" appears once. Yes: the setting is on (Preferences shows it, tr4w.json keeps it) and the window stays. No: the window opens as before. A layout restore at start-up must NOT ask.
- [ ] **Font follows the window.** Drag the window edge wider and narrower: the text grows and shrinks (8 to 28 points), the scroll bar and the click targets (call, exchange boxes) still land on the right words.
- [ ] **Free-form send.** Type text in the line at the bottom and press Enter, and again with the Send button: the text goes out as typed (fldigi gets its `^r` once; MMTTY gets exactly the text). Enter must NOT log a QSO while the line has focus. With Digital mode off, or no program linked, the status line says why and nothing is sent.
- [ ] **RX / TX toggle.** fldigi: the button goes TX and fldigi transmits (main.tx), again and it returns to receive (main.rx). MMTTY: RXM_PTT. NOTE MMTTY's link (`mmttyEngine`) is only set when its window message is dispatched, which nothing does yet (see the 2026-12-12 note above), so MMTTY is expected to refuse and say so.
- [ ] **Clear RX.** The received text and the scroll position are emptied.
- [ ] **The program starts and stops with the window.** DIGITAL PROGRAM PATH set, fldigi not running: opening the Digital window starts it; closing the window quits it (fldigi.terminate, then killed after 3 s if it stays). Start fldigi yourself first: opening and closing the window leaves it running. Quit TR4W with the window open and a TR4W-started program: it comes down too. No path set: the status line says so and nothing starts.
- [ ] **The MMTTY window is gone.** Windows menu has no MMTTY row, and the Digital window shows MMTTY's decoded text (Windows; the dispatch now exists, see the 2026-12-17 MMTTY remote mode list).
- [ ] **Ctrl+= resends the last Digital message (issue 463; fldigi built but NEVER run against a real fldigi).** DIGITAL ENGINE = FLDIGI, Digital mode, fldigi running. Send an F-key message, wait for it to finish, press Ctrl+= in the call window AND with the Digital window focused: the same text goes out again and ends (the ^r is appended). Ctrl+= before anything was sent does nothing. A CW message sent earlier is not replayed in Digital, and the reverse. A free-form line typed in the Digital window is NOT remembered (not built).

## Added 2026-12-27 -- Discover in the radio editor (radio-factory)

Seen working on an IC-7110, an IC-9700 and two K4s (names, the address kept, the list emptied for another radio).

- [ ] **A Flex is still found.** Its search is now registered by the radio, and was not run after the change.

## Added 2026-12-29 -- a mobile's own counties in the score (issue 133)

- [ ] **Oklahoma, Tennessee, Missouri, Louisiana as a mobile.** In an in-state log, set CATEGORY-STATION in the Cabrillo summary window to MOBILE (ROVER for Louisiana). Rove to a county and log enough contacts from it (Oklahoma and Tennessee 10, Missouri 50, Louisiana 1): the score rises by 500, by 500 and a multiplier, by a multiplier, and by 50. Set the category back to FIXED: the shown score falls at once. Reopen the log: the same score.
