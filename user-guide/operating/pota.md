# Operate POTA and park-to-park

Select **POTA** when [starting your contest](../start/first-contest.md). Use a practice log first to check park entry and exported fields.

## Set your own park

Your parks belong to the log, not to the station. When you start a new POTA log, tick **Activator** and add your park, for example `US-0663`, or several. This identifies your parks in the ADIF export and supplies the country prefix when you enter a digits-only worked-park reference. A log with no park is a hunter's log.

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

## Work a station at multiple parks

Put each worked park in the same exchange, separated by spaces:

```text
57 US-0663 US-1234
```

One **Enter** logs one contact with every park in it. It counts as one QSO and one point, and the exported ADIF has one record that names all the parks.

In a POTA log the column is headed **Park**. It starts wide enough for two parks, and more parks go on the next line. Drag the edge of the heading to change the width.

To correct the parks later, open the contact in Edit QSO and change **Parks worked** under **Contest specific**. Separate the references with commas or spaces.

A log made with version 5.1.23 or earlier has one entry for each park. Those entries stay as they are, and the ADIF export combines them into one record.

These are example references, not a claim about which parks can be activated together.

## Repeat the exchange for another callsign

After logging the park exchange, use **Ctrl+T** or **Repeat Last Location (2nd Op)** to recall its parks and state. Check the exchange, enter the next worked callsign, and log the contact.

This command saves typing; it does not switch your own station identity or your own park. Explicitly check the callsign field before logging. The command reads that contact from the log, so a park or a state you corrected in Edit QSO is the one repeated. If the last contact gave no park and no state, or has been deleted since, the command says so and fills in nothing.

## Check the ADIF before upload

[Export ADIF](../log/export.md), then inspect a single-park and a multi-park contact:

| Field | What to verify |
| --- | --- |
| `MY_SIG_INFO` | The activating park recorded with the QSO. |
| `MY_POTA_REF` | The same park. A park in several states also names yours: `US-4562@US-CA`. |
| `MY_STATE` | The state you were in. |
| `SIG_INFO`, `POTA_REF` | The worked park, or a comma-separated list when there are several, for example `US-0663,US-1234`. |
| `SRX_STRING` | The same park or list. |

Set the parks for the location before logging. ADIF uses the recorded park where available, and the log's current parks for older rows that never recorded a station. Check representative entries from each activation before upload.

??? info "Evidence and review status"
    Adapted from the wiki's `POTA-Operation.md`. Current checks: `uPOTAParks.pas`; `ProcessRSTAndPOTAPark` in `trdos/logstuff.pas`; `uReceivedParks.pas`; `HandleRepeatPOTAParks` in `MainUnit.pas`; ADIF tail fields in `trdos/postunit.pas`; the Park row in `ui/lcl/uContestValuesForm.pas`. A field activation, multi-park sequence, and exported file still need an operator walkthrough.
