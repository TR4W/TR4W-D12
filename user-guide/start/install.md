# Install TR4W

Choose the package for your operating system and CPU from the [TR4W-D12 releases](https://github.com/TR4W/TR4W-D12/releases). This guide covers 5.1.0. Check the asset name and read the notes supplied with your chosen release.

TR4W runs natively on Windows, macOS, and Linux. Start at the [TR4W website](https://tr4w.net/) or the project's release channel and select the intended version; these pages document 5.x.

=== "Windows"

    1. Obtain `tr4w_setup_<version>-x64.exe` or the corresponding complete preview package from the project's release channel. Current 5.x Windows builds require 64-bit Windows. Use 4.x on a 32-bit Windows system.
    2. Close TR4W before replacing an existing installation. Preserve your contest files and settings.
    3. Run the installer, or extract the complete preview package into a writable location according to its supplied instructions. Keep required libraries and data with the application.
    4. When moving from 4.x, run the [INI-to-JSON converter](ini-to-json.md) before the first normal launch.
    5. Launch using the installed shortcut. A Program Files installation keeps [writable files](files.md) under `%APPDATA%\TR4W`. The Start menu's **Release notes** shortcut opens the notes included with the installer.

=== "Linux"

    Native preview packages include a tarball and an AppImage. Choose the package compatible with your system using the requirements below.

    ## Linux requirements and troubleshooting

    These requirements describe the preview packages reviewed for this guide. Check the requirements supplied with a newer package rather than assuming its build dependencies are identical.

    | Component | Tarball | Reviewed AppImage |
    | --- | --- | --- |
    | glibc | 2.34 or newer | 2.38 or newer, because bundled libraries require newer symbols |
    | GTK2 | Install the distribution's GTK2 runtime | Bundled |
    | SQLite | Requires `libsqlite3.so.0` | Bundled |
    | OpenSSL | Needed for TLS connections, online updates, and score posting | Bundled |
    | Hamlib | Included. The `.tar.gz` also needs the system's libusb (`libusb-1.0-0`) | Included, with libusb. The Hamlib copy in both needs glibc 2.38 |

    Run `ldd --version` in a terminal to check glibc. An error such as `GLIBC_2.34 not found` means the tarball needs a newer runtime than the system provides. An AppImage does not eliminate the glibc requirement. Do not replace the operating system's C library manually to launch TR4W; use a compatible package or OS.

    For the tarball, install runtime libraries through your distribution's package manager. Debian-family package names include `libgtk2.0-0` or `libgtk2.0-0t64`, `libsqlite3-0`, the OpenSSL runtime matching the release, and `libusb-1.0-0`. Fedora uses `gtk2`, `sqlite-libs`, `openssl-libs`, and `libusb1`; Arch uses `gtk2`, `sqlite`, `openssl`, and `libusb`. Package availability and exact names depend on the distribution release. The `sqlite3` command-line tool alone is not a substitute for the SQLite shared library, and TR4W does not require the SQLite development package.

    For an AppImage, make the actual downloaded file executable with `chmod +x` and launch it. If FUSE mounting fails, add `--appimage-extract-and-run` to that launch command. Keep the full tarball contents together when using the tarball, then run `./tr4w` from the extracted directory.

    Hamlib ships with both Linux packages; a Hamlib load failure matters only if you selected a Hamlib-backed radio, because native TR4W radio drivers do not require it. Check the [radio support table](../reference/radios.md) before installing an optional backend. Windows DLL plug-ins cannot be assumed to work on Linux, and [CPU-generated CW has platform limitations](../station/cw.md).

    Both package formats use the same [operator file locations](files.md): contest databases default to `~/tr4w`, with settings and diagnostic logs in their separate user directories. Nothing should be stored inside an AppImage. For startup problems, record the distribution/version, package filename, exact error, glibc version, and the [diagnostic log](../log/diagnostics.md) if one was created.

=== "macOS"

    TR4W runs natively on macOS. The [5.0.26 release](https://github.com/TR4W/TR4W-D12/releases/tag/v5.0.26) provides signed and Apple-notarized downloads for **Apple Silicon** (`aarch64-darwin`). These are not Intel Mac packages.

    | Download | How to install | Includes multi-op server? |
    | --- | --- | --- |
    | `.pkg` — installer | Double-click the package and follow Installer. It installs `TR4W.app` in `/Applications`. | No |
    | `.dmg` — disk image | Open the image and drag `TR4W.app` to Applications, then eject the image. | Yes, `tr4wserver` is beside the app in the image. |
    | `.tar.gz` — archive | Extract the archive, keep the app bundle intact, and copy it to Applications. | Yes, beside the app in the extracted payload. |

    For a normal desktop installation, download the Apple Silicon `.pkg` for the version you intend to run. Close any running TR4W instance before installing an update, complete Installer, then open **Applications → TR4W** and confirm the version. Station setup, including callsign and grid, happens in TR4W after installation.

    All three formats carry the same application build. Choose the disk image or archive if this Mac must also run the [multi-op server](../station/network.md); the installer alone does not install it. Installing the app does not start a server automatically.

    The `.dSYM.zip` archives and `symbols-…txt` manifest are diagnostic aids for alpha/beta testing, not installers or runtime dependencies. You do not need them to run TR4W. See [crash reporting](../log/diagnostics.md#report-a-crash).

    The published packages have stapled notarization tickets. Normal installation does not require removing quarantine attributes or disabling Gatekeeper.

    Keep contest files and downloaded updates outside the bundle. The application writes operator files under your home directory. If macOS rejects a package, retain the exact message and request a correctly packaged build; this guide does not require disabling system protections.

## First-launch checks

Confirm the version, [language](../station/language.md), callsign, and writable [file locations](files.md). Enter your station's **Maidenhead grid locator** when prompted during initial setup; see [initial station setup](first-contest.md#complete-the-initial-station-setup). Create a practice contest, save and reopen a contact, and test [backups](../log/backup.md). Then check the radio, keying method, and integrations individually.

Keep the previous working installation and its files until the new setup has passed your station's checks. Platform support remains a release-specific statement, especially for CW timing and external hardware.

## Build-source references

Windows/build documentation (`tr4w/docs/BUILD.md`) · macOS build wrapper and caveats (`tr4w/build/build-mac.sh`) · Unix packaging implementation (`tr4w/build/build-unix.sh`)

These installation paths have not been exercised on all three platforms for this documentation update.
