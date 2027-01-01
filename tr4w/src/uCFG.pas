{
 Copyright Dmitriy Gulyaev UA4WLI 2015.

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
unit uCFG;
{$I tr4w.inc}

{$IMPORTEDDATA OFF}

interface

uses
  uRadioRegistry,  // RadioTypeTokensA + RegisteredCIVAddress. In the INTERFACE
                   // uses because ListParamArray below takes its address.
  uConfigValues,   // Config -- the live values migrated rows write into
  utils_text,
    uCTYDAT,
   uWinKey,
   uYCCCSO2R,
   uGetScores,
   uHamScore,         // Issue #783 -- HAMSCORE config statements
   uStations,
   uRemMults,
   PostUnit,
   LogEdit,
   LogGrid,
   LogSCP,
   TF,
   FCONTEST,
   ZoneCont,
   //Country9,
   CfgCmd,
   LCLType,   // MAXWORD, in the crMax column of the command table
   LogStuff,
   LogK1EA,
   LOGWAE,
   LogDom,
   LOGDVP,
   LogRadio,
   LogDupe,
   LogPack,
   LogCW,
   uNet,
   LogWind,
   uBandmap,
   uTelnet,
   uFunctionKeys,
   Tree,
   VC,
   IdUDPClient,
   IdGlobal,
   Log4D,
   uExternalLoggerBase
   ,
  uTR4WStrings;

(* THE THREE RECORDS THAT DESCRIBED A ROW ARE GONE -- 2026-09-14.

  CFGRecord was twenty fields, and the migration found a destination for every
  one: crCommand is the property path, crAddress and crType are the property,
  crMin/crMax are a subrange type, crP and crA are the setter and
  uSettingsEffects, crJ is a parameter on RegisterModelSetting, and crS was a
  migratory status with no meaning left.

  ArrayRecord and ListParamRecord were the two POSITIONAL side tables a row
  reached by index -- an allow-list of integers, and a list of spellings. A
  bounded setting states its bounds in its type and a token setting registers
  its own vocabulary, so neither has anything left to hold. *)

   //procedure F_MY_GRID;
// Is this command's system of record settings\tr4w.json rather than the ini?
//
// csJSON means the row is INERT: recognised so an old config does not error,
// but not applied and hidden from Ctrl-J.  A writer that still emitted such a
// key would put a value into a file nothing reads, which then looks
// authoritative to the next person who opens it.
//
// Exposed so the RADIO LIBRARY's writer can ask.  That makes csJSON the one
// switch for a migration: add the direct applier, flip the row, and the ini
// writer stops on its own -- rather than a hand-removed Emit that can drift
// out of step with the row it is meant to match (NY4I).
function CommandIsJSONOwned(const aCommand: string): boolean;

{ AN EXPLICIT CONTEST .cfg LINE BEATS THE STORED VALUE, while that contest is
  loaded.

  Startup applies, in order: compiled defaults, the contest .cfg, common
  messages, and finally the JSON store. The store therefore wins BY BEING
  LAST -- right for a station setting, wrong for one a contest deliberately sets.
  LEADING ZEROS is the live example: six real contest configs set it, both
  CQ-WPX files among them, and a serial-number contest asking for leading zeros
  must not be overruled by a station preference.

  This is the station-defaults <- contest-overrides model in its minimal form:
  the .cfg needs no storage of its own, it only needs to be SEEN. A command
  recorded here is skipped by ApplyStoredCommands for this run.

  Reset at the start of each contest .cfg load, so switching contests re-decides
  rather than accumulating. }
procedure NoteCommandFromContestCFG(const aCommand: string);
procedure ClearContestCFGCommands;
function CommandCameFromContestCFG(const aCommand: string): boolean;

(* FindCFGCommand IS GONE with the array it indexed. A command is a NAME
  now, and every question that used to be asked of its row -- what type is
  it, is it read-only, what may it hold -- is asked of the settings object
  instead. *)

// A command's current value as text// A command's current value as text, rendered per its crType/crKind.
function CFGCommandValueAsString(const aCommand: string): string; overload;

(* THE SAME THING, AND WHETHER IT WORKED.

  NOT EVERY COMMAND HAS A VALUE THAT CAN BE WRITTEN DOWN. Some are ACTIONS
  (REMINDER prompts the operator for a time), some are MULTI-VALUED (the
  ctFreqList pair appear once per band-plan entry). The renderer's else arm
  already warns about those and returns '' -- but '' is also a perfectly good
  value for a string setting, so a caller cannot tell the two apart.

  ONE CASE STATEMENT, TWO ENTRY POINTS: the plain function delegates here and
  discards the flag, so the list of renderable types stays in one place. A
  caller that must not store an unrenderable command asks this one. *)
function CFGCommandValueAsString(const aCommand: string;
                                 out aRenderable: boolean): string; overload;

(* THE VALUES A BOUNDED SETTING WILL ACCEPT, as text, in the model's order --
  empty for one that is not bounded, which a UI reads as "use a text box".
  Delegates to the settings object; it is still exported from here because
  Preferences asks by COMMAND NAME. *)
function CFGCommandAllowedValues(const aCommand: string): TArray<string>;

(* WHAT KIND OF CONTROL DOES THIS SETTING WANT? A check box for a boolean, a
  numbers-only box for an integer. Both were the row's crType and are the
  property's TYPE now.

  THE OTHER THREE PREDICATES WENT WITH THE ARRAY, and each for its own reason
  rather than by a sweep:

    CFGCommandIsReadOnly -- crJ 2/3. TSettingBase.ReadOnly says it, set at
      registration, so Preferences reads the flag it already holds.
    CFGCommandIsList     -- a ckList row could not be put in a drop-down
      because its spellings lived in a second positional array. A token
      setting registers its own vocabulary, so those rows are ordinary
      drop-downs and there is nothing left to exclude.
    CFGCommandIsFreqList -- the two accumulating band-plan commands. They are
      not settings at all any more (TryApplyCommandAction), so no generated
      row can name them; the way into the band-plan editor is an explicit
      button on the Band Map page instead of one synthesised from a row. *)
function CFGCommandIsBoolean(const aCommand: string): boolean;
function CFGCommandIsInteger(const aCommand: string): boolean;

// Apply a value to a command and persist it.  Returns False when the value is
// REFUSED, in which case nothing is written -- see the implementation.
(* HOW A [COMMANDS] VALUE IS MADE PERMANENT.

  A HOOK RATHER THAN A CALL, because the direction of the units forbids the
  call: the store lives in uRadioConfigApply, which uses uCFG.

  ASSIGNED AT STARTUP by uRadioConfigApply. Unassigned means "no store", and
  SetCFGCommandValue then applies the value and says out loud that it will not
  survive. *)
type
   TPersistCommandValue = function(const aCommand, aValue: string): boolean;

var
   PersistCommandValue: TPersistCommandValue = nil;

(* DOES THIS SETTING HAVE TO MATCH AT THE OTHER POSITIONS?

  Was the row's crNetwork byte, and it is a list of names here -- the question
  belongs to the MULTI-OP PROTOCOL ("do the desks have to agree about this")
  rather than to the setting. SetCFGCommandValue and ApplyContestEdit announce
  a change to peers when the answer is yes, through ShareWithPeers, and so does
  PREFERENCES since issue 315 (2026-11-16) -- through the noted-change pair
  below, once per explicit save. TModelSetting and ApplyAndStoreCommand
  themselves still send nothing: a multi-op peer's value comes through
  ApplyAndStoreCommand too. TSettingBase.Broadcast, which this used to name,
  is gone. *)
function CommandIsSharedWithPeers(const aCommand: string): boolean;

(* A SETTING THAT BELONGS TO ONE POSITION (issue 315, NY4I 2026-11-19): its
  band, its mode, its operator's CW keying. A peer's value for one of these
  is never applied, even from an older build that still sends it. *)
function CommandIsOnePositionsOwn(const aCommand: string): boolean;

(* WHAT THE OPERATOR IS TOLD WHEN A SHARED VALUE CANNOT GO ON THE WIRE (issue
  315). '' unless aCommand is shared with peers AND the value is more BYTES
  than a parameter packet carries (uNet.ParameterFitsTheWire). It does not
  ask whether the link is up -- a value entered offline is told at entry, not
  never. Pure: no status line, no log, so a test reads it. *)
function SharedSettingNotSentText(const aCommand, aValue: string): string;

(* ANNOUNCE A CHANGED VALUE TO THE OTHER POSITIONS, if the setting is shared.
  A value too long for the packet is kept here as it was typed, and the
  operator is told on the status line whatever the link state; the packet is
  then refused (and logged) by SendParameterToNetwork. The one place this is
  decided, for SetCFGCommandValue and ApplyContestEdit. *)
procedure ShareWithPeers(const aCommand, aValue: string);

(* A PREFERENCES EDIT REACHES THE OTHER POSITIONS -- issue 315, 2026-11-16.

  NY4I: "If no settings are sent to the network, that is an oversight. D7 had
  the concept of sending settings to the network." D7 did it with a "Send to
  network" button in its options dialog; this does it on the explicit save.

  WHY NOTED, NOT SENT AS IT IS SET. A setting may be written more than once in
  one Save, and one that is refused is not sent at all. So the Preferences doors (a bound control's save, and
  TPrefsForm.ApplyIfChanged for a hand-wired one) NOTE a shared command just
  BEFORE they apply it, and TPrefsForm.SaveStore sends what was noted.

  WHAT IS SENT is the LIVE value at the save, and only when it differs from
  the live value at the first note. So an edit typed and typed back sends
  nothing, and a station edit of a setting the open contest holds
  (TR4WSettings.StationValueIsKept: the kept station value changes, the live
  one does not) sends nothing -- the peers apply a shared value LIVE, and this
  position is not using the new one.

  NEVER ECHOED. A peer's value arrives through ApplyPeerCommand, which never
  notes and which FORGETS a pending note for the same command: the peer's
  value is now the live one here, and sending it back is noise at best.
  ApplyAndStoreCommand (which ApplyPeerCommand also calls) does not note.

  NOT RE-SENT ON LINK-UP: an edit saved while the link is down is told (the
  notice, if too long) and then lost to the peers, as every other share is.
  Main thread only: Preferences and the network parse both run there. *)
procedure NoteSharedPreferenceChange(const aCommand: string);
function SharedPreferenceChangePending(const aCommand: string): boolean;
procedure ForgetSharedPreferenceChange(const aCommand: string);
procedure ShareNotedPreferenceChanges;

function SetCFGCommandValue(const aCommand, aValue: string): boolean;

(* RunCommandRedrawProc IS GONE, and so is the hazard it embodied.

  It ran CommandsProcArray[crP] -- a hand-typed index into a positional array
  of untyped Pointers, so a wrong number compiled and called the wrong
  handler. That happened here: EXTERNAL LOGGER ENABLED carried crA: 23, the
  WSJT-X hook.

  A PROPERTY SETTER CANNOT POINT AT THE WRONG HANDLER, and it runs however
  the value was set rather than only when CheckCommand applied a row -- which
  is why a config file used to repaint the band map and a menu toggle did
  not. See uSettingsEffects. *)

//function F_ICOM_RESPONSE_TIMEOUT: boolean;
procedure UpdateDebugLogLevel;
//function F_SETPARALLELPORT: boolean;

const
   ICOM_FILTER_WIDTH: array[0..03] of integer = (0, 1, 2, 3);
   SCP_MINIMUM_LETTERS_ARRAY: array[0..03] of integer = (0, 3, 4, 5);
   AUTO_SEND_CHARACTER_COUNT_ARRAY: array[0..06] of integer = (0, 1, 2, 3, 4, 5,
      6);
   AUTO_QSL_INTERVAL: array[0..06] of integer = (0, 1, 2, 3, 4, 5, 6);
   CW_SPEED_INCREMENT: array[1..10] of integer = (1, 2, 3, 4, 5, 6, 7, 8, 9,
      10);
   MULT_REPORT_MINIMUM_BANDS_ARRAY: array[0..02] of integer = (2, 3, 4);
   //FilterBandMap                         : array[0..02] of pchar = ('OFF','CW','Digital');
   (* RECORDER_BITRATE_ARRAY and RECORDER_SAMPLERATE_ARRAY went 2026-09-19:
     the MP3 recorder's allow-lists, unreferenced since the recorder was
     deleted and its last settings retired. *)

   CAT_BAUDRATE_ARRAY: array[0..07] of integer = (1200, 2400, 4800, 9600, 19200,
      38400, 57600, 115200); // [AGENT] Add 230400, 460800, and 921600 when working here.
   DITDAHRATIO_ARRAY: array[0..03] of integer = (3, 4, 5, 6);
   LEADING_ZEROS_ARRAY: array[0..03] of integer = (0, 1, 2, 3);

(* THE FOUR POSITIONAL TABLES ARE GONE -- 2026-09-14.

  ArrayRecordArray (16 slots), ListParamArray (54), AdditionalProcsArray (25)
  and CommandsProcArray (13). Every one was reached by an INDEX WRITTEN BY
  HAND into a row's crAddress, crA or crP, which is why a freed slot had to be
  nil'd rather than removed: deleting an entry shifted every index above it
  and silently repointed other settings at the wrong variable, the wrong
  allow-list or the wrong handler. That is not a hypothetical -- EXTERNAL
  LOGGER ENABLED carried crA: 23, the WSJT-X hook, and CATEGORY-OVERLAY
  carried the transmitter slot's index, so every overlay line was refused.

  WHAT REPLACED EACH: an allow-list is a subrange type or a registered
  vocabulary; a spelling list belongs to the subsystem that owns the enum; a
  redraw hook is the property's setter; an "additional proc" is an effect in
  uSettingsEffects, which runs however the value was set.

  THE MP3 RECORDER'S LAST TWO DECLARATIONS WENT WITH THEM. They existed only
  to keep two withdrawn rows VALID, because ListParamArray's lpVar was
  dereferenced with no nil check. Nothing read them; the recorder itself went
  on 2026-09-07 and recording is QSOCapture's job. *)

   //  CFGKindStringArray                    : array[CFGKind] of PChar = ('Supported', 'Supported', 'Supported', 'Supported', 'Supported', 'Added', 'Removed', 'Not supported');

var
   CMD: ShortString;
   (* THE THREE WSJT-X BOOLEANS ARE GONE (2026-09-12) -- Settings.Wsjtx in
     uSettingsModel, with the two in logstuff.pas that went with them. *)
   (* SpotCollectorEnabled MOVED, 2026-09-10 -- Settings.SpotCollector.Enabled
     in uSettingsModel.  Its default moved into that class's constructor. *)
   (* CTYUpdateCheckOnStartup MOVED, 2026-09-12 --
     Settings.Country.UpdateCheckOnStartup. *)

(* CommandsArraySize IS GONE, and it is the most eloquent thing in the file's
  history: a constant that counted the rows by ADDING UP EVERY FEATURE EVER
  ADDED, then subtracting every group that left. It started at 415 and the
  subtractions -- each one a group of settings arriving in uSettingsModel --
  took it to zero on 2026-09-14. An array of size zero is illegal, which is
  how the compiler said the migration was finished. *)


   (* CFGCA IS GONE -- 2026-09-14, and this is what the whole migration was for.

     It was a table of up to 415 rows: a command name, a bare pointer to a
     global, a type byte, two hook indices and a status. Every one of those
     fields restated something the compiler already knew, and a wrong index
     compiled silently -- EXTERNAL LOGGER ENABLED once carried crA: 23, which
     is the WSJT-X hook.

     WHERE EVERYTHING WENT:

       a SETTING          a published property on Settings, its bounds a
                          subrange type and its side effect in the setter
       a SUBSYSTEM'S      a token on the setting plus the subsystem's own
       vocabulary         table -- radios, keyers, rotators, multipliers
       a COMMAND          TryApplyCommandAction: the three that accumulate,
                          and the one that is a bare instruction
       LIVE STATE         a setting for what was configured and a global for
                          what the session is doing, mirrored per config read
       a WITHDRAWN name   RETIRED_COMMANDS -- accepted, logged once, ignored
       a STORE'S value    OWNED_BY_A_STORE -- accepted here, applied there

     CheckCommand still exists and still means the same thing to a config
     file. What it no longer has is a table to scan.

     IT TAKES STRINGS (issue 302, 2026-11-12). It took ShortStrings, and
     every caller narrowed its command and value to fit -- so a value longer
     than 255 characters was cut in silence before any check saw it, and a
     value went through AnsiString on the way. Nothing in the body needed
     the ShortString except ADD DOMESTIC COUNTRY, which converts at its one
     call. A caller that holds a ShortString passes it and it widens. *)
function CheckCommand(const Command: string; const CustomCMD: string;
                      const aApplyJSONOwned: boolean = False): boolean;

(* A VALUE FOR A COMMAND THE SETTINGS OBJECT OWNS, from a trusted caller --
  CheckCommand's owned arm, lifted out (issue 293) when CheckCommand still
  took ShortStrings that cut a value at 255 characters. CheckCommand takes
  strings now (issue 302) and calls this. A refusal is logged, and a
  secret's value never is (ValueForLog). The caller must have asked
  Settings.OwnsCommand. *)
function ApplyOwnedSetting(const aCommand, aValue: string): boolean;

(* ONE COMMAND THAT THE CONTEST STATED -- a contest .cfg line, a New Contest
  choice, or a row of the contest's own log on reopen.

  A STATION FACT (MY STATE, MY ZONE, MY GRID...; see uSettingsModel.
  TStationFact) BECOMES THIS CONTEST'S OVERRIDE and the station's value is not
  touched -- design 7.12. It used to be written INTO the station's settings,
  and the next SaveSettings of the session carried the contest's value into
  settings\tr4w.json. Every other command is CheckCommand with
  aApplyJSONOwned = True, exactly what these three channels already did.

  THE ONE ROUTE FOR ALL THREE CHANNELS, so the rule cannot be applied by one
  and forgotten by another. A refused value is reported here. *)
function ApplyContestStatement(const aCommand, aValue: string): boolean;

(* THE OPERATOR EDITS THE OPEN CONTEST'S OWN VALUE -- Tools > Edit Cabrillo
  Summary's category rows (NY4I, 2026-11-15: a contest-parameter edit changes
  that contest only). ApplyContestStatement, then a peer is told if the
  setting is shared. NOTHING IS WRITTEN TO settings\tr4w.json -- neither the
  settings section nor the legacy `commands` bucket, which SetCFGCommandValue
  writes. The caller records the statement in the contest database
  (uLogStore.LogStoreRecordContestStatement). *)
function ApplyContestEdit(const aCommand, aValue: string): boolean;
(* ~~CommandIsSingleValued~~ -- DELETED 2026-09-19 WITH THE INI READ.

  Its one caller was LogCfg's duplicate-key report, which fired for
  tr4w.ini and for nothing else: the line loader takes the LAST
  occurrence of a repeated key and the profile API the old config dialog
  used takes the FIRST, so a hand-edited duplicate silently reverted on
  restart.  Startup does not read an ini any more, and tr4wconvert reads
  it through TIniFile -- the first-wins side, and now the only reader --
  so the two spellings can no longer disagree.

  ACCUMULATING_COMMANDS went with it.  Which four commands accumulate is
  still a real property of the vocabulary, and it is still stated where
  it is acted on: TryApplyCommandAction handles exactly those four. *)

(* True when aCommand names a feature TR4W has withdrawn.  Such a command is
  ACCEPTED and does nothing, so an old tr4w.ini or contest .cfg that still
  names it loads without telling the operator their configuration is invalid.

  EXPORTED SO IT CAN BE TESTED.  The list replaced 91 csRem rows, and those
  rows were the only record that these names were ever TR4W commands -- so the
  test that they still resolve is now the only thing standing behind them. *)
function CommandIsRetired(const aCommand: string): boolean;

(* How many withdrawn names are on that list.  For the test's ratchet; there
  is no other reason to ask. *)
function RetiredCommandCount: integer;

(* TRUE THE FIRST TIME A WITHDRAWN NAME IS SEEN THIS SESSION, AND NEVER AGAIN.

  CheckCommand asks it before reporting a withdrawn command, so the log says
  so ONCE PER NAME PER SESSION -- which is what this unit's own summary and
  CLAUDE.md always claimed, and what the code did not do until M10 S2: it
  logged every occurrence. That mattered once seven contest settings were
  retired, because every contest log written before 2026-10-01 stores a row
  for each of them and they are reapplied on every open.

  False for a name that is not withdrawn. Case-insensitive, as the list is.
  Main thread only, like CheckCommand itself. *)
function RetiredCommandFirstSighting(const aCommand: string): boolean;

(* Forget every sighting, so the next one of each name reports again.  For
  the tests; nothing in the program resets a session's sightings. *)
procedure ForgetRetiredCommandSightings;

(* IS THIS A COMMAND A STORE OWNS -- accepted here, applied by whatever
  reads that store.  NOT the same question as CommandIsRetired: these
  settings still work.  See OWNED_BY_A_STORE. *)
function CommandIsOwnedByAStore(const aCommand: string): boolean;

(* How many such names there are.  For the test's ratchet. *)
function StoreOwnedCommandCount: integer;

procedure InitializeStrings;

(* `Changed` WENT WITH THE ARRAY. It was one boolean per row and nothing ever
  indexed it -- checked before deleting: zero references in the tree. *)

implementation
uses uBandFrequency, MainUnit, uAppLogger, SysUtils,   // Issue #997 -- SysUtils for Format/StrPCopy (asm-to-Pascal conversion)
     Classes,              // TStringList -- the noted Preferences edits (issue 315)
     uSettingsModel,      // Settings -- the commands that have left this array
     uContestNames,        // CurrentContestSpelling -- CONTEST's legacy names
     uContestRegistry,     // KnownContests, ContestId -- CONTEST's vocabulary
     uColumnWidthStore,    (* ContestColumnWidths -- where a COLUMN WIDTH line goes *)
     uStationFieldCheck,   (* LicenseYearIsDigits; the Station page's country hook *)
     uInitialExchangeSource, (* InitialExchangeSourceSA -- INITIAL EXCHANGE SOURCE's vocabulary *)
     uStateBridge;      // RefreshWSJTXIndicator -- the box tracks WSJT-X ENABLED

var
   { Commands the CURRENT contest .cfg set explicitly. Single digits in every
     real config measured, so a linear scan is the right shape -- a dictionary
     here would be more code than the problem. }
   gContestCFGCommands: array of string;

procedure ClearContestCFGCommands;
begin
   SetLength(gContestCFGCommands, 0);
   (* AND THE CONTEST'S STATION-FACT OVERRIDES WITH IT -- design 7.12. Both
     record what THIS contest stated, and both are reset at the same two
     moments: before a contest .cfg is read and before the New Contest
     dialog's choices are applied. Two resets kept in step by hand would
     drift; one call cannot. *)
   Settings.My.ClearContestOverrides;
   (* AND THE STATION'S KEPT VALUES GO BACK ONTO THEIR PROPERTIES, for the
     same reason: the contest's statements are being withdrawn. Restored, not
     merely forgotten -- forgetting would leave the contest's value live with
     nothing to stop the next save writing it. *)
   Settings.RevertKeptStationValues;
end;

procedure NoteCommandFromContestCFG(const aCommand: string);
var
   i: integer;
   name: string;
begin
   name := UpperCase(Trim(aCommand));
   if name = '' then
      begin
      Exit;
      end;

   for i := 0 to High(gContestCFGCommands) do
      begin
      if gContestCFGCommands[i] = name then
         begin
         Exit;
         end;
      end;

   SetLength(gContestCFGCommands, Length(gContestCFGCommands) + 1);
   gContestCFGCommands[High(gContestCFGCommands)] := name;
end;

function CommandCameFromContestCFG(const aCommand: string): boolean;
var
   i: integer;
   name: string;
begin
   Result := False;
   name := UpperCase(Trim(aCommand));
   for i := 0 to High(gContestCFGCommands) do
      begin
      if gContestCFGCommands[i] = name then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

function CommandIsRadioLibraryKey(const aCommand: string): boolean; forward;

function CommandIsJSONOwned(const aCommand: string): boolean;
var
   i: integer;
begin
   (* A SETTING THAT HAS LEFT THE ARRAY IS STILL JSON-OWNED, and saying so is
     what keeps the contest-overrides-station model working for it.

     LogCfg asks this question to decide whether a contest .cfg line may be
     applied -- it calls CheckCommand with aApplyJSONOwned = True only when
     the answer is yes (LogCfg.pas:1250). Scanning CFGCA alone answers FALSE
     for a migrated setting, because its row is gone, so a contest .cfg
     setting BAND MAP MULTS ONLY would be accepted and silently ignored.

     That is the half of this pair that is easy to miss: the guard added in
     CheckCommand stops the INI overriding the store, and this stops that
     guard from also muting the CONTEST FILE, which is the one source that is
     supposed to win while its contest is loaded. *)
   if Settings.OwnsCommand(aCommand) then
      begin
      Result := True;
      Exit;
      end;

   (* AND A STORE'S NAMES COUNT TOO. THIS WAS A REGRESSION, 2026-09-14, and
     it broke EVERY RADIO.

     What stood here after the array was deleted was `Result := False`, on
     the reasoning that "a name the settings model does not own is not a
     setting". That is wrong in exactly one direction, and it is the
     direction that matters: the settings model is not the only owner. The
     RADIO, KEYER and CLUSTER LIBRARIES own names too, and their values live
     in settings/tr4w.json just as much as a published property's do.

     WHAT IT COST. uRadioConfigApply.ApplyRadioToSlot dispatches on this
     question -- True means "call the direct applier", False means "push it
     through CheckCommand". With the answer False for RADIO ONE PORT and its
     twenty-six siblings, every key fell through to CheckCommand, whose rows
     had just been deleted, so every one was refused:

         [ApplyRadioToSlot] CFGCA did not accept "POLL RADIO TWO" = "FALSE"
         [Radio 1 config] radio=NONE (no RADIO n TYPE and no RADIO n FACTORY
                          ID configured)  connection=COM0 0 baud 8N2

     A fully configured IC-7100 on COM18 came up as NO RADIO AT ALL. NY4I
     found it on the bench; nothing in the build, the lints, the unit tests
     or the corpus can see it, because none of them configures a radio.

     THE THREE OWNERS, and the question is the same for all three: is this
     command's system of record settings/tr4w.json rather than this file? *)
   Result := CommandIsOwnedByAStore(aCommand)
             or CommandIsRadioLibraryKey(aCommand);
end;

function CFGCommandValueAsString(const aCommand: string): string;
var
   renderable: boolean;
begin
   Result := CFGCommandValueAsString(aCommand, renderable);
end;

function CFGCommandValueAsString(const aCommand: string;
                                 out aRenderable: boolean): string;
begin
   (* A CONFIG VALUE AS TEXT, AND THE SETTINGS OBJECT IS THE ONLY SOURCE.

     The header that stood here described reading the value out of a ROW --
     "crAddress is a bare pointer and crType is what makes it an integer, a
     ShortString or an index into a list", plus a note about a ShortString's
     length byte and a pointer to uOption's fuller copy for Ctrl-J. Every
     clause of that is now false: there is no row, no crAddress, and no
     Ctrl-J. Three local variables went with it (idx, listIdx, p) -- dead the
     moment the body did.

     WHAT IS LEFT IS THE CONTRACT, which has not changed: TryGetByCommand
     renders from RTTI, and aRenderable is False for a property kind it does
     not handle. That distinction is the valuable part -- '' is a legitimate
     value for a string setting, so a caller cannot tell "empty" from
     "cannot be written down" without it, and a setting that reads blank is
     set to blank by the next OK. *)
   aRenderable := True;
   Result := '';

   (* A SETTING THAT HAS LEFT CFGCA -- THE READ HALF.
     -------------------------------------------------------------------
     CheckCommand already resolves these names for WRITING.  Without the
     same arm here the two halves disagree, and the way they disagree is
     the worst possible: a Preferences panel READS blank or False, the
     operator presses OK, and the write path faithfully stores what the
     control was showing.  A setting the operator never touched is turned
     off by opening the page it lives on.

     THAT IS NOT HYPOTHETICAL -- it is what this build did.  Seven
     hand-wired controls in uPrefsForm read through here by name
     (EXTERNAL LOGGER ADDRESS / ENABLED / PORT, MMTTY ENGINE, RADIO TCP
     SERVER PORT, SPOT COLLECTOR ENABLED, YCCC SO2R ENABLE) and every one
     of them had moved to uSettingsModel.  Found by NY4I asking whether
     the deleted rows were still referenced anywhere; the deletion did not
     cause it -- the rows had been stubs with crAddress: nil since
     2026-09-10 -- but it is the same defect either way.

     THE RULE, RESTATED: a migrated name and an unmigrated one are
     disjoint sets, and EVERY path that resolves a command name has to
     know about both.  There are two: this one reads, CheckCommand
     writes. *)
   if Settings.OwnsCommand(aCommand) then
      begin
      aRenderable := Settings.TryGetByCommand(aCommand, Result);
      Exit;
      end;

   (* AND NOTHING ELSE ANSWERS. Every branch that stood below this read a
     row: a ckList index into ListParamArray, a ckArray index into
     ArrayRecordArray, and a crType case dereferencing crAddress as a
     ShortString, an integer or a double.

     THE WHOLE OF IT IS THE PROPERTY'S TYPE NOW, and TryGetByCommand renders
     from RTTI -- which is why aRenderable can still be False: a property
     kind the renderer does not handle reports it rather than returning a
     plausible empty string. That distinction was the expensive one. A
     setting that reads blank is set to blank by the next OK. *)
   aRenderable := False;
end;


function CFGCommandIsBoolean(const aCommand: string): boolean;
begin
   (* Asked by the generated settings panel to choose a CHECK BOX rather than
     a text box. AllowedValues cannot answer it -- a boolean has no allow-list
     -- so without this a boolean renders as a field that accepts "maybe". *)
   Result := Settings.CommandIsBoolean(aCommand);
end;

function CFGCommandIsInteger(const aCommand: string): boolean;
begin
   (* So an integer row gets a NUMBERS-ONLY box. Without it the row is an
     ordinary TEdit that accepts anything: NY4I typed "ewed" into Auto-CQ
     Delay Time (2026-08-18) and the text went to the parser.

     THE '-' QUESTION MOVED WITH IT. The old form was safe because no row
     declared a negative crMin; a subrange type states its own lower bound,
     so a signed setting would be visible in the type rather than having to
     be remembered here. *)
   Result := Settings.CommandIsInteger(aCommand);
end;

function CFGCommandAllowedValues(const aCommand: string): TArray<string>;
begin
   (* ONE SOURCE. This used to enumerate a ckList's spellings out of
     ListParamArray or a ckArray's integers out of ArrayRecordArray, and fell
     back to the model for a migrated name. There is only the model now --
     a subrange's bounds, an enumeration's values, or a vocabulary the
     subsystem registered for a token. *)
   Result := Settings.AllowedValuesForCommand(aCommand);
end;


function SetCFGCommandValue(const aCommand, aValue: string): boolean;
begin
   // VALIDATE FIRST, PERSIST SECOND -- the same order, and for the same reason,
   // as ApplyRadioToSlot: CheckCommand is what moves the value into the live
   // globals AND what runs the row's crA hook and bounds check; the ini write
   // is only what makes it survive a restart.  Writing first would put a value
   // CFGCA rejected into the operator's file, and the next start would stop on
   // it with "Invalid statement in config file".
   //
   (* MULTI-OP SYNC, AND THIS COMMENT WAS WRONG UNTIL 2026-09-10.

     It said "the send side reads crNetwork from the row".  THERE WAS NO SEND
     SIDE.  Nothing in this build filled a TParameterToNetwork or put one on
     the wire -- the record was declared and never used, and its message id
     was never even set.  Only the RECEIVE side survived the LCL conversion,
     so this program has been obeying its peers while telling them nothing.

     D7 sent it from JCTRL2.SendParameterToNetwork and from the Options
     dialog, both of which went with the Win32 windows that held them.  It is
     sent from here now -- a routine every settings screen already goes
     through, rather than from a window that may not be open. *)
   //
   (* THE STRINGS GO TO CheckCommand AS GIVEN (issue 302). They were copied
     into ShortStrings here, which cut a value at 255 characters. *)

   // A csJSON ROW MUST NOT COME THROUGH HERE, and refusing is the only safe
   // answer.  CheckCommand returns TRUE for such a row WITHOUT APPLYING IT
   // (uCFG.pas:1591 -- accepted so an old config does not error, then Exit),
   // so the write below would fire on a value that never reached the global:
   // the setting would not take effect AND tr4w.ini would gain a key nothing
   // reads, which -- as the contract on CommandIsJSONOwned puts it -- 'looks
   // authoritative to the next person who opens it'.
   //
   // Nothing calls this with a csJSON command today (cross-checked across all
   // 230 registered settings, 2026-08-21, zero hits). This is here so that
   // when someone eventually does, it FAILS LOUDLY instead of half-working:
   // the fix is to register the setting with RegisterStoredSetting, which
   // writes the JSON store, rather than RegisterLegacySetting.
   (* csJSON ROWS ARE NO LONGER REFUSED HERE.

     This used to return False for them, because the only thing below was a
     write to tr4w.ini and a csJSON row does not read that file -- so applying
     and "saving" it was a lie. The route below is the JSON store now, which is
     exactly where a csJSON row belongs, so the refusal has nothing left to
     protect.

     It was not harmless while it stood: uAutoCQForm saves AUTO-CQ DELAY TIME
     through here and that row IS csJSON, so every save was refused and logged
     as an error. *)

   Result := CheckCommand(aCommand, aValue);
   if Result then
      begin
      (* PERSISTED THROUGH THE STORE, NOT INTO tr4w.ini.

        The ini write that stood here reached a file this program no longer
        reads: on a migrated station it is empty and read-only, so the value
        applied and was gone on restart -- silently, because
        WritePrivateProfileStringA reports failure through a BOOL nobody
        checked.

        Unassigned hook means there is genuinely nowhere to put it, and that is
        worth saying rather than pretending. *)
      if Assigned(PersistCommandValue) then
         begin
         if not PersistCommandValue(aCommand, aValue) then
            begin
            logger.Error('[SetCFGCommandValue] "%s" NOT applied or NOT saved -- ' +
                         'the configuration store refused it.', [aCommand]);
            (* A NAME THE SETTINGS OBJECT OWNS WAS NOT APPLIED AT ALL (review
              H3, 2026-11-16). CheckCommand, called above without
              aApplyJSONOwned, only ACCEPTS such a name; the store route is
              what applies it. So its refusal is this call's answer, and a
              caller must not report, nor a peer be told, a change that did
              not happen. *)
            if Settings.OwnsCommand(aCommand) then
               begin
               Result := False;
               end;
            end;
         end
      else
         begin
         logger.Warn('[SetCFGCommandValue] "%s" applied but not saved: no ' +
                     'configuration store is available yet.', [aCommand]);
         end;
      end;

   if Result then
      begin
      (* AND TELL THE OTHER POSITIONS, if this setting is shared.

        AFTER the apply and the save, deliberately: a value that was refused,
        or that the store would not keep, must not be announced to a peer as
        though it had taken.  SendParameterToNetwork is a no-op when the link
        is down, which is every single-operator station. *)
      ShareWithPeers(aCommand, aValue);
      end;

   { SAY WHAT CHANGED.  NY4I asked for this (bench queue): a configuration
     that behaves differently after a session gives no account of itself,
     and "which setting moved, and did it take" is the first question
     every support case asks.

     AT DEBUG, not INFO -- a Preferences page can write dozens of rows in
     one OK, and that volume belongs behind a level the operator turns on
     deliberately.

     THE REJECTION IS LOGGED TOO, and is the more valuable half: today a
     value CheckCommand refuses is simply discarded, so a setting the
     operator typed can vanish with nothing anywhere to say why. }
   if logger.IsDebugEnabled then
      begin
      if Result then
         begin
         (* NOT tr4w.ini, WHICH THIS LINE SAID UNTIL 2026-09-19 AND HAD NOT
           MEANT FOR A YEAR.  SetCFGCommandValue writes the property and
           settings\tr4w.json; nothing here has ever written the ini. *)
         (* ValueForLog: a credential's value is never written to the log,
           and DEBUG is the default level. *)
         logger.Debug('[Config] %s = %s (applied and stored)',
                      [aCommand, Settings.ValueForLog(aCommand, aValue)]);
         end
      else
         begin
         logger.Debug('[Config] %s = %s REJECTED by CheckCommand -- not applied, not stored',
                      [aCommand, Settings.ValueForLog(aCommand, aValue)]);
         end;
      end;
end;
var
   TempBand: BandType;
   TempMode: ModeType;
   TempFreq: integer;

   Result1: integer;

(* WHICH SETTINGS GO TO THE OTHER POSITIONS when one of them changes.

  Was the row's crNetwork byte. The list is the fifty names that carried
  crNetwork: 1, minus the ones whose feature has since been withdrawn -- a
  name nothing resolves never reaches SetCFGCommandValue, so a stale entry is
  inert rather than wrong, but there is no reason to carry one.

  WHY A LIST AND NOT A FLAG ON THE PROPERTY: the answer belongs to the
  MULTI-OP PROTOCOL, not to the setting -- it is "do the positions have to
  agree about this", which is a statement about a contest being logged at
  several desks. That question is being answered properly by the new
  multi-station work; until then this is the same answer the rows gave,
  written once where it can be read.

  SEVEN LEFT AT M10 S2 (2026-10-14): QSO POINT METHOD, EXCHANGE RECEIVED,
  INITIAL EXCHANGE and the four multiplier commands are retired
  (RETIRED_COMMANDS). This build neither sends them nor applies them; an
  older peer that still sends one lands in CheckCommand's withdrawn arm and
  is ignored.

  BACKUP LOG FILE NAME LEFT ON 2026-10-25 (issue #98 step 2). It is a second
  name of BACKUP DESTINATION now, a folder on THIS machine -- a Mac path means
  nothing on a Windows peer -- and sending a folder under the old name would
  make an older peer write its backup to a FILE called after the folder.

  SEVEN LEFT ON 2026-11-16 (issue 315), when Preferences began to send: BAND,
  MODE, CODE SPEED, CW TONE, WEIGHT, FARNSWORTH ENABLE and FARNSWORTH SPEED.
  NY4I: D7 shared "settings that affect the entire operation", and "some
  settings were shared to the network that should not have been". These are
  one POSITION'S: BAND and MODE are its operating band and mode (the effects
  assign ActiveBand and ActiveMode), so sending one would move every other
  position; the five CW values are the operator's own keying. No window sent
  them before Preferences could (a BOOLSWAP function key on FARNSWORTH ENABLE,
  through SetCFGCommandValue, was the one route). A peer running an older build may still
  send them; the receive side refuses them (CommandIsOnePositionsOwn).

  RULED BY NY4I 2026-11-19 (issue 315), AND DONE:
    - CONTEST left (on a peer it would switch the contest mid-session), as did
      MY CONTINENT and INITIAL EXCHANGE CURSOR POS (per station).
    - The thirteen names that resolved to nothing (COPY FILES, CQ MENU, DISPLAY
      REFRESH, DVK PORT, HOUR OFFSET, ICOM COMMAND PAUSE, INPUT CONFIG FILE,
      MULTIPLIER ITEM WIDTH, PADDLE PORT, the four TAIL END names) and
      CONNECTION COMMAND left. (The four TAIL END names were then withdrawn
      outright, 2026-11-22, issue 60: they are in RETIRED_COMMANDS.)
    - The contest-wide settings that affect scoring, the log or Cabrillo were
      ADDED (QSO POINTS .., MULT BY .., QSO BY .., QTC .., TEN MINUTE RULE ..).
    - NOT shared, on purpose: the contest's messages (QSL, QSO BEFORE, CALL OK
      NOW, QUICK QSL), AUTO DUPE ENABLE CQ / S AND P and EXCHANGE MEMORY
      ENABLE. NY4I: operator-specific.
    - Shared values are sent when an operator CHANGES one, never re-sent when
      the link comes up (NY4I: only upon request; no request path exists).
    - The RECEIVING side refuses the seven per-station names above, even from
      an older peer: CommandIsOnePositionsOwn, asked by uNet's parameter arm. *)
const
   SHARED_WITH_PEERS: array[0..42] of string = (
      'CATEGORY-ASSISTED',
      'CATEGORY-BAND',
      'CATEGORY-MODE',
      'CATEGORY-OPERATOR',
      'CATEGORY-OVERLAY',
      'CATEGORY-POWER',
      'CATEGORY-TRANSMITTER',
      'CONTEST NAME',
      'CONTEST TITLE',
      'COUNT DOMESTIC COUNTRIES',
      'CUSTOM INITIAL EXCHANGE STRING',
      'DIGITAL MODE ENABLE',
      'DOMESTIC FILENAME',
      'HF BAND ENABLE',
      'INITIAL EXCHANGE FILENAME',
      'INITIAL EXCHANGE OVERWRITE',
      'LITERAL DOMESTIC QTH',
      'MINITOUR DURATION',
      'MULT BY BAND',
      'MULT BY MODE',
      'MULT REPORT MINIMUM BANDS',
      'MULT SHEET AUTO RESET',
      'MULTIPLE BANDS',
      'MULTIPLE MODES',
      'QSL MODE',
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
      'R150S MODE',
      'RFOBL MODE',
      'SINGLE BAND SCORE',
      'SPRINT QSY RULE',
      'TEN MINUTE RULE',
      'VHF BAND ENABLE',
      'WARC BAND ENABLE');

function CommandIsSharedWithPeers(const aCommand: string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := Low(SHARED_WITH_PEERS) to High(SHARED_WITH_PEERS) do
      begin
      if UnicodeSameText(SHARED_WITH_PEERS[i], aCommand) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

function CommandIsOnePositionsOwn(const aCommand: string): boolean;
const
   OWN: array[0..6] of string = (
      'BAND', 'MODE', 'CODE SPEED', 'CW TONE', 'WEIGHT',
      'FARNSWORTH ENABLE', 'FARNSWORTH SPEED');
var
   i: integer;
begin
   Result := False;
   for i := Low(OWN) to High(OWN) do
      begin
      if UnicodeSameText(OWN[i], aCommand) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

function SharedSettingNotSentText(const aCommand, aValue: string): string;
begin
   Result := '';
   if not CommandIsSharedWithPeers(aCommand) then
      begin
      Exit;
      end;
   Result := ParameterNotSentText(aCommand, aValue);
end;

procedure ShareWithPeers(const aCommand, aValue: string);
var
   notice: string;
begin
   if not CommandIsSharedWithPeers(aCommand) then
      begin
      Exit;
      end;

   (* TOLD AT ENTRY, LINK UP OR DOWN (issue 315; NY4I: "Shouldn't we give an
     indication when a 255 setting is entered"). Nothing is cut: the value
     stays here whole, and the other positions keep theirs. This is the only
     operator notice for it -- SendParameterToNetwork refuses and logs, and
     no longer speaks to the operator itself, so a connected station is not
     told twice. *)
   notice := SharedSettingNotSentText(aCommand, aValue);
   if notice <> '' then
      begin
      if logger <> nil then
         begin
         logger.Warn('[Config] %s', [notice]);
         end;
      QuickDisplayError(notice);
      end;

   SendParameterToNetwork(aCommand, aValue);
end;

var
   (* THE PREFERENCES EDITS NOT YET SENT: one entry per shared command,
     'COMMAND=<live value at its first note>', added with Add and read with
     Names/ValueFromIndex -- never the Values[] setter, which deletes an entry
     whose value is ''. Created on the first note; freed at finalization. *)
   gNotedSharedChanges: TStringList = nil;

procedure NoteSharedPreferenceChange(const aCommand: string);
begin
   if not CommandIsSharedWithPeers(aCommand) then
      begin
      Exit;
      end;
   if gNotedSharedChanges = nil then
      begin
      gNotedSharedChanges := TStringList.Create;
      end;
   (* THE FIRST NOTE'S VALUE IS THE ONE COMPARED: a later note must not
     move the baseline, or "50" typed over "5" would compare against "5". *)
   (* THE LIST HOLDS UTF-8, as a TStringList does: a value with a letter outside
     the ANSI page (a contest title) must survive the round trip. *)
   if gNotedSharedChanges.IndexOfName(UTF8Encode(aCommand)) >= 0 then
      begin
      Exit;
      end;
   gNotedSharedChanges.Add(UTF8Encode(aCommand + '=' + CFGCommandValueAsString(aCommand)));
end;

function SharedPreferenceChangePending(const aCommand: string): boolean;
begin
   Result := (gNotedSharedChanges <> nil) and
             (gNotedSharedChanges.IndexOfName(UTF8Encode(aCommand)) >= 0);
end;

procedure ForgetSharedPreferenceChange(const aCommand: string);
var
   i: integer;
begin
   if gNotedSharedChanges = nil then
      begin
      Exit;
      end;
   i := gNotedSharedChanges.IndexOfName(UTF8Encode(aCommand));
   if i >= 0 then
      begin
      gNotedSharedChanges.Delete(i);
      end;
end;

procedure ShareNotedPreferenceChanges;
var
   noted: TStringList;
   i: integer;
   command, live: string;
begin
   if (gNotedSharedChanges = nil) or (gNotedSharedChanges.Count = 0) then
      begin
      Exit;
      end;

   (* TAKEN BEFORE SENDING, so the set is empty whatever a send does -- a
     notice cannot be shown twice for one save. *)
   noted := gNotedSharedChanges;
   gNotedSharedChanges := nil;
   try
      for i := 0 to noted.Count - 1 do
         begin
         command := UTF8Decode(noted.Names[i]);
         live := CFGCommandValueAsString(command);
         if live <> UTF8Decode(noted.ValueFromIndex[i]) then
            begin
            ShareWithPeers(command, live);
            end;
         end;
   finally
      noted.Free;
   end;
end;

(*
  COMMANDS TR4W ONCE HAD AND NO LONGER APPLIES.

  WHAT THIS REPLACES.  Each of these was a csRem row in CFGCA -- a full
  twenty-field CFGRecord carrying an address, a type, a kind, bounds and four
  hook indices, every one of them ignored, because CheckCommand exits on csRem
  before it reads any of them.  The row existed to answer exactly one
  question: was this once a TR4W command?  That question wants a name, not a
  record.

  WHY THE ANSWER CANNOT SIMPLY BE "NO".  LogCfg.pas:1262 shows a MODAL
  "invalid statement in config file" for a line CheckCommand refuses.  An
  operator whose tr4w.ini or contest .cfg still names a feature withdrawn two
  versions ago would be told their working configuration is invalid, once per
  stale line.  Accepting and ignoring is what csRem bought, and it is worth
  keeping; the twenty ignored fields are not.

  DISTINCT FROM A SETTING THAT MOVED.  EXTERNAL LOGGER PORT and MMTTY ENGINE
  were also csRem, and they are NOT here: the settings model owns those names
  and CheckCommand resolves them for real, applying the value.  These have no
  owner and no value to apply -- the feature is gone.

  ADDING TO THIS LIST IS THE LAST STEP OF REMOVING A FEATURE, not a way to
  silence a command that still does something.
*)
const
   RETIRED_COMMANDS: array[0..115] of string = (
      'AUTO ALT-D ENABLE',
      'BACKCOPY ENABLE',
      'BAND MAP ENABLE',
      'CALL WINDOW POSITION',
      (* Retired 2026-11-01: the D7 CFGCA row was already commented out, no
        setting owned it and nothing read the flag. The Preferences check box
        saved a value that went nowhere. *)
      'COLUMN DUPESHEET COLOR',
      'COLUMN DUPESHEET ENABLE',
      'CURTIS KEYER MODE',
      'CUSTOM CARET',
      'DUPE SHEET ENABLE',
      'EIGHT BIT PACKET PORT',
      'EX MENU',
      'EXCHANGE WINDOW S&P BACKGROUND',
      'FOOT SWITCH MODE',
      'FOOT SWITCH PORT',
      'FREQUENCY ADDER RADIO ONE',
      'FREQUENCY ADDER RADIO TWO',
      'ICOM RESPONSE TIMEOUT',
      'LATEST CONFIG FILE',
      'LOG FILE NAME',
      'MODEM PORT',
      'MODEM PORT BAUD RATE',
      'MOUSE ENABLE',
      (* WITHDRAWN 2026-09-19 (NY4I), the last three of the recorder deleted
        on 2026-09-07. They were live in D7 -- CFGCA gave each a real
        crAddress -- so NY4I's crAddress-nil test does not describe them:
        they are retired because the FEATURE was removed here, and nothing
        in this build read any of them. *)
      'MP3 PATH',
      'MP3 PLAYER',
      'MP3 RECORDER BITRATE',
      'MP3 RECORDER DURATION',
      'MP3 RECORDER ENABLE',
      'MP3 RECORDER SAMPLERATE',
      'MULTI INFO MESSAGE',
      'MULTI PORT',
      'MULTI PORT BAUD RATE',
      'MULTI RETRY TIME',
      'MULTI UPDATE MULT DISPLAY',
      'ORION PORT',
      'PACKET ADD LF',
      'PACKET AUTO CR',
      'PACKET BAND SPOTS',
      'PACKET BAUD RATE',
      'PACKET BEEP',
      'PACKET LOG FILENAME',
      'PACKET PORT',
      'PACKET PORT BAUD RATE',
      'PACKET RETURN PER MINUTE',
      'PACKET SPOT COMMENT',
      'PACKET SPOT DISABLE',
      'PACKET SPOT EDIT ENABLE',
      'PACKET SPOT KEY',
      'PACKET SPOT PREFIX ONLY',
      'PACKET SPOTS',
      'PADDLE BUG ENABLE',
      (* This and WILDCARD PARTIALS, 2026-12-27 (issue 578, NY4I). The code
        they controlled was already commented out in D7, and nothing read
        them here. POSSIBLE CALLS turns the strip on and off. *)
      'PARTIAL CALL ENABLE',
      'PARTIAL CALL LOAD LOG ENABLE',
      'PARTIAL CALL MULT INFO ENABLE',
      'PRINTER ENABLE',
      'QUICK QSL KEY',
      'QUICK QSL MESSAGE',
      (* WITHDRAWN 2026-09-13 (NY4I). The row was ckNormal carrying
        pointer(51) -- a ListParamArray INDEX in the field that means an
        address -- and wrote nothing only because ctOther has no arm in that
        dispatch. There is no variable called Reminder anywhere. *)
      'REMINDER',
      'RADIO ONE COMMAND PAUSE',
      'RADIO ONE ICOM NETWORK PASSWORD',
      'RADIO ONE ICOM NETWORK USERNAME',
      'RADIO ONE ID CHARACTER',
      'RADIO ONE TRACKING ENABLE',
      'RADIO ONE UPDATE SECONDS',
      (* Retired 2026-11-01 (NY4I): a TCP server TR4W would run for radio
        clients. Nothing read it, here or in D7, where the CFGCA row and the
        typed constant had no reader. A radio's own network port is per radio,
        in the radio library. *)
      'RADIO TCP SERVER PORT',
      'RADIO TWO COMMAND PAUSE',
      'RADIO TWO ICOM NETWORK PASSWORD',
      'RADIO TWO ICOM NETWORK USERNAME',
      'RADIO TWO ID CHARACTER',
      'RADIO TWO TRACKING ENABLE',
      'RADIO TWO UPDATE SECONDS',
      'RTTY PORT',
      'RTTY RECEIVE STRING',
      'RTTY SEND STRING',
      'SCORE POSTING ID',
      'SEND ALT-D SPOTS TO PACKET',
      'SEND QSO IMMEDIATELY',
      'SERIAL 5 PORT ADDRESS',
      'SERIAL 6 PORT ADDRESS',
      'SHOW SEARCH AND POUNCE',
      'SIMULATOR ENABLE',
      'TAB MODE',
      'TOTAL OFF TIME',
      'SINGLE RADIO MODE',
      'TOTAL SCORE MESSAGE',
      'UDP BROADCAST PORT',
      'USE BIOS KEY CALLS',
      'USE IRQS',
      'VGA DISPLAY ENABLE',
      'VISIBLE DUPESHEET',
      'WIDE FREQUENCY DISPLAY',
      'YAESU RESPONSE TIMEOUT',
      (* RETIRED AT M10 S2, 2026-10-14 (NY4I, design Q4): "Since we will be
        able to enter contests faster, we can retire the user entering their
        own contests." Each one chose from a SHARED set of scoring rules,
        exchanges or multiplier kinds; the contest's class decides all of
        them now. User-defined contests are a future feature, to be designed
        another way -- not by bending an existing contest through these.

        THE FEATURE THAT WENT is the operator's choice, not the kinds: the
        engine still runs on the kinds, which the class states and which
        move into the classes at M11. Every contest log written before
        2026-10-01 carries a row for each of these (the NONE/UNKNOWN
        placeholders design 7.8 describes); uLogContestStatements deletes
        them at the next capture. *)
      'DOMESTIC MULTIPLIER',
      'DX MULTIPLIER',
      'EXCHANGE RECEIVED',
      'INITIAL EXCHANGE',
      'PREFIX MULTIPLIER',
      'QSO POINT METHOD',
      'ZONE MULTIPLIER',
      (* RETIRED 2026-11-21 (NY4I). Each was a registered setting that nothing
        read, here or in D7: Settings.Country.InformationFile and
        Settings.SerialPorts.ShowAll. The properties, their Preferences rows,
        captions and help went with them. *)
      'COUNTRY INFORMATION FILE',
      'SHOW ALL SERIAL PORTS',
      (* RETIRED 2026-11-21, CONFIRMED BY NY4I ("all retired"). The
        parallel-port wiring went on 2026-09-13 and these six went with it:
        no setting and no store owns them (they are in neither the settings
        object nor OWNED_BY_A_STORE), the LPT base addresses had no reader
        left, and USE CONTROL PORT's one reader,
        logk1ea.ReportControlPortUnavailable, has no caller. Before this,
        CheckCommand had no arm that accepted them, so an old config naming
        one raised the invalid-statement dialog (read from the code, not
        observed). They left uRadioConfigApply.MIGRATED_COMMANDS the same
        day, with their captions and help. *)
      'LPT1 BASE ADDRESS',
      'LPT2 BASE ADDRESS',
      'LPT3 BASE ADDRESS',
      'RELAY CONTROL PORT',
      'STEREO CONTROL PORT',
      'USE CONTROL PORT',
      (* RETIRED 2026-11-21 (NY4I). Settings.MainWindow.RowCount had become
        only the log pane's starting height; the main window's height decides
        it now, restored from the saved window position. Its property,
        Preferences row, caption and help went with it, and it left
        uRadioConfigApply.MIGRATED_COMMANDS. *)
      'ROW COUNT',
      (* RETIRED 2026-11-21 (plan stage e6, NY4I approved).
        Settings.MainWindow.WindowSize was the main window's text scale
        (ws = WINDOW SIZE + 12). Since e4 the scale follows the window's
        width and is saved with the window layout, so this only seeded a
        first start; uMainLayout.WS_FIRST_RUN does that now. Its property,
        Preferences spin box, caption and help went with it, and it left
        uRadioConfigApply.MIGRATED_COMMANDS. *)
      'WILDCARD PARTIALS',
      'WINDOW SIZE',
      (* RETIRED 2026-11-22 (issue 60; NY4I: "I defer to Howie so yes" --
        N4AF had not heard the tail-end key used in twenty years). The
        tail-end key never worked in this program or in D7: the only code
        that set TailEnding was OperateContest, the DOS main loop, which
        nothing called, and n4af commented the four CFGCA rows out in 4.41.5.

        A DELIBERATE EXCEPTION TO "A COMMENTED-OUT ROW IS NOT A csRem ROW"
        (see K1EA NETWORK ENABLE in uTestSettingsModel). These four were
        commented out, so CheckCommand refused them and an old file naming one
        raised the invalid-statement dialog -- the golden corpus's Winter
        Field Day .cfg carries TAIL END CW MESSAGE. NY4I's ruling withdraws the
        feature, so they are accepted and ignored like every other withdrawn
        name. No property, caption or help ever carried them; the Alt-P "TAIL
        END %s MESSAGE" row, the TailEnding flag and its dead reads went the
        same day. They left SHARED_WITH_PEERS on 2026-11-19 (issue 315). *)
      'TAIL END CW MESSAGE',
      'TAIL END KEY',
      'TAIL END MESSAGE',
      'TAIL END SSB MESSAGE',
      (* RETIRED 2026-11-26 (NY4I, from the D7 settings audit): no 5.x setting
        owns these three, so an old file or a stored statement naming one was
        refused. PADDLE PORT and STEREO CONTROL PIN went with the parallel
        port; SERIAL PORT DEBUG was withdrawn earlier (TRACE logging covers
        it). Accepted and ignored. *)
      'PADDLE PORT',
      'SERIAL PORT DEBUG',
      'STEREO CONTROL PIN'
      );

function RetiredCommandCount: integer;
begin
   Result := Length(RETIRED_COMMANDS);
end;

var
   (* ONE FLAG PER WITHDRAWN NAME, by its position in RETIRED_COMMANDS: has
     this session reported it yet. Sized FROM the list, so the two cannot
     disagree about how many names there are. Zeroed at load, as a unit
     global is. *)
   GRetiredCommandSeen: array[Low(RETIRED_COMMANDS)..High(RETIRED_COMMANDS)] of boolean;

(* The position of aCommand in RETIRED_COMMANDS, or -1. The one search both
  CommandIsRetired and the sighting latch make. *)
function RetiredCommandIndex(const aCommand: string): integer;
var
   i: integer;
begin
   Result := -1;
   for i := Low(RETIRED_COMMANDS) to High(RETIRED_COMMANDS) do
      begin
      if UnicodeSameText(RETIRED_COMMANDS[i], aCommand) then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

function RetiredCommandFirstSighting(const aCommand: string): boolean;
var
   position: integer;
begin
   Result := False;
   position := RetiredCommandIndex(aCommand);
   if position < 0 then
      begin
      Exit;
      end;
   if not GRetiredCommandSeen[position] then
      begin
      GRetiredCommandSeen[position] := True;
      Result := True;
      end;
end;

procedure ForgetRetiredCommandSightings;
var
   i: integer;
begin
   for i := Low(GRetiredCommandSeen) to High(GRetiredCommandSeen) do
      begin
      GRetiredCommandSeen[i] := False;
      end;
end;

(*
  COMMANDS THAT STILL DO SOMETHING, WHOSE VALUE THIS ARRAY NO LONGER
  CARRIES.

  DELIBERATELY NOT RETIRED_COMMANDS, whose own header says adding to it is
  the last step of REMOVING a feature. UDP broadcasting is not removed: it
  is configured in settings\tr4w.json and applied by TUDPBroadcaster. The
  two lists answer different questions and a reader who conflates them will
  reach for the wrong fix.

  WHY THE NAMES HAVE TO STAY KNOWN. LogCfg.pas shows a MODAL "invalid
  statement in config file" for a line CheckCommand refuses, so an
  operator's existing tr4w.ini -- which is exactly the file the seeder
  reads -- would be declared invalid fourteen times over on the one startup
  where it still matters.

  AND WHY THE VALUE IS NOT APPLIED HERE. The store's own importer reads the
  ini directly, and it has to: a per-stream flag plus a port plus one shared
  address does not map onto a destination list one key at a time. Two
  importers for one file is how the globals and the store came to disagree
  in the first place.
*)
const
   OWNED_BY_A_STORE: array[0..39] of string = (
      (* THE WINKEYER, owned by the keyer library in settings\tr4w.json.

        ApplyKeyerToWinKey writes every one of these fields into
        WinKeySettings from the keyer definition, which is why the rows could
        go: the array was carrying a value the store already applies.

        THEY ARE NOT RETIRED AND MUST NOT GO ON THAT LIST. A WinKeyer still
        works; only the route changed. The log line the two lists produce is
        the whole point of keeping them apart -- an operator reading
        "withdrawn" against a WK line would conclude their keyer was
        unsupported. *)
      'WK AUTOSPACE',
      'WK CT SPACING',
      'WK DIT DAH RATIO',
      'WK ENABLE',
      'WK FIRST EXTENSION',
      'WK IGNORE SPEED POT',
      'WK KEYER COMPENSATION',
      'WK KEYER MODE',
      'WK LEADIN TIME',
      'WK PADDLE ONLY SIDETONE',
      'WK PADDLE SWAP',
      'WK PADDLE SWITCHPOINT',
      'WK PORT',
      'WK SIDETONE ENABLE',
      'WK SIDETONE FREQUENCY',
      'WK TAIL TIME',
      'WK WEIGHT',

      (* THE DIAGNOSTIC SWITCHES AND ONE RADIO QUIRK, moved out of
        RETIRED_COMMANDS on 2026-09-14 -- NY4I: "there are many commands in
        RETIRED_COMMANDS that are not at all retired."

        HE WAS RIGHT AND THESE SEVEN ARE THE PROVABLE ONES. Four are seeded
        FROM tr4w.ini INTO THE STORE by SeedLoggingFromIni
        (uRadioConfigApply:771-778) -- HAMLIB DEBUG, HAMLIB ASYNC ONLY,
        HAMLIB TRACE and TELNET DEBUG all land in aStore and are edited in
        Preferences. TCI DEBUG and TCI MAX TX SECONDS are newer than the D7
        array, so they have no row to be retired BY, and they are live in the
        store and Preferences. FT1000MP CW REVERSE is a per-radio key
        ApplyJSONOwnedRadioKey applies by name (uRadioConfigApply:1840).

        WHAT THE MISLABEL COST: both lists accept and ignore, so nothing broke
        -- but RETIRED is tested FIRST, so a config line for any of these was
        logged as "is a withdrawn command", telling an operator a feature was
        gone when it is in Preferences. A log that lies is worse than a log
        that is silent.

        THE TEST NY4I GAVE FOR THE REST, and it is a good one: look the
        command up in the ORIGINAL CFGCA array, which still exists in the D7
        tree at C:\TR4W -- `crAddress: nil` means it was already obsolete
        there. Of the 93 names, 49 are nil (correctly retired) and 41 had a
        real target; the remaining 3 have no D7 row at all. The 41 are still
        being triaged. *)
      'FT1000MP CW REVERSE',
      'HAMLIB ASYNC ONLY',
      'HAMLIB DEBUG',
      'HAMLIB TRACE',
      'TCI DEBUG',
      'TCI MAX TX SECONDS',
      'TELNET DEBUG',

      (* THE CLUSTER'S CONNECT STRING, owned by the cluster library in
        settings\tr4w.json: each connect sends the command of the cluster it
        dials (uTelnet.ChooseSessionCluster). *)
      'CONNECTION COMMAND',

      (* THE FREQUENCY POLL RATE, owned by the radio library since issue 235
        step 3: one value per radio definition, frequencyPollRate. It was one
        station-wide setting, so an old tr4w.ini, contest .cfg or legacy bucket
        line names it once for every radio; there is no right radio to give
        that line to on a .cfg read, so it is accepted and not applied. The
        one place an old value IS carried is the one-time seed of each
        radio that has none (TRadioConfigStore.SeedUnstatedFrequencyPollRates,
        run at startup from the settings file and the bucket). *)
      'FREQUENCY POLL RATE',

      (* UDP BROADCASTING, owned by udpBroadcast in the same file. *)
      'UDP BROADCAST ADDRESS',
      'UDP BROADCAST ALL QSOS',
      'UDP BROADCAST APP INFO',
      'UDP BROADCAST CONTACT INFO',
      'UDP BROADCAST LOOKUP INFO',
      'UDP BROADCAST PORT APP INFO',
      'UDP BROADCAST PORT CONTACT',
      'UDP BROADCAST PORT LOOKUP',
      'UDP BROADCAST PORT RADIO',
      'UDP BROADCAST PORT SCORE',
      'UDP BROADCAST RADIO INFO',
      'UDP BROADCAST ROTOR',
      'UDP BROADCAST ROTOR PORT',
      'UDP BROADCAST SCORE'
      );

(* THE RADIO LIBRARY'S KEYS, WHICH ARE A SHAPE RATHER THAN A LIST.

  Twenty-seven per slot and both slots share the spellings, so naming them
  all would be fifty-four entries that have to stay in step with the
  renderer in uRadioConfigApply. The shape is what is stable:

      RADIO ONE <anything>      RADIO TWO <anything>
      POLL RADIO ONE            POLL RADIO TWO
      KEYER RADIO ONE ...       KEYER RADIO TWO ...

  The last two put the slot in the MIDDLE and at the END, which is why this
  cannot be a single prefix test -- the same reason KeySuffix in
  uRadioConfigApply is written the way it is. *)
function CommandIsRadioLibraryKey(const aCommand: string): boolean;
var
   name: string;
begin
   name := UpperCase(Trim(aCommand));
   Result := (Pos('RADIO ONE ', name) = 1)
          or (Pos('RADIO TWO ', name) = 1)
          or (name = 'POLL RADIO ONE')
          or (name = 'POLL RADIO TWO')
          or (Pos('KEYER RADIO ONE ', name) = 1)
          or (Pos('KEYER RADIO TWO ', name) = 1);
end;

function CommandIsOwnedByAStore(const aCommand: string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := Low(OWNED_BY_A_STORE) to High(OWNED_BY_A_STORE) do
      begin
      if UnicodeSameText(OWNED_BY_A_STORE[i], aCommand) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

function StoreOwnedCommandCount: integer;
begin
   Result := Length(OWNED_BY_A_STORE);
end;

(* Linear over ~90 short strings, run once per config line at startup and
  never afterwards -- a dictionary here would be more code than the problem. *)
(* THE ONE BOUND A SUBRANGE CANNOT CARRY.

  RADIUS OF EARTH is a double, and a subrange type is ordinal, so the
  range that replaced crMin and crMax for every other bounded setting has
  nowhere to live on this one. The old ctReal arm compared against
  crMin/10 and crMax/10 -- 0 to 6553.5 -- and refused the line outside
  that, so the rule is registered against the property path instead.

  IT IS REGISTERED FROM HERE, not declared in uSettingsModel, for the
  reason MY COUNTRY's check is: the knowledge that this row once carried
  those bounds belongs to the unit that held the row. *)
function RadiusOfEarthIsInRange(const aValue: string): boolean;
var
   v: double;
   code: integer;
begin
   ValChecked(aValue, v, code);
   Result := (code = 0) and (v >= 0) and (v <= 6553.5);
end;

function CommandIsRetired(const aCommand: string): boolean;
begin
   Result := RetiredCommandIndex(aCommand) >= 0;
end;

(* THE COMMANDS THAT DO SOMETHING RATHER THAN SET SOMETHING.

  CFGCA is a table of SETTINGS -- a name, a place to put the value, a type.
  These four never fitted it: three APPEND to a list and one is a bare
  instruction, so each carried a crA hook that did the work and a crAddress
  pointing at scratch nobody read back. The row was a router.

  THE BODIES ARE THE HOOKS', UNCHANGED, and they run at the same point in
  CheckCommand that the hook did -- so a config file behaves identically.

  ACCUMULATING, WHICH IS WHY THEY ARE NOT SETTINGS AND NOT DUPLICATES: a
  config file may legitimately name FREQUENCY MEMORY a dozen times, and each
  line adds. These four, and only these four, are the accumulating
  commands -- which is what CommandIsSingleValued used to be asked. *)
function TryApplyCommandAction(const aCommand: string;
                               const aValue: string): boolean;
var
   n: integer;
   code: integer;
   freq: longint;
   band: BandType;
   mode: ModeType;
   text: string;
begin
   Result := True;

   if UnicodeSameText(aCommand, 'ADD DOMESTIC COUNTRY') then
      begin
      if aValue = 'CLEAR' then
         begin
         ClearDomesticCountryList;
         end
      else
         begin
         (* A DXCC id, which the TRDOS list holds as a CallString -- the one
           place this routine needs a ShortString, converted here as it was
           when CheckCommand handed one in. *)
         AddDomesticCountry(ShortString(aValue));
         end;
      Exit;
      end;

   if UnicodeSameText(aCommand, 'CLEAR DUPE SHEET') then
      begin
      (* THE VALUE IS IGNORED, as it always was: naming the command IS the
        instruction, and what it records is WHICH file asked. *)
      ClearDupeSheetCommandGiven := RunningConfigFile;
      Exit;
      end;

   if UnicodeSameText(aCommand, 'BAND MAP CUTOFF FREQUENCY') then
      begin
      ValChecked(aValue, n, code);
      Result := code = 0;
      if Result then
         begin
         AddBandMapModeCutoffFrequency(n);
         end;
      Exit;
      end;

   if UnicodeSameText(aCommand, 'FREQUENCY MEMORY') then
      begin
      (* THE HOOK'S BODY, with its own locals rather than the unit-wide
        scratch it used. 'SSB 14250' means the phone memory for that band;
        a bare frequency means CW. *)
      text := aValue;
      if Pos('SSB', UpperCase(text)) > 0 then
         begin
         Delete(text, Pos('SSB ', UpperCase(text)), 4);
         ValChecked(text, freq, code);
         Result := code = 0;
         if Result then
            begin
            CalculateBandMode(freq, band, mode);
            DefaultFreqMemory[band, Phone] := freq;
            end;
         end
      else
         begin
         ValChecked(text, freq, code);
         Result := code = 0;
         if Result then
            begin
            CalculateBandMode(freq, band, mode);
            DefaultFreqMemory[band, CW] := freq;
            end;
         end;
      Exit;
      end;

   Result := False;
end;

function ApplyOwnedSetting(const aCommand, aValue: string): boolean;
begin
   Result := Settings.TrySetByCommand(aCommand, aValue);
   if (not Result) and (logger <> nil) then
      begin
      (* A value the property's type refuses -- reported, never swallowed.
        The config file said something this setting cannot be. A
        credential's value is never written to the log (ValueForLog). *)
      logger.Warn('[CheckCommand] "%s" = "%s" refused by the settings object',
                  [aCommand, Settings.ValueForLog(aCommand, aValue)]);
      end;
end;

function CheckCommand(const Command: string; const CustomCMD: string;
                      const aApplyJSONOwned: boolean = False): boolean;
var
   { The command as a STRING, so the tests below are Pos() on a value with a
     length rather than StrPos() on a pointer that runs to the first NUL.  See
     the window/colour block for why the pointer form had to go. }
   cmdText: string;
   i: integer;
   TempInteger: integer;
   TempInteger2: integer;
   TempReal: REAL;
   code: integer;
   TempByte: Byte;
   //  TempString                            : Str10;
   TempElement: TMainWindowElement;
   TempColumn: LogColumnsType;
   ColumnTokenText: string;   // the column token of a COLUMN WIDTH line
begin
{$IF MAKE_DEFAULT_VALUES = TRUE}
   Result := True;
   Exit;
{$IFEND}

   Result := False;

   (* A SETTING THAT HAS LEFT CFGCA.

     NOT A FALLBACK, AND THE DISTINCTION IS THE WHOLE POINT.  A migrated
     setting and an unmigrated one are DISJOINT SETS -- a name that resolves
     here has no row, and a name with a row is not known here.  Each resolves
     in exactly one place.  Asking the settings object first is not a safety
     net in front of the array; it is the array becoming the smaller of two
     lookups, on its way to being none of them.

     WHAT IT IS ACTUALLY FOR, and the scope is one-time.  The ini and the
     contest .cfg are read ONCE and converted.  During that read a station
     upgrading from an older version still names these commands, and without
     this arm two things happen: the value is silently lost, and
     LogCfg.pas:1262 puts a modal "invalid statement in config file" dialog in
     front of the operator, about their own working config.

     IT IS ALSO WHY A ROW CAN BE DELETED RATHER THAN HOLLOWED OUT.  The csRem
     stubs exist only to return True so that dialog does not appear.  Once the
     name resolves for real, the stub has no job. *)
   (* A COMMAND THAT DOES SOMETHING, before the settings lookup and before the
     row scan -- which is where its row sat. Four accumulating or instruction
     commands live there now; see TryApplyCommandAction. *)
   if TryApplyCommandAction(string(Command), CustomCMD) then
      begin
      Result := True;
      Exit;
      end;

   if Settings.OwnsCommand(string(Command)) then
      begin
      (* AND IT DEPENDS ON WHO IS ASKING, exactly as a csJSON row does.

        THIS GUARD WAS MISSING WHEN THE ARM WAS FIRST WRITTEN, and its absence
        was a REGRESSION rather than an oversight in new code: every setting
        that has moved here came FROM a csJSON row, and those rows are
        protected a few lines below by

            if (CFGCA[i].crS = csJSON) and (not aApplyJSONOwned) then Exit;

        whose note says plainly what it is for -- "to stop a STALE INI FILE
        overriding settings\tr4w.json, which is the system of record". Moving
        a setting out of the array must not cost it that.

        WHAT IT LOOKED LIKE WITHOUT THIS: settings\tr4w.json is loaded first
        and asserted as the source of record, then ReadInConfigFile(cfgINI)
        runs unconditionally a dozen lines later -- so an old ini line for a
        migrated setting silently overwrote the stored value on EVERY launch,
        and a value changed in Preferences would not survive a restart. Two
        stores disagreeing with nobody able to say which is in force, which is
        the exact failure uSettingsModel's header exists to prevent.

        AND THE ini READER ITSELF IS GONE NOW (2026-09-19), so the launch
        described above cannot happen at all. The guard stays because the
        flag is False for every caller that is not the contest .cfg --
        the common messages, CfgCmd, a peer's parameter -- and each of
        those is just as untrusted as the ini was.

        Found in review by Codex, 2026-09-11. It was invisible to the settings
        unit tests because they call TrySetByCommand directly and never
        reproduce the startup ORDER. *)
      if not aApplyJSONOwned then
         begin
         (* ACCEPTED AND INERT, the same answer a csJSON row gives an
           untrusted caller: the line is recognised, so no "invalid statement
           in config file" dialog, and it is not applied. *)
         Result := True;
         Exit;
         end;

      Result := ApplyOwnedSetting(Command, CustomCMD);
      Exit;
      end;
   (* THE FUNCTION-KEY MEMORY ARM IS GONE -- 2026-09-14, the last pattern
     family to leave CheckCommand.

     It matched by CHARACTER POSITION -- ID[1] in ['C','E'], ID[3] a space,
     ID[4] in ['S','C','D','M'], ID[10] in ['M','O',' '] -- and called
     ProcessMessage, which is LogCW.TryApplyMessageCommand now, beside the
     four setters it calls.

     NOTHING LOST FROM THE LIVE PATHS, measured on NY4I's own log first: the
     contest database keeps the memories in its OWN `message` table
     (kind/mode/key_id/text, 41 rows) -- not one config row in 410 reaches
     this arm. ~~and restores them through LogCW's accessors~~ was FALSE when
     written: nothing read that table back until Q113 (2026-10-23), and now
     only the rows the operator edited are restored
     (uLogStore.RestoreEditedMessageMemories). uEditMessageForm
     calls the parser directly now instead of dressing an operator's edit up
     as a config line.

     WHAT LAPSES is reading them out of a legacy .cfg, and that is
     tr4wconvert's job by NY4I's ruling of 2026-09-12, not TR4W's. The
     converter does not cover contest settings yet; the gap is stated in its
     own header. *)

   cmdText := string(Command);

   (* THE WINDOW-COLOUR ARM IS GONE -- 2026-09-14.

     It matched '<element> WINDOW COLOR' / '... BACKGROUND' and assigned
     TWindows[e].mweColor or .mweBackG. uRadioConfigApply:1057 and :1070
     ALREADY DO EXACTLY THAT, from the colours the store holds in
     settings/tr4w.json -- 50 entries on NY4I's station -- so this was a
     second writer of the same two fields, reachable only from a legacy
     config FILE.

     Reading an old file is tr4wconvert's job, not TR4W's (NY4I, 2026-09-12:
     "we do not care about converting the old ini file in the program"). *)

   (* A MAIN-LOG COLUMN WIDTH, from the contest database's config table (the
     open's replay, uLogStore) or from a .cfg being imported. It goes into the
     open contest's width store, at 96 dpi, under the column's canonical
     token; the main log grid reads it there, and the close capture writes it
     back into the database (NY4I, 2026-11-06: the main log's widths are per
     contest).

     THE NUMBER IS TAKEN AS 96-DPI, AND IS NOT CONVERTED. Measured: neither
     W11.manifest nor tr4w.lpi declares DPI awareness, so on Windows the
     system scales the window and an older build only ever saw 96-dpi pixels
     -- its rows are already 96-dpi. Inferred, not measured: a Linux or macOS
     build could also have written rows (a text .cfg contest's widths,
     captured later into its .db) in that widget set's pixels; such a row is off by
     the screen's scale factor, is never narrower than its header, and the
     next drag rewrites it. The row does not say what screen it came from, so
     no conversion could be right. A row too narrow to read -- the character
     counts a September build wrote by mistake -- is widened to its header
     when the grid applies it (ClampRestoredWidth).

     Matched against the canonical (language-neutral) column name first, and
     after it UpperCase(Text) so a .cfg written before the canonical table existed (an
     old English build, whose Text happened to be the English word) still
     loads. A TOKEN THAT NAMES NO COLUMN THIS BUILD HAS IS KEPT AS IT IS: a
     newer build's column survives this build's capture. A value that is not
     a positive whole number is refused by the store. *)
   if IsColumnWidthCommand(cmdText, ColumnTokenText) then
      begin
      for TempColumn := Low(LogColumnsType) to High(LogColumnsType) do
         begin
         if UnicodeSameText(ColumnCanonicalName[TempColumn], ColumnTokenText) or
            UnicodeSameText(string(ColumnsArray[TempColumn].Text), ColumnTokenText) then
            begin
            ColumnTokenText := ColumnCanonicalName[TempColumn];
            Break;
            end;
         end;

      ValChecked(CustomCMD, TempInteger, code);
      if (code = 0) and (TempInteger > 0) then
         begin
         ContestColumnWidths.SetWidth(CONTEST_LOG_COLUMNS_NAME, ColumnTokenText,
                                      TempInteger);
         logger.Debug('CheckCommand: COLUMN WIDTH %s = %d (96 dpi, the main log)',
                      [ColumnTokenText, TempInteger]);
         end
      else
         begin
         logger.Warn('CheckCommand: COLUMN WIDTH %s = "%s" is not a width -- ignored',
                     [ColumnTokenText, CustomCMD]);
         end;
      Result := True;
      Exit;
      end;

   (* ALERT COLOR'S ARM IS GONE -- 2026-09-14, and it was the last one.

     It was the only pattern family with nowhere else to live: AlertColor is a
     plain global in VC, written by this arm and by nothing else, and absent
     from settings/tr4w.json entirely. So it could not simply be deleted the
     way the window colours were -- that would have removed the only way to
     set it rather than a duplicate.

     It is Settings.MainWindow.AlertColor now, a token whose vocabulary is
     registered above from the very table this arm matched against, with
     uSettingsEffects assigning the ordinal. Migrated and deleted in ONE
     commit, because either order on its own loses the value. *)

   (* THE ROW SCAN IS GONE -- 2026-09-14, and with it the last of CFGCA.

     Three hundred lines stood here: a linear StrComp down 415 rows, then a
     crS check, then a crKind branch into one of two positional arrays, then
     a crType case that dereferenced crAddress as a ShortString, a Boolean,
     a Double, a Word, a Byte or an Integer, then bounds from crMin/crMax,
     then a crA index into a table of untyped Pointers called as a function.

     EVERY ONE OF THOSE WAS A RESTATEMENT OF SOMETHING THE COMPILER ALREADY
     KNEW. The name is derived from the property path, the target IS the
     property, the bounds are a subrange type, the side effect is the
     setter, and what used to be a hook index is an effect in
     uSettingsEffects that runs however the value was set rather than only
     when a config line applied it.

     WHAT STILL HAPPENS HERE, in order, is what the arms above and below do:
     the pattern families (COLUMN WIDTH, the window colours), the four
     ACTIONS in TryApplyCommandAction, the settings arm that resolves a name
     against the model, then the two lists that ACCEPT and ignore -- a
     withdrawn name, and a name a store owns. *)

   (* A WITHDRAWN COMMAND -- accepted, and deliberately does nothing.

     LAST, AFTER EVERY LIVE HANDLER HAS DECLINED, which is what makes it safe.
     CheckCommand matches several PATTERN families before it ever scans the
     rows, and one withdrawn name -- EXCHANGE WINDOW S&P BACKGROUND -- is
     matched by the generated "<element> WINDOW COLOR/BACKGROUND" family, so
     it has been reaching the colour handler rather than its own row all
     along.  Asking this question earlier would silently stop that colour
     being applied. *)
   if (not Result) and CommandIsRetired(string(Command)) then
      begin
      (* ONCE PER NAME PER SESSION, WITH THE VALUE. An old contest log stores
        a row for each of the seven contest settings retired at M10 S2 and
        reapplies them on every open; the first sighting is the useful one,
        and naming the value is what lets an operator see a real statement
        (not a NONE placeholder) being set aside. *)
      if RetiredCommandFirstSighting(string(Command)) and (logger <> nil) then
         begin
         logger.Info('[Config] %s = %s is a withdrawn command -- accepted and '
                     + 'ignored (reported once per session)',
                     [Command, CustomCMD]);
         end;
      Result := True;
      end;

   (* A SETTING A STORE OWNS. Same position and the same reason as the
     withdrawn names above -- last, after every live handler has declined --
     but a DIFFERENT fact, so it says a different thing in the log. An
     operator reading "withdrawn" against a UDP line would conclude the
     feature was gone. *)
   if (not Result) and
      CommandIsOwnedByAStore(string(Command)) then
      begin
      if logger <> nil then
         begin
         logger.Info('[Config] %s is read from the settings store, not from '
                     + 'this file -- accepted here and applied there',
                     [Command]);
         end;
      Result := True;
      end;
end;

function ApplyContestStatement(const aCommand, aValue: string): boolean;
var
   wasKept: boolean;
begin
   if Settings.CommandIsContestOverridable(aCommand) then
      begin
      Result := Settings.TryOverrideForContest(aCommand, aValue);
      if logger <> nil then
         begin
         if Result then
            begin
            logger.Info('[Config] %s = %s for this contest -- the station''s ' +
                        'value is the default and is not changed',
                        [aCommand, aValue]);
            end
         else
            begin
            logger.Warn('[Config] %s = %s for this contest was refused -- the ' +
                        'station''s value stays in force', [aCommand, aValue]);
            end;
         end;
      Exit;
      end;

   (* A STATION-SCOPED SETTING THE CONTEST STATES: THE STATION'S VALUE IS KEPT
     FIRST (NY4I, 2026-11-15), so no save writes the contest's value into
     settings\tr4w.json -- the club call NE4C operating at NY4I's station. Once
     per property; a no-op for anything KeepStationValue does not keep.

     AND ONLY FOR A STATEMENT THAT TAKES (review M3, 2026-11-16). The keep has
     to come BEFORE the apply -- it streams the value as it stands, and after
     the apply that is the contest's -- so a refused line used to leave the
     setting kept for the rest of the session, and every later toggle or
     function key of it then took the kept-setting route. A keep this call
     made is undone on a refusal. An entry already kept is not touched until
     the statement takes: only then does a statement over a run-time force
     make it a statement (KeepStationValue again). *)
   wasKept := Settings.StationValueIsKept(aCommand);
   if not wasKept then
      begin
      Settings.KeepStationValue(aCommand);
      end;

   (* THE STRINGS AS GIVEN (issue 302). This narrowed both to ShortString,
     so a contest .cfg line or a stored row longer than 255 characters was
     cut here before CheckCommand saw it. *)
   Result := CheckCommand(aCommand, aValue, True);

   if Result then
      begin
      Settings.KeepStationValue(aCommand);
      end
   else if not wasKept then
      begin
      Settings.ForgetKeptStationValue(aCommand);
      end;
end;

function ApplyContestEdit(const aCommand, aValue: string): boolean;
begin
   Result := ApplyContestStatement(aCommand, aValue);
   (* SAID, as SetCFGCommandValue says what changed (NY4I's bench request). A
     credential's value is never written to the log. *)
   if Result and (logger <> nil) then
      begin
      logger.Info('[Config] %s = %s for this contest only (a contest-parameter ' +
                  'edit; settings\tr4w.json is not written)',
                  [aCommand, Settings.ValueForLog(aCommand, aValue)]);
      end;
   if Result then
      begin
      ShareWithPeers(aCommand, aValue);
      end;
end;






{
function F_ICOM_RESPONSE_TIMEOUT: boolean;
begin
  ValChecked(CMD, cmdIcomResponseTimeout, Result1);
  RESULT := Result1 = 0;
  if Result1 = 0 then cmdIcomResponseTimeout := cmdIcomResponseTimeout div 10 else Exit;
  if not (cmdIcomResponseTimeout in [10..100]) then cmdIcomResponseTimeout := 10;
end;
}


(* IS THIS A COUNTRY CTY.DAT KNOWS?

  MY COUNTRY is the CTY.DAT PREFIX CODE for the operator's DXCC entity --
  'K' for the United States (NY4I, 2026-09-12) -- so the test is that the
  country file resolves the value to ITSELF. 'K' resolves to country 'K';
  'USA' does not resolve to 'USA', and is refused.

  THIS IS WHAT F_MY_COUNTRY DID, minus the two things that were not
  validation. It raised MyCountryIsSet, which is the property setter's job
  now, and it assigned CountryString, a global written in five places and
  READ IN NONE -- deleted rather than carried across.

  It is registered against the property PATH rather than the command name,
  because the path is what the settings model resolves and what a wrong
  hook index can no longer be. *)
(* A..Z, EXACTLY AS ctAlphaChar DEMANDED -- OR EMPTY, WHICH CLEARS IT.
  See the registration at the bottom of this unit for why this is a check
  rather than a subrange type.

  EMPTY IS ACCEPTED SINCE 2026-09-19, and it means #0, "no id": the value a
  fresh install carries, and the one that makes MainUnit ask for an id
  before the network window opens. Refusing it meant Preferences could set
  an id and never take one away, where D7's Ctrl-J editor could. Anything
  else -- a digit, a lower-case letter, two letters -- is still refused. *)
function ComputerIdIsALetter(const aValue: string): boolean;
begin
   if aValue = '' then
      begin
      Result := True;
      Exit;
      end;
   Result := (Length(aValue) = 1) and (aValue[1] >= 'A') and (aValue[1] <= 'Z');
end;

(* MY LICENSE YEAR: NOTHING, OR ONE TO FOUR DIGITS -- the rule is
  uStationFieldCheck.LicenseYearIsDigits (lifted there 2026-11-16 so the
  Preferences Station page asks the same function at focus loss), registered
  below. A value that is not digits would send nothing and say nothing, so it
  is refused where it is typed. Whether the number suits the open contest's
  kind is the contest's question (uContestBase.SentLicenseYearText), not this
  check's. *)

function MyCountryIsAKnownPrefix(const aValue: string): boolean;
var
   TempQTH: QTHRecord;
   i: integer;
begin
   (* An empty value is not a claim about a country, so it is accepted and
     leaves the derivation to the callsign -- CountryWasSet stays False. *)
   if Trim(aValue) = '' then
      begin
      Result := True;
      Exit;
      end;

   ctyLocateCall(ShortString(AnsiString(aValue)), TempQTH);
   Result := UnicodeSameText(aValue, string(TempQTH.CountryID));
   if Result then
      begin
      Exit;
      end;
   (* AN ID THAT IS NO CALLSIGN ('3D2/c', '*IT9') is what the callsign's own
     derivation gives such a station, so it can be stated too (issue 604). *)
   for i := 0 to ctyGetTotalCountries - 1 do
      begin
      if UnicodeSameText(aValue, ctyGetCountryIdByIndex(i)) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;





{
function F_SETPARALLELPORT: boolean;
begin
  asm
nop
  end;
end;
}



procedure UpdateDebugLogLevel; // This is called when changed in the Config dialog
begin
   if not Assigned(logger) then
      begin
      // UpdateLogLevel called before logger object has been created
      Exit;
      end;
   case Settings.Log.DebugLevel of
      llNone: logger.Level := Off;
      llFatal: logger.level := Fatal;
      llError: logger.Level := Error;
      llWarn: logger.Level := Warn;
      llInfo: logger.Level := Info;
      llDebug: logger.Level := Debug;
      llTrace: logger.Level := Trace;
      else ;
   end;
   // Also set root logger so all named loggers (transport, radio, etc.) inherit the level
   TLogLogger.GetRootLogger.Level := logger.Level;

end;





procedure InitializeStrings;
(* THE SEED TABLE IS GONE, 2026-09-12, AND SO ARE THE TYPE AND THE LOOP.

  It was a hand-typed list of ADDRESSES beside the values they seed -- the
  same shape as the pointer tables being retired -- and it shrank from
  fifteen entries to two when the message templates left for
  Settings.Messages. Those last two were the score server URLs, and they are
  TScoreSettings' constructor now, which is where a default belongs.

  WHAT THAT TABLE TAUGHT IS WORTH KEEPING. Every global it seeded was
  declared with its initialiser COMMENTED OUT, so the declarations said
  "empty" and this routine held the real values. A migration that trusted a
  declaration would have shipped thirteen blank messages, and neither a build
  nor a test run would have said so. Check for a startup assignment before
  believing any default.

  The four buffer appends below are a different job and stay. *)
begin
   (* FOUR APPENDS ONTO MAX_PATH BUFFERS.  lstrcatA took the destination as
     a bare pointer with no length, so nothing here could have stopped an
     overrun -- and nothing checked.  AppendToBuffer takes the array and
     reads its own bounds; all four fit, and it says so if one ever stops
     fitting. *)
   (* .db, NOT .tr4w. The backup is a SQLite snapshot of the contest log
     now, so the old extension named a format it no longer is -- and an
     operator who needs this file back has to be able to open it. *)
   (* THE TWO FILE-NAME DEFAULTS MOVED WITH THEIR SETTINGS, 2026-09-13 --
     TLogSettings.Create and TContestSettings.Create carry the same
     'logback.db' and 'INITIAL.EX' these lines appended.  A default belongs
     with the value it defaults. *)
   (* THE TWO AUDIO DEFAULTS MOVED WITH THEIR SETTINGS. MP3 is withdrawn
     with the recorder; DVK is TDvkSettings.Create, which carries the same
     'DVK' this line did -- a default belongs with the value it defaults. *)

end;

(* AN ALLOW-LIST, RENDERED ONCE AS TEXT.

  The const arrays below are what CheckCommand matched a config line against,
  and they stay exactly where they are. This turns one into the form the
  settings model registers, at startup, so there is still ONE statement of
  which values a setting accepts rather than a second copy typed out by hand.
*)
function IntegerVocabulary(const aValues: array of integer): TArray<string>;
var
   i: integer;
begin
   SetLength(Result, Length(aValues));
   for i := 0 to High(aValues) do
      begin
      Result[i] := IntToStr(aValues[i]);
      end;
end;

(* THE CONTEST setting's vocabulary: every known contest's id, in handle
  order -- NoContest's 'DUMMY CONTEST' first, as ContestTypeSA listed it
  (Q108 S2). A PROVIDER, asked when the vocabulary is read, never at this
  unit's initialization: see the registration below. *)
function ContestIdVocabulary: TArray<string>;
var
   known: TContestHandleList;
   i: integer;
begin
   Result := nil;
   known := KnownContests;
   SetLength(Result, Length(known));
   for i := 0 to High(known) do
      begin
      Result[i] := ContestId(known[i]);
      end;
end;

(* DOES THE OPEN CONTEST HAVE PARKS -- the contest's own answer, for
  TMySettings.Resolved (issue 512). No contest open has none. *)
function OpenContestOffersParkTools: boolean;
begin
   Result := (Contest <> NoContest) and
             ContestIdentity(Contest).OffersParkTools;
end;

(* THE VALIDATOR THAT USED TO BE A HOOK INDEX.

  Registered HERE because this is the unit that knows about CTY.DAT, and
  the settings model deliberately does not. An initialization section runs
  before any configuration is read, so the check is in force for the very
  first MY COUNTRY line of the first file. *)
initialization
   RegisterOpenContestHasParks(@OpenContestOffersParkTools);
   RegisterSettingValueCheck('My.Country', @MyCountryIsAKnownPrefix);
   RegisterSettingValueCheck('My.LicenseYear', @LicenseYearIsDigits);
   RegisterSettingValueCheck('My.BranchNumber', @BranchNumberIsAcceptable);
   (* Schema 14, the ALL JA: the shapes only (uStationFieldCheck). *)
   RegisterSettingValueCheck('My.Prefecture', @PrefectureIsAcceptable);
   RegisterSettingValueCheck('My.PowerClass', @PowerClassIsAcceptable);
   (* AND THE SAME COUNTRY RULE FOR THE STATION PAGE'S FOCUS-LOSS CHECK,
     which is a leaf and cannot read CTY.DAT itself. *)
   RegisterStationCountryCheck(@MyCountryIsAKnownPrefix);
   (* AND THE ONE THAT USED TO BE A crType. COMPUTER ID was ctAlphaChar,
     whose whole difference from ctChar is `if CustomCMD[1] in ['A'..'Z']`
     and Exit otherwise -- a REFUSAL, which is what a registered check does
     and what a property setter cannot do.

     It is registered here rather than expressed as a char subrange on the
     property because #0 is the unset value and has to stay assignable; a
     type of 'A'..'Z' could not hold it. *)
   RegisterSettingValueCheck('Computer.Id', @ComputerIdIsALetter);
   (* AND THE ONE THAT WAS crMin/crMax ON A REAL. See the function. *)
   RegisterSettingValueCheck('GridMap.RadiusOfEarth',
                             @RadiusOfEarthIsInRange);
   (* AND THE ALLOW-LIST THAT IS NOT A RANGE. It was a ckArray row; the array
     is unchanged and this is the same list, rendered.

     STEREO CONTROL PIN was the second one and went with the parallel port on
     2026-09-13 -- it named WHICH LPT PIN drove the headphone relay. *)
   RegisterSettingAllowedValues('Scp.MinimumLetters',
                                IntegerVocabulary(SCP_MINIMUM_LETTERS_ARRAY));
   RegisterSettingAllowedValues('Contest.MultReportMinimumBands',
                                IntegerVocabulary(MULT_REPORT_MINIMUM_BANDS_ARRAY));

   (* THE FOUR MULTIPLIER VOCABULARIES STOOD HERE until M10 S2 (2026-10-14),
     with QSO POINT METHOD's, EXCHANGE RECEIVED's and INITIAL EXCHANGE's
     below. All seven settings are retired (RETIRED_COMMANDS), so none
     registers a vocabulary -- Lint-SpellingTables' floor fell by exactly
     those seven. Six of the tables are deleted; ActiveExchangeArray stays in
     VC for one log line until M11.

     HERE rather than in uSettingsModel for the reason MY COUNTRY's check is:
     the unit that can SEE the vocabulary is the one that registers it. *)
   (* THE TEN ckList TOKENS' VOCABULARIES, from the very tables their rows
     matched against. Without these each setting would have NO allow-list --
     which is not a quiet gap: Preferences renders a setting with no allowed
     values as an EMPTY drop-down, and nothing refuses a bad value. That
     failure is invisible to the build, the lints and the corpus, and it has
     happened here before. *)
   RegisterSettingAllowedValues('Contest.Band',
                                BandStringsArrayWithOutSpaces);
   RegisterSettingAllowedValues('Contest.SingleBandScore',
                                BandStringsArrayWithOutSpaces);
   (* THE CONTEST VOCABULARY IS THE REGISTRY'S IDS, READ WHEN ASKED (Q108
     S2, design 8.2u). It was ContestTypeSA, copied here; a list built
     from the registry at this point would miss every contest, because
     the contest units initialise after this one. ContestIdVocabulary is
     asked each time instead. Same values, same order, today. *)
   RegisterSettingAllowedValuesProvider('Contest.ContestToken',
                                        @ContestIdVocabulary);
   (* AND ITS LEGACY NAMES, read and stored as the current spelling --
     CONTEST = NEQP is the New England QSO Party, NEWEQP since 2026-10-16.
     The vocabulary above offers current spellings only. See
     uContestNames. *)
   RegisterSettingValueSpelling('Contest.ContestToken', @CurrentContestSpelling);
   RegisterSettingAllowedValues('Contest.InitialExchangeCursorPos',
                                IECursorPosTypeStringArray);
   (* INITIAL EXCHANGE SOURCE (issue 391): CONTEST DEFAULT and D7's INITIAL
     EXCHANGE spellings, from the table FCONTEST resolves the override with. *)
   RegisterSettingAllowedValues('Contest.InitialExchangeSource',
                                InitialExchangeSourceSA);
   RegisterSettingAllowedValues('Contest.Mode', ModeStringArray);
   RegisterSettingAllowedValues('Contest.MyContinent', ContinentTypeSA);
   RegisterSettingAllowedValues('Contest.QslMode',
                                ParameterOkayModeTypeStringArray);

   (* THE COLOUR NAMES, so ALERT COLOR refuses a spelling that is not one and
     a drop-down can offer the list. tr4wColorsSA is the same table the arm
     that used to live in CheckCommand matched against, so the vocabulary, the
     refusal and the effect cannot disagree about what 'LIGHT CYAN' means. *)
   RegisterSettingAllowedValues('MainWindow.AlertColor', tr4wColorsSA);
   (* AND THE WORKED-MULTIPLIER COLOUR, from the same table (issue 12). *)
   RegisterSettingAllowedValues('BandMap.WorkedMultColor', tr4wColorsSA);
   (* AND THE BAND MAP'S COLOUR ROLES (issue 59). *)
   RegisterSettingAllowedValues('BandMap.SelectionColor', tr4wColorsSA);
   RegisterSettingAllowedValues('BandMap.DupeColor', tr4wColorsSA);
   RegisterSettingAllowedValues('BandMap.MultColor', tr4wColorsSA);
   RegisterSettingAllowedValues('BandMap.ActiveBandColor', tr4wColorsSA);
   RegisterSettingAllowedValues('BandMap.OtherBandColor', tr4wColorsSA);
   RegisterSettingAllowedValues('BandMap.VfoMarkerColor', tr4wColorsSA);
   RegisterSettingAllowedValues('BandMap.SpecialCallColor', tr4wColorsSA);

finalization
   FreeAndNil(gNotedSharedChanges);

end.
