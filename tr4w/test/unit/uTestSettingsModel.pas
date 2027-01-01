unit uTestSettingsModel;
{$I ..\..\src\tr4w.inc}
(*
  The settings object -- published properties streamed by RTTI.

  WHAT THESE PIN, and why each one is worth a test rather than an assumption:

    * A ROUND TRIP.  The whole point of the shape is that the property name is
      the key and the property type is the type.  If that breaks, a setting is
      silently lost on the next save rather than reported.

    * AN ABSENT KEY LEAVES THE PROPERTY ALONE.  This is the entire
      forward-compatibility story: a settings file written by an older build
      must not reset a property that build had never heard of.  It is a
      behaviour of fpjsonrtti, not of TR4W, which is exactly why it is pinned
      here -- a library behaviour nobody verified is a library behaviour that
      changes under you.

    * DEFAULTS COME FROM Create.  A `default` directive tells the STREAMER it
      may omit a value; it initialises nothing.  These are the values the typed
      constants in logstuff.pas carried, and getting them wrong means a port
      number of zero rather than an absent setting.

    * THE LEGACY IMPORT READS THE OLD SPELLINGS.  It runs exactly once per
      installation, so a mistake in it is not self-correcting: it silently
      resets a station to defaults on the one start that mattered.
*)

interface

uses
   SysUtils, Classes, uTR4WTestFramework, uJSON, uSettingsModel,
   uKeychain,   // InstallTestKeychain -- never the real vault
   uCFG,   // CommandIsRetired -- the names that replaced the csRem rows
   VC;     // tr4wColorsSA / trAlert -- the ALERT COLOR default is pinned to it

type
   TSettingsModelTests = class(TTestCase)
   protected
      procedure Test_DefaultsAreTheOnesTheGlobalsHad;
      procedure Test_RoundTripsThroughJSON;
      procedure Test_AnAbsentKeyLeavesThePropertyAlone;
      procedure Test_TheFormerFrequencyPollRateIsCarried;
      procedure Test_ShareSpotsDefaultsOnAndSurvivesAnOlderFile;
      procedure Test_LegacyImportReadsTheOldCommandSpellings;
      procedure Test_LegacyImportKeepsWhatItCannotRead;
      procedure Test_CommandNamesDeriveFromThePropertyPaths;
      procedure Test_SetAndGetByCommandName;
      procedure Test_ARealReadsBackInTheSpellingItIsSetBy;
      procedure Test_EveryCommandReadsByName;
      procedure Test_AnUnknownCommandIsRefused;
      procedure Test_BandDefaultsAreTheOnesTheGlobalsHad;
      procedure Test_TheElevenRetiredRowsStillResolveByName;
      procedure Test_TheDerivedNameAnExceptionReplacedIsGone;
      procedure Test_ASetterRaisesTheChange;
      procedure Test_AssigningTheSameValueRaisesNothing;
      procedure Test_AWithdrawnCommandIsStillAccepted;
      procedure Test_NoRetiredNameIsAlsoLiveOrOwned;
      procedure Test_TheSevenContestRuleSettingsAreRetired;
      procedure Test_AWithdrawnNameIsReportedOncePerSession;
      procedure Test_AStoreOwnedCommandIsAcceptedAndIsNotRetired;
      procedure Test_ARangeIsPartOfTheType;
      procedure Test_TheTelnetConsoleCapIsBoundedAndDefaulted;
      procedure Test_AStoredValueOutOfRangeIsClamped;
      procedure Test_TheReadPathAndTheWritePathAgree;
      procedure Test_AContestParameterNeverReachesTheJson;
      procedure Test_ASecretNeverReachesTheJson;
      procedure Test_ALegacyPlaintextPasswordIsKeptAndMigrated;
      procedure Test_EveryCommandNameIsTheOneAConfigFileUses;
      procedure Test_AStaleIniCannotOverrideTheStore;
      procedure Test_AContestFileStillOverridesForItsContest;
      procedure Test_MessageDefaultsAreTheOnesInitializeStringsSeeded;
      procedure Test_EveryMessageCommandReachesItsOwnProperty;
      procedure Test_ABoundedSettingOffersItsValues;
      procedure Test_ARegisteredVocabularyIsAlsoTheRefusal;
      procedure Test_AnEnumSettingSpeaksTheFilesSpellings;
      procedure Test_TheTailcatAddressIsASecretTrimmedAndBounded;
      procedure Test_TheDigitalSettingsDefaultAndResolve;
   public
      procedure RunAllTests; override;
   end;

implementation

(* THE CHANGE RECORDER.

  A unit-level variable and a plain procedure, because TSettingChanged is a
  plain procedure type -- the same shape uBandMapView uses for the band map's
  own seam.  A method would need an object that exists only to hold it. *)
var
   GChangedPaths: TStringList = nil;

procedure RecordChange(const aPath: string);
begin
   if GChangedPaths <> nil then
      begin
      GChangedPaths.Add(aPath);
      end;
end;

(* AN ORDINAL ORDER, because names.Sort is not one.  TStringList.Sort compares
  with the platform's string collation: Windows ordered the names by code
  point and Linux, through its locale, ignored the punctuation, so AUTO-CQ
  and S&P landed in different places and the same vocabulary read as a
  change (issue #141).  CompareStr is byte for byte on every platform. *)
function OrdinalNameCompare(aList: TStringList; aIndex1, aIndex2: integer): integer;
begin
   Result := CompareStr(aList[aIndex1], aList[aIndex2]);
end;


procedure TSettingsModelTests.Test_DefaultsAreTheOnesTheGlobalsHad;
var
   s: TR4WSettings;
begin
   (* logstuff.pas declared these as typed constants:
        ExternalLoggerAddress: string[255] = '127.0.0.1';
        ExternalLoggerEnabled: boolean = false;
        ExternalLoggerPort: integer = 52001;
     A migration that changed any of them would move a working station. *)
   BeginTest('a new settings object carries the defaults the globals had');
   s := TR4WSettings.Create;
   try
      CheckEquals('127.0.0.1', s.ExternalLogger.Address, 'address');
      CheckEquals(52001, s.ExternalLogger.Port, 'port');
      CheckFalse(s.ExternalLogger.Enabled, 'enabled');
   finally
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_RoundTripsThroughJSON;
var
   a, b: TR4WSettings;
   obj: TJSONObject;
begin
   BeginTest('every property survives a save and a load');
   a := TR4WSettings.Create;
   b := TR4WSettings.Create;
   try
      a.ExternalLogger.Address := '10.0.0.7';
      a.ExternalLogger.Port    := 52002;
      a.ExternalLogger.Enabled := True;
      a.Rotator.Presets.Add('90');
      a.Rotator.Presets.Add('');
      a.Rotator.Presets.Add('K4');
      a.Rotator.Presets.Add('');
      a.Rotator.PresetLabels.Add('East');
      a.Rotator.PresetLabels.Add('');
      a.Rotator.PresetLabels.Add(UTF8Encode(#$00D6 + 'sterreich'));

      obj := a.ToJSON;
      try
         (* NESTED, not flat. The group is a child object, which is what makes
           the file readable without a key list beside it. *)
         CheckTrue(obj.FindPath('ExternalLogger') <> nil,
                   'the group must appear as its own object');
         CheckTrue(obj.FindPath('Rotator.Presets') is TJSONArray,
                   'preset slots are stored as a JSON array');
         b.FromJSON(obj);
      finally
         obj.Free;
      end;

      CheckEquals('10.0.0.7', b.ExternalLogger.Address, 'address');
      CheckEquals(52002, b.ExternalLogger.Port, 'port');
      CheckTrue(b.ExternalLogger.Enabled, 'enabled');
      CheckEquals(4, b.Rotator.Presets.Count, 'preset slot count');
      if b.Rotator.Presets.Count = 4 then
         begin
         CheckEquals('90', b.Rotator.Presets[0], 'bearing preset');
         CheckEquals('', b.Rotator.Presets[1], 'empty slot between presets');
         CheckEquals('K4', b.Rotator.Presets[2], 'call area preset');
         CheckEquals('', b.Rotator.Presets[3], 'trailing empty slot');
         end;
      CheckEquals(3, b.Rotator.PresetLabels.Count, 'preset label count');
      if b.Rotator.PresetLabels.Count = 3 then
         begin
         CheckEquals('East', b.Rotator.PresetLabels[0], 'preset label');
         CheckEquals('', b.Rotator.PresetLabels[1], 'a preset without a label');
         CheckEquals(#$00D6 + 'sterreich', UTF8Decode(b.Rotator.PresetLabels[2]),
                     'a label outside ASCII');
         end;
   finally
      b.Free;
      a.Free;
   end;
end;

procedure TSettingsModelTests.Test_AnAbsentKeyLeavesThePropertyAlone;
var
   s: TR4WSettings;
   obj: TJSONObject;
begin
   (* THE FORWARD-COMPATIBILITY PIN. A file written by a build that never had
     a property must not reset it. Without this, every setting added would
     silently wipe itself on the first start against an older file. *)
   BeginTest('a key the file does not carry does not disturb the property');
   s := TR4WSettings.Create;
   try
      s.ExternalLogger.Address := '10.0.0.7';
      s.ExternalLogger.Port    := 52002;

      obj := TJSONObject(TJSONObject.ParseJSONValue(
                '{"ExternalLogger":{"Port":52099},"Rotator":{"UdpPort":12001,"Presets":["VK"]}}'));
      CheckTrue(obj <> nil, 'the fixture must parse');
      try
         s.FromJSON(obj);
      finally
         obj.Free;
      end;

      CheckEquals(52099, s.ExternalLogger.Port, 'the key that WAS there applies');
      CheckEquals('10.0.0.7', s.ExternalLogger.Address,
                  'the key that was NOT there must not have been reset');
      CheckEquals(12001, s.Rotator.UdpPort, 'old rotator setting still loads');
      CheckEquals(1, s.Rotator.Presets.Count, 'a file from before the labels keeps its preset');
      CheckEquals(0, s.Rotator.PresetLabels.Count, 'and has no label');
   finally
      s.Free;
   end;
end;

(* FREQUENCY POLL RATE LEFT THE SETTINGS OBJECT (issue 235 step 3), and an old
  file's Operating.FrequencyPollRate is the station's value that every radio
  must inherit. The de-streamer skips a member no property carries, and the
  next save drops it, so FromJSON has to take it as it goes past. *)
procedure TSettingsModelTests.Test_TheFormerFrequencyPollRateIsCarried;
var
   s: TR4WSettings;
   obj: TJSONObject;
begin
   BeginTest('an old file''s station-wide FREQUENCY POLL RATE is carried for the radios');
   s := TR4WSettings.Create;
   try
      CheckEquals(0, s.FormerFrequencyPollRate, 'nothing read yet: no former rate');

      obj := TJSONObject(TJSONObject.ParseJSONValue(
                '{"Operating":{"FrequencyPollRate":75,"HandLogMode":false}}'));
      CheckTrue(obj <> nil, 'the fixture must parse');
      try
         s.FromJSON(obj);
      finally
         obj.Free;
      end;
      CheckEquals(75, s.FormerFrequencyPollRate, 'the old member is carried');

      (* A section this build wrote has no such member. Reading one must not
        erase what an earlier read carried. *)
      obj := TJSONObject(TJSONObject.ParseJSONValue('{"Operating":{"HandLogMode":false}}'));
      try
         s.FromJSON(obj);
      finally
         obj.Free;
      end;
      CheckEquals(75, s.FormerFrequencyPollRate, 'an absent member leaves the capture alone');

      (* AND IT IS NEVER WRITTEN BACK: the settings section has no home for it. *)
      obj := s.ToJSON;
      try
         CheckTrue(Pos('FrequencyPollRate', obj.AsJSON) = 0,
                   'the settings section no longer carries a poll rate');
      finally
         obj.Free;
      end;
   finally
      s.Free;
   end;
end;

(* NETWORK SHARE SPOTS (2026-10-29). Default TRUE is today's behaviour, so an
  upgrade must not turn spot sharing off: a settings file written before the
  setting existed carries no key, and the property must stay on. *)
procedure TSettingsModelTests.Test_ShareSpotsDefaultsOnAndSurvivesAnOlderFile;
var
   a, b, c: TR4WSettings;
   obj: TJSONObject;
   value: string;
begin
   BeginTest('Network.ShareSpots: default on, absent key stays on, off round-trips');
   a := TR4WSettings.Create;
   b := TR4WSettings.Create;
   c := TR4WSettings.Create;
   try
      CheckTrue(a.Network.ShareSpots, 'a new settings object shares spots');

      obj := TJSONObject(TJSONObject.ParseJSONValue(
                '{"Network":{"AutoConnect":true}}'));
      CheckTrue(obj <> nil, 'the older file must parse');
      try
         a.FromJSON(obj);
      finally
         obj.Free;
      end;
      CheckTrue(a.Network.ShareSpots, 'a file with no shareSpots key leaves it on');

      CheckTrue(a.TrySetByCommand('NETWORK SHARE SPOTS', 'FALSE'), 'set by command');
      CheckFalse(a.Network.ShareSpots, 'the property took it');
      CheckTrue(a.TryGetByCommand('NETWORK SHARE SPOTS', value), 'read by command');
      CheckEquals('FALSE', value, 'and renders as FALSE');

      obj := a.ToJSON;
      try
         b.FromJSON(obj);
      finally
         obj.Free;
      end;
      CheckFalse(b.Network.ShareSpots, 'off survives a save and a load');

      CheckTrue(c.Network.ShareSpots, 'and a fresh object is still on');
   finally
      c.Free;
      b.Free;
      a.Free;
   end;
end;

procedure TSettingsModelTests.Test_LegacyImportReadsTheOldCommandSpellings;
var
   s: TR4WSettings;
   commands: TJSONObject;
begin
   (* The legacy section stores every value as TEXT whatever its type, because
     it is a rendering of config-file lines. This runs ONCE per installation,
     so a mistake here is not self-correcting. *)
   BeginTest('the one-time import reads the old command keys');
   s := TR4WSettings.Create;
   try
      commands := TJSONObject(TJSONObject.ParseJSONValue(
         '{"EXTERNAL LOGGER ADDRESS":"192.168.1.50",' +
         ' "EXTERNAL LOGGER PORT":"52010",' +
         ' "EXTERNAL LOGGER ENABLED":"TRUE"}'));
      CheckTrue(commands <> nil, 'the fixture must parse');
      try
         s.ImportLegacyCommands(commands);
      finally
         commands.Free;
      end;

      CheckEquals('192.168.1.50', s.ExternalLogger.Address, 'address');
      CheckEquals(52010, s.ExternalLogger.Port, 'a numeric value arrives as text');
      CheckTrue(s.ExternalLogger.Enabled, 'a boolean value arrives as text');
   finally
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_LegacyImportKeepsWhatItCannotRead;
var
   s: TR4WSettings;
   commands: TJSONObject;
begin
   (* AN UNREADABLE VALUE IS NOT EVIDENCE THE OPERATOR MEANT THE DEFAULT, and
     a one-time import gets no second chance to ask. A word this code does not
     recognise must leave the setting where it was, not read as False or 0. *)
   BeginTest('the import keeps its current value rather than guessing');
   s := TR4WSettings.Create;
   try
      s.ExternalLogger.Address := 'keep.me';
      s.ExternalLogger.Port    := 52055;
      s.ExternalLogger.Enabled := True;

      commands := TJSONObject(TJSONObject.ParseJSONValue(
         '{"EXTERNAL LOGGER PORT":"not a number",' +
         ' "EXTERNAL LOGGER ENABLED":"perhaps"}'));
      CheckTrue(commands <> nil, 'the fixture must parse');
      try
         s.ImportLegacyCommands(commands);
      finally
         commands.Free;
      end;

      CheckEquals(52055, s.ExternalLogger.Port, 'an unparseable number');
      CheckTrue(s.ExternalLogger.Enabled, 'an unrecognised boolean word');
      CheckEquals('keep.me', s.ExternalLogger.Address,
                  'a key absent from the section entirely');
   finally
      s.Free;
   end;

   (* EXACTLY THE SPELLINGS THE OLD PARSER TOOK, AND NOTHING MORE.  Its
     ctBoolean arm tested `CustomCMD[1] in ['T','F']` and rejected everything
     else outright, so 'ON' and 'YES' and '1' never turned anything on.  A
     first draft of the import accepted all three; this is the test that
     refused it, and the reason it matters is that the import runs ONCE -- an
     invented acceptance would turn a value TR4W had always ignored into one
     that reconfigures a station on the single start where it counts. *)
   BeginTest('the import takes T and F, and refuses what the old parser refused');
   s := TR4WSettings.Create;
   try
      commands := TJSONObject(TJSONObject.ParseJSONValue(
         '{"EXTERNAL LOGGER ENABLED":"FALSE"}'));
      try
         s.ExternalLogger.Enabled := True;
         s.ImportLegacyCommands(commands);
      finally
         commands.Free;
      end;
      CheckFalse(s.ExternalLogger.Enabled, 'FALSE turns it off');
   finally
      s.Free;
   end;

   s := TR4WSettings.Create;
   try
      commands := TJSONObject(TJSONObject.ParseJSONValue(
         '{"EXTERNAL LOGGER ENABLED":"on"}'));
      try
         s.ImportLegacyCommands(commands);
      finally
         commands.Free;
      end;
      CheckFalse(s.ExternalLogger.Enabled,
                 'ON was never accepted and must not start being');
   finally
      s.Free;
   end;

   // Case is folded, because the value was written as TRUE or FALSE anyway.
   s := TR4WSettings.Create;
   try
      commands := TJSONObject(TJSONObject.ParseJSONValue(
         '{"EXTERNAL LOGGER ENABLED":"true"}'));
      try
         s.ImportLegacyCommands(commands);
      finally
         commands.Free;
      end;
      CheckTrue(s.ExternalLogger.Enabled, 'true, lower case');
   finally
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_CommandNamesDeriveFromThePropertyPaths;
var
   s: TR4WSettings;
   names: TStringList;
begin
   (* THE DERIVATION IS THE WHOLE MAPPING, so it is the thing to pin.

     Every setting that moves here has to keep answering to the name a config
     file, a contest .cfg and a multi-op peer already use.  There is no table
     to review -- the name comes from the property path -- so this test IS the
     review, and it must name the legacy spellings literally rather than
     recomputing them, or it would agree with any rule at all. *)
   BeginTest('each property answers to the legacy command name');
   s := TR4WSettings.Create;
   try
      CheckTrue(s.OwnsCommand('EXTERNAL LOGGER ADDRESS'), 'address');
      CheckTrue(s.OwnsCommand('EXTERNAL LOGGER PORT'),    'port');
      CheckTrue(s.OwnsCommand('EXTERNAL LOGGER ENABLED'), 'enabled');

      (* AND THE GROUPING IS CONSTRAINED BY THESE NAMES, which is the thing to
        know before adding a setting.  The property PATH derives the command,
        so SpotCollector.Enabled is not a free choice of grouping -- it is what
        yields the name an existing config file already uses.

        RADIO TCP SERVER PORT is NOT owned any more (2026-11-01): the
        Radio.TcpServerPort property went, because nothing read it, and the
        name is retired instead. *)
      CheckTrue(s.OwnsCommand('SPOT COLLECTOR ENABLED'), 'the DXLab bridge');
      CheckFalse(s.OwnsCommand('RADIO TCP SERVER PORT'), 'the radio TCP server is retired');
      CheckTrue(CommandIsRetired('RADIO TCP SERVER PORT'), 'and its name is withdrawn');
      CheckTrue(s.OwnsCommand('YCCC SO2R ENABLE'), 'the YCCC SO2R+ box');
      CheckTrue(s.OwnsCommand('MMTTY ENGINE'),     'the RTTY engine path');

      (* THE FOUR CW ALIASES, named individually because they are the group
        where the derivation and the legacy names disagree most. Each of these
        would be silently absent if its Alias line were dropped, and the count
        below would still pass -- the derived name would simply take its
        place. *)
      CheckTrue(s.OwnsCommand('ALL CW MESSAGES CHAINABLE'), 'CW prefix in the middle');
      CheckTrue(s.OwnsCommand('KEYPAD CW MEMORIES'),        'CW prefix in the middle');
      CheckTrue(s.OwnsCommand('SEND COMPLETE FOUR LETTER CALL'), 'no CW prefix at all');
      CheckTrue(s.OwnsCommand('TUNE WITH DITS'),            'no CW prefix at all');
      (* And the one that derives exactly, so the aliases above are the
        exception rather than the rule for this group. *)
      CheckTrue(s.OwnsCommand('CW SPEED FROM DATABASE'), 'derives with no alias');

      (* THE DERIVED NAMES THE ALIASES REPLACED MUST BE GONE. Leaving both
        would put commands TR4W has never had into CommandNames, where
        Preferences would offer them and a peer sync would accept them. *)
      CheckFalse(s.OwnsCommand('CW ALL MESSAGES CHAINABLE'), 'the invented name is not offered');
      CheckFalse(s.OwnsCommand('CW TUNE WITH DITS'),         'nor this one');

      // Case-folded, because a config file is read upper-cased and a hand
      // edit is not.
      CheckTrue(s.OwnsCommand('external logger port'), 'lower case');
      CheckTrue(s.OwnsCommand('  EXTERNAL LOGGER PORT  '), 'surrounding blanks');

      (* AND THE LIST IS EXACTLY THE MIGRATED SETTINGS.  A name appearing that
        nothing migrated would mean the derivation invented a command TR4W
        never had, which is worse than missing one: it would start claiming a
        peer's message. *)
      names := s.CommandNames;
      try
         (* A RATCHET, AND IT HAS ALREADY EARNED ITS KEEP: it failed the
           moment two settings were added, which is exactly what it is for --
           a derived name that invents a command TR4W never had would start
           claiming a multi-op peer message. *)
         CheckEquals(351, names.Count,
                     'one name per migrated setting, plus the eleven that'
                     + ' answer to more than one -- MY STATE/MY QTH, the'
                     + ' eight mode-less message spellings, and QUICK QSL'
                     + ' MESSAGE 1, which has three; 299 since'
                     + ' OPERATING STANDARD EDIT KEYS, which carries no'
                     + ' alias because TR4W never had a flat spelling'
                     + ' for it; 296 since MP3 PATH, MP3 PLAYER and MP3'
                     + ' RECORDER ENABLE were retired, 2026-09-19; 297'
                     + ' with DISPLAY LANGUAGE, the UI language (new, no'
                     + ' CFGCA row), 2026-09-19; 298 with TELNET'
                     + ' CONSOLE LINES, the DX cluster scrollback cap'
                     + ' (new, no CFGCA row -- nothing bounded that'
                     + ' console before), 2026-09-24; 291 since the'
                     + ' seven contest-rule settings retired -- QSO POINT'
                     + ' METHOD, EXCHANGE RECEIVED, INITIAL EXCHANGE and'
                     + ' the four multipliers (M10 S2, NY4I Q4),'
                     + ' 2026-10-14; 292 with BACKUP DESTINATION, whose'
                     + ' former name BACKUP LOG FILE NAME still answers'
                     + ' (issue #98 step 2), 2026-10-25; 293 with PTT TX'
                     + ' INHIBIT BEEP, the optional beep on a key-up the'
                     + ' radio will not radiate (new, no CFGCA row, issue'
                     + ' #97), 2026-10-26; 294 with NETWORK AUTO CONNECT,'
                     + ' connect to the multi-op server at startup (new, no'
                     + ' CFGCA row), 2026-10-27; 295 with NETWORK SHARE'
                     + ' SPOTS, whether DX spots are shared around the'
                     + ' multi-op network (new, no CFGCA row), 2026-10-29;'
                     + ' 298 with WRL API KEY, ACCOUNT ID and LOGBOOK ID;'
                     + ' 297 since RADIO TCP SERVER PORT was retired --'
                     + ' nothing read it -- 2026-11-01; 298 with CLUSTER'
                     + ' SPOT COMMENT MULTIPLIER (new, no CFGCA row,'
                     + ' issue 83), 2026-11-05; 297 since FREQUENCY POLL'
                     + ' RATE moved to each radio definition (issue 235'
                     + ' step 3), 2026-11-06; 298 with BAND MAP WORKED MULT'
                     + ' COLOR (new, no CFGCA row, issue 12), 2026-11-07;'
                     + ' 299 with BAND MAP WORKED MULT LIMIT (new, no CFGCA'
                     + ' row, issue 12), 2026-11-07; 301 with USE CALL'
                     + ' HISTORY FILE and CALL HISTORY FILENAME (new, no'
                     + ' CFGCA row), 2026-11-07; 302 with NETWORK HTTP'
                     + ' TRANSPORT, which transport carries the HTTP'
                     + ' requests (new, no CFGCA row, issue 224); 303 with'
                     + ' HAMSCORE URL DEFAULT MIGRATED, the saved flag of'
                     + ' the one-time HamScore URL migration (bookkeeping,'
                     + ' issue 250), 2026-11-09; 304 with SCORE POSTING URL'
                     + ' DEFAULT MIGRATED, the same flag for the score'
                     + ' posting URL (bookkeeping, issue 253), 2026-11-09;'
                     + ' 306 with HAMSCORE VERIFY SERVER and SCORE VERIFY'
                     + ' SERVER, the per-destination "verify the server''s'
                     + ' certificate" choices under the global master (new,'
                     + ' no CFGCA row, never shared with peers, issue 256),'
                     + ' 2026-11-09; 307 with BAND MAP FILTER OUT DIGITAL'
                     + ' (new, no CFGCA row, issue 73), 2026-11-10; 308 with'
                     + ' MY LICENSE YEAR, the year first licensed the'
                     + ' contests that exchange it send (new, no CFGCA row,'
                     + ' issue 298), 2026-11-12; 309 with SERVER TAILCAT'
                     + ' ADDRESS, the multi-op server''s tunnel address, a'
                     + ' secret (new, no CFGCA row, issue 293), 2026-11-12;'
                     + ' 310 with SERVER USE TAILCAT, the box that sends the'
                     + ' link through that tunnel (new, no CFGCA row, issue'
                     + ' 293), 2026-11-12; 312 with BAND MAP CENTER ON RADIO'
                     + ' (issue 246) and BAND MAP SORT BY BEAM HEADING (issue'
                     + ' 82), new, no CFGCA row, 2026-11-16; 318 with the band'
                     + ' map''s six colour roles, BAND MAP SELECTION, DUPE,'
                     + ' MULT, ACTIVE BAND, OTHER BAND and VFO MARKER COLOR'
                     + ' (new, no CFGCA row, issue 59), 2026-11-19; 320 with'
                     + ' CLUSTER AUTO SELF SPOT and CLUSTER SELF SPOT'
                     + ' INTERVAL (new, no CFGCA row, issue 188), 2026-11-19; 321 with'
                     + ' CATEGORY-STATION, the Cabrillo station category (new,'
                     + ' no CFGCA row, contest-scoped), 2026-11-20; 319 since'
                     + ' COUNTRY INFORMATION FILE and SHOW ALL SERIAL PORTS'
                     + ' were retired -- nothing read either, here or in D7'
                     + ' (NY4I), 2026-11-21; 318 since ROW COUNT was retired'
                     + ' the same day -- the window height decides the log'
                     + ' pane (NY4I); 317 since WINDOW SIZE was retired the'
                     + ' same day -- the window width decides the text scale'
                     + ' (plan stage e6); 319 with ENFORCE VALID CALLSIGN'
                     + ' (issue 180) and BAND MAP CLICK GOES TO EXCHANGE'
                     + ' (issue 185), new, no CFGCA row, 2026-11-22; 321 with'
                     + ' ENABLE N1MM LOG LISTENER and N1MM LISTEN ADDRESS'
                     + ' (new, no CFGCA row, issue 45), 2026-11-22; 323 with'
                     + ' MY PREFECTURE and MY POWER CLASS, the ALL JA'
                     + ' station facts (new, no CFGCA row, issue 361), 2026-11-23;'
                     + ' 324 with MY POWER, a second name of MY POWER CLASS for'
                     + ' the power ARRL DX sends, 2026-11-27; 325 with'
                     + ' INITIAL EXCHANGE SOURCE, the operator''s override of'
                     + ' the contest''s initial exchange lookup (a new name:'
                     + ' the retired INITIAL EXCHANGE stays ignored),'
                     + ' contest-scoped, issue 391, 2026-12-02; 326 with'
                     + ' SHOW CONTEST TIME LEFT, the main window''s'
                     + ' countdown panel (new, no CFGCA row, issue 243),'
                     + ' 2026-12-04; 327 with MY MEMBER NO, a club member'
                     + ' number, a station fact (new, no CFGCA row, log'
                     + ' schema 15), 2026-12-10; 332 with DIGITAL ENGINE,'
                     + ' DIGITAL CUT NUMBERS, DIGITAL LEADING ZERO CHARACTER,'
                     + ' DIGITAL FLDIGI HOST and DIGITAL FLDIGI PORT, the'
                     + ' digital send engine and the expander''s digital'
                     + ' options (new, no CFGCA row, never shared, issue 460),'
                     + ' 2026-12-12; 333 with DIGITAL PROGRAM PATH, the'
                     + ' program of the selected digital engine, whose'
                     + ' former name MMTTY ENGINE (Mmtty.Engine, the'
                     + ' MMTTY path) still answers as a second name'
                     + ' (issue 460 stage 5), 2026-12-13; 334 with DIGITAL'
                     + ' RIGHT CLICK SENDS ENTER, a right-click in the'
                     + ' Digital window runs the main window''s Enter (new,'
                     + ' no CFGCA row, never shared, issue 460), 2026-12-13; 342 with the eight'
                     + ' DIG message commands (CQ DIG EXCHANGE and the like),'
                     + ' the Digital set of the Enter messages, issue 464,'
                     + ' 2026-12-13; 343 with CW TIMING LOG, the CPU keyer''s'
                     + ' element timing file (new, no CFGCA row, never shared),'
                     + ' 2026-12-15; 344 with CW CT SPACING, the CPU keyer''s'
                     + ' 6-dit word space (new, no CFGCA row, never shared),'
                     + ' 2026-12-17; 345 with DIGITAL MMTTY OWNS PTT PORT, who'
                     + ' opens MMTTY''s PTT port (new, no CFGCA row, never'
                     + ' shared), 2026-12-17; 347 with BAND MAP SPECIAL CALL'
                     + ' COLOR and BAND MAP SPECIAL CALL BONUS STATIONS, the'
                     + ' special calls'' colour role and the QSO party bonus'
                     + ' stations switch (new, no CFGCA row), 2026-12-20; 348'
                     + ' with DISPLAY MAC APPEARANCE, light or dark windows on'
                     + ' macOS (new, no CFGCA row, never shared, issue 408),'
                     + ' 2026-12-23; 349 with QSORDER PORT, where Play'
                     + ' recording asks qsorder (new, no CFGCA row, never'
                     + ' shared, issue 575), 2026-12-26; 347 since PARTIAL'
                     + ' CALL ENABLE and WILDCARD PARTIALS were retired'
                     + ' (issue 578), 2026-12-27; 349 with YCCC HEADPHONE LATCH and'
                     + ' YCCC SPLIT STEREO, the headphone rules that the YCCC box has'
                     + ' no command for (new, no CFGCA row, never shared), 2026-12-29;'
                     + ' 351 with SEND PARTIAL CALL ONLY (issue 595); 350 with MY BRANCH NUMBER, the Jock White Field Day''s NZART'
                     + ' branch, out of MY ZONE (new, no CFGCA row, issue 320),'
                     + ' 2026-12-29');
      finally
         names.Free;
      end;
   finally
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_SetAndGetByCommandName;
var
   s: TR4WSettings;
   value: string;
begin
   (* THIS IS WHAT MULTI-OP PEER SYNC NEEDS.  A change made at one position
     travels as command TEXT plus a value; the receiving position applies it by
     name. A setting that moved here and could not be reached by name would
     leave the other position silently stale, which is the failure uNet already
     had for seventeen rows. *)
   BeginTest('a setting can be set and read back by its command name');
   s := TR4WSettings.Create;
   try
      CheckTrue(s.TrySetByCommand('EXTERNAL LOGGER PORT', '52020'), 'set a number');
      CheckEquals(52020, s.ExternalLogger.Port, 'the property took it');

      CheckTrue(s.TrySetByCommand('EXTERNAL LOGGER ENABLED', 'TRUE'), 'set a boolean');
      CheckTrue(s.ExternalLogger.Enabled, 'the property took it');

      CheckTrue(s.TrySetByCommand('EXTERNAL LOGGER ADDRESS', '10.1.2.3'), 'set a string');
      CheckEquals('10.1.2.3', s.ExternalLogger.Address, 'the property took it');

      // Rendered back in the spelling BA uses, so what a peer receives is what
      // the old parser would have accepted.
      CheckTrue(s.TryGetByCommand('EXTERNAL LOGGER PORT', value), 'read a number');
      CheckEquals('52020', value, 'number');
      CheckTrue(s.TryGetByCommand('EXTERNAL LOGGER ENABLED', value), 'read a boolean');
      CheckEquals('TRUE', value, 'boolean renders as TRUE, not -1 or 1');
      CheckTrue(s.TryGetByCommand('EXTERNAL LOGGER ADDRESS', value), 'read a string');
      CheckEquals('10.1.2.3', value, 'string');
   finally
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_ARealReadsBackInTheSpellingItIsSetBy;
var
   s: TR4WSettings;
   value: string;
   savedSeparator: Char;
begin
   (* ISSUE 295: RADIUS OF EARTH RELOADED BLANK. TryGetByCommand had no arm
     for a real, so it answered False for both real settings (RADIUS OF
     EARTH, WEIGHT) and Preferences filled the box with ''. The value was in
     the settings file all along; only the read was missing.

     The rendered text must be what the setter takes back -- Val, '.' only --
     so it is checked again under a comma-decimal locale. *)
   BeginTest('a real setting reads back in the spelling its setter takes');
   s := TR4WSettings.Create;
   savedSeparator := DefaultFormatSettings.DecimalSeparator;
   try
      CheckTrue(s.TryGetByCommand('RADIUS OF EARTH', value), 'the default reads');
      CheckEquals('0', value, 'zero, "use the built-in radius"');

      CheckTrue(s.TrySetByCommand('RADIUS OF EARTH', '6371'), 'a radius is taken');
      CheckTrue(s.TryGetByCommand('RADIUS OF EARTH', value), 'and reads back');
      CheckEquals('6371', value, 'as typed, with no ".0"');

      CheckTrue(s.TrySetByCommand('RADIUS OF EARTH', '6371.5'), 'a fraction is taken');
      CheckTrue(s.TryGetByCommand('RADIUS OF EARTH', value), 'and reads back');
      CheckEquals('6371.5', value, 'with its fraction');
      CheckTrue(s.TrySetByCommand('RADIUS OF EARTH', value), 'the rendered text is accepted again');
      CheckTrue(Abs(s.GridMap.RadiusOfEarth - 6371.5) < 1e-9, 'unchanged by the round trip');

      DefaultFormatSettings.DecimalSeparator := ',';
      CheckTrue(s.TryGetByCommand('RADIUS OF EARTH', value), 'reads under a comma locale');
      CheckEquals('6371.5', value, 'still with a point, which Val reads');
      CheckTrue(s.TrySetByCommand('RADIUS OF EARTH', value), 'and the setter still takes it');
      DefaultFormatSettings.DecimalSeparator := savedSeparator;

      CheckTrue(s.TryGetByCommand('WEIGHT', value), 'WEIGHT, the other real, reads');
      CheckEquals('1', value, 'its default');
      CheckTrue(s.TrySetByCommand('WEIGHT', '1.25'), 'a weight is taken');
      CheckTrue(s.TryGetByCommand('WEIGHT', value), 'and reads back');
      CheckEquals('1.25', value, 'as typed');
   finally
      DefaultFormatSettings.DecimalSeparator := savedSeparator;
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_EveryCommandReadsByName;
var
   s: TR4WSettings;
   names: TStringList;
   i: integer;
   value: string;
   unreadable: string;
begin
   (* EVERY NAME THE SETTINGS OBJECT OWNS CAN BE READ BY NAME. A property
     kind TryGetByCommand has no arm for answers False, and the readers
     treat that as "nothing to show": Preferences fills the box with '',
     a peer is sent nothing, the log captures nothing. That is how the two
     real settings read blank (issue 295), and the uTestAllSettings round
     trip could not see it: it skips every model setting, because each
     one's TrySetText saves the settings file. *)
   BeginTest('every command the settings object owns reads back by name');
   InstallTestKeychain;
   s := TR4WSettings.Create;
   names := s.CommandNames;
   try
      unreadable := '';
      for i := 0 to names.Count - 1 do
         begin
         if not s.TryGetByCommand(names[i], value) then
            begin
            unreadable := unreadable + ' [' + names[i] + ']';
            end;
         end;
      CheckEquals('', unreadable, 'commands TryGetByCommand cannot read');
      CheckTrue(names.Count > 100, 'the walk saw the vocabulary (' +
                IntToStr(names.Count) + ' names)');
   finally
      names.Free;
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_AnUnknownCommandIsRefused;
var
   s: TR4WSettings;
   value: string;
begin
   (* REFUSED, NOT SILENTLY IGNORED.  The caller uses the answer to decide
     whether some OTHER mechanism still owns the command -- CFGCA, for the
     hundreds that have not moved -- so a settings object that swallowed an
     unknown name would make those settings stop working with no diagnostic. *)
   BeginTest('a command this object does not own is refused');
   s := TR4WSettings.Create;
   try
      (* THE EXAMPLE IS A WITHDRAWN COMMAND, AND IT HAS TO BE.

        It used to be a command that had not migrated yet -- MY CALL, then MY
        CONTINENT -- so it had to be re-chosen every time the migration moved,
        and MY CONTINENT went on 2026-09-14 with the rest of the ckList
        tokens. CFGCA is being emptied on purpose, so "a command that has not
        migrated" is a shrinking set with none left at the end.

        A WITHDRAWN name is permanent: BACKCOPY ENABLE is in
        RETIRED_COMMANDS, so CheckCommand accepts and ignores it while the
        settings object rightly does not own it. That is the behaviour under
        test -- the refusal -- and it no longer depends on migration state. *)
      CheckFalse(s.OwnsCommand('BACKCOPY ENABLE'), 'a command the model does not own');
      CheckFalse(s.TrySetByCommand('BACKCOPY ENABLE', 'TRUE'), 'setting it is refused');
      CheckFalse(s.TryGetByCommand('BACKCOPY ENABLE', value), 'reading it is refused');
      CheckEquals('', value, 'and yields nothing to send');

      CheckFalse(s.OwnsCommand(''), 'an empty command name');

      (* A VALUE THE TYPE CANNOT TAKE IS REFUSED AND CHANGES NOTHING -- the
        rule CheckCommand had, and it matters more here because the one-time
        import gets no second chance to ask. *)
      s.ExternalLogger.Port := 52001;
      CheckFalse(s.TrySetByCommand('EXTERNAL LOGGER PORT', 'not a number'),
                 'an unparseable number is refused');
      CheckEquals(52001, s.ExternalLogger.Port, 'and the property is untouched');

      s.ExternalLogger.Enabled := True;
      CheckFalse(s.TrySetByCommand('EXTERNAL LOGGER ENABLED', 'perhaps'),
                 'a word that is neither T nor F is refused');
      CheckTrue(s.ExternalLogger.Enabled, 'and the property is untouched');
   finally
      s.Free;
   end;
end;

(* ---------------------------------------------------------------------
  THE BAND MAP AND BAND CLASS GROUPS, 2026-09-11.

  Eleven CFGCA rows were DELETED for these -- not retired to csRem, deleted --
  so there is no table left to read if one of them stops working.  These are
  the tests that stand in its place.
  --------------------------------------------------------------------- *)

procedure TSettingsModelTests.Test_BandDefaultsAreTheOnesTheGlobalsHad;
var
   s: TR4WSettings;
begin
   (* THE DEFAULTS ARE NOT UNIFORM AND THAT IS THE POINT.  The globals were
     declared in three different units and five of the eleven defaulted True:

       logstuff.pas   BandMapCallWindowEnable: boolean = True;
       logwind.pas    BandMapDisplayCQ:        boolean = True;
       logwind.pas    BandMapDupeDisplay:      boolean = True;
       logdupe.pas    HFBandEnable:            boolean = True;
       (the other seven were plain `: boolean`, so False)

     Getting one of these backwards does not fail a build and does not fail a
     contest either -- it quietly hides dupes, or refuses a band change -- so
     the pin test is the only thing that can catch it. *)
   BeginTest('the band settings default to what the globals carried');
   s := TR4WSettings.Create;
   try
      CheckFalse(s.BandMap.AllBands,         'BandMapAllBands');
      CheckFalse(s.BandMap.AllModes,         'BandMapAllModes');
      CheckTrue (s.BandMap.CallWindowEnable, 'BandMapCallWindowEnable');
      CheckTrue (s.BandMap.DisplayCQ,        'BandMapDisplayCQ');
      CheckFalse(s.BandMap.DisplayGhz,       'BandMapDisplayGhz');
      CheckTrue (s.BandMap.DupeDisplay,      'BandMapDupeDisplay');
      CheckFalse(s.BandMap.MultsOnly,        'BandMapMultsOnly');
      CheckFalse(s.BandMap.So2rDisplay,      'BandMapSO2RDisplay');

      CheckTrue (s.Bands.HfEnabled,          'HFBandEnable');
      CheckFalse(s.Bands.VhfEnabled,         'VHFBandsEnabled');
      CheckFalse(s.Bands.WarcEnabled,        'WARCBandsEnabled');
   finally
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_TheElevenRetiredRowsStillResolveByName;
var
   s: TR4WSettings;
   i: integer;
const
   (* EXACTLY THE ELEVEN crCommand SPELLINGS THAT WERE DELETED FROM CFGCA.

     If one of these stops resolving, the failure is not a compile error and
     not a crash.  An operator upgrading from an older version opens their
     contest .cfg, LogCfg.pas reports "invalid statement in config file" in a
     modal dialog, and the setting is silently lost -- against a config file
     that was working the day before. *)
   RETIRED: array[0..10] of string = (
      'BAND MAP ALL BANDS',
      'BAND MAP ALL MODES',
      'BAND MAP CALL WINDOW ENABLE',
      'BAND MAP DISPLAY CQ',
      'BAND MAP DISPLAY GHZ',
      'BAND MAP DUPE DISPLAY',
      'BAND MAP MULTS ONLY',
      'BAND MAP SO2R DISPLAY',
      'HF BAND ENABLE',
      'VHF BAND ENABLE',
      'WARC BAND ENABLE');
begin
   BeginTest('every deleted CFGCA row still answers to its command name');
   s := TR4WSettings.Create;
   try
      for i := Low(RETIRED) to High(RETIRED) do
         begin
         CheckTrue(s.OwnsCommand(RETIRED[i]), RETIRED[i] + ' is owned');
         // Owning a name and being able to APPLY it are different claims.
         CheckTrue(s.TrySetByCommand(RETIRED[i], 'TRUE'),
                   RETIRED[i] + ' accepts a value');
         end;
   finally
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_TheDerivedNameAnExceptionReplacedIsGone;
var
   s: TR4WSettings;
begin
   (* THE OVERRIDE MUST REMOVE, NOT ONLY ADD.

     'WARC BAND ENABLE' leads with the band class, so the three Bands
     properties carry explicit exceptions.  The derivation had already put
     'BANDS WARC ENABLED' into the map, and leaving it would publish a command
     TR4W has never had -- offered by the Preferences list and accepted from a
     multi-op peer, under a name no other station would ever send. *)
   BeginTest('an exception removes the name the derivation invented');
   s := TR4WSettings.Create;
   try
      CheckTrue (s.OwnsCommand('WARC BAND ENABLE'),  'the legacy name resolves');
      CheckFalse(s.OwnsCommand('BANDS WARC ENABLED'), 'the derived name does not');
      CheckFalse(s.OwnsCommand('BANDS HF ENABLED'),   'nor the HF one');
      CheckFalse(s.OwnsCommand('BANDS VHF ENABLED'),  'nor the VHF one');
   finally
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_ASetterRaisesTheChange;
var
   s: TR4WSettings;
begin
   (* THIS IS THE crP REPLACEMENT, AND NOTHING ELSE IN THE TREE TESTS IT.

     A hook index only fired when CheckCommand applied a row, so a menu toggle
     repainted only because the band map form remembered to ask.  The whole
     claim of this design is that the SETTER fires however the value was set.
     An ordinary Pascal assignment is the case that used to do nothing. *)
   BeginTest('assigning a property raises the change, naming its path');
   GChangedPaths := TStringList.Create;
   s := TR4WSettings.Create;
   try
      s.OnChanged := @RecordChange;

      s.BandMap.AllBands := True;
      CheckEquals(1, GChangedPaths.Count, 'one change raised');
      CheckEquals('BandMap.AllBands', GChangedPaths[0], 'the path');

      s.Bands.WarcEnabled := True;
      CheckEquals(2, GChangedPaths.Count, 'a second change');
      CheckEquals('Bands.WarcEnabled', GChangedPaths[1], 'the path');

      (* AND THROUGH THE COMMAND NAME TOO -- the multi-op path.  A peer's
        change arrives as text, and it must repaint the same way a local menu
        toggle does. *)
      CheckTrue(s.TrySetByCommand('BAND MAP DUPE DISPLAY', 'FALSE'), 'applied');
      CheckEquals(3, GChangedPaths.Count, 'the command name raised it too');
      CheckEquals('BandMap.DupeDisplay', GChangedPaths[2], 'the path');
   finally
      s.Free;
      FreeAndNil(GChangedPaths);
   end;
end;

procedure TSettingsModelTests.Test_AssigningTheSameValueRaisesNothing;
var
   s: TR4WSettings;
begin
   (* Every JSON load and every peer sync writes EVERY property it carries.
     A setter that notified unconditionally would repaint the band map eleven
     times at startup, and the guard against that is one comparison -- easy to
     drop, and invisible when it is gone. *)
   BeginTest('assigning the value a property already holds raises nothing');
   GChangedPaths := TStringList.Create;
   s := TR4WSettings.Create;
   try
      s.OnChanged := @RecordChange;

      // DupeDisplay defaults True, so this is a no-op assignment.
      s.BandMap.DupeDisplay := True;
      CheckEquals(0, GChangedPaths.Count, 'no change for the same value');

      s.BandMap.DupeDisplay := False;
      CheckEquals(1, GChangedPaths.Count, 'but a real change still raises');
   finally
      s.Free;
      FreeAndNil(GChangedPaths);
   end;
end;

(* ---------------------------------------------------------------------
  THE WITHDRAWN COMMANDS, 2026-09-11.

  91 csRem rows were replaced by 91 NAMES in uCFG.RETIRED_COMMANDS.  Those
  rows were the only record that these had ever been TR4W commands, so these
  two tests are what stands behind them now.
  --------------------------------------------------------------------- *)

procedure TSettingsModelTests.Test_AWithdrawnCommandIsStillAccepted;
begin
   (* WHY ACCEPTING MATTERS.  LogCfg.pas:1262 puts a MODAL "invalid statement
     in config file" in front of the operator for a line CheckCommand refuses.
     A station whose tr4w.ini still names a feature withdrawn two versions ago
     would get one dialog per stale line, about a configuration that worked
     the day before. *)
   BeginTest('a withdrawn command is still recognised, so an old config loads');

   // Withdrawn 2026-08-22 (NY4I): "if the window is opened, it is enabled".
   CheckTrue(CommandIsRetired('BAND MAP ENABLE'), 'BAND MAP ENABLE');
   // The DOS-era serial multi link, and two more withdrawn features.
   CheckTrue(CommandIsRetired('MULTI PORT'), 'MULTI PORT');
   CheckTrue(CommandIsRetired('MOUSE ENABLE'), 'MOUSE ENABLE');
   CheckTrue(CommandIsRetired('DUPE SHEET ENABLE'), 'DUPE SHEET ENABLE');
   (* Withdrawn 2026-11-01 (NY4I). D7 gave it a real crAddress, so the
     crAddress-nil test below does not describe it: it is retired because
     nothing read the value, there or here. *)
   CheckTrue(CommandIsRetired('RADIO TCP SERVER PORT'), 'RADIO TCP SERVER PORT');
   (* Withdrawn 2026-11-21 (NY4I): registered settings that nothing read,
     here or in D7. *)
   CheckTrue(CommandIsRetired('COUNTRY INFORMATION FILE'), 'COUNTRY INFORMATION FILE');
   CheckTrue(CommandIsRetired('SHOW ALL SERIAL PORTS'), 'SHOW ALL SERIAL PORTS');
   (* Withdrawn 2026-11-21, confirmed by NY4I ("all retired"): the
     parallel-port names, whose wiring went on 2026-09-13. Before this no arm
     of CheckCommand accepted them, so an old config naming one raised the
     invalid-statement dialog. *)
   CheckTrue(CommandIsRetired('LPT1 BASE ADDRESS'), 'LPT1 BASE ADDRESS');
   CheckTrue(CommandIsRetired('LPT2 BASE ADDRESS'), 'LPT2 BASE ADDRESS');
   CheckTrue(CommandIsRetired('LPT3 BASE ADDRESS'), 'LPT3 BASE ADDRESS');
   CheckTrue(CommandIsRetired('RELAY CONTROL PORT'), 'RELAY CONTROL PORT');
   CheckTrue(CommandIsRetired('STEREO CONTROL PORT'), 'STEREO CONTROL PORT');
   CheckTrue(CommandIsRetired('USE CONTROL PORT'), 'USE CONTROL PORT');
   (* Withdrawn 2026-11-21 (NY4I): only the log pane's starting height was
     left of it, and the main window's height decides that. *)
   CheckTrue(CommandIsRetired('ROW COUNT'), 'ROW COUNT');
   (* Withdrawn 2026-11-21 (plan stage e6): the main window's text scale
     follows its width and is saved with the window layout. *)
   CheckTrue(CommandIsRetired('WINDOW SIZE'), 'WINDOW SIZE');
   (* Withdrawn 2026-11-22 (issue 60, NY4I deferring to N4AF): the tail-end
     key never worked here or in D7. These four WERE commented out in CFGCA,
     not csRem -- the one deliberate exception to the rule pinned just below,
     made by that ruling so an old .cfg stops raising the dialog. *)
   CheckTrue(CommandIsRetired('TAIL END CW MESSAGE'), 'TAIL END CW MESSAGE');
   CheckTrue(CommandIsRetired('TAIL END KEY'), 'TAIL END KEY');
   CheckTrue(CommandIsRetired('TAIL END MESSAGE'), 'TAIL END MESSAGE');
   CheckTrue(CommandIsRetired('TAIL END SSB MESSAGE'), 'TAIL END SSB MESSAGE');

   (* NOT K1EA NETWORK ENABLE, and the first draft of this test asserted that
     it was -- which is the distinction worth keeping.

     A COMMENTED-OUT ROW AND A csRem ROW ARE DIFFERENT SETS.  K1EA NETWORK
     ENABLE is commented out in CFGCA, so CheckCommand has never accepted it:
     an old config naming it ALREADY got the dialog, long before this change.
     Only the csRem rows were accepted-and-ignored, and only those became
     names on the list.  Adding the commented-out ones would not be tidying,
     it would be changing behaviour. *)
   CheckFalse(CommandIsRetired('K1EA NETWORK ENABLE'),
              'commented out is not the same as csRem');

   // Case-folded: a config file is read upper-cased, a hand edit is not.
   CheckTrue(CommandIsRetired('band map enable'), 'lower case');

   // And it must not accept everything -- a typo has to stay a typo, or the
   // dialog this list protects would never fire for a real mistake.
   CheckFalse(CommandIsRetired('BAND MAP ENABLF'), 'a typo is not retired');
   CheckFalse(CommandIsRetired(''), 'nor is an empty command');

   (* A RATCHET. The list only ever grows, as the last step of removing a
     feature. A fall means rows were dropped without being listed, which is
     silent: the failure is a dialog on someone else's machine. *)
   (* THE FLOOR MOVED DOWN ON PURPOSE, 2026-09-14, AND IT EARNED ITS KEEP ON
     THE WAY -- it failed the moment the list shrank, which is exactly what a
     floor is for.

     91 -> 85, and every one of the eight is accounted for:

       SEVEN WERE NEVER RETIRED. NY4I: "there are many commands in
       RETIRED_COMMANDS that are not at all retired." HAMLIB DEBUG, HAMLIB
       ASYNC ONLY, HAMLIB TRACE and TELNET DEBUG are seeded from tr4w.ini
       INTO THE STORE and edited in Preferences; TCI DEBUG and TCI MAX TX
       SECONDS are newer than the D7 array and live in the store; FT1000MP CW
       REVERSE is a per-radio key the direct applier handles by name. They
       moved to OWNED_BY_A_STORE, which is why StoreOwnedCommandCount rose by
       the same seven.

       ONE WAS GENUINELY WITHDRAWN. SERIAL PORT DEBUG, removed by NY4I: TRACE
       covers it now.

     BOTH LISTS ACCEPT AND IGNORE, so nothing broke while they were in the
     wrong one -- but RETIRED is tested FIRST, so a config line for a live
     setting was logged as "is a withdrawn command". A log that lies about a
     feature still being in Preferences is worse than no log line.

     THE TEST FOR "IS THIS REALLY RETIRED", from NY4I: look the command up in
     the ORIGINAL CFGCA array, which still exists in the D7 tree at C:\TR4W.
     `crAddress: nil` means it was already obsolete there. Of the 93, 49 were
     nil, 41 had a real target, and 3 had no row at all. *)
   (* 95 SINCE M10 S2 (2026-10-14): the seven contest-rule settings joined
     the list. 97 since 2026-11-01: COLUMN DUPESHEET COLOR and RADIO TCP
     SERVER PORT. 99 since 2026-11-21: COUNTRY INFORMATION FILE and SHOW ALL
     SERIAL PORTS. 105 since the same day, when NY4I confirmed the six
     parallel-port names retired: LPT1/2/3 BASE ADDRESS, RELAY CONTROL PORT,
     STEREO CONTROL PORT and USE CONTROL PORT. 106 later that day: ROW COUNT.
     107 the same day: WINDOW SIZE. 111 since 2026-11-22: the four TAIL END
     names (issue 60). 114 since 2026-11-26: PADDLE PORT, SERIAL PORT DEBUG
     and STEREO CONTROL PIN. 116 since 2026-12-27: PARTIAL CALL ENABLE and
     WILDCARD PARTIALS (issue 578). *)
   CheckTrue(RetiredCommandCount >= 116, 'the retired list has not shrunk');
end;

(* ---------------------------------------------------------------------
  THE SEVEN CONTEST-RULE SETTINGS, RETIRED AT M10 S2 (2026-10-14).

  NY4I's Q4 ruling: QSO POINT METHOD, EXCHANGE RECEIVED, INITIAL EXCHANGE and
  the four multiplier commands each chose from a SHARED set, and the
  contest's class decides all of them now. User-defined contests are a
  future feature, designed another way.

  WHAT THIS PINS, in both directions: each name is withdrawn (so an old .cfg,
  an old tr4w.ini, a stored log row and an older peer all load with no modal),
  the settings object no longer owns it (so nothing can set it), it is not
  sent to the other positions, and CheckCommand accepts it from an untrusted
  AND a trusted caller -- the .cfg reader and the log's reapply respectively.
  --------------------------------------------------------------------- *)
procedure TSettingsModelTests.Test_TheSevenContestRuleSettingsAreRetired;
const
   SEVEN: array[0..6] of string = (
      'QSO POINT METHOD',
      'EXCHANGE RECEIVED',
      'INITIAL EXCHANGE',
      'DOMESTIC MULTIPLIER',
      'DX MULTIPLIER',
      'PREFIX MULTIPLIER',
      'ZONE MULTIPLIER');
var
   s: TR4WSettings;
   i: integer;
   cmd: ShortString;
begin
   BeginTest('the seven contest-rule settings are withdrawn, not live');

   s := TR4WSettings.Create;
   try
      for i := Low(SEVEN) to High(SEVEN) do
         begin
         CheckTrue(CommandIsRetired(SEVEN[i]), SEVEN[i] + ' is withdrawn');
         CheckFalse(s.OwnsCommand(SEVEN[i]),
                    SEVEN[i] + ' is no longer a setting');
         CheckFalse(s.CommandIsContestScoped(SEVEN[i]),
                    SEVEN[i] + ' is no longer contest-scoped');
         CheckFalse(CommandIsSharedWithPeers(SEVEN[i]),
                    SEVEN[i] + ' is not sent to the other positions');

         cmd := ShortString(AnsiString(SEVEN[i]));
         CheckTrue(CheckCommand(cmd, 'NONE'),
                   SEVEN[i] + ' from a .cfg is accepted -- no modal');
         CheckTrue(CheckCommand(cmd, 'NONE', True),
                   SEVEN[i] + ' from the log or a peer is accepted');
         end;

      (* THE FOUR QSO POINTS OVERRIDES ARE NOT RETIRED (NY4I, Q4). *)
      CheckTrue(s.OwnsCommand('QSO POINTS DOMESTIC CW'),
                'QSO POINTS DOMESTIC CW is still a setting');
      CheckFalse(CommandIsRetired('QSO POINTS DOMESTIC CW'),
                 'and it is not withdrawn');

      (* AND THE TOKEN SETTINGS THAT SHARED THEIR GROUP ARE STILL LIVE. *)
      CheckTrue(s.OwnsCommand('INITIAL EXCHANGE CURSOR POS'),
                'INITIAL EXCHANGE CURSOR POS is not INITIAL EXCHANGE');
      CheckFalse(CommandIsRetired('INITIAL EXCHANGE CURSOR POS'),
                 'and it is not withdrawn');
   finally
      s.Free;
   end;
end;

(* A WITHDRAWN NAME IS REPORTED ONCE PER NAME PER SESSION -- the claim
  uCFG's summary and CLAUDE.md always made, and the code did not keep until
  M10 S2: every occurrence was logged, and an old contest log reapplies seven
  such rows on every open. *)
procedure TSettingsModelTests.Test_AWithdrawnNameIsReportedOncePerSession;
begin
   BeginTest('a withdrawn name is reported once per name per session');

   ForgetRetiredCommandSightings;
   try
      CheckTrue(RetiredCommandFirstSighting('QSO POINT METHOD'),
                'the first sighting is reported');
      CheckFalse(RetiredCommandFirstSighting('QSO POINT METHOD'),
                 'the second is not');
      CheckFalse(RetiredCommandFirstSighting('qso point method'),
                 'nor the same name in another case');
      CheckTrue(RetiredCommandFirstSighting('DX MULTIPLIER'),
                'another withdrawn name has its own first sighting');
      CheckTrue(RetiredCommandFirstSighting('COLUMN DUPESHEET COLOR'),
                'COLUMN DUPESHEET COLOR is withdrawn: nothing read it');
      CheckFalse(RetiredCommandFirstSighting('QSO POINTS DOMESTIC CW'),
                 'a live setting is never a sighting');
      CheckFalse(RetiredCommandFirstSighting(''),
                 'nor is an empty command');
   finally
      (* Leave nothing behind for a later suite that logs one. *)
      ForgetRetiredCommandSightings;
   end;
end;

procedure TSettingsModelTests.Test_NoRetiredNameIsAlsoLiveOrOwned;
var
   s: TR4WSettings;
   names: TStringList;
   i: integer;
begin
   (* TWO CONTRADICTIONS THIS CATCHES, and neither would fail a build.

     A name both RETIRED and LIVE in CFGCA would be a command that still does
     something while being documented as withdrawn.  It could not shadow the
     live row -- the retired check runs last, after every handler has declined
     -- so the damage is not a wrong value, it is a wrong belief: the next
     person to read the list would delete working code.

     A name both RETIRED and OWNED BY THE SETTINGS MODEL is the sharper one.
     Seven of the 98 csRem rows were settings that had MOVED, not features
     that had gone, and they were deliberately left off the list because the
     model resolves them for real.  Putting one on it would be claiming a
     setting is gone while it is sitting in tr4w.json being used. *)
   BeginTest('no withdrawn name is also a live command or a live setting');
   s := TR4WSettings.Create;
   try
      names := s.CommandNames;
      try
         for i := 0 to names.Count - 1 do
            begin
            CheckFalse(CommandIsRetired(names[i]),
                       names[i] + ' is owned by the model, so it is not retired');
            end;
      finally
         names.Free;
      end;

      // The seven that moved rather than went, named literally.
      CheckFalse(CommandIsRetired('EXTERNAL LOGGER PORT'), 'moved, not withdrawn');
      CheckFalse(CommandIsRetired('MMTTY ENGINE'),         'moved, not withdrawn');
      CheckFalse(CommandIsRetired('YCCC SO2R ENABLE'),     'moved, not withdrawn');
   finally
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_AStoreOwnedCommandIsAcceptedAndIsNotRetired;
var
   fresh: TR4WSettings;
begin
   (* THE THIRD ANSWER A COMMAND NAME CAN GET, and it needed to exist.

     A name is live (the array or the settings model applies it), withdrawn
     (accepted and ignored because the feature is gone), or -- since the UDP
     rows left -- OWNED BY A STORE: the setting still works, and something
     other than the config array reads it. Calling that third case "withdrawn"
     would tell the next reader that UDP broadcasting had been removed. *)
   BeginTest('a setting a store owns is accepted, and is not withdrawn');

   CheckTrue(CommandIsOwnedByAStore('UDP BROADCAST SCORE'), 'a stream flag');
   CheckTrue(CommandIsOwnedByAStore('UDP BROADCAST ADDRESS'), 'the address');
   CheckTrue(CommandIsOwnedByAStore('UDP BROADCAST ROTOR PORT'), 'a port');

   (* Case-folded for the same reason as the withdrawn list: a config file is
     read upper-cased and a hand edit is not. *)
   CheckTrue(CommandIsOwnedByAStore('udp broadcast score'), 'lower case');

   (* And it must not accept everything, or the modal that protects a genuine
     typo would never fire. *)
   CheckFalse(CommandIsOwnedByAStore('UDP BROADCAST SCORF'), 'a typo');
   CheckFalse(CommandIsOwnedByAStore(''), 'an empty command');

   (* THE TWO LISTS MUST NOT OVERLAP. UDP BROADCAST PORT is the instructive
     case: it is genuinely withdrawn -- the code beside it said "no longer
     used" for years -- while the thirteen names around it are not. *)
   CheckTrue(CommandIsRetired('UDP BROADCAST PORT'),
             'UDP BROADCAST PORT really is withdrawn');
   CheckFalse(CommandIsOwnedByAStore('UDP BROADCAST PORT'),
              'and so it is not on the store list as well');
   CheckFalse(CommandIsRetired('UDP BROADCAST SCORE'),
              'a setting that still works is not withdrawn');

   (* THE WINKEYER JOINED THE LIST when its seventeen rows left CFGCA.

     Same shape as the UDP rows and pinned for the same reason: the keyer
     library applies these through ApplyKeyerToWinKey, so a WK line in an
     operator's tr4w.ini has to be ACCEPTED here rather than refused. A
     refusal is a modal "invalid statement in config file", seventeen times
     over, on a station whose WinKeyer is working perfectly.

     Both spellings of the sidetone pair are checked because they are the two
     easiest to transpose -- SIDETONE ENABLE is a boolean and SIDETONE
     FREQUENCY was a spelling list. *)
   CheckTrue(CommandIsOwnedByAStore('WK ENABLE'), 'the WinKeyer master switch');
   CheckTrue(CommandIsOwnedByAStore('WK PORT'), 'the WinKeyer port');
   CheckTrue(CommandIsOwnedByAStore('WK SIDETONE ENABLE'), 'a WK boolean');
   CheckTrue(CommandIsOwnedByAStore('WK SIDETONE FREQUENCY'), 'a WK spelling list');
   CheckTrue(CommandIsOwnedByAStore('WK PADDLE SWITCHPOINT'), 'a WK bounded byte');
   CheckTrue(CommandIsOwnedByAStore('wk weight'), 'and case-folded like the rest');

   (* NOT WITHDRAWN, and this is the assertion that matters most of the two.
     A WinKeyer still works; only the route to it changed. *)
   CheckFalse(CommandIsRetired('WK ENABLE'),
              'a WinKeyer still works -- the route changed, not the feature');

   CheckFalse(CommandIsOwnedByAStore('WK WEIGTH'), 'a transposed WK typo');

   (* A ratchet, as the withdrawn list has. A fall means names were dropped
     without being listed, and the failure is a modal dialog on somebody
     else's machine. *)
   (* 31 -> 39: the seven that were mislabelled as retired moved here, plus
     CONNECTION COMMAND. See the note on RetiredCommandCount above.
     39 -> 40: FREQUENCY POLL RATE, which moved to the radio library (issue
     235 step 3). *)
   CheckTrue(StoreOwnedCommandCount >= 40, 'the store list has not shrunk');

   (* FREQUENCY POLL RATE MOVED; IT WAS NOT WITHDRAWN. An old .cfg or ini
     line is accepted, the settings object no longer answers to it, and the
     log must not call it a withdrawn feature. *)
   CheckTrue(CommandIsOwnedByAStore('FREQUENCY POLL RATE'),
             'FREQUENCY POLL RATE is owned by the radio library');
   CheckFalse(CommandIsRetired('FREQUENCY POLL RATE'),
              'and is not withdrawn -- every radio still has one');
   fresh := TR4WSettings.Create;
   try
      CheckFalse(fresh.OwnsCommand('FREQUENCY POLL RATE'),
                 'and no settings property answers to it');
   finally
      fresh.Free;
   end;
end;


(* ---------------------------------------------------------------------
  BOUNDED INTEGERS, 2026-09-11.

  crMin and crMax became SUBRANGE TYPES on the properties.  Nothing in
  TrySetByCommand names a setting or a bound -- it reads MinValue and MaxValue
  out of the property's own RTTI -- so these tests are what prove the bounds
  are actually reaching it.
  --------------------------------------------------------------------- *)

procedure TSettingsModelTests.Test_ARangeIsPartOfTheType;
var
   s: TR4WSettings;
begin
   (* WHAT A LOST BOUND WOULD COST.  CheckCommand refused an out-of-range
     value and left the setting alone.  If that enforcement did not survive
     the move, a contest .cfg could set BAND MAP ITEM HEIGHT to 0 and the band
     map would divide by it while laying out its grid. *)
   BeginTest('an out-of-range value is refused and the property is unchanged');
   s := TR4WSettings.Create;
   try
      // crMin:12, crMax:50 -- now TBandMapItemHeight.
      CheckEquals(14, s.BandMap.ItemHeight, 'the default to start from');

      CheckFalse(s.TrySetByCommand('BAND MAP ITEM HEIGHT', '51'), 'above the max');
      CheckEquals(14, s.BandMap.ItemHeight, 'and it did not move');

      CheckFalse(s.TrySetByCommand('BAND MAP ITEM HEIGHT', '11'), 'below the min');
      CheckEquals(14, s.BandMap.ItemHeight, 'and it did not move');

      CheckFalse(s.TrySetByCommand('BAND MAP ITEM HEIGHT', '0'), 'the zero that divides');
      CheckEquals(14, s.BandMap.ItemHeight, 'and it did not move');

      // THE BOUNDARIES THEMSELVES ARE LEGAL -- an off-by-one in the type
      // declaration would otherwise pass every test above.
      CheckTrue(s.TrySetByCommand('BAND MAP ITEM HEIGHT', '12'), 'the minimum');
      CheckEquals(12, s.BandMap.ItemHeight, 'applied');
      CheckTrue(s.TrySetByCommand('BAND MAP ITEM HEIGHT', '50'), 'the maximum');
      CheckEquals(50, s.BandMap.ItemHeight, 'applied');

      // And the other three carry their own, different, ranges.
      CheckFalse(s.TrySetByCommand('BAND MAP ITEM WIDTH', '99'),  'width min 100');
      CheckTrue (s.TrySetByCommand('BAND MAP ITEM WIDTH', '200'), 'width max 200');
      CheckFalse(s.TrySetByCommand('BAND MAP SIZE', '13'),        'size max 12');
      CheckTrue (s.TrySetByCommand('BAND MAP SIZE', '12'),        'size max is legal');
      CheckFalse(s.TrySetByCommand('BAND MAP SIZE', '-5'),        'size min -4');
      CheckTrue (s.TrySetByCommand('BAND MAP SIZE', '-4'),        'size min is legal');
      CheckEquals(-4, s.BandMap.Size, 'a negative size is stored as a negative');
      CheckFalse(s.TrySetByCommand('BAND MAP DISPLAY LIMIT', '29'),   'limit min 30');
      CheckTrue (s.TrySetByCommand('BAND MAP DISPLAY LIMIT', '1000'), 'limit max 1000');

      (* AND AN UNBOUNDED PROPERTY IS STILL UNBOUNDED.  The range check reads
        the type's RTTI with no list of which settings are bounded, so a plain
        Integer property must keep accepting ordinary values -- if this fails,
        the check is reading the wrong thing. *)
      CheckTrue(s.TrySetByCommand('EXTERNAL LOGGER PORT', '52099'), 'a plain integer');
   finally
      s.Free;
   end;
end;

(* THE DX CLUSTER CONSOLE'S SCROLLBACK CAP.

  THE DEFAULT IS THE HALF THAT MATTERS, and it is not a taste question. Zero
  is OUTSIDE TTelnetConsoleLines, so a group that forgot to state a default
  would leave an illegal ordinal in the field -- and the value is handed to
  TelnetConsoleTrim on every arriving line, where a small or zero limit would
  quietly throw the console away line by line. An unstated default here is a
  console that empties itself, not a console that is merely mis-sized.

  THE BOUNDS ARE PINNED IN BOTH DIRECTIONS for the usual reason: an off-by-one
  in the subrange declaration passes any test that only checks the middle. *)
procedure TSettingsModelTests.Test_TheTelnetConsoleCapIsBoundedAndDefaulted;
var
   s: TR4WSettings;
begin
   BeginTest('the telnet console cap has a legal default and keeps its range');
   s := TR4WSettings.Create;
   try
      CheckEquals(10000, s.Telnet.ConsoleLines, 'the stated default');
      CheckTrue(s.Telnet.ConsoleLines >= Low(TTelnetConsoleLines),
                'the default is inside its own range');

      CheckFalse(s.TrySetByCommand('TELNET CONSOLE LINES', '999'), 'below the min');
      CheckEquals(10000, s.Telnet.ConsoleLines, 'and it did not move');

      CheckFalse(s.TrySetByCommand('TELNET CONSOLE LINES', '0'),
                 'zero -- a console that discards every line');
      CheckEquals(10000, s.Telnet.ConsoleLines, 'and it did not move');

      CheckFalse(s.TrySetByCommand('TELNET CONSOLE LINES', '100001'), 'above the max');
      CheckEquals(10000, s.Telnet.ConsoleLines, 'and it did not move');

      CheckTrue(s.TrySetByCommand('TELNET CONSOLE LINES', '1000'), 'the minimum');
      CheckEquals(1000, s.Telnet.ConsoleLines, 'applied');
      CheckTrue(s.TrySetByCommand('TELNET CONSOLE LINES', '100000'), 'the maximum');
      CheckEquals(100000, s.Telnet.ConsoleLines, 'applied');
   finally
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_AStoredValueOutOfRangeIsClamped;
var
   s: TR4WSettings;
   obj: TJSONObject;
begin
   (* THE STREAMER IS THE ONE PATH THAT BYPASSES THE CHECK ABOVE.  fpjsonrtti
     writes whatever ordinal the file carries, so a hand-edited tr4w.json can
     put 0 into a 12..50 property and every reader downstream believes the
     type.  FromJSON clamps, for every bounded property at once.

     CLAMPED, NOT REFUSED, unlike a config line -- there is nobody at the
     keyboard at startup to tell, and leaving the property at a default is no
     closer to the operator's intent than the nearest legal value. *)
   BeginTest('a stored value outside its range is pulled back in on load');
   s := TR4WSettings.Create;
   try
      (* 250 RATHER THAN SOMETHING ABSURD, and the reason is worth knowing.

        A subrange type bounds the STORAGE as well as the value: FPC gives
        TBandMapItemWidth (100..200) a single byte, so a stored 9999 does not
        arrive as 9999 to be clamped down -- it has already wrapped to 15 by
        the time anything can look at it, and then clamps UP to 100.

        The invariant that actually holds is "the property ends up inside its
        range", which is what protects the division downstream, and it holds
        either way.  The first version of this test asserted the DIRECTION of
        the clamp and was wrong about the mechanism; 250 fits the byte and so
        exercises the over-maximum path for real. *)
      obj := TJSONObject(TJSONObject.ParseJSONValue(
         '{"BandMap":{"ItemHeight":0,"ItemWidth":250,"Size":3}}'));
      CheckTrue(obj <> nil, 'the fixture must parse');
      try
         s.FromJSON(obj);
      finally
         obj.Free;
      end;

      CheckEquals(12, s.BandMap.ItemHeight, 'zero clamped up to the minimum');
      CheckEquals(200, s.BandMap.ItemWidth, 'above the maximum clamped down');
      CheckEquals(3, s.BandMap.Size, 'a legal value is left exactly alone');

      (* BAND MAP SIZE IS -4..12: a NEGATIVE stored value must stream back
        as itself, not as an unsigned byte that clamps to the maximum. *)
      obj := TJSONObject(TJSONObject.ParseJSONValue('{"BandMap":{"Size":-4}}'));
      CheckTrue(obj <> nil, 'the negative-size fixture must parse');
      try
         s.FromJSON(obj);
      finally
         obj.Free;
      end;
      CheckEquals(-4, s.BandMap.Size, 'the new minimum survives a load');

      (* AND AN ABSURD ONE STILL LANDS SOMEWHERE LEGAL, whichever way the
        storage wrapped it -- that is the property the band map's grid
        arithmetic actually depends on. *)
      obj := TJSONObject(TJSONObject.ParseJSONValue(
         '{"BandMap":{"ItemHeight":99999,"ItemWidth":-4000}}'));
      CheckTrue(obj <> nil, 'the second fixture must parse');
      try
         s.FromJSON(obj);
      finally
         obj.Free;
      end;

      CheckTrue((s.BandMap.ItemHeight >= Low(TBandMapItemHeight)) and
                (s.BandMap.ItemHeight <= High(TBandMapItemHeight)),
                'item height is inside its range whatever was stored');
      CheckTrue((s.BandMap.ItemWidth >= Low(TBandMapItemWidth)) and
                (s.BandMap.ItemWidth <= High(TBandMapItemWidth)),
                'item width is inside its range whatever was stored');
   finally
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_TheReadPathAndTheWritePathAgree;
var
   wasEnabled: boolean;
   wasPort: integer;
begin
   (* THE DEFECT THIS PINS, IN THE ORDER IT HAPPENED TO AN OPERATOR.

     uPrefsForm has seven HAND-WIRED controls that reach their setting by
     command NAME rather than through the settings registry -- external
     logger address, enabled and port; MMTTY engine; radio TCP server port
     (retired 2026-11-01); spot collector enabled; YCCC SO2R enable.  They READ with
     CFGCommandValueAsString and WRITE with SetCFGCommandValue.

     Every one of those settings had moved to uSettingsModel.  CheckCommand
     resolved the name for writing; CFGCommandValueAsString did not resolve it
     for reading, and returned ''.

     So: open the Preferences page, and the checkbox shows UNCHECKED however
     the setting is actually set.  Press OK, and the write path faithfully
     stores what the control was showing.  A setting the operator never
     touched is turned off by looking at the page it lives on, and nothing
     reports it.

     A ONE-DIRECTIONAL TEST WOULD NOT HAVE CAUGHT IT.  Reading alone or
     writing alone both looked fine; only the ROUND TRIP through the two
     different entry points shows the disagreement.  So this asserts through
     the same two calls the UI makes, not through the settings object. *)
   BeginTest('a migrated setting reads back through the CFG layer, not blank');

   wasEnabled := Settings.ExternalLogger.Enabled;
   wasPort    := Settings.ExternalLogger.Port;
   try
      Settings.ExternalLogger.Enabled := True;
      Settings.ExternalLogger.Port    := 52077;

      (* The renderer the hand-wired controls call.  Before the fix this was
        '' for every migrated name. *)
      CheckEquals('TRUE', UpperCase(Trim(
                     CFGCommandValueAsString('EXTERNAL LOGGER ENABLED'))),
                  'a boolean reads back, not blank');
      CheckEquals('52077', Trim(CFGCommandValueAsString('EXTERNAL LOGGER PORT')),
                  'an integer reads back, not blank');

      Settings.ExternalLogger.Enabled := False;
      CheckEquals('FALSE', UpperCase(Trim(
                     CFGCommandValueAsString('EXTERNAL LOGGER ENABLED'))),
                  'and it tracks a change');

      (* AND A COMMAND THAT NEVER MOVED STILL READS FROM ITS ROW, which is
        what proves the new arm narrows rather than intercepts. *)
      CheckTrue(CFGCommandValueAsString('BAND MAP DECAY TIME') <> '',
                'an unmigrated command still renders from its row');
   finally
      Settings.ExternalLogger.Enabled := wasEnabled;
      Settings.ExternalLogger.Port    := wasPort;
   end;
end;

(* ---------------------------------------------------------------------
  WHO IS ALLOWED TO WRITE A MIGRATED SETTING.

  These two exist because a REVIEW found a defect that every other test in
  this file was blind to (Codex, 2026-09-11). The model tests call
  TrySetByCommand directly, so they never reproduce the startup ORDER --
  settings\tr4w.json is loaded and asserted as the source of record, and then
  ReadInConfigFile(cfgINI) ran a dozen lines later.

  THAT CALL IS GONE (2026-09-19) and so is cfgINI, so the ini can no longer
  be the untrusted caller. These two still matter: the flag is False for
  every source that is not the contest .cfg, and the point of the pair is
  the distinction, not the ini.

  The arm that resolves a migrated name in CheckCommand had no
  aApplyJSONOwned guard, so a stale ini line overwrote the stored value on
  every launch and a Preferences change would not survive a restart. The
  csJSON rows those settings CAME FROM are guarded against exactly that.

  So these assert through CheckCommand with the flag both ways, which is the
  distinction that was missing, rather than through the settings object.
  --------------------------------------------------------------------- *)

(* ---------------------------------------------------------------------
  THE WHOLE VOCABULARY, FROZEN.

  A COUNT IS NOT ENOUGH, and that is the defect this replaces. The test
  above asserts how MANY command names the model owns, which catches a name
  appearing from nowhere. It cannot catch a name CHANGING: drop an Alias
  line and the derived name silently takes its place, one name goes out and
  one comes in, and the count is still right. The setting then stops
  answering to the name in every .cfg an operator has, and nothing says so.

  THE STARTUP CROSS-CHECK COVERS ONLY PART OF THIS. TModelSetting.Create
  raises when the model does not own the command it names, which is loud and
  which is what caught the CW batch -- but only 20 of these names have a
  Preferences registration behind them. The rest had nothing pinning them at
  all.

  SO THE LIST IS SPELLED OUT. It is deliberately the maintenance cost it
  looks like: adding a setting means adding its name here, and that is the
  moment to ask whether the derived name is the one TR4W has always used.
  A rename that reaches this list by being pasted from the failure message
  is a rename somebody looked at.

  ORDERED AND JOINED rather than compared element by element, so a failure
  prints both vocabularies whole and the difference can be read directly.
  --------------------------------------------------------------------- *)

(* ---------------------------------------------------------------------
  A CONTEST PARAMETER IS NOT A STATION SETTING AND MUST NOT BE SAVED AS ONE.

  THE DEFECT THIS PINS, found while migrating a neighbouring group: the band
  enables are assigned by FCONTEST the moment a contest loads -- TBandSettings'
  own constructor comment said so -- yet they were published properties, so
  they were streamed into settings\tr4w.json like any preference. Preferences
  saves the WHOLE settings object on every applied change, so loading a
  contest that enables WARC and then changing any unrelated setting made that
  contest's choice the station's default, permanently. In the old world the
  global was re-set per contest every time and nothing stuck.

  NY4I, 2026-09-11: a contest parameter belongs in the contest config in the
  database and never in the json file.

  THE PROPERTY IS STILL PUBLISHED and that is deliberate: the RTTI walk that
  derives command names reads published properties, so un-publishing would
  remove HF BAND ENABLE from the vocabulary as well as from the file. What
  changes is where the VALUE lives, not whether the command exists -- which is
  why this asserts BOTH halves.
  --------------------------------------------------------------------- *)

procedure TSettingsModelTests.Test_ASecretNeverReachesTheJson;
var
   s: TR4WSettings;
   doc: TJSONObject;
   text: string;
begin
   (*
     THE FILE FORMAT NY4I SPECIFIED, 2026-09-13: the value member is gone and
     a `<Name>Ref` member names the setting.

         "Password"    absent
         "PasswordRef" "Hamscore.Password"

     AN EARLIER VERSION TAGGED THE VALUE -- scheme:reference -- and he
     rejected the shape: it reads like web basic authentication and cannot be
     told from a password that contains a colon. A member name cannot be
     mistaken for a value.
   *)
   BeginTest('a password never reaches the settings file');

   InstallTestKeychain;
   s := TR4WSettings.Create;
   try
      s.Hamscore.Password := 'Hunter2';
      s.Hamscore.Username := 'NY4I';

      doc := s.ToJSON;
      try
         text := doc.AsJSON;

         CheckTrue(Pos('Hunter2', text) = 0,
                   'the password is nowhere in the document');
         CheckTrue(Pos('PasswordRef', text) > 0,
                   'and a reference member is there instead');
         CheckTrue(Pos('"Password"', text) = 0,
                   'with no value member beside it');

         (* THE USERNAME IS NOT A SECRET and is written plainly -- it is
           case-sensitive, not confidential, and an operator needs to see it
           in Preferences. *)
         CheckTrue(Pos('NY4I', text) > 0, 'the username is written as itself');
      finally
         doc.Free;
      end;
   finally
      s.Free;
   end;
end;

(* SERVER TAILCAT ADDRESS (issue 293): the multi-op server's tunnel address,
  which carries the tunnel's key. It must be treated exactly like the server
  password, be trimmed (it is pasted), and take up to 1024 characters through
  the path Preferences saves by -- which used to cut every owned value at 255
  in silence, because CheckCommand takes ShortStrings. *)
procedure TSettingsModelTests.Test_TheDigitalSettingsDefaultAndResolve;
var
   s: TR4WSettings;
   value: string;
begin
   BeginTest('the digital settings: NY4I''s defaults, their names, never shared (issue 460)');

   s := TR4WSettings.Create;
   try
      (* NY4I: MMTTY until the operator picks fldigi; cut numbers OFF and a
        plain '0' in digital; fldigi's own XML-RPC default. *)
      CheckEquals('MMTTY',     s.Digital.SelectedEngine,                 'engine defaults to MMTTY');
      CheckFalse(s.Digital.CutNumbers,                           'cut numbers default OFF');
      CheckEquals('0',         string(s.Digital.LeadingZeroCharacter), 'leading zero character');
      CheckEquals('127.0.0.1', s.Digital.FldigiHost,             'fldigi host');
      CheckEquals(7362,        integer(s.Digital.FldigiPort),    'fldigi port');

      (* NOT the program's path: that is ProgramPath (DIGITAL PROGRAM PATH,
        once Mmtty.Engine / MMTTY ENGINE -- issue 460 stage 5, 2026-12-13). *)
      CheckEquals('', s.Digital.ProgramPath, 'the program path is a separate setting, empty by default');

      (* DIGITAL RIGHT CLICK SENDS ENTER (2026-12-13): off, so a right-click
        in the Digital window opens its menu until the operator asks. *)
      CheckFalse(s.Digital.RightClickSendsEnter, 'right-click sends Enter defaults OFF');
      CheckTrue(s.TrySetByCommand('DIGITAL RIGHT CLICK SENDS ENTER', 'TRUE'), 'set by name');
      CheckTrue(s.Digital.RightClickSendsEnter, 'and is on');

      CheckTrue(s.TrySetByCommand('DIGITAL ENGINE', 'FLDIGI'), 'FLDIGI is in the vocabulary');
      CheckEquals('FLDIGI', s.Digital.SelectedEngine, 'and is set');
      CheckFalse(s.TrySetByCommand('DIGITAL ENGINE', 'PSKMAIL'), 'an unknown engine is refused');
      CheckEquals('FLDIGI', s.Digital.SelectedEngine, 'and leaves the value alone');

      CheckTrue(s.TrySetByCommand('DIGITAL CUT NUMBERS', 'TRUE'), 'cut numbers by name');
      CheckTrue(s.Digital.CutNumbers, 'on');
      CheckTrue(s.TrySetByCommand('DIGITAL LEADING ZERO CHARACTER', 'T'), 'the pad by name');
      CheckEquals('T', string(s.Digital.LeadingZeroCharacter), 'T');
      CheckTrue(s.TrySetByCommand('DIGITAL FLDIGI PORT', '7363'), 'the port by name');
      CheckEquals(7363, integer(s.Digital.FldigiPort), '7363');
      CheckTrue(s.TryGetByCommand('DIGITAL FLDIGI HOST', value), 'the host by name');
      CheckEquals('127.0.0.1', value, 'reads back');
   finally
      s.Free;
   end;

   CheckFalse(CommandIsSharedWithPeers('DIGITAL ENGINE'),
              'which program one station sends through is that station''s business');
   CheckFalse(CommandIsSharedWithPeers('DIGITAL FLDIGI PORT'), 'nor where its fldigi listens');
end;

procedure TSettingsModelTests.Test_TheTailcatAddressIsASecretTrimmedAndBounded;
const
   CMD = 'SERVER TAILCAT ADDRESS';
var
   s: TR4WSettings;
   doc: TJSONObject;
   text, saved, long300, tooLong: string;
begin
   BeginTest('the Tailcat address is a secret, trimmed, and bounded at 1024');

   InstallTestKeychain;
   s := TR4WSettings.Create;
   try
      CheckEquals('', string(s.Server.TailcatAddress), 'empty by default');
      (* SERVER USE TAILCAT: the box beside it. Off until the operator ticks
        it, a plain boolean (not a secret), and holding an address does not
        turn it on. *)
      CheckFalse(s.Server.UseTailcat, 'the tunnel is not used by default');
      CheckFalse(s.CommandIsSecret('SERVER USE TAILCAT'), 'the box is not a secret');
      CheckTrue(s.TrySetByCommand('SERVER USE TAILCAT', 'TRUE'), 'the box is a command');
      CheckTrue(s.Server.UseTailcat, 'and it sets the property');
      CheckTrue(s.TrySetByCommand('SERVER USE TAILCAT', 'FALSE'), 'and clears it');
      CheckFalse(s.Server.UseTailcat, 'off again');
      CheckTrue(s.CommandIsSecret(CMD), 'a secret, like SERVER PASSWORD');
      CheckEquals('(secret, 6 characters)', s.ValueForLog(CMD, 'tcABCD'),
                  'its value is masked in a log line');

      CheckTrue(s.TrySetByCommand(CMD, '  tcABCD' + #13#10), 'a pasted value is taken');
      CheckEquals('tcABCD', string(s.Server.TailcatAddress),
                  'with the surrounding white space and line end trimmed');

      doc := s.ToJSON;
      try
         text := doc.AsJSON;
         CheckTrue(Pos('tcABCD', text) = 0, 'the value is nowhere in the settings file');
         CheckTrue(Pos('TailcatAddressRef', text) > 0,
                   'a vault reference member is there instead');
      finally
         doc.Free;
      end;

      CheckTrue(TailcatAddressLengthIsAllowed(''), 'empty is allowed');
      CheckTrue(TailcatAddressLengthIsAllowed(StringOfChar('a', TAILCAT_ADDRESS_MAX_LENGTH)),
                '1024 characters is allowed');
      CheckFalse(TailcatAddressLengthIsAllowed(StringOfChar('a', TAILCAT_ADDRESS_MAX_LENGTH + 1)),
                 '1025 is not');
   finally
      s.Free;
   end;

   (* THE PATH PREFERENCES SAVES BY (ApplyAndStoreCommand -> ApplyOwnedSetting),
     on the global settings object, put back afterwards. *)
   long300 := 'tc' + StringOfChar('x', 298);
   tooLong := 'tc' + StringOfChar('y', TAILCAT_ADDRESS_MAX_LENGTH - 1);
   saved   := string(Settings.Server.TailcatAddress);
   try
      CheckTrue(ApplyOwnedSetting(CMD, long300), 'a 300-character address is taken');
      CheckEquals(300, Length(string(Settings.Server.TailcatAddress)),
                  'whole -- not cut at 255');
      CheckFalse(ApplyOwnedSetting(CMD, tooLong), 'a 1025-character one is refused');
      CheckEquals(long300, string(Settings.Server.TailcatAddress),
                  'and the refusal leaves the value as it was');
   finally
      Settings.Server.TailcatAddress := TSecretText(saved);
   end;
end;

procedure TSettingsModelTests.Test_ALegacyPlaintextPasswordIsKeptAndMigrated;
var
   s: TR4WSettings;
   doc: TJSONObject;
   text: string;
begin
   (*
     THE UPGRADE PATH, AND IT NEEDS NO FLAG DAY.

     Every existing tr4w.json has its passwords in the clear. Such a file
     still has a `Password` member, which the de-streamer assigns to the
     property as always -- so the value is KEPT rather than lost, and the
     next save puts it in the vault and removes it from the file.

     This test walks that sequence: load a file in the old shape, then save,
     and check the password has moved.
   *)
   BeginTest('a plaintext password from an old file is kept, then migrated');

   InstallTestKeychain;
   s := TR4WSettings.Create;
   try
      doc := TJSONObject(TJSONObject.ParseJSONValue(
         '{"Hamscore":{"Password":"OldPlainPw","Url":"http://x/"}}'));
      try
         s.FromJSON(doc);
      finally
         doc.Free;
      end;

      CheckEquals('OldPlainPw', s.Hamscore.Password,
                  'the old value is read, not discarded');

      doc := s.ToJSON;
      try
         text := doc.AsJSON;
         CheckTrue(Pos('OldPlainPw', text) = 0,
                   'and the next save takes it out of the file');
         CheckTrue(Pos('PasswordRef', text) > 0, 'leaving a reference');
      finally
         doc.Free;
      end;
   finally
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_AContestParameterNeverReachesTheJson;
var
   s: TR4WSettings;
   doc: TJSONObject;
   text: string;
begin
   BeginTest('a contest parameter is excluded from the settings file');

   s := TR4WSettings.Create;
   try
      (* Set them to something a station would notice being carried over. *)
      s.Bands.WarcEnabled := True;
      s.Bands.VhfEnabled  := True;

      doc := s.ToJSON;
      try
         text := string(doc.AsJSON);
      finally
         doc.Free;
      end;

      (* THE QUOTES ARE PART OF THE NEEDLE. Searching for a bare Bands matches
        "AllBands" inside the band map group and fails a passing
        implementation -- which it did, on the first run of this test. *)
      CheckTrue(Pos('"Bands"', text) = 0,
                'the Bands group is absent from the json: ' + text);

      (* AND A STATION SETTING IS STILL THERE, so a passing result cannot mean
        the streamer simply produced nothing. *)
      CheckTrue(Pos('"Ptt"', text) > 0,
                'a station group is still written');

      (* THE COMMANDS STILL EXIST. Excluding the value must not withdraw the
        vocabulary -- a config file naming HF BAND ENABLE still has to be
        understood, and the contest database is what stores the answer. *)
      CheckTrue(s.OwnsCommand('HF BAND ENABLE'),  'the command still resolves');
      CheckTrue(s.CommandIsContestScoped('HF BAND ENABLE'),
                'and it is marked as the contest''s');
      CheckTrue(s.CommandIsContestScoped('WARC BAND ENABLE'), 'so is WARC');
      CheckTrue(s.CommandIsContestScoped('VHF BAND ENABLE'),  'so is VHF');

      (* THE CONTEST'S OWN RULES AND SCORING, which are the same claim about
        four more groups. One name from each, chosen so that a group left
        without the override would fail here rather than in a contest. *)
      CheckTrue(s.CommandIsContestScoped('MULT BY BAND'),  'multipliers');
      CheckTrue(s.CommandIsContestScoped('QSO BY BAND'),   'QSO counting');
      CheckTrue(s.CommandIsContestScoped('QSO POINTS DOMESTIC CW'),
                'and what a QSO is worth');
      CheckTrue(s.CommandIsContestScoped('QTC ENABLE'),    'QTCs');
      CheckTrue(s.CommandIsContestScoped('AUTO DUPE ENABLE S AND P'),
                'automatic dupe checking');
      CheckTrue(s.CommandIsContestScoped('SPRINT QSY RULE'),
                'and the rest of the contest rules');

      (*
        THE TWO NY4I CORRECTED BY HAND, 2026-09-12, reviewing the settings
        inventory. Both were filed on the wrong side and nothing would have
        noticed if they drifted back, because a scope is a class function on
        a group and moving a property between groups changes it silently.

        HAMSCORE ENABLE is the CONTEST'S: whether live scores are posted is
        a decision per contest. Where they are posted and as whom are not,
        and those stay with the station -- which is why the group had to be
        split rather than re-scoped whole.
      *)
      CheckTrue(s.CommandIsContestScoped('HAMSCORE ENABLE'),
                'posting scores is a per-contest decision');
      CheckFalse(s.CommandIsContestScoped('HAMSCORE URL'),
                 'but the server address is the station''s');
      CheckFalse(s.CommandIsContestScoped('HAMSCORE SEND CONTACT INFO'),
                 'and so is what is sent');

      (*
        CALLSIGN UPDATE ENABLE went the other way, from the contest to the
        station. It was contest-scoped because the contest definitions set
        it for Sweepstakes alone -- and an operator who wants the behaviour
        wants it everywhere, so it is a station preference that now defaults
        TRUE and that no contest is allowed to write.
      *)
      CheckFalse(s.CommandIsContestScoped('CALLSIGN UPDATE ENABLE'),
                 'taking a corrected call from the exchange is the operator''s');
      CheckTrue(s.CallWindow.CallsignUpdateEnable,
                'and it defaults on, which it did not before');

      (* AND THEY ARE ABSENT FROM THE FILE, the half that matters: streaming
        one would make the last contest loaded the station's default. The
        quotes are the needle again -- a bare Mult matches MultsOnly in the
        band map group. *)
      CheckTrue(Pos('"Mult"', text) = 0, 'no Mult group in the json: ' + text);
      CheckTrue(Pos('"Qso"', text) = 0,  'no Qso group in the json: ' + text);
      CheckTrue(Pos('"Qtc"', text) = 0,  'no Qtc group in the json: ' + text);
      CheckTrue(Pos('"AutoDupe"', text) = 0, 'no AutoDupe group: ' + text);
      CheckTrue(Pos('"Contest"', text) = 0,  'no Contest group: ' + text);

      (* A STATION SETTING IS NOT, which is the other direction of the same
        claim -- a marker that answered True for everything would pass every
        assertion above and be useless. *)
      CheckFalse(s.CommandIsContestScoped('PTT ENABLE'),
                 'a station setting is not contest-scoped');
      CheckFalse(s.CommandIsContestScoped('NO SUCH COMMAND'),
                 'and an unknown name is simply False, not an error');
   finally
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_EveryCommandNameIsTheOneAConfigFileUses;
const
   (* ONE NAME PER LINE, on purpose: a vocabulary change has to be
     readable in a diff, and a single 900-character line is not. *)
   EXPECTED = ''
      + '"ALERT COLOR",'
      + '"ALL CW MESSAGES CHAINABLE",'
      + '"ALLOW AUTO UPDATE",'
      + '"ALT-D BUFFER ENABLE",'
      + '"ALT-D CQ ENABLE",'
      + '"ALWAYS CALL BLIND CQ",'
      + '"ASK FOR FREQUENCIES",'
      + '"AUTO CALL TERMINATE",'
      + '"AUTO DISPLAY DUPE QSO",'
      + '"AUTO DUPE ENABLE CQ",'
      + '"AUTO DUPE ENABLE S AND P",'
      + '"AUTO QSL INTERVAL",'
      + '"AUTO QSO NUMBER DECREMENT",'
      + '"AUTO RETURN TO CQ MODE",'
      + '"AUTO S&P ENABLE",'
      + '"AUTO S&P ENABLE SENSITIVITY",'
      + '"AUTO SEND CHARACTER COUNT",'
      + '"AUTO TIME INCREMENT",'
      + '"AUTO-CQ DELAY TIME",'
      + '"BACKUP DESTINATION",'
      + '"BACKUP LOG FILE NAME",'
      + '"BACKUP LOG FREQUENCY",'
      + 'BAND,'
      + '"BAND MAP ACTIVE BAND COLOR",'
      + '"BAND MAP ALL BANDS",'
      + '"BAND MAP ALL MODES",'
      + '"BAND MAP CALL WINDOW ENABLE",'
      + '"BAND MAP CENTER ON RADIO",'
      + '"BAND MAP CLICK GOES TO EXCHANGE",'
      + '"BAND MAP DECAY TIME",'
      + '"BAND MAP DISPLAY CQ",'
      + '"BAND MAP DISPLAY GHZ",'
      + '"BAND MAP DISPLAY LIMIT",'
      + '"BAND MAP DUPE COLOR",'
      + '"BAND MAP DUPE DISPLAY",'
      + '"BAND MAP FILTER OUT DIGITAL",'
      + '"BAND MAP GUARD BAND",'
      + '"BAND MAP ITEM HEIGHT",'
      + '"BAND MAP ITEM WIDTH",'
      + '"BAND MAP MULT COLOR",'
      + '"BAND MAP MULTS ONLY",'
      + '"BAND MAP OTHER BAND COLOR",'
      + '"BAND MAP SELECTION COLOR",'
      + '"BAND MAP SIZE",'
      + '"BAND MAP SO2R DISPLAY",'
      + '"BAND MAP SORT BY BEAM HEADING",'
      + '"BAND MAP SPECIAL CALL BONUS STATIONS",'
      + '"BAND MAP SPECIAL CALL COLOR",'
      + '"BAND MAP SPLIT MODE",'
      + '"BAND MAP VFO MARKER COLOR",'
      + '"BAND MAP WORKED MULT COLOR",'
      + '"BAND MAP WORKED MULT LIMIT",'
      + '"BEEP ENABLE",'
      + '"BEEP EVERY 10 QSOS",'
      + '"BOLD FONT",'
      + '"BROADCAST ALL PACKET DATA",'
      + '"CALL HISTORY FILENAME",'
      + '"CALL OK NOW CW MESSAGE",'
      + '"CALL OK NOW DIG MESSAGE",'
      + '"CALL OK NOW MESSAGE",'
      + '"CALL OK NOW SSB MESSAGE",'
      + '"CALL WINDOW SHOW ALL SPOTS",'
      + '"CALLSIGN UPDATE ENABLE",'
      + 'CATEGORY-ASSISTED,'
      + 'CATEGORY-BAND,'
      + 'CATEGORY-MODE,'
      + 'CATEGORY-OPERATOR,'
      + 'CATEGORY-OVERLAY,'
      + 'CATEGORY-POWER,'
      + 'CATEGORY-STATION,'
      + 'CATEGORY-TRANSMITTER,'
      + '"CHECK LOG FILE SIZE",'
      + '"CLUSTER AUTO SELF SPOT",'
      + '"CLUSTER SELF SPOT INTERVAL",'
      + '"CLUSTER SPOT COMMENT MULTIPLIER",'
      + '"CODE SPEED",'
      + '"COLUMN AUTOSIZE",'
      + '"COMPLETE CALLSIGN MASK",'
      + '"COMPUTER ID",'
      + '"COMPUTER NAME",'
      + '"CONFIRM EDIT CHANGES",'
      + '"CONNECTION AT STARTUP",'
      + '"CONTACTS PER PAGE",'
      + 'CONTEST,'
      + '"CONTEST NAME",'
      + '"CONTEST TITLE",'
      + '"COUNT DOMESTIC COUNTRIES",'
      + '"CQ CW EXCHANGE",'
      + '"CQ CW EXCHANGE NAME KNOWN",'
      + '"CQ DIG EXCHANGE",'
      + '"CQ DIG EXCHANGE NAME KNOWN",'
      + '"CQ EXCHANGE",'
      + '"CQ EXCHANGE NAME KNOWN",'
      + '"CQ SSB EXCHANGE",'
      + '"CQ SSB EXCHANGE NAME KNOWN",'
      + '"CTY UPDATE CHECK ON STARTUP",'
      + '"CUSTOM INITIAL EXCHANGE STRING",'
      + '"CUSTOM USER STRING",'
      + '"CW CT SPACING",'
      + '"CW ENABLE",'
      + '"CW SPEED FROM DATABASE",'
      + '"CW SPEED INCREMENT",'
      + '"CW TIMING LOG",'
      + '"CW TONE",'
      + '"DE ENABLE",'
      + '"DEBUG LOG LEVEL",'
      + '"DIGITAL CUT NUMBERS",'
      + '"DIGITAL ENGINE",'
      + '"DIGITAL FLDIGI HOST",'
      + '"DIGITAL FLDIGI PORT",'
      + '"DIGITAL LEADING ZERO CHARACTER",'
      + '"DIGITAL MMTTY OWNS PTT PORT",'
      + '"DIGITAL MODE ENABLE",'
      + '"DIGITAL PROGRAM PATH",'
      + '"DIGITAL RIGHT CLICK SENDS ENTER",'
      + '"DISPLAY LANGUAGE",'
      + '"DISPLAY MAC APPEARANCE",'
      + '"DISTANCE MODE",'
      + '"DIT DAH RATIO",'
      + '"DOMESTIC FILENAME",'
      + '"DUPE CHECK SOUND",'
      + '"DUPE SHEET AUTO RESET",'
      + '"DVK ENABLE",'
      + '"DVK LOCALIZED MESSAGES ENABLE",'
      + '"DVK PATH",'
      + '"DVK RECORDER",'
      + '"ENABLE N1MM LOG LISTENER",'
      + '"ENFORCE VALID CALLSIGN",'
      + '"ESCAPE EXITS SEARCH AND POUNCE",'
      + '"EXCHANGE MEMORY ENABLE",'
      + '"EXTERNAL LOGGER",'
      + '"EXTERNAL LOGGER ACCOUNT ID",'
      + '"EXTERNAL LOGGER ADDRESS",'
      + '"EXTERNAL LOGGER API KEY",'
      + '"EXTERNAL LOGGER ENABLED",'
      + '"EXTERNAL LOGGER LOGBOOK ID",'
      + '"EXTERNAL LOGGER PORT",'
      + '"FARNSWORTH ENABLE",'
      + '"FARNSWORTH SPEED",'
      + '"FONT SIZE",'
      + '"FREQUENCY MEMORY ENABLE",'
      + '"GRID MAP CENTER",'
      + '"HAMSCORE ENABLE",'
      + '"HAMSCORE PASSWORD",'
      + '"HAMSCORE SEND CONTACT INFO",'
      + '"HAMSCORE URL",'
      + '"HAMSCORE URL DEFAULT MIGRATED",'
      + '"HAMSCORE USERNAME",'
      + '"HAMSCORE VERIFY SERVER",'
      + '"HAND LOG MODE",'
      + '"HF BAND ENABLE",'
      + '"HOUR DISPLAY",'
      + '"IE SWITCH",'
      + '"IN BAND LOCKOUT",'
      + '"INCLUDE F-KEY NUMBER",'
      + '"INCREMENT TIME ENABLE",'
      + '"INITIAL EXCHANGE CURSOR POS",'
      + '"INITIAL EXCHANGE FILENAME",'
      + '"INITIAL EXCHANGE OVERWRITE",'
      + '"INITIAL EXCHANGE SOURCE",'
      + '"INSERT MODE",'
      + '"INTERCOM FILE ENABLE",'
      + '"KEYPAD CW MEMORIES",'
      + '"LEADING ZERO CHARACTER",'
      + '"LEADING ZEROS",'
      + '"LEAVE CURSOR IN CALL WINDOW",'
      + '"LITERAL DOMESTIC QTH",'
      + '"LOG FREQUENCY ENABLE",'
      + '"LOG RS SENT",'
      + '"LOG RST SENT",'
      + '"LOG SUB TITLE",'
      + '"LOG WITH SINGLE ENTER",'
      + '"LOOK FOR RST SENT",'
      + '"MAIN CALLSIGN",'
      + '"MAIN FONT",'
      + '"MESSAGE ENABLE",'
      + '"MINITOUR DURATION",'
      + '"MISSINGCALLSIGNS FILE ENABLE",'
      + '"MMTTY ENGINE",'
      + 'MODE,'
      + '"MULT BY BAND",'
      + '"MULT BY MODE",'
      + '"MULT REPORT MINIMUM BANDS",'
      + '"MULT SHEET AUTO RESET",'
      + '"MULTI MULTS ONLY",'
      + '"MULTIPLE BANDS",'
      + '"MULTIPLE MODES",'
      + '"MY BRANCH NUMBER",'
      + '"MY CALL",'
      + '"MY CHECK",'
      + '"MY CONTINENT",'
      + '"MY COUNTRY",'
      + '"MY FD CLASS",'
      + '"MY FOC NUMBER",'
      + '"MY GRID",'
      + '"MY IOTA",'
      + '"MY ITU ZONE",'
      + '"MY LICENSE YEAR",'
      + '"MY MEMBER NO",'
      + '"MY NAME",'
      + '"MY PARK",'
      + '"MY POSTAL CODE",'
      + '"MY POWER",'
      + '"MY POWER CLASS",'
      + '"MY PREC",'
      + '"MY PREFECTURE",'
      + '"MY QTH",'
      + '"MY SECTION",'
      + '"MY STATE",'
      + '"MY ZONE",'
      + '"N1MM LISTEN ADDRESS",'
      + '"NAME FLAG ENABLE",'
      + '"NET STATUS UPDATE INTERVAL",'
      + '"NETWORK AUTO CONNECT",'
      + '"NETWORK HTTP TRANSPORT",'
      + '"NETWORK SHARE SPOTS",'
      + '"NO BORDER",'
      + '"NO CAPTION",'
      + '"NO COLUMN HEADER",'
      + '"NO LOG",'
      + '"NO POLL DURING PTT",'
      + '"OPERATING STANDARD EDIT KEYS",'
      + '"PADDLE MONITOR TONE",'
      + '"PADDLE PTT HOLD COUNT",'
      + '"PADDLE SPEED",'
      + '"POSSIBLE CALL ACCEPT KEY",'
      + '"POSSIBLE CALL LEFT KEY",'
      + '"POSSIBLE CALL MODE",'
      + '"POSSIBLE CALL RIGHT KEY",'
      + '"POSSIBLE CALLS",'
      + '"PSTROTATOR IP ADDRESS",'
      + '"PSTROTATOR UDP PORT",'
      + '"PTT ENABLE",'
      + '"PTT LOCKOUT",'
      + '"PTT TURN ON DELAY",'
      + '"PTT TX INHIBIT BEEP",'
      + '"PTT VIA COMMANDS",'
      + '"QSL CW MESSAGE",'
      + '"QSL DIG MESSAGE",'
      + '"QSL MESSAGE",'
      + '"QSL MODE",'
      + '"QSL SSB MESSAGE",'
      + '"QSO BEFORE CW MESSAGE",'
      + '"QSO BEFORE DIG MESSAGE",'
      + '"QSO BEFORE MESSAGE",'
      + '"QSO BEFORE SSB MESSAGE",'
      + '"QSO BY BAND",'
      + '"QSO BY MODE",'
      + '"QSO NUMBER BY BAND",'
      + '"QSO POINTS DOMESTIC CW",'
      + '"QSO POINTS DOMESTIC PHONE",'
      + '"QSO POINTS DX CW",'
      + '"QSO POINTS DX PHONE",'
      + '"QSORDER PORT",'
      + '"QSX ENABLE",'
      + '"QSY INACTIVE RADIO",'
      + '"QTC ENABLE",'
      + '"QTC EXTRA SPACE",'
      + '"QTC MINUTES",'
      + '"QTC QRS",'
      + '"QUESTION MARK CHAR",'
      + '"QUICK QSL CW MESSAGE",'
      + '"QUICK QSL CW MESSAGE1",'
      + '"QUICK QSL DIG MESSAGE",'
      + '"QUICK QSL KEY 1",'
      + '"QUICK QSL KEY 2",'
      + '"QUICK QSL MESSAGE 1",'
      + '"QUICK QSL MESSAGE 2",'
      + '"QUICK QSL SSB MESSAGE",'
      + '"QZB RANDOM OFFSET ENABLE",'
      + '"R150S MODE",'
      + '"RADIUS OF EARTH",'
      + '"RANDOM CQ MODE",'
      + '"RATE DISPLAY",'
      + '"REMAINING MULT DISPLAY MODE",'
      + '"REPEAT S&P CW EXCHANGE",'
      + '"REPEAT S&P DIG EXCHANGE",'
      + '"REPEAT S&P EXCHANGE",'
      + '"REPEAT S&P SSB EXCHANGE",'
      + '"REVERSE INITIAL EX",'
      + '"RFOBL MODE",'
      + '"ROTATOR PORT",'
      + '"ROTATOR TYPE",'
      + '"S&P CW EXCHANGE",'
      + '"S&P DIG EXCHANGE",'
      + '"S&P EXCHANGE",'
      + '"S&P SSB EXCHANGE",'
      + '"SAY HI ENABLE",'
      + '"SAY HI RATE CUTOFF",'
      + '"SCORE POSTING URL",'
      + '"SCORE POSTING URL DEFAULT MIGRATED",'
      + '"SCORE READING URL",'
      + '"SCORE VERIFY SERVER",'
      + '"SCP COUNTRY STRING",'
      + '"SCP MINIMUM LETTERS",'
      + '"SEND COMPLETE FOUR LETTER CALL",'
      + '"SEND PARTIAL CALL ONLY",'
      + '"SERVER ADDRESS",'
      + '"SERVER AUTO SYNCHRONIZE LOG ON CONNECT",'
      + '"SERVER PASSWORD",'
      + '"SERVER PORT",'
      + '"SERVER TAILCAT ADDRESS",'
      + '"SERVER USE TAILCAT",'
      + '"SHIFT KEY ENABLE",'
      + '"SHORT 0",'
      + '"SHORT 1",'
      + '"SHORT 2",'
      + '"SHORT 9",'
      + '"SHORT INTEGERS",'
      + '"SHOW CONTEST TIME LEFT",'
      + '"SHOW DOMESTIC MULTIPLIER NAME",'
      + '"SHOW FREQUENCY IN LOG",'
      + '"SHOW GRIDLINES",'
      + '"SHOW TYPED CALLSIGN",'
      + '"SINGLE BAND SCORE",'
      + '"SKIP ACTIVE BAND",'
      + '"SLASH MARK CHAR",'
      + '"SPACE BAR DUPE CHECK ENABLE",'
      + '"SPOT COLLECTOR ENABLED",'
      + '"SPRINT QSY RULE",'
      + '"START SENDING NOW KEY",'
      + '"STATIONS CALLSIGNS MASK",'
      + '"STEREO PIN HIGH",'
      + '"SWAP PACKET SPOT RADIOS",'
      + '"SWAP PADDLES",'
      + '"SWAP RADIO RELAY SENSE",'
      + '"TELNET CONSOLE LINES",'
      + '"TELNET SERVER",'
      + '"TEN MINUTE RULE",'
      + '"TUNE ALT-D ENABLE",'
      + '"TUNE WITH DITS",'
      + '"TWO RADIO MODE",'
      + '"UNKNOWN COUNTRY FILE ENABLE",'
      + '"UNKNOWN COUNTRY FILE NAME",'
      + '"UPDATE RESTART FILE ENABLE",'
      + '"USE CALL HISTORY FILE",'
      + '"USE RECORDED SIGNS",'
      + '"USER INFO SHOWN",'
      + '"VHF BAND ENABLE",'
      + '"WAIT FOR STRENGTH",'
      + '"WAKE UP TIME OUT",'
      + '"WARC BAND ENABLE",'
      + 'WEIGHT,'
      + '"WSJT-X BROADCAST PORT",'
      + '"WSJT-X ENABLED",'
      + '"WSJT-X MULTICAST GROUP",'
      + '"WSJT-X RADIO CONTROL ENABLED",'
      + '"WSJT-X SEND HIGHLIGHTS",'
      + '"YCCC HEADPHONE LATCH",'
      + '"YCCC SO2R ENABLE",'
      + '"YCCC SPLIT STEREO"';

var
   s: TR4WSettings;
   names: TStringList;
begin
   BeginTest('the command names are exactly the ones TR4W has always accepted');

   s := TR4WSettings.Create;
   try
      names := s.CommandNames;
      try
         names.CustomSort(OrdinalNameCompare);
         CheckEquals(EXPECTED, string(names.CommaText),
                     'the settings vocabulary changed -- if that is intended, '
                     + 'paste the actual list here AFTER checking each new name '
                     + 'is one a config file would really contain');
      finally
         names.Free;
      end;
   finally
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_AStaleIniCannotOverrideTheStore;
var
   cmd: ShortString;
   val: ShortString;
   was: boolean;
begin
   BeginTest('an untrusted caller cannot apply a migrated setting');

   was := Settings.BandMap.MultsOnly;
   try
      Settings.BandMap.MultsOnly := False;

      cmd := ShortString(AnsiString('BAND MAP MULTS ONLY'));
      val := ShortString(AnsiString('TRUE'));

      (* THE INI LOADER'S CALL: aApplyJSONOwned defaults to False. *)
      CheckTrue(CheckCommand(cmd, val),
                'the line is ACCEPTED -- no "invalid statement" dialog');
      CheckFalse(Settings.BandMap.MultsOnly,
                 'but NOT APPLIED: the store is the source of record');

      (* A TRUSTED CALLER -- Preferences, a multi-op peer, a contest .cfg --
        passes True and the value goes in. *)
      CheckTrue(CheckCommand(cmd, val, True), 'a trusted caller is accepted');
      CheckTrue(Settings.BandMap.MultsOnly, 'and applied');
   finally
      Settings.BandMap.MultsOnly := was;
   end;
end;

procedure TSettingsModelTests.Test_AContestFileStillOverridesForItsContest;
begin
   (* THE OTHER HALF OF THE FIX, and the half that is easy to miss.

     LogCfg decides whether a contest .cfg line may be applied by asking
     CommandIsJSONOwned, and passes aApplyJSONOwned = True only when the
     answer is yes. That function scanned CFGCA alone, so a MIGRATED setting
     -- whose row is deleted -- answered False, and the guard above would then
     have muted the contest file too.

     A contest .cfg is the one source that is SUPPOSED to win while its
     contest is loaded. Without this the guard would have fixed the ini
     problem by breaking that. *)
   BeginTest('a migrated setting still counts as JSON-owned for a contest .cfg');

   CheckTrue(CommandIsJSONOwned('BAND MAP MULTS ONLY'),
             'a migrated setting is JSON-owned');
   CheckTrue(CommandIsJSONOwned('PTT ENABLE'),
             'so is one that left the Config record');

   (* And a command that never moved still answers from its row. *)
   (* BAND MAP DECAY TIME HAS SINCE MIGRATED TOO, so this no longer proves
     what it was written to prove -- it now takes the Settings.OwnsCommand
     arm like the two above it. Kept because the ANSWER still has to be True:
     the contest .cfg is the one source that must still win, and it decides by
     asking this. *)
   CheckTrue(CommandIsJSONOwned('BAND MAP DECAY TIME'),
             'still JSON-owned now that it is a property');

   (* THE RADIO LIBRARY'S KEYS, AND THIS IS THE ONE THAT WAS MISSING.

     A REAL BENCH DEFECT, 2026-09-14: CommandIsJSONOwned was reduced to
     Settings.OwnsCommand alone when CFGCA was deleted, on the reasoning that
     a name the settings model does not own is not a setting. The radio,
     keyer and cluster LIBRARIES own names too.

     uRadioConfigApply.ApplyRadioToSlot dispatches on this: True calls the
     direct applier, False pushes the key through CheckCommand -- whose rows
     were gone. So every radio key was refused and a fully configured IC-7100
     on COM18 started as "radio=NONE ... connection=COM0".

     NOTHING COULD SEE IT. The build, 35 lints, 24733 unit tests and the
     golden corpus were all green, because not one of them configures a
     radio. NY4I found it by opening the program.

     So the answer is pinned for all three owners, both slots, and the two
     spellings that put the slot somewhere other than the front. *)
   (* ALERT COLOR'S DEFAULT MUST BE A SPELLING THE VOCABULARY ACCEPTS.

     uSettingsModel writes it as the literal 'ALERT' rather than indexing
     tr4wColorsSA[trAlert], because reaching that table means `uses VC` and
     this unit is kept clear of VC on purpose -- the ruling is that a settings
     TYPE moves INTO uSettingsModel, so the arrow points the other way and the
     edge would invite a cycle.

     THE COST OF THE LITERAL IS DRIFT, and this is the guard: if anyone
     renames that colour in VC, the default stops being a legal value and a
     fresh station would fail its own allow-list. *)
   CheckEquals(string(tr4wColorsSA[trAlert]), Settings.MainWindow.AlertColor,
               'the ALERT COLOR default is the spelling VC gives trAlert');

   CheckTrue(CommandIsJSONOwned('RADIO ONE PORT'),
             'the radio library owns RADIO ONE PORT');
   CheckTrue(CommandIsJSONOwned('RADIO TWO BAUD RATE'),
             'and the second slot');
   CheckTrue(CommandIsJSONOwned('RADIO ONE FACTORY ID'),
             'and the key that names the driver');
   CheckTrue(CommandIsJSONOwned('POLL RADIO ONE'),
             'POLL RADIO n puts the slot at the END');
   CheckTrue(CommandIsJSONOwned('KEYER RADIO TWO OUTPUT PORT'),
             'KEYER RADIO n puts it in the MIDDLE');
   CheckTrue(CommandIsJSONOwned('WK SIDETONE FREQUENCY'),
             'the keyer library owns the WK keys');
   CheckTrue(CommandIsJSONOwned('CONNECTION COMMAND'),
             'the cluster library owns the connect string');

   (* AND NOT EVERYTHING, which is what makes the question worth asking: a
     name no store and no property owns is not JSON-owned, and a contest .cfg
     line naming one must NOT be applied as though it were. *)
   CheckFalse(CommandIsJSONOwned('CLEAR DUPE SHEET'),
              'an ACTION is not a stored setting');
   CheckFalse(CommandIsJSONOwned('BAND MAP ENABLE'),
              'a WITHDRAWN command owns nothing');
   CheckFalse(CommandIsJSONOwned('NOT A TR4W COMMAND AT ALL'),
              'and neither does a name TR4W never had');
end;

procedure TSettingsModelTests.Test_MessageDefaultsAreTheOnesInitializeStringsSeeded;
var
   s: TR4WSettings;
begin
   (* THE DECLARATIONS ARE NOT THE DEFAULTS, and this is the test that would
     have caught believing they were.

     All seventeen globals were declared in LogCW.pas with their initialisers
     COMMENTED OUT, and every line cfgdef.pas had for them is commented out
     too -- so reading either file says "these start empty". Thirteen of them
     do not: uCFG.InitializeStrings seeded them from a table of pointers at
     startup, BEFORE any configuration file was read, and that is what an
     operator who has configured nothing actually gets.

     A blank default here is not a build failure and not a test failure
     anywhere else. It is a station that answers a call by keying nothing. *)
   BeginTest('the message templates default to what InitializeStrings seeded');
   s := TR4WSettings.Create;
   try
      CheckEquals('} OK %',      s.Messages.CallOkNowCw,  'CorrectedCallMessage');
      CheckEquals('CORCALL.WAV', s.Messages.CallOkNowSsb, 'CorrectedCallPhoneMessage');

      CheckEquals('CQEXCHNG.WAV', s.Messages.CqExchangeSsb,
                  'CQPhoneExchange');
      CheckEquals('CQEXNAME.WAV', s.Messages.CqExchangeSsbNameKnown,
                  'CQPhoneExchangeNameKnown');

      CheckEquals('TU \ TEST', s.Messages.QslCw,  'QSLMessage');
      CheckEquals('QSL.WAV',   s.Messages.QslSsb, 'QSLPhoneMessage');

      CheckEquals(' SRI QSO B4 TU \ TEST', s.Messages.QsoBeforeCw,
                  'QSOBeforeMessage');
      CheckEquals('QSOB4.WAV', s.Messages.QsoBeforeSsb,
                  'QSOBeforePhoneMessage');

      CheckEquals('TU',           s.Messages.QuickQslCw1, 'QuickQSLMessage1');
      CheckEquals('TU',           s.Messages.QuickQslCw2, 'QuickQSLMessage2');
      CheckEquals('QUICKQSL.WAV', s.Messages.QuickQslSsb, 'QuickQSLPhoneMessage');

      CheckEquals('RPTSPEX.WAV',  s.Messages.RepeatSpExchangeSsb,
                  'RepeatSearchAndPouncePhoneExchange');
      CheckEquals('SAPEXCHG.WAV', s.Messages.SpExchangeSsb,
                  'SearchAndPouncePhoneExchange');

      (* AND THE FOUR THAT REALLY ARE EMPTY. Empty is load-bearing for these:
        LogCfg.tSetupExchangeNumbers fills each one ONLY IF it is still empty,
        so a helpful-looking default here would suppress the contest's own
        exchange for every contest. *)
      CheckEquals('', s.Messages.CqExchangeCw,          'CQExchange');
      CheckEquals('', s.Messages.CqExchangeCwNameKnown, 'CQExchangeNameKnown');
      CheckEquals('', s.Messages.SpExchangeCw,          'SearchAndPounceExchange');
      CheckEquals('', s.Messages.RepeatSpExchangeCw,
                  'RepeatSearchAndPounceExchange');

      (* THE CUT NUMBERS, which went to Cw rather than here. cfgdef.pas
        assigned '0', '1' and '9' at every startup over LogCW's declared T, A
        and N, so the digits are the live defaults and the letters were dead
        text. Short2 was in neither list and was declared '2' already. *)
      CheckEquals('0', s.Cw.Short0, 'Short0');
      CheckEquals('1', s.Cw.Short1, 'Short1');
      CheckEquals('2', s.Cw.Short2, 'Short2');
      CheckEquals('9', s.Cw.Short9, 'Short9');
   finally
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_EveryMessageCommandReachesItsOwnProperty;
var
   s: TR4WSettings;

   procedure Accepts(const aCommand, aValue: string);
   begin
      CheckTrue(s.TrySetByCommand(aCommand, aValue), aCommand + ' is accepted');
   end;

begin
   (* THIRTY COMMAND NAMES OVER SEVENTEEN PROPERTIES, every one of them
     reached through an Alias or an AlsoKnownAs, because not one of these
     legacy spellings derives from a property path.

     WHAT THIS CATCHES THAT THE VOCABULARY TEST CANNOT: that test checks the
     NAMES exist. A TRANSPOSED alias -- CQ SSB EXCHANGE pointing at the CW
     property -- leaves the name list identical and silently makes TR4W key
     the wrong message in one mode. Nothing else in this tree would notice:
     the golden corpus exercises ADIF and Cabrillo export and never sends a
     character of CW.

     EVERY VALUE IS DISTINCT, so a crossed pair cannot coincide, and the
     writes all happen before any of the reads -- an assertion that read a
     property as an argument would be evaluating it BEFORE the setter ran.
     Where three names share one property the LAST write is the one to
     expect. *)
   BeginTest('every message command reaches its own property');
   s := TR4WSettings.Create;
   try
      Accepts('CALL OK NOW CW MESSAGE',  'okc');
      Accepts('CALL OK NOW MESSAGE',     'okc2');
      Accepts('CALL OK NOW SSB MESSAGE', 'oks');

      Accepts('CQ CW EXCHANGE',             'cqc');
      Accepts('CQ EXCHANGE',                'cqc2');
      Accepts('CQ CW EXCHANGE NAME KNOWN',  'cqnc');
      Accepts('CQ EXCHANGE NAME KNOWN',     'cqn2');
      Accepts('CQ SSB EXCHANGE',            'cqs');
      Accepts('CQ SSB EXCHANGE NAME KNOWN', 'cqns');

      Accepts('QSL CW MESSAGE',  'qslc');
      Accepts('QSL MESSAGE',     'qslc2');
      Accepts('QSL SSB MESSAGE', 'qsls');

      Accepts('QSO BEFORE CW MESSAGE',  'b4c');
      Accepts('QSO BEFORE MESSAGE',     'b4c2');
      Accepts('QSO BEFORE SSB MESSAGE', 'b4s');

      (* THREE NAMES, ONE PROPERTY -- they were three CFGCA rows sharing a
        crAddress, and QUICK QSL CW MESSAGE1 has no space before its digit
        while QUICK QSL MESSAGE 1 does. *)
      Accepts('QUICK QSL CW MESSAGE',  'qq1');
      Accepts('QUICK QSL CW MESSAGE1', 'qq1b');
      Accepts('QUICK QSL MESSAGE 1',   'qq1c');
      Accepts('QUICK QSL MESSAGE 2',   'qq2');
      Accepts('QUICK QSL SSB MESSAGE', 'qqs');

      Accepts('REPEAT S&P CW EXCHANGE',  'rspc');
      Accepts('REPEAT S&P EXCHANGE',     'rspc2');
      Accepts('REPEAT S&P SSB EXCHANGE', 'rsps');

      Accepts('S&P CW EXCHANGE',  'spc');
      Accepts('S&P EXCHANGE',     'spc2');
      Accepts('S&P SSB EXCHANGE', 'sps');

      (* ONE CHARACTER, AND NOT TRIMMED: a space is a legal cut character, so
        trimming would turn a configured space bar into a refusal. *)
      Accepts('SHORT 0', 'T');
      Accepts('SHORT 1', 'A');
      Accepts('SHORT 2', 'U');
      Accepts('SHORT 9', 'N');

      CheckEquals('okc2', s.Messages.CallOkNowCw,  'CALL OK NOW MESSAGE, written last');
      CheckEquals('oks',  s.Messages.CallOkNowSsb, 'CALL OK NOW SSB MESSAGE');

      CheckEquals('cqc2', s.Messages.CqExchangeCw,           'CQ EXCHANGE, written last');
      CheckEquals('cqn2', s.Messages.CqExchangeCwNameKnown,  'CQ EXCHANGE NAME KNOWN');
      CheckEquals('cqs',  s.Messages.CqExchangeSsb,          'CQ SSB EXCHANGE');
      CheckEquals('cqns', s.Messages.CqExchangeSsbNameKnown, 'CQ SSB EXCHANGE NAME KNOWN');

      CheckEquals('qslc2', s.Messages.QslCw,  'QSL MESSAGE, written last');
      CheckEquals('qsls',  s.Messages.QslSsb, 'QSL SSB MESSAGE');

      CheckEquals('b4c2', s.Messages.QsoBeforeCw,  'QSO BEFORE MESSAGE, written last');
      CheckEquals('b4s',  s.Messages.QsoBeforeSsb, 'QSO BEFORE SSB MESSAGE');

      CheckEquals('qq1c', s.Messages.QuickQslCw1, 'QUICK QSL MESSAGE 1, written last of three');
      CheckEquals('qq2',  s.Messages.QuickQslCw2, 'QUICK QSL MESSAGE 2');
      CheckEquals('qqs',  s.Messages.QuickQslSsb, 'QUICK QSL SSB MESSAGE');

      CheckEquals('rspc2', s.Messages.RepeatSpExchangeCw,  'REPEAT S&P EXCHANGE, written last');
      CheckEquals('rsps',  s.Messages.RepeatSpExchangeSsb, 'REPEAT S&P SSB EXCHANGE');

      CheckEquals('spc2', s.Messages.SpExchangeCw,  'S&P EXCHANGE, written last');
      CheckEquals('sps',  s.Messages.SpExchangeSsb, 'S&P SSB EXCHANGE');

      CheckEquals('T', s.Cw.Short0, 'SHORT 0');
      CheckEquals('A', s.Cw.Short1, 'SHORT 1');
      CheckEquals('U', s.Cw.Short2, 'SHORT 2');
      CheckEquals('N', s.Cw.Short9, 'SHORT 9');

      (* THE MESSAGES ARE THE CONTEST'S, so they never reach tr4w.json. The
        cut numbers are the OPERATOR'S, and do. *)
      CheckTrue(s.CommandIsContestScoped('CQ CW EXCHANGE'),
                'an exchange is a contest parameter');
      CheckTrue(s.CommandIsContestScoped('QUICK QSL SSB MESSAGE'),
                'so is a quick QSL');
      CheckFalse(s.CommandIsContestScoped('SHORT 0'),
                 'a cut number is how this operator sends a digit');
   finally
      s.Free;
   end;
end;

procedure TSettingsModelTests.Test_ABoundedSettingOffersItsValues;
var
   values: TArray<string>;
begin
   BeginTest('Test_ABoundedSettingOffersItsValues');
   (*
     A DROP-DOWN BOUND TO A MIGRATED SETTING MUST STILL HAVE SOMETHING IN IT.

     Three Preferences combos -- CW SPEED INCREMENT, DIT DAH RATIO and
     LEADING ZEROS -- were filled from their row's ckArray allow-list. The
     rows are gone and the subrange says the same thing, but only if
     something asks; when nothing did, the combos came up empty and neither
     the build nor any test could see it.
   *)
   values := Settings.AllowedValuesForCommand('CW SPEED INCREMENT');
   CheckEquals(10, Length(values), 'CW SPEED INCREMENT offers 1..10');
   if Length(values) = 10 then
      begin
      CheckEquals('1',  values[0], 'the first is the subrange low');
      CheckEquals('10', values[9], 'the last is the subrange high');
      end;

   values := Settings.AllowedValuesForCommand('DIT DAH RATIO');
   CheckEquals(4, Length(values), 'DIT DAH RATIO offers 3..6');

   values := Settings.AllowedValuesForCommand('LEADING ZEROS');
   CheckEquals(4, Length(values), 'LEADING ZEROS offers 0..3');

   (* AND A WIDE ONE OFFERS NOTHING, which a UI reads as "use a text box".
     BAND MAP DECAY TIME is 0..65535 and a drop-down of 65,536 entries is
     not a control. *)
   values := Settings.AllowedValuesForCommand('BAND MAP DECAY TIME');
   CheckEquals(0, Length(values), 'a 16-bit range is a text box, not a list');

   (* A NAME THE MODEL DOES NOT OWN ANSWERS NOTHING rather than raising:
     AllowedValues is asked while a panel is being built. *)
   values := Settings.AllowedValuesForCommand('NO SUCH COMMAND');
   CheckEquals(0, Length(values), 'an unknown command offers nothing');

   (*
     AND A REGISTERED VOCABULARY IS NOT A RANGE.

     SCP MINIMUM LETTERS admits (0, 3, 4, 5): four values spanning six. The
     subrange derivation above would offer six and accept 1 and 2, which the
     config file has never accepted. uCFG registers the list from the very
     const array CheckCommand used to match against.
   *)
   values := Settings.AllowedValuesForCommand('SCP MINIMUM LETTERS');
   CheckEquals(4, Length(values), 'SCP MINIMUM LETTERS offers four values');
   if Length(values) = 4 then
      begin
      CheckEquals('0', values[0], 'and zero is one of them -- SCP off');
      CheckEquals('5', values[3], 'up to five');
      end;

   (* STEREO CONTROL PIN was the second registered vocabulary and offered its
     two LPT pins here.  It went with the parallel port on 2026-09-13. *)
end;

procedure TSettingsModelTests.Test_ARegisteredVocabularyIsAlsoTheRefusal;
var
   before: integer;
begin
   BeginTest('Test_ARegisteredVocabularyIsAlsoTheRefusal');
   (*
     ONE REGISTRATION DOES BOTH JOBS, which is the whole complaint against the
     ckArray row it replaces: there, the allow-list and whatever the UI
     offered were free to disagree.

     THIS USED STEREO CONTROL PIN, whose vocabulary was (5, 9) -- a gap wide
     enough that 6, 7 and 8 are real LPT pins no headphone relay is wired to.
     That setting went with the parallel port on 2026-09-13, so the case is
     made with SCP MINIMUM LETTERS, which has the same shape and is the
     sharper example anyway: its refused values sit INSIDE the subrange.

     A CONTIGUOUS RANGE WOULD NOT TEST THIS. LEADING ZEROS (0..3) and AUTO QSL
     INTERVAL (0..6) are ranges, so the subrange alone would refuse for them
     and the registration would prove nothing.
   *)
   before := Settings.Scp.MinimumLetters;
   try
      CheckTrue(Settings.TrySetByCommand('SCP MINIMUM LETTERS', '3'),
                'three is in the vocabulary');
      CheckEquals(3, Settings.Scp.MinimumLetters, 'and it was taken');

      CheckFalse(Settings.TrySetByCommand('SCP MINIMUM LETTERS', '2'),
                 'two is inside the span and outside the list');
      CheckEquals(3, Settings.Scp.MinimumLetters,
                  'and a refusal LEAVES THE VALUE ALONE, never corrects it');
   finally
      Settings.Scp.MinimumLetters := before;
   end;
end;

procedure TSettingsModelTests.Test_AnEnumSettingSpeaksTheFilesSpellings;
var
   before: RateDisplayType;
   text: string;
begin
   BeginTest('Test_AnEnumSettingSpeaksTheFilesSpellings');
   (*
     THE SPELLING IS NOT THE IDENTIFIER, AND THE FILE'S SPELLING IS THE ONE
     THAT COUNTS.

     RateDisplayType is (QSOs, Points, BandQSOs) and a config file has always
     said QSO POINTS for the middle one. RTTI alone would answer -1 reading
     that and write `Points` rendering it -- a word no TR4W has ever accepted
     back -- so the vocabulary registered against the property decides, BY
     POSITION, exactly as the ckList spelling table did.
   *)
   before := Settings.MainWindow.RateDisplay;
   try
      CheckTrue(Settings.TrySetByCommand('RATE DISPLAY', 'QSO POINTS'),
                'the file spelling is accepted');
      CheckEquals(Ord(Points), Ord(Settings.MainWindow.RateDisplay),
                  'and it selected the ordinal that spelling sits at');

      CheckTrue(Settings.TryGetByCommand('RATE DISPLAY', text),
                'it renders');
      CheckEquals('QSO POINTS', text,
                  'as the file spelling, not as the enum member name');

      (* AND THE IDENTIFIER IS NOT A SECOND SPELLING. The ckList table was
        the only thing the old parser matched against, and admitting `Points`
        now would quietly widen what a config file may say. *)
      CheckFalse(Settings.TrySetByCommand('RATE DISPLAY', 'Points'),
                 'the Pascal member name is not a config spelling');
      CheckEquals(Ord(Points), Ord(Settings.MainWindow.RateDisplay),
                  'and the refusal left the value alone');

      (* Case and surrounding space are tolerated, as they always were. *)
      CheckTrue(Settings.TrySetByCommand('RATE DISPLAY', '  band qsos '),
                'case and space are tolerated');
      CheckEquals(Ord(BandQSOs), Ord(Settings.MainWindow.RateDisplay),
                  'and the right ordinal is selected');
   finally
      Settings.MainWindow.RateDisplay := before;
   end;
end;

procedure TSettingsModelTests.RunAllTests;
begin
   Test_DefaultsAreTheOnesTheGlobalsHad;
   Test_RoundTripsThroughJSON;
   Test_AnAbsentKeyLeavesThePropertyAlone;
   Test_TheFormerFrequencyPollRateIsCarried;
   Test_ShareSpotsDefaultsOnAndSurvivesAnOlderFile;
   Test_LegacyImportReadsTheOldCommandSpellings;
   Test_LegacyImportKeepsWhatItCannotRead;
   Test_CommandNamesDeriveFromThePropertyPaths;
   Test_SetAndGetByCommandName;
   Test_ARealReadsBackInTheSpellingItIsSetBy;
   Test_EveryCommandReadsByName;
   Test_AnUnknownCommandIsRefused;
   Test_BandDefaultsAreTheOnesTheGlobalsHad;
   Test_TheElevenRetiredRowsStillResolveByName;
   Test_TheDerivedNameAnExceptionReplacedIsGone;
   Test_ASetterRaisesTheChange;
   Test_AssigningTheSameValueRaisesNothing;
   Test_AWithdrawnCommandIsStillAccepted;
   Test_TheSevenContestRuleSettingsAreRetired;
   Test_AWithdrawnNameIsReportedOncePerSession;
   Test_NoRetiredNameIsAlsoLiveOrOwned;
   Test_AStoreOwnedCommandIsAcceptedAndIsNotRetired;
   Test_ARangeIsPartOfTheType;
   Test_TheTelnetConsoleCapIsBoundedAndDefaulted;
   Test_AStoredValueOutOfRangeIsClamped;
   Test_TheReadPathAndTheWritePathAgree;
   Test_AContestParameterNeverReachesTheJson;
   Test_ASecretNeverReachesTheJson;
   Test_ALegacyPlaintextPasswordIsKeptAndMigrated;
   Test_EveryCommandNameIsTheOneAConfigFileUses;
   Test_AStaleIniCannotOverrideTheStore;
   Test_AContestFileStillOverridesForItsContest;
   Test_MessageDefaultsAreTheOnesInitializeStringsSeeded;
   Test_EveryMessageCommandReachesItsOwnProperty;
   Test_ABoundedSettingOffersItsValues;
   Test_ARegisteredVocabularyIsAlsoTheRefusal;
   Test_AnEnumSettingSpeaksTheFilesSpellings;
   Test_TheTailcatAddressIsASecretTrimmedAndBounded;
   Test_TheDigitalSettingsDefaultAndResolve;
end;

end.
