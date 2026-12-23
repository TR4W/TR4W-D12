# TR4W settings inventory

Every setting TR4W accepts, where its value lives, and whether it belongs
to the STATION or to the CONTEST.

**The Notes column is yours.** Write `move` in it for anything filed in the
wrong place and I will move it; write a confirmation for anything you have
checked. The rest of the table is generated, so do not hand-edit it -- see
the note on regeneration at the bottom.

## What the two scopes mean, because the distinction is the point

**global** -- a property of the STATION. It lives in `settings/tr4w.json`,
survives every contest, and is the same whatever you are operating. A
callsign, a keyer port, a cluster host.

**CONTEST** -- a property of the CONTEST. It is captured into the contest
database and deliberately kept OUT of the station settings file, because
the contest chooses it and nothing sets it back afterwards. Whether a
multiplier counts per band, what a QSO is worth, which bands are in play.

The test for which one a setting is: **if the contest file assigns it and
nothing ever restores it, it is the contest's.** That is why the band
enables are contest-scoped even though they look like station preferences --
the contest definition assigns all three the moment a contest loads.

## A name that misleads, and is on its way out

`Config.<field>` in the source is **not** the contest config. It is a global
record variable holding station settings, and it exists only because the
config array is a table of ADDRESSES -- a record field has one at link time
where a property does not. It is a staging post: every row that reaches the
settings model leaves the record, and it is down to a handful of fields.
Read `Config.X` as "a station setting that has not finished moving yet".

## Settings that have moved (335)

These are published properties. The command name is DERIVED from the
property path unless an alias says otherwise, and an alias exists only
where the historic name cannot be derived -- a hyphen, a subject that
comes last, a word run together.

| Command | Also accepted as | Scope | Lives at | Type | Notes |
|---|---|---|---|---|---|
| `ALERT COLOR` |  | global | `Settings.MainWindow.AlertColor` | string |  |
| `ALL CW MESSAGES CHAINABLE` |  | global | `Settings.Cw.AllMessagesChainable` | boolean |  |
| `ALLOW AUTO UPDATE` |  | global | `Settings.Network.AllowAutoUpdate` | boolean |  |
| `ALT-D BUFFER ENABLE` |  | global | `Settings.AltD.BufferEnable` | boolean |  |
| `ALT-D CQ ENABLE` |  | global | `Settings.AltD.CqEnable` | boolean |  |
| `ALWAYS CALL BLIND CQ` |  | global | `Settings.Cq.AlwaysCallBlind` | boolean |  |
| `ASK FOR FREQUENCIES` |  | global | `Settings.Operating.AskForFrequencies` | boolean |  |
| `AUTO CALL TERMINATE` |  | global | `Settings.Cq.AutoCallTerminate` | boolean |  |
| `AUTO DISPLAY DUPE QSO` |  | global | `Settings.DupeSheet.AutoDisplayQso` | boolean |  |
| `AUTO DUPE ENABLE CQ` |  | **CONTEST** | `Settings.AutoDupe.EnableCq` | boolean |  |
| `AUTO DUPE ENABLE S AND P` |  | **CONTEST** | `Settings.AutoDupe.EnableSAndP` | boolean |  |
| `AUTO QSL INTERVAL` |  | global | `Settings.Message.AutoQslInterval` | TAutoQslInterval |  |
| `AUTO QSO NUMBER DECREMENT` |  | global | `Settings.Operating.AutoQsoNumberDecrement` | boolean |  |
| `AUTO RETURN TO CQ MODE` |  | global | `Settings.Cq.AutoReturnToMode` | boolean |  |
| `AUTO S&P ENABLE` |  | global | `Settings.AutoSap.Enable` | boolean |  |
| `AUTO S&P ENABLE SENSITIVITY` |  | global | `Settings.AutoSap.Sensitivity` | TAutoSapSensitivity |  |
| `AUTO SEND CHARACTER COUNT` |  | global | `Settings.Cw.AutoSendCharacterCount` | TAutoSendCharacterCount |  |
| `AUTO TIME INCREMENT` |  | global | `Settings.Operating.AutoTimeIncrement` | TAutoTimeIncrement |  |
| `AUTO-CQ DELAY TIME` |  | global | `Settings.Cq.AutoDelay` | TAutoCqDelay |  |
| `BACKUP DESTINATION` | `BACKUP LOG FILE NAME` | global | `Settings.Log.BackupDestination` | string |  |
| `BACKUP LOG FREQUENCY` |  | global | `Settings.Log.BackupFrequency` | TBackupLogFrequency |  |
| `BAND` |  | **CONTEST** | `Settings.Contest.Band` | string |  |
| `BAND MAP ACTIVE BAND COLOR` |  | global | `Settings.BandMap.ActiveBandColor` | string |  |
| `BAND MAP ALL BANDS` |  | global | `Settings.BandMap.AllBands` | boolean |  |
| `BAND MAP ALL MODES` |  | global | `Settings.BandMap.AllModes` | boolean |  |
| `BAND MAP CALL WINDOW ENABLE` |  | global | `Settings.BandMap.CallWindowEnable` | boolean |  |
| `BAND MAP CENTER ON RADIO` |  | global | `Settings.BandMap.CenterOnRadio` | boolean |  |
| `BAND MAP CLICK GOES TO EXCHANGE` |  | global | `Settings.BandMap.ClickGoesToExchange` | boolean |  |
| `BAND MAP DECAY TIME` |  | global | `Settings.BandMap.DecayTime` | TBandMapDecayTime |  |
| `BAND MAP DISPLAY CQ` |  | global | `Settings.BandMap.DisplayCQ` | boolean |  |
| `BAND MAP DISPLAY GHZ` |  | global | `Settings.BandMap.DisplayGhz` | boolean |  |
| `BAND MAP DISPLAY LIMIT` |  | global | `Settings.BandMap.DisplayLimit` | TBandMapDisplayLimit |  |
| `BAND MAP DUPE COLOR` |  | global | `Settings.BandMap.DupeColor` | string |  |
| `BAND MAP DUPE DISPLAY` |  | global | `Settings.BandMap.DupeDisplay` | boolean |  |
| `BAND MAP FILTER OUT DIGITAL` |  | global | `Settings.BandMap.FilterOutDigital` | boolean |  |
| `BAND MAP GUARD BAND` |  | global | `Settings.BandMap.GuardBand` | TBandMapGuardBand |  |
| `BAND MAP ITEM HEIGHT` |  | global | `Settings.BandMap.ItemHeight` | TBandMapItemHeight |  |
| `BAND MAP ITEM WIDTH` |  | global | `Settings.BandMap.ItemWidth` | TBandMapItemWidth |  |
| `BAND MAP MULT COLOR` |  | global | `Settings.BandMap.MultColor` | string |  |
| `BAND MAP MULTS ONLY` |  | global | `Settings.BandMap.MultsOnly` | boolean |  |
| `BAND MAP OTHER BAND COLOR` |  | global | `Settings.BandMap.OtherBandColor` | string |  |
| `BAND MAP SELECTION COLOR` |  | global | `Settings.BandMap.SelectionColor` | string |  |
| `BAND MAP SIZE` |  | global | `Settings.BandMap.Size` | TBandMapSize |  |
| `BAND MAP SO2R DISPLAY` |  | global | `Settings.BandMap.So2rDisplay` | boolean |  |
| `BAND MAP SORT BY BEAM HEADING` |  | global | `Settings.BandMap.SortByBeamHeading` | boolean |  |
| `BAND MAP SPECIAL CALL BONUS STATIONS` |  | global | `Settings.BandMap.SpecialCallBonusStations` | boolean |  |
| `BAND MAP SPECIAL CALL COLOR` |  | global | `Settings.BandMap.SpecialCallColor` | string |  |
| `BAND MAP SPLIT MODE` |  | global | `Settings.BandMap.SplitMode` | BandMapSplitModeType |  |
| `BAND MAP VFO MARKER COLOR` |  | global | `Settings.BandMap.VfoMarkerColor` | string |  |
| `BAND MAP WORKED MULT COLOR` |  | global | `Settings.BandMap.WorkedMultColor` | string |  |
| `BAND MAP WORKED MULT LIMIT` |  | global | `Settings.BandMap.WorkedMultLimit` | TBandMapWorkedMultLimit |  |
| `BEEP ENABLE` |  | global | `Settings.Operating.BeepEnable` | boolean |  |
| `BEEP EVERY 10 QSOS` |  | global | `Settings.Log.BeepEvery10Qsos` | boolean |  |
| `BOLD FONT` |  | global | `Settings.Font.Bold` | boolean |  |
| `BROADCAST ALL PACKET DATA` |  | global | `Settings.Cluster.BroadcastAllPacketData` | boolean |  |
| `CALL HISTORY FILENAME` |  | **CONTEST** | `Settings.Contest.CallHistoryFilename` | string |  |
| `CALL OK NOW CW MESSAGE` | `CALL OK NOW MESSAGE` | **CONTEST** | `Settings.Messages.CallOkNowCw` | string |  |
| `CALL OK NOW DIG MESSAGE` |  | **CONTEST** | `Settings.Messages.CallOkNowDigital` | string |  |
| `CALL OK NOW SSB MESSAGE` |  | **CONTEST** | `Settings.Messages.CallOkNowSsb` | string |  |
| `CALL WINDOW SHOW ALL SPOTS` |  | global | `Settings.CallWindow.ShowAllSpots` | boolean |  |
| `CALLSIGN UPDATE ENABLE` |  | global | `Settings.CallWindow.CallsignUpdateEnable` | boolean | moved 2026-09-12, and now defaults TRUE |
| `CATEGORY-ASSISTED` |  | **CONTEST** | `Settings.Contest.CategoryAssisted` | tCategoryAssisted |  |
| `CATEGORY-BAND` |  | **CONTEST** | `Settings.Contest.CategoryBand` | tCategoryBand |  |
| `CATEGORY-MODE` |  | **CONTEST** | `Settings.Contest.CategoryMode` | tCategoryMode |  |
| `CATEGORY-OPERATOR` |  | **CONTEST** | `Settings.Contest.CategoryOperator` | tCategoryOperator |  |
| `CATEGORY-OVERLAY` |  | **CONTEST** | `Settings.Contest.CategoryOverlay` | string |  |
| `CATEGORY-POWER` |  | **CONTEST** | `Settings.Contest.CategoryPower` | tCategoryPower |  |
| `CATEGORY-STATION` |  | **CONTEST** | `Settings.Contest.CategoryStation` | string |  |
| `CATEGORY-TRANSMITTER` |  | **CONTEST** | `Settings.Contest.CategoryTransmitter` | tCategoryTransmitter |  |
| `CHECK LOG FILE SIZE` |  | global | `Settings.Log.CheckFileSize` | boolean |  |
| `CLUSTER AUTO SELF SPOT` |  | global | `Settings.Cluster.AutoSelfSpot` | boolean |  |
| `CLUSTER SELF SPOT INTERVAL` |  | global | `Settings.Cluster.SelfSpotInterval` | TSelfSpotMinutes |  |
| `CLUSTER SPOT COMMENT MULTIPLIER` |  | global | `Settings.Cluster.SpotCommentMultiplier` | boolean |  |
| `CODE SPEED` |  | global | `Settings.Cw.CodeSpeed` | TCwCodeSpeed |  |
| `COLUMN AUTOSIZE` |  | global | `Settings.Log.ColumnAutoSize` | boolean |  |
| `COMPLETE CALLSIGN MASK` |  | global | `Settings.CallWindow.CompleteCallsignMask` | string |  |
| `COMPUTER ID` |  | global | `Settings.Computer.Id` | AnsiChar |  |
| `COMPUTER NAME` |  | global | `Settings.Computer.Name` | string |  |
| `CONFIRM EDIT CHANGES` |  | global | `Settings.Log.ConfirmEditChanges` | boolean |  |
| `CONNECTION AT STARTUP` |  | global | `Settings.Cluster.ConnectionAtStartup` | boolean |  |
| `CONTACTS PER PAGE` |  | **CONTEST** | `Settings.Contest.ContactsPerPage` | TContactsPerPage |  |
| `CONTEST` |  | **CONTEST** | `Settings.Contest.ContestToken` | string |  |
| `CONTEST NAME` |  | **CONTEST** | `Settings.Contest.Name` | string |  |
| `CONTEST TITLE` |  | **CONTEST** | `Settings.Contest.Title` | string |  |
| `COUNT DOMESTIC COUNTRIES` |  | **CONTEST** | `Settings.Contest.CountDomesticCountries` | boolean |  |
| `CQ CW EXCHANGE` | `CQ EXCHANGE` | **CONTEST** | `Settings.Messages.CqExchangeCw` | string |  |
| `CQ CW EXCHANGE NAME KNOWN` | `CQ EXCHANGE NAME KNOWN` | **CONTEST** | `Settings.Messages.CqExchangeCwNameKnown` | string |  |
| `CQ DIG EXCHANGE` |  | **CONTEST** | `Settings.Messages.CqExchangeDigital` | string |  |
| `CQ DIG EXCHANGE NAME KNOWN` |  | **CONTEST** | `Settings.Messages.CqExchangeDigitalNameKnown` | string |  |
| `CQ SSB EXCHANGE` |  | **CONTEST** | `Settings.Messages.CqExchangeSsb` | string |  |
| `CQ SSB EXCHANGE NAME KNOWN` |  | **CONTEST** | `Settings.Messages.CqExchangeSsbNameKnown` | string |  |
| `CTY UPDATE CHECK ON STARTUP` |  | global | `Settings.Country.UpdateCheckOnStartup` | boolean |  |
| `CUSTOM INITIAL EXCHANGE STRING` |  | **CONTEST** | `Settings.Contest.CustomInitialExchangeString` | string |  |
| `CUSTOM USER STRING` |  | global | `Settings.Operating.CustomUserString` | string |  |
| `CW CT SPACING` |  | global | `Settings.Cw.CtSpacing` | boolean |  |
| `CW ENABLE` |  | global | `Settings.Cw.Enable` | boolean |  |
| `CW SPEED FROM DATABASE` |  | global | `Settings.Cw.SpeedFromDatabase` | boolean |  |
| `CW SPEED INCREMENT` |  | global | `Settings.Cw.SpeedIncrement` | TCwSpeedIncrement |  |
| `CW TIMING LOG` |  | global | `Settings.Cw.TimingLog` | boolean |  |
| `CW TONE` |  | global | `Settings.Cw.Tone` | TCwTone |  |
| `DE ENABLE` |  | global | `Settings.Message.DeEnable` | boolean |  |
| `DEBUG LOG LEVEL` |  | global | `Settings.Log.DebugLevel` | tLogLevels |  |
| `DIGITAL CUT NUMBERS` |  | global | `Settings.Digital.CutNumbers` | boolean |  |
| `DIGITAL ENGINE` |  | global | `Settings.Digital.SelectedEngine` | string |  |
| `DIGITAL FLDIGI HOST` |  | global | `Settings.Digital.FldigiHost` | string |  |
| `DIGITAL FLDIGI PORT` |  | global | `Settings.Digital.FldigiPort` | TFldigiPort |  |
| `DIGITAL LEADING ZERO CHARACTER` |  | global | `Settings.Digital.LeadingZeroCharacter` | AnsiChar |  |
| `DIGITAL MMTTY OWNS PTT PORT` |  | global | `Settings.Digital.MmttyOwnsPttPort` | boolean |  |
| `DIGITAL MODE ENABLE` |  | **CONTEST** | `Settings.Contest.DigitalModeEnable` | boolean |  |
| `DIGITAL PROGRAM PATH` | `MMTTY ENGINE` | global | `Settings.Digital.ProgramPath` | string |  |
| `DIGITAL RIGHT CLICK SENDS ENTER` |  | global | `Settings.Digital.RightClickSendsEnter` | boolean |  |
| `DISPLAY LANGUAGE` |  | global | `Settings.Display.Language` | string |  |
| `DISPLAY MAC APPEARANCE` |  | global | `Settings.Display.MacAppearance` | TMacAppearance |  |
| `DISTANCE MODE` |  | global | `Settings.Log.DistanceMode` | DistanceDisplayType |  |
| `DIT DAH RATIO` |  | global | `Settings.Cw.DitDahRatio` | TCwDitDahRatio |  |
| `DOMESTIC FILENAME` |  | **CONTEST** | `Settings.Contest.DomesticFilename` | string |  |
| `DUPE CHECK SOUND` |  | global | `Settings.Operating.DupeCheckSound` | DupeCheckSoundType |  |
| `DUPE SHEET AUTO RESET` |  | global | `Settings.DupeSheet.AutoReset` | boolean |  |
| `DVK ENABLE` |  | global | `Settings.Dvk.Enable` | boolean |  |
| `DVK LOCALIZED MESSAGES ENABLE` |  | global | `Settings.Dvk.LocalizedMessagesEnable` | boolean |  |
| `DVK PATH` |  | global | `Settings.Dvk.Path` | string |  |
| `DVK RECORDER` |  | global | `Settings.Dvk.Recorder` | string |  |
| `ENABLE N1MM LOG LISTENER` |  | global | `Settings.Wsjtx.N1mmListenerEnabled` | boolean |  |
| `ENFORCE VALID CALLSIGN` |  | global | `Settings.CallWindow.EnforceValidCallsign` | boolean |  |
| `ESCAPE EXITS SEARCH AND POUNCE` |  | global | `Settings.Cq.EscapeExitsSearchAndPounce` | boolean |  |
| `EXCHANGE MEMORY ENABLE` |  | **CONTEST** | `Settings.Contest.ExchangeMemoryEnable` | boolean |  |
| `EXTERNAL LOGGER` |  | global | `Settings.ExternalLogger.LoggerType` | string |  |
| `EXTERNAL LOGGER ACCOUNT ID` |  | global | `Settings.ExternalLogger.AccountId` | string |  |
| `EXTERNAL LOGGER ADDRESS` |  | global | `Settings.ExternalLogger.Address` | string |  |
| `EXTERNAL LOGGER API KEY` |  | global | `Settings.ExternalLogger.ApiKey` | TSecretText |  |
| `EXTERNAL LOGGER ENABLED` |  | global | `Settings.ExternalLogger.Enabled` | boolean |  |
| `EXTERNAL LOGGER LOGBOOK ID` |  | global | `Settings.ExternalLogger.LogbookId` | string |  |
| `EXTERNAL LOGGER PORT` |  | global | `Settings.ExternalLogger.Port` | integer |  |
| `FARNSWORTH ENABLE` |  | global | `Settings.Cw.FarnsworthEnable` | boolean |  |
| `FARNSWORTH SPEED` |  | global | `Settings.Cw.FarnsworthSpeed` | TCwFarnsworthSpeed |  |
| `FONT SIZE` |  | global | `Settings.Font.Size` | TMainFontSize |  |
| `FREQUENCY MEMORY ENABLE` |  | global | `Settings.Operating.FrequencyMemoryEnable` | boolean |  |
| `GRID MAP CENTER` |  | global | `Settings.GridMap.Center` | string |  |
| `HAMSCORE ENABLE` |  | **CONTEST** | `Settings.Contest.HamscoreEnable` | boolean | moved 2026-09-12; URL and credentials stay with the station |
| `HAMSCORE PASSWORD` |  | global | `Settings.Hamscore.Password` | TSecretText |  |
| `HAMSCORE SEND CONTACT INFO` |  | global | `Settings.Hamscore.SendContactInfo` | boolean |  |
| `HAMSCORE URL` |  | global | `Settings.Hamscore.Url` | string |  |
| `HAMSCORE URL DEFAULT MIGRATED` |  | global | `Settings.Hamscore.UrlDefaultMigrated` | boolean |  |
| `HAMSCORE USERNAME` |  | global | `Settings.Hamscore.Username` | TCaseSensitiveText |  |
| `HAMSCORE VERIFY SERVER` |  | global | `Settings.Hamscore.VerifyServer` | boolean |  |
| `HAND LOG MODE` |  | global | `Settings.Operating.HandLogMode` | boolean |  |
| `HF BAND ENABLE` |  | **CONTEST** | `Settings.Bands.HfEnabled` | boolean |  |
| `HOUR DISPLAY` |  | global | `Settings.MainWindow.HourDisplay` | HourDisplayType |  |
| `IE SWITCH` |  | global | `Settings.Operating.IeSwitch` | boolean |  |
| `IN BAND LOCKOUT` |  | global | `Settings.So2r.InBandLockout` | boolean |  |
| `INCLUDE F-KEY NUMBER` |  | global | `Settings.Cw.IncludeFKeyNumber` | boolean |  |
| `INCREMENT TIME ENABLE` |  | global | `Settings.Operating.IncrementTimeEnable` | boolean |  |
| `INITIAL EXCHANGE CURSOR POS` |  | **CONTEST** | `Settings.Contest.InitialExchangeCursorPos` | string |  |
| `INITIAL EXCHANGE FILENAME` |  | **CONTEST** | `Settings.Contest.InitialExchangeFilename` | string |  |
| `INITIAL EXCHANGE OVERWRITE` |  | **CONTEST** | `Settings.Contest.InitialExchangeOverwrite` | boolean |  |
| `INITIAL EXCHANGE SOURCE` |  | **CONTEST** | `Settings.Contest.InitialExchangeSource` | string |  |
| `INSERT MODE` |  | global | `Settings.CallWindow.InsertMode` | boolean |  |
| `INTERCOM FILE ENABLE` |  | global | `Settings.Network.IntercomFileEnable` | boolean |  |
| `KEYPAD CW MEMORIES` |  | global | `Settings.Cw.KeypadMemories` | boolean |  |
| `LEADING ZERO CHARACTER` |  | global | `Settings.Cw.LeadingZeroCharacter` | AnsiChar |  |
| `LEADING ZEROS` |  | global | `Settings.Cw.LeadingZeros` | TCwLeadingZeros |  |
| `LEAVE CURSOR IN CALL WINDOW` |  | global | `Settings.CallWindow.LeaveCursor` | boolean |  |
| `LITERAL DOMESTIC QTH` |  | **CONTEST** | `Settings.Contest.LiteralDomesticQth` | boolean |  |
| `LOG FREQUENCY ENABLE` |  | global | `Settings.Log.FrequencyEnable` | boolean |  |
| `LOG RS SENT` |  | global | `Settings.Log.RsSent` | TLogRsSent |  |
| `LOG RST SENT` |  | global | `Settings.Log.RstSent` | TLogRstSent |  |
| `LOG SUB TITLE` |  | global | `Settings.Operating.LogSubTitle` | string |  |
| `LOG WITH SINGLE ENTER` |  | global | `Settings.Log.WithSingleEnter` | boolean |  |
| `LOOK FOR RST SENT` |  | global | `Settings.Log.LookForRstSent` | boolean |  |
| `MAIN CALLSIGN` |  | global | `Settings.My.MainCallsign` | string |  |
| `MAIN FONT` |  | global | `Settings.Font.Face` | string |  |
| `MESSAGE ENABLE` |  | global | `Settings.Message.Enable` | boolean |  |
| `MINITOUR DURATION` |  | **CONTEST** | `Settings.Contest.MinitourDuration` | TTourDuration |  |
| `MISSINGCALLSIGNS FILE ENABLE` |  | global | `Settings.Dvk.MissingCallsignsFileEnable` | boolean |  |
| `MODE` |  | **CONTEST** | `Settings.Contest.Mode` | string |  |
| `MULT BY BAND` |  | **CONTEST** | `Settings.Mult.ByBand` | boolean |  |
| `MULT BY MODE` |  | **CONTEST** | `Settings.Mult.ByMode` | boolean |  |
| `MULT REPORT MINIMUM BANDS` |  | **CONTEST** | `Settings.Contest.MultReportMinimumBands` | integer |  |
| `MULT SHEET AUTO RESET` |  | **CONTEST** | `Settings.Mult.SheetAutoReset` | boolean |  |
| `MULTI MULTS ONLY` |  | global | `Settings.Network.MultiMultsOnly` | boolean |  |
| `MULTIPLE BANDS` |  | **CONTEST** | `Settings.Contest.MultipleBands` | boolean |  |
| `MULTIPLE MODES` |  | **CONTEST** | `Settings.Contest.MultipleModes` | boolean |  |
| `MY CALL` |  | global | `Settings.My.Call` | string |  |
| `MY CHECK` |  | global | `Settings.My.Check` | string |  |
| `MY CONTINENT` |  | **CONTEST** | `Settings.Contest.MyContinent` | string |  |
| `MY COUNTRY` |  | global | `Settings.My.Country` | string |  |
| `MY FD CLASS` |  | global | `Settings.My.FdClass` | string |  |
| `MY FOC NUMBER` |  | global | `Settings.My.FocNumber` | string |  |
| `MY GRID` |  | global | `Settings.My.Grid` | string |  |
| `MY IOTA` |  | global | `Settings.My.Iota` | string |  |
| `MY ITU ZONE` |  | global | `Settings.My.ItuZone` | TMyItuZone |  |
| `MY LICENSE YEAR` |  | global | `Settings.My.LicenseYear` | string |  |
| `MY MEMBER NO` |  | global | `Settings.My.MemberNo` | string |  |
| `MY NAME` |  | global | `Settings.My.Name` | string |  |
| `MY PARK` |  | global | `Settings.My.Park` | string |  |
| `MY POSTAL CODE` |  | global | `Settings.My.PostalCode` | string |  |
| `MY POWER CLASS` | `MY POWER` | global | `Settings.My.PowerClass` | string |  |
| `MY PREC` |  | global | `Settings.My.Prec` | string |  |
| `MY PREFECTURE` |  | global | `Settings.My.Prefecture` | string |  |
| `MY SECTION` |  | global | `Settings.My.Section` | string |  |
| `MY STATE` | `MY QTH` | global | `Settings.My.State` | string |  |
| `MY ZONE` |  | global | `Settings.My.Zone` | string |  |
| `N1MM LISTEN ADDRESS` |  | global | `Settings.Wsjtx.N1mmListenAddress` | string |  |
| `NAME FLAG ENABLE` |  | global | `Settings.Scp.NameFlagEnable` | boolean |  |
| `NET STATUS UPDATE INTERVAL` |  | global | `Settings.Network.StatusUpdateInterval` | TNetStatusInterval |  |
| `NETWORK AUTO CONNECT` |  | global | `Settings.Network.AutoConnect` | boolean |  |
| `NETWORK HTTP TRANSPORT` |  | global | `Settings.Network.HttpTransport` | string |  |
| `NETWORK SHARE SPOTS` |  | global | `Settings.Network.ShareSpots` | boolean |  |
| `NO BORDER` |  | global | `Settings.MainWindow.NoBorder` | boolean |  |
| `NO CAPTION` |  | global | `Settings.MainWindow.NoCaption` | boolean |  |
| `NO COLUMN HEADER` |  | global | `Settings.MainWindow.NoColumnHeader` | boolean |  |
| `NO LOG` |  | global | `Settings.Log.Disabled` | boolean |  |
| `NO POLL DURING PTT` |  | global | `Settings.Ptt.NoPollDuring` | boolean |  |
| `OPERATING STANDARD EDIT KEYS` |  | global | `Settings.Operating.StandardEditKeys` | boolean |  |
| `PADDLE MONITOR TONE` |  | global | `Settings.Paddle.MonitorTone` | TPaddleMonitorTone |  |
| `PADDLE PTT HOLD COUNT` |  | global | `Settings.Paddle.PttHoldCount` | TPaddlePttHoldCount |  |
| `PADDLE SPEED` |  | global | `Settings.Paddle.Speed` | TPaddleSpeed |  |
| `PARTIAL CALL ENABLE` |  | global | `Settings.CallWindow.PartialCallEnable` | boolean |  |
| `POSSIBLE CALL ACCEPT KEY` |  | global | `Settings.PossibleCall.AcceptKey` | Char |  |
| `POSSIBLE CALL LEFT KEY` |  | global | `Settings.PossibleCall.LeftKey` | Char |  |
| `POSSIBLE CALL MODE` |  | global | `Settings.Scp.PossibleCallMode` | PossibleCallActionType |  |
| `POSSIBLE CALL RIGHT KEY` |  | global | `Settings.PossibleCall.RightKey` | Char |  |
| `POSSIBLE CALLS` |  | global | `Settings.PossibleCall.Enable` | boolean |  |
| `PSTROTATOR IP ADDRESS` |  | global | `Settings.Rotator.IpAddress` | string |  |
| `PSTROTATOR UDP PORT` |  | global | `Settings.Rotator.UdpPort` | TRotatorUdpPort |  |
| `PTT ENABLE` |  | global | `Settings.Ptt.Enable` | boolean |  |
| `PTT LOCKOUT` |  | global | `Settings.Ptt.Lockout` | boolean |  |
| `PTT TURN ON DELAY` |  | global | `Settings.Ptt.TurnOnDelay` | TPttTurnOnDelay |  |
| `PTT TX INHIBIT BEEP` |  | global | `Settings.Ptt.TxInhibitBeep` | boolean |  |
| `PTT VIA COMMANDS` |  | global | `Settings.Ptt.ViaCommands` | boolean |  |
| `QSL CW MESSAGE` | `QSL MESSAGE` | **CONTEST** | `Settings.Messages.QslCw` | string |  |
| `QSL DIG MESSAGE` |  | **CONTEST** | `Settings.Messages.QslDigital` | string |  |
| `QSL MODE` |  | **CONTEST** | `Settings.Contest.QslMode` | string |  |
| `QSL SSB MESSAGE` |  | **CONTEST** | `Settings.Messages.QslSsb` | string |  |
| `QSO BEFORE CW MESSAGE` | `QSO BEFORE MESSAGE` | **CONTEST** | `Settings.Messages.QsoBeforeCw` | string |  |
| `QSO BEFORE DIG MESSAGE` |  | **CONTEST** | `Settings.Messages.QsoBeforeDigital` | string |  |
| `QSO BEFORE SSB MESSAGE` |  | **CONTEST** | `Settings.Messages.QsoBeforeSsb` | string |  |
| `QSO BY BAND` |  | **CONTEST** | `Settings.Qso.ByBand` | boolean |  |
| `QSO BY MODE` |  | **CONTEST** | `Settings.Qso.ByMode` | boolean |  |
| `QSO NUMBER BY BAND` |  | **CONTEST** | `Settings.Contest.QsoNumberByBand` | boolean |  |
| `QSO POINTS DOMESTIC CW` |  | **CONTEST** | `Settings.Qso.PointsDomesticCw` | TQsoPoints |  |
| `QSO POINTS DOMESTIC PHONE` |  | **CONTEST** | `Settings.Qso.PointsDomesticPhone` | TQsoPoints |  |
| `QSO POINTS DX CW` |  | **CONTEST** | `Settings.Qso.PointsDxCw` | TQsoPoints |  |
| `QSO POINTS DX PHONE` |  | **CONTEST** | `Settings.Qso.PointsDxPhone` | TQsoPoints |  |
| `QSX ENABLE` |  | global | `Settings.Qsx.Enable` | boolean |  |
| `QSY INACTIVE RADIO` |  | global | `Settings.So2r.QsyInactiveRadio` | boolean |  |
| `QTC ENABLE` |  | **CONTEST** | `Settings.Qtc.Enable` | boolean |  |
| `QTC EXTRA SPACE` |  | **CONTEST** | `Settings.Qtc.ExtraSpace` | boolean |  |
| `QTC MINUTES` |  | **CONTEST** | `Settings.Qtc.Minutes` | boolean |  |
| `QTC QRS` |  | **CONTEST** | `Settings.Qtc.Qrs` | boolean |  |
| `QUESTION MARK CHAR` |  | global | `Settings.Cw.QuestionMarkChar` | Char |  |
| `QUICK QSL CW MESSAGE` | `QUICK QSL CW MESSAGE1, QUICK QSL MESSAGE 1` | **CONTEST** | `Settings.Messages.QuickQslCw1` | string |  |
| `QUICK QSL DIG MESSAGE` |  | **CONTEST** | `Settings.Messages.QuickQslDigital` | string |  |
| `QUICK QSL KEY 1` |  | global | `Settings.Message.QuickQslKey1` | Char |  |
| `QUICK QSL KEY 2` |  | global | `Settings.Message.QuickQslKey2` | Char |  |
| `QUICK QSL MESSAGE 2` |  | **CONTEST** | `Settings.Messages.QuickQslCw2` | string |  |
| `QUICK QSL SSB MESSAGE` |  | **CONTEST** | `Settings.Messages.QuickQslSsb` | string |  |
| `QZB RANDOM OFFSET ENABLE` |  | global | `Settings.Qzb.RandomOffsetEnable` | boolean |  |
| `R150S MODE` |  | **CONTEST** | `Settings.Contest.R150SMode` | boolean |  |
| `RADIUS OF EARTH` |  | global | `Settings.GridMap.RadiusOfEarth` | double |  |
| `RANDOM CQ MODE` |  | global | `Settings.Cq.RandomMode` | boolean |  |
| `RATE DISPLAY` |  | global | `Settings.MainWindow.RateDisplay` | RateDisplayType |  |
| `REMAINING MULT DISPLAY MODE` |  | global | `Settings.RemainingMults.DisplayMode` | RemainingMultDisplayModeType |  |
| `REPEAT S&P CW EXCHANGE` | `REPEAT S&P EXCHANGE` | **CONTEST** | `Settings.Messages.RepeatSpExchangeCw` | string |  |
| `REPEAT S&P DIG EXCHANGE` |  | **CONTEST** | `Settings.Messages.RepeatSpExchangeDigital` | string |  |
| `REPEAT S&P SSB EXCHANGE` |  | **CONTEST** | `Settings.Messages.RepeatSpExchangeSsb` | string |  |
| `REVERSE INITIAL EX` |  | global | `Settings.InitialExchange.Reverse` | boolean |  |
| `RFOBL MODE` |  | **CONTEST** | `Settings.Contest.RfoblMode` | boolean |  |
| `ROTATOR PORT` |  | global | `Settings.Rotator.Port` | string |  |
| `ROTATOR TYPE` |  | global | `Settings.Rotator.RotatorType` | string |  |
| `S&P CW EXCHANGE` | `S&P EXCHANGE` | **CONTEST** | `Settings.Messages.SpExchangeCw` | string |  |
| `S&P DIG EXCHANGE` |  | **CONTEST** | `Settings.Messages.SpExchangeDigital` | string |  |
| `S&P SSB EXCHANGE` |  | **CONTEST** | `Settings.Messages.SpExchangeSsb` | string |  |
| `SAY HI ENABLE` |  | global | `Settings.SayHi.Enable` | boolean |  |
| `SAY HI RATE CUTOFF` |  | global | `Settings.SayHi.RateCutoff` | TSayHiRateCutoff |  |
| `SCORE POSTING URL` |  | global | `Settings.Score.PostingUrl` | string |  |
| `SCORE POSTING URL DEFAULT MIGRATED` |  | global | `Settings.Score.PostingUrlDefaultMigrated` | boolean |  |
| `SCORE READING URL` |  | global | `Settings.Score.ReadingUrl` | string |  |
| `SCORE VERIFY SERVER` |  | global | `Settings.Score.VerifyServer` | boolean |  |
| `SCP COUNTRY STRING` |  | global | `Settings.Scp.CountryString` | string |  |
| `SCP MINIMUM LETTERS` |  | global | `Settings.Scp.MinimumLetters` | integer |  |
| `SEND COMPLETE FOUR LETTER CALL` |  | global | `Settings.Cw.SendCompleteFourLetterCall` | boolean |  |
| `SERVER ADDRESS` |  | global | `Settings.Server.Address` | string |  |
| `SERVER AUTO SYNCHRONIZE LOG ON CONNECT` |  | global | `Settings.Server.AutoSynchronizeLogOnConnect` | boolean |  |
| `SERVER PASSWORD` |  | global | `Settings.Server.Password` | TSecretText |  |
| `SERVER PORT` |  | global | `Settings.Server.Port` | TServerPort |  |
| `SERVER TAILCAT ADDRESS` |  | global | `Settings.Server.TailcatAddress` | TSecretText |  |
| `SERVER USE TAILCAT` |  | global | `Settings.Server.UseTailcat` | boolean |  |
| `SHIFT KEY ENABLE` |  | global | `Settings.Operating.ShiftKeyEnable` | boolean |  |
| `SHORT 0` |  | global | `Settings.Cw.Short0` | AnsiChar |  |
| `SHORT 1` |  | global | `Settings.Cw.Short1` | AnsiChar |  |
| `SHORT 2` |  | global | `Settings.Cw.Short2` | AnsiChar |  |
| `SHORT 9` |  | global | `Settings.Cw.Short9` | AnsiChar |  |
| `SHORT INTEGERS` |  | global | `Settings.Cw.ShortIntegers` | boolean |  |
| `SHOW CONTEST TIME LEFT` |  | global | `Settings.MainWindow.ShowContestTimeLeft` | boolean |  |
| `SHOW DOMESTIC MULTIPLIER NAME` |  | global | `Settings.RemainingMults.ShowDomesticName` | boolean |  |
| `SHOW FREQUENCY IN LOG` |  | global | `Settings.Log.ShowFrequency` | boolean |  |
| `SHOW GRIDLINES` |  | global | `Settings.MainWindow.ShowGridlines` | boolean |  |
| `SHOW TYPED CALLSIGN` |  | global | `Settings.Network.ShowTypedCallsign` | boolean |  |
| `SINGLE BAND SCORE` |  | **CONTEST** | `Settings.Contest.SingleBandScore` | string |  |
| `SKIP ACTIVE BAND` |  | global | `Settings.So2r.SkipActiveBand` | boolean |  |
| `SLASH MARK CHAR` |  | global | `Settings.Cw.SlashMarkChar` | Char |  |
| `SPACE BAR DUPE CHECK ENABLE` |  | global | `Settings.CallWindow.SpaceBarDupeCheck` | boolean |  |
| `SPOT COLLECTOR ENABLED` |  | global | `Settings.SpotCollector.Enabled` | boolean |  |
| `SPRINT QSY RULE` |  | **CONTEST** | `Settings.Contest.SprintQsyRule` | boolean |  |
| `START SENDING NOW KEY` |  | global | `Settings.Cw.StartSendingNowKey` | Char |  |
| `STATIONS CALLSIGNS MASK` |  | global | `Settings.Stations.CallsignsMask` | string |  |
| `STEREO PIN HIGH` |  | global | `Settings.Cw.StereoPinHigh` | boolean |  |
| `SWAP PACKET SPOT RADIOS` |  | global | `Settings.So2r.SwapPacketSpotRadios` | boolean |  |
| `SWAP PADDLES` |  | global | `Settings.Paddle.Swap` | boolean |  |
| `SWAP RADIO RELAY SENSE` |  | global | `Settings.So2r.SwapRelaySense` | boolean |  |
| `TELNET CONSOLE LINES` |  | global | `Settings.Telnet.ConsoleLines` | TTelnetConsoleLines |  |
| `TELNET SERVER` |  | global | `Settings.Telnet.Server` | string |  |
| `TEN MINUTE RULE` |  | global | `Settings.Operating.TenMinuteRule` | TenMinuteRuleType |  |
| `TUNE ALT-D ENABLE` |  | global | `Settings.Operating.TuneAltDEnable` | boolean |  |
| `TUNE WITH DITS` |  | global | `Settings.Cw.TuneWithDits` | boolean |  |
| `TWO RADIO MODE` |  | global | `Settings.So2r.TwoRadioMode` | boolean |  |
| `UNKNOWN COUNTRY FILE ENABLE` |  | global | `Settings.UnknownCountryFile.Enable` | boolean |  |
| `UNKNOWN COUNTRY FILE NAME` |  | global | `Settings.UnknownCountryFile.Name` | string |  |
| `UPDATE RESTART FILE ENABLE` |  | global | `Settings.Log.UpdateRestartFile` | boolean |  |
| `USE CALL HISTORY FILE` |  | **CONTEST** | `Settings.Contest.UseCallHistoryFile` | boolean |  |
| `USE RECORDED SIGNS` |  | global | `Settings.Dvk.UseRecordedSigns` | boolean |  |
| `USER INFO SHOWN` |  | global | `Settings.MainWindow.UserInfoShown` | UserInfoType |  |
| `VHF BAND ENABLE` |  | **CONTEST** | `Settings.Bands.VhfEnabled` | boolean |  |
| `WAIT FOR STRENGTH` |  | global | `Settings.So2r.WaitForStrength` | boolean |  |
| `WAKE UP TIME OUT` |  | global | `Settings.Operating.WakeUpTimeOut` | TWakeUpTimeOut |  |
| `WARC BAND ENABLE` |  | **CONTEST** | `Settings.Bands.WarcEnabled` | boolean |  |
| `WEIGHT` |  | global | `Settings.Cw.Weight` | double |  |
| `WILDCARD PARTIALS` |  | global | `Settings.CallWindow.WildcardPartials` | boolean |  |
| `WSJT-X BROADCAST PORT` |  | global | `Settings.Wsjtx.BroadcastPort` | TWsjtxPort |  |
| `WSJT-X ENABLED` |  | global | `Settings.Wsjtx.Enabled` | boolean |  |
| `WSJT-X MULTICAST GROUP` |  | global | `Settings.Wsjtx.MulticastGroup` | string |  |
| `WSJT-X RADIO CONTROL ENABLED` |  | global | `Settings.Wsjtx.RadioControlEnabled` | boolean |  |
| `WSJT-X SEND HIGHLIGHTS` |  | global | `Settings.Wsjtx.SendHighlights` | boolean |  |
| `YCCC SO2R ENABLE` |  | global | `Settings.Yccc.So2rEnable` | boolean |  |

## Settings still in the config array: none

The config array (`CFGCA`) was deleted on 2026-09-14. Every setting above
is a published property; a withdrawn command is a NAME in
`uCFG.RETIRED_COMMANDS`, accepted and ignored so an old file does not
raise "invalid statement in config file".

## The credentials

A credential is a `TSecretText` property. The settings file holds only
`<Name>Ref`, the setting's name; the value lives in the operating system's
vault (`uKeychain`), is masked in Preferences, and is never sent to a
multi-op peer -- all four from the one declaration.

## Notes whose row has gone

Kept, not dropped: each of these was written in the Notes column of a row
that no longer exists -- a setting retired or renamed since. Move it, act on
it, or delete it; the generator will not do either for you.

| Command | Notes |
|---|---|
| `MMTTY ENGINE` | Second name of DIGITAL PROGRAM PATH since 2026-12-13 (issue 460 stage 5); hand-edited, regenerate. |

## Regenerating this

It is generated from `uSettingsModel.pas` and `uCFG.pas`, and validated
against the frozen command vocabulary in `uTestSettingsModel.pas` -- which
is read out of the live settings object, so if the generator and the program
ever disagree, the generator is wrong. `tools/settings_inventory_doc.py`
makes that comparison every time it runs and refuses to write this file
when the two differ; when this file was written they agreed exactly on all
348 command names.

Run `python tools/settings_inventory_doc.py` from this checkout.

**The Notes column is carried forward when regenerating**: the generator
reads this file first and puts each note back against its command. A note
whose row has gone is listed under "Notes whose row has gone" rather than
dropped.
