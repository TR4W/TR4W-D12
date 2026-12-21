# Files and folders

The **contest log** contains your contacts. The **diagnostic log**, `tr4w.log`, records program activity and errors. They are different files with different purposes.

## Default locations

`~` means your home directory. On Windows, “working folder” means the process's current directory, normally established by its shortcut or launch command; it is not always the executable's folder.

| File group | Windows under Program Files | Windows in a writable folder | macOS | Linux |
| --- | --- | --- | --- | --- |
| Station settings | `%APPDATA%\TR4W\settings\tr4w.json` | `working folder/settings/tr4w.json` | `~/Library/Application Support/TR4W/tr4w.json` | `~/.config/tr4w/tr4w.json` |
| Diagnostic log | `%APPDATA%\TR4W\tr4w.log` | `working folder/tr4w.log` | `~/Library/Logs/TR4W/tr4w.log` | `~/.local/state/tr4w/tr4w.log` |
| Default contest root | `%APPDATA%\TR4W\` | Working folder | `~/tr4w/` | `~/tr4w/` |
| Contest logs | `databases` in the contest root | the same | the same | the same |
| ADIF, Cabrillo and other exports | `exports` in the contest root | the same | the same | the same |
| Reports | `reports` in the contest root | the same | the same | the same |
| Shipped reference data | Working folder | Working folder | `TR4W.app/Contents/Resources/` | `/usr/share/tr4w/`, with fallback beside the binary |
| Downloaded CTY/TRMASTER/POTA data | Settings directory | Settings directory | Settings directory | Settings directory |

TR4W 5.1.0 also uses the per-user location when a Windows working folder elsewhere refuses writes. It reports the redirect at startup. If you launch from a custom shortcut, check its **Start in** folder and the reported paths.

On Linux, `XDG_CONFIG_HOME` and `XDG_STATE_HOME` override the `.config` and `.local/state` bases. A `--settings <path>` launch option selects a different settings file and also relocates downloaded data beside that file. Opening a contest elsewhere does not imply that the station settings moved with it.

## Where logs, exports and reports go

A new contest's log goes in the **databases** folder of the contest root. An export goes in **exports** and a report in **reports**. TR4W makes each folder the first time it needs it.

Nothing moves by itself. A log made by an earlier version stays in the contest root, is still listed in the Open window, and opens as before. Its new exports and reports go in the new folders. If you open a log from any other folder, its exports and reports are written beside it.

To tidy up, choose **File → Move Older Logs...**. TR4W lists the logs it would move from the contest root to **databases**, and any it cannot move with the reason, and asks before it moves anything. It never replaces a file and never moves the open log or a log that was not closed properly. Old exports and reports are left where they are.

Local log snapshots are stored in a **backup** subfolder of the writable settings directory. **BACKUP DESTINATION** adds an optional background copy. See [Back up your log](../log/backup.md). Passwords and API keys in the OS credential store are separate from the settings file.

## Example directory trees

These examples use `practice.db` as an illustrative contest filename. You can open a contest elsewhere; these show the default roots. Downloaded files appear after you obtain them, and SQLite companion files need not always be present.

=== "Windows"

    Example working folder: `C:\TR4W`.

    ```text
    C:\TR4W\
    ├── settings\
    │   ├── tr4w.json
    │   ├── CTY.DAT          downloaded country data
    │   ├── TRMASTER.DTA     downloaded callsign data
    │   └── pota_parks.csv   downloaded park data
    ├── dom\                shipped domestic multiplier definitions
    ├── CTY.DAT              shipped fallback, if packaged
    ├── TRMASTER.DTA         shipped fallback, if packaged
    ├── databases\
    │   ├── practice.db      contest database
    │   ├── practice.db-wal  SQLite companion, when present
    │   └── practice.db-shm  SQLite companion, when present
    ├── exports\             ADIF, Cabrillo and other exports
    ├── reports\             reports
    └── tr4w.log             diagnostic log
    ```

=== "macOS"

    ```text
    ~/tr4w/
    ├── databases/
    │   ├── practice.db
    │   ├── practice.db-wal  when present
    │   └── practice.db-shm  when present
    ├── exports/
    └── reports/
    ~/Library/Application Support/TR4W/
    ├── tr4w.json
    ├── CTY.DAT
    ├── TRMASTER.DTA
    └── pota_parks.csv
    ~/Library/Logs/TR4W/
    └── tr4w.log
    /Applications/TR4W.app/Contents/Resources/
    ├── dom/
    └── ...                 shipped reference data
    ```

=== "Linux"

    ```text
    ~/tr4w/
    ├── databases/
    │   ├── practice.db
    │   ├── practice.db-wal  when present
    │   └── practice.db-shm  when present
    ├── exports/
    └── reports/
    ~/.config/tr4w/
    ├── tr4w.json
    ├── CTY.DAT
    ├── TRMASTER.DTA
    └── pota_parks.csv
    ~/.local/state/tr4w/
    └── tr4w.log
    /usr/share/tr4w/         or data beside the unpacked binary
    ├── dom/
    └── ...                 shipped reference data
    ```

Use **Preferences → Logging → Open log file** to locate the active diagnostic log instead of guessing which installation produced it. See [Diagnostic logging](../log/diagnostics.md) for DEBUG/TRACE settings and subsystem traces.

## A read-only settings file

If `tr4w.json` is read-only, TR4W says so at start-up and offers to make it writable, instead of failing on the first save (5.1.17). Dialogs are also kept on the screen (5.1.18), and a message box no longer hides behind the main window (5.1.20). Opening a log in a text editor no longer leaves a radio's COM port held open (5.1.20).

## File types

| File | Purpose |
| --- | --- |
| Contest `.db` | SQLite contest database: contacts and contest-associated data. |
| `.db-wal`, `.db-shm` | SQLite companion files that can exist while a database is in use. Do not discard them while copying or recovering a live database. |
| `tr4w.json` | Station configuration. Use Preferences or the migration tool rather than assuming an older INI edit applies. |
| Legacy `.CFG` / `.TRW` | Earlier configuration and binary log formats; preserve originals during migration. |
| `.ADI` | ADIF export for transferring contacts. |
| Cabrillo `.LOG` | Contest submission output; distinct from the diagnostic `tr4w.log`. |
| `.DOM` | Domestic-multiplier definitions used by the contest. Shipped sets live in the data root's `dom` directory. |
| `CTY.DAT` | Country/prefix information. |
| `TRMASTER.DTA` | Callsign/Super Check Partial reference data. |
| `pota_parks.csv` | POTA park-reference and name lookup. |

## DOM files and contest-specific data

The [DOMESTIC FILENAME](../reference/commands/a-d.md#domestic-filename) setting identifies the domestic multiplier file. Contest definitions can select their own data, and DOM files can include other definitions from the shipped DOM directory. Preserve custom DOM files with the contest archive and record which version you used.

Do not move a working setup's custom data merely to match a generic table. The configured filename and the program's diagnostic messages are the authority for a particular contest.

## Download precedence

For data using the preferred-data resolver, the downloaded copy beside the active settings file wins over the shipped copy. This lets the application update data without modifying a signed macOS bundle or a read-only Linux package. A newer application package can still use an older downloaded override until you update that override.

For a live contest backup, use [TR4W's snapshot procedure](../log/backup.md). For an archive, close the application and preserve the contest files, relevant settings, and custom reference data.

??? info "Source check"
    Paths and precedence: uAppPaths.pas (`tr4w/src/uAppPaths.pas`). DOM handling: `trdos/logdom.pas`. Export names: `trdos/postunit.pas` and the corpus README. The Linux installation document's older “beside the binary” contest location is superseded by `DatabasesDir`. Moving older logs: `src/domain/uLogMove.pas`.
