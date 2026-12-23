# Keyboard essentials

Learn a small set of commands in a practice contest before adding more. These bindings are taken from the current accelerator table, rather than the older shortcut inventory.

## Settings and log review

| Keys | Action |
| --- | --- |
| **Ctrl+J** | Open settings. |
| **Ctrl+L** | View / Edit log. |
| **Alt+L** | Search log. |
| **Ctrl+N** | Add a note. |
| **Ctrl+R** | Recall last entry. |
| **Alt+F** | Make a local log snapshot and, if configured, queue an external backup copy. |

[Check the backup result](../log/backup.md) after Alt+F. An external destination is optional; check background-copy completion separately.

## Operating tools

| Keys | Action |
| --- | --- |
| **Alt+D** | Dupe check. |
| **Alt+P** | Open Fkeys. |
| **Alt+S** | CW speed. |
| **Alt+K** | In CW mode, turn CW sending off or on. In Phone, Digital and FM modes, turn the voice keyer (DVK) off or on instead. The menu item reads **Toggle CW** or **Toggle Voice Keyer** to match the current mode. |
| **Ctrl+U** | View packet spots. |
| **Ctrl+Y** | Refresh band map. |
| **Ctrl+O** | Switch back to the previous operator; if there is none yet, open operator sign-in. |
| **Ctrl+T** | Repeat the saved POTA park exchange for another callsign. |
| **Ctrl+Enter** | Log QSO without CW. |

Ctrl+Enter is a logging action: check the call and exchange before using it. Function-key messages depend on your configuration; review their contents before transmitting.

The function-key commands `TOGGLECW` and `CWENABLETOGGLE` behave the same way as Alt+K: they toggle CW in CW mode and the voice keyer in any other mode. The call-window commands `CWON` and `CWOFF` act on CW only, whatever the mode.

## Run a call-window command

Choose **Tools → Commands**, or type the complete command in the callsign field and press **Enter**. A recognized typed command clears the call field. Choosing the same action from the menu leaves any call you were entering in place.

| Task | Commands |
| --- | --- |
| Export or report | `ADIF`, `CAB` (Cabrillo), `SUM` (summary sheet) |
| Log and operate | `NOTE`, `OPON` (operator sign-in), `ROVER`, `CWON`, `CWOFF` |
| Send over UDP | `SCORE` (score), `UDP` (whole log) |
| Query the DX cluster | `WCY` (`SH/WCY`), `WWV` (`SH/WWV`) |
| Open a tool or exit | `PREF`, `COL` (colors), `CMD` (Windows command prompt), `EXIT` |

The [Rover example](contests.md#operate-as-a-rover) shows a dialog opened by a call-window command. Use the [message command syntax](../station/cw-messages.md#message-commands) when programming function keys.

## Focus and menu shortcuts

Menus now display assigned shortcuts in a separate column. In the main QSO-entry window, **Ctrl+A** opens keyboard CW; do not assume it selects all callsign text. **Ctrl+C**, **Ctrl+V**, and **Ctrl+A** perform normal copy, paste, and select-all operations in focused text controls, including the cluster console and dialogs. Their effect depends on which window has focus.

**Alt+-** toggles autosend. **PgUp**, **PgDn**, **Pause**, and **Ins** can reach the operating actions from tool windows. The band map, log, and cluster console retain their own PgUp/PgDn paging behavior. Practice these actions with transmission disabled before relying on them during a contest.

## If a shortcut does not work

Return focus to the main operating window and check the matching menu item. A dialog, text field, desktop shortcut, or keyboard layout may affect delivery of the key combination. Record the operating system, active window, and exact combination when reporting a mismatch.

!!! note "A focused reference"
    This is a selected list, not a complete keyboard specification. Context-sensitive entry keys and programmable messages require a separate operating walkthrough. The April inventory's “Ctrl+T is free” entry is superseded by the current POTA binding.

??? info "Source check"
    `tr4w/src/uAccelerators.pas` defines the displayed combinations and installed menu accelerators. Action labels and dispatch were checked in `uMenu.pas`, `uTR4WStrings.pas`, and `MainUnit.pas`. Actual delivery on each supported desktop has not been tested for this guide.
