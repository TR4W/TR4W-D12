# Program CW function keys

TR4W retains the manual's separate message banks for running and search-and-pounce operation. The same function key can send a different message in each operating context.

1. Select CW and open **Settings → Program messages**.
2. Choose **C** for a CQ function key, **E** for an exchange/search-and-pounce function key, or **O** for other messages.
3. Select the message to edit. Enter the transmitted content in **Message** and a useful button description in **Caption**.
4. Open **List of commands**, select a command, and choose **OK** to insert it.
5. Choose **OK** to apply the message. Test the key in the intended CQ or exchange context with the correct radio and [CW sending backend](cw.md). Function-key memories are captured in the contest database when the log closes; exit normally and reopen the practice log to check persistence. Do not edit the `.db` as though it were an old `.cfg` text file.

**Alt+P** opens the current message list. The screenshots show CW Open practice messages in TR4W 5.1.0 for Windows. CW Open exchanges a serial and name. In CWT, call CQ CWT and exchange your first name plus your CWops member number or, for non-members, your state, province, or DX country prefix.

![Choose a CQ, exchange, or other message group](../assets/v5.1.0/message-chooser.png)

![CW Open function-key message list with the CQ memory bank selected](../assets/v5.1.0/cq-messages.png)

![Program message editor showing the CW Open CQ message on F1](../assets/v5.1.0/message-editor.png)

## Start with simple messages

| Message text | Meaning |
| --- | --- |
| `CQ TEST \ \` | CQ followed by your configured callsign twice. |
| `@ 5NN #` | The entered callsign, a CW signal report, and the serial number selected by TR4W's serial-number logic. Use only for a contest whose exchange fits. |
| `TU \` | Thanks followed by your own callsign. |

`\` expands your configured callsign; `@` expands the call being worked; `#` uses the serial-number logic, including configured leading zeros and abbreviated digits. These are executable message characters, so punctuation is not necessarily transmitted literally. A fixed-zone or section contest needs its actual exchange instead of the serial-number example.

Test each bank separately, including the exchange sent by the normal Enter workflow. **Esc** stops CW/automatic-CQ activity through the active sending path. Check the selected radio before testing a message that changes radio focus.

## Import messages from a TR4W 4.x CFG file

If you kept your function-key messages in a 4.x `.cfg` file, bring them across from the Program messages window instead of retyping them (5.1.15).

1. Open **Settings > Program messages**.
2. Choose **Import messages from a TR4W (D7) CFG file** and pick the old `.cfg`.
3. A grid shows each message the file holds and marks it **new**, **replaces** (a message you already have would change) or **same**. Tick the ones you want.
4. Confirm. CW and phone memories come across, and so do the other messages, such as the REPEAT S&P exchange and the QSL messages. Nothing else in the file is read into your settings. **Cancel** is the default button.

![The import grid for a 4.x CFG file, with each message marked new or replaces](../assets/dec-2026/import-messages-grid.png)

Opening an old `.cfg` as a contest no longer shows a warning for each function-key line. Those lines are not settings, and this import is the place for them. You can also import the messages from an earlier contest log (5.1.18).

A message that holds a character code of 128 or higher, such as a prosign, now survives closing and reopening the log. Messages that were already damaged cannot be recovered.

## Message commands

Use braces around a command. The editor upgrades recognized commands saved with the old control-character bookends. A leading `$` inside the braces directs a radio command to the inactive radio.

![List of commands dialog for inserting commands into a function-key message](<../assets/v5.1.0/Function Key Commands.png>)

In a contest that sends a signal report and location, insert `{ROVERQTH}` after the report.

![Program message editor with 5NN followed by the braced ROVERQTH command inserted from List of commands](../assets/v5.1.0/rover-macro.png)

| Message text | Effect |
| --- | --- |
| `{SPEED+}` | Increase CW speed. |
| `{ALT-D}` | Dupe check on radio 2. |
| `{SPAN=+}` / `{$SPAN=+}` | Widen the panadapter on the active or inactive radio, respectively. |
| `{ROVERCALL}` / `{ROVERQTH}` | Send the roving callsign or place. |
| `{SPOTME}` | [Request a self-spot](../operating/dxcluster.md#self-spot-from-the-run-frequency). |
| `PLS QSY {PASS B}` | Send a CW message with network station B's current frequency in kHz. A station name or band such as `{PASS 14000}` can also select a peer. |
| `{LASTPASSEDFREQ}` | Send the last frequency resolved by `{PASS …}`, for example `14025R5` for 14,025.5 kHz. |

If a required pass frequency cannot be resolved, TR4W displays the reason and skips sending the message. Check the radio and the [SO2R workflow](so2r.md) before testing a command that changes radio focus.

### Messages for two radios

These need [two radio mode](so2r.md). The active radio is the one you are working with; the inactive radio is the other one.

| Message text | Effect |
| --- | --- |
| `{INACTIVE}CQ \` | Call CQ on the inactive radio. The active radio stays active. |
| `{INACTIVE}{SAPMODE}\` | Send your call on the inactive radio and change to search and pounce. |
| `{INACTIVE}5NN #` | Send the exchange, or repeat it, on the inactive radio. |
| `{INACTIVE_SWAP}CQ \` | Call CQ on the inactive radio, and make that radio active when you answer a caller in CQ mode: type the call and press **Enter**. If the CQ is still going out, typing stops it and swaps. |
| `{SWAPRADIOS}` | Swap the active and the inactive radio. Nothing is sent. |
| `{SWAPRADIOS}{SAPMODE}\` | Swap, change to search and pounce, and send your call on the radio that is now active. |
| `{SWAPRADIOS}{CQMODE}CQ \` | Swap, change to CQ mode, and call CQ on the radio that is now active. |
| `{SWAPRADIOS}CQ TEST \` | Call CQ on the two radios in turn: each press swaps and calls. A swap ends an automatic CQ, so press the key for each call. |
| `{EXCHANGERADIOS}` | Trade the frequencies and modes of the two radios. The active radio stays active. Both radios must report their frequency. This one works without two radio mode. |

- `{INACTIVE}` and `{INACTIVE_SWAP}` go at the start, before any text. A command may stand on either side of them. The editor refuses a message with one of them after text.
- Commands run before any text is sent, wherever they stand in the message.
- With two radio mode off, a message for the inactive radio is not sent and its commands do not run; TR4W tells you where to turn the mode on. This differs from TR4W 4.x, which sent it on the active radio.
- The old codes `<01>` and `<02>` still work. TR4W writes them as `{INACTIVE}` and `{INACTIVE_SWAP}` when it loads the message, unless the longer word would not leave room for the whole message.
- Try each message at low power first, and check that the radio you mean is the one that transmits.

??? info "Source check"
    Earlier wiki SO2R tips and reference manual message concepts. Current chooser/editor: `uProgramMessageForm`, `uEditMessageForm` (`SaveToConfig`), and `uMessagesListForm`; expansions: `trdos/logsend.pas`; two-radio messages: `trdos/logsubs1.pas` (`SendCrypticMessage`, `SwapRadios`) and `uProcessCommand.scEXCHANGERADIOS`; stopping: `MainUnit.Escape_proc`. These examples have been checked against code, not transmitted on a radio.
