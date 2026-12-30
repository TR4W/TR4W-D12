unit uTestRadioConfigStore;
{$I ..\..\src\tr4w.inc}

{
  Pins uRadioConfigStore -- the library of radio definitions and the station
  profiles that activate them.

  WHY THESE TESTS MATTER MORE THAN MOST.  This store is what an operator's whole
  station configuration will live in.  A field that fails to round-trip does not
  crash and does not fail to compile: it comes back as a zero or an empty string
  the next time TR4W starts, and the operator discovers it when the radio does
  not answer during a contest.  So the round-trip test walks EVERY field with a
  distinctive value rather than sampling -- a field left out of Save (or out of
  Load) is exactly the bug that would otherwise ship.

  The store is pure -- no globals, no Win32, no MainUnit -- so all of this runs
  against a TMemIniFile with nothing else booted.  That is the point of keeping
  the store on this side of the line.

  ON THE TEMP FILES.  The fixtures give each TMemIniFile a real (unique, temp)
  path rather than ''.  SaveTo ends with UpdateFile, because "SaveTo" ought to
  mean saved rather than "buffered, and good luck" -- and TMemIniFile.UpdateFile
  needs somewhere to write.  The files are deleted when the suite finishes; the
  side benefit is that the write path is genuinely exercised instead of stopping
  at the in-memory buffer.
}

interface

uses
   SysUtils, Classes, IniFiles, uJSON, uFileText,
   uTR4WTestFramework, uRadioConfigStore,
   (* The network password goes to a vault now, so this suite installs one of
     its own -- see SetUp. Until it did, the JSON round trip passed only
     because ANOTHER suite had installed one first and the backend is a unit
     global: a pass that depended on the order the suites happen to run in. *)
   uKeychain,
   (* TReadLockedKeychain, shared rather than copied. *)
   uTestKeychain,
   // For the render-then-seed round trip.  The store and the renderer are two
   // halves of one conversation and were tested only separately, which is how
   // they came to disagree about how a network radio is spelled.
   uRadioConfigLegacyMap,
   (* The keyer half of the applied snapshot: a WinKeyer edited and saved. *)
   uKeyerConfigStore,
   (* The third library that keeps a password through uKeychainJSON. *)
   uExternalLoggerConfig,
   ComPortEnumerator,   (* TComPortInfoArray *)
   uRadioConfigApply;   (* ActiveRadioSettingsChanged, AppliedRadios *)

type
   TRadioConfigStoreTests = class(TTestCase)
   private
      // Fills every field of a definition with a value distinguishable from
      // both the type's zero AND from any other field's value, so a Save/Load
      // that crosses two fields is caught as well as one that drops a field.
      function MakeFullyPopulatedRadio(const aName: string): TRadioDefinition;
      procedure CheckRadiosMatch(const aExpected, aActual: TRadioDefinition);
      // A TMemIniFile carrying a realistic legacy [Radio] section.
      function MakeLegacyIni: TMemIniFile;
   protected
      procedure Test_RoundTripsEveryRadioField;
      procedure Test_RoundTripsProfiles;
      procedure Test_SaveRemovesDeletedSections;
      procedure Test_LoadOfEmptyFileYieldsEmptyStore;
      procedure Test_UnknownJSONKeysAreCollected;
      procedure Test_EveryKeyWrittenIsKnown;
      procedure Test_AddRejectsBlankAndDuplicateNames;
      procedure Test_ADuplicateHasItsOwnId;
      procedure Test_ASharedIdIsRepairedOnLoad;
      procedure Test_SavedPortsGetTheirPermanentNames;
      procedure Test_ASharedKeyerIdIsRepairedOnLoad;
      procedure Test_NameMatchingIsCaseInsensitive;
      procedure Test_RenameFixesProfileReferences;
      procedure Test_RenameToTakenNameRefused;
      procedure Test_RenameToADifferentSpellingOfItselfAllowed;
      procedure Test_DeleteReferencedRadioRefused;
      procedure Test_DeleteUnreferencedRadioAllowed;
      procedure Test_DeleteActiveProfileClearsActiveName;
      procedure Test_UniqueRadioNameDedupes;
      procedure Test_ValidateCatchesDanglingReference;
      procedure Test_ValidateCatchesSameRadioInBothSlots;
      procedure Test_ValidateCatchesSerialPortCollision;
      procedure Test_ValidateAllowsNetworkRadiosSharingNothing;
      procedure Test_ValidateCatchesMissingActiveProfile;
      procedure Test_IniImportStillReadsAPlaintextPassword;
      procedure Test_NetworkPasswordIsNeverWrittenToTheFile;
      procedure Test_NetworkPasswordComesBackFromTheVault;
      procedure Test_LegacyPlaintextPasswordIsReadThenMovedToTheVault;
      procedure Test_DeletingARadioRemovesItsPassword;
      procedure Test_AnUnreadablePasswordKeepsItsReference;
      procedure Test_NoVaultMeansNoPasswordAnywhere;
      procedure Test_ClusterPasswordGoesToTheVaultToo;
      procedure Test_AnEmptyLibraryPasswordAsksTheVaultNothing;
      procedure Test_AClearedRadioPasswordIsStillRemoved;
      procedure Test_AClearedClusterPasswordIsStillRemoved;
      procedure Test_TheActiveClusterIsAnId;
      procedure Test_AnOldClusterFileKeepsItsActiveClusterAndPassword;
      procedure Test_AClearedLoggerKeyIsStillRemoved;
      procedure Test_TCISectionRoundTrips;
      procedure Test_TCIMigratesFromGeneralTciServer;
      procedure Test_TCINewSectionWinsOverTheOldKey;
      procedure Test_TCIDefaultsWhenAbsent;
      procedure Test_TCIServerPortClashWithLocalTCIRadio;
      procedure Test_TCIServerPortNoClash;
      procedure Test_SavedRadiosAtAddress;
      procedure Test_TCISaveStopsWritingTheOldKey;
      procedure Test_AReadOnlyFileIsRefusedNotWedged;
      procedure Test_LoggingRoundTrips;
      procedure Test_LoggingLevelIsAName;
      procedure Test_LoggingAbsentSectionIsReported;
      procedure Test_LoggingPresentSectionSuppressesTheSeed;
      procedure Test_SeedFromLegacyIniBuildsBothSlots;
      procedure Test_SeedSkipsUnconfiguredSlot;
      procedure Test_SeedWithNoRadiosProducesEmptyStore;
      procedure Test_SeedInfersNetworkTransport;
      procedure Test_SeedInfersNetworkFromTcpIpControlPort;
      procedure Test_NetworkRadioSurvivesRenderThenSeed;
      procedure Test_SeedUsesFactoryIdAndLegacyNetworkNames;
      procedure Test_SeedDedupesIdenticalSlotNames;
      procedure Test_LegacyIniHasRadiosDetectsFactoryOnlySlot;
      // Issue 443: the start-up seed and the removal prompt's predicate.
      procedure Test_SeedIfEmptyBuildsBothSlotsWithKeyerLines;
      procedure Test_SeedIfEmptyLeavesAnExistingLibraryAlone;
      procedure Test_RemovalRefusedUntilTheRadiosAreSeeded;

      (* THE STALE-CREDENTIAL REGRESSION.  See the block comment above the
        implementations. *)
      procedure Test_AppliedSnapshotSeesAChangedPassword;
      procedure Test_AppliedSnapshotIgnoresAnUnappliedSlot;
      procedure Test_AppliedSnapshotSeesSlotEmptiedOrFilled;
      procedure Test_AppliedSnapshotSeesADifferentRadioInTheSlot;
      procedure Test_AppliedSnapshotKeepsItsOwnCopy;

      (* A KEYER EDITED AND SAVED IS A CHANGE -- the WinKeyer was never
        reopened by a profile apply, and Save never re-applied for it. *)
      procedure Test_AppliedSnapshotSeesAChangedKeyer;
      procedure Test_ActiveSettingsChangedSeesAMovedWinKeyer;
      procedure Test_ActiveSettingsChangedIgnoresAKeyerRename;
      procedure Test_PortConflictsIncludeTheWinKeyer;

      // --- JSON persistence (Track F-5a) ---------------------------------
      procedure Test_JSONWithoutIdsMigratesProfileReferences;
      procedure Test_RenameLeavesProfileReferencesAlone;
      procedure Test_ActiveRotatorSurvivesBeingRetyped;
      procedure Test_SeveralRotatorsCanBeActive;
      procedure Test_AntennasRoundTrip;
      procedure Test_RotatorBandsBecomeAnAntenna;
      procedure Test_AnAntennaHasOneRotator;
      procedure Test_JSONRotatorTcpPortIsOptionalAndRoundTrips;
      procedure Test_JSONRoundTripsEveryRadioField;
      procedure Test_JSONRoundTripsProfilesAndGeneral;
      procedure Test_JSONStoresTheSchemaVersion;
      procedure Test_JSONNameSurvivesIniHostileCharacters;
      procedure Test_JSONLoadOfGarbageLeavesAnEmptyStore;
      procedure Test_JSONMissingFileIsReportedNotRaised;
      procedure Test_JSONFileRoundTripsThroughDisk;
      procedure Test_JSONFileHasNoBOM;
      procedure Test_JSONRoundTripsProfileSpeedSyncAndSO2R;
      procedure Test_JSONProfileWithoutSpeedSyncKeysSeedsFromTheRadios;
      procedure Test_AppliedSnapshotSeesAProfileSpeedSyncAndCWOutputChange;

      // --- CONNECT AT STARTUP is the profile's (issue 286) -----------------
      procedure Test_ProfileConnectAtStartupDefaultsOnAndTravels;
      procedure Test_OldFileWithoutTheKeyConnectsAndDropsGeneralAutoConnect;
      procedure Test_StartupRuleConnectsUnlessAProfileSaysNo;

      // --- FREQUENCY POLL RATE, per radio (issue 235 step 3) --------------
      procedure Test_PollRateIsCopiedComparedAndCloned;
      procedure Test_AppliedSnapshotSeesAChangedPollRate;
      procedure Test_PollRateClampIsTheGuardAgainstAZeroSlot;
      procedure Test_FormerPollRatePrecedence;
      procedure Test_JSONWithoutPollRateIsSeededFromTheFormerRate;
      procedure Test_SeedOfTheDefaultRateChangesNothing;
      procedure Test_AnEarlySaveKeepsARadioWaitingForItsSeed;
      procedure Test_LegacyIniSeedCarriesTheStationPollRate;
   public
      (* A FRESH, EMPTY VAULT FOR EVERY TEST. The framework calls this from
        BeginTest, so each test starts with nothing stored and no dependence
        on which suite ran before it. *)
      procedure SetUp; override;
      procedure RunAllTests; override;
   end;

implementation

type
   (*
     A VAULT THAT IS THERE AND SAYS NO.

     Stands in for the case that matters most and cannot be produced any
     other way on this machine: a platform with no backend yet, or a keyring
     that is locked. The rule under test is that TR4W then writes the
     password NOWHERE -- not in the clear "just this once".
   *)
   TRefusingKeychain = class(TKeychainBackend)
   public
      function Name: string; override;
      function Available: boolean; override;
      function WriteSecret(const aName, aValue: string): TKeychainStatus;
         override;
      function ReadSecret(const aName: string;
                          out aValue: string): TKeychainStatus; override;
      function DeleteSecret(const aName: string): TKeychainStatus; override;
   end;

function TRefusingKeychain.Name: string;
begin
   Result := 'refusing';
end;

function TRefusingKeychain.Available: boolean;
begin
   Result := False;
end;

function TRefusingKeychain.WriteSecret(const aName,
                                       aValue: string): TKeychainStatus;
begin
   Result := ksUnavailable;
end;

function TRefusingKeychain.ReadSecret(const aName: string;
                                      out aValue: string): TKeychainStatus;
begin
   aValue := '';
   Result := ksUnavailable;
end;

function TRefusingKeychain.DeleteSecret(const aName: string): TKeychainStatus;
begin
   Result := ksUnavailable;
end;

var
   // Every fixture file this suite created, so RunAllTests can remove them.
   // Unit-level rather than a field because the helper below is a plain
   // function -- the fixtures read better without a method qualifier.
   gTempIniFiles: TStringList = nil;
   gTempIniSeq: integer = 0;

// A TMemIniFile on a path of its own.  Unique per call, so no two fixtures can
// see each other's contents even if a Free is missed somewhere.
// A temp FILE NAME (not an ini object) for the JSON tests, registered for
// cleanup exactly like NewTempIni's.
function NewTempFileName(const aExt: string): string;
begin
   Inc(gTempIniSeq);
   Result := TempDirectory +
             Format('tr4w_cfgstore_%d_%d.%s',
                    [GetProcessID, gTempIniSeq, aExt]);
   if FileExists(Result) then
      begin
      SysUtils.DeleteFile(Result);
      end;
   if gTempIniFiles <> nil then
      begin
      gTempIniFiles.Add(Result);
      end;
end;

(* GetProcessID, NOT GetCurrentProcessId.

  FPC's System unit declares GetProcessID on every target it supports; the
  Win32 spelling was the last thing this suite took from the Windows unit --
  whose import comment claimed it was there for GetTempPath, which nothing in
  this file has ever called. A comment that names the wrong reason is worse
  than none: it makes the import look load-bearing to a reader and dead to a
  grep, and it was wrong in both directions at once. *)
function NewTempIni: TMemIniFile;
var
   path: string;
begin
   Inc(gTempIniSeq);
   path := TempDirectory +
           Format('tr4w_cfgstore_%d_%d.ini', [GetProcessID, gTempIniSeq]);

   // Start from nothing: a file left behind by an aborted earlier run must not
   // become invisible fixture data.
   if FileExists(path) then
      begin
      // SysUtils.DeleteFile, qualified: Windows comes after SysUtils in the
      // uses clause, so a bare DeleteFile binds to the Win32 PWideChar one.
      SysUtils.DeleteFile(path);
      end;

   if gTempIniFiles = nil then
      begin
      gTempIniFiles := TStringList.Create;
      end;
   gTempIniFiles.Add(path);

   Result := TMemIniFile.Create(path);
end;

procedure RemoveTempInis;
var
   i: integer;
begin
   if gTempIniFiles = nil then
      begin
      Exit;
      end;
   for i := 0 to gTempIniFiles.Count - 1 do
      begin
      if FileExists(gTempIniFiles[i]) then
         begin
         SysUtils.DeleteFile(gTempIniFiles[i]);
         end;
      end;
   FreeAndNil(gTempIniFiles);
end;

{ ------------------------------------------------------------- fixtures --- }

function TRadioConfigStoreTests.MakeFullyPopulatedRadio(const aName: string): TRadioDefinition;
begin
   Result := TRadioDefinition.Create;
   Result.Name              := aName;
   Result.RegistryId        := 'IC7100';
   Result.Transport         := rtNetwork;

   Result.ControlPort       := 'SERIAL 17';
   Result.BaudRate          := 19200;
   Result.SerialFormat      := '8N2';
   Result.CatRTS            := 'ALWAYS ON';
   Result.CatDTR            := 'ALWAYS OFF';

   Result.IPAddress         := '192.168.73.108';
   Result.TCPPort           := 9200;
   Result.NetworkUsername   := 'ny4i';
   Result.NetworkPassword   := 'hunter2';

   Result.KeyerOutputPort   := 'SERIAL 3';
   Result.KeyerRTS          := 'CW';
   Result.KeyerDTR          := 'PTT';
   Result.KeyerStopBits     := 2;

   Result.CWByCAT           := True;
   Result.CWSpeedSync       := True;

   Result.UseHamLib         := True;
   Result.HamLibID          := 3085;
   Result.ReceiverAddress   := 136;
   Result.IcomDataModeID    := 3;
   Result.IcomFilterByte    := 2;
   Result.WideCWFilter      := True;
   Result.FT1000MPCWReverse := True;
   Result.FrequencyAdder    := 12000;
   Result.StartupCommand    := 'FA00014025000;';
   Result.PollingEnable     := False;
   // Not the default, so a field that is dropped cannot pass by luck.
   Result.FrequencyPollRate := 250;
end;

procedure TRadioConfigStoreTests.CheckRadiosMatch(const aExpected, aActual: TRadioDefinition);
begin
   CheckTrue(aActual <> nil, 'the radio came back from the store');
   if aActual = nil then
      begin
      Exit;
      end;

   CheckEquals(aExpected.Name,            aActual.Name,            'Name');
   CheckEquals(aExpected.RegistryId,      aActual.RegistryId,      'RegistryId');
   CheckEquals(Ord(aExpected.Transport),  Ord(aActual.Transport),  'Transport');

   CheckEquals(aExpected.ControlPort,     aActual.ControlPort,     'ControlPort');
   CheckEquals(aExpected.BaudRate,        aActual.BaudRate,        'BaudRate');
   CheckEquals(aExpected.SerialFormat,    aActual.SerialFormat,    'SerialFormat');
   CheckEquals(aExpected.CatRTS,          aActual.CatRTS,          'CatRTS');
   CheckEquals(aExpected.CatDTR,          aActual.CatDTR,          'CatDTR');

   CheckEquals(aExpected.IPAddress,       aActual.IPAddress,       'IPAddress');
   CheckEquals(aExpected.TCPPort,         aActual.TCPPort,         'TCPPort');
   CheckEquals(aExpected.NetworkUsername, aActual.NetworkUsername, 'NetworkUsername');
   CheckEquals(aExpected.NetworkPassword, aActual.NetworkPassword, 'NetworkPassword');

   CheckEquals(aExpected.KeyerOutputPort, aActual.KeyerOutputPort, 'KeyerOutputPort');
   CheckEquals(aExpected.KeyerRTS,        aActual.KeyerRTS,        'KeyerRTS');
   CheckEquals(aExpected.KeyerDTR,        aActual.KeyerDTR,        'KeyerDTR');
   CheckEquals(aExpected.KeyerStopBits,   aActual.KeyerStopBits,   'KeyerStopBits');

   CheckTrue(aExpected.CWByCAT     = aActual.CWByCAT,     'CWByCAT');
   CheckTrue(aExpected.CWSpeedSync = aActual.CWSpeedSync, 'CWSpeedSync');

   CheckTrue(aExpected.UseHamLib = aActual.UseHamLib, 'UseHamLib');
   CheckEquals(aExpected.HamLibID,        aActual.HamLibID,        'HamLibID');
   CheckEquals(aExpected.ReceiverAddress, aActual.ReceiverAddress, 'ReceiverAddress');
   CheckEquals(aExpected.IcomDataModeID,  aActual.IcomDataModeID,  'IcomDataModeID');
   CheckEquals(aExpected.IcomFilterByte,  aActual.IcomFilterByte,  'IcomFilterByte');
   CheckTrue(aExpected.WideCWFilter      = aActual.WideCWFilter,      'WideCWFilter');
   CheckTrue(aExpected.FT1000MPCWReverse = aActual.FT1000MPCWReverse, 'FT1000MPCWReverse');
   CheckEquals(aExpected.FrequencyAdder,  aActual.FrequencyAdder,  'FrequencyAdder');
   CheckEquals(aExpected.StartupCommand,  aActual.StartupCommand,  'StartupCommand');
   CheckTrue(aExpected.PollingEnable = aActual.PollingEnable, 'PollingEnable');
   CheckEquals(aExpected.FrequencyPollRate, aActual.FrequencyPollRate, 'FrequencyPollRate');
end;

function TRadioConfigStoreTests.MakeLegacyIni: TMemIniFile;
begin
   // Shaped like a real tr4w.ini [Radio] section: an Icom on serial in slot
   // one, an Elecraft on serial in slot two, with the keys spelled the way
   // CFGCA spells them -- including the two that read backwards (KEYER RADIO
   // ONE OUTPUT PORT, POLL RADIO ONE).
   Result := NewTempIni;

   Result.WriteString('Radio', 'RADIO ONE TYPE',              'IC7100');
   Result.WriteString('Radio', 'RADIO ONE NAME',              'Shack IC-7100');
   Result.WriteString('Radio', 'RADIO ONE CONTROL PORT',      'SERIAL 17');
   Result.WriteString('Radio', 'RADIO ONE BAUD RATE',         '19200');
   Result.WriteString('Radio', 'RADIO ONE SERIAL FORMAT',     '8N1');
   Result.WriteString('Radio', 'RADIO ONE CAT RTS',           'ALWAYS ON');
   Result.WriteString('Radio', 'RADIO ONE RECEIVER ADDRESS',  '136');
   Result.WriteString('Radio', 'RADIO ONE CW BY CAT',         'TRUE');
   Result.WriteString('Radio', 'RADIO ONE CW SPEED SYNC',     'TRUE');
   Result.WriteString('Radio', 'KEYER RADIO ONE OUTPUT PORT', 'SERIAL 3');
   Result.WriteString('Radio', 'POLL RADIO ONE',              'TRUE');

   Result.WriteString('Radio', 'RADIO TWO TYPE',              'K3');
   Result.WriteString('Radio', 'RADIO TWO CONTROL PORT',      'SERIAL 5');
   Result.WriteString('Radio', 'RADIO TWO BAUD RATE',         '38400');
   Result.WriteString('Radio', 'KEYER RADIO TWO OUTPUT PORT', 'SERIAL 6');
   Result.WriteString('Radio', 'POLL RADIO TWO',              'FALSE');
end;

{ --------------------------------------------------------- persistence --- }

procedure TRadioConfigStoreTests.Test_RoundTripsEveryRadioField;
var
   store: TRadioConfigStore;
   ini: TMemIniFile;
   original: TRadioDefinition;
   err: string;
begin
   BeginTest('Test_RoundTripsEveryRadioField');
   // Every field, with a distinctive value.  A field missing from either half
   // of the persistence code shows up here and nowhere else until a contest.
   ini := NewTempIni;
   try
      original := MakeFullyPopulatedRadio('K4D');

      store := TRadioConfigStore.Create;
      try
         CheckTrue(store.AddRadio(original.Clone, err), 'added: ' + err);
         store.SaveTo(ini);
      finally
         store.Free;
      end;

      store := TRadioConfigStore.Create;
      try
         store.LoadFrom(ini);
         CheckEquals(1, store.RadioCount, 'one radio came back');
         CheckRadiosMatch(original, store.FindRadio('K4D'));
      finally
         store.Free;
      end;

      original.Free;
   finally
      ini.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_RoundTripsProfiles;
var
   store: TRadioConfigStore;
   ini: TMemIniFile;
   prof: TStationProfile;
   loaded: TStationProfile;
   radio: TRadioDefinition;
   err: string;
begin
   BeginTest('Test_RoundTripsProfiles');
   ini := NewTempIni;
   try
      store := TRadioConfigStore.Create;
      try
         radio := TRadioDefinition.Create;
         radio.Name := 'K3';
         store.AddRadio(radio, err);

         radio := TRadioDefinition.Create;
         radio.Name := 'IC-7100';
         store.AddRadio(radio, err);

         prof := TStationProfile.Create;
         prof.Name              := 'Home SO2R';
         store.SetProfileRadioByName(prof, 1, 'K3');
         store.SetProfileRadioByName(prof, 2, 'IC-7100');
         prof.DefaultActiveSlot := 2;
         prof.CWOutput1         := CWOUTPUT_CAT;
         prof.CWOutput2         := 'SERIAL 4';
         prof.SpeedSync1        := True;
         prof.SpeedSync2        := False;
         prof.TwoRadioMode       := True;
         CheckTrue(store.AddProfile(prof, err), 'profile added: ' + err);

         store.ActiveProfileName    := 'Home SO2R';
         store.SaveTo(ini);
      finally
         store.Free;
      end;

      store := TRadioConfigStore.Create;
      try
         store.LoadFrom(ini);
         CheckEquals(1, store.ProfileCount, 'one profile came back');
         loaded := store.FindProfile('Home SO2R');
         CheckTrue(loaded <> nil, 'found by name');
         if loaded <> nil then
            begin
            CheckEquals('K3',        loaded.Radio1Name, 'Radio1Name');
            CheckEquals('IC-7100',   loaded.Radio2Name, 'Radio2Name');
            CheckEquals(2,           loaded.DefaultActiveSlot, 'DefaultActiveSlot');
            CheckEquals(CWOUTPUT_CAT, loaded.CWOutput1, 'CWOutput1');
            CheckEquals('SERIAL 4',  loaded.CWOutput2, 'CWOutput2');
            CheckTrue(loaded.SpeedSync1,       'SpeedSync1');
            CheckFalse(loaded.SpeedSync2,      'SpeedSync2');
            CheckFalse(loaded.TwoRadioModeStated, 'the old ini states no two radio mode');
            end;
         CheckEquals('Home SO2R', store.ActiveProfileName, 'ActiveProfileName');
         CheckTrue(store.ActiveProfile = loaded, 'ActiveProfile resolves');
      finally
         store.Free;
      end;
   finally
      ini.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_SaveRemovesDeletedSections;
var
   store: TRadioConfigStore;
   ini: TMemIniFile;
   radio: TRadioDefinition;
   err: string;
begin
   BeginTest('Test_SaveRemovesDeletedSections');
   // The classic ini-writer bug: delete a radio in the UI, save, and the old
   // section survives because writing only ever adds.  Next load resurrects
   // the radio the operator just removed.
   ini := NewTempIni;
   try
      store := TRadioConfigStore.Create;
      try
         radio := TRadioDefinition.Create;
         radio.Name := 'Old Rig';
         store.AddRadio(radio, err);
         store.SaveTo(ini);
         CheckTrue(ini.SectionExists('Radio.Old Rig'), 'section written');

         CheckTrue(store.DeleteRadio('Old Rig', err), 'deleted: ' + err);
         store.SaveTo(ini);
         CheckFalse(ini.SectionExists('Radio.Old Rig'), 'section erased on save');
      finally
         store.Free;
      end;

      store := TRadioConfigStore.Create;
      try
         store.LoadFrom(ini);
         CheckEquals(0, store.RadioCount, 'the deleted radio does not come back');
      finally
         store.Free;
      end;
   finally
      ini.Free;
   end;
end;

(* WHAT SaveToJSON WRITES, LoadFromJSON KNOWS. 'parkListOfferShown' was written
  and read but missing from the list of known keys, so every start logged an
  error about TR4W's own setting (GUI run, 2026-12-24). *)
procedure TRadioConfigStoreTests.Test_EveryKeyWrittenIsKnown;
var
   store: TRadioConfigStore;
   root:  TJSONObject;
begin
   BeginTest('Test_EveryKeyWrittenIsKnown');
   store := TRadioConfigStore.Create;
   try
      root := store.SaveToJSON;
      try
         store.LoadFromJSON(root);
         CheckEquals('', Trim(store.UnknownKeys.Text), 'nothing TR4W writes is unknown to it');
      finally
         root.Free;
      end;
   finally
      store.Free;
   end;
end;

(* A KEY THIS BUILD DOES NOT KNOW IS COLLECTED AND NAMED.

  WHY IT MATTERS RATHER THAN BEING A NICETY: SaveToJSON builds each section from
  a fixed list of AddPair calls, so an unrecognised key is not preserved -- it
  is GONE the next time anything writes settings\tr4w.json. Before this, that
  happened with no message of any kind. NY4I put an unknown key in the file
  deliberately to find out what the program did about it, and the answer was
  nothing.

  THE FIXTURE IS HIS ACTUAL KEY, 'logging.sqlTrace', so this test fails if the
  reporting is ever wired away.

  AND THE NEGATIVE HALF IS THE IMPORTANT HALF: every KNOWN key in the same
  section must NOT be reported. A check that only proves the unknown one is
  found would pass just as well if the routine reported everything. *)
procedure TRadioConfigStoreTests.Test_UnknownJSONKeysAreCollected;
var
   store: TRadioConfigStore;
   root:  TJSONObject;
begin
   BeginTest('Test_UnknownJSONKeysAreCollected');

   root := TJSONObject(TJSONObject.ParseJSONValue(
      '{"version":1,' +
      ' "logging":{"level":"DEBUG","hamlibTrace":false,"sqlTrace":true},' +
      ' "general":{"activeProfile":"x","autoConnect":true,"nonsense":1},' +
      ' "tci":{"enabled":false,"bindAll":true}}'));
   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);

         CheckEquals(2, store.UnknownKeys.Count,
                     'exactly the two unknown keys, and nothing else');
         CheckTrue(store.UnknownKeys.IndexOf('logging.sqlTrace') >= 0,
                   'the key NY4I added is reported by name');
         CheckTrue(store.UnknownKeys.IndexOf('general.nonsense') >= 0,
                   'an unknown key in another flat section is reported too');

         (* The known keys, one per section, none of which may be named. *)
         CheckTrue(store.UnknownKeys.IndexOf('logging.level') < 0,
                   'a known key is not reported');
         CheckTrue(store.UnknownKeys.IndexOf('logging.hamlibTrace') < 0,
                   'a known boolean is not reported');
         CheckTrue(store.UnknownKeys.IndexOf('general.activeProfile') < 0,
                   'a known general key is not reported');
         CheckTrue(store.UnknownKeys.IndexOf('tci.bindAll') < 0,
                   'bindAll is what the WRITER emits, so it must be known -- ' +
                   'this caught bindAddress being guessed for it');
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_LoadOfEmptyFileYieldsEmptyStore;
var
   store: TRadioConfigStore;
   ini: TMemIniFile;
   err: string;
begin
   BeginTest('Test_LoadOfEmptyFileYieldsEmptyStore');
   // First run: the file does not exist yet.  That must be an empty store, not
   // an exception -- TR4W has to start.
   ini := NewTempIni;
   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFrom(ini);
         CheckEquals(0, store.RadioCount,   'no radios');
         CheckEquals(0, store.ProfileCount, 'no profiles');
         CheckEquals('', store.ActiveProfileName, 'no active profile');
         CheckTrue(store.ActiveProfile = nil, 'ActiveProfile is nil');
         CheckTrue(store.Validate(err), 'an empty store is valid: ' + err);
      finally
         store.Free;
      end;
   finally
      ini.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_IniImportStillReadsAPlaintextPassword;
var
   store: TRadioConfigStore;
   ini: TMemIniFile;
   radio: TRadioDefinition;
   err: string;
begin
   BeginTest('Test_IniImportStillReadsAPlaintextPassword');
   (* THIS IS THE IMPORT FORMAT, AND IT IS STILL PLAINTEXT ON PURPOSE.

     The test it replaces was called Test_PasswordRoundTripsAsPlaintext and
     said it pinned the status quo "so that adding encryption later is a
     VISIBLE change to this test rather than a silent one". This is that
     change.

     settings\tr4wradios.ini is read once by Preferences and converted; its
     SaveTo half has no production caller. So what has to keep working is
     READING a password an older TR4W wrote, and that is what this asserts.
     The vault applies to the JSON store, which is what production writes --
     see Test_NetworkPasswordIsNeverWrittenToTheFile. *)
   ini := NewTempIni;
   try
      store := TRadioConfigStore.Create;
      try
         radio := TRadioDefinition.Create;
         radio.Name := 'K4 Remote';
         radio.NetworkPassword := 'p@ss w0rd!';
         store.AddRadio(radio, err);
         store.SaveTo(ini);
      finally
         store.Free;
      end;

      CheckEquals('p@ss w0rd!',
                  ini.ReadString('Radio.K4 Remote', 'NetworkPassword', ''),
                  'stored as plaintext');

      store := TRadioConfigStore.Create;
      try
         store.LoadFrom(ini);
         CheckEquals('p@ss w0rd!', store.FindRadio('K4 Remote').NetworkPassword,
                     'round-trips including spaces and punctuation');
      finally
         store.Free;
      end;
   finally
      ini.Free;
   end;
end;

(* The 'networkPasswordRef' member of the first radio in a saved document,
  or '' if there is none. Read back out of the JSON rather than rebuilt from
  the radio's Id, so the test does not carry a second copy of the naming rule
  -- if the store changed how it spells a secret name, these tests would
  still be asserting the old spelling. *)
function PasswordRefIn(const aRoot: TJSONObject): string;
var
   v: TJSONValue;
   arr: TJSONArray;
   obj: TJSONObject;
begin
   Result := '';
   v := aRoot.GetValue('radios');
   if (v = nil) or not (v is TJSONArray) then
      begin
      Exit;
      end;
   arr := TJSONArray(v);
   if arr.Count = 0 then
      begin
      Exit;
      end;
   obj := TJSONObject(arr.Items[0]);
   v := obj.GetValue('networkPasswordRef');
   if (v <> nil) and (v is TJSONString) then
      begin
      (* JSONText, NOT .Value -- fpjson's Value is a VARIANT, and letting it
        convert implicitly is the boundary bug uJSON's header warns about. *)
      Result := JSONText(v);
      end;
end;

procedure TRadioConfigStoreTests.Test_NetworkPasswordIsNeverWrittenToTheFile;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   root: TJSONObject;
   err, text: string;
begin
   BeginTest('Test_NetworkPasswordIsNeverWrittenToTheFile');
   (* THE WHOLE POINT, ASSERTED ON THE TEXT. Checking the member is absent
     would miss a password that reached the file some other way -- inside a
     command section, say -- so this searches the WHOLE document for the
     password's characters. *)
   store := TRadioConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name := 'K4 Remote';
      radio.NetworkPassword := 'p@ss w0rd!';
      CheckTrue(store.AddRadio(radio, err), 'added: ' + err);

      root := store.SaveToJSON;
      try
         text := root.ToJSON;
         CheckTrue(Pos('p@ss w0rd!', text) = 0,
                   'the password does not appear anywhere in the document');
         CheckTrue(PasswordRefIn(root) <> '',
                   'and a reference to it was written instead');
      finally
         root.Free;
      end;
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_NetworkPasswordComesBackFromTheVault;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   root: TJSONObject;
   err: string;
begin
   BeginTest('Test_NetworkPasswordComesBackFromTheVault');
   store := TRadioConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name := 'K4 Remote';
      radio.NetworkPassword := 'p@ss w0rd!';
      CheckTrue(store.AddRadio(radio, err), 'added: ' + err);
      root := store.SaveToJSON;
   finally
      store.Free;
   end;

   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         CheckEquals('p@ss w0rd!',
                     store.FindRadio('K4 Remote').NetworkPassword,
                     'round-trips through the vault, punctuation and all');
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_LegacyPlaintextPasswordIsReadThenMovedToTheVault;
var
   store: TRadioConfigStore;
   root, saved: TJSONObject;
   arr: TJSONArray;
   entry: TJSONObject;
begin
   BeginTest('Test_LegacyPlaintextPasswordIsReadThenMovedToTheVault');
   (* THE UPGRADE PATH, AND IT NEEDS NO FLAG DAY. A file written before any
     of this carries the password in the clear. It is read as-is, and the
     next save puts it in the vault and stops writing it. *)
   entry := TJSONObject.Create;
   entry.AddPair('id', 'radio-legacy-1');
   entry.AddPair('name', 'K4 Remote');
   entry.AddPair('networkPassword', 'oldsecret');

   arr := TJSONArray.Create;
   arr.AddElement(entry);

   root := TJSONObject.Create;
   root.AddPair('radios', arr);
   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         CheckEquals('oldsecret',
                     store.FindRadio('K4 Remote').NetworkPassword,
                     'the plaintext password is read, not discarded');

         saved := store.SaveToJSON;
         try
            CheckTrue(Pos('oldsecret', saved.ToJSON) = 0,
                      'and the next save stops writing it in the clear');
            CheckTrue(PasswordRefIn(saved) <> '',
                      'having put it in the vault');
         finally
            saved.Free;
         end;
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_DeletingARadioRemovesItsPassword;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   root: TJSONObject;
   err, reference, fetched: string;
begin
   BeginTest('Test_DeletingARadioRemovesItsPassword');
   (* AN OPERATOR WHO DELETES A RADIO MUST NOT BE ABLE TO FIND ITS PASSWORD
     IN CREDENTIAL MANAGER AFTERWARDS, and nothing else in TR4W would ever
     remove it. *)
   store := TRadioConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name := 'K4 Remote';
      radio.NetworkPassword := 'p@ss w0rd!';
      CheckTrue(store.AddRadio(radio, err), 'added: ' + err);

      root := store.SaveToJSON;
      try
         reference := PasswordRefIn(root);
      finally
         root.Free;
      end;
      CheckTrue(reference <> '', 'the password reached the vault');
      CheckTrue(FetchSecret(reference, fetched), 'and can be read back');

      CheckTrue(store.DeleteRadio('K4 Remote', err), 'deleted: ' + err);
      CheckFalse(FetchSecret(reference, fetched),
                 'the password went with the radio');
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_AnUnreadablePasswordKeepsItsReference;
var
   vault: TReadLockedKeychain;
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   root, saved: TJSONObject;
   err, reference, fetched: string;
begin
   BeginTest('Test_AnUnreadablePasswordKeepsItsReference');
   (* THE LOCKED-AT-STARTUP DEFECT, END TO END. The keyring is locked when
     the library loads, so the password reads empty; it unlocks before the
     next save. That save must neither delete the stored password nor drop
     its reference -- this store looks a password up ONLY through the
     reference, so a dropped one orphans the entry for good. *)
   vault := TReadLockedKeychain.Create;
   RegisterKeychainBackend(vault);
   root := nil;
   saved := nil;
   try
      store := TRadioConfigStore.Create;
      try
         radio := TRadioDefinition.Create;
         radio.Name := 'K4 Remote';
         radio.NetworkPassword := 'p@ss w0rd!';
         CheckTrue(store.AddRadio(radio, err), 'added: ' + err);
         root := store.SaveToJSON;
      finally
         store.Free;
      end;
      reference := PasswordRefIn(root);
      CheckTrue(reference <> '', 'the password reached the vault');

      vault.FailReads := True;
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         CheckEquals('', store.FindRadio('K4 Remote').NetworkPassword,
                     'a locked read leaves the password empty');

         vault.FailReads := False;
         saved := store.SaveToJSON;
      finally
         store.Free;
      end;

      CheckEquals(reference, PasswordRefIn(saved),
                  'the save keeps the reference');
      CheckTrue(vault.Holds(reference), 'and does not delete the entry');
      CheckTrue(FetchSecret(reference, fetched), 'which reads once unlocked');
      CheckEquals('p@ss w0rd!', fetched, 'as the original password');
   finally
      saved.Free;
      root.Free;
      InstallTestKeychain;
   end;
end;

procedure TRadioConfigStoreTests.Test_NoVaultMeansNoPasswordAnywhere;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   root: TJSONObject;
   err: string;
begin
   BeginTest('Test_NoVaultMeansNoPasswordAnywhere');
   (* A REFUSAL IS NOT A REASON TO FALL BACK. On a platform with no backend,
     or against a locked keyring, the password is kept for the session and
     asked for again -- it is not written to the file in the clear, and no
     dangling reference is left either. The next test's SetUp puts a working
     vault back. *)
   RegisterKeychainBackend(TRefusingKeychain.Create);

   store := TRadioConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name := 'K4 Remote';
      radio.NetworkPassword := 'p@ss w0rd!';
      CheckTrue(store.AddRadio(radio, err), 'added: ' + err);

      root := store.SaveToJSON;
      try
         CheckTrue(Pos('p@ss w0rd!', root.ToJSON) = 0,
                   'the password is not written in the clear');
         CheckEquals('', PasswordRefIn(root),
                     'and no reference is written to something that is not there');
      finally
         root.Free;
      end;
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_ClusterPasswordGoesToTheVaultToo;
var
   store: TRadioConfigStore;
   cluster: TClusterDefinition;
   root: TJSONObject;
begin
   BeginTest('Test_ClusterPasswordGoesToTheVaultToo');
   (* THE SAME RULE, THE SECOND PASSWORD IN THIS FILE. A cluster login is a
     credential on somebody else's server, and it was going into the document
     in the clear beside the radio's. *)
   store := TRadioConfigStore.Create;
   try
      cluster := TClusterDefinition.Create;
      cluster.Name     := 'W3LPL';
      cluster.Server   := 'w3lpl.net:7373';
      cluster.Password := 'c1uster p@ss';
      CheckTrue(store.AddCluster(cluster), 'the cluster was added');

      root := store.SaveToJSON;
   finally
      store.Free;
   end;

   try
      CheckTrue(Pos('c1uster p@ss', root.ToJSON) = 0,
                'the cluster password is not in the document');

      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         CheckEquals(1, store.ClusterCount, 'the cluster came back');
         CheckEquals('c1uster p@ss', store.Cluster(0).Password,
                     'and its password came back from the vault');
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

(* ------------------------------------------------------------------------
  AN EMPTY PASSWORD IN A LIBRARY (issue 392). A definition whose password was
  ALWAYS empty asks the vault nothing; one whose password was CLEARED still has
  its entry removed. See the rule in uKeychainJSON.
  ------------------------------------------------------------------------ *)

function CountingVaultCalls(const aVault: TReadLockedKeychain): integer;
begin
   Result := aVault.Reads + aVault.Writes + aVault.Deletes;
end;

function ClusterPasswordRefIn(const aRoot: TJSONObject): string;
var
   v: TJSONValue;
   arr: TJSONArray;
begin
   Result := '';
   v := aRoot.GetValue('clusters');
   if (v = nil) or not (v is TJSONArray) then
      begin
      Exit;
      end;
   arr := TJSONArray(v);
   if arr.Count = 0 then
      begin
      Exit;
      end;
   v := TJSONObject(arr.Items[0]).GetValue('passwordRef');
   if (v <> nil) and (v is TJSONString) then
      begin
      Result := JSONText(v);
      end;
end;

procedure TRadioConfigStoreTests.Test_AnEmptyLibraryPasswordAsksTheVaultNothing;
var
   vault: TReadLockedKeychain;
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   cluster: TClusterDefinition;
   logger, loggerBack: TExternalLoggerDefinition;
   root, loggerDoc: TJSONObject;
   err: string;
begin
   BeginTest('Test_AnEmptyLibraryPasswordAsksTheVaultNothing');
   (* THE FIRST START ON AN ACCOUNT WITH NO KEYRING. The setup wizard saves a
     radio, a cluster and a logger with no password; each used to ask the
     vault to delete an entry that could not exist, and on Linux each such
     call could wait. *)
   vault := TReadLockedKeychain.Create;
   RegisterKeychainBackend(vault);
   root := nil;
   loggerDoc := nil;
   logger := TExternalLoggerDefinition.Create;
   loggerBack := TExternalLoggerDefinition.Create;
   try
      store := TRadioConfigStore.Create;
      try
         radio := TRadioDefinition.Create;
         radio.Name := 'K4 Remote';
         CheckTrue(store.AddRadio(radio, err), 'added: ' + err);
         cluster := TClusterDefinition.Create;
         cluster.Name   := 'W3LPL';
         cluster.Server := 'w3lpl.net:7373';
         CheckTrue(store.AddCluster(cluster), 'the cluster was added');
         root := store.SaveToJSON;
      finally
         store.Free;
      end;
      CheckEquals(0, CountingVaultCalls(vault),
                  'saving a radio and a cluster with no password asks the vault nothing');
      CheckEquals('', PasswordRefIn(root), 'no radio reference is written');
      CheckEquals('', ClusterPasswordRefIn(root), 'no cluster reference is written');

      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         CheckEquals(0, CountingVaultCalls(vault), 'nor does loading them');
         FreeAndNil(root);
         root := store.SaveToJSON;
         CheckEquals(0, CountingVaultCalls(vault), 'nor a second save');
      finally
         store.Free;
      end;

      logger.Id := 'lg392';
      logger.Name := 'Club Log';
      logger.ProviderId := 'CLUBLOG';
      loggerDoc := logger.ToJSON;
      CheckEquals(0, CountingVaultCalls(vault),
                  'a logger with no key or password asks the vault nothing');
      loggerBack.LoadJSON(loggerDoc);
      CheckEquals(0, CountingVaultCalls(vault), 'nor does loading it');
   finally
      loggerBack.Free;
      logger.Free;
      loggerDoc.Free;
      root.Free;
      InstallTestKeychain;
   end;
end;

procedure TRadioConfigStoreTests.Test_AClearedRadioPasswordIsStillRemoved;
var
   vault: TReadLockedKeychain;
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   root, saved: TJSONObject;
   err, reference: string;
begin
   BeginTest('Test_AClearedRadioPasswordIsStillRemoved');
   (* THE OTHER HALF OF THE RULE. A password stored in an earlier session and
     cleared in this one is known only by the Ref the file carried; the
     clearing save must still remove the entry, or the operator could find it
     in the desktop's password manager afterwards. *)
   vault := TReadLockedKeychain.Create;
   RegisterKeychainBackend(vault);
   root := nil;
   saved := nil;
   try
      store := TRadioConfigStore.Create;
      try
         radio := TRadioDefinition.Create;
         radio.Name := 'K4 Remote';
         radio.NetworkPassword := 'p@ss w0rd!';
         CheckTrue(store.AddRadio(radio, err), 'added: ' + err);
         root := store.SaveToJSON;
      finally
         store.Free;
      end;
      reference := PasswordRefIn(root);
      CheckTrue(reference <> '', 'the password reached the vault');

      (* A NEW SESSION: a new vault forgets what this one stored, as a restart
        would. The entry is put straight into it, as the keyring would hold
        it from the earlier session. *)
      vault := TReadLockedKeychain.Create;
      RegisterKeychainBackend(vault);
      vault.WriteSecret(reference, 'p@ss w0rd!');
      CheckFalse(SecretMayBeStored(reference), 'nothing is known before the load');

      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         CheckEquals('p@ss w0rd!', store.FindRadio('K4 Remote').NetworkPassword,
                     'the password is read through its reference');
         store.FindRadio('K4 Remote').NetworkPassword := '';
         saved := store.SaveToJSON;
         CheckEquals(1, vault.Deletes, 'the cleared password is removed once');
         CheckFalse(vault.Holds(reference), 'and the vault no longer has it');
         CheckEquals('', PasswordRefIn(saved), 'and no reference is written');

         FreeAndNil(saved);
         saved := store.SaveToJSON;
         CheckEquals(1, vault.Deletes, 'the next save does not ask again');
      finally
         store.Free;
      end;

      (* THE SAME SESSION: stored, then cleared before any restart. *)
      FreeAndNil(saved);
      store := TRadioConfigStore.Create;
      try
         radio := TRadioDefinition.Create;
         radio.Name := 'IC-9700';
         radio.NetworkPassword := 'second';
         CheckTrue(store.AddRadio(radio, err), 'added: ' + err);
         saved := store.SaveToJSON;
         reference := PasswordRefIn(saved);
         CheckTrue(vault.Holds(reference), 'stored');
         radio.NetworkPassword := '';
         FreeAndNil(saved);
         saved := store.SaveToJSON;
         CheckFalse(vault.Holds(reference), 'and removed when cleared in the same session');
      finally
         store.Free;
      end;
   finally
      saved.Free;
      root.Free;
      InstallTestKeychain;
   end;
end;

function NewCluster(const aName, aServer: string): TClusterDefinition;
begin
   Result := TClusterDefinition.Create;
   Result.Name   := aName;
   Result.Server := aServer;
end;

(* Issue 514: a name passing through the active cluster's must not take the
  choice with it, and a rename must not move a password. *)
procedure TRadioConfigStoreTests.Test_TheActiveClusterIsAnId;
var
   store, back: TRadioConfigStore;
   first, second: TClusterDefinition;
   root: TJSONObject;
   reference: string;
begin
   BeginTest('Test_TheActiveClusterIsAnId');
   root := nil;
   store := TRadioConfigStore.Create;
   back := TRadioConfigStore.Create;
   try
      first  := NewCluster('Cluster', 'a.example.com:7300');
      second := NewCluster('Cluster 2', 'b.example.com:7300');
      CheckTrue(store.AddCluster(first), 'one');
      CheckTrue(store.AddCluster(second), 'two');
      store.ActiveClusterName := 'cluster';
      CheckTrue(store.ActiveCluster = first, 'chosen by name');

      second.Name := 'Cluster';
      CheckTrue(store.ActiveCluster = first, 'another of that name takes nothing');
      second.Name := 'Backup';
      first.Name := 'Main';
      CheckTrue(store.ActiveCluster = first, 'and a rename keeps the choice');
      CheckEquals('Main', store.ActiveClusterName, 'under its new name');

      first.Password := 'c1uster p@ss';
      root := store.SaveToJSON;
      reference := ClusterPasswordRefIn(root);
      back.LoadFromJSON(root);
      CheckEquals('Main', back.ActiveClusterName, 'the file holds the choice');
      CheckEquals(first.Id, back.ActiveClusterId, 'by id');
      back.Cluster(0).Name := 'Renamed';
      FreeAndNil(root);
      root := back.SaveToJSON;
      CheckEquals(reference, ClusterPasswordRefIn(root), 'a rename keeps the vault entry');

      back.DeleteCluster(0);
      CheckTrue(back.ActiveCluster = nil, 'deleting the active one chooses none');
   finally
      root.Free;
      back.Free;
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_AnOldClusterFileKeepsItsActiveClusterAndPassword;
var
   vault: TReadLockedKeychain;
   store: TRadioConfigStore;
   root, saved: TJSONObject;
begin
   BeginTest('Test_AnOldClusterFileKeepsItsActiveClusterAndPassword');
   vault := TReadLockedKeychain.Create;
   RegisterKeychainBackend(vault);
   vault.WriteSecret('Clusters.Home.Password', 'c1uster p@ss');
   saved := nil;
   root := TJSONObject.ParseJSONValue(
      '{"general":{"activeCluster":"Home"},"clusters":[' +
      '{"name":"Home","server":"a.example.com:7300","passwordRef":"Clusters.Home.Password"},' +
      '{"name":"Home","server":"b.example.com:7300"},' +
      '{"name":"Other","server":"c.example.com:7300"}]}') as TJSONObject;
   store := TRadioConfigStore.Create;
   try
      store.LoadFromJSON(root);
      CheckEquals(3, store.ClusterCount, 'a second one of the same name is kept');
      CheckEquals('Home 2', store.Cluster(1).Name, 'under a name of its own');
      CheckTrue(store.ActiveCluster = store.Cluster(0), 'the name finds the active one');
      CheckEquals('c1uster p@ss', store.Cluster(0).Password, 'with its password');

      store.Cluster(0).Name := 'Station';
      saved := store.SaveToJSON;
      CheckEquals('Clusters.Home.Password', ClusterPasswordRefIn(saved),
                  'renamed, the password stays where it was');
      CheckTrue(vault.Holds('Clusters.Home.Password'), 'in the vault');
      store.DeleteCluster(0);
      CheckFalse(vault.Holds('Clusters.Home.Password'), 'and goes with the cluster');
   finally
      store.Free;
      saved.Free;
      root.Free;
      InstallTestKeychain;
   end;
end;

procedure TRadioConfigStoreTests.Test_AClearedClusterPasswordIsStillRemoved;
var
   vault: TReadLockedKeychain;
   store: TRadioConfigStore;
   cluster: TClusterDefinition;
   root, saved: TJSONObject;
   reference: string;
begin
   BeginTest('Test_AClearedClusterPasswordIsStillRemoved');
   vault := TReadLockedKeychain.Create;
   RegisterKeychainBackend(vault);
   root := nil;
   saved := nil;
   try
      store := TRadioConfigStore.Create;
      try
         cluster := TClusterDefinition.Create;
         cluster.Name     := 'W3LPL';
         cluster.Server   := 'w3lpl.net:7373';
         cluster.Password := 'c1uster p@ss';
         CheckTrue(store.AddCluster(cluster), 'the cluster was added');
         root := store.SaveToJSON;
      finally
         store.Free;
      end;
      reference := ClusterPasswordRefIn(root);
      CheckTrue(reference <> '', 'the password reached the vault');

      (* A NEW SESSION, the entry already in its vault. *)
      vault := TReadLockedKeychain.Create;
      RegisterKeychainBackend(vault);
      vault.WriteSecret(reference, 'c1uster p@ss');

      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         store.Cluster(0).Password := '';
         saved := store.SaveToJSON;
         CheckEquals(1, vault.Deletes, 'the cleared password is removed');
         CheckFalse(vault.Holds(reference), 'and the vault no longer has it');
         CheckEquals('', ClusterPasswordRefIn(saved), 'and no reference is written');
      finally
         store.Free;
      end;
   finally
      saved.Free;
      root.Free;
      InstallTestKeychain;
   end;
end;

procedure TRadioConfigStoreTests.Test_AClearedLoggerKeyIsStillRemoved;
var
   vault: TReadLockedKeychain;
   first, back: TExternalLoggerDefinition;
   doc, saved: TJSONObject;
   reference: string;
begin
   BeginTest('Test_AClearedLoggerKeyIsStillRemoved');
   (* uExternalLoggerConfig gates on ApiKeyProtected itself; this pins that
     the gate and uKeychainJSON's agree on a cleared key. *)
   vault := TReadLockedKeychain.Create;
   RegisterKeychainBackend(vault);
   doc := nil;
   saved := nil;
   first := TExternalLoggerDefinition.Create;
   back := TExternalLoggerDefinition.Create;
   try
      first.Id := 'lg392';
      first.Name := 'Club Log';
      first.ProviderId := 'CLUBLOG';
      first.ApiKey := 'the-key';
      doc := first.ToJSON;
      reference := JSONGetStr(doc, 'apiKeyRef', '');
      CheckTrue(reference <> '', 'the key reached the vault');

      vault := TReadLockedKeychain.Create;
      RegisterKeychainBackend(vault);
      vault.WriteSecret(reference, 'the-key');

      back.LoadJSON(doc);
      CheckEquals('the-key', back.ApiKey, 'the key is read through its reference');
      back.ApiKey := '';
      saved := back.ToJSON;
      CheckEquals(1, vault.Deletes, 'the cleared key is removed');
      CheckFalse(vault.Holds(reference), 'and the vault no longer has it');
   finally
      back.Free;
      first.Free;
      saved.Free;
      doc.Free;
      InstallTestKeychain;
   end;
end;

{ ------------------------------------------------------ names and edits --- }

(* Duplicate used to copy the id, so a profile using one radio showed both as
  in use (NY4I, 2026-12-04). *)
procedure TRadioConfigStoreTests.Test_ADuplicateHasItsOwnId;
var
   store: TRadioConfigStore;
   original, copy: TRadioDefinition;
   err: string;
begin
   BeginTest('Test_ADuplicateHasItsOwnId');
   store := TRadioConfigStore.Create;
   try
      original := TRadioDefinition.Create;
      original.Name := 'TCI';
      CheckTrue(store.AddRadio(original, err), 'added: ' + err);
      copy := store.DuplicateRadio(original, err);
      CheckTrue(copy <> nil, 'duplicated: ' + err);
      CheckTrue(copy.Id <> original.Id, 'the copy has its own id');
      CheckTrue(copy.Name <> original.Name, 'and its own name');
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_AddRejectsBlankAndDuplicateNames;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   err: string;
begin
   BeginTest('Test_AddRejectsBlankAndDuplicateNames');
   store := TRadioConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name := '   ';
      CheckFalse(store.AddRadio(radio, err), 'a blank name is refused');
      CheckTrue(err <> '', 'and says why');
      radio.Free;   // refused, so the caller still owns it

      radio := TRadioDefinition.Create;
      radio.Name := 'K3';
      CheckTrue(store.AddRadio(radio, err), 'first K3 accepted');

      radio := TRadioDefinition.Create;
      radio.Name := 'K3';
      CheckFalse(store.AddRadio(radio, err), 'second K3 refused');
      radio.Free;

      CheckEquals(1, store.RadioCount, 'only one radio is in the store');
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_NameMatchingIsCaseInsensitive;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   err: string;
begin
   BeginTest('Test_NameMatchingIsCaseInsensitive');
   // An operator typing 'k3' means the 'K3' they already defined.  A store
   // holding both would be a trap, and a lookup that missed would be worse.
   store := TRadioConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name := 'K3';
      store.AddRadio(radio, err);

      CheckTrue(store.FindRadio('k3') <> nil,   'lower case finds it');
      CheckTrue(store.FindRadio(' K3 ') <> nil, 'surrounding space is trimmed');

      radio := TRadioDefinition.Create;
      radio.Name := 'k3';
      CheckFalse(store.AddRadio(radio, err), 'a differently-cased duplicate is refused');
      radio.Free;
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_RenameFixesProfileReferences;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   prof: TStationProfile;
   err: string;
begin
   BeginTest('Test_RenameFixesProfileReferences');
   // Profiles refer to radios BY NAME, so a rename that does not fix the
   // references leaves a profile silently pointing at nothing.
   store := TRadioConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name := 'K3';
      store.AddRadio(radio, err);

      radio := TRadioDefinition.Create;
      radio.Name := 'IC-7100';
      store.AddRadio(radio, err);

      prof := TStationProfile.Create;
      prof.Name       := 'Home';
      store.SetProfileRadioByName(prof, 1, 'K3');
      store.SetProfileRadioByName(prof, 2, 'IC-7100');
      store.AddProfile(prof, err);

      CheckTrue(store.RenameRadio('K3', 'K3 (loaner)', err), 'renamed: ' + err);
      CheckEquals('K3 (loaner)', prof.Radio1Name, 'slot one reference followed');
      CheckEquals('IC-7100',     prof.Radio2Name, 'the other slot is untouched');
      CheckTrue(store.FindRadio('K3') = nil, 'the old name is gone');
      CheckTrue(store.FindRadio('K3 (loaner)') <> nil, 'the new name resolves');
      CheckTrue(store.Validate(err), 'the store is still valid: ' + err);
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_RenameToTakenNameRefused;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   err: string;
begin
   BeginTest('Test_RenameToTakenNameRefused');
   store := TRadioConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name := 'K3';
      store.AddRadio(radio, err);
      radio := TRadioDefinition.Create;
      radio.Name := 'K4';
      store.AddRadio(radio, err);

      CheckFalse(store.RenameRadio('K3', 'K4', err), 'refused');
      CheckTrue(err <> '', 'and says why');
      CheckTrue(store.FindRadio('K3') <> nil, 'the original name survives');
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_RenameToADifferentSpellingOfItselfAllowed;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   err: string;
begin
   BeginTest('Test_RenameToADifferentSpellingOfItselfAllowed');
   // Recasing your own radio is legitimate; only a DIFFERENT radio holding the
   // name is a collision.  Getting this wrong makes 'k3' -> 'K3' impossible.
   store := TRadioConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name := 'k3';
      store.AddRadio(radio, err);

      CheckTrue(store.RenameRadio('k3', 'K3', err), 'recasing allowed: ' + err);
      CheckEquals('K3', store.Radio(0).Name, 'the new spelling took');
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_DeleteReferencedRadioRefused;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   prof: TStationProfile;
   err: string;
begin
   BeginTest('Test_DeleteReferencedRadioRefused');
   store := TRadioConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name := 'K3';
      store.AddRadio(radio, err);

      prof := TStationProfile.Create;
      prof.Name       := 'Home';
      store.SetProfileRadioByName(prof, 1, 'K3');
      store.AddProfile(prof, err);

      CheckFalse(store.DeleteRadio('K3', err), 'refused while a profile uses it');
      // The message must NAME the profile -- "cannot delete" with no reason is
      // the kind of refusal that makes people delete the ini by hand.
      CheckTrue(Pos('Home', err) > 0, 'the message names the profile: ' + err);
      CheckEquals(1, store.RadioCount, 'still there');
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_DeleteUnreferencedRadioAllowed;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   err: string;
begin
   BeginTest('Test_DeleteUnreferencedRadioAllowed');
   store := TRadioConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name := 'Spare 706';
      store.AddRadio(radio, err);

      CheckTrue(store.DeleteRadio('Spare 706', err), 'deleted: ' + err);
      CheckEquals(0, store.RadioCount, 'gone');
      CheckFalse(store.DeleteRadio('Spare 706', err), 'deleting it twice is refused');
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_DeleteActiveProfileClearsActiveName;
var
   store: TRadioConfigStore;
   prof: TStationProfile;
   err: string;
begin
   BeginTest('Test_DeleteActiveProfileClearsActiveName');
   // Refusing to delete the active profile would leave the operator unable to
   // remove one without first activating another.  Allowed -- but the active
   // name must be cleared, or the store fails Validate afterwards.
   store := TRadioConfigStore.Create;
   try
      prof := TStationProfile.Create;
      prof.Name := 'Portable';
      store.AddProfile(prof, err);
      store.ActiveProfileName := 'Portable';

      CheckTrue(store.DeleteProfile('Portable', err), 'deleted: ' + err);
      CheckEquals('', store.ActiveProfileName, 'active name cleared');
      CheckTrue(store.Validate(err), 'and the store is still valid: ' + err);
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_UniqueRadioNameDedupes;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   err: string;
begin
   BeginTest('Test_UniqueRadioNameDedupes');
   store := TRadioConfigStore.Create;
   try
      CheckEquals('K3', store.UniqueRadioName('K3'), 'unused name comes back as is');

      radio := TRadioDefinition.Create;
      radio.Name := 'K3';
      store.AddRadio(radio, err);
      CheckEquals('K3 (2)', store.UniqueRadioName('K3'), 'second gets a suffix');

      radio := TRadioDefinition.Create;
      radio.Name := 'K3 (2)';
      store.AddRadio(radio, err);
      CheckEquals('K3 (3)', store.UniqueRadioName('K3'), 'and keeps counting');

      CheckEquals('Radio', store.UniqueRadioName('  '), 'a blank base gets a stem');
   finally
      store.Free;
   end;
end;

{ ------------------------------------------------------------- validate --- }

procedure TRadioConfigStoreTests.Test_ValidateCatchesDanglingReference;
var
   store: TRadioConfigStore;
   prof: TStationProfile;
   err: string;
begin
   BeginTest('Test_ValidateCatchesDanglingReference');
   store := TRadioConfigStore.Create;
   try
      prof := TStationProfile.Create;
      prof.Name       := 'Home';
      { A DANGLING REFERENCE IS NOW A DANGLING ID. A name that matches no
        radio leaves the slot empty, which is not an error -- the reference is
        the id, so that is what has to be made to point at nothing. }
      prof.Radio1Id   := 'no-such-radio-id';
      prof.Radio1Name := 'A Radio That Is Gone';
      store.AddProfile(prof, err);

      CheckFalse(store.Validate(err), 'caught');
      CheckTrue(Pos('A Radio That Is Gone', err) > 0,
                'the message names the missing radio: ' + err);
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_ValidateCatchesSameRadioInBothSlots;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   prof: TStationProfile;
   err: string;
begin
   BeginTest('Test_ValidateCatchesSameRadioInBothSlots');
   // One definition in both slots is not SO2R; it is one radio whose port
   // would be opened twice.
   store := TRadioConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name := 'K3';
      store.AddRadio(radio, err);

      prof := TStationProfile.Create;
      prof.Name       := 'Home';
      store.SetProfileRadioByName(prof, 1, 'K3');
      store.SetProfileRadioByName(prof, 2, 'K3');
      store.AddProfile(prof, err);

      CheckFalse(store.Validate(err), 'caught');
      CheckTrue(Pos('both slots', err) > 0, 'the message explains: ' + err);
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_ValidateCatchesSerialPortCollision;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   prof: TStationProfile;
   err: string;
begin
   BeginTest('Test_ValidateCatchesSerialPortCollision');
   // Two different serial radios on one COM port: the second open fails and
   // that radio silently never answers.  Better caught here than on the air.
   store := TRadioConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name        := 'K3';
      radio.Transport   := rtSerial;
      radio.ControlPort := 'SERIAL 5';
      store.AddRadio(radio, err);

      radio := TRadioDefinition.Create;
      radio.Name        := 'IC-7100';
      radio.Transport   := rtSerial;
      radio.ControlPort := 'serial 5';   // same port, different spelling
      store.AddRadio(radio, err);

      prof := TStationProfile.Create;
      prof.Name       := 'Home';
      store.SetProfileRadioByName(prof, 1, 'K3');
      store.SetProfileRadioByName(prof, 2, 'IC-7100');
      store.AddProfile(prof, err);

      CheckFalse(store.Validate(err), 'caught despite the casing difference');
      CheckTrue(Pos('SERIAL 5', err) > 0, 'the message names the port: ' + err);
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_ValidateAllowsNetworkRadiosSharingNothing;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   prof: TStationProfile;
   err: string;
begin
   BeginTest('Test_ValidateAllowsNetworkRadiosSharingNothing');
   // Both radios carry ControlPort='NONE' (the default).  'NONE' is not a
   // port, so two of them must NOT read as a collision -- this is the false
   // positive that would make every network SO2R profile invalid.
   store := TRadioConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name      := 'K4 Remote';
      radio.Transport := rtNetwork;
      radio.IPAddress := '192.168.73.108';
      store.AddRadio(radio, err);

      radio := TRadioDefinition.Create;
      radio.Name      := 'Flex Remote';
      radio.Transport := rtNetwork;
      radio.IPAddress := '192.168.73.9';
      store.AddRadio(radio, err);

      prof := TStationProfile.Create;
      prof.Name        := 'Remote SO2R';
      store.SetProfileRadioByName(prof, 1, 'K4 Remote');
      store.SetProfileRadioByName(prof, 2, 'Flex Remote');
      prof.TwoRadioMode := True;
      store.AddProfile(prof, err);
      store.ActiveProfileName := 'Remote SO2R';

      CheckTrue(store.Validate(err), 'valid: ' + err);
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_ValidateCatchesMissingActiveProfile;
var
   store: TRadioConfigStore;
   err: string;
begin
   BeginTest('Test_ValidateCatchesMissingActiveProfile');
   // An active-profile name that names nothing would activate nothing, with no
   // visible cause at all.
   store := TRadioConfigStore.Create;
   try
      store.ActiveProfileName := 'Nonexistent';
      CheckFalse(store.Validate(err), 'caught');
      CheckTrue(Pos('Nonexistent', err) > 0, 'names it: ' + err);
   finally
      store.Free;
   end;
end;

{ ----------------------------------------------------------- first run ---- }

procedure TRadioConfigStoreTests.Test_SeedFromLegacyIniBuildsBothSlots;
var
   store: TRadioConfigStore;
   ini: TMemIniFile;
   radio: TRadioDefinition;
   prof: TStationProfile;
   err: string;
begin
   BeginTest('Test_SeedFromLegacyIniBuildsBothSlots');
   // First open of the new dialog: the operator's existing configuration
   // becomes two definitions and a Default profile, without them retyping it.
   ini := MakeLegacyIni;
   store := TRadioConfigStore.Create;
   try
      CheckTrue(TRadioConfigStore.LegacyIniHasRadios(ini), 'legacy radios detected');
      store.SeedFromLegacyIni(ini);

      CheckEquals(2, store.RadioCount, 'both slots seeded');

      radio := store.FindRadio('Shack IC-7100');
      CheckTrue(radio <> nil, 'slot one took the operator''s RADIO ONE NAME');
      if radio <> nil then
         begin
         CheckEquals('IC7100',    radio.RegistryId,  'RegistryId from TYPE');
         CheckEquals('SERIAL 17', radio.ControlPort, 'ControlPort');
         CheckEquals(19200,       radio.BaudRate,    'BaudRate');
         CheckEquals('8N1',       radio.SerialFormat, 'SerialFormat');
         CheckEquals('ALWAYS ON', radio.CatRTS,      'CatRTS');
         CheckEquals(136,         radio.ReceiverAddress, 'ReceiverAddress');
         CheckEquals('SERIAL 3',  radio.KeyerOutputPort,
                     'KEYER RADIO ONE OUTPUT PORT -- the backwards spelling');
         CheckTrue(radio.CWByCAT,       'CWByCAT');
         CheckTrue(radio.CWSpeedSync,   'CWSpeedSync');
         CheckTrue(radio.PollingEnable, 'POLL RADIO ONE = TRUE');
         CheckEquals(Ord(rtSerial), Ord(radio.Transport), 'serial transport');
         end;

      // Slot two has no RADIO TWO NAME, so the id is the fallback name.
      radio := store.FindRadio('K3');
      CheckTrue(radio <> nil, 'slot two named from its type');
      if radio <> nil then
         begin
         CheckEquals('SERIAL 5', radio.ControlPort, 'ControlPort');
         CheckEquals(38400,      radio.BaudRate,    'BaudRate');
         CheckEquals('SERIAL 6', radio.KeyerOutputPort, 'keyer port');
         CheckFalse(radio.PollingEnable, 'POLL RADIO TWO = FALSE is honoured');
         end;

      prof := store.FindProfile('Default');
      CheckTrue(prof <> nil, 'a Default profile was created');
      if prof <> nil then
         begin
         CheckEquals('Shack IC-7100', prof.Radio1Name, 'slot one');
         CheckEquals('K3',            prof.Radio2Name, 'slot two');
         CheckFalse(prof.TwoRadioModeStated, 'two radios do not say two radio mode');
         // Slot one keys by CAT, so its CW output is CAT rather than the port.
         CheckEquals(CWOUTPUT_CAT, prof.CWOutput1, 'CW output follows CW BY CAT');
         CheckEquals('SERIAL 6',   prof.CWOutput2, 'slot two keys on its keyer port');
         CheckTrue(prof.SpeedSync1, 'SpeedSync1');
         end;

      CheckEquals('Default', store.ActiveProfileName, 'and it is active');
      CheckTrue(store.Validate(err), 'the seeded store is valid: ' + err);
   finally
      store.Free;
      ini.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_SeedSkipsUnconfiguredSlot;
var
   store: TRadioConfigStore;
   ini: TMemIniFile;
   prof: TStationProfile;
begin
   BeginTest('Test_SeedSkipsUnconfiguredSlot');
   // One radio is the common case.  TYPE=NONE must not become a definition.
   ini := NewTempIni;
   store := TRadioConfigStore.Create;
   try
      ini.WriteString('Radio', 'RADIO ONE TYPE',         'K3');
      ini.WriteString('Radio', 'RADIO ONE CONTROL PORT', 'SERIAL 5');
      ini.WriteString('Radio', 'RADIO TWO TYPE',         'NONE');

      store.SeedFromLegacyIni(ini);

      CheckEquals(1, store.RadioCount, 'only the configured slot');
      prof := store.FindProfile('Default');
      CheckTrue(prof <> nil, 'profile created');
      if prof <> nil then
         begin
         CheckEquals('K3', prof.Radio1Name, 'slot one filled');
         CheckEquals('',   prof.Radio2Name, 'slot two left empty');
         CheckFalse(prof.TwoRadioModeStated, 'nor does one say it is off');
         end;
   finally
      store.Free;
      ini.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_SeedWithNoRadiosProducesEmptyStore;
var
   store: TRadioConfigStore;
   ini: TMemIniFile;
begin
   BeginTest('Test_SeedWithNoRadiosProducesEmptyStore');
   // A brand-new installation.  Seeding must produce nothing at all -- not an
   // empty 'Default' profile pointing at no radios, which would then have to
   // be explained in the UI.
   ini := NewTempIni;
   store := TRadioConfigStore.Create;
   try
      ini.WriteString('Radio', 'RADIO ONE TYPE', 'NONE');
      ini.WriteString('Radio', 'RADIO TWO TYPE', 'NONE');

      CheckFalse(TRadioConfigStore.LegacyIniHasRadios(ini), 'nothing to seed from');
      store.SeedFromLegacyIni(ini);
      CheckEquals(0, store.RadioCount,   'no radios');
      CheckEquals(0, store.ProfileCount, 'and no profile');
   finally
      store.Free;
      ini.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_SeedInfersNetworkTransport;
var
   store: TRadioConfigStore;
   ini: TMemIniFile;
   radio: TRadioDefinition;
begin
   BeginTest('Test_SeedInfersNetworkTransport');
   // The legacy ini has no transport key; the legacy code infers it the same
   // way -- no serial port but an IP address means network.
   ini := NewTempIni;
   store := TRadioConfigStore.Create;
   try
      ini.WriteString('Radio', 'RADIO ONE TYPE',             'K4');
      ini.WriteString('Radio', 'RADIO ONE NAME',             'K4D');
      ini.WriteString('Radio', 'RADIO ONE CONTROL PORT',     'NONE');
      ini.WriteString('Radio', 'RADIO ONE IP ADDRESS',       '192.168.73.108');
      ini.WriteString('Radio', 'RADIO ONE TCP PORT',         '9200');
      ini.WriteString('Radio', 'RADIO ONE NETWORK USERNAME', 'ny4i');
      ini.WriteString('Radio', 'RADIO ONE NETWORK PASSWORD', 'secret');

      store.SeedFromLegacyIni(ini);
      radio := store.FindRadio('K4D');
      CheckTrue(radio <> nil, 'seeded');
      if radio <> nil then
         begin
         CheckEquals(Ord(rtNetwork), Ord(radio.Transport), 'inferred as network');
         CheckEquals('192.168.73.108', radio.IPAddress, 'IPAddress');
         CheckEquals(9200,             radio.TCPPort,   'TCPPort');
         CheckEquals('ny4i',           radio.NetworkUsername, 'username');
         CheckEquals('secret',         radio.NetworkPassword, 'password');
         CheckEquals('K4D [192.168.73.108:9200]', radio.DisplaySummary,
                     'DisplaySummary reads as the plan specified');
         end;
   finally
      store.Free;
      ini.Free;
   end;
end;

// The spelling the program ACTUALLY writes.  Test_SeedInfersNetworkTransport
// above covers 'NONE' + IP, the pre-2026-08-05 convention -- and covering only
// that is how this defect survived: the writer moved to 'TCP/IP' and the reader
// did not, so a correctly-configured network K4 seeded as SERIAL with its IP
// still attached.  The editor then opened it on the Serial tab, found no
// matching port, and saved CONTROL PORT=NONE over the definition.
procedure TRadioConfigStoreTests.Test_SeedInfersNetworkFromTcpIpControlPort;
var
   store: TRadioConfigStore;
   ini: TMemIniFile;
   radio: TRadioDefinition;
begin
   BeginTest('Test_SeedInfersNetworkFromTcpIpControlPort');
   ini := NewTempIni;
   store := TRadioConfigStore.Create;
   try
      ini.WriteString('Radio', 'RADIO ONE TYPE',         'K4');
      ini.WriteString('Radio', 'RADIO ONE NAME',         'K4-278');
      ini.WriteString('Radio', 'RADIO ONE CONTROL PORT', 'TCP/IP');
      ini.WriteString('Radio', 'RADIO ONE IP ADDRESS',   '192.168.73.108');
      ini.WriteString('Radio', 'RADIO ONE TCP PORT',     '9200');

      store.SeedFromLegacyIni(ini);
      radio := store.FindRadio('K4-278');
      CheckTrue(radio <> nil, 'seeded');
      if radio <> nil then
         begin
         CheckEquals(Ord(rtNetwork), Ord(radio.Transport),
            'CONTROL PORT=TCP/IP must seed as NETWORK.  Read as serial, the '
            + 'radio loses its network identity while keeping its IP, and the '
            + 'factory then refuses to build a driver for it.');
         CheckEquals('192.168.73.108', radio.IPAddress, 'IPAddress');
         CheckEquals(9200,             radio.TCPPort,   'TCPPort');
         end;
   finally
      store.Free;
      ini.Free;
   end;
end;

// THE TEST THAT WOULD HAVE CAUGHT IT, and the one that keeps the two halves
// honest from here on: render a definition the way the program renders it, feed
// exactly those keys back through seeding, and require the radio to come out
// the same.  Neither side is allowed to be the reference for the other -- the
// keys come from RenderRadioKeys, so changing how a network radio is spelled
// fails here rather than silently converting operators' radios to serial.
procedure TRadioConfigStoreTests.Test_NetworkRadioSurvivesRenderThenSeed;
var
   store: TRadioConfigStore;
   ini: TMemIniFile;
   source, seeded: TRadioDefinition;
   rendered: TConfigKeyValues;
   typeRendering: TRadioTypeRendering;
   i: integer;
begin
   BeginTest('Test_NetworkRadioSurvivesRenderThenSeed');
   ini := NewTempIni;
   store := TRadioConfigStore.Create;
   source := TRadioDefinition.Create;
   try
      source.Name       := 'K4-278';
      source.RegistryId := 'K4';
      source.Transport  := rtNetwork;
      source.IPAddress  := '192.168.73.108';
      source.TCPPort    := 9200;
      source.BaudRate   := 38400;

      // A real rendering, not Default().  With an empty LegacyTypeName the
      // renderer writes RADIO ONE TYPE='' and seeding correctly treats the slot
      // as unconfigured -- which made the first version of this test fail for a
      // reason that had nothing to do with transport.
      typeRendering := Default(TRadioTypeRendering);
      typeRendering.LegacyTypeName := 'K4';

      rendered := RenderRadioKeys(1, source, typeRendering, nil);
      for i := 0 to High(rendered) do
         begin
         ini.WriteString('Radio', rendered[i].Key, rendered[i].Value);
         end;
      // The name is not part of the rendered set in every path; seeding needs
      // one to find the radio by.
      ini.WriteString('Radio', 'RADIO ONE NAME', source.Name);

      store.SeedFromLegacyIni(ini);
      seeded := store.FindRadio('K4-278');
      CheckTrue(seeded <> nil, 'the rendered radio seeds back');
      if seeded <> nil then
         begin
         CheckEquals(Ord(rtNetwork), Ord(seeded.Transport),
            'a NETWORK radio must still be NETWORK after render -> seed.  If '
            + 'this fails, the renderer and the seeder disagree about how a '
            + 'network radio is spelled, and every operator with a network rig '
            + 'silently gets a serial definition on migration.');
         CheckEquals(source.IPAddress, seeded.IPAddress, 'IPAddress survived');
         CheckEquals(source.TCPPort,   seeded.TCPPort,   'TCPPort survived');
         end;
   finally
      source.Free;
      store.Free;
      ini.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_SeedUsesFactoryIdAndLegacyNetworkNames;
var
   store: TRadioConfigStore;
   ini: TMemIniFile;
   radio: TRadioDefinition;
begin
   BeginTest('Test_SeedUsesFactoryIdAndLegacyNetworkNames');
   // A factory (string-id) radio writes TYPE=NONE and puts the real identity in
   // FACTORY ID -- so reading TYPE alone would skip the slot entirely.  The
   // same ini is old enough to still use the ICOM-prefixed network key names
   // that issue #904 replaced.
   ini := NewTempIni;
   store := TRadioConfigStore.Create;
   try
      ini.WriteString('Radio', 'RADIO ONE TYPE',                  'NONE');
      ini.WriteString('Radio', 'RADIO ONE FACTORY ID',            'IC7300');
      ini.WriteString('Radio', 'RADIO ONE CONTROL PORT',          'SERIAL 9');
      ini.WriteString('Radio', 'RADIO ONE ICOM NETWORK USERNAME', 'olduser');
      ini.WriteString('Radio', 'RADIO ONE ICOM NETWORK PASSWORD', 'oldpass');

      CheckTrue(TRadioConfigStore.LegacyIniHasRadios(ini),
                'a FACTORY-ID-only slot counts as configured');

      store.SeedFromLegacyIni(ini);
      radio := store.FindRadio('IC7300');
      CheckTrue(radio <> nil, 'seeded from FACTORY ID');
      if radio <> nil then
         begin
         CheckEquals('IC7300',  radio.RegistryId, 'RegistryId is the factory id');
         CheckEquals('olduser', radio.NetworkUsername, 'legacy username key read');
         CheckEquals('oldpass', radio.NetworkPassword, 'legacy password key read');
         end;
   finally
      store.Free;
      ini.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_SeedDedupesIdenticalSlotNames;
var
   store: TRadioConfigStore;
   ini: TMemIniFile;
   prof: TStationProfile;
begin
   BeginTest('Test_SeedDedupesIdenticalSlotNames');
   // Two of the same model, or two slots named the same thing, is a real SO2R
   // setup.  Without deduping, the second AddRadio is refused and slot two
   // vanishes silently.
   ini := NewTempIni;
   store := TRadioConfigStore.Create;
   try
      ini.WriteString('Radio', 'RADIO ONE TYPE',         'K3');
      ini.WriteString('Radio', 'RADIO ONE CONTROL PORT', 'SERIAL 5');
      ini.WriteString('Radio', 'RADIO TWO TYPE',         'K3');
      ini.WriteString('Radio', 'RADIO TWO CONTROL PORT', 'SERIAL 6');

      store.SeedFromLegacyIni(ini);

      CheckEquals(2, store.RadioCount, 'both slots survived');
      CheckTrue(store.FindRadio('K3') <> nil,     'first keeps the plain name');
      CheckTrue(store.FindRadio('K3 (2)') <> nil, 'second was deduped');

      prof := store.FindProfile('Default');
      CheckTrue(prof <> nil, 'profile created');
      if prof <> nil then
         begin
         CheckEquals('K3',     prof.Radio1Name, 'slot one reference');
         CheckEquals('K3 (2)', prof.Radio2Name, 'slot two points at the deduped name');
         end;
   finally
      store.Free;
      ini.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_LegacyIniHasRadiosDetectsFactoryOnlySlot;
var
   ini: TMemIniFile;
begin
   BeginTest('Test_LegacyIniHasRadiosDetectsFactoryOnlySlot');
   ini := NewTempIni;
   try
      CheckFalse(TRadioConfigStore.LegacyIniHasRadios(ini), 'an empty ini has none');

      ini.WriteString('Radio', 'RADIO ONE TYPE', 'NONE');
      CheckFalse(TRadioConfigStore.LegacyIniHasRadios(ini), 'TYPE=NONE is not a radio');

      // Slot TWO only -- the scan must not stop at slot one.
      ini.WriteString('Radio', 'RADIO TWO TYPE', 'TS590');
      CheckTrue(TRadioConfigStore.LegacyIniHasRadios(ini), 'slot two alone counts');
   finally
      ini.Free;
   end;
end;

(* ISSUE 443: a [Radio] section with a CAT port, a keyer port and the keyer
  line on RTS -- the shape of the station whose settings were lost when the ini
  was removed before the library was built from it. Synthetic values only. *)
function MakeKeyerLineIni(const aIni: TMemIniFile): TMemIniFile;
begin
   Result := aIni;
   Result.WriteString('Radio', 'RADIO ONE TYPE',              'TS590');
   Result.WriteString('Radio', 'RADIO ONE CONTROL PORT',      'SERIAL 4');
   Result.WriteString('Radio', 'RADIO ONE BAUD RATE',         '9600');
   Result.WriteString('Radio', 'KEYER RADIO ONE OUTPUT PORT', 'SERIAL 7');
   Result.WriteString('Radio', 'RADIO ONE KEYER RTS',         'CW');
   Result.WriteString('Radio', 'RADIO ONE KEYER DTR',         'OFF');

   Result.WriteString('Radio', 'RADIO TWO TYPE',              'K3');
   Result.WriteString('Radio', 'RADIO TWO CONTROL PORT',      'SERIAL 5');
   Result.WriteString('Radio', 'KEYER RADIO TWO OUTPUT PORT', 'SERIAL 8');
   Result.WriteString('Radio', 'RADIO TWO KEYER RTS',         'CW');
end;

procedure TRadioConfigStoreTests.Test_SeedIfEmptyBuildsBothSlotsWithKeyerLines;
var
   store: TRadioConfigStore;
   ini: TMemIniFile;
   radio: TRadioDefinition;
   prof: TStationProfile;
begin
   BeginTest('Test_SeedIfEmptyBuildsBothSlotsWithKeyerLines');
   ini := MakeKeyerLineIni(NewTempIni);
   store := TRadioConfigStore.Create;
   try
      CheckEquals(2, store.SeedFromLegacyIniIfEmpty(ini), 'both slots seeded and counted');
      CheckEquals(2, store.RadioCount, 'two radios in the library');

      radio := store.FindRadio('TS590');
      CheckTrue(radio <> nil, 'slot one seeded');
      if radio <> nil then
         begin
         CheckEquals('SERIAL 4', radio.ControlPort,     'CAT port');
         CheckEquals('SERIAL 7', radio.KeyerOutputPort, 'keyer port');
         CheckEquals('CW',       radio.KeyerRTS,        'keyer RTS carried as CW -- not DTR');
         CheckEquals('OFF',      radio.KeyerDTR,        'keyer DTR');
         end;

      radio := store.FindRadio('K3');
      CheckTrue(radio <> nil, 'slot two seeded');
      if radio <> nil then
         begin
         CheckEquals('SERIAL 5', radio.ControlPort,     'CAT port');
         CheckEquals('SERIAL 8', radio.KeyerOutputPort, 'keyer port');
         CheckEquals('CW',       radio.KeyerRTS,        'keyer RTS carried as CW');
         end;

      prof := store.ActiveProfile;
      CheckTrue(prof <> nil, 'the seeded profile is active, so start-up applies it');
      if prof <> nil then
         begin
         CheckEquals('TS590', prof.Radio1Name, 'slot one');
         CheckEquals('K3',    prof.Radio2Name, 'slot two');
         end;

      // A second call -- the next start, or Preferences -- adds nothing.
      CheckEquals(0, store.SeedFromLegacyIniIfEmpty(ini), 'second seed is a no-op');
      CheckEquals(2, store.RadioCount, 'no duplicates');
   finally
      store.Free;
      ini.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_SeedIfEmptyLeavesAnExistingLibraryAlone;
var
   store: TRadioConfigStore;
   ini: TMemIniFile;
   radio: TRadioDefinition;
   err: string;
begin
   BeginTest('Test_SeedIfEmptyLeavesAnExistingLibraryAlone');
   ini := MakeKeyerLineIni(NewTempIni);
   store := TRadioConfigStore.Create;
   try
      // The operator's own library is the authority once it holds a radio.
      radio := TRadioDefinition.Create;
      radio.Name := 'Operator radio';
      CheckTrue(store.AddRadio(radio, err), 'added: ' + err);

      CheckEquals(0, store.SeedFromLegacyIniIfEmpty(ini), 'nothing seeded');
      CheckEquals(1, store.RadioCount, 'library unchanged');
   finally
      store.Free;
      ini.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_RemovalRefusedUntilTheRadiosAreSeeded;
var
   store: TRadioConfigStore;
   ini, emptyIni: TMemIniFile;
begin
   BeginTest('Test_RemovalRefusedUntilTheRadiosAreSeeded');
   ini := MakeKeyerLineIni(NewTempIni);
   emptyIni := NewTempIni;
   store := TRadioConfigStore.Create;
   try
      // An unseeded library: removing the ini would lose the radios.
      CheckTrue(store.LegacyIniHoldsUnmigratedRadios(ini),
                'removal refused while the library lacks the ini''s radios');

      store.SeedFromLegacyIniIfEmpty(ini);
      CheckFalse(store.LegacyIniHoldsUnmigratedRadios(ini),
                 'removal allowed once the radios are in the library');

      // An ini with no radios never blocks the offer, seeded or not.
      CheckFalse(store.LegacyIniHoldsUnmigratedRadios(emptyIni),
                 'an ini with no [Radio] radios does not block');
   finally
      store.Free;
      emptyIni.Free;
      ini.Free;
   end;
end;

{ ------------------------------------------- what is actually on the air - }

(* THE BUG THESE PIN, WHICH HAD BEEN MET SEVERAL TIMES AND NEVER CAUGHT.

  NY4I, IC-9700 over LAN, 2026-09-24 -- and, in his words, "i have seen this
  before....just did not document it step-by-step like tonight".  The sequence:

    1. the stored LAN password was blank, so the login was rejected;
    2. he typed the correct password into the radio editor and SAVED;
    3. every subsequent attempt logged 'network credentials set' one second
       before it tried, completed the whole handshake, and was rejected again;
    4. Reset Radio Ports did the same;
    5. restarting the SAME binary against the SAME settings file logged in on
       the first attempt.

  Nothing was wrong with the store, the transport or the radio.  A radio's
  settings reach the running program only through ApplyRadioToSlot, which runs
  at startup and from ApplyProfile -- and SAVING called neither, so the live
  radio kept the credentials it was handed when TR4W started, and every layer
  below reported success for them.

  WHY THE TEST LIVES HERE AND NOT AT THE SEAM THAT BROKE.  ApplyProfile
  needs the whole application running -- Radio1/Radio2, CATWTR, CheckCommand,
  real ports -- and a test of "did the running radio get the new password"
  needs a radio and a socket.  (The unit is linked into this binary now, and
  its read-only question ActiveRadioSettingsChanged is tested below; the apply
  itself is not.)  What CAN be made pure is the
  QUESTION the applier has to answer: has a radio that is currently on the air
  changed since it was applied.  That is TAppliedRadioSnapshot, and it is
  ordinary value comparison, so the rule survives without hardware.

  That is also the shape that would have made this catchable years ago: the
  defect lived in code that had no seam anything could ask. *)

procedure TRadioConfigStoreTests.Test_AppliedSnapshotSeesAChangedPassword;
var
   snap: TAppliedRadioSnapshot;
   live, edited: TRadioDefinition;
begin
   BeginTest('Test_AppliedSnapshotSeesAChangedPassword');
   snap   := TAppliedRadioSnapshot.Create;
   live   := MakeFullyPopulatedRadio('IC-9700');
   edited := nil;
   try
      live.NetworkPassword := '';          // the blank one, as it went on the air
      snap.RecordSlot(1, live);

      CheckFalse(snap.SlotChanged(1, live),
                 'the radio that was applied is not a change');

      edited := TRadioDefinition.Create;
      edited.Assign(live);
      edited.NetworkPassword := 'correcthorse';

      CheckTrue(snap.SlotChanged(1, edited),
                'a corrected password MUST be seen as needing a re-apply');
   finally
      edited.Free;
      live.Free;
      snap.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_AppliedSnapshotIgnoresAnUnappliedSlot;
var
   snap: TAppliedRadioSnapshot;
   radio: TRadioDefinition;
begin
   BeginTest('Test_AppliedSnapshotIgnoresAnUnappliedSlot');
   snap  := TAppliedRadioSnapshot.Create;
   radio := MakeFullyPopulatedRadio('K4');
   try
      (* NOTHING HAS GONE ON THE AIR, so nothing can have changed.  Without
        this, a station that has never activated a profile would have both
        radios torn down and rebuilt the first time it saved anything. *)
      CheckFalse(snap.SlotChanged(1, radio), 'slot 1 was never applied');
      CheckFalse(snap.SlotChanged(2, nil),   'slot 2 was never applied');
      CheckFalse(snap.SlotChanged(2, radio), 'still never applied');
   finally
      radio.Free;
      snap.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_AppliedSnapshotSeesSlotEmptiedOrFilled;
var
   snap: TAppliedRadioSnapshot;
   radio: TRadioDefinition;
begin
   BeginTest('Test_AppliedSnapshotSeesSlotEmptiedOrFilled');
   snap  := TAppliedRadioSnapshot.Create;
   radio := MakeFullyPopulatedRadio('K4');
   try
      (* An applied-as-EMPTY slot is not the same as an unapplied one. *)
      snap.RecordSlot(2, nil);
      CheckFalse(snap.SlotChanged(2, nil), 'empty then empty is no change');
      CheckTrue(snap.SlotChanged(2, radio), 'a radio put into an empty slot is a change');

      snap.RecordSlot(2, radio);
      CheckTrue(snap.SlotChanged(2, nil), 'clearing an occupied slot is a change');
   finally
      radio.Free;
      snap.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_AppliedSnapshotSeesADifferentRadioInTheSlot;
var
   snap: TAppliedRadioSnapshot;
   first, second: TRadioDefinition;
begin
   BeginTest('Test_AppliedSnapshotSeesADifferentRadioInTheSlot');
   snap   := TAppliedRadioSnapshot.Create;
   first  := MakeFullyPopulatedRadio('K4');
   second := nil;
   try
      first.Id := 'radio-one';
      snap.RecordSlot(1, first);

      (* IDENTICALLY CONFIGURED BUT NOT THE SAME RADIO.  SameAs deliberately
        ignores the Id -- it is used to compare a clone with its original --
        so identity has to be tested separately, or swapping in a different
        radio that happened to match would be applied to nothing. *)
      second := TRadioDefinition.Create;
      second.Assign(first);
      second.Id := 'radio-two';

      CheckTrue(snap.SlotChanged(1, second), 'a different radio is a change');
   finally
      second.Free;
      first.Free;
      snap.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_AppliedSnapshotKeepsItsOwnCopy;
var
   snap: TAppliedRadioSnapshot;
   radio: TRadioDefinition;
begin
   BeginTest('Test_AppliedSnapshotKeepsItsOwnCopy');
   snap  := TAppliedRadioSnapshot.Create;
   radio := MakeFullyPopulatedRadio('IC-9700');
   try
      radio.NetworkPassword := 'first';
      snap.RecordSlot(1, radio);

      (* THE SNAPSHOT MUST NOT HOLD THE STORE'S OBJECT.  If it did, editing
        that object would change both sides of the comparison and the answer
        would always be "nothing changed" -- the original defect, reproduced
        inside its own detector.  It would also dangle when the store is
        freed, which happens on every Preferences reload. *)
      radio.NetworkPassword := 'second';

      CheckTrue(snap.SlotChanged(1, radio),
                'the snapshot must compare against a COPY taken at apply time');
   finally
      radio.Free;
      snap.Free;
   end;
end;

(* THE KEYER HALF OF THE SNAPSHOT.  A WinKeyer moved from COM3 to another port
  and saved changed the library and nothing else: no profile apply ever
  reopened the WinKeyer, and Save never asked about the keyer at all. *)
procedure TRadioConfigStoreTests.Test_AppliedSnapshotSeesAChangedKeyer;
var
   snap: TAppliedRadioSnapshot;
   live, edited, other: TKeyerDefinition;
begin
   BeginTest('Test_AppliedSnapshotSeesAChangedKeyer');
   snap   := TAppliedRadioSnapshot.Create;
   live   := TKeyerDefinition.Create;
   edited := nil;
   other  := nil;
   try
      live.Name := 'Desk WinKey';
      live.Port := 'SERIAL 3';

      CheckFalse(snap.KeyerSlotChanged(1, live),
                 'nothing applied yet, so nothing has changed');

      snap.RecordKeyerSlot(1, live);
      CheckFalse(snap.KeyerSlotChanged(1, live), 'the applied keyer is not a change');

      (* A RENAME TELLS THE DEVICE NOTHING, so it must not restart the radios. *)
      edited := live.Clone;
      edited.Name := 'Shack WinKey';
      CheckFalse(snap.KeyerSlotChanged(1, edited), 'a renamed keyer is NOT a change');

      edited.Port := 'SERIAL 7';
      CheckTrue(snap.KeyerSlotChanged(1, edited),
                'a WinKeyer moved to another port MUST be seen as needing a re-apply');

      edited.Port := live.Port;
      edited.WKWeight := live.WKWeight + 5;
      CheckTrue(snap.KeyerSlotChanged(1, edited), 'a changed device setting is a change');

      (* THE SNAPSHOT KEEPS A COPY -- editing the store's object must not move
        both sides of the comparison. *)
      live.Port := 'SERIAL 9';
      CheckTrue(snap.KeyerSlotChanged(1, live),
                'the snapshot must compare against a COPY taken at apply time');

      (* IDENTITY: SameAs ignores the Id. *)
      other := TKeyerDefinition.Create;
      other.Assign(edited);
      other.WKWeight := edited.WKWeight - 5;
      other.Port := 'SERIAL 3';
      other.Id := 'a-different-keyer';
      CheckTrue(snap.KeyerSlotChanged(1, other), 'a different device is a change');

      (* EMPTY AND OCCUPIED. *)
      snap.RecordKeyerSlot(2, nil);
      CheckFalse(snap.KeyerSlotChanged(2, nil), 'no keyer then no keyer is no change');
      CheckTrue(snap.KeyerSlotChanged(2, live), 'a keyer added to a slot is a change');
      CheckTrue(snap.KeyerSlotChanged(1, nil), 'a keyer removed from a slot is a change');
   finally
      other.Free;
      edited.Free;
      live.Free;
      snap.Free;
   end;
end;

(* THE SAVE PATH'S QUESTION, ASKED THE WAY PREFERENCES ASKS IT: the active
  profile's slot names a WinKeyer, that WinKeyer was applied, and the operator
  then moved it to another port.  ActiveRadioSettingsChanged must say so, and
  name the keyer -- that answer is what makes Save re-apply the profile, and
  the re-apply is what reopens the WinKeyer. *)
procedure TRadioConfigStoreTests.Test_ActiveSettingsChangedSeesAMovedWinKeyer;
var
   store: TRadioConfigStore;
   keyers: TKeyerConfigStore;
   keyer: TKeyerDefinition;
   prof: TStationProfile;
   which, err: string;
begin
   BeginTest('Test_ActiveSettingsChangedSeesAMovedWinKeyer');
   store  := TRadioConfigStore.Create;
   keyers := TKeyerConfigStore.Create;
   (* The applied snapshot is a process global; start and finish empty. *)
   AppliedRadios.Clear;
   try
      keyer := keyers.AddKeyer('Desk WinKey', kkWinKeyer);
      keyer.Port := 'SERIAL 3';

      prof := TStationProfile.Create;
      prof.Name        := 'Home';
      prof.CWOutput1   := keyer.Name;
      prof.CWOutput1Id := keyer.Id;
      CheckTrue(store.AddProfile(prof, err), 'profile added: ' + err);
      store.ActiveProfileName := 'Home';

      (* What ApplyKeyersForProfile records when the profile goes on the air. *)
      AppliedRadios.RecordKeyerSlot(1, keyer);
      CheckFalse(ActiveRadioSettingsChanged(store, which, keyers),
                 'nothing edited since the apply: no change');

      keyer.Port := 'SERIAL 7';
      CheckTrue(ActiveRadioSettingsChanged(store, which, keyers),
                'a WinKeyer in the active profile moved to another port is a change');
      CheckEquals('Desk WinKey', which, 'the change names the keyer');

      CheckFalse(ActiveRadioSettingsChanged(store, which),
                 'without the keyer library the keyer is not asked about');
   finally
      AppliedRadios.Clear;
      keyers.Free;
      store.Free;
   end;
end;

(* A RENAMED KEYER IS NOT A CHANGE -- ASKED THE WAY SAVE ASKS IT, WITH THE
  PROFILE SLOT RECORDED AS THE APPLIER RECORDS IT.  A rename rewrites the
  profile's CW output NAME (uPrefsForm.RenameKeyerInProfiles) and leaves its
  Id alone, so the slot still names the same device.  The CW output was
  compared by name, before the device comparison, and a rename during a
  contest tore down and rebuilt both radio links and reopened the WinKeyer.
  The moved-WinKeyer test above records no profile slot, so it could not see
  it.  The real changes must still be seen: another keyer, and CAT. *)
procedure TRadioConfigStoreTests.Test_ActiveSettingsChangedIgnoresAKeyerRename;
var
   store: TRadioConfigStore;
   keyers: TKeyerConfigStore;
   keyer, other: TKeyerDefinition;
   prof: TStationProfile;
   which, err: string;
   changed: boolean;
begin
   BeginTest('Test_ActiveSettingsChangedIgnoresAKeyerRename');
   store  := TRadioConfigStore.Create;
   keyers := TKeyerConfigStore.Create;
   AppliedRadios.Clear;
   try
      keyer := keyers.AddKeyer('Desk WinKey', kkWinKeyer);
      keyer.Port := 'SERIAL 3';

      prof := TStationProfile.Create;
      prof.Name        := 'Home';
      prof.CWOutput1   := keyer.Name;
      prof.CWOutput1Id := keyer.Id;
      CheckTrue(store.AddProfile(prof, err), 'profile added: ' + err);
      store.ActiveProfileName := 'Home';
      prof := store.ActiveProfile;
      CheckTrue(prof <> nil, 'the active profile');

      (* What ApplyRadioToSlot and ApplyKeyersForProfile record. *)
      AppliedRadios.RecordProfileSlot(1, prof.SpeedSync1, prof.CWOutput1, prof.CWOutput1Id);
      AppliedRadios.RecordKeyerSlot(1, keyer);
      CheckFalse(ActiveRadioSettingsChanged(store, which, keyers),
                 'nothing edited since the apply: no change');

      (* THE RENAME, as Preferences makes it. *)
      CheckTrue(keyers.RenameKeyer('Desk WinKey', 'Shack WinKey', err), 'renamed: ' + err);
      prof.CWOutput1 := 'Shack WinKey';
      (* Asked first, so the message carries what it named. *)
      changed := ActiveRadioSettingsChanged(store, which, keyers);
      CheckFalse(changed, 'a renamed keyer is NOT a change; it named: ' + which);

      (* ANOTHER KEYER IS. *)
      other := keyers.AddKeyer('Spare WinKey', kkWinKeyer);
      other.Port := 'SERIAL 3';
      prof.CWOutput1   := other.Name;
      prof.CWOutput1Id := other.Id;
      CheckTrue(ActiveRadioSettingsChanged(store, which, keyers),
                'the slot moved to a different keyer is a change');

      (* AND CAT IS: no device, so no Id, so the names decide. *)
      prof.CWOutput1   := CWOUTPUT_CAT;
      prof.CWOutput1Id := '';
      CheckTrue(ActiveRadioSettingsChanged(store, which, keyers),
                'a keyer replaced by CW by CAT is a change');
   finally
      AppliedRadios.Clear;
      keyers.Free;
      store.Free;
   end;
end;

(* THE WINKEYER'S PORT IS COMPARED WITH THE RADIOS' -- Activate warned about
  two radios sharing a port and said nothing when the WinKeyer sat on a
  radio's CAT port, which fails just as surely: both open it exclusively. *)
procedure TRadioConfigStoreTests.Test_PortConflictsIncludeTheWinKeyer;
var
   store: TRadioConfigStore;
   keyers: TKeyerConfigStore;
   keyer, second: TKeyerDefinition;
   k3, ic: TRadioDefinition;
   prof: TStationProfile;
   rotator, idle: TRotatorDefinition;
   err: string;
begin
   BeginTest('Test_PortConflictsIncludeTheWinKeyer');
   second := nil;
   store  := TRadioConfigStore.Create;
   keyers := TKeyerConfigStore.Create;
   try
      k3 := TRadioDefinition.Create;
      k3.Name            := 'K3';
      k3.Transport       := rtSerial;
      k3.ControlPort     := 'SERIAL 3';
      k3.KeyerOutputPort := 'SERIAL 6';
      CheckTrue(store.AddRadio(k3, err), 'K3 added: ' + err);

      ic := TRadioDefinition.Create;
      ic.Name            := 'IC-7300';
      ic.Transport       := rtSerial;
      ic.ControlPort     := 'SERIAL 4';
      ic.KeyerOutputPort := 'SERIAL 5';
      CheckTrue(store.AddRadio(ic, err), 'IC-7300 added: ' + err);

      keyer := keyers.AddKeyer('Desk WinKey', kkWinKeyer);
      keyer.Port := 'SERIAL 3';

      (* Slot 1 keys through the WinKeyer; slot 2 by CAT, so its own keyer
        output port is live. *)
      prof := TStationProfile.Create;
      prof.Name        := 'Home';
      prof.CWOutput1   := keyer.Name;
      prof.CWOutput1Id := keyer.Id;
      prof.CWOutput2   := CWOUTPUT_CAT;
      store.SetProfileRadioByName(prof, 1, 'K3');
      CheckTrue(store.AddProfile(prof, err), 'profile added: ' + err);

      (* ONE RADIO IS ENOUGH: the WinKeyer can collide with it alone. *)
      CheckEquals('Desk WinKey and K3 CAT both use SERIAL 3',
                  DescribePortConflicts(store, prof, keyers),
                  'a WinKeyer on its radio''s CAT port is a conflict');
      CheckEquals('', DescribePortConflicts(store, prof),
                  'without the keyer library the WinKeyer is not asked about');

      keyer.Port := 'SERIAL 6';
      CheckEquals('', DescribePortConflicts(store, prof, keyers),
                  'the keyer port of a slot that names a keyer DEVICE is not opened, ' +
                  'so the WinKeyer may sit on it');

      store.SetProfileRadioByName(prof, 2, 'IC-7300');
      keyer.Port := 'SERIAL 5';
      CheckEquals('Desk WinKey and IC-7300 keyer both use SERIAL 5',
                  DescribePortConflicts(store, prof, keyers),
                  'the other slot''s live keyer port is a conflict');

      keyer.Port := 'SERIAL 4';
      CheckEquals('Desk WinKey and IC-7300 CAT both use SERIAL 4',
                  DescribePortConflicts(store, prof, keyers),
                  'the other radio''s CAT port is a conflict');

      keyer.Port := 'SERIAL 9';
      CheckEquals('', DescribePortConflicts(store, prof, keyers),
                  'a WinKeyer on a port of its own is clean');

      (* A ROTATOR THAT TURNS (issue 334) opens its port too. With no antennas
        defined, that is the first one only. *)
      rotator := TRotatorDefinition.Create;
      rotator.Name := 'Tower';
      rotator.ControlPort := 'SERIAL 4';
      CheckTrue(store.AddRotator(rotator), 'rotator added');
      idle := TRotatorDefinition.Create;
      idle.Name := 'Spare';
      idle.ControlPort := 'SERIAL 3';
      CheckTrue(store.AddRotator(idle), 'second rotator added');
      CheckEquals('Tower and IC-7300 CAT both use SERIAL 4',
                  DescribePortConflicts(store, prof, keyers), 'the rotator on a radio''s CAT port');
      rotator.ControlPort := 'SERIAL 9';
      CheckEquals('Tower and Desk WinKey both use SERIAL 9',
                  DescribePortConflicts(store, prof, keyers), 'and on the WinKeyer''s');
      rotator.ControlPort := '';
      CheckEquals('', DescribePortConflicts(store, prof, keyers),
                  'a network rotator names no port, and the spare one does not turn');
      store.DeleteRotator(1);
      store.DeleteRotator(0);

      (* WHO USES A PORT, as the keyer editor's list says it. *)
      CheckEquals('', DescribePortUsers(store, keyers, 'COM9', keyer.Id), 'itself is nobody else');
      CheckEquals('(used by Desk WinKey)', DescribePortUsers(store, keyers, 'COM9', ''),
                  'another keyer, stored in the old spelling');
      CheckEquals('(used by K3)', DescribePortUsers(store, keyers, 'COM3', ''), 'a radio''s CAT');
      CheckEquals('(used by IC-7300)', DescribePortUsers(store, keyers, 'COM5', ''), 'its keyer port');
      keyer.Port := 'COM3';
      CheckEquals('(used by Desk WinKey and 1 more)',
                  DescribePortUsers(store, keyers, 'COM3', ''), 'two of them');
      CheckEquals('', DescribePortUsers(store, keyers, 'NONE', ''), 'no port has no users');

      (* TWO WINKEYERS IN ONE PROFILE: the second was dropped in silence. *)
      CheckEquals('', DescribeTwoWinKeyers(keyers, prof), 'one WinKeyer and CAT');
      prof.CWOutput2   := keyer.Name;
      prof.CWOutput2Id := keyer.Id;
      CheckEquals('', DescribeTwoWinKeyers(keyers, prof), 'the same one for both radios');
      second := keyers.AddKeyer('WinKeyer 2', kkWinKeyer);
      prof.CWOutput2   := second.Name;
      prof.CWOutput2Id := second.Id;
      CheckEquals('Profile "Home": radio 1 is keyed by "Desk WinKey" and radio 2 by "WinKeyer 2". ' +
                  'TR4W uses one WinKeyer for both radios. Choose the same one for both.',
                  DescribeTwoWinKeyers(keyers, prof), 'two are named');
      CheckEquals('', DescribeTwoWinKeyers(keyers, nil), 'no profile');
   finally
      keyers.Free;
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_SavedPortsGetTheirPermanentNames;
const
   ADAPTER = '/dev/serial/by-id/usb-FTDI_FT232R_USB_UART_A700eLU8-if00-port0';
var
   store: TRadioConfigStore;
   keyers: TKeyerConfigStore;
   ports: TComPortInfoArray;
   radio: TRadioDefinition;
   rotator: TRotatorDefinition;
   keyer: TKeyerDefinition;
   err: string;
begin
   BeginTest('every saved port of a connected adapter gets its permanent name');
   ports := nil;
   SetLength(ports, 1);
   ports[0].PortName      := '/dev/ttyUSB0';
   ports[0].PermanentName := ADAPTER;

   store  := TRadioConfigStore.Create;
   keyers := TKeyerConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name            := 'K4';
      radio.ControlPort     := '/dev/ttyUSB7';
      radio.KeyerOutputPort := '/dev/ttyUSB0';
      CheckTrue(store.AddRadio(radio, err), 'K4 added: ' + err);
      rotator := TRotatorDefinition.Create;
      rotator.Name        := 'Tower';
      rotator.ControlPort := '/dev/ttyUSB0';
      CheckTrue(store.AddRotator(rotator), 'the rotator added');
      keyer := keyers.AddKeyer('Desk WinKey', kkWinKeyer);
      keyer.Port := '/dev/ttyUSB0';

      CheckEquals(3, KeepPermanentPortNames(store, keyers, ports), 'three ports changed');
      CheckEquals('/dev/ttyUSB7', radio.ControlPort, 'its adapter is not connected');
      CheckEquals(ADAPTER, radio.KeyerOutputPort, 'the radio''s keying port');
      CheckEquals(ADAPTER, rotator.ControlPort, 'the rotator');
      CheckEquals(ADAPTER, keyer.Port, 'the keyer');
      CheckEquals(0, KeepPermanentPortNames(store, keyers, ports), 'and nothing the next time');
   finally
      keyers.Free;
      store.Free;
   end;
end;

{ ----------------------------------------------------------------- runner - }

{ A STORE WRITTEN BEFORE RADIOS HAD IDS.

  Every existing installation is this case -- NY4I's own settings/tr4w.json had
  8 radios and 13 profiles and not one id (2026-08-28) -- so the migration is
  not an edge case, it is what happens on the next start after this build.

  The reference must survive: the profile named a radio, and after loading it
  must point at that radio BY ID, still show the name, and validate. }
(* A file Duplicate wrote: two radios, one id.  The later radio gets its own,
  and each profile still means the radio it names. *)
procedure TRadioConfigStoreTests.Test_ASharedIdIsRepairedOnLoad;
var
   store: TRadioConfigStore;
   root: TJSONObject;
begin
   BeginTest('Test_ASharedIdIsRepairedOnLoad');
   root := TJSONObject(TJSONObject.ParseJSONValue(
      '{"radios":[{"id":"X1","name":"TCI","registryId":"K3"},' +
      '           {"id":"X1","name":"TCI (2)","registryId":"K3"}],' +
      ' "profiles":[{"name":"A","radio1":"TCI","radio1Id":"X1",' +
      '               "radio2":"TCI (2)","radio2Id":"X1"}]}'));
   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         CheckEquals('X1', store.FindRadio('TCI').Id, 'the first keeps the id');
         CheckTrue(store.FindRadio('TCI (2)').Id <> 'X1', 'the second gets its own');
         CheckEquals('X1', store.Profile(0).Radio1Id, 'slot one still means TCI');
         CheckEquals(store.FindRadio('TCI (2)').Id, store.Profile(0).Radio2Id,
                     'slot two follows the radio it names');
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

(* Keyers the same way: repaired on load, the same answer each load, and the CW
  output follows the keyer it names. *)
procedure TRadioConfigStoreTests.Test_ASharedKeyerIdIsRepairedOnLoad;
var
   store: TRadioConfigStore;
   keyers: TKeyerConfigStore;
   root: TJSONObject;
   arr: TJSONArray;
   first, copyId: string;
   pass: integer;
begin
   BeginTest('Test_ASharedKeyerIdIsRepairedOnLoad');
   root := TJSONObject(TJSONObject.ParseJSONValue(
      '{"keyers":[{"id":"K1","name":"WK","kind":"WINKEYER"},' +
      '           {"id":"K1","name":"WK 2","kind":"WINKEYER"}],' +
      ' "profiles":[{"name":"A","cwOutput1":"WK","cwOutput1Id":"K1",' +
      '               "cwOutput2":"WK 2","cwOutput2Id":"K1"}]}'));
   try
      arr := TJSONArray(root.GetValue('keyers'));
      first := '';
      for pass := 1 to 2 do
         begin
         store := TRadioConfigStore.Create;
         keyers := TKeyerConfigStore.Create;
         try
            store.LoadFromJSON(root);
            keyers.FromJSON(arr);
            store.FollowKeyerRepairs(keyers.Repairs);
            copyId := keyers.FindKeyer('WK 2').Id;
            CheckEquals('K1', keyers.FindKeyer('WK').Id, 'the first keeps the id');
            CheckTrue(copyId <> 'K1', 'the second gets its own');
            CheckEquals('K1', store.Profile(0).CWOutput1Id, 'output one still means WK');
            CheckEquals(copyId, store.Profile(0).CWOutput2Id, 'output two follows WK 2');
            if pass = 1 then
               begin
               first := copyId;
               end
            else
               begin
               CheckEquals(first, copyId, 'the same id on every load');
               end;
            CheckTrue(keyers.DuplicateKeyer(keyers.FindKeyer('WK')).Id <> 'K1',
                      'a duplicated keyer has its own id');
         finally
            keyers.Free;
            store.Free;
         end;
         end;
   finally
      root.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_JSONWithoutIdsMigratesProfileReferences;
var
   store: TRadioConfigStore;
   root: TJSONObject;
   prof: TStationProfile;
   radio: TRadioDefinition;
   err: string;
begin
   BeginTest('Test_JSONWithoutIdsMigratesProfileReferences');
   root := TJSONObject(TJSONObject.ParseJSONValue(
      '{"radios":[{"name":"K3","registryId":"K3"},' +
      '           {"name":"IC-7100","registryId":"IC7100"}],' +
      ' "profiles":[{"name":"Home","radio1":"K3","radio2":"IC-7100"}],' +
      ' "general":{"activeProfile":"Home"}}'));
   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);

         CheckEquals(2, store.RadioCount, 'both radios read');
         radio := store.FindRadio('K3');
         CheckTrue(radio <> nil, 'K3 is there');
         CheckTrue(radio.Id <> '', 'a radio read without an id is given one');

         prof := store.Profile(0);
         CheckTrue(prof <> nil, 'the profile is there');
         CheckEquals(radio.Id, prof.Radio1Id, 'slot one resolved to the id');
         CheckEquals('K3',     prof.Radio1Name, 'and still shows the name');
         CheckTrue(prof.Radio2Id <> '', 'slot two resolved too');

         CheckTrue(store.Validate(err), 'the migrated store is valid: ' + err);
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

{ THE POINT OF THE WHOLE CHANGE. Renaming a radio used to be a fan-out that had
  to find every profile; now it is a non-event for the reference, and only the
  readable mirror follows. NY4I lost a profile to the old behaviour. }
{ THE ACTIVE ROTATOR SURVIVES ITS NAME BEING RETYPED.

  Worse than the radio case and the reason rotators were done next: the rotator
  editor assigns r.Name on EVERY KEYSTROKE in the name box, so a rename is not
  an event that can be hooked -- it is a stream of them. Tracked by name, the
  active rotator was lost after the first letter. }
procedure TRadioConfigStoreTests.Test_ActiveRotatorSurvivesBeingRetyped;
var
   store: TRadioConfigStore;
   rot: TRotatorDefinition;
   idBefore: string;
begin
   BeginTest('Test_ActiveRotatorSurvivesBeingRetyped');
   store := TRadioConfigStore.Create;
   try
      rot := TRotatorDefinition.Create;
      rot.Name := 'Tower';
      store.AddRotator(rot);

      idBefore := rot.Id;
      CheckTrue(idBefore <> '', 'a rotator is born with an id');

      store.ActiveRotatorId   := rot.Id;
      store.ActiveRotatorName := rot.Name;
      CheckEquals(0, store.IndexOfActiveRotator, 'it is the active one');

      { What the editor does, one keystroke at a time. }
      rot.Name := 'T';
      CheckEquals(0, store.IndexOfActiveRotator, 'still active after one letter');
      rot.Name := 'Tower 2';
      CheckEquals(0, store.IndexOfActiveRotator, 'and after the rest');
   finally
      store.Free;
   end;
end;

(* A ROTATOR TURNS IFF IT TURNS AN ANTENNA (NY4I, 2026-12-07), and the first rotator
  of a station with no antennas turns every band.  The legacy Active flag is neither
  asked nor saved; it is read from an older file only, where an active rotator with a
  blank Bands gets an all-bands antenna and an inactive one gets none. *)
procedure TRadioConfigStoreTests.Test_SeveralRotatorsCanBeActive;
var
   store, again: TRadioConfigStore;
   a, b, c: TRotatorDefinition;
   forty, twenty: TAntennaDefinition;
   root: TJSONObject;
   rotators: TJSONArray;
   i: integer;
begin
   BeginTest('Test_SeveralRotatorsCanBeActive');
   store := TRadioConfigStore.Create;
   again := TRadioConfigStore.Create;
   try
      a := TRotatorDefinition.Create;
      a.Name := 'Forty';
      b := TRotatorDefinition.Create;
      b.Name := 'Twenty';
      c := TRotatorDefinition.Create;
      c.Name := 'Spare';
      store.AddRotator(a);
      store.AddRotator(b);
      store.AddRotator(c);
      CheckTrue(store.RotatorIsLive(a), 'no antennas at all: the first rotator turns');
      CheckFalse(store.RotatorIsLive(b), 'and only the first');
      CheckFalse(store.RotatorIsLive(nil), 'nil turns nothing');

      forty := TAntennaDefinition.Create;
      forty.Name := '40 dipole';
      forty.Bands := '40';
      store.AddAntenna(forty);
      CheckFalse(store.RotatorIsLive(a), 'an antenna nobody turns: no rotator turns');
      twenty := TAntennaDefinition.Create;
      twenty.Name := '20 yagi';
      twenty.Bands := '20';
      store.AddAntenna(twenty);
      store.AssignAntennaToRotator(forty.Id, a);
      store.AssignAntennaToRotator(twenty.Id, b);
      CheckTrue(store.RotatorIsLive(a) and store.RotatorIsLive(b), 'two turn at once');
      CheckFalse(store.RotatorIsLive(c), 'the third turns no antenna');

      root := store.SaveToJSON;
      try
         rotators := TJSONArray(root.Elements['rotators']);
         CheckTrue(TJSONObject(rotators.Items[0]).Find('active') = nil, 'the legacy flag is not saved');
         CheckTrue(TJSONObject(root.Elements['general']).Find('activeRotatorId') = nil,
                   'nor the legacy mirror');
         again.LoadFromJSON(root);
      finally
         root.Free;
      end;
      CheckTrue(again.RotatorIsLive(again.Rotator(0)) and again.RotatorIsLive(again.Rotator(1)),
                'both still turn after a save and load');
      CheckFalse(again.RotatorIsLive(again.Rotator(2)), 'and the third still does not');

      (* AN OLDER FILE: no antennas, three blank rotators, the flags set on two
        and a third with a Bands claim. *)
      store.DeleteAntenna(1);
      store.DeleteAntenna(0);
      c.Bands := '15';
      root := store.SaveToJSON;
      try
         rotators := TJSONArray(root.Elements['rotators']);
         TJSONObject(rotators.Items[0]).Add('active', True);
         TJSONObject(rotators.Items[1]).Add('active', False);
         TJSONObject(rotators.Items[2]).Add('active', False);
         again.LoadFromJSON(root);
      finally
         root.Free;
      end;
      CheckEquals(2, again.AntennaCount, 'the active blank one and the Bands one get antennas');
      CheckTrue(again.RotatorIsLive(again.Rotator(0)), 'the active blank rotator still turns');
      CheckEquals('', again.AntennaById(again.Rotator(0).AntennaIds).Bands, 'for every band');
      CheckEquals('Forty antenna', again.AntennaById(again.Rotator(0).AntennaIds).Name,
                  'named after its rotator');
      CheckFalse(again.RotatorIsLive(again.Rotator(1)), 'an inactive blank rotator gets none');
      CheckTrue(again.RotatorIsLive(again.Rotator(2)), 'a Bands claim becomes an antenna as before');

      (* OLDER STILL: no flags, one rotator named active in general. *)
      root := store.SaveToJSON;
      try
         rotators := TJSONArray(root.Elements['rotators']);
         for i := 0 to rotators.Count - 1 do
            begin
            CheckTrue(TJSONObject(rotators.Items[i]).Find('active') = nil, 'no flag to strip');
            end;
         TJSONObject(root.Elements['general']).Add('activeRotatorId', b.Id);
         again.LoadFromJSON(root);
      finally
         root.Free;
      end;
      CheckFalse(again.RotatorIsLive(again.Rotator(0)), 'the first is no longer chosen');
      CheckTrue(again.RotatorIsLive(again.Rotator(1)), 'the one the old file named turns');
      CheckEquals('', again.AntennaById(again.Rotator(1).AntennaIds).Bands, 'for every band');
   finally
      again.Free;
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_AntennasRoundTrip;
var
   store, again: TRadioConfigStore;
   ant, ant2: TAntennaDefinition;
   rot: TRotatorDefinition;
   root: TJSONObject;
begin
   BeginTest('Test_AntennasRoundTrip');
   store := TRadioConfigStore.Create;
   again := TRadioConfigStore.Create;
   try
      ant := TAntennaDefinition.Create;
      ant.Name := '40 dipole';
      ant.Bands := '40';
      ant.OffsetDegrees := 90;
      ant.BeamwidthDegrees := 80;
      CheckTrue(store.AddAntenna(ant), 'added');
      ant2 := TAntennaDefinition.Create;
      ant2.Name := '40 DIPOLE';
      CheckFalse(store.AddAntenna(ant2), 'a duplicate name is refused');
      ant2.Free;

      rot := TRotatorDefinition.Create;
      rot.Name := 'Tower';
      store.AddRotator(rot);
      store.SetRotatorTurnsAntenna(rot, ant.Id, True);
      store.SetRotatorTurnsAntenna(rot, ant.Id, True);
      CheckEquals(ant.Id, rot.AntennaIds, 'an id is held once');

      root := store.SaveToJSON;
      try
         again.LoadFromJSON(root);
      finally
         root.Free;
      end;
      CheckEquals(1, again.AntennaCount, 'the antenna survives');
      CheckEquals(90, again.Antenna(0).OffsetDegrees, 'offset');
      CheckEquals(80, again.Antenna(0).BeamwidthDegrees, 'beamwidth');
      CheckEquals('40', again.Antenna(0).Bands, 'bands');
      CheckTrue(again.RotatorTurnsAntenna(again.Rotator(0), ant.Id), 'and the rotator still turns it');
   finally
      again.Free;
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_RotatorBandsBecomeAnAntenna;
var
   store, again: TRadioConfigStore;
   rot: TRotatorDefinition;
   root: TJSONObject;
begin
   BeginTest('an old rotator Bands claim is carried into an antenna on load');
   store := TRadioConfigStore.Create;
   again := TRadioConfigStore.Create;
   try
      rot := TRotatorDefinition.Create;
      rot.Name := 'RT21-Second';
      rot.Bands := '160 80 40';
      store.AddRotator(rot);
      root := store.SaveToJSON;
      try
         again.LoadFromJSON(root);
      finally
         root.Free;
      end;
      CheckEquals(1, again.AntennaCount, 'one antenna made');
      CheckEquals('160 80 40', again.Antenna(0).Bands, 'with the rotator''s bands');
      CheckEquals('', again.Rotator(0).Bands, 'the rotator no longer claims bands');
      CheckTrue(again.RotatorTurnsAntenna(again.Rotator(0), again.Antenna(0).Id), 'and turns it');
      again.MigrateRotatorBands;
      CheckEquals(1, again.AntennaCount, 'a second pass adds nothing');
   finally
      again.Free;
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_AnAntennaHasOneRotator;
var
   store: TRadioConfigStore;
   a, b: TRotatorDefinition;
   ant: TAntennaDefinition;
begin
   BeginTest('assigning an antenna to a rotator takes it off the others');
   store := TRadioConfigStore.Create;
   try
      a := TRotatorDefinition.Create;
      a.Name := 'A';
      store.AddRotator(a);
      b := TRotatorDefinition.Create;
      b.Name := 'B';
      store.AddRotator(b);
      ant := TAntennaDefinition.Create;
      ant.Name := 'Yagi';
      store.AddAntenna(ant);
      store.AssignAntennaToRotator(ant.Id, a);
      CheckTrue(store.RotatorForAntenna(ant.Id) = a, 'A turns it');
      store.AssignAntennaToRotator(ant.Id, b);
      CheckTrue(store.RotatorForAntenna(ant.Id) = b, 'B turns it');
      CheckFalse(store.RotatorTurnsAntenna(a, ant.Id), 'and A no longer does');
      store.AssignAntennaToRotator(ant.Id, nil);
      CheckTrue(store.RotatorForAntenna(ant.Id) = nil, 'nil leaves it with none');
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_JSONRotatorTcpPortIsOptionalAndRoundTrips;
var
   store: TRadioConfigStore;
   root, saved: TJSONObject;
   rotators: TJSONArray;
begin
   BeginTest('Test_JSONRotatorTcpPortIsOptionalAndRoundTrips');
   root := TJSONObject(TJSONObject.ParseJSONValue(
      '{"rotators":[{"name":"Pst","rotatorId":"PSTROTATOR","udpPort":12000},' +
      '{"name":"Tower","rotatorId":"RT21 TCP","ipAddress":"rotator.local","tcpPort":6555},' +
      '{"name":"Bad port","rotatorId":"RT21 TCP","tcpPort":4294973851}]}'));
   store := TRadioConfigStore.Create;
   try
      store.LoadFromJSON(root);
      CheckEquals(0, store.Rotator(0).TCPPort, 'the legacy definition has no TCP endpoint');
      CheckEquals(0, store.Rotator(2).TCPPort, 'an oversized port does not wrap to 6555');

      saved := store.SaveToJSON;
      try
         rotators := saved.GetValue(JSONKEY_ROTATORS) as TJSONArray;
         CheckTrue(TJSONObject(rotators.Items[0]).GetValue('tcpPort') = nil,
                   'the optional key is absent for the legacy UDP definition');
         store.LoadFromJSON(saved);
         CheckEquals(12000, store.Rotator(0).UDPPort, 'the existing UDP port survives');
         CheckEquals('RT21 TCP', store.Rotator(1).RotatorId, 'the TCP driver ID survives');
         CheckEquals('rotator.local', store.Rotator(1).IPAddress, 'the host survives');
         CheckEquals(6555, store.Rotator(1).TCPPort, 'the selected TCP port survives');
         CheckEquals(0, store.Rotator(1).UDPPort, 'the TCP port does not become a UDP port');
      finally
         saved.Free;
      end;
   finally
      store.Free;
      root.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_RenameLeavesProfileReferencesAlone;
var
   store: TRadioConfigStore;
   radio: TRadioDefinition;
   prof: TStationProfile;
   err, idBefore: string;
begin
   BeginTest('Test_RenameLeavesProfileReferencesAlone');
   store := TRadioConfigStore.Create;
   try
      radio := TRadioDefinition.Create;
      radio.Name := 'K4Z';
      store.AddRadio(radio, err);

      prof := TStationProfile.Create;
      prof.Name := 'K4D/K4Z';
      store.AddProfile(prof, err);
      CheckTrue(store.SetProfileRadioByName(prof, 2, 'K4Z'), 'slot two set');
      idBefore := prof.Radio2Id;
      CheckTrue(idBefore <> '', 'and it carries an id');

      CheckTrue(store.RenameRadio('K4Z', 'K40', err), 'renamed: ' + err);

      CheckEquals(idBefore, prof.Radio2Id, 'the REFERENCE did not move');
      CheckEquals('K40',    prof.Radio2Name, 'the readable mirror followed');
      CheckTrue(store.Validate(err), 'still valid after the rename: ' + err);

      { And the radio is still known to be in use, which is what stops it being
        deleted out from under the profile. }
      CheckFalse(store.DeleteRadio('K40', err), 'refused while referenced');
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_JSONRoundTripsEveryRadioField;
var
   store: TRadioConfigStore;
   root: TJSONObject;
   original: TRadioDefinition;
   err: string;
begin
   BeginTest('Test_JSONRoundTripsEveryRadioField');
   // The JSON counterpart of Test_RoundTripsEveryRadioField, and it exists for
   // the same reason: a field missing from either half of the persistence code
   // shows up here and nowhere else until a contest.  Both suites are kept --
   // the ini reader is still live for migrating a pre-F-5a store.
   original := MakeFullyPopulatedRadio('K4D');
   try
      store := TRadioConfigStore.Create;
      try
         CheckTrue(store.AddRadio(original.Clone, err), 'added: ' + err);
         root := store.SaveToJSON;
      finally
         store.Free;
      end;

      try
         store := TRadioConfigStore.Create;
         try
            store.LoadFromJSON(root);
            CheckEquals(1, store.RadioCount, 'one radio came back');
            CheckRadiosMatch(original, store.FindRadio('K4D'));
         finally
            store.Free;
         end;
      finally
         root.Free;
      end;
   finally
      original.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_JSONRoundTripsProfilesAndGeneral;
var
   store: TRadioConfigStore;
   root: TJSONObject;
   prof: TStationProfile;
   loaded: TStationProfile;
   err: string;
begin
   BeginTest('Test_JSONRoundTripsProfilesAndGeneral');
   store := TRadioConfigStore.Create;
   try
      CheckTrue(store.AddRadio(MakeFullyPopulatedRadio('A'), err), 'radio A: ' + err);
      CheckTrue(store.AddRadio(MakeFullyPopulatedRadio('B'), err), 'radio B: ' + err);

      prof := TStationProfile.Create;
      prof.Name              := 'Field Day';
      store.SetProfileRadioByName(prof, 1, 'A');
      store.SetProfileRadioByName(prof, 2, 'B');
      prof.DefaultActiveSlot := 2;
      prof.CWOutput1         := 'CAT';
      prof.CWOutput2         := 'NONE';
      (* Off, because on is the default and would survive a writer that
        forgot the key. *)
      prof.ConnectAtStartup  := False;
      CheckTrue(store.AddProfile(prof, err), 'profile: ' + err);

      store.ActiveProfileName    := 'Field Day';

      root := store.SaveToJSON;
   finally
      store.Free;
   end;

   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         CheckEquals(1, store.ProfileCount, 'one profile came back');
         loaded := store.FindProfile('Field Day');
         CheckTrue(loaded <> nil, 'profile found by name');
         CheckEquals('A',    loaded.Radio1Name,        'radio 1');
         CheckEquals('B',    loaded.Radio2Name,        'radio 2');
         CheckEquals(2,      loaded.DefaultActiveSlot, 'default slot');
         CheckEquals('CAT',  loaded.CWOutput1,         'cw output 1');
         CheckEquals('NONE', loaded.CWOutput2,         'cw output 2');
         // [General] travels too -- forgetting it would silently deactivate the
         // operator's profile on the next start.
         CheckEquals('Field Day', store.ActiveProfileName, 'active profile');
         CheckFalse(loaded.ConnectAtStartup, 'connect at startup is the profile''s, and travels');
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_JSONStoresTheSchemaVersion;
var
   store: TRadioConfigStore;
   root: TJSONObject;
   v: TJSONValue;
begin
   BeginTest('Test_JSONStoresTheSchemaVersion');
   // Pinned so that a shape change cannot ship without someone deciding what
   // the old version should do.  A store with no version is not something this
   // code will ever have written.
   store := TRadioConfigStore.Create;
   try
      root := store.SaveToJSON;
   finally
      store.Free;
   end;

   try
      v := root.GetValue('version');
      CheckTrue(v <> nil, 'a version is written');
      CheckTrue(v is TJSONNumber, 'the version is a number');
      CheckEquals(1, TJSONNumber(v).AsInt, 'schema version');
   finally
      root.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_JSONNameSurvivesIniHostileCharacters;
var
   store: TRadioConfigStore;
   root: TJSONObject;
   radio: TRadioDefinition;
   err: string;
   hostile: string;
begin
   BeginTest('Test_JSONNameSurvivesIniHostileCharacters');
   // THE REASON FOR THE MOVE, as a test.  The ini form encoded a radio's name
   // in its SECTION HEADER ('[Radio.K3]'), so a name containing ']' or '=' --
   // or with a leading space -- was at the mercy of the ini parser.  In JSON a
   // name is an ordinary value and none of that matters.
   // No LEADING/TRAILING space in the fixture: AddRadio trims deliberately
   // (a name with edge whitespace is its own trap), so testing for it here
   // would be asserting the store's normalisation, not JSON's fidelity.
   hostile := 'K3 [home] = main; "quoted"';

   radio := TRadioDefinition.Create;
   radio.Name       := hostile;
   radio.RegistryId := 'K3';

   store := TRadioConfigStore.Create;
   try
      CheckTrue(store.AddRadio(radio, err), 'added: ' + err);
      root := store.SaveToJSON;
   finally
      store.Free;
   end;

   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         CheckEquals(1, store.RadioCount, 'one radio came back');
         CheckEquals(hostile, store.Radio(0).Name, 'the name survived verbatim');
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_JSONLoadOfGarbageLeavesAnEmptyStore;
var
   store: TRadioConfigStore;
   fileName: string;
   err: string;
   ok: boolean;
begin
   BeginTest('Test_JSONLoadOfGarbageLeavesAnEmptyStore');
   // A corrupt settings file must not stop TR4W starting, and must not leave a
   // HALF-loaded library either -- a partial list is harder to diagnose than an
   // obviously empty one.  The failure has to be reported, though, or "my
   // radios vanished" becomes unanswerable.
   fileName := NewTempFileName('json');
   WriteAllTextUTF8(fileName, '{ this is not json');

   store := TRadioConfigStore.Create;
   try
      ok := store.LoadFromFile(fileName, err);
      CheckFalse(ok, 'a malformed file is reported as a failure');
      CheckTrue(err <> '', 'and the reason is given');
      CheckEquals(0, store.RadioCount, 'the store is empty, not half-loaded');
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_JSONMissingFileIsReportedNotRaised;
var
   store: TRadioConfigStore;
   err: string;
begin
   BeginTest('Test_JSONMissingFileIsReportedNotRaised');
   // The first-run path depends on this: no file yet is an ordinary answer, so
   // the caller can fall through to migration or seeding.
   store := TRadioConfigStore.Create;
   try
      CheckFalse(store.LoadFromFile(NewTempFileName('json') + '.absent', err),
                 'absent file returns False');
      CheckTrue(err <> '', 'and says why');
      CheckEquals(0, store.RadioCount, 'store left empty');
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_JSONFileRoundTripsThroughDisk;
var
   store: TRadioConfigStore;
   fileName: string;
   original: TRadioDefinition;
   err: string;
begin
   BeginTest('Test_JSONFileRoundTripsThroughDisk');
   // SaveToFile/LoadFromFile together, because that pair is what production
   // actually calls -- the in-memory tests above would still pass if the file
   // were written in the wrong encoding or never flushed.
   fileName := NewTempFileName('json');
   original := MakeFullyPopulatedRadio('IC-7610');
   try
      store := TRadioConfigStore.Create;
      try
         CheckTrue(store.AddRadio(original.Clone, err), 'added: ' + err);
         store.ActiveProfileName := 'Default';
         store.SaveToFile(fileName);
      finally
         store.Free;
      end;

      CheckTrue(FileExists(fileName), 'the file was written');

      store := TRadioConfigStore.Create;
      try
         CheckTrue(store.LoadFromFile(fileName, err), 'loaded: ' + err);
         CheckEquals(1, store.RadioCount, 'one radio came back');
         CheckRadiosMatch(original, store.FindRadio('IC-7610'));
         CheckEquals('Default', store.ActiveProfileName, 'active profile');
      finally
         store.Free;
      end;
   finally
      original.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_JSONFileHasNoBOM;
var
   store: TRadioConfigStore;
   fileName: string;
   bytes: TBytes;
begin
   BeginTest('Test_JSONFileHasNoBOM');
   // RFC 8259: a JSON text must not begin with a byte order mark.  Delphi's
   // TFile.WriteAllText emits the encoding's preamble, so the first version of
   // SaveToFile wrote one -- our own reader tolerated it and Python's json.load
   // rejected the file outright.  Pinned here because the symptom appears only
   // in some OTHER tool, which is exactly the kind of defect that survives.
   //
   // Opposite of the rule for src\lang\*.pas, which must KEEP their BOM.
   fileName := NewTempFileName('json');
   store := TRadioConfigStore.Create;
   try
      store.SaveToFile(fileName);
   finally
      store.Free;
   end;

   bytes := ReadAllBytesFile(fileName);
   CheckTrue(Length(bytes) >= 3, 'the file has content');
   CheckFalse((bytes[0] = $EF) and (bytes[1] = $BB) and (bytes[2] = $BF),
              'no UTF-8 BOM at the start of the JSON');
   CheckEquals(Ord('{'), bytes[0], 'the file starts with the opening brace');
end;


{ ---------------------------------------------------------------- TCI -------
  The TCI settings moved out of "general" into their own "tci" section, and two
  of them (debug, maxTxSeconds) moved out of tr4w.ini at the same time.

  THE MIGRATION IS THE POINT OF THESE TESTS.  Every existing file on every
  operator's machine has general.tciServer and no tci section.  Reading only the
  new location would default enabled to False and turn the TCI server OFF on
  upgrade -- silently, at the moment the operator went looking for it.  That is
  the same silently-defaulted-to-a-legal-zero failure this project keeps
  meeting, and a rename is exactly where it happens.
  --------------------------------------------------------------------------- }

function TCIJson(const aBody: string): TJSONObject;
begin
   Result := TJSONObject.ParseJSONValue(aBody) as TJSONObject;
end;

procedure TRadioConfigStoreTests.Test_TCISectionRoundTrips;
var
   store: TRadioConfigStore;
   root: TJSONObject;
begin
   BeginTest('Test_TCISectionRoundTrips');
   store := TRadioConfigStore.Create;
   try
      store.TCIServerEnabled := True;
      store.TCIPort          := 50123;
      store.TCIBindAll       := True;
      store.TCIDebug         := True;
      store.TCIMaxTxSeconds  := 42;

      root := store.SaveToJSON;
      try
         store.Clear;
         store.LoadFromJSON(root);
         CheckTrue (store.TCIServerEnabled,          'enabled survives');
         CheckEquals(50123, store.TCIPort,           'port survives');
         CheckTrue (store.TCIBindAll,                'bindAll survives');
         CheckTrue (store.TCIDebug,                  'debug survives');
         CheckEquals(42, store.TCIMaxTxSeconds,      'maxTxSeconds survives');
      finally
         root.Free;
      end;
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_TCIMigratesFromGeneralTciServer;
var
   store: TRadioConfigStore;
   root: TJSONObject;
begin
   BeginTest('Test_TCIMigratesFromGeneralTciServer');
   // EXACTLY the shape of every file written before this change: the old key,
   // no tci section.  If this ever fails, upgrading silently disables the
   // operator's TCI server.
   root := TCIJson('{"version":1,"general":{"activeProfile":"","autoConnect":true,' +
                   '"tciServer":true},"radios":[],"profiles":[]}');
   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         CheckTrue(store.TCIServerEnabled,
                   'general.tciServer=true must survive the move to the tci section');
         // The settings that did not exist in the old file take their defaults.
         CheckEquals(180, store.TCIMaxTxSeconds, 'maxTxSeconds defaults to 180');
         CheckFalse(store.TCIDebug,              'debug defaults off');
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_TCINewSectionWinsOverTheOldKey;
var
   store: TRadioConfigStore;
   root: TJSONObject;
begin
   BeginTest('Test_TCINewSectionWinsOverTheOldKey');
   // A hand-edited file could carry both.  The new section is the system of
   // record; the old key is only a fallback for when the new one is ABSENT.
   // Getting this backwards would make the stale copy authoritative forever.
   root := TCIJson('{"version":1,"general":{"tciServer":true},' +
                   '"tci":{"enabled":false},"radios":[],"profiles":[]}');
   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         CheckFalse(store.TCIServerEnabled,
                    'tci.enabled=false must beat the legacy general.tciServer=true');
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

(* The registry's DefaultTCIServerPort, as this unit needs it. *)
function TestTCIPortOf(const aRegistryId: string): integer;
begin
   Result := 0;
   if aRegistryId = 'TCI' then
      begin
      Result := 50001;
      end;
end;

function TestTypeNameOf(const aRegistryId: string): string;
begin
   Result := 'type ' + aRegistryId;
end;

(* A one-radio library, for the TCI server port clash check. *)
function MakeClashStore(const aRegistryId, aAddress: string;
                        const aPort: integer): TRadioConfigStore;
var
   radio: TRadioDefinition;
   err: string;
begin
   Result := TRadioConfigStore.Create;
   radio := TRadioDefinition.Create;
   radio.Name       := 'My SDR';
   radio.RegistryId := aRegistryId;
   radio.IPAddress  := aAddress;
   radio.TCPPort    := aPort;
   Result.AddRadio(radio, err);
end;

procedure TRadioConfigStoreTests.Test_TCIServerPortClashWithLocalTCIRadio;
const
   ADDRESSES: array[0..5] of string =
      ('127.0.0.1', '127.1.2.3', 'localhost', 'LocalHost', '', '::1');
var
   store: TRadioConfigStore;
   i: integer;
begin
   BeginTest('Test_TCIServerPortClashWithLocalTCIRadio');
   for i := Low(ADDRESSES) to High(ADDRESSES) do
      begin
      store := MakeClashStore('TCI', ADDRESSES[i], 40001);
      try
         CheckEquals('My SDR', TCIRadioUsingServerPort(store, 40001, TestTCIPortOf),
                     'clash for address "' + ADDRESSES[i] + '"');
      finally
         store.Free;
      end;
      end;

   // Port 0 on the radio means the model's default, passed in by the caller.
   store := MakeClashStore('TCI', '127.0.0.1', 0);
   try
      CheckEquals('My SDR', TCIRadioUsingServerPort(store, 50001, TestTCIPortOf),
                  'radio default port clashes with server on that port');
      CheckEquals('', TCIRadioUsingServerPort(store, 40001, TestTCIPortOf),
                  'radio default port does not clash with another port');
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_TCIServerPortNoClash;
var
   store: TRadioConfigStore;
begin
   BeginTest('Test_TCIServerPortNoClash');

   store := MakeClashStore('TCI', '127.0.0.1', 40001);
   try
      CheckEquals('', TCIRadioUsingServerPort(store, 50001, TestTCIPortOf),
                  'a different server port does not clash');
   finally
      store.Free;
   end;

   store := MakeClashStore('TCI', '192.168.1.50', 40001);
   try
      CheckEquals('', TCIRadioUsingServerPort(store, 40001, TestTCIPortOf),
                  'a TCI radio on another PC does not clash');
   finally
      store.Free;
   end;

   store := MakeClashStore('K4', '127.0.0.1', 40001);
   try
      CheckEquals('', TCIRadioUsingServerPort(store, 40001, TestTCIPortOf),
                  'a non-TCI radio on the same port does not clash');
   finally
      store.Free;
   end;

   store := TRadioConfigStore.Create;
   try
      CheckEquals('', TCIRadioUsingServerPort(store, 40001, TestTCIPortOf),
                  'an empty library does not clash');
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_SavedRadiosAtAddress;
var
   store: TRadioConfigStore;
   err: string;

   procedure Add(const aName, aId, aAddress: string; aTransport: TRadioTransport);
   var
      radio: TRadioDefinition;
   begin
      radio := TRadioDefinition.Create;
      radio.Name       := aName;
      radio.RegistryId := aId;
      radio.IPAddress  := aAddress;
      radio.Transport  := aTransport;
      store.AddRadio(radio, err);
   end;

begin
   BeginTest('Test_SavedRadiosAtAddress');
   store := TRadioConfigStore.Create;
   try
      Add('Shack', 'IC9700', '192.0.2.10', rtNetwork);
      Add('Old serial', 'IC718', '192.0.2.10', rtSerial);
      Add('Twin A', 'K4', '192.0.2.20', rtNetwork);
      Add('Twin B', 'FLEX', ' 192.0.2.20 ', rtNetwork);
      Add('No address', 'IC705', '', rtNetwork);

      CheckEquals('Shack, type IC9700',
                  SavedRadiosAtAddress(store, '192.0.2.10', TestTypeNameOf),
                  'the network radio at the address, and not a serial one');
      CheckEquals('Twin A, type K4; Twin B, type FLEX',
                  SavedRadiosAtAddress(store, '192.0.2.20', TestTypeNameOf),
                  'two saved radios at one address are both named');
      CheckEquals('', SavedRadiosAtAddress(store, '192.0.2.30', TestTypeNameOf),
                  'nothing is saved at this address');
      CheckEquals('', SavedRadiosAtAddress(store, '', TestTypeNameOf),
                  'an empty address names no radio');
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_TCIDefaultsWhenAbsent;
var
   store: TRadioConfigStore;
   root: TJSONObject;
begin
   BeginTest('Test_TCIDefaultsWhenAbsent');
   // Neither the section nor the old key: a file from before TCI existed.
   root := TCIJson('{"version":1,"general":{},"radios":[],"profiles":[]}');
   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         CheckFalse(store.TCIServerEnabled, 'the server is OFF unless asked for');
         CheckFalse(store.TCIBindAll,       'loopback only unless asked for');
         CheckFalse(store.TCIDebug,         'debug off');
         CheckEquals(180, store.TCIMaxTxSeconds, 'maxTxSeconds default matches VC.pas');
         // 0 is the sentinel meaning "use the server's default", NOT port zero.
         // The store must not name 50001; the apply layer substitutes it.
         CheckEquals(0, store.TCIPort, 'port 0 means "the server decides"');
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

(* NY4I, 2026-12-10: a copy of tr4w.json marked read-only and renamed back
  made every save after the first fail. *)
procedure TRadioConfigStoreTests.Test_AReadOnlyFileIsRefusedNotWedged;
var
   fileName: string;
   reason: string;

   procedure MarkReadOnly(const aName: string);
   begin
{$IFDEF WINDOWS}
      SysUtils.FileSetAttr(aName, faReadOnly);
{$ENDIF}
   end;

begin
   BeginTest('Test_AReadOnlyFileIsRefusedNotWedged');
   fileName := CombinePath(TempDirectory, 'tr4w-readonly-save.json');

   CheckTrue(TryWriteAllTextUTF8(fileName, 'one', reason), 'the file is made: ' + reason);
{$IFDEF WINDOWS}
   MarkReadOnly(fileName);
   CheckTrue(FileIsReadOnly(fileName), 'it reads as read-only');
   CheckFalse(TryWriteAllTextUTF8(fileName, 'two', reason), 'a read-only file is refused');
   CheckEquals('one', ReadAllTextUTF8(fileName), 'and left as it was');
   CheckFalse(FileTextExists(fileName + '.bak'), 'with no .bak behind');
   CheckTrue(MakeFileWritable(fileName), 'the operator makes it writable');
{$ENDIF}
   CheckTrue(TryWriteAllTextUTF8(fileName, 'three', reason), 'and it saves: ' + reason);

   (* The state NY4I was left in: a read-only .bak already there. *)
   CheckTrue(TryWriteAllTextUTF8(fileName + '.bak', 'stale', reason), reason);
   MarkReadOnly(fileName + '.bak');
   CheckTrue(TryWriteAllTextUTF8(fileName, 'four', reason), 'past a read-only .bak: ' + reason);
   CheckEquals('four', ReadAllTextUTF8(fileName), 'the new content is in place');

   DeleteFileIfExists(fileName);
end;

procedure TRadioConfigStoreTests.Test_TCISaveStopsWritingTheOldKey;
var
   store: TRadioConfigStore;
   root, general: TJSONObject;
begin
   BeginTest('Test_TCISaveStopsWritingTheOldKey');
   // Writing both would give one setting two homes, and the next person to
   // hand-edit the file would have no way to tell which one wins.  The
   // migration completes itself on the first save precisely BECAUSE the old
   // key stops being written.
   store := TRadioConfigStore.Create;
   try
      store.TCIServerEnabled := True;
      root := store.SaveToJSON;
      try
         general := root.GetValue('general') as TJSONObject;
         CheckTrue(general <> nil, 'general section still exists');
         CheckTrue(general.GetValue('tciServer') = nil,
                   'general.tciServer must NO LONGER be written');
         CheckTrue(root.GetValue('tci') <> nil, 'the tci section is written');
         // The keys that genuinely are general stay put.
         CheckTrue(general.GetValue('activeProfile') <> nil, 'activeProfile stays in general');
         CheckTrue(general.GetValue('autoConnect')   = nil,
                   'autoConnect is no longer written -- the profile owns it (issue 286)');
      finally
         root.Free;
      end;
   finally
      store.Free;
   end;
end;


{ ------------------------------------------------------------ Logging ------
  The logging settings moved out of tr4w.ini into the store, so their ini rows
  are csJSON and CheckCommand no longer applies them.

  HasLoggingSection is the migration signal and is what these tests are really
  about: it tells the apply layer "the file had nothing, seed from the ini this
  once".  If it ever reported True for a file with no logging section, an
  operator upgrading with DEBUG LOG LEVEL = DEBUG would silently drop to INFO
  at the moment they were trying to diagnose something -- and nothing else in
  the program would notice.
  --------------------------------------------------------------------------- }

procedure TRadioConfigStoreTests.Test_LoggingRoundTrips;
var
   store: TRadioConfigStore;
   root: TJSONObject;
begin
   BeginTest('Test_LoggingRoundTrips');
   store := TRadioConfigStore.Create;
   try
      store.LogLevelName    := 'TRACE';
      store.HamLibDebug     := True;
      store.HamLibAsyncOnly := True;
      store.HamLibTrace     := True;
      store.TelnetDebug     := True;

      root := store.SaveToJSON;
      try
         store.Clear;
         store.LoadFromJSON(root);
         CheckEquals('TRACE', store.LogLevelName, 'level survives');
         CheckTrue(store.HamLibDebug,     'hamlibDebug survives');
         CheckTrue(store.HamLibAsyncOnly, 'hamlibAsyncOnly survives');
         CheckTrue(store.HamLibTrace,     'hamlibTrace survives');
         CheckTrue(store.TelnetDebug,     'telnetDebug survives');
         CheckTrue(store.HasLoggingSection, 'a saved store has the section');
      finally
         root.Free;
      end;
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_LoggingLevelIsAName;
var
   store: TRadioConfigStore;
   root: TJSONObject;
   logging: TJSONObject;
begin
   BeginTest('Test_LoggingLevelIsAName');
   // The level is written as its SPELLING, never as the enum's ordinal.  An
   // ordinal would silently change meaning the day a level is inserted into
   // tLogLevels, and would tell an operator reading their own settings file
   // nothing at all.
   store := TRadioConfigStore.Create;
   try
      store.LogLevelName := 'DEBUG';
      root := store.SaveToJSON;
      try
         logging := root.GetValue(JSONKEY_LOGGING) as TJSONObject;
         CheckTrue(logging <> nil, 'the logging section is written');
         CheckEquals('DEBUG', logging.GetValue('level').Value,
                     'the level is stored as a name, not a number');
      finally
         root.Free;
      end;
   finally
      store.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_LoggingAbsentSectionIsReported;
var
   store: TRadioConfigStore;
   root: TJSONObject;
begin
   BeginTest('Test_LoggingAbsentSectionIsReported');
   // EXACTLY the shape of every file written before this change.  False here is
   // what triggers the one-time seed from tr4w.ini; a wrong True silently
   // discards the operator's existing log level.
   root := TCIJson('{"version":1,"general":{},"radios":[],"profiles":[]}');
   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         CheckFalse(store.HasLoggingSection,
                    'no logging section must be REPORTED, so the ini can be read once');
         (* NO OPINION, not INFO (2026-09-19): the level's home is
           Settings.Log.DebugLevel, and a store default imposed over it at
           every start is how a fresh install ran at INFO. *)
         CheckEquals('', store.LogLevelName, 'and the level is "no opinion"');
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_LoggingPresentSectionSuppressesTheSeed;
var
   store: TRadioConfigStore;
   root: TJSONObject;
begin
   BeginTest('Test_LoggingPresentSectionSuppressesTheSeed');
   // Once the section exists, the ini must never be consulted again -- else a
   // stale ini line would resurrect a setting the operator deliberately turned
   // off.  An EMPTY section still counts as present.
   root := TCIJson('{"version":1,"general":{},"logging":{},"radios":[],"profiles":[]}');
   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         CheckTrue(store.HasLoggingSection,
                   'an empty logging section is still a section');
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

procedure TRadioConfigStoreTests.SetUp;
begin
   inherited SetUp;
   (* EMPTY, AND OURS. The backend is a unit global in uKeychain, so without
     this the suite inherits whatever the previously-run suite installed --
     which is how the JSON round trip came to pass for a reason that had
     nothing to do with this store. *)
   InstallTestKeychain;
end;

(* CW SPEED SYNC AND SO2R ENABLED SURVIVE A RESTART -- RTC, 2026-11-01.
   ProfileToJSON wrote neither and LoadFromJSON read neither, so a box ticked in
   Preferences was gone at the next start; only the retired ini carried them.
   The values below differ from the radio definition's (its CWSpeedSync is
   True) so a load that fell back to the radio would fail. *)
procedure TRadioConfigStoreTests.Test_JSONRoundTripsProfileSpeedSyncAndSO2R;
var
   store: TRadioConfigStore;
   root: TJSONObject;
   prof: TStationProfile;
   loaded: TStationProfile;
   err: string;
begin
   BeginTest('Test_JSONRoundTripsProfileSpeedSyncAndSO2R');
   store := TRadioConfigStore.Create;
   try
      CheckTrue(store.AddRadio(MakeFullyPopulatedRadio('A'), err), 'radio A: ' + err);
      CheckTrue(store.AddRadio(MakeFullyPopulatedRadio('B'), err), 'radio B: ' + err);

      prof := TStationProfile.Create;
      prof.Name        := 'Mixed';
      store.SetProfileRadioByName(prof, 1, 'A');
      store.SetProfileRadioByName(prof, 2, 'B');
      prof.SpeedSync1  := False;
      prof.SpeedSync2  := True;
      prof.TwoRadioMode := True;
      CheckTrue(store.AddProfile(prof, err), 'profile Mixed: ' + err);

      prof := TStationProfile.Create;
      prof.Name        := 'Flipped';
      store.SetProfileRadioByName(prof, 1, 'A');
      store.SetProfileRadioByName(prof, 2, 'B');
      prof.SpeedSync1  := True;
      prof.SpeedSync2  := False;
      prof.TwoRadioMode := False;
      CheckTrue(store.AddProfile(prof, err), 'profile Flipped: ' + err);

      root := store.SaveToJSON;
   finally
      store.Free;
   end;

   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         loaded := store.FindProfile('Mixed');
         CheckTrue(loaded <> nil, 'Mixed came back');
         CheckFalse(loaded.SpeedSync1,  'Mixed: slot 1 off, though its radio says on');
         CheckTrue(loaded.SpeedSync2,   'Mixed: slot 2 on');
         CheckTrue(loaded.TwoRadioMode,  'Mixed: SO2R on');

         loaded := store.FindProfile('Flipped');
         CheckTrue(loaded <> nil, 'Flipped came back');
         CheckTrue(loaded.SpeedSync1,   'Flipped: slot 1 on');
         CheckFalse(loaded.SpeedSync2,  'Flipped: slot 2 off, though its radio says on');
         CheckFalse(loaded.TwoRadioMode, 'Flipped: SO2R off, though two radios are set');
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

(* A tr4w.json written before the keys existed has none.  False would silently
   turn off a sync the radio definition still says is on, so a missing key is
   seeded from the slot's radio, the rule the ini seeding uses.  A key that IS there is the operator's word. *)
procedure TRadioConfigStoreTests.Test_JSONProfileWithoutSpeedSyncKeysSeedsFromTheRadios;
var
   store: TRadioConfigStore;
   root: TJSONObject;
   loaded: TStationProfile;
begin
   BeginTest('Test_JSONProfileWithoutSpeedSyncKeysSeedsFromTheRadios');
   root := TJSONObject(TJSONObject.ParseJSONValue(
      '{"radios":[{"name":"K3","registryId":"K3","cwSpeedSync":true},' +
      '           {"name":"IC-7100","registryId":"IC7100"}],' +
      ' "profiles":[{"name":"Old","radio1":"K3","radio2":"IC-7100"},' +
      '             {"name":"Chosen","radio1":"K3","radio2":"IC-7100",' +
      '              "speedSync1":false,"speedSync2":true,"so2rEnabled":false}],' +
      ' "general":{"activeProfile":"Old"}}'));
   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);

         loaded := store.FindProfile('Old');
         CheckTrue(loaded <> nil, 'Old is there');
         CheckTrue(loaded.SpeedSync1,  'seeded on from K3');
         CheckFalse(loaded.SpeedSync2, 'seeded off from the IC-7100');
         CheckFalse(loaded.TwoRadioModeStated, 'no key: nothing stated (issue 538)');

         loaded := store.FindProfile('Chosen');
         CheckTrue(loaded <> nil, 'Chosen is there');
         CheckFalse(loaded.SpeedSync1,  'the file says off, whatever K3 says');
         CheckTrue(loaded.SpeedSync2,   'the file says on, whatever the IC-7100 says');
         CheckFalse(loaded.TwoRadioModeStated, 'the old key is not a statement');
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

(* SAVE MUST REACH THE RUNNING RADIO WHEN THE PROFILE'S CW SETTINGS CHANGE.
   Speed sync and CW output are the profile's, so the radio-definition
   comparison cannot see either move.  The snapshot records them at render
   time; nothing recorded means nothing can have changed. *)
procedure TRadioConfigStoreTests.Test_AppliedSnapshotSeesAProfileSpeedSyncAndCWOutputChange;
var
   snap: TAppliedRadioSnapshot;
begin
   BeginTest('Test_AppliedSnapshotSeesAProfileSpeedSyncAndCWOutputChange');
   snap := TAppliedRadioSnapshot.Create;
   try
      CheckFalse(snap.SpeedSyncChanged(1, True),     'nothing applied: no sync change');
      CheckFalse(snap.CWOutputChanged(1, 'NONE', ''), 'nothing applied: no output change');

      snap.RecordProfileSlot(1, False, 'CAT', '');
      CheckTrue(snap.SpeedSyncChanged(1, True),      'sync ticked after the apply');
      CheckFalse(snap.SpeedSyncChanged(1, False),    'sync unchanged');
      CheckTrue(snap.CWOutputChanged(1, 'NONE', ''), 'output changed (CAT -> NONE)');
      CheckFalse(snap.CWOutputChanged(1, 'CAT', ''), 'output unchanged');
      CheckTrue(snap.CWOutputChanged(1, 'Desk WinKey', 'k-1'),
                'CAT -> a keyer is a change');

      CheckFalse(snap.SpeedSyncChanged(2, True),     'slot 2 was never applied');
      CheckFalse(snap.CWOutputChanged(2, 'NONE', ''), 'slot 2 was never applied');

      snap.RecordProfileSlot(2, True, 'SERIAL 4', '');
      CheckFalse(snap.SpeedSyncChanged(2, True),     'slot 2 recorded on, still on');
      CheckTrue(snap.SpeedSyncChanged(2, False),     'slot 2 unticked');

      (* A KEYER, BY ID (review H6). *)
      snap.RecordProfileSlot(1, False, 'Desk WinKey', 'k-1');
      CheckFalse(snap.CWOutputChanged(1, 'Shack WinKey', 'k-1'),
                 'the same keyer renamed is NOT a change');
      CheckTrue(snap.CWOutputChanged(1, 'Desk WinKey', 'k-2'),
                'another keyer (even one given the old name) is a change');
      CheckTrue(snap.CWOutputChanged(1, 'CAT', ''), 'a keyer -> CAT is a change');
      CheckFalse(snap.CWOutputChanged(1, 'Desk WinKey', ''),
                 'no Id on one side: the name decides, and it is the same');
      CheckTrue(snap.CWOutputChanged(1, 'Shack WinKey', ''),
                'no Id on one side: the name decides (a pre-id profile renamed)');

      snap.Clear;
      CheckFalse(snap.SpeedSyncChanged(1, True),     'cleared: nothing to change from');
      CheckFalse(snap.CWOutputChanged(1, 'NONE', ''), 'cleared: nothing to change from');
   finally
      snap.Free;
   end;
end;

(* CONNECT AT STARTUP IS THE PROFILE'S (issue 286). On by default, because
   every start before this connected the active profile's radios; copied by
   Assign and Clone, and seen by SameAs, or Preferences could neither copy
   a profile nor notice the box changing. *)
procedure TRadioConfigStoreTests.Test_ProfileConnectAtStartupDefaultsOnAndTravels;
var
   prof, twin: TStationProfile;
begin
   BeginTest('Test_ProfileConnectAtStartupDefaultsOnAndTravels');
   prof := TStationProfile.Create;
   try
      CheckTrue(prof.ConnectAtStartup, 'a new profile connects at startup');

      prof.ConnectAtStartup := False;
      twin := prof.Clone;
      try
         CheckFalse(twin.ConnectAtStartup, 'Clone carries it');
         CheckTrue(twin.SameAs(prof), 'equal when it matches');
         twin.ConnectAtStartup := True;
         CheckFalse(twin.SameAs(prof), 'SameAs sees it change');
      finally
         twin.Free;
      end;
   finally
      prof.Free;
   end;
end;

(* EVERY FILE WRITTEN BEFORE ISSUE 286: no profile key, and a station-wide
   general.autoConnect that nothing ever read -- false on most stations,
   whose radios connected anyway. The profile must read ON, the old key must
   not be reported as unknown (that is an ERROR at every start), and the
   next save must not write it. *)
procedure TRadioConfigStoreTests.Test_OldFileWithoutTheKeyConnectsAndDropsGeneralAutoConnect;
var
   store: TRadioConfigStore;
   root, saved, general: TJSONObject;
   loaded: TStationProfile;
begin
   BeginTest('Test_OldFileWithoutTheKeyConnectsAndDropsGeneralAutoConnect');
   root := TJSONObject(TJSONObject.ParseJSONValue(
      '{"radios":[{"name":"K3","registryId":"K3"}],' +
      ' "profiles":[{"name":"Old","radio1":"K3"},' +
      '             {"name":"Off","radio1":"K3","connectAtStartup":false}],' +
      ' "general":{"activeProfile":"Old","autoConnect":false}}'));
   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);

         loaded := store.FindProfile('Old');
         CheckTrue(loaded <> nil, 'Old is there');
         CheckTrue(loaded.ConnectAtStartup,
                   'no key reads ON, whatever general.autoConnect said');
         loaded := store.FindProfile('Off');
         CheckTrue(loaded <> nil, 'Off is there');
         CheckFalse(loaded.ConnectAtStartup, 'a key that is there is the operator''s word');

         CheckTrue(store.UnknownKeys.IndexOf('general.autoConnect') < 0,
                   'the retired key is known, so not reported');

         saved := store.SaveToJSON;
         try
            general := saved.GetValue('general') as TJSONObject;
            CheckTrue(general <> nil, 'general is written');
            CheckTrue(general.GetValue('autoConnect') = nil,
                      'the next save drops general.autoConnect');
         finally
            saved.Free;
         end;
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

(* THE START-UP RULE. Anything short of a resolved profile that says no
   connects -- an unresolved profile must never mean "no radios". *)
procedure TRadioConfigStoreTests.Test_StartupRuleConnectsUnlessAProfileSaysNo;
var
   prof: TStationProfile;
begin
   BeginTest('Test_StartupRuleConnectsUnlessAProfileSaysNo');
   CheckTrue(ProfileConnectsAtStartup(nil), 'no profile: connect');
   prof := TStationProfile.Create;
   try
      CheckTrue(ProfileConnectsAtStartup(prof), 'a default profile: connect');
      prof.ConnectAtStartup := False;
      CheckFalse(ProfileConnectsAtStartup(prof), 'a profile that says no: do not');
   finally
      prof.Free;
   end;
end;

procedure TRadioConfigStoreTests.RunAllTests;
begin
   try
   Test_RoundTripsEveryRadioField;
   Test_RoundTripsProfiles;
   Test_SaveRemovesDeletedSections;
   Test_LoadOfEmptyFileYieldsEmptyStore;
   Test_UnknownJSONKeysAreCollected;
   Test_EveryKeyWrittenIsKnown;
   Test_IniImportStillReadsAPlaintextPassword;
   Test_NetworkPasswordIsNeverWrittenToTheFile;
   Test_NetworkPasswordComesBackFromTheVault;
   Test_LegacyPlaintextPasswordIsReadThenMovedToTheVault;
   Test_DeletingARadioRemovesItsPassword;
   Test_AnUnreadablePasswordKeepsItsReference;
   Test_NoVaultMeansNoPasswordAnywhere;
   Test_ClusterPasswordGoesToTheVaultToo;
   Test_AnEmptyLibraryPasswordAsksTheVaultNothing;
   Test_AClearedRadioPasswordIsStillRemoved;
   Test_AClearedClusterPasswordIsStillRemoved;
   Test_TheActiveClusterIsAnId;
   Test_AnOldClusterFileKeepsItsActiveClusterAndPassword;
   Test_AClearedLoggerKeyIsStillRemoved;
   Test_TCISectionRoundTrips;
   Test_TCIMigratesFromGeneralTciServer;
   Test_TCINewSectionWinsOverTheOldKey;
   Test_TCIDefaultsWhenAbsent;
   Test_TCIServerPortClashWithLocalTCIRadio;
   Test_TCIServerPortNoClash;
   Test_SavedRadiosAtAddress;
   Test_TCISaveStopsWritingTheOldKey;
   Test_AReadOnlyFileIsRefusedNotWedged;
   Test_LoggingRoundTrips;
   Test_LoggingLevelIsAName;
   Test_LoggingAbsentSectionIsReported;
   Test_LoggingPresentSectionSuppressesTheSeed;

   Test_AddRejectsBlankAndDuplicateNames;
   Test_ADuplicateHasItsOwnId;
   Test_ASharedIdIsRepairedOnLoad;
   Test_SavedPortsGetTheirPermanentNames;
   Test_ASharedKeyerIdIsRepairedOnLoad;
   Test_NameMatchingIsCaseInsensitive;
   Test_RenameFixesProfileReferences;
   Test_RenameToTakenNameRefused;
   Test_RenameToADifferentSpellingOfItselfAllowed;
   Test_DeleteReferencedRadioRefused;
   Test_DeleteUnreferencedRadioAllowed;
   Test_DeleteActiveProfileClearsActiveName;
   Test_UniqueRadioNameDedupes;

   Test_ValidateCatchesDanglingReference;
   Test_ValidateCatchesSameRadioInBothSlots;
   Test_ValidateCatchesSerialPortCollision;
   Test_ValidateAllowsNetworkRadiosSharingNothing;
   Test_ValidateCatchesMissingActiveProfile;

   Test_SeedFromLegacyIniBuildsBothSlots;
   Test_SeedSkipsUnconfiguredSlot;
   Test_SeedWithNoRadiosProducesEmptyStore;
   Test_SeedInfersNetworkTransport;
   Test_SeedInfersNetworkFromTcpIpControlPort;
   Test_NetworkRadioSurvivesRenderThenSeed;
   Test_SeedUsesFactoryIdAndLegacyNetworkNames;
   Test_SeedDedupesIdenticalSlotNames;

   Test_JSONWithoutIdsMigratesProfileReferences;
   Test_RenameLeavesProfileReferencesAlone;
   Test_ActiveRotatorSurvivesBeingRetyped;
   Test_SeveralRotatorsCanBeActive;
   Test_AntennasRoundTrip;
   Test_RotatorBandsBecomeAnAntenna;
   Test_AnAntennaHasOneRotator;
   Test_JSONRotatorTcpPortIsOptionalAndRoundTrips;
   Test_JSONRoundTripsEveryRadioField;
   Test_JSONRoundTripsProfilesAndGeneral;
   Test_JSONStoresTheSchemaVersion;
   Test_JSONNameSurvivesIniHostileCharacters;
   Test_JSONLoadOfGarbageLeavesAnEmptyStore;
   Test_JSONMissingFileIsReportedNotRaised;
   Test_JSONFileRoundTripsThroughDisk;
   Test_JSONFileHasNoBOM;
   Test_JSONRoundTripsProfileSpeedSyncAndSO2R;
   Test_JSONProfileWithoutSpeedSyncKeysSeedsFromTheRadios;
   Test_AppliedSnapshotSeesAProfileSpeedSyncAndCWOutputChange;
   Test_ProfileConnectAtStartupDefaultsOnAndTravels;
   Test_OldFileWithoutTheKeyConnectsAndDropsGeneralAutoConnect;
   Test_StartupRuleConnectsUnlessAProfileSaysNo;
   Test_LegacyIniHasRadiosDetectsFactoryOnlySlot;
   Test_SeedIfEmptyBuildsBothSlotsWithKeyerLines;
   Test_SeedIfEmptyLeavesAnExistingLibraryAlone;
   Test_RemovalRefusedUntilTheRadiosAreSeeded;

   Test_AppliedSnapshotSeesAChangedPassword;
   Test_AppliedSnapshotIgnoresAnUnappliedSlot;
   Test_AppliedSnapshotSeesSlotEmptiedOrFilled;
   Test_AppliedSnapshotSeesADifferentRadioInTheSlot;
   Test_AppliedSnapshotKeepsItsOwnCopy;
   Test_AppliedSnapshotSeesAChangedKeyer;
   Test_ActiveSettingsChangedSeesAMovedWinKeyer;
   Test_ActiveSettingsChangedIgnoresAKeyerRename;
   Test_PortConflictsIncludeTheWinKeyer;

   Test_PollRateIsCopiedComparedAndCloned;
   Test_AppliedSnapshotSeesAChangedPollRate;
   Test_PollRateClampIsTheGuardAgainstAZeroSlot;
   Test_FormerPollRatePrecedence;
   Test_JSONWithoutPollRateIsSeededFromTheFormerRate;
   Test_SeedOfTheDefaultRateChangesNothing;
   Test_AnEarlySaveKeepsARadioWaitingForItsSeed;
   Test_LegacyIniSeedCarriesTheStationPollRate;
   finally
      // Even if a test escapes with an exception, the fixture files go.
      RemoveTempInis;
   end;
end;

(* ---------------------------------------------------------------------
  FREQUENCY POLL RATE, PER RADIO (issue 235 step 3).

  The rate left the settings object for the radio definition. What can go
  wrong without a compiler noticing: a copy path that forgets the field (the
  editor edits a clone and Assigns it back), a comparison that forgets it (the
  edit never reaches a live radio -- the IC-9700 shape), a zero reaching
  Sleep, and an old station's rate lost on the way across.
  --------------------------------------------------------------------- *)

procedure TRadioConfigStoreTests.Test_PollRateIsCopiedComparedAndCloned;
var
   a, b, c: TRadioDefinition;
begin
   BeginTest('Test_PollRateIsCopiedComparedAndCloned');
   a := TRadioDefinition.Create;
   b := nil;
   c := nil;
   try
      CheckEquals(FREQUENCY_POLL_RATE_DEFAULT, a.FrequencyPollRate,
                  'a new definition polls at the default');
      a.FrequencyPollRate := 400;

      b := a.Clone;
      CheckEquals(400, b.FrequencyPollRate, 'Clone carries the rate');
      CheckTrue(a.SameAs(b), 'a clone is the same radio');

      c := TRadioDefinition.Create;
      c.Assign(a);
      CheckEquals(400, c.FrequencyPollRate, 'Assign carries the rate');

      c.FrequencyPollRate := 401;
      CheckFalse(a.SameAs(c), 'a radio differing ONLY in its rate is a different radio');
   finally
      c.Free;
      b.Free;
      a.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_AppliedSnapshotSeesAChangedPollRate;
var
   snap: TAppliedRadioSnapshot;
   live, edited: TRadioDefinition;
begin
   BeginTest('Test_AppliedSnapshotSeesAChangedPollRate');
   snap   := TAppliedRadioSnapshot.Create;
   live   := MakeFullyPopulatedRadio('K3S');
   edited := nil;
   try
      snap.RecordSlot(1, live);
      CheckFalse(snap.SlotChanged(1, live), 'the applied radio is not a change');

      edited := live.Clone;
      edited.FrequencyPollRate := live.FrequencyPollRate + 10;
      CheckTrue(snap.SlotChanged(1, edited),
                'an edited poll rate MUST be seen as needing a re-apply, ' +
                'or Save leaves the live radio polling at its startup rate');
   finally
      edited.Free;
      live.Free;
      snap.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_PollRateClampIsTheGuardAgainstAZeroSlot;
begin
   BeginTest('Test_PollRateClampIsTheGuardAgainstAZeroSlot');
   CheckEquals(FREQUENCY_POLL_RATE_MIN, ClampFrequencyPollRate(0),
               'a slot the applier never reached reads as the minimum, never Sleep(0)');
   CheckEquals(FREQUENCY_POLL_RATE_MIN, ClampFrequencyPollRate(-5), 'below the range');
   CheckEquals(FREQUENCY_POLL_RATE_MAX, ClampFrequencyPollRate(5000), 'above the range');
   CheckEquals(250, ClampFrequencyPollRate(250), 'inside the range is untouched');
   CheckTrue(FrequencyPollRateInRange(FREQUENCY_POLL_RATE_MIN), 'the minimum is legal');
   CheckTrue(FrequencyPollRateInRange(FREQUENCY_POLL_RATE_MAX), 'the maximum is legal');
   CheckFalse(FrequencyPollRateInRange(FREQUENCY_POLL_RATE_MIN - 1), 'one below is not');
   CheckFalse(FrequencyPollRateInRange(FREQUENCY_POLL_RATE_MAX + 1), 'one above is not');
   (* THE OLD GLOBAL'S DEFAULT. A radio that never states a rate must behave
     exactly as every radio did before the move. *)
   CheckEquals(10, FREQUENCY_POLL_RATE_DEFAULT, 'the default is the old global default');
end;

procedure TRadioConfigStoreTests.Test_FormerPollRatePrecedence;
begin
   BeginTest('Test_FormerPollRatePrecedence');
   CheckEquals(250, ResolveFormerFrequencyPollRate(250, '40'),
               'the settings section wins over the legacy bucket');
   CheckEquals(40, ResolveFormerFrequencyPollRate(0, '40'),
               'the bucket fills in when the section had none');
   CheckEquals(40, ResolveFormerFrequencyPollRate(0, ' 40 '), 'a padded bucket value');
   CheckEquals(FREQUENCY_POLL_RATE_DEFAULT, ResolveFormerFrequencyPollRate(0, ''),
               'neither home: the default');
   CheckEquals(FREQUENCY_POLL_RATE_DEFAULT, ResolveFormerFrequencyPollRate(0, 'FAST'),
               'a bucket value that is not a number is skipped');
   CheckEquals(FREQUENCY_POLL_RATE_MAX, ResolveFormerFrequencyPollRate(0, '5000'),
               'an out-of-range bucket value is clamped, as the subrange did');
end;

procedure TRadioConfigStoreTests.Test_JSONWithoutPollRateIsSeededFromTheFormerRate;
var
   store: TRadioConfigStore;
   root: TJSONObject;
begin
   BeginTest('Test_JSONWithoutPollRateIsSeededFromTheFormerRate');
   (* One radio from a file written before the move (no member), one from a
     file written after it (its own rate). Only the first inherits. *)
   root := TJSONObject(TJSONObject.ParseJSONValue(
      '{"radios":[{"name":"K3","registryId":"K3"},' +
      '           {"name":"K4","registryId":"K4","frequencyPollRate":500}]}'));
   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         CheckEquals(FREQUENCY_POLL_RATE_DEFAULT, store.FindRadio('K3').FrequencyPollRate,
                     'an absent member reads as the default until seeded');
         CheckEquals(500, store.FindRadio('K4').FrequencyPollRate,
                     'a stated rate is read');

         CheckEquals(1, store.SeedUnstatedFrequencyPollRates(50),
                     'exactly the radio without a rate changes');
         CheckEquals(50, store.FindRadio('K3').FrequencyPollRate,
                     'it inherits the station''s former rate');
         CheckEquals(500, store.FindRadio('K4').FrequencyPollRate,
                     'a radio with its own rate keeps it');

         CheckEquals(0, store.SeedUnstatedFrequencyPollRates(75),
                     'the seed happens once per load, not again');
         CheckEquals(50, store.FindRadio('K3').FrequencyPollRate, 'and is not repeated');
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_SeedOfTheDefaultRateChangesNothing;
var
   store: TRadioConfigStore;
   root: TJSONObject;
begin
   BeginTest('Test_SeedOfTheDefaultRateChangesNothing');
   (* THE CASE THAT KEEPS THE CORPUS FIXTURE AND NY4I'S FILE UNWRITTEN: their
     former rate is the default, an absent member already reads as it, and
     the caller saves only when this answers more than zero. *)
   root := TJSONObject(TJSONObject.ParseJSONValue(
      '{"radios":[{"name":"K3","registryId":"K3"}]}'));
   try
      store := TRadioConfigStore.Create;
      try
         store.LoadFromJSON(root);
         CheckEquals(0, store.SeedUnstatedFrequencyPollRates(FREQUENCY_POLL_RATE_DEFAULT),
                     'seeding the default changes no radio, so nothing is saved');
      finally
         store.Free;
      end;
   finally
      root.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_AnEarlySaveKeepsARadioWaitingForItsSeed;
var
   first, second: TRadioConfigStore;
   root, saved: TJSONObject;
   text: string;
begin
   BeginTest('Test_AnEarlySaveKeepsARadioWaitingForItsSeed');
   (* THE ORDERING HAZARD. At startup the Cabrillo header store or the
     external logger seed can save this file BEFORE the poll-rate seed runs.
     If that save wrote the default, the radio would look as though it had
     chosen 10 and a station at 100 ms would silently become 10. *)
   root := TJSONObject(TJSONObject.ParseJSONValue(
      '{"radios":[{"name":"K3","registryId":"K3"},' +
      '           {"name":"K4","registryId":"K4","frequencyPollRate":10}]}'));
   first := TRadioConfigStore.Create;
   second := TRadioConfigStore.Create;
   saved := nil;
   try
      first.LoadFromJSON(root);
      saved := first.SaveToJSON;
      text := saved.ToJSON;
      CheckEquals(1, (Length(text) - Length(StringReplace(text, 'frequencyPollRate', '',
                                                          [rfReplaceAll])))
                     div Length('frequencyPollRate'),
                  'only the radio that STATED a rate writes one; the other stays waiting');

      second.LoadFromJSON(saved);
      CheckEquals(1, second.SeedUnstatedFrequencyPollRates(100),
                  'after that save the waiting radio is still seeded');
      CheckEquals(100, second.FindRadio('K3').FrequencyPollRate, 'with the station''s rate');
      CheckEquals(10, second.FindRadio('K4').FrequencyPollRate,
                  'a radio that chose 10 keeps 10');

      (* AND ONCE SEEDED, IT IS WRITTEN. *)
      FreeAndNil(saved);
      saved := second.SaveToJSON;
      text := saved.ToJSON;
      CheckTrue(Pos('"frequencyPollRate" : 100', text) +
                Pos('"frequencyPollRate":100', text) > 0,
                'the seeded rate is written: ' + text);
   finally
      saved.Free;
      second.Free;
      first.Free;
      root.Free;
   end;
end;

procedure TRadioConfigStoreTests.Test_LegacyIniSeedCarriesTheStationPollRate;
var
   ini: TMemIniFile;
   store: TRadioConfigStore;
   i: integer;
begin
   BeginTest('Test_LegacyIniSeedCarriesTheStationPollRate');
   ini := MakeLegacyIni;
   store := TRadioConfigStore.Create;
   try
      (* In tr4w.ini the rate was ONE station-wide command, not a slot key. *)
      ini.WriteString('COMMANDS', 'FREQUENCY POLL RATE', '75');
      store.SeedFromLegacyIni(ini);
      CheckTrue(store.RadioCount > 0, 'the fixture seeds radios');
      for i := 0 to store.RadioCount - 1 do
         begin
         CheckEquals(75, store.Radio(i).FrequencyPollRate,
                     store.Radio(i).Name + ' inherits the station''s rate');
         end;
   finally
      store.Free;
      ini.Free;
   end;
end;

end.
