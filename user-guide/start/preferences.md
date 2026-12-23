# Find and save settings

Open **Preferences** with **Ctrl+J**. Use the search box to find a setting by name, or choose a task in the tree.

The old **More settings** placeholder has been removed. Settings now belong to their relevant task pages. Search is the quickest route when a setting has moved.

## Save changes

**Save** writes changes and keeps Preferences open. **Save and close** writes them and closes the window. **Cancel** discards pending changes. Nothing you change takes effect until you save, and after **Cancel** everything is as it was. The exceptions have a button of their own: **Add** and **Remove** in the special calls list, and the band plan editor. Check each setting's help and restart notice: most changes apply when you save; some need a restart.

For [external loggers](../station/external-loggers.md), saving applies enable/disable and ordering immediately. New logger definitions and changed connections need a restart. For radios, **FREQUENCY POLL RATE** is now in that radio's **Advanced** settings, so configure each radio separately.

Passwords and API keys use the operating system's credential store. A settings-file backup alone does not move these secrets to another machine.

## Contest pages and station defaults

Contest settings include **QSO settings**, **Modes**, **Initial exchange**, **Multiplier data**, **Quick QSL**, **QTC**, **Contest rules**, and **Cabrillo headings**. The initial-exchange and call-history filename controls have browse buttons.

The **Station** page shows the open contest's values when it defines its own. When you change such a value, choose **Station default only** or **Also this contest**. Review any separate offer to correct older QSOs. Individual contacts retain the station facts sent when they were logged.

![Station Preferences page showing station information, contest exchange fields, and the remembered callsign for New Contest](../assets/v5.1.0/preferences-station.png)

Hover over a control for help or search the [command reference](../reference/commands/index.md) by its configuration name.
