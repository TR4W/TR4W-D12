# Connect a radio

Check the [radio support table](../reference/radios.md) for the driver's registered serial/network connections, discovery support, and setup defaults. For a TCI connection, also read [TCI connections](tci.md).

Open **Ctrl+J → Hardware → Radios**. Choose **Add...**, or select an existing radio and choose **Edit...**. The [setup wizard](../start/first-contest.md#complete-the-initial-station-setup) can open the editor too. Confirm **Name** and **Radio type** before entering connection details.

![Radios Preferences page with the radio library, Add and Edit buttons, and Radio 1 and Radio 2 assignments in the station profile](../assets/v5.1.0/preferences-radios.png)

=== "Serial CAT"

    1. Select the appropriate **Radio type** and open **Serial**.
    2. Choose the **Port** used by your radio's CAT interface.
    3. Match **Baud rate**, **Data bits**, **Parity**, and **Stop bits** to the radio's CAT settings.
    4. Set **CAT RTS** and **CAT DTR** according to the interface requirements.
    5. For an Icom radio, verify **CI-V address (hex)** against the radio's configuration.

=== "Network CAT"

    1. Select the appropriate **Radio type** and open **Network**.
    2. Enter **IP address** and **IP port** for the radio's control service.
    3. If discovery is available for that model, use **Discover** and select the radio in **Found**.
    4. Supply **User name** and **Password** if required by the radio's network service.
    5. Check the radio's own network-control configuration if the connection fails.

Choose **Save and close** to keep the configuration, or **Cancel** to discard the dialog changes.

## Build a station profile

Keep as many named radio, CW keyer and rotator definitions as you need in their libraries instead of re-entering connection details for each setup. A station profile recalls the Radio 1 and Radio 2 assignments and the CW output for each slot. Save separate profiles for the combinations you use, then activate the intended profile before operating. At most two radios are active in a profile; TR4W currently refuses two different WinKeyers in one profile. Rotators follow the antenna and band assignments, not the station profile. [Two-radio setup](so2r.md) · [CW keyers](cw.md) · [Rotators and antennas](#rotators-and-antennas)

## Network radios and software interfaces

- **Elecraft K4.** Discovery lists each address with its radio name. Choose the address reachable from your station when both Wi-Fi and Ethernet are connected.
- **Kenwood TS-890S and TS-990S.** Their direct network CAT drivers are available; verify the connection and keying with your own radio before operating.
- **Flex SmartSDR.** The direct Flex API connects over the network without a separate rig-control program. It checks the link every second and reconnects a link that has been silent for ten seconds.
- **FLRig.** Select **FLRig (XML-RPC)** as the network radio type and use the FLRig host and port, default `12345`. The native driver provides radio control. PTT by CAT is unconfirmed and CW requires a separate keying method.
- **DXLab Commander.** Select **DXLab Commander** to control a radio through that program, default TCP port `52002`. CW by CAT is implemented and still needs verification on a real rig. [TR4W's Commander-compatible endpoint for WSJT-X](wsjtx.md#radio-control-is-a-separate-connection) runs in the opposite direction.

A network-connected K4 can also supply the [spectrum and waterfall window](../operating/radio-windows.md#spectrum). A serial K4 does not supply its spectrum stream.

Verify PTT by CAT and CW on the intended radio before relying on either. TR4W reports when the selected driver is known to lack CAT PTT.

## Per-radio polling

In the newer radio editor, **FREQUENCY POLL RATE** is under **Advanced** for each radio. Set it for the selected radio rather than looking for a station-wide value. Check both configured radios after changing profiles or polling settings.

## Verify the connection

Tune the radio and check that TR4W follows its frequency. Then check a mode change. If either fails, confirm the selected model and transport settings before investigating other integrations.

| Symptom | First checks |
| --- | --- |
| Serial radio does not respond | Correct CAT port, matching serial parameters, and whether another application owns the port. |
| Network radio does not respond | Radio address, control-service port, credentials where required, and network reachability. |
| Discovery finds nothing | Discovery support for this model and whether the radio is reachable on the local network; try its known address. |
| Frequency works but CW does not | Keying configuration. CAT frequency control and CW output are separate checks. |

The form has separate **Keyer output port**, **Keyer RTS line**, and **Keyer DTR line** controls. Configure these for your keying interface; do not assume the CAT connection selects a keying method automatically.

??? info "Source check"
    Control names: `tr4w/src/ui/lcl/uRadioEditForm.lfm`. This page documents the configuration surface; it does not certify a particular radio/OS combination. The older [TCP/IP wiki guide](https://github.com/TR4W/TR4W/wiki/Connecting-TR4W-to-Radios-via-TCP-IP) has additional model context.
## Icom network recovery and band selection

After a rejected login, check the credentials in the radio configuration and save the correction. Saving reapplies the configuration to a running radio. Authentication failures are retried with a 60-second delay; repeated resets are not a substitute for waiting for recovery. A successful operational connection clears the prior authentication condition. If updates still do not resume, use **Reset Radio Ports** below.

Icom session renewal and keepalives now maintain the LAN connection. Band-up/down uses the radio's reported transmit bands where supported; a radio that cannot provide a band plan retains its fallback stepping behavior.

The current band model includes **1.25 m (222 MHz), 33 cm (902 MHz), and 23 cm (1296 MHz)**. Earlier builds could classify these as 70 cm, affecting logging, dupe checks, and scoring. Verify the band shown before logging; do not assume upgrading repairs contacts already stored under the wrong band. Compare suspect contacts with your station records before correcting or exporting them.

## Rotators and antennas

5.1.15 added an **Antennas** library and a rotator control window. In **Windows → Rotator**, choose a named rotator or the rotators assigned to the active band. Enter a heading, choose short or long path, use Park or Stop, or select one of eight presets. Rotor turning existed in 4.x; this window and its band-based selection are new in 5.1. TR4W can read a heading back from PSTRotator. Verify turns and Stop on your own hardware before relying on them.

![Preferences, Hardware, Antennas library](../assets/dec-2026/prefs-antennas.png)

![Rotator window with band presets](../assets/dec-2026/rotator-window.png)

## Reset Radio Ports

Use **Reset Radio Ports** when CAT frequency/mode updates have stopped after a USB interruption, a radio restart, or a lost network connection and the connection has not recovered. First check the radio power, cable or network, and configured device/address. A reset cannot fix a wrong serial device, baud rate, network address, or credentials.

Stop transmitting before resetting. The action reinitializes **both the active and inactive radio interfaces**: it stops old polling, disconnects, frees and recreates the radio objects, and reconnects using their configuration. It is not limited to serial ports despite its name.

Afterward, turn each radio's tuning knob and check that its panel follows; verify band, mode, and CW/PTT operation before resuming. If it still fails, inspect the [diagnostic log](../log/diagnostics.md) rather than repeatedly resetting. This action does not restore a log, reset the contest, or replace the separate WinKey configuration/reopen action.

Source: `MainUnit.ResetRadioPorts` calls `CheckAndInitializePorts_ForThisRadio` for both radios; `SetUpRadioInterface` owns interface teardown and recreation.
