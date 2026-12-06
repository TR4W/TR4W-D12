# Get started with TR4W

TR4W 5.x logs contest contacts on Windows, macOS, Linux, and Raspberry Pi. Follow these steps to install it and make a first **practice** contact. Keep practice contacts in a separate log from any contest entry you will submit.

## 1. Download and install

Get the [latest TR4W release](https://github.com/TR4W/TR4W-D12/releases/latest). Choose the file for your computer:

| Computer | Download | First step |
| --- | --- | --- |
| 64-bit Windows | `tr4w_setup_<version>-x64.exe` | Run the installer, then open TR4W from the Start menu. |
| Apple Silicon Mac (M1 or later) | `tr4w-<version>-aarch64-darwin.pkg` | Run the installer, then open TR4W from Applications. |
| Intel Mac (macOS 15.7 or later) | `tr4w-<version>-x86_64-darwin.pkg` | Run the installer, then open TR4W from Applications. |
| Linux x86-64 | `TR4W-<version>-x86_64.AppImage` | Make it executable, then run it. It needs a recent distribution; see [Linux requirements](install.md#linux-requirements-and-troubleshooting). |
| Raspberry Pi with 64-bit Pi OS (Debian 13) | `tr4w-<version>-aarch64-linux.tar.gz` | Extract the archive and run `./tr4w` from the extracted directory. |

The Mac builds are separate downloads for Apple Silicon and Intel. The Raspberry Pi download is a tarball, not an AppImage. Check the files attached to the release before downloading; the available packages can change. See [detailed installation instructions](install.md) for other package formats and troubleshooting. For TR4W 4.x on Windows, use the [earlier downloads and manual](https://tr4w.net/).

## 2. Set up your station

On first launch, if no callsign has been saved, TR4W offers the **Setup Wizard** before opening a contest. Choose **Yes**. Enter your callsign and station details, including the grid square for your operating location. The wizard can also set up your radio, CW keyer, DX cluster, and other station equipment and services. Finish with **Create configuration**.

![Setup Wizard station page with callsign, first name, grid, and location fields](<../assets/v5.1.0/Wizard First Page.png>)

You can return to the wizard later from **Tools → Setup Wizard**. Before transmitting, test the [radio connection](../station/radio.md) and [CW sending method](../station/cw.md) at your station.

## 3. Create a practice contest

After the wizard closes, **Open configuration file or start a new contest** appears. Under **Start a new contest**, search for **CW Open** and select **CWOps CW Open**. Check the callsign supplied by the wizard, enter **MY NAME** as the name you will send, review the category fields, then choose **OK**.

![CW Open selected in the New Contest window, with callsign, name, and category fields](../assets/cwops/foreground/new-contest-bd4e9e64468c.png)

The title bar should show **CWOPEN** and your callsign. This practice log is a `.db` file that TR4W can reopen later.

## 4. Log and check one practice contact

The following rehearsal records a contact **without sending CW**. It uses sample data, not an on-air QSO:

1. In the callsign field, type `K6RB` and press **Ctrl+Enter**.
2. In the exchange field, type `1 ROB` and press **Ctrl+Enter** again.
3. Check the new log row for the callsign, received serial and name, UTC time, band, and mode. The outgoing serial should advance to 2.
4. Close TR4W normally, reopen the practice log, and confirm the contact is still there.

![Example practice log row showing the sample K6RB contact and received name ROB](../assets/cwops/foreground/practice-qso-98590acca005.png)

The screenshots are examples from earlier Windows builds; enter your own station details and check the current controls on your platform.

**Ctrl+Enter writes a real log entry even though it sends no CW.** Use it only in your practice log for this rehearsal. The [CW Open and CWT walkthrough](https://github.com/TR4W/TR4W-D12/blob/main/docs/TR4W-for-CWOPS.md) explains message setup, sending an exchange, and correcting a QSO; [Open your first contest](first-contest.md) covers the contest picker and station setup in more detail.
