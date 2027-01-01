program tr4w_unit_tests;

{
  TR4W Automated Unit Test Runner
  Delphi 7 — console application, no VCL.

  Usage:
    tr4w_unit_tests.exe
    Exit code 0 = all tests passed.
    Exit code 1 = one or more failures.

  DUnitX migration (Delphi 12 Phase 4):
    Replace the main block with:
      var Runner := TDUnitX.CreateRunner;
      Runner.Run;
    Add [TestFixture]/[Test] attributes to each suite class.
    Remove RegisterSuite calls and RunAllSuites.
}

{$APPTYPE CONSOLE}

(* THE LANGUAGE CATALOGUES, the same resource the app links -- so the tests of
  the Language setting's vocabulary and captions read what ships, rather than
  a list somebody typed. See uTestUILanguage. *)
{$R ..\..\res\tr4w_languages.res}

uses
(* cthreads MUST BE FIRST, AND ONLY ON UNIX (2026-09-08).

  FOUND BY RUNNING, NOT BY COMPILING. Everything built; the unit-test binary
  then died on its first line of work with

      ESyncObjectException: Failed to create OS basic event with name ""

  which reads like a bug in the empty name and is nothing of the kind. FPC's
  thread manager is PLUGGABLE, and on Unix the real one is installed by the
  side effect of LINKING cthreads. Without it `currenttm` stays the no-threads
  manager, whose NoBasicEventCreate simply `result:=nil` -- and TEvent.Create
  turns a nil handle into that exception, quoting the name it was given.

  So the name was a red herring; the thread manager was missing. TR4W creates
  six TEvents across the radio, keyer, HamScore, TCI, WebSocket and network
  paths, so the APP would have hit exactly the same wall at startup.

  IT HAS TO BE THE FIRST UNIT: cthreads installs the manager in its
  initialization section, and unit initialization runs in uses order. Anything
  above it that starts a thread or creates an event gets the no-threads
  manager. That is why it sits above Interfaces here rather than beside the
  other RTL units.

  Windows needs none of this -- the Win32 RTL has one thread manager, always
  installed -- so the gate is UNIX, not "not Windows": macOS needs it too. *)
{$IFDEF UNIX}
  cthreads,
  (* cwstring -- the UnicodeString manager. See the note in tr4w.lpr: without
    it the first UnicodeString/AnsiString conversion raises
    ENoWideStringSupport at RUN time, and a compile proves nothing either way.
    The tests are the one program here that a Unix CI box actually RUNS, so
    they are also the cheapest place for this to be caught next time. *)
  cwstring,
{$ENDIF}
   uTestOwnDesktop,   (* before Interfaces -- see the unit *)
{$IFDEF FPC}
   // The LCL is split into an interface half and a widgetset half, and linking
   // the first without the second fails with ~50 undefined WSRegisterXxx
   // symbols at LINK time -- long after every unit has compiled clean, which
   // makes it read like a corrupt build rather than a missing unit.
   //
   // The tests do not test any form.  They reach one TRANSITIVELY: a suite
   // links uCAT, uCAT uses uPrefsForm, and under FPC that is the LCL form.
   // So the whole widgetset comes along for the ride.  That is worth removing
   // -- a unit-test binary should not depend on a UI toolkit -- but the cut
   // belongs at the uCAT seam, not here, and not in the same change that got
   // the suite building again.
   Interfaces,
   (* Forms: only for Application.CaptureExceptions below (issue 311). *)
   Forms,
{$ENDIF}
   SysUtils,
   Log4D,
   MainUnit, uAppLogger,
   uTR4WTestFramework   in 'uTR4WTestFramework.pas',
   uIcomCIV             in '..\..\src\uIcomCIV.pas',
   uTestIcomCIV         in 'uTestIcomCIV.pas',
   uRadioBand           in '..\..\src\radioFactory\uRadioBand.pas',
   uTestRadioBand       in 'uTestRadioBand.pas',
   uTestComboTags       in 'uTestComboTags.pas',
   uTestNoExceptionDialog in 'uTestNoExceptionDialog.pas',  (* issue 311 *)
   uTestUnsavedChanges  in 'uTestUnsavedChanges.pas',
   uTestAltPRows        in 'uTestAltPRows.pas',
   uTestListViewSelection in 'uTestListViewSelection.pas',
   uTestLogSearchFilters in 'uTestLogSearchFilters.pas',
   uTestFlowGridCells   in 'uTestFlowGridCells.pas',
   uRemMultWorkState    in '..\..\src\uRemMultWorkState.pas',
   uTestRemMultWorkState in 'uTestRemMultWorkState.pas',
   uTestLogGridStyle    in 'uTestLogGridStyle.pas',
   uTestLogGridFollowsEnd in 'uTestLogGridFollowsEnd.pas',
   uScoreCellStyle      in '..\..\src\uScoreCellStyle.pas',
   uTestScoreCellStyle  in 'uTestScoreCellStyle.pas',
   uTotalsModeText      in '..\..\src\uTotalsModeText.pas',
   uTestTotalsModeText  in 'uTestTotalsModeText.pas',
   uEntryStatus        in '..\..\src\uEntryStatus.pas',
   uTestEntryStatus     in 'uTestEntryStatus.pas',
   uMinitour            in '..\..\src\uMinitour.pas',
   uTestMinitourDuration in 'uTestMinitourDuration.pas',
   uTestSentExchangeDisplay in 'uTestSentExchangeDisplay.pas',
   uRadioPanelState     in '..\..\src\uRadioPanelState.pas',
   uTestRadioPanelState in 'uTestRadioPanelState.pas',
   uClockChange         in '..\..\src\uClockChange.pas',
   uTestClockChange     in 'uTestClockChange.pas',
   uFlexRadioUtils      in '..\..\src\radioFactory\uFlexRadioUtils.pas',
   uTestFlexRadioUtils  in 'uTestFlexRadioUtils.pas',
   VC                   in '..\..\src\VC.pas',
   uStringCompare       in '..\..\src\utils\uStringCompare.pas',
   uAudio               in '..\..\src\utils\uAudio.pas',
   uFileText            in '..\..\src\utils\uFileText.pas',
   uRegex               in '..\..\src\utils\uRegex.pas',
   uTestRegexValidators in 'uTestRegexValidators.pas',
   uWin32Compat         in '..\..\src\utils\uWin32Compat.pas',
   uJSON                in '..\..\src\utils\uJSON.pas',
   uTestStringCompare   in 'uTestStringCompare.pas',
   uTestShortStringConversion in 'uTestShortStringConversion.pas',
   uTestK4Discovery     in 'uTestK4Discovery.pas',
   uTestAudio           in 'uTestAudio.pas',
   utils_text           in '..\..\src\utils\utils_text.pas',
   uTestUtilsText       in 'uTestUtilsText.pas',
   uTestLog4DFileAppender in 'uTestLog4DFileAppender.pas',
   uTestDXLabPathfinder in 'uTestDXLabPathfinder.pas',
   uADIFRecords         in '..\..\src\uADIFRecords.pas',
   uADIF                in '..\..\src\uADIF.pas',
   uTestADIF            in 'uTestADIF.pas',
   uTestADIFFixtures    in 'uTestADIFFixtures.pas',
   uBandLookup          in '..\..\src\uBandLookup.pas',
   uTestBandLookup      in 'uTestBandLookup.pas',
   uCabrilloFormat      in '..\..\src\uCabrilloFormat.pas',
   uTestCabrilloFormat  in 'uTestCabrilloFormat.pas',
   uCabrilloExchange    in '..\..\src\uCabrilloExchange.pas',
   uCabrilloActivation  in '..\..\src\uCabrilloActivation.pas',
   uARRLSections        in '..\..\src\uARRLSections.pas',
   uPOTAReference       in '..\..\src\uPOTAReference.pas',
   uGridShape           in '..\..\src\uGridShape.pas',
   uEDIFile             in '..\..\src\uEDIFile.pas',
   uStationFieldCheck   in '..\..\src\uStationFieldCheck.pas',
   uDXCCEntities        in '..\..\src\uDXCCEntities.pas',
   uTestCabrilloExchange in 'uTestCabrilloExchange.pas',
   uCRC32               in '..\..\src\uCRC32.pas',
   uTestCRC32           in 'uTestCRC32.pas',
   uCRC16               in '..\..\src\uCRC16.pas',
   uSpectrumTypes       in '..\..\src\uSpectrumTypes.pas',
   uK4Spectrum          in '..\..\src\radioFactory\uK4Spectrum.pas',
   uTestBytePattern     in 'uTestBytePattern.pas',
   uTestCRC16           in 'uTestCRC16.pas',
   uTestWinKeyWire      in 'uTestWinKeyWire.pas',
   uTestWinKeyerTestPort in 'uTestWinKeyerTestPort.pas',
   uTestWinKeyerEmulator in 'uTestWinKeyerEmulator.pas',
   uTestYCCCKeyerPort   in 'uTestYCCCKeyerPort.pas',
   uK4SpectrumThread    in '..\..\src\radioFactory\uK4SpectrumThread.pas',
   uTestK4Spectrum      in 'uTestK4Spectrum.pas',
   uTestSpectrumMapping in 'uTestSpectrumMapping.pas',
   uTestSpectrumDisplayDefaults in 'uTestSpectrumDisplayDefaults.pas',
   uTestRadioSocketNoRead in 'uTestRadioSocketNoRead.pas',
   uTestClusterSocketNoRead in 'uTestClusterSocketNoRead.pas',
   uTestExternalLoggerSocket in 'uTestExternalLoggerSocket.pas',
   uTestExternalLoggerLookup in 'uTestExternalLoggerLookup.pas',
   uIcomScope           in '..\..\src\radioFactory\uIcomScope.pas',
   uTestIcomScope       in 'uTestIcomScope.pas',
   uTestIcomScopeSeam   in 'uTestIcomScopeSeam.pas',
   utils_math           in '..\..\src\utils\utils_math.pas',
   uTestUtilsMath       in 'uTestUtilsMath.pas',
   uGridDistance        in '..\..\src\uGridDistance.pas',
   uTestGridDistance    in 'uTestGridDistance.pas',
   utils_file           in '..\..\src\utils\utils_file.pas',
   uTestCWByCATTimer    in 'uTestCWByCATTimer.pas',
   uRadioConfigStore    in '..\..\src\uRadioConfigStore.pas',
   uTestRadioConfigStore in 'uTestRadioConfigStore.pas',
   uRadioConnectionCheck in '..\..\src\uRadioConnectionCheck.pas',
   uTestRadioConnectionCheck in 'uTestRadioConnectionCheck.pas',
   uRotatorBase in '..\..\src\rotatorFactory\uRotatorBase.pas',
   uRotatorControl in '..\..\src\uRotatorControl.pas',
   uRotatorRegistry in '..\..\src\rotatorFactory\uRotatorRegistry.pas',
   uRotatorYaesu in '..\..\src\rotatorFactory\uRotatorYaesu.pas',
   uRotatorOrion in '..\..\src\rotatorFactory\uRotatorOrion.pas',
   uRotatorDCU1 in '..\..\src\rotatorFactory\uRotatorDCU1.pas',
   uRotatorAlfaSpid in '..\..\src\rotatorFactory\uRotatorAlfaSpid.pas',
   uRotatorPSTRotator in '..\..\src\rotatorFactory\uRotatorPSTRotator.pas',
   uRotatorGS232AB in '..\..\src\rotatorFactory\uRotatorGS232AB.pas',
   uRotatorRC2800 in '..\..\src\rotatorFactory\uRotatorRC2800.pas',
   uRotatorBG030 in '..\..\src\rotatorFactory\uRotatorBG030.pas',
   uRotatorRT21 in '..\..\src\rotatorFactory\uRotatorRT21.pas',
   uRT21Protocol in '..\..\src\rotatorFactory\uRT21Protocol.pas',
   uRT21TCP in '..\..\src\rotatorFactory\uRT21TCP.pas',
   uRT21Discovery in '..\..\src\rotatorFactory\uRT21Discovery.pas',
   uTestRotatorFactory in 'uTestRotatorFactory.pas',
   uRotatorPreset       in '..\..\src\uRotatorPreset.pas',
   uRotatorPresetsForm  in '..\..\src\ui\lcl\uRotatorPresetsForm.pas' {frmRotatorPresets},
   uTestRotatorPresets  in 'uTestRotatorPresets.pas',
   uPstRotatorUdp in '..\..\src\rotatorFactory\uPstRotatorUdp.pas',
   uTestPstRotatorUdp in 'uTestPstRotatorUdp.pas',
   uSettingsRegistry in '..\..\src\uSettingsRegistry.pas',
   uSettingsLegacy in '..\..\src\uSettingsLegacy.pas',
   uSettingsModelBinding in '..\..\src\uSettingsModelBinding.pas',
   uSettingsDeclarations in '..\..\src\uSettingsDeclarations.pas',
   uTestSettingsRegistry in 'uTestSettingsRegistry.pas',
   uRadioConfigLegacyMap in '..\..\src\uRadioConfigLegacyMap.pas',
   uTestRadioConfigLegacyMap in 'uTestRadioConfigLegacyMap.pas',
   uKeyerConfigStore    in '..\..\src\uKeyerConfigStore.pas',
   uTR4WConfigFile      in '..\..\src\uTR4WConfigFile.pas',
   uUILanguage          in '..\..\src\uUILanguage.pas',
   uTestUILanguage      in 'uTestUILanguage.pas',
   uCommandHelp         in '..\..\src\uCommandHelp.pas',
   uTestCommandHelp     in 'uTestCommandHelp.pas',
   uUDPBroadcastConfig  in '..\..\src\uUDPBroadcastConfig.pas',
   uUDPBroadcaster      in '..\..\src\uUDPBroadcaster.pas',
   uQsoDispatcher       in '..\..\src\uQsoDispatcher.pas',
   uQsoSinks            in '..\..\src\uQsoSinks.pas',
   uNetSendQueue        in '..\..\src\uNetSendQueue.pas',
   uTestNetSendQueue    in 'uTestNetSendQueue.pas',
   uTestQsoDispatcher   in 'uTestQsoDispatcher.pas',
   uWindowLayoutStore   in '..\..\src\uWindowLayoutStore.pas',
   uColumnWidthStore    in '..\..\src\uColumnWidthStore.pas',
   uTestKeyerConfigStore in 'uTestKeyerConfigStore.pas',
   uTestWebSocketFraming in 'uTestWebSocketFraming.pas',
   uTestWebSocketLoopback in 'uTestWebSocketLoopback.pas',
   uTestTCIProtocol     in 'uTestTCIProtocol.pas',
   uTestTCIServer       in 'uTestTCIServer.pas',
   uTestTR4WConfigFile  in 'uTestTR4WConfigFile.pas',
   uTestWritableRoot    in 'uTestWritableRoot.pas',   (* issue 165: a read-only install folder *)
   uTestLookupTrace     in 'uTestLookupTrace.pas',    (* the [Lookup] trace: text, tier, exchange layer *)
   uTestWindowLayoutStore in 'uTestWindowLayoutStore.pas',
   uTestComputerID in 'uTestComputerID.pas',
   uTestUDPBroadcaster  in 'uTestUDPBroadcaster.pas',
   uN1MMMode            in '..\..\src\uN1MMMode.pas',
   uWSJTXReport         in '..\..\src\uWSJTXReport.pas',
   uTestWSJTXReport     in 'uTestWSJTXReport.pas',
   uWSJTXExchangeText   in '..\..\src\uWSJTXExchangeText.pas',
   uTestWSJTXExchangeText in 'uTestWSJTXExchangeText.pas',
   uGridLookup          in '..\..\src\uGridLookup.pas',
   uTestGridLookup      in 'uTestGridLookup.pas',
   uADIFCounties        in '..\..\src\uADIFCounties.pas',
   uTestADIFCounties    in 'uTestADIFCounties.pas',
   uTestN1MMMode        in 'uTestN1MMMode.pas',
   uN1MMLogEnvelope     in '..\..\src\uN1MMLogEnvelope.pas',
   uTestN1MMLogEnvelope in 'uTestN1MMLogEnvelope.pas',
   uInboundQso          in '..\..\src\uInboundQso.pas',
   uN1MMLogListener     in '..\..\src\uN1MMLogListener.pas',
   uTestN1MMLogListener in 'uTestN1MMLogListener.pas',
   uTestUDPContactXml   in 'uTestUDPContactXml.pas',
   uTestUDPDatagrams    in 'uTestUDPDatagrams.pas',
   uTestUtilsFile       in 'uTestUtilsFile.pas',
   uTestADIFRegression  in 'uTestADIFRegression.pas',
   uFreqTimeFormat      in '..\..\src\uFreqTimeFormat.pas',
   uTestFreqTimeFormat  in 'uTestFreqTimeFormat.pas',
   uTestFormatTranslation in 'uTestFormatTranslation.pas',
   uStrSearch           in '..\..\src\uStrSearch.pas',
   uTestStrSearch       in 'uTestStrSearch.pas',
   uCallCompress        in '..\..\src\uCallCompress.pas',
   uTestCallCompress    in 'uTestCallCompress.pas',
   uCTYDAT              in '..\..\src\uctydat.pas',
   uTestCTYDAT          in 'uTestCTYDAT.pas',
   uContestReadiness    in '..\..\src\uContestReadiness.pas',
   uTestContestReadiness in 'uTestContestReadiness.pas',
   uMults               in '..\..\src\uMults.pas',
   uTestMults           in 'uTestMults.pas',
   uTestZoneEntryRefusal in 'uTestZoneEntryRefusal.pas',
   uTestPossibleDomesticQTHEntry in 'uTestPossibleDomesticQTHEntry.pas',
   uTestLicenceYearEntry in 'uTestLicenceYearEntry.pas',
   uTestQSONumberAndNameEntry in 'uTestQSONumberAndNameEntry.pas',
   uTestContestRSGBRoLo in 'uTestContestRSGBRoLo.pas',
   uTestRSTWordReading in 'uTestRSTWordReading.pas',
   uTestTwoRadioBand in 'uTestTwoRadioBand.pas',
   uTestBandMapTuneInactive in 'uTestBandMapTuneInactive.pas',
   uTestSortedStringList in 'uTestSortedStringList.pas',
   uTestCallsignsList   in 'uTestCallsignsList.pas',
   uTestOffBandCredit   in 'uTestOffBandCredit.pas',
   uTestAutomaticXQSO   in 'uTestAutomaticXQSO.pas',
   uTestMalformedGrid   in 'uTestMalformedGrid.pas',
   uTestStationFieldCheck in 'uTestStationFieldCheck.pas',
   uTestSpotText        in 'uTestSpotText.pas',
   uTestCrashLogGone    in 'uTestCrashLogGone.pas',
   uTestFrameworkIsolation in 'uTestFrameworkIsolation.pas',
   uWidgetSetBoxes in '..\..\src\ui\lcl\uWidgetSetBoxes.pas',
   uTestMessageBoxes in 'uTestMessageBoxes.pas',
   uTestRoverDupeKey    in 'uTestRoverDupeKey.pas',
   uTestNYQPRover       in 'uTestNYQPRover.pas',
   uTestOperatorCQMemory in 'uTestOperatorCQMemory.pas',
   uCallSignRoutines    in '..\..\src\uCallSignRoutines.pas',
   uTestCallSignRoutines in 'uTestCallSignRoutines.pas',
   uRadioSendQueue      in '..\..\src\radioFactory\uRadioSendQueue.pas',
   uFactoryRadioBase    in '..\..\src\radioFactory\uFactoryRadioBase.pas',
   uTestRadioSendQueue  in 'uTestRadioSendQueue.pas',
   uRadioYaesuASCII     in '..\..\src\radioFactory\uRadioYaesuASCII.pas',
   uRadioYaesuFTDX10    in '..\..\src\radioFactory\uRadioYaesuFTDX10.pas',
   uRadioYaesuFT991     in '..\..\src\radioFactory\uRadioYaesuFT991.pas',
   uRadioYaesuFTDX101   in '..\..\src\radioFactory\uRadioYaesuFTDX101.pas',
   uRadioYaesuFT710     in '..\..\src\radioFactory\uRadioYaesuFT710.pas',
   uRadioYaesuFTX1F     in '..\..\src\radioFactory\uRadioYaesuFTX1F.pas',
   uRadioYaesuFT891     in '..\..\src\radioFactory\uRadioYaesuFT891.pas',
   uRadioYaesuASCIILegacy  in '..\..\src\radioFactory\uRadioYaesuASCIILegacy.pas',
   uRadioYaesuFT450     in '..\..\src\radioFactory\uRadioYaesuFT450.pas',
   uRadioYaesuFT950     in '..\..\src\radioFactory\uRadioYaesuFT950.pas',
   uRadioYaesuFT1200    in '..\..\src\radioFactory\uRadioYaesuFT1200.pas',
   uRadioYaesuFT2000    in '..\..\src\radioFactory\uRadioYaesuFT2000.pas',
   uRadioYaesuFTDX3000  in '..\..\src\radioFactory\uRadioYaesuFTDX3000.pas',
   uRadioYaesuFTDX5000  in '..\..\src\radioFactory\uRadioYaesuFTDX5000.pas',
   uRadioYaesuFTDX9000  in '..\..\src\radioFactory\uRadioYaesuFTDX9000.pas',
   // Old-binary family, listed EXPLICITLY -- see the note on uRadioIcomLegacy
   // above.  These were reaching this EXE only through uTestYaesuBinary's uses
   // clause, so any change there would have silently dropped their registrations.
   uRadioYaesuBinary    in '..\..\src\radioFactory\uRadioYaesuBinary.pas',
   uRadioYaesuFT1000MP  in '..\..\src\radioFactory\uRadioYaesuFT1000MP.pas',
   uRadioYaesuFT817Group in '..\..\src\radioFactory\uRadioYaesuFT817Group.pas',
   uRadioYaesuFT817      in '..\..\src\radioFactory\uRadioYaesuFT817.pas',
   uRadioYaesuFT818      in '..\..\src\radioFactory\uRadioYaesuFT818.pas',
   uRadioYaesuFT857      in '..\..\src\radioFactory\uRadioYaesuFT857.pas',
   uRadioYaesuFT897      in '..\..\src\radioFactory\uRadioYaesuFT897.pas',
   uRadioYaesuFT847     in '..\..\src\radioFactory\uRadioYaesuFT847.pas',
   uRadioYaesuFT990Group in '..\..\src\radioFactory\uRadioYaesuFT990Group.pas',
   uRadioYaesuFT990     in '..\..\src\radioFactory\uRadioYaesuFT990.pas',
   uRadioYaesuFT1000    in '..\..\src\radioFactory\uRadioYaesuFT1000.pas',
   uRadioYaesuFT840Group in '..\..\src\radioFactory\uRadioYaesuFT840Group.pas',
   uRadioYaesuFT840      in '..\..\src\radioFactory\uRadioYaesuFT840.pas',
   uRadioYaesuFT890      in '..\..\src\radioFactory\uRadioYaesuFT890.pas',
   uRadioYaesuFT900      in '..\..\src\radioFactory\uRadioYaesuFT900.pas',
   uRadioYaesuFT920     in '..\..\src\radioFactory\uRadioYaesuFT920.pas',
   uRadioYaesuFT100     in '..\..\src\radioFactory\uRadioYaesuFT100.pas',
   uRadioYaesuFT747     in '..\..\src\radioFactory\uRadioYaesuFT747.pas',
   uRadioYaesuFT767     in '..\..\src\radioFactory\uRadioYaesuFT767.pas',
   uTestYaesuASCII      in 'uTestYaesuASCII.pas',
   uTestYaesuBinary     in 'uTestYaesuBinary.pas',
   // Listed EXPLICITLY, not reached through another unit's uses clause: radios
   // self-register from their unit's initialization, so a unit that is only
   // linked transitively vanishes the moment that chain changes -- and its
   // radios silently disappear from the registry with no compile error.
   // Exactly that happened: uRadioIcomLegacyModels stopped using
   // uRadioIcomLegacy, and the IC-706 family fell out of this EXE.
   uRadioIcomLegacy in '..\..\src\radioFactory\uRadioIcomLegacy.pas',
   uRadioIcomReadLimited in '..\..\src\radioFactory\uRadioIcomReadLimited.pas',
   uRadioIcomModern in '..\..\src\radioFactory\uRadioIcomModern.pas',
   uRadioHamLibOnly in '..\..\src\radioFactory\uRadioHamLibOnly.pas',
   ComPortEnumerator in '..\..\src\ComPortEnumerator.pas',
   uPortAddress in '..\..\src\uPortAddress.pas',
   uSettingsModel in '..\..\src\uSettingsModel.pas',
   uOtherMessages in '..\..\src\uOtherMessages.pas',
   uPrefsSearch in '..\..\src\uPrefsSearch.pas',
   uCWFraming in '..\..\src\radioFactory\uCWFraming.pas',
   uRadioLinkRetry in '..\..\src\uRadioLinkRetry.pas',
   uRadioKYBase in '..\..\src\radioFactory\uRadioKYBase.pas',
   uRadioElecraftBase in '..\..\src\radioFactory\uRadioElecraftBase.pas',
   uRadioKenwoodBase in '..\..\src\radioFactory\uRadioKenwoodBase.pas',
   uTestPrefsSearch in 'uTestPrefsSearch.pas',
   uHowDoI in '..\..\src\uHowDoI.pas',
   uHowDoIForm in '..\..\src\ui\lcl\uHowDoIForm.pas',
   uTestHowDoI in 'uTestHowDoI.pas',
   uSupportBundle in '..\..\src\uSupportBundle.pas',
   uTestSupportBundle in 'uTestSupportBundle.pas',
   uTestPrefsPlacement in 'uTestPrefsPlacement.pas',
   uTestPrefsLayout in 'uTestPrefsLayout.pas',
   uTestPrefsPages in 'uTestPrefsPages.pas',
   uAccelerators in '..\..\src\uAccelerators.pas',
   uTestAccelerators in 'uTestAccelerators.pas',
   uMenu in '..\..\src\uMenu.pas',
   uTestMenuShortcuts in 'uTestMenuShortcuts.pas',
   uEditingKeys       in '..\..\src\ui\lcl\uEditingKeys.pas',
   uTestEditingKeys   in 'uTestEditingKeys.pas',
   uSHA256 in '..\..\src\utils\uSHA256.pas',
   uTestSHA256 in 'uTestSHA256.pas',
   uTestSCPUpload in 'uTestSCPUpload.pas',
   uOperatorList in '..\..\src\uOperatorList.pas',
   uTestOperatorList in 'uTestOperatorList.pas',
   uOperatorStats in '..\..\src\uOperatorStats.pas',
   uTestOperatorStats in 'uTestOperatorStats.pas',
   uTestScore3830Report in 'uTestScore3830Report.pas',
   uScoreBreakdown in '..\..\src\uScoreBreakdown.pas',
   uTestScoreBreakdown in 'uTestScoreBreakdown.pas',
   uTestRadioDestructors in 'uTestRadioDestructors.pas',
   uTestCommandArgument in 'uTestCommandArgument.pas',
   uTestAllSettings in 'uTestAllSettings.pas',
   uTestCWFraming in 'uTestCWFraming.pas',
   (* THE CONTEST FACTORY. uContestFactory is deliberately NOT here: it reads
      LOGWIND and the settings model, and the point of uTestContestFactory is
      that a contest class needs neither. The classes are listed so their
      initialization sections register them. *)
   uCanonicalExchange in '..\..\src\uCanonicalExchange.pas',
   uContestNotStated in '..\..\src\contestFactory\uContestNotStated.pas',
   uContestBase in '..\..\src\contestFactory\uContestBase.pas',
   uContestRegistry in '..\..\src\contestFactory\uContestRegistry.pas',
   uContestSession in '..\..\src\uContestSession.pas',
   uInitialExchangeSource in '..\..\src\uInitialExchangeSource.pas',
   uContestStateQSOPartyBase in '..\..\src\contestFactory\uContestStateQSOPartyBase.pas',
   uContestFixedPoints in '..\..\src\contestFactory\uContestFixedPoints.pas',
   uPrefixMultiplierKey in '..\..\src\contestFactory\uPrefixMultiplierKey.pas',
   uDXMultiplierKey     in '..\..\src\contestFactory\uDXMultiplierKey.pas',
   uDomesticKey         in '..\..\src\contestFactory\uDomesticKey.pas',
   uExchangeFields      in '..\..\src\contestFactory\uExchangeFields.pas',
   uContestARRLDXBase in '..\..\src\contestFactory\uContestARRLDXBase.pas',
   uContestARRLDXCW in '..\..\src\contestFactory\uContestARRLDXCW.pas',
   uContestARRLDXPhone in '..\..\src\contestFactory\uContestARRLDXPhone.pas',
   uContestARRLSSBase in '..\..\src\contestFactory\uContestARRLSSBase.pas',
   uContestARRLSSCW in '..\..\src\contestFactory\uContestARRLSSCW.pas',
   uContestARRLSSSSB in '..\..\src\contestFactory\uContestARRLSSSSB.pas',
   uContestCQWPXBase in '..\..\src\contestFactory\uContestCQWPXBase.pas',
   uContestCQWPXCW in '..\..\src\contestFactory\uContestCQWPXCW.pas',
   uContestCQWPXSSB in '..\..\src\contestFactory\uContestCQWPXSSB.pas',
   uContestCQWWBase in '..\..\src\contestFactory\uContestCQWWBase.pas',
   uContestCQWWCW in '..\..\src\contestFactory\uContestCQWWCW.pas',
   uContestCQWWSSB in '..\..\src\contestFactory\uContestCQWWSSB.pas',
   uContestARRLFieldDay in '..\..\src\contestFactory\uContestARRLFieldDay.pas',
   uContestWinterFieldDay in '..\..\src\contestFactory\uContestWinterFieldDay.pas',
   uContestIARU in '..\..\src\contestFactory\uContestIARU.pas',
   uContestGeneralQSO in '..\..\src\contestFactory\uContestGeneralQSO.pas',
   uContestNASprintCW in '..\..\src\contestFactory\uContestNASprintCW.pas',
   uContestNASprintRTTY in '..\..\src\contestFactory\uContestNASprintRTTY.pas',
   uContestFloridaQP in '..\..\src\contestFactory\uContestFloridaQP.pas',
   uContestMichiganQP in '..\..\src\contestFactory\uContestMichiganQP.pas',
   uContestCaliforniaQP in '..\..\src\contestFactory\uContestCaliforniaQP.pas',
   uContestIndianaQP in '..\..\src\contestFactory\uContestIndianaQP.pas',
   uContestColoradoQP in '..\..\src\contestFactory\uContestColoradoQP.pas',
   uContestMinnesotaQP in '..\..\src\contestFactory\uContestMinnesotaQP.pas',
   uContestMissouriQP in '..\..\src\contestFactory\uContestMissouriQP.pas',
   uContestOhioQP in '..\..\src\contestFactory\uContestOhioQP.pas',
   uContestWisconsinQP in '..\..\src\contestFactory\uContestWisconsinQP.pas',
   uContestTennesseeQP in '..\..\src\contestFactory\uContestTennesseeQP.pas',
   uContestTexasQP in '..\..\src\contestFactory\uContestTexasQP.pas',
   uContestArizonaQP in '..\..\src\contestFactory\uContestArizonaQP.pas',
   uContestBritishColumbiaQP in '..\..\src\contestFactory\uContestBritishColumbiaQP.pas',
   uContestNorthCarolinaQP in '..\..\src\contestFactory\uContestNorthCarolinaQP.pas',
   uContestPennsylvaniaQP in '..\..\src\contestFactory\uContestPennsylvaniaQP.pas',
   uContestVirginiaQP in '..\..\src\contestFactory\uContestVirginiaQP.pas',
   uContestNewYorkQP in '..\..\src\contestFactory\uContestNewYorkQP.pas',
   uContestWashingtonSalmonRun in '..\..\src\contestFactory\uContestWashingtonSalmonRun.pas',
   uContestIdahoQP in '..\..\src\contestFactory\uContestIdahoQP.pas',
   uContestDelawareQP in '..\..\src\contestFactory\uContestDelawareQP.pas',
   uContestNebraskaQP in '..\..\src\contestFactory\uContestNebraskaQP.pas',
   uContestNorthDakotaQP in '..\..\src\contestFactory\uContestNorthDakotaQP.pas',
   uContestOklahomaQP in '..\..\src\contestFactory\uContestOklahomaQP.pas',
   uContestNewMexicoQP in '..\..\src\contestFactory\uContestNewMexicoQP.pas',
   uContestOntarioQP in '..\..\src\contestFactory\uContestOntarioQP.pas',
   uContestQuebecQP in '..\..\src\contestFactory\uContestQuebecQP.pas',
   uContestNewJerseyQP in '..\..\src\contestFactory\uContestNewJerseyQP.pas',
   uContestAlabamaQP in '..\..\src\contestFactory\uContestAlabamaQP.pas',
   uContestWestVirginiaQP in '..\..\src\contestFactory\uContestWestVirginiaQP.pas',
   uContestArkansasQP in '..\..\src\contestFactory\uContestArkansasQP.pas',
   uContestKentuckyQP in '..\..\src\contestFactory\uContestKentuckyQP.pas',
   uContestKansasQP in '..\..\src\contestFactory\uContestKansasQP.pas',
   uContestIowaQP in '..\..\src\contestFactory\uContestIowaQP.pas',
   uContestHawaiiQP in '..\..\src\contestFactory\uContestHawaiiQP.pas',
   uContestSouthDakotaQP in '..\..\src\contestFactory\uContestSouthDakotaQP.pas',
   uContestIllinoisQP in '..\..\src\contestFactory\uContestIllinoisQP.pas',
   uContestLouisianaQP in '..\..\src\contestFactory\uContestLouisianaQP.pas',
   uContestMississippiQP in '..\..\src\contestFactory\uContestMississippiQP.pas',
   uContestCanadianPrairiesQP in '..\..\src\contestFactory\uContestCanadianPrairiesQP.pas',
   uContestAtlanticCanadaQP in '..\..\src\contestFactory\uContestAtlanticCanadaQP.pas',
   uContestSouthCarolinaQP in '..\..\src\contestFactory\uContestSouthCarolinaQP.pas',
   uContestVermontQP in '..\..\src\contestFactory\uContestVermontQP.pas',
   uContestNewHampshireQP in '..\..\src\contestFactory\uContestNewHampshireQP.pas',
   uContestIN7QPNE in '..\..\src\contestFactory\uContestIN7QPNE.pas',
   uContestQCWA in '..\..\src\contestFactory\uContestQCWA.pas',
   uContestQCWAGolden in '..\..\src\contestFactory\uContestQCWAGolden.pas',
   uContestCountyHunter in '..\..\src\contestFactory\uContestCountyHunter.pas',
   uContestGridLoc in '..\..\src\contestFactory\uContestGridLoc.pas',
   uContestMarconiMemorial in '..\..\src\contestFactory\uContestMarconiMemorial.pas',
   uContestSASprint in '..\..\src\contestFactory\uContestSASprint.pas',
   uContestXmas in '..\..\src\contestFactory\uContestXmas.pas',
   uContestInternetSprint in '..\..\src\contestFactory\uContestInternetSprint.pas',
   uContestAllJA in '..\..\src\contestFactory\uContestAllJA.pas',
   uContestAPSprint in '..\..\src\contestFactory\uContestAPSprint.pas',
   uContestJALongPrefect in '..\..\src\contestFactory\uContestJALongPrefect.pas',
   uContestKidsDay in '..\..\src\contestFactory\uContestKidsDay.pas',
   uContestMini40 in '..\..\src\contestFactory\uContestMini40.pas',
   uContestMini80 in '..\..\src\contestFactory\uContestMini80.pas',
   uContestMinitest in '..\..\src\contestFactory\uContestMinitest.pas',
   uContestKVP in '..\..\src\contestFactory\uContestKVP.pas',
   uContestMST in '..\..\src\contestFactory\uContestMST.pas',
   uContestYouthChampionshipRF in '..\..\src\contestFactory\uContestYouthChampionshipRF.pas',
   uContestEuropeanHFC in '..\..\src\contestFactory\uContestEuropeanHFC.pas',
   uContestCQIR in '..\..\src\contestFactory\uContestCQIR.pas',
   uContestDARCXmas in '..\..\src\contestFactory\uContestDARCXmas.pas',
   uContestArktikaSpring in '..\..\src\contestFactory\uContestArktikaSpring.pas',
   uContestARRLDigi in '..\..\src\contestFactory\uContestARRLDigi.pas',
   uContestNRAUBalticBase in '..\..\src\contestFactory\uContestNRAUBalticBase.pas',
   uContestNRAUBalticCW in '..\..\src\contestFactory\uContestNRAUBalticCW.pas',
   uContestNRAUBalticSSB in '..\..\src\contestFactory\uContestNRAUBalticSSB.pas',
   uContestSprintSSB in '..\..\src\contestFactory\uContestSprintSSB.pas',
   uContestLocustQP in '..\..\src\contestFactory\uContestLocustQP.pas',
   uContestJockWhiteFieldDay in '..\..\src\contestFactory\uContestJockWhiteFieldDay.pas',
   uContestFOCMarathon in '..\..\src\contestFactory\uContestFOCMarathon.pas',
   uContestUkraineChampionship in '..\..\src\contestFactory\uContestUkraineChampionship.pas',
   uContestUralCup in '..\..\src\contestFactory\uContestUralCup.pas',
   uContestUKEI in '..\..\src\contestFactory\uContestUKEI.pas',
   uContestRSGBIOTA in '..\..\src\contestFactory\uContestRSGBIOTA.pas',
   uContestDARC10M in '..\..\src\contestFactory\uContestDARC10M.pas',
   uContestPACC in '..\..\src\contestFactory\uContestPACC.pas',
   uContestPCC in '..\..\src\contestFactory\uContestPCC.pas',
   uContestWAG in '..\..\src\contestFactory\uContestWAG.pas',
   uContestWWDigi in '..\..\src\contestFactory\uContestWWDigi.pas',
   uContestCQ160Base in '..\..\src\contestFactory\uContestCQ160Base.pas',
   uContestCQ160CW in '..\..\src\contestFactory\uContestCQ160CW.pas',
   uContestCQ160SSB in '..\..\src\contestFactory\uContestCQ160SSB.pas',
   uContestUBACW in '..\..\src\contestFactory\uContestUBACW.pas',
   uContestUBASSB in '..\..\src\contestFactory\uContestUBASSB.pas',
   uContestARRLRTTYRoundup in '..\..\src\contestFactory\uContestARRLRTTYRoundup.pas',
   uContestCWOps in '..\..\src\contestFactory\uContestCWOps.pas',
   uContestNAQPCW in '..\..\src\contestFactory\uContestNAQPCW.pas',
   uContestNAQPSSB in '..\..\src\contestFactory\uContestNAQPSSB.pas',
   uDigitalContestMessages in '..\..\src\contestFactory\uDigitalContestMessages.pas',
   uContestNAQPRTTY in '..\..\src\contestFactory\uContestNAQPRTTY.pas',
   uContestNCCCSprint in '..\..\src\contestFactory\uContestNCCCSprint.pas',
   uContestUkrainianDX in '..\..\src\contestFactory\uContestUkrainianDX.pas',
   uContestOKDX in '..\..\src\contestFactory\uContestOKDX.pas',
   uContestLZDX in '..\..\src\contestFactory\uContestLZDX.pas',
   uContestBataviaFT8 in '..\..\src\contestFactory\uContestBataviaFT8.pas',
   uContestCroatian in '..\..\src\contestFactory\uContestCroatian.pas',
   uContestCanadaDay in '..\..\src\contestFactory\uContestCanadaDay.pas',
   uContestCanadaWinter in '..\..\src\contestFactory\uContestCanadaWinter.pas',
   uContestSACCW in '..\..\src\contestFactory\uContestSACCW.pas',
   uContestSACSSB in '..\..\src\contestFactory\uContestSACSSB.pas',
   uContestLABRE in '..\..\src\contestFactory\uContestLABRE.pas',
   uRussianTerritories in '..\..\src\contestFactory\uRussianTerritories.pas',
   uContestRussianDX in '..\..\src\contestFactory\uContestRussianDX.pas',
   uContestRU3AXMemorial in '..\..\src\contestFactory\uContestRU3AXMemorial.pas',
   uContestCupRFCW in '..\..\src\contestFactory\uContestCupRFCW.pas',
   uContestCupRFSSB in '..\..\src\contestFactory\uContestCupRFSSB.pas',
   uContestCupRFDIG in '..\..\src\contestFactory\uContestCupRFDIG.pas',
   uContestRFChampionshipCW in '..\..\src\contestFactory\uContestRFChampionshipCW.pas',
   uContestRFChampionshipSSB in '..\..\src\contestFactory\uContestRFChampionshipSSB.pas',
   uContestDARCWAEDCCW in '..\..\src\contestFactory\uContestDARCWAEDCCW.pas',
   uContestDARCWAEDCSSB in '..\..\src\contestFactory\uContestDARCWAEDCSSB.pas',
   uContestOZHCRVHF in '..\..\src\contestFactory\uContestOZHCRVHF.pas',
   uContestALRSUA1DZCup in '..\..\src\contestFactory\uContestALRSUA1DZCup.pas',
   uContestSevenQP in '..\..\src\contestFactory\uContestSevenQP.pas',
   uContestAllAsianCW in '..\..\src\contestFactory\uContestAllAsianCW.pas',
   uContestAllAsianSSB in '..\..\src\contestFactory\uContestAllAsianSSB.pas',
   uContestARCI in '..\..\src\contestFactory\uContestARCI.pas',
   uContestARIDX in '..\..\src\contestFactory\uContestARIDX.pas',
   uContestARRL10 in '..\..\src\contestFactory\uContestARRL10.pas',
   uContestARRL160 in '..\..\src\contestFactory\uContestARRL160.pas',
   uContestARRLVHFJan in '..\..\src\contestFactory\uContestARRLVHFJan.pas',
   uContestARRLVHFJun in '..\..\src\contestFactory\uContestARRLVHFJun.pas',
   uContestARRLVHFSep in '..\..\src\contestFactory\uContestARRLVHFSep.pas',
   uContestBaltic in '..\..\src\contestFactory\uContestBaltic.pas',
   uContestBWQP in '..\..\src\contestFactory\uContestBWQP.pas',
   uContestCIS in '..\..\src\contestFactory\uContestCIS.pas',
   uContestCQM in '..\..\src\contestFactory\uContestCQM.pas',
   uContestCQVHF in '..\..\src\contestFactory\uContestCQVHF.pas',
   uContestCQWPXRTTY in '..\..\src\contestFactory\uContestCQWPXRTTY.pas',
   uContestCQWWRTTY in '..\..\src\contestFactory\uContestCQWWRTTY.pas',
   uContestEUSprintSpringCW in '..\..\src\contestFactory\uContestEUSprintSpringCW.pas',
   uContestEUSprintSpringSSB in '..\..\src\contestFactory\uContestEUSprintSpringSSB.pas',
   uContestEUSprintAutumnCW in '..\..\src\contestFactory\uContestEUSprintAutumnCW.pas',
   uContestEUSprintAutumnSSB in '..\..\src\contestFactory\uContestEUSprintAutumnSSB.pas',
   uContestEuropeanVHF in '..\..\src\contestFactory\uContestEuropeanVHF.pas',
   uContestTesla in '..\..\src\contestFactory\uContestTesla.pas',
   uContestFISTS in '..\..\src\contestFactory\uContestFISTS.pas',
   uContestGACWWWSACW in '..\..\src\contestFactory\uContestGACWWWSACW.pas',
   uContestGagarinCup in '..\..\src\contestFactory\uContestGagarinCup.pas',
   uContestHADX in '..\..\src\contestFactory\uContestHADX.pas',
   uContestYUDX in '..\..\src\contestFactory\uContestYUDX.pas',
   uContestWRT in '..\..\src\contestFactory\uContestWRT.pas',
   uBARTGRules in '..\..\src\contestFactory\uBARTGRules.pas',
   uContestBARTGRTTY in '..\..\src\contestFactory\uContestBARTGRTTY.pas',
   uContestBARTGSprintBase in '..\..\src\contestFactory\uContestBARTGSprintBase.pas',
   uContestBARTGSprint in '..\..\src\contestFactory\uContestBARTGSprint.pas',
   uContestBARTGSprint75 in '..\..\src\contestFactory\uContestBARTGSprint75.pas',
   uContestBARTGPSK63 in '..\..\src\contestFactory\uContestBARTGPSK63.pas',
   uContestURCDXRTTY in '..\..\src\contestFactory\uContestURCDXRTTY.pas',
   uContestRSGBCommonwealth in '..\..\src\contestFactory\uContestRSGBCommonwealth.pas',
   uContestUKSMGSummerEs in '..\..\src\contestFactory\uContestUKSMGSummerEs.pas',
   uContestMarconiClubQP in '..\..\src\contestFactory\uContestMarconiClubQP.pas',
   uContestRusWWDigi in '..\..\src\contestFactory\uContestRusWWDigi.pas',
   uContestGeorgiaQP in '..\..\src\contestFactory\uContestGeorgiaQP.pas',
   uContestHelvetia in '..\..\src\contestFactory\uContestHelvetia.pas',
   uContestJIDXCW in '..\..\src\contestFactory\uContestJIDXCW.pas',
   uContestJIDXSSB in '..\..\src\contestFactory\uContestJIDXSSB.pas',
   uContestJTDX in '..\..\src\contestFactory\uContestJTDX.pas',
   uContestKCJ in '..\..\src\contestFactory\uContestKCJ.pas',
   uContestNewEnglandQP in '..\..\src\contestFactory\uContestNewEnglandQP.pas',
   uContestOceaniaDXCW in '..\..\src\contestFactory\uContestOceaniaDXCW.pas',
   uContestOceaniaDXSSB in '..\..\src\contestFactory\uContestOceaniaDXSSB.pas',
   uContestOldNewYear in '..\..\src\contestFactory\uContestOldNewYear.pas',
   uContestOZCRO in '..\..\src\contestFactory\uContestOZCRO.pas',
   uContestOZCRZ in '..\..\src\contestFactory\uContestOZCRZ.pas',
   uContestRadioVHFFD in '..\..\src\contestFactory\uContestRadioVHFFD.pas',
   uContestRAEM in '..\..\src\contestFactory\uContestRAEM.pas',
   uContestRDA in '..\..\src\contestFactory\uContestRDA.pas',
   uContestRegion1FieldDay in '..\..\src\contestFactory\uContestRegion1FieldDay.pas',
   uContestRegion1FieldDayRCCCW in '..\..\src\contestFactory\uContestRegion1FieldDayRCCCW.pas',
   uContestRegion1FieldDayRCCSSB in '..\..\src\contestFactory\uContestRegion1FieldDayRCCSSB.pas',
   uContestRFASChampionshipCW in '..\..\src\contestFactory\uContestRFASChampionshipCW.pas',
   uContestRSGBRoLoBase in '..\..\src\contestFactory\uContestRSGBRoLoBase.pas',
   uContestRSGBRoPoCoCW in '..\..\src\contestFactory\uContestRSGBRoPoCoCW.pas',
   uContestRSGBRoPoCoSSB in '..\..\src\contestFactory\uContestRSGBRoPoCoSSB.pas',
   uContestYBDX in '..\..\src\contestFactory\uContestYBDX.pas',
   uContestSouthAmericanWW in '..\..\src\contestFactory\uContestSouthAmericanWW.pas',
   uContestSPDX in '..\..\src\contestFactory\uContestSPDX.pas',
   uContestStewPerry in '..\..\src\contestFactory\uContestStewPerry.pas',
   uContestTenTen in '..\..\src\contestFactory\uContestTenTen.pas',
   uContestTOEC in '..\..\src\contestFactory\uContestTOEC.pas',
   uContestUCG in '..\..\src\contestFactory\uContestUCG.pas',
   uContestWWL in '..\..\src\contestFactory\uContestWWL.pas',
   uContestWWPMC in '..\..\src\contestFactory\uContestWWPMC.pas',
   uContestYODX in '..\..\src\contestFactory\uContestYODX.pas',
   uContestUNDX in '..\..\src\contestFactory\uContestUNDX.pas',
   uContestKingOfSpainCW in '..\..\src\contestFactory\uContestKingOfSpainCW.pas',
   uContestKingOfSpainSSB in '..\..\src\contestFactory\uContestKingOfSpainSSB.pas',
   uContestWRTC in '..\..\src\contestFactory\uContestWRTC.pas',
   uContestR9WUW9WKMemorial in '..\..\src\contestFactory\uContestR9WUW9WKMemorial.pas',
   uContestRadioMemory in '..\..\src\contestFactory\uContestRadioMemory.pas',
   uContestREFCW in '..\..\src\contestFactory\uContestREFCW.pas',
   uContestREFSSB in '..\..\src\contestFactory\uContestREFSSB.pas',
   uContestBSCI in '..\..\src\contestFactory\uContestBSCI.pas',
   uContestCQMM in '..\..\src\contestFactory\uContestCQMM.pas',
   uContestCWOpen in '..\..\src\contestFactory\uContestCWOpen.pas',
   uContestMakrothen in '..\..\src\contestFactory\uContestMakrothen.pas',
   uContestWWIH in '..\..\src\contestFactory\uContestWWIH.pas',
   uContestRadioYOC in '..\..\src\contestFactory\uContestRadioYOC.pas',
   uContestOKOMSSB in '..\..\src\contestFactory\uContestOKOMSSB.pas',
   uContestMWC in '..\..\src\contestFactory\uContestMWC.pas',
   uContestIRTS in '..\..\src\contestFactory\uContestIRTS.pas',
   uContestEUDX in '..\..\src\contestFactory\uContestEUDX.pas',
   uContestYOTA in '..\..\src\contestFactory\uContestYOTA.pas',
   uContestSST in '..\..\src\contestFactory\uContestSST.pas',
   uContestRTC in '..\..\src\contestFactory\uContestRTC.pas',
   uContestPOTA in '..\..\src\contestFactory\uContestPOTA.pas',
   uContestUA4WChampionship in '..\..\src\contestFactory\uContestUA4WChampionship.pas',
   uContestRSGB18 in '..\..\src\contestFactory\uContestRSGB18.pas',
   uRFChampionshipPoints in '..\..\src\uRFChampionshipPoints.pas',
   uExchangeTokens in '..\..\src\uExchangeTokens.pas',
   uTestContestFactory in 'uTestContestFactory.pas',
   uTestContestExport in 'uTestContestExport.pas',
   uTestContestImport in 'uTestContestImport.pas',
   uTestContestParse in 'uTestContestParse.pas',
   uTestContestTotals in 'uTestContestTotals.pas',
   uTestContestObjects in 'uTestContestObjects.pas',
   uTestLogCapture in 'uTestLogCapture.pas',
   uTestRegisteredContests in 'uTestRegisteredContests.pas',
   uTestContestStatesItsRules in 'uTestContestStatesItsRules.pas',
   uContestDates in '..\..\src\uContestDates.pas',
   uTestContestDates in 'uTestContestDates.pas',
   uContestSchedule in '..\..\src\uContestSchedule.pas',
   uTestContestSchedule in 'uTestContestSchedule.pas',
   (* A CONTEST REGISTERED BY ITS STRING ID, AND ONLY HERE (Q108 S3). The
      fixture has no ContestType member; it must never be in tr4w.lpr --
      Lint-ContestUnitsLinked fails the build if it is. *)
   uContestTestFixture in 'uContestTestFixture.pas',
   uTestContestById in 'uTestContestById.pas',
   uTestContestMultipliers in 'uTestContestMultipliers.pas',
   uTestPCCClubMember in 'uTestPCCClubMember.pas',
   uTestContestSession in 'uTestContestSession.pas',
   uTestInitialExchangeSource in 'uTestInitialExchangeSource.pas',
   uTestContestDisplay in 'uTestContestDisplay.pas',
   uTestRadioLinkRetry in 'uTestRadioLinkRetry.pas',
   (* THE STATUS/NOTICE SPLIT.  It streams uMainForm.lfm -- a designed form
     verified by rebuilding it in code is not verified at all -- so it reaches
     the LCL, which this binary already links. *)
   uTestStatusAndNotice in 'uTestStatusAndNotice.pas',
   (* THE NEW CONTEST DIALOG'S TITLE NAMES THE BUILD.  Streams
     uNewContestForm.lfm and fires its OnShow; the form arrives here for the
     first time, the LCL it needs is already linked. *)
   uNewContestForm      in '..\..\src\ui\lcl\uNewContestForm.pas',
   uTestNewContestForm  in 'uTestNewContestForm.pas',
   (* THE WSJT-X CQ DECODE'S THREAD HAND-OFF.  Links MainUnit, which already
     brings uWSJTX in; no new dependency. *)
   uTestWSJTXThreading in 'uTestWSJTXThreading.pas',
   // Pins the radio-status change detector.  LOGRADIO itself is not listed
   // here -- it arrives through the search path, the same way uTestIcomRegistry
   // reaches RadioParametersArray.
   uTestRadioStatus in 'uTestRadioStatus.pas',
   uElecraftIF in '..\..\src\radioFactory\uElecraftIF.pas',
   uTestElecraftIF in 'uTestElecraftIF.pas',
   uTestAutoInfo in 'uTestAutoInfo.pas',
   // CW keyer factory -- listed EXPLICITLY (same rule as the radio units:
   // adapters self-install from initialization; a transitive-only link path
   // would silently drop them from this EXE).
   uCWKeyerBase in '..\..\src\uCWKeyerBase.pas',
   uCWKeyerCAT in '..\..\src\uCWKeyerCAT.pas',
   uCWKeyerWinKey in '..\..\src\uCWKeyerWinKey.pas',
   uCWKeyerCPU in '..\..\src\uCWKeyerCPU.pas',
   uTestCWKeyer in 'uTestCWKeyer.pas',
   uDigitalEngine in '..\..\src\domain\uDigitalEngine.pas',
   uMmttyProtocol in '..\..\src\uMmttyProtocol.pas',
   uMmttyLink in '..\..\src\uMmttyLink.pas',
   uMmttyEngine in '..\..\src\uMmttyEngine.pas',
   uTestMmttyProtocol in 'uTestMmttyProtocol.pas',
   uFldigiLink in '..\..\src\domain\uFldigiLink.pas',
   uDigitalText in '..\..\src\domain\uDigitalText.pas',
   uFldigiXmlRpc in '..\..\src\domain\uFldigiXmlRpc.pas',
   uFldigiEngine in '..\..\src\uFldigiEngine.pas',
   uDigitalEngineSelect in '..\..\src\uDigitalEngineSelect.pas',
   uDigitalProgram in '..\..\src\domain\uDigitalProgram.pas',
   uFontScale in '..\..\src\utils\uFontScale.pas',
   uDigitalWindowRules in '..\..\src\domain\uDigitalWindowRules.pas',
   uDigitalProgramLaunch in '..\..\src\uDigitalProgramLaunch.pas',
   uTestDigitalProgram in 'uTestDigitalProgram.pas',
   uTestDigitalWindowRules in 'uTestDigitalWindowRules.pas',
   uTestFldigiEngine in 'uTestFldigiEngine.pas',
   uTestDigitalEngine in 'uTestDigitalEngine.pas',
   uTestDigitalWiring in 'uTestDigitalWiring.pas',
   uTestDigitalMessages464 in 'uTestDigitalMessages464.pas',
   uTestDefaultCategoryMode in 'uTestDefaultCategoryMode.pas',
   uTestMakrothenScoring in 'uTestMakrothenScoring.pas',
   uTestGridDistanceScoring in 'uTestGridDistanceScoring.pas',
   uTestDigitalSettings in 'uTestDigitalSettings.pas',
   uTestDigitalText in 'uTestDigitalText.pas',
   uExchangeShape in '..\..\src\domain\uExchangeShape.pas',
   uTestExchangeShape in 'uTestExchangeShape.pas',
   uDigitalClick in '..\..\src\uDigitalClick.pas',
   uTestDigitalClick in 'uTestDigitalClick.pas',
   uTestCPUKeyerRing in 'uTestCPUKeyerRing.pas',
   uTestKeyerPortApply in 'uTestKeyerPortApply.pas',
   uTestCPUKeyerTwoRadios in 'uTestCPUKeyerTwoRadios.pas',
   uRadioIcom78 in '..\..\src\radioFactory\uRadioIcom78.pas',
   uRadioIcom707 in '..\..\src\radioFactory\uRadioIcom707.pas',
   uRadioIcom725 in '..\..\src\radioFactory\uRadioIcom725.pas',
   uRadioIcom726 in '..\..\src\radioFactory\uRadioIcom726.pas',
   uRadioIcom728 in '..\..\src\radioFactory\uRadioIcom728.pas',
   uRadioIcom729 in '..\..\src\radioFactory\uRadioIcom729.pas',
   uRadioIcom735 in '..\..\src\radioFactory\uRadioIcom735.pas',
   uRadioIcom736 in '..\..\src\radioFactory\uRadioIcom736.pas',
   uRadioIcom737 in '..\..\src\radioFactory\uRadioIcom737.pas',
   uRadioIcom738 in '..\..\src\radioFactory\uRadioIcom738.pas',
   uRadioIcom746 in '..\..\src\radioFactory\uRadioIcom746.pas',
   uRadioIcom746PRO in '..\..\src\radioFactory\uRadioIcom746PRO.pas',
   uRadioIcom756 in '..\..\src\radioFactory\uRadioIcom756.pas',
   uRadioIcom756PRO in '..\..\src\radioFactory\uRadioIcom756PRO.pas',
   uRadioIcom756PROII in '..\..\src\radioFactory\uRadioIcom756PROII.pas',
   uRadioIcom756PROIII in '..\..\src\radioFactory\uRadioIcom756PROIII.pas',
   uRadioIcom761 in '..\..\src\radioFactory\uRadioIcom761.pas',
   uRadioIcom765 in '..\..\src\radioFactory\uRadioIcom765.pas',
   uRadioIcom775 in '..\..\src\radioFactory\uRadioIcom775.pas',
   uRadioIcom781 in '..\..\src\radioFactory\uRadioIcom781.pas',
   uRadioIcom910 in '..\..\src\radioFactory\uRadioIcom910.pas',
   uRadioIcom970D in '..\..\src\radioFactory\uRadioIcom970D.pas',
   uRadioIcom7200 in '..\..\src\radioFactory\uRadioIcom7200.pas',
   uRadioIcom7110 in '..\..\src\radioFactory\uRadioIcom7110.pas',
   uRadioIcom7410 in '..\..\src\radioFactory\uRadioIcom7410.pas',
   uRadioIcom9100 in '..\..\src\radioFactory\uRadioIcom9100.pas',
   uRadioTenTecOmni6 in '..\..\src\radioFactory\uRadioTenTecOmni6.pas',
   uRadioTenTecOrion in '..\..\src\radioFactory\uRadioTenTecOrion.pas',
   uRadioIcom7700         in '..\..\src\radioFactory\uRadioIcom7700.pas',
   uRadioIcom7800         in '..\..\src\radioFactory\uRadioIcom7800.pas',
   uRadioIcom7850         in '..\..\src\radioFactory\uRadioIcom7850.pas',
   uRadioIcom7851         in '..\..\src\radioFactory\uRadioIcom7851.pas',
   uTestIcomRegistry    in 'uTestIcomRegistry.pas',
   uTestRegistryTaxonomy in 'uTestRegistryTaxonomy.pas',
   // Flex is the only two-constructor registration; list its three units
   // explicitly so their initialization sections self-register in this EXE.
   uRadioFlexAPI        in '..\..\src\radioFactory\uRadioFlexAPI.pas',
   uRadioFlexCAT        in '..\..\src\radioFactory\uRadioFlexCAT.pas',
   uRadioFlex6000       in '..\..\src\radioFactory\uRadioFlex6000.pas',
   uTestFlexRegistry    in 'uTestFlexRegistry.pas',
   uFlexDiscovery       in '..\..\src\radioFactory\uFlexDiscovery.pas',
   uTestFlexDiscovery   in 'uTestFlexDiscovery.pas',
   uTestKenwoodSerial   in 'uTestKenwoodSerial.pas',
   uTestKenwoodLANSplit in 'uTestKenwoodLANSplit.pas',
   uTestFlexAPISplit    in 'uTestFlexAPISplit.pas',
   uTestTenTecModeSet   in 'uTestTenTecModeSet.pas',
   uTestIcomSplitFilterRIT in 'uTestIcomSplitFilterRIT.pas',
   uTestRadioTCI        in 'uTestRadioTCI.pas',
   uTestTCIRefusal      in 'uTestTCIRefusal.pas',
   uTestDXLabCommanderProtocol in 'uTestDXLabCommanderProtocol.pas',
   uTestRadioDXLabCommander in 'uTestRadioDXLabCommander.pas',
   uTestFLRigXmlRpc in 'uTestFLRigXmlRpc.pas',
   uTestFldigiXmlRpc in 'uTestFldigiXmlRpc.pas',
   uTestSerialParams    in 'uTestSerialParams.pas',
   uTestComPortEnumerator in 'uTestComPortEnumerator.pas',
   uTestPortAddress in 'uTestPortAddress.pas',
   uTestSerialLinkKind in 'uTestSerialLinkKind.pas',
   uTestSerialDiagnosis in 'uTestSerialDiagnosis.pas',
   uTestSerialHandleInherit in 'uTestSerialHandleInherit.pas',
   uTestSerialUnplug    in 'uTestSerialUnplug.pas',
   uTestPortHolder in 'uTestPortHolder.pas',
   uTestSettingsModel in 'uTestSettingsModel.pas',
   uTestSettingsConvert in 'uTestSettingsConvert.pas',
   uSettingsConvert in '..\..\src\uSettingsConvert.pas',
   uTestSettingsPrecedence in 'uTestSettingsPrecedence.pas',
   uTestTLSRefusal in 'uTestTLSRefusal.pas',
   uTestHttpSecrets in 'uTestHttpSecrets.pas',
   uTestFakeTransport in 'uTestFakeTransport.pas',
   uTestCloudlog in 'uTestCloudlog.pas',
   uTestQRZLogbook in 'uTestQRZLogbook.pas',
   uTestACLog in 'uTestACLog.pas',
   uTestHttpTransport in 'uTestHttpTransport.pas',
   uTestUrlTest in 'uTestUrlTest.pas',
   uTestQsoRecording in 'uTestQsoRecording.pas',
   uTestVerifyServer in 'uTestVerifyServer.pas',
   uTestHamScoreStatus in 'uTestHamScoreStatus.pas',
   uTestNothingSent in 'uTestNothingSent.pas',
   uTestPlainHttpUrl in 'uTestPlainHttpUrl.pas',
   uTestWRLDelivery in 'uTestWRLDelivery.pas',
   uTestExternalLoggers in 'uTestExternalLoggers.pas',
   uTestShowOffScreen in 'uTestShowOffScreen.pas',
   uTestExternalLoggerGrid in 'uTestExternalLoggerGrid.pas',
{$IFDEF DARWIN}
   uTestMacExit in 'uTestMacExit.pas',
{$ENDIF}
   uTestExternalLoggerActions in 'uTestExternalLoggerActions.pas',
   uTestExternalLoggerStatusModel in 'uTestExternalLoggerStatusModel.pas',
   uTestColumnWidthStore in 'uTestColumnWidthStore.pas',
   uTestColumnHeaders in 'uTestColumnHeaders.pas',
   uTestAltDragMove in 'uTestAltDragMove.pas',
   uTestExternalLoggerFields in 'uTestExternalLoggerFields.pas',
   uTestPasswordRevealLayout in 'uTestPasswordRevealLayout.pas',
   uTestRadioEditHamLib in 'uTestRadioEditHamLib.pas',
   uTestEditQSOLayout in 'uTestEditQSOLayout.pas',
   uTestExternalLoggerEditorLayout in 'uTestExternalLoggerEditorLayout.pas',
   uTestConfigDefaults in 'uTestConfigDefaults.pas',
   uTestTransverterOffset in 'uTestTransverterOffset.pas',
   uTestRadioSupportsCaps in 'uTestRadioSupportsCaps.pas',
   uTestRadioSocketProbe in 'uTestRadioSocketProbe.pas',
   uIcomNetworkTypes    in '..\..\src\uIcomNetworkTypes.pas',
   uIcomNetworkTransport in '..\..\src\uIcomNetworkTransport.pas',
   uTestIcomTeardown    in 'uTestIcomTeardown.pas',
   uTestIcomTxHistory   in 'uTestIcomTxHistory.pas',
   uTestHamLibIDs       in 'uTestHamLibIDs.pas',
   uTestDXClusterClient in 'uTestDXClusterClient.pas',
   uNetHello in '..\..\src\uNetHello.pas',
   uNetLink in '..\..\src\uNetLink.pas',
   uNetFraming in '..\..\src\uNetFraming.pas',
   uNetResend in '..\..\src\uNetResend.pas',
   uGuidSet in '..\..\src\uGuidSet.pas',
   uServerLogHealth in '..\..\src\uServerLogHealth.pas',
   uTestServerLogHealth in 'uTestServerLogHealth.pas',
   uNetCatchUp in '..\..\src\uNetCatchUp.pas',
   uTestNetSupport in 'uTestNetSupport.pas',
   uTestMainFormHarness in 'uTestMainFormHarness.pas',
   uTestNetFraming in 'uTestNetFraming.pas',
   uTestNetWireSizes in 'uTestNetWireSizes.pas',
   uTestNetHello in 'uTestNetHello.pas',
   uTestHostResolve in 'uTestHostResolve.pas',
   uTestNetResend in 'uTestNetResend.pas',
   uTestNetClientPackets in 'uTestNetClientPackets.pas',
   uTestNetCatchUp in 'uTestNetCatchUp.pas',
   uTestNetRestock in 'uTestNetRestock.pas',
   uTestNetLink in 'uTestNetLink.pas',
   uDXSpotParse         in '..\..\src\uDXSpotParse.pas',
   uCallHistory         in '..\..\src\uCallHistory.pas',
   uCallHistoryDownload in '..\..\src\uCallHistoryDownload.pas',
   uTRMasterDownloadResult in '..\..\src\uTRMasterDownloadResult.pas',
   uSpotAge             in '..\..\src\uSpotAge.pas',
   uLogTime             in '..\..\src\uLogTime.pas',
   uSelfSpotRule        in '..\..\src\uSelfSpotRule.pas',
   uSpecialCalls        in '..\..\src\uSpecialCalls.pas',
   uSpecialCallStatus   in '..\..\src\uSpecialCallStatus.pas',
   uTestSpecialCalls    in 'uTestSpecialCalls.pas',
   uTestSelfSpot        in 'uTestSelfSpot.pas',
   uBandMapOrder        in '..\..\src\uBandMapOrder.pas',
   uTestBandMapOrder    in 'uTestBandMapOrder.pas',
   uTelnetTrace         in '..\..\src\uTelnetTrace.pas',
   uCrashLog            in '..\..\src\uCrashLog.pas',
   Version              in '..\..\src\Version.pas',
   uHPTimer             in '..\..\src\utils\uHPTimer.pas',
   uTestHPTimer         in 'uTestHPTimer.pas',
   uCWTimingLog         in '..\..\src\uCWTimingLog.pas',
   uTestCWTimingLog     in 'uTestCWTimingLog.pas',
   uTestCwSessionValues in 'uTestCwSessionValues.pas',  (* issue 487 *)
   uTestLiveSettings in 'uTestLiveSettings.pas',        (* issue 487 *)
   uKeychain         in '..\..\src\uKeychain.pas',
   uWindowSnap          in '..\..\src\uWindowSnap.pas',
   uClusterTokens       in '..\..\src\uClusterTokens.pas',
   uStateDistance       in '..\..\src\uStateDistance.pas',
   uTestDXSpotParse     in 'uTestDXSpotParse.pas',
   uTestSpotAge         in 'uTestSpotAge.pas',
   uTestFunctionKeyBank in 'uTestFunctionKeyBank.pas',
   uCallbookBase       in '..\..\src\uCallbookBase.pas',
   uCallbookRegistry   in '..\..\src\uCallbookRegistry.pas',
   uCallbookHamDB       in '..\..\src\uCallbookHamDB.pas',
   uCallbookFactory     in '..\..\src\uCallbookFactory.pas',
   uTestCallbook        in 'uTestCallbook.pas',
   uSearchMatch         in '..\..\src\uSearchMatch.pas',
   uSearchBox           in '..\..\src\ui\lcl\uSearchBox.pas',
   uTestSearchBox       in 'uTestSearchBox.pas',
   uMacScrollGuard,       (* InstallMacScrollGuard, below *)
   uTestMacAppearance   in 'uTestMacAppearance.pas',
   uTestDrawnColors     in 'uTestDrawnColors.pas',
   uParkHint            in '..\..\src\ui\lcl\uParkHint.pas',
   uListOrder           in '..\..\src\uListOrder.pas',
   uTestListOrder       in 'uTestListOrder.pas',
   uSetupWizard         in '..\..\src\uSetupWizard.pas',
   uTestSetupWizard     in 'uTestSetupWizard.pas',
   uSetupWizardForm     in '..\..\src\ui\lcl\uSetupWizardForm.pas',
   uTestSetupWizardForm in 'uTestSetupWizardForm.pas',
   uContestTimeLeft     in '..\..\src\uContestTimeLeft.pas',
   uTestContestTimeLeft in 'uTestContestTimeLeft.pas',
   uClockWatch          in '..\..\src\uClockWatch.pas',
   uTestClockWatch      in 'uTestClockWatch.pas',
   uCaptionText         in '..\..\src\ui\lcl\uCaptionText.pas',
   uTestCaptionText     in 'uTestCaptionText.pas',
   uTestStartupTaskBar  in 'uTestStartupTaskBar.pas',
   uTestSpotStore      in 'uTestSpotStore.pas',
   uTestTelnetTrace     in 'uTestTelnetTrace.pas',
   uTestLogTime         in 'uTestLogTime.pas',
   uTestTelnetConsoleKinds in 'uTestTelnetConsoleKinds.pas',
   uTestCrashContext    in 'uTestCrashContext.pas',
   uTestKeychain     in 'uTestKeychain.pas',
   uTestSecretDefaults in 'uTestSecretDefaults.pas',
   uTestWindowSnap      in 'uTestWindowSnap.pas',
   uAppPaths            in '..\..\src\uAppPaths.pas',
   uDomFileKeys         in '..\..\src\uDomFileKeys.pas',
   uNewContestHostArea  in '..\..\src\uNewContestHostArea.pas',
   uRoverState          in '..\..\src\uRoverState.pas',
   uMessageText         in '..\..\src\uMessageText.pas',
   uMessageImport       in '..\..\src\uMessageImport.pas',
   uNetPass             in '..\..\src\uNetPass.pas',
   uRoverSession        in '..\..\src\uRoverSession.pas',
   uCountyLegs          in '..\..\src\uCountyLegs.pas',
   uWinKeyerCheck       in '..\..\src\uWinKeyerCheck.pas',
   uNewContestHome      in '..\..\src\uNewContestHome.pas',
   uDomInclude          in '..\..\src\uDomInclude.pas',
   uContestNames        in '..\..\src\uContestNames.pas',
   uTLSTrust            in '..\..\src\utils\uTLSTrust.pas',
   uHttpTransport       in '..\..\src\utils\uHttpTransport.pas',
   uHttpTransportGeneric in '..\..\src\utils\uHttpTransportGeneric.pas',
   uHttpTransportWinHttp in '..\..\src\utils\uHttpTransportWinHttp.pas',
   uHTTPDownload        in '..\..\src\utils\uHTTPDownload.pas',
   uUrlTest             in '..\..\src\utils\uUrlTest.pas',
   uUrlTestButton       in '..\..\src\ui\lcl\uUrlTestButton.pas',
   uLogBinaryFile       in '..\..\src\uLogBinaryFile.pas',
   uTestLogBinaryFile   in 'uTestLogBinaryFile.pas',
   uLogSchema           in '..\..\src\domain\uLogSchema.pas',
uContestFileKind           in '..\..\src\domain\uContestFileKind.pas',
   uLogRepository       in '..\..\src\uLogRepository.pas',
   uTestLogRepository   in 'uTestLogRepository.pas',
   uLogContestStatements in '..\..\src\uLogContestStatements.pas',
   uTestLogContestStatements in 'uTestLogContestStatements.pas',
   uLogNote             in '..\..\src\domain\uLogNote.pas',
   uTestLogNote         in 'uTestLogNote.pas',
   uTestLogNaming       in 'uTestLogNaming.pas',
   uLogMove             in '..\..\src\domain\uLogMove.pas',
   uTestLogMove         in 'uTestLogMove.pas',
uTestContestFileKind       in 'uTestContestFileKind.pas',
   uOpenLogRelaunch     in '..\..\src\uOpenLogRelaunch.pas',
   uWRLLogSwitch        in '..\..\src\uWRLLogSwitch.pas',
   uTestOpenLogRelaunch in 'uTestOpenLogRelaunch.pas',
   uStartupArgs         in '..\..\src\uStartupArgs.pas',
   uTestStartupArgs     in 'uTestStartupArgs.pas',
   uLogImport           in '..\..\src\uLogImport.pas',
   uTestLogImport       in 'uTestLogImport.pas',
   (* uLogStore itself, through its entry points -- a write never assumes the
      .TRW already holds it. *)
   uTestLogStore        in 'uTestLogStore.pas',
   uLogDatabase         in '..\..\src\domain\uLogDatabase.pas',
   uTestLogDatabase     in 'uTestLogDatabase.pas',
   (* Issue 298 stage 1: the received year's field, column, migration, import
      and wire. *)
   uTestLogReceivedYear in 'uTestLogReceivedYear.pas',
   (* Issue 298 stage 3: the year on screen and in every export, the zone
      box of Edit QSO, and the my_cq_zone a year contest records. *)
   uTestReceivedYearDisplay in 'uTestReceivedYearDisplay.pas',
   (* ARRL 10 Meter's ITU region on screen: the log grid's REG column and
      blank number cell, and Edit QSO's Contest Specific region box. *)
   uTestITURegionDisplay in 'uTestITURegionDisplay.pas',
   (* Issue 506: POTA's log grid shows both signal reports and the state
      beside the parks -- the RST S, RST R and State columns. *)
   uTestPOTALogColumns in 'uTestPOTALogColumns.pas',
   (* Issue 298: the SENT year is MY LICENSE YEAR, a setting of its own -- its
      reading, the three kinds, the station fact, the readers, the legacy move. *)
   uTestLicenseYearSetting in 'uTestLicenseYearSetting.pas',
   (* Issue 300: a Station-page year edit while the open contest sends the
      year -- the question's rule, and what each answer writes. *)
   uLicenseYearChange   in '..\..\src\uLicenseYearChange.pas',
   uTestLicenseYearScope in 'uTestLicenseYearScope.pas',
   (* Issue 300, log schema 8: the licence year a QSO sent is its row's --
      the rule, the reader, the column, the migration, the backfill and the
      correction. *)
   uTestLogYearSent     in 'uTestLogYearSent.pas',
   (* Log schema 9: every station fact is kept on the QSO or named as not
      per-QSO -- the table, the capture, the column, the migration, the
      backfill, the import and the Sweepstakes sent line. *)
   uStationFactRecord   in '..\..\src\uStationFactRecord.pas',
   uTestLogStationFacts in 'uTestLogStationFacts.pas',
   (* Log schema 10: the contest's own rule stored on the QSO (is_off_contest)
      -- the migration, the one-shot stamp, and a write that carries it back. *)
   uTestLogOffContest   in 'uTestLogOffContest.pas',
   (* Log schema 11: sixteen never-written qso columns removed by a table
      rebuild -- over a real schema-10 file (issue 94). *)
   uTestLogDroppedColumns in 'uTestLogDroppedColumns.pas',
   (* Stage W1 (issues 300/341): the wire's column table pinned to the qso
      table, and the codec against Python's golden vectors. *)
   uTestWireColumns in 'uTestWireColumns.pas',
   uTestWireQso in 'uTestWireQso.pas',
   (* Stage W2 (issues 300/341): the server's SQLite store of wire rows. *)
   uQsoColumns in '..\..\src\uQsoColumns.pas',
   uServerWireStore in '..\..\src\uServerWireStore.pas',
   uTestServerWireStore in 'uTestServerWireStore.pas',
   (* Protocol 5 (W3+W5): what the server decides about one wire QSO message. *)
   uServerWireFrames in '..\..\src\uServerWireFrames.pas',
   uTestServerWireFrames in 'uTestServerWireFrames.pas',
   (* An older log is backed up before it is upgraded (NY4I, 2026-11-19). *)
   uTestLogMigrationBackup in 'uTestLogMigrationBackup.pas',
   (* Schema 9 phase 2: a Station-page edit of ANY value the open contest
      uses (the generalised issue 300 rule), the contest's use of a value,
      Edit QSO's check of a changed value, and the station-value correction. *)
   uStationFactChange   in '..\..\src\uStationFactChange.pas',
   uTestStationFactChange in 'uTestStationFactChange.pas',
   uOpenLogExchange     in '..\..\src\uOpenLogExchange.pas',
   (* The contest values window's rules (plan 2.4 / 2.5, stage 4). *)
   uContestValues       in '..\..\src\uContestValues.pas',
   uMessagePreview      in '..\..\src\uMessagePreview.pas',
   uStationZones       in '..\..\src\uStationZones.pas',
   uCallStation        in '..\..\src\uCallStation.pas',
   uTestContestValues   in 'uTestContestValues.pas',
   uTestKeptBroadcasts  in 'uTestKeptBroadcasts.pas',
   (* A contact whose submode nobody stated (issue 582). *)
   uMissingSubmode      in '..\..\src\uMissingSubmode.pas',
   uUnknownSubmodes     in '..\..\src\uUnknownSubmodes.pas',
   uTestMissingSubmode  in 'uTestMissingSubmode.pas',
   (* Passing the mic: whom the swap-operator command logs in (issue 508). *)
   uOperatorSwap        in '..\..\src\uOperatorSwap.pas',
   uTestOperatorSwap    in 'uTestOperatorSwap.pas',
   (* A locked log: the busy classifier, the lock probe, the stale-snapshot
      write, the WRL worker's rollback and the watchdog (2026-10-31). *)
   uLogConnectionWatch  in '..\..\src\domain\uLogConnectionWatch.pas',
   uTestLogLocking      in 'uTestLogLocking.pas',
   uLogBackup           in '..\..\src\domain\uLogBackup.pas',
   uTestLogBackup       in 'uTestLogBackup.pas',
   (* Issue 242 stage 1: restoring the log from a backup, the damaged one
      set aside. *)
   uLogRestore          in '..\..\src\domain\uLogRestore.pas',
   uTestLogRestore      in 'uTestLogRestore.pas',
   uLogBackupWorker     in '..\..\src\domain\uLogBackupWorker.pas',
   uSubmitSequence      in '..\..\src\domain\uSubmitSequence.pas',
   uTestSubmitSequence  in 'uTestSubmitSequence.pas',
   uTestLogBackupWorker in 'uTestLogBackupWorker.pas',
   uBackupCopier        in '..\..\src\domain\uBackupCopier.pas',
   uTestBackupCopier    in 'uTestBackupCopier.pas',
   uQsoMyFacts          in '..\..\src\domain\uQsoMyFacts.pas',
   uLogMemberNumberMove in '..\..\src\domain\uLogMemberNumberMove.pas',
   uTestLogMemberNumberMove in 'uTestLogMemberNumberMove.pas',
   uBandFrequency       in '..\..\src\domain\uBandFrequency.pas',
   uTestLogMyFacts      in 'uTestLogMyFacts.pas',
   uTestPostUnitReports in 'uTestPostUnitReports.pas',
   uTestDistinctAdditionalExport in 'uTestDistinctAdditionalExport.pas',
   uTestWAEQTC in 'uTestWAEQTC.pas',
   uTestCabrilloActivation in 'uTestCabrilloActivation.pas',
   uTestQTCCounts       in 'uTestQTCCounts.pas',
   uTestScoringMyFacts  in 'uTestScoringMyFacts.pas',
   uNewContestCommands  in '..\..\src\uNewContestCommands.pas',
   uTestNewContestCommands in 'uTestNewContestCommands.pas',
   uTestNewContestHostArea in 'uTestNewContestHostArea.pas',
   uTestRoverState      in 'uTestRoverState.pas',
   uTestCountyLegs      in 'uTestCountyLegs.pas',
   uTestMessageText     in 'uTestMessageText.pas',
   uTestNetPass         in 'uTestNetPass.pas',
   uTestNewContestHome  in 'uTestNewContestHome.pas',
   (* Design 7.12: a station fact is a default a contest may override. *)
   uTestStationFactOverrides in 'uTestStationFactOverrides.pas',
   uTestCallStation in 'uTestCallStation.pas',
   uTestStationValueKept in 'uTestStationValueKept.pas',
   (* M9b: the New Contest drop-down's list, and a CATEGORY-POWER change. *)
   uContestChoices      in '..\..\src\uContestChoices.pas',
   (* The New Contest dialog's Last Contest button: the log read without
      adopting it, and the caption fitted to the button. *)
   uLogFileFacts        in '..\..\src\domain\uLogFileFacts.pas',
   uLatestContest       in '..\..\src\uLatestContest.pas',
   uRestoreChoice       in '..\..\src\uRestoreChoice.pas',
   uRestoreLogForm      in '..\..\src\ui\lcl\uRestoreLogForm.pas',
   uProgressForm        in '..\..\src\ui\lcl\uProgressForm.pas',
   uTestLatestContest   in 'uTestLatestContest.pas',
   (* Issue #461: program messages from a prior contest log, read-only. *)
   uTestMessageImportDatabase in 'uTestMessageImportDatabase.pas',
   uCategoryPowerChange in '..\..\src\uCategoryPowerChange.pas',
   (* Issue 201: the band map or the dupe sheet, by CATEGORY-ASSISTED. *)
   uCategoryWindow      in '..\..\src\uCategoryWindow.pas',
   (* Plan stage e2: the main window's arithmetic, and its layout pinned. *)
   uMainLayout          in '..\..\src\uMainLayout.pas',
   uTestMainLayout      in 'uTestMainLayout.pas',
   uTestContestUI       in 'uTestContestUI.pas',
   (* M10 S8: every contest's identity values, frozen as literals when the
      tables were deleted. *)
   uTestContestIdentityPin in 'uTestContestIdentityPin.pas',
   (* M11 S0b: every contest's six session kinds at every matrix station,
      frozen as literals before the kinds move into the classes. *)
   uTestContestKindPin  in 'uTestContestKindPin.pas',
   (* M11 S3: every prefix contest's key, at stations the matrix does not
      run, frozen against the old SetPrefix before the rule moved. *)
   uTestPrefixMultiplierKey in 'uTestPrefixMultiplierKey.pas',
   (* M11 S4: every DX contest's key, country mode and remaining-countries
      filter, at stations the matrix does not run, frozen against the old
      GetDXQTH / country-mode set / FillVisibleBytes before the rule moved. *)
   uTestDXMultiplierKey in 'uTestDXMultiplierKey.pas',
   (* M11 S5: every zone contest's zone count, zone list and zero-based
      numbering, at stations the matrix does not run (a JA entrant), frozen
      against the old session-kind readers before the rule moved. *)
   uTestZoneMultiplier  in 'uTestZoneMultiplier.pas',
   (* Issue 222: IARU's same-zone point is the QSO's own ITU zone. *)
   uTestIARUScoring     in 'uTestIARUScoring.pas',
   (* Issue 225: the Black Sea Cup's same-zone point is the ITU zone, OZCR-Z's
      is pinned as transcribed, and an ITU-zone contest's default exchange
      sends the ITU zone the export prints. *)
   uTestITUZoneContests in 'uTestITUZoneContests.pas',
   (* P7: the Super Check Partial cell buffer, over the matrix's TRMASTER fixture. *)
   uTestLogSCP          in 'uTestLogSCP.pas',
   (* Live reload of TRMASTER.DTA and a call history file, mid-contest
      (NY4I, 2026-11-20): snapshot swap, no restart. *)
   uTestLiveDataSwap    in 'uTestLiveDataSwap.pas',
   (* Issue 89 / audit 6.6: the TNC packet object's spot memory and display
      line buffer, pinned before the object became a class. *)
   uTestLogPack         in 'uTestLogPack.pas',
   (* M11 S6 part 1: every contest's domestic QTH rule that is not the
      domestic file, its hint and its four yes/no answers, at stations the
      matrix does not run, frozen against the old GetDomQTH, DomStringParse
      and session-kind tests before the rules moved. *)
   uTestDomesticMultiplier in 'uTestDomesticMultiplier.pas',
   (* M11 S7: the exchange RULES the engine decided by the session shape
      -- the rover county, several QTHs, a blank exchange, CQ WW RTTY's
      state, the park lookup, the FISTS score -- frozen against the old
      compares before they moved. *)
   uTestExchangeRules   in 'uTestExchangeRules.pas',
   (* Issue 292: a second Enter in CQ mode on an empty exchange says why
      nothing was logged. *)
   uTestEmptyExchangeNotice in 'uTestEmptyExchangeNotice.pas',
   (* Issue 296: the received exchange, in words, from the contest's own
      field list. *)
   uExchangeHint in '..\..\src\uExchangeHint.pas',
   uTestExchangeHint in 'uTestExchangeHint.pas',
   (* M11 S9a: every contest's received-exchange field list, at stations
      the matrix does not run, frozen against the old
      SetUpExchangeInformation before it moved into the classes. *)
   uTestExchangeFields  in 'uTestExchangeFields.pas',
   (* M11 S9b: every contest's ADIF STX_STRING at every roster station,
      frozen against the old FormatADIFExchangeOfKind before it moved into
      the classes. *)
   uTestADIFSentExchange in 'uTestADIFSentExchange.pas',
   (* 2026-10-17: every contest's ADIF exchange tags are exactly the ones its
      own ReceivedExchangeFields declares (TContestBase.EmitADIFReceivedFields). *)
   uTestADIFReceivedFields in 'uTestADIFReceivedFields.pas',
   (* M11 S9c: every contest's two Cabrillo exchange columns at every roster
      station, frozen against the old FormatCabrilloExchangeOfKind before it
      moved into the classes. *)
   uTestCabrilloColumns in 'uTestCabrilloColumns.pas',
   (* #109: LITERAL DOMESTIC QTH writes the logged QTH on a Cabrillo line. *)
   uTestCabrilloReceivedQTH in 'uTestCabrilloReceivedQTH.pas',
   (* The website is one constant (Version.TR4W_WEBSITE), and every address
      built from it is byte for byte what it was. *)
   uTestTR4WWebsite in 'uTestTR4WWebsite.pas',
   (* M11 S9d: how every contest parses a typed exchange at every roster
      station -- which engine parser it asks for and every rule around it --
      frozen against the old ParseExchangeShape before it moved into the
      classes. *)
   uTestExchangeParse in 'uTestExchangeParse.pas',
   (* M11 S9d: the engine's parsers as a stub the parse tests share -- each
      installs what its parsers "do" and sees which one a contest asked for,
      by name. *)
   uTestExchangeParserStub in 'uTestExchangeParserStub.pas',
   (* M11 S9e part 1: the last three readers of the session's exchange kind
      outside the initial exchange -- the Sweepstakes log columns, the default
      CW exchange messages set-up writes, and whether an exchange word may be
      a grid square -- frozen against the old kind tests before they moved
      into the classes. *)
   uTestExchangeKindReaders in 'uTestExchangeKindReaders.pas',
   (* Every contest's log grid columns and CATEGORY-MODE by the old
      DERIVATION, dumped to log-columns-today.txt -- the seed of the stated
      pin; and the roster and line format it shares (docs/LOG_COLUMNS_DESIGN.md). *)
   uTestLogColumnsDump  in 'uTestLogColumnsDump.pas',
   (* Every contest STATES its log columns and its CATEGORY-MODE (NY4I,
      2026-12-15): the worklist, the invariants and the exhaustive pin
      against fixtures/log-columns-stated.txt. *)
   uTestLogColumnsStated in 'uTestLogColumnsStated.pas',
   (* EVERY CONTEST STATES ITS EDIT QSO CONTEST SPECIFIC BOXES (issue 486,
      2026-12-20): the worklist and the exhaustive pin against
      fixtures/contest-specific-stated.txt. *)
   uTestContestSpecificStated in 'uTestContestSpecificStated.pas',
   uTestByIdExchanges in 'uTestByIdExchanges.pas',
   (* POTA as a contest class (design Q6, 2026-10-13). *)
   uTestContestPOTA     in 'uTestContestPOTA.pas',
   (* One contact is one record, however many parks (issue 399). *)
   uTestReceivedParks   in 'uTestReceivedParks.pas',
   uTestEditedExchange  in 'uTestEditedExchange.pas',
   uTestLogGridWrap   in 'uTestLogGridWrap.pas',
   (* The parks an activator chooses, and their control (issue 398). *)
   uPOTAParkChoice      in '..\..\src\uPOTAParkChoice.pas',
   uReceivedParks       in '..\..\src\uReceivedParks.pas',
   uEditedExchange      in '..\..\src\uEditedExchange.pas',
   (* The totals grid's Parks row: distinct parks worked per band. *)
   uParksWorked         in '..\..\src\uParksWorked.pas',
   uTestParksWorked     in 'uTestParksWorked.pas',
   uPOTAActivation      in '..\..\src\uPOTAActivation.pas',
   uPOTAListOffer       in '..\..\src\uPOTAListOffer.pas',
   uParkStateRow        in '..\..\src\uParkStateRow.pas',
   uAlertNote           in '..\..\src\ui\lcl\uAlertNote.pas',
   uParkListFrame       in '..\..\src\ui\lcl\uParkListFrame.pas' {fraParkList: TFrame},
   uParkPickerForm      in '..\..\src\ui\lcl\uParkPickerForm.pas' {frmParkPicker},
   uTestParkPicker      in 'uTestParkPicker.pas',
   uTestPOTAParkChoice  in 'uTestPOTAParkChoice.pas',
   uTestParkListFrame   in 'uTestParkListFrame.pas',
   uTestSettingsBinding in 'uTestSettingsBinding.pas',
   (* Q62: the CTY entity -> ADIF DXCC table, held to the shipped cty.dat. *)
   uTestDXCCEntities    in 'uTestDXCCEntities.pas',
   (* The Delaware QSO Party, a new contest (design 7.14, 8.2q). *)
   uTestContestDelawareQP in 'uTestContestDelawareQP.pas',
   (* The Nebraska QSO Party, a new contest, and the New England rename
      with its legacy name (design Q105, 2026-10-16). *)
   uTestContestNebraskaQP in 'uTestContestNebraskaQP.pas',
   (* WRT, the Weekly RTTY Test, a new contest registered by its id
      (issue 25, 2026-11-22). *)
   uTestContestWRT in 'uTestContestWRT.pas',
   uTestContestLZDX in 'uTestContestLZDX.pas',
   (* The UBA DX contest, CW and SSB, against the sponsor's 2027 rules
      (2026-12-20). *)
   uTestContestUBA in 'uTestContestUBA.pas',
   uTestContestCWOps in 'uTestContestCWOps.pas',
   (* The FOC Marathon's number is the received member number (issue #486). *)
   uTestContestFOCMarathon in 'uTestContestFOCMarathon.pas',
   (* Every contest carrying a QTH refuses an invalid one (issue #467). *)
   uTestInvalidQTHRefused in 'uTestInvalidQTHRefused.pas',
   uTestContestBARTG in 'uTestContestBARTG.pas',
   (* The URC DX RTTY Contest, the first real contest registered by its id
      (Q138, 2026-10-22). *)
   uTestContestURCDXRTTY in 'uTestContestURCDXRTTY.pas',
   uTestContestRSGBCommonwealth in 'uTestContestRSGBCommonwealth.pas',
   uTestContestUKSMGSummerEs in 'uTestContestUKSMGSummerEs.pas',
   uTestContestMarconiClubQP in 'uTestContestMarconiClubQP.pas',
   uTestContestCroatian in 'uTestContestCroatian.pas',
   uTestClubMemberNumber in 'uTestClubMemberNumber.pas',
   uTestContestRusWWDigi in 'uTestContestRusWWDigi.pas',
   (* The Georgia QSO Party, a new contest registered by its id
      (2026-10-23). *)
   uTestContestGeorgiaQP in 'uTestContestGeorgiaQP.pas',
   (* The North Dakota QSO Party, a new contest registered by its id
      (2026-10-26) -- NY4I's acceptance test of ADDING_A_CONTEST.md. *)
   uTestContestNorthDakotaQP in 'uTestContestNorthDakotaQP.pas',
   (* The Oklahoma QSO Party, a new contest registered by its id
      (2026-10-26, #126). *)
   uTestContestOklahomaQP in 'uTestContestOklahomaQP.pas',
   (* The Minnesota QSO Party's 2027 rules (2026-11-04, #193). *)
   uTestContestMinnesotaQP in 'uTestContestMinnesotaQP.pas',
   (* The New Mexico QSO Party, a new contest registered by its id
      (2026-10-26, #125). *)
   uTestContestNewMexicoQP in 'uTestContestNewMexicoQP.pas',
   (* The Ontario QSO Party, a new contest registered by its id
      (2026-10-26, #127). *)
   uTestContestOntarioQP in 'uTestContestOntarioQP.pas',
   (* The Quebec QSO Party, a new contest registered by its id
      (2026-10-26, #128). *)
   uTestContestQuebecQP in 'uTestContestQuebecQP.pas',
   uTestContestNewJerseyQP in 'uTestContestNewJerseyQP.pas',
   uTestContestAlabamaQP in 'uTestContestAlabamaQP.pas',
   uTestContestWestVirginiaQP in 'uTestContestWestVirginiaQP.pas',
   uTestContestArkansasQP in 'uTestContestArkansasQP.pas',
   uTestContestKentuckyQP in 'uTestContestKentuckyQP.pas',
   uTestContestKansasQP in 'uTestContestKansasQP.pas',
   uTestContestIowaQP in 'uTestContestIowaQP.pas',
   uTestContestHawaiiQP in 'uTestContestHawaiiQP.pas',
   (* Winter Field Day against the sponsor's 2027 rules (2026-11-19): its
      bands, its modes and the WSJT ones it refuses, its schedule. *)
   uTestContestWinterFieldDay in 'uTestContestWinterFieldDay.pas',
   (* The South Dakota QSO Party, a new contest registered by its id, and
      its split score (2026-11-18, #129). *)
   uTestContestSouthDakotaQP in 'uTestContestSouthDakotaQP.pas',
   (* The Illinois QSO Party, a new contest registered by its id
      (2026-11-18, #119). *)
   uTestContestIllinoisQP in 'uTestContestIllinoisQP.pas',
   (* The Louisiana QSO Party, a new contest registered by its id
      (2026-11-18, #122), and the multiplier-mode seam its rule 9.1 needed
      (CW and digital are one multiplier mode). *)
   uTestContestLouisianaQP in 'uTestContestLouisianaQP.pas',
   uTestMultiplierMode in 'uTestMultiplierMode.pas',
   (* The Mississippi QSO Party, a new contest registered by its id
      (2026-11-18, #123): FT4/FT8 grids on the prefix sheet, and an
      in-state entrant's grids counted divided by four, rounded up. *)
   uTestContestMississippiQP in 'uTestContestMississippiQP.pas',
   (* The Canadian Prairies QSO Party, a new contest registered by its id
      (2026-11-18, #117), and the first party whose host is several
      provinces (HostState 'AB SK MB'; ADIF STATE per district). *)
   uTestContestCanadianPrairiesQP in 'uTestContestCanadianPrairiesQP.pas',
   (* The Atlantic Canada QSO Party, a new contest registered by its id
      (2026-11-18, #116): the second multi-province party, its in-region
      province per band and mode on the prefix sheet, and its bonus
      stations. *)
   uTestContestAtlanticCanadaQP in 'uTestContestAtlanticCanadaQP.pas',
   uTestContestSouthCarolinaQP in 'uTestContestSouthCarolinaQP.pas',
   (* The Vermont QSO Party, a new contest registered by its id
      (2026-11-10, #130). *)
   uTestContestVermontQP in 'uTestContestVermontQP.pas',
   (* A second domestic multiplier key per QSO: the host state a party's
      in-state county QSO also earns (#317, 2026-11-13). *)
   uTestAdditionalDomesticMultiplier in 'uTestAdditionalDomesticMultiplier.pas',
   (* The digital QSOs' share of the points in the score's totals -- the
      seam the South Dakota QSO Party's split score reads (#129,
      2026-11-18). *)
   uTestDigitalQSOPoints in 'uTestDigitalQSOPoints.pas',
   (* The New Hampshire QSO Party, a new contest registered by its id
      (2026-11-10, #112). *)
   uTestContestNewHampshireQP in 'uTestContestNewHampshireQP.pas',
   (* The party base's SentLocation / LocationOrOwnCountry -- a DX entrant
      sends its own country; lifted from North Dakota for Oklahoma. *)
   uTestContestStateQSOPartyBase in 'uTestContestStateQSOPartyBase.pas',
   (* A shipped .dom through the real loader, its INCLUDEs followed by the
      test -- lifted from the New England tests (#88, 2026-10-26). *)
   uTestShippedDom in 'uTestShippedDom.pas',
   (* The New England QSO Party's 2026-10-23 sponsor rules: digital points,
      no DX cap, 14 provinces, DC as MD, digital dupes as CW. *)
   uTestContestNewEnglandQP in 'uTestContestNewEnglandQP.pas',
   (* The Missouri, California and British Columbia QSO parties' 2026
      sponsor rules (#88, 2026-10-26). *)
   uTestContestMissouriQP in 'uTestContestMissouriQP.pas',
   uTestContestCaliforniaQP in 'uTestContestCaliforniaQP.pas',
   uTestContestBritishColumbiaQP in 'uTestContestBritishColumbiaQP.pas',
   (* The New York QSO Party's 2026 sponsor rules (#88, 2026-11-19). *)
   uTestContestNewYorkQP in 'uTestContestNewYorkQP.pas',
   (* The Florida and Wisconsin QSO parties' 2026 sponsor rules (#88 round
      2, 2026-10-26). *)
   uTestContestFloridaQP in 'uTestContestFloridaQP.pas',
   uTestContestWisconsinQP in 'uTestContestWisconsinQP.pas',
   (* #88 round 3 (2026-10-26): the 7QP and Salmon Run DX caps, the rover
      dupe key, Indiana per mode, NC's states, and the host state that is no
      multiplier for an in-state entrant -- one unit per party, and the
      questions they share. *)
   uTestQSOPartyRules in 'uTestQSOPartyRules.pas',
   uTestContestSevenQP in 'uTestContestSevenQP.pas',
   uTestContestWashingtonSalmonRun in 'uTestContestWashingtonSalmonRun.pas',
   uTestContestIndianaQP in 'uTestContestIndianaQP.pas',
   uTestContestColoradoQP in 'uTestContestColoradoQP.pas',
   uTestContestNorthCarolinaQP in 'uTestContestNorthCarolinaQP.pas',
   uTestContestMichiganQP in 'uTestContestMichiganQP.pas',
   uTestContestOhioQP in 'uTestContestOhioQP.pas',
   uTestContestPennsylvaniaQP in 'uTestContestPennsylvaniaQP.pas',
   (* Coming back to TR4W raises every TR4W window, main on top (2026-11-01). *)
   uTestActivationRaise in 'uTestActivationRaise.pas',
   uTestContestTennesseeQP in 'uTestContestTennesseeQP.pas',
   uTestContestTexasQP in 'uTestContestTexasQP.pas',
   uTestContestVirginiaQP in 'uTestContestVirginiaQP.pas',
   (* What a DX station sends in a QSO party (issue 481). *)
   uTestDXStationExchange in 'uTestDXStationExchange.pas',
   (* The Arizona QSO Party's 2026 rules (the state-party audit,
      2026-11-20). *)
   uTestContestArizonaQP in 'uTestContestArizonaQP.pas',
   (* The RTC's 2026 rules: dupes per band AND mode, grids per band
      (2026-10-23). *)
   uTestContestRTC      in 'uTestContestRTC.pas',
   (* The Field Days' "Invalid ARRL Section" names its reason, through the
      one domestic-QTH refusal (2026-10-23). *)
   uTestFieldDaySectionRefusal in 'uTestFieldDaySectionRefusal.pas',
   (* An exchange's words in another order: Sweepstakes U123, Sprint and
      NAQP state first (issues #174, #170, #169; 2026-11-04). *)
   uTestExchangeWordOrder in 'uTestExchangeWordOrder.pas',
   (* A refused exchange always says why (issue 509). *)
   uTestRefusedExchangeMessage in 'uTestRefusedExchangeMessage.pas',
   uTestExchangeCaret in 'uTestExchangeCaret.pas',
   (* The engine-entry harness both above and below share (issue 13). *)
   uTestEngineEntry     in 'uTestEngineEntry.pas',
   (* A section typed as an alias -- EM is EMA (issue 13, 2026-11-10). *)
   uTestARRLSectionAlias in 'uTestARRLSectionAlias.pas',
   (* QSL AND LOG keeps the typed text, never a refused zone (issue 274
      item 7, 2026-11-19). *)
   uTestQSLAndLogEntry  in 'uTestQSLAndLogEntry.pas',
   (* ARRL 10's Mexican states, CMX for Mexico City (issue 167,
      2026-11-19). *)
   uTestARRL10MexicanStates in 'uTestARRL10MexicanStates.pas',
   (* The DARC contests' received word: RS(T), serial, NM or DOK (NY4I,
      2026-12-16). *)
   uTestDARCExchange in 'uTestDARCExchange.pas',
   (* The Yuri Gagarin contest's "Zone / Code": an ITU zone 1-90 or one of
      gc.dom's 36 codes (NY4I, 2026-12-16). *)
   uTestGagarinCup in 'uTestGagarinCup.pas',
   (* The RDAC's received word: a serial or a listed RDA district (NY4I,
      2026-12-16). *)
   uTestRDAExchange in 'uTestRDAExchange.pas',
   (* NY4I's received-exchange rulings: Arktika Spring, the PCC, ARRL DX's
      power, LABRE (2026-12-16). *)
   uTestReceivedWordRulings in 'uTestReceivedWordRulings.pas',
   (* A spot's section from its comment (issue 83, 2026-11-05). *)
   uTestSpotCommentMultiplier in 'uTestSpotCommentMultiplier.pas',
   (* Clear Mult Sheet and the score already earned (issue 164, 2026-11-11). *)
   uTestScratchLog      in 'uTestScratchLog.pas',
   uTestClearMultSheet  in 'uTestClearMultSheet.pas',
   (* A call history file's prefill (NY4I, 2026-11-07). *)
   uTestCallHistory     in 'uTestCallHistory.pas',
   (* The call history download -- supercheckhistory.com (NY4I, 2026-11-08). *)
   uTestCallHistoryDownload in 'uTestCallHistoryDownload.pas',
   uTestContestNames    in 'uTestContestNames.pas',
   (* Every QSO party's stated bands (NY4I, 2026-10-16). *)
   uTestQSOPartyBands   in 'uTestQSOPartyBands.pas',
   (* IN7QPNE, the composite of four parties (design 7.14, 8.2r). *)
   uTestContestIN7QPNE in 'uTestContestIN7QPNE.pas',
   (* NY4I's rulings Q45, Q49, Q84, Q71, Q85 and Q104, built 2026-10-17. *)
   uTestContestRulings2026Oct in 'uTestContestRulings2026Oct.pas',
   (* Q47: three read-past-the-end shapes bounded (MWC, Region 1 FD, RCC). *)
   uTestContestReadBounds in 'uTestContestReadBounds.pas',
   (* The Russian DX Contest's 2027 rules and the Popov Youth Cup's SRR 2026
      regulation (Q97, Q131-Q136, built 2026-10-22). *)
   uTestContestRussianRules2026Oct in 'uTestContestRussianRules2026Oct.pas',
   uTestContestRU3AXMemorial in 'uTestContestRU3AXMemorial.pas',
   (* A QSO party's host-area rule, typed AND scored (Q107, 2026-10-16). *)
   uTestHostAreaRule    in 'uTestHostAreaRule.pas',
   (* A grid contest's exchange requires the grid, and a bad grid word is
      refused, never dropped (Q115, NY4I 2026-10-18). *)
   uTestGridExchange    in 'uTestGridExchange.pas',
   (* A .dom loaded into a table that already holds one (LOGDOM's emptying
      loop read through nil at the end of every list, D7 included). *)
   uTestDomQTHTableReload in 'uTestDomQTHTableReload.pas',
   (* TF.EnumerateLinesInFile's promises to its nine loaders, and the
      HELLO.DAT reader that had no test (pointer audit P16, 2026-11-05). *)
   uTestEnumerateLines in 'uTestEnumerateLines.pas',
   (* Issue 302: a setting's value arrives whole -- longer than 255
      characters, and outside ASCII -- on every route to the settings object. *)
   uTestSettingValueWidth in 'uTestSettingValueWidth.pas',
   (* Issue 444: a .cfg's function-key memory lines are counted and skipped,
      and the lines not understood are reported once for the file. *)
   uTestCfgMemoryLines in 'uTestCfgMemoryLines.pas',
   (* Shipped .dom files against their sponsor's list: LABRE's 28 codes and
      HQ, EUDX's regions only (UDC cross-walk leads, 2026-10-19). *)
   uTestShippedDomLists in 'uTestShippedDomLists.pas',
   (* ZONECONT's domestic COUNTRY list, once a hand-built linked list:
      order, duplicates, case, width, and the reset (pointer audit P5). *)
   uTestDomesticCountryList in 'uTestDomesticCountryList.pas',
   uTestSettingsFreshInstall in 'uTestSettingsFreshInstall.pas',
   (* An inbound ADIF record keeps its fields (2026-11-25). *)
   uTestInboundADIFRecord in 'uTestInboundADIFRecord.pas',
   uTestContestWWDigi in 'uTestContestWWDigi.pas',
   uTestLegacyConversionCheck in 'uTestLegacyConversionCheck.pas',
   uLegacyConversionCheck in '..\..\src\uLegacyConversionCheck.pas',
   (* Where a 4.x tr4w.ini is looked for (issue 447). *)
   uTestLegacyIniLocations in 'uTestLegacyIniLocations.pas',
   uLegacyIniLocations in '..\..\src\uLegacyIniLocations.pas',
   uTestClusterTokens   in 'uTestClusterTokens.pas',
   uTestStateDistance   in 'uTestStateDistance.pas',
   uClusterHostList     in '..\..\src\uClusterHostList.pas',
   uTestClusterHostList in 'uTestClusterHostList.pas',
   uTestClusterHostForm in 'uTestClusterHostForm.pas',
   uClusterCommandsFile in '..\..\src\uClusterCommandsFile.pas',
   uTestClusterCommandsFile in 'uTestClusterCommandsFile.pas',
   // Kenwood + Elecraft model units: listed so their initialization sections
   // self-register here, which is what puts them under the base-constructor
   // and registry coverage tests.
   uRadioKenwoodSerial  in '..\..\src\radioFactory\uRadioKenwoodSerial.pas',
   uRadioKenwoodLAN     in '..\..\src\radioFactory\uRadioKenwoodLAN.pas',
   uWebSocketFraming    in '..\..\src\uWebSocketFraming.pas',
   uWebSocketClient     in '..\..\src\uWebSocketClient.pas',
   uWebSocketServer     in '..\..\src\uWebSocketServer.pas',
   uTCIProtocol         in '..\..\src\uTCIProtocol.pas',
   uTCIServer           in '..\..\src\uTCIServer.pas',
   uRadioTCI            in '..\..\src\radioFactory\uRadioTCI.pas',
   uDXLabCommanderProtocol in '..\..\src\radioFactory\uDXLabCommanderProtocol.pas',
   uRadioDXLabCommander in '..\..\src\radioFactory\uRadioDXLabCommander.pas',
   uFLRigXmlRpc in '..\..\src\radioFactory\uFLRigXmlRpc.pas',
   uRadioFLRig in '..\..\src\radioFactory\uRadioFLRig.pas',
   uRadioKenwoodTS890   in '..\..\src\radioFactory\uRadioKenwoodTS890.pas',
   uRadioKenwoodTS990   in '..\..\src\radioFactory\uRadioKenwoodTS990.pas',
   uRadioKenwoodTS570   in '..\..\src\radioFactory\uRadioKenwoodTS570.pas',
   uRadioKenwoodTS140    in '..\..\src\radioFactory\uRadioKenwoodTS140.pas',
   uRadioKenwoodTS440    in '..\..\src\radioFactory\uRadioKenwoodTS440.pas',
   uRadioKenwoodTS450    in '..\..\src\radioFactory\uRadioKenwoodTS450.pas',
   uRadioKenwoodTS480    in '..\..\src\radioFactory\uRadioKenwoodTS480.pas',
   uRadioKenwoodTS590    in '..\..\src\radioFactory\uRadioKenwoodTS590.pas',
   uRadioKenwoodTS690    in '..\..\src\radioFactory\uRadioKenwoodTS690.pas',
   uRadioKenwoodTS850    in '..\..\src\radioFactory\uRadioKenwoodTS850.pas',
   uRadioKenwoodTS870    in '..\..\src\radioFactory\uRadioKenwoodTS870.pas',
   uRadioKenwoodTS940    in '..\..\src\radioFactory\uRadioKenwoodTS940.pas',
   uRadioKenwoodTS950    in '..\..\src\radioFactory\uRadioKenwoodTS950.pas',
   uRadioKenwoodTS2000   in '..\..\src\radioFactory\uRadioKenwoodTS2000.pas',
   uRadioElecraftSerial in '..\..\src\radioFactory\uRadioElecraftSerial.pas',
   uRadioElecraftK3     in '..\..\src\radioFactory\uRadioElecraftK3.pas',
   uRadioElecraftK2     in '..\..\src\radioFactory\uRadioElecraftK2.pas',
   uRadioElecraftKX3    in '..\..\src\radioFactory\uRadioElecraftKX3.pas',
   uRadioElecraftK4     in '..\..\src\radioFactory\uRadioElecraftK4.pas',
   uTestSplitReassert   in 'uTestSplitReassert.pas',
   uTestTXInhibit       in 'uTestTXInhibit.pas',
   uTestElecraftBandReport in 'uTestElecraftBandReport.pas',
   uTestTXInhibitAlert  in 'uTestTXInhibitAlert.pas',
   uTestRadioKeepAlive  in 'uTestRadioKeepAlive.pas',
   uTestRadioPTTByCAT   in 'uTestRadioPTTByCAT.pas',
   uTestSerialTerminator in 'uTestSerialTerminator.pas',
   uK4DisplayReport    in '..\..\src\radioFactory\uK4DisplayReport.pas',
   uTestK4DisplayReport in 'uTestK4DisplayReport.pas',
   uTestSpectrumRadioState in 'uTestSpectrumRadioState.pas',
   uTestK4SpectrumCrop  in 'uTestK4SpectrumCrop.pas';

begin
   IsMultiThread := True;  // Match main application setting

   // The radio-factory classes log through uAppLogger's GLOBAL `logger`,
   // which tr4w.lpr assigns during startup.  A test EXE never runs that
   // startup, so the global stays nil and the first radio call that logs
   // -- UpdateLastValidResponse, on every received frame -- dies with an
   // access violation.  Assign it here the same way the app does.
   //
   // No appender is configured: the loggers then discard output, which is
   // what a test run wants.  This is ONLY about the global being non-nil.
   logger := TLogLogger.GetLogger('TR4WUnitTests');

   (* THE MAIN THREAD ON RECORD BEFORE ANY SUITE, as both programs have it.
     Until this is called OnMainThread is False everywhere, so a notice queued
     by one suite queued itself again for ever in the first later suite that
     processed messages (2026-12-21). *)
   InstallCrashLog;

   (* NOBODY IS HERE TO DISMISS A WARNING (issue #138). TF.showwarning opened
     a modal -- or queued one, off the main thread -- and the first test that
     pumped messages blocked the whole suite for ever. The warning is still
     logged; a test that asserts one captures the log. *)
   WarningsHaveNoOperator := True;

   (* NO EXCEPTION DIALOG IN AN UNATTENDED RUN (issue 311). Once an early suite
     calls Application.Initialize, the LCL captures an unhandled exception and
     shows its own box ("Disk Full. Press OK to ignore and risk data
     corruption") that nobody is there to answer. With the capture off, the
     exception reaches the try/except around RunAllSuites below and the run
     ends with the exit code 1 and a named crash. *)
   Application.CaptureExceptions := False;

   (* As the program installs it (uLCLApplication): suites build and free forms
     without turning the message loop, which is exactly what sets it off. *)
   InstallMacScrollGuard;

   (* AND AN EXCEPTION IN AN EVENT HANDLER IS WRITTEN, NOT SHOWN (issue 311).
     The setting above does not reach those: the LCL catches them itself and
     shows the same box unless OnException is assigned. Each one is written
     with its backtrace and fails the run -- see uTestNoExceptionDialog. *)
   InstallUnattendedExceptionHandler;

   (* AND NO MESSAGE BOX OPENS: one nobody expects fails its test by name. *)
   KeepBoxesFromOpening;

   WriteLn('=== TR4W Unit Tests ===');
   WriteLn('');

   RegisterSuite(TNoExceptionDialogTests.Create('NoExceptionDialog'));
   RegisterSuite(TUDPBroadcasterTests.Create('UDPBroadcaster'));
   RegisterSuite(TQsoDispatcherTests.Create('QsoDispatcher'));
   RegisterSuite(TNetSendQueueTests.Create('NetSendQueue'));
   RegisterSuite(TN1MMModeTests.Create('N1MMMode'));
   RegisterSuite(TN1MMLogEnvelopeTests.Create('N1MMLogEnvelope'));
   RegisterSuite(TN1MMLogListenerTests.Create('N1MMLogListener'));
   RegisterSuite(TServerLogHealthTests.Create('ServerLogHealth'));
   RegisterSuite(TWSJTXReportTests.Create('WSJTXReport'));
   RegisterSuite(TWSJTXExchangeTextTests.Create('WSJTXExchangeText'));
   RegisterSuite(TGridLookupTests.Create('GridLookup'));
   RegisterSuite(TUDPContactXmlTests.Create('UDPContactXml'));
   RegisterSuite(TUDPDatagramTests.Create('UDPDatagrams'));
   RegisterSuite(TIcomCIVTests.Create('IcomCIV'));
   RegisterSuite(TRadioBandTests.Create('RadioBand'));
   RegisterSuite(TComboTagTests.Create('ComboTags'));
   RegisterSuite(TListOrderTests.Create('ListOrder'));
   RegisterSuite(TUnsavedChangesTests.Create('UnsavedChanges'));
   RegisterSuite(TAltPRowTests.Create('AltPRows'));
   RegisterSuite(TListViewSelectionTests.Create('ListViewSelection'));
   RegisterSuite(TLogSearchFilterTests.Create('LogSearchFilters'));
   RegisterSuite(TFlowGridCellTests.Create('FlowGridCells'));
   RegisterSuite(TFlexRadioUtilsTests.Create('FlexRadioUtils'));
   RegisterSuite(TStringCompareTests.Create('StringCompare'));
   RegisterSuite(TShortStringConversionTests.Create('ShortStringConversion'));
   RegisterSuite(TK4DiscoveryTests.Create('K4Discovery'));
   RegisterSuite(TAudioTests.Create('Audio'));
   RegisterSuite(TRegexValidatorTests.Create('RegexValidators'));
   RegisterSuite(TUtilsTextTests.Create('UtilsText'));
   RegisterSuite(TLog4DFileAppenderTests.Create('Log4DFileAppender'));
   RegisterSuite(TDXLabPathfinderTests.Create('DXLabPathfinder'));
   RegisterSuite(TADIFLexerTests.Create('ADIFLexer'));
   RegisterSuite(TADIFHelperTests.Create('ADIFHelpers'));
   RegisterSuite(TADIFMappingTests.Create('ADIFMapping'));
   RegisterSuite(TADIFFixtureTests.Create('ADIFFixtures'));
   RegisterSuite(TBandLookupTests.Create('BandLookup'));
   RegisterSuite(TCabrilloFormatTests.Create('CabrilloFormat'));
   RegisterSuite(TCabrilloExchangeTests.Create('CabrilloExchange'));
   RegisterSuite(TContestExportTests.Create('ContestExport'));
   RegisterSuite(TContestImportTests.Create('ContestImport'));
   RegisterSuite(TContestParseTests.Create('ContestParse'));
   RegisterSuite(TContestTotalsTests.Create('ContestTotals'));
   RegisterSuite(TContestMultipliersTests.Create('ContestMultipliers'));
   RegisterSuite(TPCCClubMemberTests.Create('PCCClubMember'));
   RegisterSuite(TContestSessionTests.Create('ContestSession'));
   RegisterSuite(TInitialExchangeSourceTests.Create('InitialExchangeSource'));
   RegisterSuite(TContestDisplayTests.Create('ContestDisplay'));
   RegisterSuite(TContestStatesItsRulesTests.Create('ContestStatesItsRules'));
   RegisterSuite(TContestDatesTests.Create('ContestDates'));
   RegisterSuite(TContestScheduleTests.Create('ContestSchedule'));
   RegisterSuite(TContestByIdTests.Create('ContestById'));
   RegisterSuite(TContestUITests.Create('ContestUI'));
   RegisterSuite(TContestIdentityPinTests.Create('ContestIdentityPin'));
   RegisterSuite(TContestKindPinTests.Create('ContestKindPin'));
   RegisterSuite(TPrefixMultiplierKeyTests.Create('PrefixMultiplierKey'));
   RegisterSuite(TDXMultiplierKeyTests.Create('DXMultiplierKey'));
   RegisterSuite(TZoneMultiplierTests.Create('ZoneMultiplier'));
   RegisterSuite(TIARUScoringTests.Create('IARUScoring'));
   RegisterSuite(TITUZoneContestTests.Create('ITUZoneContests'));
   RegisterSuite(TDomesticMultiplierTests.Create('DomesticMultiplier'));
   RegisterSuite(TExchangeRuleTests.Create('ExchangeRules'));
   RegisterSuite(TEmptyExchangeNoticeTests.Create('EmptyExchangeNotice'));
   RegisterSuite(TExchangeHintTests.Create('ExchangeHint'));
   RegisterSuite(TExchangeFieldsTests.Create('ExchangeFields'));
   RegisterSuite(TADIFSentExchangeTests.Create('ADIFSentExchange'));
   RegisterSuite(TADIFReceivedFieldsTests.Create('ADIFReceivedFields'));
   RegisterSuite(TCabrilloColumnsTests.Create('CabrilloColumns'));
   RegisterSuite(TCabrilloReceivedQTHTests.Create('CabrilloReceivedQTH'));
   RegisterSuite(TTR4WWebsiteTests.Create('TR4WWebsite'));
   RegisterSuite(TExchangeParseTests.Create('ExchangeParse'));
   RegisterSuite(TExchangeKindReadersTests.Create('ExchangeKindReaders'));
   RegisterSuite(TLogColumnsDumpTests.Create('LogColumnsDump'));
   RegisterSuite(TLogColumnsStatedTests.Create('LogColumnsStated'));
   RegisterSuite(TContestSpecificStatedTests.Create('ContestSpecificStated'));
   RegisterSuite(TByIdExchangesTests.Create('ByIdExchanges'));
   RegisterSuite(TContestPOTATests.Create('ContestPOTA'));
   RegisterSuite(TReceivedParksTests.Create('ReceivedParks'));
   RegisterSuite(TEditedExchangeTests.Create('EditedExchange'));
   RegisterSuite(TLogGridWrapTests.Create('LogGridWrap'));
   RegisterSuite(TPOTAParkChoiceTests.Create('POTAParkChoice'));
   RegisterSuite(TParkListFrameTests.Create('ParkListFrame'));
   RegisterSuite(TParkPickerTests.Create('ParkPicker'));
   (* Issue 519: the drop-down that can be searched. *)
   RegisterSuite(TSearchBoxTests.Create('SearchBox'));
   RegisterSuite(TMacAppearanceTests.Create('MacAppearance'));
   RegisterSuite(TDrawnColorsTests.Create('DrawnColors'));
   RegisterSuite(TSettingsBindingTests.Create('SettingsBinding'));
   RegisterSuite(TDXCCEntitiesTests.Create('DXCCEntities'));
   RegisterSuite(TContestDelawareQPTests.Create('ContestDelawareQP'));
   RegisterSuite(TContestNebraskaQPTests.Create('ContestNebraskaQP'));
   RegisterSuite(TContestWRTTests.Create('ContestWRT'));
   RegisterSuite(TContestLZDXTests.Create('ContestLZDX'));
   RegisterSuite(TContestUBATests.Create('ContestUBA'));
   RegisterSuite(TContestCWOpsTests.Create('ContestCWOps'));
   RegisterSuite(TContestFOCMarathonTests.Create('ContestFOCMarathon'));
   RegisterSuite(TInvalidQTHRefusedTests.Create('InvalidQTHRefused'));
   RegisterSuite(TContestBARTGTests.Create('ContestBARTG'));
   RegisterSuite(TContestURCDXRTTYTests.Create('ContestURCDXRTTY'));
   RegisterSuite(TContestRSGBCommonwealthTests.Create('ContestRSGBCommonwealth'));
   RegisterSuite(TContestUKSMGSummerEsTests.Create('ContestUKSMGSummerEs'));
   RegisterSuite(TContestMarconiClubQPTests.Create('ContestMarconiClubQP'));
   RegisterSuite(TContestCroatianTests.Create('ContestCroatian'));
   RegisterSuite(TClubMemberNumberTests.Create('ClubMemberNumber'));
   RegisterSuite(TContestRusWWDigiTests.Create('ContestRusWWDigi'));
   RegisterSuite(TContestGeorgiaQPTests.Create('ContestGeorgiaQP'));
   RegisterSuite(TContestNorthDakotaQPTests.Create('ContestNorthDakotaQP'));
   RegisterSuite(TContestOklahomaQPTests.Create('ContestOklahomaQP'));
   RegisterSuite(TContestMinnesotaQPTests.Create('ContestMinnesotaQP'));
   RegisterSuite(TContestNewMexicoQPTests.Create('ContestNewMexicoQP'));
   RegisterSuite(TContestOntarioQPTests.Create('ContestOntarioQP'));
   RegisterSuite(TContestQuebecQPTests.Create('ContestQuebecQP'));
   RegisterSuite(TContestNewJerseyQPTests.Create('ContestNewJerseyQP'));
   RegisterSuite(TContestAlabamaQPTests.Create('ContestAlabamaQP'));
   RegisterSuite(TContestWestVirginiaQPTests.Create('ContestWestVirginiaQP'));
   RegisterSuite(TContestArkansasQPTests.Create('ContestArkansasQP'));
   RegisterSuite(TContestKentuckyQPTests.Create('ContestKentuckyQP'));
   RegisterSuite(TContestKansasQPTests.Create('ContestKansasQP'));
   RegisterSuite(TContestIowaQPTests.Create('ContestIowaQP'));
   RegisterSuite(TContestHawaiiQPTests.Create('ContestHawaiiQP'));
   RegisterSuite(TContestWinterFieldDayTests.Create('ContestWinterFieldDay'));
   RegisterSuite(TContestSouthDakotaQPTests.Create('ContestSouthDakotaQP'));
   RegisterSuite(TContestIllinoisQPTests.Create('ContestIllinoisQP'));
   RegisterSuite(TContestLouisianaQPTests.Create('ContestLouisianaQP'));
   RegisterSuite(TMultiplierModeTests.Create('MultiplierMode'));
   RegisterSuite(TContestMississippiQPTests.Create('ContestMississippiQP'));
   RegisterSuite(TContestCanadianPrairiesQPTests.Create('ContestCanadianPrairiesQP'));
   RegisterSuite(TContestAtlanticCanadaQPTests.Create('ContestAtlanticCanadaQP'));
   RegisterSuite(TContestSouthCarolinaQPTests.Create('ContestSouthCarolinaQP'));
   RegisterSuite(TContestVermontQPTests.Create('ContestVermontQP'));
   RegisterSuite(TAdditionalDomesticMultiplierTests.Create('AdditionalDomesticMultiplier'));
   RegisterSuite(TDigitalQSOPointsTests.Create('DigitalQSOPoints'));
   RegisterSuite(TContestNewHampshireQPTests.Create('ContestNewHampshireQP'));
   RegisterSuite(TContestStateQSOPartyBaseTests.Create('ContestStateQSOPartyBase'));
   RegisterSuite(TContestNewEnglandQPTests.Create('ContestNewEnglandQP'));
   RegisterSuite(TContestMissouriQPTests.Create('ContestMissouriQP'));
   RegisterSuite(TContestCaliforniaQPTests.Create('ContestCaliforniaQP'));
   RegisterSuite(TContestBritishColumbiaQPTests.Create('ContestBritishColumbiaQP'));
   RegisterSuite(TContestNewYorkQPTests.Create('ContestNewYorkQP'));
   RegisterSuite(TContestFloridaQPTests.Create('ContestFloridaQP'));
   RegisterSuite(TContestWisconsinQPTests.Create('ContestWisconsinQP'));
   RegisterSuite(TContestSevenQPTests.Create('ContestSevenQP'));
   RegisterSuite(TContestWashingtonSalmonRunTests.Create('ContestWashingtonSalmonRun'));
   RegisterSuite(TContestIndianaQPTests.Create('ContestIndianaQP'));
   RegisterSuite(TContestColoradoQPTests.Create('ContestColoradoQP'));
   RegisterSuite(TContestNorthCarolinaQPTests.Create('ContestNorthCarolinaQP'));
   RegisterSuite(TContestMichiganQPTests.Create('ContestMichiganQP'));
   RegisterSuite(TContestOhioQPTests.Create('ContestOhioQP'));
   RegisterSuite(TContestPennsylvaniaQPTests.Create('ContestPennsylvaniaQP'));
   RegisterSuite(TActivationRaiseTests.Create('ActivationRaise'));
   RegisterSuite(TContestTennesseeQPTests.Create('ContestTennesseeQP'));
   RegisterSuite(TContestTexasQPTests.Create('ContestTexasQP'));
   RegisterSuite(TContestVirginiaQPTests.Create('ContestVirginiaQP'));
   RegisterSuite(TDXStationExchangeTests.Create('DXStationExchange'));
   RegisterSuite(TContestArizonaQPTests.Create('ContestArizonaQP'));
   RegisterSuite(TContestRTCTests.Create('ContestRTC'));
   RegisterSuite(TFieldDaySectionRefusalTests.Create('FieldDaySectionRefusal'));
   RegisterSuite(TExchangeWordOrderTests.Create('ExchangeWordOrder'));
   RegisterSuite(TRefusedExchangeMessageTests.Create('RefusedExchangeMessage'));
   RegisterSuite(TExchangeCaretTests.Create('ExchangeCaret'));
   RegisterSuite(TARRLSectionAliasTests.Create('ARRLSectionAlias'));
   RegisterSuite(TSpotCommentMultiplierTests.Create('SpotCommentMultiplier'));
   RegisterSuite(TClearMultSheetTests.Create('ClearMultSheet'));
   RegisterSuite(TCallHistoryTests.Create('CallHistory'));
   RegisterSuite(TCallHistoryDownloadTests.Create('CallHistoryDownload'));
   RegisterSuite(TContestNamesTests.Create('ContestNames'));
   RegisterSuite(TQSOPartyBandsTests.Create('QSOPartyBands'));
   RegisterSuite(TContestIN7QPNETests.Create('ContestIN7QPNE'));
   RegisterSuite(TContestRulings2026OctTests.Create('ContestRulings2026Oct'));
   RegisterSuite(TContestReadBoundsTests.Create('ContestReadBounds'));
   RegisterSuite(TContestRussianRules2026OctTests.Create('ContestRussianRules2026Oct'));
   RegisterSuite(TContestRU3AXMemorialTests.Create('ContestRU3AXMemorial'));
   RegisterSuite(THostAreaRuleTests.Create('HostAreaRule'));
   RegisterSuite(TGridExchangeTests.Create('GridExchange'));
   RegisterSuite(TDomQTHTableReloadTests.Create('DomQTHTableReload'));
   RegisterSuite(TEnumerateLinesTests.Create('EnumerateLines'));
   RegisterSuite(TSettingValueWidthTests.Create('SettingValueWidth'));
   RegisterSuite(TCfgMemoryLinesTests.Create('CfgMemoryLines'));
   RegisterSuite(TShippedDomListsTests.Create('ShippedDomLists'));
   RegisterSuite(TDomesticCountryListTests.Create('DomesticCountryList'));
   RegisterSuite(TCRC32Tests.Create('CRC32'));
   RegisterSuite(TCRC16Tests.Create('CRC16'));
   RegisterSuite(TWinKeyWireTests.Create('WinKeyWire'));
   RegisterSuite(TWinKeyerTestPortTests.Create('WinKeyerTestPort'));
   RegisterSuite(TLogSCPTests.Create('LogSCP'));
   RegisterSuite(TLiveDataSwapTests.Create('LiveDataSwap'));
   RegisterSuite(TLogPackTests.Create('LogPack'));
   RegisterSuite(TK4SpectrumTests.Create('K4Spectrum'));
   RegisterSuite(TSpectrumMappingTests.Create('SpectrumMapping'));
   RegisterSuite(TSpectrumDisplayDefaultsTests.Create('SpectrumDisplayDefaults'));
   RegisterSuite(TRadioSocketNoReadTests.Create('RadioSocketNoRead'));
   RegisterSuite(TClusterSocketNoReadTests.Create('ClusterSocketNoRead'));
   RegisterSuite(TExternalLoggerSocketTests.Create('ExternalLoggerSocket'));
   RegisterSuite(TExternalLoggerLookupTests.Create('ExternalLoggerLookup'));
   RegisterSuite(TIcomScopeTests.Create('IcomScope'));
   RegisterSuite(TIcomScopeSeamTests.Create('IcomScopeSeam'));
   RegisterSuite(TUtilsMathTests.Create('UtilsMath'));
   RegisterSuite(TGridDistanceTests.Create('GridDistance'));
   RegisterSuite(TUtilsFileTests.Create('UtilsFile'));
   RegisterSuite(TADIFRegressionTests.Create('ADIFRegression'));
   RegisterSuite(TFreqTimeFormatTests.Create('FreqTimeFormat'));
   RegisterSuite(TFormatTranslationTests.Create('FormatTranslation'));
   RegisterSuite(TStrSearchTests.Create('StrSearch'));
   RegisterSuite(TCallCompressTests.Create('CallCompress'));
   RegisterSuite(TCTYDATTests.Create('CTYDAT'));
   RegisterSuite(TContestReadinessTests.Create('ContestReadiness'));
   RegisterSuite(TMultsTests.Create('Mults'));
   RegisterSuite(TZoneEntryRefusalTests.Create('ZoneEntryRefusal'));
   RegisterSuite(TQSLAndLogEntryTests.Create('QSLAndLogEntry'));
   RegisterSuite(TARRL10MexicanStatesTests.Create('ARRL10MexicanStates'));
   RegisterSuite(TDARCExchangeTests.Create('DARCExchange'));
   RegisterSuite(TGagarinCupTests.Create('GagarinCup'));
   RegisterSuite(TRDAExchangeTests.Create('RDAExchange'));
   RegisterSuite(TReceivedWordRulingsTests.Create('ReceivedWordRulings'));
   RegisterSuite(TPossibleDomesticQTHEntryTests.Create('PossibleDomesticQTHEntry'));
   RegisterSuite(TLicenceYearEntryTests.Create('LicenceYearEntry'));
   RegisterSuite(TQSONumberAndNameEntryTests.Create('QSONumberAndNameEntry'));
   RegisterSuite(TContestRSGBRoLoTests.Create('ContestRSGBRoLo'));
   RegisterSuite(TRSTWordReadingTests.Create('RSTWordReading'));
   RegisterSuite(TTwoRadioBandTests.Create('TwoRadioBand'));
   RegisterSuite(TBandMapTuneInactiveTests.Create('BandMapTuneInactive'));
   RegisterSuite(TSortedStringListTests.Create('SortedStringList'));
   RegisterSuite(TCallsignsListTests.Create('CallsignsList'));
   RegisterSuite(TTestNetFraming.Create('NetFraming'));
   RegisterSuite(TTestNetWireSizes.Create('NetWireSizes'));
   RegisterSuite(TTestNetHello.Create('NetHello'));
   RegisterSuite(THostResolveTests.Create('HostResolve'));
   RegisterSuite(TNetResendTests.Create('NetResend'));
   RegisterSuite(TNetClientPacketTests.Create('NetClientPackets'));
   RegisterSuite(TNetCatchUpTests.Create('NetCatchUp'));
   RegisterSuite(TNetRestockTests.Create('NetRestock'));
   RegisterSuite(TCallSignRoutinesTests.Create('CallSignRoutines'));
   RegisterSuite(TYaesuASCIITests.Create('YaesuASCII'));
   RegisterSuite(TYaesuBinaryTests.Create('YaesuBinary'));
   RegisterSuite(TIcomRegistryTests.Create('IcomRegistry'));
   RegisterSuite(TRegistryTaxonomyTests.Create('RegistryTaxonomy'));
   RegisterSuite(TFlexRegistryTests.Create('FlexRegistry'));
   RegisterSuite(TFlexDiscoveryTests.Create('FlexDiscovery'));
   RegisterSuite(TKenwoodSerialTests.Create('KenwoodSerial'));
   RegisterSuite(TKenwoodLANSplitTests.Create('KenwoodLANSplit'));
   RegisterSuite(TFlexAPISplitTests.Create('FlexAPISplit'));
   RegisterSuite(TTenTecModeSetTests.Create('TenTecModeSet'));
   RegisterSuite(TIcomSplitFilterRITTests.Create('IcomSplitFilterRIT'));
   RegisterSuite(TRadioTCITests.Create('RadioTCI'));
   RegisterSuite(TTCIRefusalTests.Create('TCIRefusal'));
   RegisterSuite(TDXLabCommanderProtocolTests.Create('DXLabCommanderProtocol'));
   RegisterSuite(TRadioDXLabCommanderTests.Create('RadioDXLabCommander'));
   RegisterSuite(TFLRigXmlRpcTests.Create('FLRigXmlRpc'));
   RegisterSuite(TFldigiXmlRpcTests.Create('FldigiXmlRpc'));
   RegisterSuite(TSerialParamsTests.Create('SerialParams'));
   RegisterSuite(TRadioSupportsCapsTests.Create('RadioSupportsCaps'));
   RegisterSuite(TRadioSocketProbeTests.Create('RadioSocketProbe'));
   RegisterSuite(TTransverterOffsetTests.Create('TransverterOffset'));
   RegisterSuite(TComPortEnumeratorTests.Create('ComPortEnumerator'));
   RegisterSuite(TPortAddressTests.Create('PortAddress'));
   RegisterSuite(TSerialLinkKindTests.Create('SerialLinkKind'));
   RegisterSuite(TPortHolderTests.Create('PortHolder'));
   RegisterSuite(TSerialDiagnosisTests.Create('SerialDiagnosis'));
   RegisterSuite(TSerialHandleInheritTests.Create('SerialHandleInherit'));
   RegisterSuite(TSerialUnplugTests.Create('SerialUnplug'));
   RegisterSuite(TSettingsModelTests.Create('SettingsModel'));
   RegisterSuite(TSettingsConvertTests.Create('SettingsConvert'));
   RegisterSuite(TSettingsPrecedenceTests.Create('SettingsPrecedence'));
   RegisterSuite(TTLSRefusalTests.Create('TLSRefusal'));
   RegisterSuite(THttpSecretsTests.Create('HttpSecrets'));
   RegisterSuite(THttpTransportTests.Create('HttpTransport'));
   RegisterSuite(TNothingSentTests.Create('NothingSent'));
   RegisterSuite(TCloudlogTests.Create('Cloudlog'));
   RegisterSuite(TQRZLogbookTests.Create('QRZLogbook'));
   RegisterSuite(TACLogTests.Create('ACLog'));
   RegisterSuite(TPlainHttpUrlTests.Create('PlainHttpUrl'));
   RegisterSuite(TExternalLoggerActionsTests.Create('ExternalLoggerActions'));
   RegisterSuite(TExternalLoggerStatusModelTests.Create('ExternalLoggerStatusModel'));
   RegisterSuite(TUrlTestTests.Create('UrlTest'));
   RegisterSuite(TQsoRecordingTests.Create('QsoRecording'));
   RegisterSuite(TVerifyServerTests.Create('VerifyServer'));
   RegisterSuite(THamScoreStatusTests.Create('HamScoreStatus'));
   RegisterSuite(TExternalLoggersTests.Create('ExternalLoggers'));
   RegisterSuite(TExternalLoggerGridTests.Create('ExternalLoggerGrid'));
   RegisterSuite(TColumnWidthStoreTests.Create('ColumnWidthStore'));
   RegisterSuite(TColumnHeaderTests.Create('ColumnHeaders'));
   RegisterSuite(TAltDragMoveTests.Create('AltDragMove'));
   RegisterSuite(TExternalLoggerFieldsTests.Create('ExternalLoggerFields'));
   RegisterSuite(TPasswordRevealLayoutTests.Create('PasswordRevealLayout'));
   RegisterSuite(TRadioEditHamLibTests.Create('RadioEditHamLib'));
   RegisterSuite(TEditQSOLayoutTests.Create('EditQSOLayout'));
   RegisterSuite(TMainLayoutTests.Create('MainLayout'));
   RegisterSuite(TExternalLoggerEditorLayoutTests.Create('ExternalLoggerEditorLayout'));
   RegisterSuite(TWRLDeliveryTests.Create('WRLDelivery'));
   RegisterSuite(TConfigDefaultsTests.Create('ConfigDefaults'));
   RegisterSuite(THamLibIDTests.Create('HamLibIDs'));
   RegisterSuite(TCWKeyerTests.Create('CWKeyer'));
   RegisterSuite(TWinKeyerEmulatorTests.Create('WinKeyerEmulator'));
   RegisterSuite(TYCCCKeyerPortTests.Create('YCCCKeyerPort'));
   RegisterSuite(TDigitalEngineTests.Create('DigitalEngine'));
   RegisterSuite(TMmttyProtocolTests.Create('MmttyProtocol'));
   RegisterSuite(TDigitalWiringTests.Create('DigitalWiring'));
   RegisterSuite(TDigitalMessages464Tests.Create('DigitalMessages464'));
   RegisterSuite(TDefaultCategoryModeTests.Create('DefaultCategoryMode'));
   RegisterSuite(TMakrothenScoringTests.Create('MakrothenScoring'));
   RegisterSuite(TGridDistanceScoringTests.Create('GridDistanceScoring'));
   RegisterSuite(TDigitalSettingsTests.Create('DigitalSettings'));
   RegisterSuite(TDigitalProgramTests.Create('DigitalProgram'));
   RegisterSuite(TDigitalWindowRulesTests.Create('DigitalWindowRules'));
   RegisterSuite(TDigitalTextTests.Create('DigitalText'));
   RegisterSuite(TExchangeShapeTests.Create('ExchangeShape'));
   RegisterSuite(TDigitalClickTests.Create('DigitalClick'));
   RegisterSuite(TFldigiLinkTests.Create('FldigiLink'));
   RegisterSuite(TFldigiEngineTests.Create('FldigiEngine'));
   RegisterSuite(TCPUKeyerRingTests.Create('CPUKeyerRing'));
   RegisterSuite(TSHA256Tests.Create('SHA256'));
   RegisterSuite(TSCPUploadTests.Create('SCPUpload'));
   RegisterSuite(TOperatorListTests.Create('OperatorList'));
   RegisterSuite(TOperatorStatsTests.Create('OperatorStats'));
   RegisterSuite(TScore3830ReportTests.Create('Score3830Report'));
   RegisterSuite(TScoreBreakdownTests.Create('ScoreBreakdown'));
   RegisterSuite(TRadioDestructorTests.Create('RadioDestructors'));
   RegisterSuite(TCommandArgumentTests.Create('CommandArgument'));
   RegisterSuite(TCWFramingTests.Create('CWFraming'));
   RegisterSuite(TRadioSendQueueTests.Create('RadioSendQueue'));
   RegisterSuite(TContestFactoryTests.Create('ContestFactory'));
   RegisterSuite(TOffBandCreditTests.Create('OffBandCredit'));
   RegisterSuite(TAutomaticXQSOTests.Create('AutomaticXQSO'));
   RegisterSuite(TMalformedGridTests.Create('MalformedGrid'));
   RegisterSuite(TStationFieldCheckTests.Create('StationFieldCheck'));
   RegisterSuite(TSpotTextTests.Create('SpotText'));
   RegisterSuite(TCrashLogGoneTests.Create('CrashLogGone'));
   RegisterSuite(TFrameworkIsolationTests.Create('FrameworkIsolation'));
   RegisterSuite(TMessageBoxTests.Create('MessageBoxes'));
   RegisterSuite(TRoverDupeKeyTests.Create('RoverDupeKey'));
   RegisterSuite(TNYQPRoverTests.Create('NYQPRover'));
   RegisterSuite(TOperatorCQMemoryTests.Create('OperatorCQMemory'));
   RegisterSuite(TRadioLinkRetryTests.Create('RadioLinkRetry'));
   RegisterSuite(TStatusAndNoticeTests.Create('StatusAndNotice'));
   RegisterSuite(TNewContestFormTests.Create('NewContestForm'));
   RegisterSuite(TLatestContestTests.Create('LatestContest'));
   RegisterSuite(TMessageImportDatabaseTests.Create('MessageImportDatabase'));
   RegisterSuite(TWSJTXThreadingTests.Create('WSJTXThreading'));
   RegisterSuite(TAcceleratorTests.Create('Accelerators'));
   RegisterSuite(TMenuShortcutTests.Create('MenuShortcuts'));
   (* AFTER MenuShortcuts, which builds the one real menu a test run keeps: this
     suite reuses it rather than building a second (every build leaks, by
     design - see BuiltNetMenuItem). *)
   RegisterSuite(TTestNetLink.Create('NetLink'));
   RegisterSuite(TEditingKeysTests.Create('EditingKeys'));
   RegisterSuite(TPrefsSearchTests.Create('PrefsSearch'));
   (* After MenuShortcuts as well: the path check reuses the menu it built. *)
   RegisterSuite(THowDoITests.Create('HowDoI'));
   RegisterSuite(TSupportBundleTests.Create('SupportBundle'));
   RegisterSuite(TPrefsPlacementTests.Create('PrefsPlacement'));
   RegisterSuite(TPrefsLayoutTests.Create('PrefsLayout'));
   RegisterSuite(TPrefsPagesTests.Create('PrefsPages'));
   RegisterSuite(TRadioStatusTests.Create('RadioStatus'));
   RegisterSuite(TElecraftIFTests.Create('ElecraftIF'));
   RegisterSuite(TAutoInfoTests.Create('AutoInfo'));
   RegisterSuite(TSettingsRegistryTests.Create('SettingsRegistry'));
   RegisterSuite(TAllSettingsTests.Create('AllSettings'));
   RegisterSuite(TRotatorFactoryTests.Create('RotatorFactory'));
   RegisterSuite(TRotatorPresetTests.Create('RotatorPresets'));
   RegisterSuite(TPstRotatorUdpTests.Create('PstRotatorUdp'));
   RegisterSuite(TDXClusterClientTests.Create('DXClusterClient'));
   RegisterSuite(TDXSpotParseTests.Create('DXSpotParse'));
   RegisterSuite(TSpotAgeTests.Create('SpotAge'));
   RegisterSuite(TRemMultWorkStateTests.Create('RemMultWorkState'));
   RegisterSuite(TLogGridStyleTests.Create('LogGridStyle'));
   RegisterSuite(TLogGridFollowsEndTests.Create('LogGridFollowsEnd'));
   RegisterSuite(TScoreCellStyleTests.Create('ScoreCellStyle'));
   RegisterSuite(TTotalsModeTextTests.Create('TotalsModeText'));
   RegisterSuite(TParksWorkedTests.Create('ParksWorked'));
   RegisterSuite(TEntryStatusTests.Create('EntryStatus'));
   RegisterSuite(TMinitourDurationTests.Create('MinitourDuration'));
   RegisterSuite(TSentExchangeDisplayTests.Create('SentExchangeDisplay'));
   RegisterSuite(TRadioPanelStateTests.Create('RadioPanelState'));
   RegisterSuite(TClockChangeTests.Create('ClockChange'));
   RegisterSuite(TSelfSpotTests.Create('SelfSpot'));
   RegisterSuite(TSpecialCallsTests.Create('SpecialCalls'));
   RegisterSuite(TBandMapOrderTests.Create('BandMapOrder'));
   RegisterSuite(TFunctionKeyBankTests.Create('FunctionKeyBank'));
   RegisterSuite(TCallbookTests.Create('Callbook'));
   RegisterSuite(TSetupWizardTests.Create('SetupWizard'));
   RegisterSuite(TSetupWizardFormTests.Create('SetupWizardForm'));
   RegisterSuite(TContestTimeLeftTests.Create('ContestTimeLeft'));
   RegisterSuite(TClockWatchTests.Create('ClockWatch'));
   RegisterSuite(TCaptionTextTests.Create('CaptionText'));
   RegisterSuite(TStartupTaskBarTests.Create('StartupTaskBar'));
   RegisterSuite(TOpenLogRelaunchTests.Create('OpenLogRelaunch'));
   RegisterSuite(TStartupArgsTests.Create('StartupArgs'));
   RegisterSuite(TCommandHelpTests.Create('CommandHelp'));
   RegisterSuite(TSpotStoreTests.Create('SpotStore'));
   RegisterSuite(TTelnetTraceTests.Create('TelnetTrace'));
   RegisterSuite(TLogTimeTests.Create('LogTime'));
   RegisterSuite(TTelnetConsoleKindTests.Create('TelnetConsoleKinds'));
   RegisterSuite(TCrashContextTests.Create('CrashContext'));
   RegisterSuite(THPTimerTests.Create('HPTimer'));
   RegisterSuite(TCWTimingLogTests.Create('CWTimingLog'));
   RegisterSuite(TCwSessionValueTests.Create('CwSessionValues'));
   RegisterSuite(TLiveSettingsTests.Create('LiveSettings'));
   RegisterSuite(TLogNoteTests.Create('LogNote'));
   RegisterSuite(TKeychainTests.Create('Keychain'));
   RegisterSuite(TSecretDefaultsTests.Create('SecretDefaults'));
   RegisterSuite(TTestWindowSnap.Create('WindowSnap'));
   RegisterSuite(TLogBinaryFileTests.Create('LogBinaryFile'));
   RegisterSuite(TLogDatabaseTests.Create('LogDatabase'));
   RegisterSuite(TLogLockingTests.Create('LogLocking'));
   RegisterSuite(TLogBackupTests.Create('LogBackup'));
   RegisterSuite(TPeriodicBackupDueTests.Create('PeriodicBackupDue'));
   RegisterSuite(TLogRestoreNameTests.Create('LogRestoreNames'));
   RegisterSuite(TLogRestoreTests.Create('LogRestore'));
   RegisterSuite(TBackupCoalescerTests.Create('BackupCoalescer'));
   RegisterSuite(TLogBackupWorkerTests.Create('LogBackupWorker'));
   RegisterSuite(TSubmitSequenceTests.Create('SubmitSequence'));
   RegisterSuite(TBackupCopierTests.Create('BackupCopier'));
   RegisterSuite(TBackupDestinationSettingTests.Create('BackupDestinationSetting'));
   RegisterSuite(TBackupCopyNoticeTests.Create('BackupCopyNotice'));
   RegisterSuite(TNewContestCommandsTests.Create('NewContestCommands'));
   RegisterSuite(TNewContestHostAreaTests.Create('NewContestHostArea'));
   RegisterSuite(TRoverStateTests.Create('RoverState'));
   RegisterSuite(TADIFCountiesTests.Create('ADIFCounties'));
   RegisterSuite(TCountyLegsTests.Create('CountyLegs'));
   RegisterSuite(TMessageTextTests.Create('MessageText'));
   RegisterSuite(TNetPassTests.Create('NetPass'));
   RegisterSuite(TNewContestHomeTests.Create('NewContestHome'));
   RegisterSuite(TStationFactOverrideTests.Create('StationFactOverrides'));
   RegisterSuite(TCallStationTests.Create('CallStation'));
   RegisterSuite(TStationValueKeptTests.Create('StationValueKept'));
   RegisterSuite(TSettingsFreshInstallTests.Create('SettingsFreshInstall'));
   RegisterSuite(TInboundADIFRecordTests.Create('InboundADIFRecord'));
   RegisterSuite(TContestWWDigiTests.Create('ContestWWDigi'));
   RegisterSuite(TLegacyConversionCheckTests.Create('LegacyConversionCheck'));
   RegisterSuite(TLegacyIniLocationsTests.Create('LegacyIniLocations'));
   RegisterSuite(TUILanguageTests.Create('UILanguage'));
   RegisterSuite(TLogRepositoryTests.Create('LogRepository'));
   RegisterSuite(TLogContestStatementsTests.Create('LogContestStatements'));
   RegisterSuite(TLogNamingTests.Create('LogNaming'));
   RegisterSuite(TLogMoveTests.Create('LogMove'));
   RegisterSuite(TContestFileKindTests.Create('ContestFileKind'));
   RegisterSuite(TLogImportTests.Create('LogImport'));
   RegisterSuite(TLogReceivedYearTests.Create('LogReceivedYear'));
   RegisterSuite(TNetReceivedYearTests.Create('NetReceivedYear'));
   RegisterSuite(TReceivedYearDisplayTests.Create('ReceivedYearDisplay'));
   RegisterSuite(TITURegionDisplayTests.Create('ITURegionDisplay'));
   RegisterSuite(TPOTALogColumnsTests.Create('POTALogColumns'));
   RegisterSuite(TLicenseYearSettingTests.Create('LicenseYearSetting'));
   RegisterSuite(TLicenseYearScopeTests.Create('LicenseYearScope'));
   RegisterSuite(TLogYearSentTests.Create('LogYearSent'));
   RegisterSuite(TLogMemberNumberMoveTests.Create('LogMemberNumberMove'));
   RegisterSuite(TLogStationFactsTests.Create('LogStationFacts'));
   RegisterSuite(TLogOffContestTests.Create('LogOffContest'));
   RegisterSuite(TLogDroppedColumnsTests.Create('LogDroppedColumns'));
   RegisterSuite(TWireColumnsTests.Create('WireColumns'));
   RegisterSuite(TWireQsoTests.Create('WireQso'));
   RegisterSuite(TServerWireStoreTests.Create('ServerWireStore'));
   RegisterSuite(TServerWireFramesTests.Create('ServerWireFrames'));
   RegisterSuite(TLogMigrationBackupTests.Create('LogMigrationBackup'));
   RegisterSuite(TStationFactChangeTests.Create('StationFactChange'));
   RegisterSuite(TContestValuesTests.Create('ContestValues'));
   RegisterSuite(TMissingSubmodeTests.Create('MissingSubmode'));
   RegisterSuite(TOperatorSwapTests.Create('OperatorSwap'));
   RegisterSuite(TLogStoreTests.Create('LogStore'));
   RegisterSuite(TLogMyFactsTests.Create('LogMyFacts'));
   RegisterSuite(TPostUnitReportsTests.Create('PostUnitReports'));
   RegisterSuite(TDistinctAdditionalExportTests.Create('DistinctAdditionalExport'));
   RegisterSuite(TWAEQTCTests.Create('WAEQTC'));
   RegisterSuite(TCabrilloActivationTests.Create('CabrilloActivation'));
   RegisterSuite(TQTCCountsTests.Create('QTCCounts'));
   RegisterSuite(TScoringMyFactsTests.Create('ScoringMyFacts'));
   RegisterSuite(TClusterTokensTests.Create('ClusterTokens'));
   RegisterSuite(TStateDistanceTests.Create('StateDistance'));
   RegisterSuite(TClusterHostListTests.Create('ClusterHostList'));
   RegisterSuite(TClusterHostFormTests.Create('ClusterHostForm'));
   RegisterSuite(TClusterCommandsFileTests.Create('ClusterCommandsFile'));
   RegisterSuite(TSplitReassertTests.Create('SplitReassert'));
   RegisterSuite(TTXInhibitTests.Create('TXInhibit'));
   RegisterSuite(TElecraftBandReportTests.Create('ElecraftBandReport'));
   RegisterSuite(TTXInhibitAlertTests.Create('TXInhibitAlert'));
   RegisterSuite(TRadioKeepAliveTests.Create('RadioKeepAlive'));
   RegisterSuite(TRadioPTTByCATTests.Create('RadioPTTByCAT'));
   RegisterSuite(TSerialTerminatorTests.Create('SerialTerminator'));
   RegisterSuite(TK4DisplayReportTests.Create('K4DisplayReport'));
   RegisterSuite(TSpectrumRadioStateTests.Create('SpectrumRadioState'));
   RegisterSuite(TK4SpectrumCropTests.Create('K4SpectrumCrop'));
   RegisterSuite(TCWByCATTimerTests.Create('CWByCATTimer'));
   RegisterSuite(TRadioConfigStoreTests.Create('RadioConfigStore'));
   RegisterSuite(TRadioConnectionCheckTests.Create('RadioConnectionCheck'));
   RegisterSuite(TRadioConfigLegacyMapTests.Create('RadioConfigLegacyMap'));
   RegisterSuite(TKeyerPortApplyTests.Create('KeyerPortApply'));
   RegisterSuite(TCPUKeyerTwoRadiosTests.Create('CPUKeyerTwoRadios'));
   RegisterSuite(TKeyerConfigStoreTests.Create('KeyerConfigStore'));
   RegisterSuite(TWebSocketFramingTests.Create('WebSocketFraming'));
   RegisterSuite(TWebSocketLoopbackTests.Create('WebSocketLoopback'));
   RegisterSuite(TTCIProtocolTests.Create('TCIProtocol'));
   RegisterSuite(TTCIServerTests.Create('TCIServer'));
   RegisterSuite(TTR4WConfigFileTests.Create('TR4WConfigFile'));
   RegisterSuite(TWritableRootTests.Create('WritableRoot'));
   RegisterSuite(TLookupTraceTests.Create('LookupTrace'));
   RegisterSuite(TWindowLayoutStoreTests.Create('WindowLayoutStore'));
   RegisterSuite(TComputerIDTests.Create('ComputerID'));

   (* A CRASHING TEST USED TO REPORT AN ADDRESS AND NOTHING ELSE.

     FPC's default handler prints SExceptionErrorMessage -- literally
     "Exception at %p: %s" -- and no backtrace, so a suite that faults gives

         Exception at 0000000100E2A3A4: EAccessViolation:
         Access violation.

     and the reader is left with a runtime address from an ASLR'd binary. That
     is barely more useful than nothing, and it is worst exactly where it
     matters most: on a platform you cannot attach a debugger to. macOS refuses
     lldb over ssh without DevToolsSecurity, and that needs a password.

     BOTH BUILDS ALREADY PASS -gl, so the line-info unit is linked and the
     addresses CAN be resolved to file and line -- nothing was asking. This
     asks. DumpExceptionBackTrace walks the frames the exception was raised
     through and prints each as unit, line and address.

     THE EXIT CODE IS STILL 1 AND THE MESSAGE STILL SAYS FAILURE. A crash is a
     failure; this only makes it a legible one. *)
   try
      if RunAllSuites and (UnexpectedEventExceptions = 0) then
         begin
         WriteLn('');
         WriteLn('All tests passed.');
         ExitCode := 0;
         end
      else
         begin
         WriteLn('');
         if UnexpectedEventExceptions > 0 then
            begin
            WriteLn(UnexpectedEventExceptions,
                    ' exception(s) in event handlers -- see UNHANDLED EXCEPTION above.');
            end;
         WriteLn('FAILURES detected — see above.');
         ExitCode := 1;
         end;
   except
      on E: Exception do
         begin
         WriteLn('');
         WriteLn('CRASHED: ', E.ClassName, ': ', E.Message);
         WriteLn('  The suite that was running is the last one named above,');
         WriteLn('  and the test is the one after its last [PASS].');
         WriteLn('');
         WriteLn('Backtrace:');
         DumpExceptionBackTrace(Output);
         WriteLn('');
         WriteLn('FAILURES detected — see above.');
         ExitCode := 1;
         end;
   end;
{$IFDEF DARWIN}
   (* LAST: see uTestMacExit. Without it the program can fault while ending. *)
   SettleCocoaBeforeExit;
{$ENDIF}
end.
