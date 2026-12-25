# WinKey test peer

For TR4W connection steps, see [CONNECTING.md](CONNECTING.md).

`wk3_peer.py` is a narrow binary TCP peer for TR4W's serial-port tests. It
listens on loopback port 8088 and never keys a radio. It is not a WinKeyer
implementation or a substitute for testing a physical device.

Its observed replies are pinned to the raw K1EL WK3.1 logs in VUKEYER's
`docs/k1el-probe-2026-09-13/` (probes 1, 2 and 6) in the
`vu2cpl/vukeyer` repository. The recorded device returned
version `1f`, idle status `c0`, pot step `88`, and specific WK1/WK2 key-immediate
status sequences. The test can set the simulated pot step; no other pot or CW
timing behavior has been inferred from those recordings.

The peer consumes TR4W setup commands so handshake tests can reach the reader.
Those commands are not independently validated by this peer. It rejects every
other command and closes the connection, making coverage gaps visible. The
Calibrate command's one argument is based on VUKEYER's recorded RUMlogNG
session, not a direct K1EL probe.

Run `python -m unittest discover -s tools/winkey_peer -p test_*.py` from the
repository root. Start the server with `python tools/winkey_peer/wk3_peer.py
--record <path>`. The JSONL record stores the exact bytes in each TCP read and
reply; TCP read boundaries are not protocol boundaries.

TR4W opens a serial port. `serial_peer.py --pty` creates a PTY on Linux or
macOS; the port picker will not list it, so a disposable test configuration
must hold its path. On Windows, a virtual COM pair is required; the peer runs
on one half and TR4W opens the other. The raw TCP mode needs an external
binary serial bridge. Connection details and limits are in CONNECTING.md.

Explicitly select a sidetone in TR4W when testing with this peer: TR4W requests
an EEPROM dump from WK3 when it must read the keyer's own sidetone, and no
genuine dump is in the probe set.
Physical unplug/reconnect and WK3 EEPROM behavior remain hardware tests. A
virtual port closing cannot prove that the OS removed a USB device node or COM
port. Restart the peer between sessions if the virtual serial link stays open:
the peer cannot observe TR4W closing only its half of a virtual pair.
