# Connect TR4W to the WinKey test peer

TR4W's WinKey driver opens a **serial port at 1200 baud, 8 data bits, no
parity, one stop bit** (`uWinKey.wkOpenPort`), or, when started with
`--winkeyer-test-port`, a TCP connection to a peer on the same computer.
The peer offers a serial endpoint directly, or raw binary TCP. The peer never keys a transmitter.

## Windows, including the GUI test VM

TR4W connects its WinKeyer to the peer over TCP when it is started with
`--winkeyer-test-port <number>`. No virtual COM driver and no `pyserial` are
needed. The switch is for the command line only; it is never saved, and it
always means this computer (`127.0.0.1`).

1. From the TR4W repository root, start the peer:

   ```powershell
   python tools/winkey_peer/wk3_peer.py --record wk.jsonl
   ```

2. Prepare a disposable settings file with a `WINKEYER` keyer. Give it a port
   that does **not** exist on the machine, such as COM250: TR4W still needs a
   port name and shows it, but does not open it. Select a specific sidetone
   frequency, such as 800 Hz, and make the keyer the active profile's CW output.
3. Start TR4W:

   ```powershell
   tr4w_fpc.exe --settings C:\test\tr4w.json --winkeyer-test-port 8088
   ```

4. Verify that TR4W reports `WK3 v31` and that `tr4w.log` has
   `[WinKey] --winkeyer-test-port in force` and `Created WK thread`.

A value that is not a port number is refused, and the real port is not opened
instead. Stopping the peer looks to TR4W like an unplugged adapter: the CW box
goes gray, and TR4W connects again by itself when the peer is back. The switch
works on Linux and macOS too, but the PTY below also tests TR4W's serial code.

A virtual COM pair still works (`serial_peer.py --serial`, with `pyserial`), for
a machine that has the driver. Never use a COM number that belongs to hardware.

## Linux or macOS

Start the peer from the repository root:

```sh
python3 tools/winkey_peer/serial_peer.py --pty
```

It prints a path such as `/dev/pts/5`. Put that **exact path** in a disposable
TR4W configuration's WinKeyer `port` field, select a specific sidetone, and
select the keyer as the active profile's CW output. Keep the peer running while
TR4W opens the port.

The Linux and macOS port pickers enumerate physical serial devices, so a PTY
will not appear as a new choice. A saved path is retained in the keyer editor
even when it is absent from that list (`SelectStoredPort`). Prepare the test
configuration before starting TR4W; do not edit an operator's live settings.
This PTY route has not yet been run against TR4W on either platform.

## Raw TCP through a serial bridge

`python tools/winkey_peer/wk3_peer.py` listens on `127.0.0.1:8088`. An external
binary serial-to-TCP bridge can connect a virtual port to that socket. TR4W
then uses the virtual serial port. The bridge must forward bytes unchanged;
Telnet option negotiation would corrupt WinKey commands, which include zero
bytes.

On Linux, `socat` can provide the bridge without changing TR4W:

```sh
python3 tools/winkey_peer/wk3_peer.py
# In a second terminal, after the peer says it is listening:
socat -d -d PTY,link=/tmp/tr4w-wk,rawer,wait-slave TCP4:127.0.0.1:8088
```

Store `/tmp/tr4w-wk` as the WinKeyer's port in the disposable TR4W settings,
with a specific sidetone and the keyer selected as the profile's CW output.
The port picker will not discover this PTY; it retains a stored path. Keep
both processes running while TR4W connects. This command follows `socat`'s
documented PTY and TCP address forms, but has not yet been run with TR4W.
`wait-slave` is documented as tested on Linux, not macOS; use the direct PTY
mode above on macOS until its bridge behavior is checked there.

No bridge or virtual-port driver is bundled here.

## How the test port works in TR4W

`uWinKeyerTestPort.TWinKeyerTestPort` descends from `TSerialPort` and replaces
its open, close, reads and writes with a TCP connection. `uWinKey.wkOpenPort`
asks `NewWinKeyerPort` for one or the other; everything after that is the code
a real keyer goes through: handshake, parser, configuration, the lost port and
the reconnect. Radios, rotators, the CPU keyer and the list of ports never see
it. It bypasses the operating system's serial driver, COM enumeration and USB
removal: those still need the hardware.

## Test scope

The observed replies are pinned to genuine K1EL WK3.1 probe logs. The peer
consumes TR4W's setup commands but does not validate their effects. It reports
version 31, and it intentionally rejects EEPROM dump `00 0c` because no
genuine dump was captured. This is why a specific sidetone is required. It
does not simulate sending text, CW timing, paddle input, or USB removal. It
cannot close issue 565's physical unplug/reconnect tests.

Run the peer's local checks with:

```powershell
python -m unittest discover -s tools/winkey_peer -p test_*.py
```
