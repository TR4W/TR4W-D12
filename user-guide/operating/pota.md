# Work POTA as an activator or hunter

Select **POTA** when [starting your contest](../start/first-contest.md). Use a practice log first to check park entry and exported fields. An activator can export one ADIF file for an activation, including a multi-park activation.

## Set your own park

Your parks belong to the log, not to the station. When you start a new POTA log, tick **Activator** and add your park, for example `US-0663`, or several parks for an N-fer activation. This identifies your parks in the ADIF export and supplies the country prefix when you enter a digits-only worked-park reference. A log with no park is a hunter's log.

To change the parks of a log that is open, use **Tools > This contest's values** and type them in the **Park** row, separated by commas. A park that is not in the state you are in is refused until you correct the park or the state. Contacts already logged keep the parks they were logged with.

Use **Download POTA Parks** in the Tools menu to update the park-name database before operating. The current code resolves the data location for the platform; the older wiki instruction that the download always lives beside the executable should not be assumed for this build.

### Say which state you are in

Some parks are in more than one state. The Pacific Crest Trail, `US-4562`, is in California, Oregon and Washington. When you start a new log and tick **Activator**, **State you are in** appears under your parks:

| Your parks | What happens |
| --- | --- |
| All in one state | The state is filled in. |
| In several states | Choose the state you are in. **OK** waits until you do. |
| Several parks that share one state | That state is filled in. |
| No state in common | A warning. You can be in only one state, so check the parks. |
| Any park that is not in the park list | Type the state or province, even if another park you chose is listed. |

The state applies to this log only. It does not change your usual state in Preferences.

TR4W reads the states from the POTA park list. If you have no list, TR4W asks once whether to download it.

## Enter a worked park

Enter the other station's callsign in the call field. In the exchange field, enter the signal report and the park reference, for example:

```text
59 US-1274
```

Use the actual received report and park. The following examples illustrate the normalization rules:

| What you type | Interpretation |
| --- | --- |
| `US-1274` | Full reference. |
| `US1274` | Normalized to `US-1274`. |
| `1274` | Uses the country prefix from MY PARK; with `US-0663`, becomes `US-1274`. |
| `US-4562@US-CA` | The park, and the state the station is in. |
| `59` | A report, not a park reference. |

Use a full reference when the worked park has a different country prefix from yours. If the local parks database contains the reference, check the displayed park name before logging.

## Operate as an activator

1. Start a POTA log with **Activator** ticked and the park or parks you are activating chosen. Check **State you are in** when TR4W asks for it.
2. Enter each station's callsign and the exchange you received. For an ordinary hunter contact, enter the report; for another activator, add that station's park as shown above.
3. Log the contact and check that it appears in the log with the right callsign, report, band, mode, and park. Correct a mistake in **Edit QSO** before exporting.
4. At the end of the activation, [export ADIF](../log/export.md#export-adif) and follow [Send one ADIF file to POTA](#send-one-adif-file-to-pota).

Check the recorded parks on each contact when you move to another location. POTA recommends combining contacts from the same station callsign into one ADIF file where applicable, even when they span modes or UTC days. See [POTA's submitting-logs guidance](https://docs.pota.app/docs/activator_reference/submitting_logs.html).

## Operate as a hunter

Start a POTA log **without** ticking **Activator** or adding your own park. Enter the activator's callsign, report, and park reference in the exchange, then log the contact. Use the park name shown by TR4W to check the reference when it is in the downloaded park list.

Keep this log for your own records. **Hunters do not upload logs to POTA**; hunter credit comes from the activator's submitted log. See [POTA's hunter guide](https://docs.pota.app/docs/hunter_guide-english.html).

## Work a station at multiple parks

Put each worked park in the same exchange, separated by spaces:

```text
57 US-0663 US-1234
```

One **Enter** logs one TR4W contact with every park in it. It counts as one QSO and one point in TR4W. The exported ADIF has one record with the worked parks in a comma-separated `POTA_REF` list. The POTA uploader's November 2026 update accepts that list for N-fer park-to-park contacts; there is no need to duplicate the QSO record for each worked park. [The Ham2K POTA export maintainer describes the updated behavior](https://forums.ham2k.com/t/my-sig-info-my-pota-ref/1922).

In a POTA log the column is headed **Park**. It starts wide enough for two parks, and more parks go on the next line. Drag the edge of the heading to change the width.

To correct the parks later, open the contact in Edit QSO and change **Parks worked** under **Contest specific**. Separate the references with commas or spaces.

A log made with version 5.1.23 or earlier has one entry for each park. Those entries stay as they are, and the ADIF export combines them into one record.

These are example references, not a claim about which parks can be activated together.

## Multi-park activations

TR4W can record several **Parks you are activating** in one log. It writes the parks as a comma-separated list in `MY_POTA_REF` and exports one ADIF file. The POTA uploader's November 2026 update accepts that list for a multi-park activation. `MY_SIG_INFO` also carries the recorded list, but the updated uploader uses `MY_POTA_REF` when both are present. Check the park list on each QSO before sending the file. [The Ham2K POTA export maintainer describes the one-file change](https://forums.ham2k.com/t/my-sig-info-my-pota-ref/1922).

## Pass the mic to another activator

If individual operators take turns using their **own on-air callsigns**, each keeps and submits their **own** activation log. In TR4W, start a separate POTA log for each operator's callsign and the park being activated. Before the next operator logs a contact, check the callsign and park shown for that log. Export each operator's log separately. Changing only the QSO's **Operator** field does not establish that the station callsign in the exported ADIF has changed. POTA distinguishes this from a guest using the control operator's callsign or a club-call activation; see [POTA's activator guide](https://docs.pota.app/docs/activator_reference/activator_guide-english.html).

## Repeat the exchange for another callsign

After logging the park exchange, use **Ctrl+T** or **Repeat Last Location (2nd Op)** to recall its parks and state. Check the exchange, enter the next worked callsign, and log the contact.

This command saves typing; it does not switch your own station identity or your own park. Explicitly check the callsign field before logging. The command reads that contact from the log, so a park or a state you corrected in Edit QSO is the one repeated. If the last contact gave no park and no state, or has been deleted since, the command says so and fills in nothing.

## Send one ADIF file to POTA

This walkthrough is for **one operator's on-air callsign**. It covers a single park and a multi-park activation in one TR4W log.

1. Open that POTA log and choose **File → Export → ADIF**. TR4W writes an `.ADI` file in the `exports` folder; a log opened from a folder of your own exports beside that log. Note the path shown by TR4W.
2. Open the `.ADI` file and check the on-air activating callsign associated with the log, UTC date and time, band, mode, and each contact. Check that `OPERATOR` or `STATION_CALLSIGN` identifies the on-air call as POTA requires; TR4W does not write `STATION_CALLSIGN` for every single-operator QSO. For every record, verify `MY_POTA_REF` names the park or comma-separated parks activated for that QSO. Check `MY_STATE` where needed. A worked activator's park or parks are in `POTA_REF`.
3. Sign in to [pota.app](https://pota.app/) and open **My Log Uploads**. Select this one `.ADI` file, follow the uploader's prompts, and check its result. Keep the exported file and POTA's result. [POTA's submission instructions](https://docs.pota.app/docs/activator_reference/submitting_logs.html) describe the self-upload route and error correction.

The export action creates a file; it does not send it to POTA. If the file contains contacts made with another operator's on-air callsign, prepare a separate file for that operator before submitting.

### Check the POTA fields

Inspect the exported records:

| Field | What to verify |
| --- | --- |
| `OPERATOR`, `STATION_CALLSIGN` | At least one identifies the on-air activating callsign; check any present field. POTA's [ADIF reference](https://docs.pota.app/docs/activator_reference/ADIF_for_POTA_reference.html) explains the distinction. |
| `MY_POTA_REF` | The activating park or comma-separated parks for this QSO. A park in several states also names yours: `US-4562@US-CA`. |
| `MY_SIG_INFO` | TR4W also writes the activating park list here; the updated uploader uses `MY_POTA_REF` when both exist. |
| `MY_STATE` | The state you were in. |
| `POTA_REF` | The worked park or comma-separated list, for example `US-0663,US-1234`. |
| `SIG_INFO` | TR4W also writes the worked park list here; the updated uploader uses `POTA_REF` when both exist. |
| `SRX_STRING` | The same park or list. |

Set the park or parks for the location before logging. ADIF uses the recorded parks where available, and the log's current parks for older rows that never recorded a station. Check representative entries from the whole activation before upload.

??? info "Evidence and review status"
    Adapted from the wiki's `POTA-Operation.md`. TR4W behavior checked in `uPOTAParks.pas`, `ProcessRSTAndPOTAPark` in `trdos/logstuff.pas`, `uReceivedParks.pas`, `HandleRepeatPOTAParks` in `MainUnit.pas`, POTA ADIF fields in `uContestPOTA.pas` and `uADIF.pas`, and the Park row in `ui/lcl/uContestValuesForm.pas`. POTA upload rules are linked in the sections above. The screenshots and disposable GUI test do not submit a file to pota.app.
