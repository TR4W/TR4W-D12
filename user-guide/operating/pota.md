# Operate POTA and park-to-park

Select **POTA** when [starting your contest](../start/first-contest.md). Use a practice log first to check park entry and exported fields.

## Set your own park

Open **Ctrl+J → Station** and enter your full park reference in **Park** under **Contest exchange**, for example `US-0663`. This identifies your park in the ADIF export and supplies the country prefix when you enter a digits-only worked-park reference. [See the Station Preferences page](../start/preferences.md#contest-pages-and-station-defaults).

Use **Download POTA Parks** in the Tools menu to update the park-name database before operating. The current code resolves the data location for the platform; the older wiki instruction that the download always lives beside the executable should not be assumed for this build.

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
| `59` | A report, not a park reference. |

Use a full reference when the worked park has a different country prefix from yours. If the local parks database contains the reference, check the displayed park name before logging.

## Work a station at multiple parks

Put each worked park in the same exchange, separated by spaces:

```text
57 US-0663 US-1234
```

One **Enter** logs one contact with every park in it. It counts as one QSO and one point, and the exported ADIF has one record that names all the parks.

To correct the parks later, open the contact in Edit QSO and change **Parks worked** under **Contest specific**. Separate the references with commas or spaces.

A log made with version 5.1.23 or earlier has one entry for each park. Those entries stay as they are, and the ADIF export combines them into one record.

These are example references, not a claim about which parks can be activated together.

## Repeat the exchange for another callsign

After logging the park exchange, use **Ctrl+T** or **Repeat POTA Parks (2nd Op)** to recall its park information. Check the exchange, enter the next worked callsign, and log the contact.

This command saves typing; it does not switch your own station identity or your own park. Explicitly check the callsign field before logging. If there is no saved POTA exchange in the session, the command reports that no parks have been logged yet.

## Check the ADIF before upload

[Export ADIF](../log/export.md), then inspect a single-park and a multi-park contact:

| Field | What to verify |
| --- | --- |
| `MY_SIG_INFO`, `MY_POTA_REF` | The activating park recorded with the QSO. |
| `SIG_INFO`, `POTA_REF` | The worked park, or a comma-separated list when there are several, for example `US-0663,US-1234`. |
| `SRX_STRING` | The same park or list. |

Set **MY PARK** for the location before logging. ADIF uses the recorded park where available, and the current value for older rows that never recorded a station. Check representative entries from each activation before upload.

??? info "Evidence and review status"
    Adapted from the wiki's `POTA-Operation.md`. Current checks: `uPOTAParks.pas`; `ProcessRSTAndPOTAPark` in `trdos/logstuff.pas`; `uReceivedParks.pas`; `HandleRepeatPOTAParks` in `MainUnit.pas`; ADIF tail fields in `trdos/postunit.pas`; MY PARK binding in `ui/lcl/uPrefsForm.pas`. A field activation, multi-park sequence, and exported file still need an operator walkthrough.
