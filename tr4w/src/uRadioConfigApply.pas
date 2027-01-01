{
 Copyright Thomas M. Schaefer, NY4I (c) 2026.
 This file is part of TR4W  (SRC)
 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.
 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.
 You should have received a copy of the GNU General
     Public License along with TR4W in  GPL_License.TXT.
If not, ref:
http://www.gnu.org/licenses/gpl-3.0.txt
}
unit uRadioConfigApply;
{$I tr4w.inc}

{
  Puts a station profile on the air.

  THE ONLY UNIT THAT KNOWS BOTH WORLDS.  uRadioConfigStore holds the operator's
  library and knows nothing about TR4W; uRadioConfigLegacyMap turns a definition
  into ini keys and knows nothing about the live application.  This unit is
  where those meet the running program: it writes the keys, tells CFGCA to
  re-read them, and restarts the radios.  Everything genuinely untestable lives
  here on purpose, and it is deliberately thin -- the decisions were all made in
  the two units below it.

  WHY WRITE THE INI AT ALL, RATHER THAN SET THE GLOBALS DIRECTLY.  Because
  CheckCommand is the only code that knows how to turn 'SERIAL 15' into a port
  type, how to validate a baud rate, and which of the sixty-odd globals a given
  key feeds.  Reproducing that here would be reimplementing the config parser
  and would drift from it the first time either side changed.  So the sequence
  is the same one the legacy dialog uses: write the key, then CheckCommand it.

  STARTUP -- THIS CHANGED, 2026-08-06.  It used to say that startup needed
  nothing from this unit: apply wrote the legacy keys, ReadInConfigFile read
  them back, and the JSON library was never consulted while booting.  That is
  true only while nothing else edits tr4w.ini.  NY4I hand-edited
  RADIO ONE CONTROL PORT to 'SERIAL 3' after the library had been saved as JSON
  and the program obeyed the INI -- the library and the live configuration had
  silently diverged, with nothing to tell the operator which was in force.

  So settings\tr4w.json is now the FORMAT OF RECORD for radio settings, and the
  [Radio] keys are a rendering of it.  ApplyActiveProfileToConfigAtStartup
  rewrites them from the library on every start, before anything reads them.
  A conflicting hand-edit is overwritten rather than obeyed, and the
  disagreement is logged.

  ON COEXISTENCE WITH THE OLD DIALOG.  Both write the same [Radio] keys, so
  within a session it is last-writer-wins.  ACROSS a restart it is not: the
  library wins, so a change made in the legacy dialog (CATLEGACY) does not
  survive the next start once a profile is active.  That is the intended
  direction of travel -- the legacy dialog is a transitional escape hatch, not a
  second place to configure radios -- but it is a real behaviour change and is
  the reason the override is logged rather than silent.

  ON THREADS.  ApplyProfile closes the CAT and keyer ports through the same
  CloseCATAndKeyerForThisRadio the dialog uses, and lets the polling thread
  notice and wind down.  It does NOT call TerminateThread -- the legacy dialog
  does, and it is wrong: terminating a thread mid-write leaves the serial handle
  and the radio object in whatever state they were in, which is how you get a
  port that cannot be reopened until TR4W restarts.
}

interface

uses
   SysUtils,
   IniFiles,
   uRadioConfigStore,
   uKeyerConfigStore,
   uRadioConfigLegacyMap,
   ComPortEnumerator,   (* TComPortInfoArray *)
  utils_text;

// Resolve what the registry says about a definition's identity, so the pure
// renderer does not have to know the registry exists.
function ResolveTypeRendering(const aRegistryId: string): TRadioTypeRendering;

// Write one slot's keys and hand each to CheckCommand.  Does NOT touch ports;
// ApplyProfile sequences that.  aRadio may be nil, meaning "clear this slot".
// aPersist decides whether the rendered keys are also WRITTEN to tr4w.ini.
// The two halves are genuinely separate concerns: CheckCommand is what moves
// a value into TR4W's globals, and the ini write is only what makes it
// survive a restart.  Startup passes False -- the library is already the
// record, so persisting a copy of it would be writing to disk purely to
// configure memory, and on a read-only program directory that write fails
// or is redirected without anyone noticing.
procedure ApplyRadioToSlot(const aRadio: TRadioDefinition;
                           const aSlot: integer;
                           const aProfile: TStationProfile;

                           const aNamesAKeyerDevice: boolean = False);

(* THE PORT NAMES ONE SLOT IS GIVEN, decided in one place (pure: no globals).

  aCATPortName is the radio's serial control port, and '' for a network radio
  -- its link is TCP, and a stale COM name would make CATPortKind call it a
  serial radio.

  aKeyerPortName is KeyerPortForSlot's answer for a radio of ANY transport.
  The DTR/RTS keying line is a serial cable beside the radio, not part of its
  CAT link, so a network K4 keying on COM6 is an ordinary station.  Until
  2026-11-26 this was gated on rtSerial with the CAT port, so a network radio
  never got its keyer port and F1 keyed nothing, in silence.

  aKeyerInvert is the radio's KeyerInvert, False for no radio. *)
procedure SlotPortNamesFor(const aSlot: integer;
                           const aRadio: TRadioDefinition;
                           const aProfile: TStationProfile;
                           const aNamesAKeyerDevice: boolean;
                           out aCATPortName: string;
                           out aKeyerPortName: string;
                           out aKeyerInvert: boolean);

// The whole sequence: stop both radios, write both slots, regroup the ini,
// restart.  Returns False with aError set if the profile cannot be applied at
// all (unknown radio names); a radio that merely fails to CONNECT is not an
// error here -- that is reported by the normal connection path.
// aKeyers resolves a profile's CW-output choice when it names a keyer DEVICE.
// Optional so existing callers are unchanged; without it a named device cannot
// be resolved and its slot renders no keyer port.
function ApplyProfile(const aStore: TRadioConfigStore;
                      const aProfile: TStationProfile;
                      out aError: string;
                      const aKeyers: TKeyerConfigStore = nil): boolean;

// Where the radio library lives.  Here rather than in the preferences form
// because STARTUP needs it too and must not depend on a UI unit -- and not in
// uRadioConfigStore, which is deliberately RTL-only and knows no TR4W unit.
function RadioStoreFileName: string;
function LegacyRadioStoreFileName: string;

(* ONE STORED VALUE ONTO ONE SLOT, checked against its bounds; False when it is
  refused. Here for the pin of ICOM FILTER BYTE: a name clash once had it refuse
  every choice but 0, and nothing that could be tested from outside said so. *)
function ApplyJSONOwnedRadioKey(const aSlot: integer;
                                const aSuffix: string;
                                const aValue: string;
                                const aDelete: boolean): boolean;

(* TWO RADIO MODE AS THE STATION HAS IT, not as the open contest states it. It is
  the value of the profile in use (issue 538). *)
function StationTwoRadioMode: boolean;
(* The start-up step that gives it to a profile stating none; for the tests. *)
procedure StateTwoRadioModeAtStartup(const aStore: TRadioConfigStore;
                                     const aKeyers: TKeyerConfigStore);

// The settings folder itself.  Exported because the UDP settings are seeded
// from settings\tr4w.ini and the Preferences form must reach it the SAME way
// startup does -- two spellings of one path is exactly the divergence this
// unit exists to prevent.
function SettingsDirectory: string;

(* THE RADIO LIBRARY FROM tr4w.ini's [Radio] SECTION -- ONE ROUTINE, two
  callers (issue 443): start-up, so it happens before the removal prompt can
  delete the file, and Preferences' first-run branch. Opens the ini READ-ONLY
  and only when it exists, seeds only an EMPTY library
  (TRadioConfigStore.SeedFromLegacyIniIfEmpty), and logs one Info line when it
  seeds. Answers the number of radios seeded, 0 when nothing happened. SAVES
  NOTHING: the caller decides whether and when the store is written. *)
function SeedRadioLibraryFromLegacyIni(const aStore: TRadioConfigStore): integer;

(* True while settings\tr4w.ini still holds radios the given library lacks, so
  removing the ini would lose them. FAILS CLOSED: an ini that cannot be read
  answers True. *)
function LegacyIniHoldsUnmigratedRadios(const aStore: TRadioConfigStore): boolean;

// STARTUP ONLY.  Writes the active profile's keys into the configuration and
// CheckCommands them -- and does NOTHING to the radios, because at startup they
// do not exist yet and the normal CheckAndInitializePorts path is about to
// connect them with these values.
//
// WHY THIS EXISTS.  Until now the legacy [Radio] keys were the system of record
// AT STARTUP: apply wrote them, and ReadInConfigFile read them back, so the
// JSON library was never consulted while booting.  That works only while
// nothing else edits tr4w.ini.  NY4I hand-edited RADIO ONE CONTROL PORT to
// 'SERIAL 3' after the library had been written to JSON, and the program used
// the ini value -- the two stores had silently diverged with no way for the
// operator to tell which one was live.
//
// So the JSON library WINS.  It is the format of record; the [Radio] keys are
// now a rendering of it, rewritten from it on every start.  A conflicting
// hand-edit of those keys is overwritten rather than obeyed, and the
// disagreement is logged so "why did my ini change" has an answer.
//
// Returns False only when the store cannot be used at all.  No store, no active
// profile, or a profile naming a radio that no longer exists all return True
// having changed nothing -- an operator who has never opened Preferences must
// boot exactly as they always did.
// Library-owned settings that the PROGRAM (not a radio) acts on, published
// here by ApplyActiveProfileToConfigAtStartup.  The store is loaded once at
// startup and freed again, so a global is how a decision made in Preferences
// reaches tr4w.lpr without a second read of the file.
var
   RadioLibraryTCIServerEnabled: boolean = False;

   // 0 = "use the server's own default port" -- the store deliberately does not
   // name 50001, so that number stays written down in exactly one place
   // (uTCIServer).  tr4w.lpr substitutes it.
   RadioLibraryTCIPort: integer = 0;
   RadioLibraryTCIBindAll: boolean = False;

   // The name of a TCI RADIO in the library that connects to the SDR on this
   // PC at the port the TCI SERVER wants, or '' -- so startup can say why the
   // server cannot bind instead of only that it could not.  See
   // uRadioConfigStore.TCIRadioUsingServerPort.
   RadioLibraryTCIClashingRadio: string = '';

   (* WHETHER THE START-UP SEQUENCE OPENS THE RADIOS (issue 286): the active
     profile's ConnectAtStartup, through ProfileConnectsAtStartup. Read once,
     by LogCfg.CheckAndInitializeSerialPorts. True unless a resolved active
     profile says otherwise -- no library, no active profile, a profile naming
     a missing radio, and the headless /EXPORT all keep the old behaviour. *)
   RadioLibraryConnectAtStartup: boolean = True;

// Logging settings from the store into the globals -- see the implementation
// for why the level cannot simply be assigned.
procedure ApplyLoggingSettings(const aStore: TRadioConfigStore);

// Apply every retired CFGCA row the store holds.  Trusted caller: csJSON rows
// ARE applied, with their bounds and crA hooks -- see the implementation.
procedure ApplyStoredCommands(const aStore: TRadioConfigStore);

// The band plan -- per-band mode cutoff and the CW/phone frequency memories --
// from the store into the globals.  Seeds itself once from an existing
// tr4w.ini [BAND PLAN] section when the store has none, so a station upgrading
// keeps the plan it had.
procedure ApplyBandPlan(const aStore: TRadioConfigStore);

// Main-window element colors from the store into TWindows.  Seeds itself once
// from whatever the config load already put there, which is the faithful
// migration: the ini's [COLORS] lines have been applied by then.
procedure ApplyElementColors(const aStore: TRadioConfigStore);

// The palette spellings, for a settings screen that offers them.  Here rather
// than in the UI so there is one list and it comes from the enum.
function PaletteSpellings: TArray<string>;

// Make the active cluster's address TELNET SERVER, which is what the cluster
// window's drop-down starts on.  Called at startup and whenever Preferences is
// saved.  Its login is not applied here: see uTelnet.ChooseSessionCluster.
procedure ApplyActiveCluster(const aStore: TRadioConfigStore);

// One command from a trusted source (a settings screen, or a multi-op peer):
// applied through CFGCA and recorded in the store.  Returns CFGCA's verdict.
function ApplyAndStoreCommand(const aStore: TRadioConfigStore;
                              const aCommand, aValue: string): boolean;

(* FLIP ONE BOOLEAN SETTING BY NAME, AND KEEP IT -- a menu item or a hotkey
  that toggles a setting goes through the same door Preferences does, so the
  change is saved to settings\tr4w.json. Assigning the property alone applies
  it for the session and loses it at exit: nothing saves the settings section
  at shutdown (the band map's filters, 2026-11-15). False when the command is
  not one the settings object owns as a boolean, or the value is refused. *)
function ToggleAndStoreCommand(const aCommand: string): boolean;

(* A CHANGE TO A SETTING THE OPEN CONTEST HOLDS, from anything but Preferences
  (review H3, 2026-11-16). The caller has asked Settings.StationValueIsKept.

  THE ONE RULE, so three doors cannot disagree again:
    aStationFollows True  -- an operator's action on what is on screen: a
      band-map toggle or hotkey (NY4I, 2026-11-15), a BOOLSWAP function key,
      the Auto-CQ dialog (every SetCFGCommandValue). The LIVE value changes
      and the kept STATION value becomes the same and is saved.
    aStationFollows False -- a multi-op PEER's edit. A shared setting is one
      the desks agree on for THIS contest, so it is the contest's value, as a
      contest-parameter edit is (ApplyContestEdit): live only, and the
      station's kept value -- what the file holds -- is left alone.
  Preferences and the wizard are the third door and NOT this one (decision E:
  the station value only; ApplyAndStoreCommand's kept arm).

  The station half is validated first on a scratch object
  (TrySetStationValue), so a refused value changes neither. *)
function ApplyToContestHeldSetting(const aCommand, aValue: string;
                                   aStationFollows: boolean): boolean;

(* THE VALUE A SETTINGS SCREEN SHOWS FOR ONE COMMAND: the store's, falling
  back to the live one -- which covers a command the store has never held,
  and every command the settings object owns.  ONE spelling for Preferences
  and the setup wizard, so the two cannot show a station different values.
  aStore may be nil: then it is the live value. *)
function StationCommandValue(const aStore: TRadioConfigStore;
                             const aCommand: string): string;

function ApplyActiveProfileToConfigAtStartup(out aError: string): boolean;

(* PORTS SAVED AS /dev/ttyUSB0 GET THE ADAPTER'S PERMANENT NAME (issue 565), from the
  ports connected now. The number changed; the caller saves. *)
function KeepPermanentPortNames(const aStore: TRadioConfigStore;
                                const aKeyers: TKeyerConfigStore;
                                const aPorts: TComPortInfoArray): integer;

(* WHAT IS ON THE AIR.  Written by ApplyRadioToSlot -- see the note there --
  and read by the settings screen to decide whether saving an edit has to be
  followed by a re-apply. *)
function AppliedRadios: TAppliedRadioSnapshot;

{ True if the store's definition of a radio the ACTIVE profile has in a slot
  differs from the one last applied to that slot -- i.e. the operator has
  edited a radio that is currently in use.

  aWhich names the radio, for the log line: an operator whose radios were just
  restarted is owed a reason, and "which one" is the whole of it.

  Answers False when nothing has been applied yet (no profile has gone on the
  air this run), so a station that has never activated anything is never
  restarted by a save.

  aKeyers, when given, adds the keyer DEVICE each slot's CW output names: a
  WinKeyer whose port or settings were edited and saved is a change too, and
  only a re-apply reopens it.  nil skips that question. }
function ActiveRadioSettingsChanged(const aStore: TRadioConfigStore;
                                    out aWhich: string;
                                    const aKeyers: TKeyerConfigStore = nil): boolean;

{ Put the ACTIVE profile's CW Speed Sync flags on the running radios when they
  differ from what was applied.  One flag per slot on the live radio: no radio
  is stopped or reopened, which is why Save can do it for a tick box without
  the restart a full ApplyProfile costs.  Returns True if any slot changed. }
function ApplyActiveSpeedSync(const aStore: TRadioConfigStore): boolean;

{ One config parameter arriving from a MULTI-OP PEER.  Returns True if it was
  accepted, so the caller can tell the operator; False means CFGCA refused it.

  WHY THIS EXISTS.  uNet applied a peer's parameter with a bare CheckCommand and
  then wrote the key to tr4w.ini.  Neither half works for a migrated row:
  CheckCommand is inert for csJSON, so the call returned False, nothing was
  applied, nothing was displayed, and the operator was told nothing -- while the
  station that made the change saw it take effect locally.  Seventeen rows are
  already in that state, the UDP broadcast block among them.

  A PEER IS A TRUSTED SOURCE, exactly as Preferences is: multi-op parameter sync
  is a feature, and the peer has already validated the value through its own
  CFGCA.  So a migrated row is applied with aApplyJSONOwned and recorded in the
  JSON store, which is where that row's system of record now is; an
  un-migrated row keeps the ini write it always had.

  It loads and saves the store per call.  That is heavy, and it is fine: these
  arrive when a human changes a setting, not per QSO.  Holding a long-lived
  store instead would mean two writers to one file -- this path and Preferences,
  which loads its own working copy -- and a peer's change would be silently
  reverted the next time the operator pressed Save. }
function ApplyPeerCommand(const aCommand, aValue: string): boolean;

// The contest last opened -- its SQLite .db, which New Contest's "Last
// Contest" button reopens (a .cfg until a contest became its database) --
// read from and written to the `general` section of settings\tr4w.json.
//
// NOT a setting: it is bookkeeping, it is not registered, and it does not
// appear in Preferences or in the search index (NY4I, 2026-08-16). It lives
// here rather than in tr4w.ini because that ini write was the only thing
// recreating the file on a station whose settings had all moved to JSON.
//
// GetLatestConfigFile returns '' when there is no store yet, which the caller
// must treat as "no previous contest" rather than as an error -- it is the
// ordinary first-run state.
function  GetLatestConfigFile: string;
procedure SetLatestConfigFile(const aFileName: string);

(* WHAT TR4W OFFERS ONCE PER INSTALLATION and never again, whatever the answer:
  setting MY GRID, and downloading the POTA park list (issue 400). Kept in the
  settings file, which each call reads for itself: New Contest asks before the
  settings are loaded. *)
type
   TOneTimeOffer = (otoMyGrid, otoParkList);

function  OneTimeOfferShown(aOffer: TOneTimeOffer): boolean;
procedure MarkOneTimeOfferShown(aOffer: TOneTimeOffer);

// Has TR4W already offered to set MY GRID?  Asked once per installation rather
// than once per start -- see the store's GridPromptShown.
function  GridPromptAlreadyShown: boolean;
procedure MarkGridPromptShown;

(* ~~ApplyStoredCommand~~ -- DELETED 2026-09-19 with its only caller.

  It applied ONE named command out of the legacy `commands` bucket, for the
  handful of settings a headless /EXPORT needs. Its one caller was COMPUTER ID,
  and that was the precedence defect in miniature: a name the settings object
  owns, read from the second home, applied after the settings section had
  loaded. LoadSettingsForStartup imports the bucket itself now, so there is
  nothing for a per-command reader to do. *)

// UI-free description of the port collisions a profile WOULD cause, '' when
// clean.  Advisory: unlike TRadioConfigStore.Validate, this also covers the
// keyer lines and CAT-versus-keyer sharing, which are warnings rather than
// certain failures.  aKeyers, when given, adds the WinKeyer the profile's CW
// output names: it owns its port outright, so it collides with ANY radio's CAT
// port, and with the keyer port of a slot that does not use a keyer device.
function DescribePortConflicts(const aStore: TRadioConfigStore;
                               const aProfile: TStationProfile;
                               const aKeyers: TKeyerConfigStore = nil): string;

(* WHAT ELSE IN THE LIBRARIES IS SET TO aPort, as a port list says it, '' when
  nothing is: the keyers but aExceptKeyerId, the radios' CAT and keyer ports,
  the rotators. *)
function DescribePortUsers(const aStore: TRadioConfigStore;
                           const aKeyers: TKeyerConfigStore;
                           const aPort, aExceptKeyerId: string): string;

(* WHY aProfile CANNOT BE KEYED AS IT SAYS, '' when it can: TR4W drives one
  WinKeyer, and a second one was dropped with only a line in the log. *)
function DescribeTwoWinKeyers(const aKeyers: TKeyerConfigStore;
                              const aProfile: TStationProfile): string;

implementation

uses
   uBandFrequency, // DefaultFreqMemory -- the band plan's defaults
   uPortAddress,   // SerialTokenFor / SerialDeviceName -- the port-naming rules
   // Windows, not Winapi.Windows: the rest of the tree spells it the short way
   // and qualifies calls as Windows.<fn>, which only resolves if the unit is
   // named that way here too.
   Classes,   (* TStringList -- ReadSectionValues fills one; see the band plan seed *)
   LCLType,   (* MAXWORD -- the only other thing Windows was here for *)
   StrUtils,   // StartsText -- KeySuffix
   TF,         (* GetValueFromArray / UNKNOWNTYPE -- the same token lookup
                 CheckCommand used, so the spelling tables stay single *)
   Tree,       (* PortTypeSA -- the port spellings, where they have always
                 lived; the applier reads the same table the row did.
                 tr4w_RTSDTRTypeSA comes from LOGRADIO, already listed below *)
   VC,
   uFunctionKeyColors,   (* the function keys' two rows of the colors section *)
   uCFG,
   uCAT,
   uRadioRegistry,
   uKeyerConfigApply,   // resolve a named keyer device and configure it
   uAppStrings,
   uTR4WConfigFile,     // LoadConfig -- both libraries live in the one file
   uTCIServer,          // TCI_SERVER_DEFAULT_PORT -- the clash check
   uSettingsModel,      // Settings.OwnsCommand -- a setting that left CFGCA
   uUDPBroadcastConfig, // round-tripped by ApplyPeerCommand so its section survives
   LOGRADIO,
   LOGK1EA,    // ActiveRadio
   uRotatorControl,   // ConfigureRotators -- the rotator library goes live here
   uCWKeyerBase,   // KeyerSelectionIsProfileDriven
   uWinKey,        // wkStop / wkStart -- a profile apply reopens the WinKeyer
   LogCW,
   LOGWIND,
   uBandLookup,   // CalculateBandMode -- the extracted, unit-tested copy, not tree.pas
   MainUnit, uAppLogger,   // logger, RefreshRadioWindowCaptions
   uRadioPolling;   // ClearRadioPanel -- an emptied slot must stop showing a frequency

function ResolveTypeRendering(const aRegistryId: string): TRadioTypeRendering;
var
   model: InterfacedRadioType;
begin
   // ModelForId answers NoInterfacedRadio for a string-id (factory) radio,
   // which is exactly the test the legacy dialog makes before deciding between
   // TYPE and FACTORY ID.  Same rule, one layer up.
   model := ModelForId(aRegistryId);

   Result.IsFactoryRadio := (model = NoInterfacedRadio);
   if Result.IsFactoryRadio then
      begin
      Result.LegacyTypeName := '';
      end
   else
      begin
      Result.LegacyTypeName := RadioTypeToken(model);
      end;

   // The model's own defaults, for every field the operator left blank.  The
   // renderer cannot look these up -- it has no registry, deliberately -- and
   // it must not render a blank number, because CFGCA reads a blank numeric as
   // "never set" and keeps the PREVIOUS radio's value.
   Result.DefaultBaudRate := 0;
   Result.DefaultTCPPort  := 0;
   // ASKED BY ID, so a string-id radio (no enum member) gets its registered
   // rig_model too; through ModelForId it rendered 0.
   Result.DefaultHamLibID := 0;
   if aRegistryId <> '' then
      begin
      Result.DefaultBaudRate := SerialParamsForId(aRegistryId).baud;
      Result.DefaultTCPPort  := RegisteredNetworkPortId(aRegistryId);
      Result.DefaultHamLibID := RegisteredHamLibIDId(aRegistryId);
      end;

   Result.DefaultCIVAddress := 0;
   if model <> NoInterfacedRadio then
      begin
      Result.DefaultCIVAddress := RegisteredCIVAddress(model);
      end;
end;

// ---------------------------------------------------------------------------
// Logging settings, from the store into the globals the program actually reads.
//
// ONE TRANSLATION SITE FOR THE LEVEL, and this is the shape Set 2 of the ini
// retirement will need for its twelve ckList rows.  The store keeps the
// SPELLING ('DEBUG'); tLogLevels is a Pascal enum; somewhere the two must meet,
// and the whole point is that it happens exactly once.  tLogLevelsSA is the
// same table CFGCA matched against, so the vocabularies cannot drift -- reading
// the spellings from the array rather than retyping them here is what
// guarantees that.  An unrecognised spelling keeps the current level rather
// than silently selecting llNone, because a typo in a settings file must not
// turn logging off at the moment someone is trying to diagnose something.
//
// UpdateDebugLogLevel IS NOT OPTIONAL.  The ini row carries crP:13, which is
// CommandsProcArray[13] = @UpdateDebugLogLevel, and that hook exists so a level
// changed in the UI takes effect IMMEDIATELY (NY4I).  csJSON makes CheckCommand
// inert, so nothing else will call it: assigning logLevels without this would
// store the new level correctly, show it correctly, and leave the running
// logger exactly as it was.
{ ONE-TIME MIGRATION for a command whose row has just become csJSON.

  THE STEP THAT IS EASY TO FORGET, and it loses operator settings when it is.
  A csJSON row is inert to the ini loader. So on the first run after a row
  graduates, the value the operator set months ago is sitting in tr4w.ini,
  nothing reads it, and the setting silently reverts to its compiled default.
  For CW SPEED INCREMENT that is 2 becoming 3; for something like TWO RADIO MODE
  it would be a station behaving differently mid-contest.

  So each migrated command is copied ini -> store ONCE, and only when the store
  has no value of its own. After Preferences saves, the store answers and the
  ini is never consulted for that key again -- which matters, because otherwise
  a value deliberately CHANGED later could be resurrected by the stale ini line
  still sitting in the file.

  AN EXPLICIT LIST, not "every csJSON row". Deriving it would be tidier and is
  wrong: the RADIO rows are csJSON too, their ini keys are known to be stale
  duplicates, and seeding those into Commands would let ApplyStoredCommands
  apply them over the top of the active profile. Every entry here is added in
  the same commit that flips its row.

  The ini keys are left in place: inert, harmless, and a fallback for anyone who
  rolls back to a previous build. }
const
   (* SEVEN LEFT AT M10 S2 (2026-10-14) -- QSO POINT METHOD, EXCHANGE
     RECEIVED, INITIAL EXCHANGE and the four multipliers, now in
     uCFG.RETIRED_COMMANDS. Seeding a retired name would put a value into the
     bucket that nothing applies. COUNTRY INFORMATION FILE and SHOW ALL
     SERIAL PORTS left on 2026-11-21 for the same reason, and so did the six
     parallel-port names NY4I confirmed retired that day: LPT1/2/3 BASE
     ADDRESS, RELAY CONTROL PORT, STEREO CONTROL PORT and USE CONTROL
     PORT. ROW COUNT left later the same day, when it was retired, and so
     did WINDOW SIZE (plan stage e6). PADDLE PORT left on 2026-11-26, when it
     joined the retired list. *)
   MIGRATED_COMMANDS: array[0..227] of string =
   (
      'BAND MAP CUTOFF FREQUENCY',
      'FREQUENCY MEMORY',
      'CONTEST NAME',
      'CONTEST',
      'QUICK QSL CW MESSAGE',
      'QUICK QSL CW MESSAGE1',
      'QUICK QSL MESSAGE 1',
      'QUICK QSL MESSAGE 2',
      'QUICK QSL SSB MESSAGE',
      'BAND MAP SPLIT MODE',
      'CATEGORY-ASSISTED',
      'CATEGORY-BAND',
      'CATEGORY-MODE',
      'CATEGORY-OPERATOR',
      'CATEGORY-POWER',
      'CATEGORY-TRANSMITTER',
      'CATEGORY-OVERLAY',
      'DISTANCE MODE',
      'DUPE CHECK SOUND',
      'HOUR DISPLAY',
      'INITIAL EXCHANGE CURSOR POS',
      'MODE',
      'MP3 RECORDER DURATION',
      'POSSIBLE CALL MODE',
      'QSL MODE',
      'RATE DISPLAY',
      'REMAINING MULT DISPLAY MODE',
      'TEN MINUTE RULE',
      'USER INFO SHOWN',
      'CW SPEED INCREMENT',          // 2026-08-14
      'HAMSCORE ENABLE',             // 2026-08-14
      'HAMSCORE URL',
      'HAMSCORE USERNAME',
      'HAMSCORE PASSWORD',
      'HAMSCORE SEND CONTACT INFO',
      'ALT-D BUFFER ENABLE',
      'ALT-D CQ ENABLE',
      'ALWAYS CALL BLIND CQ',
      'SKIP ACTIVE BAND',
      'CW SPEED FROM DATABASE',
      'KEYPAD CW MEMORIES',
      'SAY HI ENABLE',
      'SAY HI RATE CUTOFF',
      'LEADING ZERO CHARACTER',
      'DIT DAH RATIO',
      'SCORE POSTING URL',
      'SCORE READING URL',
      'CONNECTION AT STARTUP',
      'CW ENABLE',
      'CW TONE',
      'FARNSWORTH ENABLE',
      'FARNSWORTH SPEED',
      'WEIGHT',
      'TWO RADIO MODE',
      'LEADING ZEROS',

      // The csOwned batch, 2026-08-14: already written to JSON by the
      // hand-wired Preferences panels, but their rows still round-tripped the
      // ini until now.
      'BACKUP LOG FILE NAME',
      'BACKUP LOG FREQUENCY',
      'BAND MAP DECAY TIME',
      'BAND MAP DISPLAY LIMIT',
      'BAND MAP GUARD BAND',
      'COMPUTER ID',
      'EXTERNAL LOGGER',
      'EXTERNAL LOGGER ADDRESS',
      'EXTERNAL LOGGER PORT',
      'FONT SIZE',
      'MAIN FONT',
      'MMTTY ENGINE',
      'SCP COUNTRY STRING',
      'SCP MINIMUM LETTERS',
      'SERVER ADDRESS',
      'SERVER PASSWORD',
      'SERVER PORT',
      'TELNET SERVER',
      'WSJT-X BROADCAST PORT',
      'WSJT-X MULTICAST GROUP',

      // The rest of the parallel-port wiring, 2026-08-14. These were the
      // last radio-scoped strays; NY4I placed them on Hardware rather than
      // the radio form because they describe the STATION's cabling, not the
      // radio -- see the note in uRadioConfigLegacyMap.
      'RADIO ONE BAND OUTPUT PORT',
      'RADIO TWO BAND OUTPUT PORT',

      // CW keying, paddle and PTT, 2026-08-14.
      'ALL CW MESSAGES CHAINABLE',
      'TUNE WITH DITS',
      'SEND COMPLETE FOUR LETTER CALL',
      'PADDLE SPEED',
      'PADDLE MONITOR TONE',
      'SWAP PADDLES',
      'PADDLE PTT HOLD COUNT',
      'PTT ENABLE',
      'PTT TURN ON DELAY',
      'NO POLL DURING PTT',

      // Two radio and multi-op, 2026-08-15.
      'IN BAND LOCKOUT',
      'QSY INACTIVE RADIO',
      'SWAP RADIO RELAY SENSE',
      'WAIT FOR STRENGTH',
      'MULTI MULTS ONLY',
      'INTERCOM FILE ENABLE',

      // Operating and PTT, 2026-08-15.
      'PTT VIA COMMANDS',
      'PTT LOCKOUT',
      'AUTO CALL TERMINATE',
      'AUTO RETURN TO CQ MODE',
      'ESCAPE EXITS SEARCH AND POUNCE',
      'LEAVE CURSOR IN CALL WINDOW',
      'LOG WITH SINGLE ENTER',
      'SPACE BAR DUPE CHECK ENABLE',
      'CONFIRM EDIT CHANGES',
      'AUTO QSO NUMBER DECREMENT',

      // SCP, band map and log files, 2026-08-15.
      'POSSIBLE CALLS',
      'NAME FLAG ENABLE',
      'CALL WINDOW SHOW ALL SPOTS',
      'SWAP PACKET SPOT RADIOS',
      'CHECK LOG FILE SIZE',
      'UNKNOWN COUNTRY FILE ENABLE',
      'UPDATE RESTART FILE ENABLE',

      // The F-key button captions, 2026-08-15.
      'INCLUDE F-KEY NUMBER',

      // The old Appearance menu, 2026-08-15.
      'NO BORDER',
      'NO CAPTION',
      'NO COLUMN HEADER',
      'SHOW GRIDLINES',

      // Audio -- MP3 and DVK, 2026-08-15.
      'MP3 RECORDER ENABLE',
      'MP3 PATH',
      'MP3 PLAYER',
      'DVK ENABLE',
      'DVK LOCALIZED MESSAGES ENABLE',
      'DVK PATH',
      'DVK RECORDER',
      'USE RECORDED SIGNS',

      // Contest-set band enables, 2026-08-16.  Seeded like any other migrated
      // row: the value an operator had in tr4w.ini must survive the flip, and
      // a csJSON row is inert to the ini loader, so without this entry the
      // setting silently reverts to its compiled default on the first run.
      //
      // FCONTEST still assigns these when a contest is selected -- that is the
      // intended behaviour, not a competing owner, and it is why the plan calls
      // for the Bands panel to say the value came from the contest.
      'HF BAND ENABLE',
      'WARC BAND ENABLE',
      'VHF BAND ENABLE',
      // Migrated 2026-08-21.
      'AUTO-CQ DELAY TIME',
      'BEEP EVERY 10 QSOS',
      'CONTEST TITLE',
      'COUNT DOMESTIC COUNTRIES',
      'CUSTOM INITIAL EXCHANGE STRING',
      'EXCHANGE MEMORY ENABLE',
      'GRID MAP CENTER',
      'INITIAL EXCHANGE OVERWRITE',
      'LITERAL DOMESTIC QTH',
      'LOG RS SENT',
      'LOG RST SENT',
      'LOOK FOR RST SENT',
      'MESSAGE ENABLE',
      'MINITOUR DURATION',
      'MULT BY BAND',
      'MULT BY MODE',
      'MULT SHEET AUTO RESET',
      'MULTIPLE BANDS',
      'MULTIPLE MODES',
      // Migrated 2026-08-21.
      'QSO BY BAND',
      'QSO BY MODE',
      'QSO NUMBER BY BAND',
      'QSO POINTS DOMESTIC CW',
      'QSO POINTS DOMESTIC PHONE',
      'QSO POINTS DX CW',
      'QSO POINTS DX PHONE',
      'QTC ENABLE',
      'QTC EXTRA SPACE',
      'QTC MINUTES',
      'QTC QRS',
      'QUICK QSL KEY 1',
      'QUICK QSL KEY 2',
      'R150S MODE',
      'RANDOM CQ MODE',
      'REVERSE INITIAL EX',
      'RFOBL MODE',
      'SHOW DOMESTIC MULTIPLIER NAME',
      'SPRINT QSY RULE',
      // Migrated 2026-08-21.
      'ASK FOR FREQUENCIES',
      'AUTO DISPLAY DUPE QSO',
      'AUTO DUPE ENABLE CQ',
      'AUTO DUPE ENABLE S AND P',
      'AUTO S&P ENABLE',
      'AUTO S&P ENABLE SENSITIVITY',
      'AUTO TIME INCREMENT',
      'CUSTOM USER STRING',
      'DE ENABLE',
      'DIGITAL MODE ENABLE',
      'DUPE SHEET AUTO RESET',
      'FREQUENCY MEMORY ENABLE',
      'FREQUENCY POLL RATE',
      'IE SWITCH',
      'INCREMENT TIME ENABLE',
      'LOG FREQUENCY ENABLE',
      'LOG SUB TITLE',
      'MAIN CALLSIGN',
      'POSSIBLE CALL ACCEPT KEY',
      'POSSIBLE CALL LEFT KEY',
      // Migrated 2026-08-21.
      'POSSIBLE CALL RIGHT KEY',
      'QSX ENABLE',
      'QZB RANDOM OFFSET ENABLE',
      'RADIUS OF EARTH',
      'SHIFT KEY ENABLE',
      'STATIONS CALLSIGNS MASK',
      'WAKE UP TIME OUT',
      'CODE SPEED',
      'QUESTION MARK CHAR',
      'SHORT 0',
      'SHORT 1',
      'SHORT 2',
      'SHORT 9',
      'SHORT INTEGERS',
      'SLASH MARK CHAR',
      'TUNE ALT-D ENABLE',
      'BEEP ENABLE',
      'COLUMN AUTOSIZE',
      'COMPLETE CALLSIGN MASK',
      'CONTACTS PER PAGE',
      // Migrated 2026-08-21.
      'INSERT MODE',
      'SHOW FREQUENCY IN LOG',
      'SHOW TYPED CALLSIGN',
      'STEREO PIN HIGH',
      'ALLOW AUTO UPDATE',
      'CALLSIGN UPDATE ENABLE',
      'CTY UPDATE CHECK ON STARTUP',
      'DOMESTIC FILENAME',
      'MISSINGCALLSIGNS FILE ENABLE',
      'UNKNOWN COUNTRY FILE NAME',
      'BAND MAP ITEM HEIGHT',
      'BAND MAP ITEM WIDTH',
      'BAND MAP SIZE',
      'COMPUTER NAME',
      'NET STATUS UPDATE INTERVAL',
      // Migrated 2026-08-21.
      'HAND LOG MODE',
      'NO LOG',
      'BROADCAST ALL PACKET DATA',
      'INITIAL EXCHANGE FILENAME',
      // Migrated 2026-08-21.
      'AUTO QSL INTERVAL',
      'MULT REPORT MINIMUM BANDS',
      'AUTO SEND CHARACTER COUNT',
      'MP3 RECORDER BITRATE',
      // Migrated 2026-08-21.
      'START SENDING NOW KEY'
   );

procedure SeedMigratedCommandsFromIni(const aStore: TRadioConfigStore);
var
   ini: TIniFile;
   i: integer;
   value: string;
   carried: integer;
begin
   carried := 0;
   if aStore = nil then
      begin
      Exit;
      end;

   ini := TIniFile.Create(SettingsDirectory + 'tr4w.ini');
   try
      for i := Low(MIGRATED_COMMANDS) to High(MIGRATED_COMMANDS) do
         begin
         // Already in the store means Preferences has saved it at least once;
         // the ini is history from that point on.
         if aStore.CommandValue(MIGRATED_COMMANDS[i], '') <> '' then
            begin
            Continue;
            end;

         value := ini.ReadString(_COMMANDS, MIGRATED_COMMANDS[i], '');
         if value = '' then
            begin
            Continue;
            end;

         // A PASSWORD IN THE INI IS NOT TRUSTWORTHY AS A PASSWORD.  Ctrl-J
         // displays ctPassword rows as a fixed '********' mask, and although
         // uOption:761 now refuses to write the mask back, an existing file can
         // already contain it -- NY4I's does, for HAMSCORE PASSWORD.  Carrying
         // that across would set the operator's password to the literal mask
         // and produce an authentication failure that looks like a server
         // problem.  There is no way to tell a masked value from a real one, so
         // the row is skipped and the operator is told to type it once.
         (* THE SETTINGS OBJECT ANSWERS THIS NOW, by the property's TYPE
           (TSecretText) rather than by a row's crType. Same question, and it
           is the only thing left that can answer it. *)
         if Settings.CommandIsSecret(MIGRATED_COMMANDS[i]) then
            begin
            logger.Warn('[SeedMigratedCommands] %s not carried over from tr4w.ini ' +
                        '-- passwords there may be a display mask.  Re-enter it in Preferences.',
                        [MIGRATED_COMMANDS[i]]);
            Continue;
            end;

         aStore.SetCommand(MIGRATED_COMMANDS[i], value);
         Inc(carried);
         logger.Info('[Convert] %s = %s carried over from tr4w.ini',
                     [MIGRATED_COMMANDS[i], value]);
         end;
   finally
      ini.Free;
   end;

   (* A TOTAL, because the per-value lines above are only readable if you know
     how many to expect -- and because ZERO is the interesting answer. It means
     either there was nothing to convert, or the store already had everything,
     and the next line says which. *)
   if carried > 0 then
      begin
      logger.Info('[Convert] %d setting(s) carried over from tr4w.ini', [carried]);
      end
   else
      begin
      logger.Info('[Convert] nothing carried over from tr4w.ini -- either it ' +
                  'holds no migrated settings, or the store already has them');
      end;

   // DELIBERATELY NOT SAVED HERE, matching SeedLoggingFromIni. Writing
   // settings\tr4w.json during startup would mean the first run after an
   // upgrade rewrites the operator's configuration file before they have asked
   // for anything -- on a directory that may not even be writable. Until
   // Preferences saves, the ini stays the source and the carry-over simply
   // happens again next start: same key, same value, idempotent, and nothing
   // else writes that ini key now that the row is csJSON.
end;

procedure SeedLoggingFromIni(const aStore: TRadioConfigStore);
var
   ini: TIniFile;
begin
   // ONE-TIME MIGRATION, tr4w.ini -> the store's logging section.
   //
   // These five settings lived in tr4w.ini until their rows became csJSON,
   // which makes CheckCommand inert for them.  So on the first run after the
   // upgrade NOTHING would apply them and an operator with
   // DEBUG LOG LEVEL = DEBUG would silently drop to INFO -- precisely when
   // they were trying to diagnose something.
   //
   // Runs only when the JSON had no logging section at all.  Once Preferences
   // saves, the section exists and the ini is never consulted again, so a value
   // deliberately turned off later cannot be resurrected by a stale ini line.
   // The ini keys are left in place: harmless, inert, and a fallback if someone
   // rolls back to the previous build.
   if (aStore = nil) or aStore.HasLoggingSection then
      begin
      Exit;
      end;

   ini := TIniFile.Create(SettingsDirectory + 'tr4w.ini');
   try
      // Defaults are the store's OWN current values, so a key missing from the
      // ini leaves the default alone rather than forcing it to False.
      aStore.LogLevelName    := ini.ReadString(_COMMANDS, 'DEBUG LOG LEVEL',
                                               aStore.LogLevelName);
      aStore.HamLibDebug     := ini.ReadBool(_COMMANDS, 'HAMLIB DEBUG',
                                             aStore.HamLibDebug);
      aStore.HamLibAsyncOnly := ini.ReadBool(_COMMANDS, 'HAMLIB ASYNC ONLY',
                                             aStore.HamLibAsyncOnly);
      aStore.HamLibTrace     := ini.ReadBool(_COMMANDS, 'HAMLIB TRACE',
                                             aStore.HamLibTrace);
      aStore.TelnetDebug     := ini.ReadBool(_COMMANDS, 'TELNET DEBUG',
                                             aStore.TelnetDebug);
      logger.Info('[SeedLoggingFromIni] logging settings migrated from tr4w.ini (level %s)',
                  [aStore.LogLevelName]);
   finally
      ini.Free;
   end;
end;


procedure ApplyStoredCommands(const aStore: TRadioConfigStore);
var
   i: integer;
   name, value: string;
begin
   // EVERY RETIRED ROW, APPLIED THROUGH CFGCA.
   //
   // csJSON makes CheckCommand inert for the INI LOADER, which is the whole
   // point -- a stale ini must not override the store.  Here we are the
   // trusted caller, so aApplyJSONOwned is True and the row behaves normally:
   // right typed global, crMin/crMax enforced, crA hook run.  Assigning the
   // globals directly instead would skip all three, and for MY CALL,
   // MY CONTINENT, MY COUNTRY and MY ZONE the hook is where dependent state
   // gets derived.
   if aStore = nil then
      begin
      Exit;
      end;

   for i := 0 to aStore.Commands.Count - 1 do
      begin
      name  := aStore.Commands.Names[i];
      value := aStore.Commands.ValueFromIndex[i];
      if name = '' then
         begin
         Continue;
         end;

      // THE LOADED CONTEST WINS OVER THE STATION DEFAULT.
      //
      // A contest .cfg that names a migrated setting has already applied it (see
      // LogCfg), and applying the stored value here would immediately undo it --
      // silently, because this runs after every config file. LEADING ZEROS is the
      // case that forced this: six real contest configs set it, and a
      // serial-number contest asking for leading zeros must not be overruled by
      // a station preference.
      //
      // The stored value is untouched and returns as soon as a contest that does
      // not claim it is loaded.
      if CommandCameFromContestCFG(name) then
         begin
         logger.Info('[ApplyStoredCommands] %s left to the contest .cfg -- stored value not applied', [name]);
         Continue;
         end;

      (* THE SETTINGS OBJECT OWNS THIS NAME, SO THIS COPY IS NOT THE HOME.
        2026-09-19.

        THE DEFECT: this loop runs AFTER LoadSettingsForStartup, so a stale
        entry here overwrote the settings section on every start -- the second
        home winning simply by being applied last. It is why clearing COMPUTER
        ID did not survive a restart: Preferences deleted the bucket entry, the
        settings section still held the old letter, and nothing overrode it.

        THE VALUE IS NOT LOST. LoadSettingsForStartup imports the bucket onto
        the properties BEFORE the settings section is de-streamed, and
        CollapseLegacySettingHomes then deletes what it consumed. So on a
        collapsed station this test never matches; it is here for a file
        written by an older build, a rollback, or a peer that still sends one.

        A CONTEST-SCOPED NAME IS STILL APPLIED. ToJSON excludes it from the
        settings section, so the bucket is the only copy there is until those
        move to the contest database. *)
      if Settings.OwnsCommand(name) and
         (not Settings.CommandIsContestScoped(name)) then
         begin
         logger.Info('[ApplyStoredCommands] %s is a settings-object command -- ' +
                     'the settings section is its home and has already been applied',
                     [name]);
         Continue;
         end;

      (* A CONTEST-SCOPED VALUE HERE IS A STATION DEFAULT, NOT A STATEMENT
        ABOUT THE CONTEST THAT IS OPEN -- 2026-10-01, section 7.8 of
        docs/CONTEST_OWNERSHIP_DESIGN.md.

        WHO WRITES THESE, measured 2026-10-01: the one-time seed from a
        legacy tr4w.ini (SeedMigratedCommandsFromIni), a multi-op peer's
        change (ApplyPeerCommand), and ONE Preferences control -- MY
        CONTINENT on the Station page, which goes through
        ApplyAndStoreCommand. Every other contest-scoped setting in
        Preferences is a TModelSetting, applied by name and captured by the
        log, and writes no bucket entry. None of the three was speaking about
        the contest now open, and this loop applies them to every contest
        the station opens.

        MY CONTINENT IS THE ODD ONE: a STATION fact filed in a contest-scoped
        group. In force every session from here as before, it is no longer
        captured into a NEW log, so a headless /EXPORT of that log derives
        the continent from the callsign instead. Its fix is to move the
        property to the station's group, which is NY4I's call -- see section
        7.8 of the design document.

        SO TWO RULES. A setting the operator HAS stated for this contest --
        the .cfg, the New Contest dialog, the log's own stored statement --
        is not overridden: that is the contest-over-station rule the
        CommandCameFromContestCFG test above already states, extended to
        every way a statement arrives. Applying it last used to undo the
        log's own value on every interactive start.

        And a value applied from here is applied UNSTATED: in force for the
        session, as before, but not captured into the log as though the
        operator had chosen it for this contest. *)
      if Settings.CommandIsContestScoped(name) then
         begin
         if Settings.CommandIsStated(name) then
            begin
            logger.Info('[ApplyStoredCommands] %s is stated for this contest -- ' +
                        'the station''s stored value is not applied', [name]);
            Continue;
            end;
         if not Settings.TrySetUnstated(name, value) then
            begin
            logger.Warn('[ApplyStoredCommands] the settings object refused "%s" = "%s"',
                        [name, value]);
            end;
         Continue;
         end;

      (* The strings as stored -- CheckCommand takes strings (issue 302). *)
      if not CheckCommand(name, value, True) then
         begin
         // Loud: a stored value CFGCA refuses is a setting the operator
         // believes is in force and is not.
         logger.Warn('[ApplyStoredCommands] CFGCA refused "%s" = "%s"', [name, value]);
         end;
      end;
end;

procedure SeedBandPlanFromIni(const aStore: TRadioConfigStore);
var
   buf: array[0..8191] of AnsiChar;
   i, freq, err: integer;
   line, key, value: string;
   ini: TIniFile;
   lines: TStringList;
   band: BandType;
   mode: ModeType;
   vCutoff, vCW, vSSB: array[BandType] of integer;   // v- prefixed: a local named cw would SHADOW the CW member of ModeType
begin
   // ONE-TIME, and only into an empty store.  A station that has already saved
   // a band plan must not have it overwritten by a stale ini.
   if aStore.BandPlanCount > 0 then
      begin
      Exit;
      end;

   (* TIniFile.ReadSectionValues, AND THE OLD REASON NOT TO IS MEASURED FALSE.

     The note above says a TIniFile "collapses duplicates, so it would read one
     of each and silently drop the rest" -- which matters here, because this
     section legitimately carries twelve BAND MAP CUTOFF FREQUENCY lines and up
     to twenty-four FREQUENCY MEMORY ones under the same two key names.

     That is true of DELPHI's TIniFile, which is where this code came from. It
     is NOT true of FPC's: a probe against a fixture with three identical keys
     returned all three, in order, plus the fourth distinct key
     (2026-09-08). So the duplicates survive -- PROVIDED the caller ITERATES
     the returned list, as the loop below does, rather than asking for
     Values['...'], which would still answer with the first.

     That distinction is the whole reason this is safe, so it is written down
     rather than left to be rediscovered by whoever "simplifies" the loop into
     a Values lookup. *)
   lines := TStringList.Create;
   try
      (* BYTES, NOT A STRING: the FCL's IniFiles is compiled with 8-bit strings,
        and TR4W_INI_FILENAME already holds the UTF-8 SetCharBuffer wrote. A
        `string` would widen to UTF-16 and narrow straight back. CharBufferBytes
        hands over those bytes as they are, with no pointer and no conversion. *)
      ini := TIniFile.Create(CharBufferBytes(TR4W_INI_FILENAME));
      try
         ini.ReadSectionValues('BAND PLAN', lines);
      finally
         ini.Free;
      end;

      if lines.Count = 0 then
         begin
         Exit;
         end;

   for band := Low(BandType) to High(BandType) do
      begin
      vCutoff[band] := 0;
      vCW[band]     := 0;
      vSSB[band]    := 0;
      end;

   { One 'key=value' per entry now, in file order, duplicates and all. }
   for i := 0 to lines.Count - 1 do
      begin
      line := lines[i];

      if Pos('=', line) = 0 then
         begin
         Continue;
         end;
      key   := Trim(Copy(line, 1, Pos('=', line) - 1));
      value := Trim(Copy(line, Pos('=', line) + 1, Length(line)));

      // The band is DERIVED from the frequency, exactly as F_FREQUENCY_MEMORY
      // and AddBandMapModeCutoffFrequency do it -- the ini format never stated
      // which band a line was for.
      if SameText(key, 'BAND MAP CUTOFF FREQUENCY') then
         begin
         ValChecked(value, freq, err);
         if err = 0 then
            begin
            CalculateBandMode(freq, band, mode);
            vCutoff[band] := freq;
            end;
         end
      else if SameText(key, 'FREQUENCY MEMORY') then
         begin
         // The 'SSB ' prefix inside the VALUE is what selected phone.
         if Copy(UpperCase(value), 1, 4) = 'SSB ' then
            begin
            ValChecked(Trim(Copy(value, 5, Length(value))), freq, err);
            if err = 0 then
               begin
               CalculateBandMode(freq, band, mode);
               vSSB[band] := freq;
               end;
            end
         else
            begin
            ValChecked(value, freq, err);
            if err = 0 then
               begin
               CalculateBandMode(freq, band, mode);
               vCW[band] := freq;
               end;
            end;
         end;
      end;
   finally
      lines.Free;
   end;

   for band := Low(BandType) to High(BandType) do
      begin
      aStore.SetBandPlan(string(AnsiString(BandStringsArrayWithOutSpaces[band])),
                         vCutoff[band], vCW[band], vSSB[band]);
      end;

   if aStore.BandPlanCount > 0 then
      begin
      logger.Info('[BandPlan] seeded %d band(s) from tr4w.ini', [aStore.BandPlanCount]);
      end;
end;

function PaletteSpellings: TArray<string>;
var
   c: tr4wColors;
begin
   SetLength(Result, Ord(High(tr4wColors)) - Ord(Low(tr4wColors)) + 1);
   for c := Low(tr4wColors) to High(tr4wColors) do
      begin
      Result[Ord(c)] := tr4wColorsSA[c];
      end;
end;

function ColorFromSpelling(const aSpelling: string; out aColor: tr4wColors): boolean;
var
   c: tr4wColors;
begin
   Result := False;
   for c := Low(tr4wColors) to High(tr4wColors) do
      begin
      if SameText(tr4wColorsSA[c], aSpelling) then
         begin
         aColor := c;
         Result := True;
         Exit;
         end;
      end;
end;

procedure SeedElementColorsFromGlobals(const aStore: TRadioConfigStore);
var
   e: TMainWindowElement;
begin
   // ONE-TIME, into an empty store, and FROM THE GLOBALS rather than from the
   // ini -- which is the faithful migration here and was not an option for the
   // band plan.
   //
   // The config loader is SECTION-BLIND: it reads every line of tr4w.ini in
   // order regardless of which [SECTION] it sits under, which is the only
   // reason writing colors into [COLORS] ever worked.  So by the time this
   // runs, whatever the ini said is already in TWindows, and copying it out is
   // exact -- no second parser, and no chance of the two disagreeing.
   if aStore.ColorCount > 0 then
      begin
      Exit;
      end;

   for e := Low(TMainWindowElement) to High(TMainWindowElement) do
      begin
      if TWindows[e].mweName = '' then
         begin
         Continue;
         end;
      aStore.SetElementColors(TWindows[e].mweName,
                              tr4wColorsSA[TWindows[e].mweColor],
                              tr4wColorsSA[TWindows[e].mweBackG]);
      end;

   logger.Info('[Colors] seeded %d element(s) from the loaded configuration',
               [aStore.ColorCount]);
end;

(* One entry of the colors section into aFore and aBack. What it does not say
  stays as it is. An UNRECOGNISED spelling leaves the color alone and says so: a
  hand-edited file with a typo in it should not silently repaint the callsign
  window black. *)
procedure TakeStoredColors(const aStore: TRadioConfigStore; const aName: string;
                           var aFore, aBack: tr4wColors);
var
   entry: TElementColors;
   col: tr4wColors;
begin
   entry := aStore.FindElementColors(aName);
   if entry = nil then
      begin
      Exit;
      end;

   if entry.Foreground <> '' then
      begin
      if ColorFromSpelling(entry.Foreground, col) then
         begin
         aFore := col;
         end
      else
         begin
         logger.Warn('[Colors] %s: "%s" is not a color this build knows',
                     [entry.Element, entry.Foreground]);
         end;
      end;

   if entry.Background <> '' then
      begin
      if ColorFromSpelling(entry.Background, col) then
         begin
         aBack := col;
         end
      else
         begin
         logger.Warn('[Colors] %s background: "%s" is not a color this build knows',
                     [entry.Element, entry.Background]);
         end;
      end;
end;

procedure ApplyElementColors(const aStore: TRadioConfigStore);
var
   e: TMainWindowElement;
   g: TFunctionKeyGroup;
begin
   SeedElementColorsFromGlobals(aStore);

   for e := Low(TMainWindowElement) to High(TMainWindowElement) do
      begin
      if TWindows[e].mweName = '' then
         begin
         Continue;
         end;

      TakeStoredColors(aStore, TWindows[e].mweName, TWindows[e].mweColor,
                       TWindows[e].mweBackG);
      end;

   (* The function keys: a window of their own, kept in the same section. A file
     from before they were there says nothing, and they stay as they are. *)
   for g := Low(TFunctionKeyGroup) to High(TFunctionKeyGroup) do
      begin
      TakeStoredColors(aStore, FUNCTION_KEY_COLOR_NAMES[g], FunctionKeyColors[g].Fore,
                       FunctionKeyColors[g].Back);
      end;

   // ON SCREEN NOW, not at the next start.  Assigning TWindows changes what the
   // next paint WOULD use; a list view has already been handed its colours and
   // never asks again.  RefreshMainWindowColors does both halves and is a no-op
   // before the main window exists, which is the case at startup.
   RefreshMainWindowColors;
end;

procedure ApplyBandPlan(const aStore: TRadioConfigStore);
var
   band: BandType;
   e: TBandPlanEntry;
   cfgOwnsCutoff, cfgOwnsMemory: boolean;
begin
   SeedBandPlanFromIni(aStore);

   // THE LOADED CONTEST WINS, exactly as it does in ApplyStoredCommands.  A
   // contest .cfg that carries FREQUENCY MEMORY lines has already applied them,
   // and a station-wide band plan must not undo that -- the two rows are csJSON
   // now, and LogCfg applies a csJSON row from the contest .cfg as a trusted
   // caller for precisely this reason.
   cfgOwnsCutoff := CommandCameFromContestCFG('BAND MAP CUTOFF FREQUENCY');
   cfgOwnsMemory := CommandCameFromContestCFG('FREQUENCY MEMORY');

   for band := Low(BandType) to High(BandType) do
      begin
      e := aStore.FindBandPlan(string(AnsiString(BandStringsArrayWithOutSpaces[band])));
      if e = nil then
         begin
         Continue;
         end;

      // A ZERO IS NOT A VALUE.  An absent number leaves that band's compiled
      // default alone, which is what an empty cell in the editor means and what
      // the ini loader did by simply never seeing a line for it.
      if (e.Cutoff <> 0) and (not cfgOwnsCutoff) and
         (band >= Band160) and (band <= Band2) then
         begin
         BandMapModeCutoffFrequency[band] := e.Cutoff;
         end;
      if (e.CW <> 0) and (not cfgOwnsMemory) then
         begin
         DefaultFreqMemory[band, CW] := e.CW;
         end;
      if (e.SSB <> 0) and (not cfgOwnsMemory) then
         begin
         DefaultFreqMemory[band, Phone] := e.SSB;
         end;
      end;
end;

const
   MY_CONTINENT_COMMAND = 'MY CONTINENT';

function ApplyAndStoreCommand(const aStore: TRadioConfigStore;
                              const aCommand, aValue: string): boolean;
var
   before, after: string;
   settingsOwned: boolean;
begin
   (* A COMMAND THE SETTINGS OBJECT OWNS IS PERSISTED TO THE SETTINGS SECTION
     AND NOWHERE ELSE -- 2026-09-19, and this is the half of the fix that stops
     the second home from being created again.

     WHAT IT DID BEFORE: CheckCommand routed the value to the property, and
     then the value was ALSO written into the store's legacy `commands`
     bucket. Two homes, written by one call. Preferences writes COMPUTER ID
     through here, so an id landed in `commands` and never in `settings` --
     and clearing it deleted the bucket entry (TStrings.Values[k] := ''
     removes the entry) while the settings section kept the old letter.

     ApplyPeerCommand has always done it this way for an owned command. This
     makes Preferences and a peer change take the SAME path, which is the
     point: two spellings of one rule are free to disagree.

     A CONTEST-SCOPED COMMAND IS EXCLUDED, and that is not caution. ToJSON
     leaves it out of the settings section by design, so routing it here would
     write it nowhere at all. The bucket stays its home until the contest
     database takes it. *)
   settingsOwned := Settings.OwnsCommand(aCommand) and
                    (not Settings.CommandIsContestScoped(aCommand));
   if settingsOwned and (not Settings.TryGetByCommand(aCommand, before)) then
      begin
      before := '';
      end;

   (* A STATION EDIT OF A SETTING THE OPEN CONTEST HOLDS (NY4I, 2026-11-15,
     decision E): the STATION'S kept value changes and is saved; the value the
     contest is using does not. "Like correcting the zip on the company's
     application template -- it does not change the form already handed to
     the applicant." TrySetStationValue is the same rule TModelSetting uses. *)
   if settingsOwned and Settings.StationValueIsKept(aCommand) then
      begin
      Result := Settings.TrySetStationValue(aCommand, aValue);
      if Result then
         begin
         SaveSettings(TR4WConfigFileName, Settings);
         end
      else if logger <> nil then
         begin
         logger.Warn('[Config] "%s" = "%s" refused by the settings object',
                     [aCommand, Settings.ValueForLog(aCommand, aValue)]);
         end;
      Exit;
      end;

   (* MY CONTINENT IS THE STATION'S, FILED WITH THE CONTEST'S SETTINGS (issue
     604). From here it is the default of every log, as ApplyStoredCommands
     applies it, and never this log's own statement: as one it was written into
     the log. Where the log states its own, only the default changes. *)
   if UnicodeSameText(aCommand, MY_CONTINENT_COMMAND) then
      begin
      Result := True;
      if not Settings.CommandIsStated(aCommand) then
         begin
         Result := Settings.TrySetUnstated(aCommand, aValue);
         end;
      if Result and (aStore <> nil) then
         begin
         aStore.SetCommand(aCommand, aValue);
         end;
      Exit;
      end;

   // APPLY FIRST, RECORD SECOND -- the same order as everywhere else here.
   // CheckCommand is what moves the value into the live globals and runs the
   // hook; the store is only what makes it survive a restart.  Recording a
   // value CFGCA rejected would put it in the file for the next start to
   // stumble over.
   (* ONE CALL, THE STRINGS AS GIVEN (issues 293 and 302). This narrowed the
     command and the value to ShortString, so a value longer than 255
     characters was cut in silence and a registered check judged the cut
     copy. Issue 293 sent an owned, station-scoped value round it; issue 302
     made CheckCommand take strings, so a contest-scoped one (the CATEGORY-*
     values the Cabrillo summary saves) and a command the settings object does
     not own are whole too. settingsOwned decides only where the value is
     KEPT, below. *)
   Result := CheckCommand(aCommand, aValue, True);
   if not Result then
      begin
      Exit;
      end;

   if settingsOwned then
      begin
      (* ONLY WHEN IT ACTUALLY CHANGED. Every caller here is post-load, but
        several apply a value that is already in force -- ApplyActiveCluster
        pushes TELNET SERVER at every start -- and an unconditional save would
        rewrite settings\tr4w.json on a path that changed nothing. *)
      if not Settings.TryGetByCommand(aCommand, after) then
         begin
         after := '';
         end;
      if after <> before then
         begin
         SaveSettings(TR4WConfigFileName, Settings);
         end;
      Exit;
      end;

   if aStore <> nil then
      begin
      aStore.SetCommand(aCommand, aValue);
      end;
end;

function ToggleAndStoreCommand(const aCommand: string): boolean;
var
   current: string;
begin
   Result := False;
   if not Settings.TryGetByCommand(aCommand, current) then
      begin
      Exit;
      end;

   (* A BOOLEAN READS BACK AS EXACTLY 'TRUE' OR 'FALSE' (TryGetByCommand's
     tkBool arm, the BA spellings). Anything else is not a boolean, and
     flipping it would assign a value nobody chose. *)
   if (current <> string(BA[True])) and (current <> string(BA[False])) then
      begin
      Exit;
      end;

   (* A HOTKEY ACTS ON WHAT IS ON SCREEN, AND IS THE STATION'S CHOICE TOO
     (NY4I, 2026-11-15). When the open contest holds this setting, the station
     edit door alone would change only the kept station value and the key would
     appear to do nothing. So the LIVE value is flipped, as everywhere else,
     AND the kept station value becomes the same, and is saved. *)
   if Settings.StationValueIsKept(aCommand) then
      begin
      Result := ApplyToContestHeldSetting(aCommand,
                                          string(BA[current <> string(BA[True])]),
                                          True);
      Exit;
      end;

   Result := ApplyAndStoreCommand(nil, aCommand,
                                  string(BA[current <> string(BA[True])]));
end;

function ApplyToContestHeldSetting(const aCommand, aValue: string;
                                   aStationFollows: boolean): boolean;
begin
   if not aStationFollows then
      begin
      (* THE FILE IS NOT WRITTEN: it holds the kept station value, which this
        does not change, so a save would write the same bytes. *)
      Result := Settings.TrySetByCommand(aCommand, aValue);
      end
   else
      begin
      Result := Settings.TrySetStationValue(aCommand, aValue) and
                Settings.TrySetByCommand(aCommand, aValue);
      if Result then
         begin
         SaveSettings(TR4WConfigFileName, Settings);
         end;
      end;

   if (not Result) and (logger <> nil) then
      begin
      logger.Warn('[Config] "%s" = "%s" refused by the settings object',
                  [aCommand, Settings.ValueForLog(aCommand, aValue)]);
      end;
end;

function StationCommandValue(const aStore: TRadioConfigStore;
                             const aCommand: string): string;
var
   live: string;
begin
   (* THE STATION'S VALUE, not the open contest's (2026-11-15): where the
     contest holds a setting, the kept station value is what the Station page
     and the wizard show and compare against. *)
   if not (Settings.StationValueIsKept(aCommand) and
           Settings.TryGetStationValue(aCommand, live)) then
      begin
      live := CFGCommandValueAsString(aCommand);
      (* The open log's own continent is not the station's (issue 604). *)
      if UnicodeSameText(aCommand, MY_CONTINENT_COMMAND) and
         Settings.CommandIsStated(aCommand) then
         begin
         live := ContinentTypeSA[UnknownContinent];
         end;
      end;
   if aStore = nil then
      begin
      Result := live;
      Exit;
      end;
   Result := aStore.CommandValue(aCommand, live);
end;

function OneTimeOfferShown(aOffer: TOneTimeOffer): boolean;
var
   store: TRadioConfigStore;
   keyers: TKeyerConfigStore;
   udp: TUDPBroadcastConfig;
   loadErr: string;
begin
   Result := False;
   if not FileExists(RadioStoreFileName) then
      begin
      Exit;   // first run: nothing asked yet
      end;

   store  := TRadioConfigStore.Create;
   keyers := TKeyerConfigStore.Create;
   udp    := TUDPBroadcastConfig.Create;
   try
      if LoadConfig(RadioStoreFileName, store, keyers, loadErr, udp) then
         begin
         case aOffer of
            otoMyGrid:
               begin
               Result := store.GridPromptShown;
               end;
            otoParkList:
               begin
               Result := store.ParkListOfferShown;
               end;
         end;
         end;
   finally
      udp.Free;
      keyers.Free;
      store.Free;
   end;
end;

procedure MarkOneTimeOfferShown(aOffer: TOneTimeOffer);
var
   store: TRadioConfigStore;
   keyers: TKeyerConfigStore;
   udp: TUDPBroadcastConfig;
   loadErr: string;
begin
   store  := TRadioConfigStore.Create;
   keyers := TKeyerConfigStore.Create;
   udp    := TUDPBroadcastConfig.Create;
   try
      if FileExists(RadioStoreFileName) then
         begin
         if not LoadConfig(RadioStoreFileName, store, keyers, loadErr, udp) then
            begin
            // REFUSE rather than write over a file we could not read.  The cost
            // is being asked again next start, which is the old behaviour.
            logger.Error('[Startup] not recording an offer already made: %s could not be read (%s)',
                         [RadioStoreFileName, loadErr]);
            Exit;
            end;
         end;

      // Already recorded -- do not rewrite the file every start.
      case aOffer of
         otoMyGrid:
            begin
            if store.GridPromptShown then
               begin
               Exit;
               end;
            store.GridPromptShown := True;
            end;
         otoParkList:
            begin
            if store.ParkListOfferShown then
               begin
               Exit;
               end;
            store.ParkListOfferShown := True;
            end;
      end;
      SaveConfig(RadioStoreFileName, store, keyers, udp);
   finally
      udp.Free;
      keyers.Free;
      store.Free;
   end;
end;

function GridPromptAlreadyShown: boolean;
begin
   Result := OneTimeOfferShown(otoMyGrid);
end;

procedure MarkGridPromptShown;
begin
   MarkOneTimeOfferShown(otoMyGrid);
end;

function GetLatestConfigFile: string;
var
   store: TRadioConfigStore;
   keyers: TKeyerConfigStore;
   udp: TUDPBroadcastConfig;
   loadErr: string;
begin
   Result := '';
   if not FileExists(RadioStoreFileName) then
      begin
      Exit;   // first run: no previous contest, not an error
      end;

   store  := TRadioConfigStore.Create;
   keyers := TKeyerConfigStore.Create;
   udp    := TUDPBroadcastConfig.Create;
   try
      if LoadConfig(RadioStoreFileName, store, keyers, loadErr, udp) then
         begin
         Result := store.LatestConfigFile;
         end
      else
         begin
         logger.Warn('[Startup] cannot read %s for the latest config file: %s',
                     [RadioStoreFileName, loadErr]);
         end;
   finally
      udp.Free;
      keyers.Free;
      store.Free;
   end;
end;

procedure SetLatestConfigFile(const aFileName: string);
var
   store: TRadioConfigStore;
   keyers: TKeyerConfigStore;
   udp: TUDPBroadcastConfig;
   loadErr: string;
begin
   store  := TRadioConfigStore.Create;
   keyers := TKeyerConfigStore.Create;
   udp    := TUDPBroadcastConfig.Create;
   try
      // ALL THREE LIBRARIES ARE LOADED AND SAVED TOGETHER even though only one
      // scalar changes: they share one file, and saving a store that was loaded
      // without the others would silently drop their sections. Same rule as
      // ApplyPeerCommand below.
      if FileExists(RadioStoreFileName) then
         begin
         if not LoadConfig(RadioStoreFileName, store, keyers, loadErr, udp) then
            begin
            // REFUSE rather than write over a file we could not read.
            logger.Error('[Startup] not recording the latest config file: %s could not be read (%s)',
                         [RadioStoreFileName, loadErr]);
            Exit;
            end;
         end;

      if SameText(store.LatestConfigFile, aFileName) then
         begin
         Exit;   // unchanged -- do not rewrite the file on every start
         end;

      store.LatestConfigFile := aFileName;
      SaveConfig(RadioStoreFileName, store, keyers, udp);
   finally
      udp.Free;
      keyers.Free;
      store.Free;
   end;
end;

function ApplyPeerCommand(const aCommand, aValue: string): boolean;
var
   store: TRadioConfigStore;
   keyers: TKeyerConfigStore;
   udp: TUDPBroadcastConfig;
   loadErr: string;
   ini: TIniFile;
begin
   Result := False;

   (* A PEER'S VALUE IS NEVER ECHOED BACK (issue 315). Preferences notes a
     shared command it is changing and sends it at its save; a peer's value
     for the same command arriving in between replaces that edit here, so the
     note goes and nothing is sent for it. This routine itself never notes. *)
   ForgetSharedPreferenceChange(aCommand);

   (*
     A CREDENTIAL IS NEVER TAKEN FROM A PEER, and this is first because it
     has to refuse before anything else has a chance to apply it.

     NY4I chose this over keeping today's behaviour, 2026-09-12. The server
     password was flagged to sync, so it crossed the network in the clear and
     one position could overwrite another's stored credential. Each position
     holds its own now, entered once.

     ACCEPTED AND IGNORED, NOT REPORTED AS A FAILURE: a peer running an older
     build will go on sending it, and turning that into an error on every
     sync would train an operator to ignore the log. Said once, at info, and
     dropped.

     THE VALUE IS NOT LOGGED. It arrived in the clear; that is a reason to
     not write it down again, not a reason to stop caring.
   *)
   if Settings.CommandIsSecret(aCommand) then
      begin
      if logger <> nil then
         begin
         logger.Info('[ApplyPeerCommand] "%s" is a credential and is not '
                     + 'accepted from another position -- enter it on this '
                     + 'one.', [aCommand]);
         end;
      Result := True;
      Exit;
      end;

   (* A WITHDRAWN COMMAND FROM AN OLDER PEER -- accepted and ignored, M10 S2
     (2026-10-14).

     The seven contest-rule settings retired then (QSO POINT METHOD,
     EXCHANGE RECEIVED, INITIAL EXCHANGE, the four multipliers) were all in
     SHARED_WITH_PEERS, so a position running an older build goes on sending
     them. Without this arm such a name fell to the un-migrated branch below:
     CheckCommand accepted it as withdrawn, and the branch then warned
     "applied but not persisted" on every sync -- a warning about a value
     that was never applied. CheckCommand is still the one place that
     reports a withdrawn name, once per name per session; nothing is stored. *)
   if CommandIsRetired(aCommand) then
      begin
      Result := CheckCommand(aCommand, aValue, True);
      Exit;
      end;

   (* A SETTING THAT HAS LEFT CFGCA, FIRST.

     It has to be first, and it has to exist at all, because a peer's change
     arrives as COMMAND TEXT and there is no row left to route it.  Without
     this arm the command would fall through to the un-migrated branch below,
     find no row, and be reported as "applied but not persisted" -- or worse,
     apply nothing while the station that made the change saw it take effect.
     That is precisely the failure uNet already had for seventeen rows.

     The settings object answers by name because its command names are derived
     from its property paths, so this arm needs no edit as more settings move.

     PERSISTED IMMEDIATELY, like the migrated branch below: startup reads the
     section, so a peer change left only in memory would be gone on restart --
     which is the failure this whole routine exists to remove.

     THE PERSISTING IS ApplyAndStoreCommand'S NOW -- 2026-09-19. It grew the
     same arm for Preferences, so the two had the same rule written twice and
     were free to drift; this is the copy that was deleted. It goes through
     CheckCommand rather than TrySetByCommand, which is the same route for an
     owned command and keeps the refusal reporting in one place. *)
   if Settings.OwnsCommand(aCommand) and
      (not Settings.CommandIsContestScoped(aCommand)) then
      begin
      (* A SETTING THE OPEN CONTEST HOLDS is the contest's to change, and a
        peer's edit of it changes it here LIVE and leaves the station's kept
        value alone (review H3, 2026-11-16). It used to take the Preferences
        door, which changed only the kept station value: the peer's change
        took no effect on this station while QuickDisplay said it had. *)
      if Settings.StationValueIsKept(aCommand) then
         begin
         Result := ApplyToContestHeldSetting(aCommand, aValue, False);
         end
      else
         begin
         Result := ApplyAndStoreCommand(nil, aCommand, aValue);
         end;
      if (not Result) and (logger <> nil) then
         begin
         // A value the property's type refuses. Reported, not swallowed: the
         // two positions now disagree and only a log line can say so.
         logger.Error('[ApplyPeerCommand] "%s" = "%s" refused by the settings object',
                      [aCommand, aValue]);
         end;
      Exit;
      end;

   if not CommandIsJSONOwned(aCommand) then
      begin
      // UNCHANGED BEHAVIOUR for a row that has not migrated: apply, then write
      // the ini key.  ApplyAndStoreCommand with a nil store is exactly
      // CheckCommand here -- aApplyJSONOwned only gates csJSON rows, and this
      // is not one.
      Result := ApplyAndStoreCommand(nil, aCommand, aValue);
      if Result then
         begin
         // TIniFile rather than WritePrivateProfileStringA: D12/FPC bind the
         // generic name to the W variant, and this call site was passing
         // @ShortString[1] to it.  It happened to work because the parameter is
         // an untyped pointer; it is the trap documented in CLAUDE.md and there
         // is no reason to keep it when the RTL wrapper says what it means.
         (* THE tr4w.ini WRITE THAT STOOD HERE IS GONE.

           Lint-IniUsage states the rule this was breaking -- NY4I, 2026-08-17:
           "Nothing should use the INI file again. I am not sure how much
           clearer I can make that rule." On a migrated station the file is
           empty and read-only, so the write achieved nothing except to make
           the value look saved.

           The row is applied above and is not persisted. That is honest, and
           it is the state every un-migrated row is in: the fix is to move the
           row to the JSON store, not to keep writing a file nothing reads. *)
         if logger <> nil then
            begin
            logger.Warn('[Config] "%s" applied but not persisted -- it is not ' +
                        'a JSON-owned row and tr4w.ini is no longer written.',
                        [aCommand]);
            end;
         end;
      Exit;
      end;

   // A MIGRATED ROW.  All three libraries are loaded and saved together even
   // though only one command changes: they share one file, and saving a store
   // that was loaded without the others would silently drop their sections.
   store  := TRadioConfigStore.Create;
   keyers := TKeyerConfigStore.Create;
   udp    := TUDPBroadcastConfig.Create;
   try
      if FileExists(RadioStoreFileName) then
         begin
         if not LoadConfig(RadioStoreFileName, store, keyers, loadErr, udp) then
            begin
            // REFUSE rather than write over a file we could not read.  Returning
            // False means the caller says nothing changed, which is true.
            logger.Error('[ApplyPeerCommand] "%s" not applied: %s cannot be read (%s)',
                         [aCommand, RadioStoreFileName, loadErr]);
            Exit;
            end;
         end;

      Result := ApplyAndStoreCommand(store, aCommand, aValue);
      if Result then
         begin
         // Creating the file when it did not exist is intended.  Startup skips
         // the store entirely when there is no file, so without writing one the
         // peer's change would apply to this session and be gone on restart --
         // which is the failure this routine exists to remove.
         SaveConfig(RadioStoreFileName, store, keyers, udp);
         end;
   finally
      udp.Free;
      keyers.Free;
      store.Free;
   end;
end;

procedure ApplyActiveCluster(const aStore: TRadioConfigStore);
var
   c: TClusterDefinition;
begin
   // NOTHING CHOSEN LEAVES THE LEGACY SETTINGS ALONE.  An operator who has never
   // opened the DX Cluster page still has TELNET SERVER in their ini and must
   // keep connecting exactly as before -- the same migration rule the rotators
   // use.  Clearing the globals here would take the cluster away from everyone
   // who has not adopted the library yet.
   if (aStore = nil) or (aStore.ActiveCluster = nil) then
      begin
      Exit;
      end;

   c := aStore.ActiveCluster;

   if Trim(c.Server) <> '' then
      begin
      ApplyAndStoreCommand(aStore, 'TELNET SERVER', Trim(c.Server));
      end;

   (* THE LOGIN IS NOT APPLIED HERE. The call, password and command belong to
     whichever cluster is dialled, which the cluster window's drop-down
     decides: uTelnet.ChooseSessionCluster takes them from the library at
     each connect. *)
   logger.Info('[ApplyActiveCluster] "%s" -> %s', [c.Name, c.Server]);
end;

procedure ApplyLoggingSettings(const aStore: TRadioConfigStore);
var
   matched: boolean;
begin
   if aStore = nil then
      begin
      Exit;
      end;

   SeedLoggingFromIni(aStore);

   (* NO OPINION LEAVES THE SETTING ALONE. The level's home is
     Settings.Log.DebugLevel; the store speaks only when an operator chose a
     level (Preferences, a hand edit, or a DEBUG LOG LEVEL line migrated from
     tr4w.ini). It used to carry a default of its own -- 'INFO' -- and push
     it over the settings object here at every start, so NY4I's DEBUG default
     (2026-09-14) never took effect on a single fresh install. *)
   if Trim(aStore.LogLevelName) <> '' then
      begin
      (* ONE TRANSLATION, AND IT IS THE SETTINGS MODEL'S. The loop this
        replaces walked tLogLevelsSA by hand; the registered vocabulary is
        that same table, matched by position, and it refuses a spelling it
        does not carry. *)
      matched := Settings.TrySetByCommand('DEBUG LOG LEVEL',
                                          Trim(aStore.LogLevelName));

      if not matched then
         begin
         logger.Warn('[ApplyLoggingSettings] "%s" is not a log level -- keeping the current one',
                     [aStore.LogLevelName]);
         end;
      end;

   TR4W_HAMLIB_DEBUG      := aStore.HamLibDebug;
   TR4W_HAMLIB_ASYNC_ONLY := aStore.HamLibAsyncOnly;
   TR4W_HAMLIB_TRACE      := aStore.HamLibTrace;
   TR4W_TELNET_DEBUG      := aStore.TelnetDebug;

   // The whole reason the level is wired this way.  Safe before the logger
   // exists: it checks and returns.
   UpdateDebugLogLevel;
end;

// The part of a key after 'RADIO ONE ' / 'RADIO TWO ', or the whole key if it
// does not have that shape.
//
// NOT EVERY RADIO KEY IS SLOT-PREFIXED, which is why this does not just chop a
// fixed number of characters: 'KEYER RADIO ONE OUTPUT PORT' and
// 'POLL RADIO ONE' put the slot in the MIDDLE and at the END.  Neither is in
// Set 1, but both will arrive here when their sets move, and a naive strip
// would silently produce a suffix that matches nothing -- or worse, one that
// matches the wrong row.  Returning the key whole makes such a case fall into
// the applier's else-branch, which logs an error loudly.
function KeySuffix(const aKey: string): string;
const
   PREFIX_ONE = 'RADIO ONE ';
   PREFIX_TWO = 'RADIO TWO ';
begin
   if StartsText(PREFIX_ONE, aKey) then
      begin
      Result := Copy(aKey, Length(PREFIX_ONE) + 1, MaxInt);
      end
   else if StartsText(PREFIX_TWO, aKey) then
      begin
      Result := Copy(aKey, Length(PREFIX_TWO) + 1, MaxInt);
      end
   else
      begin
      Result := aKey;
      end;
end;

// ---------------------------------------------------------------------------
// The direct applier for rows that JSON now owns (Set 1: plain scalars).
//
// WHY THIS EXISTS AT ALL.  csJSON makes CheckCommand INERT, and CheckCommand is
// the only thing that moves a radio setting into TR4W's live globals.  So
// retiring a row without an applier for it does not fall back to the ini -- it
// silently configures nothing.  The retirement and the applier are therefore
// one piece of work, and that is why this landed in the same commit as the
// csJSON flips rather than after them.
//
// WHY IT TAKES THE RENDERED STRING RATHER THAN THE TYPED TRadioDefinition.
// This looks like the round trip NY4I objected to for auto-info, and it is
// deliberately not the same case.  Auto-info had NO legacy reader: nothing in
// the old tree had ever heard of it, so there was no existing rule to preserve
// and inventing an ini key would have been pure ceremony.  These thirteen rows
// are the opposite -- the renderer already holds rules that are load-bearing
// and bench-proven:
//
//   * a NETWORK radio blanks SERIAL FORMAT, and a SERIAL radio blanks
//     IP ADDRESS / NETWORK USERNAME / NETWORK PASSWORD.  Not tidiness: a stale
//     value in the inapplicable field is how a K4 with a good IP came up as
//     "NO PORT SET" (2026-08-05), and how a shared serial port gets stolen
//     from the other radio.
//   * TCP PORT falls back to the model's default when unset (NumericValue).
//   * FACTORY ID is emitted for a string-id radio and DELETED for an enum one,
//     because a stale FACTORY ID resurrects the previous radio.
//
// Re-deriving that from aRadio here would be a SECOND implementation of those
// rules, which is precisely the drift the audit warns about -- the same
// vocabulary hazard has already bitten twice (NONE vs TCP/IP cost a bench
// session; the mirror of it silently converted a network K4 to serial).  One
// source of values, two destinations: the ini for rows still owned by CFGCA,
// the globals directly for rows JSON owns.  When every set has moved, the
// renderer collapses into this function and the strings disappear with it.
//
// VALIDATION IS NOT OPTIONAL HERE.  Bypassing CheckCommand also bypasses the
// crMin/crMax bounds it enforced, and the bounds are NOT decorative: a Str20
// silently TRUNCATES a longer name in Delphi rather than failing, and
// ICOM DATA MODE ID outside 1..3 is a mode the radio does not have.  Each case
// below carries the same bound as its CommandsArray row, and a rejection is
// logged and NOT applied -- matching what CFGCA did, so a bad JSON value
// behaves the way a bad ini value did.
function ApplyJSONOwnedRadioKey(const aSlot: integer;
                                const aSuffix: string;
                                const aValue: string;
                                const aDelete: boolean): boolean;
var
   rig: RadioPtr;
   n: integer;
   b: Byte;

   // Assign a string, refusing one too long for its ShortString target rather
   // than letting Delphi truncate it in silence.
   function FitsIn(const aMax: integer): boolean;
   begin
      Result := Length(aValue) <= aMax;
      if not Result then
         begin
         logger.Warn('[ApplyJSONOwnedRadioKey] %s: "%s" is %d chars, max %d -- NOT applied',
                     [aSuffix, aValue, Length(aValue), aMax]);
         end;
   end;

   // Parse an integer within bounds.  An unparseable or out-of-range value is
   // refused, not silently coerced to zero -- StrToIntDef(s, 0) would turn
   // "garbage" into a legal-looking 0, which for TCP PORT means "no port".
   function IntInRange(const aMin, aMax: integer; out aOut: integer): boolean;
   var
      code: integer;
   begin
      ValChecked(aValue, aOut, code);
      Result := (code = 0) and (aOut >= aMin) and (aOut <= aMax);
      if not Result then
         begin
         logger.Warn('[ApplyJSONOwnedRadioKey] %s: "%s" is not an integer in %d..%d -- NOT applied',
                     [aSuffix, aValue, aMin, aMax]);
         end;
   end;

   (* AN ORDINAL FROM A SPELLING TABLE.

     THE SAME TABLE CheckCommand MATCHED AGAINST, through the same function --
     TF.GetValueFromArray. That is the whole point: these keys used to reach
     the radio through a ckList row, and the vocabulary must not become a
     second list here. An unknown spelling is REFUSED and logged, which is
     what the row did.  *)
   function OrdinalFrom(const aSpellings: array of string;
                        out aOut: Byte): boolean;
   begin
      aOut := GetValueFromArray(aSpellings, aValue);
      Result := aOut <> UNKNOWNTYPE;
      if not Result then
         begin
         logger.Warn('[ApplyJSONOwnedRadioKey] %s: "%s" is not one of its values -- NOT applied',
                     [aSuffix, aValue]);
         end;
   end;

   (* A VALUE FROM A ckArray ALLOW-LIST -- a member of the list, not a range.
     BAUD RATE is the one that bit: a cleared slot rendered 0, CFGCA refused
     it, and the value was written to the ini anyway. Refusing here keeps that
     refusal. *)
   function MemberOf(const aAllowed: array of integer; out aOut: integer): boolean;
   var
      i, code: integer;
   begin
      Result := False;
      ValChecked(aValue, aOut, code);
      if code <> 0 then
         begin
         aOut := 0;
         end
      else
         begin
         for i := Low(aAllowed) to High(aAllowed) do
            begin
            if aAllowed[i] = aOut then
               begin
               Result := True;
               Break;
               end;
            end;
         end;
      if not Result then
         begin
         logger.Warn('[ApplyJSONOwnedRadioKey] %s: "%s" is not one of its allowed values -- NOT applied',
                     [aSuffix, aValue]);
         end;
   end;

   (* TRUE/FALSE, the spelling CheckCommand's ctBoolean arm accepted. *)
   function BoolValue: boolean;
   begin
      Result := SameText(Trim(aValue), 'TRUE');
   end;

begin
   Result := True;

   if aSlot = 2 then
      begin
      rig := @Radio2;
      end
   else
      begin
      rig := @Radio1;
      end;

   // A DELETE clears the field.  Only FACTORY ID is emitted this way today,
   // and for it "" and "absent" mean the same thing to the factory: no
   // string-id radio.  Handled before the case so every future deletable row
   // gets the same treatment for free.
   if aDelete then
      begin
      if UnicodeSameText(aSuffix, 'FACTORY ID') then
         begin
         rig^.FactoryId := '';
         end;
      Exit;
      end;

   if UnicodeSameText(aSuffix, 'NAME') then
      begin
      if FitsIn(20) then rig^.RadioName := Str20(aValue) else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'FACTORY ID') then
      begin
      // 48, not 50: the CommandsArray row says 48 and this must not be laxer
      // than the rule it replaces.
      if FitsIn(48) then rig^.FactoryId := Str50(aValue) else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'IP ADDRESS') then
      begin
      if FitsIn(50) then rig^.IPAddress := Str50(aValue) else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'NETWORK USERNAME') then
      begin
      if FitsIn(50) then rig^.NetworkUsername := Str50(aValue) else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'NETWORK PASSWORD') then
      begin
      if FitsIn(50) then rig^.NetworkPassword := Str50(aValue) else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'SERIAL FORMAT') then
      begin
      // 3 is a LENGTH, not a value: '8N2'.  Blank is legal and means "use the
      // driver's default", which is how a network radio renders.
      if FitsIn(3) then rig^.SerialFormat := Str50(aValue) else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'STARTUP COMMAND') then
      begin
      if FitsIn(50) then rig^.StartupCommand := Str50(aValue) else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'TCP PORT') then
      begin
      if IntInRange(0, 65535, n) then rig^.RadioTCPPort := n else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'RECEIVER ADDRESS') then
      begin
      if IntInRange(0, MAXWORD, n) then rig^.ReceiverAddress := n else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'HAMLIB ID') then
      begin
      if IntInRange(0, MAXWORD, n) then rig^.HamLibID := n else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'FREQUENCY ADDER') then
      begin
      if IntInRange(-TRANSVERTER_OFFSET_MAX, TRANSVERTER_OFFSET_MAX, n) then
         begin
         rig^.FrequencyAdder := n;
         end
      else
         begin
         Result := False;
         end;
      end
   else if UnicodeSameText(aSuffix, 'ICOM DATA MODE ID') then
      begin
      if IntInRange(1, 3, n) then rig^.IcomDataModeID := Byte(n) else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'KEYER STOP BITS') then
      begin
      if IntInRange(0, 2, n) then rig^.RadioKeyerStopBits := n else Result := False;
      end

   (* THE ONE KEY THAT IS NOT SLOT-PREFIXED. KeySuffix returns
     'POLL RADIO ONE' whole, exactly as its header says it will -- the slot is
     at the END of this name, not the front, and aSlot already carries it. *)
   else if UnicodeSameText(aSuffix, 'POLL RADIO ONE')
        or UnicodeSameText(aSuffix, 'POLL RADIO TWO') then
      begin
      rig^.PollingEnable := BoolValue;
      end

   (* --- the five booleans -------------------------------------------------
     No bound to carry: ctBoolean took TRUE or anything else, and so does
     this. *)
   else if UnicodeSameText(aSuffix, 'CW BY CAT') then
      begin
      rig^.CWByCAT := BoolValue;
      end
   else if UnicodeSameText(aSuffix, 'CW SPEED SYNC') then
      begin
      rig^.CWSpeedSync := BoolValue;
      end
   else if UnicodeSameText(aSuffix, 'USE HAMLIB') then
      begin
      rig^.UseHamLib := BoolValue;
      end
   else if UnicodeSameText(aSuffix, 'WIDE CW FILTER') then
      begin
      rig^.WideCWFilter := BoolValue;
      end
   else if UnicodeSameText(aSuffix, 'FT1000MP CW REVERSE') then
      begin
      rig^.FT1000MPCWReverse := BoolValue;
      end

   (* --- the two allow-lists ----------------------------------------------- *)
   else if UnicodeSameText(aSuffix, 'BAUD RATE') then
      begin
      if MemberOf(CAT_BAUDRATE_ARRAY, n) then rig^.RadioBaudRate := n
      else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'ICOM FILTER BYTE') then
      begin
      if MemberOf(ICOM_FILTER_WIDTH, n) then rig^.tIcomFilterWidth := n
      else Result := False;
      end

   (* --- the six spelling tables -------------------------------------------
     Each names the array the ckList row named, so there is still one
     statement of what each of these settings may say. *)
   else if UnicodeSameText(aSuffix, 'CONTROL PORT') then
      begin
      if OrdinalFrom(PortTypeSA, b) then
         rig^.tCATPortType := PortType(b)
      else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'CAT RTS') then
      begin
      if OrdinalFrom(tr4w_RTSDTRTypeSA, b) then
         rig^.tr4w_cat_rts_state := tr4w_RTSDTRType(b)
      else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'CAT DTR') then
      begin
      if OrdinalFrom(tr4w_RTSDTRTypeSA, b) then
         rig^.tr4w_cat_dtr_state := tr4w_RTSDTRType(b)
      else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'KEYER RTS') then
      begin
      if OrdinalFrom(tr4w_RTSDTRTypeSA, b) then
         rig^.tr4w_keyer_rts_state := tr4w_RTSDTRType(b)
      else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'KEYER DTR') then
      begin
      if OrdinalFrom(tr4w_RTSDTRTypeSA, b) then
         rig^.tr4w_keyer_DTR_state := tr4w_RTSDTRType(b)
      else Result := False;
      end
   else if UnicodeSameText(aSuffix, 'TYPE') then
      begin
      (* RadioTypeTokensA is FILLED FROM THE ENUM by uRadioRegistry, not
        hand-typed -- which is why adding a radio needs no edit here. *)
      if OrdinalFrom(RadioTypeTokensA, b) then
         rig^.RadioModel := InterfacedRadioType(b)
      else Result := False;
      end
   else
      begin
      // A row was flipped to csJSON with no applier written for it.  This is
      // the exact failure the audit warns about -- it would otherwise be
      // SILENT, the setting simply never reaching the program -- so it is
      // loud, and the unit test below asserts it cannot happen.
      logger.Error('[ApplyJSONOwnedRadioKey] "%s" is csJSON but has NO applier -- ' +
                   'the setting will not reach the program', [aSuffix]);
      Result := False;
      end;
end;

procedure SlotPortNamesFor(const aSlot: integer;
                           const aRadio: TRadioDefinition;
                           const aProfile: TStationProfile;
                           const aNamesAKeyerDevice: boolean;
                           out aCATPortName: string;
                           out aKeyerPortName: string;
                           out aKeyerInvert: boolean);
var
   (* KeyerPortForSlot settles the port and cwByCAT together; only the port is
     wanted here, since CW BY CAT is still a rendered key. *)
   keyerByCAT: boolean;
begin
   aCATPortName   := '';
   aKeyerPortName := '';
   aKeyerInvert   := False;

   if aRadio = nil then
      begin
      Exit;
      end;

   if aRadio.Transport = rtSerial then
      begin
      aCATPortName := DeviceNameFromStoredPort(aRadio.ControlPort);
      end;

   (* THE KEYER PORT IS A DECISION, NOT A FIELD, and KeyerPortForSlot is where
     it is made -- the profile can release the port entirely when a WinKeyer
     or YCCC box owns it, or when CW goes by CAT.  Assigning
     aRadio.KeyerOutputPort straight through here would have LOGK1EA key
     DTR/RTS on a port the keyer had already opened exclusively, which is the
     "Access is denied" failure of 2026-08-08.

     NOT GATED ON TRANSPORT: KeyerPortForSlot reads no transport, and the
     keying cable does not care how CAT reaches the radio. *)
   aKeyerPortName := KeyerPortForSlot(aSlot, aRadio, aProfile,
                                      aNamesAKeyerDevice, keyerByCAT);
   (* THE INVERTED-INTERFACE FLAG, which was smuggled into the old keyer-port
     key as the word INVERT and read by a crA hook.  It is a stored field now,
     so it survives a value the old parser could not read. *)
   aKeyerInvert := aRadio.KeyerInvert;
end;

procedure ApplyRadioToSlot(const aRadio: TRadioDefinition;
                           const aSlot: integer;
                           const aProfile: TStationProfile;

                           const aNamesAKeyerDevice: boolean = False);
var
   rendered: TConfigKeyValues;
   i: integer;
   typeRendering: TRadioTypeRendering;
   catPortName: string;
   keyerPortName: string;
   keyerInvert: boolean;
   accepted: boolean;
begin
   (* RECORDED HERE, AT THE RENDER, NOT AT THE CALL SITES.

     This routine is the ONLY thing that moves a stored radio definition into
     the running program's configuration, and it has exactly two callers --
     startup and ApplyProfile.  Recording at the render is what makes
     "what is on the air" impossible to get out of step with what was applied:
     a third caller added later is covered without anyone remembering to be.

     What it buys is the settings screen being able to ask whether the store
     has since moved away from the live configuration, which is the question
     nothing could answer when an edited password sat in the library while the
     radio went on offering the one it was given at startup. *)
   AppliedRadios.RecordSlot(aSlot, aRadio);
   (* THE PROFILE'S HALF OF THE SLOT, recorded in the same place for the same
     reason: speed sync and CW output live on the profile, so the radio
     comparison above cannot see them change. *)
   if aProfile <> nil then
      begin
      if aSlot = 2 then
         begin
         AppliedRadios.RecordProfileSlot(aSlot, aProfile.SpeedSync2, aProfile.CWOutput2,
                                         aProfile.CWOutput2Id);
         end
      else
         begin
         AppliedRadios.RecordProfileSlot(aSlot, aProfile.SpeedSync1, aProfile.CWOutput1,
                                         aProfile.CWOutput1Id);
         end;
      end;

   if aRadio <> nil then
      begin
      typeRendering := ResolveTypeRendering(aRadio.RegistryId);
      end
   else
      begin
      typeRendering := Default(TRadioTypeRendering);
      end;

   // SETTINGS THAT ARE NEW GO STRAIGHT ONTO THE RADIO.
   //
   // The rendered-keys path below exists to feed CFGCA -- it is a BRIDGE to
   // legacy code that reads its configuration from ini commands.  Auto-info
   // has no legacy reader: nothing in the old tree has ever heard of it, so
   // routing it through an ini key would invent a round trip through a format
   // we are trying to retire, purely to arrive back in memory (NY4I).
   //
   // Assigned before the keys are written for the same reason they are: the
   // radio has not been opened yet at this point, and SetUpRadioInterface
   // hands the value to the driver through ApplyAutoInfoLevel when it is.
   if aSlot = 1 then
      begin
      Radio1.AutoInfoLevel := 0;
      end
   else
      begin
      Radio2.AutoInfoLevel := 0;
      end;
   if aRadio <> nil then
      begin
      if aSlot = 1 then
         begin
         Radio1.AutoInfoLevel := aRadio.AutoInfoLevel;
         end
      else
         begin
         Radio2.AutoInfoLevel := aRadio.AutoInfoLevel;
         end;
      logger.Debug('[ApplyProfile] radio %d auto-info level %d',
                   [aSlot, aRadio.AutoInfoLevel]);
      end;

   (* THE FREQUENCY POLL RATE, BY THE SAME ROUTE AND FOR THE SAME REASON
     (issue 235 step 3): it has no legacy reader to feed. The default first,
     so an emptied slot does not keep the previous radio's rate; then the
     definition's, clamped. The polling thread reads it when the rebuilt
     radio's thread starts -- this routine runs before CheckAndInitializePorts
     builds it, and the definition comparison in AppliedRadios (SameAs) is
     what brings an edited rate back here. *)
   if aSlot = 1 then
      begin
      Radio1.FrequencyPollRate := FREQUENCY_POLL_RATE_DEFAULT;
      end
   else
      begin
      Radio2.FrequencyPollRate := FREQUENCY_POLL_RATE_DEFAULT;
      end;
   if aRadio <> nil then
      begin
      if aSlot = 1 then
         begin
         Radio1.FrequencyPollRate := ClampFrequencyPollRate(aRadio.FrequencyPollRate);
         end
      else
         begin
         Radio2.FrequencyPollRate := ClampFrequencyPollRate(aRadio.FrequencyPollRate);
         end;
      logger.Debug('[ApplyProfile] radio %d frequency poll rate %d ms',
                   [aSlot, ClampFrequencyPollRate(aRadio.FrequencyPollRate)]);
      end;

   (* THE PORT'S DEVICE NAME, FOR THE SAME REASON AUTO-INFO IS HERE: no legacy
     reader can hold it.

     PortTypeSA knows only 'SERIAL n', so a device node renders NO key at all
     -- RenderRadioKeys says so where it translates.  This assignment is
     therefore not a convenience, it is the ONLY route by which /dev/ttyUSB0
     reaches the radio.  Without it a Linux station would save a port and come
     up with none.

     CLEARED FIRST, unconditionally.  A slot being emptied, or a radio moving
     from serial to network, must not keep the old name -- CATPortKind reads
     the name BEFORE the ordinal, so a stale one would leave a cleared slot
     still claiming to be a serial radio. *)
   SlotPortNamesFor(aSlot, aRadio, aProfile, aNamesAKeyerDevice,
                    catPortName, keyerPortName, keyerInvert);
   if aSlot = 1 then
      begin
      Radio1.tCATPortName   := catPortName;
      Radio1.tKeyerPortName := keyerPortName;
      (* THE ORDINAL SHADOWS THE NAME, and is empty for /dev/ttyUSB0 -- which
        is why the name is what LOGK1EA actually opens. *)
      Radio1.tKeyerPort     := PortValueFromDeviceName(keyerPortName);
      Radio1SerialInvert    := keyerInvert;
      end
   else
      begin
      Radio2.tCATPortName   := catPortName;
      Radio2.tKeyerPortName := keyerPortName;
      Radio2.tKeyerPort     := PortValueFromDeviceName(keyerPortName);
      Radio2SerialInvert    := keyerInvert;
      end;
   logger.Debug('[ApplyProfile] radio %d CAT port "%s", keyer port "%s"',
                [aSlot, catPortName, keyerPortName]);

   rendered := RenderRadioKeys(aSlot, aRadio, typeRendering, aProfile, aNamesAKeyerDevice);

   for i := 0 to High(rendered) do
      begin
      (* NOTHING IN THIS LOOP WRITES A FILE.  Each rendered key is applied to
        the live program and nothing else; the radio's system of record is the
        radio library in settings/tr4w.json, which this loop only reads.

        A key whose system of record is settings/tr4w.json (CommandIsJSONOwned:
        a radio, keyer or cluster library name, a store's name, or a name the
        settings object owns) goes to its DIRECT APPLIER.  CheckCommand only
        accepts such a name and does nothing with it, so without the applier
        the value would be stored in JSON, shown in Preferences, and never
        configure anything.

        Asking the one question rather than keeping a second list is the
        point (NY4I): a name that moves to JSON is followed here
        automatically. *)
      if CommandIsJSONOwned(rendered[i].Key) then
         begin
         ApplyJSONOwnedRadioKey(aSlot, KeySuffix(rendered[i].Key),
                                rendered[i].Value, rendered[i].Delete);
         Continue;
         end;

      (* THE RENDERED STRINGS AS GIVEN (issue 302). They were copied into
        ShortStrings for CheckCommand, which takes strings now. *)
      (* ANY OTHER KEY goes through CheckCommand, which moves the value into
        TR4W's globals.  A refusal changes nothing and is only logged: it says
        the renderer and CheckCommand have drifted apart. *)
      accepted := CheckCommand(rendered[i].Key, rendered[i].Value);
      if not accepted then
         begin
         logger.Warn('[ApplyRadioToSlot] CFGCA did not accept "%s" = "%s"',
                     [rendered[i].Key, rendered[i].Value]);
         end;

      end;

   if aRadio <> nil then
      begin
      logger.Info('[ApplyRadioToSlot] Radio %s := %s (%s), %d keys',
                  [SlotWord(aSlot), aRadio.Name, aRadio.RegistryId, Length(rendered)]);
      end
   else
      begin
      { AND BLANK THE PANEL. Clearing the slot zeroes the radio's status, but
        DisplayCurrentStatus only writes a field whose value CHANGED -- and
        current and previous are zeroed together, so it sees no change and the
        panel keeps the departed radio's frequencies. NY4I, 2026-08-31: a
        correctly re-titled "Radio 2" still showing 14022.54. }
      if aSlot = 2 then
         begin
         ClearRadioPanel(@Radio2);
         end
      else
         begin
         ClearRadioPanel(@Radio1);
         end;

      logger.Info('[ApplyRadioToSlot] Radio %s cleared, %d keys',
                  [SlotWord(aSlot), Length(rendered)]);
      end;
end;

// The keyer DEVICE a slot's CW-output choice names, or nil.  CAT, RADIOPORT and
// NONE are the renderer's business and are not devices, so they resolve to nil.
function KeyerDeviceForSlot(const aKeyers: TKeyerConfigStore;
                            const aProfile: TStationProfile;
                            const aSlot: integer): TKeyerDefinition;
var
   cwChoice, cwId: string;
begin
   Result := nil;
   if (aKeyers = nil) or (aProfile = nil) then
      begin
      Exit;
      end;

   if aSlot = 2 then
      begin
      cwChoice := Trim(aProfile.CWOutput2);
      cwId     := Trim(aProfile.CWOutput2Id);
      end
   else
      begin
      cwChoice := Trim(aProfile.CWOutput1);
      cwId     := Trim(aProfile.CWOutput1Id);
      end;

   { THE ID FIRST, THE NAME AS A FALLBACK.

     The id is the reference and survives a rename. The name lookup stays
     because it is also the MIGRATION: the keyer store is a different store from
     the one profiles live in, so a profile read from a file written before
     keyer ids cannot be resolved during load -- there is nothing to resolve
     against yet. Falling back here means such a profile keeps working
     unchanged, and gains its id the next time Preferences writes it.

     'CAT' and 'NONE' match no keyer by either route and correctly yield nil. }
   Result := aKeyers.FindKeyerById(cwId);
   if Result = nil then
      begin
      Result := aKeyers.FindKeyer(cwChoice);
      end;
end;

// Configures every keyer device the profile names, and settles whether the
// WinKeyer is enabled AT ALL.
//
// PROFILE-LEVEL, not per-slot, for two reasons.  The enable flag is one flag
// for the whole program, so deciding it inside a per-slot loop would let slot 2
// undo what slot 1 asked for.  And it must be decided in BOTH directions: WK
// ENABLE is csJSON and so inert in the ini, which means nothing but this
// routine can ever turn the WinKeyer back off -- a profile switched from a
// WinKeyer to CW-by-CAT would otherwise keep opening the keyer's port for the
// rest of the session.
procedure ApplyKeyersForProfile(const aKeyers: TKeyerConfigStore;
                                const aProfile: TStationProfile);
var
   slot: integer;
   keyerDef: TKeyerDefinition;
   winKeyer: TKeyerDefinition;
   keyerErr: string;
   keys: array[1..2] of boolean;
begin
   winKeyer := nil;
   keys[1] := False;
   keys[2] := False;

   for slot := 1 to 2 do
      begin
      keyerDef := KeyerDeviceForSlot(aKeyers, aProfile, slot);
      (* WHAT THIS SLOT WAS APPLIED WITH, device or none, recorded here because
        this routine is the one every apply passes -- startup and ApplyProfile
        -- so a keyer edited and saved later is seen by
        ActiveRadioSettingsChanged. *)
      AppliedRadios.RecordKeyerSlot(slot, keyerDef);
      if (keyerDef = nil) or (keyerDef.Kind <> kkWinKeyer) then
         begin
         Continue;
         end;
      keys[slot] := True;

      // TR4W has ONE WinKeyer: a single WinKeySettings, a single port, a single
      // thread.  Two slots naming two DIFFERENT WinKeyers cannot both be
      // honoured, and silently letting the second win would be a keyer on the
      // wrong port with nothing said about it.
      if (winKeyer <> nil) and (not SameText(winKeyer.Name, keyerDef.Name)) then
         begin
         logger.Warn('[Keyer] profile "%s" names two different WinKeyers ("%s" and "%s"); ' +
                     'TR4W supports one, so "%s" is used',
                     [aProfile.Name, winKeyer.Name, keyerDef.Name, winKeyer.Name]);
         (* A file saved before Save refused it (DescribeTwoWinKeyers). *)
         QuickDisplay(DescribeTwoWinKeyers(aKeyers, aProfile));
         Continue;
         end;

      // REPORTED, not swallowed: a WinKeyer silently keeping the previous
      // settings is a fault an operator blames on the box.
      if ApplyKeyerToWinKey(keyerDef, keyerErr) then
         begin
         winKeyer := keyerDef;
         end
      else
         begin
         logger.Warn('[Keyer] %s', [keyerErr]);
         end;
      end;

   // False when the profile names none, or when the one it named could not be
   // configured -- enabling a keyer we failed to set up would start its thread
   // against a port we never validated.
   SetWinKeyerEnabled(winKeyer <> nil);
   SetWinKeyerRadios(keys[1], keys[2]);

   // A profile STATED the CW output for each slot, so the CW-by-CAT versus
   // hardware-keyer combination is no longer an ambiguity to warn about: the
   // per-slot choice is written as the per-radio CWByCAT that ActiveCWKeyer
   // already tests, so it resolves by radio.  The warning predates profiles.
   KeyerSelectionIsProfileDriven := True;

   if winKeyer <> nil then
      begin
      logger.Info('[Keyer] profile "%s" uses WinKeyer "%s" on %s; ' +
                  'keys radio 1: %s (key port %d), radio 2: %s (key port %d)',
                  [aProfile.Name, winKeyer.Name, winKeyer.Port,
                   BoolToStr(keys[1], True), winKeyer.WKRadio1KeyPort,
                   BoolToStr(keys[2], True), winKeyer.WKRadio2KeyPort]);
      end;
end;

function StationTwoRadioMode: boolean;
var
   value: string;
begin
   Result := Settings.TryGetStationValue('TWO RADIO MODE', value) and
             UnicodeSameText(value, string(BA[True]));
end;

(* A PROFILE PUT INTO USE BRINGS ITS TWO RADIO MODE (issue 538). The STATION'S
  value, by the door Preferences uses: where the open contest states the mode,
  the contest keeps its own. Not written here -- the callers save the store with
  the new active profile in it, and the next save of the settings follows. *)
procedure ApplyTwoRadioMode(const aProfile: TStationProfile);
begin
   Settings.TrySetStationValue('TWO RADIO MODE', string(BA[aProfile.TwoRadioMode]));
end;

function ApplyProfile(const aStore: TRadioConfigStore;
                      const aProfile: TStationProfile;
                      out aError: string;
                      const aKeyers: TKeyerConfigStore = nil): boolean;
var
   slot: integer;
   radioDef: TRadioDefinition;
   // NOT named radioPtr: Delphi is case-insensitive, so a variable of that name
   // shadows the TYPE RadioPtr in its own declaration.
   slotRadio: RadioPtr;
   previousCATWTR: RadioPtr;
   // Per-phase timing -- see the comment at the first log line below.
   { QWord with GetTickCount64 -- these only ever appear as differences in
     the phase timings logged below. }
   tStart, tPhase: QWord;
begin
   aError := '';
   Result := False;

   if (aStore = nil) or (aProfile = nil) then
      begin
      aError := 'No profile to apply';
      Exit;
      end;

   // Resolve BOTH slots before touching anything.  Half-applying a profile --
   // slot one swapped, slot two failed -- would leave the station in a state
   // that matches neither the old profile nor the new one.
   for slot := 1 to 2 do
      begin
      if Trim(aProfile.RadioNameForSlot(slot)) = '' then
         begin
         Continue;
         end;
      if aStore.FindRadioById(aProfile.RadioIdForSlot(slot)) = nil then
         begin
         aError := Format('Profile "%s" refers to radio "%s", which does not exist',
                          [aProfile.Name, aProfile.RadioNameForSlot(slot)]);
         Exit;
         end;
      end;

   // TIMED, PER PHASE.  NY4I: "there seems to be a noticable delay when swapping
   // profiles... to debug this, consider if we need more debug log messages
   // right after the user selects the next profile and presses Activate."
   //
   // Timing each phase rather than the whole thing, because the answer decides
   // what to do next and the phases have very different fixes: closing ports is
   // waiting on the OS and on a polling thread noticing; writing keys is CPU;
   // reopening is the radio's own startup.  A single total would say "it is
   // slow" and nothing more.
   //
   // The swap case NY4I describes -- the same two radios trading slots, both
   // already connected -- is the one worth measuring: everything gets torn down
   // and rebuilt to reach a state that was already true.  Whether that is worth
   // an exception path is a decision to make from numbers, not from a hunch.
   tStart := GetTickCount64;
   logger.Info('[ApplyProfile] Applying profile "%s"', [aProfile.Name]);

   // CATWTR is the "radio being configured" that uCAT's helpers work through.
   // Save and restore it: this unit is not the CAT dialog and must not leave
   // that global pointing somewhere the dialog does not expect.
   previousCATWTR := CATWTR;

   (* A CW MESSAGE BEING KEYED ENDS HERE, key and PTT down, before its port is
     closed -- and the next one starts on the active radio. *)
   EndCPUKeyerRun('a station profile is being applied');
   ReturnKeyersToActiveRadio;
   try
      for slot := 1 to 2 do
         begin
         if slot = 1 then
            begin
            slotRadio := @Radio1;
            end
         else
            begin
            slotRadio := @Radio2;
            end;

         CATWTR := slotRadio;

         // Stop first, for every slot, BEFORE any key is written.  If slot two
         // is about to take over slot one's COM port -- which is exactly what
         // swapping two radios on one interface looks like -- then writing and
         // reopening slot by slot would try to open a port the other radio has
         // not released yet.
         CloseCATAndKeyerForThisRadio;
         end;

      (* THE WINKEYER STOPS WITH THE RADIOS -- whether or not the new profile
        uses one, so a profile moved from a WinKeyer to CAT closes it -- and
        BEFORE ApplyKeyersForProfile rewrites its port and settings.  It is
        reopened after phase 3 below.  Until this, a profile apply never
        opened or closed it: a WinKeyer added in the wizard or Preferences
        waited for a restart, a moved one kept its old port and reader, and
        ActiveCWKeyer quietly fell back to the CPU keyer. *)
      wkStop;
      logger.Info('[ApplyProfile] phase 1 -- both radios stopped: %d ms',
                  [GetTickCount64 - tStart]);
      tPhase := GetTickCount64;

      // Once, across both slots -- the enable flag is one flag for the program.
      ApplyKeyersForProfile(aKeyers, aProfile);

      for slot := 1 to 2 do
         begin
         radioDef := aStore.FindRadioById(aProfile.RadioIdForSlot(slot));
         // radioDef is nil for an empty slot, and the renderer treats that as
         // "clear it" -- necessary, or the slot keeps whatever the previously
         // active profile left there.
         ApplyRadioToSlot(radioDef, slot, aProfile,
                          KeyerDeviceForSlot(aKeyers, aProfile, slot) <> nil);
         end;

      // The ini keys are correct but possibly scattered: WritePrivateProfileString
      // appends a newly-created key at the END of the section, so keys added to
      // TR4W after the operator's ini was first written land away from their
      // radio's block.  This puts them back.
      (* GroupRadioIniKeys WAS CALLED HERE and is deleted (2026-09-08).

        It re-ordered keys inside tr4w.ini's [Radio] section and SAVED THE FILE
        BACK -- its own comment called the grouping "cosmetic, never fatal",
        which is the whole problem: it rewrote a legacy file for tidiness.

        NY4I, 2026-09-08: "we really do not need a tr4w.ini." Settings live in
        settings\tr4w.json; what is left of the ini is a file READ ONCE per
        installation to carry an old configuration into the store, and then
        never again. Something that writes it keeps it alive, and on macOS and
        Linux -- where no operator has one to import -- it would CREATE one. *)

      for slot := 1 to 2 do
         begin
         if slot = 1 then
            begin
            slotRadio := @Radio1;
            end
         else
            begin
            slotRadio := @Radio2;
            end;

         CATWTR := slotRadio;
         // A radio that fails to connect is NOT an apply failure: the port may
         // be busy, the rig may be off.  That is reported the same way it is
         // for any other connection attempt, and the profile is still active.
         logger.Info('[ApplyProfile] phase 2 -- keys written for both slots: %d ms',
                     [GetTickCount64 - tPhase]);
         tPhase := GetTickCount64;
         slotRadio^.CheckAndInitializePorts_ForThisRadio;
         logger.Info('[ApplyProfile] phase 3 -- radio %d port opened: %d ms',
                     [slot, GetTickCount64 - tPhase]);
         tPhase := GetTickCount64;
         end;
   finally
      CATWTR := previousCATWTR;
   end;

   // Once, at the end: the keyer serves both radios, so re-initialising it per
   // slot would tear down the one just built.
   InitializeKeyer;

   (* AFTER PHASE 3: wkOpen reads ActiveRadioPtr (its speed memory, and the
     radio its output is pointed at), so the radios come first.  On a worker
     thread, and only if ApplyKeyersForProfile left the WinKeyer enabled. *)
   wkStart;
   DisplayRadio(ActiveRadio);

   (* A profile the setup wizard has just created states nothing yet. *)
   aStore.StateTwoRadioModeWhereMissing(StationTwoRadioMode);
   ApplyTwoRadioMode(aProfile);

   aStore.ActiveProfileName := aProfile.Name;
    { THE PANELS NAME THE OLD RADIOS UNTIL TOLD OTHERWISE. Their caption was
     built when the window opened and never again, so activating a profile left
     "Radio 1 IC7760" over a slot now holding the K4, and a slot set to (none)
     kept the name of the radio just removed (NY4I, 2026-08-31). The model was
     right -- the log says "Radio TWO cleared, 28 keys" -- only the view was
     stale. }
   RefreshRadioWindowCaptions;

   logger.Info('[ApplyProfile] profile "%s" active after %d ms total',
                [aProfile.Name, GetTickCount64 - tStart]);
   Result := True;
end;

{ ------------------------------------------------------- the store on disk - }

function SettingsDirectory: string;
begin
   Result := ExtractFilePath(CharBufferText(TR4W_INI_FILENAME));
end;

function RadioStoreFileName: string;
begin
   // Delegated: uTR4WConfigFile owns the file, so it owns where the file is.
   Result := TR4WConfigFileName;
end;

function LegacyRadioStoreFileName: string;
begin
   Result := SettingsDirectory + 'tr4wradios.ini';
end;

function SeedRadioLibraryFromLegacyIni(const aStore: TRadioConfigStore): integer;
var
   iniName: string;
   ini: TIniFile;
begin
   Result := 0;
   iniName := SettingsDirectory + 'tr4w.ini';
   if (aStore = nil) or (not FileExists(iniName)) then
      begin
      Exit;
      end;

   (* Read only: nothing here writes or calls UpdateFile, so the operator's
     configuration cannot be damaged by seeding from it. *)
   try
      ini := TIniFile.Create(AnsiString(iniName));
      try
         Result := aStore.SeedFromLegacyIniIfEmpty(ini);
      finally
         ini.Free;
      end;
   except
      on E: Exception do
         begin
         (* Reported, not raised: start-up carries on with the library it has,
           and the removal prompt still refuses while the ini holds radios. *)
         logger.Warn('[Radios] could not seed the radio library from %s -- %s',
                     [iniName, E.Message]);
         Result := 0;
         Exit;
         end;
   end;

   if Result > 0 then
      begin
      logger.Info('[Radios] migrated %d radio(s) from the [Radio] section of %s ' +
                  'into the radio library (active profile "%s")',
                  [Result, iniName, aStore.ActiveProfileName]);
      end;
end;

function LegacyIniHoldsUnmigratedRadios(const aStore: TRadioConfigStore): boolean;
var
   iniName: string;
   ini: TIniFile;
begin
   iniName := SettingsDirectory + 'tr4w.ini';
   if not FileExists(iniName) then
      begin
      Result := False;
      Exit;
      end;
   if aStore = nil then
      begin
      Result := True;
      Exit;
      end;

   (* IF IN DOUBT, SAY YES: the answer gates the deletion of the only copy. *)
   Result := True;
   try
      ini := TIniFile.Create(AnsiString(iniName));
      try
         Result := aStore.LegacyIniHoldsUnmigratedRadios(ini);
      finally
         ini.Free;
      end;
   except
      on E: Exception do
         begin
         logger.Warn('[Radios] could not read %s to check its [Radio] section -- %s',
                     [iniName, E.Message]);
         Result := True;
         end;
   end;
end;

// The value the library WOULD render for one key -- read-only.  '' when the
// slot is empty or the key is not in the rendered set.
function RenderedValueFor(const aStore: TRadioConfigStore;
                          const aProfile: TStationProfile;
                          const aSlot: integer;
                          const aKey: string): string;
var
   radioDef: TRadioDefinition;
   rendered: TConfigKeyValues;
   i: integer;
begin
   Result := '';
   radioDef := aStore.FindRadioById(aProfile.RadioIdForSlot(aSlot));
   if radioDef = nil then
      begin
      Exit;
      end;
   rendered := RenderRadioKeys(aSlot, radioDef,
                               ResolveTypeRendering(radioDef.RegistryId), aProfile);
   for i := 0 to High(rendered) do
      begin
      if SameText(rendered[i].Key, aKey) then
         begin
         Result := rendered[i].Value;
         Exit;
         end;
      end;
end;

(* See the call in ApplyActiveProfileToConfigAtStartup. The former rate is
  resolved by the pure ResolveFormerFrequencyPollRate (pinned by
  uTestRadioConfigStore); this routine only fetches its two inputs, applies
  the result and saves when something changed. *)
procedure SeedFrequencyPollRatesAtStartup(const aStore: TRadioConfigStore;
                                          const aKeyers: TKeyerConfigStore);
var
   former: integer;
   seeded: integer;
begin
   former := ResolveFormerFrequencyPollRate(
                Settings.FormerFrequencyPollRate,
                aStore.CommandValue(FREQUENCY_POLL_RATE_COMMAND, ''));
   seeded := aStore.SeedUnstatedFrequencyPollRates(former);
   if seeded > 0 then
      begin
      logger.Info('[Radios] the station''s FREQUENCY POLL RATE (%d ms) is now ' +
                  'set on %d radio definition(s) -- it is per radio from this build',
                  [former, seeded]);
      SaveConfig(RadioStoreFileName, aStore, aKeyers, nil);
      end;
end;

(* THE FIRST START AFTER THE PROFILE'S BOX BEGAN TO WORK (issue 538), and any
  start after an older TR4W has saved the profiles. NOBODY'S SETUP CHANGES BY
  ITSELF: every profile that states no two radio mode is given the one the
  station is in. The inactive ones too: until now, putting another profile into
  use left the mode as it was, and with this it still does. *)
procedure StateTwoRadioModeAtStartup(const aStore: TRadioConfigStore;
                                     const aKeyers: TKeyerConfigStore);
var
   mode: boolean;
   stated: integer;
begin
   mode := StationTwoRadioMode;
   stated := aStore.StateTwoRadioModeWhereMissing(mode);
   if stated > 0 then
      begin
      logger.Info('[Radios] TWO RADIO MODE is the station profile''s from this ' +
                  'build: %d profile(s) given the present value, %s',
                  [stated, string(BA[mode])]);
      SaveConfig(RadioStoreFileName, aStore, aKeyers, nil);
      end;
end;

function KeepPermanentPortNames(const aStore: TRadioConfigStore;
                                const aKeyers: TKeyerConfigStore;
                                const aPorts: TComPortInfoArray): integer;
var
   i: integer;
   changed: integer;

   procedure Keep(const aOwner: string; var aPort: string);
   var
      saved: string;
   begin
      saved := SavedNameFor(aPorts, aPort);
      if saved <> aPort then
         begin
         logger.Info('[Ports] "%s": %s is saved as %s from now on', [aOwner, aPort, saved]);
         aPort := saved;
         Inc(changed);
         end;
   end;

begin
   changed := 0;
   for i := 0 to aStore.RadioCount - 1 do
      begin
      Keep(aStore.Radio(i).Name, aStore.Radio(i).ControlPort);
      Keep(aStore.Radio(i).Name, aStore.Radio(i).KeyerOutputPort);
      end;
   for i := 0 to aStore.RotatorCount - 1 do
      begin
      Keep(aStore.Rotator(i).Name, aStore.Rotator(i).ControlPort);
      end;
   for i := 0 to aKeyers.KeyerCount - 1 do
      begin
      Keep(aKeyers.Keyer(i).Name, aKeyers.Keyer(i).Port);
      end;
   Result := changed;
end;

{$IFDEF LINUX}
procedure KeepPermanentPortNamesAtStartup(const aStore: TRadioConfigStore;
                                          const aKeyers: TKeyerConfigStore);
var
   ports: TComPortEnumerator;
begin
   ports := TComPortEnumerator.Create;
   try
      ports.Refresh;
      if KeepPermanentPortNames(aStore, aKeyers, ports.Ports) > 0 then
         begin
         SaveConfig(RadioStoreFileName, aStore, aKeyers, nil);
         end;
   finally
      ports.Free;
   end;
end;
{$ENDIF}

function ApplyActiveProfileToConfigAtStartup(out aError: string): boolean;
var
   store: TRadioConfigStore;
   keyers: TKeyerConfigStore;
   profile: TStationProfile;
   slot: integer;
   radioDef: TRadioDefinition;
   previousCATWTR: RadioPtr;
   loadErr: string;
   before, after: string;
   i: integer;
   tciServerPort: integer;
begin
   aError := '';
   Result := True;
   RadioLibraryConnectAtStartup := True;

   if not FileExists(RadioStoreFileName) then
      begin
      // NO RADIO LIBRARY YET -- this station has never opened Preferences.
      //
      // The RADIO side must boot exactly as it always did, and below this it
      // does.  The MIGRATED COMMANDS must not, and that distinction is the
      // defect this guard used to have (found and fixed 2026-08-16).
      //
      // "Boots exactly as it always did" stopped being achievable for a csJSON
      // row the moment rows started moving: the ini loader treats csJSON as
      // accepted-and-INERT (uCFG.pas:1482), so the value in tr4w.ini is never
      // applied. With this guard also skipping SeedMigratedCommandsFromIni,
      // such a station got the COMPILED DEFAULT for every migrated setting --
      // all 161 csJSON rows -- with no error, no log line, and nothing to
      // notice until mid-contest. Exactly the silent loss the seed list exists
      // to prevent, defeated by a guard added for an unrelated reason.
      //
      // Measured, not reasoned: same tr4w.ini with HF BAND ENABLE=FALSE, same
      // binary. Without settings\tr4w.json, no seeding ran and the value was
      // lost. With a tr4w.json containing nothing but `{}`, seeding carried it
      // across correctly. An empty object was the whole difference.
      //
      // So seed and apply against an EMPTY store, which is a no-op for a
      // station that genuinely has nothing: the seeding reads tr4w.ini, and
      // ApplyStoredCommands puts whatever it found into force on this run.
      // Everything else here is radio-library work and stays behind the guard.
      store := TRadioConfigStore.Create;
      try
         SeedMigratedCommandsFromIni(store);
         ApplyStoredCommands(store);
         ApplyBandPlan(store);
         ApplyElementColors(store);
      finally
         store.Free;
      end;
      Exit;
      end;

   store  := TRadioConfigStore.Create;
   keyers := TKeyerConfigStore.Create;
   try
      // BOTH libraries, from the one file.  LoadConfig rather than the radio
      // store's own loader: a profile's CW output may name a keyer DEVICE, and
      // without the keyer library that name resolves to nothing -- the slot
      // would render no keyer port and the device would never be configured.
      // A file with no keyers section is not an error; the store stays empty.
      if not LoadConfig(RadioStoreFileName, store, keyers, loadErr) then
         begin
         // Readable-but-broken is worth saying out loud, because the legacy
         // keys are about to be used instead and the operator's library is
         // effectively ignored for this run.
         aError := loadErr;
         Result := False;
         Exit;
         end;

      (* ANYTHING IN settings\tr4w.json THIS BUILD DOES NOT KNOW.

        AT ERROR, WHICH IS WHAT NY4I ASKED FOR (2026-09-02): "I do not
        necessarily have an issue if the unknown option is deleted (if it
        cannot be helped). But if so, an ERROR log message would be the bare
        minimum to do. People should really not be adding unknown json options
        to the file."

        AND IT CANNOT REALLY BE HELPED. SaveToJSON builds each section from a
        fixed list of AddPair calls, so an unrecognised key is not preserved --
        it is gone the next time anything writes the file, which Preferences
        does on OK. Saying so in the message is the difference between an
        operator losing a line silently and losing one they were warned about.

        THE COMMON CASE IS A TYPO, not an invention: 'hamLibTrace' for
        'hamlibTrace' looks exactly like a setting that is not working, and
        without this there is nothing anywhere that tells them apart.

        ONCE, AT STARTUP. LoadConfig has a dozen call sites -- a profile change
        reloads the store -- and this belongs at the one that happens once. *)
      for i := 0 to store.UnknownKeys.Count - 1 do
         begin
         logger.Error('[Config] settings\tr4w.json: "%s" is not a setting this ' +
                      'build knows. It is IGNORED, and it will be REMOVED the ' +
                      'next time settings are saved.',
                      [store.UnknownKeys[i]]);
         end;

      // Published BEFORE the profile check: whether TR4W offers a TCI server
      // is a station-wide decision and does not depend on a profile
      // resolving, which is a separate failure with its own message.
      RadioLibraryTCIServerEnabled := store.TCIServerEnabled;

      // The other TCI settings, which the server reads from globals at the
      // point of use.  These used to arrive through CFGCA from tr4w.ini; the
      // rows are csJSON now, which makes CheckCommand inert for them, so THIS
      // is the only thing that sets them at startup.  Same shape as the
      // csJSON radio rows: retiring the ini row and writing the applier are
      // one change, because a retired row with no applier is silent.
      TR4W_TCI_DEBUG          := store.TCIDebug;
      TR4W_TCI_MAX_TX_SECONDS := store.TCIMaxTxSeconds;

      RadioLibraryTCIPort    := store.TCIPort;
      RadioLibraryTCIBindAll := store.TCIBindAll;

      // The effective server port, exactly as startup resolves it (0 = the
      // server's default).  A TCI radio's own port 0 is ITS registered
      // default (DefaultTCIServerPort), which happens to be the same number
      // today but is not the same fact.
      tciServerPort := RadioLibraryTCIPort;
      if tciServerPort <= 0 then
         begin
         tciServerPort := TCI_SERVER_DEFAULT_PORT;
         end;
      RadioLibraryTCIClashingRadio :=
         TCIRadioUsingServerPort(store, tciServerPort,
                                 DefaultTCIServerPort);

      // APPLIED AT STARTUP, and all three of these were missing -- the store
      // held the values, Preferences displayed them, and the program never
      // received them until the operator opened Preferences and saved.  Which
      // is the exact silent failure csJSON is documented to cause without an
      // applier; I wrote the appliers and then did not call them.
      ApplyLoggingSettings(store);
      // BEFORE ApplyStoredCommands, not after: it carries a migrated command's
      // value out of tr4w.ini and into the store, and the apply below is what
      // then puts it into force on this very run.
      SeedMigratedCommandsFromIni(store);
      ApplyStoredCommands(store);
      ApplyBandPlan(store);
      ApplyElementColors(store);
      ApplyActiveCluster(store);

      (* THE RADIO LIBRARY FROM tr4w.ini's [Radio] SECTION (issue 443). Here,
        at start-up, because the only other seeding was Preferences' first-run
        branch -- reached only when tr4w.json is absent -- and the removal
        prompt (uLegacyIniPrompt) could delete the ini first: a station
        converted with tr4wconvert then started with radio=NONE and lost its
        radio and keyer settings. Before the profile check below, so the seeded
        Default profile is applied on this very run. Written back at once, like
        the keyer seed, because the prompt asks the FILE whether the radios
        arrived; a refused save leaves the ini's radios unmigrated on disk, and
        the prompt then does not offer. *)
      if SeedRadioLibraryFromLegacyIni(store) > 0 then
         begin
         if not SaveConfig(RadioStoreFileName, store, keyers, nil) then
            begin
            logger.Warn('[Radios] the migrated radio library could not be saved ' +
                        'to %s -- it is used for this run and seeded again next start',
                        [RadioStoreFileName]);
            end;
         end;

      (* THE STATION'S OLD FREQUENCY POLL RATE ONTO EVERY RADIO THAT HAS NONE
        (issue 235 step 3). After the ini seed, so a rate still only in
        tr4w.ini -- now in the store's bucket -- is seen; before the profile
        check, so a station with no active profile still migrates. Written
        back at once, like the keyer seed below, because the settings section
        that held the old value drops it on its next save. Nothing is written
        when the old rate is the default: an absent member reads as the
        default, so the file is already right -- which is also what keeps
        /EXPORT from writing the corpus fixture. *)
      SeedFrequencyPollRatesAtStartup(store, keyers);
      StateTwoRadioModeAtStartup(store, keyers);
      {$IFDEF LINUX}
      KeepPermanentPortNamesAtStartup(store, keyers);
      {$ENDIF}

      // The rotator library.  ConfigureRotators seeds one rotator from the
      // legacy ROTATOR TYPE / ROTATOR PORT when the library is empty, so a
      // station that has never opened the Rotators page keeps working -- and
      // there is still only ONE code path, which is what made the old
      // `case ActiveRotatorType of` safe to delete outright rather than keep
      // as a fallback.
      uRotatorControl.ConfigureRotators(store);

      // The keyer library, for the same reason and at the same point.  Written
      // back immediately: the seed is only useful if Preferences can see it,
      // and Preferences loads the file rather than sharing this store.
      if SeedKeyerLibraryFromLegacy(keyers) then
         begin
         logger.Info('[Keyers] seeded "%s" from the legacy WinKeyer settings',
                     [keyers.Keyer(0).Name]);
         SaveConfig(RadioStoreFileName, store, keyers, nil);
         end;

      profile := store.ActiveProfile;
      if profile = nil then
         begin
         logger.Debug('[Startup] radio library has no active profile -- leaving the [Radio] keys alone');
         Exit;
         end;

      // Both slots must resolve before anything is written.  A half-applied
      // profile at startup would leave the station matching neither the library
      // nor the ini, which is the exact confusion this whole change is about.
      for slot := 1 to 2 do
         begin
         if Trim(profile.RadioNameForSlot(slot)) = '' then
            begin
            Continue;
            end;
         if store.FindRadio(profile.RadioNameForSlot(slot)) = nil then
            begin
            aError := Format('Profile "%s" refers to radio "%s", which does not exist',
                             [profile.Name, profile.RadioNameForSlot(slot)]);
            logger.Warn('[Startup] %s -- leaving the [Radio] keys alone', [aError]);
            Result := False;
            Exit;
            end;
         end;

      (* AFTER BOTH SLOTS RESOLVE, so a profile that could not be applied
        never turns the radios off -- see RadioLibraryConnectAtStartup. *)
      RadioLibraryConnectAtStartup := ProfileConnectsAtStartup(profile);
      if not RadioLibraryConnectAtStartup then
         begin
         logger.Info('[Startup] profile "%s" does not connect its radios at ' +
                     'startup -- Activate or Reset Radio Ports connects them',
                     [profile.Name]);
         end;

      // Once, across both slots -- see ApplyKeyersForProfile.  This is the path
      // that matters: the WK command rows are csJSON and inert, so a normal
      // start configures the WinKeyer here or not at all.
      ApplyKeyersForProfile(keyers, profile);

      previousCATWTR := CATWTR;
      try
         for slot := 1 to 2 do
            begin
            if slot = 1 then
               begin
               CATWTR := @Radio1;
               end
            else
               begin
               CATWTR := @Radio2;
               end;

            radioDef := store.FindRadio(profile.RadioNameForSlot(slot));
            // nil for an empty slot, which the renderer treats as "clear it" --
            // necessary, or the slot keeps whatever was last in the ini.
            //
            // aPersist=False: CONFIGURE, do not persist.  The library is
            // already the record, so writing a copy of it into tr4w.ini on
            // every start would be writing to disk purely to set globals --
            // and it would fail silently on a read-only program directory.
            // It also means a start CANNOT damage the operator's ini.
            ApplyRadioToSlot(radioDef, slot, profile,
                             KeyerDeviceForSlot(keyers, profile, slot) <> nil);
            end;

         // No GroupRadioIniKeys: nothing was written to group.
      finally
         CATWTR := previousCATWTR;
      end;

      // NOTHING COMPARES AGAINST THE INI ANY MORE.  This used to read
      // RADIO ONE CONTROL PORT back and warn when it disagreed with the
      // library, which made sense while the [Radio] keys were still being
      // written.  Nothing has written them since 2026-08-21, so a
      // difference now means only that the operator has an old file, and
      // saying so on every start is noise rather than information.
      logger.Info('[Startup] radio profile "%s" applied from the library',
                  [profile.Name]);
   finally
      keyers.Free;
      store.Free;
   end;
end;

{ --------------------------------------------------------- port conflicts - }

// A serial port value that actually names a port.  '' and 'NONE' do not, and
// treating them as ports would report a conflict on every station that leaves
// a keyer line unset -- the false positive that trains people to ignore the
// warning.
function IsRealPort(const aPort: string): boolean;
begin
   Result := (Trim(aPort) <> '') and (not SameText(Trim(aPort), PORT_NONE));
end;

function DescribePortUsers(const aStore: TRadioConfigStore;
                           const aKeyers: TKeyerConfigStore;
                           const aPort, aExceptKeyerId: string): string;
var
   wanted, first, lastName: string;
   count, i: integer;
   radio: TRadioDefinition;

   procedure Ask(const aTheirPort, aName: string);
   begin
      if SameDeviceName(DeviceNameFromStoredPort(aTheirPort), wanted) and
         (aName <> lastName) then
         begin
         lastName := aName;
         Inc(count);
         if count = 1 then
            begin
            first := aName;
            end;
         end;
   end;

begin
   Result := '';
   wanted := DeviceNameFromStoredPort(aPort);
   if wanted = '' then
      begin
      Exit;
      end;
   first := '';
   lastName := '';
   count := 0;
   if aKeyers <> nil then
      begin
      for i := 0 to aKeyers.KeyerCount - 1 do
         begin
         if not UnicodeSameText(aKeyers.Keyer(i).Id, aExceptKeyerId) then
            begin
            Ask(aKeyers.Keyer(i).Port, aKeyers.Keyer(i).Name);
            end;
         end;
      end;
   if aStore <> nil then
      begin
      for i := 0 to aStore.RadioCount - 1 do
         begin
         radio := aStore.Radio(i);
         if radio.Transport = rtSerial then
            begin
            Ask(radio.ControlPort, radio.Name);
            end;
         (* The same radio's CAT and keyer on one port are one user. *)
         Ask(radio.KeyerOutputPort, radio.Name);
         end;
      for i := 0 to aStore.RotatorCount - 1 do
         begin
         Ask(aStore.Rotator(i).ControlPort, aStore.Rotator(i).Name);
         end;
      end;
   if count = 1 then
      begin
      Result := UnicodeFormat(SPortUsedBy, [first]);
      end
   else if count > 1 then
      begin
      Result := UnicodeFormat(SPortUsedByAndMore, [first, count - 1]);
      end;
end;

function DescribeTwoWinKeyers(const aKeyers: TKeyerConfigStore;
                              const aProfile: TStationProfile): string;
var
   keyer1, keyer2: TKeyerDefinition;
begin
   Result := '';
   keyer1 := KeyerDeviceForSlot(aKeyers, aProfile, 1);
   keyer2 := KeyerDeviceForSlot(aKeyers, aProfile, 2);
   if (keyer1 <> nil) and (keyer1.Kind = kkWinKeyer) and
      (keyer2 <> nil) and (keyer2.Kind = kkWinKeyer) and
      (keyer1 <> keyer2) then
      begin
      Result := UnicodeFormat(SProfileTwoWinKeyers,
                              [aProfile.Name, keyer1.Name, keyer2.Name]);
      end;
end;

function DescribePortConflicts(const aStore: TRadioConfigStore;
                               const aProfile: TStationProfile;
                               const aKeyers: TKeyerConfigStore): string;
var
   radio1, radio2: TRadioDefinition;
   winKeyer, slotDevice: TKeyerDefinition;
   rotator: TRotatorDefinition;
   slot, i: integer;

   procedure Note(const aText: string);
   begin
      if Result <> '' then
         begin
         Result := Result + sLineBreak;
         end;
      Result := Result + aText;
   end;

   // CAT and keyer on the SAME port within one radio is not a conflict -- that
   // is CW by CAT, or a keyer sharing the CAT cable's control lines, and both
   // are normal.  Between two different radios it is.
   procedure CheckAcross(const aLabel1, aPort1, aLabel2, aPort2: string);
   begin
      if IsRealPort(aPort1) and SameDeviceName(aPort1, aPort2) then
         begin
         Note(Format('%s and %s both use %s', [aLabel1, aLabel2, ShownDeviceName(aPort1)]));
         end;
   end;

   (* THE WINKEYER AGAINST ONE SLOT'S RADIO.  Unlike a radio's own keyer line,
     a WinKeyer sharing its radio's CAT port IS a conflict: both open the port
     exclusively.  The radio's keyer output port counts only when the slot does
     not name a keyer device -- naming one leaves that port unopened
     (uRadioConfigLegacyMap.KeyerPortForSlot). *)
   procedure CheckWinKeyerAgainst(const aRadio: TRadioDefinition; const aSlot: integer);
   begin
      if aRadio = nil then
         begin
         Exit;
         end;
      if aRadio.Transport = rtSerial then
         begin
         CheckAcross(winKeyer.Name, winKeyer.Port,
                     aRadio.Name + ' CAT', aRadio.ControlPort);
         end;
      if KeyerDeviceForSlot(aKeyers, aProfile, aSlot) = nil then
         begin
         CheckAcross(winKeyer.Name, winKeyer.Port,
                     aRadio.Name + ' keyer', aRadio.KeyerOutputPort);
         end;
   end;

   (* A ROTATOR THAT TURNS AGAINST ONE SLOT'S RADIO (issue 334): it opens its
     port exclusively, like a WinKeyer. A rotator reached over the network names
     no port. *)
   procedure CheckRotatorAgainst(const aRadio: TRadioDefinition; const aSlot: integer);
   begin
      if aRadio = nil then
         begin
         Exit;
         end;
      if aRadio.Transport = rtSerial then
         begin
         CheckAcross(rotator.Name, rotator.ControlPort,
                     aRadio.Name + ' CAT', aRadio.ControlPort);
         end;
      if KeyerDeviceForSlot(aKeyers, aProfile, aSlot) = nil then
         begin
         CheckAcross(rotator.Name, rotator.ControlPort,
                     aRadio.Name + ' keyer', aRadio.KeyerOutputPort);
         end;
   end;

begin
   Result := '';
   if (aStore = nil) or (aProfile = nil) then
      begin
      Exit;
      end;

   radio1 := aStore.FindRadioById(aProfile.Radio1Id);
   radio2 := aStore.FindRadioById(aProfile.Radio2Id);

   (* THE WINKEYER FIRST, because it can collide with a single radio.  The
     first one the slots name, as ApplyKeyersForProfile uses: TR4W drives one
     WinKeyer. *)
   winKeyer := nil;
   for slot := 1 to 2 do
      begin
      slotDevice := KeyerDeviceForSlot(aKeyers, aProfile, slot);
      if (slotDevice <> nil) and (slotDevice.Kind = kkWinKeyer) then
         begin
         winKeyer := slotDevice;
         Break;
         end;
      end;
   if winKeyer <> nil then
      begin
      CheckWinKeyerAgainst(radio1, 1);
      CheckWinKeyerAgainst(radio2, 2);
      end;

   for i := 0 to aStore.RotatorCount - 1 do
      begin
      rotator := aStore.Rotator(i);
      if aStore.RotatorIsLive(rotator) then
         begin
         if winKeyer <> nil then
            begin
            CheckAcross(rotator.Name, rotator.ControlPort, winKeyer.Name, winKeyer.Port);
            end;
         CheckRotatorAgainst(radio1, 1);
         CheckRotatorAgainst(radio2, 2);
         end;
      end;

   if (radio1 = nil) or (radio2 = nil) then
      begin
      // One radio cannot collide with itself, and a dangling reference is
      // Validate's business, not this function's.
      Exit;
      end;

   if radio1.Transport = rtSerial then
      begin
      if radio2.Transport = rtSerial then
         begin
         CheckAcross(radio1.Name + ' CAT', radio1.ControlPort,
                     radio2.Name + ' CAT', radio2.ControlPort);
         end;
      CheckAcross(radio1.Name + ' CAT', radio1.ControlPort,
                  radio2.Name + ' keyer', radio2.KeyerOutputPort);
      end;

   if radio2.Transport = rtSerial then
      begin
      CheckAcross(radio2.Name + ' CAT', radio2.ControlPort,
                  radio1.Name + ' keyer', radio1.KeyerOutputPort);
      end;

   CheckAcross(radio1.Name + ' keyer', radio1.KeyerOutputPort,
               radio2.Name + ' keyer', radio2.KeyerOutputPort);
end;


(* THE ONE ROUTE FROM "an operator changed a setting" TO THE STORE.

  uCFG cannot call ApplyPeerCommand -- this unit uses uCFG, not the other way
  round -- so uCFG publishes a hook and this fills it in. Same inversion as
  uSettingsLegacy.ActiveStoreProvider, and for the same reason.

  ApplyPeerCommand is reused rather than reimplemented: it already loads the
  store, applies through CheckCommand with aApplyJSONOwned, saves, and does it
  per call because these arrive when a human changes something.

  EXCEPT A SETTING THE OPEN CONTEST HOLDS (review H3, 2026-11-16). This is an
  operator's own action -- a BOOLSWAP function key, the Auto-CQ dialog -- so
  it takes the band map's rule, live AND station, not the peer's (live only).
  Through ApplyPeerCommand it took the Preferences door, which changed the
  station value alone while the status line reported a live change. *)
function PersistCommandThroughStore(const aCommand, aValue: string): boolean;
begin
   if Settings.StationValueIsKept(aCommand) then
      begin
      Result := ApplyToContestHeldSetting(aCommand, aValue, True);
      Exit;
      end;
   Result := ApplyPeerCommand(aCommand, aValue);
end;

(* ===================================================================== *)
(* What is on the air                                                     *)
(* ===================================================================== *)

var
   gAppliedRadios: TAppliedRadioSnapshot = nil;

function AppliedRadios: TAppliedRadioSnapshot;
begin
   (* Created on first use rather than in initialization: this unit's
     initialization already runs at a point where order matters, and the
     snapshot is wanted the first time a slot is rendered, which is later. *)
   if gAppliedRadios = nil then
      begin
      gAppliedRadios := TAppliedRadioSnapshot.Create;
      end;
   Result := gAppliedRadios;
end;

function ActiveRadioSettingsChanged(const aStore: TRadioConfigStore;
                                    out aWhich: string;
                                    const aKeyers: TKeyerConfigStore): boolean;
var
   profile: TStationProfile;
   slot: integer;
   stored: TRadioDefinition;
   keyerDef: TKeyerDefinition;
begin
   Result := False;
   aWhich := '';

   if aStore = nil then
      begin
      Exit;
      end;

   profile := aStore.ActiveProfile;
   if profile = nil then
      begin
      Exit;
      end;

   for slot := 1 to 2 do
      begin
      stored := aStore.FindRadioById(profile.RadioIdForSlot(slot));
      if AppliedRadios.SlotChanged(slot, stored) then
         begin
         Result := True;
         if stored <> nil then
            begin
            aWhich := stored.Name;
            end
         else
            begin
            aWhich := Format('radio %d', [slot]);
            end;
         Exit;
         end;
      (* HOW CW REACHES THE SLOT is the profile's, not the radio's: changing it
        rebuilds the keyer, which only a full re-apply does.  BY KEYER ID, so a
        rename is not a change (review H6) -- see CWOutputChanged. *)
      if (slot = 1) and
         AppliedRadios.CWOutputChanged(slot, profile.CWOutput1, profile.CWOutput1Id) then
         begin
         Result := True;
         aWhich := Format('radio %d CW output', [slot]);
         Exit;
         end;
      if (slot = 2) and
         AppliedRadios.CWOutputChanged(slot, profile.CWOutput2, profile.CWOutput2Id) then
         begin
         Result := True;
         aWhich := Format('radio %d CW output', [slot]);
         Exit;
         end;
      (* THE DEVICE ITSELF: the same CW output naming a keyer whose port or
        settings changed.  Resolved the way the applier resolves it. *)
      if aKeyers <> nil then
         begin
         keyerDef := KeyerDeviceForSlot(aKeyers, profile, slot);
         if AppliedRadios.KeyerSlotChanged(slot, keyerDef) then
            begin
            Result := True;
            if keyerDef <> nil then
               begin
               aWhich := keyerDef.Name;
               end
            else
               begin
               aWhich := Format('radio %d keyer', [slot]);
               end;
            Exit;
            end;
         end;
      end;
end;

function ApplyActiveSpeedSync(const aStore: TRadioConfigStore): boolean;
var
   profile: TStationProfile;
   slot: integer;
   wanted: boolean;
   value: string;
begin
   Result := False;
   if aStore = nil then
      begin
      Exit;
      end;
   profile := aStore.ActiveProfile;
   if profile = nil then
      begin
      Exit;
      end;

   for slot := 1 to 2 do
      begin
      if slot = 2 then
         begin
         wanted := profile.SpeedSync2;
         end
      else
         begin
         wanted := profile.SpeedSync1;
         end;
      if not AppliedRadios.SpeedSyncChanged(slot, wanted) then
         begin
         Continue;
         end;

      (* THE SAME KEY, THROUGH THE SAME APPLIER the full re-apply uses
        (ApplyRadioToSlot renders 'CW SPEED SYNC' and lands here), so there
        is one place that sets rig^.CWSpeedSync.  It is one flag on the
        running radio: nothing is stopped or reopened. *)
      if wanted then
         begin
         value := 'TRUE';
         end
      else
         begin
         value := 'FALSE';
         end;
      if ApplyJSONOwnedRadioKey(slot, 'CW SPEED SYNC', value, False) then
         begin
         if slot = 1 then
            begin
            AppliedRadios.RecordProfileSlot(slot, wanted, profile.CWOutput1,
                                            profile.CWOutput1Id);
            end
         else
            begin
            AppliedRadios.RecordProfileSlot(slot, wanted, profile.CWOutput2,
                                            profile.CWOutput2Id);
            end;
         logger.Info('[ApplyActiveSpeedSync] radio %d CW speed sync is now %s',
                     [slot, value]);
         Result := True;
         end;
      end;
end;

initialization
   uCFG.PersistCommandValue := @PersistCommandThroughStore;

finalization
   FreeAndNil(gAppliedRadios);

end.
