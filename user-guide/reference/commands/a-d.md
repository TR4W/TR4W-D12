# Commands A–D

Setting metadata was extracted from TR4W 5.1.26. The English help accompanying each setting may still need operator review. [Read the reference conventions](index.md) before editing settings.

## ALERT COLOR {#alert-color}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;ALERT&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The color TR4W uses for an alert in the main window: the text of a radio&#x27;s name and frequency while that radio is disconnected, and the background of the PTT indicator when a key-up is inhibited because the radio will not transmit. Choose from the color list; the default is ALERT.

??? info "Evidence and historical context"
    Model path: `Settings.MainWindow.AlertColor`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## ALL CW MESSAGES CHAINABLE {#all-cw-messages-chainable}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    Normally, when you press a function key memory when a CW message is already playing, the previous message will be aborted and the new message started. However, if you set this flag to TRUE, the new message will not start until the old one is complete. You can also do this for selected CW messages by placing a ctrl-D at the start of the message.

??? info "Evidence and historical context"
    Model path: `Settings.Cw.AllMessagesChainable`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## ALLOW AUTO UPDATE {#allow-auto-update}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | True |
| Other accepted names | None listed |

!!! quote "English settings help"
    Allow auto rescore of the log in networked mode after QSO edit.

??? info "Evidence and historical context"
    Model path: `Settings.Network.AllowAutoUpdate`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## ALT-D BUFFER ENABLE {#alt-d-buffer-enable}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    This command controls whether the alt-D buffer is enabled. When this flag is enabled, TR4W obtains calls and frequencies from the bandmap when performing a dupecheck on the second radio.

??? info "Evidence and historical context"
    Model path: `Settings.AltD.BufferEnable`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## ALT-D CQ ENABLE {#alt-d-cq-enable}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    (SO2R) Setting this to true will enable a CQ to be automatically sent on the run rig upon completion of exchange on S&amp;P rig.

??? info "Evidence and historical context"
    Model path: `Settings.AltD.CqEnable`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## ALWAYS CALL BLIND CQ {#always-call-blind-cq}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    This function is principally designed to be useful in contests like the Sprint when you are using TR4W with two rigs. In such a situation, you often want to send a CQ on the other rig while you are receiving the exchange from the station to whom you are about to cede the frequency. Normally you do this by pressing F7 or F8, which by default sends CQ on the inactive rig. Setting the ALWAYS CALL BLIND CQ function to TRUE causes that CQ to occur automatically as soon as the CQ EXCHANGE has been sent. (It sends whatever message is stored in Exchange memory F7.). Note that this does force you to be ready for that CQ by finding a clear frequency in time for it to be sent.

??? info "Evidence and historical context"
    Model path: `Settings.Cq.AlwaysCallBlind`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## ASK FOR FREQUENCIES {#ask-for-frequencies}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    When using the bandmap or submitting packet spots in an environment in which you do not have a radio that communicates with TR4W, the program will normally ask you for the frequency of stations as you perform dupe checks. Setting this parameter to FALSE will stop TR4W from asking you for these frequencies.

??? info "Evidence and historical context"
    Model path: `Settings.Operating.AskForFrequencies`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## AUTO CALL TERMINATE {#auto-call-terminate}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    When you are on CW and this parameter is TRUE, TR4W can automatically terminate callsigns that you enter in response to a CQ. When coupled with the START SENDING NOW KEY or the AUTO SEND CHARACTER COUNT commands, TR-LOG will assume that a call is complete when all the characters entered in the Call Window have been transmitted. For example, assume that 4U1ITU has answered your CQ. If you press the key identified by the START SENDING NOW KEY command after entering 4U1I, the program will start to send 4U1I. If you enter one or more additional characters before it completes sending, TR-LOG will send those characters as well. If there are no new characters to send, it will automatically send the CQ EXCHANGE. TR4W works the same way if the AUTO SEND CHARACTER COUNT function causes the program to start sending the callsign. In this case, it is possible to respond to a station by using the same number of keystrokes that are in its callsign.

??? info "Evidence and historical context"
    Model path: `Settings.Cq.AutoCallTerminate`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## AUTO DISPLAY DUPE QSO {#auto-display-dupe-qso}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    When you are working a duplicate QSO in CQ Mode and this parameter is TRUE, TR4W will automatically show you the log entries for the previous QSO(s) with that station. This command is nonfunctional if you set AUTO DUPE ENABLE CQ to FALSE.

??? info "Evidence and historical context"
    Model path: `Settings.DupeSheet.AutoDisplayQso`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## AUTO DUPE ENABLE CQ {#auto-dupe-enable-cq}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    This parameter is now ignored. It did produce a &#x27;QSO B4&#x27; message. Reference GitHub issue 556 for more information. &#x27;QSO B4&#x27; message may be added to any F key if desired.

??? info "Evidence and historical context"
    Model path: `Settings.AutoDupe.EnableCq`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## AUTO DUPE ENABLE S AND P {#auto-dupe-enable-s-and-p}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | TRUE or FALSE |
| Initial value in constructor | True |
| Other accepted names | None listed |

!!! quote "English settings help"
    If this parameter is TRUE, when you try to call a dupe with the &lt;Enter&gt; key in S&amp;P Mode, TR4W will refuse to call the station. You might want to set this parameter to FALSE in contests like the Internet Sprint, in which you often call the same station on the same band and mode several times during the contest.

??? info "Evidence and historical context"
    Model path: `Settings.AutoDupe.EnableSAndP`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## AUTO QSL INTERVAL {#auto-qsl-interval}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 0–6 (numeric type bounds; see description for units) |
| Initial value in constructor | 0 |
| Other accepted names | None listed |

!!! quote "English settings help"
    Normally when you press &lt;Enter&gt; to log a QSO, the QSL MESSAGE is transmitted. The AUTO QSL INTERVAL command can be used to send the QUICK QSL MESSAGE instead, except that once every AUTO QSL INTERVAL QSOs, the QSL MESSAGE is transmitted instead. This is typically used when dealing with a large pileup. If you set AUTO QSL INTERVAL to 3, then the QUICK QSL MESSAGE would be sent, except for every third QSO. A value of zero disables this feature, in which case the QSL MESSAGE is sent at the end of every QSO.

??? info "Evidence and historical context"
    Model path: `Settings.Message.AutoQslInterval`. Source type: `TAutoQslInterval`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## AUTO QSO NUMBER DECREMENT {#auto-qso-number-decrement}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    If you have programmed an S&amp;P exchange that includes a QSO number, you might find yourself in the situation in which you have just logged a station who is now asking for a repeat of the exchange you sent him. If you press F2, you will send the next QSO number, which will be one more than the one you sent the first time. To fix this problem, you can set AUTO QSO NUMBER DECREMENT to TRUE; this causes TR4W to decrement the QSO number when you press F2 when both the Call Window and the Exchange Window are empty.

??? info "Evidence and historical context"
    Model path: `Settings.Operating.AutoQsoNumberDecrement`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## AUTO RETURN TO CQ MODE {#auto-return-to-cq-mode}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | True |
| Other accepted names | None listed |

!!! quote "English settings help"
    If this parameter is TRUE, then pressing &lt;Enter&gt; in S&amp;P Mode when there is no information in either the Call Window or the Exchange Window will cause TR4W to return to CQ Mode.

??? info "Evidence and historical context"
    Model path: `Settings.Cq.AutoReturnToMode`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## AUTO S&P ENABLE {#auto-s-p-enable}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    When this parameter is TRUE, TR4W will automatically jump into S&amp;P Mode if it detects you have moved the VFO quickly. See also AUTO S&amp;P See also AUTO S&amp;P ENABLE SENSITIVITY.

??? info "Evidence and historical context"
    Model path: `Settings.AutoSap.Enable`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## AUTO S&P ENABLE SENSITIVITY {#auto-s-p-enable-sensitivity}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 10–10000 (numeric type bounds; see description for units) |
| Initial value in constructor | 500 |
| Other accepted names | None listed |

!!! quote "English settings help"
    Controls how quickly you must move the VFO (in Hz/sec) in order for the program to jump automatically into S&amp;P Mode if AUTO S&amp;P ENABLE is TRUE.

??? info "Evidence and historical context"
    Model path: `Settings.AutoSap.Sensitivity`. Source type: `TAutoSapSensitivity`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## AUTO SEND CHARACTER COUNT {#auto-send-character-count}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 0–6 (numeric type bounds; see description for units) |
| Initial value in constructor | 0 |
| Other accepted names | None listed |

!!! quote "English settings help"
    TR4W can start to send the callsign of a station responding to your CQ after you have typed a certain number of characters in the callsign of the calling station. This number of characters is controlled with the AUTO SEND CHARACTER COUNT command. For example, if you set AUTO SEND CHARACTER COUNT to 3 and 4U1ITU calls you, the program will start sending the call after you have typed 4U1. If you enable the AUTO CALL TERMINATE feature, the program will transmit the CQ EXCHANGE message when it has sent all the characters you have typed. When the AUTO SEND CHARACTER COUNT is non-zero, an arrow will appear above the Call Window to indicate the point at which TR4W will begin to transmit the callsign. You can disable this function with the Alt-- command. The arrow will then disappear. To re-enable it, press Alt-- again and the arrow will reappear. You can delete any unsent characters with the backspace key.

??? info "Evidence and historical context"
    Model path: `Settings.Cw.AutoSendCharacterCount`. Source type: `TAutoSendCharacterCount`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## AUTO TIME INCREMENT {#auto-time-increment}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 0–65535 (numeric type bounds; see description for units) |
| Initial value in constructor | 0 |
| Other accepted names | None listed |

!!! quote "English settings help"
    If you are entering a log by hand, the AUTO TIME INCREMENT feature can be very useful. Setting the value to a non-zero value n will cause the clock to increment by one after every n QSOs. A value of zero disables the feature.

??? info "Evidence and historical context"
    Model path: `Settings.Operating.AutoTimeIncrement`. Source type: `TAutoTimeIncrement`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## AUTO-CQ DELAY TIME {#auto-cq-delay-time}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 500–10000 (numeric type bounds; see description for units) |
| Initial value in constructor | 3000 |
| Other accepted names | None listed |

!!! quote "English settings help"
    The amount of time to wait between AUTO CQ in milliseconds.

??? info "Evidence and historical context"
    Model path: `Settings.Cq.AutoDelay`. Source type: `TAutoCqDelay`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## BACKUP DESTINATION {#backup-destination}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;&#x27; |
| Other accepted names | BACKUP LOG FILE NAME |

Optional folder for a background copy of the verified local snapshot. An empty setting keeps the local snapshot only. The legacy name BACKUP LOG FILE NAME is still accepted.

[Step-by-step guide](../../log/backup.md)

??? info "Evidence and historical context"
    Model path: `Settings.Log.BackupDestination`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BACKUP LOG FREQUENCY {#backup-log-frequency}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 0–65535 (numeric type bounds; see description for units) |
| Initial value in constructor | 0 |
| Other accepted names | None listed |

Number of newly logged QSOs between automatic backups. Zero disables periodic backups. When enabled, the next QSO also triggers a backup if there is no successful snapshot or it is at least 30 minutes old.

[Step-by-step guide](../../log/backup.md)

??? info "Evidence and historical context"
    Model path: `Settings.Log.BackupFrequency`. Source type: `TBackupLogFrequency`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND {#band}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | &#x27;160&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    You can select the band on which TR4W will start if no contacts have yet been made. After the program is running, use alt-B or alt-V to change band. Some contests are single-band contests and may not let you change bands after a QSO has been made.

??? info "Evidence and historical context"
    Model path: `Settings.Contest.Band`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## BAND MAP ACTIVE BAND COLOR {#band-map-active-band-color}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;BLUE&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The colour of a spot&#x27;s frequency in the band map when the spot is on the active band. It defaults to the colour the band map has always drawn it in, so nothing changes until you choose another. Set it on the Colors page of Preferences.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.ActiveBandColor`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP ALL BANDS {#band-map-all-bands}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    If TRUE, the bandmap displays entries from all bands. If FALSE, the bandmap displays entries on the current band only. When the cursor is in the bandmap, the value of this flag may be toggled with the B key.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.AllBands`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## BAND MAP ALL MODES {#band-map-all-modes}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    If TRUE, the bandmap displays entries from all modes. If FALSE, the bandmap displays those entries associated with the current mode only. When the cursor is in the bandmap, the value of this flag may be toggled with the M key.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.AllModes`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## BAND MAP CALL WINDOW ENABLE {#band-map-call-window-enable}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | True |
| Other accepted names | None listed |

!!! quote "English settings help"
    When this is TRUE, and you tune to a frequency that has a station in the bandmap, the callsign and exchange information of the station will be displayed in the Call Window. This allows you to renew the entry by simply pressing the space bar. Renewing a station with QSX information in this manner will remove the QSX information. The exchange information is shown to help you to identify the station quickly. If you start entering a new callsign, the entry in the Call Window will first be erased.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.CallWindowEnable`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## BAND MAP CENTER ON RADIO {#band-map-center-on-radio}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

Center the frequency-ordered band map around the radio. The heading-ordered view disables centering.

[Step-by-step guide](../../operating/bandmap.md)

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.CenterOnRadio`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP CLICK GOES TO EXCHANGE {#band-map-click-goes-to-exchange}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    TRUE leaves the cursor in the exchange window after tuning to a band map spot puts its call in the call window. The exchange is not filled in. Default FALSE, which keeps the cursor in the call window.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.ClickGoesToExchange`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP DECAY TIME {#band-map-decay-time}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 0–65535 (numeric type bounds; see description for units) |
| Initial value in constructor | 60 |
| Other accepted names | None listed |

!!! quote "English settings help"
    This controls the number of minutes for which a new entry will remain visible on the bandmap. The value can be any positive integer less than 32,768.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.DecayTime`. Source type: `TBandMapDecayTime`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## BAND MAP DISPLAY CQ {#band-map-display-cq}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | True |
| Other accepted names | None listed |

!!! quote "English settings help"
    When FALSE, CQ entries will not appear in the band map.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.DisplayCQ`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## BAND MAP DISPLAY GHZ {#band-map-display-ghz}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    For VHF contests, displays GHz frequencies in the bandmap

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.DisplayGhz`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP DISPLAY LIMIT {#band-map-display-limit}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 30–1000 (numeric type bounds; see description for units) |
| Initial value in constructor | 164 |
| Other accepted names | None listed |

!!! quote "English settings help"
    The most spots the band map will show, from 30 to 1000. The map shows the smaller of this and the number that fit in its window, rounded down to an even number and centred on the radio&#x27;s frequency, so resizing the window re-centres the map on the radio.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.DisplayLimit`. Source type: `TBandMapDisplayLimit`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP DUPE COLOR {#band-map-dupe-color}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;YELLOW&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The fill colour behind a dupe&#x27;s D in the band map. It defaults to the colour the band map has always drawn it in, so nothing changes until you choose another. Set it on the Colors page of Preferences.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.DupeColor`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP DUPE DISPLAY {#band-map-dupe-display}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | True |
| Other accepted names | None listed |

!!! quote "English settings help"
    Controls whether the bandmap will dispay [D]upes.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.DupeDisplay`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## BAND MAP FILTER OUT DIGITAL {#band-map-filter-out-digital}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

Hide digital spots from the band map. The default is off.

[Step-by-step guide](../../operating/bandmap.md)

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.FilterOutDigital`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP GUARD BAND {#band-map-guard-band}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 0–65535 (numeric type bounds; see description for units) |
| Initial value in constructor | 0 |
| Other accepted names | None listed |

!!! quote "English settings help"
    Values: Integer (Hz), default 0. A spot within this many Hz of your interfaced radio&#x27;s frequency has its frequency field drawn in BAND MAP VFO MARKER COLOR. At 0, only a spot on exactly the radio&#x27;s frequency is highlighted. The outline round the spot nearest the radio is drawn whatever this is set to.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.GuardBand`. Source type: `TBandMapGuardBand`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## BAND MAP ITEM HEIGHT {#band-map-item-height}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 12–50 (numeric type bounds; see description for units) |
| Initial value in constructor | 14 |
| Other accepted names | None listed |

!!! quote "English settings help"
    Height of band map items. Range of 100-200.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.ItemHeight`. Source type: `TBandMapItemHeight`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP ITEM WIDTH {#band-map-item-width}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 100–200 (numeric type bounds; see description for units) |
| Initial value in constructor | 135 |
| Other accepted names | None listed |

!!! quote "English settings help"
    Band Map item width. Change this in accordance with BAND MAP SIZE. Range = 100-200.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.ItemWidth`. Source type: `TBandMapItemWidth`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP MULT COLOR {#band-map-mult-color}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;RED&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The fill colour behind a multiplier&#x27;s M in the band map. It defaults to the colour the band map has always drawn it in, so nothing changes until you choose another. Set it on the Colors page of Preferences.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.MultColor`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP MULTS ONLY {#band-map-mults-only}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    Only display multipliers.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.MultsOnly`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## BAND MAP OTHER BAND COLOR {#band-map-other-band-color}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;SILVER&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The colour of a spot&#x27;s frequency in the band map when the spot is on another band. It defaults to the colour the band map has always drawn it in, so nothing changes until you choose another. Set it on the Colors page of Preferences.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.OtherBandColor`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP SELECTION COLOR {#band-map-selection-color}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;HIGHLIGHT&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The colour of the selected spot in the band map. The default, HIGHLIGHT, is the system highlight colour. It defaults to the colour the band map has always drawn it in, so nothing changes until you choose another. Set it on the Colors page of Preferences.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.SelectionColor`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP SIZE {#band-map-size}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | -4–12 (numeric type bounds; see description for units) |
| Initial value in constructor | 3 |
| Other accepted names | None listed |

!!! quote "English settings help"
    The size of the spot text in the band map. Values range from -4 (smallest) to 12 (largest); the default is 3. It can also be changed from the band map&#x27;s right-click menu: Text size, then Larger, Smaller or Reset. The spot rows and columns grow with the text; BAND MAP ITEM HEIGHT and BAND MAP ITEM WIDTH set the smallest they will be.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.Size`. Source type: `TBandMapSize`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP SO2R DISPLAY {#band-map-so2r-display}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    TO BE COMPLETED

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.So2rDisplay`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP SORT BY BEAM HEADING {#band-map-sort-by-beam-heading}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

Order band-map spots by beam heading. Centering on the radio is unavailable while this order is active.

[Step-by-step guide](../../operating/bandmap.md)

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.SortByBeamHeading`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP SPECIAL CALL BONUS STATIONS {#band-map-special-call-bonus-stations}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    Values: TRUE or FALSE, default FALSE. Also marks, as special calls, the bonus stations a QSO party names (for example a club station that pays extra points), from the lists the contest itself declares, for as long as a contact on that spot&#x27;s band and mode would still earn the bonus. Once the station has no more bonus to give it is shown as an ordinary spot again.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.SpecialCallBonusStations`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP SPECIAL CALL COLOR {#band-map-special-call-color}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;MAGENTA&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The colour of a special call, the stations you list on the Band Map window page of Preferences or add with a right-click on a spot. The call is drawn on a field of this colour, with a small star, in the band map and in the DX cluster window; the text is black or white, whichever reads better over it. A special call does not fade with age, and its dupe and multiplier flags are unchanged. Set it on the Colors page of Preferences.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.SpecialCallColor`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP SPLIT MODE {#band-map-split-mode}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | See type BandMapSplitModeType; allowed values need editorial review |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    This parameter allows you to handle properly the mode of stations that are on the bandmap and are operating split. The default value allows you to tailor the CW and PHONE ranges with the BAND MAP CUTOFF FREQUENCY command.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.SplitMode`. Source type: `BandMapSplitModeType`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## BAND MAP VFO MARKER COLOR {#band-map-vfo-marker-color}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;RED&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The colour that marks the radio&#x27;s frequency in the band map: the frequency field of every spot within BAND MAP GUARD BAND of the radio, and a 1-pixel outline round the one spot nearest the radio. Neither is the selection, and with no radio frequency nothing is marked. Set it on the Colors page of Preferences.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.VfoMarkerColor`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP WORKED MULT COLOR {#band-map-worked-mult-color}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;ORANGE&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The color of the M on a band map spot whose multiplier you have already worked, but fewer times than BAND MAP WORKED MULT LIMIT, on a call that is not a dupe. The same color is used for such a spot&#x27;s line in the DX cluster window and for such a multiplier&#x27;s cell in the remaining multipliers window. The default is ORANGE.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.WorkedMultColor`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BAND MAP WORKED MULT LIMIT {#band-map-worked-mult-limit}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 1–9 (numeric type bounds; see description for units) |
| Initial value in constructor | 1 |
| Other accepted names | None listed |

!!! quote "English settings help"
    How many times a multiplier must be worked (non-dupe QSOs, counted per band and mode where the contest counts them that way) before its spots stop showing an M. From 1 to 9. With 1 the M goes away at the first QSO; with 2 or more a spot shows an M in BAND MAP WORKED MULT COLOR until the limit is reached, so a multiplier worked only once still shows that it wants a backup QSO.

??? info "Evidence and historical context"
    Model path: `Settings.BandMap.WorkedMultLimit`. Source type: `TBandMapWorkedMultLimit`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## BEEP ENABLE {#beep-enable}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    When set to FALSE, all beeps generated on the PC speaker by TR4W are disabled.

??? info "Evidence and historical context"
    Model path: `Settings.Operating.BeepEnable`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## BEEP EVERY 10 QSOS {#beep-every-10-qsos}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    When set to TRUE, a short beep will be generated every tenth QSO. This is useful when entering a log by hand after the contest to make sure that you havent skipped any contacts.

??? info "Evidence and historical context"
    Model path: `Settings.Log.BeepEvery10Qsos`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## BOLD FONT {#bold-font}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | True |
| Other accepted names | None listed |

!!! quote "English settings help"
    Set bold font in program windows.

??? info "Evidence and historical context"
    Model path: `Settings.Font.Bold`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## BROADCAST ALL PACKET DATA {#broadcast-all-packet-data}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | True |
| Other accepted names | None listed |

!!! quote "English settings help"
    When this parameter is set to TRUE and you are using a multi network, all data coming from the TNC are sent to all the computers in the network, where the packet information is viewable with the ctrl-B command. Commands may also be sent from any computer on the network to the TNC. Beware that data are not sent to the TNC until &lt;Enter&gt; is pressed.

??? info "Evidence and historical context"
    Model path: `Settings.Cluster.BroadcastAllPacketData`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CALL HISTORY FILENAME {#call-history-filename}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | &#x27;&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The call history file to read when USE CALL HISTORY FILE is TRUE: a bare file name, looked for in the CallHistoryFiles folder, or a full path. Leave it blank to use the contest&#x27;s own default file, which Preferences shows in the empty box. The file is read when the contest is opened, so a change takes effect the next time the contest is opened.

??? info "Evidence and historical context"
    Model path: `Settings.Contest.CallHistoryFilename`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## CALL OK NOW CW MESSAGE {#call-ok-now-cw-message}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | &#x27;} OK %&#x27; |
| Other accepted names | CALL OK NOW MESSAGE |

!!! quote "English settings help"
    CW message sent when the operator confirms the callsign of a station calling during a CQ QSO by pressing the call-ok-now key. Programmed via Alt+P.

??? info "Evidence and historical context"
    Model path: `Settings.Messages.CallOkNowCw`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CALL OK NOW DIG MESSAGE {#call-ok-now-dig-message}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | &#x27;&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The message sent in Digital mode (RTTY, PSK31) when the call you sent is corrected. Empty means the CW message is used. Programmed via Alt+P. The Digital set starts empty, a contest may fill it, and a value you set stays.

??? info "Evidence and historical context"
    Model path: `Settings.Messages.CallOkNowDigital`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## CALL OK NOW SSB MESSAGE {#call-ok-now-ssb-message}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | &#x27;CORCALL.WAV&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    SSB message sent when the operator confirms the callsign of a station calling during a CQ QSO. Programmed via Alt+P.

??? info "Evidence and historical context"
    Model path: `Settings.Messages.CallOkNowSsb`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CALL WINDOW SHOW ALL SPOTS {#call-window-show-all-spots}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    When this parameter is TRUE and you tune in S&amp;P mode, every callsign TR4W knows appears in the call window, even when it does not appear on the band map. For example, with BAND MAP DUPE DISPLAY set to FALSE, dupes stay off the band map but still appear in the call window.

??? info "Evidence and historical context"
    Model path: `Settings.CallWindow.ShowAllSpots`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CALLSIGN UPDATE ENABLE {#callsign-update-enable}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | True |
| Other accepted names | None listed |

!!! quote "English settings help"
    When this parameter is set to TRUE, TR4W will parse the Exchange Window looking for callsigns; if it finds one, the program will act exactly as if the call had been changed in the Call Window. You must type in the complete call, and spaces must both precede and follow it. If this parameter is TRUE, ctrl-U will send the call in the Exchange Window (otherwise it sends the call in the Call Window).

??? info "Evidence and historical context"
    Model path: `Settings.CallWindow.CallsignUpdateEnable`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CATEGORY-ASSISTED {#category-assisted}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | See type tCategoryAssisted; allowed values need editorial review |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    Used to generate Cabrillo file and for posting score to on-line score systems.

??? info "Evidence and historical context"
    Model path: `Settings.Contest.CategoryAssisted`. Source type: `tCategoryAssisted`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CATEGORY-BAND {#category-band}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | See type tCategoryBand; allowed values need editorial review |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    Used to generate Cabrillo file and for posting score to on-line score systems.

??? info "Evidence and historical context"
    Model path: `Settings.Contest.CategoryBand`. Source type: `tCategoryBand`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CATEGORY-MODE {#category-mode}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | See type tCategoryMode; allowed values need editorial review |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    Used to generate Cabrillo file and for posting score to on-line score systems.

??? info "Evidence and historical context"
    Model path: `Settings.Contest.CategoryMode`. Source type: `tCategoryMode`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CATEGORY-OPERATOR {#category-operator}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | See type tCategoryOperator; allowed values need editorial review |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    Used to generate Cabrillo file and for posting score to on-line score systems.

??? info "Evidence and historical context"
    Model path: `Settings.Contest.CategoryOperator`. Source type: `tCategoryOperator`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CATEGORY-OVERLAY {#category-overlay}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    TO BE COMPLETED

??? info "Evidence and historical context"
    Model path: `Settings.Contest.CategoryOverlay`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## CATEGORY-POWER {#category-power}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | See type tCategoryPower; allowed values need editorial review |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    Used to generate Cabrillo file and for posting score to on-line score systems.

??? info "Evidence and historical context"
    Model path: `Settings.Contest.CategoryPower`. Source type: `tCategoryPower`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CATEGORY-STATION {#category-station}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    The Cabrillo CATEGORY-STATION for this contest (FIXED, MOBILE, PORTABLE, ROVER, EXPEDITION, SCHOOL ...). Saved with the contest; a contest whose sponsor names its own list offers only those values.

??? info "Evidence and historical context"
    Model path: `Settings.Contest.CategoryStation`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## CATEGORY-TRANSMITTER {#category-transmitter}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | See type tCategoryTransmitter; allowed values need editorial review |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    Used to generate Cabrillo file and for posting score to on-line score systems.

??? info "Evidence and historical context"
    Model path: `Settings.Contest.CategoryTransmitter`. Source type: `tCategoryTransmitter`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CHECK LOG FILE SIZE {#check-log-file-size}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    When TRUE, TR4W will check the size of the log *.trw file to ensure it is the proper size for the number of contacts. This feature can alert you to a disk failure and prevent you from losing too much data. If this error occurs, you should stop the program, back up the files you have to a floppy, run a disk utility to see if you can recover any lost data, and then reboot your computer.

??? info "Evidence and historical context"
    Model path: `Settings.Log.CheckFileSize`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CLUSTER AUTO SELF SPOT {#cluster-auto-self-spot}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    Spots your own call on the DX cluster automatically, at the interval set by CLUSTER SELF SPOT INTERVAL, while you are running (CQ mode). Only in a contest whose rules allow self-spotting; ignored otherwise. Off by default.

??? info "Evidence and historical context"
    Model path: `Settings.Cluster.AutoSelfSpot`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## CLUSTER SELF SPOT INTERVAL {#cluster-self-spot-interval}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 1–240 (numeric type bounds; see description for units) |
| Initial value in constructor | 10 |
| Other accepted names | None listed |

!!! quote "English settings help"
    Minutes between automatic self-spots. 10 minutes is the established minimum; review the contest&#x27;s rules before changing it. The contest&#x27;s own minimum, where it states one, is never undercut.

??? info "Evidence and historical context"
    Model path: `Settings.Cluster.SelfSpotInterval`. Source type: `TSelfSpotMinutes`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## CLUSTER SPOT COMMENT MULTIPLIER {#cluster-spot-comment-multiplier}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    When this parameter is set to TRUE and the contest looks its domestic multiplier (section or state) up in its domestic file, a DX cluster spot whose comment names a section or state is shown as a needed multiplier when that one is needed. The first UPPER CASE word of the comment that the contest&#x27;s domestic file knows is used; a section the cluster appends with a plus sign (+NC) is used only when no earlier word qualifies. A section already known for the station from the call history or from a contact in the log overrules the comment. Beacon spots (NCDXF) are ignored. Not every spot has one, and the cluster&#x27;s section can be where a station lives rather than where it is operating, so leave this FALSE unless you want it.

??? info "Evidence and historical context"
    Model path: `Settings.Cluster.SpotCommentMultiplier`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## CODE SPEED {#code-speed}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 0–99 (numeric type bounds; see description for units) |
| Initial value in constructor | 35 |
| Other accepted names | None listed |

!!! quote "English settings help"
    Use this command to set the CW speed at which TR4W will start. While the program is running, you can use the alt-S command to set a new speed or use the Page-Up/Page-Down keys to change the code speed in increments of CW SPEED INCREMENT, which is 3 WPM by default. The changes instantly affect any CW being sent.

??? info "Evidence and historical context"
    Model path: `Settings.Cw.CodeSpeed`. Source type: `TCwCodeSpeed`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## COLUMN AUTOSIZE {#column-autosize}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | True |
| Other accepted names | None listed |

!!! quote "English settings help"
    TO BE COMPLETED

??? info "Evidence and historical context"
    Model path: `Settings.Log.ColumnAutoSize`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## COMPLETE CALLSIGN MASK {#complete-callsign-mask}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    A string defines a mask call, which will be inserted into the input box when you hit function key programmed with the command &lt;03&gt;COMPLETECALL&lt;04&gt;.

??? info "Evidence and historical context"
    Model path: `Settings.CallWindow.CompleteCallsignMask`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## COMPUTER ID {#computer-id}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Single character |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    Values: A to Z, or none. When the COMPUTER ID is set to a letter, that letter will be printed just after the QSO number in the log sheet. There is a command in POST that can be used to separate the logs by COMPUTER ID, which can be useful in multi-multi environments.

??? info "Evidence and historical context"
    Model path: `Settings.Computer.Id`. Source type: `AnsiChar`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## COMPUTER NAME {#computer-name}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;New&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The name of the computer in the TR4W network. The name will be displayed in the window &quot;Network&quot;.

??? info "Evidence and historical context"
    Model path: `Settings.Computer.Name`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CONFIRM EDIT CHANGES {#confirm-edit-changes}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | True |
| Other accepted names | None listed |

!!! quote "English settings help"
    This parameter determines whether you are asked if you want to save the changes made after editing one of your five most recent QSOs (i.e., the QSOs in the editable log) using the alt-E command. Normally, TR4W will ask you whether you want to save changes before updating the LOG.TMP file. To stop TR4W from asking this question, set this parameter to FALSE.

??? info "Evidence and historical context"
    Model path: `Settings.Log.ConfirmEditChanges`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CONNECTION AT STARTUP {#connection-at-startup}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    If the value is TRUE and if &quot;DX-Cluster&quot; window is opened the program will try to connect to telnet cluster at startup.

??? info "Evidence and historical context"
    Model path: `Settings.Cluster.ConnectionAtStartup`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CONTACTS PER PAGE {#contacts-per-page}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | 10–100 (numeric type bounds; see description for units) |
| Initial value in constructor | 50 |
| Other accepted names | None listed |

!!! quote "English settings help"
    This controls the number of contacts printed on each page of the log.

??? info "Evidence and historical context"
    Model path: `Settings.Contest.ContactsPerPage`. Source type: `TContactsPerPage`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CONTEST {#contest}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | &#x27;DUMMY CONTEST&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The CONTEST statement tells TR4W which contest you are going to operate.

??? info "Evidence and historical context"
    Model path: `Settings.Contest.ContestToken`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CONTEST NAME {#contest-name}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    This parameter specifies the name of the contest. TR4W adds your call and the year to generate the CONTEST TITLE.

??? info "Evidence and historical context"
    Model path: `Settings.Contest.Name`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CONTEST TITLE {#contest-title}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    The CONTEST TITLE is displayed at the top of the screen and in the header of the log pages.

??? info "Evidence and historical context"
    Model path: `Settings.Contest.Title`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## COUNT DOMESTIC COUNTRIES {#count-domestic-countries}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    Setting this parameter to TRUE causes TR4W to include domestic QSOs in the count of DX countries. (This is in addition to any domestic multiplier that the QSO might accrue.)

??? info "Evidence and historical context"
    Model path: `Settings.Contest.CountDomesticCountries`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CQ CW EXCHANGE {#cq-cw-exchange}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | &#x27;&#x27; |
| Other accepted names | CQ EXCHANGE |

!!! quote "English settings help"
    The CW message sent as your CQ exchange when operating in CQ Mode. This is typically set to your standard contest exchange, and is programmed via Alt+P or as a function key. The # character inserts the QSO number; the @ character inserts your callsign.

??? info "Evidence and historical context"
    Model path: `Settings.Messages.CqExchangeCw`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CQ CW EXCHANGE NAME KNOWN {#cq-cw-exchange-name-known}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | &#x27;&#x27; |
| Other accepted names | CQ EXCHANGE NAME KNOWN |

!!! quote "English settings help"
    Alternate CQ CW exchange message sent when the name of the calling station is known from the TRMASTER database. Programmed via Alt+P.

??? info "Evidence and historical context"
    Model path: `Settings.Messages.CqExchangeCwNameKnown`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CQ DIG EXCHANGE {#cq-dig-exchange}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | &#x27;&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The Digital message (RTTY, PSK31) sent as your CQ exchange when you press Enter on a call you answered. Empty means the CW CQ exchange is used. Programmed via Alt+P. A contest may fill it with a text meant for RTTY; a value you set stays.

??? info "Evidence and historical context"
    Model path: `Settings.Messages.CqExchangeDigital`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## CQ DIG EXCHANGE NAME KNOWN {#cq-dig-exchange-name-known}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | &#x27;&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    Alternate Digital CQ exchange message sent when the name of the calling station is known. Empty means the plain Digital CQ exchange is sent. Programmed via Alt+P.

??? info "Evidence and historical context"
    Model path: `Settings.Messages.CqExchangeDigitalNameKnown`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## CQ SSB EXCHANGE {#cq-ssb-exchange}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | &#x27;CQEXCHNG.WAV&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The SSB voice message sent as your CQ exchange. Programmed via Alt+P. For DVK/SSB operation, this specifies the audio file to play. ### D

??? info "Evidence and historical context"
    Model path: `Settings.Messages.CqExchangeSsb`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CQ SSB EXCHANGE NAME KNOWN {#cq-ssb-exchange-name-known}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | &#x27;CQEXNAME.WAV&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    Alternate CQ SSB exchange message sent when the name of the calling station is known. Programmed via Alt+P.

??? info "Evidence and historical context"
    Model path: `Settings.Messages.CqExchangeSsbNameKnown`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CTY UPDATE CHECK ON STARTUP {#cty-update-check-on-startup}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | True |
| Other accepted names | None listed |

!!! quote "English settings help"
    When TRUE, caused TR4W to check the version of the CTY.DAT file to see if a more recent one is available. If so, it offers to download the latest file via ALT-O.

??? info "Evidence and historical context"
    Model path: `Settings.Country.UpdateCheckOnStartup`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## CUSTOM INITIAL EXCHANGE STRING {#custom-initial-exchange-string}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | &#x27;&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    This string defines how your initial exchange will be constructed if you set INITIAL EXCHANGE to the value CUSTOM. You may select any number of the following fields, and put them in any order: CHECK, CQZONE, FOC, GRID, ITUZONE, NAME, OLDCALL, QTH, SECTION, TENTEN, USER1, USER2, USER3, USER4 and USER5.

??? info "Evidence and historical context"
    Model path: `Settings.Contest.CustomInitialExchangeString`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CUSTOM USER STRING {#custom-user-string}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    This string defines how your user info will be shown if you set USER INFO SHOWN to the value CUSTOM. You may select any number of the following fields, and put them in any order: CHECK, CQZONE, FOC, GRID, ITUZONE, NAME, OLDCALL, QTH, SECTION, TENTEN, USER1, USER2, USER3, USER4 and USER5.

??? info "Evidence and historical context"
    Model path: `Settings.Operating.CustomUserString`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CW CT SPACING {#cw-ct-spacing}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    Contest spacing for CW that TR4W keys itself on a DTR or RTS line. When this parameter is TRUE, a space between words is 6 dits long instead of the standard 7. When it is FALSE, the word space is the standard 7 dits. The space between letters is 3 dits either way. A WinKeyer has its own setting, WK CT SPACING; a YCCC box and CW by CAT are not affected.

??? info "Evidence and historical context"
    Model path: `Settings.Cw.CtSpacing`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## CW ENABLE {#cw-enable}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | True |
| Other accepted names | None listed |

!!! quote "English settings help"
    When this parameter is FALSE, the computer is prevented from sending any CW, except CW sent from the paddle.

??? info "Evidence and historical context"
    Model path: `Settings.Cw.Enable`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CW SPEED FROM DATABASE {#cw-speed-from-database}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    When this parameter is true, TR4W will look in the TRMASTER database for a CW Speed entry for the callsign you are working. If it finds one, it will send the CQ EXCHANGE at that speed. The CW speed will return to the previous value when sending the QSL MESSAGE or a new CQ (if the QSO is aborted).

??? info "Evidence and historical context"
    Model path: `Settings.Cw.SpeedFromDatabase`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CW SPEED INCREMENT {#cw-speed-increment}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 1–10 (numeric type bounds; see description for units) |
| Initial value in constructor | 3 |
| Other accepted names | None listed |

!!! quote "English settings help"
    When pressing page up or page down, this is the increment the CW increases or decreases respectively.

??? info "Evidence and historical context"
    Model path: `Settings.Cw.SpeedIncrement`. Source type: `TCwSpeedIncrement`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## CW TIMING LOG {#cw-timing-log}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    If this parameter is TRUE, every CW message TR4W keys itself on a DTR or RTS line records the timing of each element, and when the message ends a file named cwtiming-&lt;UTC date and time&gt;.csv is written beside tr4w.log, with one summary line in tr4w.log. It is a measuring instrument for uneven CW and is not needed for normal operation. It times when the line command returned, not when the pin changed, so delay added by a USB serial adapter is not seen. A WinKeyer, a YCCC box and CW by CAT are not affected.

??? info "Evidence and historical context"
    Model path: `Settings.Cw.TimingLog`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## CW TONE {#cw-tone}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 0–65535 (numeric type bounds; see description for units) |
| Initial value in constructor | 700 |
| Other accepted names | None listed |

!!! quote "English settings help"
    The computer can send the CW over its speaker for the purpose of monitoring the transmission. This command allows you to select the pitch of that CW. Setting the value to zero disables sending the CW to the speaker (but the rig will still be keyed). The PADDLE MONITOR TONE command separately controls the tone frequency of CW sent with the paddle.

??? info "Evidence and historical context"
    Model path: `Settings.Cw.Tone`. Source type: `TCwTone`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## DE ENABLE {#de-enable}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | True |
| Other accepted names | None listed |

!!! quote "English settings help"
    This determines whether DE is sent before your callsign when using the F1 key in S&amp;P Mode. If you dont want the program to put DE in front of your call (which is the case for most operators), set this flag to FALSE.

??? info "Evidence and historical context"
    Model path: `Settings.Message.DeEnable`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## DEBUG LOG LEVEL {#debug-log-level}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | See type tLogLevels; allowed values need editorial review |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    Normally set to NONE. Support may request the following options: NONE, FATAL, ERROR, WARN, INFO, DEBUG, and TRACE. Check TR4W directory for file named tr4w.log

??? info "Evidence and historical context"
    Model path: `Settings.Log.DebugLevel`. Source type: `tLogLevels`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## DIGITAL CUT NUMBERS {#digital-cut-numbers}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    TRUE sends cut numbers in a digital message, using the same SHORT 0, SHORT 1, SHORT 2 and SHORT 9 characters as CW. Default FALSE: a digital message sends plain digits, whatever SHORT INTEGERS says for CW.

??? info "Evidence and historical context"
    Model path: `Settings.Digital.CutNumbers`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## DIGITAL ENGINE {#digital-engine}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    Choose where TR4W sends Digital messages: MMTTY or FLDIGI. Default MMTTY. Choose FLDIGI to send through fldigi; set DIGITAL FLDIGI HOST and DIGITAL FLDIGI PORT to match its XML-RPC server.

??? info "Evidence and historical context"
    Model path: `Settings.Digital.SelectedEngine`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## DIGITAL FLDIGI HOST {#digital-fldigi-host}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;127.0.0.1&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The address of the computer running fldigi, for DIGITAL ENGINE = FLDIGI. Default 127.0.0.1, this computer.

??? info "Evidence and historical context"
    Model path: `Settings.Digital.FldigiHost`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## DIGITAL FLDIGI PORT {#digital-fldigi-port}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 1–65535 (numeric type bounds; see description for units) |
| Initial value in constructor | 7362 |
| Other accepted names | None listed |

!!! quote "English settings help"
    The port fldigi&#x27;s XML-RPC server listens on, for DIGITAL ENGINE = FLDIGI. Default 7362, fldigi&#x27;s own default.

??? info "Evidence and historical context"
    Model path: `Settings.Digital.FldigiPort`. Source type: `TFldigiPort`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## DIGITAL LEADING ZERO CHARACTER {#digital-leading-zero-character}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Single character |
| Initial value in constructor | &#x27;0&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The character that pads a serial number to LEADING ZEROS places in a digital message. Default 0. LEADING ZERO CHARACTER is the CW setting and is not used in a digital message.

??? info "Evidence and historical context"
    Model path: `Settings.Digital.LeadingZeroCharacter`. Source type: `AnsiChar`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## DIGITAL MMTTY OWNS PTT PORT {#digital-mmtty-owns-ptt-port}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    Who opens the PTT serial port when the digital engine is MMTTY. FALSE (default): TR4W keys the radio&#x27;s PTT itself, from MMTTY&#x27;s transmit and receive events, and tells MMTTY to open no PTT port. TRUE: MMTTY opens and keys the PTT port set in MMTTY&#x27;s own setup (use this when MMTTY, not TR4W, must key the radio) and TR4W keys nothing for it. Only one program can open a serial port: if TR4W already uses a port for its keyer or radio control, MMTTY cannot open it. A change while MMTTY is running is sent to it at once.

??? info "Evidence and historical context"
    Model path: `Settings.Digital.MmttyOwnsPttPort`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## DIGITAL MODE ENABLE {#digital-mode-enable}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | TRUE or FALSE |
| Initial value in constructor | True |
| Other accepted names | None listed |

!!! quote "English settings help"
    When this parameter is TRUE, you can select DIG as a mode when using the alt-M command. DIG is treated as a distinct mode, separate from CW and SSB. This feature is intended to allow you to log digital QSOs made during the ARRL Field Day.

??? info "Evidence and historical context"
    Model path: `Settings.Contest.DigitalModeEnable`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## DIGITAL PROGRAM PATH {#digital-program-path}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | MMTTY ENGINE |

!!! quote "English settings help"
    The full path to the program of the selected DIGITAL ENGINE: MMTTY.EXE for MMTTY (Windows only), the fldigi program for FLDIGI -- fldigi.exe on Windows, the fldigi.app bundle on macOS, the fldigi binary on Linux. TR4W starts it when the Digital window opens: MMTTY every time, fldigi only when it is not already answering on DIGITAL FLDIGI PORT. Empty starts nothing. Formerly MMTTY ENGINE, which still works in a config file.

??? info "Evidence and historical context"
    Model path: `Settings.Digital.ProgramPath`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## DIGITAL RIGHT CLICK SENDS ENTER {#digital-right-click-sends-enter}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    When TRUE, a right-click in the Digital window does what Enter does in the main window: it sends the next message and logs the QSO as Enter would. Shift or Ctrl with the right-click always opens the window&#x27;s menu, where this option is ticked or cleared. Default FALSE: a right-click opens the menu.

??? info "Evidence and historical context"
    Model path: `Settings.Digital.RightClickSendsEnter`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## DISPLAY LANGUAGE {#display-language}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    The language TR4W&#x27;s menus, windows, messages and these tooltips are shown in. Blank follows the operating system&#x27;s language. The language is chosen once at startup, so a change takes effect the next time TR4W starts; a --lang switch on the command line overrides this setting.

??? info "Evidence and historical context"
    Model path: `Settings.Display.Language`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## DISPLAY MAC APPEARANCE {#display-mac-appearance}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | See type TMacAppearance; allowed values need editorial review |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    Light or dark windows on macOS: LIGHT (the default), DARK, or SYSTEM, which follows the Mac. A change applies as soon as it is saved. Windows and Linux ignore it.

??? info "Evidence and historical context"
    Model path: `Settings.Display.MacAppearance`. Source type: `TMacAppearance`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## DISTANCE MODE {#distance-mode}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | See type DistanceDisplayType; allowed values need editorial review |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    This parameter controls the display of the distance to the station you are working. The distance is shown along with the beam headings. The value of the distance depends on the value of RADIUS OF EARTH.

??? info "Evidence and historical context"
    Model path: `Settings.Log.DistanceMode`. Source type: `DistanceDisplayType`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## DIT DAH RATIO {#dit-dah-ratio}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | 3–6 (numeric type bounds; see description for units) |
| Initial value in constructor | 3 |
| Other accepted names | None listed |

!!! quote "English settings help"
    Ratio dit/dah in CW.

??? info "Evidence and historical context"
    Model path: `Settings.Cw.DitDahRatio`. Source type: `TCwDitDahRatio`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## DOMESTIC FILENAME {#domestic-filename}

| Detail | Current metadata |
| --- | --- |
| Scope | Contest |
| Values | Text |
| Initial value in constructor | &#x27;&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    This command allows you to specify the name of the domestic multiplier file that will be used by the program. This is normally determined by TR4W automatically when you specify a certain contest with the CONTEST parameter. However, if you are creating your own domestic multiplier file and want the program to use yours instead, you can use this command. Make sure you also set the DOMESTIC MULTIPLIER parameter to the value DOMESTIC FILE, so that TR4W will know to look for a file.

??? info "Evidence and historical context"
    Model path: `Settings.Contest.DomesticFilename`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## DUPE CHECK SOUND {#dupe-check-sound}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | See type DupeCheckSoundType; allowed values need editorial review |
| Initial value in constructor | Not extracted; see source |
| Other accepted names | None listed |

!!! quote "English settings help"
    When performing a dupe check with the space bar, TR4W will normally generate a beep if the station is a dupe. However, you can change the program to be silent, or to use the fanfare sound instead.

??? info "Evidence and historical context"
    Model path: `Settings.Operating.DupeCheckSound`. Source type: `DupeCheckSoundType`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## DUPE SHEET AUTO RESET {#dupe-sheet-auto-reset}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | True |
| Other accepted names | None listed |

!!! quote "English settings help"
    When TRUE the program will automatically reset dupe sheet after each tour in multi-tours contests.

??? info "Evidence and historical context"
    Model path: `Settings.DupeSheet.AutoReset`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name appears in the v4.01 manual contents.

## DVK ENABLE {#dvk-enable}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    This command determines whether the DVK is enabled.

??? info "Evidence and historical context"
    Model path: `Settings.Dvk.Enable`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## DVK LOCALIZED MESSAGES ENABLE {#dvk-localized-messages-enable}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | TRUE or FALSE |
| Initial value in constructor | False |
| Other accepted names | None listed |

!!! quote "English settings help"
    TO BE COMPLETED

??? info "Evidence and historical context"
    Model path: `Settings.Dvk.LocalizedMessagesEnable`. Source type: `boolean`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## DVK PATH {#dvk-path}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;DVK&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    This is the location of the program used to playback DVK messages when using the computer for audio.

??? info "Evidence and historical context"
    Model path: `Settings.Dvk.Path`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.

## DVK RECORDER {#dvk-recorder}

| Detail | Current metadata |
| --- | --- |
| Scope | Station |
| Values | Text |
| Initial value in constructor | &#x27;&#x27; |
| Other accepted names | None listed |

!!! quote "English settings help"
    This is the program that is run to playback DVK messages form the computer.

??? info "Evidence and historical context"
    Model path: `Settings.Dvk.Recorder`. Source type: `string`.

    Settings model (`tr4w/src/uSettingsModel.pas`) · Inventory (`tr4w/docs/SETTINGS_INVENTORY.md`) · Current English help (`i18n/help_en.po`)

    This exact name was not found in the extracted v4.01 contents; that does not establish when the feature was introduced.
