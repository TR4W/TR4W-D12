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
unit uRadioConfigStore;
{$I tr4w.inc}

{
  A LIBRARY OF RADIO DEFINITIONS, and the station profiles that put two of them
  on the air.

  WHY THIS EXISTS.  TR4W has exactly two radio slots and the configuration IS
  those slots: the ini holds RADIO ONE TYPE, RADIO ONE CONTROL PORT and so on,
  so describing a radio and activating it are the same act.  An operator with
  four rigs on the bench therefore retypes a whole slot every time they change
  which one is connected -- port, baud, CI-V address, keyer lines, the lot --
  and a mistake is not visible until the radio fails to answer.  TR4QT solved
  this by separating the two ideas, and this unit is that separation: DEFINE
  many radios once, then ACTIVATE a pair of them by choosing a profile.

  WHAT IT IS AND IS NOT.  This unit is a pure data store.  It holds the
  library, validates it, and reads/writes it as an ini file.  It knows nothing
  about the radio registry, the CAT layer, the legacy [Radio] keys, or any UI.
  Turning a definition into live TR4W configuration is uRadioConfigApply's job
  (Phase 2), and choosing definitions in a dialog is the FMX preferences UI's
  (Phase 3).  Keeping that line sharp is what makes this unit testable without
  booting the application's globals -- the contest engine's global state is
  precisely what makes most of TR4W untestable, and this is deliberately on the
  other side of that line.

  It is also the reason the radio TYPE is held as an opaque registry id STRING
  rather than the InterfacedRadioType enum: a string has no dependency on VC.pas
  and survives a registry that gains models.  Whether a given id is real is a
  question for the apply layer and the UI, both of which have uRadioRegistry.

  ON UNIT DEPENDENCIES.  SysUtils, Classes, IniFiles and Generics.Collections --
  all RTL, no VCL, no FMX, no TR4W unit at all.  That is not tidiness for its
  own sake: it is what lets test/unit link this without MainUnit, and what
  would let the store move to a non-Windows target later.

  ON PERSISTENCE.  Load/Save take a TCustomIniFile the CALLER owns.  Production
  passes a TIniFile over settings\tr4wradios.ini; tests pass a TMemIniFile and
  never touch the disk.  The file is deliberately SEPARATE from tr4w.ini: the
  legacy [Radio] section is rewritten wholesale by GroupRadioIniKeys, so a
  shared file would mean each system could silently discard the other's work.

  ON PASSWORDS.  BOTH OF THEM -- a radio's NetworkPassword and a cluster's
  Password -- GO TO THE OPERATING SYSTEM'S VAULT, and settings\tr4w.json
  carries only a reference, named by appending Ref to the member it replaces.
  Windows Credential Manager on Windows; see uKeychain for what happens on a
  platform that has no backend yet, which is that the password is NOT written
  anywhere weaker.

  A RADIO'S SECRET IS KEYED BY ITS Id, NOT ITS NAME.  Renaming a radio must
  not lose its password, and two operators' radios called "K3" on one machine
  must not share one.

  A CLUSTER'S IS FILED UNDER ITS SecretName (issue 514): its Id for a new one,
  and for one from an older file the name that file's passwordRef states, kept
  for good. So a rename never moves a password. Until then the entry was named
  after the cluster: a rename stored the password again under the new name and
  left the old entry in the vault for ever, and with the vault locked at
  start-up it lost the password.

  READING ACCEPTS BOTH SHAPES, and that is the whole upgrade path: a
  'networkPassword' member is a plaintext password from before this and is
  used as-is, then the next save puts it in the vault and stops writing it.
  No flag day, and no migration pass to run.

  The ini half is deliberately NOT changed.  settings\tr4wradios.ini is a
  read-once import format -- LoadFrom is called once by Preferences and
  SaveTo has no production caller at all -- so the plaintext it may already
  contain is something to READ, and writing it is a test-only path.
}

interface

uses
   SysUtils, uDefinitionId,
   StrUtils,      // StartsText, for the section-name prefixes
   Classes,
   uFileText,            // whole-file UTF-8 read/write -- see the BOM note in that unit
   IniFiles,
   uJSON,          // the format of record for settings\tr4w.json
   Generics.Collections, uExternalLoggerConfig, uKeychainJSON,
   uKeyerConfigStore;   (* TKeyerDefinition -- the snapshot records the keyer a slot was applied with *)

const
   // "Let the radio decide."  Distinct from 0, which is the operator saying
   // OFF -- see TRadioDefinition.AutoInfoLevel.
   AUTOINFO_RADIO_DEFAULT = -1;

   (* FREQUENCY POLL RATE, in milliseconds, PER RADIO (issue 235 step 3).

     It was one station-wide setting, Settings.Operating.FrequencyPollRate.
     NY4I moved it to the radio definition: it was global only because the
     radio settings were global when it was written. The bounds are the old
     subrange's (crMin 10, crMax 1000) and the default is the old default, so a
     radio that never states a rate behaves exactly as every radio did. *)
   FREQUENCY_POLL_RATE_MIN     = 10;
   FREQUENCY_POLL_RATE_MAX     = 1000;
   FREQUENCY_POLL_RATE_DEFAULT = 10;
   (* The command name an old tr4w.ini, contest .cfg or legacy bucket uses. *)
   FREQUENCY_POLL_RATE_COMMAND = 'FREQUENCY POLL RATE';

   (* THE TRANSVERTER OFFSET, in Hz, either sign (issue 345). A frequency is a
     LongInt here, so an offset past this could not give a usable one. *)
   TRANSVERTER_OFFSET_MAX = 2000000000;

type
   // How TR4W reaches the radio.  This is a property of the DEFINITION, not of
   // the model: a K4 can be driven over serial or over the network, and the
   // operator may well have a definition of each.
   TRadioTransport = (rtSerial, rtNetwork);

   { One radio the operator owns, described completely enough to put it on the
     air without visiting any other dialog.

     The field list is a full sweep of the RADIO ONE/RADIO TWO rows in uCFG's
     CFGCA -- every key the legacy dialog can write, so that activating a
     definition leaves nothing behind from the previously active radio.  The
     rows marked csRem there (COMMAND PAUSE, ID CHARACTER, TRACKING ENABLE,
     UPDATE SECONDS) are RETIRED: CFGCA still accepts them from an old ini so
     it does not error, but they drive nothing, so they are absent here by
     intent rather than by oversight. }
   { ONE DX CLUSTER the operator connects to.

     NOT A FACTORY, and NY4I was explicit about why: "I am not suggesting that
     the user would state the type of cluster it is.  The user is just connected
     to one cluster at a time.  But they may want to have a list of frequently
     connected servers they use stored with different credentials for each."

     So there is no protocol type here and no driver -- every cluster is telnet.
     What varies is the SERVER AND THE CREDENTIALS, which is a library, not
     polymorphism.  I had proposed carrying a type discriminator "so it can grow
     into a factory"; that would have been a field nobody sets, answering a
     question nobody asked.

     Credentials are PER SERVER because they genuinely differ: a reverse-beacon
     node wants a bare callsign, a club cluster may want a password, and an
     operator with two calls logs into different clusters as different
     stations. }
   TClusterDefinition = class(TObject)
   public
      (* THE IDENTITY (issue 514), as a radio's and a rotator's. The cluster in
        use is tracked by it, because the name box is stored on every keystroke
        and so passes through other clusters' names while one is typed. *)
      Id: string;
      (* THE NAME ITS PASSWORD IS FILED UNDER in the vault; '' until the store
        gives it one. Never derived from Name. *)
      SecretName: string;
      // What the operator calls it, and what the drop-down shows.
      Name: string;
      // 'dxc.nc7j.com:7373' -- host and optional port, the spelling
      // TRCLUSTER.DAT uses so an entry can be pasted straight in.
      Server: string;
      // The callsign to log in AS.  Blank means "my station callsign", which is
      // what nearly everyone wants and nobody should have to type twice.
      LoginCall: string;
      Password: string;
      // Sent after the login is accepted -- filters, set/name, sh/dx.
      ConnectCommand: string;

      constructor Create;
      (* EVERYTHING BUT Id AND SecretName: the copy is another definition. *)
      procedure Assign(const aOther: TClusterDefinition);
   end;

   { ONE ROTATOR the operator has defined.  Shaped like TRadioDefinition on
     purpose: the operator's mental model is the same -- a thing with a name,
     a type, and how it is connected -- and reusing the shape means the
     Add/Edit/Remove machinery reads the same way on both pages.

     BANDS is the part that is NOT like a radio.  NY4I: "I could see a case of
     defining a band to a rotator and when we tell the program to turn the
     rotator for a contact on 20m, it knows to turn the Orion rotator but on 40
     meters, it turns the Yaesu rotator."  So rotators are not "define many,
     activate one" like radios -- they are "define many, each responsible for
     some bands", which is a different SELECTION model and the reason this
     carries a band list rather than being chosen by a profile. }
   { ONE BAND'S ENTRY IN THE BAND PLAN.

     Three numbers per band, and the ini shape they replace could express none
     of that directly: [BAND PLAN] held REPEATED keys -- twelve
     `BAND MAP CUTOFF FREQUENCY=` lines and up to twenty-four
     `FREQUENCY MEMORY=` ones -- with the band DERIVED from each frequency by
     CalculateBandMode, and the phone memory told apart from the CW one by an
     'SSB ' prefix inside the value. That works, but nothing about the file says
     what it means, and a value that lands in the wrong band is invisible.

     Keyed by the band SPELLING rather than a BandType, because this unit
     deliberately knows nothing about the program's types -- the same reason
     HEADER_SECTIONS repeats its section names as literals. uRadioConfigApply
     maps the spelling to a band; it is the half that is allowed to know. }
   TBandPlanEntry = class(TObject)
   public
      // The band spelling, as BandStringsArrayWithOutSpaces writes it: '160',
      // '80' ... '2'.  Not an ordinal: an ordinal silently re-points at a
      // different band the day the enum gains a member.
      Band: string;

      // 0 means NOT SET, and is not written to the file.  That distinction is
      // the whole reason these are not simply zeroed defaults: the editor
      // leaves a band's stored value alone when its cell is not a number, and
      // an absent entry has to survive the round trip to keep doing that.
      Cutoff: integer;    // BAND MAP CUTOFF FREQUENCY -- CW/data above, phone below
      CW: integer;        // FREQUENCY MEMORY
      SSB: integer;       // FREQUENCY MEMORY, with the old 'SSB ' prefix
   end;

   { ONE MAIN-WINDOW ELEMENT'S COLORS.

     Fifty elements, each with a foreground and a background drawn from a fixed
     18-entry palette.  They were never CFGCA rows: CheckCommand matches them by
     PREFIX against TWindows[..].mweName, so "CALLSIGN COLOR" and "CALLSIGN
     BACKGROUND" are recognised without either existing in any table.

     SPELLINGS, not ordinals -- 'YELLOW', not 15.  An ordinal silently
     re-points at a different color the day the palette gains an entry, and
     trBtnFace and trAlert were both added to the end of that enum at some
     point. }
   TElementColors = class(TObject)
   public
      Element: string;    // mweName, e.g. 'CALLSIGN'
      Foreground: string; // a tr4wColorsSA spelling, '' meaning not set
      Background: string;
   end;

   (* AN ANTENNA A ROTATOR TURNS (NY4I, 2026-12-06).  The station has antennas; a
     rotator turns one or more of them.  Two facts about an antenna decide how a
     heading is used, and neither belongs to the rotator:

     OffsetDegrees -- how far the antenna's beam points CLOCKWISE of the direction
     the rotator indicates.  A rotatable dipole mounted broadside to the main
     antenna has 90.  To point the beam at bearing B the rotator is sent B minus
     the offset; the beam is where the rotator reads plus the offset.

     BeamwidthDegrees -- the -3 dB width.  0 means not stated.  An AUTOMATIC turn
     is skipped while the beam is already within it; a turn the operator asks for
     is never skipped.

     Bands -- space-separated, blank meaning every band, as a rotator's own. *)
   TAntennaDefinition = class(TObject)
   public
      Id: string;
      Name: string;
      Bands: string;
      OffsetDegrees: integer;
      BeamwidthDegrees: integer;
      procedure Assign(const aOther: TAntennaDefinition);
      constructor Create;
   end;

   TRotatorDefinition = class(TObject)
   public
      // THE KEY -- see TRadioDefinition.Id. Note this is NOT RotatorId below,
      // which is the MODEL ('YAESU', 'ORION'); this identifies THIS rotator.
      //
      // It matters more here than anywhere else: the rotator editor writes
      // r.Name on EVERY KEYSTROKE in the name box, so a rename is not an event
      // that can be hooked -- it is a continuous stream of them, and the active
      // rotator was tracked by that same name.
      Id: string;
      Name: string;
      // Registry id from uRotatorRegistry: 'YAESU', 'ORION', 'DCU1',
      // 'ALFA SPID', 'PSTROTATOR'.  Opaque here -- the store knows no protocol.
      RotatorId: string;

      // Serial rotators.  The PortTypeSA vocabulary ('SERIAL 15'), the NAME and
      // never a combo index -- an index re-points at a different port the day
      // the list changes, which is the trap the radio store documents.
      ControlPort: string;
      // 0 uses the driver's default. Drivers without a default require a rate.
      BaudRate: integer;

      // Network endpoint. The driver's transport selects the port field.
      IPAddress: string;
      UDPPort: integer;
      TCPPort: integer;

      // Which bands this rotator turns for.  EMPTY MEANS ALL BANDS, which is
      // the right default for the overwhelmingly common case of one rotator:
      // an operator with a single antenna should not have to tick eleven boxes
      // to make it work.
      Bands: string;

      (* THE ANTENNAS THIS ROTATOR TURNS, by id, comma-separated.  When it names
        any, the bands the rotator serves are those of its antennas and Bands above
        is not used; when it names none (every rotator from before antennas), Bands
        is the claim, with no offset and no stated beamwidth. *)
      AntennaIds: string;

      (* LEGACY, READ ON LOAD ONLY (NY4I, 2026-12-07: "a legacy artifact").  It
        was "this rotator turns".  What turns now is TRadioConfigStore.RotatorIsLive:
        a rotator turns iff it turns an antenna.  The flag survives so
        MigrateRotatorBands can give a rotator that was active with a blank Bands
        an all-bands antenna; it is not saved. *)
      Active: boolean;

      procedure Assign(const aOther: TRotatorDefinition);

      constructor Create;
   end;

   TRadioDefinition = class(TObject)
   public
      // THE KEY, and it is not the name.  A profile refers to a radio by Id, so
      // renaming is a non-event: nothing else has to be found and fixed.
      //
      // It used to be the Name, and that cost NY4I a profile: renaming K4Z to
      // K40 left the active profile pointing at a radio that no longer existed
      // (2026-08-28).  "Changeable names are not good for keys in any context.
      // GUID is cheap and universally unique."
      //
      // Assigned when the radio is created and never rewritten.  A store read
      // from an older file has none, so one is minted on load -- see LoadRadios.
      Id: string;
      // What the OPERATOR sees and types.  Unique within a store because two
      // radios called K3 would be unusable in the combo boxes, not because
      // anything keys on it.
      Name: string;
      // Registry id, e.g. 'K3', 'IC7300', 'TCI', 'HAMLIBANY'.  Opaque here.
      RegistryId: string;
      Transport: TRadioTransport;

      // --- serial transport ------------------------------------------------
      // ControlPort is the PortTypeSA vocabulary ('SERIAL 15', 'NONE') -- the
      // NAME, never a combo index.  An index would silently re-point at a
      // different port the next time the machine enumerates differently.
      ControlPort: string;
      BaudRate: integer;          // 0 = leave to the registry/model default
      SerialFormat: string;       // '8N1' etc.; '' = registry default
      CatRTS: string;             // tr4w_RTSDTRType vocabulary
      CatDTR: string;

      // --- network transport -----------------------------------------------
      IPAddress: string;
      TCPPort: integer;           // 0 = the model's default port
      NetworkUsername: string;
      NetworkPassword: string;    // plaintext -- see the unit header

      // --- keyer lines on this radio's port --------------------------------
      // FUTURE (NY4I 2026-08-05): these four are properties of a KEYER, not of
      // a radio, and they are here only because that is where the legacy config
      // keys put them.  The intended shape is the one this unit already uses for
      // radios -- a library of DEFINED keyers (WinKeyer, YCCC, CPU/LPT,
      // CW-by-CAT), each with its own name, port and line settings, with the
      // radio naming one.  Then "which keyer does this radio use" is a
      // reference, exactly like "which radio is in slot 1".
      //
      // GATED ON the CW keyer settings arriving in Preferences.  Doing it
      // earlier would leave a keyer defined in one place and configured in
      // another, which is worse than the present arrangement.
      //
      // Worth folding in at the same time: ActiveCWKeyer's precedence chain
      // (CAT -> WinKeyer -> YCCC -> CPU) is an artifact of the original if/else
      // ordering rather than a decision, and a named keyer reference turns it
      // into a lookup -- which is what the proposed "CW INTERFACE" command was
      // for.  See docs\CW_Keyer_Factory_Plan.md.
      KeyerOutputPort: string;
      KeyerRTS: string;
      KeyerDTR: string;
      KeyerStopBits: integer;

      (* AN INVERTED KEYING INTERFACE -- LOGK1EA keys `aKeyDown xor
        SerialInvert`, for a keying line wired the other way up.

        IT HAD NO HOME UNTIL 2026-09-13, and that is why it is here. The only
        way to set it was the word INVERT appended to the config value of
        KEYER RADIO n OUTPUT PORT, read by a crA hook that did
        StringHas(CMD, 'INVERT'). So it was a FLAG SMUGGLED INSIDE A PORT
        NAME, which is also why it could not survive the port becoming an OS
        name: 'COM7 INVERT' is not a port. *)
      KeyerInvert: boolean;

      // --- CW ---------------------------------------------------------------
      CWByCAT: boolean;
      CWSpeedSync: boolean;

      // --- model particulars ------------------------------------------------
      UseHamLib: boolean;
      HamLibID: integer;          // HamLib rig_model; 0 = the model's default (uRadioRegistry.HamLibModelFor)
      ReceiverAddress: integer;   // CI-V address; 0 = the model's default
      IcomDataModeID: integer;
      IcomFilterByte: integer;
      WideCWFilter: boolean;
      FT1000MPCWReverse: boolean;
      FrequencyAdder: integer;
      StartupCommand: string;
      PollingEnable: boolean;
      // Auto-info level.  The radio pushes state changes instead of being
      // polled for them.  Per RADIO, not per station: a K3 and a K2 on the
      // same desk can want different levels, and what a level MEANS is the
      // driver's business.
      //
      //   -1  let the RADIO decide (the default, and what a new definition
      //       gets) -- an Elecraft chooses 2, anything else ignores it
      //    0  explicitly OFF: poll for everything, the historic behaviour
      //   1+  an explicit level the operator has chosen
      //
      // The three-way split exists because "off" and "not chosen" are
      // different answers, and collapsing them would mean a driver could
      // never have a default of its own.
      AutoInfoLevel: integer;
      (* How often, in milliseconds, the polling thread asks this radio for
        its frequency -- FREQUENCY_POLL_RATE_MIN..MAX, default
        FREQUENCY_POLL_RATE_DEFAULT. It is the polling loop's tick for every
        radio except a HamLib one, and for a serial radio whose driver
        declares honorsFreqPollRate it is also the CAT poll interval. See
        uRadioPolling.pFactoryRadio. *)
      FrequencyPollRate: integer;

      constructor Create;
      procedure Assign(const aSource: TRadioDefinition);
      function Clone: TRadioDefinition;
      // Field-by-field equality, so a dialog can answer "did the operator
      // actually change anything" without tracking a dirty flag on fifteen
      // controls -- a flag that is wrong the moment someone adds a sixteenth
      // and forgets to wire it.  Name is included: renaming IS a change.
      function SameAs(const aOther: TRadioDefinition): boolean;

      // One line for a list box: 'K4D [192.168.73.108:9200]' or
      // 'IC-7100 [SERIAL 17 @ 19200]'.  Presentation, but it belongs with the
      // data so every UI spells it the same way.
      function DisplaySummary: string;
   end;

   { Which two radios are live, and how CW reaches each of them.

     A profile is the thing the operator switches: "Home SO2R", "Portable".
     Radio1Name/Radio2Name refer to definitions BY NAME; '' means the slot is
     empty, which is how a single-radio profile is expressed. }
   TStationProfile = class(TObject)
   private
      FTwoRadioMode: boolean;
      FTwoRadioModeStated: boolean;
      procedure SetTwoRadioMode(const aValue: boolean);
   public
      Name: string;
      { THE REFERENCE IS THE ID. The two names below are a MIRROR kept for the
        file to stay readable and for a store written by this build to remain
        openable by an older one -- nothing resolves through them except the
        migration of a file that predates ids. }
      Radio1Id: string;
      Radio2Id: string;
      Radio1Name: string;
      Radio2Name: string;
      DefaultActiveSlot: integer;   // 1 or 2
      // CW output per slot: 'CAT', 'NONE', or the NAME of a keyer device.
      //
      // SENTINEL AND REFERENCE IN ONE FIELD, which is why the keyer id lives
      // beside it rather than replacing it: 'CAT' and 'NONE' are answers, not
      // devices, and they have no id to hold.
      CWOutput1: string;
      CWOutput2: string;
      // The keyer's Id when CWOutput names a device, and '' for CAT and NONE.
      // THIS is the reference; the name above is the readable mirror, refreshed
      // from the id on save so the two cannot disagree.
      CWOutput1Id: string;
      CWOutput2Id: string;
      SpeedSync1: boolean;
      SpeedSync2: boolean;
      (* WHETHER STARTUP CONNECTS THIS PROFILE'S RADIOS (issue 286, NY4I).
        On the PROFILE because a profile is what names the radios in the
        slots; a station-wide flag (the old general.autoConnect, which nothing
        ever read) cannot say what a given pair should do, and a per-radio
        flag cannot say what a slot should do. True by default, and an absent
        key reads True: every start before this connected the active
        profile's radios regardless of the old box. Activate and Reset Radio
        Ports always connect -- this is the start-up decision only. *)
      ConnectAtStartup: boolean;

      constructor Create;
      procedure Assign(const aSource: TStationProfile);
      function Clone: TStationProfile;
      function SameAs(const aOther: TStationProfile): boolean;
      // Slot lookup without the caller writing the same if/else every time.
      function RadioIdForSlot(const aSlot: integer): string;
      function RadioNameForSlot(const aSlot: integer): string;
      function ReferencesRadioId(const aRadioId: string): boolean;
      function ReferencesRadio(const aRadioName: string): boolean;

      (* TWO RADIO MODE WHILE THIS PROFILE IS IN USE (issue 538), the box
        "SO2R enabled". Giving it a value states it. A profile that has never
        stated one -- a file from before the box did anything, a profile just
        created -- is given the mode the station is in, by
        TRadioConfigStore.StateTwoRadioModeWhereMissing. *)
      property TwoRadioMode: boolean read FTwoRadioMode write SetTwoRadioMode;
      property TwoRadioModeStated: boolean read FTwoRadioModeStated;
   end;

   (* THE START-UP RULE, as a function so it is testable without a radio. No
     profile -- no library, no active profile, or one that did not resolve --
     connects, which is what every start did before issue 286: the slots keep
     whatever configuration they already had, and an unresolved profile
     must never quietly mean "no radios". *)
   function ProfileConnectsAtStartup(const aProfile: TStationProfile): boolean;

type
   { WHAT IS ACTUALLY ON THE AIR, as opposed to what is stored.

     WHY THIS EXISTS.  A radio's settings reach the running program by exactly
     one route: uRadioConfigApply.ApplyRadioToSlot renders the definition into
     the configuration, and nothing else writes those globals.  That routine is
     called from startup and from ApplyProfile -- and from nowhere else -- so
     SAVING an edited radio changed the library and left the live radio holding
     whatever it was given when TR4W started.

     That is the defect NY4I hit on an IC-9700 over LAN (2026-09-24) and had
     seen before without pinning down: the correct password was in the store,
     every reconnection logged 'network credentials set' one second before it
     tried, the radio rejected the login every time, and a restart of the same
     binary against the same file logged in first try.  Nothing was stale
     except the copy in the running process, and nothing said so.

     So: the applier records here what it put on the air, and the settings
     screen asks whether the store has since moved away from it.  Recording
     happens INSIDE the applier rather than at its call sites, which is what
     stops a future third call site from being forgotten.

     It is deliberately a plain value comparison with no dependency on TR4W --
     this unit is linked by the unit tests and the live program alike, so the
     rule "a changed radio must be re-applied" is testable without a radio,
     a socket or a running application. }
   TAppliedRadioSnapshot = class(TObject)
   private
      { 1..2, matching the radio slots.  nil means "this slot was applied as
        empty", which is NOT the same as "nothing has been applied yet" -- see
        HasRecorded. }
      FSlot: array[1..2] of TRadioDefinition;
      FRecorded: array[1..2] of boolean;
      { THE PROFILE-LEVEL HALF OF A SLOT: how CW reaches it and whether its
        speed follows the keyer.  Not on the radio definition (the profile's
        copy is the one the applier renders and the operator edits), so the
        definition comparison above cannot see a change to either. }
      FSpeedSync: array[1..2] of boolean;
      FCWOutput: array[1..2] of string;
      FCWOutputId: array[1..2] of string;
      FProfileRecorded: array[1..2] of boolean;
      { THE KEYER DEVICE A SLOT WAS APPLIED WITH -- a copy, for the reason
        RecordSlot copies the radio.  The CW-output string above names the
        device; it cannot see the device's own port or settings change, and
        a WinKeyer moved to another port and saved has to be reopened. }
      FKeyer: array[1..2] of TKeyerDefinition;
      FKeyerRecorded: array[1..2] of boolean;
   public
      destructor Destroy; override;

      { Forget everything.  A slot that has never been recorded never reports a
        change: there is nothing to have changed FROM, and reporting one would
        make the settings screen restart radios it had not touched. }
      procedure Clear;

      procedure RecordSlot(const aSlot: integer; const aRadio: TRadioDefinition);
      function HasRecorded(const aSlot: integer): boolean;

      { True if aRadio would configure the slot differently from what was last
        applied to it.  Identity counts as well as settings: a slot holding a
        different radio that happens to be configured identically is a change
        the operator will expect to see honoured. }
      function SlotChanged(const aSlot: integer;
                           const aRadio: TRadioDefinition): boolean;

      { What the profile put on the air for this slot: its CW output (the
        name, and the keyer Id when it names a keyer -- CWOutputNId) and its
        speed-sync flag.  Written by the applier beside RecordSlot. }
      procedure RecordProfileSlot(const aSlot: integer;
                                  const aSpeedSync: boolean;
                                  const aCWOutput: string;
                                  const aCWOutputId: string);

      { True if the profile's CW output for the slot differs from what was
        applied.  A change here needs the keyer rebuilt, which only a full
        profile re-apply does.  False when nothing was recorded.

        BY ID WHEN BOTH SIDES HAVE ONE, the name otherwise (review H6).  A
        keyer RENAME rewrites the profile's CW output name and keeps its Id,
        so by name it was a change, and Save tore down and rebuilt both radio
        links mid-contest.  CAT, NONE and a profile written before keyer ids
        carry no Id, so for them -- and for a keyer swapped for CAT -- the name
        still decides.  Residual: a pre-id profile renamed rebuilds once. }
      function CWOutputChanged(const aSlot: integer;
                               const aCWOutput: string;
                               const aCWOutputId: string): boolean;

      { True if the profile's speed-sync flag differs from what was applied.
        A single flag on the running radio: it can be set live, with no
        teardown.  False when nothing was recorded. }
      function SpeedSyncChanged(const aSlot: integer;
                                const aSpeedSync: boolean): boolean;

      { The keyer device the slot's CW output resolved to when it was applied
        (nil: none -- CAT, the radio's own port, or NONE).  Written by the
        applier's keyer step, which runs at startup and on every apply. }
      procedure RecordKeyerSlot(const aSlot: integer;
                                const aKeyer: TKeyerDefinition);

      { True if aKeyer would configure the slot's keyer differently from what
        was applied: a different device (Id), or the same one with a changed
        kind, port or setting (TKeyerDefinition.SameDeviceSettingsAs).  A
        RENAME is not a change.  False when nothing was recorded. }
      function KeyerSlotChanged(const aSlot: integer;
                                const aKeyer: TKeyerDefinition): boolean;
   end;

   { The library itself: radios, profiles, and which profile is active. }
   TRadioConfigStore = class(TObject)
   private
      FExternalLoggers: TExternalLoggerConfig;
      FRadios: TObjectList<TRadioDefinition>;
      FRotators: TObjectList<TRotatorDefinition>;
      FAntennas: TObjectList<TAntennaDefinition>;
      FBandPlan: TObjectList<TBandPlanEntry>;
      FColors: TObjectList<TElementColors>;
      FClusters: TObjectList<TClusterDefinition>;
      FUnknownKeys: TStringList;
      (* The Ids of the radios LoadFromJSON read with no frequencyPollRate
        member -- see SeedUnstatedFrequencyPollRates. A TList<string>, not a
        TStringList: an Id is a native string, and a TStringList would narrow
        it to AnsiString on every Add and IndexOf. *)
      FPollRateUnstated: TList<string>;
      FActiveClusterId: string;
      (* The contest last opened -- its .db, reopened by New Contest's "Last
         Contest" button (a .cfg before a contest became its database). NOT a
         setting -- it is bookkeeping, which is why it lives in `general` beside
         activeProfile rather than in `commands`, and why it is deliberately
         absent from Preferences and from the search index. It moved here from
         tr4w.ini (NY4I, 2026-08-16): that one WritePrivateProfileString was the
         only thing recreating the ini file, so a station whose settings had all
         reached the JSON still got an ini back on every start. *)
      FLatestConfigFile: string;
      { Whether TR4W has already offered to set MY GRID.  Asked ONCE per
        installation, not once per start: an operator who does not want a grid
        should not be asked again every time they open the program, and one who
        does can set it in Preferences > Station, where it is also searchable. }
      FGridPromptShown: boolean;
      (* The same, for downloading the POTA park list (issue 400). *)
      FParkListOfferShown: boolean;
      { The export headers -- tr4w.ini's [REPORT] and [ERMAKREPORT] sections,
        moved here. One Name=Value list per section, using the same _TAG
        spellings the ini used, so the tag table in uCbrSum stays the single
        source of truth for what a header contains.
        NOT settings: they are not CFGCA rows, were never registered, and do not
        appear in Preferences or the search index. See uCabrilloHeader.

        A MAP rather than a field per section: ERMAK is the same kind of thing
        as the Cabrillo header -- the Russian format's own header block, written
        by the same dialog with FormatSpecification swapped -- so giving it its
        own field would have duplicated the load/save/seed path that already
        exists, and the two copies would drift. }
      FHeaders: TStringList;   // section name -> TStringList, owned
      FProfiles: TObjectList<TStationProfile>;
      FActiveProfileName: string;
      (* ~~FAutoConnectOnStartup~~ (general.autoConnect) -- DELETED for issue
        286. Saved and shown in Preferences since 2026-08-05 and read by
        nothing; connecting at startup is the profile's ConnectAtStartup. *)
      FKeepLegacyIni: boolean;

      // TCI SERVER -- ITS OWN SECTION, not three more keys in "general".
      //
      // Enabled started life as general.tciServer, which was wrong for a reason
      // that only became visible when the second setting arrived: general is a
      // junk drawer, and a subsystem with five settings is not a general
      // setting (NY4I spotted it in the file).  udpBroadcast is already a
      // top-level section and TCI is the same KIND of thing -- a network
      // service TR4W offers -- so it gets the same treatment.
      //
      // Debug and MaxTxSeconds were in tr4w.ini only because they had nowhere
      // else to live; they are the reason this could not stay as it was.
      FTCIServerEnabled: boolean;
      FTCIPort: integer;
      FTCIBindAll: boolean;
      FTCIDebug: boolean;
      FTCIMaxTxSeconds: integer;

      // LOGGING -- consolidated here because it was "all over the place"
      // (NY4I): a level in one ini key, three HamLib switches in others, a
      // telnet switch in another, and TCI's in a third file.  The Preferences
      // Logging section is the one place, so the store needs one home for it.
      //
      // THE LEVEL IS STORED AS ITS SPELLING, NOT ITS ORDINAL.  tLogLevels is a
      // Pascal enum; writing 5 to the file would silently change meaning the
      // day anyone inserts a level in the middle, and the operator reading
      // their own settings file would learn nothing from "5".  'DEBUG' is
      // stable under reordering and is the same vocabulary the ini used, so an
      // old value pasted into the new file still means what it says.
      //
      // EMPTY MEANS "NO OPINION", AND THAT IS THE DEFAULT (2026-09-19). The
      // level's home is Settings.Log.DebugLevel, whose constructor carries
      // NY4I's default (DEBUG, 2026-09-14). This field used to default to
      // 'INFO' and the apply layer pushed that over the settings object at
      // every start, so a fresh install ran at INFO and then SAVED INFO --
      // two homes for one setting, and the wrong one won. A level is written
      // here only when an operator has chosen one; absent, the settings
      // object's value stands.
      FLogLevelName: string;
      FHamLibDebug: boolean;
      FHamLibAsyncOnly: boolean;
      FHamLibTrace: boolean;
      FTelnetDebug: boolean;

      // Was there a logging section in the file we loaded?
      //
      // This is the MIGRATION SIGNAL, and it is needed because these settings
      // are not being renamed within this file (as tci.enabled was) -- they are
      // arriving from tr4w.ini, a different file this unit deliberately knows
      // nothing about.  So the store cannot do the fallback itself; it can only
      // report "I had nothing to load", and the apply layer -- which can read
      // the ini -- seeds from there exactly once.  Without this an operator
      // with DEBUG LOG LEVEL = DEBUG in their ini would silently drop to INFO
      // on upgrade, at the moment they were trying to diagnose something.
      FHasLoggingSection: boolean;

      // RETIRED CFGCA ROWS, name -> value.
      //
      // A generic map rather than a hand-written field per setting, because
      // "everything moves to JSON" (NY4I) means ~400 CFGCA rows eventually
      // land here and a field each is not a plan.  The KEY IS THE COMMAND
      // NAME exactly as CFGCA spells it ('MY SECTION'), so there is no
      // second vocabulary to drift: the applier hands each pair straight
      // back to CheckCommand, which already knows the type, the bounds and
      // the hook.
      //
      // Structured sections (radios, profiles, keyers, tci, logging) stay
      // structured -- those are objects with shape, not flat legacy rows.
      FCommands: TStringList;
      procedure LoadRadio(const aIni: TCustomIniFile; const aSection, aName: string);
      procedure SaveRadio(const aIni: TCustomIniFile; const aRadio: TRadioDefinition);
      procedure LoadProfile(const aIni: TCustomIniFile; const aSection, aName: string);
      procedure SaveProfile(const aIni: TCustomIniFile; const aProfile: TStationProfile);
      // Frees the per-section lists FHeaders owns.  TStringList.OwnsObjects is
      // not relied on: it is a property this code would have to remember to set,
      // and forgetting it leaks silently rather than failing.
      procedure ClearHeaders;
   public
      constructor Create;
      destructor Destroy; override;

      property ExternalLoggers: TExternalLoggerConfig read FExternalLoggers;

      procedure Clear;

      // --- radios -----------------------------------------------------------
      function RadioCount: integer;
      function Radio(const aIndex: integer): TRadioDefinition;
      // Case-INSENSITIVE, because the operator typing 'k4' means the 'K4' they
      // already defined, and a store holding both would be a trap.
      function FindRadio(const aName: string): TRadioDefinition;
      function IndexOfRadio(const aName: string): integer;
      // Takes ownership of aRadio.  Returns False (and frees nothing) if the
      // name is blank or already taken -- the caller still owns it then.
      function AddRadio(const aRadio: TRadioDefinition; out aError: string): boolean;
         (* A COPY IS A NEW RADIO: its own id and an unused name.  Clone keeps
           the id, which is right for an editor and wrong here. *)
         function DuplicateRadio(const aSource: TRadioDefinition;
                                 out aError: string): TRadioDefinition;
         (* Moves the CW outputs that name a repaired keyer to its new id. *)
         procedure FollowKeyerRepairs(const aRepairs: TDefinitionRepairs);
      // Refuses while any profile still refers to it: a dangling reference is
      // a profile that silently loses a radio, which is worse than a refusal.
      function DeleteRadio(const aName: string; out aError: string): boolean;
      function FindRadioById(const aId: string): TRadioDefinition;
      function SetProfileRadioByName(const aProfile: TStationProfile;
                                     const aSlot: integer;
                                     const aName: string): boolean;
      function RenameRadio(const aOldName, aNewName: string; out aError: string): boolean;
      // A name not yet in use, derived from aBase ('K3', 'K3 (2)', ...).
      function UniqueRadioName(const aBase: string): string;

      // --- profiles ---------------------------------------------------------
      function ProfileCount: integer;
      function Profile(const aIndex: integer): TStationProfile;
      function FindProfile(const aName: string): TStationProfile;
      function AddProfile(const aProfile: TStationProfile; out aError: string): boolean;
      function DeleteProfile(const aName: string; out aError: string): boolean;
      function ActiveProfile: TStationProfile;
      (* aMode for every profile that has not stated its two radio mode; how
        many that were. *)
      function StateTwoRadioModeWhereMissing(const aMode: boolean): integer;

      // --- whole-store checks ------------------------------------------------
      // Everything that makes a store unusable: duplicate names, profiles
      // pointing at radios that are gone, one profile using one radio twice,
      // and (SO2R only) two live radios fighting over one serial port.
      function Validate(out aError: string): boolean;

      // --- persistence -------------------------------------------------------
      // JSON is the format of record (settings\tr4w.json).  The ini pair below
      // is kept for reading a store written before the move, and for
      // SeedFromLegacyIni, which reads tr4w.ini and always will.
      //
      // A JSON object rather than an ini-shaped adapter, deliberately.  The
      // ini encodes a radio's NAME IN ITS SECTION HEADER ('[Radio.K3]'), so a
      // name has to survive being an ini section -- brackets, '=' and leading
      // or trailing spaces are all hazards there and none of them are hazards
      // in a value.  Radios and profiles are therefore JSON ARRAYS whose name
      // is an ordinary field.
      //
      // aRoot is the CALLER'S in both directions: LoadFromJSON does not free
      // it, and SaveToJSON returns a new object the caller owns.
      procedure LoadFromJSON(const aRoot: TJSONObject);
      function  SaveToJSON: TJSONObject;

      // Whole-file convenience.  LoadFromFile returns False when the file is
      // absent or unreadable so the caller can fall back to a migration, and
      // raises nothing on malformed JSON -- a corrupt settings file must not
      // stop the program from starting.
      function  LoadFromFile(const aFileName: string; out aError: string): boolean;

      { WRITES ONLY THIS STORE'S SECTIONS, and so is NOT the way to save the
        configuration file.

        tr4w.json also holds the keyer library and the UDP settings, which this
        object knows nothing about -- so calling this drops them.  Two callers
        added on 2026-08-21 did exactly that: saving a band plan would have
        deleted every configured keyer.

        uTR4WConfigFile.SaveConfig is the ONE writer.  It preserves the sections
        it was not given, so `SaveConfig(file, store, nil, nil)` writes this
        store and leaves the others alone.  Kept public only because SaveConfig
        itself and the unit tests use it; call it from nowhere else.
        (NY4I, 2026-08-22: "two paths to write anything is a bad idea.") }
      procedure SaveToFile(const aFileName: string);

      // aIni is the CALLER'S -- this never opens or frees a file.
      procedure LoadFrom(const aIni: TCustomIniFile);
      procedure SaveTo(const aIni: TCustomIniFile);

      // --- first run ----------------------------------------------------------
      // Read the legacy [Radio] section of tr4w.ini and build one definition
      // per configured slot plus a 'Default' profile.  READ-ONLY on the legacy
      // file: seeding must never be able to damage the configuration the
      // operator is still using.
      class function LegacyIniHasRadios(const aIni: TCustomIniFile): boolean;
      procedure SeedFromLegacyIni(const aIni: TCustomIniFile);

      (* THE ONE SEEDING DECISION (issue 443). Seeds only when the ini holds
        radios AND this library holds none, so a second call -- or a call on a
        station that already has a library -- adds nothing. Answers the number
        of radios the library holds afterwards when it seeded, else 0; not the
        ini's slot count, because AddRadio may refuse a slot. *)
      function SeedFromLegacyIniIfEmpty(const aIni: TCustomIniFile): integer;

      (* True while the ini still holds radios this library lacks -- the
        removal prompt must not be offered then (issue 443). "Lacks" is "holds
        no radio at all": once the library has one, the operator's library is
        the authority and the ini is history. *)
      function LegacyIniHoldsUnmigratedRadios(const aIni: TCustomIniFile): boolean;

      property ActiveProfileName: string read FActiveProfileName write FActiveProfileName;

      { The operator was offered the removal of a now-unused tr4w.ini and said
        no.  Recorded so the question is asked ONCE: a prompt that returns every
        start is not a choice, it is nagging. }
      property KeepLegacyIni: boolean read FKeepLegacyIni write FKeepLegacyIni;

      (* KEYS IN settings\tr4w.json THAT THIS BUILD DOES NOT KNOW, as
        'section.key', collected while loading.

        REPORTED BY THE CALLER, NOT HERE. This unit deliberately has no logger
        -- it is the store, and keeping it free of MainUnit is what lets it be
        unit-tested. uRadioConfigApply owns the reporting.

        WHY IT IS WORTH REPORTING AT ALL. SaveToJSON builds each section from a
        fixed list of keys, so anything this build does not recognise is
        SILENTLY DROPPED the next time the file is written -- there is no
        preservation and no warning. NY4I added an unknown key deliberately to
        see what happened and nothing did (2026-09-02): "I do not necessarily
        have an issue if the unknown option is deleted (if it cannot be
        helped). But if so, an ERROR log message would be the bare minimum."

        A TYPO IS THE COMMON CASE. 'hamLibTrace' for 'hamlibTrace' reads as a
        setting that does nothing, and without this it looks identical to a
        setting that is not working. *)
      property UnknownKeys: TStringList read FUnknownKeys;

      (* THE ONE-TIME MOVE OF THE STATION'S FREQUENCY POLL RATE ONTO EACH
        RADIO (issue 235 step 3).

        A radio read from a file written before the move has no
        frequencyPollRate member. LoadFromJSON gives it the default and
        remembers it here; this assigns aRate (clamped) to every such radio
        and forgets them. Answers how many radios actually CHANGED, so the
        caller saves only when the file would differ -- a former rate equal
        to the default needs no write, because an absent member already reads
        as the default.

        Kept out of the loader on purpose: the former rate lives in the
        settings section and the legacy bucket, and the settings section may
        have been rewritten (dropping it) before this store is read. The
        caller captures it at the settings load and hands it in.

        UNTIL IT RUNS, SaveToJSON leaves such a radio's member out (unless
        its rate has been changed from the default), so a save that happens
        first cannot turn "no rate yet" into "chose 10". *)
      function SeedUnstatedFrequencyPollRates(const aRate: integer): integer;

      // Offers a TCI server so other programs can reach the radio THIS
      // program has the COM port open on.  Station-wide, not a property of any
      // one radio or profile -- which is why it is NOT inside the radios
      // array.  See the field declarations for why it has its own section
      // rather than sitting in "general".
      property TCIServerEnabled: boolean read FTCIServerEnabled write FTCIServerEnabled;
      // ZERO MEANS "THE SERVER'S DEFAULT", not port zero.
      //
      // The store deliberately does NOT name 50001.  That constant belongs to
      // uTCIServer, and this unit's uses clause is pure RTL on purpose --
      // uTestRadioConfigStore links it standalone, so reaching for uTCIServer
      // would drag LOGRADIO and MainUnit into the test EXE to learn one
      // integer.  Copying the number here instead would be two defaults for
      // one setting, which is the duplication this whole section exists to
      // remove.  So the sentinel says "not chosen" and the apply layer, which
      // can see both, substitutes the real default -- the same idiom as
      // AutoInfoLevel's negative "you decide".
      property TCIPort: integer read FTCIPort write FTCIPort;
      property TCIBindAll: boolean read FTCIBindAll write FTCIBindAll;
      property TCIDebug: boolean read FTCIDebug write FTCIDebug;
      property TCIMaxTxSeconds: integer read FTCIMaxTxSeconds write FTCIMaxTxSeconds;

      // Logging.  The level is a SPELLING ('NONE'..'TRACE') -- see the field.
      // The store does not know tLogLevels exists; translating the spelling to
      // the enum is the apply layer's job, for the same reason it owns the TCI
      // globals: this unit's uses clause stays pure RTL so the store can be
      // unit-tested without linking VC and the world.
      property LogLevelName: string read FLogLevelName write FLogLevelName;
      property HamLibDebug: boolean read FHamLibDebug write FHamLibDebug;
      property HamLibAsyncOnly: boolean read FHamLibAsyncOnly write FHamLibAsyncOnly;
      property HamLibTrace: boolean read FHamLibTrace write FHamLibTrace;
      property TelnetDebug: boolean read FTelnetDebug write FTelnetDebug;

      // False when the loaded file had no logging section -- see the field.
      // Read-only: only a load can answer it.
      property HasLoggingSection: boolean read FHasLoggingSection;

      // Retired CFGCA rows as name=value.  Owned by the store; callers read
      // and write entries but do not free it.
      property Commands: TStringList read FCommands;

      { The rotator library.  Same shape as the radio one -- see AddRadio for
        why Add takes ownership. }
      { THE BAND PLAN.  SetBand is an upsert by spelling, so the editor can
        write every band it has without first asking what is already there, and
        a band whose values are all 0 is REMOVED rather than stored as zeros --
        see TBandPlanEntry on why 0 has to mean absent. }
      { MAIN-WINDOW COLORS.  SetElementColors is an upsert by element name, and
        an entry with neither color set is REMOVED rather than stored blank --
        the same rule as the band plan, and for the same reason: "not set" has
        to mean "leave the compiled default alone". }
      function  ColorCount: integer;
      function  ColorEntry(const aIndex: integer): TElementColors;
      function  FindElementColors(const aElement: string): TElementColors;
      procedure SetElementColors(const aElement, aForeground, aBackground: string);

      function  BandPlanCount: integer;
      function  BandPlanEntry(const aIndex: integer): TBandPlanEntry;
      function  FindBandPlan(const aBand: string): TBandPlanEntry;
      procedure SetBandPlan(const aBand: string; const aCutoff, aCW, aSSB: integer);

      function  RotatorCount: integer;
      function  Rotator(const aIndex: integer): TRotatorDefinition;
      function  IndexOfRotator(const aName: string): integer;
      function  AddRotator(const aRotator: TRotatorDefinition): boolean;
      procedure DeleteRotator(const aIndex: integer);
      (* WHETHER A ROTATOR TURNS AT ALL (NY4I, 2026-12-07).  It does iff it turns at
        least one antenna in the library -- antennas are the only source of the
        bands a rotator serves.  A station that has defined NO antennas at all is
        the one exception: its FIRST rotator turns, for every band, so a
        one-rotator station needs no setup.  The legacy Active flag is not asked;
        it is read on load only, by MigrateRotatorBands. *)
      function  RotatorIsLive(const aRotator: TRotatorDefinition): boolean;
      (* LEGACY, read on load only: the first rotator whose old Active flag is set,
        -1 when none is.  Nothing decides what turns from it any more. *)
      function  IndexOfActiveRotator: integer;
      function  ActiveRotatorCount: integer;
      function  UniqueRotatorName(const aBase: string): string;

      { The antenna library.  A rotator turns the antennas it names. }
      function  AntennaCount: integer;
      function  Antenna(const aIndex: integer): TAntennaDefinition;
      function  IndexOfAntenna(const aName: string): integer;
      function  AntennaById(const aId: string): TAntennaDefinition;
      function  AddAntenna(const aAntenna: TAntennaDefinition): boolean;
      { Also takes the antenna off every rotator that turned it. }
      procedure DeleteAntenna(const aIndex: integer);
      function  UniqueAntennaName(const aBase: string): string;
      (* A ROTATOR'S OLD BANDS TEXT BECOMES AN ANTENNA (NY4I, 2026-12-07: antennas are the
        only source of bands).  Run once on load; a rotator that already has antennas is
        left alone.  A rotator with a blank Bands gets an all-bands antenna only when it
        was marked Active (the legacy flag, or the legacy activeRotator id / name), so
        the rotator that turned before still turns; any other is left with none. *)
      procedure MigrateRotatorBands;
      function  RotatorTurnsAntenna(const aRotator: TRotatorDefinition;
                                    const aAntennaId: string): boolean;
      procedure SetRotatorTurnsAntenna(const aRotator: TRotatorDefinition;
                                       const aAntennaId: string; const aOn: boolean);
      (* ONE ANTENNA HAS ONE ROTATOR (NY4I, 2026-12-07).  Hands the antenna to aRotator and
        takes it off every other; nil leaves it with none. *)
      procedure AssignAntennaToRotator(const aAntennaId: string;
                                       const aRotator: TRotatorDefinition);
      (* The rotator that turns the antenna, or nil. *)
      function  RotatorForAntenna(const aAntennaId: string): TRotatorDefinition;

      { The cluster library.  One is ACTIVE -- the one TR4W connects to. }
      function  ClusterCount: integer;
      function  Cluster(const aIndex: integer): TClusterDefinition;
      function  IndexOfCluster(const aName: string): integer;
      function  AddCluster(const aCluster: TClusterDefinition): boolean;
      procedure DeleteCluster(const aIndex: integer);
      function  UniqueClusterName(const aBase: string): string;
      function  ActiveCluster: TClusterDefinition;
      function  ClusterById(const aId: string): TClusterDefinition;
      function  GetActiveClusterName: string;
      procedure SetActiveClusterName(const aName: string);
      (* THE CLUSTER IN USE, BY ID (issue 514). '' is none. *)
      property  ActiveClusterId: string read FActiveClusterId write FActiveClusterId;
      (* The same by name, for a caller that has only that. A name that is no
        cluster's chooses none. *)
      property  ActiveClusterName: string read GetActiveClusterName write SetActiveClusterName;
      (* LEGACY: THE OLD SINGLE CHOICE, over each definition's Active flag.  Reading
        gives the first rotator marked active, writing makes that one the ONLY one.
        WHICH ROTATORS TURN is RotatorIsLive, not this: the flags are read from an
        older file so MigrateRotatorBands can give the rotator that turned an
        antenna, and are no longer saved. *)
      function GetActiveRotatorId: string;
      function GetActiveRotatorName: string;
      procedure SetActiveRotatorId(const aId: string);
      procedure SetActiveRotatorName(const aName: string);
      property  ActiveRotatorName: string read GetActiveRotatorName write SetActiveRotatorName;
      property  ActiveRotatorId: string read GetActiveRotatorId write SetActiveRotatorId;
      property  LatestConfigFile: string read FLatestConfigFile write FLatestConfigFile;
      property  GridPromptShown: boolean read FGridPromptShown write FGridPromptShown;
      property  ParkListOfferShown: boolean read FParkListOfferShown write FParkListOfferShown;
      { The Name=Value list for one export header section ('REPORT',
        'ERMAKREPORT'). Created on demand, so a caller never has to test for
        nil and an unknown section is an empty header rather than a crash. }
      function  Header(const aSection: string): TStringList;
      function  CommandValue(const aCommand: string; const aDefault: string = ''): string;
      procedure SetCommand(const aCommand, aValue: string);
   end;

const
   // Bumped only when the on-disk schema changes in a way a reader must know
   // about.  Written to [General]; nothing reads it yet, deliberately -- it is
   // here so that a future migration HAS a version to branch on.
   RADIOCONFIG_SCHEMA_VERSION = 1;

   // --- JSON schema ---------------------------------------------------
   // Written on every save and checked on every load.  It exists so that a
   // later shape change can migrate rather than guess: a store with no
   // version predates the field and is not something this code will ever
   // have written.
   JSON_SCHEMA_VERSION   = 1;
   JSONKEY_VERSION       = 'version';
   JSONKEY_GENERAL       = 'general';
   JSONKEY_RADIOS        = 'radios';
   JSONKEY_PROFILES      = 'profiles';
   JSONKEY_NAME          = 'name';
   JSONKEY_ACTIVEPROFILE = 'activeProfile';
   (* A NEW NAME ON PURPOSE (issue 538). The old key, so2rEnabled, was written
     for a box nothing acted on, and often without anybody having ticked it. Its
     value is not read. A profile without THIS key has stated nothing, and an
     older TR4W, which writes profiles from its own list of keys, drops it. *)
   JSONKEY_TWORADIOMODE  = 'twoRadioMode';
   JSONKEY_TCI           = 'tci';
   JSONKEY_LOGGING       = 'logging';
   JSONKEY_COMMANDS      = 'commands';
   { Commands whose section cannot be derived. Named rather than blank so it is
     obvious in the file that they are unclassified, not misfiled. }
   SECTION_OTHER         = 'other';
   JSONKEY_ROTATORS      = 'rotators';
   JSONKEY_ANTENNAS      = 'antennas';
   JSONKEY_CLUSTERS      = 'clusters';
   JSONKEY_BANDPLAN      = 'bandPlan';
   JSONKEY_COLORS        = 'colors';

type
   TExportHeaderSection = record
      Section: string;     // the ini section name it replaced, and the key callers pass
      JSONKey: string;     // where it lives in tr4w.json
   end;

const
   // THE ONE PLACE THAT SAYS WHICH EXPORT HEADERS EXIST.  Save, load and the
   // one-time ini seed all iterate this, so adding a header section is one row
   // here and nothing else.  'REPORT' matches CABRILLOSECTION in VC.pas --
   // repeated as a literal rather than pulling VC into the store, which has no
   // other reason to know about the program's globals.  'ERMAKREPORT' has had
   // no reader in the program since issue 74 (2026-11-22, ERMAKSECTION
   // deleted); the row is kept so a settings file that carries ermakHeader
   // still loads and saves it unchanged.  Dropping it is a settings-format
   // decision, not part of that clean-up.
   HEADER_SECTIONS: array[0..1] of TExportHeaderSection = (
      (Section: 'REPORT';      JSONKey: 'cabrilloHeader'),
      (Section: 'ERMAKREPORT'; JSONKey: 'ermakHeader'));

   // NO LEVEL OF ITS OWN. The store's "absent" is '' -- no opinion -- and the
   // default level belongs to Settings.Log.DebugLevel. See FLogLevelName.
   LOG_NO_OPINION        = '';

   // Defaults.  MAX TX SECONDS MUST MATCH TR4W_TCI_MAX_TX_SECONDS in VC.pas --
   // two defaults for one setting is how a value silently changes meaning
   // depending on which path initialised it.
   TCI_DEFAULT_MAX_TX_SECONDS = 180;
   TCI_DEFAULT_DEBUG          = False;
   TCI_DEFAULT_BINDALL        = False;
   TCI_PORT_USE_SERVER_DEFAULT = 0;   // see the TCIPort property

   RADIOSECTION_PREFIX   = 'Radio.';
   PROFILESECTION_PREFIX = 'Profile.';
   GENERALSECTION        = 'General';

   DEFAULTPROFILENAME    = 'Default';

   // The CW-output vocabulary used by TStationProfile.CWOutputN.
   CWOUTPUT_CAT  = 'CAT';
   CWOUTPUT_NONE = 'NONE';

   // The 'no port' value in TR4W's PortTypeSA vocabulary.
   PORT_NONE = 'NONE';

   // The NETWORK member of that same vocabulary (tree.pas PortTypeSA, the entry
   // after 'SERIAL 64').  CONTROL PORT is not a serial-only setting that a
   // network radio leaves blank -- it is the key that SELECTS the link, so
   // 'TCP/IP' is what tells the legacy path to use IP ADDRESS / TCP PORT at all.
   PORT_NETWORK = 'TCP/IP';

function TransportToStr(const aTransport: TRadioTransport): string;
function StrToTransport(const aValue: string): TRadioTransport;

function RotatorTcpEndpointIsValid(const aHost: string; const aTCPPort: integer): boolean;

(* WHICH ENDPOINTS THE LIVE ROTATORS NAME (TRadioConfigStore.RotatorIsLive), as one
  comparable string; '' when none is live. Preferences takes it at load and
  validates the endpoints only when it differs, so a bad definition already in the
  file does not block a save of something else. *)
function LiveRotatorEndpointKey(const aStore: TRadioConfigStore): string;

(* THE ONE RANGE for a transverter offset: the radio editor and
  uRadioConfigApply both ask here, so what one saves the other applies. *)
function TransverterOffsetInRange(const aOffset: integer): boolean;

(* True when aRate is a legal frequency poll rate. *)
function FrequencyPollRateInRange(const aRate: integer): boolean;

(* aRate forced into FREQUENCY_POLL_RATE_MIN..MAX. THE ONE GUARD every reader
  goes through: a radio slot the applier never reached holds 0, and a 0 here
  would be Sleep(0) -- a polling thread spinning a core. *)
function ClampFrequencyPollRate(const aRate: integer): integer;

(* WHICH FORMER STATION RATE A RADIO WITHOUT ITS OWN INHERITS, in order:
  the settings section's Operating.FrequencyPollRate (aSettingsRate, 0 when
  the file had none), then the legacy bucket's FREQUENCY POLL RATE
  (aBucketValue, '' when absent), then FREQUENCY_POLL_RATE_DEFAULT. The
  settings section wins because it is what the program applied last -- the
  same precedence LoadSettingsForStartup gives the two homes. A value that
  is not an integer is skipped; one out of range is clamped, which is what
  the old subrange did to it on load. *)
function ResolveFormerFrequencyPollRate(const aSettingsRate: integer;
                                        const aBucketValue: string): integer;

(* The NAME of a TCI radio in the library that connects, on THIS machine, to
  aServerPort -- the port TR4W's own TCI server wants to listen on.  '' when
  none does.  Two listeners cannot share a port, so such a pair means the
  server can never bind; this lets the caller say WHY instead of reporting a
  bare "could not bind".

  "This machine" is the loopback range 127.x.x.x, 'localhost', '::1' (with or
  without brackets) and an empty address.  WHICH RADIOS ARE TCI CLIENTS, and on
  what port when TCPPort is 0, is the radio's own statement: the caller passes
  uRadioRegistry.DefaultTCIServerPort (0 = not a TCI client), because the store
  stays pure RTL. *)
type
   TTCIServerPortOf = function(const aRegistryId: string): integer;
   TRadioTypeNameOf = function(const aRegistryId: string): string;

function TCIRadioUsingServerPort(const aStore: TRadioConfigStore;
                                 const aServerPort: integer;
                                 aDefaultPortOf: TTCIServerPortOf): string;

(* THE SAVED NETWORK RADIOS AT aAddress, as 'name, type' joined by '; ', or ''.
  What Discover shows beside an address it found: an Icom does not say what it
  is until someone logs in, but the operator's own library knows. *)
function SavedRadiosAtAddress(const aStore: TRadioConfigStore;
                              const aAddress: string;
                              aTypeNameOf: TRadioTypeNameOf): string;

(* WHY A RADIO DEFINITION CANNOT CONNECT AS SAVED (issue 437).

  A serial-only FT-857 was saved with the connection type network, a blank
  address and port 0, and start-up then blamed the radio. These are the three
  ways a definition's CONNECTION is wrong whatever the radio does:

    rcpNoAddress       network, and no address to connect to;
    rcpNoPort          network, port 0, and the model has no default port
                       (port 0 means "the model's default", so it is legal
                       when the model has one);
    rcpLinkNotOffered  the model does not offer this connection type.

  THE STORE STAYS REGISTRY-FREE (tr4wconvert links it with no radio units),
  so the MODEL's facts are parameters: which links it offers, its default
  port, and whether it is driven through HamLib (HamLib reaches any rig on
  either link, so the "offers" rule does not apply to it). aModelKnown is
  False for a blank or unregistered type: then only the address rule, which
  needs no model, is applied. uRadioConnectionCheck supplies the facts from
  the registry. *)
type
   TRadioConnectionProblem = (rcpNone, rcpNoAddress, rcpNoPort, rcpLinkNotOffered);

function RadioConnectionProblemOf(const aTransport: TRadioTransport;
                                  const aAddress: string;
                                  const aPort: integer;
                                  const aModelKnown: boolean;
                                  const aOffersSerial: boolean;
                                  const aOffersNetwork: boolean;
                                  const aModelDefaultPort: integer;
                                  const aDrivenThroughHamLib: boolean): TRadioConnectionProblem;

(* The one sentence that says what is wrong and what to do; '' for rcpNone.
  aRadioName is the operator's name for the radio, aModelName the model's
  display name. Shown in the editor and Preferences, and logged at start-up. *)
function RadioConnectionProblemText(const aProblem: TRadioConnectionProblem;
                                    const aRadioName: string;
                                    const aModelName: string;
                                    const aTransport: TRadioTransport): string;

type
   (* Answers RadioConnectionProblemText for one definition, or ''. *)
   TRadioDefinitionConnectionCheck = function(const aRadio: TRadioDefinition): string;

var
   (* INSTALLED BY uRadioConnectionCheck's initialization, the unit that has
     the registry. Nil in a program with no radio units (tr4wconvert), where
     Validate then applies no connection rule. uTestRadioConnectionCheck pins
     that the program's copy is installed, so the check cannot fail open. *)
   RadioDefinitionConnectionCheck: TRadioDefinitionConnectionCheck = nil;

implementation

uses
   utils_text,
   uPortAddress,        (* SameDeviceName, ShownDeviceName *)
   uAppStrings,         (* the connection-problem sentences (issue 437) *)
   uSettingsRegistry,   { AllSettings -- the dotted key that names a command
                          section is already registered there }
   uKeychain;           (* the OS vault the network password lives in -- see
                          the note on passwords in the unit header *)

const
   TRANSPORTNAME: array[TRadioTransport] of string = ('SERIAL', 'NETWORK');

(* DECLARED HERE, DEFINED WITH ITS PAIR. DeleteRadio needs the secret's name
  and comes well before the persistence section, and splitting the three
  password routines up to satisfy the compiler's ordering would put the rule
  in two places. *)
function RadioSecretName(const aId: string): string; forward;
function ClusterSecretName(const aId: string): string; forward;

function TransportToStr(const aTransport: TRadioTransport): string;
begin
   Result := TRANSPORTNAME[aTransport];
end;

function StrToTransport(const aValue: string): TRadioTransport;
begin
   // Anything unrecognised reads as serial: that is the overwhelmingly common
   // case, and a corrupt value should degrade to the ordinary thing rather
   // than raise while loading a settings file.
   if SameText(Trim(aValue), TRANSPORTNAME[rtNetwork]) then
      begin
      Result := rtNetwork;
      end
   else
      begin
      Result := rtSerial;
      end;
end;

function TransverterOffsetInRange(const aOffset: integer): boolean;
begin
   Result := (aOffset >= -TRANSVERTER_OFFSET_MAX) and
             (aOffset <= TRANSVERTER_OFFSET_MAX);
end;

function FrequencyPollRateInRange(const aRate: integer): boolean;
begin
   Result := (aRate >= FREQUENCY_POLL_RATE_MIN) and
             (aRate <= FREQUENCY_POLL_RATE_MAX);
end;

function ClampFrequencyPollRate(const aRate: integer): integer;
begin
   if aRate < FREQUENCY_POLL_RATE_MIN then
      begin
      Result := FREQUENCY_POLL_RATE_MIN;
      end
   else if aRate > FREQUENCY_POLL_RATE_MAX then
      begin
      Result := FREQUENCY_POLL_RATE_MAX;
      end
   else
      begin
      Result := aRate;
      end;
end;

function ResolveFormerFrequencyPollRate(const aSettingsRate: integer;
                                        const aBucketValue: string): integer;
var
   bucketText: string;
   bucketRate: integer;
   code: integer;
begin
   if aSettingsRate <> 0 then
      begin
      Result := ClampFrequencyPollRate(aSettingsRate);
      Exit;
      end;
   Result := FREQUENCY_POLL_RATE_DEFAULT;
   bucketText := Trim(aBucketValue);
   if bucketText = '' then
      begin
      Exit;
      end;
   (* Val, not TryStrToInt: SysUtils' integer parsers take an AnsiString in
     FPC 3.2.2, and this unit's strings are UnicodeString -- Val takes it as
     it is, with no narrowing. *)
   ValChecked(bucketText, bucketRate, code);
   if code = 0 then
      begin
      Result := ClampFrequencyPollRate(bucketRate);
      end;
end;

{ ---------------------------------------------------------------- helpers -- }

// Names are compared case-insensitively and with the ends trimmed everywhere
// in this unit; going through one function keeps that rule in a single place.
function SameName(const aLeft, aRight: string): boolean;
begin
   Result := SameText(Trim(aLeft), Trim(aRight));
end;

{ ------------------------------------------------------- TRadioDefinition -- }

{ A NEW RADIO ID.

  A GUID, in the registry spelling without the braces: it has to survive a
  round trip through JSON and be legible in a file an operator may read, and it
  never has to be parsed back. Cheap, and unique without a central counter --
  two stores merged by hand cannot collide. }
constructor TRadioDefinition.Create;
begin
   inherited Create;
   Id                := NewDefinitionId;
   // Defaults chosen to mean "nothing configured": a zero baud rate or CI-V
   // address is not a real setting, so the apply layer can leave the model's
   // own default in place rather than write a wrong number.
   Transport         := rtSerial;
   ControlPort       := PORT_NONE;
   KeyerOutputPort   := PORT_NONE;
   KeyerInvert       := False;
   // Polling on is the useful default -- a radio defined but never polled
   // looks broken to the operator.
   PollingEnable     := True;
   AutoInfoLevel     := AUTOINFO_RADIO_DEFAULT;
   FrequencyPollRate := FREQUENCY_POLL_RATE_DEFAULT;
end;

procedure TRadioDefinition.Assign(const aSource: TRadioDefinition);
begin
   if aSource = nil then
      begin
      Exit;
      end;

   { The Id travels with the definition: EditorDone copies a clone back onto
     the original, and a clone that lost its identity would look like a new
     radio to every profile referring to it. }
   Id                := aSource.Id;
   Name              := aSource.Name;
   RegistryId        := aSource.RegistryId;
   Transport         := aSource.Transport;

   ControlPort       := aSource.ControlPort;
   BaudRate          := aSource.BaudRate;
   SerialFormat      := aSource.SerialFormat;
   CatRTS            := aSource.CatRTS;
   CatDTR            := aSource.CatDTR;

   IPAddress         := aSource.IPAddress;
   TCPPort           := aSource.TCPPort;
   NetworkUsername   := aSource.NetworkUsername;
   NetworkPassword   := aSource.NetworkPassword;

   KeyerOutputPort   := aSource.KeyerOutputPort;
   KeyerRTS          := aSource.KeyerRTS;
   KeyerDTR          := aSource.KeyerDTR;
   KeyerStopBits     := aSource.KeyerStopBits;
   KeyerInvert       := aSource.KeyerInvert;

   CWByCAT           := aSource.CWByCAT;
   CWSpeedSync       := aSource.CWSpeedSync;

   UseHamLib         := aSource.UseHamLib;
   HamLibID          := aSource.HamLibID;
   ReceiverAddress   := aSource.ReceiverAddress;
   IcomDataModeID    := aSource.IcomDataModeID;
   IcomFilterByte    := aSource.IcomFilterByte;
   WideCWFilter      := aSource.WideCWFilter;
   FT1000MPCWReverse := aSource.FT1000MPCWReverse;
   FrequencyAdder    := aSource.FrequencyAdder;
   StartupCommand    := aSource.StartupCommand;
   PollingEnable     := aSource.PollingEnable;
   AutoInfoLevel     := aSource.AutoInfoLevel;
   FrequencyPollRate := aSource.FrequencyPollRate;
end;

function TRadioDefinition.SameAs(const aOther: TRadioDefinition): boolean;
begin
   Result := (aOther <> nil)                                        and
      (Name              = aOther.Name)                             and
      (RegistryId        = aOther.RegistryId)                       and
      (Transport         = aOther.Transport)                        and
      (ControlPort       = aOther.ControlPort)                      and
      (BaudRate          = aOther.BaudRate)                         and
      (SerialFormat      = aOther.SerialFormat)                     and
      (CatRTS            = aOther.CatRTS)                           and
      (CatDTR            = aOther.CatDTR)                           and
      (IPAddress         = aOther.IPAddress)                        and
      (TCPPort           = aOther.TCPPort)                          and
      (NetworkUsername   = aOther.NetworkUsername)                  and
      (NetworkPassword   = aOther.NetworkPassword)                  and
      (KeyerOutputPort   = aOther.KeyerOutputPort)                  and
      (KeyerRTS          = aOther.KeyerRTS)                         and
      (KeyerDTR          = aOther.KeyerDTR)                         and
      (KeyerStopBits     = aOther.KeyerStopBits)                    and
      (KeyerInvert       = aOther.KeyerInvert)                      and
      (CWByCAT           = aOther.CWByCAT)                          and
      (CWSpeedSync       = aOther.CWSpeedSync)                      and
      (UseHamLib         = aOther.UseHamLib)                        and
      (HamLibID          = aOther.HamLibID)                         and
      (ReceiverAddress   = aOther.ReceiverAddress)                  and
      (IcomDataModeID    = aOther.IcomDataModeID)                   and
      (IcomFilterByte    = aOther.IcomFilterByte)                   and
      (WideCWFilter      = aOther.WideCWFilter)                     and
      (FT1000MPCWReverse = aOther.FT1000MPCWReverse)                and
      (FrequencyAdder    = aOther.FrequencyAdder)                   and
      (StartupCommand    = aOther.StartupCommand)                   and
      (PollingEnable     = aOther.PollingEnable)                    and
      (AutoInfoLevel     = aOther.AutoInfoLevel)                    and
      (FrequencyPollRate = aOther.FrequencyPollRate);
end;

function TRadioDefinition.Clone: TRadioDefinition;
begin
   Result := TRadioDefinition.Create;
   Result.Assign(Self);
end;

function TRadioDefinition.DisplaySummary: string;
var
   detail: string;
begin
   if Transport = rtNetwork then
      begin
      detail := Trim(IPAddress);
      if TCPPort > 0 then
         begin
         detail := detail + ':' + IntToStr(TCPPort);
         end;
      end
   else
      begin
      detail := ShownDeviceName(ControlPort);
      if BaudRate > 0 then
         begin
         detail := detail + ' @ ' + IntToStr(BaudRate);
         end;
      end;

   Result := Trim(Name);
   if detail <> '' then
      begin
      Result := Result + ' [' + detail + ']';
      end;
end;

{ --------------------------------------------------------- TStationProfile -- }

constructor TStationProfile.Create;
begin
   inherited Create;
   DefaultActiveSlot := 1;
   CWOutput1         := CWOUTPUT_NONE;
   CWOutput2         := CWOUTPUT_NONE;
   ConnectAtStartup  := True;
end;

procedure TStationProfile.SetTwoRadioMode(const aValue: boolean);
begin
   FTwoRadioMode       := aValue;
   FTwoRadioModeStated := True;
end;

procedure TStationProfile.Assign(const aSource: TStationProfile);
begin
   if aSource = nil then
      begin
      Exit;
      end;

   Name              := aSource.Name;
   { The ids are the reference; the names are their mirror. Both travel. }
   Radio1Id          := aSource.Radio1Id;
   Radio2Id          := aSource.Radio2Id;
   CWOutput1Id       := aSource.CWOutput1Id;
   CWOutput2Id       := aSource.CWOutput2Id;
   Radio1Name        := aSource.Radio1Name;
   Radio2Name        := aSource.Radio2Name;
   DefaultActiveSlot := aSource.DefaultActiveSlot;
   CWOutput1         := aSource.CWOutput1;
   CWOutput2         := aSource.CWOutput2;
   SpeedSync1        := aSource.SpeedSync1;
   SpeedSync2        := aSource.SpeedSync2;
   FTwoRadioMode       := aSource.FTwoRadioMode;
   FTwoRadioModeStated := aSource.FTwoRadioModeStated;
   ConnectAtStartup  := aSource.ConnectAtStartup;
end;

function TStationProfile.SameAs(const aOther: TStationProfile): boolean;
begin
   Result := (aOther <> nil)                             and
      (Name              = aOther.Name)                  and
      (Radio1Name        = aOther.Radio1Name)            and
      (Radio2Name        = aOther.Radio2Name)            and
      (DefaultActiveSlot = aOther.DefaultActiveSlot)     and
      (CWOutput1         = aOther.CWOutput1)             and
      (CWOutput2         = aOther.CWOutput2)             and
      (SpeedSync1        = aOther.SpeedSync1)            and
      (SpeedSync2        = aOther.SpeedSync2)            and
      (TwoRadioMode      = aOther.TwoRadioMode)          and
      (ConnectAtStartup  = aOther.ConnectAtStartup);
end;

function TStationProfile.Clone: TStationProfile;
begin
   Result := TStationProfile.Create;
   Result.Assign(Self);
end;

function ProfileConnectsAtStartup(const aProfile: TStationProfile): boolean;
begin
   if aProfile = nil then
      begin
      Result := True;
      end
   else
      begin
      Result := aProfile.ConnectAtStartup;
      end;
end;

{ The id for a slot -- what every lookup should ask for. }
(* ===================================================================== *)
(* TAppliedRadioSnapshot                                                  *)
(* ===================================================================== *)

destructor TAppliedRadioSnapshot.Destroy;
begin
   Clear;
   inherited Destroy;
end;

procedure TAppliedRadioSnapshot.Clear;
var
   slot: integer;
begin
   for slot := 1 to 2 do
      begin
      FreeAndNil(FSlot[slot]);
      FRecorded[slot] := False;
      FProfileRecorded[slot] := False;
      FSpeedSync[slot] := False;
      FCWOutput[slot] := '';
      FCWOutputId[slot] := '';
      FreeAndNil(FKeyer[slot]);
      FKeyerRecorded[slot] := False;
      end;
end;

procedure TAppliedRadioSnapshot.RecordKeyerSlot(const aSlot: integer;
                                                const aKeyer: TKeyerDefinition);
begin
   if (aSlot < 1) or (aSlot > 2) then
      begin
      Exit;
      end;
   (* A COPY -- see RecordSlot. *)
   FreeAndNil(FKeyer[aSlot]);
   if aKeyer <> nil then
      begin
      FKeyer[aSlot] := aKeyer.Clone;
      end;
   FKeyerRecorded[aSlot] := True;
end;

function TAppliedRadioSnapshot.KeyerSlotChanged(const aSlot: integer;
                                                const aKeyer: TKeyerDefinition): boolean;
begin
   Result := False;
   if (aSlot < 1) or (aSlot > 2) or (not FKeyerRecorded[aSlot]) then
      begin
      Exit;
      end;

   if (FKeyer[aSlot] = nil) or (aKeyer = nil) then
      begin
      (* One empty and one not is a change; both empty is not. *)
      Result := (FKeyer[aSlot] <> nil) <> (aKeyer <> nil);
      Exit;
      end;

   (* IDENTITY, THEN WHAT REACHES THE DEVICE -- NOT THE NAME.  A rename tells
     the WinKeyer nothing, so it must not restart the radios; a slot moved to
     a different keyer is a different Id (and a different CW output, which
     CWOutputChanged sees). *)
   Result := (not SameText(FKeyer[aSlot].Id, aKeyer.Id)) or
             (not FKeyer[aSlot].SameDeviceSettingsAs(aKeyer));
end;

procedure TAppliedRadioSnapshot.RecordProfileSlot(const aSlot: integer;
                                                  const aSpeedSync: boolean;
                                                  const aCWOutput: string;
                                                  const aCWOutputId: string);
begin
   if (aSlot < 1) or (aSlot > 2) then
      begin
      Exit;
      end;
   FSpeedSync[aSlot] := aSpeedSync;
   FCWOutput[aSlot] := aCWOutput;
   FCWOutputId[aSlot] := Trim(aCWOutputId);
   FProfileRecorded[aSlot] := True;
end;

function TAppliedRadioSnapshot.CWOutputChanged(const aSlot: integer;
                                               const aCWOutput: string;
                                               const aCWOutputId: string): boolean;
var
   id: string;
begin
   Result := False;
   if (aSlot < 1) or (aSlot > 2) or (not FProfileRecorded[aSlot]) then
      begin
      Exit;
      end;

   (* THE KEYER BY IDENTITY, NOT BY NAME -- see the declaration. *)
   id := Trim(aCWOutputId);
   if (FCWOutputId[aSlot] <> '') and (id <> '') then
      begin
      (* UnicodeSameText: SameText narrows both sides to AnsiString here. *)
      Result := not UnicodeSameText(FCWOutputId[aSlot], id);
      Exit;
      end;

   Result := FCWOutput[aSlot] <> aCWOutput;
end;

function TAppliedRadioSnapshot.SpeedSyncChanged(const aSlot: integer;
                                                const aSpeedSync: boolean): boolean;
begin
   Result := (aSlot >= 1) and (aSlot <= 2) and FProfileRecorded[aSlot] and
             (FSpeedSync[aSlot] <> aSpeedSync);
end;

procedure TAppliedRadioSnapshot.RecordSlot(const aSlot: integer;
                                           const aRadio: TRadioDefinition);
begin
   if (aSlot < 1) or (aSlot > 2) then
      begin
      Exit;
      end;

   (* A COPY, NOT THE STORE'S OBJECT.  The store is reloaded whenever
     Preferences opens, so holding its instance would compare a definition
     against itself and never report a change -- and would dangle the moment
     the store was freed. *)
   FreeAndNil(FSlot[aSlot]);
   if aRadio <> nil then
      begin
      FSlot[aSlot] := TRadioDefinition.Create;
      FSlot[aSlot].Assign(aRadio);
      end;
   FRecorded[aSlot] := True;
end;

function TAppliedRadioSnapshot.HasRecorded(const aSlot: integer): boolean;
begin
   Result := (aSlot >= 1) and (aSlot <= 2) and FRecorded[aSlot];
end;

function TAppliedRadioSnapshot.SlotChanged(const aSlot: integer;
                                           const aRadio: TRadioDefinition): boolean;
begin
   Result := False;
   if not HasRecorded(aSlot) then
      begin
      Exit;
      end;

   if (FSlot[aSlot] = nil) or (aRadio = nil) then
      begin
      (* One empty and one not is a change; both empty is not. *)
      Result := (FSlot[aSlot] <> nil) <> (aRadio <> nil);
      Exit;
      end;

   Result := (FSlot[aSlot].Id <> aRadio.Id) or
             (not FSlot[aSlot].SameAs(aRadio));
end;

function TStationProfile.RadioIdForSlot(const aSlot: integer): string;
begin
   if aSlot = 2 then
      begin
      Result := Radio2Id;
      end
   else
      begin
      Result := Radio1Id;
      end;
end;

function TStationProfile.RadioNameForSlot(const aSlot: integer): string;
begin
   if aSlot = 2 then
      begin
      Result := Radio2Name;
      end
   else
      begin
      Result := Radio1Name;
      end;
end;

{ BY ID. Asked before deleting a radio, and a name comparison would answer
  "no" for a radio whose name had changed since the profile was written -- which
  is exactly the case ids exist to remove. }
function TStationProfile.ReferencesRadioId(const aRadioId: string): boolean;
begin
   Result := (Trim(aRadioId) <> '') and
             (SameText(Radio1Id, aRadioId) or SameText(Radio2Id, aRadioId));
end;

function TStationProfile.ReferencesRadio(const aRadioName: string): boolean;
begin
   Result := SameName(Radio1Name, aRadioName) or SameName(Radio2Name, aRadioName);
end;

{ ------------------------------------------------------ TRotatorDefinition - }

function RotatorTcpEndpointIsValid(const aHost: string; const aTCPPort: integer): boolean;
begin
   Result := (Trim(aHost) <> '') and (aTCPPort >= 1) and (aTCPPort <= High(Word));
end;

function LiveRotatorEndpointKey(const aStore: TRadioConfigStore): string;
var
   i: integer;
   rotator: TRotatorDefinition;
begin
   Result := '';
   for i := 0 to aStore.RotatorCount - 1 do
      begin
      rotator := aStore.Rotator(i);
      if aStore.RotatorIsLive(rotator) then
         begin
         Result := Result + rotator.Id + '|' + rotator.RotatorId + '|' +
                   Trim(rotator.IPAddress) + '|' + IntToStr(rotator.TCPPort) + ';';
         end;
      end;
end;

procedure TRotatorDefinition.Assign(const aOther: TRotatorDefinition);
begin
   if aOther = nil then
      begin
      Exit;
      end;
   Name        := aOther.Name;
   RotatorId   := aOther.RotatorId;
   ControlPort := aOther.ControlPort;
   BaudRate    := aOther.BaudRate;
   IPAddress   := aOther.IPAddress;
   UDPPort     := aOther.UDPPort;
   TCPPort     := aOther.TCPPort;
   Bands       := aOther.Bands;
   Active      := aOther.Active;
   AntennaIds  := aOther.AntennaIds;
end;

function TRadioConfigStore.ColorCount: integer;
begin
   Result := FColors.Count;
end;

function TRadioConfigStore.ColorEntry(const aIndex: integer): TElementColors;
begin
   Result := FColors[aIndex];
end;

function TRadioConfigStore.FindElementColors(const aElement: string): TElementColors;
var
   i: integer;
begin
   Result := nil;
   for i := 0 to FColors.Count - 1 do
      begin
      if SameText(FColors[i].Element, aElement) then
         begin
         Result := FColors[i];
         Exit;
         end;
      end;
end;

procedure TRadioConfigStore.SetElementColors(const aElement, aForeground,
                                             aBackground: string);
var
   e: TElementColors;
begin
   if aElement = '' then
      begin
      Exit;
      end;

   e := FindElementColors(aElement);

   if (aForeground = '') and (aBackground = '') then
      begin
      if e <> nil then
         begin
         FColors.Remove(e);
         end;
      Exit;
      end;

   if e = nil then
      begin
      e := TElementColors.Create;
      e.Element := aElement;
      FColors.Add(e);
      end;

   e.Foreground := aForeground;
   e.Background := aBackground;
end;

function TRadioConfigStore.BandPlanCount: integer;
begin
   Result := FBandPlan.Count;
end;

function TRadioConfigStore.BandPlanEntry(const aIndex: integer): TBandPlanEntry;
begin
   Result := FBandPlan[aIndex];
end;

function TRadioConfigStore.FindBandPlan(const aBand: string): TBandPlanEntry;
var
   i: integer;
begin
   Result := nil;
   for i := 0 to FBandPlan.Count - 1 do
      begin
      if SameText(FBandPlan[i].Band, aBand) then
         begin
         Result := FBandPlan[i];
         Exit;
         end;
      end;
end;

procedure TRadioConfigStore.SetBandPlan(const aBand: string;
                                        const aCutoff, aCW, aSSB: integer);
var
   e: TBandPlanEntry;
begin
   if aBand = '' then
      begin
      Exit;
      end;

   e := FindBandPlan(aBand);

   // ALL ZERO MEANS ABSENT, not "three zeros".  Storing zeros would make the
   // next load set three frequencies to 0 rather than leaving the band alone,
   // which is the opposite of what an empty cell in the editor means.
   if (aCutoff = 0) and (aCW = 0) and (aSSB = 0) then
      begin
      if e <> nil then
         begin
         FBandPlan.Remove(e);
         end;
      Exit;
      end;

   if e = nil then
      begin
      e := TBandPlanEntry.Create;
      e.Band := aBand;
      FBandPlan.Add(e);
      end;

   e.Cutoff := aCutoff;
   e.CW     := aCW;
   e.SSB    := aSSB;
end;

function TRadioConfigStore.RotatorCount: integer;
begin
   Result := FRotators.Count;
end;

function TRadioConfigStore.Rotator(const aIndex: integer): TRotatorDefinition;
begin
   Result := FRotators[aIndex];
end;

function TRadioConfigStore.IndexOfRotator(const aName: string): integer;
var
   i: integer;
begin
   Result := -1;
   for i := 0 to FRotators.Count - 1 do
      begin
      // Case-insensitive, like the radio library: an operator who types
      // "yaesu" should not end up with a second rotator beside "Yaesu".
      if SameText(FRotators[i].Name, aName) then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

function TRadioConfigStore.AddRotator(const aRotator: TRotatorDefinition): boolean;
begin
   // TAKES OWNERSHIP on success, and FREES NOTHING on failure -- the caller
   // still owns what it handed over, so a rejected add cannot double-free.
   Result := False;
   if aRotator = nil then
      begin
      Exit;
      end;
   if Trim(aRotator.Name) = '' then
      begin
      Exit;
      end;
   if IndexOfRotator(aRotator.Name) >= 0 then
      begin
      Exit;
      end;
   FRotators.Add(aRotator);
   Result := True;
end;

procedure TRadioConfigStore.DeleteRotator(const aIndex: integer);
begin
   // No reference check, unlike DeleteRadio.  A profile names radios; nothing
   // names a rotator -- a rotator claims BANDS instead, and deleting it simply
   // leaves those bands unserved, which is a decision the operator just made.
   if (aIndex >= 0) and (aIndex < FRotators.Count) then
      begin
      FRotators.Delete(aIndex);
      end;
end;

{ ------------------------------------------------------ TAntennaDefinition - }

constructor TAntennaDefinition.Create;
begin
   inherited Create;
   Id := NewDefinitionId;
end;

procedure TAntennaDefinition.Assign(const aOther: TAntennaDefinition);
begin
   if aOther = nil then
      begin
      Exit;
      end;
   Name             := aOther.Name;
   Bands            := aOther.Bands;
   OffsetDegrees    := aOther.OffsetDegrees;
   BeamwidthDegrees := aOther.BeamwidthDegrees;
end;

function TRadioConfigStore.AntennaCount: integer;
begin
   Result := FAntennas.Count;
end;

function TRadioConfigStore.Antenna(const aIndex: integer): TAntennaDefinition;
begin
   Result := FAntennas[aIndex];
end;

function TRadioConfigStore.IndexOfAntenna(const aName: string): integer;
var
   i: integer;
begin
   Result := -1;
   for i := 0 to FAntennas.Count - 1 do
      begin
      if UpperCase(FAntennas[i].Name) = UpperCase(aName) then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

function TRadioConfigStore.AntennaById(const aId: string): TAntennaDefinition;
var
   i: integer;
begin
   Result := nil;
   for i := 0 to FAntennas.Count - 1 do
      begin
      if (aId <> '') and (UpperCase(FAntennas[i].Id) = UpperCase(aId)) then
         begin
         Result := FAntennas[i];
         Exit;
         end;
      end;
end;

(* Refuses a blank or duplicate name and does NOT free on refusal, like AddRotator. *)
function TRadioConfigStore.AddAntenna(const aAntenna: TAntennaDefinition): boolean;
begin
   Result := False;
   if (aAntenna = nil) or (Trim(aAntenna.Name) = '') or
      (IndexOfAntenna(aAntenna.Name) >= 0) then
      begin
      Exit;
      end;
   FAntennas.Add(aAntenna);
   Result := True;
end;

procedure TRadioConfigStore.DeleteAntenna(const aIndex: integer);
var
   i: integer;
   id: string;
begin
   if (aIndex < 0) or (aIndex >= FAntennas.Count) then
      begin
      Exit;
      end;
   id := FAntennas[aIndex].Id;
   for i := 0 to FRotators.Count - 1 do
      begin
      SetRotatorTurnsAntenna(FRotators[i], id, False);
      end;
   FAntennas.Delete(aIndex);
end;

procedure TRadioConfigStore.MigrateRotatorBands;
var
   i: integer;
   rot: TRotatorDefinition;
   ant: TAntennaDefinition;
begin
   for i := 0 to FRotators.Count - 1 do
      begin
      rot := FRotators[i];
      if rot.AntennaIds <> '' then
         begin
         Continue;
         end;
      (* A BLANK CLAIM MEANT EVERY BAND.  It becomes an all-bands antenna only for
        a rotator that was turning (marked active); an inactive one never turned
        and still does not. *)
      if (Trim(rot.Bands) = '') and (not rot.Active) then
         begin
         Continue;
         end;
      ant := TAntennaDefinition.Create;
      ant.Name := UniqueAntennaName(rot.Name + ' antenna');
      ant.Bands := Trim(rot.Bands);
      if AddAntenna(ant) then
         begin
         SetRotatorTurnsAntenna(rot, ant.Id, True);
         rot.Bands := '';
         end
      else
         begin
         ant.Free;
         end;
      end;
end;

function TRadioConfigStore.UniqueAntennaName(const aBase: string): string;
var
   n: integer;
begin
   Result := aBase;
   n := 2;
   while IndexOfAntenna(Result) >= 0 do
      begin
      Result := Format('%s %d', [aBase, n]);
      Inc(n);
      end;
end;

procedure TRadioConfigStore.AssignAntennaToRotator(const aAntennaId: string;
                                                  const aRotator: TRotatorDefinition);
var
   i: integer;
begin
   for i := 0 to FRotators.Count - 1 do
      begin
      if FRotators[i] <> aRotator then
         begin
         SetRotatorTurnsAntenna(FRotators[i], aAntennaId, False);
         end;
      end;
   if aRotator <> nil then
      begin
      SetRotatorTurnsAntenna(aRotator, aAntennaId, True);
      end;
end;

function TRadioConfigStore.RotatorForAntenna(const aAntennaId: string): TRotatorDefinition;
var
   i: integer;
begin
   Result := nil;
   for i := 0 to FRotators.Count - 1 do
      begin
      if RotatorTurnsAntenna(FRotators[i], aAntennaId) then
         begin
         Result := FRotators[i];
         Exit;
         end;
      end;
end;

function TRadioConfigStore.RotatorTurnsAntenna(const aRotator: TRotatorDefinition;
                                               const aAntennaId: string): boolean;
begin
   Result := (aRotator <> nil) and (aAntennaId <> '') and
             (Pos(',' + aAntennaId + ',', ',' + aRotator.AntennaIds + ',') > 0);
end;

procedure TRadioConfigStore.SetRotatorTurnsAntenna(const aRotator: TRotatorDefinition;
                                                   const aAntennaId: string;
                                                   const aOn: boolean);
var
   kept: string;
   part: string;
   i, start: integer;
begin
   if (aRotator = nil) or (aAntennaId = '') then
      begin
      Exit;
      end;
   (* REBUILT WITHOUT THE ID, then added back if wanted: one place that removes,
     and a list that never holds an id twice. *)
   kept := '';
   start := 1;
   for i := 1 to Length(aRotator.AntennaIds) + 1 do
      begin
      if (i > Length(aRotator.AntennaIds)) or (aRotator.AntennaIds[i] = ',') then
         begin
         part := Copy(aRotator.AntennaIds, start, i - start);
         start := i + 1;
         if (part <> '') and (UpperCase(part) <> UpperCase(aAntennaId)) then
            begin
            if kept <> '' then
               begin
               kept := kept + ',';
               end;
            kept := kept + part;
            end;
         end;
      end;
   if aOn then
      begin
      if kept <> '' then
         begin
         kept := kept + ',';
         end;
      kept := kept + aAntennaId;
      end;
   aRotator.AntennaIds := kept;
end;

constructor TRotatorDefinition.Create;
begin
   inherited Create;
   { Born with one, so no creation site has to remember. }
   Id := NewDefinitionId;
end;

function TRadioConfigStore.RotatorIsLive(const aRotator: TRotatorDefinition): boolean;
var
   i: integer;
begin
   Result := False;
   if aRotator = nil then
      begin
      Exit;
      end;
   if FAntennas.Count = 0 then
      begin
      Result := (FRotators.Count > 0) and (FRotators[0] = aRotator);
      Exit;
      end;
   for i := 0 to FAntennas.Count - 1 do
      begin
      if RotatorTurnsAntenna(aRotator, FAntennas[i].Id) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

function TRadioConfigStore.IndexOfActiveRotator: integer;
var
   i: integer;
begin
   Result := -1;
   for i := 0 to FRotators.Count - 1 do
      begin
      if FRotators[i].Active then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

function TRadioConfigStore.ActiveRotatorCount: integer;
var
   i: integer;
begin
   Result := 0;
   for i := 0 to FRotators.Count - 1 do
      begin
      if FRotators[i].Active then
         begin
         Inc(Result);
         end;
      end;
end;

function TRadioConfigStore.GetActiveRotatorId: string;
var
   i: integer;
begin
   Result := '';
   i := IndexOfActiveRotator;
   if i >= 0 then
      begin
      Result := FRotators[i].Id;
      end;
end;

function TRadioConfigStore.GetActiveRotatorName: string;
var
   i: integer;
begin
   Result := '';
   i := IndexOfActiveRotator;
   if i >= 0 then
      begin
      Result := FRotators[i].Name;
      end;
end;

(* THE ONLY ACTIVE ROTATOR, chosen by id.  An id that names nothing changes
  nothing, so a stale reference cannot switch every rotator off. *)
procedure TRadioConfigStore.SetActiveRotatorId(const aId: string);
var
   i, found: integer;
begin
   found := -1;
   for i := 0 to FRotators.Count - 1 do
      begin
      if (aId <> '') and (UpperCase(FRotators[i].Id) = UpperCase(aId)) then
         begin
         found := i;
         end;
      end;
   if found < 0 then
      begin
      Exit;
      end;
   for i := 0 to FRotators.Count - 1 do
      begin
      FRotators[i].Active := i = found;
      end;
end;

(* The same by name, for a store written before rotators had ids. *)
procedure TRadioConfigStore.SetActiveRotatorName(const aName: string);
var
   i: integer;
begin
   i := IndexOfRotator(aName);
   if i >= 0 then
      begin
      SetActiveRotatorId(FRotators[i].Id);
      end;
end;

function TRadioConfigStore.UniqueRotatorName(const aBase: string): string;
var
   n: integer;
begin
   Result := aBase;
   n := 2;
   while IndexOfRotator(Result) >= 0 do
      begin
      Result := Format('%s %d', [aBase, n]);
      Inc(n);
      end;
end;

{ ------------------------------------------------------ TClusterDefinition - }

constructor TClusterDefinition.Create;
begin
   inherited Create;
   Id := NewDefinitionId;
end;

procedure TClusterDefinition.Assign(const aOther: TClusterDefinition);
begin
   if aOther = nil then
      begin
      Exit;
      end;
   Name           := aOther.Name;
   Server         := aOther.Server;
   LoginCall      := aOther.LoginCall;
   Password       := aOther.Password;
   ConnectCommand := aOther.ConnectCommand;
end;

function TRadioConfigStore.ClusterCount: integer;
begin
   Result := FClusters.Count;
end;

function TRadioConfigStore.Cluster(const aIndex: integer): TClusterDefinition;
begin
   Result := FClusters[aIndex];
end;

function TRadioConfigStore.IndexOfCluster(const aName: string): integer;
var
   i: integer;
begin
   Result := -1;
   for i := 0 to FClusters.Count - 1 do
      begin
      if SameText(FClusters[i].Name, aName) then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

function TRadioConfigStore.AddCluster(const aCluster: TClusterDefinition): boolean;
var
   i: integer;
begin
   // Takes ownership on success, frees NOTHING on failure -- the caller still
   // owns what it handed over, so a rejected add cannot double-free.
   Result := False;
   if (aCluster = nil) or (Trim(aCluster.Name) = '') then
      begin
      Exit;
      end;
   if IndexOfCluster(aCluster.Name) >= 0 then
      begin
      Exit;
      end;
   (* TWO WITH ONE ID would both be the one in use. *)
   if ClusterById(aCluster.Id) <> nil then
      begin
      aCluster.Id := NewDefinitionId;
      end;
   (* AND TWO WITH ONE VAULT ENTRY would each overwrite the other's password. *)
   for i := 0 to FClusters.Count - 1 do
      begin
      if UnicodeSameText(FClusters[i].SecretName, aCluster.SecretName) then
         begin
         aCluster.SecretName := '';
         end;
      end;
   if aCluster.SecretName = '' then
      begin
      aCluster.SecretName := ClusterSecretName(aCluster.Id);
      end;
   FClusters.Add(aCluster);
   Result := True;
end;

procedure TRadioConfigStore.DeleteCluster(const aIndex: integer);
begin
   if (aIndex < 0) or (aIndex >= FClusters.Count) then
      begin
      Exit;
      end;

   // Deleting the ACTIVE one clears the choice rather than silently promoting a
   // neighbour.  TR4W then connects to nothing until the operator says which --
   // better than connecting to a cluster they never picked.
   if UnicodeSameText(FClusters[aIndex].Id, FActiveClusterId) then
      begin
      FActiveClusterId := '';
      end;

   (* THE PASSWORD GOES WITH THE CLUSTER, for the reason DeleteRadio gives:
     nothing else in TR4W would ever remove it, so an operator who deleted a
     cluster could still find its password in Credential Manager. *)
   ForgetSecret(FClusters[aIndex].SecretName);

   FClusters.Delete(aIndex);
end;

function TRadioConfigStore.UniqueClusterName(const aBase: string): string;
var
   n: integer;
begin
   Result := aBase;
   n := 2;
   while IndexOfCluster(Result) >= 0 do
      begin
      Result := Format('%s %d', [aBase, n]);
      Inc(n);
      end;
end;

function TRadioConfigStore.ClusterById(const aId: string): TClusterDefinition;
var
   i: integer;
begin
   Result := nil;
   for i := 0 to FClusters.Count - 1 do
      begin
      if (aId <> '') and UnicodeSameText(FClusters[i].Id, aId) then
         begin
         Result := FClusters[i];
         Exit;
         end;
      end;
end;

function TRadioConfigStore.ActiveCluster: TClusterDefinition;
begin
   Result := ClusterById(FActiveClusterId);
end;

function TRadioConfigStore.GetActiveClusterName: string;
begin
   Result := '';
   if ActiveCluster <> nil then
      begin
      Result := ActiveCluster.Name;
      end;
end;

procedure TRadioConfigStore.SetActiveClusterName(const aName: string);
var
   i: integer;
begin
   FActiveClusterId := '';
   i := IndexOfCluster(aName);
   if i >= 0 then
      begin
      FActiveClusterId := FClusters[i].Id;
      end;
end;

{ ------------------------------------------------------ TRadioConfigStore -- }

constructor TRadioConfigStore.Create;
begin
   inherited Create;
   FExternalLoggers := TExternalLoggerConfig.Create;
   // Owning lists: the store is the lifetime owner of every definition and
   // profile it holds, which is why AddRadio documents that it takes the
   // object over.
   FRadios   := TObjectList<TRadioDefinition>.Create(True);
   FProfiles := TObjectList<TStationProfile>.Create(True);

   // Name=value, case-insensitive: CFGCA command names are matched with
   // SameText everywhere else, and a store that disagreed would answer '' for
   // a command the program is perfectly happy to apply.
   FRotators := TObjectList<TRotatorDefinition>.Create(True);
   FAntennas := TObjectList<TAntennaDefinition>.Create(True);
   FBandPlan := TObjectList<TBandPlanEntry>.Create(True);
   FColors   := TObjectList<TElementColors>.Create(True);
   FHeaders := TStringList.Create;
   FHeaders.CaseSensitive := False;   // section names are matched like ini's
   FClusters := TObjectList<TClusterDefinition>.Create(True);
   FUnknownKeys := TStringList.Create;
   FPollRateUnstated := TList<string>.Create;

   FCommands := TStringList.Create;
   FCommands.CaseSensitive := False;
   { NOT Sorted, AND THAT IS NOT AN OVERSIGHT. Setting it raises
     EStringListError -- "operation not allowed on sorted list" -- the first
     time Values[] has to INSERT a name, which is every new setting, during
     startup, before there is a window to show the error in. TR4W died silently
     (NY4I, 2026-08-31: "dies quietly").

     The file is made stable by sorting at WRITE time instead; see SaveToJSON.
     The live list stays insertion-ordered, which is what Values[] needs. }
end;

function TRadioConfigStore.CommandValue(const aCommand, aDefault: string): string;
var
   idx: integer;
begin
   // A DEFAULT, not ''.  The caller passes the live value, so the first run
   // after upgrade -- store empty, globals seeded from the ini -- shows what is
   // actually in force rather than blanking the operator's station.
   idx := FCommands.IndexOfName(aCommand);
   if idx < 0 then
      begin
      Result := aDefault;
      end
   else
      begin
      Result := FCommands.ValueFromIndex[idx];
      end;
end;

procedure TRadioConfigStore.SetCommand(const aCommand, aValue: string);
begin
   // Values[] REPLACES, so setting a command twice updates it rather than
   // leaving a second entry whose effect would depend on read order.
   FCommands.Values[aCommand] := aValue;
end;

function TRadioConfigStore.Header(const aSection: string): TStringList;
var
   idx: integer;
begin
   idx := FHeaders.IndexOf(aSection);
   if idx < 0 then
      begin
      Result := TStringList.Create;
      FHeaders.AddObject(aSection, Result);
      end
   else
      begin
      Result := TStringList(FHeaders.Objects[idx]);
      end;
end;

procedure TRadioConfigStore.ClearHeaders;
var
   i: integer;
begin
   for i := 0 to FHeaders.Count - 1 do
      begin
      FHeaders.Objects[i].Free;
      end;
   FHeaders.Clear;
end;

destructor TRadioConfigStore.Destroy;
begin
   FExternalLoggers.Free;
   ClearHeaders;
   FreeAndNil(FHeaders);
   FreeAndNil(FCommands);
   FreeAndNil(FClusters);
   FreeAndNil(FRotators);
   FreeAndNil(FAntennas);
   FreeAndNil(FBandPlan);
   FreeAndNil(FColors);
   FreeAndNil(FProfiles);
   FreeAndNil(FRadios);
   FreeAndNil(FUnknownKeys);
   FreeAndNil(FPollRateUnstated);
   inherited Destroy;
end;

function TRadioConfigStore.SeedUnstatedFrequencyPollRates(const aRate: integer): integer;
var
   i: integer;
   radioDef: TRadioDefinition;
   rate: integer;
begin
   Result := 0;
   rate := ClampFrequencyPollRate(aRate);
   for i := 0 to FPollRateUnstated.Count - 1 do
      begin
      radioDef := FindRadioById(FPollRateUnstated[i]);
      if (radioDef <> nil) and (radioDef.FrequencyPollRate <> rate) then
         begin
         radioDef.FrequencyPollRate := rate;
         Inc(Result);
         end;
      end;
   FPollRateUnstated.Clear;
end;

procedure TRadioConfigStore.Clear;
begin
   FExternalLoggers.Clear;
   FRadios.Clear;
   if FPollRateUnstated <> nil then
      begin
      FPollRateUnstated.Clear;
      end;
   FBandPlan.Clear;
   FColors.Clear;
   FRotators.Clear;
   FAntennas.Clear;
   FClusters.Clear;
   FActiveClusterId := '';
   FProfiles.Clear;
   FActiveProfileName    := '';
   FKeepLegacyIni := False;

   FTCIServerEnabled     := False;
   FTCIPort              := TCI_PORT_USE_SERVER_DEFAULT;
   FTCIBindAll           := TCI_DEFAULT_BINDALL;
   FTCIDebug             := TCI_DEFAULT_DEBUG;
   FTCIMaxTxSeconds      := TCI_DEFAULT_MAX_TX_SECONDS;

   if FCommands <> nil then
      begin
      FCommands.Clear;
      end;

   // Headers too: a Clear that left the previous station's Cabrillo name and
   // address behind would carry them into the next file loaded.
   if FHeaders <> nil then
      begin
      ClearHeaders;
      end;

   FHasLoggingSection    := False;
   FLogLevelName         := LOG_NO_OPINION;
   FHamLibDebug          := False;
   FHamLibAsyncOnly      := False;
   FHamLibTrace          := False;
   FTelnetDebug          := False;
end;

function TRadioConfigStore.RadioCount: integer;
begin
   Result := FRadios.Count;
end;

function TRadioConfigStore.Radio(const aIndex: integer): TRadioDefinition;
begin
   Result := FRadios[aIndex];
end;

function TRadioConfigStore.IndexOfRadio(const aName: string): integer;
var
   i: integer;
begin
   Result := -1;
   for i := 0 to FRadios.Count - 1 do
      begin
      if SameName(FRadios[i].Name, aName) then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

{ POINT A PROFILE SLOT AT A RADIO, GIVEN A NAME.

  The only supported way to do it from a name, and it exists because the
  alternative is a footgun: assigning Radio1Name on its own now leaves the ID
  -- the actual reference -- untouched, so the profile would look right in the
  file and resolve to nothing. Setting both here keeps them from disagreeing.

  False when no radio has that name, and the slot is left alone; the caller
  decides whether that is an error. }
function TRadioConfigStore.SetProfileRadioByName(const aProfile: TStationProfile;
                                                 const aSlot: integer;
                                                 const aName: string): boolean;
var
   radioDef: TRadioDefinition;
begin
   Result := False;
   if aProfile = nil then
      begin
      Exit;
      end;

   if Trim(aName) = '' then
      begin
      { Clearing a slot is legitimate and is not a lookup failure. }
      if aSlot = 2 then
         begin
         aProfile.Radio2Id := '';
         aProfile.Radio2Name := '';
         end
      else
         begin
         aProfile.Radio1Id := '';
         aProfile.Radio1Name := '';
         end;
      Result := True;
      Exit;
      end;

   radioDef := FindRadio(aName);
   if radioDef = nil then
      begin
      Exit;
      end;

   if aSlot = 2 then
      begin
      aProfile.Radio2Id   := radioDef.Id;
      aProfile.Radio2Name := radioDef.Name;
      end
   else
      begin
      aProfile.Radio1Id   := radioDef.Id;
      aProfile.Radio1Name := radioDef.Name;
      end;
   Result := True;
end;

{ THE LOOKUP PROFILES USE. By id, so a rename cannot break it. }
function TRadioConfigStore.FindRadioById(const aId: string): TRadioDefinition;
var
   i: integer;
begin
   Result := nil;
   if Trim(aId) = '' then
      begin
      Exit;
      end;
   for i := 0 to FRadios.Count - 1 do
      begin
      if SameText(FRadios[i].Id, aId) then
         begin
         Result := FRadios[i];
         Exit;
         end;
      end;
end;

function TRadioConfigStore.FindRadio(const aName: string): TRadioDefinition;
var
   idx: integer;
begin
   idx := IndexOfRadio(aName);
   if idx >= 0 then
      begin
      Result := FRadios[idx];
      end
   else
      begin
      Result := nil;
      end;
end;

function TRadioConfigStore.AddRadio(const aRadio: TRadioDefinition; out aError: string): boolean;
begin
   aError := '';
   Result := False;

   if aRadio = nil then
      begin
      aError := 'No radio supplied';
      Exit;
      end;

   if Trim(aRadio.Name) = '' then
      begin
      aError := 'A radio must have a name';
      Exit;
      end;

   if IndexOfRadio(aRadio.Name) >= 0 then
      begin
      aError := Format('A radio named "%s" already exists', [Trim(aRadio.Name)]);
      Exit;
      end;

   aRadio.Name := Trim(aRadio.Name);
   FRadios.Add(aRadio);
   Result := True;
end;

function TRadioConfigStore.DuplicateRadio(const aSource: TRadioDefinition;
                                          out aError: string): TRadioDefinition;
begin
   Result := nil;
   if aSource = nil then
      begin
      aError := 'No radio supplied';
      Exit;
      end;

   Result := aSource.Clone;
   Result.Id := NewDefinitionId;
   Result.Name := UniqueRadioName(aSource.Name);
   if not AddRadio(Result, aError) then
      begin
      FreeAndNil(Result);
      end;
end;

procedure TRadioConfigStore.FollowKeyerRepairs(const aRepairs: TDefinitionRepairs);
var
   i, j: integer;
   prof: TStationProfile;
begin
   for i := 0 to ProfileCount - 1 do
      begin
      prof := Profile(i);
      for j := 0 to High(aRepairs) do
         begin
         if (prof.CWOutput1Id = aRepairs[j].OldId) and
            UnicodeSameText(prof.CWOutput1, aRepairs[j].Name) then
            begin
            prof.CWOutput1Id := aRepairs[j].NewId;
            end;
         if (prof.CWOutput2Id = aRepairs[j].OldId) and
            UnicodeSameText(prof.CWOutput2, aRepairs[j].Name) then
            begin
            prof.CWOutput2Id := aRepairs[j].NewId;
            end;
         end;
      end;
end;

function TRadioConfigStore.DeleteRadio(const aName: string; out aError: string): boolean;
var
   idx, i: integer;
begin
   aError := '';
   Result := False;

   idx := IndexOfRadio(aName);
   if idx < 0 then
      begin
      aError := Format('No radio named "%s"', [Trim(aName)]);
      Exit;
      end;

   // A profile pointing at a deleted radio would come up empty at activation
   // time with no explanation, so refuse and name the profile instead.
   for i := 0 to FProfiles.Count - 1 do
      begin
      if FProfiles[i].ReferencesRadioId(FRadios[idx].Id) then
         begin
         aError := Format('"%s" is used by profile "%s"',
                          [Trim(aName), FProfiles[i].Name]);
         Exit;
         end;
      end;

   (* THE PASSWORD GOES WITH THE RADIO. Leaving it in the vault would mean an
     operator who deleted a radio could still find its password in Credential
     Manager, and nothing in TR4W would ever remove it. The Id is gone after
     the Delete below, so this has to happen first. *)
   ForgetSecret(RadioSecretName(FRadios[idx].Id));

   FRadios.Delete(idx);
   Result := True;
end;

function TRadioConfigStore.RenameRadio(const aOldName, aNewName: string; out aError: string): boolean;
var
   radioDef: TRadioDefinition;
   i, existing: integer;
   trimmed: string;
begin
   aError := '';
   Result := False;

   radioDef := FindRadio(aOldName);
   if radioDef = nil then
      begin
      aError := Format('No radio named "%s"', [Trim(aOldName)]);
      Exit;
      end;

   trimmed := Trim(aNewName);
   if trimmed = '' then
      begin
      aError := 'A radio must have a name';
      Exit;
      end;

   // Renaming to a different spelling of the SAME name (case or whitespace) is
   // legitimate, so only a DIFFERENT radio holding the name is a collision.
   existing := IndexOfRadio(trimmed);
   if (existing >= 0) and (FRadios[existing] <> radioDef) then
      begin
      aError := Format('A radio named "%s" already exists', [trimmed]);
      Exit;
      end;

   // THE MIRROR, NOT THE REFERENCE. Profiles point at this radio by Id, so the
   // rename is already a non-event for them; these two fields are the readable
   // copy written into the file and they would otherwise still say K4Z.
   // Updated before the name moves, or the comparison would match nothing.
   for i := 0 to FProfiles.Count - 1 do
      begin
      if SameName(FProfiles[i].Radio1Name, aOldName) then
         begin
         FProfiles[i].Radio1Name := trimmed;
         end;
      if SameName(FProfiles[i].Radio2Name, aOldName) then
         begin
         FProfiles[i].Radio2Name := trimmed;
         end;
      end;

   radioDef.Name := trimmed;
   Result := True;
end;

function TRadioConfigStore.UniqueRadioName(const aBase: string): string;
var
   stem: string;
   n: integer;
begin
   stem := Trim(aBase);
   if stem = '' then
      begin
      stem := 'Radio';
      end;

   Result := stem;
   n := 2;
   while IndexOfRadio(Result) >= 0 do
      begin
      Result := Format('%s (%d)', [stem, n]);
      Inc(n);
      end;
end;

function TRadioConfigStore.ProfileCount: integer;
begin
   Result := FProfiles.Count;
end;

function TRadioConfigStore.Profile(const aIndex: integer): TStationProfile;
begin
   Result := FProfiles[aIndex];
end;

function TRadioConfigStore.FindProfile(const aName: string): TStationProfile;
var
   i: integer;
begin
   Result := nil;
   for i := 0 to FProfiles.Count - 1 do
      begin
      if SameName(FProfiles[i].Name, aName) then
         begin
         Result := FProfiles[i];
         Exit;
         end;
      end;
end;

function TRadioConfigStore.AddProfile(const aProfile: TStationProfile; out aError: string): boolean;
begin
   aError := '';
   Result := False;

   if aProfile = nil then
      begin
      aError := 'No profile supplied';
      Exit;
      end;

   if Trim(aProfile.Name) = '' then
      begin
      aError := 'A profile must have a name';
      Exit;
      end;

   if FindProfile(aProfile.Name) <> nil then
      begin
      aError := Format('A profile named "%s" already exists', [Trim(aProfile.Name)]);
      Exit;
      end;

   aProfile.Name := Trim(aProfile.Name);
   FProfiles.Add(aProfile);
   Result := True;
end;

function TRadioConfigStore.DeleteProfile(const aName: string; out aError: string): boolean;
var
   i: integer;
begin
   aError := '';
   Result := False;

   for i := 0 to FProfiles.Count - 1 do
      begin
      if SameName(FProfiles[i].Name, aName) then
         begin
         // Deleting the ACTIVE profile is allowed -- refusing would leave the
         // operator unable to remove a profile without first activating
         // another.  The active name is simply cleared.
         if SameName(FActiveProfileName, aName) then
            begin
            FActiveProfileName := '';
            end;
         FProfiles.Delete(i);
         Result := True;
         Exit;
         end;
      end;

   aError := Format('No profile named "%s"', [Trim(aName)]);
end;

function TRadioConfigStore.ActiveProfile: TStationProfile;
begin
   Result := FindProfile(FActiveProfileName);
end;

function TRadioConfigStore.StateTwoRadioModeWhereMissing(const aMode: boolean): integer;
var
   i: integer;
begin
   Result := 0;
   for i := 0 to FProfiles.Count - 1 do
      begin
      if not FProfiles[i].TwoRadioModeStated then
         begin
         FProfiles[i].TwoRadioMode := aMode;
         Inc(Result);
         end;
      end;
end;

function TRadioConfigStore.Validate(out aError: string): boolean;
var
   i, j: integer;
   prof: TStationProfile;
   radio1, radio2: TRadioDefinition;
begin
   aError := '';
   Result := False;

   for i := 0 to FRadios.Count - 1 do
      begin
      if Trim(FRadios[i].Name) = '' then
         begin
         aError := 'A radio has no name';
         Exit;
         end;
      for j := i + 1 to FRadios.Count - 1 do
         begin
         if SameName(FRadios[i].Name, FRadios[j].Name) then
            begin
            aError := Format('Two radios are named "%s"', [FRadios[i].Name]);
            Exit;
            end;
         end;

      (* A CONNECTION THAT CANNOT WORK is refused here as well as in the
        editor (issue 437), because a definition can reach the library
        without the editor: the wizard, a legacy import, a hand-edited file.
        The message names the radio, since this covers the whole library. *)
      if Assigned(RadioDefinitionConnectionCheck) then
         begin
         aError := RadioDefinitionConnectionCheck(FRadios[i]);
         if aError <> '' then
            begin
            Exit;
            end;
         end;
      end;

   for i := 0 to FProfiles.Count - 1 do
      begin
      prof := FProfiles[i];

      if Trim(prof.Name) = '' then
         begin
         aError := 'A profile has no name';
         Exit;
         end;

      for j := i + 1 to FProfiles.Count - 1 do
         begin
         if SameName(prof.Name, FProfiles[j].Name) then
            begin
            aError := Format('Two profiles are named "%s"', [prof.Name]);
            Exit;
            end;
         end;

      radio1 := nil;
      radio2 := nil;

      if Trim(prof.Radio1Name) <> '' then
         begin
         radio1 := FindRadioById(prof.Radio1Id);
         if radio1 = nil then
            begin
            aError := Format('Profile "%s" refers to radio "%s", which does not exist',
                             [prof.Name, prof.Radio1Name]);
            Exit;
            end;
         end;

      if Trim(prof.Radio2Name) <> '' then
         begin
         radio2 := FindRadioById(prof.Radio2Id);
         if radio2 = nil then
            begin
            aError := Format('Profile "%s" refers to radio "%s", which does not exist',
                             [prof.Name, prof.Radio2Name]);
            Exit;
            end;
         end;

      // The same definition in both slots is not two radios; it is one radio
      // whose port would be opened twice.
      if (radio1 <> nil) and (radio1 = radio2) then
         begin
         aError := Format('Profile "%s" uses "%s" in both slots',
                          [prof.Name, radio1.Name]);
         Exit;
         end;

      // Two DIFFERENT serial radios on one COM port is the same collision the
      // legacy dialog warns about, and it is fatal rather than advisory: the
      // second open fails and that radio silently never answers.
      if (radio1 <> nil) and (radio2 <> nil)         and
         (radio1.Transport = rtSerial)               and
         (radio2.Transport = rtSerial)               and
         (Trim(radio1.ControlPort) <> '')            and
         (not SameText(Trim(radio1.ControlPort), PORT_NONE)) and
         SameDeviceName(radio1.ControlPort, radio2.ControlPort) then
         begin
         aError := Format('Profile "%s": "%s" and "%s" both use %s',
                          [prof.Name, radio1.Name, radio2.Name, ShownDeviceName(radio1.ControlPort)]);
         Exit;
         end;
      end;

   // An active-profile name that names nothing would activate nothing, with no
   // visible cause.  '' is fine: it means no profile is active yet.
   if (Trim(FActiveProfileName) <> '') and (ActiveProfile = nil) then
      begin
      aError := Format('The active profile "%s" does not exist', [FActiveProfileName]);
      Exit;
      end;

   Result := True;
end;

{ ------------------------------------------------------------ persistence -- }

procedure TRadioConfigStore.SaveRadio(const aIni: TCustomIniFile; const aRadio: TRadioDefinition);
var
   section: string;
begin
   section := RADIOSECTION_PREFIX + aRadio.Name;

   aIni.WriteString(section,  'RegistryId',        aRadio.RegistryId);
   aIni.WriteString(section,  'Transport',         TransportToStr(aRadio.Transport));

   aIni.WriteString(section,  'ControlPort',       aRadio.ControlPort);
   aIni.WriteInteger(section, 'BaudRate',          aRadio.BaudRate);
   aIni.WriteString(section,  'SerialFormat',      aRadio.SerialFormat);
   aIni.WriteString(section,  'CatRTS',            aRadio.CatRTS);
   aIni.WriteString(section,  'CatDTR',            aRadio.CatDTR);

   aIni.WriteString(section,  'IPAddress',         aRadio.IPAddress);
   aIni.WriteInteger(section, 'TCPPort',           aRadio.TCPPort);
   aIni.WriteString(section,  'NetworkUsername',   aRadio.NetworkUsername);
   aIni.WriteString(section,  'NetworkPassword',   aRadio.NetworkPassword);

   aIni.WriteString(section,  'KeyerOutputPort',   aRadio.KeyerOutputPort);
   aIni.WriteString(section,  'KeyerRTS',          aRadio.KeyerRTS);
   aIni.WriteString(section,  'KeyerDTR',          aRadio.KeyerDTR);
   aIni.WriteInteger(section, 'KeyerStopBits',     aRadio.KeyerStopBits);
   aIni.WriteBool(section,    'KeyerInvert',       aRadio.KeyerInvert);

   aIni.WriteBool(section,    'CWByCAT',           aRadio.CWByCAT);
   aIni.WriteBool(section,    'CWSpeedSync',       aRadio.CWSpeedSync);

   aIni.WriteBool(section,    'UseHamLib',         aRadio.UseHamLib);
   aIni.WriteInteger(section, 'HamLibID',          aRadio.HamLibID);
   aIni.WriteInteger(section, 'ReceiverAddress',   aRadio.ReceiverAddress);
   aIni.WriteInteger(section, 'IcomDataModeID',    aRadio.IcomDataModeID);
   aIni.WriteInteger(section, 'IcomFilterByte',    aRadio.IcomFilterByte);
   aIni.WriteBool(section,    'WideCWFilter',      aRadio.WideCWFilter);
   aIni.WriteBool(section,    'FT1000MPCWReverse', aRadio.FT1000MPCWReverse);
   aIni.WriteInteger(section, 'FrequencyAdder',    aRadio.FrequencyAdder);
   aIni.WriteString(section,  'StartupCommand',    aRadio.StartupCommand);
   aIni.WriteBool(section,    'PollingEnable',     aRadio.PollingEnable);
   aIni.WriteInteger(section, 'AutoInfoLevel',     aRadio.AutoInfoLevel);
   (* AnsiString(), the ini API's own type: the conversion the lines above
     make implicitly, said out loud so it is not a new narrowing. *)
   aIni.WriteInteger(AnsiString(section), 'FrequencyPollRate', aRadio.FrequencyPollRate);
end;

procedure TRadioConfigStore.LoadRadio(const aIni: TCustomIniFile; const aSection, aName: string);
var
   radioDef: TRadioDefinition;
   err: string;
begin
   radioDef := TRadioDefinition.Create;
   radioDef.Name := aName;

   radioDef.RegistryId        := aIni.ReadString(aSection,  'RegistryId',        '');
   radioDef.Transport         := StrToTransport(
                                 aIni.ReadString(aSection,  'Transport',         TRANSPORTNAME[rtSerial]));

   radioDef.ControlPort       := aIni.ReadString(aSection,  'ControlPort',       PORT_NONE);
   radioDef.BaudRate          := aIni.ReadInteger(aSection, 'BaudRate',          0);
   radioDef.SerialFormat      := aIni.ReadString(aSection,  'SerialFormat',      '');
   radioDef.CatRTS            := aIni.ReadString(aSection,  'CatRTS',            '');
   radioDef.CatDTR            := aIni.ReadString(aSection,  'CatDTR',            '');

   radioDef.IPAddress         := aIni.ReadString(aSection,  'IPAddress',         '');
   radioDef.TCPPort           := aIni.ReadInteger(aSection, 'TCPPort',           0);
   radioDef.NetworkUsername   := aIni.ReadString(aSection,  'NetworkUsername',   '');
   radioDef.NetworkPassword   := aIni.ReadString(aSection,  'NetworkPassword',   '');

   radioDef.KeyerOutputPort   := aIni.ReadString(aSection,  'KeyerOutputPort',   PORT_NONE);
   radioDef.KeyerRTS          := aIni.ReadString(aSection,  'KeyerRTS',          '');
   radioDef.KeyerDTR          := aIni.ReadString(aSection,  'KeyerDTR',          '');
   radioDef.KeyerStopBits     := aIni.ReadInteger(aSection, 'KeyerStopBits',     0);
   radioDef.KeyerInvert       := aIni.ReadBool(aSection,  'KeyerInvert',       False);

   radioDef.CWByCAT           := aIni.ReadBool(aSection,    'CWByCAT',           False);
   radioDef.CWSpeedSync       := aIni.ReadBool(aSection,    'CWSpeedSync',       False);

   radioDef.UseHamLib         := aIni.ReadBool(aSection,    'UseHamLib',         False);
   radioDef.HamLibID          := aIni.ReadInteger(aSection, 'HamLibID',          0);
   radioDef.ReceiverAddress   := aIni.ReadInteger(aSection, 'ReceiverAddress',   0);
   radioDef.IcomDataModeID    := aIni.ReadInteger(aSection, 'IcomDataModeID',    0);
   radioDef.IcomFilterByte    := aIni.ReadInteger(aSection, 'IcomFilterByte',    0);
   radioDef.WideCWFilter      := aIni.ReadBool(aSection,    'WideCWFilter',      False);
   radioDef.FT1000MPCWReverse := aIni.ReadBool(aSection,    'FT1000MPCWReverse', False);
   radioDef.FrequencyAdder    := aIni.ReadInteger(aSection, 'FrequencyAdder',    0);
   radioDef.StartupCommand    := aIni.ReadString(aSection,  'StartupCommand',    '');
   radioDef.PollingEnable     := aIni.ReadBool(aSection,    'PollingEnable',     True);
   radioDef.AutoInfoLevel     := aIni.ReadInteger(aSection, 'AutoInfoLevel',     AUTOINFO_RADIO_DEFAULT);
   radioDef.FrequencyPollRate := ClampFrequencyPollRate(
      aIni.ReadInteger(AnsiString(aSection), 'FrequencyPollRate', FREQUENCY_POLL_RATE_DEFAULT));

   // A duplicate section name cannot happen in a well-formed ini, but a
   // hand-edited file can produce one; drop the later one rather than raise
   // while loading settings.
   if not AddRadio(radioDef, err) then
      begin
      radioDef.Free;
      end;
end;

procedure TRadioConfigStore.SaveProfile(const aIni: TCustomIniFile; const aProfile: TStationProfile);
var
   section: string;
begin
   section := PROFILESECTION_PREFIX + aProfile.Name;

   aIni.WriteString(section,  'Radio1',            aProfile.Radio1Name);
   aIni.WriteString(section,  'Radio2',            aProfile.Radio2Name);
   aIni.WriteInteger(section, 'DefaultActiveSlot', aProfile.DefaultActiveSlot);
   aIni.WriteString(section,  'CWOutput1',         aProfile.CWOutput1);
   aIni.WriteString(section,  'CWOutput2',         aProfile.CWOutput2);
   aIni.WriteBool(section,    'SpeedSync1',        aProfile.SpeedSync1);
   aIni.WriteBool(section,    'SpeedSync2',        aProfile.SpeedSync2);
end;

procedure TRadioConfigStore.LoadProfile(const aIni: TCustomIniFile; const aSection, aName: string);
var
   prof: TStationProfile;
   err: string;
begin
   prof := TStationProfile.Create;
   prof.Name := aName;

   prof.Radio1Name        := aIni.ReadString(aSection,  'Radio1',            '');
   prof.Radio2Name        := aIni.ReadString(aSection,  'Radio2',            '');
   { An ini names radios; the caller resolves those to ids once the radios are
     in the store -- see ResolveProfileRadioIds. }
   prof.DefaultActiveSlot := aIni.ReadInteger(aSection, 'DefaultActiveSlot', 1);
   prof.CWOutput1         := aIni.ReadString(aSection,  'CWOutput1',         CWOUTPUT_NONE);
   prof.CWOutput2         := aIni.ReadString(aSection,  'CWOutput2',         CWOUTPUT_NONE);
   prof.SpeedSync1        := aIni.ReadBool(aSection,    'SpeedSync1',        False);
   prof.SpeedSync2        := aIni.ReadBool(aSection,    'SpeedSync2',        False);

   if prof.DefaultActiveSlot <> 2 then
      begin
      prof.DefaultActiveSlot := 1;
      end;

   if not AddProfile(prof, err) then
      begin
      prof.Free;
      end;
end;

{ ------------------------------------------------------------------ JSON --- }

// Small readers that give a MISSING key and a present-but-wrong-typed key the
// same answer: the default.  A settings file is edited by hand sooner or later,
// and a typo in one field must not cost the operator the other forty.
function JSONStr(const aObj: TJSONObject; const aKey: string; const aDefault: string): string;
var
   v: TJSONValue;
begin
   Result := aDefault;
   if aObj = nil then
      begin
      Exit;
      end;
   v := aObj.GetValue(aKey);
   if (v <> nil) and (v is TJSONString) then
      begin
      Result := JSONText(v);
      end;
end;

function JSONInt(const aObj: TJSONObject; const aKey: string; const aDefault: integer): integer;
var
   v: TJSONValue;
begin
   Result := aDefault;
   if aObj = nil then
      begin
      Exit;
      end;
   v := aObj.GetValue(aKey);
   if (v <> nil) and (v is TJSONNumber) then
      begin
      Result := TJSONNumber(v).AsInt;
      end;
end;

(* WHICH KEYS IN THIS SECTION DOES THE BUILD NOT KNOW?

  aKnown IS THE SAME LIST SaveToJSON WRITES, and the two must be kept in step by
  hand -- there is no reflection here to derive one from the other. A key added
  to the writer and not to this list reports itself as unknown on the next
  load, which is a loud and harmless failure; the reverse never happens, because
  a key nobody writes cannot appear.

  NESTED OBJECTS ARE NOT DESCENDED INTO. This checks the FLAT sections whose
  keys are a fixed vocabulary. `commands` is not one of them: its keys are CFGCA
  command names applied verbatim through CheckCommand, which reports an unknown
  name in its own terms.

  SILENT ON A nil SECTION -- an absent section is not an unknown key. *)
procedure CollectUnknownKeys(const aSectionName: string;
                             const aObj: TJSONObject;
                             const aKnown: array of string;
                             const aInto: TStringList);
var
   i, k:  integer;
   name:  string;
   known: boolean;
begin
   if (aObj = nil) or (aInto = nil) then
      begin
      Exit;
      end;

   for i := 0 to aObj.Count - 1 do
      begin
      (* JSONPairName rather than .Pairs[], the portable idiom this unit
        already uses -- FPC's fpjson has no Pairs property. *)
      name := JSONPairName(aObj, i);

      known := False;
      for k := Low(aKnown) to High(aKnown) do
         begin
         (* CASE-SENSITIVE, deliberately. JSON keys are case-sensitive and
           'hamLibTrace' genuinely is not 'hamlibTrace' -- reporting it is the
           entire point. *)
         if name = aKnown[k] then
            begin
            known := True;
            Break;
            end;
         end;

      if not known then
         begin
         (* AnsiString() EXPLICITLY: TStringList.Add takes the RTL string,
           which is AnsiString, while tr4w.inc makes ours UnicodeString. A
           JSON setting name is ASCII by construction, so the conversion is
           safe -- saying so is the point. *)
         aInto.Add(AnsiString(aSectionName + '.' + name));
         end;
      end;
end;

function JSONBool(const aObj: TJSONObject; const aKey: string; const aDefault: boolean): boolean;
var
   v: TJSONValue;
begin
   Result := aDefault;
   if aObj = nil then
      begin
      Exit;
      end;
   v := aObj.GetValue(aKey);
   if (v <> nil) and (v is TJSONBool) then
      begin
      Result := TJSONBool(v).AsBoolean;
      end;
end;

(*
  THE NAME THE VAULT FILES THIS PASSWORD UNDER.

  BY Id, NOT BY NAME. An operator renaming a radio must not lose its
  password, and two radios both called "K3" must not collide. It is also
  what an operator sees in Credential Manager when they go to revoke one,
  which is why it is a readable path rather than an opaque id.
*)
function RadioSecretName(const aId: string): string;
begin
   Result := 'Radios.' + aId + '.NetworkPassword';
end;

(* A NEW CLUSTER'S, BY Id, for the radio's reason. One from an older file keeps
  the name its passwordRef states: see TClusterDefinition.SecretName. *)
function ClusterSecretName(const aId: string): string;
begin
   Result := 'Clusters.' + aId + '.Password';
end;

(*
  WRITE A REFERENCE, OR WRITE NOTHING.

  THE PASSWORD NEVER REACHES THE FILE, whether the vault took it or refused.
  A refusal means the value is kept for this session and asked for again --
  uKeychain reports why -- and writing it in the clear "just this once" is
  exactly the fallback that rule exists to prevent.

  An empty password is a REMOVAL: StoreSecret deletes the entry and answers
  False, so no reference is written and nothing is left behind for someone
  to find later -- UNLESS this session could not read that entry (a vault
  locked at startup). Then the empty value is the failed read, not a choice:
  StoreSecret keeps the entry and answers True, and the reference is written
  so the next session can still find it. See uKeychain.StoreSecret.
*)
function RadioToJSON(const aRadio: TRadioDefinition;
                     const aWritePollRate: boolean): TJSONObject;
begin
   Result := TJSONObject.Create;

   Result.AddPair('id',              aRadio.Id);
   Result.AddPair(JSONKEY_NAME,      aRadio.Name);
   Result.AddPair('registryId',      aRadio.RegistryId);
   Result.AddPair('transport',       TransportToStr(aRadio.Transport));

   Result.AddPair('controlPort',     aRadio.ControlPort);
   Result.AddPair('baudRate',        TJSONNumber.Create(aRadio.BaudRate));
   Result.AddPair('serialFormat',    aRadio.SerialFormat);
   Result.AddPair('catRTS',          aRadio.CatRTS);
   Result.AddPair('catDTR',          aRadio.CatDTR);

   Result.AddPair('ipAddress',       aRadio.IPAddress);
   Result.AddPair('tcpPort',         TJSONNumber.Create(aRadio.TCPPort));
   Result.AddPair('networkUsername', aRadio.NetworkUsername);
   AddProtectedPassword(Result, 'networkPassword',
                        RadioSecretName(aRadio.Id), aRadio.NetworkPassword);

   Result.AddPair('keyerOutputPort', aRadio.KeyerOutputPort);
   Result.AddPair('keyerRTS',        aRadio.KeyerRTS);
   Result.AddPair('keyerDTR',        aRadio.KeyerDTR);
   Result.AddPair('keyerStopBits',   TJSONNumber.Create(aRadio.KeyerStopBits));
   Result.AddPair('keyerInvert',     TJSONBool.Create(aRadio.KeyerInvert));

   Result.AddPair('cwByCAT',         TJSONBool.Create(aRadio.CWByCAT));
   Result.AddPair('cwSpeedSync',     TJSONBool.Create(aRadio.CWSpeedSync));

   Result.AddPair('useHamLib',       TJSONBool.Create(aRadio.UseHamLib));
   Result.AddPair('hamLibID',        TJSONNumber.Create(aRadio.HamLibID));
   Result.AddPair('receiverAddress', TJSONNumber.Create(aRadio.ReceiverAddress));
   Result.AddPair('icomDataModeID',  TJSONNumber.Create(aRadio.IcomDataModeID));
   Result.AddPair('icomFilterByte',  TJSONNumber.Create(aRadio.IcomFilterByte));
   Result.AddPair('wideCWFilter',    TJSONBool.Create(aRadio.WideCWFilter));
   Result.AddPair('ft1000mpCWReverse', TJSONBool.Create(aRadio.FT1000MPCWReverse));
   Result.AddPair('frequencyAdder',  TJSONNumber.Create(aRadio.FrequencyAdder));
   Result.AddPair('startupCommand',  aRadio.StartupCommand);
   Result.AddPair('pollingEnable',   TJSONBool.Create(aRadio.PollingEnable));
   Result.AddPair('autoInfoLevel',   TJSONNumber.Create(aRadio.AutoInfoLevel));
   if aWritePollRate then
      begin
      Result.AddPair('frequencyPollRate', TJSONNumber.Create(aRadio.FrequencyPollRate));
      end;
end;

function ProfileToJSON(const aProfile: TStationProfile): TJSONObject;
begin
   Result := TJSONObject.Create;

   Result.AddPair(JSONKEY_NAME,        aProfile.Name);
   { BOTH, and the id is the one that counts. The names stay so the file can be
     read by a person and by an older build; they are refreshed from the ids on
     every save, so they cannot drift into a lie. }
   Result.AddPair('radio1Id',          aProfile.Radio1Id);
   Result.AddPair('radio2Id',          aProfile.Radio2Id);
   Result.AddPair('cwOutput1Id',       aProfile.CWOutput1Id);
   Result.AddPair('cwOutput2Id',       aProfile.CWOutput2Id);
   Result.AddPair('radio1',            aProfile.Radio1Name);
   Result.AddPair('radio2',            aProfile.Radio2Name);
   Result.AddPair('defaultActiveSlot', TJSONNumber.Create(aProfile.DefaultActiveSlot));
   Result.AddPair('cwOutput1',         aProfile.CWOutput1);
   Result.AddPair('cwOutput2',         aProfile.CWOutput2);
   (* THE THREE THE JSON PATH DROPPED.  Only the retired ini wrote them, so a
     CW Speed Sync ticked in Preferences was gone at the next start (RTC,
     2026-11-01).  Read back in LoadFromJSON, which seeds them from the radio
     when the key is absent. *)
   Result.AddPair('speedSync1',        TJSONBool.Create(aProfile.SpeedSync1));
   Result.AddPair('speedSync2',        TJSONBool.Create(aProfile.SpeedSync2));
   if aProfile.TwoRadioModeStated then
      begin
      Result.AddPair(JSONKEY_TWORADIOMODE, TJSONBool.Create(aProfile.TwoRadioMode));
      end;
   Result.AddPair('connectAtStartup',  TJSONBool.Create(aProfile.ConnectAtStartup));
end;

{ command -> section, built ONCE.

  DERIVED, NOT DECLARED. Every stored setting already registers a dotted key --
  'appearance.ctrlj.showFrequencyInLog' -- so its first segment is a section
  name that already exists and is already maintained. Adding a section argument
  to 230 registrations would be the same fact typed twice, and the copies would
  drift the first time a setting moved page.

  A MAP RATHER THAN A LOOKUP PER COMMAND: the obvious shape scans all 230
  settings for each of 243 commands, which is 56,000 comparisons and a string
  allocation apiece to save one file.

  UpperCase COMPARISON, NOT SameText, and that is not fussiness: SameText here
  resolves to the AnsiString overload, so passing two `string`s narrows both --
  two ratchet entries for a comparison of ASCII command names. Comparing
  upper-cased strings stays in one type and says the same thing. }
function BuildSectionMap: TStringList;
var
   all: TArray<TSettingBase>;
   i, dot: integer;
   key: string;
begin
   Result := TStringList.Create;
   Result.CaseSensitive := False;
   all := AllSettings;
   for i := 0 to High(all) do
      begin
      if all[i] = nil then
         begin
         Continue;
         end;
      if Trim(all[i].LegacyCommand) = '' then
         begin
         Continue;
         end;
      key := all[i].Key;
      dot := Pos('.', key);
      if dot > 1 then
         begin
         { EXPLICIT, and the invariant is real rather than convenient: both
           sides are ASCII by construction -- a CFGCA command name ('MY CALL')
           and the first segment of a registered setting key ('appearance').
           Neither is operator text, so nothing can be outside the codepage.
           Left implicit this would be two more ratchet entries claiming a risk
           that does not exist here. }
         Result.Values[AnsiString(all[i].LegacyCommand)] :=
            AnsiString(Copy(key, 1, dot - 1));
         end;
      end;
end;

{ Put one command into the list, and NOWHERE ELSE does.

  TStringList is AnsiString-backed, so this assignment narrows -- it always did,
  and the flat reader had exactly one of them. Reading a sectioned file needs
  two call sites; two ASSIGNMENTS would have been two narrowings and two places
  for the conversion to be got wrong later. One routine keeps it at one, which
  is why the ratchet does not move for a reader that now understands two
  shapes. }
procedure TakeCommand(const aList: TStringList; const aName, aValue: string);
begin
   aList.Values[aName] := aValue;
end;

{ Read every command out of a `commands` tree, WHATEVER ITS DEPTH.

  RECURSIVE, and the first version was not -- it assumed exactly one level of
  section and called a text accessor on every child. That held while sections
  were flat, and broke the moment Band Map nested inside Operating: `operating`
  then holds 60 command STRINGS and 2 child OBJECTS side by side, and FPC's JSON
  answers a text accessor on an object with "Cannot convert data from object
  value" -- which TR4W showed the operator on the way out (NY4I, 2026-08-31).

  THE VALUE'S TYPE IS THE ONLY RULE, at any depth: an object is a section to
  descend into, anything else is a command. That reads the flat shape, today's
  two-level shape, and any deeper grouping later, with no version flag and
  nothing to keep in step. }
procedure TakeCommandTree(const aList: TStringList; const aObj: TJSONObject);
var
   i: integer;
   v: TJSONValue;
begin
   for i := 0 to aObj.Count - 1 do
      begin
      v := JSONPairValue(aObj, i);
      if v is TJSONObject then
         begin
         TakeCommandTree(aList, TJSONObject(v));
         end
      else
         begin
         TakeCommand(aList, JSONPairName(aObj, i), JSONText(v));
         end;
      end;
end;

{ The section that OWNS this one in Preferences, '' if it is top level.

  THE KEY SPACE AND THE NAV TREE DISAGREE, and the nav tree is what the operator
  sees. 'bandmap.*' is a top-level key prefix but Band Map is a CHILD of
  Operating on screen; likewise Online Scoring (scoring.hamscore.*) under
  Operating, and Paddle and PTT (ptt.*) under CW Settings. Grouping the file by
  key prefix alone put Band Map beside Operating rather than inside it
  (NY4I, 2026-08-31).

  THIS IS A SECOND COPY OF A HIERARCHY AND THAT IS A KNOWN DEBT, recorded in
  docs/OWED_BEFORE_CROSS_PLATFORM.md. The alternative was renaming the key
  prefixes to match -- but 55 controls are bound by literal key in uPrefsForm
  and Bind() takes a STRING, so a mistyped rename does not fail to compile, it
  silently unbinds a control. A three-line table that only decides how a file is
  grouped is the smaller risk; the real fix is one declared hierarchy driving
  both the nav tree and this. }
function SectionParent(const aSection: string): string;
begin
   { LowerCase COMPARISON, NOT SameText, for the same reason BuildSectionMap
     upper-cases: SameText resolves to the AnsiString overload here, so every
     call narrows both arguments -- six ratchet entries for comparing three
     ASCII slugs against literals. Section names are already lower case by
     construction; this only guards a caller that is not. }
   if (LowerCase(aSection) = 'bandmap') or (LowerCase(aSection) = 'scoring') then
      begin
      Result := 'operating';
      end
   else if LowerCase(aSection) = 'ptt' then
      begin
      Result := 'cw';
      end
   else
      begin
      Result := '';
      end;
end;

function TRadioConfigStore.SaveToJSON: TJSONObject;
var
   radios, profiles: TJSONArray;
   general, tci, logging, commands, rot, clu, hdr: TJSONObject;
   bandPlan, bp, colors, col: TJSONObject;
   rotators, clusters, antennas: TJSONArray;
   lst, sections, sectionMap: TStringList;
   { ITS OWN NAME, not lst. Further down, `lst := Header(...)` BORROWS a list
     the store owns and must not free; this one is created and freed here.
     Sharing the variable would leave the next reader one edit away from
     freeing something that belongs to the object. }
   ordered: TStringList;
   parent: TJSONObject;
   parentName: string;
   path: AnsiString;
   section: TJSONObject;
   sectionName: AnsiString;
   i, s, idx: integer;
begin
   Result := TJSONObject.Create;
   Result.AddPair(JSONKEY_VERSION, TJSONNumber.Create(JSON_SCHEMA_VERSION));
   FExternalLoggers.SaveJSON(Result);

   // "general" keeps what is genuinely general: which profile is active.
   // Whether to connect the radios at startup is the PROFILE's (issue 286);
   // the old general.autoConnect is read and dropped -- see LoadFromJSON.
   general := TJSONObject.Create;
   general.AddPair(JSONKEY_ACTIVEPROFILE, FActiveProfileName);
   general.AddPair('keepLegacyIni', TJSONBool.Create(FKeepLegacyIni));
   Result.AddPair(JSONKEY_GENERAL, general);

   // tciServer USED to be written into "general" above.  It is not written
   // there any more -- writing both would create two sources of truth for one
   // setting, and the next person to edit the file by hand would have no way
   // to know which one wins.  LoadFromJSON still READS the old key when the
   // new section is absent, which is what makes an existing file migrate
   // silently and correctly on its first save.
   tci := TJSONObject.Create;
   tci.AddPair('enabled',      TJSONBool.Create(FTCIServerEnabled));
   tci.AddPair('port',         TJSONNumber.Create(FTCIPort));
   tci.AddPair('bindAll',      TJSONBool.Create(FTCIBindAll));
   tci.AddPair('debug',        TJSONBool.Create(FTCIDebug));
   tci.AddPair('maxTxSeconds', TJSONNumber.Create(FTCIMaxTxSeconds));
   Result.AddPair(JSONKEY_TCI, tci);

   // Logging.  tci.debug is NOT duplicated here even though the Logging panel
   // shows it: it is one setting belonging to the TCI subsystem, and the panel
   // is a VIEW of it.  Writing it in both places would be the same
   // two-homes-for-one-setting mistake the tci migration just removed.
   logging := TJSONObject.Create;
   (* ONLY WHEN THERE IS AN OPINION. Writing '' would be harmless -- the
     reader treats it as absent -- but omitting it keeps a file an operator
     reads by hand from claiming a level nobody chose. *)
   if Trim(FLogLevelName) <> LOG_NO_OPINION then
      begin
      logging.AddPair('level', FLogLevelName);
      end;
   logging.AddPair('hamlibDebug',     TJSONBool.Create(FHamLibDebug));
   logging.AddPair('hamlibAsyncOnly', TJSONBool.Create(FHamLibAsyncOnly));
   logging.AddPair('hamlibTrace',     TJSONBool.Create(FHamLibTrace));
   logging.AddPair('telnetDebug',     TJSONBool.Create(FTelnetDebug));
   Result.AddPair(JSONKEY_LOGGING, logging);

   // Retired CFGCA rows.  An OBJECT keyed by command name, so the file reads as
   // what it is -- "MY SECTION": "WCF" -- and needs no schema beyond CFGCA.
   { COMMANDS, GROUPED. One flat list of 243 names is machine-correct and
     unreadable, and this file does get read by a human in practice (NY4I:
     "inevitably, I do check things in the json file").

     THE SECTION IS DERIVED, NOT DECLARED. Every stored setting already
     registers a dotted key -- 'appearance.ctrlj.showFrequencyInLog' -- so the
     first segment is a section name that already exists and is already
     maintained. Adding a section argument to 230 registrations would have been
     the same information typed twice, and the two copies would disagree.

     A command with no registered setting, or a key with no dot, goes to
     SECTION_OTHER rather than being dropped: this file is the store, and a
     value we cannot classify must still round-trip. }
   commands := TJSONObject.Create;
   sections := TStringList.Create;
   sectionMap := BuildSectionMap;
   try
      sections.Sorted := True;
      sections.Duplicates := dupIgnore;
      sections.OwnsObjects := False;

      { SORTED FOR OUTPUT ONLY. The live list cannot be Sorted -- Values[] then
        refuses to insert -- so the order the operator sees is made here, where
        it costs one copy and breaks nothing.

        This is the actual fix for "the json file changes the order depending
        upon what was saved last": unsorted, Values[] appends each new name at
        the end, so tr4w.json recorded the write history of ONE MACHINE and two
        operators with identical settings got different files. }
      ordered := TStringList.Create;
      ordered.Assign(FCommands);
      ordered.Sort;

      for i := 0 to ordered.Count - 1 do
         begin
         { Unclassified is NAMED, not blank: it must be obvious in the file
           that a command was not misfiled but never had a section. }
         sectionName := sectionMap.Values[ordered.Names[i]];
         if sectionName = '' then
            begin
            sectionName := SECTION_OTHER;
            end;
         { NESTED UNDER ITS PARENT WHERE PREFERENCES NESTS IT. Keyed by the full
           path so a child and a top-level section of the same name could not
           collide, and so the parent is created once however many children it
           has. }
         parentName := SectionParent(sectionName);
         if parentName <> '' then
            begin
            path := AnsiString(parentName + '/' + sectionName);
            end
         else
            begin
            path := AnsiString(sectionName);
            end;

         idx := sections.IndexOf(path);
         if idx < 0 then
            begin
            section := TJSONObject.Create;
            sections.AddObject(path, section);

            if parentName <> '' then
               begin
               { The parent may not have been reached yet -- sections are
                 created as their first command turns up, and a child's command
                 can sort before any of the parent's own. }
               idx := sections.IndexOf(AnsiString(parentName));
               if idx < 0 then
                  begin
                  parent := TJSONObject.Create;
                  sections.AddObject(AnsiString(parentName), parent);
                  end
               else
                  begin
                  parent := TJSONObject(sections.Objects[idx]);
                  end;
               parent.AddPair(sectionName, section);
               end;
            end
         else
            begin
            section := TJSONObject(sections.Objects[idx]);
            end;
         section.AddPair(ordered.Names[i], ordered.ValueFromIndex[i]);
         end;

      { Only the TOP-LEVEL entries go into `commands`; a child is already inside
        its parent and adding it again would hand the same object to two owners
        -- a double free on the way out. }
      for i := 0 to sections.Count - 1 do
         begin
         if Pos('/', sections[i]) = 0 then
            begin
            commands.AddPair(sections[i], TJSONObject(sections.Objects[i]));
            end;
         end;
   finally
      sections.Free;
      sectionMap.Free;
      ordered.Free;
   end;
   Result.AddPair(JSONKEY_COMMANDS, commands);

   // Rotators.  An ARRAY, like radios and keyers, so order is preserved and a
   // name is an ordinary value rather than something encoded in a key.
   rotators := TJSONArray.Create;
   for i := 0 to FRotators.Count - 1 do
      begin
      rot := TJSONObject.Create;
      rot.AddPair('id',          FRotators[i].Id);
      rot.AddPair(JSONKEY_NAME,  FRotators[i].Name);
      rot.AddPair('rotatorId',   FRotators[i].RotatorId);
      rot.AddPair('controlPort', FRotators[i].ControlPort);
      rot.AddPair('baudRate',    TJSONNumber.Create(FRotators[i].BaudRate));
      rot.AddPair('ipAddress',   FRotators[i].IPAddress);
      rot.AddPair('udpPort',     TJSONNumber.Create(FRotators[i].UDPPort));
      if FRotators[i].TCPPort <> 0 then
         begin
         rot.AddPair('tcpPort', TJSONNumber.Create(FRotators[i].TCPPort));
         end;
      rot.AddPair('bands',       FRotators[i].Bands);
      (* 'active' IS NOT WRITTEN (NY4I, 2026-12-07): what turns is RotatorIsLive.
        Written, a rotator whose antenna the operator removed would be handed a
        new all-bands antenna by the next load's MigrateRotatorBands. *)
      rot.AddPair('antennaIds',  FRotators[i].AntennaIds);
      rotators.AddElement(rot);
      end;
   Result.AddPair(JSONKEY_ROTATORS, rotators);

   antennas := TJSONArray.Create;
   for i := 0 to FAntennas.Count - 1 do
      begin
      rot := TJSONObject.Create;
      rot.AddPair('id',        FAntennas[i].Id);
      rot.AddPair(JSONKEY_NAME, FAntennas[i].Name);
      rot.AddPair('bands',     FAntennas[i].Bands);
      rot.AddPair('offset',    TJSONNumber.Create(FAntennas[i].OffsetDegrees));
      rot.AddPair('beamwidth', TJSONNumber.Create(FAntennas[i].BeamwidthDegrees));
      antennas.AddElement(rot);
      end;
   Result.AddPair(JSONKEY_ANTENNAS, antennas);

   // The band plan.  An OBJECT keyed by band spelling, not an array, because
   // there is exactly one entry per band and the band is the identity -- the
   // file reads as "160": { "cutoff": 1800 } and needs no schema to follow.
   //
   // A zero is OMITTED rather than written, so "not set" survives the round
   // trip: an absent value leaves that band alone on load, which is what an
   // empty cell in the editor has always meant.
   bandPlan := TJSONObject.Create;
   for i := 0 to FBandPlan.Count - 1 do
      begin
      bp := TJSONObject.Create;
      if FBandPlan[i].Cutoff <> 0 then
         begin
         bp.AddPair('cutoff', TJSONNumber.Create(FBandPlan[i].Cutoff));
         end;
      if FBandPlan[i].CW <> 0 then
         begin
         bp.AddPair('cw', TJSONNumber.Create(FBandPlan[i].CW));
         end;
      if FBandPlan[i].SSB <> 0 then
         begin
         bp.AddPair('ssb', TJSONNumber.Create(FBandPlan[i].SSB));
         end;
      bandPlan.AddPair(FBandPlan[i].Band, bp);
      end;
   Result.AddPair(JSONKEY_BANDPLAN, bandPlan);

   // Main-window colors.  Keyed by element name, and a color that is not set
   // is omitted rather than written empty -- so an element the operator never
   // touched keeps its compiled default rather than being forced to blank.
   colors := TJSONObject.Create;
   for i := 0 to FColors.Count - 1 do
      begin
      col := TJSONObject.Create;
      if FColors[i].Foreground <> '' then
         begin
         col.AddPair('fg', FColors[i].Foreground);
         end;
      if FColors[i].Background <> '' then
         begin
         col.AddPair('bg', FColors[i].Background);
         end;
      colors.AddPair(FColors[i].Element, col);
      end;
   Result.AddPair(JSONKEY_COLORS, colors);

   (* Clusters, and which one is active: by ID (issue 514), and by name beside
     it so that a person, and an older TR4W, can read the file. *)
   clusters := TJSONArray.Create;
   for i := 0 to FClusters.Count - 1 do
      begin
      clu := TJSONObject.Create;
      clu.AddPair('id',             FClusters[i].Id);
      clu.AddPair(JSONKEY_NAME,     FClusters[i].Name);
      clu.AddPair('server',         FClusters[i].Server);
      clu.AddPair('loginCall',      FClusters[i].LoginCall);
      AddProtectedPassword(clu, 'password',
                           FClusters[i].SecretName,
                           FClusters[i].Password);
      clu.AddPair('connectCommand', FClusters[i].ConnectCommand);
      clusters.AddElement(clu);
      end;
   Result.AddPair(JSONKEY_CLUSTERS, clusters);
   general.AddPair('activeCluster', ActiveClusterName);
   general.AddPair('activeClusterId', FActiveClusterId);
   (* activeRotatorId / activeRotator are NOT WRITTEN since 2026-12-07 -- see the
     rotator's 'active' above.  Still read, by an older file's migration. *)
   general.AddPair('latestConfigFile', FLatestConfigFile);
   general.AddPair('gridPromptShown', TJSONBool.Create(FGridPromptShown));
   general.AddPair('parkListOfferShown', TJSONBool.Create(FParkListOfferShown));

   // The export headers, each as its own object rather than inside `commands`:
   // these are not CFGCA commands and ApplyStoredCommands must not try to
   // apply them through CheckCommand, which would refuse every one.
   for s := Low(HEADER_SECTIONS) to High(HEADER_SECTIONS) do
      begin
      hdr := TJSONObject.Create;
      lst := Header(HEADER_SECTIONS[s].Section);
      for i := 0 to lst.Count - 1 do
         begin
         hdr.AddPair(lst.Names[i], lst.ValueFromIndex[i]);
         end;
      Result.AddPair(HEADER_SECTIONS[s].JSONKey, hdr);
      end;

   // Arrays, so ORDER is preserved and a name is an ordinary value.  The ini
   // form had to encode the name in the section header, which made a name
   // containing ']' or '=' a hazard and left ordering to whatever the ini
   // reader happened to return.
   radios := TJSONArray.Create;
   for i := 0 to FRadios.Count - 1 do
      begin
      (* A RADIO STILL WAITING FOR ITS SEED STAYS WITHOUT A RATE ON DISK.
        Something can save this store at startup before the one-time seed of
        the station's old FREQUENCY POLL RATE has run -- the Cabrillo header
        store and the external logger seed both save through this file -- and
        writing the default would make the radio look as though it had
        chosen 10, so the seed would pass it by and a station at 100 ms would
        silently become 10. Absent reads as the default, so nothing is lost by
        leaving it out; a rate the operator has set (anything but the
        default) is always written. *)
      radios.AddElement(RadioToJSON(FRadios[i],
         (FPollRateUnstated.IndexOf(FRadios[i].Id) < 0) or
         (FRadios[i].FrequencyPollRate <> FREQUENCY_POLL_RATE_DEFAULT)));
      end;
   Result.AddPair(JSONKEY_RADIOS, radios);

   profiles := TJSONArray.Create;
   for i := 0 to FProfiles.Count - 1 do
      begin
      profiles.AddElement(ProfileToJSON(FProfiles[i]));
      end;
   Result.AddPair(JSONKEY_PROFILES, profiles);
end;

procedure TRadioConfigStore.LoadFromJSON(const aRoot: TJSONObject);
var
   sharedId: string;
   j: integer;
   repaired: TDefinitionRepairs;
   arr: TJSONArray;
   obj: TJSONObject;
   general, tci, logging, commands: TJSONObject;
   bandPlan, bp, colors, col: TJSONObject;
   radioDef: TRadioDefinition;
   rotDef: TRotatorDefinition;
   antDef: TAntennaDefinition;
   cluDef: TClusterDefinition;
   profile: TStationProfile;
   v: TJSONValue;
   lst: TStringList;
   i, s, code: integer;
   rotatorTcpPort: word;
   err: string;
   sawActiveFlag: boolean;
begin
   Clear;
   sawActiveFlag := False;
   if aRoot = nil then
      begin
      Exit;
      end;

   FExternalLoggers.LoadJSON(aRoot);
   general := nil;
   v := aRoot.GetValue(JSONKEY_GENERAL);
   if (v <> nil) and (v is TJSONObject) then
      begin
      general := TJSONObject(v);
      end;
   FActiveProfileName    := JSONStr(general,  JSONKEY_ACTIVEPROFILE, '');
   (* general.autoConnect is NOT read: nothing ever acted on it, and its
     default False carried into a profile would stop that profile's radios
     connecting on upgrade. It stays a KNOWN key below, so an older file is
     not reported as holding an unknown setting; the next save drops it. *)
   FKeepLegacyIni       := JSONBool(general, 'keepLegacyIni', False);

   // TCI: the new section, falling back to the OLD general.tciServer key.
   //
   // The fallback is not politeness, it is the difference between a rename and
   // a silent reset.  Every existing file has general.tciServer and no "tci"
   // section; reading only the new location would default enabled to False and
   // turn the operator's TCI server OFF on upgrade -- with nothing to see, at
   // the exact moment they went looking for it.  That is the same
   // silently-defaulted-to-a-legal-zero trap this project keeps meeting.
   //
   // Reading the old key as the DEFAULT for the new one means both files
   // behave correctly and the first save writes the new shape, so the
   // migration completes itself with no version branch.
   tci := nil;
   v := aRoot.GetValue(JSONKEY_TCI);
   if (v <> nil) and (v is TJSONObject) then
      begin
      tci := TJSONObject(v);
      end;

   FTCIServerEnabled := JSONBool(tci, 'enabled',
                                 JSONBool(general, 'tciServer', False));
   FTCIPort          := JSONInt(tci,  'port',         TCI_PORT_USE_SERVER_DEFAULT);
   FTCIBindAll       := JSONBool(tci, 'bindAll',      TCI_DEFAULT_BINDALL);
   FTCIDebug         := JSONBool(tci, 'debug',        TCI_DEFAULT_DEBUG);
   FTCIMaxTxSeconds  := JSONInt(tci,  'maxTxSeconds', TCI_DEFAULT_MAX_TX_SECONDS);

   logging := nil;
   v := aRoot.GetValue(JSONKEY_LOGGING);
   if (v <> nil) and (v is TJSONObject) then
      begin
      logging := TJSONObject(v);
      end;

   // No fallback to an old JSON key here, unlike tci: these settings have never
   // been in this file.  They are arriving from tr4w.ini, and the ini rows stay
   // readable for one release, so an operator who has not opened Preferences
   // yet keeps the behaviour their ini describes.
   FHasLoggingSection := logging <> nil;
   FLogLevelName    := Trim(JSONStr(logging, 'level',       LOG_NO_OPINION));
   FHamLibDebug     := JSONBool(logging, 'hamlibDebug',     False);
   FHamLibAsyncOnly := JSONBool(logging, 'hamlibAsyncOnly', False);
   FHamLibTrace     := JSONBool(logging, 'hamlibTrace',     False);
   FTelnetDebug     := JSONBool(logging, 'telnetDebug',     False);

   (* WHAT DID THIS FILE CONTAIN THAT WE DO NOT UNDERSTAND?

     ASKED FOR THE FLAT SECTIONS ONLY -- general, logging and tci -- because
     those have a fixed vocabulary that SaveToJSON writes from a list. The
     structured sections (radios, profiles, keyers, rotators, clusters,
     bandPlan, colors, the Cabrillo headers) are collections whose keys are
     data, and `commands` holds CFGCA command names that CheckCommand already
     rejects by name.

     THE LISTS BELOW MUST MATCH SaveToJSON's AddPair CALLS. There is no
     reflection to derive one from the other, so they are kept in step by hand
     and a mismatch is self-announcing: a key the writer emits but this list
     omits is reported as unknown on the very next load.

     COLLECTED, NOT LOGGED. uRadioConfigApply reports these -- see UnknownKeys
     for why this unit has no logger. *)
   FUnknownKeys.Clear;

   CollectUnknownKeys('general', general,
      [JSONKEY_ACTIVEPROFILE, 'keepLegacyIni', 'activeCluster', 'activeClusterId',
       'activeRotatorId', 'activeRotator', 'latestConfigFile',
       'gridPromptShown', 'parkListOfferShown',
       (* NOT written by SaveToJSON since 2026-11-14 -- the setup wizard's
          once-only flag, withdrawn when the wizard became "offered until a
          callsign is stored".  A file written by the build that had it
          carries it; known so it is dropped quietly, not reported. *)
       'setupWizardShown',
       (* NOT written by SaveToJSON since issue 286 -- the retired
          station-wide "connect radios at startup", which an older file
          carries. Known so it is dropped quietly, not reported. *)
       'autoConnect',
       (* NOT written by SaveToJSON -- it is a LEGACY key still READ as a
          fallback for tci.enabled, so a file carrying one from an older
          build is understood, not unknown. *)
       'tciServer'], FUnknownKeys);

   CollectUnknownKeys('logging', logging,
      ['level', 'hamlibDebug', 'hamlibAsyncOnly', 'hamlibTrace',
       'telnetDebug'], FUnknownKeys);

   CollectUnknownKeys('tci', tci,
      ['enabled', 'port', 'bindAll', 'debug', 'maxTxSeconds'], FUnknownKeys);

   // Retired CFGCA rows.  Whatever is here is applied verbatim by the apply
   // layer through CheckCommand, so an unknown name simply fails there rather
   // than needing a check of its own.
   FClusters.Clear;
   FActiveClusterId := '';
   FLatestConfigFile  := JSONStr(general, 'latestConfigFile', '');
   FGridPromptShown   := JSONBool(general, 'gridPromptShown', False);
   FParkListOfferShown := JSONBool(general, 'parkListOfferShown', False);

   // Clear (above) has already emptied the headers.
   for s := Low(HEADER_SECTIONS) to High(HEADER_SECTIONS) do
      begin
      v := aRoot.GetValue(HEADER_SECTIONS[s].JSONKey);
      if (v <> nil) and (v is TJSONObject) then
         begin
         lst := Header(HEADER_SECTIONS[s].Section);
         for i := 0 to TJSONObject(v).Count - 1 do
            begin
            lst.Values[JSONPairName(TJSONObject(v), i)] :=
               JSONText(JSONPairValue(TJSONObject(v), i));
            end;
         end;
      end;
   v := aRoot.GetValue(JSONKEY_CLUSTERS);
   if (v <> nil) and (v is TJSONArray) then
      begin
      arr := TJSONArray(v);
      for i := 0 to arr.Count - 1 do
         begin
         if not (arr.Items[i] is TJSONObject) then
            begin
            Continue;
            end;
         obj := TJSONObject(arr.Items[i]);
         cluDef := TClusterDefinition.Create;
         (* A file written before issue 514 has no id: Create's new one stands. *)
         cluDef.Id             := JSONStr(obj, 'id',             cluDef.Id);
         cluDef.SecretName     := JSONStr(obj, 'passwordRef',    '');
         cluDef.Name           := JSONStr(obj, JSONKEY_NAME,     '');
         (* TWO CLUSTERS WITH ONE NAME, which Preferences used to let through:
           the second gets a name of its own. It used to be dropped here,
           without a word, by AddCluster's refusal. *)
         if IndexOfCluster(cluDef.Name) >= 0 then
            begin
            cluDef.Name := UniqueClusterName(cluDef.Name);
            end;
         cluDef.Server         := JSONStr(obj, 'server',         '');
         cluDef.LoginCall      := JSONStr(obj, 'loginCall',      '');
         cluDef.Password       := ReadProtectedPassword(obj, 'password');
         cluDef.ConnectCommand := JSONStr(obj, 'connectCommand', '');
         if not AddCluster(cluDef) then
            begin
            cluDef.Free;
            end;
         end;
      end;
   (* AFTER THE LIST, which is what either is looked up in. The name answers for
     an older file, or for an id that names nothing. *)
   FActiveClusterId := JSONStr(general, 'activeClusterId', '');
   if ActiveCluster = nil then
      begin
      SetActiveClusterName(JSONStr(general, 'activeCluster', ''));
      end;

   FColors.Clear;
   v := aRoot.GetValue(JSONKEY_COLORS);
   if (v <> nil) and (v is TJSONObject) then
      begin
      colors := TJSONObject(v);
      for i := 0 to colors.Count - 1 do
         begin
         if not (JSONPairValue(colors, i) is TJSONObject) then
            begin
            Continue;
            end;
         col := TJSONObject(JSONPairValue(colors, i));
         SetElementColors(JSONPairName(colors, i),
                          JSONStr(col, 'fg', ''),
                          JSONStr(col, 'bg', ''));
         end;
      end;

   FBandPlan.Clear;
   v := aRoot.GetValue(JSONKEY_BANDPLAN);
   if (v <> nil) and (v is TJSONObject) then
      begin
      bandPlan := TJSONObject(v);
      for i := 0 to bandPlan.Count - 1 do
         begin
         // JSONPairName/JSONPairValue rather than .Pairs[]: FPC's fpjson has
         // no Pairs property, and these helpers are what the commands section
         // above already uses to stay portable across both JSON units.
         if not (JSONPairValue(bandPlan, i) is TJSONObject) then
            begin
            Continue;
            end;
         bp := TJSONObject(JSONPairValue(bandPlan, i));
         // Through SetBandPlan rather than by construction, so the all-zero
         // rule lives in ONE place and a hand-edited file with three zeros in
         // it behaves the same as an absent entry.
         SetBandPlan(JSONPairName(bandPlan, i),
                     JSONInt(bp, 'cutoff', 0),
                     JSONInt(bp, 'cw',     0),
                     JSONInt(bp, 'ssb',    0));
         end;
      end;

   FRotators.Clear;
   v := aRoot.GetValue(JSONKEY_ROTATORS);
   if (v <> nil) and (v is TJSONArray) then
      begin
      arr := TJSONArray(v);
      for i := 0 to arr.Count - 1 do
         begin
         if not (arr.Items[i] is TJSONObject) then
            begin
            Continue;
            end;
         obj := TJSONObject(arr.Items[i]);
         rotDef := TRotatorDefinition.Create;
         rotDef.Id          := JSONStr(obj, 'id',           '');
         if rotDef.Id = '' then
            begin
            rotDef.Id := NewDefinitionId;   { the same minter; a GUID is a GUID }
            end;
         rotDef.Name        := JSONStr(obj, JSONKEY_NAME,  '');
         rotDef.RotatorId   := JSONStr(obj, 'rotatorId',   '');
         rotDef.ControlPort := JSONStr(obj, 'controlPort', '');
         rotDef.BaudRate    := JSONInt(obj, 'baudRate',    0);
         rotDef.IPAddress   := JSONStr(obj, 'ipAddress',   '');
         rotDef.UDPPort     := JSONInt(obj, 'udpPort',     0);
         rotDef.Bands       := JSONStr(obj, 'bands',       '');
         if obj.GetValue('active') <> nil then
            begin
            sawActiveFlag := True;
            end;
         rotDef.Active      := JSONBool(obj, 'active',     False);
         rotDef.AntennaIds  := JSONStr(obj, 'antennaIds',  '');
         v := obj.GetValue('tcpPort');
         if v is TJSONNumber then
            begin
            // Parse before narrowing so an out-of-range value cannot select a different port.
            ValChecked(JSONText(v), rotatorTcpPort, code);
            if code = 0 then
               begin
               rotDef.TCPPort := rotatorTcpPort;
               end;
            end;
         // AddRotator refuses a blank or duplicate name and does NOT free on
         // refusal, so the object has to be released here or a malformed file
         // leaks one per bad entry.
         if not AddRotator(rotDef) then
            begin
            rotDef.Free;
            end;
         end;
      end;

   FAntennas.Clear;
   v := aRoot.GetValue(JSONKEY_ANTENNAS);
   if (v <> nil) and (v is TJSONArray) then
      begin
      arr := TJSONArray(v);
      for i := 0 to arr.Count - 1 do
         begin
         if not (arr.Items[i] is TJSONObject) then
            begin
            Continue;
            end;
         obj := TJSONObject(arr.Items[i]);
         antDef := TAntennaDefinition.Create;
         if JSONStr(obj, 'id', '') <> '' then
            begin
            antDef.Id := JSONStr(obj, 'id', '');
            end;
         antDef.Name             := JSONStr(obj, JSONKEY_NAME,  '');
         antDef.Bands            := JSONStr(obj, 'bands',       '');
         antDef.OffsetDegrees    := JSONInt(obj, 'offset',      0);
         antDef.BeamwidthDegrees := JSONInt(obj, 'beamwidth',   0);
         if not AddAntenna(antDef) then
            begin
            antDef.Free;
            end;
         end;
      end;

   (* A FILE WRITTEN BEFORE ROTATORS HAD AN ACTIVE FLAG named one active
     rotator in `general`.  Carry that over once; a file that has the flags is
     left exactly as it says, even when none is active.  BEFORE the migration
     below, which reads the flags. *)
   if not sawActiveFlag then
      begin
      ActiveRotatorId := JSONStr(general, 'activeRotatorId', '');
      if ActiveRotatorCount = 0 then
         begin
         ActiveRotatorName := JSONStr(general, 'activeRotator', '');
         end;
      end;

   MigrateRotatorBands;

   FCommands.Clear;
   v := aRoot.GetValue(JSONKEY_COMMANDS);
   if (v <> nil) and (v is TJSONObject) then
      begin
      { BOTH SHAPES, and the value's TYPE says which -- an object is a section
        to descend into, a string is a command. No version flag: the file
        describes itself, and a store that refused the older shape would empty
        the operator's settings on first run for no gain. }
      commands := TJSONObject(v);
      { FLATTENED FIRST, then stored in ONE place. Two assignment sites would be
        two conversions to the list's AnsiString and two chances for them to
        drift; this also keeps the narrowing count where the flat reader left
        it. }
      lst := TStringList.Create;
      try
         TakeCommandTree(lst, commands);
         FCommands.Assign(lst);
      finally
         lst.Free;
      end;
      end;

   // Radios before profiles: a profile's radio references are only meaningful
   // once the radios exist, and Validate is easier to reason about that way.
   v := aRoot.GetValue(JSONKEY_RADIOS);
   if (v <> nil) and (v is TJSONArray) then
      begin
      arr := TJSONArray(v);
      for i := 0 to arr.Count - 1 do
         begin
         if not (arr.Items[i] is TJSONObject) then
            begin
            Continue;
            end;
         obj := TJSONObject(arr.Items[i]);

         radioDef := TRadioDefinition.Create;
         radioDef.Id                := JSONStr(obj,  'id',              '');
         if radioDef.Id = '' then
            begin
            { A store written before radios had ids.  Mint one now; the profile
              reader below resolves its by NAME in the same pass, so the two
              halves of the migration cannot disagree. }
            radioDef.Id := NewDefinitionId;
            end;
         radioDef.Name              := JSONStr(obj,  JSONKEY_NAME,      '');
         (* TWO RADIOS WITH ONE ID: Duplicate used to copy it.  The later one
           gets its own; the profile reader below moves a reference that names
           it. *)
         if FindRadioById(radioDef.Id) <> nil then
            begin
            sharedId := radioDef.Id;
            radioDef.Id := RepairedDefinitionId(sharedId, radioDef.Name);
            SetLength(repaired, Length(repaired) + 1);
            repaired[High(repaired)].OldId := sharedId;
            repaired[High(repaired)].Name := radioDef.Name;
            repaired[High(repaired)].NewId := radioDef.Id;
            end;
         radioDef.RegistryId        := JSONStr(obj,  'registryId',      '');
         radioDef.Transport         := StrToTransport(
                                       JSONStr(obj,  'transport',       TRANSPORTNAME[rtSerial]));

         radioDef.ControlPort       := JSONStr(obj,  'controlPort',     PORT_NONE);
         radioDef.BaudRate          := JSONInt(obj,  'baudRate',        0);
         radioDef.SerialFormat      := JSONStr(obj,  'serialFormat',    '');
         radioDef.CatRTS            := JSONStr(obj,  'catRTS',          '');
         radioDef.CatDTR            := JSONStr(obj,  'catDTR',          '');

         radioDef.IPAddress         := JSONStr(obj,  'ipAddress',       '');
         radioDef.TCPPort           := JSONInt(obj,  'tcpPort',         0);
         radioDef.NetworkUsername   := JSONStr(obj,  'networkUsername', '');
         radioDef.NetworkPassword   := ReadProtectedPassword(obj, 'networkPassword');

         radioDef.KeyerOutputPort   := JSONStr(obj,  'keyerOutputPort', PORT_NONE);
         radioDef.KeyerRTS          := JSONStr(obj,  'keyerRTS',        '');
         radioDef.KeyerDTR          := JSONStr(obj,  'keyerDTR',        '');
         radioDef.KeyerStopBits     := JSONInt(obj,  'keyerStopBits',   0);
         radioDef.KeyerInvert       := JSONBool(obj, 'keyerInvert',     False);

         radioDef.CWByCAT           := JSONBool(obj, 'cwByCAT',         False);
         radioDef.CWSpeedSync       := JSONBool(obj, 'cwSpeedSync',     False);

         radioDef.UseHamLib         := JSONBool(obj, 'useHamLib',       False);
         radioDef.HamLibID          := JSONInt(obj,  'hamLibID',        0);
         radioDef.ReceiverAddress   := JSONInt(obj,  'receiverAddress', 0);
         radioDef.IcomDataModeID    := JSONInt(obj,  'icomDataModeID',  0);
         radioDef.IcomFilterByte    := JSONInt(obj,  'icomFilterByte',  0);
         radioDef.WideCWFilter      := JSONBool(obj, 'wideCWFilter',    False);
         radioDef.FT1000MPCWReverse := JSONBool(obj, 'ft1000mpCWReverse', False);
         radioDef.FrequencyAdder    := JSONInt(obj,  'frequencyAdder',  0);
         radioDef.StartupCommand    := JSONStr(obj,  'startupCommand',  '');
         radioDef.PollingEnable     := JSONBool(obj, 'pollingEnable',   True);
         radioDef.AutoInfoLevel     := JSONInt(obj,  'autoInfoLevel',  AUTOINFO_RADIO_DEFAULT);
         (* ABSENT IS NOT THE SAME AS THE DEFAULT, for one release at least: a
           file written before issue 235 step 3 has no member here, and the
           station's former rate belongs on it. The default stands until
           SeedUnstatedFrequencyPollRates is told what that rate was. A
           hand-edited value out of range is clamped, as the old subrange
           clamped the global. *)
         if obj.GetValue('frequencyPollRate') = nil then
            begin
            radioDef.FrequencyPollRate := FREQUENCY_POLL_RATE_DEFAULT;
            FPollRateUnstated.Add(radioDef.Id);
            end
         else
            begin
            radioDef.FrequencyPollRate := ClampFrequencyPollRate(
               JSONInt(obj, 'frequencyPollRate', FREQUENCY_POLL_RATE_DEFAULT));
            end;

         // A blank or duplicate name cannot come from SaveToJSON, but it can
         // come from a hand-edited file.  Drop that entry rather than raise
         // while loading settings.
         if not AddRadio(radioDef, err) then
            begin
            radioDef.Free;
            end;
         end;
      end;

   v := aRoot.GetValue(JSONKEY_PROFILES);
   if (v <> nil) and (v is TJSONArray) then
      begin
      arr := TJSONArray(v);
      for i := 0 to arr.Count - 1 do
         begin
         if not (arr.Items[i] is TJSONObject) then
            begin
            Continue;
            end;
         obj := TJSONObject(arr.Items[i]);

         profile := TStationProfile.Create;
         profile.Name              := JSONStr(obj, JSONKEY_NAME,        '');
         profile.Radio1Name        := JSONStr(obj, 'radio1',            '');
         profile.Radio2Name        := JSONStr(obj, 'radio2',            '');
         profile.Radio1Id          := JSONStr(obj, 'radio1Id',          '');
         profile.Radio2Id          := JSONStr(obj, 'radio2Id',          '');
         profile.CWOutput1Id       := JSONStr(obj, 'cwOutput1Id',       '');
         profile.CWOutput2Id       := JSONStr(obj, 'cwOutput2Id',       '');

         { MIGRATION, once, for a file written before profiles carried ids: the
           name still says which radio was meant, and the radios were read
           above, so resolve it now. A name that matches nothing leaves the id
           empty and Validate reports it, which is the same outcome as before
           and better than inventing a reference. }
         if (profile.Radio1Id = '') and (Trim(profile.Radio1Name) <> '') then
            begin
            radioDef := FindRadio(profile.Radio1Name);
            if radioDef <> nil then
               begin
               profile.Radio1Id := radioDef.Id;
               end;
            end;
         if (profile.Radio2Id = '') and (Trim(profile.Radio2Name) <> '') then
            begin
            radioDef := FindRadio(profile.Radio2Name);
            if radioDef <> nil then
               begin
               profile.Radio2Id := radioDef.Id;
               end;
            end;
         for j := 0 to High(repaired) do
            begin
            if (profile.Radio1Id = repaired[j].OldId) and
               UnicodeSameText(profile.Radio1Name, repaired[j].Name) then
               begin
               profile.Radio1Id := repaired[j].NewId;
               end;
            if (profile.Radio2Id = repaired[j].OldId) and
               UnicodeSameText(profile.Radio2Name, repaired[j].Name) then
               begin
               profile.Radio2Id := repaired[j].NewId;
               end;
            end;
         profile.DefaultActiveSlot := JSONInt(obj, 'defaultActiveSlot', 1);
         profile.CWOutput1         := JSONStr(obj, 'cwOutput1',         '');
         profile.CWOutput2         := JSONStr(obj, 'cwOutput2',         '');

         (* A FILE WRITTEN BEFORE THESE KEYS EXISTED has none, and False would
           silently turn off a sync the radio definition still says is on.  Seed
           from the slot's radio exactly as SeedFromLegacyIni does; a key that
           IS present is the operator's word. *)
         radioDef := FindRadioById(profile.Radio1Id);
         if obj.GetValue('speedSync1') <> nil then
            begin
            profile.SpeedSync1 := JSONBool(obj, 'speedSync1', False);
            end
         else if radioDef <> nil then
            begin
            profile.SpeedSync1 := radioDef.CWSpeedSync;
            end;
         radioDef := FindRadioById(profile.Radio2Id);
         if obj.GetValue('speedSync2') <> nil then
            begin
            profile.SpeedSync2 := JSONBool(obj, 'speedSync2', False);
            end
         else if radioDef <> nil then
            begin
            profile.SpeedSync2 := radioDef.CWSpeedSync;
            end;
         if obj.GetValue(JSONKEY_TWORADIOMODE) <> nil then
            begin
            profile.TwoRadioMode := JSONBool(obj, JSONKEY_TWORADIOMODE, False);
            end;
         (* ABSENT MEANS TRUE, NOT FALSE: a file written before issue 286 has
           no key, and every start before it connected the active profile's
           radios. The old station-wide general.autoConnect is deliberately
           NOT carried over -- nothing ever read it, and its default False
           would turn radios off on upgrade for nearly every station. *)
         profile.ConnectAtStartup := JSONBool(obj, 'connectAtStartup', True);

         if not AddProfile(profile, err) then
            begin
            profile.Free;
            end;
         end;
      end;
end;

function TRadioConfigStore.LoadFromFile(const aFileName: string; out aError: string): boolean;
var
   text: string;
   root: TJSONValue;
begin
   Result  := False;
   aError  := '';

   if not FileExists(aFileName) then
      begin
      aError := 'not found: ' + aFileName;
      Exit;
      end;

   try
      // TEncoding.UTF8 explicitly: JSON is UTF-8 by definition (RFC 8259), and
      // letting this default to the machine's ANSI codepage would mangle a
      // non-ASCII radio name differently on different machines -- the same
      // class of bug the lang files hit.
      text := ReadAllTextUTF8(aFileName);
   except
      on E: Exception do
         begin
         aError := 'unreadable: ' + E.Message;
         Exit;
         end;
   end;

   root := TJSONObject.ParseJSONValue(text);
   if root = nil then
      begin
      // Malformed.  Report it and leave the store EMPTY rather than
      // half-loaded: a corrupt settings file must not stop TR4W starting, and
      // a partial library is harder to diagnose than an obviously empty one.
      aError := 'not valid JSON: ' + aFileName;
      Exit;
      end;

   try
      if not (root is TJSONObject) then
         begin
         aError := 'root is not a JSON object: ' + aFileName;
         Exit;
         end;
      LoadFromJSON(TJSONObject(root));
      Result := True;
   finally
      root.Free;
   end;
end;

procedure TRadioConfigStore.SaveToFile(const aFileName: string);
var
   root: TJSONObject;
   dir: string;
begin
   dir := ExtractFilePath(aFileName);
   if (dir <> '') and (not DirectoryExists(dir)) then
      begin
      ForceDirectories(dir);
      end;

   root := SaveToJSON;
   try
      // Format, not ToJSON: this file is meant to be readable and hand-editable
      // -- that is the reason for moving off the ini in the first place.
      //
      // WriteAllBytes over GetBytes, NOT WriteAllText: WriteAllText emits the
      // encoding's preamble, which for TEncoding.UTF8 is a BOM -- and a JSON
      // text must not start with one (RFC 8259).  Our own reader tolerates it,
      // but Python's json.load rejects the file outright, and so will jq and
      // anything else the operator or a future cross-platform reader points at
      // it.  Found by opening the file we had just written (2026-08-06).
      //
      // Note this is the OPPOSITE of the rule for src\lang\*.pas, which must
      // KEEP their BOM.  Same three bytes, opposite requirement, and neither
      // produces a diagnostic when it is wrong.
      WriteAllTextUTF8(aFileName, root.Format(2));
   finally
      root.Free;
   end;
end;

procedure TRadioConfigStore.LoadFrom(const aIni: TCustomIniFile);
var
   sections: TStringList;
   i: integer;
   section: string;
begin
   Clear;

   sections := TStringList.Create;
   try
      aIni.ReadSections(sections);

      // Radios first: a profile's references are only meaningful once the
      // radios exist, and Validate is easier to reason about in that order.
      for i := 0 to sections.Count - 1 do
         begin
         section := sections[i];
         if StartsText(RADIOSECTION_PREFIX, section) then
            begin
            LoadRadio(aIni, section, Copy(section, Length(RADIOSECTION_PREFIX) + 1, MaxInt));
            end;
         end;

      for i := 0 to sections.Count - 1 do
         begin
         section := sections[i];
         if StartsText(PROFILESECTION_PREFIX, section) then
            begin
            LoadProfile(aIni, section, Copy(section, Length(PROFILESECTION_PREFIX) + 1, MaxInt));
            end;
         end;
   finally
      sections.Free;
   end;

   FActiveProfileName    := aIni.ReadString(GENERALSECTION, 'ActiveProfile', '');
   // [General] AutoConnect is not read, for the reason given in LoadFromJSON.

   // The legacy ini store, which JSON replaced.  It is a READ path for old
   // files, so it keeps the flat [General] TCIServer key it was written with
   // and does NOT grow the new settings -- adding them here would mean
   // maintaining the new shape in a format that is on its way out.  A file
   // loaded through here gets the defaults for the rest and writes the full
   // tci section on its first JSON save.
   FTCIServerEnabled     := aIni.ReadBool(GENERALSECTION,   'TCIServer',     False);
end;

procedure TRadioConfigStore.SaveTo(const aIni: TCustomIniFile);
var
   sections: TStringList;
   i: integer;
   section: string;
begin
   // Erase the old radio/profile sections first.  Without this, deleting a
   // radio in the UI would leave its section behind and the next load would
   // resurrect it -- the classic ini-writer bug.  [General] is rewritten in
   // place, and any OTHER section is left alone on principle.
   sections := TStringList.Create;
   try
      aIni.ReadSections(sections);
      for i := 0 to sections.Count - 1 do
         begin
         section := sections[i];
         if StartsText(RADIOSECTION_PREFIX, section) or
            StartsText(PROFILESECTION_PREFIX, section) then
            begin
            aIni.EraseSection(section);
            end;
         end;
   finally
      sections.Free;
   end;

   aIni.WriteInteger(GENERALSECTION, 'Version',       RADIOCONFIG_SCHEMA_VERSION);
   aIni.WriteString(GENERALSECTION,  'ActiveProfile', FActiveProfileName);
   aIni.WriteBool(GENERALSECTION,    'TCIServer',     FTCIServerEnabled);

   for i := 0 to FRadios.Count - 1 do
      begin
      SaveRadio(aIni, FRadios[i]);
      end;

   for i := 0 to FProfiles.Count - 1 do
      begin
      SaveProfile(aIni, FProfiles[i]);
      end;

   aIni.UpdateFile;
end;

{ ------------------------------------------------------------- first run --- }

// The legacy slot keys, spelled the way CFGCA spells them.  Kept local: the
// apply layer has its own, authoritative table, and duplicating the strings
// here rather than sharing them keeps this unit dependency-free.  These are
// only ever READ.
const
   LEGACYSECTION = 'Radio';
   SLOTWORD: array[1..2] of string = ('ONE', 'TWO');

function LegacyKey(const aSlot: integer; const aSuffix: string): string;
begin
   Result := 'RADIO ' + SLOTWORD[aSlot] + ' ' + aSuffix;
end;

class function TRadioConfigStore.LegacyIniHasRadios(const aIni: TCustomIniFile): boolean;
var
   slot: integer;
   radioType, factoryId: string;
begin
   Result := False;
   for slot := 1 to 2 do
      begin
      radioType := Trim(aIni.ReadString(LEGACYSECTION, LegacyKey(slot, 'TYPE'), ''));
      factoryId := Trim(aIni.ReadString(LEGACYSECTION, LegacyKey(slot, 'FACTORY ID'), ''));
      // A factory (string-id) radio writes TYPE=NONE and puts the real
      // identity in FACTORY ID, so TYPE alone is not the test.
      if (factoryId <> '') or
         ((radioType <> '') and not SameText(radioType, 'NONE')) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

(* THE INVERT FLAG, TAKEN BACK OUT OF THE PORT NAME.

  An operator with an inverted keying interface wrote

     KEYER RADIO ONE OUTPUT PORT = SERIAL 3 INVERT

  and a crA hook read the flag with StringHas(CMD, 'INVERT') while the row
  wrote the port. Two facts in one value, and the port half stopped parsing
  the moment a port became an OS name.

  SPLIT ON A WHOLE WORD, not a substring. StringHas would have matched a
  device name that merely CONTAINED the letters -- unlikely for 'SERIAL 3',
  perfectly possible for a udev alias -- and this now runs against names an
  operator can invent.

  The pair lives here because this is the only reader of the old spelling:
  once the store holds KeyerInvert, nothing parses the token again. *)
(* ONE WALK, BOTH ANSWERS.  Written first as a Contains and a Strip, which is
  two scans of one value that are free to disagree about where the word is --
  the duplication rule, and it matters here because the two results have to
  describe the SAME parse.

  NOT SplitString.  This unit's `string` is AnsiString and the RTL's returns
  UnicodeString elements, so the tidy version cost four narrowing conversions
  that the ratchet correctly refused. *)
procedure SplitInvertToken(const aValue: string;
                           out aPort: string; out aInvert: boolean);
var
   rest, token: string;
   p: integer;
begin
   aPort   := '';
   aInvert := False;

   rest := Trim(aValue);
   while rest <> '' do
      begin
      p := Pos(' ', rest);
      if p = 0 then
         begin
         token := rest;
         rest  := '';
         end
      else
         begin
         token := Copy(rest, 1, p - 1);
         rest  := Trim(Copy(rest, p + 1, MaxInt));
         end;

      (* UpperCase, NOT SameText: token is an AnsiString and SameText takes
        UnicodeString here, so the comparison narrows and the ratchet counts
        it. The tree spells it this way elsewhere for the same reason. *)
      if UpperCase(token) = 'INVERT' then
         begin
         aInvert := True;
         end
      else if token <> '' then
         begin
         if aPort <> '' then
            begin
            aPort := aPort + ' ';
            end;
         aPort := aPort + token;
         end;
      end;
end;

procedure TRadioConfigStore.SeedFromLegacyIni(const aIni: TCustomIniFile);
var
   slot: integer;
   radioDef: TRadioDefinition;
   prof: TStationProfile;
   radioType, factoryId, controlPort, ipAddress, err: string;
   legacyKeyer, keyerPortText: string;

   function ReadStr(const aSuffix: string): string;
   begin
      Result := Trim(aIni.ReadString(LEGACYSECTION, LegacyKey(slot, aSuffix), ''));
   end;

   function ReadInt(const aSuffix: string; const aDefault: integer): integer;
   begin
      Result := StrToIntDef(ReadStr(aSuffix), aDefault);
   end;

   function ReadBool(const aSuffix: string): boolean;
   begin
      // CFGCA's boolean vocabulary is TRUE/FALSE; anything else is False.
      Result := SameText(ReadStr(aSuffix), 'TRUE');
   end;

begin
   prof := TStationProfile.Create;
   prof.Name := DEFAULTPROFILENAME;

   for slot := 1 to 2 do
      begin
      radioType := ReadStr('TYPE');
      factoryId := ReadStr('FACTORY ID');

      if (factoryId = '') and
         ((radioType = '') or SameText(radioType, 'NONE')) then
         begin
         // Slot not configured -- skip it rather than seed an empty radio.
         Continue;
         end;

      radioDef := TRadioDefinition.Create;

      // The registry id IS the factory id when there is one; otherwise the
      // legacy enum name doubles as the id.  Which of the two the apply layer
      // writes back (TYPE vs FACTORY ID) is its decision, not the store's.
      if factoryId <> '' then
         begin
         radioDef.RegistryId := factoryId;
         end
      else
         begin
         radioDef.RegistryId := radioType;
         end;

      // Prefer the operator's own name for the slot; fall back to the id, and
      // dedupe, because both slots may hold the same model.
      radioDef.Name := ReadStr('NAME');
      if radioDef.Name = '' then
         begin
         radioDef.Name := radioDef.RegistryId;
         end;
      radioDef.Name := UniqueRadioName(radioDef.Name);

      controlPort := ReadStr('CONTROL PORT');
      ipAddress   := ReadStr('IP ADDRESS');
      if controlPort = '' then
         begin
         controlPort := PORT_NONE;
         end;

      // Transport is not stored in the legacy ini -- it is INFERRED from the
      // control port.  TWO spellings mean network and both must be honoured:
      //
      //   'TCP/IP' (PORT_NETWORK) -- what the program writes TODAY.  This is
      //       the authoritative marker.  RenderRadioKeys emits it for every
      //       network radio.
      //
      //   'NONE' + an IP address -- the OLD convention, still sitting in every
      //       ini written before that changed.  Kept as a fallback so an
      //       existing config still migrates.
      //
      // ONLY THE SECOND WAS TESTED, WHICH IS HOW THIS SURVIVED.  The writer was
      // corrected on the bench (NY4I, 2026-08-05) to emit 'TCP/IP', because
      // writing 'NONE' to avoid opening a COM port also withdrew "use the
      // network" and the factory refused to build a driver -- see the note in
      // uRadioConfigLegacyMap.  The reader was never moved with it, so a
      // correctly-configured network radio round-tripped into a SERIAL
      // definition with its IP and TCP port still attached: the editor then
      // opened it on the Serial tab, found no matching port, and saved
      // CONTROL PORT=NONE over it.  Observed on NY4I's own K4.
      //
      // This matters more, not less, as radio settings move to csJSON: seeding
      // then runs ONCE per operator and the JSON becomes authoritative, so a
      // mis-inference here stops being a re-runnable bug and becomes permanent.
      if SameText(controlPort, PORT_NETWORK) or
         (SameText(controlPort, PORT_NONE) and (ipAddress <> '')) then
         begin
         radioDef.Transport := rtNetwork;
         end
      else
         begin
         radioDef.Transport := rtSerial;
         end;

      radioDef.ControlPort       := controlPort;
      radioDef.BaudRate          := ReadInt('BAUD RATE', 0);
      radioDef.SerialFormat      := ReadStr('SERIAL FORMAT');
      radioDef.CatRTS            := ReadStr('CAT RTS');
      radioDef.CatDTR            := ReadStr('CAT DTR');

      radioDef.IPAddress         := ipAddress;
      radioDef.TCPPort           := ReadInt('TCP PORT', 0);
      radioDef.NetworkUsername   := ReadStr('NETWORK USERNAME');
      radioDef.NetworkPassword   := ReadStr('NETWORK PASSWORD');
      // Issue #904 left the older ICOM-prefixed spellings in circulation; an
      // ini written before that change still uses them.
      if radioDef.NetworkUsername = '' then
         begin
         radioDef.NetworkUsername := ReadStr('ICOM NETWORK USERNAME');
         end;
      if radioDef.NetworkPassword = '' then
         begin
         radioDef.NetworkPassword := ReadStr('ICOM NETWORK PASSWORD');
         end;

      (* The keyer output port key is spelled the other way round: KEYER RADIO
        ONE OUTPUT PORT, not RADIO ONE KEYER OUTPUT PORT.

        AND IT CARRIES TWO FACTS, which is what this splits. An operator with
        an inverted keying interface wrote 'SERIAL 3 INVERT', and the whole
        string was stored as the port -- so the flag rode inside a port name
        and the port itself was unparseable. The word comes out here, once, on
        the one read that sees the old file. *)
      legacyKeyer := Trim(aIni.ReadString(LEGACYSECTION,
                          'KEYER RADIO ' + SLOTWORD[slot] + ' OUTPUT PORT', ''));

      (* SEPARATE VARIABLES.  Passing legacyKeyer as both the value and the
        out parameter cleared it before it was read -- out is assigned on
        entry -- so every legacy keyer port came back as NONE. *)
      SplitInvertToken(legacyKeyer, keyerPortText, radioDef.KeyerInvert);
      legacyKeyer := keyerPortText;

      radioDef.KeyerOutputPort := legacyKeyer;
      if radioDef.KeyerOutputPort = '' then
         begin
         radioDef.KeyerOutputPort := PORT_NONE;
         end;
      radioDef.KeyerRTS          := ReadStr('KEYER RTS');
      radioDef.KeyerDTR          := ReadStr('KEYER DTR');
      radioDef.KeyerStopBits     := ReadInt('KEYER STOP BITS', 0);

      radioDef.CWByCAT           := ReadBool('CW BY CAT');
      radioDef.CWSpeedSync       := ReadBool('CW SPEED SYNC');

      radioDef.UseHamLib         := ReadBool('USE HAMLIB');
      radioDef.HamLibID          := ReadInt('HAMLIB ID', 0);
      radioDef.ReceiverAddress   := ReadInt('RECEIVER ADDRESS', 0);
      radioDef.IcomDataModeID    := ReadInt('ICOM DATA MODE ID', 0);
      radioDef.IcomFilterByte    := ReadInt('ICOM FILTER BYTE', 0);
      radioDef.WideCWFilter      := ReadBool('WIDE CW FILTER');
      radioDef.FT1000MPCWReverse := ReadBool('FT1000MP CW REVERSE');
      radioDef.FrequencyAdder    := ReadInt('FREQUENCY ADDER', 0);
      (* NOT A SLOT KEY: in the old file the rate was one station-wide command
        in [COMMANDS], and each radio seeded from that file inherits it. *)
      radioDef.FrequencyPollRate := ResolveFormerFrequencyPollRate(0,
         aIni.ReadString('COMMANDS', FREQUENCY_POLL_RATE_COMMAND, ''));
      radioDef.StartupCommand    := ReadStr('STARTUP COMMAND');

      // POLL RADIO ONE, again spelled the other way round.  Absent means on,
      // which is what the legacy default is.
      radioDef.PollingEnable     := not SameText(
         Trim(aIni.ReadString(LEGACYSECTION, 'POLL RADIO ' + SLOTWORD[slot], 'TRUE')), 'FALSE');

      if not AddRadio(radioDef, err) then
         begin
         radioDef.Free;
         Continue;
         end;

      if slot = 1 then
         begin
         prof.Radio1Id   := radioDef.Id;
         prof.Radio1Name := radioDef.Name;
         if radioDef.CWByCAT then
            begin
            prof.CWOutput1 := CWOUTPUT_CAT;
            end
         else
            begin
            prof.CWOutput1 := radioDef.KeyerOutputPort;
            end;
         prof.SpeedSync1 := radioDef.CWSpeedSync;
         end
      else
         begin
         prof.Radio2Id   := radioDef.Id;
         prof.Radio2Name := radioDef.Name;
         if radioDef.CWByCAT then
            begin
            prof.CWOutput2 := CWOUTPUT_CAT;
            end
         else
            begin
            prof.CWOutput2 := radioDef.KeyerOutputPort;
            end;
         prof.SpeedSync2 := radioDef.CWSpeedSync;
         end;
      end;

   (* TWO RADIO MODE IS NOT STATED HERE (issue 538): two configured radios used
     to tick the box, and two radios is not what two radio mode says. The
     station's own TWO RADIO MODE is what this profile is given. *)

   if (prof.Radio1Name = '') and (prof.Radio2Name = '') then
      begin
      // Nothing was configured -- no radios, and no profile pointing at none.
      prof.Free;
      Exit;
      end;

   if AddProfile(prof, err) then
      begin
      FActiveProfileName := prof.Name;
      end
   else
      begin
      prof.Free;
      end;
end;

function TRadioConfigStore.LegacyIniHoldsUnmigratedRadios(const aIni: TCustomIniFile): boolean;
begin
   Result := (RadioCount = 0) and LegacyIniHasRadios(aIni);
end;

function TRadioConfigStore.SeedFromLegacyIniIfEmpty(const aIni: TCustomIniFile): integer;
begin
   Result := 0;
   if not LegacyIniHoldsUnmigratedRadios(aIni) then
      begin
      Exit;
      end;
   SeedFromLegacyIni(aIni);
   Result := RadioCount;
end;

function IsThisMachineAddress(const aAddress: string): boolean;
var
   addr: string;
begin
   addr := LowerCase(Trim(aAddress));
   Result := (addr = '')          or
             (addr = 'localhost') or
             (addr = '::1')       or
             (addr = '[::1]')     or
             (Copy(addr, 1, 4) = '127.');
end;

function TCIRadioUsingServerPort(const aStore: TRadioConfigStore;
                                 const aServerPort: integer;
                                 aDefaultPortOf: TTCIServerPortOf): string;
var
   i: integer;
   radio: TRadioDefinition;
   radioPort: integer;
   defaultPort: integer;
begin
   Result := '';
   for i := 0 to aStore.RadioCount - 1 do
      begin
      radio := aStore.Radio(i);
      defaultPort := aDefaultPortOf(radio.RegistryId);
      if (defaultPort > 0) and IsThisMachineAddress(radio.IPAddress) then
         begin
         radioPort := radio.TCPPort;
         if radioPort <= 0 then
            begin
            radioPort := defaultPort;
            end;

         if radioPort = aServerPort then
            begin
            Result := radio.Name;
            Exit;
            end;
         end;
      end;
end;

function SavedRadiosAtAddress(const aStore: TRadioConfigStore;
                              const aAddress: string;
                              aTypeNameOf: TRadioTypeNameOf): string;
var
   i: integer;
   radio: TRadioDefinition;
begin
   Result := '';
   if Trim(aAddress) = '' then
      begin
      Exit;
      end;

   for i := 0 to aStore.RadioCount - 1 do
      begin
      radio := aStore.Radio(i);
      (* A radio saved as serial may still hold an old address. *)
      if (radio.Transport = rtNetwork) and
         UnicodeSameText(Trim(radio.IPAddress), Trim(aAddress)) then
         begin
         if Result <> '' then
            begin
            Result := Result + '; ';
            end;
         Result := Result + radio.Name + ', ' + aTypeNameOf(radio.RegistryId);
         end;
      end;
end;

function RadioConnectionProblemOf(const aTransport: TRadioTransport;
                                  const aAddress: string;
                                  const aPort: integer;
                                  const aModelKnown: boolean;
                                  const aOffersSerial: boolean;
                                  const aOffersNetwork: boolean;
                                  const aModelDefaultPort: integer;
                                  const aDrivenThroughHamLib: boolean): TRadioConnectionProblem;
begin
   Result := rcpNone;

   (* THE CONNECTION TYPE FIRST: on the wrong one, an address or port would
     not help, and the FT-857 of issue 437 should be told to choose serial,
     not to type an address it does not have. *)
   if aModelKnown and (not aDrivenThroughHamLib) then
      begin
      if ((aTransport = rtSerial)  and (not aOffersSerial)) or
         ((aTransport = rtNetwork) and (not aOffersNetwork)) then
         begin
         Result := rcpLinkNotOffered;
         Exit;
         end;
      end;

   if aTransport <> rtNetwork then
      begin
      Exit;
      end;

   (* A blank address is no default: the native drivers refuse it at connect
     ("[TCI] no address configured") and HamLib is handed it as written. *)
   if Trim(aAddress) = '' then
      begin
      Result := rcpNoAddress;
      Exit;
      end;

   if aModelKnown and (aPort <= 0) and (aModelDefaultPort <= 0) then
      begin
      Result := rcpNoPort;
      end;
end;

function RadioConnectionName(const aTransport: TRadioTransport): string;
begin
   if aTransport = rtNetwork then
      begin
      Result := SRadioConnectionNetwork;
      end
   else
      begin
      Result := SRadioConnectionSerial;
      end;
end;

function RadioConnectionProblemText(const aProblem: TRadioConnectionProblem;
                                    const aRadioName: string;
                                    const aModelName: string;
                                    const aTransport: TRadioTransport): string;
var
   other: TRadioTransport;
begin
   if aTransport = rtNetwork then
      begin
      other := rtSerial;
      end
   else
      begin
      other := rtNetwork;
      end;

   case aProblem of
      rcpNoAddress:
         begin
         Result := UnicodeFormat(SRadioConnNoAddress, [aRadioName]);
         end;
      rcpNoPort:
         begin
         Result := UnicodeFormat(SRadioConnNoPort, [aRadioName, aModelName]);
         end;
      rcpLinkNotOffered:
         begin
         Result := UnicodeFormat(SRadioConnLinkNotOffered,
                                 [aRadioName, RadioConnectionName(aTransport),
                                  aModelName, RadioConnectionName(other)]);
         end;
   else
      begin
      Result := '';
      end;
   end;
end;

end.
