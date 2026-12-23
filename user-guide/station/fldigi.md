# Connect fldigi for PSK31 and other keyboard modes

TR4W can send your function-key messages through fldigi, so you can work PSK31 and other keyboard modes from the logging window. A real fldigi session confirmed that **Esc** stopped transmission; it was not a complete on-air or end-to-end qualification. That session also exposed a resend problem that was fixed for the published 5.1.26 release. See [issue 463](https://github.com/TR4W/TR4W-D12/issues/463) and the 5.1.24 Digital-mode entry in `RELEASE_NOTES.md`.

FT8 and FT4 are different: WSJT-X runs those modes, and TR4W accepts its logged contacts. See [Connect WSJT-X](wsjtx.md).

## What TR4W does, and what fldigi does

- TR4W holds your messages. In a digital mode, the F-keys use their own **DIGITAL** message bank, separate from CW and voice.
- fldigi is the modem. TR4W hands each message to fldigi and fldigi transmits it.
- **TR4W owns the radio.** fldigi runs without rig control, and TR4W tunes and reads the radio as it always does.
- **fldigi keys PTT itself**, with its own PTT setting (for example RTS or DTR on a serial port), the same way MMTTY does. TR4W does not key PTT for fldigi. Use a port that is not the radio's CAT port.

## Set it up

1. Start fldigi on the same computer, choose your keyboard mode in fldigi, and set fldigi's PTT method in its own settings. Leave fldigi's rig control off.
2. In TR4W, press **Ctrl+J** and open the **MMTTY** page. Under **Digital messages (MMTTY or fldigi)**, set the engine to **FLDIGI**.
3. Leave the address at `127.0.0.1` and the port at `7362` unless you changed fldigi's control port. These two boxes are grey until FLDIGI is chosen.
4. Save Preferences.

## Program and send the messages

1. Press **Alt+P** with the mode set to digital. The editor opens the DIGITAL bank. The first time a log is opened, TR4W copies your CW messages into it so you have a starting set; after that the two banks are independent.
2. Send with the F-keys as you do for CW. TR4W ends each message so fldigi returns to receive by itself.
3. Press **Esc** to stop at once. fldigi stops transmitting and drops anything waiting.

In 5.1.26 and later, press **Ctrl+=** to resend the last Digital message, as in CW. The earlier fldigi test found that this shortcut failed; [issue 463](https://github.com/TR4W/TR4W-D12/issues/463) is closed, and the current key handler accepts Digital mode.

In digital modes the speed setting does not apply. Two options are on the same page: **Send cut numbers in digital modes** (off by default) and **Leading zero character in digital modes** (`0` by default).

## If fldigi is not running

When fldigi stops answering, TR4W shows a status message and does not send. It checks again every couple of seconds and tells you when fldigi answers again. A message you sent while it was down is not queued.

| If you see this | Check this |
| --- | --- |
| "fldigi is not answering" | fldigi is running on the same computer, and the address and port match fldigi's control port. |
| The message sits and fldigi does not transmit | fldigi's PTT method and the mode selected in fldigi. |
| The radio does not key | fldigi's own PTT setting. TR4W does not key it. |
| Transmit never ends | Report it with the `tr4w.log` at TRACE level; every message should end by itself. |

## The Digital window

**Windows > Digital** opens a window with the text received and sent (5.1.18).

- Received lines and sent lines are drawn in different colours. A callsign is underlined and clickable. A call you have already worked on this band and mode takes the main window's dupe colours, and a new multiplier takes its new-multiplier colours, as in the WSJT-X decode list.
- **Click a callsign** to put it in the callsign box. In a contest where TR4W knows the received exchange's shape (Field Day's state, for example), the words of the exchange are framed. A click on any word of the frame replaces the exchange box with the whole run, so an exchange sent twice is never taken twice. Other contests highlight nothing.
- The view follows the newest line. Scroll up to read earlier text, and scroll back to the bottom to follow again.
- **Esc** stops the transmission. It does not close the window.

In Digital, **Enter** sends the message shapes for RTTY, and there are new RTTY message shapes in the DIGITAL bank. The RTTY contests log RTTY correctly, and Cabrillo writes RY. The same window works with MMTTY, and fldigi can be the digital engine.

## What is not here yet

TR4W sends your messages and shows what is received in the Digital window. It does not read fldigi's own log entries. Choose the engine **MMTTY** to keep using MMTTY as before.
