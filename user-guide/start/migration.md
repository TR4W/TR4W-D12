# Moving from 4.x

The 5.x contest picker works with database logs. Some instructions in the older manual refer to files and storage that have since changed.

Treat station and contest migration as separate tasks: [convert station INI settings to JSON](ini-to-json.md), then [import and verify contact data](../log/import.md). Neither step alone confirms that your messages and contest-specific configuration are correct.

## Upgrade an existing 5.x database

TR4W 5.1.0 opens contest logs at **schema 13**. On first open it verifies a backup of an older database before upgrading it. An earlier TR4W build that supports only an earlier schema will refuse the upgraded database. Keep the [pre-upgrade snapshot](../log/backup.md#snapshot-files) and use a copy of that snapshot if you need to reopen the contest in the earlier build. **Multi-op stations** also need to [upgrade the server and clients together](../station/network.md).

## Version 5.1.18 changes the log format and the network protocol

**Log format 17 and multi-op protocol 9 arrived in 5.1.18.** A log opened in 5.1.18 or later can no longer be opened by 5.1.16 or earlier, and 5.1.17 had already moved the log to format 15. On a multi-op network, every station and the server must run the same release. Back up any log you may want to open in an older version before you open it here.

## Try an older contest on a copy

1. Close the old TR4W instance and copy the entire contest folder to a separate test location.
2. Start TR4W 5.x and use **Browse...** in the opening dialog to select the copied legacy configuration.
3. Allow the program to open the contest, then check the calls, exchanges, number of contacts, and contest selection.
4. Close and reopen the migrated contest and check it again.
5. Keep the original folder until you have compared an export from the migrated log with your original records.

The picker lists a legacy `.CFG` only when its matching `.db` is absent. Its implementation explains that opening a legacy contest builds the database from the binary log on first open; once the database exists, the picker avoids listing both entries.

!!! warning "Migration is not a backup"
    Work on the copied folder during this evaluation. This prototype has not tested round-trip compatibility or recovery of a live contest database. For subsequent backups of an open 5.x log, use the [verified backup procedure](../log/backup.md).

## Settings also changed

Do not assume that an old instruction to edit `tr4w.ini` describes the current settings store. The current code has a typed settings model and the Linux notes identify `~/.config/tr4w/tr4w.json` as the settings file. Prefer the program's settings controls while evaluating the migrated copy.

??? info "Source check"
    `tr4w/src/ui/lcl/uNewContestForm.pas` (`PopulateFiles`), `tr4w/src/uSettingsModel.pas`, and `docs/INSTALL_LINUX.md`. Full migration, backup, and recovery procedures remain review tasks.
