# Connect TR4W to the WinKey test peer

TR4W's WinKey driver opens a **serial port at 1200 baud, 8 data bits, no
parity, one stop bit** (`uWinKey.wkOpenPort`). It has no WinKey TCP setting.
The peer offers a serial endpoint directly, or raw binary TCP for an external
serial bridge. The peer never keys a transmitter.

## Windows, including the GUI test VM

1. Provide a virtual COM pair on the test machine. For example, if COM30 and
   COM31 are free, make them the two ends of one pair. Installing or choosing
   a virtual-port driver is a separate machine setup step; this repository does
   not provide one. Do not use a COM number already assigned to hardware.
2. Install `pyserial` in the Python environment that runs the peer:
   `python -m pip install pyserial`.
3. From the TR4W repository root, start the peer on **one** end:

   ```powershell
   python tools/winkey_peer/serial_peer.py --serial COM31
   ```

4. In an isolated TR4W profile, add a `WINKEYER` CW keying device on the
   **other** end, COM30. Select a specific sidetone frequency, such as 800 Hz;
   do not leave it at "Keyer's own setting." Select that device as the active
   profile's CW output, then activate the profile.
5. Verify that TR4W reports `WK3 v31` and that `tr4w.log` records a successful
   WinKey open (`Created WK thread`). If it reports a failed echo or an
   unsupported command, keep the peer's stderr and TR4W's log as evidence.

The example COM numbers are illustrative. The GUI test VM has not been checked
for a virtual COM driver or a free pair. Do not run this beside a GUI suite that
is already using the VM.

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

## Raw TCP option

`python tools/winkey_peer/wk3_peer.py` listens on `127.0.0.1:8088`. An external
binary serial-to-TCP bridge can connect a virtual port to that socket. TR4W
still uses the virtual serial port. The bridge must forward bytes unchanged;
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

Windows still needs a virtual COM pair, with the peer on one end and TR4W on
the other. `serial_peer.py --serial` is the smallest Windows route; it avoids
adding a separate TCP bridge process. No bridge or virtual-port driver is
bundled here.

## If the GUI VM cannot provide a virtual COM pair

A test-only TCP transport can be added at `uWinKey`'s port boundary. Keep the
existing serial implementation as the production path and select the TCP path
only through an explicit test setting in a disposable configuration. The
small interface needs the operations `uWinKey` actually uses: open, close,
byte reads/writes, read timeout, name, open/present state and diagnostics.
Do not make `tcp://...` look like a serial port in the global port enumerator:
that would change radio, rotator and other serial-device behavior too.

`TSerialPort` cannot simply be subclassed for this: its open, close and byte
read/write methods are not virtual. A narrow adapter in `uWinKey` is required.
Such a route would test TR4W's WinKey handshake, parser, configuration and
session recovery against the peer, but it would bypass the OS serial driver,
COM enumeration and USB removal. Keep physical tests for those layers.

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
