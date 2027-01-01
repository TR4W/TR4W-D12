unit uProgramMain;

// THE PROGRAM ITSELF -- everything tr4w.lpr used to hold in its own begin/end.
//
// WHY IT IS HERE AND NOT THERE (NY4I, 2026-08-25).  A .dpr is invisible to a
// search of src\, and this is where the STARTUP ORDER lives: the single-instance
// mutex, the logger, the config and CTY load, the headless modes, the window,
// the threads.  Eight hundred lines of the most order-sensitive code in the
// program sat in the one file nobody greps, and the answer to "where does X
// happen at startup" was "not in any unit."
//
// tr4w.lpr now holds the uses clause, the resources and one call.  The uses
// clause has to stay there -- it is what names every unit for the compiler and
// the IDE, and listing units for search visibility is deliberate (28d8f1da).
// So "which units are compiled" is still a .dpr question; "what does the
// program DO" is not, any more.
//
// THE USES CLAUSE BELOW IS THE .dpr's, IN THE SAME ORDER, MINUS THE PATHS.
// Not tidied, and deliberately so: this program relies on use-order for name
// resolution in places, and it is documented as doing so -- SysUtils declares
// a SysErrorMessage that differs from TF's, and uTelnet carries a note about
// which call sites must be qualified because of it.  Reordering or trimming
// this list is a separate change with its own testing, not a side effect of
// moving code.

{$I tr4w.inc}

interface

// Runs TR4W.  Does not return in normal use: shutdown goes through
// ExitProcess (tr4w_ShutDown, via ExitProgram), which is why nothing may be
// relied upon after the Application.Run at the bottom.
procedure RunTR4W;

implementation

uses
  (* Interfaces FIRST, as in tr4w.lpr -- see the note there. It is the .lpr's
    position that decides the finalization order; this copy keeps the two
    lists in the same order, as the header above asks. *)
  Interfaces,
{$IFDEF UNIX}
  (* fpGetEuid -- ProcessElevationText's root test. After Interfaces, so the
    finalization order the note above protects is untouched; before every
    program unit, so a name both define resolves to the program's. *)
  BaseUnix,
{$ENDIF}
  (* QuestionDlg / MessageDlg and their results -- the CTY download prompt
    and the --help text, both of which were MessageBoxW. LCLType for IDYES,
    YesOrNo's answer (the park-list offer): only Windows supplied it, so the
    macOS build failed there (2026-12-22). Before Windows and every program
    unit, so it supplies only names nothing later declares. *)
  Dialogs, Controls, LCLType,
   uAppTimers,   (* StartAppTimer / StopAppTimer -- LCL TTimers, not SetTimer *)
  uSystemWatch, (* RefreshColourDepth -- the one colour-depth probe *)
  {$IFDEF DARWIN}
  (* CocoaConfigPanel -- how the Cocoa widget set draws a TCustomPanel bevel.
    See ApplyPlatformLook. *)
  CocoaConfig,
  {$ENDIF}
  (* WINDOWS STAYS, AND EVERY REMAINING USE IS A DECISION RATHER THAN A
    TRANSLATION (measured 2026-09-08 by removing the import and reading the
    compiler). Messages went with this pass -- it declared nothing this unit
    used.

      CreateMutex + GetLastError(ERROR_ALREADY_EXISTS)
                    THE SINGLE-INSTANCE CHECK. A named kernel mutex is how
                    Windows answers "is another copy running"; the Unix idiom
                    is a lock file with the pid in it, plus the awkward part
                    the mutex gives free -- deciding whether the pid in a
                    stale file is still alive. Not hard, but a DESIGN with
                    failure modes of its own, not a swap.
      CreateEvent   x3: tCW_Event, tCWPaddle_Event, tDVP_Event. Auto-reset,
                    and each is handed to winmm's timeSetEvent with
                    TIME_CALLBACK_EVENT_SET -- the multimedia timer signals
                    the HANDLE. That is what welds them to Win32: a TEvent
                    cannot be passed to winmm, so these move when the element
                    CLOCK does and not before. (tNet_Event WAS the fourth and
                    is a SyncObjs.TEvent in uNet now -- it never touched
                    timeSetEvent.)
      GetVersionEx  already gated below; feeds only Windows-only consumers.
      SetErrorMode  SEM_FAILCRITICALERRORS, first thing in RunTR4W (issue
                    311). Neither FPC's RTL nor the LCL sets it, and there is
                    no class for it: it is the process's answer to Windows'
                    own "There is no disk in the drive" box. Off Windows there
                    is no such box.

    GATED 2026-09-08, and the list above is now the list of what is INSIDE
    the gate. GetVersionEx already was; the three CreateEvents are as of this
    change; nothing else in this unit names Windows.

    OFF WINDOWS THE THREE HANDLES STAY 0, AND THAT IS THE HONEST ANSWER RATHER
    THAN A STUB. Every consumer already treats a 0 handle as "no event" -- it
    is the same state a failed CreateEvent produces, which the block below has
    always reported and continued from. The CW element clock does not need
    them there: Linux times an element with a sleep, macOS with uHPTimer
    (logk1ea.CWElementSleep), and both key.

    This was the LAST ungated `Windows` in the app's unit graph. *)
{$IFDEF WINDOWS}
  Windows,
{$ENDIF}
{$IFDEF DARWIN}
  uHPTimer,  (* HPTimebaseDescription -- the CW clock, named in the log *)
{$ENDIF}
  SysUtils,
  DateUtils,   // YearOf -- ShowContestOpenNotice's display-only year
  Classes,   // TStringList -- the readiness gaps, see ReportContestReadiness
  { /IMPORTLOG. The unit pulls in the log database and the mapper, which is
    why the switch runs before any of them are otherwise needed. }
  uLogImport,
  LCLTranslator,
  MainUnit, uAppLogger,
  BeepUnit,
  CfgCmd,
  CFGDEF,
  FCONTEST,
  LogCfg,
  LogCW,
  LogDom,
  LogDupe,
  LOGDVP,
  LogEdit,
  LogGrid,
  LogK1EA,
  LogNet,
  LogPack,
  LogRadio,
  LogSCP,
  LogStuff,
  LOGWAE,
  LogWind,
  Tree,
  ZoneCont,
  LOGSUBS2,
  LOGSUBS1,
  LogSend,
  uCT1BOH,
  PostUnit,
  uCabrilloFormat,
  uCabrilloExchange,
  uInputQuery,
  uNewContest,
  uNewContestCommands,
  uContestReadiness,   // the startup "is this contest ready" check
  uOpenLogExchange,    // DXEntrantSendsNoState, RecordOpenLogExchange
  uTextFitAudit,
  uRadioPolling,
  uEditQSO,
  uLogSearch,
  uBeacons,
  uNetFraming,
  uNet,
  uNetClient,
  uTotal,
  uMaster,
  uRemMults,
  uDupesheet,
  uSendSpot,
  uSelfSpotRule,
  uSelfSpot,
  uSendKeyboard,
  uRadio12,
  uFunctionKeys,
  uDXClusterClient,
  uDXSpotParse,
  uCallHistory,
  uCallHistoryDownload,
  uTelnet,
  uBandmap,
  uBandMapView,
  uBandMapForm,
  uStationsForm,
  uDomainState,
  uWSJTXState,
  uDigitalEngine,
  uDigitalText,
  uExchangeShape,
  uRadioState,
  uKeyerState,
  uStateBridge,
  uFlowGrid,
  uDupeSheetForm,
  uMasterForm,
  uPostScoresForm,
  uHamScoreForm,
  uExternalLoggersStatusForm,
  uRotatorForm,
  uDigitalClick,
  uDigitalForm,
  uYCCCBoxForm,
  uStatisticsForm,
  uIntercomForm,
  uRadioPanelForm,
  uPanadapterRestore,
  uNetworkForm,
  uRemMultsForm,
  uAppInputHooks,
  uFileView,
  uAutoCQ,
  uCAT,
  // The radio-configuration layer.  Nothing calls these yet -- the FMX
  // preferences dialog is the caller -- but they are listed so the compiler
  // checks them against the live CFGCA/CAT surface on every build.
  uRotatorBase,
  uRotatorControl,
  uRotatorRegistry,
  uRotatorYaesu,
  uRotatorOrion,
  uRotatorDCU1,
  uRotatorAlfaSpid,
  uRotatorPSTRotator,
  uSettingsRegistry,
  uSettingsLegacy,
  uSettingsDeclarations,
  uRadioConfigStore,
  uRadioConnectionCheck,
  uKeyerConfigStore,
  uKeyerConfigApply,
  uUDPBroadcastConfig,
  uUDPBroadcaster,
  uQsoDispatcher,
  uQsoSinks,
  uBackupCopyService, (* BackupCopyStart -- the backup destination's copier *)
  uPeriodicBackupService, (* PeriodicBackupEnable -- the periodic backup's worker *)
  uWindowLayoutStore,
  uColumnWidthStore,
  uTR4WConfigFile,
  uSettingsModel,   // Settings -- where retired CFGCA rows now live
  uMacAppearance,   (* ApplyMacAppearance -- light or dark windows on macOS *)
  uShiftKeys,       (* ShiftKeysPressed -- which Shift key, on every platform *)
  uDrawingDark,     (* DrawAsTheDesktop -- and on Linux *)
  uSettingsEffects, // InstallSettingsEffects -- the replacement for crP; StartYcccSwitching
  uRadioConfigLegacyMap,
  uRadioConfigApply,
  // The FMX twins were DELETED 2026-08-17, at the start of the Win32-to-LCL
  // migration.  They were never in an FPC build -- FMX has no FPC compiler --
  // so under the decided toolchain they were code nothing compiled, and had
  // already drifted from the LCL forms that replaced them.  Deleting them here
  // rather than per-form means no conversion has to ask whether it owes a twin.
  // The LCL set is in the {$IFDEF FPC} block below.
  uAccelerators,
  uMainWindowProc,
  uDialogs,
  Version,
  VC,
  uGradient,
  uMessages,
  uWinManager,
  uCbrSum,
  uQTCR,
  uQTCS,
  uQTCSeries,
  uGetServerLog,
  TF, uWarningBox,
  uFreqTimeFormat,
  uIntercom,
  uCallsigns,
  uSpots,
  uSpotAge,
  uRemMultWorkState,
  uScoreCellStyle,
  uTotalsModeText,
  uEntryStatus,
  uMinitour,
  uRadioPanelState,
  uClockChange,
  uContestDates,
  uContestSchedule,
  uContestTimeLeft,
  uClusterTokens,
  uClusterHostList,
  uClusterCommandsFile,
  uGetScores,
  uStations,
  uAltD,
  uWinKey,
  uPortHolder,
  uPrefsSearch,
  uConfigValues,
  uKeychain,      // SetKeychainNotice -- where a vault failure is reported
  uCrashLog,
  uCrashLogLCL,
  uGtkStyleRefresh,   (* gtk2: the LCL's out-of-date style cache *)
  (* The log carries its own contest configuration -- phase E2. *)
  uLogStore,
  uLogDatabase,   // LogDatabaseFileName -- the contest database path
  uContestMatrix, // /MATRIX and /MATRIXLIST -- the legacy-fixture harness
  (* ~~uContestFactory -- phase F~~ was here for ContestFactoryEnabled alone,
     and went with it on 2026-09-29. It is back for ActiveContest (M11 S4,
     2026-10-14): the remaining-countries filter asks the active contest. *)
  (* ContestUsesDomesticFile -- the settings-gap check asks the active
     contest whether it reads a domestic file (M11 S6 part 1b). Placed just
     ahead of uContestFactory so it shadows nothing a later unit supplies;
     of its interface, this unit names only that function. *)
  uContestBase,
  uContestFactory,
  uContestRegistry,          (* ContestIdentity -- does this contest have parks *)
  uCFG,
  uCRC32,
  uAltP,
  uEditMessage,
  uCheckLatestVersion,
  (* uErmak, *)   { ERMAK commented out -- see the banner in uErmak.pas }
  uProcessCommand,
  uMults,
  uSortedStringList,
  uBMCF,
  uCTYDAT,
  uCallSignRoutines,
  uSynTime,
  uMmttyProtocol,
  uMmttyLink,
  uMMTTY,
  uMmttyEngine,
  uDigitalEngineSelect,
  uDigitalProgram,
  uDigitalProgramLaunch,
  uProfiler,
  uMessagesList,
  uRussiaOblasts,
  uMenu,
  utils_hw,
  utils_text,
  uStickyKeys,
  uFileText,
  uPlatformProcess,
  // The LCL side of hosting a toolkit in TR4W's own loop.  FPC-only:
  // Delphi cannot compile the LCL, just as FPC cannot compile FMX.
  uLCLApplication,
  uLCLTranslate,
  uEmbeddedTranslations,
  uLCLFormHelpers,
  uSettingsBinding,
  uUDPDestinationEditForm,
  uAltDForm,
  uServerLogForm,
  uCT1BOHForm,
  uBeaconsForm,
  uDeliveryStatusForm,
  uEditQSOForm,
  uPanelUpdate,
  uMainThreadWork,
  uFlasher,
  uAboutForm,
  uFunctionKeysForm,
  uBandPlanForm,
  uLegacyIniPrompt,
  uFirstRunConvert,
  uIniRetireForm,
  uWinManagerForm,
  uMessagesListForm,
  uEditMessageForm,
  uSendKeyboardForm,
  uAutoCQForm,
  uSendSpotForm,
  uInputQueryForm,
  uProgramMessageForm,
  uKeyerEditForm,
  uRadioEditForm,
  uSearchMatch,
  uSearchBox,         (* the drop-down that can be searched *)
  uParkHint,          (* the name of the park pointed at *)
  uListOrder,         (* the order Preferences shows its lists in *)
  uSetupWizard,       (* SetupWizardDueAtStartup -- the first-run rule *)
  uSetupWizardForm,   (* ShowSetupWizard *)
  uMainForm,
  uMainGrids,   { the totals grid and the two need strips }
  uPrefsForm,
  uJSON,
  uHTTPDownload,
  utils_math,
  utils_file,
  uWSJTX,
  uInboundQso,
  uN1MMLogListener,
  uHamScore,
  uExchangeBuilder,
  uGridLookup,
  uAppPaths,  (* LogFilePath -- the log belongs where the PLATFORM puts logs,
                 not in whatever directory the program was launched from. *)
  Log4D,
  uFactoryRadioBase,
  uSerialPort,
  uRadioFactory,
  uRadioElecraftK4,
  uRadioElecraftSerial,
  uRadioYaesuASCII,
  uRadioYaesuFTDX10,
  uRadioYaesuBinary,
  uRadioYaesuFT1000MP,
  uRadioYaesuFT817Group,
  uRadioYaesuFT817,
  uRadioYaesuFT818,
  uRadioYaesuFT857,
  uRadioYaesuFT897,
  uRadioYaesuFT847,
  uRadioYaesuFT990Group,
  uRadioYaesuFT990,
  uRadioYaesuFT1000,
  uRadioYaesuFT840Group,
  uRadioYaesuFT840,
  uRadioYaesuFT890,
  uRadioYaesuFT900,
  uRadioYaesuFT920,
  uRadioYaesuFT100,
  uRadioYaesuFT747,
  uRadioYaesuFT767,
  uRadioYaesuFT991,
  uRadioYaesuFTDX101,
  uRadioYaesuFT710,
  uRadioYaesuFTX1F,
  uRadioYaesuFT891,
  uRadioYaesuASCIILegacy,
  uRadioYaesuFT450,
  uRadioYaesuFT950,
  uRadioYaesuFT1200,
  uRadioYaesuFT2000,
  uRadioYaesuFTDX3000,
  uRadioYaesuFTDX5000,
  uRadioYaesuFTDX9000,
  uRadioFlexCAT,
  uRadioFlex6000,
  uRadioElecraftK3,
  uRadioElecraftK2,
  uRadioElecraftKX3,
  uRadioKenwoodLAN,
  uWebSocketFraming,
  uWebSocketClient,
  uWebSocketServer,
  uTCIProtocol,
  uTCIServer,
  uRadioTCI,
  uRadioKenwoodTS890,
  uRadioKenwoodTS990,
  uIcomNetworkTypes,
  uIcomNetworkTransport,
  uIcomNetworkDiscovery,
  uRadioIcomBase,
  uRadioIcom9700,
  uRadioIcom7610,
  uRadioIcom7300,
  uRadioIcom705,
  uRadioIcom7300MK2,
  uRadioIcom7600,
  uRadioIcom7760,
  uRadioIcom7850,
  uRadioIcom7851,
  uRadioIcom905,
  GetWinVersionInfo,
  uSuperCheckPartialFileUpload,
  uHamLibDirect,
  uRadioHamLibDirect,
  uExternalLoggerBase,
  uExternalLogger,
  uExternalLoggerFactory,
  uDXLabPathfinder,
  uYCCCSO2R,
  uCWKeyerBase,
  uCWKeyerCAT,
  uCWKeyerWinKey,
  uCWKeyerCPU,
  uRadioFlexAPI,
  uRadioBand,
  uBandLookup,
  ComPortEnumerator,
  uRadioIcom7100,
  uRadioIcom718,
  uRadioIcomLegacy,
  uRadioIcomReadLimited,
  uRadioIcomModern,
  uRadioHamLibOnly,
  uCWFraming,
  uRadioKYBase,
  uRadioElecraftBase,
  uRadioKenwoodBase,
  uRadioIcom78,
  uRadioIcom707,
  uRadioIcom725,
  uRadioIcom726,
  uRadioIcom728,
  uRadioIcom729,
  uRadioIcom735,
  uRadioIcom736,
  uRadioIcom737,
  uRadioIcom738,
  uRadioIcom746,
  uRadioIcom746PRO,
  uRadioIcom756,
  uRadioIcom756PRO,
  uRadioIcom756PROII,
  uRadioIcom756PROIII,
  uRadioIcom761,
  uRadioIcom765,
  uRadioIcom775,
  uRadioIcom781,
  uRadioIcom910,
  uRadioIcom970D,
  uRadioIcom7200,
  uRadioIcom7410,
  uRadioIcom9100,
  uRadioTenTecOmni6,
  uRadioTenTecOrion,
  uRadioIcom7700,
  uRadioIcom7800,
  uRadioRegistry,
  uRadioKenwoodSerial,
  uRadioKenwoodTS570,
  uRadioKenwoodTS140,
  uRadioKenwoodTS440,
  uRadioKenwoodTS450,
  uRadioKenwoodTS480,
  uRadioKenwoodTS590,
  uRadioKenwoodTS690,
  uRadioKenwoodTS850,
  uRadioKenwoodTS870,
  uRadioKenwoodTS940,
  uRadioKenwoodTS950,
  uRadioKenwoodTS2000,
  uIcomCIV,
  uIcomScope,
  // DELETED 2026-08-28: uRemMults_DOM/DX/Zone, uDXSSpotsFilter,
  // uSpotsFilter and uMultsFrequencies. Commented out of this uses clause
  // since the initial commit, so never compiled, and with no live reference
  // anywhere -- the notes here recorded why: one set depends on a
  // Country9.pas that was never in the repo, one is unfinished, one is
  // orphaned. Six Win32 dialog procedures, 794 lines.
  uMakeHelpFile,
  uLogConfig,
  uPOTAParks,
  uPOTAListOffer,
  uPendingCounties,
  uCTYUpdate,
  uCallbookBase,
  uCallbookRegistry,
  uCallbookHamDB,
  uCallbookFactory,
  uTRMasterUpdate,
  uAppStrings,
  uCabrilloHeader,
  // D12: transitively-compiled units added so project-wide file searches see them
  // (they were pulled in via other units' uses clauses but never listed here).
  uADIF,
  uCabrillo,
  uCallCompress,
  uFlexRadioUtils,
  uGridDistance,
  uK4Discovery,
  uFlexDiscovery,
  uStrSearch,
  NetworkMessageUtils,
  uTR4WStrings,
   uContestFileKind,   (* what kind of file did the operator pick as a contest *)
   uOpenLogRelaunch,   (* File > Open Log's relaunch: the child waits for the lock *)
   uStartupArgs,       (* what the command line asks for; --unattended *)
   uUnattendedGuard,   (* --unattended: no window may wait for an answer *)
   uExternalLoggerActions;  (* WRLApiBase: the --wrl-api override, logged at start *)
  (* ~~uContestSession~~ was here for ContestSession.Exchange, which the
     settings-gap check handed in; it asks the contest what its exchange
     carries since M11 S9d, so nothing here reads the session. *)

(* A resourcestring, NOT a TC_ constant in the language tables.

  resourcestring IS THE DIRECTION (NY4I, 2026-08-13: resourcestring plus one
  binary per platform), and these two strings are new, so they start where
  everything is going rather than where everything has been. A new TC_ would
  have to be added to sixteen catalogues to reach a translator; a
  resourcestring is harvested by Lazarus and merged with po_merge --pot.

  BOTH TAKE THE FILE NAME, because "that is not a valid file" without saying
  WHICH file is the failure being fixed here, not a smaller version of it. *)
resourcestring
   SContestFileForeignDatabase =
      'This file is a database, but it was not created by TR4W:' + sLineBreak +
      sLineBreak + '%s' + sLineBreak + sLineBreak +
      'TR4W cannot open another program''s log. Choose a TR4W log (.db) or a ' +
      'contest configuration file (.cfg).';

   SContestFileNotRecognised =
      'This file is not a TR4W log and is not a contest configuration file:' +
      sLineBreak + sLineBreak + '%s' + sLineBreak + sLineBreak +
      'Choose a TR4W log (.db) or a contest configuration file (.cfg).';

// ---------------------------------------------------------------------------
// EnsureCountryFile
//
// Loads CTY.DAT and, when that fails, offers to download a current one.
//
// WHY (NY4I, 2026-08-16). TR4W cannot run without a country file, so the old
// code reported the missing file and halted -- a dead end on a first run, and
// the operator's only recourse was to go find the file by hand. We already
// know how to fetch one: that is what Alt-O does. Offer it here instead.
// (The equivalent in TR4QT extracts a bundled copy from Qt resources; TR4W
// downloads, which has the side benefit of arriving current rather than as
// old as the installer.)
//
// SYNCHRONOUS, DELIBERATELY. This runs before CreateMainWindow, so there is
// no window to post WM_CTY_DOWNLOAD_DONE to and no message loop to receive
// it -- DownloadCTYAsync is unusable this early, and so is QuickDisplay,
// which writes into a main-window element. The main thread blocks for the
// duration of the fetch. That is acceptable ONLY because there is no UI yet
// to freeze; do not copy this shape anywhere the window already exists.
//
// TARGET PATH. TR4W_CTY_FILENAME is whatever SetUpFileNames resolved -- the
// contest .cfg directory, else the working directory (fcontest.pas:122-128).
// We write to exactly that name, so the reload below reads the file we just
// fetched, and so does every later Alt-O. Note the working directory is not
// guaranteed writable (an install under Program Files launched from a
// shortcut): that surfaces as a failed download and is reported WITH the
// path, because "download failed" alone does not tell the operator that the
// folder, not the network, is the problem.
//
// Returns True if a country file is loaded and startup may continue.
// ---------------------------------------------------------------------------
function EnsureCountryFile: boolean;
var
  ctyPath                               : string;
  prompt                                : string;
  failReason                            : string;
begin
  Result := ctyLoadInCountryFile(CharBufferText(TR4W_CTY_FILENAME), False, True,
                                 {ReplaceTable} True);

  if Result then
     begin
     Exit;
     end;

  ctyPath := CharBufferText(TR4W_CTY_FILENAME);

  // Headless /EXPORT has no operator to answer a prompt, and a batch export
  // should not make an unannounced network request. Report and fail, exactly
  // as this code did before.
  if tSilentExport then
     begin
     UnableToFindFileMessage(CharBufferText(TR4W_CTY_FILENAME));
     logger.Fatal('Unable to load ' + ctyPath);
     (* BEST EFFORT, NEVER RAISES. tr4w.exe is a GUI-subsystem binary (see the
       /IMPORTLOG command-line-help comment below) -- a run with no console
       attached may have no stderr to write to, and System.ErrOutput then
       raises rather than silently discarding, same as any other unopened
       file. tr4w.log above already carries the failure either way, so a
       failed write here changes nothing about whether the caller halts. *)
     try
        WriteLn(ErrOutput, 'TR4W: cannot load country file: ' + ctyPath);
     except
        end;
     Exit;
     end;

  // ctyLoadInCountryFile returns False for BOTH "no such file" and "the file
  // is there but could not be read", so ask the filesystem which it is. A
  // fresh download is the right offer either way, but telling an operator a
  // file is missing when it is actually corrupt sends them after the wrong
  // problem.
  // SysUtils.FileExists explicitly: the unqualified name resolves to a legacy
  // PChar-taking FileExists pulled in from the TRDOS units, which will not
  // take a string.
  if SysUtils.FileExists(ctyPath) then
     begin
     prompt := 'The country file could not be read:' + #13#10#13#10 +
               ctyPath + #13#10#13#10 +
               'TR4W cannot run without it.' + #13#10 +
               'Download a current CTY.DAT now?';
     end
  else
     begin
     prompt := 'The country file was not found:' + #13#10#13#10 +
               ctyPath + #13#10#13#10 +
               'TR4W cannot run without it.' + #13#10 +
               'Download it now?';
     end;

  (* Yes is the default, as MB_YESNO made it -- the marker applies to the
    button before it. MB_SYSTEMMODAL and MB_TOPMOST are gone with the Win32
    call; this runs before the main window exists, so there is nothing for it
    to have to appear over. *)
  if QuestionDlg('TR4W', LclText(prompt), mtConfirmation,
     [mrYes, 'IsDefault', mrNo], 0) <> mrYes then
     begin
     logger.Fatal('Unable to load ' + ctyPath +
                  ' -- operator declined the download');
     Exit;
     end;

  (* THE SAME RULE AS THE MENU ITEM: read from wherever it was found, but
    WRITE where downloaded data belongs.  ctyPath up to here is what TR4W
    LOOKED FOR, which on a fresh Linux or macOS install is the shipped,
    read-only copy -- inside the signed .app bundle on macOS, and inside a
    read-only mount under an AppImage.

    DownloadedDataFilePath, NOT ContestFilePath (2026-09-24).  A country file
    is application data, not a contest document, and on Windows ContestDir and
    DataDir are the SAME directory -- so writing here landed on the shipped
    copy, which is the tracked target cty.dat in a developer's repository.
    The resolver ranks the downloaded tier first, so what this writes is what
    the next load finds. *)
  ctyPath := DownloadedDataFilePath('CTY.DAT');

  logger.Info('CTY.DAT not loaded; downloading to ' + ctyPath);

  if not DownloadCTYFile(ctyPath, failReason) then
     begin
     { SAY WHY. This used to advise checking the network and the folder
       permissions -- and in the one case anybody hit, both were fine and the
       real reason (the OpenSSL pair missing, because tr4w.exe had been copied
       out on its own) was sitting in the log the operator had not been given
       a reason to open. Wrong advice is worse than none. }
     showwarning(SysUtils.Format(SCtyDownloadFailed, [ctyPath, failReason]));
     logger.Fatal('CTY.DAT download failed; cannot continue');
     Exit;
     end;

  (* LOAD THE FILE JUST WRITTEN, not the one that was looked for and was not
    there.  TR4W_CTY_FILENAME still names the place TR4W searched, so loading
    it would report the same failure the download has just fixed. *)
  // VERIFY, DO NOT ASSUME. A download can report success and still leave a
  // file the parser rejects -- a captive-portal HTML page saved as cty.dat is
  // the obvious way. Say so here, where the cause is still obvious, rather
  // than continuing into a program with no country data.
  Result := LoadCountryFileFrom(ctyPath);

  if Result then
     begin
     logger.Info('CTY.DAT downloaded and loaded from ' + ctyPath);
     end
  else
     begin
     showwarning('CTY.DAT was downloaded but could not be read:' +
                 #13#10#13#10 + ctyPath);
     logger.Fatal('Downloaded CTY.DAT failed to load');
     end;
end;

{ COMMAND-LINE HELP, and the reason it is a message box rather than WriteLn.

  tr4w.exe is linked as a GUI subsystem binary, so it has no console to write
  to -- a WriteLn here goes nowhere and looks like the program did nothing.

  NOT TRANSLATED, deliberately (NY4I): it names switches, which are English
  tokens, and it has to work before a catalogue is chosen -- including in the
  case where the reason for showing it is that no language was given.

  Returns True when it handled the command line and the program should stop. }
{ tr4w.exe /IMPORTLOG <source.trw> [<target.db>]

  Returns the process exit code: 0 converted, 1 misused, 2 the import failed.
  Distinguished so a script can tell "you called me wrongly" from "that log
  would not read", which are different things to somebody converting a season.

  REPORTS THROUGH EarlyTrace, NOT logger, and that is not a preference.

  `logger` EXISTS by the time this runs -- it is created a few lines above --
  but it has NO APPENDER: the level and the rolling file appender are
  configured from tr4w.ini, which is read much later in the boot. So the first
  working version of this ran, imported 1,316 QSOs correctly, exited 0, and
  wrote NOTHING to tr4w.log. A tool whose only output is its exit code is a
  tool nobody can debug.

  EarlyTrace exists for exactly this window and writes to tr4w-early.log beside
  the executable. }
function RunLogImport: integer;
var
   source: string;
   target: string;
   res: TLogImportResult;
begin
   source := PositionalArgument(2);
   target := PositionalArgument(3);

   if source = '' then
      begin
      EarlyTrace('[ImportLog] usage: tr4w.exe /IMPORTLOG <log.trw> [<log.db>]');
      Result := 1;
      Exit;
      end;

   { Beside the source, same name. Somebody converting logs in place should not
     have to name each destination, and putting it anywhere else would separate
     a log from its own history. }
   if target = '' then
      begin
      target := ChangeFileExt(source, '.db');
      end;

   EarlyTrace(SysUtils.Format('[ImportLog] %s -> %s', [source, target]));

   res := ImportBinaryLog(source, target);

   (* An earlier /IMPORTLOG to this target died part way; its staged file was
     discarded and the import ran again from the start. *)
   if res.DiscardedStaged <> '' then
      begin
      EarlyTrace(SysUtils.Format('[ImportLog] discarded the unfinished ' +
                                 'import %s left by an earlier run',
                                 [res.DiscardedStaged]));
      end;

   if not res.Ok then
      begin
      EarlyTrace(SysUtils.Format('[ImportLog] FAILED: %s', [res.Message]));
      Result := 2;
      Exit;
      end;

   { Counted by KIND, because those are the numbers an operator recognises, and
     because a QTC count of zero on a WAE log is the sign that something
     filtered what it should not have. }
   EarlyTrace(SysUtils.Format(
      '[ImportLog] %d record(s): %d QSO, %d QTC, %d note, ' +
      '%d deleted, %d skipped -- %d would export',
      [res.RecordsWritten, res.QSOs, res.QTCs, res.Notes,
       res.Deleted, res.Skipped, res.Exportable]));

   if res.Message <> '' then
      begin
      EarlyTrace(SysUtils.Format('[ImportLog] note: %s', [res.Message]));
      end;

   (* No settings are read this early, and the file does not hold the station's
     callsign, so nothing can stand in here. *)
   if res.WithoutOperator > 0 then
      begin
      EarlyTrace(SysUtils.Format('[ImportLog] note: %d QSO(s) name no operator',
                                 [res.WithoutOperator]));
      end;

   Result := 0;
end;

(* --wizard: run the setup wizard at startup whether or not a callsign is
  stored, without the Yes/No question -- asking for it IS the answer.  It is how
  the wizard is tried on a station that is already set up; combine it with
  --settings <path> to leave the real settings alone. *)
function WizardRequested: boolean;
var
   i: integer;
begin
   Result := False;
   for i := 1 to ParamCount do
      begin
      if UnicodeSameText(ParamStr(i), '--wizard') then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

(* ONE CLEAR MESSAGE for a copy of the program that was not installed -- an exe
  copied out of a build folder, say -- instead of a terse "could not find this
  file" for each data file as a contest happens to need it (NY4I, 2026-11-15,
  from c:\radio\d12fresh).  Said when the dom folder is gone, or when two or
  more of the three parts are: a lone missing CTY.DAT already has its download
  offer, and TRMASTER.DTA is optional.  cacert.pem alone is said too: without it
  no lookup and no download works.  The operator may go on or leave; False means
  leave. *)
function InstallCompleteOrAccepted: boolean;
const
   (* What fits a message box on one line without being cut. *)
   MAX_SHOWN_FOLDER = 60;
var
   missing, folder: string;
   count: integer;
begin
   Result := True;
   missing := MissingInstallParts;
   if missing = '' then
      begin
      Exit;
      end;

   (* One name per line; LineEnding is two characters on Windows, so count the
     separators by what removing them takes away. *)
   count := 1 + (Length(missing) -
                 Length(UnicodeStringReplace(missing, LineEnding, '', [rfReplaceAll]))) div
                Length(LineEnding);
   if (Pos('dom' + PathDelim, missing) = 0) and
      (Pos('cacert.pem', missing) = 0)      and
      (count < 2)                           then
      begin
      Exit;
      end;

   folder := ExtractFilePath(DataFilePath('x'));
   missing := UnicodeStringReplace(missing, LineEnding, ', ', [rfReplaceAll]);
   logger.Warn('[Startup] the installation looks incomplete in %s; missing: %s',
               [folder, missing]);
   (* THE DIALOG CUTS A LONG PATH WITH NO SPACE IN IT, and the folder is the
     point of the message.  Show the END of it -- the folders the operator
     recognises -- under an explicit "...", with the whole path in tr4w.log. *)
   if Length(folder) > MAX_SHOWN_FOLDER then
      begin
      folder := '...' + Copy(folder, Length(folder) - MAX_SHOWN_FOLDER + 4, MaxInt);
      end;
   Result := QuestionDlg('TR4W',
                         LclText(UnicodeFormat(SInstallIncompleteStartup, [folder, missing])),
                         mtWarning,
                         [mrOk,    LclText(SInstallIncompleteContinue), 'IsDefault',
                          mrAbort, LclText(SInstallIncompleteExit)], 0) <> mrAbort;
end;

function ShowCommandLineUsage: boolean;
var
   i:    integer;
   arg:  string;
   want: boolean;
begin
   Result := False;
   want   := False;

   { No arguments at all is the ordinary case and says nothing. }
   for i := 1 to ParamCount do
      begin
      arg := ParamStr(i);
      if SameText(arg, '-h') or SameText(arg, '-?') or SameText(arg, '--help') then
         begin
         want := True;
         Break;
         end;
      { --lang or -l with nothing after it: the operator meant to pick a
        language and did not say which, so list the ones that are here. }
      if (SameText(arg, '--lang') or SameText(arg, '-l')) and (i = ParamCount) then
         begin
         want := True;
         Break;
         end;
      end;

   if not want then
      begin
      Exit;
      end;

   (* THE USAGE TEXT, in an LCL dialog. The PWideChar cast is gone with the
     Win32 call -- MessageDlg takes the string. *)
   MessageDlg('TR4W', LclText(
      'TR4W ' + TR4W_CURRENTVERSION_NUMBER + sLineBreak + sLineBreak +
      'Usage:  tr4w.exe [<contest>.cfg] [options]' + sLineBreak + sLineBreak +
      '  <contest>.cfg      open this contest configuration' + sLineBreak +
      '  --lang <code>      run in this language (overrides the Language' + sLineBreak +
      '                     setting in Preferences for this run)' + sLineBreak +
      '  --lang=<code>      the same' + sLineBreak +
      '  --settings <path>  read and write settings at this path' + sLineBreak +
      '  --settings=<path>  the same' + sLineBreak +
      '  --wizard           run the setup wizard first, even on a set-up station' + sLineBreak +
      '  /EXPORT            headless ADIF and Cabrillo export, then exit' + sLineBreak +
      '  /IMPORT <file.adi> headless ADIF import into this contest, then exit' + sLineBreak +
      '  /RESCORE           recompute every QSO''s scoring, then exit' + sLineBreak +
      '  /ENTERQSO <call> <exchange> <band> <mode>' + sLineBreak +
      '                     log one contact as Enter does, then exit' + sLineBreak +
      '  /MATRIX <out> <id> write this contest''s legacy-fixture record, then exit' + sLineBreak +
      '  /MATRIXLIST <out>  list every contest for the matrix, then exit' + sLineBreak +
      '  /NEWCONTESTPROMPTS <out>  list what New Contest asks, then exit' + sLineBreak +
      '  --unattended       nobody is here: exit with code 5 unless the line' + sLineBreak +
      '                     names a headless job, or if a question would be asked' + sLineBreak +
      '  /IMPORTLOG <log.trw> [<log.db>]' + sLineBreak +
      '                     convert a binary log to a SQLite log, then exit' + sLineBreak +
      '                     (reports to tr4w-early.log; exit 0 ok, 2 failed)' + sLineBreak +
      '  -h, -?, --help     this message' + sLineBreak + sLineBreak +
      'Languages in this build:' + sLineBreak +
      '  ' + AvailableLanguages + sLineBreak + sLineBreak +
      'A catalogue in languages\<code>\tr4w.po beside the exe overrides' + sLineBreak +
      'the embedded one.'),
      mtInformation, [mbOK], 0);
   Result := True;
end;

(* WHAT CONFIGURATION EXISTS ON DISK, IN ONE PLACE, AT INFO.

  THE QUESTION THIS ANSWERS is "is this run converting an old configuration?"
  -- which an operator, and NY4I reading their log, can otherwise only infer
  from the absence of something. It names each source and says whether it will
  be read, converted, or ignored.

  IT REPORTS, IT DOES NOT DECIDE. Every skip rule lives where the reading
  happens (ReadInConfigFile for the files, uRadioConfigApply for the seeding);
  duplicating any of them here would create a second opinion that drifts from
  the first. This states what is on disk and lets the log line up with what
  follows. *)
(*
  WHERE THE KEYCHAIN REPORTS A FAILURE: a vault that is locked, missing or
  refusing. Until 2026-10-31 nothing was assigned, so every such report went
  nowhere -- harmless on Windows, where the vault is always there, and not
  harmless on macOS and Linux, where a locked keychain is ordinary.

  ITS OWN LOGGER WITH ITS OWN LEVEL, the device the startup banner uses: the
  settings load asks for the first secret before DEBUG LOG LEVEL is applied,
  while the root is still at Error, and a warning written then would be
  discarded. The message names the setting and never carries the value --
  uKeychain's rule.
*)
procedure KeychainNoticeToLog(const aName, aMessage: string);
begin
   if aName = '' then
      begin
      TLogLogger.GetLogger('TR4WDebugLog.Keychain').Warn('[Keychain] ' + aMessage);
      end
   else
      begin
      TLogLogger.GetLogger('TR4WDebugLog.Keychain').Warn('[Keychain] ' + aName
                                                       + ' ' + aMessage);
      end;
end;

(* What a radio warns of, shown: showwarning logs it, comes to the main thread
  itself and shows no box when there is nobody to read it. *)
procedure RadioWarningToOperator(const aText: string);
begin
   showwarning(aText);
end;

(* A SETTINGS SAVE THE DISK REFUSED (issue 165, 2026-11-20) -- what the
  operator sees, once per run (uTR4WConfigFile latches it and logs every
  failure). Never from a headless run, and never off the main thread: a
  modal there would deadlock or vanish, and the log already has the line. *)
function ConfigWriteNoticeToOperator(const aFileName, aReason: string): boolean;
begin
   Result := False;
   if tSilentExport or (not OnMainThread) then
      begin
      Exit;
      end;
   ReportStartupWarning(UnicodeFormat(SSettingsNotSaved, [aFileName, aReason]));
   Result := True;
end;

(* uPOTAListOffer's question (issue 400). *)
function AskAboutParkListDownload: boolean;
begin
   Result := YesOrNo(SParkListOffer) = IDYES;
end;

(* A READ-ONLY settings\tr4w.json IS SAID AT THE START (NY4I, 2026-12-10), while
  there is still something to do about it, not at the first save. Headless and
  unattended runs only log it: nobody is there to answer. *)
procedure OfferToMakeSettingsWritable;
var
   fileName: string;
begin
   fileName := TR4WConfigFileName;
   if not FileIsReadOnly(fileName) then
      begin
      Exit;
      end;
   logger.Warn('[Config] ' + fileName + ' is read-only');
   if tSilentExport or ArgumentsRequestUnattended(CommandLineStartupArgs) then
      begin
      Exit;
      end;
   (* 'IsDefault' marks the button before it. *)
   if QuestionDlg('TR4W', LclText(UnicodeFormat(SSettingsReadOnly, [fileName])),
                  mtWarning,
                  [mrYes, LclText(SSettingsMakeWritable), 'IsDefault',
                   mrNo, LclText(SSettingsContinueWithoutSaving)], 0) <> mrYes then
      begin
      SilenceConfigWriteNotice;
      logger.Warn('[Config] the operator chose to continue without saving');
      Exit;
      end;
   if MakeFileWritable(fileName) then
      begin
      logger.Info('[Config] the read-only flag was cleared');
      end
   else
      begin
      ReportStartupWarning(UnicodeFormat(SSettingsNotSaved,
                           [fileName, SysErrorMessage(GetLastOSError)]));
      SilenceConfigWriteNotice;
      end;
end;

(* True when aDir holds a contest log -- the .db files a redirected TR4W no
  longer lists. Only asked on the run that tells the operator. *)
function FolderHoldsContestLogs(const aDir: string): boolean;
var
   rec: TSearchRec;
begin
   Result := FindFirst(AnsiString(IncludeTrailingPathDelimiter(aDir) + '*.db'), faAnyFile, rec) = 0;
   if Result then
      begin
      FindClose(rec);
      end;
end;

(* WHERE THIS RUN WRITES, said once in the log every start and once to the
  operator per per-user root (issue 165). uAppPaths decides; this reports. *)
procedure ReportWritableRoot;
var
   installDir, root, copied, text: string;
begin
   if WritableRootProblem <> '' then
      begin
      logger.Error('[Paths] ' + WritableRootProblem);
      end;
   if not WritableFilesRedirected then
      begin
      Exit;
      end;

   if WritableFilesRedirectedByPolicy then
      begin
      logger.Info('[Paths] the program folder is under Program Files; '
                  + 'settings, logs and contests are written under '
                  + WritableFilesRoot + ' whoever runs TR4W (shipped data is '
                  + 'still read from ' + DataDir + ')');
      end
   else
      begin
      logger.Info('[Paths] the program folder does not accept new files; '
                  + 'settings, logs and contests are written under '
                  + WritableFilesRoot + ' (shipped data is still read from '
                  + DataDir + ')');
      end;

   (* NOBODY TO TELL IN A SCRIPTED RUN, and the notice must not be spent
     there: TakeWritableRootNotice records it as shown. *)
   if tSilentExport then
      begin
      Exit;
      end;

   if not TakeWritableRootNotice(installDir, root, copied) then
      begin
      Exit;
      end;
   if copied <> '' then
      begin
      logger.Info('[Paths] copied from ' + installDir + 'settings: ' + copied);
      end;

   if WritableFilesRedirectedByPolicy then
      begin
      text := UnicodeFormat(SWritableRootMovedProgramFiles, [installDir, root]);
      end
   else
      begin
      text := UnicodeFormat(SWritableRootMoved, [installDir, root]);
      end;
   if copied <> '' then
      begin
      text := text + sLineBreak + sLineBreak + UnicodeFormat(SWritableRootCopied, [copied]);
      end;
   if FolderHoldsContestLogs(installDir) then
      begin
      text := text + sLineBreak + sLineBreak + SWritableRootOldLogs;
      end;
   ReportStartupWarning(text);
end;

(* IS THIS PROCESS RUNNING WITH ADMINISTRATOR (WINDOWS) OR ROOT (UNIX) RIGHTS?

  Asked for the log: an elevated run behaves differently from an ordinary one
  (it can write under Program Files, which the per-user redirect exists to
  avoid), and "was it run as administrator?" is the first question about a
  file that landed in the wrong folder.

  WINDOWS: the process token's TokenElevation flag, read through the RTL's
  own Windows unit (OpenProcessToken / GetTokenInformation, advapi32 -- no
  binding of ours). An administrator user running WITHOUT elevating (UAC's
  filtered token) correctly answers 'no'. There is no LCL or FPC routine for
  this, which is why the raw call is justified here. UNIX: the effective user
  id is root's (0). Anything the system will not tell is reported as
  unknown, with the reason, and is never guessed. *)
function ProcessElevationText: string;
{$IFDEF WINDOWS}
var
   token: THandle;
   elevation: TTokenElevation;
   returned: DWORD;
{$ENDIF}
begin
{$IFDEF WINDOWS}
   Result := 'unknown (the process token could not be opened)';
   token := 0;
   if not Windows.OpenProcessToken(Windows.GetCurrentProcess, TOKEN_QUERY, token) then
      begin
      Exit;
      end;
   try
      elevation.TokenIsElevated := 0;
      returned := 0;
      if not Windows.GetTokenInformation(token, Windows.TokenElevation,
                                         @elevation, SizeOf(TTokenElevation),
                                         returned) then
         begin
         Result := 'unknown (the token elevation could not be read)';
         Exit;
         end;
      if elevation.TokenIsElevated <> 0 then
         begin
         Result := 'yes';
         end
      else
         begin
         Result := 'no';
         end;
   finally
      Windows.CloseHandle(token);
   end;
{$ELSE}
   {$IFDEF UNIX}
   if BaseUnix.fpGetEuid = 0 then
      begin
      Result := 'yes (root)';
      end
   else
      begin
      Result := 'no';
      end;
   {$ELSE}
   Result := 'not applicable';
   {$ENDIF}
{$ENDIF}
end;

(* WHERE THIS RUN READS AND WRITES, in the log every start (NY4I, 2026-11-20:
  nothing in the log said which copy of a data file served a lookup).
  The per-file lines -- CTY.DAT, TRMASTER.DTA, the call history file -- are
  logged where each is resolved or loaded, with the tier it came from. *)
procedure ReportDataLocations;
begin
   logger.Info('[Startup] program directory (shipped data is read from here): %s', [DataDir]);
   logger.Info('[Startup] writable data directory (settings, downloaded CTY.DAT / TRMASTER.DTA / call history): %s',
               [DownloadedDataDir]);
   logger.Info('[Startup] writable files redirected away from the program directory: %s',
               [BoolToStr(WritableFilesRedirected, 'yes', 'no')]);
   logger.Info('[Startup] elevated (administrator): %s', [ProcessElevationText]);
end;

(* THE --wrl-api OVERRIDE IS NEVER INVISIBLE (NY4I, 2026-12-22). It was read once,
  before any logger existed (uExternalLoggerActions); this says what it came to.
  A Warn when it is in force, an Error naming the value when it was refused. *)
procedure ReportWrlApiOverride;
begin
   if WRLApiOverridden then
      begin
      logger.Warn('[WRL] --wrl-api in force: World Radio League requests go to %s, NOT the real service',
                  [WRLApiBase]);
      end
   else if WRLApiOverrideGiven then
      begin
      logger.Error('[WRL] --wrl-api value "%s" refused (%s); using the real World Radio League address %s',
                   [WRLApiOverrideValue,
                    BoolToStr(WRLApiOverrideProblem = supEmpty, 'empty',
                       'not an http or https address with a host, no user:password@ and no spaces'),
                    WRLApiBase]);
      end;
end;

procedure ReportConfigurationSources;
var
   jsonPath: string;
   iniPath: string;
   cfgPath: string;
begin
   jsonPath := TR4WConfigFileName;
   (* TR4W_INI_FILENAME IS ALREADY ABSOLUTE. The first version of this line
     prefixed SettingsDirectory and logged the settings folder TWICE, once as
     a prefix and once inside the absolute name -- caught by running it rather
     than by reading it, which is the only way that class of mistake ever
     shows up. SeedMigratedCommandsFromIni builds the same path the other
     way, from SettingsDirectory + a leaf name; both resolve to one file. *)
   iniPath  := CharBufferText(TR4W_INI_FILENAME);
   cfgPath  := CharBufferText(TR4W_CFG_FILENAME);

   logger.Info('[Convert] --- configuration sources ---');
   logger.Info('[Convert]   settings JSON : %s (%s)',
               [jsonPath,
                BoolToStr(SysUtils.FileExists(jsonPath), 'present', 'ABSENT')]);
   logger.Info('[Convert]   legacy ini    : %s (%s)',
               [iniPath,
                BoolToStr(SysUtils.FileExists(iniPath), 'present', 'absent')]);
   logger.Info('[Convert]   contest .cfg  : %s (%s)',
               [cfgPath,
                BoolToStr(SysUtils.FileExists(cfgPath), 'present', 'absent')]);
   (* WHERE A PASSWORD WILL GO. On Linux asking loads libsecret, and a
     library that will not load is reported through the keychain notice
     right here, before the settings load asks for the first secret. *)
   logger.Info('[Convert]   secret store  : %s (%s)',
               [ActiveKeychainName,
                BoolToStr(KeychainAvailable, 'available', 'UNAVAILABLE')]);

   (* THE HEADLINE, so nobody has to read three lines and work it out. The
     settings file being absent is what makes a run a conversion: everything
     else is read every time regardless. *)
   if not SysUtils.FileExists(jsonPath) then
      begin
      logger.Info('[Convert] FIRST RUN -- no settings file yet. An existing ' +
                  'tr4w.ini and contest .cfg will be CONVERTED, and each ' +
                  'value carried over is logged below.');
      end;
end;


(* A LOG THAT WOULD NOT OPEN IS THE FAILURE TO REPORT (issue 313).

  Startup used to go on without it. The callsign is in the log, so the next
  check said "No callsign specified!!" and ended with exit code 0: a script that
  ran /EXPORT on a full disk was told it had worked, and no file was written.

  A HEADLESS RUN ENDS HERE, ALWAYS, with 2, the code of an operation that
  failed. Every headless mode works on this log, and a station whose settings
  hold a callsign would pass the check below and export a log never read.

  AN OPERATOR HAS JUST BEEN TOLD, with the file and the reason (the store's own
  notice). With a callsign the program starts, as before, to look around. With
  none it cannot, and it ends without a second, wrong, message. *)
procedure StopIfTheLogDidNotOpen;
var
   reason, said: string;
begin
   reason := LogStoreFailureReason;
   if reason = '' then
      begin
      Exit;
      end;
   said := 'the contest log ' +
           LogDatabaseFileName(CharBufferText(TR4W_LOG_FILENAME)) +
           ' could not be opened: ' + reason;
   if tSilentExport then
      begin
      logger.Error('[Startup] FAILED: %s', [said]);
      EarlyTrace('[Startup] FAILED: ' + said);
      Halt(2);
      end;
   if Settings.My.Call = '' then
      begin
      logger.Error('[Startup] TR4W cannot start: %s', [said]);
      Halt(1);
      end;
end;

(* DOES THIS CONTEST ALREADY HAVE A DATABASE?

  Called after the .cfg is read, because until then the log file name is not
  known, and BEFORE anything opens the database, because opening it creates
  it -- after which the answer would always be "yes" and the line would be
  worthless. *)
procedure ReportContestDatabaseState;
var
   dbPath: string;
begin
   (* THE EXPORTED RULE, not uLogStore.LogStoreFileName -- that one is
     implementation-only, and it is a one-line wrapper around this anyway. *)
   dbPath := LogDatabaseFileName(CharBufferText(TR4W_LOG_FILENAME));
   if dbPath = '' then
      begin
      Exit;
      end;

   if SysUtils.FileExists(dbPath) then
      begin
      logger.Info('[Convert]   contest database: %s (present) -- the contest ' +
                  'configuration comes from the log, the .cfg is not ' +
                  'reconverted', [dbPath]);
      end
   else
      begin
      logger.Info('[Convert]   contest database: %s (ABSENT) -- it is created ' +
                  'this run, and the contest .cfg is captured into it as part ' +
                  'of creating it', [dbPath]);
      end;
end;


(* THE NAME OF THE SINGLE-INSTANCE MUTEX.

  '<class>_<crc of the install directory>'. A kernel mutex name may not contain
  a backslash -- that character separates the namespace -- and is bounded in
  length, so the path is HASHED rather than embedded. CRC32 is not a security
  property here and does not need to be: the question is only whether two paths
  are the same path, and a collision between two directories on one machine that
  both hold a TR4W install is not a real risk.

  UPPERCASED FIRST, because Windows paths are case-insensitive: the same install
  reached as C:\TR4W and c:\tr4w must produce one name, or the guard would let
  a second copy of the SAME install through, which is the case it exists for. *)
function SingleInstanceMutexName: AnsiString;
var
   dir: string;
begin
   dir := UpperCase(ExtractFilePath(ParamStr(0)));
   (* The hash is over the UTF-16 bytes of the path; the NAME it produces is
     the class name plus eight hex digits, so it is ASCII whatever the path
     contained. *)
   (* Built natively and encoded ONCE at the assignment. Casting each piece
     and concatenating does not work: the '_' literal promotes the whole
     expression back to UTF-16 and the assignment narrows it again. *)
   (* THE PATH'S UTF-16 BYTES, NAMED AS SUCH. This hashed dir[1] for
     Length(dir) * 2 bytes -- the string's own UTF-16 code units as they lie
     in memory. TEncoding.Unicode.GetBytes is exactly that: FPC 3.2.2's
     TUnicodeEncoding.GetBytes copies the code units unvalidated, in memory
     order, no BOM (sysencoding.inc:681) -- so the bytes are the same, a lone
     surrogate included, the mutex name does not change and an install keeps
     the identity it had. Pinned by uTestCRC32.Test_UnicodeBytesAreTheCodeUnits.
     Stated as an encoding rather than borrowed from the string's layout (P12,
     2026-10-18); an empty path is zero bytes and CRC 0, as before. *)
   Result := UTF8Encode(tr4w_ClassName + '_'
                        + IntToHex(GetCRC32(TEncoding.Unicode.GetBytes(dir)), 8));
end;


(* WHAT THE WIDGET SET SHOULD MAKE OF A PANEL BEVEL.

  THE COMPLAINT, AND IT IS THE WHOLE REASON THIS ROUTINE EXISTS. NY4I,
  2026-09-21, with TR4W on macOS beside TR4W on Windows: "The fields that have
  rounded corners make the form look strange. It is not a continuous flow."

  NOTHING IN TR4W ASKS FOR A ROUNDED CORNER. Every main-window readout is a
  TPanel with BevelOuter = bvLowered, which on Windows and gtk2 is a thin
  square etch. On Cocoa the LCL answers the same request by allocating an
  NSBox -- a rounded, filled grouping container:

    TCustomPanel.PaintBevel -> Canvas.Frame3d
      -> TCocoaWidgetSet.Frame3d (cocoawinapi.inc:880), which for a
         TCustomPanel consults CocoaConfigPanel.classicFrame3d, FALSE by
         default (cocoaconfig.inc:255)
      -> TCocoaContext.Frame3dBox, the NSBox

  Setting it TRUE selects TCocoaContext.Frame3dClassic instead: DrawEdge with
  BDR_SUNKENOUTER, which is cl3DShadow on the top and left and cl3DHiLight on
  the bottom and right -- the same two-tone groove Windows draws, square, one
  pixel, from the widget set rather than from a colour we picked.

  IT IS GLOBAL AND THAT IS SAID OUT LOUD. This is widget-set configuration,
  not a property of one control: EVERY TCustomPanel in the program changes,
  including the band map, the cluster console, preferences and the radio
  panels. That is the intended answer -- the rounded box is wrong everywhere,
  not only on the main window -- but it means a change here is visible in
  windows nobody was looking at.

  WHY THE ALTERNATIVES WERE TRIED AND DROPPED is in TElementPanel.ApplyBevel,
  and the short version is that removing the bevel lost delineation Windows
  has, and drawing our own rule was invisible at one pixel and "much too big"
  at two. A groove is not a stroke.

  IT DOES NOT WORK ALONE. The highlight half of the etch is white, so on a
  white window it cannot be seen and only the shadow edge shows -- which is
  the solid stroke this was supposed to replace. The companion change is the
  main window's surface becoming clForm, its real macOS grey, in uMainForm
  and TElementPanel.SetColor.

  HERE, RATHER THAN IN A UI UNIT, because this is a STARTUP ORDERING fact: it
  has to be true before any panel paints, and the startup sequence is the one
  place whose job is saying what happens before what. *)
procedure ApplyPlatformLook;
begin
   {$IFDEF DARWIN}
   CocoaConfigPanel.classicFrame3d := True;
   (* No program icon in a title bar, which no Mac program has. True is what
     stops the LCL from putting it there (cocoawsforms.pas, SetIcon). *)
   CocoaConfigGlobal.useIcon := True;
   {$ENDIF}
end;

{$IFDEF WINDOWS}
(* WAIT FOR THE INSTANCE THAT STARTED THIS ONE TO RELEASE THE MUTEX (issue 218).

  File > Open Log starts the new instance as the old one's LAST step, with the
  mutex still held, because releasing it any earlier would leave a moment in
  which a second copy could start on the same log. The kernel releases a named
  mutex when the last handle to it closes, and the parent's goes with its
  process -- so retrying CreateMutexA is waiting for the parent to be gone.

  OUR OWN HANDLE IS CLOSED BEFORE EVERY RETRY. Kept open, it would keep the
  named mutex alive by itself and every retry would report ERROR_ALREADY_EXISTS
  for ever, even with the parent long gone.

  BOUNDED by RELAUNCH_WAIT_MS. Past it aStillRunning stays True and startup
  takes the ordinary duplicate-instance path -- the operator is told TR4W is
  already running, which is then the truth: the old instance did not exit.

  WIN32, AND THAT IS THE EXISTING BOUNDARY rather than a new one: this is the
  same mutex the single-instance check below already creates, behind the same
  {$IFDEF WINDOWS}. Off Windows there is no lock and nothing to wait for.

  EarlyTrace, not logger: the logger has no appender yet. *)
function WaitForRelaunchingInstance(aMutex: THandle; const aName: AnsiString;
                                    aParentPid: cardinal;
                                    out aStillRunning: boolean): THandle;
var
   waited: integer;
begin
   EarlyTrace(SysUtils.Format('startup: started by File > Open Log -- waiting up to ' +
                              '%d ms for instance %d to exit',
                              [RELAUNCH_WAIT_MS, aParentPid]));
   Result        := aMutex;
   aStillRunning := True;
   waited        := 0;
   while aStillRunning and (waited < RELAUNCH_WAIT_MS) do
      begin
      CloseHandle(Result);
      Sleep(RELAUNCH_RETRY_MS);
      Inc(waited, RELAUNCH_RETRY_MS);
      Result := CreateMutexA(nil, False, PAnsiChar(aName));
      if Result = 0 then
         begin
         Exit;
         end;
      aStillRunning := GetLastOSError = ERROR_ALREADY_EXISTS;
      end;

   if aStillRunning then
      begin
      EarlyTrace(SysUtils.Format('startup: instance %d still holds the mutex after %d ms',
                                 [aParentPid, waited]));
      end
   else
      begin
      EarlyTrace(SysUtils.Format('startup: instance %d has exited (waited %d ms)',
                                 [aParentPid, waited]));
      end;
end;
{$ENDIF}

(* TRUE ONLY WHEN File > Open Log HANDED THIS RUN A NEW CONTEST AND IT COULD
  NOT BE LOADED (issue 228). No hand-off switch answers False having done
  nothing, which is every ordinary start and every headless run. A loaded
  hand-off is queued (uNewContestCommands) and its file deleted; a failed one
  is reported and its file left for diagnosis. *)
function NewContestHandOffFailed: boolean;
var
   handOff: string;
begin
   Result := False;
   if not NewContestHandOffRequested(CommandLineArguments, handOff) then
      begin
      Exit;
      end;

   if LoadNewContestChoices(handOff) then
      begin
      logger.Info('[OpenLog] the new contest handed over in %s is queued', [handOff]);
      if not SysUtils.DeleteFile(handOff) then
         begin
         logger.Warn('[OpenLog] the hand-off file could not be deleted: %s', [handOff]);
         end;
      end
   else
      begin
      logger.Error('[OpenLog] the new contest handed over in %s could not be read, ' +
                   'so New Contest is shown instead', [handOff]);
      Result := True;
      end;
end;

(* THE BAND AND MODE OF A /ENTERQSO CONTACT, spelled as TR4W shows them
  ('80', 'SSB'). With no radio the program starts on 160 m CW, which many
  contests refuse, so the caller says. False for a name that is neither. *)
function SetEntryBandAndMode(const aBand, aMode: string): boolean;
var
   band: BandType;
   mode: ModeType;
   bandFound, modeFound: boolean;
begin
   bandFound := False;
   for band := Low(BandType) to High(BandType) do
      begin
      if UnicodeSameText(BandStringsArrayWithOutSpaces[band], aBand) then
         begin
         ActiveBand := band;
         bandFound := True;
         Break;
         end;
      end;
   modeFound := False;
   for mode := Low(ModeType) to High(ModeType) do
      begin
      if UnicodeSameText(ModeStringArray[mode], aMode) then
         begin
         ActiveMode := mode;
         modeFound := True;
         Break;
         end;
      end;
   Result := bandFound and modeFound;
end;

(* WHAT THE CONTEST HAS TO SAY AS ITS LOG OPENS (TContestBase.ContestOpenNotice,
   issue 270), in a message box: the quick-display row showed half of it and
   cleared it. The year is the clock's, for display only. *)
procedure ShowContestOpenNotice(aContest: TContestBase);
var
   notice: string;
begin
   notice := ContestOpenNoticeOf(aContest, YearOf(Now));
   if notice = '' then
      begin
      Exit;
      end;
   logger.Warn('[Contest] %s', [notice]);
   if not tSilentExport then
      begin
      showwarning(notice);
      end;
end;

procedure RunTR4W;
// NoTransMess and TransMess were declared here and never used -- FPC says so
// ("Label not defined"), and it has presumably said so for years into a .dpr
// nobody reads warnings from.  Dropped.  CommandLine is real.
label
  CommandLine;
var
  TempColor                             : tr4wColors;
  c                                     : Cardinal;
  (* Held while CreateMutexA reads it. PAnsiChar of a temporary is a
    dangling pointer. *)
  tMutexName                            : AnsiString;
  // The instance File > Open Log says to wait for (issue 218).
  tParentPid                            : cardinal;
  tAlreadyRunning                       : boolean;
  TempString                          : ShortString;
  // The radio library's complaint, if it has one -- see the call site.
  tRadioLibraryError                    : string;
  // What the .cfg load had to say about memory lines it did not load (issue 444).
  configNotice                          : string;
  // How many settings still had a second home in the legacy commands bucket.
  convertedHomes                        : integer;
  // The one command a headless /EXPORT still takes from that bucket.
  storedComputerId                      : string;
  (* What this contest needs and has not got -- see the readiness check far
    below. `i` in this routine is a tLogLevels, so the walk needs its own. *)
  readinessGaps                         : TStringList;
  gapIndex                              : integer;
  readinessContest                      : TContestBase;
  yearContest                           : boolean;
  // What /IMPORT tells the operator, for the headless run's own trace.
  importReport                          : string;
  importFile                            : string;
  rescored                              : boolean;
  (* Which tier the setup wizard's country file came from, for the log line. *)
  wizardCtyTier                         : string;
  wizardCtyPath                         : string;
   //  P                                  : Pchar; //n4af
   //   P1                                   : boolean; //n4af
   // S1                                   : String; //n4af
{$IF not tDebugMode}
  s                                     : string;
  loadedLang                            : string;
{$IFEND}
 // logBuffer                             : string;
 // tc                                    : tcolor;
  sDebugLevel                           : string;
  i                                     : tLogLevels;
  //rgb                                   : cardinal;
                                                                       // This way we can log before we read the DEBUG LOG LEVEL the legacy method in uCFG. // ny4i
begin
{$IFDEF WINDOWS}
  (* NO "INSERT A DISK" BOX FROM WINDOWS (issue 311, 2026-12-22). A drive
    that keeps its letter with nothing in it -- a card reader, a DVD drive --
    makes Windows stop the thread that touched it with its own modal box
    until someone answers: the main window when it is the log, the backup
    worker when it is the destination. With SEM_FAILCRITICALERRORS the call
    fails instead, as a pulled USB key's does, and TR4W already says so in
    its own words (the log goes read-only or unavailable; the backup says
    FAILED). The bits already set are kept: SetErrorMode answers the old
    mode as it sets the new one, so it is read with 0 and put back with the
    bit added. Not reproduced on the bench PC, which has no such drive. *)
  SetErrorMode(SetErrorMode(0) or SEM_FAILCRITICALERRORS);
{$ENDIF}
  (* --unattended, DEALT WITH BEFORE ANYTHING CAN ASK A QUESTION.  The hook
    goes on first, because the usage text below is already a dialog;
    Application exists from Interfaces' initialization.

    Then a line with nothing to do stops here, before any window, lock or file.
    A switch the shell rewrote is not recognised, and an unrecognised line
    starts TR4W as for an operator -- which is what waited all night
    (uStartupArgs). *)
  if ArgumentsRequestUnattended(CommandLineStartupArgs) then
     begin
     InstallUnattendedGuard;
     if not ArgumentsNameAHeadlessJob(CommandLineStartupArgs) then
        begin
        EarlyTrace('[Unattended] this command line names no headless job, so '
                   + 'TR4W would start for an operator who is not there. '
                   + 'Arguments: ' + string(CmdLine));
        Halt(EXITCODE_UNATTENDED);
        end;
     end;

  { Before anything else: no window, no config, no catalogue read. }
  if ShowCommandLineUsage then
     begin
     Halt(0);
     end;

  (* AN OLDER LOG IS BACKED UP BEFORE IT IS UPGRADED (NY4I, 2026-11-19), into
    the folder every backup uses -- for a headless run too: /EXPORT of an
    older log upgrades it, so it takes its backup. Assigned first, before
    anything can open the store; BackupDir is asked only when an older log is
    opened, by which time --settings has placed the settings directory. *)
  LogStoreUpgradeBackupFolder := @BackupDir;

   // Enable thread-safe memory management. TR4W creates threads via Win32
   // CreateThread (not TThread), which does NOT set this flag automatically.
   // Without it, concurrent GetMem calls from different threads can corrupt
   // the heap, causing random AVs at startup when radio polling threads and
   // the main thread initialize simultaneously.
   IsMultiThread := True;

   { THE RADIO NAME TABLE, BUILT FROM THE FACTORY.

     Every radio unit has self-registered by now -- initialization sections all
     run before this procedure does -- so the registry is complete and the
     tokens tr4w.ini is parsed against can be derived from it. This MUST happen
     before the config is read: uCFG matches 'RADIO ONE MODEL = ...' against
     this list and stores the index as the enum.

     It replaces a hand-maintained array in LOGRADIO that had drifted one
     position out of step with the enum -- see the note where it used to be. }
   PopulateRadioTypeTokens;

   (* HOW THIS WIDGET SET SHOULD DRAW, decided before it draws anything.
     One assignment on one platform; see the routine. *)
   ApplyPlatformLook;

   (* Creates the widget set. RunLCLApplication, at the end of this routine,
     drives it. *)
   InitLCLApplication;

   (* LIGHT UNTIL THE STATION'S CHOICE CAN BE READ (issue 408), so a warning
     shown before that is not dark. Nothing happens off macOS. *)
   ApplyMacAppearance(DEFAULT_MAC_APPEARANCE);

   (* AND ON LINUX AS THE DESKTOP IS, for the whole run. Nothing happens on
     Windows or macOS. *)
   DrawAsTheDesktop;

   // HEADLESS FIELD ROUND-TRIP:  tr4w.exe /FIELDCHECK
   //
   // Puts a probe value through every input control of the Edit QSO form and
   // reads it back, then exits with the number of fields that did not survive.
   // Driven by test\ui\Invoke-FieldCheck.ps1.
   //
   // DELIBERATELY HERE, before the mutex and before any config or log is
   // touched: it needs the widgetset and nothing else, so it does not need a
   // contest, cannot disturb settings, and runs happily while TR4W is already
   // open. That also makes it fast enough to gate a build with.
   //
   // It exists because Lint-EditQSOTemplate proves the WIRING and cannot prove
   // that a VALUE survives -- which is what the MaxLength truncation
   // (4f0339d4) was: right wiring, right-looking .lfm, callsign silently cut.
   if UnicodeSameText(PositionalArgument(1), '/FIELDCHECK') then
      begin
      Halt(RunEditQSOFieldCheck);
      end;

   // Check for another running instance BEFORE opening any shared files
   // (log file, etc.) to avoid an EFOpenError crash on the second instance.
   // BREADCRUMBS, because nothing here can use the logger -- it does not
   // exist yet, and that is the whole point of doing this first.  A TR4W
   // process with no window and no log lines was found running on 2026-08-23
   // and there was no way to tell where it had stopped.
   // BATCH MODE IS DECIDED HERE, BEFORE THE SINGLE-INSTANCE CHECK, and that
   // ordering is the whole point.  It used to be decided fifty lines below,
   // after the mutex -- so a headless export launched while TR4W was open took
   // the duplicate-instance path and opened a MODAL WARNING with nobody there
   // to dismiss it.  The process then blocked forever: no window the operator
   // would look for, nothing in tr4w.log because the appender is not attached
   // yet, and the executable held locked against a rebuild.
   //
   // That is exactly the invisible TR4W found with pslist on 2026-08-23, and
   // the corpus is what produces it: export-d12-corpus.sh runs
   // `tr4w.exe "<contest>.CFG" /EXPORT` over THIRTEEN logs, so a corpus run
   // started while TR4W is open leaves thirteen of them.
   //
   // The reasoning was already written down one step below -- "a warning raised
   // while READING THE CONFIG could still open a modal and block a headless run
   // with no one there to dismiss it".  Same argument; it just had to apply
   // sooner.
   (* EVERY HEADLESS SWITCH, not just /EXPORT.

      /RESCORE was added beside /EXPORT and this line was not, so it ran in
      INTERACTIVE mode: the config parser hit "TAIL END CW MESSAGE=TU \" in a
      corpus .cfg, raised its "Invalid statement in config file" warning as a
      MODAL DIALOG, and the process sat there forever with nobody to click OK.
      NY4I saw it hang on the bench.

      A LIST, so the next headless mode cannot repeat it. The failure is not
      that the flag was missed once -- it is that "am I headless" was expressed
      as an equality test against one switch name, which silently answers NO for
      every switch added afterwards. *)
   (* AND IT IS NOT A POSITION EITHER.  The list above fixed "one switch
      name"; this fixes the other half of the same mistake -- both arms tested
      ParamStr(2) SPECIFICALLY, so `tr4w.exe /EXPORT` with no contest file in
      front of it answered NO and started an interactive session.

      The switch is looked for wherever it appears now. IsHeadlessSwitch owns
      the list, so there is one place to add the next one. *)
   tSilentExport := ArgumentsHaveHeadlessSwitch(CommandLineStartupArgs);

   (* SINGLE INSTANCE IS ENFORCED ON WINDOWS ONLY, and that is a GAP rather
     than a decision (2026-09-08). A named mutex is the Win32 idiom; the POSIX
     equivalent is a lock FILE with the pid in it, which is a small piece of
     work but a real one -- it has to survive a crash without wedging the next
     start, which a mutex gets for free from the kernel.

     Off Windows the check is SKIPPED and said so in the log, rather than
     silently allowing two instances. Two copies of TR4W sharing one contest
     .dat file is data loss, so this must not stay a silent gap; it is written
     down here and in the sweep document rather than left for someone to
     discover during a contest.

     THE MUTEX IS NAMED AFTER THE INSTALL DIRECTORY, not after the program.
     Read the sentence above again: what must not be shared is THE CONTEST
     LOG, and the log lives beside the executable. Two TR4W processes running
     from DIFFERENT directories have different logs and cannot corrupt each
     other, so refusing the second one protected nothing and cost something
     real -- a developer with two working trees, or an operator keeping a
     4.x install beside a 5.x one, could not run both.

     A bare 'TR4W' is a lock on the NAME of the program. Naming it for the
     directory makes it a lock on the thing there is exactly one of, which is
     what the check is for. The same-directory case -- an operator starting a
     second copy of one install -- still gets the same mutex and the same
     refusal, unchanged.

     NO OVERRIDE SWITCH, deliberately. A flag would be a way to turn the
     guard off, and the case that needed one was never a case for running two
     copies on one log -- it was this naming being wrong. *)
   EarlyTrace('startup: checking the single-instance mutex');
{$IFDEF WINDOWS}
   tMutexName := SingleInstanceMutexName;
   (* CreateMutexA, named explicitly. The generic name binds to the WIDE
     entry point, which would read this ANSI buffer as UTF-16 -- the same
     class of defect as the GetPrivateProfileString one in CLAUDE.md. *)
   tMutex := CreateMutexA(nil, False, PAnsiChar(tMutexName));
   if tMutex = 0 then
      begin
      EarlyTrace('startup: CreateMutex FAILED -- exiting');
      Exit;
      end;
   (* READ ONCE, straight after the call: anything in between -- EarlyTrace
     writes a file -- may change the thread's last error. *)
   tAlreadyRunning := GetLastOSError = ERROR_ALREADY_EXISTS;

   (* STARTED BY FILE > OPEN LOG (issue 218): the instance that started this
     one is still finishing its exit and holds the mutex until its process is
     gone. Wait for it, bounded -- see uOpenLogRelaunch. *)
   if tAlreadyRunning and
      WaitForInstanceRequested(CommandLineArguments, tParentPid) then
      begin
      tMutex := WaitForRelaunchingInstance(tMutex, tMutexName, tParentPid,
                                           tAlreadyRunning);
      if tMutex = 0 then
         begin
         EarlyTrace('startup: CreateMutex FAILED while waiting -- exiting');
         Exit;
         end;
      end;
   if tAlreadyRunning then
      begin
      // A HEADLESS RUN NEVER OPENS A DIALOG.  It fails fast and loudly with a
      // distinct exit code instead, so the corpus reports a failure rather than
      // hanging invisibly and locking the executable.
      if tSilentExport then
         begin
         EarlyTrace('startup: another instance holds the mutex -- refusing the '
                    + 'headless export rather than opening a dialog nobody can see');
         Halt(EXITCODE_ALREADY_RUNNING);
         end;

      EarlyTrace('startup: another instance holds the mutex -- warning the operator');
      // THE LCL'S MESSAGE BOX, NOT MessageBoxW.  Application.Initialize has
      // already run, so the LCL owns the pump a modal needs; going around it
      // with a raw MessageBoxW and MB_SYSTEMMODAL was gratuitous Win32.
      ReportAlreadyRunning(TC_RUNWARN);
      EarlyTrace('startup: warning dismissed -- exiting as a duplicate');
      Exit;
      end;
   EarlyTrace('startup: mutex acquired -- this is the only instance');
{$ELSE}
   EarlyTrace('startup: single-instance check SKIPPED -- Windows-only');
{$ENDIF}

   (* THE RTL ANSWERS THIS ON EVERY PLATFORM.  GetCurrentDirectoryA was doing
     two jobs -- read the directory, and append a separator by overwriting the
     NUL it had just written.  That second half only worked because a global is
     zero-filled, so the byte AFTER the separator happened to terminate the
     string; it would have left a stale tail on any second call with a shorter
     path.  IncludeTrailingPathDelimiter does the separator properly, and
     StrPLCopy terminates what it copies. *)
   (* TR4W_PATH_NAME IS THE DATA DIRECTORY, NOT THE WORKING DIRECTORY.

     It was IncludeTrailingPathDelimiter(GetCurrentDir), and forty sites append
     to it -- CTY.DAT, TRMASTER.DTA, dom\, r150s.dat, rfobl.dat,
     COMMONMESSAGES.INI. On Windows the two are the same directory and nothing
     changes. On macOS a .app launched from Finder starts with its working
     directory at "/", so every one of those forty resolved under the root of
     the read-only system volume. NY4I hit the first symptom on the first run
     of the bundle -- "Unable to open file tr4w.log: Read-only file system" --
     and the log was one of forty, not a special case.

     uAppPaths.DataDir answers it per platform: the working directory on
     Windows, Contents/Resources inside the bundle on macOS (which is where the
     packaging already puts cty.dat and dom/), and /usr/share/tr4w or the
     binary's own directory on Linux.

     THE FORTY SITES ARE DOMINATED BY READS, which is why pointing the prefix
     fixes them wholesale. The WRITES among them move individually to
     SettingsFilePath and LogFilePath -- a write is the case where getting it
     wrong puts an operator's contest file inside an application bundle, so
     each one is worth naming rather than sweeping. *)
   SetCharBuffer(TR4W_PATH_NAME, DataDir);

   (* AND THE INI IS THE FIRST OF THOSE WRITES TO MOVE -- to the per-operator
     settings directory, not beside the data.

     It also loses its hardcoded backslash, which was a separator this program
     had no business choosing: SettingsFilePath returns a path the platform
     agrees with.

     NOTHING CREATES THIS FILE ANY MORE (NY4I, 2026-09-08: "we really do not
     need a tr4w.ini"). The name is still built because the file is read ONCE
     per installation to carry an old Windows configuration into tr4w.json --
     see uLegacyIniPrompt. On a machine that never had one, this path names a
     file that will never exist, which is the correct outcome rather than a
     missing one. *)
   SetCharBuffer(TR4W_INI_FILENAME, SettingsFilePath('tr4w.ini'));
   // The `try` that opened here had its `finally HamScoreShutdown` at the very
   // bottom, after the message loop.  Both are gone: TR4W exits through
   // ExitProcess in tr4w_ShutDown, so that finally could never have run in
   // normal use -- and HamScoreShutdown is on the shutdown path now, where it
   // does run.
   (* THE LOG GOES WHERE THE PLATFORM PUTS LOGS, NOT WHERE THE PROGRAM HAPPENS
     TO BE STANDING.

     This was the bare name 'tr4w.log', which Log4D resolves against the
     CURRENT DIRECTORY. On Windows that is the program's own folder and has
     always worked. On macOS a .app launched from Finder starts with its
     working directory at "/", which is the read-only system volume -- so the
     first thing TR4W did on a Mac was put up

         Unable to open file "tr4w.log": Read-only file system.
         Press OK to ignore and risk data corruption.

     NY4I hit that on the first run of the bundle (2026-09-08) and asked the
     right question: "Are you writing the log relative to the run directory?"
     Yes, it was.

     uAppPaths already knew the answer for all three -- ~/Library/Logs/TR4W on
     macOS, the XDG state directory on Linux, the app folder on Windows, each
     created if missing. Nothing was asking it. The Windows path is unchanged:
     LogFilePath there is AppDir + the name, which is what this line already
     produced. *)
   (* ONE FILE, NEVER ROLLED (NY4I, 2026-09-24).

     TLogRollingFileAppender was used with Log4D's own defaults -- 10 MB and
     ONE backup -- which nothing here ever overrode.  At TRACE the Icom
     network transport alone writes ~126 lines a second (42,423 of 43,000
     lines in one measured segment), so the file filled in 5.5 minutes and
     the whole retained history was about ELEVEN MINUTES.

     That is not merely small.  A roll RENAMES the live file to tr4w.log.1
     and starts an empty one at the same path, so an operator watching
     tr4w.log in an editor silently loses the run, and a log asked for after
     the fact no longer contains the event that prompted the request.  It
     cost exactly that during the 2026-09-24 Icom LAN soak: the
     'Login successful' line anchoring the whole session had already been
     rolled away by the time anyone looked for it.

     NY4I: "10MB is comically small nowadays ... for now, let's just not
     rollover to make this less confusing."

     So: the plain file appender, appending, no rename and no backup index.
     The file grows for the life of the installation and is the operator's
     to manage, which is the same bargain every other logger on the machine
     offers.  Append is passed explicitly rather than left to a default,
     because truncating per run would lose more than rolling ever did.

     THE RATE IS THE THING TO WATCH, not the ceiling: ~30 KB/s at TRACE is
     ~108 MB an hour, and 99% of it is one subsystem logging every packet.
     Gating that behind its own switch -- the pattern the DX cluster, the
     TCI server and HamLib already use -- is the real fix and is not done
     here.  DEBUG and INFO are a small fraction of this. *)
   appender := TLogFileAppender.Create(
                  'name', LogFilePath('tr4w.log'), CreateTR4WLogLayout, True);
   TLogBasicConfigurator.Configure(appender);
   logger := TLogLogger.GetLogger('TR4WDebugLog');

   (* THE BANNER IS THE FIRST LINE A RUN WRITES (2026-10-25). It used to be
     written after the settings registry and UpdateDebugLogLevel, so
     InstallCrashLogLCL's setup lines -- which carry their own level and are
     always written -- landed in tr4w.log BEFORE it, directly under the
     previous run's 'Program shutdown', and read as part of that shutdown.

     ITS OWN LOGGER, AND THAT IS WHAT MAKES THIS POSITION POSSIBLE. At this
     point DEBUG LOG LEVEL has not been applied: Log4D's root is still at its
     default of Error, so logger.Info here would be discarded. Setting
     'TR4WDebugLog' itself to Info this early would also un-gate every Info
     line /IMPORTLOG and /MATRIXLIST write before UpdateDebugLogLevel runs, a
     behaviour change this does not want. A child with its own level changes
     nothing else -- the same device InstallCrashLog uses for its subtree --
     and it means the run delimiter is written whatever DEBUG LOG LEVEL says,
     which a delimiter needs: the crash reporter's lines are written whatever
     it says too.

     Nothing that can fault runs before it: the appender is created above and
     a failure to open it is recorded, not raised (see OpenError below). The
     crash reporter is still installed on the very next statement. *)
   TLogLogger.GetLogger('TR4WDebugLog.Startup').Level := Log4D.Info;
   TLogLogger.GetLogger('TR4WDebugLog.Startup').Info(
      '******************** PROGRAM STARTUP ************************');

   // IMMEDIATELY AFTER THE LOGGER EXISTS, and before anything that could
   // fault. Until now an unhandled exception left tr4w.log ending in the
   // ordinary unit finalizations -- indistinguishable from a clean exit --
   // so a crash report could only say that the program had closed.
   // The LCL entry point, which installs the RTL hook too.
   //
   // THE SECOND CLAUSE HERE WAS WRONG TWICE OVER and is corrected
   // (2026-09-27): it said "tr4wserver does not [have a widget set]
   // and calls InstallCrashLog directly".  The server HAS had a
   // widget set since 2026-09-06, and it called nothing at all --
   // InstallCrashLog had no live caller anywhere in the tree, so a
   // server crash produced no output.  It calls InstallCrashLogLCL
   // now, from its own program body.  See the uCrashLogLCL header
   // for why the LCL half is a second unit and not a define.
   InstallCrashLogLCL;

   (* After the logger, so that clearing the cache is recorded. *)
   InstallGtkStyleRefresh;

   (* THE KEYCHAIN'S REPORTS GO TO THE LOG, from before the first secret is
     read. See KeychainNoticeToLog. *)
   TLogLogger.GetLogger('TR4WDebugLog.Keychain').Level := Log4D.Warn;
   SetKeychainNotice(KeychainNoticeToLog);

   (* Before any radio exists. *)
   SetRadioWarning(RadioWarningToOperator);

   (* THE CONTEST MATRIX RUNS WITH AN EMPTY VAULT (issue 195, 2026-11-04).
     TR4WSettings.UnprotectSecretsAfterLoad asks the active vault for every
     credential-typed setting the settings file leaves empty, and the matrix's
     fixture leaves them all empty -- so on a machine that had stored a WRL
     key and a HamScore password, both came back from the real Credential
     Manager and CaptureChangedSettings recorded them in every record. A
     record must be identical on any machine and must never hold a secret;
     the in-memory vault starts empty and the real one is never read. *)
   if UnicodeSameText(PositionalArgument(2), '/MATRIX') or
      UnicodeSameText(PositionalArgument(2), '/ENTERQSO') then
      begin
      InstallTestKeychain;
      end;

   (* A LOG FILE TR4W CANNOT OPEN IS NOT A REASON TO STOP.  The appender used to
     raise here, before the crash handler above existed, so the process ended
     with an exit code and nothing on screen or on disk said why -- seen once
     in a corpus run, 2026-09-15, as an export that died 0.6 s after taking the
     mutex. The appender now records the reason and keeps retrying (Log4D,
     TLogFileAppender.OpenError). tr4w-early.log gets the reason either way,
     since tr4w.log by definition cannot; an operator also gets a dialog, and a
     headless run does not, because nobody is there to dismiss it. *)
   if appender.OpenError <> '' then
      begin
      EarlyTrace('startup: could not open the log file, continuing without it -- '
                 + appender.OpenError);
      if not tSilentExport then
         begin
         ReportStartupWarning(UnicodeFormat(SDiagnosticLogUnavailable,
                                            [appender.OpenError, LogDir]));
         end;
      end;

   (* AFTER THE LOGGER AND ITS FAILURE REPORT, so both lines below have
     somewhere to go -- the decision itself was made long before, on the
     first path anything asked for (EarlyTrace). *)
   ReportWritableRoot;
   ReportDataLocations;

   (* A SETTINGS SAVE THE DISK REFUSES IS TOLD TO THE OPERATOR, not raised
     into the LCL's "risk data corruption" dialog. See uTR4WConfigFile. *)
   SetConfigWriteNotice(ConfigWriteNoticeToOperator);
   AskToDownloadParkList := AskAboutParkListDownload;

   { /IMPORTLOG -- AS EARLY AS IT CAN REPORT, AND NO EARLIER.

     It was first placed at the very top of RunTR4W, on the reasoning that an
     import needs no configuration, no CTY.DAT, no window and no radio init --
     which is true. It hung there, silently, with no window and no output: the
     routine reports through `logger`, and the logger is created HERE, a couple
     of hundred lines further down. The nil call faulted straight into the
     crash handler that had not been installed yet either.

     "Before anything else" was the wrong instinct. The right rule is BEFORE
     ANYTHING WITH SIDE EFFECTS, and after the two facilities that exist to
     make failure visible. So it sits directly after InstallCrashLogLCL and
     still before the settings registry, the config load, CTY.DAT, the main
     window and every network and radio thread.

     /EXPORT is the opposite case and is correctly far below: it exports the
     LOADED contest, so it needs the whole config-and-log boot first.

     NO DIALOG, deliberately: a message box would make this unusable from a
     script, which is how a season of logs gets converted. It reports through
     tr4w.log and the exit code. A menu item is where this belongs for a single
     log, and that comes with the UI work. }
   if UnicodeSameText(PositionalArgument(1), '/IMPORTLOG') then
      begin
      Halt(RunLogImport);
      end;

   (* /MATRIXLIST -- the contest matrix's list of every known contest. It reads
     only compiled tables, so it needs nothing below; see uContestMatrix. *)
   if UnicodeSameText(PositionalArgument(1), '/MATRIXLIST') then
      begin
      Halt(RunContestMatrixList(PositionalArgument(2)));
      end;

   (* /NEWCONTESTPROMPTS, for the same reason: compiled tables only. See
     uNewContest.WriteNewContestPromptList. *)
   if UnicodeSameText(PositionalArgument(1), '/NEWCONTESTPROMPTS') then
      begin
      Halt(WriteNewContestPromptList(PositionalArgument(2)));
      end;

   { THE SETTINGS REGISTRY, AND THIS IS THE 'once at startup' ITS OWN COMMENT
     PROMISES.  Nothing called it.  DeclareAllSettings was reached only from
     uPrefsForm, so the 226 registrations existed only if the operator had
     opened Preferences in that session.

     That is not cosmetic: tr4w.json groups its commands into sections by
     asking the registry which section a command belongs to (the first
     segment of its dotted key -- see BuildSectionMap in uRadioConfigStore).
     With the registry empty every command is unclassifiable, so all 243 land
     in 'other' and the file has no sections at all.  NY4I hit exactly that,
     including on a tr4w.json created from scratch (2026-08-31).

     Idempotent by design -- it guards on GDeclared -- so the Preferences
     call stays where it is.  Its own header anticipated a second entry
     point; this is the first. }

   DeclareAllSettings;

   // BATCH MODE, decided here rather than at the /EXPORT block far below,
   // because two things before that block need to know.
   //
   // It suppresses modal preview and upload prompts (TF.showwarning,
   // MainUnit), and it was previously set only at the export itself -- which
   // meant a warning raised while READING THE CONFIG could still open a modal
   // and block a headless run with no one there to dismiss it.
   //
   // It also gates the radio-library apply below: an automated export must
   // never write to the operator's live settings (NY4I, 2026-08-06).
   // Reported by the [Startup] batch line below, NOT here: the file appender is not
   // attached yet at this point, so a line logged now goes nowhere.
   //
   // ASSIGNED ABOVE, before the single-instance check -- see the note there.
   // FROM settings\tr4w.json, not tr4w.ini.  DEBUG LOG LEVEL is a csJSON row --
   // the store is its system of record -- so reading the ini here handed the
   // earliest log lines a stale value, or the compiled default on a station with
   // no ini at all.
   //
   // NO STORED LEVEL MEANS THE SETTINGS OBJECT'S DEFAULT (2026-09-19). This
   // used to substitute TRACE, a third default beside the store's INFO and the
   // settings object's DEBUG -- so the earliest lines of a fresh install ran at
   // TRACE and the rest of the run at INFO, and neither was the DEBUG NY4I
   // chose on 2026-09-14. StartupLogLevel now resolves the same precedence the
   // program applies moments later, and '' leaves TLogSettings.Create's value.
   sDebugLevel := StartupLogLevel(TR4WConfigFileName);
   (* THE SPELLING MEETS THE ORDINAL IN ONE PLACE NOW. TrySetByCommand
     matches the registered vocabulary by position and refuses anything else,
     which is what this loop did by hand. A level the file does not spell
     leaves the property at its default rather than half-assigned.

     AN ASSIGNMENT BEFORE LoadSettingsForStartup, and the one exception to
     that rule this unit carries: the load assigns the same value from the
     same file a few steps later, so nothing it writes here can survive
     that disagrees with the file. Nothing is saved. *)
   (* NO SAVE OF THE SETTINGS UNTIL THEY ARE LOADED (review M1, 2026-11-16).
     SaveSettings refuses while this is set and LoadSettingsForStartup clears
     it when the load succeeds -- so the New Contest dialog, the wizard or
     anything added before the load cannot write defaults over the station.
     HERE, at this routine's first use of the settings object, so arming it
     does not construct the object any earlier than before. *)
   Settings.AwaitingStartupLoad := True;
   if (sDebugLevel <> '') and
      (not Settings.TrySetByCommand('DEBUG LOG LEVEL', sDebugLevel)) then
      begin
      // No logger yet -- this runs before UpdateDebugLogLevel below.
      end;
   UpdateDebugLogLevel;

   (* The PROGRAM STARTUP banner that stood here is written straight after
     the logger is created now -- see the note there. *)
   if tSilentExport then
      begin
      logger.Info('[Startup] batch /EXPORT: settings are READ-ONLY for this run ' +
                  '-- the radio library is not applied and no prompt will open');
      end;
   logger.Trace('trace output');
   logger.Info('DecimalSeparator = ' + FormatSettings.DecimalSeparator);



  (* THE RTL ANSWERS THIS ON EVERY PLATFORM.  GetCurrentDirectoryA was doing
    two jobs -- read the directory, and append a separator by overwriting the
    NUL it had just written.  That second half only worked because a global is
    zero-filled, so the byte AFTER the separator happened to terminate the
    string; it would have left a stale tail on any second call with a shorter
    path.  IncludeTrailingPathDelimiter does the separator properly, and
    StrPLCopy terminates what it copies. *)
  (* THE SAME AS THE OTHER STARTUP PATH -- see the long note there. This is a
    SECOND COPY of these two statements, which is how one of them gets fixed
    and the other does not; both are changed together for that reason. *)
  SetCharBuffer(TR4W_PATH_NAME, DataDir);

  { LOAD THE UI LANGUAGE, IF THERE IS ONE.

    TR4W has translated by COMPILING A DIFFERENT BINARY per language -- a TC_
    constant per string, selected by a LANG_xxx define. The replacement is one
    binary whose resourcestrings are REPLACED AT RUN TIME from a .po (NY4I,
    2026-08-13).

    LCLTranslator, NOT DefaultTranslator. The latter is a 24-line unit whose
    entire body is SetDefaultLang('', '', '', false) in its initialization --
    it takes the choice away and hides where it happens. This calls the real
    entry point, in the startup sequence, where it can be read and logged.

    The file name is PINNED to tr4w.po. Defaulted, it is the EXECUTABLE's name,
    and this program ships as tr4w.exe but builds as tr4w_fpc.exe -- the
    developer binary would silently find nothing and look like a translation
    bug. Searched under languages/<lang>/ and locale/<lang>/ beside the exe.

    ForceUpdate is False: no form exists yet, and the LCL's own note says to
    pass False when calling before the interface is up.

    THE LANGUAGE SETTING IS READ HERE, FROM THE FILE (2026-09-19). The
    precedence is a --lang switch, the Language setting, the OS, English --
    see uUILanguage. This runs BEFORE LoadSettingsForStartup, so the setting
    is read by StartupUILanguage straight from tr4w.json: nothing here
    assigns Settings or saves, which is the rule for pre-load code.

    IT IS LOGGED because "it ran" and "it took effect" are different claims and
    only one is visible. An absent .po is not an error, English being the
    compiled-in default, so without this line a missing or misnamed catalogue
    is indistinguishable from a working English build. }
  { FROM THE BINARY, NOT FROM A FILE BESIDE IT.

    This called SetDefaultLang, which only ever searches the disk. It worked and
    it was the wrong shape: NY4I chose an EMBEDDED catalogue (2026-08-26),
    because the language data is already carried inside the exe today via
    an $R on res\tr4w_<lang>.res -- written without braces, since a brace
    comment ends at the first closing brace -- and a loose file is one more
    thing to lose, forget to install, or let go stale against the binary
    beside it.

    LoadEmbeddedTranslation still prefers a file if one is present -- same
    layout SetDefaultLang searched -- so a corrected translation can be dropped
    onto an installation without a rebuild. The embedded copy is the floor.

    It reports what it did in every case, including the absent one: English is
    the compiled-in default, so a missing or misnamed catalogue is otherwise
    indistinguishable from a working English build. }
  loadedLang := LoadEmbeddedTranslation(StartupUILanguage(TR4WConfigFileName));
  if loadedLang = '' then
     begin
     logger.Info('UI language: none loaded; using the compiled-in English');
     end;

  { The string tables that cannot be initialised where they are declared. This
    has to follow the translation load and precede the main window: the window
    is built from captions these tables hold. }
  InitializeStringTables;
  uNet.InitializeNetworkColumnTitles;
  uMenu.InitializeMenuText;

  SetCharBuffer(TR4W_INI_FILENAME, SettingsFilePath('tr4w.ini'));

  (* LIGHT OR DARK WINDOWS ON macOS (issue 408). Read from the file here, like
    the language: New Contest and the setup wizard open before the settings are
    loaded. *)
  ApplyMacAppearance(StartupMacAppearance(TR4WConfigFileName));
  if DrawingDark then
     begin
     logger.Info('[Display] TR4W starts with its dark colors');
     end;

  (* AND THE ALERT COLOR (issue 528), which New Contest shows a refusal in. *)
  ApplyAlertColorToken(StartupAlertColor(TR4WConfigFileName));

  (* Before anything saves the settings. *)
  OfferToMakeSettingsWritable;

  (* THE FIRST START AFTER AN UPGRADE: OFFER TO RUN tr4wconvert (NY4I,
    2026-09-20).  The condition is two file tests -- an old tr4w.ini exists
    and settings\tr4w.json does not -- and uLegacyConversionCheck records why
    that cannot become the nagging ini detector that was removed the day
    before.

    WHERE IT SITS, AND WHY IT COULD SIT NOWHERE ELSE.

      after the ini path is known     TR4WConfigFileName is derived from it;
                                      above this line it names the wrong file
      after the translation load      the text is resourcestring, and
                                      InitializeStringTables has just run
      after the logger exists         the outcome is logged either way
      BEFORE anything writes the      LoadSettingsForStartup SAVES on its
      settings file                   no-section branch, so one step further
                                      down and the condition is already False
      before ShowNewContest           which is modal and is the first window
                                      an operator meets; two modals racing for
                                      the first start is not a sequence

    HEADLESS NEVER REACHES IT.  tSilentExport is the same guard the New
    Contest dialog below uses and for the identical reason: the golden corpus
    drives thirteen /EXPORT runs and a modal there hangs rather than fails.
    An unguarded ShowMessage has cost exactly that before. *)
  if not tSilentExport then
     begin
     OfferFirstRunConversion(CharBufferText(TR4W_INI_FILENAME),
                             TR4WConfigFileName);
     end;

  (* The MainFixedFont line that stood here built an HFONT nothing read.
    See the note in VC.pas: five of the six font handles were write-only
    once the main window became an LCL form. *)
  CreateDirectoryIfNotExist;

  (* --textfit: measure every caption against the room it has, and every control
     against the room its PARENT has, for the rest of the run.

     INSTALLED HERE, NOT AT THE END OF STARTUP.  It used to be installed just
     before RunLCLApplication -- six hundred lines below -- on the reasoning that
     forms must exist to be measured.  True, and it meant the audit could never
     see the FIRST window an operator meets: ShowNewContest is modal and runs
     from this routine, so the Open-Contest dialog opened, was answered and was
     gone long before the watcher existed.  A dialog with a panel twenty pixels
     wider than its group box therefore went unreported for as long as the audit
     had been running (NY4I, screenshot, 2026-09-01).

     Nothing needs the forms to exist at THIS moment: InstallTextFitAudit hooks
     each form as it SHOWS, and its one-shot opening walk simply finds nothing
     yet. uTextFitAudit records why none of this can be done from outside the
     process. *)
  if TextFitAuditRequested then
     begin
     InstallTextFitAudit;
     end;

{$IF tDebugMode}
  TR4W_CFG_FILENAME := 'c:\TR4W\debug.cfg';
{$ELSE}

  { THE CONTEST FILE IS THE FIRST ARGUMENT THAT IS NOT A SWITCH -- see
    uStartupArgs.ContestFileArgumentOf. Reading ParamStr(1) directly was right while a
    contest file was the only thing anyone passed, and stopped being right the
    moment --lang existed. }
  s := ContestFileArgumentOf(CommandLineStartupArgs);

  (* A NEW CONTEST HANDED OVER BY FILE > OPEN LOG (issue 228). The parent ran
    the New Contest dialog, wrote what it queued to this file and restarted
    on the new log's name. Loaded HERE into the same queue the dialog fills
    a few lines below, so ApplyNewContestChoices applies it at its usual
    place and the log is created exactly as at a first start. Deleted once
    read: it is for this start only. A file that is missing or not ours
    leaves nothing queued, so the operator is shown New Contest to fill in
    again rather than started on a log with no contest in it. *)
  if (s <> '') and NewContestHandOffFailed then
     begin
     s := '';
     end;

  if s <> '' then
  begin
    // D12: ParamStr returns a wide UnicodeString.  The old
    // Move(s[1], buf, length(s)) copied WIDE bytes into the ANSI
    // FileNameType buffer using a CHARACTER count -> "C",#0,":",#0,... ->
    // the cfg path was truncated to "C", config never loaded, and startup
    // died with "No callsign specified".  Copy the ANSI form instead.
    (* StrLCopy and UTF-8. Was lstrcpyA of WinAnsi bytes -- correct while a
      Win32 ...A call opened this path, and wrong now that FileOpen and
      TFileStream do, because FPC's file layer reads an AnsiString as
      DefaultSystemCodePage and converts to the wide API itself. *)
    SetCharBuffer(TR4W_CFG_FILENAME, s);
    goto CommandLine;
  end;

  (* NO CONTEST FILE, AND NOBODY TO ASK FOR ONE.

    ShowNewContest is MODAL. Reached headless it opens the New Contest window
    and waits forever, and because the mutex is already held every LATER
    headless run exits 3 -- so one bad invocation reads as thirteen broken
    exports rather than as the single failure it is. That is exactly how it
    presented: a corpus run reporting 0 passed, 26 failed, with twelve of the
    thirteen sets never having run at all.

    The startup line for this mode already PROMISES "no prompt will open".
    This is the line that makes the promise true. *)
  if tSilentExport then
     begin
     logger.Error('[Startup] headless run with no contest file -- refusing. ' +
                  'Pass the .cfg or the .db as an argument.');
     EarlyTrace('startup: headless with no contest file -- refusing rather '
                + 'than opening New Contest, which nobody could answer');
     Halt(EXITCODE_NO_CONTEST_FILE);
     end;

  (* THE SETUP WIZARD IS OFFERED FIRST ON A BRAND-NEW INSTALL (NY4I, 2026-11-14),
    before New Contest: a new operator should give their callsign and station
    once, here, and meet New Contest with the callsign already in it.

    THE TEST IS "NO CALLSIGN IS STORED", NOT "NO SETTINGS FILE", and nothing is
    written before the operator has answered.  The first version of this asked
    whether the file existed and set a once-only flag first: a Cancel left a
    blank tr4w.json behind, and the next start found the file and never asked
    again (NY4I, 2026-11-14).  A callsign is the real mark of a configured
    station -- New Contest will not proceed without one -- so the offer repeats
    until one exists and then stops by itself.  It is read from the file
    (StartupMainCallsign), never assigned: this runs before the settings load.

    THE COUNTRY FILE FIRST, because the callsign page fills the zone and country
    from it and startup does not resolve it until a contest has been chosen.
    Taken from the downloaded copy, else the shipped one, and loaded QUIETLY:
    when neither is there the wizard's own Station page says so and offers the
    download in its own window (NY4I, 2026-11-14: a question from outside the
    wizard "takes me out" of it).  A run from an empty directory is exactly
    that case.  If the operator leaves it undownloaded, EnsureCountryFile asks
    a few steps later, as it always has.

    A Yes that ends with a callsign stored also answers the grid question (its
    Station page asks it), so the one-off MY GRID prompt is spared.

    The wizard SAVES; it does not put anything into use.  The saved active
    profile and cluster are applied by ApplyActiveProfileToConfigAtStartup a
    little further down, exactly as on every start. *)
  if (not tSilentExport) and (not InstallCompleteOrAccepted) then
     begin
     Halt(0);
     end;

  if (WizardRequested and (not tSilentExport)) or
     SetupWizardDueAtStartup(tSilentExport,
                             StartupMainCallsign(TR4WConfigFileName) <> '') then
     begin
     if WizardRequested then
        begin
        logger.Info('[Startup] --wizard: running the setup wizard first');
        end
     else
        begin
        logger.Info('[Startup] no callsign stored: offering the setup wizard first');
        end;

     (* LOAD WHAT THE STATION ALREADY HOLDS BEFORE THE WIZARD TOUCHES IT.  The
       wizard shows the stored values (they are read from the live settings) and
       saves through SaveSettings, which writes the WHOLE settings object over
       the file's section -- so run on settings that have not been loaded yet,
       it showed an empty Station page and, on Create, would have written
       defaults over a configured station (issue 322, --wizard).  A first run
       that already holds a few settings is the same case.  The load only reads;
       the full load below reads the file again, now including what the wizard
       saved. *)
     LoadSettingsForStartup(TR4WConfigFileName, Settings, True);

     if WizardRequested or AskSetupWizardAtStartup then
        begin
        (* LoadCountryFileFrom names the file (TR4W_CTY_FILENAME) and loads it:
          the one place a country file is adopted (uCTYUpdate). *)
        wizardCtyPath := ResolveCountryFile(False, wizardCtyTier);
        logger.Info('[SetupWizard] country file: %s (%s)',
                    [wizardCtyPath, wizardCtyTier]);
        LoadCountryFileFrom(wizardCtyPath);
        RefreshStaleGtkStyles('before the setup wizard');
        (* A first run is "no callsign stored"; --wizard on a configured
          station is not one (issues 436 and 440). *)
        RunSetupWizardAtStartup(StartupMainCallsign(TR4WConfigFileName) = '');
        if StartupMainCallsign(TR4WConfigFileName) <> '' then
           begin
           MarkGridPromptShown;
           end;
        end;
     end;

  begin
    ShowNewContest;
    if TR4W_CFG_FILENAME[0] = '_' then Exit;
  end;
{$IFEND}

  CommandLine:

  { FULLY QUALIFY THE CONTEST .cfg PATH -- EVERY WRITER DEPENDS ON IT.

    TR4W_CFG_FILENAME is ParamStr(1) VERBATIM, so `tr4w.exe uitest.cfg` leaves
    it RELATIVE. Every READER is fine: the config parser opens it with the
    ordinary file API, which resolves a relative name against the CURRENT
    DIRECTORY. Every WRITER is not. WritePrivateProfileString does NOT use the
    current directory -- given a name that is not fully qualified it looks in
    the WINDOWS directory, and creating a file there is denied.

    Measured 2026-08-26, CWD tr4w/target:
       relative name -> returns False, GetLastError=5 (ACCESS_DENIED), no file
       absolute path -> returns True, file written

    So the function-key memories an operator edited in Alt-P went nowhere and
    were gone on restart (NY4I: "they are supposed to still be written to the
    contest CFG file ... hence they are not restored"), and COLUMN WIDTH in
    MainUnit failed exactly the same way. ONE CAUSE, TWO SYMPTOMS -- which is
    why it is fixed HERE, where the path enters the program, and not at either
    call site. Any future .cfg writer inherits the fix.

    It is silent at both ends: the API reports failure through a BOOL that
    both call sites discarded, and a read-back still succeeds because the
    reader resolves the relative name differently. }
  if TR4W_CFG_FILENAME[0] <> #0 then
     begin
     s := ExpandFileName(CharBufferText(TR4W_CFG_FILENAME));

     // Room for the terminator: FileNameType is MAX_PATH bytes. A path too
     // long to hold is left as it was rather than truncated into a different
     // file -- and said so, because silence is the defect being fixed.
     if Length(s) < SizeOf(FileNameType) then
        begin
        (* StrLCopy and UTF-8. Was lstrcpyA of WinAnsi bytes -- correct while a
      Win32 ...A call opened this path, and wrong now that FileOpen and
      TFileStream do, because FPC's file layer reads an AnsiString as
      DefaultSystemCodePage and converts to the wide API itself. *)
    SetCharBuffer(TR4W_CFG_FILENAME, s);
        end
     else
        begin
        logger.Warn('Contest .cfg path is too long to fully qualify (%d bytes); ' +
                    'settings written back to it will not be saved: %s',
                    [Length(s), s]);
        end;

     // WHICH .cfg AM I ACTUALLY EDITING -- the question this defect turned
     // on, and nothing in the log answered it.
     logger.Info('Contest configuration file: ' + CharBufferText(TR4W_CFG_FILENAME));

     (* WHAT KIND OF FILE IS IT? ASKED HERE BECAUSE THIS IS WHERE THE NAME
       ENTERS THE PROGRAM -- the New Contest dialog and ParamStr(1) both land
       in TR4W_CFG_FILENAME, and the fully-qualifying block above is already
       here for exactly that reason. One check covers both doors.

       WITHOUT IT THE PROGRAM DIED WITH NOTHING ON SCREEN. Anything that is
       not a text config reached the line parser, which raises a modal warning
       BEFORE THE MAIN WINDOW EXISTS -- so a .db looked like a hang ("The
       program does not show the UI but is still running") and a .png
       "appeared to die quietly" (NY4I, 2026-09-02). In neither case was the
       operator told what was wrong with the file they had just picked.

       WE STOP FOR TWO KINDS AND ONLY TWO. A foreign database and an
       unrecognised binary are both definitely-wrong answers to "which contest
       do you want", and there is nothing sensible to do but say so and stop.

       A MISSING FILE DELIBERATELY KEEPS TODAY'S BEHAVIOUR. It is not an
       operator mistake in the same way -- SaveNewContest writes a .cfg that
       does not exist until the moment it does, and a headless /EXPORT is
       scripted against paths this program does not own. Turning that into a
       hard stop would be a change of behaviour smuggled in with a bug fix, so
       it is logged and left alone.

       HALT(1), NOT HALT. This is a failed start, and a script that runs
       /EXPORT over a directory should be able to tell that from a clean one. *)
     case ClassifyContestFile(CharBufferText(TR4W_CFG_FILENAME)) of
        cfkForeignDatabase:
           begin
           logger.Error('Contest file is a database created by another ' +
                        'program: %s', [CharBufferText(TR4W_CFG_FILENAME)]);
           ShowMessage(SysUtils.Format(SContestFileForeignDatabase,
                                       [CharBufferText(TR4W_CFG_FILENAME)]));
           Halt(1);
           end;

        cfkUnrecognised:
           begin
           logger.Error('Contest file is neither a TR4W log database nor a ' +
                        'text configuration file: %s',
                        [CharBufferText(TR4W_CFG_FILENAME)]);
           ShowMessage(SysUtils.Format(SContestFileNotRecognised,
                                       [CharBufferText(TR4W_CFG_FILENAME)]));
           Halt(1);
           end;

        cfkMissing:
           begin
           (* INTERACTIVELY this is recoverable -- the operator gets a default
             configuration and can fix it on screen.

             HEADLESS IT IS NOT. The caller NAMED a file; if it cannot be read,
             every artifact produced from here is built from defaults over an
             empty log, and it is written to the paths the caller expected.
             The corpus would then compare real bytes against those, and report
             a content difference -- which sends the reader looking for a
             scoring or export regression that does not exist. Fail where the
             cause is. *)
           (* UNLESS A NEW CONTEST WAS HANDED OVER (issue 390): then the
             missing file is the log about to be created. *)
           if tSilentExport and (not HasNewContestChoices) then
              begin
              logger.Error('Contest file does not exist or cannot be read, ' +
                           'and this is a headless run: %s',
                           [CharBufferText(TR4W_CFG_FILENAME)]);
              Halt(EXITCODE_NO_CONTEST_FILE);
              end;

           logger.Warn('Contest file does not exist or cannot be read; ' +
                       'continuing with defaults: %s',
                       [CharBufferText(TR4W_CFG_FILENAME)]);
           end;
     end;
     end;



  InitializeStrings;

  (* THE GDI BRUSH-PER-COLOUR LOOP WAS DELETED HERE (2026-09-08), because
    NOTHING EVER READ tr4wBrushArray.

    It built one HBRUSH for every entry in tr4wColors with CreateBrushIndirect
    and stored them in a VC global. Measured across src and tr4w.lpr, that
    array has exactly three mentions: this assignment, its declaration in
    VC.pas, and a COMMENTED-OUT line in uMainForm.pas whose own text explains
    why -- "A form paints" itself now. The brushes were handed to Win32
    WM_ERASEBKGND handlers that no longer exist.

    So this is the same finding as the note a few lines above about fonts:
    five of the six font handles became write-only when the main window became
    an LCL form. These are the brushes' version of it, and they also leaked --
    nothing ever called DeleteObject on them.

    TempColor survives; it is used by the loop that follows. *)

  (* THE OS VERSION, AND AFTER 2026-09-08 IT IS READ BY ALMOST NOTHING.

    This said "only two live consumers remain: DLPortIO's FRunningWinNT ...
    and BeepUnit's 9x test". DLPORTIO.PAS IS DELETED -- superseded by the
    inpout32 rewrite in uIO, in no project file, referenced by nothing -- so
    ONE consumer is left, and it is BeepUnit's `WindowsOSversion =
    VER_PLATFORM_WIN32_WINDOWS`, which that unit's own comment records as
    FALSE ON EVERY SUPPORTED WINDOWS.

    So GetVersionEx now feeds a dead branch and a log line. Deleting it
    outright is plausible and is deliberately NOT done here: the log line is
    genuinely useful in a bug report, and removing the block is a separate
    change from removing the unit that motivated this note.  The record is
    logged verbatim further down.  All Windows, so the block is gated rather than ported --
    off Windows WindowsOSversion stays 0, which makes both tests False, which
    is the answer they should give. *)
{$IFDEF WINDOWS}
  tr4w_osverinfo.dwOSVersionInfoSize := SizeOf(OSVERSIONINFO);
  Windows.GetVersionEx(tr4w_osverinfo);

  WindowsOSversion := tr4w_osverinfo.dwPlatformId;
{$ENDIF}

  (* ny4i Issue 126.  Five shift presses in a row switch Sticky Keys on, and a
    contest operator produces that inside a minute.  The save/restore pair now
    lives in uStickyKeys with its own private state -- see that unit for the
    two defects the split into two subsystems had already caused. *)
  SuspendStickyKeys;
  (* ONE COLOUR-DEPTH PROBE, and it is not this one.

    This read the depth off the MAIN WINDOW'S device context. uSystemWatch
    already has RefreshColourDepth, which reads it off the SCREEN (GetDC(0)),
    is gated {$IFDEF WINDOWS} inside so callers need no conditional, and is
    what runs when the display changes -- so the value was being maintained in
    two places by two different means, and only one of them had ever been
    revisited.

    Asking the screen is also the more correct question: the answer is a
    property of the display, not of any particular window, and this ran before
    the main window was fully up. *)
  RefreshColourDepth;

  SetUpFileNames;



  LoadTR4WPOSFILE;


  // Offers to download CTY.DAT when it is missing or unreadable, rather than
  // halting on a file the operator has no easy way to obtain. See the
  // function for why the fetch is synchronous here.
  if not EnsureCountryFile then
  begin
    // /EXPORT's, /RESCORE's and /IMPORT's convention: 2 for an operation
    // that failed. A headless job has no operator who could have declined
    // the download, so the exit code has to say why on its own -- see
    // EnsureCountryFile's tSilentExport branch, which is the only way this
    // is reached with tSilentExport set. An interactive run (an operator
    // who saw the prompt and declined, or whose download failed) keeps the
    // bare halt it always had.
    if tSilentExport then
    begin
      Halt(2);
    end;
    halt;
  end;

  SetConfigurationDefaultValues;

  {Temporary - Feb 2010}


  (* THE SETTINGS OBJECT, BEFORE ANYTHING READS IT.

    NY4I, 2026-09-10: "Old settings are migrated once and never used again."
    So this is not a fallback consulted at every start.  The `settings` section
    is read when it is there, which is every start after the first; when it is
    absent the legacy `commands` keys seed it ONCE and it is written, and from
    then on those keys are dead.

    It sits above ReadInConfigFile deliberately.  Nothing here depends on the
    ini, and putting it first means a reader of a migrated setting cannot run
    before the object holding it exists. *)
  (* SAY WHICH CONFIGURATION SOURCES EXIST, BEFORE READING ANY OF THEM.

    NY4I, 2026-09-11: a first-time operator points TR4W at an existing .CFG,
    and the log should say plainly that it is converting an old configuration
    rather than leaving them to infer it. Most stations have few enough
    entries that naming each converted value is affordable, and on the NEXT
    run it is what lets him confirm the import did not happen twice.

    INFO, NOT DEBUG. A support log is normally gathered at info, and "was this
    a conversion run?" is the first question asked of one. *)
  (* SUBSCRIBE BEFORE ANY SETTING IS READ.

    The ckList commands that left CFGCA are tokens now, and the ordinal the
    contest engine reads is assigned WHEN THE TOKEN IS SET -- which is exactly
    when the row was applied. That has to be live for the settings file, the
    ini and the contest .cfg, all of which are read below. CONTEST carries the
    heaviest of them: its effect calls FoundContest, which chooses the
    exchange, the multipliers and the scoring for the whole contest.

    The repaint effects stay gated until InstallSettingsEffects far below. *)
  InstallTokenEffects;

  ReportConfigurationSources;
  ReportWrlApiOverride;

  (* THE LEGACY IMPORT IS A CONVERSION AND /EXPORT DOES NOT CONVERT.

    Passing the station's stored commands onto the settings object here is the
    same act ApplyStoredCommands performs below, and it is skipped under
    /EXPORT for the same measured reason: an export must be configured the way
    the LOG is, not the way the station is today.

    THE CORPUS CAUGHT THIS WITHIN THE HOUR, which is what it is for. The IARU
    sent exchange is reconstructed from station state at export time, so the
    fixture's MY STATE = FL displaced its MY ITU ZONE = 8 and both artifacts
    exported "59 FL" against a frozen D7 reference of "59 8" -- 22/2 instead of
    24/0. *)
  if not LoadSettingsForStartup(TR4WConfigFileName, Settings,
                                not tSilentExport) then
     begin
     SaveSettings(TR4WConfigFileName, Settings);
     logger.Info('[Convert] settings\tr4w.json had no settings section -- ' +
                 'seeded once from the legacy keys and saved');
     end
  else
     begin
     logger.Info('[Convert] settings\tr4w.json already holds a settings ' +
                 'section -- it is the source of record');
     end;

  (* TWO HOMES BECOME ONE -- 2026-09-19.

    The load above imported the legacy `commands` bucket onto the properties
    and then let the settings section win where it had a value. This deletes
    what was consumed, so the bucket stops being a second home that
    ApplyStoredCommands can re-apply over the top.

    NOT UNDER /EXPORT. A headless export has no business editing an operator's
    settings file, which is the same rule that keeps ApplyStoredCommands and
    the radio library out of that path. The import still happened, so the
    export sees the same values; only the write is skipped. *)
  if not tSilentExport then
     begin
     convertedHomes := CollapseLegacySettingHomes(TR4WConfigFileName, Settings);
     if convertedHomes > 0 then
        begin
        logger.Info('[Convert] %d setting(s) had a second home in the legacy ' +
                    'commands section -- imported and removed, settings\tr4w.json ' +
                    'is now the only home', [convertedHomes]);
        end;
     end
  else
     begin
     (* COMPUTER ID, AND ONLY COMPUTER ID, UNDER /EXPORT.

       The bucket is not imported above, so on a station that has not been
       collapsed yet this is the only way the id reaches the settings object.
       PostUnit compares each QSO's stored cecomputerid against it to decide
       the Cabrillo TRANSMITTER DIGIT (postunit.pas:3038) -- 2632 lines in the
       Winter Field Day set alone -- and it is the station's own identity
       rather than a property of the log being exported, so today's value is
       the correct one.

       ONE NAMED COMMAND, WITH ITS REASON AT THE CALL SITE. Do not turn this
       into a loop: that is ApplyStoredCommands, and it is skipped here
       deliberately. *)
     storedComputerId := StoredLegacyCommand(TR4WConfigFileName, 'COMPUTER ID');
     if storedComputerId <> '' then
        begin
        if Settings.TrySetByCommand('COMPUTER ID', storedComputerId) then
           begin
           logger.Info('[Startup] COMPUTER ID = %s applied from the legacy ' +
                       'commands section for this export', [storedComputerId]);
           end
        else
           begin
           logger.Warn('[Startup] the stored COMPUTER ID "%s" was refused',
                       [storedComputerId]);
           end;
        end;
     end;

  (* ~~ReadInConfigFile(cfgINI)~~ -- REMOVED 2026-09-19.

    NY4I: "calling ReadInConfigFile(cfgINI) that does nothing is pointless and
    should be removed."

    THE LEGACY tr4w.ini IS THE CONVERTER'S INPUT NOW, and only that. It is
    read by tr4w\tools\tr4wconvert (--ini <path>) and by the one-time seeders
    that still exist for the stores; startup does not open it. Station
    settings come from settings\tr4w.json, which the load above has already
    asserted as the source of record -- and a file that is read but cannot
    change anything is the shape this tree keeps paying for.

    WHAT THE READ STILL DID, MEASURED RATHER THAN ASSUMED (2026-09-19, the
    5.0.11 binary against a scratch install): CheckCommand is called with
    aApplyJSONOwned = False for anything that is not the contest .cfg, so a
    settings-owned command in the ini was ALREADY accepted-and-inert. What
    remained was the pattern families, the four command ACTIONS, and the
    ctPassword/case second pass -- and that last one wrote straight onto the
    settings object, so `HAMSCORE USERNAME=MixedCaseUser` in an ini really did
    reach Settings on every start. That is the one behaviour this removes, and
    it is the behaviour NY4I is removing on purpose: the ini is converted
    once, by the converter, not re-applied at every launch.

    NO DETECTOR HERE. An in-program "you still have an ini" check was written
    and withdrawn the same day -- NY4I: "it frankly kept getting in the way
    and causing confusion". Telling the operator to run the conversion once
    belongs to SETUP. ReportConfigurationSources already names the file as
    present or absent, which is one information line in a log, not a prompt. *)

  ReadInConfigFile(cfgCFG);          //n4af 4.31.5

  (* WHAT THE NEW CONTEST DIALOG CHOSE -- APPLIED HERE, WHERE ITS .cfg WAS READ.

    The dialog used to write a .cfg and this line's neighbour read it, so the
    contest's values landed after the station's and won. With the file gone
    they were applied at dialog time instead, BEFORE LoadSettingsForStartup
    above -- which then put the station's values back: an empty MY CALL on a
    fresh station ("No callsign specified!!"), and the station's own call
    replacing a club call on a configured one. CONTEST never set the contest
    up either, because InstallTokenEffects had not run yet.

    HERE, every one of those holds: after the station load, with the effects
    subscribed, after ReadInConfigFile(cfgCFG) has reset the contest tracker,
    and before ReportContestDatabaseState and LogStoreApplyContestConfig
    create the log and capture these values into it.

    A no-op unless the dialog created a contest this run -- opening an
    existing one, a file on the command line and every headless mode queue
    nothing. See uNewContestCommands. *)
  ApplyNewContestChoices(TR4WConfigFileName);

  ReadInConfigFile(cfgCommMes);      //common messages gets precedence - n4af

  (* WHETHER THE CONTEST DATABASE ALREADY EXISTS, asked HERE and not later.

    The .cfg has just been read, so TR4W_LOG_FILENAME is finally known and the
    database path can be derived -- and this must come BEFORE
    LogStoreApplyContestConfig, which opens the database and would create it,
    making the answer always yes. *)
  ReportContestDatabaseState;

  (* THE LOG'S OWN CONTEST CONFIGURATION WINS -- phase E2.

     NY4I: "when done, the .cfg file should not be necessary."

     AFTER the files above, so it overrides them, and that ordering is the whole
     point: a contest .cfg is read once, when the log is created, and captured
     into the log. From then on the LOG says what the contest is. An operator
     who deletes the .cfg, or opens the log on another machine, gets the same
     contest.

     WHY THIS IS NOT THE MISTAKE ApplyStoredCommands MAKES. That one applies
     TODAY'S STATION SETTINGS over the log's own .cfg, which is why it is
     skipped under /EXPORT -- measured, it took the corpus from 21/1/4 to
     8/14/4. This applies the LOG'S OWN captured settings, which for a log
     created by this build are the .cfg's own values. On a log whose .cfg has
     not changed it is a no-op, and the corpus says so: 24/0/2 either way.

     NOT SKIPPED UNDER /EXPORT, deliberately and unlike ApplyStoredCommands. A
     headless export of a log should be configured the way that log is
     configured; that is the entire reason this exists. *)
  logger.Info('[Startup] the log applied %d contest setting(s)',
              [LogStoreApplyContestConfig]);
  StopIfTheLogDidNotOpen;

  (* NOW the configuration is complete, so now it is checked.

     This lived inside ReadInConfigFile(cfgCFG) and halted there -- before the
     common messages and before the log's own settings. A log whose .cfg has
     been emptied, which is the end state this work is for, died with "No
     callsign specified" while the callsign sat in the log. *)
  if not ConfigurationOkay then
     begin
     halt;
     end;

  // The radio library (settings\tr4w.json) is the FORMAT OF RECORD for radio
  // settings, so it gets the last word -- after every config file above, and
  // before anything reads a [Radio] key.  Without this the ini wins simply by
  // being read here, and a hand-edit of RADIO ONE CONTROL PORT silently
  // overrides the profile the operator chose in Preferences (NY4I found
  // exactly that on 2026-08-06).
  //
  // Radios are NOT touched here: they do not exist yet, and the ordinary
  // CheckAndInitializePorts path below connects them with these values.
  //
  // A failure is reported and then ignored: an unusable library must not stop
  // TR4W starting, and the legacy keys are still a working configuration.
  // Skipped entirely under batch /EXPORT: automated testing must not touch
  // the operator's live settings, and the export halts before the radios are
  // ever used, so the [Radio] keys are irrelevant to its output anyway.
  (* ~~ApplyStoredCommand('COMPUTER ID')~~ -- DELETED 2026-09-19, and it was
    the precedence defect in miniature.

    It read the LEGACY `commands` bucket for a name the settings object owns
    and applied it here, after the settings section had loaded -- so the second
    home won for the one command an operator can see it on. Clearing the id in
    Preferences deleted the bucket entry, this line then found nothing, and the
    settings section still held the old letter.

    NOTHING IS LOST, AND BOTH PATHS ARE NOW ABOVE. An interactive start imports
    the whole bucket in LoadSettingsForStartup and then collapses it; a
    headless /EXPORT imports that ONE command by name, for the reason written
    beside it. Either way COMPUTER ID is in force well before the log is
    opened, and no corpus .cfg sets the command, so the .cfg read between there
    and here cannot disturb it. The corpus is the check. *)

  if (not tSilentExport) and
     (not ApplyActiveProfileToConfigAtStartup(tRadioLibraryError)) then
     begin
     logger.Warn('[Startup] the radio library was not applied: %s', [tRadioLibraryError]);
     end;

  // Issue #1012: the S&P F1 caption is derived from DE ENABLE, whose value is
  // only known after the config files above are read.  Recompute it now so
  // DE ENABLE = FALSE shows "Call" instead of the default "DE+Call".
  UpdateSAndPF1Caption;

  (* THE WSJT-X SERVER IS CREATED UNCONDITIONALLY and STARTED below only when
    WSJT-X ENABLED is on (2026-11-25). It was created only when the setting was
    already on, so turning it on in Preferences or the setup wizard needed a
    restart -- hidden while the setting defaulted TRUE, and the normal case
    once every WSJT-X option became off by default (NY4I). Creating it binds
    no socket; Start does. uSettingsEffects starts and stops this object. *)
  wsjtx := TWSJTXServer.Create;

  // The TCI server.  Created unconditionally and STARTED only if enabled,
  // like the WSJT-X server above.  A live object with Start/Stop is what
  // makes the Preferences check box able to take effect without a restart.
  TCIServer := TTCIServer.Create;
  logger.debug('[tr4w] SpotCollectorEnabled = %s',
               [BooleanToStr(Settings.SpotCollector.Enabled)]);
  if Settings.SpotCollector.Enabled then
     StartDXLabPathfinder;
  (* THE CALLER SAYS NOTHING ABOUT LOGGER TYPES (NY4I, 2026-09-13). The
    factory reads the setting and returns quietly when no logger is chosen,
    which is the same shape as the radio: the subsystem owns its taxonomy. *)
  StartExternalLoggerFromSettings;
  // Issue #783 -- start the HamScore RTC uploader if HAMSCORE ENABLE = TRUE.
  // No-op if disabled or password is empty.
  HamScoreInit;
  (* THE SINKS OF THE QSO DISPATCHER (2026-10-24): UDP, external logger,
    HamScore. After the last two exist, though the sinks only look at them
    when a message arrives. *)
  InstallQsoSinks;
  UpdateDebugLogLevel;
  //logger.debug('**************** Program Startup ************************');
  logger.info('DecimalSeparator = ' + FormatSettings.DecimalSeparator);
  // INFO, NOT DEBUG. These three identify the software in the log, and a
  // support log is normally gathered at info -- so the first question asked of
  // any crash report, "which version is this?", was answered only for people
  // already running at debug. The ENVIRONMENT versions beside them (HamLib,
  // Windows) were already info, which made the omission easy to miss.
  { COUNTED, because zero is what this defect looked like -- and it looked
    like nothing at all.  An empty registry does not fail; it just makes
    every command in tr4w.json unclassifiable, so they all land in 'other'.

    HERE AND NOT BESIDE DeclareAllSettings, which runs far earlier: the file
    appender is not attached until this point, so a line logged up there goes
    nowhere.  The comment by the batch-mode flag says exactly that, and I
    logged it up there anyway and got silence. }

  logger.Info('[Startup] settings registry: %d declared', [Length(AllSettings)]);
  logger.info('Current program version = %s',[TR4W_CURRENTVERSION]);
  logger.info('Current TR4W Server version = %s',[TR4WSERVER_CURRENTVERSION]);
  logger.info('Current log version = %s',[LOGVERSION]);
  // THE FILE, NOT THE VERSION, AND DELIBERATELY WITHOUT LOADING IT.
  //
  // This called GetHamLibVersion, which loaded libhamlib-4.dll on every start
  // -- on stations with no HamLib radio, which is nearly all of them. Worse,
  // the version it printed could not be obtained at all in the case that
  // actually needed diagnosing: a wrong-architecture DLL kills the process in
  // the LOADER, before this line or any other runs, leaving an empty log.
  //
  // DescribeHamLibDll reads the PE header off disk instead, so the path and
  // architecture reach tr4w.log whether or not the library is usable, and the
  // version is logged by the driver when a HamLib radio is actually opened.
  logger.info('HamLib DLL = %s',[DescribeHamLibDll]);
  // INFO, not DEBUG: this is the first thing anyone asks a tester for, and at
  // DEBUG it is absent from exactly the logs that get sent in. HamLib version on
  // the line above is info for the same reason.
  //
  // The raw numbers are printed alongside the friendly name on purpose. They come
  // from the supportedOS block in W11.manifest; without it Windows reports 6.2
  // (Windows 8) to an unmanifested program forever, so "raw: 10.0" is also a
  // check that the manifest is intact.
  (* tr4w_osverinfo IS FILLED INSIDE A {$IFDEF WINDOWS} and was READ OUTSIDE
    one -- which compiled on Windows and on nothing else. Gated to match its
    source. Off Windows the RTL's own strings are the useful answer. *)
{$IFDEF WINDOWS}
  logger.info('Windows version = %s %s (raw: %d.%d Build %d)',[GetOSInfo, GetWindowsBuildDetail, tr4w_osverinfo.dwMajorVersion, tr4w_osverinfo.dwMinorVersion, tr4w_osverinfo.dwBuildNumber]);
{$ELSE}
  logger.info('OS = %s %s', [{$I %FPCTARGETOS%}, {$I %FPCTARGETCPU%}]);
{$ENDIF}
  if Settings.Contest.RfoblMode then       // n4af 4.42.6
     ctyLoadInRFOblList;



  if Settings.Contest.R150SMode then
  begin
    ctyLoadInR150SList;
    TempString := 'MY CALL';
    CheckCommand(TempString, Settings.My.Call);
  end;

{$IF SCPDEBUG}
  scpLoadInDateBase('trmaster.dta');
{$IFEND}

  (* The contest's remaining-countries filter -- M11 S4. *)
  mo.FillVisibleBytes(ActiveContest(Contest));
  ws := ws + 12;

  tSetupExchangeNumbers;

  if (Settings.Bands.HfEnabled = False) and (Settings.Bands.VhfEnabled = True) then
     begin
     ActiveBand := Band6;
     Settings.BandMap.DisplayGhz := True;    // n4af 4.42.8
     end;
  if Settings.Bands.HfEnabled then
     begin
     Settings.BandMap.DisplayGhz := False;    // n4af 4.42.8
     end;

  SetWindowSize;
  CreateFonts;

  (* THE WINDOW CLASS IS NOT REGISTERED ANY MORE, BECAUSE NOTHING INSTANTIATES
    IT. This filled tr4w_WinClass -- icon, cursor, background brush and
    lpfnWndProc := @WindowProc -- and called RegisterClass below.

    A registered class does nothing on its own; it matters only to a
    CreateWindowEx that names it. The one call that did is commented out in
    MainUnit ("Was: CreateWindowExW($00010100, tr4w_ClassName, ...)"): the main
    window is an LCL form, and WindowProc reaches it through the GWL_WNDPROC
    subclass in uMainForm, never through this class. The icon and brush set
    here were never painted by anything.

    tr4w_ClassName survives and is still used -- as the MUTEX NAME for the
    single-instance check, which is a string and not a window class. *)

  //tr4w_main_menu := LoadMenu(hInstance, 'T');
  (* NO HMENU IS BUILT HERE ANY MORE. The main window builds its own menu,
    as a TMainMenu from the same T_MENU_ARRAY -- see
    uMenu.BuildTR4WMainMenu and CreateTR4WMainForm. *)

{$IFDEF AUTOSPOT}
   ShowMessage(TC_AUTOSPOTENABLEDTESTMODEONLY); // Hard on relays - be careful
{$ENDIF}
  (* ONE Pascal table, not the 'T' resource -- and not the ELEVEN copies of it
    that had drifted apart across the language .RES files (see
    docs\ACCELERATOR_AUDIT.md). That table is still the one source for both
    the binding and the menu caption; what has gone is the copy handed to
    Windows. *)
  (* THE WIN32 ACCELERATOR TABLE WAS BUILT HERE AND NEVER USED. An HACCEL is
    applied by TranslateAccelerator and nothing else, and the message loop that
    called it went when the program moved to Application.Run -- so this
    allocated a Win32 resource, checked it, and dropped it. Keystrokes reach
    commands through uAppInputHooks, reading the same ACCELERATORS table. *)


  (* AGAIN, NOW THAT EVERYTHING IS READ: the zone is worked out from the callsign
    after the contest is set up, and a value the log would be held to must be the
    one it was opened with (issue 592). *)
  RecordOpenLogExchange;

  (* SUBSCRIBE TO SETTING CHANGES -- what crP used to do, in one place.

    AFTER every config read above and BEFORE the windows exist, and both halves
    of that are deliberate.  After, because the loads assign hundreds of values
    and each would otherwise raise a change nobody asked to see.  Before,
    because from here on a setting can be changed by a menu, by Preferences or
    by a multi-op peer, and all three must repaint -- which is exactly what the
    hook index could not do, since it only ever fired when CheckCommand applied
    a row. *)
  InstallSettingsEffects;

  (* THE CONTEST STATES WHICH FIELDS ITS RECEIVED EXCHANGE CARRIES (M11 S9a)
    -- it was LOGDUPE.SetUpExchangeInformation, a `case` over the session's
    exchange shape. Once, here, as before: a peer's run-time CONTEST line
    does not re-ask it (plan F19). *)
  ExchangeInformation := ContestReceivedExchangeFields(ActiveContest(Contest));
  SetColumnsWidth;
  CreateMainWindow;

  (* The totals grid and the two need strips. These were CreateMultsWindows and
    CreateQSONeedWindows, which BUILT sixty-seven Win32 STATICs; the panels are
    designed in uMainForm.lfm now, so the work here is to find them and to say
    which rows this contest uses. *)
  BindMainGrids;
  PositionMainGrids;
  ConfigureNeedRows(Settings.Qso.ByMode, Settings.Mult.ByMode);

  SetUpGlobalsAndInitialize;

  // Golden-master automation: launched as  tr4w.exe "<contest>.CFG" /EXPORT
  // the config + log + mults are loaded now, so run the SAME export procs the
  // File->Export menu uses (identical output, incl. the -D12 banner) and exit
  // BEFORE the GUI message loop + radio/network init.  ExportToADIF and
  // CreateCabrilloFile each derive their own filename and, called directly,
  // pop no dialog.  (Contests that show a startup dialog -- e.g. IARU call
  // history -- must be excluded by the driver, since that would block batch.)
  (* /RESCORE -- REWALK THE LOG AND RECOMPUTE EVERY QSO'S SCORING, THEN EXIT.

     It exists to make the rescore TESTABLE. Its only callers are interactive --
     a menu action, an ADIF import, saving an edited QSO -- so nothing in the
     three suites ever ran it, and B5 rewrote it completely: it used to
     memory-map the .TRW PAGE_READWRITE and mutate records where they lay.

     A rescore must be IDEMPOTENT. Running it twice in a row has to leave the
     log identical the second time, because the second pass recomputes the same
     values from the same QSOs. That is a property the memory map had for free
     and the row version has to earn, and it is exactly what exercises the
     read-modify-write loop: read every row, recompute, write back only what
     changed. tr4w/test/corpus/test-rescore.sh asserts it. *)
  if UnicodeSameText(PositionalArgument(2), '/RESCORE') then
     begin
     (* ~~/NOFACTORY~~ IS GONE (2026-09-29). It rescored through the legacy
        `case` so the two paths could be diffed, and it could only work while
        both existed. The legacy side is frozen per corpus set now --
        tr4w/test/corpus/freeze-rescore-baseline.sh, compared by
        test-contest-factory.sh -- so the gate outlives the path it measured. *)
     EarlyTrace('[Rescore] recomputing scoring for every QSO');
     rescored := tUpdateLog(actRescore);

     (* DID IT ACTUALLY WORK?  THIS USED TO HALT(0) UNCONDITIONALLY.

       A rescore that met a damaged, read-only or full log disabled the store
       partway through and this still exited zero -- a batch caller was told
       the log had been
       rescored when some or none of it had.  That is the same silent-success
       shape LogStoreAppendQSO was fixed for.

       tUpdateLog answers for the pass (a locked log fails it and stays usable)
       and LogStoreIsUsable for the store.  2 for failure, matching
       /IMPORTLOG's documented convention --
       0 converted, 1 misused, 2 the operation failed. *)
     if (not rescored) or (not LogStoreIsUsable) then
        begin
        EarlyTrace('[Rescore] FAILED -- the log is NOT rescored. See tr4w.log.');
        Halt(2);
        end;

     EarlyTrace('[Rescore] done');
     Halt(0);
     end;

  (* /IMPORT <file.adi> -- THE CONVERSION PATH FOR AN EXISTING LOG.

     NY4I, 2026-09-12: *"it would be much easier to have the D7 version of TR4W
     just export the contest then have the new program user import the adif
     file. That would handle the conversion case ... plus it allows us to
     validate our import works properly."*

     A D7 ADIF carries what was SENT, as STX_STRING. A binary .TRW does not,
     which is why the exporter has to reconstruct the sent exchange from the
     current settings and why an export is not reproducible from the log alone.
     So this is not merely an easier conversion route -- it is the one that
     brings the missing field in as DATA.

     HEADLESS, so the corpus can import its own frozen references and prove the
     import path against them. That is the check nothing has today: every ADIF
     test in the suite parses a string, and none of them puts a record in a
     log. *)
  importFile := ImportFileOf(CommandLineStartupArgs);
  if importFile <> '' then
     begin
     EarlyTrace('[Import] importing ' + importFile);
     (* ALL OR NOTHING, AND THE EXIT CODE SAYS WHICH (NY4I, 2026-10-14).
       This used to Halt(0) whatever happened, so a script was told the file
       was imported when part of it, or none of it, was. The report is the
       sentence the operator's dialog carries; it is in tr4w.log as well.
       2 for failure, /IMPORTLOG's and /RESCORE's convention. *)
     if not ImportFromADIF(importFile, importReport) then
        begin
        EarlyTrace('[Import] FAILED: ' + importReport);
        Halt(2);
        end;
     EarlyTrace('[Import] done: ' + importReport);
     Halt(0);
     end;

  (* /MATRIX <out-file> <contest id> -- THE CONTEST MATRIX (milestone M0; the
     contest is named by its id since Q108 S3).

     HERE, BESIDE /EXPORT, for /EXPORT's reason: the .cfg has been read, the
     contest set up and the log opened, by the same path an operator's start
     takes. It captures that contest's set-up, scoring and export and halts.
     See uContestMatrix and tr4w/test/contest-matrix. *)
  if UnicodeSameText(PositionalArgument(2), '/MATRIX') then
     begin
     Halt(RunContestMatrix(PositionalArgument(3), PositionalArgument(4)));
     end;

  (* <log> /ENTERQSO <call> <exchange> <band> <mode> -- ONE CONTACT, ENTERED AS ENTER
    DOES (issue 390): the per-contest export test types into the two entry
    strings and calls MainUnit.TryLogContact, which parses, scores, commits
    and publishes. Exit 0 saved; 6 refused or not saved, with the reason in
    tr4w.log. The export is a second run, so it reads the log from disk. *)
  if UnicodeSameText(PositionalArgument(2), '/ENTERQSO') then
     begin
     (* AS STARTUP DOES BELOW, before the first entry: it also gives the
       record its contest. Without it the contact carries no contest and the
       append stamps the log with that. *)
     ClearContestExchange(ReceivedData);
     if not SetEntryBandAndMode(PositionalArgument(5), PositionalArgument(6)) then
        begin
        logger.Error('[EnterQSO] not a band and a mode: "%s" "%s"',
                     [PositionalArgument(5), PositionalArgument(6)]);
        Halt(EXITCODE_ENTRY_REFUSED);
        end;
     CallWindowString := ShortString(PositionalArgument(3));
     ExchangeWindowString := ShortString(PositionalArgument(4));
     if TryLogContact then
        begin
        EarlyTrace('[EnterQSO] saved ' + PositionalArgument(3));
        Halt(0);
        end;
     logger.Error('[EnterQSO] not logged: call "%s" exchange "%s" -- %s',
                  [PositionalArgument(3), PositionalArgument(4),
                   string(ExchangeErrorMessage)]);
     EarlyTrace('[EnterQSO] refused: ' + string(ExchangeErrorMessage));
     Halt(EXITCODE_ENTRY_REFUSED);
     end;

  if UnicodeSameText(PositionalArgument(2), '/EXPORT') then
     begin
     (* /EXPORTDB AND /EXPORTTRW ARE BOTH GONE -- 2026-09-24, NY4I.

        They were step B3's equivalence gate: the exporters do not know which
        store they are reading, only uLogSource did, so the corpus could run
        the SAME export twice over the SAME thirteen logs against the SAME
        frozen D7 references. Two independent readers agreeing on 26 byte-exact
        artifacts was the proof that the database could replace the binary log.
        It did, at B4, and B5 deleted the binary write path.

        /EXPORTTRW went first; that left /EXPORTDB re-asserting the only value
        the source variable could hold, which advertises a choice the program
        cannot make. So the variable, the type and the unreachable binary read
        path in uLogSource went too, and an export now reads the SQLite log
        because there is nothing else to read.

        THE COMPARISON CANNOT BE RESTORED BY PUTTING A SWITCH BACK: there is no
        source selection left to switch. See docs/SQLITE_MIGRATION_TASKS.md,
        phase B3, for what re-opening the question would actually cost. *)
     EarlyTrace('[Export] reading QSOs from the SQLite log ' +
                LogDatabaseFileName(CharBufferText(TR4W_LOG_FILENAME)));

     // tSilentExport was set when the logger was created -- see there for why.
     ExportToADIF;
     CreateCabrilloFile;
     (* THE EXIT CODE SAYS WHETHER THE FILES WERE WRITTEN (issue 313): 2 when
       either export could not be, /RESCORE's and /IMPORT's convention. It was
       0 whatever happened. *)
     if LastExportFailed then
        begin
        EarlyTrace('[Export] FAILED: a file could not be written. See tr4w.log.');
        Halt(2);
        end;
     Halt(0);
     end;

  // OFFER TO RETIRE tr4w.ini -- once, and only now.
  //
  // AFTER the /EXPORT Halt above, which is not a detail: the golden-master
  // corpus drives tr4w.exe headless, and a modal dialog there would hang all
  // thirteen runs rather than fail them.
  //
  // After the seeding too -- every station setting has been carried into the
  // JSON store by this point, so the question can honestly say the old file is
  // no longer read.
  (* The radio library's seed (ApplyActiveProfileToConfigAtStartup, above) is
    not only assumed here: OfferToRetireLegacyIni asks the saved file whether
    the ini's radios arrived, and does not offer while they have not (issue
    443). *)
  //
  (* AND NOT AT ALL WHEN THE OPERATOR HAS JUST DECLINED TO CONVERT.
    OfferToRetireLegacyIni asks on the strength of a settings file EXISTING,
    and after the first-run offer above is declined one does exist -- written
    by LoadSettingsForStartup, full of defaults, with nothing converted into
    it.  Its prompt would then say the settings had been moved, which is
    false, and offer to delete the operator's only copy of their 4.x
    configuration minutes after they said "not now".  That is the one way
    this pair could destroy something, so the second question waits for
    another day. *)
  if not FirstRunConversionDeclined then
     begin
     OfferToRetireLegacyIni(TR4WConfigFileName);
     end;

  if Settings.SayHi.Enable then
     DisplayNamePercentage;
  DisplayRadio(ActiveRadio);
  DisplayBandMode(ActiveBand, ActiveMode, False);
  tDisplayCQTotal;
  ClearContestExchange(ReceivedData);
  SetUpToSendOnActiveRadio;

  (* Paints the date, HH:MM and full time from one clock reading (issue 413),
    which is all the SystemTimeChanging call that stood after it did. *)
  UpdateTimeAndRateDisplays(True, True);
  DisplayRate(0);
  tDispalyMyComputerID;
  TR4WMainForm.pnlCurrentOperator.Caption := string(CurrentOperator);

  (* ntBeepInit is GONE (2026-09-08). It opened a DOS device alias for
    \Device\Beep at startup -- and on most Windows 10/11 machines that open
    FAILED, after which every warning beep silently did nothing. uAudio owns
    the sound now and needs no initialisation. *)
  OpenOtherWindows;

  (* THE MULTI-OP LINK STARTS WITH THE PROGRAM, NOT WITH A WINDOW (2026-10-27).
    After the main window and the Net menu exist, and after every headless
    Halt above, so /EXPORT and the corpus never open a socket. It connects only
    when NETWORK AUTO CONNECT is on and this station has a computer id; the Net
    menu's Connect does it by hand otherwise. *)
  NetLinkStartup;

  { THE DOMAIN LAYER'S ONE CROSSING INTO THE UI, and it has to be AFTER the
    main window is SHOWN -- not merely after the form or the elements exist.

    Its whole job is to bring the view into line with state that may already be
    set, and for four months it did nothing at all: every element accessor
    guards on ControlUsable, which requires HandleAllocated, and an LCL control
    has no handle until its form is realised.  Installed beside
    CreateTR4WMainForm, the install-time pass wrote into controls that could not
    take a value and returned quietly.

    Invisible until the WSJT-X indicator had to appear at START-UP rather than
    on the first state change -- then it showed as an empty red box painted by
    the colour sweep, with a caption nothing had been able to write (NY4I,
    2026-08-26: "the letters WSJT-X are not in the red box").

    The raw `ShowWindow(wh[mweWSJTX], SW_HIDE)` that used to sit here is gone
    with it: the indicator's visibility belongs to the bridge now, and hiding it
    behind the widget set's back left the panel's Visible True while the window
    was hidden, so the next property change made it reappear -- empty. }
  InstallStateBridge;

  tLoadKeyboardLayout;

  tCallWindowSetFocus;

  CheckNTPAtStartup;

  (* THE BACKUP DESTINATION'S COPIER (issue #98 step 2) -- its own thread, so
    a share that is down or slow never reaches the main thread. HERE, after
    every headless Halt above, so /EXPORT and the corpus never probe a share;
    and after the log is open, so its periodic backup can be named and, if the
    destination missed it, copied now rather than at the next QSO. *)
  BackupCopyStart(BackupDir, LogStorePeriodicBackupPath(BackupDir));

  (* THE PERIODIC BACKUP'S WORKER MAY BE USED FROM HERE ON (issue 350) --
    after every headless Halt, so a batch run backs up synchronously and
    never leaves a thread running into Halt. It is created on first use and
    stopped by tr4w_ShutDown. *)
  PeriodicBackupEnable;

  (* THE EXTERNAL LOGGER'S DELIVERY (the WRL worker, its own connection to
    the log) -- HERE, for the same two reasons, and the second is the one
    that mattered: the log is open, loaded and its session state written, so
    the junior connection cannot meet the main thread mid-load (2026-10-31).
    A batch run never starts one. *)
  LogStoreStartExternalDelivery;

  // Load POTA parks database off the UI thread (file may be ~3 MB / 50k entries).
  // TPOTALoadThread parses the CSV and posts WM_POTA_LOAD_DONE when done.
  LoadPOTAParksAsync(BackgroundEvents.PotaParksParsed);

  // Silent background CTY version check — posts WM_CTY_VERSION_CHECKED when done.
  // Config is already loaded at this point so CTYUpdateCheckOnStartup is valid.
  if Settings.Country.UpdateCheckOnStartup then
     CheckCTYVersionAsync(BackgroundEvents.CTYVersionChecked);

  // MY GRID, if it has never been set.
  //
  // WHY AT STARTUP AND NOT ONLY FOR GRID CONTESTS (NY4I, 2026-08-16): MY GRID
  // drives the distance and beam heading to the DX station, so it earns its
  // keep in every contest -- not just the ones that exchange a grid. This
  // restores behaviour that TR4W documented long ago (uHistory.pas:125, a unit DELETED 2026-09-11) and
  // that no longer existed in the code.
  //
  // SetCommand routes it to Preferences with the Station page open and the grid
  // field focused, because Ctrl-J never listed MY GRID -- see SetCommand for
  // the full story.  The row itself has since left CFGCA for
  // Settings.My.ResolvedGrid, which is what this now reads.
  //
  // Placed here deliberately: config is loaded (so the grid is the operator's
  // real value, not the default) and the main window exists, but the
  // message loop has not started -- which is fine, as the prompt is a modal
  // MessageBox with its own loop and Preferences is opened non-modally.
  //
  // NOT in headless /EXPORT: there is no operator to answer, and a batch export
  // that stops on a modal is a hang. Same rule as the CTY prompt above.
  // ASKED ONCE PER INSTALLATION, not once per start (NY4I, 2026-08-17: "the
  // program keeps showing the MY GRID request upon startup").
  //
  // An operator who does not want a grid should not be asked again every time
  // they open TR4W, and one who does can set it in Preferences > Station --
  // where it is now also findable by search.  The flag is recorded whatever the
  // answer, because being asked and saying no IS an answer.
  (* THE SETUP WIZARD IS NOT OPENED HERE.  It is offered before New Contest
    (above, near ShowNewContest), where a new station's callsign is asked; a
    start that skips New Contest -- a contest file named on the command line --
    has its callsign from that contest, so there is nothing left to offer. *)
  (* THE STATION'S GRID TOO: a log under a callsign of another country has a
    blank one of its own (issue 604), and the station is not to be asked. *)
  if (not tSilentExport)                       and
     (Trim(Settings.My.ResolvedGrid) = '')     and
     (Trim(Settings.My.StationValue(sfGrid)) = '') then
     begin
     if GridPromptAlreadyShown then
        begin
        logger.Info('MY GRID is empty; already offered once, not asking again');
        end
     else
        begin
        logger.Info('MY GRID is empty; offering to set it');
        MarkGridPromptShown;   // BEFORE the modal: a crash mid-prompt must not re-arm it
        SetCommand('MY GRID');
        end;
     end;

  (* AN ACTIVATOR WITH NO PARK LIST -- issue 400. MY PARK is what makes the log
    an activation; New Contest asks the same question when its Activator box is
    ticked, and whichever comes first is the only one. *)
  if (not tSilentExport)                         and
     ContestIdentity(Contest).OffersParkTools    and
     (Trim(Settings.My.ResolvedPark) <> '') then
     begin
     OfferParkListDownloadOnce;
     end;

  (* IS THIS CONTEST READY -- asked once, here, for the reason the MY GRID
    block above is here.

    The contest is fully set up by now: the .cfg has been read, the log has
    applied its own configuration, and FoundContest has chosen the exchange
    and the multipliers. So this can ask what the contest ACTUALLY needs
    rather than what some table says a contest of this name might need.

    AFTER THE MY GRID PROMPT ON PURPOSE. That prompt can fill in a grid, and
    a grid the operator has just supplied is not a gap. Asking first would
    report something the next three seconds fixed.

    NOT IN HEADLESS, TWICE OVER, AND THE STRUCTURAL HALF IS THE REAL ONE.

    MEASURED 2026-09-20: all four headless modes Halt ABOVE this line --
    /RESCORE, /IMPORT, /IMPORTLOG and /EXPORT, the last at the
    `ExportToADIF; CreateCabrilloFile; Halt(0)` a few hundred lines up. So a
    batch run cannot reach this block at all, and the 13 corpus exports
    confirm it: every one exits 0 and none logs a [Readiness] line.

    THE tSilentExport TEST BELOW IS KEPT ANYWAY and is not redundant
    decoration. It costs one comparison, it is the same guard ShowNewContest,
    the CTY download offer and the MY GRID prompt above all use, and it is
    what holds if a future headless mode is added that does NOT halt here. A
    modal in a batch run is a hang, and this tree has already paid for one. *)
  readinessGaps := TStringList.Create;
  try
     (* Whether the contest reads a domestic file is its own answer (M11 S6
       part 1b); this read the session's domestic kind. What its exchange
       carries -- a domestic QTH, a zone, a grid square -- is its own answer
       too (M11 S9d); this handed in the session's exchange kind. One fetch
       for all four. *)
     readinessContest := ActiveContest(Contest);
     (* A CONTEST THAT EXCHANGES THE YEAR FIRST LICENSED SENDS MY LICENSE YEAR,
       NOT A ZONE (issue 298): it is asked for its own gap below, and MY ZONE
       is not required of it. *)
     yearContest := ContestReceivedYearKind(readinessContest) <> rykNone;
     CollectContestSettingsGaps(Contest <> NoContest,
                                ContestExchangeCarriesDomesticQTH(readinessContest) and
                                   (not DXEntrantSendsNoState),
                                ContestSendsSectionNotState(readinessContest),
                                ContestExchangeCarriesZone(readinessContest) and
                                   (not yearContest),
                                ContestExchangeCarriesGridSquare(readinessContest),
                                ContestUsesDomesticFile(readinessContest),
                                Settings.My.Call,
                                Settings.My.Country,
                                (* The state SENT -- design 7.11 (M9a). *)
                                SentMyState,
                                Settings.My.ResolvedSection,
                                Settings.My.ResolvedZone,
                                Settings.My.ResolvedGrid,
                                Settings.Contest.DomesticFilename,
                                readinessGaps);
     if yearContest and (Contest <> NoContest) and
        (Trim(Settings.My.ResolvedLicenseYear) = '') then
        begin
        readinessGaps.Add(SReadinessMyLicenseYearMissing);
        end;
     if (Contest <> NoContest) and
        ContestUsesStationFact(readinessContest, sfBranchNumber) and
        (Trim(Settings.My.ResolvedBranchNumber) = '') then
        begin
        readinessGaps.Add(SReadinessMyBranchNumberMissing);
        end;

     for gapIndex := 0 to readinessGaps.Count - 1 do
        begin
        logger.Warn('[Readiness] %s', [readinessGaps[gapIndex]]);
        end;

     if (readinessGaps.Count > 0) and (not tSilentExport) then
        begin
        showwarning(FormatReadinessMessage(readinessGaps));
        end;

     ShowContestOpenNotice(readinessContest);
  finally
     readinessGaps.Free;
  end;

  // The four synchronization events: CW element, CW paddle, DVP playback and
  // network.  All auto-reset, all starting unsignalled -- which is what the
  // assembly this replaces built, by pushing four zeros for
  // CreateEvent(nil, FALSE, FALSE, nil).
  //
  // Three things about that assembly were worth not keeping.  It opened with
  // `mov ebx,0`, CLOBBERING EBX without saving it -- EBX is callee-saved in the
  // Win32 ABI and the compiler may hold a local in it, and this sits in the
  // middle of the startup path.  It reused the first call's arguments for the
  // next three via `sub esp,16`, walking ESP back over stack bytes that
  // CreateEvent's stdcall epilogue had already popped -- correct only for as
  // long as nothing happens to touch that region in between.  And it checked no
  // result: a failed CreateEvent left a 0 handle, after which every
  // WaitForSingleObject on it fails forever, in silence.
  (* THREE, NOT FOUR (2026-09-08). tNet_Event left this block: it is a
    SyncObjs.TEvent owned by uNet's own initialization now, because it was
    the only one of the four that was separable.

    THESE THREE CANNOT FOLLOW IT, and the reason is not squeamishness about
    CW timing -- it is that winmm holds them. Each is handed to timeSetEvent
    with TIME_CALLBACK_EVENT_SET, so the MULTIMEDIA TIMER signals the Win32
    HANDLE itself (logk1ea's tCWSleep and logdvp's playback wait). A TEvent
    or a PRTLEvent cannot be passed to winmm at all, so converting these
    means replacing the element clock -- the HPTimer work in
    docs/PLATFORM_CLOCK_ABSTRACTION.md -- not swapping an API. *)
{$IFDEF WINDOWS}
  tCW_Event       := CreateCWElementEvent;
  tCWPaddle_Event := CreateEvent(nil, False, False, nil);
  tDVP_Event      := CreateEvent(nil, False, False, nil);

  if (tCW_Event = 0) or (tCWPaddle_Event = 0) or (tDVP_Event = 0) then
     begin
     // Not fatal -- CW still keys, but tCWSleep falls back to plain Sleep() and
     // the element timing coarsens.  Report it rather than degrade silently.
     logger.Error('CreateEvent failed (CW=%d paddle=%d DVP=%d), last error %d',
        [tCW_Event, tCWPaddle_Event, tDVP_Event, GetLastOSError]);
     end;
{$ELSE}
  (* NOT A STUB, AND NOT SILENT. The three handles keep their initial 0, which
    is exactly the state a failed CreateEvent leaves on Windows -- a state the
    branch above has always reported and continued from, so every consumer
    already handles it.

    Said once at startup because "my CW timing is wrong on Linux" is otherwise
    an unanswerable question, and because the honest answer is bigger than
    these three lines: winmm's timeSetEvent is what SIGNALS these handles, so
    replacing them means replacing the element clock. See
    docs/PLATFORM_CLOCK_ABSTRACTION.md. *)
  tCW_Event       := 0;
  tCWPaddle_Event := 0;
  tDVP_Event      := 0;
  (* It used to say CW "WILL NOT key a contest". It does: Linux was measured at
    about 0.3 ms per element, and macOS has a clock of its own since issue 497. *)
{$IFDEF DARWIN}
  logger.Info('[Timing] CW elements are timed by %s', [HPTimebaseDescription]);
{$ELSE}
  logger.Info('[Timing] CW elements are timed by the system sleep');
{$ENDIF}
{$ENDIF}


  if not Settings.Operating.HandLogMode then
     begin
     StartAppTimer(atOneSecond, 1000, @OneSecondTick);
     // The 250 ms band map refresh timer stood here: a SetTimer on the MAIN
     // window, armed once and never killed, ticking for the life of the
     // program whether or not the band map existed.  The band map form owns
     // a TTimer now -- a window refreshes itself, and the timer lives and
     // dies with the window.
     { Hand-log mode: the time-increment rows do nothing, so grey them. }
     for c := menu_alt_increment_time_1 to menu_alt_increment_time_0 do
        begin
        SetMenuEnabled(c, False);
        end;
     end
  else
     begin
     showwarning(TC_HANDLOGMODETRUE);
     end;

//  wkLoadSettings;
   (* On a worker thread, and only when the WinKeyer is enabled -- wkStart
     owns both rules, and a profile apply opens through it too. *)
   wkStart;

   StartYcccSwitching;

  CD.MasterFileExists := SysUtils.FileExists(CharBufferBytes(CD.ActiveFilename));

  if not CD.MasterFileExists then
  begin
    (* THE FILENAME, NOT AN OS ERROR CODE.  This reported
      SysErrorMessage(GetLastError) after a FileExists that returned False --
      but FileExists sets no error on a plain "not there", so the operator was
      shown whatever the last unrelated API call had failed with.  Observed
      text ranged from "The operation completed successfully" to a message
      about a different file entirely.  The path is the useful fact and it is
      always true. *)
    QuickDisplay(SysUtils.Format(TC_TRMASTERDTAS, [CD.ActiveFilename]));
  end;

   (* A LOOSE CATALOGUE IS IN FORCE: say so on the screen, not only in the
     log.  LoadEmbeddedTranslation ran long before there was a window, so it
     recorded the file and logged a warning; this is the first point a notice
     can be seen.  Once per start, because this routine runs once.  Twenty-one
     forgotten test copies hid every translation fix for three months with
     only an Info line to show for it (2026-11-24).  A later notice -- the
     CTY.DAT check -- may replace the line; the warning in the log stays. *)
   if LooseCatalogueNotice <> '' then
      begin
      QuickDisplay(LooseCatalogueNotice);
      end;

   (* THE .cfg LOAD RAN BEFORE THERE WAS A WINDOW, so what it had to say about
     function-key memory lines it did not load waits here (issue 444). *)
   configNotice := TakeConfigLoadNotice;
   if configNotice <> '' then
      begin
      QuickDisplay(configNotice);
      end;

   (* WRL WAS SWITCHED OFF BECAUSE A DIFFERENT CONTEST LOG IS OPEN (NY4I,
     2026-12-20). StartExternalLoggerFromSettings did it and logged it; the
     operator is told here, once, now there is a window. A headless run never
     sets the flag, and an unattended one logs only (nobody to answer). *)
   if TakeWrlSwitchedOffNotice and
      (not tSilentExport) and
      (not ArgumentsRequestUnattended(CommandLineStartupArgs)) then
      begin
      ReportStartupWarning(SWrlSwitchedOffForNewLog);
      end;

{$IF not tDebugMode}
  // THE LAST CONTEST OPENED, recorded in settings\tr4w.json (NY4I, 2026-08-16).
  //
  // It used to go to tr4w.ini, and that single WritePrivateProfileString was
  // the ONLY thing recreating that file: a station whose settings had all
  // reached the JSON still got a two-line tr4w.ini back on every start, which
  // made "the ini is gone" untestable and untrue. Measured before changing it —
  // the recreated file was exactly `[COMMANDS]` and this one key.
  //
  // It stays valid data (it names the contest's .db -- the SQLite log that IS
  // the contest -- for New Contest's "Last Contest" button to reopen) but it is NOT a
  // setting, so it lives in the store's `general` section beside activeProfile
  // rather than in `commands`, and it is deliberately not registered — nothing
  // in Preferences edits it and it is absent from the search index.
  (* STRAIGHT TO THE STORE.  The hop through TR4W_LATESTCFG_FILENAME copied
    the name into a global so the next line could copy it back out -- a second
    copy of a value the store owns, kept in step by hand at two sites. *)
  SetLatestConfigFile(CharBufferText(TR4W_CFG_FILENAME));
{$IFEND}

{$IF NEWER_DEBUG}
  //QuickDisplay('Warning - This is a Debug version');
{$IFEND}
  // SERIAL PORT DEBUG used to raise a startup dialog here pointing at Portmon.
  // The command is now retired the way the array already supports -- csRem with
  // a nil address -- so it is accepted, not applied, and hidden from the Options
  // dialog, exactly like every other retired command.  No popup: none of the
  // others announce themselves either, and the help entry already reads "No
  // longer used due to Windows restrictions on monitoring the serial port."

  (* THE SECOND MY GRID PROMPT IS GONE, 2026-09-11 (NY4I).

    There were TWO in this one routine. The other -- above, near the startup
    events -- is the complete one: it honours tSilentExport, it asks ONCE per
    installation through GridPromptAlreadyShown / MarkGridPromptShown, and it
    logs which of those two things it did. This was a bare

        if MyGrid = '' then SetCommand('MY GRID');

    with no guard of any kind, so it asked again immediately afterwards.

    WHAT THE OPERATOR SAW: answer the dialog, and the identical dialog comes
    straight back. NY4I, 2026-09-11, with two screenshots a keystroke apart
    and the same clock time on both -- which is what made it obvious they were
    two prompts and not one that failed to close.

    IT ALSO IGNORED tSilentExport, which the guarded site checks -- so a
    headless run WOULD have prompted had it got this far.

    AN EARLIER VERSION OF THIS NOTE CLAIMED THAT HUNG EVERY HEADLESS EXPORT,
    AND THAT WAS WRONG. The run it was based on was not headless at all: Git
    Bash rewrites a leading-slash argument into a path, so `/EXPORT` reached
    the program as a Windows path and HasHeadlessSwitch correctly said no. The
    corpus script sets MSYS_NO_PATHCONV=1 for exactly that reason
    (export-d12-corpus.sh:171) and the test run did not. With it set, the same
    export exits 0 and never prompts.

    Recorded because the wrong version was more persuasive than the right one:
    a plausible second symptom, reached by mis-running the test rather than by
    reading the code.

    NOTHING REPLACES IT. Deleting a duplicate prompt does not lose the
    question: the guarded site above has already asked it, recorded the
    answer, and said so in the log. *)

//  Format(wsprintfBuffer, 'cty.dat: "%s" version', CTY.ctyTable[cty.ctyVersion].Name);


   (* THE COLOURS AND THE HIGHLIGHT SWITCH ARE SET WHETHER OR NOT WSJT-X IS ON,
     so a server turned on later in the session (uSettingsEffects) already
     has them. Settings.Wsjtx.Enabled defaults FALSE (2026-11-25, NY4I: no
     WSJT-X option is on by default), so a settings file that never
     mentions WSJT-X leaves the listener stopped. *)
   // Send colors for Dupes (QSOB4)
   wsjtx.SetDupeBackgroundColor(ColorToRGB(tr4wColorsArray[TWindows[mweQSOB4Status].mweBackG]));
   wsjtx.SetDupeForegroundColor(ColorToRGB(tr4wColorsArray[TWindows[mweQSOB4Status].mweColor]));

   // Send colors for multipliers
   wsjtx.SetMultBackgroundColor(ColorToRGB(tr4wColorsArray[TWindows[mweNewMultStatus].mweBackG]));
   wsjtx.SetMultForegroundColor(ColorToRGB(tr4wColorsArray[TWindows[mweNewMultStatus].mweColor]));

   wsjtx.SendColorization := Settings.Wsjtx.SendHighlights;
   if Settings.Wsjtx.Enabled then
      begin
      wsjtx.Start;
      end;

   (* THE N1MM LOG LISTENER (issue 45): the object always exists, and binds its
     sockets only when ENABLE N1MM LOG LISTENER is on -- so the Preferences box
     takes effect live.  Here, after the window and the log are up, because a
     record it receives is logged exactly as a typed QSO is. *)
   N1MMLogListenerStartup;

   // Started AFTER the radios are set up, so the init burst a client gets on
   // connect describes real radios rather than zeroes.  Loopback only: this
   // is an unauthenticated radio-control socket and the clients that use it
   // (WSJT-X, JTDX, a skimmer) run on the operator's own machine.
   if RadioLibraryTCIServerEnabled and (TCIServer <> nil) then
      begin
      // The store says 0 when the operator has not chosen a port, so the
      // default lives in exactly one place -- here, next to the server that
      // owns the constant.  Bind-all is likewise the store's to say; it stays
      // False unless asked, for the loopback reason described above.
      if RadioLibraryTCIPort <= 0 then
         begin
         RadioLibraryTCIPort := TCI_SERVER_DEFAULT_PORT;
         end;

      if RadioLibraryTCIClashingRadio <> '' then
         begin
         // Same port as the operator's own TCI radio: the bind could only
         // fail, so say why and do not try.
         QuickDisplay(Format(TC_TCISERVERPORTUSEDBYTCIRADIO,
                             [RadioLibraryTCIPort, RadioLibraryTCIClashingRadio,
                              TCI_SERVER_DEFAULT_PORT]));
         end
      else if not TCIServer.Start(RadioLibraryTCIPort, RadioLibraryTCIBindAll) then
         begin
         QuickDisplay('TCI server could not open port ' + IntToStr(RadioLibraryTCIPort));
         end;
      end;
    {****************************  Main CallBack  ****************************}

  // ============================ THE MESSAGE LOOP IS THE LCL'S ==============
  //
  // Phase 3c, 2026-08-23.  What stood here was a GetMessage / TranslateMessage
  // / DispatchMessage loop wrapped in a fault-recovery repeat, with a `case
  // Msg.Message of` carrying the accelerator table, the numeric-keypad CW
  // memories, QuickQSL, the F-key label refresh and two gotos.
  //
  // It could not go while any input-bearing control was a raw Win32 child,
  // because a raw child raises no LCL events and only a loop that sees every
  // message for the thread could reach it.  The last two -- the function-key
  // buttons and the band map list box -- became LCL controls on 2026-08-22 and
  // 08-23, and the arms went with them.
  //
  // WHERE THE REST WENT, all of it in uAppInputHooks:
  //   TranslateAccelerator      -> AddOnKeyDownBeforeHandler over ACCELERATORS
  //   keypad CW memories        -> the same handler
  //   ShowFMessages on modifier -> AddOnUserInputHandler
  //   the fault-recovery repeat -> AddOnExceptionHandler
  //   QuickQSL (WM_CHAR)        -> TTR4WEntryEvents.EntryKeyPress
  //   MessageIsForHostedWindow  -> nothing: it existed to route messages around
  //                                a loop that no longer exists
  //
  // TR4W STILL EXITS THROUGH ExitProcess (tr4w_ShutDown, via ExitProgram), so
  // Application.Run does not return in normal use and nothing after it can be
  // relied upon -- which is why HamScoreShutdown moved INTO the shutdown path
  // rather than staying in a finally here.
  InstallTR4WInputHooks;

  { THE LAYOUT AUTOSAVE, started HERE and not earlier: the windows have been
    created and placed from the saved layout by now, so its first tick sees no
    change and does not rewrite the file it just read.  See MainUnit. }
  StartLayoutAutosave;

  { AND THE PANADAPTERS THAT WERE OPEN LAST TIME.  After the autosave for the
    same reason -- the layout on disk is what it reads -- but it does its own
    waiting, because a panadapter needs a radio that is CONNECTED and
    streaming, which start-up cannot promise.  See uRadioPanelForm. }
  StartPanadapterRestore;

  (* THE MAIN WINDOW TAKES THE KEYBOARD BACK, and it has to be HERE, after
    everything above has shown its windows. The start-up promotion is macOS
    only. The raise that puts the main window above the tool windows when the
    operator switches back to TR4W is NOT armed here any more: the tool windows
    are restored later, from the loop, and MainUnit.RestoreToolWindows arms it
    when it has finished (issue 219).

    On Cocoa the global menu bar is put up by whichever form's window becomes
    key, so the last window restored above -- a tool window, with no menu --
    leaves the bar empty until the operator clicks the main window. NY4I
    reported exactly that on 5.0.17. The full account is on
    ScheduleMainWindowActivation in uMainForm; what matters at this call site
    is the ORDER: every tool window has been created, positioned and shown by
    now, so the main window is the last to be promoted.

    It only SCHEDULES. Nothing is activated until Application.Run is going, and
    nothing is activated at all unless TR4W is the frontmost application, so an
    operator who switched away during this long start-up keeps his keyboard.

    THE HEADLESS PATHS NEVER REACH THIS LINE. /EXPORT and /RESCORE halt far
    above, before any window exists. *)
  ScheduleMainWindowActivation;

  (* --unattended NEVER ENTERS THE MESSAGE LOOP: nothing would ever end it. *)
  if ArgumentsRequestUnattended(CommandLineStartupArgs) then
     begin
     EarlyTrace('[Unattended] startup finished without the headless job ending '
                + 'the run; not waiting for an operator');
     Halt(EXITCODE_UNATTENDED);
     end;

  RunLCLApplication;

  (* THE LOOP ENDED WITHOUT TR4W'S OWN SHUTDOWN (issue 498). ExitProgram never
    returns, so reaching this line means something called Application.Terminate
    directly. On macOS that is Quit TR4W and Cmd-Q: the LCL's menu item asks
    Application.MainForm first, and TR4W has none. Ten of eleven sessions in
    one Mac log ended that way -- no return to receive, no radio disconnect, no
    window layout saved, and the radio's polling thread still running while the
    units it uses were finalized, which is the EBusError that was reported.

    It cannot ask: a terminated Application does not start again. The question
    is asked where the request arrives (uMainForm.ArmQueryEndSessionHandler);
    this is for whatever does not come through there. *)
  logger.Warn('[Shutdown] the message loop ended without ExitProgram; running it now');
  ExitProgram(False);
end;

end.
