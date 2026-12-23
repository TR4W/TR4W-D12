# Choose a CW sending method

TR4W's CW sending layer selects one active method for sending text. Radio CAT control, CW generation, PTT, and two-radio output routing are related but separate parts of station setup.

| Method | What generates the CW | What to check |
| --- | --- | --- |
| CW by CAT | The radio receives text through its supported control protocol and keys it | Model capability, connection, speed, buffering, and stop behavior. |
| WinKeyer | An external WinKeyer device | Correct keyer port, successful device connection, output routing, and speed control. |
| YCCC SO2R+ | The external YCCC device | Device connection, selected output, and SO2R configuration. |
| CPU/software keyer | TR4W supplies timed keying through the configured output | Output line configuration and platform timing support. |

The [radio reference](../reference/radios.md) identifies transport support, not a complete CW capability matrix. A network connection or native driver alone does not establish CW-by-CAT support.

## Selection precedence

The current selector chooses CW by CAT when active, otherwise an active WinKeyer, otherwise an active YCCC device, and finally the CPU keyer. Configuration and successful activation are not interchangeable: a WinKeyer that never opens is not the active device.

Avoid configuring several methods and assuming they send together. The code reports conflicts because CW-by-CAT can take precedence over a hardware keyer for the active radio.

## Configure and test

1. Select the intended method for your radio and platform.
2. For an external keyer, open **Ctrl+J → Hardware → CW keyers** and add or edit the device. For a WinKeyer, choose **WINKEYER** for **Keyer type** and select the connected device's **Port**.
3. For software keying, review the radio's separate keyer-output and RTS/DTR controls. CAT port settings alone do not configure those lines.
4. Review the function-key text with **Alt+P** before sending it. Use **Alt+S** to review CW speed.
5. With an appropriate station test setup, check a short message, a longer buffered message, speed changes, and cancellation with **Esc**.
6. In a two-radio station, verify which output keys and that switching radios does not leave an earlier message transmitting.

![CW keying device editor showing the selected WinKeyer port, keyer mode, sidetone, timing, and paddle options](../assets/v5.1.0/WinKeyer.png)

The CAT path has a specific sole-transmitter interlock because two radios have independent CW buffers. Hardware keyers route a shared keying engine to an output; their switching behavior is different. Test both routing and message cancellation with the actual station hardware.

## Read the CW indicator

The CW cell in the main window shows how CW is actually being sent right now, so you can see a problem before you call CQ.

| Shows | Meaning |
| --- | --- |
| **WK** and a version number | A WinKeyer is active. |
| **DTR** or **RTS** | The computer keyer is active on that serial-port line. |
| **CAT** | The radio sends the CW itself, by CAT. |
| **CW: none** (dimmed) | Nothing can key at the moment. |
| **DTR** or **RTS** in grey | A keyer port is configured, but TR4W cannot reach it (5.1.20). Check the cable, the port name and whether another program holds the port. |

CPU keying on DTR or RTS can share the serial port that carries CAT, for example on an Elecraft K4. Since 5.1.18 the dots and spaces stay even while the radio is polled on that port. A **CW TIMING LOG** setting records each element's timing if you need to investigate.

![Main window with the CW indicator at the lower right reading CW: none](../assets/dec-2026/main-cw-indicator.png)

Weight and Farnsworth changes made in Preferences take effect when you save (5.1.20). The **CT Spacing** setting (**Preferences > CW Settings > Speed and characters**) gives the CPU keyer the shorter 6-dit word space that WinKeyer calls CT spacing. The standard 7-dit space stays the default.

![Preferences, CW Settings, with the CT spacing option highlighted](../assets/dec-2026/prefs-ct-spacing.png)

## Platform limits

Keying from the computer's DTR line has been tested on Windows, Linux and macOS. On a Mac it currently runs slightly slow: a setting of 35 WPM is sent at about 32. A WinKeyer or CW by CAT is not affected, because the device or radio does the timing. Printer-port (LPT) keying from older manuals no longer exists on any of them. If keying sounds uneven, turn on **Record CW element timing** in Preferences, send a CQ, and include the file it writes with your report.

## Related settings and evidence

Start with [CODE SPEED](../reference/commands/a-d.md#code-speed), [ALL CW MESSAGES CHAINABLE](../reference/commands/a-d.md#all-cw-messages-chainable), and [WEIGHT](../reference/commands/t-z.md#weight); inherited help remains labeled in that reference.

??? info "Source check"
    Selection and conflict handling: `uCWKeyerBase.pas`. Implementations: `uCWKeyerCAT.pas`, `uCWKeyerWinKey.pas`, `uCWKeyerYCCC.pas`, and `uCWKeyerCPU.pas`. UI: `ui/lcl/uKeyerEditForm.lfm`. The factory design (`docs/CW_Keyer_Factory_Plan.md`) provides historical rationale; its older output descriptions are not proof of current platform support. No on-air keying tests were run for this guide.
