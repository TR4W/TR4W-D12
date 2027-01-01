(*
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
 *)
unit uSettingsModel;
{$I tr4w.inc}

(*
  TR4W'S SETTINGS, AS AN FPC APPLICATION WOULD WRITE THEM.

  ------------------------------------------------------------------------
  WHY THIS SHAPE
  ------------------------------------------------------------------------

  NY4I's standing rule is "what would we do if we were doing this from scratch
  in an FPC app", and he applied it to the settings work on 2026-09-10.  The
  answer is not a table of pointers, and it is not a registry of getter and
  setter method pointers either.  It is this:

      published property Port: integer read FPort write FPort;

  THE PROPERTY NAME IS THE KEY.  THE PROPERTY TYPE IS THE TYPE.  There is
  nothing else to declare, because the compiler already emits both as RTTI and
  fpjsonrtti already reads them.  Everything CFGCA carries per row --
  crAddress, crType, crKind, crMin, crMax -- is a restatement of something the
  compiler knows.

  A CLASS, NOT A RECORD, AND THAT IS LOAD-BEARING RATHER THAN STYLISTIC.
  Config in uConfigValues is a record for one reason: CFGCA stores the ADDRESS
  of each setting and writes through it, and @Config.Field works only because a
  record field's offset is known at link time.  A record has no published
  properties and no RTTI, so it cannot be streamed this way at all.  The array
  was forcing the very shape that blocks the native answer.

  ------------------------------------------------------------------------
  THREE RULES FOR ADDING TO THIS UNIT
  ------------------------------------------------------------------------

  1. GROUP IT.  One child object per area, not a flat list of five hundred
     names.  The JSON nests to match, so a section is readable by a human and
     an area can be reasoned about on its own.

  2. DEFAULTS BELONG IN Create, NOT IN A `default` DIRECTIVE.  The `default`
     specifier tells the STREAMER it may omit a value; it does not initialise
     anything.  A property left out of Create is zero or empty, which for a
     port number or an address is a silently wrong setting rather than an
     absent one.

  3. OLD SETTINGS ARE MIGRATED ONCE AND NEVER USED AGAIN (NY4I, 2026-09-10).
     A setting that moves here reads its legacy value exactly once, from the
     old `commands` section, and after that the legacy key is dead.  It is NOT
     a fallback consulted at every start -- that is the arrangement where two
     stores disagree and nobody can say which is in force.  See
     ImportLegacyCommands.

  ------------------------------------------------------------------------
  WHAT AN ABSENT KEY MEANS
  ------------------------------------------------------------------------

  Nothing.  Deliberately.  fpjsonrtti leaves a property alone when the JSON
  does not carry it, so a settings file written by an older build simply does
  not disturb a property that build had never heard of.  That is what makes
  adding a setting safe by construction rather than by a migration step, and it
  is verified in uTestSettingsModel rather than assumed.
*)

interface

uses
   Classes,
   SysUtils,
   uJSON,   // TJSONObject -- the same DOM every other store in the file uses
   (* TypInfo for PPropInfo and fpjson for TJSONData: both appear in the
     signature of the streamer hook that keeps a contest-scoped group out of
     the file, so they have to be visible in the INTERFACE rather than only
     where the hook is written. *)
   TypInfo,
   fpjson;

type
   (*
     A SETTING CHANGED, AND SOMETHING HAS TO REDRAW.

     THIS IS WHAT crP WAS.  Thirty CFGCA rows carry a `crP` index into
     CommandsProcArray, and uCFG's own note says the handler is "the ONLY thing
     that repaints for a changed setting".  A setting cannot leave the array
     until its side effect has somewhere else to live, and this is that
     somewhere.

     A PATH, NOT AN INDEX INTO A TABLE, which is the whole improvement: crP:1
     means @DisplayBandMap only if you go and read the array, and a row pointing
     at the wrong index is exactly the defect EXTERNAL LOGGER ENABLED had --
     crA:23 firing the WSJT-X hook.  'BandMap.AllBands' cannot point at the
     wrong thing.

     THE MODEL RAISES IT AND KNOWS NOTHING ABOUT WHO LISTENS.  uSettingsModel
     must not name a form or a window: the band map subscribes, the model does
     not reach for it.  That is the same layering Lint-DomainPurity enforces one
     directory down.
   *)
   TSettingChanged = procedure (const aPath: string);

   TR4WSettings = class;

   (*
     A BOUNDED INTEGER SETTING DECLARES ITS BOUNDS AS ITS TYPE.

     CFGCA carried crMin and crMax per row, and CheckCommand refused anything
     outside them.  Those two fields have to go somewhere when the row does,
     and the native FPC answer is not a table and not a validate() method: it
     is a SUBRANGE TYPE.  The compiler emits MinValue and MaxValue into the
     property's RTTI, which is the same RTTI the streamer and the command
     lookup already read -- so TrySetByCommand enforces the range without
     being told about any particular setting, exactly as it types them without
     being told.

     This is the unit header's thesis applied to one more field: the property
     name is the key, the property TYPE is the type -- and the range is part
     of the type.

     WHAT IT DOES NOT DO.  Range checking is off in this build, so a direct
     Pascal assignment of an out-of-range value still compiles and stores.
     The guard is at the boundary where untrusted values arrive -- a config
     file, an import, a peer -- which is where crMin and crMax guarded too.
   *)
   TBandMapDisplayLimit = 30..1000;
   TBandMapItemHeight   = 12..50;
   TBandMapItemWidth    = 100..200;
   (* The spot text is 10 + this pixels tall, so -4 is the 6-pixel floor. It
     was 0..8; the band map's Text size menu steps it. *)
   TBandMapSize         = -4..12;
   (* BAND MAP WORKED MULT LIMIT (issue 12): how many credited workings of a
     multiplier a spot shows an M for. 0 worked is the red M, 1 up to one less
     than this the orange M (a backup wanted), this many or more no M. *)
   TBandMapWorkedMultLimit = 1..9;
   (* MINUTES, and the help file is the authority on that -- uSpots and the
     form both multiply by 60 before comparing. Named here so the unit is
     attached to the type rather than rediscovered at each reader. *)
   TBandMapDecayTime    = 0..65535;   // was crMin:0, crMax:MAXWORD
   (* HERTZ, and the LOWER BOUND IS DELIBERATELY 0 WHERE THE ROW SAID 100.

     THE ROW'S MINIMUM AND THE PROGRAM'S DEFAULT CONTRADICTED EACH OTHER.
     The global was declared `BandMapGuardBand: integer;` with its `= 200`
     commented out, and cfgdef's assignment was commented out too, so a
     station that never set the command ran at ZERO -- below a minimum of
     100 that made zero impossible to type. An older uCFG in the D7 tree
     carries crMin:0, so the floor was RAISED at some point and stranded
     the default underneath it.

     MEASURED BEFORE DECIDING, in the D7 tree at C:\TR4W and in a real
     contest database: D7 has no default either (identical commented-out
     declaration), and NY4I's own captured station config reads
     BAND MAP GUARD BAND = 0. So zero is not a porting accident, it is
     what every station is actually running.

     NY4I ruled on 2026-09-11 to keep 0 and drop the floor: defaulting to
     200 instead would silently start treating spots within 200 Hz as one
     frequency on every station that had never set it. A minimum that
     forbids the value the program itself ships with is the defect. *)
   TBandMapGuardBand    = 0..65535;   // was crMin:100 -- see above
   TAutoSapSensitivity  = 10..10000;  // was crMin:10, crMax:10000
   TAutoCqDelay         = 500..10000; // was crMin:500, crMax:10000 -- ms
   TSayHiRateCutoff     = 0..65535;   // was crMin:0, crMax:MAXWORD
   TMyItuZone           = 0..90;      // was crMin:0, crMax:90; 0 = use CTY.DAT
   TPttTurnOnDelay      = 0..65535;   // was crMin:0, crMax:MAXWORD
   TPaddleMonitorTone   = 0..65535;   // was crMin:0, crMax:MAXWORD
   TPaddlePttHoldCount  = 0..65535;   // was crMin:0, crMax:MAXWORD
   TPaddleSpeed         = 0..99;      // was crMin:0, crMax:99

   (*
     TWO STRING TYPES THAT CARRY A FACT ABOUT THEIR VALUE.

     A SUBRANGE ALREADY DOES THIS FOR NUMBERS -- the bound that used to be
     crMin and crMax is part of the type, and the compiler emits it as RTTI
     for anything that needs to ask. These do the same for two facts about
     text that the config array used to carry as crType:

       TSecretText          a password or token. Never written to the
                            settings file in the clear, never sent to a
                            multi-op peer, masked in Preferences, never
                            stored in the contest log's config table (nor
                            applied from one), never written to a log line
                            or a converter report (ValueForLog), and its
                            case is preserved through the legacy import.

       TCaseSensitiveText   not a secret, but its capitalisation is the
                            operator's and must survive the import, which
                            upper-cases every line before splitting it.

     WHY A TYPE AND NOT A LIST. The alternative is a table of "which settings
     are secret" somewhere, and this tree has spent months deleting exactly
     that shape -- a hand-maintained list beside the thing it describes,
     free to disagree with it. Several separate pieces of code need this
     answer -- the streamer, the importer, the multi-op sync, the Preferences
     masking, the contest-log capture and its read (uLogContestStatements,
     uLogStore), and the log lines and converter report (ValueForLog) -- and
     a list would be one chance per consumer to forget one.

     THE COUNT WAS "FOUR" UNTIL 2026-10-29, AND THE FIFTH WAS THE LEAK. The
     contest-log capture walked every station setting and never asked, so
     both passwords sat in the clear in every contest .db a station closed --
     a file operators share. A NEW SINK OF SETTING VALUES (a file, the wire,
     a log line) MUST ASK CommandIsSecret; that is the whole contract.

     MEASURED BEFORE IT WAS RELIED ON: FPC's RTTI reports the DECLARED type
     name for a distinct string type while the kind stays tkUString, so the
     existing string arm handles assignment unchanged and the name carries
     the fact.
   *)
   TSecretText = type string;
   TCaseSensitiveText = type string;
   (* The Network window's refresh timer, in milliseconds. *)
   TNetStatusInterval   = 1000..10000; // was crMin:1000, crMax:10000
   TServerPort          = 0..65535;   // was crMin:0, crMax:MAXWORD
   (* HOW MANY LINES THE DX CLUSTER CONSOLE KEEPS ON SCREEN.

     A DISPLAY BUDGET, NOT AN ARCHIVE. The session file under DXCluster\ is
     written as each line ARRIVES and is not bounded by this -- see
     uTelnet.TelnetSessionLogWrite. The two were the same thing until
     2026-09-24, which is why capping the window used to mean shortening the
     record of what the node sent.

     THE DEFAULT IS 10,000 AND IT IS A BUDGET, NOT A MEASUREMENT. The cost
     that matters is per-ROW and main-thread: under lbOwnerDrawVariable the
     widget set asks MeasureItem once per row on every reload, so one settled
     resize is O(rows) of work on the thread that draws. Unbounded, a 48-hour
     contest against a busy node leaves six figures of rows there, which is
     the beachball NY4I saw on macOS.

     10,000 rows is about four to ten hours of a busy cluster, and roughly 250
     screenfuls -- far past what anyone scrolls -- so no session should feel
     it. It is NOT backed by a per-row timing: the probe that would settle it
     (tr4w/test/tools/listboxprobe) has to run on gtk2 or Cocoa, and neither
     was reachable when this was written. Re-measure before narrowing it.

     The floor is 1,000 so the setting cannot make the console useless, and
     the ceiling is 100,000 so an operator who wants the old behaviour can
     have it and pay for it. *)
   TTelnetConsoleLines  = 1000..100000;
   (* MINUTES BETWEEN AUTOMATIC SELF-SPOTS (issue 188). Not a limit the
     program invents: the contest's own stated minimum is applied beneath
     whatever is chosen here (uSelfSpotRule.SelfSpotEffectiveMinutes), so the
     floor of 1 only keeps the number meaningful. The ceiling is four hours. *)
   TSelfSpotMinutes     = 1..240;
   TContactsPerPage     = 10..100;    // was crMin:10, crMax:100
   (* MINITOUR DURATION, in minutes. THE ROW SAID 5..60 AND THE GLOBAL
     SAT AT 0, which MainUnit tests for -- `if TourDuration <> 0` is how
     it knows there is no tour. So the type has to admit the off value
     the program actually uses, exactly as TQsoPoints admits -1. *)
   TTourDuration        = 0..60;      // was crMin:5, crMax:60 -- see above
   TAutoTimeIncrement   = 0..65535;   // was crMin:0, crMax:MAXWORD
   TWakeUpTimeOut       = 0..255;     // was crMin:0, crMax:MAXBYTE
   (* A UDP PORT. 1..65535, which is the port range and not a TR4W rule --
     the old row said crMin:1, crMax:65535 and meant the same thing. *)
   TWsjtxPort           = 1..65535;   // was crMin:1, crMax:65535
   (* QSO POINTS, AND -1 IS THE VALUE THAT MATTERS.

     Minus one means "this contest declares no fixed point value", and the
     scoring code says so directly: `if (QSOPointsDomesticCW >= 0)` in
     logstuff.  THE CFGCA ROW COULD NOT EXPRESS IT -- crMin and crMax are
     Word, unsigned -- so all four rows said 0..MAXWORD while all four
     variables sat at -1, a value their own declared range rejected.  A
     subrange is signed, so the type simply says what the program means. *)
   TQsoPoints           = -1..65535;  // was crMin:0, crMax:MAXWORD -- see above

   (*
     AN ENUMERATED SETTING'S TYPE LIVES HERE NOW.

     NY4I, 2026-09-13: *"If it is related to settings, regardless of where it
     is defined today, it should now live in uSettings. That goes for VC.pas
     too."*

     RateDisplayType was declared in trdos/logwind.pas, which is where the
     thing it controls is drawn -- and that is the wrong reason for a type to
     live somewhere. It describes a SETTING: what the rate box counts.

     IT INVERTS THE DEPENDENCY, WHICH IS THE POINT. Publishing a property of
     this type from a group would otherwise mean uSettingsModel using LogWind;
     with the declaration here, LogWind uses uSettingsModel, which it already
     did. This unit still depends on nothing but the RTL.

     THE SPELLING IS NOT THE IDENTIFIER, and that is why the vocabulary comes
     with it. A config file says QSO POINTS; the enum member is Points. The
     table below is the one logwind carried, as `string` rather than
     PAnsiChar, and it is registered against the property at startup -- so the
     ordinal a file selects is decided by POSITION in one place.
   *)
   RateDisplayType = (QSOs, Points, BandQSOs);
   (* The other five that moved on the same ruling, from logwind, loggrid and
     logdom. Each describes what a SETTING may be, so each belongs here. *)
   HourDisplayType = (ThisHour, LastSixtyMins, BandChanges,
                      BandChangesThisComputer);
   TenMinuteRuleType = (NoTenMinuteRule, TimeOfFirstQSO);
   BandMapSplitModeType = (ByCutoffFrequency, AlwaysPhone);
   DistanceDisplayType = (NoDistanceDisplay, DistanceMiles, DistanceKM);
   (* Light or dark windows on macOS (issue 408); maSystem follows the Mac. *)
   TMacAppearance = (maSystem, maLight, maDark);
   RemainingMultDisplayModeType = (NoRemainingMults, Erase, HiLight);
   DupeCheckSoundType = (DupeCheckNoSound, DupeCheckBeepIfDupe,
                         DupeCheckGratsIfMult);
   (* Was tLogLevels in VC.pas -- the unit NY4I named explicitly. It is the
     vocabulary of a setting, and VC is the source of truth for TYPES. *)
   tLogLevels = (llNone, llFatal, llError, llWarn, llInfo, llDebug, llTrace);

   (* THE SIX CABRILLO CATEGORY TYPES, moved from VC on 2026-09-13.

     tCategoryMode's spelling table had cmDIGITAL spelled 'RTTY' and cmRTTY
     spelled 'DIGI', a swap inherited from D7. It was corrected on 2026-11-08
     (issue 37): each member now spells its own name. The table maps a
     spelling to the member at its POSITION, and nothing stores that
     position, so the correction changed which member holds a word and not
     which word any file, log row or datagram carries. *)
   (* EVERY CATEGORY MAY BE LEFT UNSET -- NY4I, 2026-10-29: "NONE of the
     CATEGORY-* fields is strictly required". The *UNSET member is that
     choice. Its spelling is '' and the Cabrillo header then leaves the line
     out (since 2026-12-11; it wrote the bare CATEGORY-POWER: before), see
     uCbrSum.CabrilloHeaderTagLine.

     LAST, NEVER FIRST, and that is load-bearing. The constructor leaves each
     category at ordinal 0, which is the default every contest exports (HIGH,
     NON-ASSISTED, ALL, CW, SINGLE-OP, ONE), and TStationContext notes that a
     FillChar'd station scores as cpHIGH. A first member would make UNSET the
     default of every contest. The value is persisted by its SPELLING (the
     contest log's config rows and contest row, a .cfg line, a peer's
     parameter), never by ordinal, so appending renumbers nothing that is
     stored. settings\tr4w.json never holds one: TContestSettings is
     contest-scoped and SkipContestScoped leaves it out.

     NOT caNONE: that name is TCloseAction's in Forms. *)
   tCategoryAssisted = (caNONASSISTED, caASSISTED, caUNSET);
   tCategoryBand = (cbALL, cb160M, cb80M, cb40M, cb20M, cb15M, cb10M, cb6M,
                    cb2M, cb222, cb432, cb902, cb12G, cbUNSET);
   tCategoryMode = (cmCW, cmDIGITAL, cmRTTY, cmSSB, cmMIXED, cmFM, cmUNSET);
   tCategoryOperator = (coSINGLEOP, coMULTIOP, coCHECKLOG, coUNSET);
   tCategoryPower = (cpHIGH, cpLOW, cpQRP, cpUNSET);
   tCategoryTransmitter = (ctONE, ctTWO, ctLIMITED, ctUNLIMITED, ctSWL,
                           ctUNSET);

   (* Was PossibleCallActionType in trdos/logscp.pas. *)
   PossibleCallActionType = (AnyCall, OnlyCallsWithNames, LogOnly);
   UserInfoType = (NoUserInfo, NameInfo, QTHInfo, CheckSectionInfo,
                   SectionInfo, OldCallInfo, FocInfo, GridInfo, CQZoneInfo,
                   ITUZoneInfo, User1Info, User2Info, User3Info, User4Info,
                   User5Info, CustomInfo);
   (*
     FOUR THAT WERE ALLOW-LISTS, NOT RANGES.

     Each was a ckArray row: crAddress indexed ArrayRecordArray, whose entry
     named a const array of the values the setting may take, and CheckCommand
     refused anything not in it. crMin and crMax were advisory there, and in
     one case simply wrong -- MULT REPORT MINIMUM BANDS says 2..5 against an
     array of (2, 3, 4).

     ALL FOUR OF THESE LISTS ARE CONTIGUOUS, which is why they become plain
     subranges and need no registered value check: (1..10), (3, 4, 5, 6),
     (0, 1, 2, 3) and (0..6) are ranges written out one element at a time.
     The two allow-lists that are genuinely NOT ranges -- SCP MINIMUM LETTERS
     (0, 3, 4, 5) and STEREO CONTROL PIN (5, 9) -- are still rows, and they
     want RegisterSettingValueCheck rather than a type.
   *)
   TCwSpeedIncrement       = 1..10;   // was CW_SPEED_INCREMENT
   TCwDitDahRatio          = 3..6;    // was DITDAHRATIO_ARRAY
   TCwLeadingZeros         = 0..3;    // was LEADING_ZEROS_ARRAY
   TAutoSendCharacterCount = 0..6;    // was AUTO_SEND_CHARACTER_COUNT_ARRAY
   (* THE MAIN WINDOW'S TWO SIZES, ROW COUNT (5..15) and WINDOW SIZE (1..15),
     were both retired 2026-11-21: the log pane's height is the window's
     height, and the text scale follows the window's width (plan stage e6). *)
   TCwTone                 = 0..65535;          // was CW TONE's crMin/crMax
   TCwFarnsworthSpeed      = 0..99;            // was FARNSWORTH SPEED's
   TCwCodeSpeed            = 0..99;            // was CODE SPEED's
   TAutoQslInterval        = 0..6;    // was AUTO_QSL_INTERVAL
   (*
     AND THE TWO ALLOW-LISTS THAT ARE NOT RANGES KEEP A PLAIN integer.

     SCP MINIMUM LETTERS admits (0, 3, 4, 5) and STEREO CONTROL PIN admits
     (5, 9) -- an LPT pin number, where 6, 7 and 8 are other signals. A
     subrange would quietly widen both, and widening what a config file may
     say is a behaviour change however harmless it looks.

     THEIR VOCABULARY IS REGISTERED INSTEAD -- see RegisterSettingAllowedValues,
     and uCFG's registration of it from the very const arrays CheckCommand
     matched against. One registration is both the refusal and what a
     drop-down offers, so the two cannot drift apart.
   *)
   (* THE MAIN WINDOW'S FONT SIZE, and it is a STEP not a point size --
     0, 1 or 2, which MainUnit turns into pixels as `13 + FontSize - 1`
     and into a cell width as `ws + 2 * FontSize - 3`. The old row carried
     crMin:0, crMax:2 and said nothing about what the numbers meant. *)
   TMainFontSize        = 0..2;       // was crMin:0, crMax:2
   (* THE RS AND RST THIS STATION LOGS AS SENT. Two settings, not one: a
     phone report has two digits and a CW report three, and the ranges the
     rows carried say so -- 11..59 and 111..599. Writing them as subranges
     puts that in the type, where CFGCommandValueAsString and the peer sync
     both read it out of RTTI. *)
   TLogRsSent           = 11..59;     // was crMin:11,  crMax:59
   TLogRstSent          = 111..599;   // was crMin:111, crMax:599
   TBackupLogFrequency  = 0..65535;   // was crMin:0, crMax:MAXWORD -- QSOs
   TRotatorUdpPort      = 1..65535;   // was crMin:1, crMax:65535
   TFldigiPort          = 1..65535;   // DIGITAL FLDIGI PORT, issue 460
   TQsorderPort         = 1..65535;   // QSORDER PORT, issue 575

   (*
     THE BASE OF EVERY SETTINGS GROUP.

     It exists for ONE reason: so that a property setter can perform the side
     effect the change requires.  NY4I, 2026-09-11: "a property setter can do
     the side effect, which is better than a hook index."

     WHY IT IS BETTER, CONCRETELY.  crP: 1 is an index into CommandsProcArray,
     and three things about it are wrong that a setter fixes for free:

       * THE INDEX IS TYPED BY HAND AND NOTHING CHECKS IT.  A row pointing at
         the wrong slot is a legal integer.  That defect has already happened
         here -- EXTERNAL LOGGER ENABLED carried crA: 23, which fires the
         WSJT-X colorization hook.
       * IT ONLY FIRES THROUGH THE ARRAY.  CheckCommand runs the handler;
         ordinary Pascal assigning the global does not.  So the SAME setting
         repaints when a config file sets it and silently does not when a menu
         toggles it -- which is why the band map window had to write its own
         repaint call by hand, in ToggleAndRepaint.
       * IT IS REACHABLE ONLY BY LOOKING SOMEWHERE ELSE.  Reading the row tells
         you a number.

     A setter has none of those properties.  It cannot point at the wrong
     handler, it runs however the value was set, and it is written beside the
     field it guards.

     THE GROUP DOES NOT KNOW ITS OWN NAME, AND MUST NOT.  FPath is assigned by
     the owner's RTTI walk from the PUBLISHED PROPERTY NAME that reaches this
     object, so 'BandMap' is written exactly once -- as the property -- and a
     rename cannot leave a stale string behind.  A prefix passed to a
     constructor would be that second declaration.
   *)
   TSettingsGroup = class(TPersistent)
   private
      FOwner: TR4WSettings;
      FPath: string;
   protected
      (* Tell the owner that one of this group's properties has taken a new
        value.  aProperty is the bare property name; the group supplies its own
        path. *)
      procedure Changed(const aProperty: string);

      (* Assign and notify, but ONLY IF THE VALUE ACTUALLY CHANGED.

        Setting a property to what it already holds is not a change, and
        repainting for it is not merely wasted work: every JSON load and every
        multi-op sync writes every property it carries, so a setter that
        notified unconditionally would repaint the band map eight times at
        startup. *)
      procedure SetBool(var aField: boolean; aValue: boolean; const aProperty: string);
      (* The same, for a string property. Same only-if-changed rule and the
        same reason for it. *)
      procedure SetStr(var aField: string; const aValue, aProperty: string);
   public
      // Called by the owner's walk. Not for anyone else.
      procedure BindTo(aOwner: TR4WSettings; const aPath: string);

      (* WHERE THIS GROUP SITS, e.g. 'Hamscore'. Assigned by BindTo during
        the command walk, and read by the streamer so a secret can be filed
        under a stable name -- the Windows Credential Manager needs one, and
        it has to be the SAME name on every save or the operator collects a
        new entry each time. *)
      property Path: string read FPath;

      (* IS THIS GROUP THE CONTEST'S, RATHER THAN THE STATION'S?

        False for almost everything. True for a group whose values are
        assigned by FCONTEST when a contest loads -- band enables today.
        Such a group is EXCLUDED from settings\tr4w.json and captured into
        the contest database instead, because a value the contest sets is
        not a preference the station holds. See TBandSettings for the
        defect that made this necessary.

        A CLASS FUNCTION so the question can be asked of the type, and so
        no instance has to exist to answer it. *)
      class function IsContestScoped: boolean; virtual;

      (* IS THIS GROUP THE STATION'S ALONE, SO THAT A CONTEST .cfg MUST NOT
        SET IT?

        False for almost everything, and it is NOT the opposite of
        IsContestScoped. Most settings are the station's AND may legitimately
        be overridden by a contest for the duration of that contest -- that is
        what the contest-overrides-station rule in LogCfg is for.

        True only for a group a contest cannot meaningfully set at all,
        because the value is consumed before any .cfg is read. DISPLAY
        LANGUAGE is the case that forced this (NY4I, 2026-09-19): the
        catalogue is chosen by StartupUILanguage before the first form
        streams, so a .cfg line could never take effect -- but it WOULD sit on
        the property, and the next Preferences save would write the contest's
        language into the station's settings\tr4w.json, permanently.

        ACCEPTED AND IGNORED, never refused: LogCfg.pas:1262 shows a MODAL
        "invalid statement in config file" for a refused line, and an operator
        whose working .cfg names one of these must not be told their
        configuration is invalid. The line is logged and dropped. *)
      class function IsStationOnly: boolean; virtual;
   end;

   (*
     WSJT-X -- the digital-mode program TR4W exchanges decodes and QSOs with
     over UDP.

     EVERY ONE OF THE FIVE NAMES CARRIES AN ALIAS, and it is one reason five
     times rather than five irregularities: the command spelling is WSJT-X,
     with a hyphen, and no Pascal identifier can contain one. The alternative
     -- naming the group W and the property SJTXEnabled, or some other
     contortion that happens to derive a hyphen -- would make the property
     path lie about what it is to satisfy the importer.

     THREE OF THEM WERE HOOKS IN AdditionalProcsArray, slots 23, 24 and 25.
     Slot 23 is the one worth remembering: EXTERNAL LOGGER ENABLED carried
     crA: 23 for a while and therefore started and stopped the WSJT-X server,
     because a hook index is an integer typed by hand into a table and a wrong
     one compiles.

     NONE OF THEM RAISES A CHANGE, ON PURPOSE (issue 487). A Save writes them one
     after another, and with raising setters the server would open on the old
     port and then again on the new one. It reads the whole group once per Save
     instead: TWSJTXServer.ApplySettings, and TN1MMLogListener's for the
     listener's two (issue 528).
   *)
   TWsjtxSettings = class(TSettingsGroup)
   private
      FEnabled: boolean;
      FRadioControlEnabled: boolean;
      FSendHighlights: boolean;
      FBroadcastPort: TWsjtxPort;
      FMulticastGroup: string;
      FN1mmListenerEnabled: boolean;
      FN1mmListenAddress: string;
   public
      constructor Create;
   published
      (* Was WSJTXEnabled in uCFG. DEFAULTS FALSE since 2026-11-25 (NY4I: no
        WSJT-X option is on by default; most operators never use it). It
        defaulted TRUE until then, so a settings file that never mentioned
        WSJT-X started the listener. A file that states the key keeps what it
        states: the whole object is written at exit, so every file written
        since this setting existed carries it. *)
      property Enabled: boolean read FEnabled write FEnabled;
      (* Was WSJTXRadioControlEnabled -- whether a frequency change in WSJT-X
        is allowed to move the radio. *)
      property RadioControlEnabled: boolean
         read FRadioControlEnabled write FRadioControlEnabled;
      (* Was WSJTXSendColorization. The COMMAND is WSJT-X SEND HIGHLIGHTS and
        the property is named after the command rather than after the old
        global: what travels is a colour hint for a decode line, and
        "highlights" is what the operator sees it called. *)
      property SendHighlights: boolean
         read FSendHighlights write FSendHighlights;
      (* Was WSJTXUDPPort in logstuff.pas, 2237 -- WSJT-X's own default. The
        bound is a SUBRANGE, so the range that used to be crMin/crMax is part
        of the type and the compiler emits it as RTTI. *)
      property BroadcastPort: TWsjtxPort
         read FBroadcastPort write FBroadcastPort;
      (* Was WSJTXMulticastGroup, a Str20 -- e.g. '224.0.0.1'. Empty means
        ordinary unicast, which is the usual case. *)
      property MulticastGroup: string
         read FMulticastGroup write FMulticastGroup;
      (* THE N1MM LOG LISTENER (issue 45, 2026-11-22): JTDX and JTAlert log a QSO
        by sending N1MM's "Log" envelope (TCP 52001, UDP 2333). OFF unless the
        operator turns it on, and it binds ONLY the address below, 127.0.0.1 by
        default -- a LAN address is an explicit change. Both apply when
        Preferences saves. They live in this group because the page that edits
        them is the WSJT-X / JTDX one; the command names are the ones NY4I
        specified, so both carry an Alias. *)
      property N1mmListenerEnabled: boolean
         read FN1mmListenerEnabled write FN1mmListenerEnabled;
      property N1mmListenAddress: string
         read FN1mmListenAddress write FN1mmListenAddress;
   end;

   (*
     THE MAIN WINDOW'S APPEARANCE -- flags an operator sets once and
     forgets, which the settings store has always grouped under
     "appearance." (four from D7, plus SHOW CONTEST TIME LEFT, 2026-12-04).

     EVERY ONE CARRIES AN ALIAS, and for the usual reason: TR4W's command
     vocabulary is flat, so the names are NO BORDER and SHOW GRIDLINES rather
     than MAIN WINDOW NO BORDER. A property path necessarily puts the group
     first.

     TWO OF THEM ARE ABOUT THE LOG GRID and are here rather than in
     TLogSettings on purpose: TLogSettings is about what LOGGING does -- when
     a QSO is written, what is backed up, which report is recorded -- and
     these two are about what the window looks like. The store made the same
     split before this migration existed.
   *)
   TMainWindowSettings = class(TSettingsGroup)
   private
      FNoBorder: boolean;
      FNoCaption: boolean;
      FNoColumnHeader: boolean;
      FShowGridlines: boolean;
      FShowContestTimeLeft: boolean;
      FRateDisplay: RateDisplayType;
      FHourDisplay: HourDisplayType;
      FUserInfoShown: UserInfoType;
      FAlertColor: string;
      procedure SetNoColumnHeader(aValue: boolean);
      procedure SetShowGridlines(aValue: boolean);
      procedure SetShowContestTimeLeft(aValue: boolean);
      procedure SetAlertColor(const aValue: string);
   public
      constructor Create;
   published
      (* Was Config.NoBorder -- drops the sunken edge from every main-window
        element and from the entry fields. *)
      property NoBorder: boolean read FNoBorder write FNoBorder;
      (* Was Config.NoCaption -- the form's title bar. Defaults False and has
        never been bench-tested either way; see docs/BENCH_QUEUE.md. *)
      property NoCaption: boolean read FNoCaption write FNoCaption;
      (* Was Config.NoColumnHeader -- hides the heading row of every log grid
        (the main window's log and B4 list, View/Edit Log, Log Search, the
        server log) and of the Network and Stations lists: the windows D7
        built through CreateEditableLog and CreateListView. Read by
        uColumnHeaders when each is built, and re-applied to the open ones by
        uSettingsEffects when it changes (issue 352). THE SETTER IS WHAT MAKES
        IT LIVE: a plain field write raises no Changed, so the effect arm
        would never hear of it. *)
      property NoColumnHeader: boolean
         read FNoColumnHeader write SetNoColumnHeader;
      (* Was Config.ShowGridlines. This one had crP: 3 -- the grid redraw --
        and is an arm in uSettingsEffects now, so it takes effect when it is
        changed rather than at the next start. That arm was unreachable until
        issue 352 gave it a setter: the property wrote its field directly, and
        only a setter raises Changed. *)
      property ShowGridlines: boolean read FShowGridlines write SetShowGridlines;
      (* SHOW CONTEST TIME LEFT, aliased (new, no CFGCA row; NY4I, issue 243,
        2026-12-04). Whether the main window's CONTEST TIME LEFT panel
        (mweContestTimeLeft) may be shown at all. On, the panel shows only for
        a contest whose schedule is one timed period, as uContestTimeLeft
        decides; off, it is hidden whatever the contest. DEFAULT TRUE, set in
        the constructor: a tr4w.json without the member keeps it. The setter
        raises Changed, so uSettingsEffects applies it on Save. *)
      property ShowContestTimeLeft: boolean
         read FShowContestTimeLeft write SetShowContestTimeLeft;
      (* ROW COUNT (RowCount, the global LinesInEditableLog in VC.pas) WAS
        RETIRED 2026-11-21 (NY4I). It had become only the log pane's starting
        height; the window's height decides that now, restored from the saved
        window position (MainUnit.MAIN_LOG_FIRST_RUN_ROWS on a first run). An
        old tr4w.json member is skipped by the de-streamer and dropped by the
        next save; the command name is in uCFG.RETIRED_COMMANDS. *)
      (* WINDOW SIZE (WindowSize, the global WindowSize in VC.pas) WAS RETIRED
        2026-11-21 (plan stage e6). `ws := WindowSize + 12` was the main
        window's text scale; since e4 the scale follows the window's width
        (uMainLayout.ScaleForClient) and is saved with the window layout
        ('scale' in the windows section), so this had become only the seed of
        a first start -- uMainLayout.WS_FIRST_RUN now. An old tr4w.json member
        is skipped by the de-streamer and dropped by the next save; the
        command name is in uCFG.RETIRED_COMMANDS. *)
      (* Was the global RateDisplay in logwind -- WHAT THE RATE BOX COUNTS:
        QSOs, QSO points, or QSOs on the current band.

        RATE DISPLAY, aliased. The spellings a config file uses are
        RATE_DISPLAY_SPELLINGS, registered against this property. *)
      property RateDisplay: RateDisplayType
         read FRateDisplay write FRateDisplay;
      (* THE COLOUR AN ALERT IS DRAWN IN -- ALERT COLOR, aliased.

        THE LAST SETTING TO COME OUT OF uCFG, and it was hiding where the
        CFGCA sweep could not see it: not in a row but in a PATTERN ARM of
        CheckCommand, which is why it survived all 415 row deletions. Its
        target, VC's AlertColor, was written by that arm and by nothing else
        in the tree, and it appears nowhere in settings/tr4w.json -- so
        deleting the arm would have made it permanently unsettable rather
        than removing a duplicate.

        A TOKEN, on the subsystem pattern: the SPELLINGS are tr4wColorsSA and
        the enum is VC's, so uCFG registers the vocabulary and uSettingsEffects
        turns the token back into the ordinal. Moving tr4wColors itself here
        would drag a type a hundred sites use into the settings model for no
        gain -- the same reasoning as the four multiplier modes.

        THE SETTER MUST REPORT THE CHANGE (issue 528): that is what turns the
        token into the ordinal, at start-up as well as later. Until then it did
        not, and the color chosen was never used. *)
      property AlertColor: string read FAlertColor write SetAlertColor;
      (* Was the global HourDisplay in logwind -- WHAT THE HOUR BOX COUNTS
        OVER: this clock hour, the last sixty minutes, or band changes (all
        of them, or only this position's). HOUR DISPLAY, aliased. *)
      property HourDisplay: HourDisplayType
         read FHourDisplay write FHourDisplay;
      (* Was the global UserInfoShown in logwind -- WHICH FIELD the user-info
        box shows beside a callsign, from the sixteen the database can offer.
        USER INFO SHOWN, aliased. *)
      property UserInfoShown: UserInfoType
         read FUserInfoShown write FUserInfoShown;
   end;

   (*
     THE MULTI-OP NETWORK, as this position behaves on it.

     NOT TComputerSettings, which is this position's IDENTITY -- the name and
     id the other positions see. These are policy: what arriving traffic
     is allowed to do to this log, what is announced, and how often.

     ALL FOUR CARRY AN ALIAS, because every one of the legacy names omits the
     subject or abbreviates it -- ALLOW AUTO UPDATE, NET STATUS UPDATE
     INTERVAL. A property path has to say which network.
   *)
   TNetworkSettings = class(TSettingsGroup)
   private
      FAllowAutoUpdate: boolean;
      FMultiMultsOnly: boolean;
      FShowTypedCallsign: boolean;
      FStatusUpdateInterval: TNetStatusInterval;
      FIntercomFileEnable: boolean;
      FAutoConnect: boolean;
      FShareSpots: boolean;
      FHttpTransport: string;
   public
      constructor Create;
   published
      (* NEW 2026-11-09 (issue 224, stage S2) -- which transport carries
        TR4W's HTTP and HTTPS requests (downloads, uploads, the external
        loggers). generic is FPC's own client over the shipped OpenSSL and
        cacert.pem, on every platform. auto and platform use the operating
        system's own client where this platform has one (WinHTTP on Windows,
        which trusts the Windows certificate store and follows the system
        proxy) and generic where it has none. A platform with none reads
        platform as generic and says so in the log.

        DEFAULT generic: the Windows transport is not benched yet, so it runs
        only for an operator who asks (design doc section 6, S2; S2b moves the
        default to auto). NOT in SHARED_WITH_PEERS: what one station's network
        allows is that station's business. Read by the shared HTTP layer
        (uHTTPDownload.TransportPolicy) at each request, so a change takes
        effect from the next request, with no restart. It NEVER switches a
        request that failed to another transport: a non-idempotent POST could
        be sent twice. The vocabulary is HTTP_TRANSPORT_SPELLINGS. *)
      property HttpTransport: string
         read FHttpTransport write FHttpTransport;
      (* NEW 2026-10-29 -- whether this station shares DX spots around the
        multi-op network: it posts the spots its own cluster connection
        receives AND accepts the ones the other stations post. Read at the
        moment of each spot, so changing it takes effect at once.

        TRUE is the default because that is what every connected station has
        always done. FALSE makes the station independent of the network's
        spots. The usual multi-op setup is ONE gateway computer on the
        internet with the cluster connection and the other positions on a
        private network with none: every station leaves this on, the gateway
        posts and the others receive. A station with its own cluster that does
        not want the others' spots turns it off.

        DELIBERATELY NOT in uCFG.SHARED_WITH_PEERS: the stations are meant to
        be able to differ, and a peer sync would force one value on all of
        them. A spot a station asks another to send to ITS cluster (the Send
        Spot form) is an explicit operator action and is not governed by this. *)
      property ShareSpots: boolean
         read FShareSpots write FShareSpots;
      (* NEW 2026-10-27 -- connect to the multi-op server when TR4W starts.

        The link belongs to the program, not to the Network window (NY4I:
        "I never liked the idea that we only connected when the Network window
        was up"). A station that is not on a multi-op network must not try:
        SERVER ADDRESS defaults to LOCALHOST, so a default of True would have
        every single-operator station knocking on its own door every few
        seconds for ever. FALSE is therefore the default, and a multi-op
        position turns it on once. Connect on the Net menu works either way. *)
      property AutoConnect: boolean
         read FAutoConnect write FAutoConnect;
      (* Was tAllowAutoUpdate in uNet -- whether a correction arriving from
        another position is applied to a QSO already in this log. Defaults
        TRUE, which is what a multi-op network is for. *)
      property AllowAutoUpdate: boolean
         read FAllowAutoUpdate write FAllowAutoUpdate;
      (* Was Config.MultiMultsOnly.

        NO LIVE READER IN THIS BUILD, and carried rather than dropped: an
        operator can see it in Preferences, so removing a setting is a
        decision and not a migration's side effect. *)
      property MultiMultsOnly: boolean
         read FMultiMultsOnly write FMultiMultsOnly;
      (* Was tShowTypedCallsign in uNet -- whether each keystroke of a partly
        typed callsign is announced to the other positions, so they can see
        who is being worked before the QSO is logged. *)
      property ShowTypedCallsign: boolean
         read FShowTypedCallsign write FShowTypedCallsign;
      (* Was tNetStatusUpdateInterval -- the Network window's refresh timer,
        in milliseconds. The bound is a subrange, which is where crMin:1000
        and crMax:10000 went. *)
      property StatusUpdateInterval: TNetStatusInterval
         read FStatusUpdateInterval write FStatusUpdateInterval;
      (* Was Config.IntercomFileEnable -- the intercom writes its
        messages to a file as well as showing them, so another program
        on the position can read them. *)
      property IntercomFileEnable: boolean
         read FIntercomFileEnable write FIntercomFileEnable;
   end;

   (*
     HOW THE PROGRAM BEHAVES WHILE AN OPERATOR IS WORKING -- nine flags and
     counters that belong to no window and no device, which the settings store
     has grouped as "operating." since before this migration existed.

     EVERY NAME HERE CARRIES AN ALIAS, and that is the cost of the grouping
     rather than evidence against it. TR4W's vocabulary is flat -- SHIFT KEY
     ENABLE, WAKE UP TIME OUT -- so a path that says which area a setting
     belongs to cannot also produce the historic name.

     THE ALTERNATIVE WAS NINE ONE-PROPERTY GROUPS, named so that each derives
     exactly: ShiftKey.Enable, WakeUp.TimeOut, Ie.Switch. That is how Qzb and
     Stations were done, and it is right when the group is a REAL area with
     one setting in it today. It is wrong here: it would put nine sections in
     settings\tr4w.json for nine unrelated booleans and claim a structure the
     program does not have.
   *)
   TOperatingSettings = class(TSettingsGroup)
   private
      FAskForFrequencies: boolean;
      FAutoTimeIncrement: TAutoTimeIncrement;
      FTenMinuteRule: TenMinuteRuleType;
      FDupeCheckSound: DupeCheckSoundType;
      FBeepEnable: boolean;
      FHandLogMode: boolean;
      FIeSwitch: boolean;
      FIncrementTimeEnable: boolean;
      FShiftKeyEnable: boolean;
      FTuneAltDEnable: boolean;
      FWakeUpTimeOut: TWakeUpTimeOut;
      FAutoQsoNumberDecrement: boolean;
      FCustomUserString: string;
      FFrequencyMemoryEnable: boolean;
      FLogSubTitle: string;
      FStandardEditKeys: boolean;
      procedure SetAutoQsoNumberDecrement(aValue: boolean);
   public
      constructor Create;
   published
      (* Was AskForFrequencies in logwind -- whether the cluster connection
        asks for a spot's frequency when one arrives without it. *)
      property AskForFrequencies: boolean
         read FAskForFrequencies write FAskForFrequencies;
      (* Was the global TenMinuteRule in logwind -- the band-change rule some
        contests impose, and NONE when none does.

        TEN MINUTE RULE, aliased. STATION-SCOPED, unlike the settings around
        it whose names begin CONTEST: nothing anywhere assigns it per
        contest, which is the test that put QSO NUMBER BY BAND in the
        contest-scoped group. *)
      property TenMinuteRule: TenMinuteRuleType
         read FTenMinuteRule write FTenMinuteRule;
      (* Was the global DupeCheckSound in logstuff -- what the dupe check is
        allowed to make a noise about: nothing, a beep on a dupe, or a
        fanfare on a new multiplier. DUPE CHECK SOUND, aliased. *)
      property DupeCheckSound: DupeCheckSoundType
         read FDupeCheckSound write FDupeCheckSound;
      (* Was AutoTimeIncrementQSOs -- advance the clock by a minute every N
        QSOs, for practice runs. Zero is off, which is why the subrange
        starts there. *)
      property AutoTimeIncrement: TAutoTimeIncrement
         read FAutoTimeIncrement write FAutoTimeIncrement;
      (* Was BeepEnable in logk1ea -- the audible cue. Declared False there
        with the note "N4AF performance change". *)
      property BeepEnable: boolean read FBeepEnable write FBeepEnable;
      (* Was tHandLogMode -- entering QSOs after the fact rather than as they
        happen, which suppresses the live timing behaviour. *)
      property HandLogMode: boolean read FHandLogMode write FHandLogMode;
      (* Was IE_Switch in logwind, read by uSpots when it decides what an
        initial exchange contributes. The name is TR4W's own. *)
      property IeSwitch: boolean read FIeSwitch write FIeSwitch;
      (* Was IncrementTimeEnable.

        IT IS ALSO DERIVED, and that is deliberate rather than a second
        writer: LogCfg turns it on when AUTO TIME INCREMENT is non-zero,
        because a QSO count with no enable would do nothing. The setting
        remains an operator-settable value; the derivation only raises it. *)
      property IncrementTimeEnable: boolean
         read FIncrementTimeEnable write FIncrementTimeEnable;
      (* Was ShiftKeyEnable in logk1ea, read by the main window's key
        handling. Declared True. *)
      property ShiftKeyEnable: boolean
         read FShiftKeyEnable write FShiftKeyEnable;
      (* Was TuneDupeCheckEnable -- dupe-check the frequency the radio is
        tuned to, the way Alt-D does for a typed callsign. The command has a
        hyphen in it, so this one would need an alias whatever the group were
        called. *)
      property TuneAltDEnable: boolean
         read FTuneAltDEnable write FTuneAltDEnable;
      (* Was WakeUpTimeOut -- minutes of no QSOs before the alarm sounds.
        Zero is off. *)
      property WakeUpTimeOut: TWakeUpTimeOut
         read FWakeUpTimeOut write FWakeUpTimeOut;
      (* Was Config.AutoQSONumberDecrement -- take the serial number back
        when a QSO is abandoned, so the next one reuses it. It carried
        crP: 5, the next-number display, which is a setter arm now. *)
      property AutoQsoNumberDecrement: boolean
         read FAutoQsoNumberDecrement write SetAutoQsoNumberDecrement;
      (* Was CustomUserString, a Str40 -- text the operator puts in the
        user-defined field of the log display. *)
      property CustomUserString: string
         read FCustomUserString write FCustomUserString;
      (* Was FrequencyMemoryEnable in logwind, declared True. The memory
        list itself is FREQUENCY MEMORY, a ctFreqList row that stays
        where it is: an accumulating list is a different shape from a
        value and is not part of this move. *)
      property FrequencyMemoryEnable: boolean
         read FFrequencyMemoryEnable write FFrequencyMemoryEnable;
      (* Was LogSubTitle, a Str40 -- the second line of the log window's
        title. No live reader in this build; carried, not withdrawn. *)
      property LogSubTitle: string
         read FLogSubTitle write FLogSubTitle;
      (* ~~FrequencyPollRate~~ -- MOVED TO THE RADIO DEFINITION (issue 235
        step 3, NY4I). It is TRadioDefinition.FrequencyPollRate now, one
        value per radio; the command name is in uCFG.OWNED_BY_A_STORE. An
        old file's Operating.FrequencyPollRate is carried onto the radios
        once -- see TR4WSettings.FormerFrequencyPollRate. *)
      (* THE STANDARD EDITING KEYS BELONG TO THE FOCUSED FIELD, OUTSIDE THE
        MAIN WINDOW ONLY.

        Ctrl+C, Ctrl+V, Ctrl+X and Ctrl+A are accelerators -- clear mult sheet
        (10424), execute config file (10426), and send keyboard input (10400) --
        so a dialog with an edit on it cannot copy or paste: the accelerator
        table answers first. Turning this on leaves those keys to the control
        when the focused window is NOT the main one.

        FALSE BY DEFAULT, and that is the whole reason it is a setting. NY4I:
        "I can see there might be a muscle-memory issue for some ops." An
        operator who has typed Ctrl+C to clear the mult sheet for years keeps
        that until they choose otherwise, and the main window is never affected
        either way.

        NO ALIAS, so the command is the derived OPERATING STANDARD EDIT KEYS.
        The 184 aliases in BuildCommandMap exist so that names TR4W has ALWAYS
        accepted keep working; this command has no history to be compatible
        with, and that list is meant to shrink. *)
      property StandardEditKeys: boolean
         read FStandardEditKeys write FStandardEditKeys;
   end;

   (*
     SUPER CHECK PARTIAL -- the callsign database behind the partial-call
     strip. One setting today; the group exists because the property PATH is
     what derives the command name, and because SCP is a real area of the
     program rather than a convenient bucket.
   *)
   TScpSettings = class(TSettingsGroup)
   private
      FNameFlagEnable: boolean;
      FMinimumLetters: integer;
      FPossibleCallMode: PossibleCallActionType;
      FCountryString: string;
      procedure SetCountryString(const aValue: string);
   public
      constructor Create;
   published
      (* Was Config.NameFlagEnable -- show the operator's name from the
        database beside a matched callsign.

        NO LIVE READER IN THIS BUILD, and carried rather than dropped: an
        operator can see it in Preferences, so withdrawing it is a
        decision. *)
      property NameFlagEnable: boolean
         read FNameFlagEnable write FNameFlagEnable;
      (* Was the global SCPMinimumLetters in logstuff -- how many characters
        must be typed before Super Check Partial offers anything, and 0
        switches it off. SCP MINIMUM LETTERS, which derives exactly.

        (0, 3, 4, 5), NOT 0..5, and NOT a subrange: see the note on the types
        above. The vocabulary is registered from uCFG. *)
      property MinimumLetters: integer
         read FMinimumLetters write FMinimumLetters;
      (* Was CD.PossibleCallAction -- a FIELD of the Super Check Partial
        database object, read by BARE NAME inside two of its own methods.

        WHICH PARTIAL MATCHES ARE OFFERED: all of them, only those whose
        database entry carries a name, or none (log only). POSSIBLE CALL
        MODE, aliased. *)
      property PossibleCallMode: PossibleCallActionType
         read FPossibleCallMode write FPossibleCallMode;
      (*
        Was CD.CountryString, a Str80 field of the SCP database object --
        which countries Super Check Partial offers calls from, as a
        comma-separated list, or empty for all of them. A leading '!' or '-'
        inverts it into an exclude list.

        SCP COUNTRY STRING, which derives exactly.

        THE SETTER IS THE crA HOOK. F_SCP_COUNTRY_STRING appended a trailing
        comma when one was missing, because GoodCountry walks the list by
        looking for the next comma and the last entry would otherwise be
        skipped. That normalisation ran only when CheckCommand applied the
        row; it runs however the value is set now.

        IT IS A string, NOT A Str80. The row's crMax: 80 truncated on input;
        the one reader that needs a bounded copy still takes one, so what
        changes is that a long list is KEPT rather than silently cut.
      *)
      property CountryString: string read FCountryString write SetCountryString;
   end;

   (*
     THE DX CLUSTER, as this station connects to it.

     CONNECTION COMMAND IS DELIBERATELY ABSENT. It is not here: the cluster
     LIBRARY owns it -- one cluster, one connect command, written by the
     cluster editor and applied by ApplyActiveCluster -- so moving it is a
     merge of two models rather than a migration of one. The first two
     settings below have no such second owner; nothing but the config array
     ever wrote them. SpotCommentMultiplier is new (issue 83).
   *)
   TClusterSettings = class(TSettingsGroup)
   private
      FConnectionAtStartup: boolean;
      FBroadcastAllPacketData: boolean;
      FSpotCommentMultiplier: boolean;
      FAutoSelfSpot: boolean;
      FSelfSpotInterval: TSelfSpotMinutes;
   public
      constructor Create;
   published
      (* Was Config.tConnectionAtStartup -- open the cluster connection when
        the program starts, and the flag uTelnet consults before deciding an
        automatic reconnect is wanted. *)
      property ConnectionAtStartup: boolean
         read FConnectionAtStartup write FConnectionAtStartup;
      (* Was Packet.BroadcastAllPacketData -- relay every line from the
        cluster to the other multi-op positions, not only the spots.

        ITS ONE READER IS COMMENTED OUT in logpack, so this reaches nothing
        in this build. Carried, not withdrawn, for the reason above. *)
      property BroadcastAllPacketData: boolean
         read FBroadcastAllPacketData write FBroadcastAllPacketData;
      (* New 2026-11-05 (issue 83) -- take a spot's SECTION or STATE from its
        comment (`CW 13 dB 30 WPM CQ NFL`, `POTA KFF-2726 NC +NC`) when the
        band map and the call window colour it as a needed multiplier. Only a
        contest that looks its domestic QTH up in its .dom file is asked
        (TContestBase.UsesDomesticFile); the comment's word counts only if
        THAT file knows it, upper case, first one wins, and what the log or
        the call history already says about the station overrules it. OFF by
        default: a word of prose that is also a section (`OR`, `IN`) cannot be
        told from one. See LogEdit.SpotSectionHint. *)
      property SpotCommentMultiplier: boolean
         read FSpotCommentMultiplier write FSpotCommentMultiplier;
      (* New 2026-11-19 (issue 188) -- CLUSTER AUTO SELF SPOT. Spot this
        station on the cluster by itself, every CLUSTER SELF SPOT INTERVAL
        minutes, while it is running (CQ mode) in a contest whose rules allow
        it (TContestBase.AllowsSelfSpotting). OFF by default, and never in S&P.

        HELP TEXT (for help_en.po -- the catalogues are not edited by the
        change that added this): "Spots your own call on the DX cluster
        automatically, at the interval set by CLUSTER SELF SPOT INTERVAL, while
        you are running (CQ mode). Only in a contest whose rules allow
        self-spotting; ignored otherwise. Off by default." *)
      property AutoSelfSpot: boolean
         read FAutoSelfSpot write FAutoSelfSpot;
      (* New 2026-11-19 (issue 188) -- CLUSTER SELF SPOT INTERVAL, minutes
        between automatic self-spots. Default 10, which is the established
        minimum. A contest that states a longer minimum overrides a shorter
        value here.

        HELP TEXT (for help_en.po): "Minutes between automatic self-spots.
        10 minutes is the established minimum; review the contest's rules
        before changing it. The contest's own minimum, where it states one, is
        never undercut." *)
      property SelfSpotInterval: TSelfSpotMinutes
         read FSelfSpotInterval write FSelfSpotInterval;
   end;

   (*
     THE SCORE SERVER -- where live scores are posted during a contest and
     where the standings are read back.

     BOTH NAMES DERIVE EXACTLY from Score.PostingUrl and Score.ReadingUrl,
     which is why the group is called Score and not Scores or ScoreServer.
   *)
   TScoreSettings = class(TSettingsGroup)
   private
      FPostingUrl: string;
      FReadingUrl: string;
      FPostingUrlDefaultMigrated: boolean;
      FPostingUrlMigratedFrom: string;
      FVerifyServer: boolean;
   public
      constructor Create;
      (* THE ONE-TIME MOVE OFF THE OLD DEFAULT (issue 253, NY4I 2026-11-09).
        Called by TR4WSettings.FromJSON after a load. While
        PostingUrlDefaultMigrated is False, a saved PostingUrl that is EXACTLY
        SCORE_POSTING_OLD_DEFAULT_URL (trimmed, any case) becomes
        SCORE_POSTING_DEFAULT_URL; anything else is left alone. Either way the
        flag is then set, so a later deliberate choice of the old URL is never
        rewritten. A file that already carries the flag True is not touched. *)
      procedure MigrateOldDefaultUrl;
      (* The URL replaced by the migration in THIS load, '' when it did not
        fire. Not published: the loader reads it to log one line. *)
      property PostingUrlMigratedFrom: string read FPostingUrlMigratedFrom;
   published
      (* TRUE ONCE THE OLD-DEFAULT MIGRATION HAS RUN -- bookkeeping, not a
        preference; published only so it is saved with the file. Do not offer
        it to the operator. *)
      property PostingUrlDefaultMigrated: boolean
         read FPostingUrlDefaultMigrated write FPostingUrlDefaultMigrated;
      (* Was Config.GetScoresSeverPostingAddress, a ShortString. The old row
        was ctURL, which CheckCommand treated exactly as a string -- there was
        no validation behind the type. *)
      property PostingUrl: string read FPostingUrl write FPostingUrl;
      (* Was Config.GetScoresSeverReadingAddress. The PostScores window opens
        this in a browser. *)
      property ReadingUrl: string read FReadingUrl write FReadingUrl;
      (* VERIFY THE SCORE SERVER'S CERTIFICATE (issue 256, SCORE VERIFY SERVER).
        ONE choice for the score board, and it governs the POSTING URL: the one
        address TR4W itself sends to. The Reading URL is only opened in the
        operator's browser (which checks its own certificate) and tried by the
        Test button, which asks the global setting alone. True by default and
        for a file saved before the setting existed. It can only lower what the
        global network.verifyServerCertificates master allows; it is never
        shared with other positions. *)
      property VerifyServer: boolean read FVerifyServer write FVerifyServer;
   end;

   (*
     THE TELNET CLUSTER HOST. One setting, and TELNET SERVER derives exactly
     from Telnet.Server.

     NOT TClusterSettings, which holds the policy flags. This is the
     host itself, and it is the one piece of cluster configuration the
     cluster library will eventually claim -- keeping it in its own group
     makes that a move of one property rather than an unpicking.
   *)
   TTelnetSettings = class(TSettingsGroup)
   private
      FServer: string;
      FConsoleLines: TTelnetConsoleLines;
   public
      constructor Create;
   published
      (* Was TelnetServer in uTelnet, a Str50. uTelnet seeds its host list
        from it and preselects it. *)
      property Server: string read FServer write FServer;
      (* TELNET CONSOLE LINES -- the scrollback cap. New in 2026-09-24; it
        migrated from nothing, because nothing trimmed the console at all.
        See TTelnetConsoleLines for where the number came from. *)
      property ConsoleLines: TTelnetConsoleLines
         read FConsoleLines write FConsoleLines;
   end;

   (*
     TR4WSERVER, as this position reaches it -- the multi-op server that
     holds the shared log.

     THREE OF FOUR, AND THE FOURTH IS NAMED SO THE GAP READS AS A DECISION.
     SERVER PASSWORD is ctPassword, and a password cannot leave the array
     yet: LogCfg re-reads every ctPassword and ctCaseSensitive value from the
     ini a second time to put the operator's original case back, and it finds
     them by walking CFGCA BY ADDRESS. A migrated row is not in that walk, so
     the password would silently arrive upper-cased. That wants one mechanism
     built deliberately, not three times.

     ALL THREE NAMES HERE DERIVE EXACTLY, including the long one.
   *)
   TServerSettings = class(TSettingsGroup)
   private
      FAddress: string;
      FPort: TServerPort;
      FAutoSynchronizeLogOnConnect: boolean;
      FPassword: TSecretText;
      FTailcatAddress: TSecretText;
      FUseTailcat: boolean;
      procedure SetTailcatAddress(const aValue: TSecretText);
   public
      constructor Create;
   published
      (* Was ServerAddress in uNet, a str31 holding 'LOCALHOST'. Its old
        ShortString form is why uNet formatted it as @ServerAddress[1] -- a
        pointer into the string's bytes -- which goes with it. *)
      property Address: string read FAddress write FAddress;
      (* Was ServerPort, 1061. The log-synchronise client uses this plus one,
        which is why the bound stops one short of the top of the range. *)
      property Port: TServerPort read FPort write FPort;
      (* Was ServerAutoSynchronizeLogOnConnect (issue #912) -- pull the
        server's log as soon as this position connects. Since Phase 1, C6
        (2026-10-27) "pull" means ADD the QSOs this log lacks, insert only, and
        never replace the log (uGetServerLog); with it off the operator is
        asked, with the count, before anything is added. *)
      property AutoSynchronizeLogOnConnect: boolean
         read FAutoSynchronizeLogOnConnect write FAutoSynchronizeLogOnConnect;
      (* Was ServerPassword in uNet, a Str20 declared 'TR4WSERVER'.

        IT USED TO CROSS THE NETWORK. The row carried crNetwork: 1, so this
        position's server password was synced to the others in the clear, and
        one position could overwrite another's. As TSecretText it is refused
        from a peer and each position holds its own (NY4I, 2026-09-12). *)
      property Password: TSecretText read FPassword write FPassword;
      (* SERVER TAILCAT ADDRESS (issue 293, new, no CFGCA row) -- the string
        a server operator hands a remote position so it can reach the server
        through a Tailcat tunnel from another network. Whether the link USES
        it is UseTailcat below, so an operator who is sometimes at the server's
        own network keeps the address and unticks one box.

        A SECRET, because the string carries the tunnel's pre-shared key: it
        is TSecretText for exactly the reasons Password is -- the vault, not
        the file; refused from a peer; masked in Preferences and in every log
        line (ValueForLog); never captured into a contest log.

        TRIMMED ON SET, because it is pasted and a paste often brings a line
        end. Its length bound (TAILCAT_ADDRESS_MAX_LENGTH) is a registered
        value check, not this setter: a setter cannot refuse, and cutting a
        key short in silence would make it fail with no reason given. *)
      property TailcatAddress: TSecretText
         read FTailcatAddress write SetTailcatAddress;
      (* SERVER USE TAILCAT (issue 293, new, no CFGCA row) -- reach the server
        through the Tailcat tunnel TailcatAddress names, instead of at
        Address. NY4I, 2026-11-12: "we should have a checkbox that states Use
        Tailcat". Off by default. While it is on, Address is not used at all
        (Port still is: it is the server's port inside the tunnel), and an
        empty TailcatAddress is a reported failure to connect, never a quiet
        fall back to Address -- the operator asked for the tunnel. *)
      property UseTailcat: boolean read FUseTailcat write FUseTailcat;
   end;

   (*
     HAMSCORE -- live score posting (default https://hamscore.com/postxml/,
     see HAMSCORE_DEFAULT_URL; a saved old default is migrated once).

     THREE OF FIVE. HAMSCORE USERNAME is ctCaseSensitive and HAMSCORE
     PASSWORD is ctPassword, and both wait on the same case-restoring
     mechanism described on TServerSettings.

     THE GROUP IS SPELLED Hamscore, ONE CAPITAL, ON PURPOSE. The derivation
     splits before a capital that follows a lower-case letter, so HamScore
     would produce 'HAM SCORE ENABLE' and every name would need an alias.
     Spelling the group the way the command spells it costs nothing and
     leaves three exact derivations.
   *)
   THamscoreSettings = class(TSettingsGroup)
   private
      FUrl: string;
      FSendContactInfo: boolean;
      FUsername: TCaseSensitiveText;
      FPassword: TSecretText;
      FUrlDefaultMigrated: boolean;
      FUrlMigratedFrom: string;
      FVerifyServer: boolean;
   public
      constructor Create;
      (* THE ONE-TIME MOVE OFF THE OLD DEFAULT (issue 250, NY4I 2026-11-09).
        Called by TR4WSettings.FromJSON after a load. While UrlDefaultMigrated
        is False, a saved Url that is EXACTLY the old default
        http://scoredistributor.net/ (trimmed, any case) becomes
        HAMSCORE_DEFAULT_URL; anything else is left alone. Either way the
        flag is then set, so a later deliberate choice of the old URL is never
        rewritten. A file that already carries the flag True is not touched. *)
      procedure MigrateOldDefaultUrl;
      (* The URL replaced by the migration in THIS load, '' when it did not
        fire. Not published: the loader reads it to log one line (the model
        has no logger). *)
      property UrlMigratedFrom: string read FUrlMigratedFrom;
   published
      (* TRUE ONCE THE OLD-DEFAULT MIGRATION HAS RUN -- bookkeeping, not a
        preference. It is published only so it is saved with the file, which
        is what makes the migration happen once. Do not offer it to the
        operator. *)
      property UrlDefaultMigrated: boolean
         read FUrlDefaultMigrated write FUrlDefaultMigrated;
      (* Was Config.HamScoreURL. uHamScore fills in the RTC 3.0 default when
        it is empty, and that assignment still works -- it is a property with
        a setter rather than a field, which is the only thing that changed. *)
      property Url: string read FUrl write FUrl;
      // Was Config.HamScoreSendContactInfo -- send each QSO, not just totals.
      property SendContactInfo: boolean
         read FSendContactInfo write FSendContactInfo;
      (* Was Config.HamScoreUsername, a ShortString. EMPTY FALLS BACK TO MY
        CALL, which is why an empty value is meaningful and not merely unset.

        TCaseSensitiveText, so the legacy import puts the operator's own
        capitalisation back -- the ini reader upper-cases a whole line before
        splitting it, which is what made this setting unmovable until the
        keychain work. *)
      property Username: TCaseSensitiveText read FUsername write FUsername;
      (* Was Config.HamScorePassword. TSecretText, so it goes to the keychain
        rather than into settings\tr4w.json, is never sent to a multi-op
        peer, and is masked in Preferences -- four behaviours from one
        declaration. *)
      property Password: TSecretText read FPassword write FPassword;
      (* VERIFY THE HAMSCORE SERVER'S CERTIFICATE (issue 256, HAMSCORE VERIFY
        SERVER). True by default and for a file saved before the setting
        existed. The HamScore upload carries the operator's Basic-auth
        password, which is why a self-signed server elsewhere must not switch
        verification off here too. It can only lower what the global
        network.verifyServerCertificates master allows; read when the uploader
        starts; never shared with other positions. *)
      property VerifyServer: boolean read FVerifyServer write FVerifyServer;
   end;

   (* TMp3Settings WAS HERE -- MP3 RECORDER ENABLE, MP3 PATH, MP3 PLAYER.
     RETIRED 2026-09-19 (NY4I): nothing had read any of the three since the
     recorder and its lame_enc.dll binding were deleted on 2026-09-07, yet
     Preferences bound them and every fresh settings file carried them. The
     names are in uCFG.RETIRED_COMMANDS, so an old ini or .cfg line is
     accepted and ignored. Recording is QSOCapture's job. *)

   (*
     THE PARALLEL-PORT HARDWARE, as far as one flag goes. The three LPT base
     addresses and the three port assignments beside it are ctPortLPT and
     belong to the port identity work, which is deciding what a port IS
     before deciding where its setting lives.
   *)
   (* THE EXTERNAL LOGGER -- the first area to move off CFGCA.

     It went first because it is the smallest COMPLETE case in the tree: three
     settings, no competing structured store, no contest .cfg writes them, no
     multi-op peer sync, and exactly two reading sites.  The UDP and WinKeyer
     groups look similar by reference count and are not: both already have a
     structured store of their own, so moving them is a merge of two models
     rather than a migration of one. *)
   TExternalLoggerSettings = class(TSettingsGroup)
   private
      FApiKey: TSecretText;
      FAccountId, FLogbookId: string;
      FAddress: string;
      FPort: integer;
      FEnabled: boolean;
      FLoggerType: string;
   public
      constructor Create;
   published
      (*
        WHICH LOGGER PROGRAM, AS A TOKEN -- 'NONE', 'DXKEEPER', 'ACLOG',
        'HRD'. Was the global elLogType, an ExternalLoggerType.

        A STRING, AND THE ENUM STAYS WITH THE SUBSYSTEM. NY4I, 2026-09-13:
        the external logger is a subsystem, so its type parameters "are
        strictly supporting the factory objects (just like the radio
        works)" -- and a radio definition holds an opaque RegistryId string
        for exactly this reason. The settings model has no business knowing
        what logger programs exist; the factory does, and it publishes its
        vocabulary here through RegisterSettingAllowedValues.

        EXTERNAL LOGGER, aliased -- the derived name would say it twice.
      *)
      property LoggerType: string read FLoggerType write FLoggerType;
      // Was ExternalLoggerAddress in logstuff.pas, a string[255].
      property Address: string read FAddress write FAddress;
      // Was ExternalLoggerPort.  DXKeeper listens on 52000 plus one.
      property Port: integer read FPort write FPort;
      // Was ExternalLoggerEnabled.
      property Enabled: boolean read FEnabled write FEnabled;
      property ApiKey: TSecretText read FApiKey write FApiKey;
      property AccountId: string read FAccountId write FAccountId;
      property LogbookId: string read FLogbookId write FLogbookId;
   end;

   (* THE DXLAB SPOT COLLECTOR BRIDGE.  One setting; the group exists because
     the property PATH is what derives the legacy command name, so
     SpotCollector.Enabled is what gives 'SPOT COLLECTOR ENABLED'. *)
   TSpotCollectorSettings = class(TSettingsGroup)
   private
      FEnabled: boolean;
   published
      property Enabled: boolean read FEnabled write FEnabled;
   end;

   (* QSORDER, the QSO recorder on this computer (issue 575). Port is where its
     own page answers; Play recording asks it there. *)
   TQsorderSettings = class(TSettingsGroup)
   private
      FPort: TQsorderPort;
   public
      constructor Create;
   published
      property Port: TQsorderPort read FPort write FPort;
   end;

   (* RADIO TCP SERVER PORT WAS HERE, as Radio.TcpServerPort, until
     2026-11-01 (NY4I). It named a TCP server TR4W would run for radio
     clients, and nothing read it -- not in this tree, and not in D7, where it
     was a CFGCA row and a typed constant with no reader. A radio's OWN network
     port is per radio, TRadioDefinition.TCPPort in uRadioConfigStore. The name
     is in uCFG.RETIRED_COMMANDS; an old settings file's Radio member is
     ignored by the de-streamer and dropped by the next save. *)

   (* THE YCCC SO2R+ BOX.  Yccc.So2rEnable derives 'YCCC SO2R ENABLE'. *)
   TYcccSettings = class(TSettingsGroup)
   private
      FSo2rEnable: boolean;
      FHeadphoneLatch: boolean;
      FSplitStereo: boolean;
      procedure SetSo2rEnable(aValue: boolean);
      procedure SetHeadphoneLatch(aValue: boolean);
      procedure SetSplitStereo(aValue: boolean);
   published
      property So2rEnable: boolean read FSo2rEnable write SetSo2rEnable;
      (* TR4W'S OWN, unlike the headphone mode and the blend, which the box keeps: it has
        no command for these two (NY4I, 2026-12-29). uYCCCSO2R.YCCCStateToSend. *)
      property HeadphoneLatch: boolean read FHeadphoneLatch write SetHeadphoneLatch;
      property SplitStereo: boolean read FSplitStereo write SetSplitStereo;
   end;

   (* THE MMTTY GROUP IS GONE (issue 460 stage 5, 2026-12-13).  Its one
     property, Mmtty.Engine (MMTTY ENGINE), was the PATH of the MMTTY
     executable, and it became Digital.ProgramPath: the program of WHICHEVER
     digital engine is selected.  NY4I typed fldigi.exe into it on the bench
     and TR4W ran it with MMTTY's '-t -s -u -r'.  The old name MMTTY ENGINE is
     a second name (AlsoKnownAs) and the old JSON member Mmtty.Engine is read
     by CarryFormerMmttyEngine when the new one is empty; the next save drops
     it, because no property carries it. *)

   (* THE DIGITAL SEND ENGINE AND ITS OPTIONS -- NEW 2026-12-12 (issue 460,
     stage 3).

     Engine is NOT the program's path: that is ProgramPath (DIGITAL PROGRAM
     PATH, formerly MMTTY ENGINE -- MainUnit prompts for it when it is empty,
     uDigitalProgramLaunch starts it with the engine's own arguments).
     Engine here is the choice, MMTTY or
     FLDIGI (DIGITAL_ENGINE_SPELLINGS), default MMTTY (NY4I). An unknown
     spelling -- a hand-edited file bypasses the vocabulary -- is read as MMTTY
     by uDigitalEngineSelect.

     CutNumbers and LeadingZeroCharacter are the DIGITAL counterparts of the CW
     expander's SHORT INTEGERS and LEADING ZERO CHARACTER (NY4I: options in
     digital, defaults cut numbers OFF and '0'). The digit map a cut number
     uses is still Cw.Short0/1/2/9, and the pad width is still Cw.LeadingZeros
     -- see LogSend.SerialNumberText. Speed has no digital counterpart: a
     {SPEED..} word changes nothing in Digital mode.

     FldigiHost / FldigiPort: where fldigi's XML-RPC server listens (fldigi's
     own default, 127.0.0.1:7362). Read by the fldigi engine when it is built.

     Station settings, NOT in SHARED_WITH_PEERS: which program one station
     sends through is that station's business. *)
   TDigitalSettings = class(TSettingsGroup)
   private
      FEngine: string;
      FCutNumbers: boolean;
      FLeadingZeroCharacter: AnsiChar;
      FFldigiHost: string;
      FFldigiPort: TFldigiPort;
      FProgramPath: string;
      FRightClickSendsEnter: boolean;
      FMmttyOwnsPttPort: boolean;
      procedure SetEngine(const aValue: string);
      procedure SetMmttyOwnsPttPort(aValue: boolean);
      procedure SetFldigiHost(const aValue: string);
      procedure SetFldigiPort(aValue: TFldigiPort);
   public
      constructor Create;
   published
      (* A SETTER, so uSettingsEffects' token arm re-selects the engine
        whenever the value changes -- a load, Preferences, a .cfg line. *)
      (* THE NAME IS LOAD-BEARING (2026-12-13, NY4I: "rename"). The file
        restores published properties in ALPHABETICAL order (fpjsonrtti builds
        its list with rttiutils.TPropInfoList, Sorted = True), and selecting
        the engine builds it from FldigiHost and FldigiPort. 'Engine' sorted
        BEFORE both, so the engine was built from the defaults and rebuilt.
        'SelectedEngine' sorts after them. Keep it after 'FldigiPort'. *)
      property SelectedEngine: string read FEngine write SetEngine;
      property CutNumbers: boolean read FCutNumbers write FCutNumbers;
      property LeadingZeroCharacter: AnsiChar
         read FLeadingZeroCharacter write FLeadingZeroCharacter;
      (* SETTERS TOO (found 2026-12-13 by the stand-in fldigi on the GUI VM:
        a saved port was ignored at every start).  The file used to load the
        engine BEFORE these two, so it was built from the defaults and nothing
        rebuilt it.  A change after the engine exists (Preferences) re-selects
        it as SelectedEngine does; the engine reads host and port only when it
        is built. *)
      property FldigiHost: string read FFldigiHost write SetFldigiHost;
      property FldigiPort: TFldigiPort read FFldigiPort write SetFldigiPort;
      (* The digital program's executable, '' = start nothing (issue 460
        stage 5).  Started by uDigitalProgramLaunch when the MMTTY window
        opens, with the selected engine's arguments (uDigitalProgram). *)
      property ProgramPath: string read FProgramPath write FProgramPath;
      (* DIGITAL RIGHT CLICK SENDS ENTER (issue 460, 2026-12-13): a plain
        right-click in the Digital window runs the main window's Enter
        (uDigitalForm); Shift or Ctrl with it opens the window's menu, where
        the option is ticked.  Default off: a right-click opens the menu. *)
      property RightClickSendsEnter: boolean
         read FRightClickSendsEnter write FRightClickSendsEnter;
      (* DIGITAL MMTTY OWNS PTT PORT (2026-12-17): WHO OPENS THE PTT PORT.
        MMTTY opens the port named in ITS OWN setup and TR4W already holds its
        keyer and CAT ports, so a second opener gets "Access is denied".  OFF
        (the default): TR4W keys the radio's PTT itself, from MMTTY's PTT
        events, and MMTTY is told to open no PTT port.  ON: MMTTY opens and
        keys the port it was configured with, and TR4W keys nothing for it.
        A SETTER, so a change while MMTTY runs rewrites the shared memory and
        sends RXM_UPDATECOM (uSettingsEffects). *)
      property MmttyOwnsPttPort: boolean
         read FMmttyOwnsPttPort write SetMmttyOwnsPttPort;
   end;

   (*
     THE BAND MAP'S DISPLAY FILTERS -- eight booleans that decide what the band
     map shows, and the first group in this unit whose settings have a SIDE
     EFFECT.

     ALL EIGHT CARRIED crP: 1 IN CFGCA, which is @DisplayBandMap: changing any
     of them has to redraw the window or the operator sees the old contents
     until something else happens to repaint it.  That is what the setters do,
     and it is why this group went next -- the groups migrated before it are all
     inert values, so none of them could prove the mechanism.

     THE SETTER REPLACES TWO SEPARATE MECHANISMS, not one.  A config file went
     through CheckCommand and got the crP handler; the band map's own menu
     toggles went through ToggleAndRepaint, a helper that took the global by
     var and called RequestRepaint itself.  Both spellings of "and now redraw"
     collapse into the property.
   *)
   TBandMapSettings = class(TSettingsGroup)
   private
      FAllBands: boolean;
      FAllModes: boolean;
      FCallWindowEnable: boolean;
      FDisplayCQ: boolean;
      FDisplayGhz: boolean;
      FDupeDisplay: boolean;
      FFilterOutDigital: boolean;
      FCenterOnRadio: boolean;
      FSortByBeamHeading: boolean;
      FMultsOnly: boolean;
      FSo2rDisplay: boolean;
      FDisplayLimit: TBandMapDisplayLimit;
      FItemHeight: TBandMapItemHeight;
      FDecayTime: TBandMapDecayTime;
      FGuardBand: TBandMapGuardBand;
      FItemWidth: TBandMapItemWidth;
      FSize: TBandMapSize;
      FSplitMode: BandMapSplitModeType;
      FWorkedMultColor: string;
      FWorkedMultLimit: TBandMapWorkedMultLimit;
      FSelectionColor: string;
      FDupeColor: string;
      FMultColor: string;
      FActiveBandColor: string;
      FOtherBandColor: string;
      FVfoMarkerColor: string;
      FClickGoesToExchange: boolean;
      FSpecialCalls: TStrings;
      FSpecialCallColor: string;
      FSpecialCallBonusStations: boolean;
      procedure SetSplitMode(aValue: BandMapSplitModeType);
      procedure SetWorkedMultColor(const aValue: string);
      procedure SetWorkedMultLimit(aValue: TBandMapWorkedMultLimit);
      procedure SetAllBands(aValue: boolean);
      procedure SetAllModes(aValue: boolean);
      procedure SetCallWindowEnable(aValue: boolean);
      procedure SetDisplayCQ(aValue: boolean);
      procedure SetDisplayGhz(aValue: boolean);
      procedure SetDupeDisplay(aValue: boolean);
      procedure SetFilterOutDigital(aValue: boolean);
      procedure SetCenterOnRadio(aValue: boolean);
      procedure SetSortByBeamHeading(aValue: boolean);
      procedure SetMultsOnly(aValue: boolean);
      procedure SetSo2rDisplay(aValue: boolean);
      procedure SetDisplayLimit(aValue: TBandMapDisplayLimit);
   public
      constructor Create;
      destructor Destroy; override;
   published
      // Was BandMapAllBands in logwind.pas.  Show spots from every band.
      property AllBands: boolean read FAllBands write SetAllBands;
      // Was BandMapAllModes.
      property AllModes: boolean read FAllModes write SetAllModes;
      (* Was BandMapCallWindowEnable in logstuff.pas -- the one of the eight
        that did NOT live in logwind.pas, and one of the three whose default
        is True. *)
      property CallWindowEnable: boolean read FCallWindowEnable write SetCallWindowEnable;
      // Was BandMapDisplayCQ.
      property DisplayCQ: boolean read FDisplayCQ write SetDisplayCQ;
      (* Was BandMapDisplayGhz in uBandmap.pas.  Renders above 1 GHz in GHz
        rather than MHz (N4AF, 4.42.8). *)
      property DisplayGhz: boolean read FDisplayGhz write SetDisplayGhz;
      // Was BandMapDupeDisplay.
      property DupeDisplay: boolean read FDupeDisplay write SetDupeDisplay;
      (* BAND MAP FILTER OUT DIGITAL (issue 73): hide the spots that are
        digital, so CW and phone remain. Default False -- every spot shows, as
        before. Whether a spot IS digital is uDXSpotParse.SpotIsDigital. *)
      property FilterOutDigital: boolean read FFilterOutDigital write SetFilterOutDigital;
      (* BAND MAP CENTER ON RADIO (issue 246): keep the view scrolled so the
        column holding the first spot above the radio's frequency is in the
        middle. Default False. The view is not moved while the band map has
        focus, and the setting does nothing in beam-heading order. *)
      property CenterOnRadio: boolean read FCenterOnRadio write SetCenterOnRadio;
      (* BAND MAP SORT BY BEAM HEADING (issue 82; NY4I, 2026-12-25): order the
        map by each spot's own heading, 0 to 359, spots with no heading last.
        Default False. While on, the display limit keeps the N spots nearest
        the beam and centring on the radio is off.
        NEXTBANDMAP steps in this order (issue 406), and the outline moves to
        the spot the beam is on (issue 405): by the rotator's reported heading
        when there is a fresh one, though which spots the limit keeps follows
        the commanded heading. *)
      property SortByBeamHeading: boolean read FSortByBeamHeading write SetSortByBeamHeading;
      // Was BandMapMultsOnly.
      property MultsOnly: boolean read FMultsOnly write SetMultsOnly;
      // Was BandMapSO2RDisplay.
      property So2rDisplay: boolean read FSo2rDisplay write SetSo2rDisplay;

      (* The MOST spots the map will show.  Was BandMapDisplayLimit, and it
        carried crP: 1 -- so it redraws, and its setter says so.  A CEILING
        since issue 65: the band map shows the smaller of this and what fits
        in its window (uBandMapOrder.EffectiveDisplayLimit). *)
      property DisplayLimit: TBandMapDisplayLimit read FDisplayLimit write SetDisplayLimit;
      (* Was the global BandMapSplitMode in logwind -- how a split-mode spot
        is placed: by the cutoff frequency, or always as phone.

        BAND MAP SPLIT MODE, which derives exactly. Its row carried crP: 1,
        the band-map redraw, so its setter raises like DisplayLimit's. *)
      property SplitMode: BandMapSplitModeType
         read FSplitMode write SetSplitMode;
      (* THE COLOUR OF A BACKUP-WANTED SPOT -- BAND MAP WORKED MULT COLOR
        (issue 12). A spot whose multiplier is worked fewer times than BAND MAP
        WORKED MULT LIMIT (but at least once), on a call that is not a dupe: the
        band map paints its M in this colour. New to the program (there was no
        colour setting for the red M or the D, which the band map draws red and
        yellow).

        A TOKEN, on ALERT COLOR's pattern: the spellings are VC's
        tr4wColorsSA, registered from uCFG as the allowed values, so the
        default is written out as 'ORANGE' rather than reaching VC from here. *)
      property WorkedMultColor: string read FWorkedMultColor write SetWorkedMultColor;
      (* BAND MAP WORKED MULT LIMIT (issue 12, NY4I 2026-11-07): the number of
        credited, non-dupe workings of a multiplier after which a spot shows no
        M. Counted the way the contest counts its multipliers -- per band and
        mode where it does. Default 1: the M goes at the first working, as it
        always has; 2 shows an orange M after the first. *)
      property WorkedMultLimit: TBandMapWorkedMultLimit read FWorkedMultLimit write SetWorkedMultLimit;

      (* THE BAND MAP'S COLOUR ROLES -- issue 59 (NY4I, 2026-11-15: "This list
        is correct"). Each names what it colours, not a colour, and defaults
        to the colour the band map drew it in before, so nothing changes until
        the operator picks: the selected spot (the system highlight), the dupe
        fill (yellow), the multiplier fill (red, fading to white), the
        frequency field on the active band (blue) and on another band
        (silver), and the VFO marker (red). Tokens on WorkedMultColor's
        pattern -- VC's tr4wColorsSA, registered from uCFG as the allowed
        values, so each default is written out here rather than reaching VC.
        The roles' defaults and their resolution are uSpots.BandMapRoleColor.

        THE VFO MARKER (issue 65, NY4I 2026-11-19: "a plus b") is drawn
        twice in this colour: the frequency field of a spot within GuardBand
        of the radio, and an outline round the one spot nearest the radio --
        in beam-heading order, round the spot closest to the beam (issue 405,
        uBandMapOrder.BeamOutlineRow). Neither is the selection. *)
      property SelectionColor: string read FSelectionColor write FSelectionColor;
      property DupeColor: string read FDupeColor write FDupeColor;
      property MultColor: string read FMultColor write FMultColor;
      property ActiveBandColor: string read FActiveBandColor write FActiveBandColor;
      property OtherBandColor: string read FOtherBandColor write FOtherBandColor;
      property VfoMarkerColor: string read FVfoMarkerColor write FVfoMarkerColor;

      (* THE THREE BELOW CARRIED crP: 0 AND crJ: 1 -- no redraw, restart
        required -- so they are plain field writes with no notification.

        They apply all the same: the band map lays its grid out at every
        redraw, and Preferences asks for one when it saves (issue 528). *)
      // Was BandMapItemHeight in uBandmap.pas.
      property ItemHeight: TBandMapItemHeight read FItemHeight write FItemHeight;
      (* Was the global BandMapDecayTime in logwind.pas. BAND MAP DECAY
        TIME derives exactly, so no alias.

        ITS crA HOOK WAS DEAD. F_BAND_MAP_DECAY_TIME's entire body is
        commented out and it returns True -- the two lines that once
        derived a multiplier and divided by it are gone. So this needs no
        setter side effect, and AdditionalProcsArray entry 5 now has no
        user. Its crP was 1, the band map redraw; Preferences asks for that
        when it saves. *)
      property DecayTime: TBandMapDecayTime read FDecayTime write FDecayTime;
      (* Was the global BandMapGuardBand in logwind.pas, in Hz. BAND MAP
        GUARD BAND derives exactly, so no alias. Zero means no guard band:
        every 'is this spot near that one' test degenerates to an exact
        frequency match, which is what the program has always done when
        nobody set it. *)
      property GuardBand: TBandMapGuardBand read FGuardBand write FGuardBand;
      // Was BandMapItemWidth in uBandmap.pas.
      property ItemWidth: TBandMapItemWidth read FItemWidth write FItemWidth;
      // Was BandMapSize in VC.pas.
      property Size: TBandMapSize read FSize write FSize;
      (* BAND MAP CLICK GOES TO EXCHANGE (issue 185, NY4I 2026-11-22: "an
        option under BAND MAP"; option A). When True, tuning to a spot that
        puts its call in the call window -- a band map double-click,
        NEXTBANDMAP, any uBandmap.TuneRadioToSpot caller -- leaves the cursor
        in the EXCHANGE window. Focus only: the exchange is NOT filled (that
        is option B, open with issue 202). DEFAULT FALSE, which is D7's
        behaviour: the cursor stays in the call window. The decision is
        uBandmap.SpotTuneFocusesExchange. No setter: read at each tune.
        Last in the group so existing members keep their order in the file. *)
      property ClickGoesToExchange: boolean
         read FClickGoesToExchange write FClickGoesToExchange;
      (* THE SPECIAL CALLS (NY4I, 2026-12-20): stations the operator wants
        picked out in the telnet window and on the band map -- a friend, a
        club station. One entry per line, "CALL" or "CALL note", the call
        reduced to its base call (uSpecialCalls). A STREAMED LIST, ON
        TRotatorSettings.Presets' PATTERN: it is not a command, so it has no
        name in the vocabulary and no help entry; Preferences and the
        right-click on a spot edit it and save. Empty by default. Last in the
        group so existing members keep their order in the file. *)
      property SpecialCalls: TStrings read FSpecialCalls;
      (* BAND MAP SPECIAL CALL COLOR -- the fill behind a special call, a
        tr4wColorsSA spelling, the band map's other colour roles' pattern
        (uSpots.BandMapRoleColor). MAGENTA: none of the other roles' defaults
        (highlight, yellow, red, blue, silver, red) and not the worked-mult
        orange. *)
      property SpecialCallColor: string read FSpecialCallColor write FSpecialCallColor;
      (* BAND MAP SPECIAL CALL BONUS STATIONS (default OFF): also pick out a
        QSO party's bonus stations -- the stations the contest's class
        declares (TContestBase.BonusStations) -- while this band and mode of
        one would still earn the bonus. They need not be in SpecialCalls; the
        decision is uSpecialCallStatus. *)
      property SpecialCallBonusStations: boolean
         read FSpecialCallBonusStations write FSpecialCallBonusStations;
   end;

   (*
     WHICH CLASSES OF BAND ARE IN PLAY -- HF, the WARC bands (30/17/12m), and
     VHF and up.

     THESE THREE ARE NOT A DISPLAY FILTER, and the difference is the reason
     they are their own group rather than more properties on TBandMapSettings.
     Two of the three carry crP: 1 in CFGCA, the band map redraw, which makes
     them look like band map settings from the array.  They are not: they also
     REFUSE A BAND CHANGE (logstuff.pas, at four sites) and decide which band
     columns the main window shows.  Grouping them by their redraw hook would
     have filed a rule of the contest under a display filter.

     That is the argument for a setter over a hook index, stated against a real
     row: the index says only "redraw the band map", so it cannot tell you the
     setting also refuses a band change, and it therefore invites exactly that
     mis-grouping.

     THE CONTEST WRITES THEM.  FCONTEST assigns all three when a contest is
     selected.  An earlier draft of the migration plan held them back for that
     reason, as "contest properties wearing a settings costume"; that line was
     withdrawn (NY4I, 2026-08-16) -- every parameter belongs in the registry,
     and WHO WRITES a value is a separate question from WHERE IT LIVES.

     THE GLOBALS THEY REPLACE WERE SPELLED INCONSISTENTLY -- HFBandEnable but
     VHFBandsEnabled and WARCBandsEnabled, singular Band against plural Bands.
     uSettingsDeclarations already carried a note that this makes a naive grep
     under-report them.  Three properties on one object cannot drift that way.
   *)
   (*
     BANDS ARE A CONTEST PARAMETER, NOT A STATION SETTING.

     NY4I, 2026-09-11: "it's false by default, but set in the contest
     config. If the user changes it, that goes into the contest config in
     the database. So it never actually gets written to the json file?
     Same for all contest parameters including vhf enabled."

     THIS GROUP'S OWN CONSTRUCTOR ALREADY ADMITTED THE PROBLEM: "FCONTEST
     overwrites all three the moment a contest loads." So the copy in
     settings\tr4w.json was never the value in force -- it was a value
     that got overwritten seconds later, which is harmless until it is
     written BACK. Preferences saves the whole settings object on every
     applied change, so loading a contest that enables WARC and then
     changing any unrelated setting made that contest's choice the
     station's default, permanently. In the old world the global was
     re-set per contest every time and nothing stuck.

     A contest-scoped group is EXCLUDED FROM THE JSON ENTIRELY (see
     TR4WSettings.ToJSON) and captured into the contest database with
     source 'contest' (see uLogStore.CaptureConfiguration). The contest is
     where it came from and the contest is where a change to it belongs.

     HF STAYS TRUE BY DEFAULT while the other two are False. The default
     is nearly unobservable -- FCONTEST assigns all three before anything
     reads them -- but "nearly" is the wrong thing to gamble a band plan
     on, and a False HF default would mean no HF bands at all in the
     window where it IS observable.
   *)
   TBandSettings = class(TSettingsGroup)
   private
      FHfEnabled: boolean;
      FVhfEnabled: boolean;
      FWarcEnabled: boolean;
      procedure SetHfEnabled(aValue: boolean);
      procedure SetVhfEnabled(aValue: boolean);
      procedure SetWarcEnabled(aValue: boolean);
   public
      constructor Create;
      class function IsContestScoped: boolean; override;
   published
      // Was HFBandEnable in logdupe.pas.
      property HfEnabled: boolean read FHfEnabled write SetHfEnabled;
      // Was VHFBandsEnabled in logwind.pas.
      property VhfEnabled: boolean read FVhfEnabled write SetVhfEnabled;
      // Was WARCBandsEnabled in logwind.pas.
      property WarcEnabled: boolean read FWarcEnabled write SetWarcEnabled;
   end;

   (*
     PUSH TO TALK.

     THE FIRST GROUP TO COME OFF THE `Config` RECORD, and that record's own
     header asked for it: "leaves exactly one place to change when the applier
     stops being CheckCommand.  That last step is what finally removes the
     address-taking, and it cannot happen until the rows have moved."  This is
     that step, for five of its seventy-one rows.

     WHY Config HAD TO BE A RECORD, and why it no longer does.  CFGCA is a
     const array holding the ADDRESS of each setting, so the storage had to be
     statically addressable -- `@Config.PTTEnable` resolves at link time and
     `@SomeObject.Property` cannot.  The record was never the design; it was
     the shape the array forced.  A published property needs no address at
     all.

     NO HOOKS ON ANY OF THE FIVE -- crP, crA, crJ and crC are all zero -- so
     these are plain field writes.  A setter that notified would be inventing
     a side effect none of them ever had.
   *)
   TPttSettings = class(TSettingsGroup)
   private
      FEnable: boolean;
      FLockout: boolean;
      FViaCommands: boolean;
      FNoPollDuring: boolean;
      FTurnOnDelay: TPttTurnOnDelay;
      FTxInhibitBeep: boolean;
   public
      constructor Create;
   published
      // Was Config.PTTEnable.
      property Enable: boolean read FEnable write FEnable;
      // Was Config.PTTLockout.
      property Lockout: boolean read FLockout write FLockout;
      (* Was Config.PTTViaCommand -- SINGULAR in the record, while the config
        command has always been PTT VIA COMMANDS.  The property takes the
        command's spelling, which is the one an operator has typed and the one
        another station sends. *)
      property ViaCommands: boolean read FViaCommands write FViaCommands;
      (* Was Config.NoPollDuringPTT.  The only one of the five whose legacy
        name does not derive -- it reads NO POLL DURING PTT, putting the group
        last -- so it carries an alias.  See BuildCommandMap. *)
      property NoPollDuring: boolean read FNoPollDuring write FNoPollDuring;
      // Was Config.PTTTurnOnDelay, in milliseconds.
      property TurnOnDelay: TPttTurnOnDelay read FTurnOnDelay write FTurnOnDelay;
      (* NEW, issue #97 (2026-10-26): beep once when a key-up starts on a
        radio that reports it will not radiate (a K4 in TX test mode).  Off
        by default; the red indicator and the status line are always shown.
        It goes through DoABeep, so BEEP ENABLE -- the master audible cue --
        must also be on.  No setter: it is read at the key-up. *)
      property TxInhibitBeep: boolean read FTxInhibitBeep write FTxInhibitBeep;
   end;

   (*
     THE PADDLE -- the operator's own key, as distinct from the keyer that
     sends messages.

     THREE OF THE FOUR DEFAULTS ARE LOAD-BEARING AND ONE IS A TRAP.

       PaddleSpeed 0 IS MEANINGFUL.  It does not mean "unset" and it is not
       the zero a record starts with: it means the paddle follows the keyboard
       speed.  uTestConfigDefaults pins it with the note "so nobody fixes it
       to a plausible 25 WPM", and that warning travels with it here.

       MonitorTone 0 is silence and PttHoldCount 0 drops PTT between
       characters, which on an amplifier is hot switching.  Neither is a
       compile error and neither announces itself.

     SWAP PADDLES IS IN THIS GROUP BUT NOT IN ITS NAME, so it carries an
     alias.  It belongs here -- it is a property of how the paddle is wired --
     and the legacy command reads SWAP PADDLES, subject last, which no
     property path produces.
   *)
   TPaddleSettings = class(TSettingsGroup)
   private
      FSwap: boolean;
      FSpeed: TPaddleSpeed;
      FMonitorTone: TPaddleMonitorTone;
      FPttHoldCount: TPaddlePttHoldCount;
   public
      constructor Create;
   published
      // Was Config.SwapPaddles. Answers to SWAP PADDLES -- see BuildCommandMap.
      property Swap: boolean read FSwap write FSwap;
      (* Was Config.PaddleSpeed.  ZERO MEANS FOLLOW THE KEYBOARD SPEED and is
        the default; it is not an unset value. *)
      property Speed: TPaddleSpeed read FSpeed write FSpeed;
      // Was Config.PaddleMonitorTone, in Hz.
      property MonitorTone: TPaddleMonitorTone read FMonitorTone write FMonitorTone;
      // Was Config.PaddlePTTHoldCount, in dit counts.
      property PttHoldCount: TPaddlePttHoldCount read FPttHoldCount write FPttHoldCount;
   end;

   (*
     CW -- BUT ONLY THE HALF THE SESSION DOES NOT MUTATE.

     THE CW COMMANDS SPLIT IN TWO, and uConfigValues already said so before
     this move: "THE SESSION MUTATES THEM... So the stored value is what the
     session STARTS with; a change made while operating is not written back.
     That was already true and simply undocumented."

     The five here are ordinary settings -- set them, they stay set.

     THE OTHER FIVE ARE DELIBERATELY LEFT IN CFGCA FOR NOW: CW ENABLE, CW TONE,
     FARNSWORTH ENABLE, FARNSWORTH SPEED and WEIGHT. Weight, FarnsworthEnable
     and FarnsworthSpeed are changed by CW-buffer control codes mid-message
     (LOGK1EA), and CWEnable and CWTone by live keystrokes. A published
     property is STREAMED, so moving them as they stand would silently start
     persisting a mid-contest adjustment -- turning "the speed I nudged for one
     message" into the speed the station starts with tomorrow. That is a
     behaviour change, not a migration.

     CW ENABLE already shows the shape the other four need: the configured
     value is Config.CWEnable and the live gate is the separate global
     CWEnabled, which Alt-K toggles and LogCfg mirrors after each config read.
     Splitting the remaining four the same way is a decision for NY4I, and it
     is why this batch is five rather than ten. WEIGHT additionally needs a
     real-typed property with x10-scaled bounds, which the model has no support
     for yet.

     NO HOOKS ON ANY OF THE FIVE -- crP, crA, crJ and crC are all zero -- so
     these are plain field writes, as TPttSettings is.
   *)
   TCwSettings = class(TSettingsGroup)
   private
      FEnable: boolean;
      FTone: TCwTone;
      FFarnsworthEnable: boolean;
      FFarnsworthSpeed: TCwFarnsworthSpeed;
      FWeight: double;
      FCodeSpeed: TCwCodeSpeed;
      FStereoPinHigh: boolean;
      FTimingLog: boolean;
      FCtSpacing: boolean;
      FAllMessagesChainable: boolean;
      FSpeedFromDatabase: boolean;
      FKeypadMemories: boolean;
      FSendCompleteFourLetterCall: boolean;
      FTuneWithDits: boolean;
      FShortIntegers: boolean;
      FStartSendingNowKey: Char;
      FShort0: AnsiChar;
      FShort1: AnsiChar;
      FShort2: AnsiChar;
      FShort9: AnsiChar;
      FLeadingZeroCharacter: AnsiChar;
      FIncludeFKeyNumber: boolean;
      FQuestionMarkChar: Char;
      FSlashMarkChar: Char;
      FSpeedIncrement: TCwSpeedIncrement;
      FDitDahRatio: TCwDitDahRatio;
      FLeadingZeros: TCwLeadingZeros;
      FAutoSendCharacterCount: TAutoSendCharacterCount;
      procedure SetAutoSendCharacterCount(aValue: TAutoSendCharacterCount);
      (* ISSUE 487: the three whose session value is PUSHED by a saved change
        (uSettingsEffects -> LogCW.ApplySavedCWEnable / ApplySavedCodeSpeed,
        LogSubs2.SetStereoPinState). Only on a change, as every setter here. *)
      procedure SetEnable(aValue: boolean);
      procedure SetCodeSpeed(aValue: TCwCodeSpeed);
      procedure SetStereoPinHigh(aValue: boolean);
   public
      constructor Create;
   published
      (* Was Config.CodeSpeedIncrement -- how many words a minute the speed
        keys move. CW SPEED INCREMENT, which derives exactly. *)
      property SpeedIncrement: TCwSpeedIncrement
         read FSpeedIncrement write FSpeedIncrement;
      (* Was Config.tDitDahRatio -- the dit-to-dah length ratio in TENTHS,
        so 3 is the textbook 1:3. LOGK1EA multiplies by 10 to get the element
        length, which is where the tenths live. Serial keying only: a
        WinKeyer, a YCCC box or CW-by-CAT keep their own timing.

        DIT DAH RATIO, aliased -- the command name carries no CW. *)
      property DitDahRatio: TCwDitDahRatio
         read FDitDahRatio write FDitDahRatio;
      (* Was Config.LeadingZeros -- how many digits a sent serial number is
        padded to. LEADING ZEROS, aliased for the same reason. *)
      property LeadingZeros: TCwLeadingZeros
         read FLeadingZeros write FLeadingZeros;
      (* Was the global AutoSendCharacterCount in logwind.

        HOW MANY CHARACTERS OF A CALLSIGN TRIGGER AUTOMATIC SENDING, and 0
        means the feature is off. AUTO SEND CHARACTER COUNT, aliased.

        THE SETTER IS WHY THIS ONE NEEDED THINKING ABOUT. It was
        CommandsProcArray[4], UpadateAutoSend, which DERIVES AutoSendEnable
        from it -- and that flag is live state the operator also toggles from
        the keyboard, so it cannot just be replaced by asking the count. The
        derivation runs whenever the count changes, and nothing else touches
        the flag. *)
      property AutoSendCharacterCount: TAutoSendCharacterCount
         read FAutoSendCharacterCount write SetAutoSendCharacterCount;
      // Was Config.AllCWMessagesChainable. ALL CW MESSAGES CHAINABLE.
      (* THE FIVE THE SESSION MUTATES, and the reason they are here at last.

        Each of these is TWO things wearing one name: what the operator
        CONFIGURED, and what the session is doing right now. A CW control code
        changes the weight mid-message; Alt-K toggles the transmit gate; the
        speed keys nudge WPM. The row wrote the live value, so there was
        nowhere to keep the configured one.

        THE SPLIT IS CW ENABLE'S, GENERALISED. Config.CWEnable (deleted by
        issue 487) was already the configured value and CWEnabled the live gate, mirrored by LogCfg after
        every config read. These five follow it exactly: the property is what
        is saved and what a fresh session starts from, the global is what the
        session mutates, and nothing writes back.

        WITHOUT THE SPLIT, MIGRATING THEM WOULD PERSIST A MID-CONTEST NUDGE --
        a published property is streamed -- which uSettingsModel's own note
        called a behaviour change rather than a migration. It was right.

        ISSUE 487 (2026-12-20): the copies are gone or pushed. CW TONE has no
        copy -- its readers ask LogCW.CWToneNow, which is this value unless the
        session muted the monitor. CW ENABLE, CODE SPEED and STEREO PIN HIGH
        keep a SESSION value (CWEnabled, CodeSpeed, StereoPinState: Alt-K, the
        speed keys, CW SPEED SYNC and the stereo key change them and must not
        save them), and a CHANGE of the setting pushes into it at once through
        the setter -> uSettingsEffects. Config.CWEnable is gone: it was a
        second copy of the session gate, and Alt-K wrote it too. *)
      property Enable: boolean read FEnable write SetEnable;
      property Tone: TCwTone read FTone write FTone;
      property FarnsworthEnable: boolean
         read FFarnsworthEnable write FFarnsworthEnable;
      property FarnsworthSpeed: TCwFarnsworthSpeed
         read FFarnsworthSpeed write FFarnsworthSpeed;
      (* WEIGHT IS A REAL, the only one in the model. Its row carried
        crMin: 5 / crMax: 15 against a value the operator writes as 1.0 to
        3.0 -- the bounds were x10 and the row compared them against the
        UNSCALED value, so 1.0 was outside its own range and 5.0 was inside.
        A double with a registered check keeps the spelling and fixes the
        comparison. *)
      property Weight: double read FWeight write FWeight;
      property CodeSpeed: TCwCodeSpeed read FCodeSpeed write SetCodeSpeed;
      (* WHICH WAY THE HEADPHONE SPLIT STARTS.

        THE SAME LIVE/CONFIGURED SPLIT as the five above: ToggleStereoPin
        inverts the global on a keystroke and YCCCSetStereo reads it, so the
        global is session state and this is what a fresh session starts from.

        IT SURVIVED THE PARALLEL PORT, which is worth saying: its companion
        STEREO CONTROL PIN named an LPT pin and went with the hardware, while
        this describes what the operator WANTS and the YCCC box delivers it.

        STEREO PIN HIGH, aliased -- the derived name would say CW first. *)
      property StereoPinHigh: boolean
         read FStereoPinHigh write SetStereoPinHigh;
      (* CW TIMING LOG (2026-12-15). When True, every CPU-keyer (DTR/RTS)
        CW thread run records each element's line-call and sleep times and,
        after PTT drops, writes cwtiming-<UTC>.csv beside tr4w.log plus one
        INFO summary line. A measuring instrument for "the CW is uneven"
        reports: off by default, no effect on a WinKeyer, YCCC or CW-by-CAT.
        Read once at the start of each run (LOGK1EA.StartCWTimingRun); the
        file format and its caveats are in uCWTimingLog. *)
      property TimingLog: boolean read FTimingLog write FTimingLog;
      (* CW CT SPACING (NY4I, 2026-12-17). The word space the CPU keyer
        (DTR/RTS) puts in for a space: 6 dits when True (contest spacing, as
        CT keyed it and as a WinKeyer's own WK CT SPACING does), the standard
        7 when False. The CPU keyer keyed 6 unconditionally until this
        setting existed, so off is a change for every DTR/RTS station. Read
        when each space is buffered (LOGK1EA.K1EAKeyer.AddCharacterToCWBuffer),
        so a change takes effect from the next space queued; one already in
        the ring keeps its length. No effect on a WinKeyer, a YCCC box or CW
        by CAT. *)
      property CtSpacing: boolean read FCtSpacing write FCtSpacing;
      property AllMessagesChainable: boolean
         read FAllMessagesChainable write FAllMessagesChainable;
      (* Was Config.CWSpeedFromDataBase, and the ONE name in this group that
        derives exactly: CW SPEED FROM DATABASE. *)
      property SpeedFromDatabase: boolean
         read FSpeedFromDatabase write FSpeedFromDatabase;
      // Was Config.KeypadCWMemories. KEYPAD CW MEMORIES.
      property KeypadMemories: boolean
         read FKeypadMemories write FKeypadMemories;
      // Was Config.SendCompleteFourLetterCall.
      property SendCompleteFourLetterCall: boolean
         read FSendCompleteFourLetterCall write FSendCompleteFourLetterCall;
      (* Was Config.TuneWithDits. uCWKeyerCPU records that the CPU keyer has no
        tune, so this currently reaches no reader -- it is migrated as a
        setting rather than withdrawn, because withdrawing a command an
        operator has in a .cfg is a separate decision. *)
      property TuneWithDits: boolean read FTuneWithDits write FTuneWithDits;
      (* Was the global ShortIntegers in logstuff.pas -- send a serial
        number's zeros and ones as T and N, the CW abbreviations. LogSend is
        the one reader and it is CW-only, which is why this is here and not
        in the log group the command name suggests. *)
      property ShortIntegers: boolean read FShortIntegers write FShortIntegers;
      (* Was the global StartSendingNowKey in logstuff.pas -- the key that
        makes the keyer start sending the call being typed.

        A Char, so WideChar in this tree, and that is a fix rather than a
        translation: the global was declared Char too, but CheckCommand's
        ctChar arm wrote ONE BYTE through a PAnsiChar into it. It worked only
        because the high byte happened to be zero from the initialiser.

        crA: 19 pointed at F_START_SENDING_NOW_KEY, whose whole body is a
        commented-out line and `Result := True`. There is no side effect to
        carry over, so this needs no setter -- see the hook table in uCFG,
        where the slot keeps its place holding nil. *)
      property StartSendingNowKey: Char
         read FStartSendingNowKey write FStartSendingNowKey;
      (* Was Config.LeadingZeroCharacter -- what is keyed in place of a
        serial number's leading zero. 'T' by default, the same cut-number
        idea as Short0 below. *)
      property LeadingZeroCharacter: AnsiChar
         read FLeadingZeroCharacter write FLeadingZeroCharacter;
      (* Was Config.IncludeFKeyNumber -- put the function key's number in
        its on-screen caption. *)
      property IncludeFKeyNumber: boolean
         read FIncludeFKeyNumber write FIncludeFKeyNumber;
      (* Was QuestionMarkChar in tree.pas -- which key sends a question
        mark, for a keyboard layout where '?' needs a modifier. *)
      property QuestionMarkChar: Char
         read FQuestionMarkChar write FQuestionMarkChar;
      // Was SlashMarkChar in tree.pas, the same idea for '/'.
      property SlashMarkChar: Char
         read FSlashMarkChar write FSlashMarkChar;
      (*
        THE CUT NUMBERS -- what is actually keyed for 0, 1, 2 and 9. An
        operator sending fast CW sends T for zero and N for nine, because the
        shorter character is easier to copy at speed.

        A STATION PREFERENCE, NOT A CONTEST PARAMETER, which is the one
        question worth answering before moving any setting: no contest
        assigns them -- neither fcontest.pas nor LogCfg mentions them at all
        -- and the settings store had already filed them under 'cw.ctrlj.'.
        They are how this operator's fist sounds, and that is the same in
        every contest.

        AnsiChar, NOT Char, DELIBERATELY. The globals were AnsiChar and the
        only consumer writes one straight into a ShortString element
        (LogSend). tr4w.inc sets UnicodeStrings, so a Char here would be two
        bytes -- the latent width bug TPossibleCallSettings documents -- and
        nothing these key is outside ASCII.

        THE DEFAULTS ARE THE DIGITS THEMSELVES, so nothing is cut until the
        operator says so. LogCW declared T, A, 2 and N; cfgdef.pas then
        overwrote three of them with '0', '1' and '9' at every startup, so
        the LIVE defaults were the digits and the declarations were dead
        text. Short2 was never in that block and its declared '2' is already
        a digit, so all four now agree and none of them changes.
      *)
      property Short0: AnsiChar read FShort0 write FShort0;
      property Short1: AnsiChar read FShort1 write FShort1;
      property Short2: AnsiChar read FShort2 write FShort2;
      property Short9: AnsiChar read FShort9 write FShort9;
   end;

   (*
     AUTOMATIC SEARCH AND POUNCE -- noticing that the operator has tuned.

     TWO SETTINGS, TWO ALIASES, and the reason is a single character: the
     commands are spelled AUTO S&P ENABLE and AUTO S&P ENABLE SENSITIVITY,
     and no Pascal identifier yields an ampersand. This is the one case
     where an alias is not a naming accident but an alphabet limit.

     NEITHER IS CONTEST STATE, which is what made them safe to move while
     the neighbouring AUTO DUPE ENABLE pair was not: nothing outside the
     config reader writes these, whereas fcontest.pas assigns
     AutoDupeEnableCQ and AutoDupeEnableSandP for six different contests.
     (That pair HAS since moved -- see TAutoDupeSettings. What changed is
     not the reading above but IsContestScoped: being contest state is a
     reason to keep a setting OUT OF tr4w.json, which is now expressible,
     rather than a reason to leave it in the array.)

     No hooks -- crP, crA, crJ and crC are all zero.
   *)
   TAutoSapSettings = class(TSettingsGroup)
   private
      FEnable: boolean;
      FSensitivity: TAutoSapSensitivity;
   public
      constructor Create;
   published
      // Was the global AutoSAPEnable in logstuff.pas. AUTO S&P ENABLE.
      property Enable: boolean read FEnable write FEnable;
      (* Was AutoSAPEnableRate in logwind.pas, in Hz: uRadioPolling treats
        it as how far the VFO must move before the tuning counts as search
        and pounce. AUTO S&P ENABLE SENSITIVITY -- the legacy name keeps
        the word ENABLE in the middle, which no property path produces
        even before the ampersand. *)
      property Sensitivity: TAutoSapSensitivity read FSensitivity write FSensitivity;
   end;

   (*
     THE PARTIAL-CALL STRIP -- the candidates offered while a call is typed,
     and the three keys that walk and accept them.

     THREE OF THE FOUR NAMES DERIVE EXACTLY. Only the enable needs an
     alias, because the command is the PLURAL noun -- POSSIBLE CALLS --
     where every other member names the thing and then the attribute.

     AND MOVING THEM FIXES A LATENT WIDTH BUG. The globals are declared
     `Char`, and tr4w.inc sets {$MODESWITCH UnicodeStrings}, so a Char is
     TWO BYTES. CFGCA applied a ctChar row with

         PAnsiChar(CFGCA[i].crAddress)^ := CustomCMD[1];

     -- ONE byte, written into a two-byte variable. It worked only because
     the high byte starts at zero and nothing ever set it, which is luck
     rather than design and is exactly the Win32 artifact class this tree
     is removing. A typed property is assigned, not poked.

     No hooks -- crP, crA, crJ and crC are all zero.
   *)
   TPossibleCallSettings = class(TSettingsGroup)
   private
      FEnable: boolean;
      FAcceptKey: Char;
      FLeftKey: Char;
      FRightKey: Char;
   public
      constructor Create;
   published
      // Was Config.PossibleCallEnable. Answers to POSSIBLE CALLS.
      property Enable: boolean read FEnable write FEnable;
      // Was the global PossibleCallAcceptKey in logstuff.pas.
      property AcceptKey: Char read FAcceptKey write FAcceptKey;
      // Was PossibleCallLeftKey -- moves the selection left.
      property LeftKey: Char read FLeftKey write FLeftKey;
      // Was PossibleCallRightKey.
      property RightKey: Char read FRightKey write FRightKey;
   end;

   (*
     TWO RADIOS -- SO2R, and everything that only means something when a
     second radio is in the shack.

     EVERY NAME IN THIS GROUP NEEDS AN ALIAS, which is worth stating rather
     than hiding: SO2R predates any namespacing in TR4W, so not one of the
     seven commands carries a common leading word. The derivation puts the
     group first and these names have no group in them at all.

     THE ALTERNATIVES WERE WORSE. Seven one-property groups is the shape
     already rejected for the band classes. Publishing them on TR4WSettings
     itself would derive exactly -- a root property has no prefix -- but it
     makes the root a bag of ungrouped booleans, and a group is what a
     contest-scope marker, a change notification and a Preferences page all
     key off. The aliases are the legacy compatibility layer and they go
     when the legacy formats stop being read.

     ONE OF THE SEVEN CARRIES A HOOK. QSY INACTIVE RADIO had crP:1, the
     band map redraw -- see uSettingsEffects, which matches it by exact
     path rather than by group, because the other six repaint nothing.
   *)
   TSo2rSettings = class(TSettingsGroup)
   private
      FTwoRadioMode: boolean;
      FQsyInactiveRadio: boolean;
      FSkipActiveBand: boolean;
      FSwapPacketSpotRadios: boolean;
      FSwapRelaySense: boolean;
      FInBandLockout: boolean;
      FWaitForStrength: boolean;
      procedure SetQsyInactiveRadio(aValue: boolean);
      procedure SetTwoRadioMode(aValue: boolean);
   public
      constructor Create;
   published
      (* Was Config.TwoRadioMode. uConfigValues calls it "the sole mode
        knob" -- SINGLE RADIO MODE, its deprecated inverse, was withdrawn
        in the same commit that said so. A change is reported: with the mode
        going off, radio 2 is left (issue 538). *)
      property TwoRadioMode: boolean read FTwoRadioMode write SetTwoRadioMode;
      (* Was Config.QSYInactiveRadio. THE ONLY ONE WITH A SIDE EFFECT: its
        row carried crP:1, so changing it repainted the band map. The setter
        raises that now, however the value was set -- which the hook could
        not, since it only ran when CheckCommand applied the row. *)
      property QsyInactiveRadio: boolean
         read FQsyInactiveRadio write SetQsyInactiveRadio;
      // Was Config.SkipActiveBand.
      property SkipActiveBand: boolean read FSkipActiveBand write FSkipActiveBand;
      // Was Config.SwapPacketSpotRadios.
      property SwapPacketSpotRadios: boolean
         read FSwapPacketSpotRadios write FSwapPacketSpotRadios;
      // Was Config.SwapRadioRelaySense -- SWAP RADIO RELAY SENSE.
      property SwapRelaySense: boolean read FSwapRelaySense write FSwapRelaySense;
      (* Was Config.InBandLock, and the command is IN BAND LOCKOUT -- the
        record field was the only place it was ever called a lock. *)
      property InBandLockout: boolean read FInBandLockout write FInBandLockout;
      // Was Config.WaitForStrength.
      property WaitForStrength: boolean read FWaitForStrength write FWaitForStrength;
   end;

   (*
     ALT-D -- calling a station on the OTHER radio without leaving the one
     you are on.

     TWO SETTINGS, TWO ALIASES, and the difference is one character: the
     commands are ALT-D BUFFER ENABLE and ALT-D CQ ENABLE, hyphenated, and
     no Pascal identifier yields a hyphen. Teaching the derivation about
     this one punctuation mark was rejected -- a rule bent for one group
     stops being a rule.
   *)
   TAltDSettings = class(TSettingsGroup)
   private
      FBufferEnable: boolean;
      FCqEnable: boolean;
   public
      constructor Create;
   published
      // Was Config.AltDBufferEnable. ALT-D BUFFER ENABLE.
      property BufferEnable: boolean read FBufferEnable write FBufferEnable;
      // Was Config.AltDCQEnable. ALT-D CQ ENABLE.
      property CqEnable: boolean read FCqEnable write FCqEnable;
   end;

   (*
     THE CALL WINDOW -- what the field where a callsign is typed does while
     it is being typed.

     ONE OF THE FIVE DERIVES EXACTLY -- CALL WINDOW SHOW ALL SPOTS -- which
     is one more than several groups before it and is worth noting only
     because it shows the derivation is not arbitrary: where the legacy
     name happens to lead with its subject, the rule produces it.

     PARTIAL CALLS ARE NOT POSSIBLE CALLS, and the two groups are next to
     each other in this file, so: a PARTIAL call is matched against the log
     and Super Check Partial as characters are typed; a POSSIBLE call is an
     entry in the strip of candidates that TPossibleCallSettings governs.
     Different features, similar names, and the commands have always
     distinguished them.

     No hooks on any of the five.
   *)
   TCallWindowSettings = class(TSettingsGroup)
   private
      FShowAllSpots: boolean;
      FLeaveCursor: boolean;
      FPartialCallOnly: boolean;
      FSpaceBarDupeCheck: boolean;
      FCompleteCallsignMask: string;
      FCallsignUpdateEnable: boolean;
      FInsertMode: boolean;
      FEnforceValidCallsign: boolean;
      procedure SetInsertMode(aValue: boolean);
   public
      constructor Create;
   published
      (* Was Config.CallWindowShowAllSpots -- CALL WINDOW SHOW ALL SPOTS,
        which derives with no alias. *)
      property ShowAllSpots: boolean read FShowAllSpots write FShowAllSpots;
      // Was Config.LeaveCursorInCallWindow. LEAVE CURSOR IN CALL WINDOW.
      property LeaveCursor: boolean read FLeaveCursor write FLeaveCursor;
      (* SEND PARTIAL CALL ONLY (issue 595): in CQ mode, Enter on a call that
        holds a '?' sends the call and not the exchange. *)
      property PartialCallOnly: boolean read FPartialCallOnly write FPartialCallOnly;
      // Was Config.SpaceBarDupeCheckEnable. SPACE BAR DUPE CHECK ENABLE.
      property SpaceBarDupeCheck: boolean
         read FSpaceBarDupeCheck write FSpaceBarDupeCheck;
      (* Was the global CompleteCallsignMask in VC.pas. COMPLETE CALLSIGN
        MASK, so it carries an alias.

        IT LIVES HERE BECAUSE IT COMPLETES WHAT IS TYPED IN THE CALL
        WINDOW: MainUnit.CompleteCallsign walks the mask and substitutes
        CallWindowString for the first '*', so a mask of '*/P' turns a
        typed K1ABC into K1ABC/P. An empty mask, or one with no '*', does
        nothing -- which is the ordinary state, and why that routine leads
        with two early exits. *)
      (*
        TAKE A CORRECTED CALLSIGN FROM THE EXCHANGE FIELD -- if the operator
        types the right call into the exchange, adopt it as the callsign.

        A STATION PREFERENCE, MOVED OUT OF THE CONTEST GROUP 2026-09-12 on
        NY4I's ruling, and the contest definitions no longer assign it.

        IT WAS CONTEST-SCOPED FOR A DEFENSIBLE REASON and the reason was not
        enough: FCONTEST set it for ARRL Sweepstakes alone, because the
        Sweepstakes exchange contains the callsign. But an operator who wants
        that behaviour wants it everywhere, and a contest-scoped setting made
        them ask for it once per contest.

        THE ASSIGNMENT HAD TO GO WITH THE MOVE, not merely be left alone. A
        station setting persists; a contest that raised it would have written
        the operator's own preference over, permanently, after one
        Sweepstakes. One setting, one writer.

        AND IT DEFAULTS TRUE NOW, which it never did before. NY4I, 2026-09-12:
        "I use that feature in many places. In fact, it was not the default but
        I would like it now to default to true." That is what makes dropping
        the Sweepstakes assignment cost nothing -- the contest was turning on
        something that is now on to begin with.
      *)
      property CallsignUpdateEnable: boolean
         read FCallsignUpdateEnable write FCallsignUpdateEnable;
      property CompleteCallsignMask: string
         read FCompleteCallsignMask write FCompleteCallsignMask;
      (* Was the global InsertMode in logstuff.pas -- whether typing in the
        entry fields inserts or overwrites. INSERT MODE names no window, so
        it carries an alias; it lives here because the call window is where
        it is observed and where the Insert key is pressed.

        crP: 8 WAS DisplayInsertMode, which repaints the INS/OVR panel, and
        the setter raises the change for uSettingsEffects to act on. That
        hook fired only when CheckCommand applied the row, which is why the
        Alt-menu toggle had to go the long way round through
        InvertBooleanCommand to get the panel repainted at all. *)
      property InsertMode: boolean read FInsertMode write SetInsertMode;
      (* ENFORCE VALID CALLSIGN (issue 180, NY4I 2026-11-15): when True, a
        QSO whose call's BASE (the longest part around any '/', so W1AW/P,
        VE3/W1AW and the county-line NY4I/PIN all pass) is not a DXCC entity
        in CTY.DAT is refused at logging, with a status-line message and no
        beep (MainUnit.ParametersOkay, through
        uCallSignRoutines.EnforcedCallIsRefused). DEFAULT FALSE: with it off
        nothing is asked and no QSO changes. A station preference, not a
        contest's. Aliased: the derived name would be CALL WINDOW ENFORCE
        VALID CALLSIGN. *)
      property EnforceValidCallsign: boolean
         read FEnforceValidCallsign write FEnforceValidCallsign;
   end;

   (*
     CALLING CQ, and moving between CQ and search-and-pounce.

     THE DELAY IS MILLISECONDS, which the subrange states and the old row
     only implied: 500..10000. That matters because a DEAD ROUTINE in
     logsubs2 wrote SECONDS into the same global -- see the note on that
     deletion in this commit.

     All four are hook-free; the delay is written through Preferences by
     uAutoCQForm, which already goes through the settings path rather than
     at the value.
   *)
   TCqSettings = class(TSettingsGroup)
   private
      FAlwaysCallBlind: boolean;
      FAutoCallTerminate: boolean;
      FAutoReturnToMode: boolean;
      FEscapeExitsSearchAndPounce: boolean;
      FAutoDelay: TAutoCqDelay;
      FRandomMode: boolean;
   public
      constructor Create;
   published
      // Was Config.AlwaysCallBlindCQ. ALWAYS CALL BLIND CQ.
      property AlwaysCallBlind: boolean
         read FAlwaysCallBlind write FAlwaysCallBlind;
      // Was Config.AutoCallTerminate. AUTO CALL TERMINATE.
      property AutoCallTerminate: boolean
         read FAutoCallTerminate write FAutoCallTerminate;
      // Was Config.AutoReturnToCQMode. AUTO RETURN TO CQ MODE.
      property AutoReturnToMode: boolean
         read FAutoReturnToMode write FAutoReturnToMode;
      // Was Config.EscapeExitsSearchAndPounce.
      property EscapeExitsSearchAndPounce: boolean
         read FEscapeExitsSearchAndPounce write FEscapeExitsSearchAndPounce;
      (* Was the global AutoCQDelayTime in LogCW.pas, in MILLISECONDS.
        AUTO-CQ DELAY TIME, hyphenated, so it carries an alias. *)
      property AutoDelay: TAutoCqDelay read FAutoDelay write FAutoDelay;
      (* Was the global RandomCQMode in logstuff.pas -- alternate between the
        F1 and F2 CQ memories instead of always sending F1. The command puts
        the subject in the middle, RANDOM CQ MODE, so it carries an alias. *)
      property RandomMode: boolean read FRandomMode write FRandomMode;
   end;

   (*
     THE LOG -- entering a contact and changing one afterwards.

     ONE NAME DERIVES EXACTLY, LOG WITH SINGLE ENTER, because it happens to
     lead with the group's own word. The other three do not and carry
     aliases.

     THIS GROUP IS NOT THE LOG STORE. It is how the operator INTERACTS with
     the log; where the rows actually live is uLogStore and the SQLite
     database, which no setting here touches. Worth saying because 'Log' is
     a broad word and the next person adding to this file will have to
     decide whether their setting belongs here.

     ONE SETTER: BackupDestination raises its change, so a new folder is
     probed at once (2026-10-25).
   *)
   TLogSettings = class(TSettingsGroup)
   private
      FWithSingleEnter: boolean;
      FConfirmEditChanges: boolean;
      FCheckFileSize: boolean;
      FUpdateRestartFile: boolean;
      FFrequencyEnable: boolean;
      FColumnAutoSize: boolean;
      FRsSent: TLogRsSent;
      FRstSent: TLogRstSent;
      FLookForRstSent: boolean;
      FBackupFrequency: TBackupLogFrequency;
      FBeepEvery10Qsos: boolean;
      FDisabled: boolean;
      FShowFrequency: boolean;
      FDistanceMode: DistanceDisplayType;
      FDebugLevel: tLogLevels;
      FBackupDestination: string;
      procedure SetBackupDestination(const aValue: string);
   public
      constructor Create;
   published
      (* Was Config.LogWithSingleEnter -- LOG WITH SINGLE ENTER, the one
        name in this group that needs no alias. *)
      property WithSingleEnter: boolean
         read FWithSingleEnter write FWithSingleEnter;
      // Was Config.ConfirmEditChanges. CONFIRM EDIT CHANGES.
      property ConfirmEditChanges: boolean
         read FConfirmEditChanges write FConfirmEditChanges;
      // Was Config.CheckLogFileSize. CHECK LOG FILE SIZE.
      property CheckFileSize: boolean read FCheckFileSize write FCheckFileSize;
      (* BACKUP DESTINATION -- a FOLDER the periodic backup is COPIED to after
        it is written locally: a NAS share (\\NAS2\Backups), a mounted volume
        (/Volumes/nas2/TR4W), a Dropbox folder. EMPTY MEANS LOCAL ONLY. Issue
        #98 step 2, 2026-10-25.

        IT REPLACED BACKUP LOG FILE NAME (Log.BackupFileName), a FILE name
        whose default 'logback.db' put one backup, shared by every contest,
        beside the logs. The local backup is uAppPaths.BackupDir's now and is
        named for the log, so the only thing an operator ever had to say was
        WHERE ELSE -- which is what this is. The old name still resolves, to
        this property, and its value is CONVERTED, not copied: a file name
        with a folder carries the folder over, and a bare name becomes empty
        (FolderOfFormerBackupFileName). The settings file's old member is
        converted by CarryFormerBackupFileName.

        NOT shared with multi-op peers: a folder path is a fact about THIS
        machine.

        THE SETTER RAISES THE CHANGE, so Preferences reaching it re-probes the
        folder (uSettingsEffects -> uBackupCopyService). *)
      property BackupDestination: string
         read FBackupDestination write SetBackupDestination;
      // Was Config.UpdateRestartFileEnable. UPDATE RESTART FILE ENABLE.
      property UpdateRestartFile: boolean
         read FUpdateRestartFile write FUpdateRestartFile;
      (* Was the global LogFrequencyEnable in VC.pas. LOG FREQUENCY ENABLE
        -- a second name that derives exactly, like WithSingleEnter above.

        NO LIVE READER IN THIS BUILD. The three that existed are in
        JCtrl1/JCTRL2, the deprecated Ctrl-J units, so the setting is
        carried faithfully rather than deleted: what reads it is a question
        for whoever restores frequency logging, not for a migration. *)
      property FrequencyEnable: boolean
         read FFrequencyEnable write FFrequencyEnable;
      (* Was the global ColumnAutoSize in VC.pas. COLUMN AUTOSIZE, one
        word and no LOG in it, so it carries an alias.

        THE LOG GRID'S COLUMN WIDTHS, from the received serial number
        rightwards: uLogGrid fits each of those columns to its content
        when this is on. *)
      property ColumnAutoSize: boolean
         read FColumnAutoSize write FColumnAutoSize;
      (* Was the global LogRSSent in logstuff.pas -- the phone report this
        station records as sent. LOG RS SENT derives exactly. *)
      property RsSent: TLogRsSent read FRsSent write FRsSent;
      // Was LogRSTSent. LOG RST SENT, and it derives exactly too.
      property RstSent: TLogRstSent read FRstSent write FRstSent;
      (* Was LookForRSTSent -- whether the exchange parser accepts a report
        in the received exchange. The command leads with the verb, so it
        carries an alias. *)
      property LookForRstSent: boolean
         read FLookForRstSent write FLookForRstSent;
      (* Was BackupLogFrequency -- write a backup every N QSOs logged since
        the last backup (counted per session; logstuff
        CountQsoTowardPeriodicBackup), 0 for never. The command is BACKUP LOG
        FREQUENCY, which puts the group second. *)
      property BackupFrequency: TBackupLogFrequency
         read FBackupFrequency write FBackupFrequency;
      (* Was BeepEvery10QSOs. The digits are what stops this deriving: the
        rule splits at a capital following a lower-case letter and 10 is
        neither, so the derived name is BEEP EVERY10 QSOS. *)
      property BeepEvery10Qsos: boolean
         read FBeepEvery10Qsos write FBeepEvery10Qsos;
      (* Was the global NoLog -- refuse to log a QSO at all, for a station
        that is only demonstrating or checking. NAMED FOR WHAT IT DOES rather
        than translated: `if Settings.Log.Disabled` reads the way the code
        means, and the legacy NO LOG still reaches it by alias. *)
      property Disabled: boolean read FDisabled write FDisabled;
      (* Was tShowFrequencyinLog in postunit -- whether the frequency is
        written with each QSO on export. Defaults TRUE, and the golden
        corpus is what proves it: every reference carries a FREQ. *)
      property ShowFrequency: boolean
         read FShowFrequency write FShowFrequency;
      (* Was the global DistanceMode in loggrid -- the units the log's
        distance column is shown in, or NONE for no column at all.
        DISTANCE MODE, aliased. *)
      property DistanceMode: DistanceDisplayType
         read FDistanceMode write FDistanceMode;
      (* Was the global logLevels in VC -- how much detail reaches tr4w.log.

        DEBUG LOG LEVEL, aliased. The property holds the LEVEL; pushing it
        into Log4D is UpdateDebugLogLevel's job and every site that assigns
        this already calls it, which is why this needs no setter. *)
      property DebugLevel: tLogLevels read FDebugLevel write FDebugLevel;
   end;

   (*
     SAY HI -- greeting an operator by name when the rate is low enough to
     afford the extra characters.

     BOTH NAMES DERIVE EXACTLY AND NEITHER NEEDS AN ALIAS, which is the
     first group in this file where that is true of every member. It is not
     luck: both commands lead with their subject, which is what the
     derivation rule assumes and what most of TR4W's older names do not do.

     No hooks on either.
   *)
   TSayHiSettings = class(TSettingsGroup)
   private
      FEnable: boolean;
      FRateCutoff: TSayHiRateCutoff;
   public
      constructor Create;
   published
      // Was Config.SayHiEnable. SAY HI ENABLE.
      property Enable: boolean read FEnable write FEnable;
      (* Was Config.SayHiRateCutOff -- the note is the CASE: the record
        spelled it CutOff and the command has always been CUTOFF, so the
        property takes the command's spelling. Contacts per hour, below
        which the greeting is sent. *)
      property RateCutoff: TSayHiRateCutoff read FRateCutoff write FRateCutoff;
   end;

   (* THE STATION FACTS A CONTEST MAY OVERRIDE -- design 7.12 (NY4I,
     2026-10-13): "we use station config as a default but allow the override
     at contest selection time."

     ONE MEMBER PER TMySettings PROPERTY THAT THE NEW CONTEST DIALOG CAN ASK
     FOR (uContestBase.TNewContestField: MY STATE / MY QTH, MY SECTION, MY
     ZONE, MY GRID, MY NAME, MY FD CLASS, MY CHECK, MY PREC, MY PARK, MY IOTA,
     MY POSTAL CODE, MY FOC NUMBER), PLUS MY ITU ZONE, which the dialog does
     not ask for but which is the same kind of fact as the CQ zone: where the
     station IS for this contest. Measured 2026-10-13: every one of the
     dialog's fields was applied INTO this group, as the contest's, and the
     next SaveSettings of the session -- a Preferences edit, the insert-mode
     toggle -- wrote the contest's value into settings\tr4w.json as the
     station's.

     NOT HERE, ON PURPOSE: MY CALL (the club-call case predates this and has
     its own capture rule, and everything derived from it -- country,
     continent, zone -- would move with it), MY COUNTRY and MAIN CALLSIGN.
     See docs/CONTEST_FACTORY_OPEN_QUESTIONS.md Q65.

     sfPark IS THE ONE WITH NO STATION DEFAULT (issue 512, NY4I 2026-12-22:
     "the POTA parks need to stay with the contest log after all"). It is
     stated by a contest or it is nothing: see StationHoldsFact and
     TMySettings.Park.

     STATION_FACT_PROPERTY names each member's property in TMySettings;
     uTestStationFactOverrides checks every name is a published property, so
     the two cannot drift apart unnoticed. *)
   TStationFact = (sfState, sfSection, sfZone, sfItuZone, sfGrid, sfName,
                   sfFdClass, sfCheck, sfPrec, sfPark, sfIota, sfPostalCode,
                   sfFocNumber, sfLicenseYear, sfPrefecture, sfPowerClass,
                   sfMemberNo, sfBranchNumber);
   TStationFacts = set of TStationFact;

   (*
     THE STATION'S OWN FACTS -- the MY ... commands.

     THE GROUP IS CALLED My, AND THAT IS NOT A STYLE CHOICE. Sixteen of the
     seventeen legacy names derive EXACTLY from it -- MY CALL, MY GRID,
     MY ITU ZONE, MY POSTAL CODE -- where any other grouping (Station,
     Operator) would have needed an alias for every single one. The
     derivation puts the group first and these commands already do.
     Settings.My.Call reads oddly for a moment and then stops.

     STRINGS, NOT ShortStrings, AND THAT IS NOT A PREFERENCE -- IT IS THE
     ONLY OPTION. A ShortString property CANNOT BE PUBLISHED: FPC answers
     "This kind of property cannot be published", because its RTTI carries
     no writer for tkSString. Tried on 2026-09-12 precisely because the
     alternative looked cheaper, and it is not available.

     SO THE COST IS REAL AND IS PAID AT THE BOUNDARY. These globals are
     concatenated into Str40 exchange templates all over fcontest -- 58
     such assignments tree-wide -- and a UTF-16 value assigned to a
     ShortString is a narrowing conversion the build counts. The pattern
     is to build the whole expression as a string and UTF8Encode ONCE at
     the assignment: an AnsiString-family value assigned to a ShortString
     is not a narrowing conversion, and callsigns, zones and sections are
     ASCII by construction.

     MIGRATED IN BATCHES, and this is the first. The seventeen have 778
     references between them -- MY CALL alone has 154 -- so they arrive a
     few at a time with the build measured after each, rather than as one
     sweep whose failure mode is a day of unpicking.
   *)
   TMySettings = class(TSettingsGroup)
   private
      FFocNumber: string;
      FLicenseYear: string;
      FIota: string;
      (* A station park that was offered and dropped. See Park. *)
      FIgnoredStationPark: string;
      FCheck: string;
      FPrec: string;
      FFdClass: string;
      FSection: string;
      FName: string;
      FPostalCode: string;
      FPrefecture: string;
      FPowerClass: string;
      FMemberNo: string;
      FBranchNumber: string;
      FGrid: string;
      FZone: string;
      FZoneWasSet: boolean;
      FCountry: string;
      FCountryWasSet: boolean;
      FCall: string;
      FMainCallsign: string;
      FState: string;
      FItuZone: TMyItuZone;
      (* THE OPEN CONTEST'S OVERRIDES -- design 7.12. NOT published, so they
        are never streamed into settings\tr4w.json: they are stored with the
        contest, in its log (uLogContestStatements). *)
      FContestValue: array[TStationFact] of string;
      FContestStated: array[TStationFact] of boolean;
      (* What the open log holds on to: see HoldForOpenLog. *)
      FHeld: array[TStationFact] of boolean;
      FHeldValue: array[TStationFact] of string;
      FHeldStated: array[TStationFact] of boolean;
      FLookingPastHolds: integer;
      (* See TryOut. *)
      FTriedFacts: TStationFacts;
      FTriedValue: array[TStationFact] of string;
      FTriedStated: TStationFacts;
      (* EVERY FACT'S SETTER RAISES Changed: uSettingsEffects asks after each whether
        the open log goes on with the old value (issue 592). *)
      procedure SetItuZone(aValue: TMyItuZone);
      procedure SetFocNumber(const aValue: string);
      procedure SetLicenseYear(const aValue: string);
      procedure SetIota(const aValue: string);
      procedure SetCheck(const aValue: string);
      procedure SetPrec(const aValue: string);
      procedure SetFdClass(const aValue: string);
      procedure SetSection(const aValue: string);
      procedure SetName(const aValue: string);
      procedure SetPostalCode(const aValue: string);
      procedure SetPrefecture(const aValue: string);
      procedure SetPowerClass(const aValue: string);
      procedure SetMemberNo(const aValue: string);
      procedure SetBranchNumber(const aValue: string);
      procedure SetGrid(const aValue: string);
      procedure SetState(const aValue: string);
      procedure SetCall(const aValue: string);
      procedure SetCountry(const aValue: string);
      procedure SetZone(const aValue: string);
      function GetStationPark: string;
      procedure SetStationPark(const aValue: string);
      function GetResolvedText(aIndex: integer): string;
      function GetResolvedItuZone: integer;
   public
      constructor Create;

      (* ---------------------------------------------------------------
        A STATION FACT IS A DEFAULT A CONTEST MAY OVERRIDE -- design 7.12.

        THE PUBLISHED PROPERTIES BELOW ARE THE STATION'S CONFIGURATION:
        what Preferences edits and settings\tr4w.json stores. A contest
        never writes them. What a contest states for itself -- at New
        Contest, in its .cfg, or from its own log on reopen -- is held here,
        beside them, and Resolved answers "this contest's value if it stated
        one, else the station's".

        EVERY READER THAT SERVES THE CONTEST READS Resolved* -- the sent
        exchange, the station context a contest class is handed, Cabrillo
        and ADIF, the CW macros, the readiness check. Only the station's own
        editors (Preferences, the converter, the startup load) read the
        published property.

        SO A PREFERENCES EDIT DURING A CONTEST CHANGES THE STATION, AND THE
        CONTEST'S OVERRIDE STILL WINS FOR THAT CONTEST. A contest that
        stated nothing follows the edit at once. *)
      procedure SetContestOverride(aFact: TStationFact; const aValue: string);
      (* Withdraw one override: the station's value is in force again for
        this contest, and the next capture writes the station's row. *)
      procedure ClearContestOverride(aFact: TStationFact);
      (* Withdraw every override -- a contest's configuration is starting
        afresh (uCFG.ClearContestCFGCommands). *)
      procedure ClearContestOverrides;
      function HasContestOverride(aFact: TStationFact): boolean;
      function ContestOverride(aFact: TStationFact): string;
      (* THE ONE RESOLVER. The contest's override if stated, else the
        station's value, as text (MY ITU ZONE as its number).

        A PARK IS IN FORCE ONLY IN A CONTEST THAT HAS PARKS, AND ONLY WHEN
        THAT LOG STATES IT (issue 512). Every other contest, and a POTA log
        that states none, resolves to no park -- whatever its config rows
        hold. A statement a log of another contest carries is kept, and is
        written back as it was; it is only not in force. *)
      function Resolved(aFact: TStationFact): string;

      (* THE OPEN LOG GOES ON WITH THE VALUE IT WAS OPENED WITH, until TR4W is started
        again (issues 535 and 592; NY4I, 2026-12-30: "hold the original values until
        the restart"). A contest writes its exchange into the messages once, as it is
        set up, so a value changed later was recorded in the log and not sent.
        uOpenLogExchange decides which facts are held. While one is, Resolved and
        ResolvedIsContests answer the held value for everybody: what is keyed, what a
        QSO records and what is exported. The settings themselves are changed, and
        are what the next start has: ResolvedAtNextStart. *)
      procedure HoldForOpenLog(aFact: TStationFact; const aValue: string;
                               aIsContests: boolean);
      procedure ReleaseOpenLogHolds;
      function IsHeldForOpenLog(aFact: TStationFact): boolean;
      (* Between the two nothing is held, for a question about the next start. Main
        thread; always paired in a try..finally. *)
      procedure BeginLookingPastHolds;
      procedure EndLookingPastHolds;
      function LooksPastHolds: boolean;
      (* WHAT WOULD RESOLVE WITH THIS VALUE -- issue 594: a window shows the
        exchange its unsaved values would send. TryOut lays one value over the
        others, for Resolved and ResolvedIsContests only; nothing is stated,
        stored or announced. EndTryingOut, in a finally, takes them all away.
        Main thread, and never across a message loop. *)
      procedure TryOut(aFact: TStationFact; const aValue: string; aIsContests: boolean);
      procedure EndTryingOut;
      function ResolvedAtNextStart(aFact: TStationFact): string;
      (* Is the value in force one the contest stated? HasContestOverride is the
        same of the settings. *)
      function ResolvedIsContests(aFact: TStationFact): boolean;

      (* THE STATION'S OWN VALUE of a fact, as text, whatever the contest
        stated -- public since schema 9 phase 2, for the Station page's
        "also this contest" question (uStationFactChange), which compares the
        station's value before and after a Save for every fact. *)
      function StationValue(aFact: TStationFact): string;

      (* The resolver, by name, for the readers. ResolvedZone is MY CQ ZONE,
        as text -- see Zone below for why it is text. *)
      property ResolvedState: string index Ord(sfState) read GetResolvedText;
      property ResolvedSection: string index Ord(sfSection) read GetResolvedText;
      property ResolvedZone: string index Ord(sfZone) read GetResolvedText;
      property ResolvedGrid: string index Ord(sfGrid) read GetResolvedText;
      property ResolvedName: string index Ord(sfName) read GetResolvedText;
      property ResolvedFdClass: string index Ord(sfFdClass) read GetResolvedText;
      property ResolvedCheck: string index Ord(sfCheck) read GetResolvedText;
      property ResolvedPrec: string index Ord(sfPrec) read GetResolvedText;
      property ResolvedPark: string index Ord(sfPark) read GetResolvedText;
      (* The park an old settings file, the legacy bucket, an ini or a peer
        gave the station, and which was dropped; '' when none was. For the one
        log line the startup load writes -- this unit has no logger. *)
      property IgnoredStationPark: string read FIgnoredStationPark;
      property ResolvedIota: string index Ord(sfIota) read GetResolvedText;
      property ResolvedPostalCode: string index Ord(sfPostalCode) read GetResolvedText;
      property ResolvedFocNumber: string index Ord(sfFocNumber) read GetResolvedText;
      property ResolvedLicenseYear: string index Ord(sfLicenseYear) read GetResolvedText;
      property ResolvedPrefecture: string index Ord(sfPrefecture) read GetResolvedText;
      property ResolvedPowerClass: string index Ord(sfPowerClass) read GetResolvedText;
      property ResolvedMemberNo: string index Ord(sfMemberNo) read GetResolvedText;
      property ResolvedBranchNumber: string index Ord(sfBranchNumber) read GetResolvedText;
      (* MY ITU ZONE resolved; 0 still means "use CTY.DAT". *)
      property ResolvedItuZone: integer read GetResolvedItuZone;

      (* DID THE OPERATOR STATE A ZONE, or is it ours to derive?

        NOT published, so it is not streamed and has no command name: it is
        a fact ABOUT the zone, not a second setting. FCONTEST asks it, and
        derives the zone from CTY.DAT when the answer is no -- which is why
        an empty string does not count as an answer. This replaces the
        global MyZoneIsSet, which was set by a hook in the config array and
        so was true only when a config FILE had applied the row; a value
        typed into Preferences left it false. *)
      property ZoneWasSet: boolean read FZoneWasSet;
      (* DID THE OPERATOR STATE A COUNTRY? Same rule and same reason as
        ZoneWasSet: FCONTEST derives country, continent and zone from the
        callsign, and an operator who has named one must not be overruled by
        the country file. NY4I, 2026-09-12: "the operator needs to be able
        to override zone and in fact any of the derived settings." *)
      property CountryWasSet: boolean read FCountryWasSet;

      (* WRITE A DERIVED VALUE WITHOUT CLAIMING THE OPERATOR STATED IT.

        THE FLAG ABOVE ANSWERS "DID THE OPERATOR STATE THIS", and the property
        setter cannot tell who is assigning -- so the derivation's own output
        latched it, and that is a defect with teeth:

          RecalculateMyCountryContinentAndZoneNew writes the zone it derived
          back through the setter. Run it once with an EMPTY callsign and the
          wrong answer becomes a stated answer, permanently: every later run,
          including the one that finally has the callsign, declines to
          override it.

        MEASURED ON THE .cfg-NOT-NEEDED GATE, cqww_ssb_2025_ny4i: a log opened
        without a .cfg derived zone 15 from no callsign, latched it, and then
        exported `59 15` on all 101 QSOs while the log said NY4I -- zone 5.

        SO THE DERIVATION HAS ITS OWN DOOR. It assigns and raises Changed
        exactly as the setter does, and leaves the flag alone. A value that
        came from CTY.DAT is a derivation however many times it is made. *)
      procedure DeriveCountry(const aValue: string);
      procedure DeriveZone(const aValue: string);
   published
      // Was the global MyFOCNumber in logwind.pas. MY FOC NUMBER.
      property FocNumber: string read FFocNumber write SetFocNumber;
      (* THE YEAR THIS OPERATOR WAS FIRST LICENSED -- MY LICENSE YEAR, issue 298.
        A standard exchange fact of its own: the European HF Championship and
        KVP (two digits), and the contests that ask for four digits or for the
        years licensed (TReceivedYearKind). It was the MY ZONE slot, which it
        shared with the CQ zone and which is why Preferences, the New Contest
        row, the tooltip and the Cabrillo export each needed an override to
        say "year" where the setting said "zone".

        THE TEXT AS TYPED -- '1985', or '85' (a year of 00..99 is the closest
        past one; uContestBase.LicenseYearValue states the rule). What a
        contest SENDS from it is the contest's kind's answer
        (uContestBase.SentLicenseYearText): 85, 1985, or the count of years.
        A contest may state its own (the contest's override, as for MY STATE),
        so one station can run two contests with different years. *)
      property LicenseYear: string read FLicenseYear write SetLicenseYear;
      (* Was MyIOTA in logstuff.pas, and IT HAS NO READER -- the global was
        declared, initialised to '' and used by nothing but its own config
        row. Migrated rather than withdrawn on NY4I's instruction
        (2026-09-12): "migrate my iota too. it is for future use." So the
        command keeps working, an operator's .cfg keeps being understood,
        and the value is waiting when an IOTA contest wants it. *)
      property Iota: string read FIota write SetIota;
      (* MY PARK -- THE POTA PARKS BEING ACTIVATED, AND THE STATION HAS NONE
        (issue 512). Parks belong to one log; a station park followed the
        operator into every other contest, whose contacts then recorded it and
        were exported as an activation.

        THE PROPERTY STAYS because it is what gives the command its name: a
        contest .cfg, New Contest and the log's own rows all say MY PARK, and
        it reaches SetContestOverride through this path. It reads '' always. A
        value written to it -- an old settings file, the legacy bucket, a peer
        -- is accepted, dropped, and remembered in IgnoredStationPark, so
        nothing fails on it. It is not streamed (StreamPropertyHook), so the
        next save of the settings file drops the old member. *)
      property Park: string read GetStationPark write SetStationPark;
      (* Was MyCheck in logwind.pas -- the year first licensed, sent in
        Sweepstakes. A station fact that only one contest asks for. *)
      property Check: string read FCheck write SetCheck;
      // Was MyPrec -- the Sweepstakes precedence letter.
      property Prec: string read FPrec write SetPrec;
      (* Was MyFDClass -- the Field Day class, e.g. 2A. MY FD CLASS derives
        exactly: FdClass yields FD CLASS. *)
      property FdClass: string read FFdClass write SetFdClass;
      (* Was MySection in logwind.pas -- the ARRL or RAC section, sent in
        Field Day, Sweepstakes and the section-based contests. *)
      property Section: string read FSection write SetSection;
      (* Was MyName in logwind.pas -- the operator's name, sent in the QSO
        party and sprint exchanges and greeted by SAY HI. *)
      property Name: string read FName write SetName;
      // Was MyPostalCode in logwind.pas. MY POSTAL CODE.
      property PostalCode: string read FPostalCode write SetPostalCode;
      (* THE JARL PREFECTURE NUMBER THIS STATION SENDS -- MY PREFECTURE. The
        ALL JA (02..48, 101..114 for Hokkaido's subprefectures), the JIDX and
        the KCJ exchange. NO RELATIONSHIP TO MY STATE (NY4I, 2026-11-23): a
        saved state is never copied into it. *)
      property Prefecture: string read FPrefecture write SetPrefecture;
      (* THE POWER CLASS LETTER THIS STATION SENDS -- MY POWER CLASS: H, M, L
        or P in the ALL JA. A letter, not watts, so it is never CATEGORY-POWER
        and never ADIF TX_PWR. *)
      property PowerClass: string read FPowerClass write SetPowerClass;
      (* THE CLUB MEMBER NUMBER THIS STATION SENDS -- MY MEMBER NO (NY4I,
        2026-12-10): a club's own number, as the club writes it (MC123, 343).
        TEXT, not a number: letters are part of some clubs' numbers. Its own
        fact, so no contest overloads MY STATE with it. Any shape is legal
        here; a contest that sends it judges its own. *)
      property MemberNo: string read FMemberNo write SetMemberNo;
      (* THE NZART BRANCH NUMBER THIS STATION SENDS -- MY BRANCH NUMBER, the
        Jock White Field Day (issue 320). Text, so 05 is sent as typed. It
        was kept in MY ZONE, which is a CQ zone. *)
      property BranchNumber: string read FBranchNumber write SetBranchNumber;
      (* Was the global MyGrid in LOGGRID -- the operator's own Maidenhead
        locator, used for beam headings, for grid-square distance scoring,
        and as the sent exchange in the VHF and Makrothen contests.

        IT CARRIED THE WHOLE UNIT'S GRID VOCABULARY WITH IT. Every grid
        routine in LOGGRID took a GridString, so this value could not have
        been passed to any of them without narrowing; their parameters are
        native strings now, which cost nothing because every other caller
        passes a ShortString and widening is silent. *)
      property Grid: string read FGrid write SetGrid;
      (* Was the global MyZone in LOGWIND -- the operator's CQ zone, as
        TEXT, because several contests send it with a leading zero and one
        (Russian DX) temporarily appends the oblast to it.

        IT IS ONE GLOBAL DOING TWO JOBS and that is not fixed here: the
        same value is sent as an ITU zone by the IARU contest, which is a
        different number. See the note above PostUnit.ZoneSentForThisContest
        and the header of uContestIARU; both are about the VALUE, not about
        where it is stored. *)
      property Zone: string read FZone write SetZone;
      (* Was the global MyCountry in LOGWIND -- the CTY.DAT PREFIX CODE for
        the operator's DXCC entity, 'K' for the United States (NY4I,
        2026-09-12). It is not a country name and not a callsign, which is
        why a value CTY.DAT cannot resolve to itself is REFUSED rather than
        stored -- see the check registered against this path in uCFG. *)
      property Country: string read FCountry write SetCountry;
      (* Was the global MyCall in LOGWIND -- the callsign being operated.

        IT IS NOT ALWAYS THE STATION'S OWN. NY4I, 2026-09-12: "while my
        station call is NY4I, there may be a contest where I want to operate
        it as a club call hence I might use W4AFC in just a specific
        contest." That already works and keeps working, because of the
        ORDER the sources are read in: this object is loaded from
        settings\tr4w.json before any contest file, and the contest .cfg --
        whose FIRST line must be MY CALL -- is read after it and wins. The
        station default is not touched by that: the contest's statement
        keeps the station's call (KeepStationValue), and every save --
        including the one at exit -- writes the kept call; the contest's own
        callsign is captured into
        the contest database, where uLogStore already records it as
        contest-scoped.

        EVERYTHING DERIVED FROM IT IS OVERRIDABLE. Country, continent and
        zone are computed from this callsign only where the operator has
        not stated one -- see CountryWasSet and ZoneWasSet. *)
      property Call: string read FCall write SetCall;
      (* Was the global MainCallsign in VC.pas. MAIN CALLSIGN, so it
        carries an alias.

        IT IS NOT Call, AND THE TWO ARE DELIBERATELY SEPARATE. Call is the
        callsign being OPERATED and a contest .cfg overrides it -- the club
        call case. This is the station's own, remembered across contests:
        the New Contest dialog pre-fills its callsign box from here, and
        writes it back the first time it is empty. Nothing else reads it,
        which is why a contest overriding Call leaves it alone. *)
      property MainCallsign: string read FMainCallsign write FMainCallsign;
      (* Was the global MyState in LOGWIND. It is NOT a state: it is the
        contest-dependent catch-all the exchange sends where a US station
        sends its state -- a province, an oblast, a county, a serial number
        in a few contests, and a grid square in the VHF ones, where FCONTEST
        assigns the operator's grid straight into it.

        WHICH IS WHY IT ANSWERS TO TWO NAMES. 'MY QTH' and 'MY STATE' were
        two rows in the config array pointing at this one global, and both
        still resolve -- see AlsoKnownAs. Preferences shows ONE box, because
        two would let editing either silently change the other. *)
      property State: string read FState write SetState;
      (* Was MyITUZone in VC.pas, and ZERO IS MEANINGFUL: it means "use the
        CTY.DAT default", which is why the row allowed 0 in a range whose
        real zones start at 1. Issue #930 added it so a station in a
        multi-zone country could override that default. *)
      property ItuZone: TMyItuZone read FItuZone write SetItuZone;
   end;

   (*
     THE DVK -- the voice keyer that plays recorded messages.

     THREE OF ITS FIVE COMMANDS. DVK PATH and DVK RECORDER are still out,
     and the gap is deliberate: they are ctDirectory and ctFileName, which
     CheckCommand treats specially, and their readers take them as PAnsiChar
     through GetRealPath. Moving them is the PChar audit CLAUDE.md already
     owes, not a settings batch.

     DVK ENABLE WAS HELD BACK FOR A REASON THAT NO LONGER HOLDS, and the
     note that stood here said so: its crP:7 is the code-speed redraw, and
     honouring that from a setter means calling into LOGWIND, which
     uSettingsEffects may not assume has a window. The precedent arrived
     with INSERT MODE -- DisplayInsertMode asks `TR4WMainForm = nil` and
     returns, for exactly this reason. DisplayCodeSpeed does the same now.
   *)
   TDvkSettings = class(TSettingsGroup)
   private
      FEnable: boolean;
      FLocalizedMessagesEnable: boolean;
      FUseRecordedSigns: boolean;
      FMissingCallsignsFileEnable: boolean;
      FPath: string;
      FRecorder: string;
      procedure SetEnable(aValue: boolean);
   public
      constructor Create;
   published
      (*
        Was Config.DVKEnable. DVK ENABLE, which derives exactly.

        THE SETTER IS WHY THIS MIGRATED AT ALL. The code-speed panel shows
        'DVK ON', 'DVK OFF' or 'DVK Dis.' in phone mode, and until now only
        a config line repainted it -- LogCW's Alt-D toggle flipped the
        global directly and the panel kept whatever it last said. One
        spelling of the rule, so the two cannot disagree.
      *)
      property Enable: boolean read FEnable write SetEnable;
      (* Was Config.DVKLocalizedMessagesEnable. DVK LOCALIZED MESSAGES ENABLE,
        which derives exactly. *)
      property LocalizedMessagesEnable: boolean
         read FLocalizedMessagesEnable write FLocalizedMessagesEnable;
      (* Was Config.UseRecordedSigns -- whether a recorded callsign is played
        rather than spoken. The command is USE RECORDED SIGNS with no DVK in
        it, so it carries an alias. *)
      property UseRecordedSigns: boolean
         read FUseRecordedSigns write FUseRecordedSigns;
      (* Was tMissCallsFileEnable in logdvp.

        IT IS A DVK SETTING, WHICH THE COMMAND NAME HIDES. The file it
        controls is FULLCALLSIGNS\\MISSINGCALLSIGNS.TXT under the DVK
        path, and it records the callsigns for which no recording exists
        -- so an operator can go and record them. Nothing about it is
        general file handling, which is where the settings store filed
        it. *)
      property MissingCallsignsFileEnable: boolean
         read FMissingCallsignsFileEnable write FMissingCallsignsFileEnable;
      (* Was Config.DVKPath -- the folder the .WAV messages live in. DVK PATH
        derives exactly.

        A RELATIVE NAME IS LEGAL AND IS THE COMMON CASE: GetRealPath puts the
        program directory in front of anything with no backslash in it, which
        is why the value is not resolved here. *)
      property Path: string read FPath write FPath;
      (* Was Config.DVKRecorder -- the external program Alt-R hands a .WAV to
        for recording. DVK RECORDER derives exactly.

        EMPTY IS MEANINGFUL: uEditMessageForm opens the recorder settings
        rather than running nothing. *)
      property Recorder: string read FRecorder write FRecorder;
   end;

   (*
     THE UNKNOWN COUNTRY FILE -- a list of callsigns CTY.DAT could not place,
     written out so an operator can look for missed multipliers afterwards.

     NEITHER SETTING HAS A READER. Both globals are declared and never looked
     at: nothing in the tree generates this file. They are MIGRATED RATHER
     THAN WITHDRAWN, following NY4I's ruling on MY IOTA (2026-09-12, "migrate
     my iota too, it is for future use") -- the command keeps parsing, an
     existing .cfg keeps being understood, and the value is there when the
     feature is written.

     BOTH NAMES DERIVE EXACTLY, which is the second group in this file where
     that is true of every member.

     THE DEFAULT NAME COMES FROM THE HELP FILE, NOT FROM THE DECLARATION. The
     global's initialiser is commented out, so it ran as an empty string;
     the English help (i18n/help_en.po; once commands_help_eng.ini) says
     UNKNOWN.CTY and the description explains the file is "by default named
     UNKNOWN.CTY". With no reader, the live value
     was not behaviour -- it was an absence -- so the documented intent is the
     better answer here, where for a setting that IS read the live declaration
     would win. That distinction has come up three times now and is worth
     stating rather than re-deciding.
   *)
   TUnknownCountryFileSettings = class(TSettingsGroup)
   private
      FEnable: boolean;
      FName: string;
   public
      constructor Create;
   published
      // Was Config.UnknownCountryFileEnable.
      property Enable: boolean read FEnable write FEnable;
      // Was the global UnknownCountryFileName in logwind.pas.
      property Name: string read FName write FName;
   end;


   (*
     ========================================================================
     THE CONTEST'S OWN RULES -- the five groups below are the CONTEST'S, not
     the station's, and every one of them overrides IsContestScoped.
     ========================================================================

     THE TEST APPLIED TO EVERY ROW, one at a time: would this value be
     different for a different contest at the same station?  For all
     twenty-one it is, and for most of them the EVIDENCE IS IN THE PROGRAM
     rather than in an opinion -- fcontest.pas assigns them as a contest
     loads, from ContestsBooleanArray or from a per-contest arm:

         QSOByBand, QSOByMode, MultByBand, MultByMode and
         CountDomesticCountries come straight out of the contest's bit mask;
         AutoDupeEnableCQ/SandP, ExchangeMemoryEnable, SprintQSYRule,
         DigitalModeEnable, MultipleBandsEnabled, MultipleModesEnabled,
         CallsignUpdateEnable and QTCsEnabled are each set by name for the
         contests whose rules require them.

     The three that fcontest does NOT compute -- MULT SHEET AUTO RESET, QTC
     MINUTES and the four QSO POINTS values -- carried crJ: 2, the table's
     mark for "displayed, not editable: a contest sets this".  And a shipped
     contest file proves it for the rest: target\dom\Idaho QSO Party.cfg
     sets DOMESTIC FILENAME, MULT BY BAND, MULT BY MODE, MULTIPLE BANDS and
     MULTIPLE MODES in five consecutive lines.

     WHAT CONTEST-SCOPED MEANS HERE, and why it is the whole point of moving
     these: a contest-scoped group is EXCLUDED from settings\tr4w.json
     (TR4WSettings.ToJSON) and captured into the contest database instead
     (uLogStore.CaptureConfiguration).  Without that, Preferences -- which
     saves the whole settings object on every applied change -- would make
     whichever contest was last loaded the station's permanent default.
     That is not a risk being guessed at; it is the measured defect the band
     enables had, and TBandSettings' header records it.  Here it would mean
     a sprint's QSY rule, or a QSO worth two points, following the operator
     into next weekend's contest.

     THE COMMAND NAMES ARE FLAT AND THE PATHS ARE NOT, which is where the
     aliases come from.  Mult, Qso and Qtc were chosen as group names for
     exactly that reason: 'Mult.ByBand' derives MULT BY BAND on its own, and
     twelve of the twenty-one names need no exception at all.  The eight in
     TContestSettings do, because TR4W spells them with no shared first word
     to group them by -- DOMESTIC FILENAME and SPRINT QSY RULE have nothing
     in common but the contest they describe -- and AUTO DUPE ENABLE S AND P
     makes nine, for an alphabet reason given at its own group.
   *)
   TQsoSettings = class(TSettingsGroup)
   private
      FByBand: boolean;
      FByMode: boolean;
      FPointsDomesticCw: TQsoPoints;
      FPointsDomesticPhone: TQsoPoints;
      FPointsDxCw: TQsoPoints;
      FPointsDxPhone: TQsoPoints;
   public
      constructor Create;
      class function IsContestScoped: boolean; override;
   published
      (* Was QSOByBand in logdupe.pas -- whether the same station may be
        worked again on another band.  QSO BY BAND derives exactly. *)
      property ByBand: boolean read FByBand write FByBand;
      // Was QSOByMode in logdupe.pas. QSO BY MODE.
      property ByMode: boolean read FByMode write FByMode;
      (* THE FOUR FIXED POINT VALUES, was QSOPointsDomesticCW and its three
        companions in logwind.pas.  -1 means the contest states no fixed
        value and the scoring method decides; see TQsoPoints.

        They were already half out of the array -- registered in
        uSettingsDeclarations through a getter/setter pair over the globals
        because the row could not declare their range.  This is the rest of
        that move. *)
      property PointsDomesticCw: TQsoPoints
         read FPointsDomesticCw write FPointsDomesticCw;
      property PointsDomesticPhone: TQsoPoints
         read FPointsDomesticPhone write FPointsDomesticPhone;
      property PointsDxCw: TQsoPoints read FPointsDxCw write FPointsDxCw;
      property PointsDxPhone: TQsoPoints read FPointsDxPhone write FPointsDxPhone;
   end;

   (*
     MULTIPLIERS -- how this contest counts them.

     ALL THREE NAMES DERIVE EXACTLY.  MULT SHEET AUTO RESET is the odd
     member: nothing computes it, its single reader gates on the multiplier
     sheet's own tAutoReset flag, and it reaches the program only from a
     contest file.  It is here rather than in a display group because crJ: 2
     says the same thing its one reader does -- it is a property of the
     contest being run, not of the operator's screen.
   *)
   TMultSettings = class(TSettingsGroup)
   private
      FByBand: boolean;
      FByMode: boolean;
      FSheetAutoReset: boolean;
   public
      constructor Create;
      class function IsContestScoped: boolean; override;
   published
      // Was MultByBand in logdupe.pas. MULT BY BAND.
      property ByBand: boolean read FByBand write FByBand;
      // Was MultByMode in logdupe.pas. MULT BY MODE.
      property ByMode: boolean read FByMode write FByMode;
      // Was MultReset in logdupe.pas. MULT SHEET AUTO RESET.
      property SheetAutoReset: boolean read FSheetAutoReset write FSheetAutoReset;
   end;

   (*
     QTCs -- the traffic exchanged in the WAE contests, and nowhere else.

     BOTH NAMES DERIVE EXACTLY.  Enable is what fcontest sets for WAEDC;
     Minutes is a BOOLEAN despite its name -- it chooses whether the QTC
     serial is sent with the minutes of the hour appended -- and its row
     said crType: ctBoolean, so the type here is not a narrowing of an
     integer.
   *)
   TQtcSettings = class(TSettingsGroup)
   private
      FEnable: boolean;
      FMinutes: boolean;
      FExtraSpace: boolean;
      FQrs: boolean;
      procedure SetEnable(aValue: boolean);
   public
      constructor Create;
      class function IsContestScoped: boolean; override;
   published
      (* Was QTCsEnabled in logwind.pas. QTC ENABLE. The setter raises the
        change: the log's QTC column follows it (uSettingsEffects, issue 487). *)
      property Enable: boolean read FEnable write SetEnable;
      // Was QTCMinutes in logwind.pas. QTC MINUTES.
      property Minutes: boolean read FMinutes write FMinutes;
      (* Was QTCExtraSpace in logwae.pas -- whether the QTC line is sent
        with wider spacing. QTC EXTRA SPACE derives exactly. *)
      property ExtraSpace: boolean read FExtraSpace write FExtraSpace;
      (* Was QTCQRS -- send the QTC slower than the rest. QTC QRS derives
        exactly too, which is why this group needs no alias at all. *)
      property Qrs: boolean read FQrs write FQrs;
   end;

   (*
     AUTOMATIC DUPE CHECKING, separately for CQ and for search and pounce.

     THE PAIR TAutoSapSettings' HEADER DELIBERATELY LEFT BEHIND.  It says so:
     "NEITHER IS CONTEST STATE, which is what made them safe to move while
     the neighbouring AUTO DUPE ENABLE pair was not: nothing outside the
     config reader writes these, whereas fcontest.pas assigns
     AutoDupeEnableCQ and AutoDupeEnableSandP for six different contests."
     That was the right call at the time and it is what IsContestScoped
     exists to answer -- the objection was never that the values could not
     be properties, it was that streaming them into tr4w.json would make one
     contest's rule the station's default.  A contest-scoped group is not
     streamed.

     ENABLE S AND P CANNOT DERIVE.  'EnableSAndP' gives ENABLE SAND P,
     because a capital that follows a capital does not start a word -- and
     it should not, or UDPPort would be U D P PORT.  So one alias.
   *)
   TAutoDupeSettings = class(TSettingsGroup)
   private
      FEnableCq: boolean;
      FEnableSAndP: boolean;
   public
      constructor Create;
      class function IsContestScoped: boolean; override;
   published
      // Was AutoDupeEnableCQ in logdupe.pas. AUTO DUPE ENABLE CQ.
      property EnableCq: boolean read FEnableCq write FEnableCq;
      (* Was AutoDupeEnableSandP in logdupe.pas.  Answers to
        AUTO DUPE ENABLE S AND P -- see BuildCommandMap. *)
      property EnableSAndP: boolean read FEnableSAndP write FEnableSAndP;
   end;

   (*
     THE REST OF THE CONTEST'S RULES -- the eight whose legacy names share no
     first word, so each carries an alias.

     THE DOMESTIC FILE IS THE ONE WITH TEETH.  It was a FileNameType -- a
     MAX_PATH array of AnsiChar -- appended to with pointer arithmetic in
     two units, and the bound it needed was the array's.  A string has no
     bound to get wrong.  The two sites that built it are ordinary
     concatenation now; see fcontest.pas and LogCfg.pas.
   *)
   (*
     THIS POSITION'S IDENTITY ON A MULTI-OP NETWORK.

     BOTH NAMES DERIVE EXACTLY, and the group exists because they share a
     subject rather than to make them derive: COMPUTER ID and COMPUTER NAME
     are what an operator has always typed.

     THE ID IS LOAD-BEARING AND IS NOT A LABEL. TR4WServer indexes station
     status BY THE LETTER -- uNet turns it into StatusArray[Ord(id) - Ord('A')
     + 1] -- so two positions sharing one letter overwrite each other's row,
     which is what the "computer ID already in use" message is about. That is
     why the row was ctAlphaChar: A..Z, refused outright, rather than any
     character. The rule survives the move as a registered value check; see
     RegisterSettingValueCheck and uCFG's registration of it.

     #0 IS THE UNSET VALUE AND HAS TO STAY ONE. MainUnit asks
     `not (Id in ['A'..'Z'])` before opening the network window and prompts
     for the setting; a plausible default of 'A' would silently make every
     un-configured station claim the first slot.

     NEITHER IS BROADCAST. Both rows carried crNetwork: 0, which is the one
     sensible answer for a setting whose entire purpose is to be different at
     each position.
   *)
   TComputerSettings = class(TSettingsGroup)
   private
      FId: AnsiChar;
      FName: string;
      procedure SetName(const aValue: string);
   public
      constructor Create;
   published
      // Was the global ComputerID in logstuff.pas. COMPUTER ID.
      property Id: AnsiChar read FId write FId;
      (* Was ComputerName, a Str10. COMPUTER NAME.

        crP: 6 WAS SetComputerName, which tells the other positions the name
        changed, so the setter raises the change and uSettingsEffects sends
        it. The old hook ran only from Preferences. *)
      property Name: string read FName write SetName;
   end;

   (*
     ROTATOR DEFAULTS AND OPERATOR PRESETS.

     TWO ALIASES FOR ONE REASON: the commands spell the product's name as a
     single word, PSTROTATOR, and no identifier can produce that without
     making the group PstRotator and the derived names PST ROTATOR .... The
     group is named for the JOB rather than the product, because a second
     rotator bridge would belong in it.

     uRotatorControl copies the legacy connection defaults into its own live
     record. The rotator window owns editing the station's preset targets.
   *)
   TRotatorSettings = class(TSettingsGroup)
   private
      FRotatorType: string;
      FPort: string;
      FIpAddress: string;
      FUdpPort: TRotatorUdpPort;
      FPresets: TStrings;
      FPresetLabels: TStrings;
   public
      constructor Create;
      destructor Destroy; override;
   published
      (*
        WHICH ROTATOR, AS A TOKEN -- 'NONE', 'DCU1', 'ORION', 'YAESU',
        'ALFA SPID', 'PSTROTATOR'. Was the global ActiveRotatorType.

        A STRING, AND THE ENUM STAYS WITH THE SUBSYSTEM, for the reason
        ExternalLogger.LoggerType is a string: the rotator is a subsystem and
        its taxonomy supports the factory, not the settings model. The
        rotator registry already keyed its drivers by string id, so the
        legacy seed wanted this spelling anyway and used to derive it from
        the enum.

        ROTATOR TYPE, aliased.
      *)
      property RotatorType: string read FRotatorType write FRotatorType;
      (* THE PORT, AS THE OS NAME -- 'COM7', '/dev/ttyUSB0', '' for none.
        NY4I, 2026-09-13: "ports should be the OS name... not pretty but what
        the user would expect versus an artificial abstraction."

        Was the global ActiveRotatorPort, a PortType ordinal rendered through
        PortTypeSA as 'SERIAL 7' -- a spelling that exists nowhere but inside
        TR4W and cannot name a port off Windows at all.

        IT FEEDS THE LEGACY SEED ONLY. The rotator LIBRARY holds a port per
        rotator and OpenRotatorPorts opens those; this is what one rotator is
        seeded from on a station that has never opened the Rotators page.

        ROTATOR PORT, aliased -- the derived name would say ROTATOR twice. *)
      property Port: string read FPort write FPort;
      // Was the global PSTRotatorIPAddress in logstuff.pas.
      property IpAddress: string read FIpAddress write FIpAddress;
      // Was PSTRotatorUDPPort.
      property UdpPort: TRotatorUdpPort read FUdpPort write FUdpPort;
      // Preserve an empty entry for each skipped preset slot.
      property Presets: TStrings read FPresets;
      (* What each preset is called, slot for slot beside Presets (issue 462).
        Display only. Like Presets it is no command. Absent from an older file,
        which leaves it empty. *)
      property PresetLabels: TStrings read FPresetLabels;
   end;

   (*
     THE DUPE SHEET -- the window listing calls already worked.

     ONE DERIVES AND ONE DOES NOT. DUPE SHEET AUTO RESET derives exactly;
     AUTO DISPLAY DUPE QSO buries the subject in the middle, which no
     property path can do.

     AUTO RESET DEFAULTS TRUE, and that is not the zero a record starts
     with: logstuff declared `Sheet: DupeAndMultSheet = (tAutoReset: True)`,
     and that typed constant went with the field. Losing the True would
     leave a stale dupe sheet across a band change with nothing to say why.

     DupeSheetEnable STAYS IN THE RECORD. It is not a config command -- no
     CFGCA row names it -- so it is not a setting and moving it would be a
     different change.
   *)
   TDupeSheetSettings = class(TSettingsGroup)
   private
      FAutoReset: boolean;
      FAutoDisplayQso: boolean;
   public
      constructor Create;
   published
      // Was Sheet.tAutoReset in logstuff.pas. DUPE SHEET AUTO RESET.
      property AutoReset: boolean read FAutoReset write FAutoReset;
      // Was the global AutoDisplayDupeQSO. AUTO DISPLAY DUPE QSO.
      property AutoDisplayQso: boolean
         read FAutoDisplayQso write FAutoDisplayQso;
   end;

   (*
     THE COUNTRY DATABASE. Country.UpdateCheckOnStartup derives CTY UPDATE
     CHECK ON STARTUP exactly.

     COUNTRY INFORMATION FILE (Country.InformationFile) WAS REMOVED
     2026-11-21 (NY4I). Nothing read it, here or in D7. The name is in
     uCFG.RETIRED_COMMANDS, so an old .cfg line is accepted and ignored, and
     a tr4w.json that still carries "InformationFile" in this group loads:
     the de-streamer skips a member no property carries, and the next save
     drops it.
   *)
   TCountrySettings = class(TSettingsGroup)
   private
      FUpdateCheckOnStartup: boolean;
   public
      constructor Create;
   published
      (* Was CTYUpdateCheckOnStartup in uCFG -- ask tr4w.net whether a
        newer CTY.DAT exists, once, at startup. *)
      property UpdateCheckOnStartup: boolean
         read FUpdateCheckOnStartup write FUpdateCheckOnStartup;
   end;

   (*
     THE GRID MAP. One setting -- the four-character square at the centre of
     the map -- and GridMap.Center derives GRID MAP CENTER exactly.

     ITS ONE READER IS UNREACHABLE. MoveGridMap in logedit walks the centre
     square with the arrow keys and nothing calls it, and
     EditableLog.DisplayGridMap has an empty body. Migrated rather than
     withdrawn: the command keeps parsing and an existing .cfg keeps being
     understood.
   *)
   TGridMapSettings = class(TSettingsGroup)
   private
      FRadiusOfEarth: double;
      FCenter: string;
   published
      // Was the global GridMapCenter in logstuff.pas, a GridString.
      property Center: string read FCenter write FCenter;
      (* Was RadiusOfEarth in loggrid.pas -- the radius the DISPLAYED distance
        and heading use (LOGGRID.GetDisplayDistanceBetweenGrids,
        GetBeamHeading), in kilometres. IT NEVER MOVES A CONTEST'S POINTS
        (NY4I, 2026-12-14): scoring measures on the built-in radius or the
        sphere its sponsor names. ZERO MEANS "THE DEFAULT RADIUS", not
        "no distance": loggrid multiplies a positive value by 1000 and
        otherwise uses DefaultRadiusOfEarth, 6378137 metres. Whether a
        distance is SHOWN is Log.DistanceMode's question.

        ITS BOUND IS A REGISTERED CHECK, NOT A SUBRANGE. A subrange is an
        ordinal type and this is a double, so the range that was crMin and
        crMax -- divided by ten, which is what the old ctReal arm did --
        is registered against the path by uCFG instead. *)
      property RadiusOfEarth: double
         read FRadiusOfEarth write FRadiusOfEarth;
   end;

   (*
     QSX -- a DX station listening on a frequency other than its own.
     Qsx.Enable derives QSX ENABLE, and logpack is the single reader: with
     it False, a spot's notes are never scanned for a listening frequency.
   *)
   TQsxSettings = class(TSettingsGroup)
   private
      FEnable: boolean;
   public
      constructor Create;
   published
      // Was the global QSXEnable in logstuff.pas.
      property Enable: boolean read FEnable write FEnable;
   end;

   (*
     SENDING A MESSAGE -- the memories, however they are keyed.

     MESSAGE ENABLE IS THE GATE FOR ALL OF THEM, CW and voice alike, which
     is why this is its own group rather than part of TCwSettings: MainUnit
     tests `Settings.Dvk.Enable and Settings.Message.Enable` in one breath.

     THE OTHER THREE ARE ALIASED, and all three for the same historical
     reason -- the names predate any grouping. DE ENABLE decides whether a
     call is sent as "DE <call>"; the two QSL keys fire a memory directly
     from the entry field.

     THE KEY NUMBERS ARE WHY QUICK QSL KEY 1 CANNOT DERIVE: the rule splits
     at a capital and a digit is not one, so Key1 stays welded to the word
     before it.

     BOTH KEYS ARE Char, hence WideChar here, and both were Char globals
     written one byte at a time through a PAnsiChar. See the note on
     Cw.StartSendingNowKey, which had the same defect.
   *)
   TMessageSettings = class(TSettingsGroup)
   private
      FEnable: boolean;
      FDeEnable: boolean;
      FQuickQslKey1: Char;
      FQuickQslKey2: Char;
      FAutoQslInterval: TAutoQslInterval;
      procedure SetAutoQslInterval(aValue: TAutoQslInterval);
   public
      constructor Create;
   published
      // Was the global MessageEnable in logstuff.pas. MESSAGE ENABLE.
      property Enable: boolean read FEnable write FEnable;
      // Was DEEnable.
      property DeEnable: boolean read FDeEnable write FDeEnable;
      // Was QuickQSLKey1.
      property QuickQslKey1: Char read FQuickQslKey1 write FQuickQslKey1;
      // Was QuickQSLKey2.
      property QuickQslKey2: Char read FQuickQslKey2 write FQuickQslKey2;
      (* Was the global AutoQSLInterval in logstuff -- send the QSL message
        automatically every N QSOs, and 0 switches it off.

        AUTO QSL INTERVAL, aliased.

        THE SETTER RE-SEEDS THE COUNTDOWN, which was F_AUTO_QSL_INTERVAL,
        crA: 6. AutoQSLCount is the live counter the logger decrements; this
        is the setting it reloads from. Two keystrokes adjust the interval on
        the fly and BOTH carried the re-seed by hand, which is two spellings
        of one rule -- there is one now. *)
      property AutoQslInterval: TAutoQslInterval
         read FAutoQslInterval write SetAutoQslInterval;
   end;

   (*
     THE CONTEST'S OWN PARAMETERS -- AND THIS GROUP IS CONTEST-SCOPED.

     BOTH ARE ASSIGNED BY FCONTEST WHEN A CONTEST LOADS, which is the exact
     signature TBandSettings records: QSO NUMBER BY BAND is set True for two
     VHF contests, INITIAL EXCHANGE OVERWRITE for four others, and NOTHING
     EVER SETS EITHER BACK. As station settings they would be written to
     settings\tr4w.json by the next unrelated Preferences save, and a VHF
     field day would permanently give a station per-band serial numbers.

     NEITHER IS A PREFERENCE THE STATION HOLDS. A different contest at the
     same station wants a different answer, which is the question NY4I's
     rule asks -- a contest parameter belongs in the contest config in the
     database and never in tr4w.json.

     WHY THEY ARE IN ONE GROUP DESPITE BEING UNRELATED FEATURES: the scope
     is a property of the GROUP, not of the property, so a contest-scoped
     setting has to live in a contest-scoped group. Both aliases exist
     because that group name necessarily leads the derived name with
     CONTEST.
   *)
   TContestSettings = class(TSettingsGroup)
   private
      FCountDomesticCountries: boolean;
      FDigitalModeEnable: boolean;
      FDomesticFilename: string;
      FExchangeMemoryEnable: boolean;
      FMultipleBands: boolean;
      FMultipleModes: boolean;
      FSprintQsyRule: boolean;
      FQsoNumberByBand: boolean;
      FInitialExchangeOverwrite: boolean;
      FContactsPerPage: TContactsPerPage;
      FMinitourDuration: TTourDuration;
      FLiteralDomesticQth: boolean;
      FCustomInitialExchangeString: string;
      FInitialExchangeFilename: string;
      FUseCallHistoryFile: boolean;
      FCallHistoryFilename: string;
      FName: string;
      FTitle: string;
      FCategoryAssisted: tCategoryAssisted;
      FCategoryBand: tCategoryBand;
      FCategoryMode: tCategoryMode;
      FCategoryOperator: tCategoryOperator;
      FCategoryPower: tCategoryPower;
      FCategoryTransmitter: tCategoryTransmitter;
      FCategoryOverlay: string;
      FCategoryStation: string;
      FBand: string;
      FContestToken: string;
      FInitialExchangeCursorPos: string;
      FInitialExchangeSource: string;
      FMode: string;
      FMyContinent: string;
      FQslMode: string;
      FSingleBandScore: string;
      FMultReportMinimumBands: integer;
      FHamscoreEnable: boolean;
      FR150SMode: boolean;
      FRfoblMode: boolean;
      procedure SetBand(const aValue: string);
      procedure SetDomesticFilename(const aValue: string);
      procedure SetContestToken(const aValue: string);
      procedure SetInitialExchangeCursorPos(const aValue: string);
      procedure SetInitialExchangeSource(const aValue: string);
      procedure SetMode(const aValue: string);
      procedure SetMyContinent(const aValue: string);
      procedure SetQslMode(const aValue: string);
      procedure SetSingleBandScore(const aValue: string);
      procedure SetName(const aValue: string);
      procedure SetMinitourDuration(aValue: TTourDuration);
      procedure SetUseCallHistoryFile(aValue: boolean);
      procedure SetCallHistoryFilename(const aValue: string);
   public
      constructor Create;
      class function IsContestScoped: boolean; override;
   published
      (* Was CountDomesticCountries in logdupe.pas -- whether domestic
        countries count as country multipliers.  COUNT DOMESTIC COUNTRIES. *)
      property CountDomesticCountries: boolean
         read FCountDomesticCountries write FCountDomesticCountries;
      (* Was DigitalModeEnable in logwind.pas -- whether Digital is a mode
        this contest has at all.  DIGITAL MODE ENABLE. *)
      property DigitalModeEnable: boolean
         read FDigitalModeEnable write FDigitalModeEnable;
      (* Was DomQTHDataFileName in logdupe.pas -- the .DOM file naming this
        contest's domestic multipliers.  DOMESTIC FILENAME.

        IT HOLDS A NAME. NEVER A PATH -- 2026-09-20.

        It used to hold a bare name while a contest file was being read and
        the FULL RESOLVED PATH afterwards, because LogCfg wrote its answer
        back here. That value is contest-scoped, so it was captured into the
        contest .db -- and an absolute path is not a fact about a contest.
        NY4I's ARRL DX log on Linux Mint came back the next launch as

          /tmp/.mount_TR4W-5EnhBOm/usr/bin/dom\/tmp/.mount_TR4W-5olHkON/usr/bin/dom/s48p14dc.dom

        one run's mount point wrapped around the previous run's, and a modal
        saying the file could not be found. An AppImage mounts somewhere new
        every time; so does a memory stick, an install that moves, and a log
        carried to another machine.

        THE SETTER ENFORCES IT rather than every reader remembering to, and
        that is what HEALS an existing log: a poisoned row is reduced to
        s48p14dc.dom the moment it is applied, whichever source applied it --
        the .db, a contest .cfg, a peer, or FCONTEST itself. The resolution
        to a real file is LogCfg's, into a local, and is not written back. *)
      property DomesticFilename: string
         read FDomesticFilename write SetDomesticFilename;
      (* Was ExchangeMemoryEnable in logdupe.pas -- offer the exchange this
        station sent last time.  EXCHANGE MEMORY ENABLE. *)
      property ExchangeMemoryEnable: boolean
         read FExchangeMemoryEnable write FExchangeMemoryEnable;
      (* Was MultipleBandsEnabled in logwind.pas -- whether the contest is
        worked on more than one band.  MULTIPLE BANDS. *)
      property MultipleBands: boolean read FMultipleBands write FMultipleBands;
      (* Was MultipleModesEnabled in logwind.pas.  MULTIPLE MODES. *)
      property MultipleModes: boolean read FMultipleModes write FMultipleModes;
      (* Was SprintQSYRule in logwind.pas -- the sprint rule that a station
        calling CQ must move after a QSO.  SPRINT QSY RULE. *)
      property SprintQsyRule: boolean read FSprintQsyRule write FSprintQsyRule;
      // Was the global QSONumberByBand in logstuff.pas.
      property QsoNumberByBand: boolean
         read FQsoNumberByBand write FQsoNumberByBand;
      // Was InitialExchangeOverwrite {KK1L: 6.70}.
      property InitialExchangeOverwrite: boolean
         read FInitialExchangeOverwrite write FInitialExchangeOverwrite;
      (* THE FOUR BELOW ARE HERE BECAUSE FCONTEST ASSIGNS THEM PER
        CONTEST and nothing ever sets them back -- the same reason
        QSO NUMBER BY BAND and INITIAL EXCHANGE OVERWRITE are. A group
        that is contest-scoped is kept out of settings\tr4w.json and
        captured into the contest database instead, which is exactly
        what a value the contest chooses needs. *)
      (* Was ContactsPerPage in logwind -- how many QSOs a printed page
        holds. FCONTEST sets 40 for one contest. *)
      property ContactsPerPage: TContactsPerPage
         read FContactsPerPage write FContactsPerPage;
      (* Was TourDuration -- the minutes a minitour lasts, shown as the tour
        bar on the main window. A contest's class states it (FCONTEST's
        ApplySessionDefaults); an operator may state it too (issue 484), and
        the vocabulary registered below refuses 1..4 (uMinitour).

        A SETTER, so a change while the program runs shows or hides the tour
        row: uSettingsEffects' arm calls MainUnit.ApplyMinitourSetting. *)
      property MinitourDuration: TTourDuration
         read FMinitourDuration write SetMinitourDuration;
      (* Was LiteralDomesticQTH -- SHOW AND EXPORT the received domestic
        QTH as typed (QTHString) rather than the multiplier it resolved to
        in the .DOM file (DomesticQTH). It does not stop the lookup. Read by
        the log window's QTH column and the Cabrillo received column
        (PostUnit.CabrilloReceivedQTH, issue #109). FCONTEST writes the
        contest's own statement (DescribeSession) here; the operator may
        state it too. *)
      property LiteralDomesticQth: boolean
         read FLiteralDomesticQth write FLiteralDomesticQth;
      (* Was CustomInitialExchangeString, a Str40 -- the exchange the
        editor offers when there is no history for a station. *)
      property CustomInitialExchangeString: string
         read FCustomInitialExchangeString
         write FCustomInitialExchangeString;
      (* Was the global TR4W_INITIALEX_FILENAME in VC.pas, a FileNameType
        buffer.  The file of pre-loaded callsign/exchange pairs -- INITIAL.EX
        by default -- which logdupe reads at contest load.

        ON THE CONTEST GROUP, not Files, because it is chosen per contest the
        way DomesticFilename beside it is. INITIAL EXCHANGE FILENAME, aliased:
        the derived name would say CONTEST first. *)
      property InitialExchangeFilename: string
         read FInitialExchangeFilename
         write FInitialExchangeFilename;
      (* A CALL HISTORY FILE -- 2026-11-07 (uCallHistory). Whether to read one
         at contest open, and which: CALL HISTORY FILENAME is a bare name
         looked for in the CallHistoryFiles folder (the writable data
         directory's, then the one beside the program), or a full path;
         blank is the contest's own default (TContestBase.CallHistoryFileName:
         ARRL-SS-CW.txt / ARRL-SS-SSB.txt for Sweepstakes, the site's names,
         with SSCW.txt / SSSSB.txt as the legacy fallback).
         What a row prefills is the contest's (TContestBase.CallHistoryFields);
         a contest that names no field reads nothing. OFF by default, so a
         station that never sets it behaves as before. Contest-scoped like
         INITIAL EXCHANGE FILENAME beside it: each log states its own. Both
         aliased: the derived names would say CONTEST first. *)
      (* BOTH REPORT A CHANGE: uSettingsEffects re-reads the file while the
        contest runs, so turning the setting on needs no restart. *)
      property UseCallHistoryFile: boolean
         read FUseCallHistoryFile
         write SetUseCallHistoryFile;
      property CallHistoryFilename: string
         read FCallHistoryFilename
         write SetCallHistoryFilename;
      (* THE CONTEST'S NAME, as it appears in the Cabrillo header and the
        title bar.  Was the global ContestName, a Str80 -- one of the two
        ShortStrings CFGCA still addressed.

        FCONTEST ASSIGNS IT PER CONTEST and nothing sets it back, which is
        why it is here rather than among the station settings: the same
        reason QsoNumberByBand and InitialExchangeOverwrite are.  A contest
        .cfg may override it, and six do.

        CONTEST NAME derives exactly from Contest.Name.

        THE SETTER IS WHY THIS IS NOT A PLAIN FIELD.  The row carried
        crA: F_CONTEST_NAME, which called SetContestTitle -- so the title
        was rebuilt when a CONFIG LINE set the name and not when anything
        else did.  Changed() reaches uSettingsEffects, which rebuilds it
        however the name was set. *)
      property Name: string read FName write SetName;
      (* THE FULL TITLE -- '2026 CQ WW DX NY4I' -- built by SetContestTitle
        from the year, the name and the station callsign.  Was the global
        ContestTitle, a ShortString.

        DERIVED, BUT STILL A SETTING: a contest .cfg may state one outright,
        and CONTEST TITLE derives exactly. *)
      property Title: string read FTitle write FTitle;
      (* THE CABRILLO ENTRY CATEGORIES.

        CONTEST-SCOPED, AND THAT IS NY4I'S RULING (2026-09-13): "items such as
        the number of transmitters, assisted/unassisted, etc go with the
        contest file", while the station-static header fields -- address,
        name, email -- default from settings. All of it is copied into the
        contest file as a point in time; what lives here is the DEFAULT.

        Each carries an alias: the command names are hyphenated
        (CATEGORY-BAND), which no property path can produce. *)
      property CategoryAssisted: tCategoryAssisted
         read FCategoryAssisted write FCategoryAssisted;
      property CategoryBand: tCategoryBand
         read FCategoryBand write FCategoryBand;
      property CategoryMode: tCategoryMode
         read FCategoryMode write FCategoryMode;
      property CategoryOperator: tCategoryOperator
         read FCategoryOperator write FCategoryOperator;
      property CategoryPower: tCategoryPower
         read FCategoryPower write FCategoryPower;
      property CategoryTransmitter: tCategoryTransmitter
         read FCategoryTransmitter write FCategoryTransmitter;
      (* THE OVERLAY, AND IT NEVER HAD A HOME -- which is why its row was a
        defect rather than a migration.

        CATEGORY-OVERLAY's CFGCA row carried crAddress: pointer(49), the SAME
        ListParamArray slot as CATEGORY-TRANSMITTER, so an overlay line was
        matched against the TRANSMITTER spellings: a real overlay value
        ('ROOKIE', 'TB-WIRES', 'CLASSIC') matched none of them and the line
        was REFUSED, which LogCfg reports as a modal "invalid statement in
        config file". A value that happened to match ('LIMITED') silently set
        the transmitter category instead.

        A STRING, not an enum, because the overlay list is a string table in
        PostUnit that the Cabrillo summary form fills its combo from -- there
        is no enum to move. *)
      property CategoryOverlay: string
         read FCategoryOverlay write FCategoryOverlay;
      (* THE STATION CATEGORY, a contest item seeded by the station default
        as the overlay is (NY4I, 2026-11-20, the Florida QSO Party: its
        Cabrillo specification names FIXED, MOBILE, EXPEDITION, SCHOOL). It
        was a copy in the global Cabrillo header store ('_CATEGORY-STATION'),
        which nothing writes now and which is read only as the station
        default when this holds none and nothing stated it
        (uCbrSum.StationCategoryInForce). A STRING, as the overlay, because
        the list is a
        PostUnit string table and a contest may name its own
        (TContestBase.CabrilloStationCategories). *)
      property CategoryStation: string
         read FCategoryStation write FCategoryStation;
      (* MORE TOKENS, on the pattern the four (retired) multiplier modes set.

        EACH ENUM STAYS WITH THE SUBSYSTEM THAT OWNS IT -- ContestType with
        the contest table, BandType with the band plan, ContinentType with
        CTY.DAT's zone/continent data, ModeType and ExchangeType with the
        engine. The SETTING is the token a config file has always written, and
        uSettingsEffects assigns the ordinal.

        THE SETTERS ARE THE APPLY, exactly as the ckList rows were. *)
      property Band: string read FBand write SetBand;
      (* CONTEST, whose property cannot be called Contest: the group already
        is. The command name is aliased. *)
      property ContestToken: string read FContestToken write SetContestToken;
      property InitialExchangeCursorPos: string
         read FInitialExchangeCursorPos write SetInitialExchangeCursorPos;
      (* INITIAL EXCHANGE SOURCE -- issue 391. How the initial exchange is
        filled in, overriding the contest's own choice for this contest only:
        CONTEST DEFAULT (the contest decides, as it always has) or one of D7's
        INITIAL EXCHANGE spellings (uInitialExchangeSource.InitialExchangeSourceSA,
        the registered vocabulary). Contest-scoped like the rest of this group.
        THE SETTER RAISES THE CHANGE, and uSettingsEffects hands it to
        FCONTEST.ApplyInitialExchangeSource, the one place it is applied -- so
        it takes effect whenever it arrives: a stored row replayed after the
        contest is set up, Preferences, a .cfg line, a peer. NOT the retired
        INITIAL EXCHANGE, whose placeholder rows in older logs must not turn a
        contest's lookup off. Aliased: the derived name would lead with
        CONTEST. *)
      property InitialExchangeSource: string
         read FInitialExchangeSource write SetInitialExchangeSource;
      property Mode: string read FMode write SetMode;
      (* MY CONTINENT. NY4I kept this out of an earlier batch because it has
        71 references in LOGSTUFF -- scoring, multipliers, DX/domestic
        decisions -- and /EXPORT skips the JSON apply, so a csJSON flip could
        have changed an exported log. As a TOKEN with an effect that assigns
        the same global the row did, neither of those is true: the ordinal
        still arrives, from the same table, at the same point. *)
      property MyContinent: string read FMyContinent write SetMyContinent;
      property QslMode: string read FQslMode write SetQslMode;
      property SingleBandScore: string
         read FSingleBandScore write SetSingleBandScore;

      (* HOW MANY BANDS A MULTIPLIER MUST BE WORKED ON before the mult report
        lists it. Was the global MultReportMinimumBands in logstuff.

        AN ALLOW-LIST, NOT A RANGE -- (2, 3, 4) -- registered from uCFG's own
        const array, so the drop-down and the refusal are one statement.

        MULT REPORT MINIMUM BANDS, aliased: the derived name would put CONTEST
        in front of a command an operator has typed for years. *)
      property MultReportMinimumBands: integer
         read FMultReportMinimumBands write FMultReportMinimumBands;

      (* THE FOUR MULTIPLIER MODES, QSO POINT METHOD, EXCHANGE RECEIVED AND
        INITIAL EXCHANGE STOOD HERE AS TOKENS until M10 S2 (2026-10-14). They
        are retired -- uCFG.RETIRED_COMMANDS, NY4I's Q4 ruling: the contest's
        class decides them, and user-defined contests are a future feature to
        be designed another way. A stored row or a .cfg line naming one is
        accepted, logged and ignored. *)
      (*
        POST LIVE SCORES FOR THIS CONTEST.

        THE CONTEST'S, NOT THE STATION'S (NY4I, 2026-09-12). Whether scores
        are posted is a decision per contest -- a club event yes, a casual
        weekend no -- while WHERE they are posted and AS WHOM do not change
        from one contest to the next. Those stay in Settings.Hamscore.

        THE SPLIT IS FORCED BY THE MECHANISM AS WELL AS BY THE MEANING: scope
        is a property of the whole GROUP, so a group cannot be half
        contest-scoped. Moving the one member is the only way to say this.
      *)
      property HamscoreEnable: boolean
         read FHamscoreEnable write FHamscoreEnable;
      (*
        Was CTY.ctyR150SMode -- a field of the country-database record.

        IT OVERLAYS AN EXTRA COUNTRY FILE. With it on, startup reads
        r150s.dat over CTY.DAT so the Russian oblast prefixes resolve the way
        the R150S award counts them; RfoblMode does the same with rfobl.dat.

        CONTEST-SCOPED, AND THAT IS A FIX RATHER THAN A FILING DECISION.
        FCONTEST turns them on for particular contests and NOTHING EVER TURNS
        THEM OFF, which is the exact signature that placed QSO NUMBER BY BAND
        in this group. As a station setting, one Russian contest left every
        later contest at that station resolving prefixes by an award's rules.
      *)
      property R150SMode: boolean read FR150SMode write FR150SMode;
      // Was CTY.ctyRFOblMode. See R150SMode.
      property RfoblMode: boolean read FRfoblMode write FRfoblMode;
   end;

   (*
     THE MAIN WINDOW'S FONT -- face, size and weight.

     ONE NAME DERIVES EXACTLY, FONT SIZE. The other two are TR4W's flat
     spellings, BOLD FONT and MAIN FONT, and carry aliases.

     ALL THREE NEED A RESTART and are registered saying so. That is not the
     usual answer for this model -- a setter normally applies its own side
     effect -- but the font is handed to every main-window element once, at
     CreateMainWindow, and nothing re-reads these afterwards. Claiming
     otherwise would be a lie the Preferences page repeats to the operator.

     THE COLOURS ARE NOT HERE and must not move here. Element colours have
     their own structured store -- the `colors` section of
     settings\tr4w.json, written by uRadioConfigStore -- and folding
     a font into it, or it into this, is a merge of two models rather
     than a migration of one.
   *)
   TFontSettings = class(TSettingsGroup)
   private
      FSize: TMainFontSize;
      FBold: boolean;
      FFace: string;
   public
      constructor Create;
   published
      (* Was the global FontSize in VC.pas. A STEP, NOT A POINT SIZE -- see
        TMainFontSize. FONT SIZE derives with no alias. *)
      property Size: TMainFontSize read FSize write FSize;
      // Was the global BoldFont in VC.pas. BOLD FONT.
      property Bold: boolean read FBold write FBold;
      // Was the global MainFontName in VC.pas, a Str31. MAIN FONT.
      property Face: string read FFace write FFace;
   end;

   (*
     WHAT THE OPERATOR READS -- the display language.

     NEW 2026-09-19 (roadmap 6.3), NOT MIGRATED: there was no CFGCA row. The
     UI language was a --lang switch or the OS locale and nothing else, and a
     Mac has no practical command line -- an app started from Finder or the
     Dock gets no arguments -- so there was no way to choose.

     DISPLAY LANGUAGE derives with no alias. Station-scoped: it is how this
     operator reads the screen, which no contest decides, so it lives in
     settings\tr4w.json. Not shared with multi-op peers either -- each
     position may read a different language.

     ITS VALUE IS A CATALOGUE CODE ('de', 'pt_br'), and EMPTY MEANS "FOLLOW
     THE OPERATING SYSTEM". The vocabulary is registered by
     uEmbeddedTranslations from the catalogues the binary actually carries,
     so a hand-typed list cannot drift from what is loadable.

     READ BEFORE THIS OBJECT IS LOADED. The language has to be in force
     before the first form streams, which is before LoadSettingsForStartup;
     uTR4WConfigFile.StartupUILanguage reads it straight from the file, the
     way StartupLogLevel reads the log level. So a change takes effect at
     the NEXT start, and Preferences says so.
   *)
   TDisplaySettings = class(TSettingsGroup)
   private
      FLanguage: string;
      FMacAppearance: TMacAppearance;
      procedure SetMacAppearance(aValue: TMacAppearance);
   public
      constructor Create;
      (* STATION-ONLY. A contest .cfg naming DISPLAY LANGUAGE is logged and
        ignored -- see TSettingsGroup.IsStationOnly for why accepting it would
        be worse than useless. *)
      class function IsStationOnly: boolean; override;
   published
      property Language: string read FLanguage write FLanguage;
      (* LIGHT OR DARK WINDOWS ON macOS (issue 408). Default Light (NY4I,
        2026-12-23): TR4W's own colors are chosen for light windows. DISPLAY
        MAC APPEARANCE derives with no alias. Kept on every platform, so a
        settings file can move between machines; only macOS acts on it and
        only there does Preferences show it (uMacAppearance).

        A change applies at once, through uSettingsEffects. At startup it is
        read early, like Language, by uTR4WConfigFile.StartupMacAppearance:
        New Contest is shown before the settings are loaded. *)
      property MacAppearance: TMacAppearance
         read FMacAppearance write SetMacAppearance;
   end;

   (*
     THE STATIONS WINDOW -- the multi-op list of who is working whom.

     One setting, and the path derives its command exactly:
     Stations.CallsignsMask gives STATIONS CALLSIGNS MASK.
   *)
   TStationsSettings = class(TSettingsGroup)
   private
      FCallsignsMask: string;
      procedure SetCallsignsMask(const aValue: string);
   public
      constructor Create;
   published
      (* Was the global StationsCallsignsMask in VC.pas.

        A SUBSTRING FILTER, not a wildcard: uStations rejects a callsign
        the mask does not appear in, so an empty mask admits everything.

        THE SETTER IS THE OLD crP:12. That row pointed at
        SetStationsCallsignMask, which re-filters the list that is already
        on screen -- and it ran only when the config array applied the row,
        so the same edit made anywhere else left a stale window. The effect
        is raised in uSettingsEffects now, however the value arrives. *)
      property CallsignsMask: string
         read FCallsignsMask write SetCallsignsMask;
   end;

   (*
     THE REMAINING-MULTIPLIER WINDOWS.

     One setting, and it widens a column rather than adding text: with the
     domestic multiplier NAME shown, MainUnit gives the columns the prefix
     width instead of the base width.
   *)
   TRemainingMultsSettings = class(TSettingsGroup)
   private
      FShowDomesticName: boolean;
      FDisplayMode: RemainingMultDisplayModeType;
      procedure SetShowDomesticName(aValue: boolean);
      procedure SetDisplayMode(aValue: RemainingMultDisplayModeType);
   public
      constructor Create;
   published
      (* Was the global tShowDomesticMultiplierName in VC.pas. SHOW
        DOMESTIC MULTIPLIER NAME, so it carries an alias.

        THE SETTER IS THE OLD crP:9 -- UpdateRemainingMultsWindows, which
        rebuilds those windows at the new column width. Same story as the
        stations mask: the hook fired only for a config file, so a change
        made any other way left the columns as they were. *)
      property ShowDomesticName: boolean
         read FShowDomesticName write SetShowDomesticName;
      (* Was the global RemainingMultDisplayMode in logdom -- what happens to
        a multiplier once it is worked: nothing, erased from the list, or
        left in place and highlighted.

        REMAINING MULT DISPLAY MODE, aliased -- the command says MULT where
        the group says MULTS. Its row carried crP: 2, the remaining-mults
        rebuild, so the setter raises. *)
      property DisplayMode: RemainingMultDisplayModeType
         read FDisplayMode write SetDisplayMode;
   end;

   (*
     THE INITIAL EXCHANGE -- what TR4W offers before the other station
     sends anything.

     One setting today. The FILE it is read from, INITIAL EXCHANGE
     FILENAME, is still a CFGCA row: that row is ctFileName, and what a
     path setting has to validate is an open question rather than a
     mechanical move.
   *)
   TInitialExchangeSettings = class(TSettingsGroup)
   private
      FReverse: boolean;
   public
      constructor Create;
   published
      (* Was the global ReverseInitialEx in VC.pas. REVERSE INITIAL EX --
        the flat name puts the verb first, so it carries an alias.

        WHAT IT REVERSES is the ORDER OF TWO SOURCES, not the text: LOGEDIT
        normally computes an exchange and falls back to the callsigns list,
        and with this on it takes the callsigns list's answer instead. *)
      property Reverse: boolean read FReverse write FReverse;
   end;

   (*
     QZB -- the small random offset applied when tuning to a CW spot, so
     that everyone clicking the same spot does not land on the same
     frequency to the hertz.
   *)
   TQzbSettings = class(TSettingsGroup)
   private
      FRandomOffsetEnable: boolean;
   public
      constructor Create;
   published
      (* Was the global QZBRandomOffsetEnable in VC.pas. QZB RANDOM OFFSET
        ENABLE derives exactly, which is why the group is named for TR4W's
        own term rather than for the band map. *)
      property RandomOffsetEnable: boolean
         read FRandomOffsetEnable write FRandomOffsetEnable;
   end;

   (*
     THE SERIALPORTS GROUP WAS REMOVED 2026-11-21 (NY4I). Its one setting,
     SHOW ALL SERIAL PORTS (SerialPorts.ShowAll), had no reader here or in
     D7. The name is in uCFG.RETIRED_COMMANDS, and a tr4w.json that still
     carries a "SerialPorts" object loads: the de-streamer skips a member no
     property carries, and the next save drops it.
   *)

   (*
     THE MESSAGE TEMPLATES -- what TR4W sends when it answers a call, confirms
     a contact, says it has worked somebody before, or repeats an exchange.
     CW and phone are separate settings, because a phone one names a WAV file
     rather than holding text.

     THESE ARE CONTEST PARAMETERS, NOT STATION PREFERENCES, which is why this
     is a group of its own rather than properties added to Cw and Cq. The
     evidence is not a judgement call:

       FCONTEST ASSIGNS THEM. fcontest.pas writes the CQ exchange, the S&P
       exchange, the QSL, QSO-before, quick-QSL and call-corrected messages
       for named contests, and LogCfg.tSetupExchangeNumbers fills whatever is
       still empty from that contest's own exchange shape. A value a contest
       computes belongs to the contest.

       A CONTEST .cfg CARRIES THEM, in a section called [Messages].
       test/corpus/winter_fd_2025_w4ta/log.cfg holds
       "REPEAT S&P CW EXCHANGE=3I WCF 3I WCF" -- that is Winter Field Day's
       class and section, and it means nothing in any other contest.

       THE SETTINGS STORE HAD ALREADY FILED THE QUICK QSL MESSAGES UNDER
       'contest.'. That taxonomy predates this work and agrees with it.

     ASKED THE OTHER WAY -- would this value differ for a different contest at
     the same station? -- 'TU \ TEST' against '73 \ WFD' settles it.

     SO IsContestScoped IS TRUE, and every one of them stays out of
     settings\tr4w.json. See TR4WSettings.SkipContestScoped.

     THE CUT NUMBERS WENT THE OTHER WAY and are on TCwSettings: SHORT 0/1/2/9
     say how this operator sends a digit, which no contest decides.

     EVERY NAME NEEDS AN ALIAS, AND THAT IS NOT EVIDENCE THE DERIVATION RULE
     IS WRONG. The legacy spellings put the MODE IN THE MIDDLE -- CQ CW
     EXCHANGE, QSL SSB MESSAGE -- and six contain an ampersand, which no
     Pascal identifier yields. No property path produces either shape. The
     grouping is the model's; the names are the legacy's, and they go when the
     legacy formats stop being read.

     EIGHT OF THEM ANSWER TO MORE THAN ONE NAME. TR4W has always accepted the
     mode-less spelling -- CQ EXCHANGE, QSL MESSAGE -- as a synonym for the CW
     one, as two CFGCA rows sharing a single crAddress. Both keep working,
     through AlsoKnownAs.

     NO HOOKS ON ANY OF THE THIRTY ROWS: crA, crP and crC are zero throughout,
     so these are plain field writes. And no bounds -- crMin and crMax are zero
     too. The storage was Str40 for CW and a full ShortString for phone, which
     is a capacity rather than a rule anybody stated, so nothing here restates
     it as a length limit.

     THE DEFAULTS DO NOT COME FROM THE DECLARATIONS, and believing they did
     would have been silent data loss. Every initialiser in LogCW.pas is
     commented out and so is every line cfgdef.pas has for them, which reads
     as "these start empty" -- and thirteen of the seventeen do not.
     uCFG.InitializeStrings holds the real table, and it runs at startup
     BEFORE any configuration file is read, so its values are the defaults an
     operator who has configured nothing actually gets: '} OK %' for a
     corrected call, 'TU \ TEST' for a QSL, and a WAV file name for each of
     the seven phone messages. Those thirteen entries move into the
     constructor below and leave that table with two rows.

     THE FOUR THAT REALLY ARE EMPTY are the CW exchanges -- CQ, CQ name
     known, S&P and repeat S&P. Empty is load-bearing for them:
     LogCfg.tSetupExchangeNumbers fills each one ONLY IF it is still empty,
     so a non-empty default would suppress the contest's own exchange.
   *)
   TMessageTemplateSettings = class(TSettingsGroup)
   private
      FCallOkNowCw: string;
      FCallOkNowSsb: string;
      FCqExchangeCw: string;
      FCqExchangeCwNameKnown: string;
      FCqExchangeSsb: string;
      FCqExchangeSsbNameKnown: string;
      FQslCw: string;
      FQslSsb: string;
      FQsoBeforeCw: string;
      FQsoBeforeSsb: string;
      FQuickQslCw1: string;
      FQuickQslCw2: string;
      FQuickQslSsb: string;
      FRepeatSpExchangeCw: string;
      FRepeatSpExchangeSsb: string;
      FSpExchangeCw: string;
      FSpExchangeSsb: string;
      FCallOkNowDigital: string;
      FCqExchangeDigital: string;
      FCqExchangeDigitalNameKnown: string;
      FQslDigital: string;
      FQsoBeforeDigital: string;
      FQuickQslDigital: string;
      FRepeatSpExchangeDigital: string;
      FSpExchangeDigital: string;
   public
      constructor Create;
      class function IsContestScoped: boolean; override;
   published
      (* Was the global CorrectedCallMessage in LogCW.pas -- sent after the
        operator has fixed a callsign. CALL OK NOW CW MESSAGE, and also CALL
        OK NOW MESSAGE. *)
      property CallOkNowCw: string read FCallOkNowCw write FCallOkNowCw;
      // Was CorrectedCallPhoneMessage. CALL OK NOW SSB MESSAGE.
      property CallOkNowSsb: string read FCallOkNowSsb write FCallOkNowSsb;
      (* Was CQExchange -- the exchange sent after answering a CQ, and the
        template uExchangeBuilder substitutes the serial number into. CQ CW
        EXCHANGE, and also CQ EXCHANGE. *)
      property CqExchangeCw: string read FCqExchangeCw write FCqExchangeCw;
      (* Was CQExchangeNameKnown -- the same exchange when the call is already
        in the name database and SAY HI is on. *)
      property CqExchangeCwNameKnown: string
         read FCqExchangeCwNameKnown write FCqExchangeCwNameKnown;
      // Was CQPhoneExchange. CQ SSB EXCHANGE.
      property CqExchangeSsb: string read FCqExchangeSsb write FCqExchangeSsb;
      // Was CQPhoneExchangeNameKnown. CQ SSB EXCHANGE NAME KNOWN.
      property CqExchangeSsbNameKnown: string
         read FCqExchangeSsbNameKnown write FCqExchangeSsbNameKnown;
      // Was QSLMessage. QSL CW MESSAGE, and also QSL MESSAGE.
      property QslCw: string read FQslCw write FQslCw;
      // Was QSLPhoneMessage. QSL SSB MESSAGE.
      property QslSsb: string read FQslSsb write FQslSsb;
      (* Was QSOBeforeMessage. QSO BEFORE CW MESSAGE, and also QSO BEFORE
        MESSAGE. *)
      property QsoBeforeCw: string read FQsoBeforeCw write FQsoBeforeCw;
      // Was QSOBeforePhoneMessage. QSO BEFORE SSB MESSAGE.
      property QsoBeforeSsb: string read FQsoBeforeSsb write FQsoBeforeSsb;
      (* Was QuickQSLMessage1, and THREE legacy commands write it: QUICK QSL
        CW MESSAGE, QUICK QSL CW MESSAGE1 and QUICK QSL MESSAGE 1 were three
        CFGCA rows over one global. All three are kept rather than a spelling
        chosen, because a .cfg or a multi-op peer may use any of them. *)
      property QuickQslCw1: string read FQuickQslCw1 write FQuickQslCw1;
      // Was QuickQSLMessage2. QUICK QSL MESSAGE 2, the second quick-QSL key.
      property QuickQslCw2: string read FQuickQslCw2 write FQuickQslCw2;
      // Was QuickQSLPhoneMessage. QUICK QSL SSB MESSAGE.
      property QuickQslSsb: string read FQuickQslSsb write FQuickQslSsb;
      (* Was RepeatSearchAndPounceExchange -- sent when the exchange has
        already gone once. REPEAT S&P CW EXCHANGE, and also REPEAT S&P
        EXCHANGE. *)
      property RepeatSpExchangeCw: string
         read FRepeatSpExchangeCw write FRepeatSpExchangeCw;
      // Was RepeatSearchAndPouncePhoneExchange. REPEAT S&P SSB EXCHANGE.
      property RepeatSpExchangeSsb: string
         read FRepeatSpExchangeSsb write FRepeatSpExchangeSsb;
      (* Was SearchAndPounceExchange. S&P CW EXCHANGE, and also S&P
        EXCHANGE. *)
      property SpExchangeCw: string read FSpExchangeCw write FSpExchangeCw;
      // Was SearchAndPouncePhoneExchange. S&P SSB EXCHANGE.
      property SpExchangeSsb: string read FSpExchangeSsb write FSpExchangeSsb;
      (* THE DIGITAL SET (issue 464, NY4I 2026-12-13): what Enter sends in
        Digital mode, beside the CW and SSB sets. Every one is EMPTY unless a
        contest class stated a default (TSessionDefaults) or the operator
        edited it in Alt-P ('CQ DIG EXCHANGE' ...), and an empty one means
        "send the CW text", so a contest with no digital wording keeps
        sending what it always sent (uOtherMessages.OtherMessageForSend). The
        command names say DIG, the Alt-P and CQ DIG MEMORY spelling. *)
      property CallOkNowDigital: string
         read FCallOkNowDigital write FCallOkNowDigital;
      property CqExchangeDigital: string
         read FCqExchangeDigital write FCqExchangeDigital;
      property CqExchangeDigitalNameKnown: string
         read FCqExchangeDigitalNameKnown write FCqExchangeDigitalNameKnown;
      property QslDigital: string read FQslDigital write FQslDigital;
      property QsoBeforeDigital: string
         read FQsoBeforeDigital write FQsoBeforeDigital;
      property QuickQslDigital: string
         read FQuickQslDigital write FQuickQslDigital;
      property RepeatSpExchangeDigital: string
         read FRepeatSpExchangeDigital write FRepeatSpExchangeDigital;
      property SpExchangeDigital: string
         read FSpExchangeDigital write FSpExchangeDigital;
   end;

   TR4WSettings = class(TPersistent)
   private
      // command name -> property path, built once by walking the RTTI.
      FCommands: TStringList;
      (* THE PROPERTY PATHS OF THE CONTEST-SCOPED SETTINGS THE OPERATOR HAS
        STATED, for the contest that is open. See CommandIsStated. *)
      FStated: TStringList;
      FOnChanged: TSettingChanged;
      FExternalLogger: TExternalLoggerSettings;
      FSpotCollector: TSpotCollectorSettings;
      FQsorder: TQsorderSettings;
      FYccc: TYcccSettings;
      FDigital: TDigitalSettings;
      FBandMap: TBandMapSettings;
      FBands: TBandSettings;
      FPtt: TPttSettings;
      FPaddle: TPaddleSettings;
      FCw: TCwSettings;
      FAutoSap: TAutoSapSettings;
      FPossibleCall: TPossibleCallSettings;
      FSo2r: TSo2rSettings;
      FAltD: TAltDSettings;
      FCallWindow: TCallWindowSettings;
      FCq: TCqSettings;
      FLog: TLogSettings;
      FSayHi: TSayHiSettings;
      FMy: TMySettings;
      FDvk: TDvkSettings;
      FWsjtx: TWsjtxSettings;
      FMainWindow: TMainWindowSettings;
      FNetwork: TNetworkSettings;
      FOperating: TOperatingSettings;
      FScp: TScpSettings;
      FCluster: TClusterSettings;
      FScore: TScoreSettings;
      FTelnet: TTelnetSettings;
      FServer: TServerSettings;
      FHamscore: THamscoreSettings;
      FUnknownCountryFile: TUnknownCountryFileSettings;
      FQso: TQsoSettings;
      FMult: TMultSettings;
      FQtc: TQtcSettings;
      FAutoDupe: TAutoDupeSettings;
      FFont: TFontSettings;
      FDisplay: TDisplaySettings;
      FStations: TStationsSettings;
      FRemainingMults: TRemainingMultsSettings;
      FInitialExchange: TInitialExchangeSettings;
      FQzb: TQzbSettings;
      FComputer: TComputerSettings;
      FRotator: TRotatorSettings;
      FDupeSheet: TDupeSheetSettings;
      FCountry: TCountrySettings;
      FGridMap: TGridMapSettings;
      FQsx: TQsxSettings;
      FMessage: TMessageSettings;
      FContest: TContestSettings;
      FMessages: TMessageTemplateSettings;
      (* See FormerFrequencyPollRate. Not published, so never streamed. *)
      FFormerFrequencyPollRate: integer;
      (* THE STATION'S VALUES WHILE SOMETHING ELSE HOLDS THE PROPERTY -- see
        KeepStationValue. Property path -> the member exactly as the streamer
        wrote it at the moment it was kept. Created on first use. *)
      FKept: TJSONObject;
      (* The kept paths whose live value is a RUN-TIME FORCE rather than a
        contest's statement (KeepStationValue's aForced). *)
      FKeptForced: TStringList;
      (* See AwaitingStartupLoad. *)
      FAwaitingStartupLoad: boolean;
      (* EVERY SECRET'S BUILT-IN VALUE, path=value, captured in the
        constructor before anything is assigned (issue 392). See
        SecretNeedsNoVault. *)
      FSecretDefaults: TStringList;
      (* THE SECRET PATHS THE VAULT MAY HOLD AN ENTRY FOR: a <Name>Ref was
        loaded, or this object stored the value. Only these are ever removed
        or overwritten by a save that holds nothing to store. *)
      FSecretsInVault: TStringList;
      (* True when a save has nothing to put in the vault for this secret and
        no entry of ours can be there to remove or replace. See
        ProtectSecretsInDocument. *)
      function SecretNeedsNoVault(const aPath, aValue: string): boolean;
      procedure CaptureSecretDefaults;
      procedure BuildCommandMap;
      (* The path KeepStationValue may keep for this command, or '' -- see
        there for what is excluded and why. *)
      function KeepablePath(const aCommand: string): string;
      (* One property's member exactly as ToJSON would write it: its group
        streamed through the same hook, the member taken out. Caller owns it. *)
      function StreamedMember(const aOwner: TObject; const aInfo: PPropInfo): TJSONData;
      (* ToJSON's half: every kept value replaces the live one in the finished
        document. *)
      procedure WriteKeptStationValues(const aDoc: TJSONObject);
      (* F (2026-11-15): My.Zone and My.Country are written only when the
        operator stated them. See the body. *)
      procedure WriteUnstatedDerivationAsEmpty(aObject: TObject; aInfo: PPropInfo;
                                               aResult: TJSONData);
      (* The streamer hook that keeps contest-scoped groups out of the
        file. A method rather than a plain procedure because it has to
        reach IsContestScoped through the property it is asked about. *)
      function PropertyForCommand(const aCommand: string): PPropInfo;
      (* Applied to the finished document and to the freshly loaded
        object, NOT inside the streamer. See ProtectSecretsInDocument. *)
      procedure ProtectSecretsInDocument(const aDoc: TJSONObject);
      procedure UnprotectSecretsAfterLoad(const aObj: TJSONObject);
      (* A settings file written before BACKUP DESTINATION: see FromJSON. *)
      procedure CarryFormerBackupFileName(const aObj: TJSONObject);
      (* A settings file written before DIGITAL PROGRAM PATH: see FromJSON. *)
      procedure CarryFormerMmttyEngine(const aObj: TJSONObject);
      (* A settings file written before FREQUENCY POLL RATE moved to the
        radio definition: see FormerFrequencyPollRate. *)
      procedure CarryFormerFrequencyPollRate(const aObj: TJSONObject);
      procedure SkipContestScoped(aSender: TObject; aObject: TObject;
                                  aInfo: PPropInfo; var aResult: TJSONData);
      (* THE STREAMER'S ONE HOOK, and it does two jobs: the contest-scoped
        skip above and the unset-character rule below. *)
      procedure StreamPropertyHook(aSender: TObject; aObject: TObject;
                                   aInfo: PPropInfo; var aResult: TJSONData);
      (* AN UNSET CHARACTER IS "" IN THE FILE, IN BOTH DIRECTIONS. See
        WriteUnsetCharAsEmpty. *)
      procedure WriteUnsetCharAsEmpty(aObject: TObject; aInfo: PPropInfo;
                                      aResult: TJSONData);
      procedure ReadEmptyCharAsUnset(aSender: TObject; aObject: TObject;
                                     aInfo: PPropInfo; aValue: TJSONData;
                                     var aHandled: boolean);
      (* THE PARSE-AND-ASSIGN HALF OF TrySetByCommand, with no opinion on
        whether the value is a statement. Both public setters below are this
        plus one line saying which it is. *)
      function AssignByCommand(const aCommand, aValue: string): boolean;
      (* The property path of a CONTEST-SCOPED command, or '' for any other
        name -- the one question CommandIsStated and SetCommandStated both
        need answered first. *)
      function ContestScopedPath(const aCommand: string): string;
   public
      constructor Create;
      destructor Destroy; override;

      (* The property path a command name reaches ('QUICK QSL MESSAGE 1' ->
        'Messages.QuickQslCw1'), every alias resolved, or '' for a name the
        settings object does not own. Public since 2026-11-02 so a test can
        prove no two Preferences registrations reach one property. *)
      function PathForCommand(const aCommand: string): string;

      (* The whole object as one JSON object, and back.  Same shape as every
        other store in settings\tr4w.json -- each serialises ITS OWN SECTION
        and knows nothing about the others.

        The caller owns the returned object. *)
      function ToJSON: TJSONObject;
      procedure FromJSON(const aObj: TJSONObject);

      (* ---------------------------------------------------------------
        A STATION VALUE WHILE THE CONTEST HOLDS THE PROPERTY (NY4I,
        2026-11-15, decisions A, D and E).

        A contest may state a station-scoped setting -- the club call (MY
        CALL = NE4C at NY4I's station), a .cfg's LEADING ZEROS. The live
        property then holds the CONTEST'S value, because every reader reads
        the property. What settings\tr4w.json must hold is the STATION'S.

        SO THE STATION'S VALUE IS KEPT, once per property, the first time
        anything other than the station writes the property, and ToJSON
        writes the kept value instead of the live one. Every writer of the
        settings section goes through ToJSON, so no save -- Preferences, a
        toggle, insert mode, the exit save -- can carry a contest's value
        into the file.

        THE GENERALISATION OF THE STATION-FACT OVERRIDE, INVERTED. A fact
        (TStationFact) keeps the station in the property and the contest
        beside it, because its readers ask Resolved*. Every other setting has
        hundreds of plain readers, so here the CONTEST is in the property and
        the STATION is beside it, and only the file is told. Facts are never
        kept: they already have their override.

        NOT KEPT: a contest-scoped setting (ToJSON leaves its group out
        anyway), a station fact, a secret (the vault, not the file, holds a
        secret, and ProtectSecretsInDocument reads the live object), and a
        name the object does not own. Keyed by PROPERTY PATH, so every alias
        shares one entry.

        aForced: the live value is a RUN-TIME FORCE (SO2R off while a radio
        has no frequency), not a contest's statement. Such an entry follows a
        station edit live as well (see TrySetStationValue) and survives
        RevertKeptStationValues. A contest statement over a forced entry
        makes it a statement. *)
      procedure KeepStationValue(const aCommand: string; aForced: boolean = False);
      function StationValueIsKept(const aCommand: string): boolean;
      (* A KEEP UNDONE, for a statement that was then REFUSED
        (uCFG.ApplyContestStatement keeps before it applies, because the keep
        must see the value before the change). The entry, forced or not, is
        dropped and the live value is not touched -- the refusal left it as it
        was. A no-op for a command with nothing kept. *)
      procedure ForgetKeptStationValue(const aCommand: string);
      (* THE STATION EDIT -- Preferences and the setup wizard (decision E);
        also the station half of an operator toggle or function key
        (uRadioConfigApply.ApplyToContestHeldSetting), which applies live as
        well. A peer's edit does not come here.

        For a kept setting: the KEPT value is replaced (so the next save writes
        it) and the live value the open contest uses is NOT touched -- unless
        the entry is a run-time force, when live follows too. Validated by the
        same AssignByCommand every channel uses, on a scratch object, so no
        setter of the live object runs.

        For any other setting: TrySetByCommand, exactly as before. *)
      function TrySetStationValue(const aCommand, aValue: string): boolean;
      (* THE READ HALF, for the same doors: what Preferences and the wizard SHOW
        as the station's value. The kept value for a kept setting, rendered by
        TryGetByCommand on a scratch object; TryGetByCommand otherwise. Without
        it the Station page would show the contest's NE4C as the station's call. *)
      function TryGetStationValue(const aCommand: string; out aValue: string): boolean;
      (* THE CONTEST'S CONFIGURATION STARTS AFRESH (uCFG.ClearContestCFGCommands):
        every kept STATEMENT goes back onto the live property and is forgotten,
        the analogue of ClearContestOverrides. Forced entries stay. Clearing
        without restoring would leave the contest's value live with nothing
        kept -- the leak this exists to close. *)
      procedure RevertKeptStationValues;

      (* THE STATION'S FREQUENCY POLL RATE FROM A FILE WRITTEN BEFORE IT
        MOVED TO THE RADIO DEFINITION (issue 235 step 3), or 0 when the
        settings section read had none.

        Operating.FrequencyPollRate is a member no property carries any more,
        so the de-streamer skips it and the next save of this section drops
        it -- and startup can save this section (CollapseLegacySettingHomes)
        before the radio library is read. So FromJSON takes the value as it
        goes past, the way CarryFormerBackupFileName does, and the radio
        library's startup apply hands it to
        TRadioConfigStore.SeedUnstatedFrequencyPollRates. Read-only: nothing
        but FromJSON may set it, and nothing persists it. *)
      property FormerFrequencyPollRate: integer read FFormerFrequencyPollRate;

      (* THIS OBJECT HOLDS CONSTRUCTOR DEFAULTS IN PLACE OF A STATION'S FILE,
        so it must not be saved (review M1, 2026-11-16).

        SaveSettings REPLACES the whole `settings` section from the object, so
        a save before the load resets a configured station -- issue 322 and
        the New Contest defect both did exactly that. The program arms this on
        its own object at the top of RunTR4W; uTR4WConfigFile.
        LoadSettingsForStartup releases it when the load SUCCEEDED (an absent
        file is a fresh install and succeeds; a file that is not JSON does
        not); SaveSettings refuses while it is set. Off by default, so a
        converter's or a test's own object saves as before. Not published, so
        never streamed. *)
      property AwaitingStartupLoad: boolean read FAwaitingStartupLoad
                                            write FAwaitingStartupLoad;

      (* SEED FROM THE OLD KEYS, ONCE.  aCommands is the legacy `commands`
        section: flat keys spelled the way a config command is spelled,
        'EXTERNAL LOGGER PORT'.

        It walks THIS OBJECT rather than a list of settings to look for, so a
        property added later is imported with no edit here. *)
      procedure ImportLegacyCommands(const aCommands: TJSONObject);

      (* Force every bounded integer property back inside its own subrange.

        WHY IT IS NEEDED AT ALL.  TrySetByCommand refuses an out-of-range
        value, so the config, import and peer paths are all guarded.  The
        STREAMER is not: fpjsonrtti writes whatever ordinal the file carries,
        so a hand-edited settings\tr4w.json can put 0 into a 12..50 property
        and every reader downstream believes the type.  One of them divides by
        it.

        CLAMPED HERE, NOT REFUSED, and that is the opposite of the rule one
        layer up -- deliberately.  A config LINE is something the operator
        just typed, so refusing it and saying so is useful.  A stored file is
        the program's own state arriving at startup: refusing leaves the
        property at a default that is no closer to their intent, and there is
        nobody at the keyboard to tell. *)
      procedure ClampToDeclaredRanges;

      (* ---------------------------------------------------------------
        ANSWERING TO A CONFIG COMMAND NAME.

        Three callers need it and all three are why CFGCA still exists:

          * the one-time import above;
          * MULTI-OP PEER SYNC.  A change made at one position travels as
            COMMAND TEXT plus a value, and the receiving position applies it
            by name.  A setting that moved here and could not be reached by
            name would leave the other position silently stale, which is the
            failure mode uNet already had for seventeen rows;
          * the contest .cfg, which is a live input format and is not going
            away with the ini.

        THE NAME IS DERIVED FROM THE PROPERTY PATH, not declared in a table.
        'ExternalLogger.Port' gives 'EXTERNAL LOGGER PORT' -- a space at each
        word boundary, upper-cased.  That is the whole mapping for every
        setting migrated so far, so adding one costs no line anywhere, and a
        table that has to be edited from far away is the thing that drifts.

        Where a legacy name genuinely does not derive, BuildCommandMap carries
        an explicit exception.  Keep that list short: a long one means the
        derivation rule is wrong. *)
      function OwnsCommand(const aCommand: string): boolean;
      (* Is this command's value the contest's rather than the station's?
        False for a name the model does not own at all, so a caller can ask
        about any command. *)
      function CommandIsContestScoped(const aCommand: string): boolean;
      (* Is this command the station's alone, so that a contest .cfg must not
        set it? False for a name the model does not own at all, so a caller
        can ask about any command. See TSettingsGroup.IsStationOnly. *)
      function CommandIsStationOnly(const aCommand: string): boolean;

      (* ---------------------------------------------------------------
        A STATION FACT, STATED BY THE CONTEST -- design 7.12.

        The command names are the station's own -- MY STATE, MY QTH, MY
        ZONE, MY GRID... -- because that is what a .cfg, the New Contest
        dialog and the log's config table have always said. What differs
        is WHO IS SPEAKING, so it is the CHANNEL that chooses: the contest
        channels (uCFG.ApplyContestStatement -- the .cfg, the New Contest
        queue, the log's own rows on reopen) call TryOverrideForContest,
        and every station channel (Preferences, a peer, the startup load)
        goes on calling TrySetByCommand, which writes the station's value.

        StationFactOfCommand answers which fact a name is, through the
        same name map every other lookup uses, so MY QTH is MY STATE. *)
      function StationFactOfCommand(const aCommand: string;
                                    out aFact: TStationFact): boolean;
      function CommandIsContestOverridable(const aCommand: string): boolean;
      (* RECORD aValue AS THE OPEN CONTEST'S OWN VALUE OF THIS FACT. False for
        a name that is not an overridable fact, and for a value the station's
        property would refuse (its registered check, or MY ITU ZONE's
        0..90) -- in which case nothing changes. Never touches the station's
        value and never saves. *)
      function TryOverrideForContest(const aCommand, aValue: string): boolean;
      (* The override the open contest stated for this fact; False when it
        stated none (or the name is not an overridable fact). *)
      function TryGetContestOverride(const aCommand: string;
                                     out aValue: string): boolean;

      (* SET A SETTING BY ITS COMMAND NAME -- AND, FOR A CONTEST-SCOPED ONE,
        RECORD THAT THE OPERATOR STATED IT.

        Every channel that reaches a setting BY NAME is an operator speaking:
        the contest .cfg, the New Contest dialog, Preferences, the Alt-P
        message editor, a multi-op peer, and the log's own stored statements
        on reopen. Contest set-up does NOT come through here -- FoundContest
        and the constructor assign the properties directly -- so "arrived by
        name" and "the operator said so" are the same set, and the flag is
        set in the one place every one of those channels already passes.

        The one by-name channel that is NOT a statement is the station's
        legacy `commands` bucket; it uses TrySetUnstated. *)
      function TrySetByCommand(const aCommand, aValue: string): boolean;

      (* THE SAME ASSIGNMENT, RECORDED AS NOT STATED for this contest.

        For a value that reaches a contest-scoped setting from somewhere that
        is not a statement about THIS contest: the station's legacy
        `commands` bucket, which ApplyStoredCommands applies to whatever
        contest is open. The value is in force for the session and the log
        does not capture it, so the contest decides again on the next open.
        Identical to TrySetByCommand for a setting that is not
        contest-scoped. *)
      function TrySetUnstated(const aCommand, aValue: string): boolean;

      (* DID THE OPERATOR STATE THIS CONTEST-SCOPED SETTING FOR THE CONTEST
        THAT IS OPEN? -- the was-set flag (docs/CONTEST_OWNERSHIP_DESIGN.md
        section 7.8).

        THE CONTEST LOG STORES ONLY WHAT THIS ANSWERS TRUE FOR, and deletes
        the row of anything it answers False for: absence means the contest
        decides. Before the flag, the log stored every contest-scoped value
        including the constructor's 'NONE'/'UNKNOWN' sentinels, and nothing
        could tell "the operator chose NONE" from "nobody chose" -- which is
        how a stored sentinel could clobber a .cfg statement on reopen.

        ONE MECHANISM FOR EVERY CONTEST-SCOPED SETTING, keyed by property
        path, so every alias of a setting answers the same. It is the
        generalisation of MyContinentIsSet / ZoneWasSet / CountryWasSet,
        which predate it and are not folded in (they belong to station
        groups and drive derivation rather than storage).

        FALSE FOR EVERY NAME THAT IS NOT CONTEST-SCOPED: a station setting's
        statement is settings\tr4w.json itself, and the question has no
        other meaning there. *)
      function CommandIsStated(const aCommand: string): boolean;

      (* THE SAME QUESTION ASKED BY PROPERTY PATH -- 'Contest.QslMode'.

        For the code that already holds the path rather than a command name.
        (uSettingsEffects replayed the stated contest tokens by path until
        those seven settings retired at M10 S2.) The statements are recorded BY
        PATH, so this is the lookup CommandIsStated makes after resolving the
        name. Only contest-scoped paths are ever recorded, so any other path
        answers False. *)
      function PathIsStated(const aPath: string): boolean;

      (* RECORD OR WITHDRAW A STATEMENT WITHOUT ASSIGNING A VALUE.

        True: the log's reapply uses it when a stored statement already
        equals the value in force, so nothing is assigned but the statement
        still stands. False: the operator withdraws it, and the contest
        decides again -- the capture deletes the row. Ignored for a name
        that is not contest-scoped. *)
      procedure SetCommandStated(const aCommand: string; aStated: boolean);
      (* IS THIS SETTING A CREDENTIAL? Asked by the multi-op sync before it
        sends anything, by the importer before it upper-cases a line, and by
        Preferences before it shows a value. *)
      (*
        THE VALUES A BOUNDED SETTING WILL ACCEPT, for a control that offers a
        choice rather than a text box.

        READ OUT OF THE SUBRANGE, so there is no list anywhere of which
        settings are enumerable -- the type says it, the way it says the
        bounds ClampToDeclaredRanges imposes.

        EMPTY MEANS "NO FIXED LIST", which a UI reads as "use a text box" --
        the same contract TSettingBase.AllowedValues documents. A plain
        Integer property carries the full 32-bit range and gets nothing, and
        so does anything wider than a drop-down should ever be.
      *)
      function AllowedValuesForCommand(const aCommand: string): TArray<string>;
      function CommandIsSecret(const aCommand: string): boolean;
      (* A VALUE AS IT MAY BE WRITTEN TO A LOG LINE OR A REPORT: aValue itself,
        unless aCommand is secret, when it is '(secret, N characters)'. The
        length is kept on purpose -- it is what tells a blank or stale
        credential from a real one -- and is the same choice the radio
        credential lines make. See TSecretText. *)
      function ValueForLog(const aCommand, aValue: string): string;
      (* WHAT KIND OF CONTROL DOES THIS SETTING WANT?

        A check box for a boolean, a numbers-only box for an integer. Both
        were a row's crType until 2026-09-14; they are the PROPERTY'S TYPE
        now, which is the same statement made by the compiler instead of by a
        hand-typed field -- and a property cannot be declared boolean and
        typed ctInteger by mistake.

        False for a name the model does not own, so a caller may ask about
        any command. *)
      function CommandIsBoolean(const aCommand: string): boolean;
      function CommandIsInteger(const aCommand: string): boolean;
      (* IS THIS SETTING'S CAPITALISATION THE OPERATOR'S? True for a secret
        too -- a password is case-sensitive by definition. *)
      function CommandIsCaseSensitive(const aCommand: string): boolean;
      function TryGetByCommand(const aCommand: string; out aValue: string): boolean;

      // Every command name this object answers to. Caller owns the result.
      function CommandNames: TStringList;

      (* Raised AFTER a property has taken its new value, naming the property
        path.  A group's setter calls this; nothing else should.

        ONE HANDLER, not a list: there is one main window, the handler
        dispatches on the path, and a subscriber list would be machinery for a
        problem this program does not have. *)
      procedure Changed(const aPath: string);
      property OnChanged: TSettingChanged read FOnChanged write FOnChanged;
   published
      property ExternalLogger: TExternalLoggerSettings read FExternalLogger;
      property SpotCollector: TSpotCollectorSettings read FSpotCollector;
      property Qsorder: TQsorderSettings read FQsorder;
      property Yccc: TYcccSettings read FYccc;
      property Digital: TDigitalSettings read FDigital;
      property BandMap: TBandMapSettings read FBandMap;
      property Bands: TBandSettings read FBands;
      property Ptt: TPttSettings read FPtt;
      property Paddle: TPaddleSettings read FPaddle;
      property Cw: TCwSettings read FCw;
      property AutoSap: TAutoSapSettings read FAutoSap;
      property PossibleCall: TPossibleCallSettings read FPossibleCall;
      property So2r: TSo2rSettings read FSo2r;
      property AltD: TAltDSettings read FAltD;
      property CallWindow: TCallWindowSettings read FCallWindow;
      property Cq: TCqSettings read FCq;
      property Log: TLogSettings read FLog;
      property SayHi: TSayHiSettings read FSayHi;
      property My: TMySettings read FMy;
      property Dvk: TDvkSettings read FDvk;
      property Wsjtx: TWsjtxSettings read FWsjtx;
      property MainWindow: TMainWindowSettings read FMainWindow;
      property Network: TNetworkSettings read FNetwork;
      property Operating: TOperatingSettings read FOperating;
      property Scp: TScpSettings read FScp;
      property Cluster: TClusterSettings read FCluster;
      property Score: TScoreSettings read FScore;
      property Telnet: TTelnetSettings read FTelnet;
      property Server: TServerSettings read FServer;
      property Hamscore: THamscoreSettings read FHamscore;
      (* Mp3 STOOD HERE until 2026-09-19. A tr4w.json that still carries an
        "Mp3" object loads without complaint: the de-streamer walks the
        OBJECT'S properties and looks each up in the JSON, so a member no
        property names is never visited. uTestSettingsModel pins it. *)
      property UnknownCountryFile: TUnknownCountryFileSettings
         read FUnknownCountryFile;
      property Qso: TQsoSettings read FQso;
      property Mult: TMultSettings read FMult;
      property Qtc: TQtcSettings read FQtc;
      property AutoDupe: TAutoDupeSettings read FAutoDupe;
      property Font: TFontSettings read FFont;
      property Display: TDisplaySettings read FDisplay;
      property Stations: TStationsSettings read FStations;
      property RemainingMults: TRemainingMultsSettings read FRemainingMults;
      property InitialExchange: TInitialExchangeSettings read FInitialExchange;
      property Qzb: TQzbSettings read FQzb;
      property Computer: TComputerSettings read FComputer;
      property Rotator: TRotatorSettings read FRotator;
      property DupeSheet: TDupeSheetSettings read FDupeSheet;
      property Country: TCountrySettings read FCountry;
      property GridMap: TGridMapSettings read FGridMap;
      property Qsx: TQsxSettings read FQsx;
      property Message: TMessageSettings read FMessage;
      (* CONTEST-SCOPED: excluded from settings\tr4w.json entirely. See
        TContestSettings, and TR4WSettings.SkipContestScoped. *)
      property Contest: TContestSettings read FContest;
      property Messages: TMessageTemplateSettings read FMessages;
   end;

(* THE ONE INSTANCE.  Created on first use so no unit's initialisation order
  can reach it before it exists, freed by FreeSettings at shutdown.

  A singleton is what NY4I described -- "callers just access Registry.variable
  name" -- and it is the honest shape for a program whose settings ARE global.
  What it replaces is not a smaller thing: it replaces ~500 loose globals with
  one object whose members are typed, grouped and named. *)

(* A VALUE ONLY ANOTHER UNIT CAN JUDGE.

  WHAT IT REPLACES. `MY COUNTRY` carried crA: 8, an AdditionalProcsArray
  hook whose False return REFUSED the config line -- the one row in the
  table whose hook was a validator rather than a side effect. Its rule is
  that the value must be a CTY.DAT prefix that resolves to itself, which is
  a question this unit cannot answer and must not learn to: putting the
  country file in the settings model's dependency graph would put it in the
  unit tests' too.

  A REGISTRY KEYED BY PROPERTY PATH, NOT A CASE IN TrySetByCommand. The
  association lives with the KNOWLEDGE -- uCFG registers it, because uCFG is
  what knows about CTY.DAT -- rather than in a table here that would be a
  second hand-maintained list of which setting means what. That is the same
  reason the hook index went in the first place.

  IT REFUSES, IT DOES NOT CORRECT. A check returning False leaves the
  property exactly as it was, which is the rule every other arm of
  TrySetByCommand already follows. *)
type
   TSettingValueCheck = function(const aValue: string): boolean;

procedure RegisterSettingValueCheck(const aPath: string;
                                    const aCheck: TSettingValueCheck);

(* A FORMER SPELLING OF A VALUE -- registered by the unit that knows it, as a
  check is (2026-10-16).

  The CONTEST setting is the first: 'NEQP' was the New England QSO Party's
  spelling until it became NEWEQP, and every older .cfg and contest log
  still says it. Its vocabulary (ContestTypeSA) lists only CURRENT spellings
  -- it is also what a drop-down offers, and nobody should be offered a
  retired name -- so the old one would be refused. A spelling function turns
  it into the current spelling BEFORE the vocabulary and any check are
  asked, and that is what is stored: the property only ever holds a current
  spelling, so nothing downstream has to know an old one existed.

  It TRANSLATES; it never refuses. Text it does not recognise comes back
  unchanged and meets the vocabulary exactly as before. uCFG registers the
  CONTEST one from uContestNames, which owns the legacy names. *)
type
   TSettingValueSpelling = function(const aValue: string): string;

procedure RegisterSettingValueSpelling(const aPath: string;
                                       const aSpelling: TSettingValueSpelling);

(* A FORMER COMMAND NAME WHOSE VALUE MEANT SOMETHING ELSE -- the same kind of
  translation, keyed by the NAME a value arrived under rather than by the
  property (2026-10-25).

  The first is BACKUP LOG FILE NAME, which named a FILE and is now a second
  name of BACKUP DESTINATION, a FOLDER. The value alone cannot say which it
  is -- '\\NAS2\Backups' is a folder and 'Z:\LOGBACK.TR4W' a file, and
  nothing in the text tells them apart -- so the name it came with decides.
  Applied before the path's own spelling, the check and the vocabulary, and
  only for that exact name (case-insensitive). It TRANSLATES; it never
  refuses. *)
procedure RegisterCommandValueSpelling(const aCommand: string;
                                       const aSpelling: TSettingValueSpelling);

(* THE FOLDER OF A FORMER BACKUP LOG FILE NAME VALUE: everything up to and
  including the last separator ('/' or this platform's own), or '' for a bare
  file name such as 'logback.db' -- which was beside the logs, and is now
  simply "no destination", because the local backup has its own folder.
  'Z:\LOGBACK.TR4W' gives 'Z:\'; '\\NAS2\Backups\logback.db' gives
  '\\NAS2\Backups\'. A relative folder is carried over as written. *)
function FolderOfFormerBackupFileName(const aValue: string): string;

(*
  THE VALUES A SETTING ACCEPTS, WHEN THEY ARE A LIST AND NOT A RANGE.

  A subrange already says both things a UI needs -- what to refuse and what to
  offer -- and needs nothing registered. This is for the settings whose
  vocabulary is a LIST: (0, 3, 4, 5) letters for Super Check Partial, or the
  two LPT pins a headphone relay can be wired to.

  IT DOES BOTH JOBS FROM ONE REGISTRATION. Membership is the refusal, and the
  same list is what a drop-down offers -- so the two cannot disagree, which is
  the whole complaint against the table this replaces.

  REGISTERED, NOT DECLARED HERE, for the reason MY COUNTRY's check is: the
  unit that owns the vocabulary is the one that knows it. uCFG builds these
  from the very const arrays CheckCommand matched against, so there is still
  exactly one statement of which values are legal.
*)
procedure RegisterSettingAllowedValues(const aPath: string;
                                       const aValues: array of string);

(* THE SAME, FROM A FUNCTION ASKED EACH TIME THE VOCABULARY IS READ -- Q108
  S2, 2026-10-16 (design 8.2u, its first risk).

  FOR A VOCABULARY THAT IS NOT COMPLETE WHEN ITS OWNER'S initialization
  RUNS. The CONTEST setting is the one: its values are the contest
  registry's ids, and the contest units register in their own
  initialization sections, which run AFTER uCFG's (tr4w.lpr uses order).
  A list copied at registration would silently miss every contest that
  registered later; a provider is read when Preferences, the refusal or
  the binding asks, after every unit has initialised.

  A later RegisterSettingAllowedValues for the path replaces the provider,
  and the other way round -- one vocabulary per path. *)
type
   TSettingValuesProvider = function: TArray<string>;

procedure RegisterSettingAllowedValuesProvider(const aPath: string;
                                               const aProvider: TSettingValuesProvider);

(* THE SPELLING OF A LOG LEVEL -- 'DEBUG' for llDebug -- from the table the
  setting's vocabulary is registered from, so there is still one list. For
  the startup bootstrap, which has to read the stored level out of the file
  before the settings object is loaded (see uTR4WConfigFile.StartupLogLevel)
  and finds it streamed as the enum's name. *)
function LogLevelSpelling(const aLevel: tLogLevels): string;


(* THE CABRILLO CATEGORY SPELLINGS, MOVED VERBATIM FROM VC WITH THEIR TYPES
  -- same names, same PAnsiChar element type, same order.

  PUBLIC because they have an EXTERNAL CONSUMER: the Cabrillo summary dialog
  fills its combo boxes from them. They are registered as the settings
  vocabulary DIRECTLY -- one table, so the drop-down, the refusal and the
  dialog cannot disagree.

  PLAIN STRINGS. They were array-of-PAnsiChar when they arrived from VC, and
  uCbrSum reached them through a pointer table the dialog walked with Inc().
  NY4I, 2026-09-13: "we don't need pointers." The pointer table is a function
  returning TArray<string> now, so nothing indexes these by address.

  DOWN HERE, NOT BESIDE THE TYPES, and that is not cosmetic: a const block
  between `TR4WSettings = class;` and the class that completes it ENDS the
  type section, and FPC requires a forward class to be completed in the SAME
  section. This tree has lost a build to exactly that. *)
  (* THE LAST SPELLING OF EACH IS '' -- the *UNSET member, "no category
    stated" (see the types). Lint-SpellingTables accepts a blank in these six
    tables at the LAST ordinal only: an empty value meaning "unset" is the
    point here, not an accident. *)
const
   (* Used before the settings are loaded as well as by them. *)
   DEFAULT_MAC_APPEARANCE = maLight;

   tCategoryAssistedSA: array[tCategoryAssisted] of string =
      ('NON-ASSISTED', 'ASSISTED', '');
   tCategoryBandSA: array[tCategoryBand] of string =
      ('ALL', '160M', '80M', '40M', '20M', '15M', '10M', '6M', '2M',
       '222', '432', '902', '1.2G', '');
   (* EACH SPELLING IS ITS MEMBER'S NAME: cmDIGITAL is 'DIGI', cmRTTY is
     'RTTY' (issue 37, 2026-11-08). Until then the two were swapped, as in
     D7's VC.pas. Correcting it changed no stored or exported word: every
     store, file and datagram carries the SPELLING, never the ordinal (see
     the types), so a saved 'RTTY' still reads back and exports as 'RTTY'.
     What moved is which member holds that word, and the order of the two in
     a list built from this table (CW, DIGI, RTTY, ...). *)
   tCategoryModeSA: array[tCategoryMode] of string =
      ('CW', 'DIGI', 'RTTY', 'SSB', 'MIXED', 'FM', '');
   tCategoryOperatorSA: array[tCategoryOperator] of string =
      ('SINGLE-OP', 'MULTI-OP', 'CHECKLOG', '');
   tCategoryPowerSA: array[tCategoryPower] of string =
      ('HIGH', 'LOW', 'QRP', '');
   tCategoryTransmitterSA: array[tCategoryTransmitter] of string =
      ('ONE', 'TWO', 'LIMITED', 'UNLIMITED', 'SWL', '');

   (* DIGITAL ENGINE's vocabulary (issue 460). MMTTY FIRST: it is the
     default. uDigitalEngineSelect reads the same two constants. *)
   DIGITAL_ENGINE_MMTTY  = 'MMTTY';
   DIGITAL_ENGINE_FLDIGI = 'FLDIGI';
   DIGITAL_ENGINE_SPELLINGS: array[0..1] of string =
      (DIGITAL_ENGINE_MMTTY, DIGITAL_ENGINE_FLDIGI);

function Settings: TR4WSettings;
procedure FreeSettings;

(* THE LEGACY `commands` BUCKET, FLATTENED INTO name=value PAIRS.

  THE REAL FILE NESTS COMMANDS BY CATEGORY -- 'MY GRID' lives at
  commands/other/MY GRID, 'CW ENABLE' at commands/cw/CW ENABLE, and the cw
  category has a `ptt` sub-object under it. Anything that asks the bucket for
  a name directly, as ImportLegacyCommands did with FindPath, therefore finds
  NOTHING on any file written in the current shape.

  ONE IMPLEMENTATION, because two callers need it and they are in different
  units: the import below, and uTR4WConfigFile's startup readers, which run
  before the settings object is loaded and may only read the file.

  A NESTED CATEGORY IS NOT PART OF THE NAME. The categories are a filing
  convenience the store invented; the command is the leaf key, and the same
  command never appears under two categories.

  aInto is added to, not cleared, so a caller can layer two sources. *)
procedure FlattenLegacyCommands(const aCommands: TJSONObject;
                                const aInto: TStrings);

const
   (* Each TStationFact's published property in TMySettings, so its path is
     'My.' + this. Declared after the type section because a constant
     between the forward declaration of TR4WSettings and its body would end
     that type section early. *)
   STATION_FACT_PROPERTY: array[TStationFact] of string = (
      'State', 'Section', 'Zone', 'ItuZone', 'Grid', 'Name',
      'FdClass', 'Check', 'Prec', 'Park', 'Iota', 'PostalCode',
      'FocNumber', 'LicenseYear', 'Prefecture', 'PowerClass', 'MemberNo',
      'BranchNumber');

   (* THE HAMSCORE UPLOAD ADDRESS A NEVER-SET HAMSCORE URL GETS (issue 250,
     NY4I 2026-11-09). It is the direct hamscore.com endpoint, over https, so
     the HamScore password is not sent in the clear. THE HAMSCORE SPEC
     RECOMMENDS http://scoredistributor.net/ INSTEAD (section 2.6); we deviate
     by NY4I's decision, and the spec itself says clients should let the
     operator edit the URL, which Preferences does. An UNSET value takes this,
     and so does a saved URL that is exactly the old default, ONCE
     (UrlDefaultMigrated); any other saved URL is loaded over it untouched. *)
   HAMSCORE_DEFAULT_URL = 'https://hamscore.com/postxml/';
   (* The default before issue 250. A saved Url equal to this is moved to
     HAMSCORE_DEFAULT_URL ONCE (THamscoreSettings.MigrateOldDefaultUrl); after
     that the operator may choose it again and it stays. *)
   HAMSCORE_OLD_DEFAULT_URL = 'http://scoredistributor.net/';

   (* THE SCORE POSTING ADDRESS A NEVER-SET POSTING URL GETS (issue 253, NY4I
     2026-11-09). post.contestonlinescore.com serves an expired self-signed
     placeholder certificate (2017-2018), so the former default could never
     verify; the apex host has a valid one. The trailing slash is deliberate:
     without it the server answers 301 to /post/. A saved URL that is exactly
     the old default is moved here ONCE (TScoreSettings.MigrateOldDefaultUrl);
     any other saved value, including .../post without the slash, is kept. *)
   SCORE_POSTING_DEFAULT_URL = 'https://contestonlinescore.com/post/';
   SCORE_POSTING_OLD_DEFAULT_URL = 'https://post.contestonlinescore.com/post/';

   (* THE LONGEST SERVER TAILCAT ADDRESS ACCEPTED (issue 293), after trimming.
     A real one is about 230 characters; this leaves room for a longer key
     format without letting a stray paste of a whole document through. The
     Preferences field carries the same bound as its MaxLength. *)
   TAILCAT_ADDRESS_MAX_LENGTH = 1024;

(* The registered check for SERVER TAILCAT ADDRESS: empty (no tunnel) or at
  most TAILCAT_ADDRESS_MAX_LENGTH characters once trimmed. Public so a test
  can ask it directly. *)
function TailcatAddressLengthIsAllowed(const aValue: string): boolean;

(* DOES THE STATION HOLD A DEFAULT FOR THIS FACT? True for every one but the
  POTA parks, which only a contest's log states (issue 512; see
  TMySettings.Park). An editor asks it before it offers "follow the station". *)
function StationHoldsFact(aFact: TStationFact): boolean;

type
   (* DOES THE OPEN CONTEST HAVE PARKS OF ITS OWN? *)
   TOpenContestQuestion = function: boolean;

(* Who answers it, for TMySettings.Resolved. uCFG registers the open contest's
  own answer (TContestBase.OffersParkTools); this unit knows no contest. ASKED
  AT EACH READ, never copied, so it cannot be stale. With nobody registered --
  tr4wconvert -- the answer is no, and no park is in force. *)
procedure RegisterOpenContestHasParks(aQuestion: TOpenContestQuestion);

(* A STATION FACT'S COMMAND NAME -- 'MY PREC' for sfPrec -- derived from its
  property path by the one rule every command name follows (CommandNameOf),
  so no second table names them. *)
function StationFactCommand(aFact: TStationFact): string;

(* WHETHER A CW SPEED A RADIO REPORTED MAY BECOME THE SESSION'S SPEED
  (issue 487): 1..High(TCwCodeSpeed), CODE SPEED's own range, stated once by
  its type. CW SPEED SYNC (uRadioPolling, the poll thread) asks it before it
  writes CodeSpeed, so a corrupt CAT read is refused rather than carried. *)
function CwCodeSpeedIsUsable(aSpeed: integer): boolean;

implementation

uses
   (* fpjson and TypInfo moved to the INTERFACE uses -- SkipContestScoped names
     TJSONData and PPropInfo in its signature. Naming them again here is a
     duplicate identifier, not a harmless repetition. *)
   fpjsonrtti,   // the streamer; the property walk is TypInfo, see OwnsCommand
   uAppPaths,    // DataFileNameOnly -- see TContestSettings.DomesticFilename
   uMinitour,    // MinitourDurationValues -- MINITOUR DURATION's vocabulary
   uKeychain;    // StoreSecret / FetchSecret -- see TSecretText

function CwCodeSpeedIsUsable(aSpeed: integer): boolean;
begin
   Result := (aSpeed >= 1) and (aSpeed <= High(TCwCodeSpeed));
end;

const
   SETTINGS_JSON_STREAM_OPTIONS = [jsoStreamChildren, jsoTStringsAsArray];

var
   GSettings: TR4WSettings = nil;
   (* See RegisterOpenContestHasParks. *)
   OpenContestHasParks: TOpenContestQuestion = nil;

type
   TRegisteredCheck = record
      Path: string;
      Check: TSettingValueCheck;
   end;

var
   GValueChecks: array of TRegisteredCheck;

type
   TRegisteredSpelling = record
      Path: string;
      Spelling: TSettingValueSpelling;
   end;

var
   GValueSpellings: array of TRegisteredSpelling;

type
   TRegisteredCommandSpelling = record
      Command: string;
      Spelling: TSettingValueSpelling;
   end;

var
   GCommandSpellings: array of TRegisteredCommandSpelling;

type
   TRegisteredValues = record
      Path: string;
      Values: TArray<string>;
      (* When assigned, the vocabulary IS this function's answer and Values
         is unused -- RegisterSettingAllowedValuesProvider. *)
      Provider: TSettingValuesProvider;
   end;

var
   GAllowedValues: array of TRegisteredValues;

procedure RegisterSettingAllowedValues(const aPath: string;
                                       const aValues: array of string);
var
   i, n: integer;
   copied: TArray<string>;
begin
   (* COPIED, because the caller passes an open array built on the spot. *)
   SetLength(copied, Length(aValues));
   for i := 0 to High(aValues) do
      begin
      copied[i] := aValues[i];
      end;

   for i := 0 to High(GAllowedValues) do
      begin
      if UnicodeSameText(GAllowedValues[i].Path, aPath) then
         begin
         GAllowedValues[i].Values := copied;
         GAllowedValues[i].Provider := nil;
         Exit;
         end;
      end;

   n := Length(GAllowedValues);
   SetLength(GAllowedValues, n + 1);
   GAllowedValues[n].Path := aPath;
   GAllowedValues[n].Values := copied;
   GAllowedValues[n].Provider := nil;
end;

procedure RegisterSettingAllowedValuesProvider(const aPath: string;
                                               const aProvider: TSettingValuesProvider);
var
   i, n: integer;
begin
   for i := 0 to High(GAllowedValues) do
      begin
      if UnicodeSameText(GAllowedValues[i].Path, aPath) then
         begin
         GAllowedValues[i].Values := nil;
         GAllowedValues[i].Provider := aProvider;
         Exit;
         end;
      end;

   n := Length(GAllowedValues);
   SetLength(GAllowedValues, n + 1);
   GAllowedValues[n].Path := aPath;
   GAllowedValues[n].Values := nil;
   GAllowedValues[n].Provider := aProvider;
end;

(* The vocabulary registered for this path, or nil. *)
function RegisteredValuesFor(const aPath: string): TArray<string>;
var
   i: integer;
begin
   Result := nil;
   for i := 0 to High(GAllowedValues) do
      begin
      if UnicodeSameText(GAllowedValues[i].Path, aPath) then
         begin
         if Assigned(GAllowedValues[i].Provider) then
            begin
            Result := GAllowedValues[i].Provider();
            end
         else
            begin
            Result := GAllowedValues[i].Values;
            end;
         Exit;
         end;
      end;
end;

(* Where a value sits in the registered vocabulary, or -1.

  POSITION IS THE ORDINAL. That is exactly what the ckList row did: it found
  the text in a spelling table and wrote the table's INDEX through a pointer.
  The table is the same one; the pointer is gone. *)
function IndexOfRegisteredValue(const aPath, aValue: string): integer;
var
   allowed: TArray<string>;
   i: integer;
begin
   Result := -1;
   allowed := RegisteredValuesFor(aPath);
   for i := 0 to High(allowed) do
      begin
      if UnicodeSameText(Trim(allowed[i]), Trim(aValue)) then
         begin
         Result := i;
         Exit;
         end;
      end;
end;

procedure RegisterSettingValueCheck(const aPath: string;
                                    const aCheck: TSettingValueCheck);
var
   i: integer;
begin
   if not Assigned(aCheck) then
      begin
      Exit;
      end;

   (* REGISTERING A PATH TWICE REPLACES, so a unit re-registering after a
     reload cannot end up with two checks disagreeing. *)
   for i := 0 to High(GValueChecks) do
      begin
      if UnicodeSameText(GValueChecks[i].Path, aPath) then
         begin
         GValueChecks[i].Check := aCheck;
         Exit;
         end;
      end;

   i := Length(GValueChecks);
   SetLength(GValueChecks, i + 1);
   GValueChecks[i].Path := aPath;
   GValueChecks[i].Check := aCheck;
end;

procedure RegisterSettingValueSpelling(const aPath: string;
                                       const aSpelling: TSettingValueSpelling);
var
   i: integer;
begin
   if not Assigned(aSpelling) then
      begin
      Exit;
      end;

   (* REGISTERING A PATH TWICE REPLACES, as for a check. *)
   for i := 0 to High(GValueSpellings) do
      begin
      if UnicodeSameText(GValueSpellings[i].Path, aPath) then
         begin
         GValueSpellings[i].Spelling := aSpelling;
         Exit;
         end;
      end;

   i := Length(GValueSpellings);
   SetLength(GValueSpellings, i + 1);
   GValueSpellings[i].Path := aPath;
   GValueSpellings[i].Spelling := aSpelling;
end;

procedure RegisterCommandValueSpelling(const aCommand: string;
                                       const aSpelling: TSettingValueSpelling);
var
   i: integer;
begin
   if not Assigned(aSpelling) then
      begin
      Exit;
      end;

   (* REGISTERING A NAME TWICE REPLACES, as for a path. *)
   for i := 0 to High(GCommandSpellings) do
      begin
      if UnicodeSameText(GCommandSpellings[i].Command, aCommand) then
         begin
         GCommandSpellings[i].Spelling := aSpelling;
         Exit;
         end;
      end;

   i := Length(GCommandSpellings);
   SetLength(GCommandSpellings, i + 1);
   GCommandSpellings[i].Command := aCommand;
   GCommandSpellings[i].Spelling := aSpelling;
end;

(* The value as the property means it, for a value that arrived under
  aCommand -- unchanged for every name but the former ones registered. *)
function CommandSpellingOf(const aCommand, aValue: string): string;
var
   i: integer;
begin
   Result := aValue;
   for i := 0 to High(GCommandSpellings) do
      begin
      if UnicodeSameText(GCommandSpellings[i].Command, Trim(aCommand)) then
         begin
         Result := GCommandSpellings[i].Spelling(aValue);
         Exit;
         end;
      end;
end;

function FolderOfFormerBackupFileName(const aValue: string): string;
var
   i: integer;
   value: string;
begin
   (* By hand, not ExtractFilePath: on Unix a backslash is a legal name
     character, so only '/' and this platform's own separator divide -- the
     same rule uLogBackup.LogBackupBaseName applies to a log's name. *)
   Result := '';
   value := Trim(aValue);
   for i := Length(value) downto 1 do
      begin
      if (value[i] = '/') or (value[i] = DirectorySeparator) then
         begin
         Result := Copy(value, 1, i);
         Exit;
         end;
      end;
end;

(* The value as it is spelled now -- unchanged for a path with no spelling
  registered, which is every path but CONTEST. *)
function CurrentSpellingOf(const aPath, aValue: string): string;
var
   i: integer;
begin
   Result := aValue;
   for i := 0 to High(GValueSpellings) do
      begin
      if UnicodeSameText(GValueSpellings[i].Path, aPath) then
         begin
         Result := GValueSpellings[i].Spelling(aValue);
         Exit;
         end;
      end;
end;

(* True when nothing objects -- which is the answer for every path that has
  no check registered, so this costs one walk of an array with one entry. *)
function ValueIsAcceptable(const aPath, aValue: string): boolean;
var
   i: integer;
   allowed: TArray<string>;
begin
   Result := True;

   (* A REGISTERED LIST IS THE REFUSAL AS WELL AS THE OFFER. Case and
     surrounding space are tolerated, the way the config file's matcher always
     has; what must match is the VALUE. *)
   allowed := RegisteredValuesFor(aPath);
   if allowed <> nil then
      begin
      Result := False;
      for i := 0 to High(allowed) do
         begin
         if UnicodeSameText(Trim(allowed[i]), Trim(aValue)) then
            begin
            Result := True;
            Break;
            end;
         end;
      if not Result then
         begin
         Exit;
         end;
      end;

   for i := 0 to High(GValueChecks) do
      begin
      if UnicodeSameText(GValueChecks[i].Path, aPath) then
         begin
         Result := GValueChecks[i].Check(aValue);
         Exit;
         end;
      end;
end;

(* Does a registered check own this setting's vocabulary? TrySetByCommand
  asks, for the one decision a check has to be able to make and a type
  cannot: whether EMPTY is a legal value of a character setting. *)
function HasValueCheck(const aPath: string): boolean;
var
   i: integer;
begin
   Result := False;
   for i := 0 to High(GValueChecks) do
      begin
      if UnicodeSameText(GValueChecks[i].Path, aPath) then
         begin
         Result := True;
         Exit;
         end;
      end;
end;

function Settings: TR4WSettings;
begin
   if GSettings = nil then
      begin
      GSettings := TR4WSettings.Create;
      end;
   Result := GSettings;
end;

procedure FreeSettings;
begin
   FreeAndNil(GSettings);
end;

{ TSettingsGroup }

procedure TSettingsGroup.BindTo(aOwner: TR4WSettings; const aPath: string);
begin
   FOwner := aOwner;
   FPath  := aPath;
end;

procedure TSettingsGroup.Changed(const aProperty: string);
begin
   (* FOwner is nil only before the owner's walk has reached this group, which
     is during TR4WSettings.Create.  A default assigned in a group's own
     constructor is not a change anyone can have asked to see. *)
   if FOwner <> nil then
      begin
      FOwner.Changed(FPath + '.' + aProperty);
      end;
end;

procedure TSettingsGroup.SetStr(var aField: string;
                                const aValue, aProperty: string);
begin
   if aField = aValue then
      begin
      Exit;
      end;
   aField := aValue;
   Changed(aProperty);
end;

procedure TSettingsGroup.SetBool(var aField: boolean; aValue: boolean;
                                 const aProperty: string);
begin
   if aField = aValue then
      begin
      Exit;
      end;
   aField := aValue;
   Changed(aProperty);
end;

{ TBandMapSettings }

constructor TBandMapSettings.Create;
begin
   inherited Create;
   (* The values the globals carried.  Three of the eight default True and
     five default False, and that asymmetry is real: logstuff.pas and
     logwind.pas initialised them individually. *)
   FAllBands         := False;
   FAllModes         := False;
   FClickGoesToExchange := False;   // issue 185: D7's behaviour by default
   FCallWindowEnable := True;
   FDisplayCQ        := True;
   FDisplayGhz       := False;
   FDupeDisplay      := True;
   FFilterOutDigital := False;
   FCenterOnRadio    := False;
   FSortByBeamHeading := False;
   FMultsOnly        := False;
   FSo2rDisplay      := False;
   (* The values the globals carried: logwind.pas 164 (GAV, for the centred
     band map), uBandmap.pas 14 and 135, VC.pas 3.  Every one is inside its
     own subrange, which the compiler would not check but a reader should. *)
   FDisplayLimit     := 164;
   FItemHeight       := 14;
   FItemWidth        := 135;
   FSize             := 3;
   (* 60 MINUTES -- the value logwind.pas gave the global. The commented
     default in cfgdef.pas agreed, which is why this one needed no ruling. *)
   FDecayTime        := 60;
   (* ZERO, and it is the value the global actually had -- NOT the 200 that
     sits commented out beside its declaration. See the type. *)
   FGuardBand        := 0;
   // logwind commented its default as ByCutoffFrequency, and zero is it.
   FSplitMode        := ByCutoffFrequency;
   FWorkedMultColor  := 'ORANGE';
   FWorkedMultLimit  := 1;
   (* Issue 59: the colour each role was drawn in before it was a role.
     uTestSpotCommentMultiplier pins each to uSpots' role default. *)
   FSelectionColor   := 'HIGHLIGHT';
   FDupeColor        := 'YELLOW';
   FMultColor        := 'RED';
   FActiveBandColor  := 'BLUE';
   FOtherBandColor   := 'SILVER';
   FVfoMarkerColor   := 'RED';
   FSpecialCalls     := TStringList.Create;
   FSpecialCallColor := 'MAGENTA';
   FSpecialCallBonusStations := False;
end;

destructor TBandMapSettings.Destroy;
begin
   FSpecialCalls.Free;
   inherited Destroy;
end;

(* EIGHT SETTERS THAT DIFFER ONLY IN WHICH FIELD THEY GUARD.

  They are written out rather than generated because the alternative in Pascal
  is an index-keyed setter -- SetFlag(BM_ALL_BANDS, aValue) -- and that is the
  hook index again, one indirection further down. *)
procedure TBandMapSettings.SetAllBands(aValue: boolean);
begin
   SetBool(FAllBands, aValue, 'AllBands');
end;

procedure TBandMapSettings.SetAllModes(aValue: boolean);
begin
   SetBool(FAllModes, aValue, 'AllModes');
end;

procedure TBandMapSettings.SetCallWindowEnable(aValue: boolean);
begin
   SetBool(FCallWindowEnable, aValue, 'CallWindowEnable');
end;

procedure TBandMapSettings.SetDisplayCQ(aValue: boolean);
begin
   SetBool(FDisplayCQ, aValue, 'DisplayCQ');
end;

procedure TBandMapSettings.SetDisplayGhz(aValue: boolean);
begin
   SetBool(FDisplayGhz, aValue, 'DisplayGhz');
end;

procedure TBandMapSettings.SetDupeDisplay(aValue: boolean);
begin
   SetBool(FDupeDisplay, aValue, 'DupeDisplay');
end;

procedure TBandMapSettings.SetFilterOutDigital(aValue: boolean);
begin
   SetBool(FFilterOutDigital, aValue, 'FilterOutDigital');
end;

procedure TBandMapSettings.SetCenterOnRadio(aValue: boolean);
begin
   SetBool(FCenterOnRadio, aValue, 'CenterOnRadio');
end;

procedure TBandMapSettings.SetSortByBeamHeading(aValue: boolean);
begin
   SetBool(FSortByBeamHeading, aValue, 'SortByBeamHeading');
end;

procedure TBandMapSettings.SetMultsOnly(aValue: boolean);
begin
   SetBool(FMultsOnly, aValue, 'MultsOnly');
end;

procedure TBandMapSettings.SetSo2rDisplay(aValue: boolean);
begin
   SetBool(FSo2rDisplay, aValue, 'So2rDisplay');
end;

procedure TBandMapSettings.SetDisplayLimit(aValue: TBandMapDisplayLimit);
begin
   if FDisplayLimit = aValue then
      begin
      Exit;
      end;
   FDisplayLimit := aValue;
   Changed('DisplayLimit');
end;

{ TPaddleSettings }

constructor TPaddleSettings.Create;
begin
   inherited Create;
   // The values uConfigValues' initialiser carried.
   FSwap         := False;
   FSpeed        := 0;     // follow the keyboard speed -- see the note above
   FMonitorTone  := 700;   // Hz
   FPttHoldCount := 13;    // dit counts
end;

{ TPttSettings }

constructor TPttSettings.Create;
begin
   inherited Create;
   // The values uConfigValues' initialiser carried.
   FEnable       := True;
   FLockout      := False;
   FViaCommands  := True;
   FNoPollDuring := False;
   FTurnOnDelay  := 15;
   FTxInhibitBeep := False;
end;

{ TBandSettings }

constructor TBandSettings.Create;
begin
   inherited Create;
   (* HF on, the other two off -- the values logdupe.pas and logwind.pas
     carried.  FCONTEST overwrites all three the moment a contest loads. *)
   FHfEnabled   := True;
   FVhfEnabled  := False;
   FWarcEnabled := False;
end;

(* ALL THREE NOTIFY, INCLUDING HF, WHICH CARRIED NO crP.

  HF BAND ENABLE has crP: 0 in CFGCA while its two siblings have crP: 1, so
  changing it repainted nothing.  There is no reason for that asymmetry --
  all three decide which bands the band map shows -- and it reads as an
  omission rather than a decision, of exactly the kind a hand-typed index
  invites.  Notifying is the safe direction: the worst case is one repaint
  nobody needed. *)
procedure TBandSettings.SetHfEnabled(aValue: boolean);
begin
   SetBool(FHfEnabled, aValue, 'HfEnabled');
end;

procedure TBandSettings.SetVhfEnabled(aValue: boolean);
begin
   SetBool(FVhfEnabled, aValue, 'VhfEnabled');
end;

procedure TBandSettings.SetWarcEnabled(aValue: boolean);
begin
   SetBool(FWarcEnabled, aValue, 'WarcEnabled');
end;

{ TExternalLoggerSettings }

constructor TExternalLoggerSettings.Create;
begin
   inherited Create;
   (* The values the typed constants in logstuff.pas carried.  See rule 2 in
     the header: these are set HERE, not with a `default` directive, because
     `default` only tells the streamer it may omit the value. *)
   FAddress := '127.0.0.1';
   FPort    := 52001;
   FEnabled := False;
   (* The token for lt_NoExternalLogger, which is what the global carried:
     the enum's zero value. The factory owns the spelling; this is the only
     place the settings model repeats it, and the vocabulary the factory
     registers is what refuses anything else. *)
   FLoggerType := 'NONE';
end;

{ TR4WSettings }

procedure TScpSettings.SetCountryString(const aValue: string);
var
   normalised: string;
begin
   (* THE TRAILING COMMA IS PART OF THE VALUE, not a display nicety: the
     reader consumes entries up to the next comma, so without one the last
     country in the list is never tested. *)
   normalised := aValue;
   if (normalised <> '') and (Copy(normalised, Length(normalised), 1) <> ',') then
      begin
      normalised := normalised + ',';
      end;
   SetStr(FCountryString, normalised, 'CountryString');
end;

procedure TBandMapSettings.SetSplitMode(aValue: BandMapSplitModeType);
begin
   if FSplitMode = aValue then
      begin
      Exit;
      end;
   FSplitMode := aValue;
   Changed('SplitMode');
end;

(* THE TWO WORKED-MULT SETTINGS RAISE (issue 357): the remaining-multiplier
  windows store each cell's backup state at their rebuild and draw it in
  this colour, so a change is followed by a rebuild there
  (uSettingsEffects), as the band map's group arm already redraws. *)
procedure TBandMapSettings.SetWorkedMultColor(const aValue: string);
begin
   if FWorkedMultColor = aValue then
      begin
      Exit;
      end;
   FWorkedMultColor := aValue;
   Changed('WorkedMultColor');
end;

procedure TBandMapSettings.SetWorkedMultLimit(aValue: TBandMapWorkedMultLimit);
begin
   if FWorkedMultLimit = aValue then
      begin
      Exit;
      end;
   FWorkedMultLimit := aValue;
   Changed('WorkedMultLimit');
end;

procedure TRemainingMultsSettings.SetDisplayMode(
   aValue: RemainingMultDisplayModeType);
begin
   if FDisplayMode = aValue then
      begin
      Exit;
      end;
   FDisplayMode := aValue;
   Changed('DisplayMode');
end;

procedure TCwSettings.SetAutoSendCharacterCount(aValue: TAutoSendCharacterCount);
begin
   if FAutoSendCharacterCount = aValue then
      begin
      Exit;
      end;
   FAutoSendCharacterCount := aValue;
   Changed('AutoSendCharacterCount');
end;

procedure TCwSettings.SetEnable(aValue: boolean);
begin
   SetBool(FEnable, aValue, 'Enable');
end;

procedure TCwSettings.SetCodeSpeed(aValue: TCwCodeSpeed);
begin
   if FCodeSpeed = aValue then
      begin
      Exit;
      end;
   FCodeSpeed := aValue;
   Changed('CodeSpeed');
end;

procedure TYcccSettings.SetSo2rEnable(aValue: boolean);
begin
   SetBool(FSo2rEnable, aValue, 'So2rEnable');
end;

procedure TYcccSettings.SetHeadphoneLatch(aValue: boolean);
begin
   SetBool(FHeadphoneLatch, aValue, 'HeadphoneLatch');
end;

procedure TYcccSettings.SetSplitStereo(aValue: boolean);
begin
   SetBool(FSplitStereo, aValue, 'SplitStereo');
end;

procedure TCwSettings.SetStereoPinHigh(aValue: boolean);
begin
   SetBool(FStereoPinHigh, aValue, 'StereoPinHigh');
end;

constructor TCwSettings.Create;
begin
   inherited Create;
   (* The values uConfigValues' initialiser carried, so a station with no
     settings file starts exactly as before. *)
   FEnable           := True;
   FTone             := 700;
   FFarnsworthEnable := False;
   FFarnsworthSpeed  := 25;
   FWeight           := 1.0;
   FTimingLog        := False;   (* CW TIMING LOG -- a bench instrument, off *)
   FCtSpacing        := False;   (* CW CT SPACING -- standard 7-dit word space *)
   (* D7's value: tree.pas declared `CodeSpeed : integer = InitialCodeSpeed`
     with InitialCodeSpeed = 35. *)
   FCodeSpeed        := 35;
   (* logk1ea's declaration left it False, which is what a station with no
     settings file has always started with. *)
   FStereoPinHigh    := False;
   // The values uConfigValues' initialiser carried.
   FAllMessagesChainable      := False;
   FSpeedFromDatabase         := False;
   FKeypadMemories            := False;
   FSendCompleteFourLetterCall := False;
   FTuneWithDits              := False;
   (* The values the logstuff globals carried. The apostrophe is the key
     itself, not a quoting accident -- logstuff declares it as ''''. *)
   FShortIntegers             := False;
   FStartSendingNowKey        := '''';
   (* The values cfgdef.pas assigned at every startup -- see the note on the
     properties. *)
   FShort0 := '0';
   FShort1 := '1';
   FShort2 := '2';
   FShort9 := '9';
   (* The values uConfigValues and tree.pas carried. *)
   (* cfgdef assigned '0' at every startup, which is what the program
     actually ran with; the record initialiser's 'T' never won. *)
   FLeadingZeroCharacter := '0';
   FIncludeFKeyNumber    := False;
   FQuestionMarkChar     := '?';
   FSlashMarkChar        := '/';
   (* The values uConfigValues' initialiser carried, and logwind's zero. *)
   FSpeedIncrement         := 3;
   FDitDahRatio            := 3;
   FLeadingZeros           := 3;
   FAutoSendCharacterCount := 0;
end;

constructor TUnknownCountryFileSettings.Create;
begin
   inherited Create;
   FEnable := False;
   FName   := 'UNKNOWN.CTY';   // see the note on the class
end;

constructor TFontSettings.Create;
begin
   inherited Create;
   (* What the globals in VC.pas were declared with: FontSize = 2,
     BoldFont = True, MainFontName = 'Arial'. *)
   FSize := 2;
   FBold := True;
   FFace := 'Arial';
end;

constructor TStationsSettings.Create;
begin
   inherited Create;
   // No initialiser on the global, so empty -- which admits every callsign.
   FCallsignsMask := '';
end;

procedure TStationsSettings.SetCallsignsMask(const aValue: string);
begin
   SetStr(FCallsignsMask, aValue, 'CallsignsMask');
end;

constructor TRemainingMultsSettings.Create;
begin
   inherited Create;
   // No initialiser on the global, so False.
   FShowDomesticName := False;
   // logdom declared it HiLight, which is NOT the zero value.
   FDisplayMode := HiLight;
end;

procedure TRemainingMultsSettings.SetShowDomesticName(aValue: boolean);
begin
   SetBool(FShowDomesticName, aValue, 'ShowDomesticName');
end;

constructor TInitialExchangeSettings.Create;
begin
   inherited Create;
   // ReverseInitialex was declared = False in VC.pas.
   FReverse := False;
end;

constructor TDisplaySettings.Create;
begin
   inherited Create;
   // Empty: follow the operating system, which is what TR4W did before.
   FLanguage := '';
   FMacAppearance := DEFAULT_MAC_APPEARANCE;
end;

procedure TDisplaySettings.SetMacAppearance(aValue: TMacAppearance);
begin
   if FMacAppearance = aValue then
      begin
      Exit;
      end;
   FMacAppearance := aValue;
   Changed('MacAppearance');
end;

constructor TQzbSettings.Create;
begin
   inherited Create;
   // No initialiser on the global, so False.
   FRandomOffsetEnable := False;
end;

constructor TServerSettings.Create;
begin
   inherited Create;
   // The values uNet's typed constants carried.
   FAddress                     := 'LOCALHOST';
   FPort                        := 1061;
   FAutoSynchronizeLogOnConnect := False;
   (* The value uNet's typed constant carried. It is the stock password the
     server ships with, so it is a default rather than a secret until the
     operator changes one or both ends. *)
   FPassword                    := 'TR4WSERVER';
   FTailcatAddress              := '';
   (* Off: the link uses Address. *)
   FUseTailcat                  := False;
end;

procedure TServerSettings.SetTailcatAddress(const aValue: TSecretText);
begin
   FTailcatAddress := TSecretText(Trim(string(aValue)));
end;

function TailcatAddressLengthIsAllowed(const aValue: string): boolean;
begin
   Result := Length(Trim(aValue)) <= TAILCAT_ADDRESS_MAX_LENGTH;
end;

constructor THamscoreSettings.Create;
begin
   inherited Create;
   (* The values uConfigValues' initialiser carried, and neither is the
     zero value: the URL is the service's own address and contact info is
     ON. *)
   FUrl             := HAMSCORE_DEFAULT_URL;
   FSendContactInfo := True;
   FUsername        := '';
   FPassword        := '';
   FUrlDefaultMigrated := False;
   FUrlMigratedFrom    := '';
   FVerifyServer       := True;
end;

procedure THamscoreSettings.MigrateOldDefaultUrl;
begin
   FUrlMigratedFrom := '';
   if FUrlDefaultMigrated then
      begin
      Exit;
      end;
   if UnicodeSameText(Trim(FUrl), HAMSCORE_OLD_DEFAULT_URL) then
      begin
      FUrlMigratedFrom := FUrl;
      FUrl := HAMSCORE_DEFAULT_URL;
      end;
   FUrlDefaultMigrated := True;
end;

constructor TScoreSettings.Create;
begin
   inherited Create;
   (* THE VALUES InitializeStrings SEEDED AT EVERY STARTUP, not the
     record initialisers empty string -- the table that held them is
     deleted with this move, and a default belongs in a constructor. *)
   FPostingUrl := SCORE_POSTING_DEFAULT_URL;
   FReadingUrl := 'https://contestonlinescore.com/scoreboard/';
   FPostingUrlDefaultMigrated := False;
   FPostingUrlMigratedFrom    := '';
   FVerifyServer              := True;
end;

procedure TScoreSettings.MigrateOldDefaultUrl;
begin
   FPostingUrlMigratedFrom := '';
   if FPostingUrlDefaultMigrated then
      begin
      Exit;
      end;
   if UnicodeSameText(Trim(FPostingUrl), SCORE_POSTING_OLD_DEFAULT_URL) then
      begin
      FPostingUrlMigratedFrom := FPostingUrl;
      FPostingUrl := SCORE_POSTING_DEFAULT_URL;
      end;
   FPostingUrlDefaultMigrated := True;
end;

constructor TScpSettings.Create;
begin
   inherited Create;
   // uConfigValues declared NameFlagEnable True.
   FNameFlagEnable := True;
   (* logstuff declared SCPMinimumLetters with no initialiser, so zero -- the
     value that means Super Check Partial is off. *)
   FMinimumLetters := 0;
   // The field had no initialiser, so AnyCall -- offer every partial match.
   FPossibleCallMode := AnyCall;
   // Empty means every country, which is what the field carried.
   FCountryString := '';
end;

constructor TTelnetSettings.Create;
begin
   inherited Create;
   (* The default has to be stated: zero is outside the subrange, so an
     unassigned field would be an illegal ordinal the moment anything read
     it back through RTTI. *)
   FConsoleLines := 10000;
end;

constructor TClusterSettings.Create;
begin
   inherited Create;
   FConnectionAtStartup    := False;
   (* TRUE, because cfgdef assigned it at every startup -- see the note
     there. The record initialiser said False and never won. *)
   FBroadcastAllPacketData := True;
   FSpotCommentMultiplier  := False;
   FAutoSelfSpot           := False;
   FSelfSpotInterval       := 10;
end;

procedure TOperatingSettings.SetAutoQsoNumberDecrement(aValue: boolean);
begin
   SetBool(FAutoQsoNumberDecrement, aValue, 'AutoQsoNumberDecrement');
end;

constructor TOperatingSettings.Create;
begin
   inherited Create;
   (* The values the globals carried. Only ShiftKeyEnable was declared
     TRUE; the rest had no initialiser at all, which in Pascal is the
     zero value and is what this says out loud. *)
   FAskForFrequencies   := False;
   FAutoTimeIncrement   := 0;
   // logwind commented its default as NoTenMinuteRule, and zero is it.
   FTenMinuteRule       := NoTenMinuteRule;
   // logstuff declared it DupeCheckBeepIfDupe, NOT the zero value.
   FDupeCheckSound      := DupeCheckBeepIfDupe;
   FBeepEnable          := False;
   FHandLogMode         := False;
   FIeSwitch            := False;
   FIncrementTimeEnable := False;
   FShiftKeyEnable      := True;
   FTuneAltDEnable      := False;
   FWakeUpTimeOut       := 0;
   (* FrequencyMemoryEnable was declared True in logwind; the other three
     had no initialiser. *)
   FAutoQsoNumberDecrement := False;
   FCustomUserString       := '';
   FFrequencyMemoryEnable  := True;
   FLogSubTitle            := '';
   (* TODAY'S BEHAVIOUR: the accelerator table keeps answering Ctrl+C and
     Ctrl+V everywhere, exactly as it does now. *)
   FStandardEditKeys       := False;
end;

constructor TNetworkSettings.Create;
begin
   inherited Create;
   (* The values the typed constants in uNet and uConfigValues carried. *)
   FAllowAutoUpdate      := True;
   FMultiMultsOnly       := False;
   FShowTypedCallsign    := True;
   FStatusUpdateInterval := 5000;
   FIntercomFileEnable   := False;
   FAutoConnect          := False;
   FShareSpots           := True;
   FHttpTransport        := 'generic';
end;

constructor TDigitalSettings.Create;
begin
   inherited Create;
   (* NY4I, issue 460: MMTTY until the operator picks fldigi; cut numbers OFF
     and a plain '0' pad in digital; fldigi's own XML-RPC default. *)
   FEngine               := DIGITAL_ENGINE_MMTTY;
   FCutNumbers           := False;
   FLeadingZeroCharacter := '0';
   FFldigiHost           := '127.0.0.1';
   FFldigiPort           := 7362;
   FRightClickSendsEnter := False;
   FMmttyOwnsPttPort     := False;
end;

procedure TDigitalSettings.SetEngine(const aValue: string);
begin
   SetStr(FEngine, aValue, 'SelectedEngine');
end;

procedure TDigitalSettings.SetMmttyOwnsPttPort(aValue: boolean);
begin
   if FMmttyOwnsPttPort = aValue then
      begin
      Exit;
      end;
   FMmttyOwnsPttPort := aValue;
   Changed('MmttyOwnsPttPort');
end;

procedure TDigitalSettings.SetFldigiHost(const aValue: string);
begin
   SetStr(FFldigiHost, aValue, 'FldigiHost');
end;

procedure TDigitalSettings.SetFldigiPort(aValue: TFldigiPort);
begin
   if FFldigiPort = aValue then
      begin
      Exit;
      end;
   FFldigiPort := aValue;
   Changed('FldigiPort');
end;

constructor TQsorderSettings.Create;
begin
   inherited Create;
   FPort := 8873;   (* qsorder's own default *)
end;

constructor TWsjtxSettings.Create;
begin
   inherited Create;
   (* The values the typed constants in uCFG and logstuff carried, except the
     two switches: NO WSJT-X OPTION IS ON BY DEFAULT (NY4I, 2026-11-25), so
     Enabled and SendHighlights are False like RadioControlEnabled and the
     N1MM listener. The port and the address are values, not options. *)
   FEnabled             := False;
   FRadioControlEnabled := False;
   FSendHighlights      := False;
   FBroadcastPort       := 2237;
   FMulticastGroup      := '';
   FN1mmListenerEnabled := False;
   FN1mmListenAddress   := '127.0.0.1';
end;

procedure TContestSettings.SetBand(const aValue: string);
begin
   SetStr(FBand, aValue, 'Band');
end;

procedure TContestSettings.SetDomesticFilename(const aValue: string);
begin
   (* A NAME, whatever was handed in. See the property's own note: this is
     the one place that can heal a stored absolute path, because every
     source of this setting comes through here. *)
   SetStr(FDomesticFilename, DataFileNameOnly(aValue), 'DomesticFilename');
end;

procedure TContestSettings.SetContestToken(const aValue: string);
begin
   SetStr(FContestToken, aValue, 'ContestToken');
end;

procedure TContestSettings.SetInitialExchangeCursorPos(const aValue: string);
begin
   SetStr(FInitialExchangeCursorPos, aValue, 'InitialExchangeCursorPos');
end;

procedure TContestSettings.SetInitialExchangeSource(const aValue: string);
begin
   SetStr(FInitialExchangeSource, aValue, 'InitialExchangeSource');
end;

procedure TContestSettings.SetMode(const aValue: string);
begin
   SetStr(FMode, aValue, 'Mode');
end;

procedure TContestSettings.SetMyContinent(const aValue: string);
begin
   SetStr(FMyContinent, aValue, 'MyContinent');
end;

procedure TContestSettings.SetQslMode(const aValue: string);
begin
   SetStr(FQslMode, aValue, 'QslMode');
end;

procedure TContestSettings.SetSingleBandScore(const aValue: string);
begin
   SetStr(FSingleBandScore, aValue, 'SingleBandScore');
end;

procedure TContestSettings.SetName(const aValue: string);
begin
   (* SetStr raises Changed('Contest.Name'), which uSettingsEffects turns into
     the SetContestTitle call the row's crA hook used to make -- and now makes
     however the name was set, not only when a config line set it. *)
   SetStr(FName, aValue, 'Name');
end;

procedure TContestSettings.SetMinitourDuration(aValue: TTourDuration);
begin
   (* ONLY ON A CHANGE, as every setter here: a load writes every property. *)
   if FMinitourDuration = aValue then
      begin
      Exit;
      end;
   FMinitourDuration := aValue;
   Changed('MinitourDuration');
end;

procedure TContestSettings.SetUseCallHistoryFile(aValue: boolean);
begin
   SetBool(FUseCallHistoryFile, aValue, 'UseCallHistoryFile');
end;

procedure TContestSettings.SetCallHistoryFilename(const aValue: string);
begin
   SetStr(FCallHistoryFilename, aValue, 'CallHistoryFilename');
end;

procedure TDvkSettings.SetEnable(aValue: boolean);
begin
   SetBool(FEnable, aValue, 'Enable');
end;

constructor TMainWindowSettings.Create;
begin
   inherited Create;
   (* The values VC.pas' declarations carried. The four D7 booleans keep the
     False the field initialiser gives them, which is also what they had.
     ShowContestTimeLeft is newer and defaults True (NY4I). *)
   FShowContestTimeLeft := True;
   // logwind's declaration commented its default as QSOs, and zero is it.
   FRateDisplay := QSOs;
   FHourDisplay := ThisHour;
   FUserInfoShown := NoUserInfo;
   (* VC declared AlertColor = trAlert, and 'ALERT' is that ordinal's spelling
     in tr4wColorsSA.

     WRITTEN OUT RATHER THAN INDEXED, deliberately: reaching tr4wColorsSA
     means uses VC, and this unit is kept clear of VC on purpose -- the ruling
     is that a settings TYPE moves HERE, so the arrow points the other way and
     adding the edge invites a cycle. The cost is that the literal could drift
     from the table, so a unit test pins it. *)
   FAlertColor := 'ALERT';
end;

procedure TMainWindowSettings.SetNoColumnHeader(aValue: boolean);
begin
   SetBool(FNoColumnHeader, aValue, 'NoColumnHeader');
end;

procedure TMainWindowSettings.SetShowGridlines(aValue: boolean);
begin
   SetBool(FShowGridlines, aValue, 'ShowGridlines');
end;

procedure TMainWindowSettings.SetShowContestTimeLeft(aValue: boolean);
begin
   SetBool(FShowContestTimeLeft, aValue, 'ShowContestTimeLeft');
end;

procedure TMainWindowSettings.SetAlertColor(const aValue: string);
begin
   SetStr(FAlertColor, aValue, 'AlertColor');
end;

procedure TMessageSettings.SetAutoQslInterval(aValue: TAutoQslInterval);
begin
   if FAutoQslInterval = aValue then
      begin
      Exit;
      end;
   FAutoQslInterval := aValue;
   Changed('AutoQslInterval');
end;

constructor TDvkSettings.Create;
begin
   inherited Create;
   // The values uConfigValues' initialiser carried.
   FEnable                  := False;
   FLocalizedMessagesEnable := False;
   FUseRecordedSigns        := False;
   FMissingCallsignsFileEnable := False;
   (* 'DVK', NOT EMPTY -- the value SetConfigurationDefaultValues appended
     into Config.DVKPath. GetRealPath sees no backslash in it and resolves it
     under the program directory, which is the out-of-the-box layout. *)
   FPath                    := 'DVK';
   FRecorder                := '';
end;

constructor TMySettings.Create;
begin
   inherited Create;
   (* Empty, and zero for the ITU zone, which is what the globals carried --
     cfgdef sets the two strings to '' explicitly and VC leaves the Byte at
     its zero. Zero is the "use CTY.DAT" sentinel, not an unset value. *)
   FFocNumber  := '';
   FLicenseYear := '';
   FIota       := '';
   FIgnoredStationPark := '';
   FCheck      := '';
   FPrec       := '';
   FFdClass    := '';
   FSection    := '';
   FName       := '';
   FPostalCode := '';
   FPrefecture := '';
   FPowerClass := '';
   FMemberNo   := '';
   FBranchNumber := '';
   FGrid       := '';
   FZone          := '';
   FZoneWasSet    := False;
   FCall          := '';
   FMainCallsign  := '';
   FCountry       := '';
   FCountryWasSet := False;
   FState         := '';
   FItuZone    := 0;
   ClearContestOverrides;
end;

procedure TMySettings.SetFocNumber(const aValue: string);
begin
   SetStr(FFocNumber, aValue, 'FocNumber');
end;

procedure TMySettings.SetLicenseYear(const aValue: string);
begin
   SetStr(FLicenseYear, aValue, 'LicenseYear');
end;

procedure TMySettings.SetIota(const aValue: string);
begin
   SetStr(FIota, aValue, 'Iota');
end;

procedure TMySettings.SetCheck(const aValue: string);
begin
   SetStr(FCheck, aValue, 'Check');
end;

procedure TMySettings.SetPrec(const aValue: string);
begin
   SetStr(FPrec, aValue, 'Prec');
end;

procedure TMySettings.SetFdClass(const aValue: string);
begin
   SetStr(FFdClass, aValue, 'FdClass');
end;

procedure TMySettings.SetSection(const aValue: string);
begin
   SetStr(FSection, aValue, 'Section');
end;

procedure TMySettings.SetName(const aValue: string);
begin
   SetStr(FName, aValue, 'Name');
end;

procedure TMySettings.SetPostalCode(const aValue: string);
begin
   SetStr(FPostalCode, aValue, 'PostalCode');
end;

procedure TMySettings.SetPrefecture(const aValue: string);
begin
   SetStr(FPrefecture, aValue, 'Prefecture');
end;

procedure TMySettings.SetPowerClass(const aValue: string);
begin
   SetStr(FPowerClass, aValue, 'PowerClass');
end;

procedure TMySettings.SetMemberNo(const aValue: string);
begin
   SetStr(FMemberNo, aValue, 'MemberNo');
end;

procedure TMySettings.SetBranchNumber(const aValue: string);
begin
   SetStr(FBranchNumber, aValue, 'BranchNumber');
end;

procedure TMySettings.SetGrid(const aValue: string);
begin
   SetStr(FGrid, aValue, 'Grid');
end;

procedure TMySettings.SetState(const aValue: string);
begin
   SetStr(FState, aValue, 'State');
end;

procedure TMySettings.SetItuZone(aValue: TMyItuZone);
begin
   if FItuZone <> aValue then
      begin
      FItuZone := aValue;
      Changed('ItuZone');
      end;
end;

procedure TMySettings.SetCall(const aValue: string);
begin
   SetStr(FCall, aValue, 'Call');
end;

procedure TMySettings.SetCountry(const aValue: string);
begin
   (* CLEARED IS NOT STATED (issue 533), as for the zone below: the callsign's
     country is worked out again, at once. *)
   FCountryWasSet := aValue <> '';
   SetStr(FCountry, aValue, 'Country');
end;

procedure TMySettings.SetZone(const aValue: string);
begin
   (* CLEARED IS NOT STATED (issue 530): the flag used to stay up, so a zone once
     typed could not be given back to the country file. *)
   FZoneWasSet := aValue <> '';
   SetStr(FZone, aValue, 'Zone');
end;

procedure TMySettings.DeriveCountry(const aValue: string);
begin
   (* The assignment the setter makes, WITHOUT the claim it makes. See the
     note on DeriveCountry in the class declaration. *)
   SetStr(FCountry, aValue, 'Country');
end;

procedure TMySettings.DeriveZone(const aValue: string);
begin
   SetStr(FZone, aValue, 'Zone');
end;

(* See Park: the station has none, whatever it was given. *)
function TMySettings.GetStationPark: string;
begin
   Result := '';
end;

procedure TMySettings.SetStationPark(const aValue: string);
begin
   if Trim(aValue) <> '' then
      begin
      FIgnoredStationPark := Trim(aValue);
      end;
end;

(* THE STATION'S OWN VALUE OF ONE FACT, as text -- the published property.
  A case rather than RTTI so the compiler sees every member named. *)
function TMySettings.StationValue(aFact: TStationFact): string;
begin
   Result := '';
   case aFact of
      sfState:
         begin
         Result := FState;
         end;
      sfSection:
         begin
         Result := FSection;
         end;
      sfZone:
         begin
         Result := FZone;
         end;
      sfItuZone:
         begin
         Result := IntToStr(FItuZone);
         end;
      sfGrid:
         begin
         Result := FGrid;
         end;
      sfName:
         begin
         Result := FName;
         end;
      sfFdClass:
         begin
         Result := FFdClass;
         end;
      sfCheck:
         begin
         Result := FCheck;
         end;
      sfPrec:
         begin
         Result := FPrec;
         end;
      sfPark:
         begin
         Result := GetStationPark;
         end;
      sfIota:
         begin
         Result := FIota;
         end;
      sfPostalCode:
         begin
         Result := FPostalCode;
         end;
      sfFocNumber:
         begin
         Result := FFocNumber;
         end;
      sfLicenseYear:
         begin
         Result := FLicenseYear;
         end;
      sfPrefecture:
         begin
         Result := FPrefecture;
         end;
      sfPowerClass:
         begin
         Result := FPowerClass;
         end;
      sfMemberNo:
         begin
         Result := FMemberNo;
         end;
      sfBranchNumber:
         begin
         Result := FBranchNumber;
         end;
   end;
end;

procedure TMySettings.SetContestOverride(aFact: TStationFact; const aValue: string);
begin
   FContestValue[aFact] := aValue;
   FContestStated[aFact] := True;
   Changed('ContestValue');
end;

procedure TMySettings.ClearContestOverride(aFact: TStationFact);
begin
   FContestValue[aFact] := '';
   FContestStated[aFact] := False;
   Changed('ContestValue');
end;

procedure TMySettings.ClearContestOverrides;
var
   fact: TStationFact;
begin
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      ClearContestOverride(fact);
      end;
end;

function TMySettings.HasContestOverride(aFact: TStationFact): boolean;
begin
   Result := FContestStated[aFact];
end;

function TMySettings.ContestOverride(aFact: TStationFact): string;
begin
   Result := FContestValue[aFact];
end;

procedure TMySettings.HoldForOpenLog(aFact: TStationFact; const aValue: string;
                                     aIsContests: boolean);
begin
   FHeldValue[aFact] := aValue;
   FHeldStated[aFact] := aIsContests;
   FHeld[aFact] := True;
end;

procedure TMySettings.ReleaseOpenLogHolds;
var
   fact: TStationFact;
begin
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      FHeld[fact] := False;
      end;
end;

function TMySettings.IsHeldForOpenLog(aFact: TStationFact): boolean;
begin
   Result := FHeld[aFact] and (not LooksPastHolds);
end;

procedure TMySettings.BeginLookingPastHolds;
begin
   Inc(FLookingPastHolds);
end;

procedure TMySettings.EndLookingPastHolds;
begin
   Dec(FLookingPastHolds);
end;

function TMySettings.LooksPastHolds: boolean;
begin
   Result := FLookingPastHolds > 0;
end;

procedure TMySettings.TryOut(aFact: TStationFact; const aValue: string;
                             aIsContests: boolean);
begin
   FTriedValue[aFact] := aValue;
   if aIsContests then
      begin
      Include(FTriedStated, aFact);
      end
   else
      begin
      Exclude(FTriedStated, aFact);
      end;
   Include(FTriedFacts, aFact);
end;

procedure TMySettings.EndTryingOut;
begin
   FTriedFacts := [];
end;

function TMySettings.ResolvedIsContests(aFact: TStationFact): boolean;
begin
   if aFact in FTriedFacts then
      begin
      Result := aFact in FTriedStated;
      end
   else if IsHeldForOpenLog(aFact) then
      begin
      Result := FHeldStated[aFact];
      end
   else
      begin
      Result := HasContestOverride(aFact);
      end;
end;

function TMySettings.Resolved(aFact: TStationFact): string;
begin
   if aFact in FTriedFacts then
      begin
      Result := FTriedValue[aFact];
      end
   else if IsHeldForOpenLog(aFact) then
      begin
      Result := FHeldValue[aFact];
      end
   else
      begin
      Result := ResolvedAtNextStart(aFact);
      end;
end;

function TMySettings.ResolvedAtNextStart(aFact: TStationFact): string;
begin
   if (aFact = sfPark) and
      not (Assigned(OpenContestHasParks) and OpenContestHasParks()) then
      begin
      Result := '';
      end
   else if FContestStated[aFact] then
      begin
      Result := FContestValue[aFact];
      end
   else
      begin
      Result := StationValue(aFact);
      end;
end;

function TMySettings.GetResolvedText(aIndex: integer): string;
begin
   Result := Resolved(TStationFact(aIndex));
end;

function TMySettings.GetResolvedItuZone: integer;
var
   code: integer;
begin
   (* An override was checked against TMyItuZone when it was stated (see
     TR4WSettings.TryOverrideForContest), so this cannot leave the range.
     Val, not StrToIntDef: the RTL's StrToIntDef takes an AnsiString here and
     the conversion would be counted as a narrowing one. *)
   Val(Resolved(sfItuZone), Result, code);
   if code <> 0 then
      begin
      Result := 0;
      end;
end;

constructor TSayHiSettings.Create;
begin
   inherited Create;
   // The values uConfigValues' initialiser carried.
   FEnable     := False;
   FRateCutoff := 200;   // contacts per hour
end;

constructor TLogSettings.Create;
begin
   inherited Create;
   // The values uConfigValues' initialiser carried.
   FWithSingleEnter    := False;
   FConfirmEditChanges := True;
   // loggrid declared DistanceMode as DistanceKM, NOT the zero value.
   FDistanceMode       := DistanceKM;
   (* DEBUG UNLESS THE OPERATOR SAYS OTHERWISE -- NY4I, 2026-09-14.

     VC declared logLevels with no initialiser, so this was llNone: a station
     that had never set DEBUG LOG LEVEL wrote NO LOG AT ALL. That is the
     wrong default for a program still being ported -- on 2026-09-14 a fault
     was reported from the Linux build and there was nothing to read, because
     the bench box had never been told to log.

     A DEFAULT IS ONLY THE STARTING POINT: an existing tr4w.json or a
     DEBUG LOG LEVEL line still wins, so nobody who has chosen a level loses
     it. What changes is the station that has chosen nothing.

     THE COST IS DISK AND A LITTLE TIME, and the appender rolls the file, so
     it is bounded. The benefit is that the first report of any defect comes
     with evidence attached instead of a screenshot. *)
   FDebugLevel         := llDebug;
   FCheckFileSize      := False;
   FUpdateRestartFile  := True;
   (* The values the globals in VC.pas carried: LogFrequencyEnable has no
     initialiser and so was False, ColumnAutoSize was declared = True. *)
   FFrequencyEnable    := False;
   FColumnAutoSize     := True;
   (* The values the logstuff globals carried. THE TWO REPORTS ARE THE ONLY
     ONES HERE THAT ARE NOT ZERO OR FALSE, and they matter: 59 and 599 are
     what every contest sends, and a zero would be refused by the subrange
     the moment anything tried to write it back. *)
   FRsSent             := 59;
   FRstSent            := 599;
   FLookForRstSent     := False;
   FBackupFrequency    := 0;
   FBeepEvery10Qsos    := False;
   FDisabled           := False;
   (* tShowFrequencyinLog was declared TRUE in postunit.pas. *)
   FShowFrequency      := True;
   (* LOCAL ONLY until the operator names a folder. The local backup needs no
     setting: it always goes to uAppPaths.BackupDir. *)
   FBackupDestination := '';
end;

procedure TLogSettings.SetBackupDestination(const aValue: string);
begin
   SetStr(FBackupDestination, aValue, 'BackupDestination');
end;

constructor TCqSettings.Create;
begin
   inherited Create;
   // The values uConfigValues and LogCW.pas carried.
   FAlwaysCallBlind           := False;
   FAutoCallTerminate         := False;
   FAutoReturnToMode          := True;
   FEscapeExitsSearchAndPounce := True;
   FAutoDelay                 := 3000;   // ms
   FRandomMode                := False;  // logstuff's declaration
end;

constructor TAltDSettings.Create;
begin
   inherited Create;
   FBufferEnable := False;
   FCqEnable     := False;
end;

constructor TCallWindowSettings.Create;
begin
   inherited Create;
   (* Three of the five default True. That asymmetry is the values
     uConfigValues carried, not a guess. *)
   FShowAllSpots      := False;
   FLeaveCursor       := False;
   FPartialCallOnly   := False;
   FSpaceBarDupeCheck := True;
   // CompleteCallsignMask had no initialiser in VC.pas, so it was empty.
   FCompleteCallsignMask := '';
   (* TRUE, and it was False before the move. NY4I asked for it: the
     feature is used in many places and being off by default made every
     operator turn it on. *)
   FCallsignUpdateEnable := True;
   FInsertMode        := True;   // logstuff's declaration
   (* Off: NY4I, issue 180 -- an option, and the default changes nothing. *)
   FEnforceValidCallsign := False;
end;

procedure TCallWindowSettings.SetInsertMode(aValue: boolean);
begin
   SetBool(FInsertMode, aValue, 'InsertMode');
end;

constructor TSo2rSettings.Create;
begin
   inherited Create;
   // The values uConfigValues' initialiser carried.
   FTwoRadioMode         := False;
   FQsyInactiveRadio     := False;
   FSkipActiveBand       := False;
   FSwapPacketSpotRadios := False;
   FSwapRelaySense       := False;
   FInBandLockout        := True;
   FWaitForStrength      := True;
end;

procedure TSo2rSettings.SetTwoRadioMode(aValue: boolean);
begin
   SetBool(FTwoRadioMode, aValue, 'TwoRadioMode');
end;

procedure TSo2rSettings.SetQsyInactiveRadio(aValue: boolean);
begin
   SetBool(FQsyInactiveRadio, aValue, 'QsyInactiveRadio');
end;

constructor TPossibleCallSettings.Create;
begin
   inherited Create;
   (* The values the globals carried -- logstuff.pas for the three keys,
     uConfigValues for the enable. cfgdef's commented-out lines agree with
     all four, which is not something to assume: they have disagreed with
     the live declaration three times today. *)
   FEnable    := True;
   FAcceptKey := ';';
   FLeftKey   := ',';
   FRightKey  := '.';
end;

constructor TAutoSapSettings.Create;
begin
   inherited Create;
   (* The values the globals carried: logstuff.pas declares AutoSAPEnable
     with no initialiser, and logwind.pas gives AutoSAPEnableRate 500.
     cfgdef's commented-out line says 1000 and is NOT the live value --
     the declaration is. *)
   FEnable      := False;
   FSensitivity := 500;
end;

(* THE DEFAULTS ARE CARRIED ACROSS BY HAND, from each global's own
  declaration in logdupe.pas or logwind.pas, or from cfgdef where the
  declaration had none.  A field defaults to zero and a lost `= True`
  disables a feature in silence, which in this group would be a scoring
  change nothing reports. *)
constructor TQsoSettings.Create;
begin
   inherited Create;
   FByBand              := False;
   FByMode              := False;
   (* -1, NOT 0.  Zero is a legal fixed value -- "this contest scores no
     points for that kind of QSO" -- and -1 is the absence of one. *)
   FPointsDomesticCw    := -1;
   FPointsDomesticPhone := -1;
   FPointsDxCw          := -1;
   FPointsDxPhone       := -1;
end;

class function TQsoSettings.IsContestScoped: boolean;
begin
   Result := True;
end;

constructor TMultSettings.Create;
begin
   inherited Create;
   FByBand         := False;
   FByMode         := False;
   FSheetAutoReset := False;   // was MultReset : boolean = False
end;

class function TMultSettings.IsContestScoped: boolean;
begin
   Result := True;
end;

constructor TQtcSettings.Create;
begin
   inherited Create;
   FEnable  := False;
   FMinutes := False;
   (* Both declared TRUE in logwae.pas. *)
   FExtraSpace := True;
   FQrs        := True;
end;

procedure TQtcSettings.SetEnable(aValue: boolean);
begin
   SetBool(FEnable, aValue, 'Enable');
end;

class function TQtcSettings.IsContestScoped: boolean;
begin
   Result := True;
end;

constructor TAutoDupeSettings.Create;
begin
   inherited Create;
   (* The two halves ship DIFFERENT: dupe checking is off while calling CQ
     and on while searching and pouncing.  Both come from the declarations
     in logdupe.pas. *)
   FEnableCq    := False;
   FEnableSAndP := True;
end;

class function TAutoDupeSettings.IsContestScoped: boolean;
begin
   Result := True;
end;

constructor TComputerSettings.Create;
begin
   inherited Create;
   (* #0, which is what the uninitialised AnsiChar global carried and what
     MainUnit tests for. cfgdef's commented-out line agrees. *)
   FId   := #0;
   FName := 'New';   // logstuff's declaration
end;

procedure TComputerSettings.SetName(const aValue: string);
begin
   SetStr(FName, aValue, 'Name');
end;

constructor TRotatorSettings.Create;
begin
   inherited Create;
   FPresets := TStringList.Create;
   FPresetLabels := TStringList.Create;
   // The values logstuff's declarations carried.
   FIpAddress := '127.0.0.1';
   FUdpPort   := 12000;
   // The token for NoRotator, which is what the global carried.
   FRotatorType := 'NONE';
end;

destructor TRotatorSettings.Destroy;
begin
   FPresetLabels.Free;
   FPresets.Free;
   inherited Destroy;
end;

constructor TDupeSheetSettings.Create;
begin
   inherited Create;
   FAutoReset      := True;    // Sheet's record initialiser
   FAutoDisplayQso := False;
end;

constructor TCountrySettings.Create;
begin
   inherited Create;
   (* CTYUpdateCheckOnStartup was declared TRUE in uCFG. *)
   FUpdateCheckOnStartup := True;
end;

constructor TQsxSettings.Create;
begin
   inherited Create;
   FEnable := True;   // logstuff's declaration
end;

constructor TMessageSettings.Create;
begin
   inherited Create;
   (* All four from logstuff's declarations. The two keys are a backslash
     and an equals sign; they are not placeholders. *)
   FEnable       := True;
   FDeEnable     := True;
   FQuickQslKey1 := '\';
   FQuickQslKey2 := '=';
   // logstuff declared AutoQSLInterval with no initialiser: no automatic QSL.
   FAutoQslInterval := 0;
end;

constructor TContestSettings.Create;
begin
   inherited Create;
   (* Both off. The two country-list overlays are loaded only for the
     contests that ask for them. *)
   FR150SMode := False;
   FRfoblMode := False;
   (* CallsignUpdateEnable and DigitalModeEnable had no initialiser on their
     declarations; both were assigned in cfgdef.SetConfigurationDefaultValues,
     which runs once at startup before any config is read -- so the value
     there IS the default and comes here. *)
   FCountDomesticCountries := False;
   FDigitalModeEnable      := True;    // cfgdef
   (* 'INITIAL.EX' -- the name uCFG's defaults routine appended into the
     buffer this replaces.  A bare name, resolved under the log and then the
     program directory by EnumerateLinesInFile. *)
   FInitialExchangeFilename := 'INITIAL.EX';
   (* No call history unless the operator asks for one. *)
   FUseCallHistoryFile  := False;
   FCallHistoryFilename := '';
   (* EACH DEFAULT IS THE SPELLING OF THE VALUE ITS GLOBAL ALREADY CARRIED,
     so a station with no settings file behaves exactly as before -- and so
     that each holds one of its own allowed values, which a test requires and
     an empty string would fail. *)
   FBand                     := '160';          // BandType zero
   FContestToken             := 'DUMMY CONTEST';
   FInitialExchangeCursorPos := 'AT END';
   (* The contest decides -- uInitialExchangeSource's first spelling, written
     out here because this unit does not use that one (issue 391). *)
   FInitialExchangeSource    := 'CONTEST DEFAULT';
   FMode                     := 'CW';
   FMyContinent              := 'NONE';
   FQslMode                  := 'NONE';
   FSingleBandScore          := '160';
   (* 4, the value logstuff's declaration carried. *)
   FMultReportMinimumBands := 4;
   FDomesticFilename       := '';
   FExchangeMemoryEnable   := True;
   FMultipleBands          := True;
   FMultipleModes          := True;
   FSprintQsyRule          := False;
   // Both globals are declared with no initialiser, so both were False.
   FQsoNumberByBand          := False;
   FInitialExchangeOverwrite := False;
   (* ContactsPerPage was declared = 50; the other three had no
     initialiser. *)
   FContactsPerPage             := 50;
   FMinitourDuration            := 0;
   FLiteralDomesticQth          := False;
   FCustomInitialExchangeString := '';
   FHamscoreEnable              := False;
end;

class function TContestSettings.IsContestScoped: boolean;
begin
   Result := True;
end;

constructor TMessageTemplateSettings.Create;
begin
   inherited Create;
   (* THIRTEEN OF THESE CAME OUT OF uCFG.InitializeStrings, NOT out of the
     declarations -- see the note on the class. The four CW exchanges are
     genuinely empty, and have to stay that way: tSetupExchangeNumbers only
     fills one that is still empty. *)
   FCallOkNowCw            := '} OK %';
   FCallOkNowSsb           := 'CORCALL.WAV';
   FCqExchangeCw           := '';
   FCqExchangeCwNameKnown  := '';
   FCqExchangeSsb          := 'CQEXCHNG.WAV';
   FCqExchangeSsbNameKnown := 'CQEXNAME.WAV';
   FQslCw                  := 'TU \ TEST';
   FQslSsb                 := 'QSL.WAV';
   FQsoBeforeCw            := ' SRI QSO B4 TU \ TEST';
   FQsoBeforeSsb           := 'QSOB4.WAV';
   FQuickQslCw1            := 'TU';
   FQuickQslCw2            := 'TU';
   FQuickQslSsb            := 'QUICKQSL.WAV';
   FRepeatSpExchangeCw     := '';
   FRepeatSpExchangeSsb    := 'RPTSPEX.WAV';
   FSpExchangeCw           := '';
   FSpExchangeSsb          := 'SAPEXCHG.WAV';
   (* The Digital set starts empty: see the note on the properties. *)
   FCallOkNowDigital           := '';
   FCqExchangeDigital          := '';
   FCqExchangeDigitalNameKnown := '';
   FQslDigital                 := '';
   FQsoBeforeDigital           := '';
   FQuickQslDigital            := '';
   FRepeatSpExchangeDigital    := '';
   FSpExchangeDigital          := '';
end;

class function TMessageTemplateSettings.IsContestScoped: boolean;
begin
   Result := True;
end;

constructor TR4WSettings.Create;
begin
   inherited Create;
   FExternalLogger := TExternalLoggerSettings.Create;
   FSpotCollector  := TSpotCollectorSettings.Create;
   FQsorder        := TQsorderSettings.Create;
   FYccc           := TYcccSettings.Create;
   FDigital        := TDigitalSettings.Create;
   FBandMap        := TBandMapSettings.Create;
   FBands          := TBandSettings.Create;
   FPtt            := TPttSettings.Create;
   FPaddle         := TPaddleSettings.Create;
   FCw             := TCwSettings.Create;
   FAutoSap        := TAutoSapSettings.Create;
   FPossibleCall   := TPossibleCallSettings.Create;
   FSo2r           := TSo2rSettings.Create;
   FAltD           := TAltDSettings.Create;
   FCallWindow     := TCallWindowSettings.Create;
   FCq             := TCqSettings.Create;
   FLog            := TLogSettings.Create;
   FSayHi          := TSayHiSettings.Create;
   FMy             := TMySettings.Create;
   FDvk            := TDvkSettings.Create;
   FWsjtx          := TWsjtxSettings.Create;
   FMainWindow     := TMainWindowSettings.Create;
   FNetwork        := TNetworkSettings.Create;
   FOperating      := TOperatingSettings.Create;
   FScp            := TScpSettings.Create;
   FCluster        := TClusterSettings.Create;
   FScore          := TScoreSettings.Create;
   FTelnet         := TTelnetSettings.Create;
   FServer         := TServerSettings.Create;
   FHamscore       := THamscoreSettings.Create;
   FUnknownCountryFile := TUnknownCountryFileSettings.Create;
   FQso            := TQsoSettings.Create;
   FMult           := TMultSettings.Create;
   FQtc            := TQtcSettings.Create;
   FAutoDupe       := TAutoDupeSettings.Create;
   FContest        := TContestSettings.Create;
   FFont            := TFontSettings.Create;
   FDisplay         := TDisplaySettings.Create;
   FStations        := TStationsSettings.Create;
   FRemainingMults  := TRemainingMultsSettings.Create;
   FInitialExchange := TInitialExchangeSettings.Create;
   FQzb             := TQzbSettings.Create;
   FComputer       := TComputerSettings.Create;
   FRotator        := TRotatorSettings.Create;
   FDupeSheet      := TDupeSheetSettings.Create;
   FCountry        := TCountrySettings.Create;
   FGridMap        := TGridMapSettings.Create;
   FQsx            := TQsxSettings.Create;
   FMessage        := TMessageSettings.Create;
   (* FContest IS CREATED ONCE, ABOVE. A second `FContest := ...Create` stood
     here until 2026-09-19 and leaked the first object on every construction;
     the destructor could only ever free the one the field still held. *)
   FMessages       := TMessageTemplateSettings.Create;

   FCommands := TStringList.Create;
   FCommands.CaseSensitive := False;
   FCommands.Sorted := True;
   FCommands.Duplicates := dupError;   // two properties claiming one command name
   BuildCommandMap;

   (* Nothing is stated by construction: a default is the contest's, not the
     operator's. Paths are canonical, so the comparison is exact. *)
   FStated := TStringList.Create;
   FStated.CaseSensitive := True;
   FStated.Sorted := True;
   FStated.Duplicates := dupIgnore;

   (* THE SECRETS' BUILT-IN VALUES, while the groups still hold them. *)
   FSecretDefaults := TStringList.Create;
   CaptureSecretDefaults;
   FSecretsInVault := TStringList.Create;
   FSecretsInVault.CaseSensitive := False;
   FSecretsInVault.Sorted := True;
   FSecretsInVault.Duplicates := dupIgnore;
end;

destructor TR4WSettings.Destroy;
begin
   FSecretsInVault.Free;
   FSecretDefaults.Free;
   FKeptForced.Free;
   FKept.Free;
   FStated.Free;
   FCommands.Free;
   (* EVERY GROUP THE CONSTRUCTOR CREATES IS FREED HERE, and eleven were not
     until 2026-09-19 -- Wsjtx through Hamscore, and Mp3 before it was
     retired, added to the constructor as their settings moved and never to
     this list. uTestSettingsModel's heap test builds and frees the object
     repeatedly and fails if the heap grows, which is the check a list kept
     in step by hand needs. *)
   FHamscore.Free;
   FServer.Free;
   FTelnet.Free;
   FScore.Free;
   FCluster.Free;
   FScp.Free;
   FOperating.Free;
   FNetwork.Free;
   FMainWindow.Free;
   FWsjtx.Free;
   FContest.Free;
   FAutoDupe.Free;
   FQtc.Free;
   FMult.Free;
   FQso.Free;
   FQzb.Free;
   FInitialExchange.Free;
   FRemainingMults.Free;
   FStations.Free;
   FDisplay.Free;
   FFont.Free;
   FMessage.Free;
   FQsx.Free;
   FGridMap.Free;
   FCountry.Free;
   FDupeSheet.Free;
   FRotator.Free;
   FComputer.Free;
   FMessages.Free;
   FUnknownCountryFile.Free;
   FDvk.Free;
   FMy.Free;
   FSayHi.Free;
   FLog.Free;
   FCq.Free;
   FCallWindow.Free;
   FAltD.Free;
   FSo2r.Free;
   FPossibleCall.Free;
   FAutoSap.Free;
   FCw.Free;
   FPaddle.Free;
   FPtt.Free;
   FBands.Free;
   FBandMap.Free;
   FDigital.Free;
   FYccc.Free;
   FQsorder.Free;
   FSpotCollector.Free;
   FExternalLogger.Free;
   inherited Destroy;
end;

(* 'ExternalLogger.Port' -> 'EXTERNAL LOGGER PORT'.

  A space at each word boundary -- a capital that follows a lower-case letter
  or a digit, and every dot between groups -- then upper-cased.  A RUN of
  capitals is one word, so a property named UDPPort gives 'UDPPORT' rather
  than 'U D P PORT'; where that is not the legacy spelling, the exception
  belongs in BuildCommandMap. *)
function CommandNameOf(const aPath: string): string;
var
   i: integer;
   c: char;
   prev: char;
begin
   Result := '';
   for i := 1 to Length(aPath) do
      begin
      c := aPath[i];
      if c = '.' then
         begin
         if (Result <> '') and (Result[Length(Result)] <> ' ') then
            begin
            Result := Result + ' ';
            end;
         Continue;
         end;

      if i > 1 then
         begin
         prev := aPath[i - 1];
         if (c >= 'A') and (c <= 'Z') and
            (not ((prev >= 'A') and (prev <= 'Z'))) and
            (Result <> '') and (Result[Length(Result)] <> ' ') then
            begin
            Result := Result + ' ';
            end;
         end;

      Result := Result + c;
      end;
   Result := UpperCase(Result);
end;

function StationHoldsFact(aFact: TStationFact): boolean;
begin
   Result := aFact <> sfPark;
end;

procedure RegisterOpenContestHasParks(aQuestion: TOpenContestQuestion);
begin
   OpenContestHasParks := aQuestion;
end;

function StationFactCommand(aFact: TStationFact): string;
begin
   (* See the declaration. 'My.FdClass' -> 'MY FD CLASS'. *)
   Result := CommandNameOf('My.' + STATION_FACT_PROPERTY[aFact]);
end;

(* EXPLICIT AT THE RTTI BOUNDARY, EVERY CROSSING.

  TypInfo and TStringList are compiled with String = AnsiString and this unit
  is UnicodeString, so every name and value that crosses converts.  The build
  counts implicit ones and it is right to: a silent narrowing is how a
  non-ASCII value loses characters.

  NOTHING HERE CAN LOSE ANYTHING.  A Pascal property identifier is ASCII by the
  language's own rules, and a config command name is ASCII by TR4W's.  The one
  crossing that carries operator text -- a string property's VALUE, in
  SetUnicodeStrProp and GetUnicodeStrProp -- is the reason this is written down rather than
  waved away: if a setting ever holds a call sign or a name outside the ANSI
  code page, this is the line that would drop it, and it should be found by
  reading rather than by a bug report. *)

(* The object that owns the leaf named by a dotted path, and the leaf itself.
  False for a path that does not resolve, which is what makes an unknown
  command a refusal rather than a silent no-op somewhere later. *)
function ResolvePath(const aRoot: TObject; const aPath: string;
                     out aOwner: TObject; out aInfo: PPropInfo): boolean;
var
   rest, head: string;
   dot: integer;
begin
   Result := False;
   aOwner := aRoot;
   aInfo  := nil;
   rest   := aPath;

   while rest <> '' do
      begin
      dot := Pos('.', rest);
      if dot = 0 then
         begin
         aInfo  := GetPropInfo(aOwner, AnsiString(rest));
         Result := aInfo <> nil;
         Exit;
         end;

      head := Copy(rest, 1, dot - 1);
      rest := Copy(rest, dot + 1, MaxInt);
      aInfo := GetPropInfo(aOwner, AnsiString(head));
      if (aInfo = nil) or (aInfo^.PropType^.Kind <> tkClass) then
         begin
         Exit;
         end;
      aOwner := GetObjectProp(aOwner, aInfo);
      if aOwner = nil then
         begin
         Exit;
         end;
      end;
end;

procedure TR4WSettings.ClampToDeclaredRanges;

   procedure Walk(const aObj: TObject);
   var
      props: PPropList;
      count, i, v: integer;
      info: PPropInfo;
      child: TObject;
   begin
      count := GetPropList(aObj.ClassInfo, props);
      if count = 0 then
         begin
         Exit;
         end;
      try
         for i := 0 to count - 1 do
            begin
            info := props^[i];
            if info^.PropType^.Kind = tkClass then
               begin
               child := GetObjectProp(aObj, info);
               if child <> nil then
                  begin
                  Walk(child);
                  end;
               end
            else if info^.PropType^.Kind = tkInteger then
               begin
               v := GetOrdProp(aObj, info);
               with GetTypeData(info^.PropType)^ do
                  begin
                  (* A plain Integer property carries the full 32-bit range,
                    so this cannot fire for one -- no list of "which settings
                    are bounded" is needed or wanted. *)
                  if v < MinValue then
                     begin
                     SetOrdProp(aObj, info, MinValue);
                     end
                  else if v > MaxValue then
                     begin
                     SetOrdProp(aObj, info, MaxValue);
                     end;
                  end;
               end;
            end;
      finally
         FreeMem(props);
      end;
   end;

begin
   Walk(Self);
end;

procedure TR4WSettings.Changed(const aPath: string);
begin
   if Assigned(FOnChanged) then
      begin
      FOnChanged(aPath);
      end;
end;

procedure TR4WSettings.BuildCommandMap;

   (* Give one property the legacy command name it actually answers to, and
     REMOVE the name the derivation invented for it.  Leaving both would put a
     command TR4W has never had -- 'BANDS WARC ENABLED' -- into CommandNames,
     where the Preferences list and the multi-op peer sync would both offer
     it.

     THIS LIST IS PART OF THE IMPORTER, NOT PART OF THE SETTINGS.  That
     distinction decides how long it is allowed to get.  The PROPERTIES define
     the settings; these names exist so that a config file written years ago
     still reads, and so a peer running an older build is still understood.
     TR4W's command vocabulary is historically FLAT -- 'NO POLL DURING PTT'
     puts the subject last -- while a property path necessarily puts the group
     first, so a steady trickle of these is expected as the flat names meet
     the grouped model.  It is not evidence the derivation rule is wrong; it
     is the legacy compatibility layer, and it goes when the legacy formats
     stop being read. *)
   (* A SECOND NAME FOR A PATH THAT KEEPS THE FIRST.

     Alias REPLACES: it deletes every existing name for the path before
     installing the new one, which is right when the derived name is wrong.
     This is for the other case -- two names TR4W has always accepted for
     one setting, both of which must keep working. MY QTH and MY STATE were
     two rows in the config array whose crAddress was the same global; a
     config file, and a multi-op peer, may use either. *)
   procedure AlsoKnownAs(const aCommand, aPath: string);
   begin
      FCommands.Values[AnsiString(aCommand)] := AnsiString(aPath);
   end;

   procedure Alias(const aCommand, aPath: string);
   var
      i: integer;
   begin
      for i := FCommands.Count - 1 downto 0 do
         begin
         if string(FCommands.ValueFromIndex[i]) = aPath then
            begin
            FCommands.Delete(i);
            end;
         end;
      FCommands.Values[AnsiString(aCommand)] := AnsiString(aPath);
   end;

   procedure Walk(const aObj: TObject; const aPrefix: string);
   var
      props: PPropList;
      count: integer;
      i: integer;
      info: PPropInfo;
      child: TObject;
      path: string;
   begin
      count := GetPropList(aObj.ClassInfo, props);
      if count = 0 then
         begin
         Exit;
         end;
      try
         for i := 0 to count - 1 do
            begin
            info := props^[i];
            path := aPrefix + string(info^.Name);

            if info^.PropType^.Kind = tkClass then
               begin
               child := GetObjectProp(aObj, info);
               if child <> nil then
                  begin
                  (* THE GROUP LEARNS ITS PATH HERE, from the property name
                    that reaches it, so 'BandMap' is declared once -- as the
                    published property -- and a rename carries the change
                    notification with it automatically. *)
                  if child is TSettingsGroup then
                     begin
                     TSettingsGroup(child).BindTo(Self, path);
                     end;
                  Walk(child, path + '.');
                  end;
               end
            else
               begin
               // dupError on the list turns two properties claiming one legacy
               // name into a startup failure rather than a silent shadowing.
               FCommands.Values[AnsiString(CommandNameOf(path))] := AnsiString(path);
               end;
            end;
      finally
         FreeMem(props);
      end;
   end;

begin
   FCommands.Clear;
   Walk(Self, '');

   (* THE EXCEPTIONS, where a legacy command name does not derive from the
     property path.  Keep this short -- a long list means the rule above is
     wrong, not that the settings are irregular.

     THE BAND CLASS COMMANDS LEAD WITH THE DISCRIMINATOR: 'WARC BAND ENABLE',
     not 'BAND ENABLE WARC'.  No property path can produce that and still keep
     the three in one group, because the derivation puts the GROUP first and
     these names put the band class first.

     The alternative was three one-property groups -- Warc.BandEnable,
     Vhf.BandEnable, Hf.BandEnable -- which derive with no exception at all.
     That was rejected because 'Warc' is a prefix, not an area: the settings
     store already groups these as operating.bands.hf / .warc / .vhf, so
     splitting them into three objects would disagree with the one grouping
     this program has already committed to. *)
   (* MY STATE derives exactly. MY QTH is the older spelling of the same
     setting and is ADDED, not substituted. *)
   AlsoKnownAs('MY QTH', 'My.State');
   (* MY POWER is what ARRL DX sends (2026-11-27), kept where MY POWER CLASS,
     the derived name and the ALL JA's, already is. ADDED, as MY QTH is. *)
   AlsoKnownAs('MY POWER', 'My.PowerClass');

   (* ALL FIVE WSJT-X NAMES, for the one reason given on TWsjtxSettings:
     the command spelling has a hyphen in it and a Pascal identifier
     cannot. The derivation produces WSJTX ...; the program has always
     accepted WSJT-X ..., so the derived spelling is REPLACED rather than
     kept alongside -- a name TR4W never had would be offered in
     Preferences and claimed in a multi-op peer message. *)
   Alias('WSJT-X ENABLED',               'Wsjtx.Enabled');
   Alias('WSJT-X RADIO CONTROL ENABLED', 'Wsjtx.RadioControlEnabled');
   Alias('WSJT-X SEND HIGHLIGHTS',       'Wsjtx.SendHighlights');
   Alias('WSJT-X BROADCAST PORT',        'Wsjtx.BroadcastPort');
   Alias('WSJT-X MULTICAST GROUP',       'Wsjtx.MulticastGroup');
   Alias('ENABLE N1MM LOG LISTENER',     'Wsjtx.N1mmListenerEnabled');
   Alias('N1MM LISTEN ADDRESS',          'Wsjtx.N1mmListenAddress');

   (* The main-window appearance flags. Flat names, every one. *)
   Alias('NO BORDER',        'MainWindow.NoBorder');
   Alias('NO CAPTION',       'MainWindow.NoCaption');
   Alias('NO COLUMN HEADER', 'MainWindow.NoColumnHeader');
   Alias('SHOW GRIDLINES',   'MainWindow.ShowGridlines');
   Alias('SHOW CONTEST TIME LEFT', 'MainWindow.ShowContestTimeLeft');

   (* The multi-op network's four, none of which name the network. *)
   Alias('ALLOW AUTO UPDATE',          'Network.AllowAutoUpdate');
   Alias('MULTI MULTS ONLY',           'Network.MultiMultsOnly');
   Alias('SHOW TYPED CALLSIGN',        'Network.ShowTypedCallsign');
   Alias('NET STATUS UPDATE INTERVAL', 'Network.StatusUpdateInterval');

   (* CTY is what an operator calls the country file; the group is named
     for the thing rather than for the file extension. *)
   Alias('CTY UPDATE CHECK ON STARTUP', 'Country.UpdateCheckOnStartup');

   (* The log's own display of the frequency. The command puts the group
     in the middle -- SHOW FREQUENCY IN LOG -- which no path can do. *)
   Alias('SHOW FREQUENCY IN LOG', 'Log.ShowFrequency');

   (* All nine operating names. See TOperatingSettings for why they are
     one group with nine aliases rather than nine groups with none. *)
   Alias('ASK FOR FREQUENCIES',   'Operating.AskForFrequencies');
   Alias('AUTO TIME INCREMENT',   'Operating.AutoTimeIncrement');
   Alias('BEEP ENABLE',           'Operating.BeepEnable');
   Alias('HAND LOG MODE',         'Operating.HandLogMode');
   Alias('IE SWITCH',             'Operating.IeSwitch');
   Alias('INCREMENT TIME ENABLE', 'Operating.IncrementTimeEnable');
   Alias('SHIFT KEY ENABLE',      'Operating.ShiftKeyEnable');
   Alias('TUNE ALT-D ENABLE',     'Operating.TuneAltDEnable');
   Alias('WAKE UP TIME OUT',      'Operating.WakeUpTimeOut');
   Alias('AUTO QSO NUMBER DECREMENT', 'Operating.AutoQsoNumberDecrement');
   Alias('CUSTOM USER STRING',        'Operating.CustomUserString');
   Alias('FREQUENCY MEMORY ENABLE',   'Operating.FrequencyMemoryEnable');
   Alias('LOG SUB TITLE',             'Operating.LogSubTitle');

   (* The CW group's four new names. LEADING ZERO CHARACTER and the two
     key characters say nothing about CW; INCLUDE F-KEY NUMBER says
     nothing about anything. *)
   Alias('LEADING ZERO CHARACTER', 'Cw.LeadingZeroCharacter');
   Alias('INCLUDE F-KEY NUMBER',   'Cw.IncludeFKeyNumber');
   Alias('QUESTION MARK CHAR',     'Cw.QuestionMarkChar');
   Alias('SLASH MARK CHAR',        'Cw.SlashMarkChar');

   Alias('INTERCOM FILE ENABLE',       'Network.IntercomFileEnable');
   Alias('NAME FLAG ENABLE',           'Scp.NameFlagEnable');
   Alias('CONNECTION AT STARTUP',      'Cluster.ConnectionAtStartup');
   Alias('BROADCAST ALL PACKET DATA',  'Cluster.BroadcastAllPacketData');
   Alias('RADIUS OF EARTH',            'GridMap.RadiusOfEarth');
   (* Moved out of the contest group 2026-09-12; the command never named
     the call window and still does not. *)
   Alias('CALLSIGN UPDATE ENABLE',     'CallWindow.CallsignUpdateEnable');
   (* Moved into the contest group 2026-09-12; the command has never
     named the contest. *)
   Alias('HAMSCORE ENABLE',            'Contest.HamscoreEnable');
   (* The credentials. HAMSCORE USERNAME and PASSWORD derive exactly from
     Hamscore.Username and Hamscore.Password; SERVER PASSWORD derives from
     Server.Password. All three are listed here only because they are the
     ones a reader will come looking for -- none actually needs an alias. *)

   (* The contest's four. Every one puts the subject first and the
     contest nowhere, which is what a flat vocabulary does. *)
   Alias('CONTACTS PER PAGE',   'Contest.ContactsPerPage');
   Alias('MINITOUR DURATION',   'Contest.MinitourDuration');
   Alias('LITERAL DOMESTIC QTH', 'Contest.LiteralDomesticQth');
   Alias('CUSTOM INITIAL EXCHANGE STRING',
         'Contest.CustomInitialExchangeString');
   (* The command runs the two words together; the property cannot. *)
   Alias('MISSINGCALLSIGNS FILE ENABLE',
         'Dvk.MissingCallsignsFileEnable');

   Alias('HF BAND ENABLE',   'Bands.HfEnabled');
   Alias('VHF BAND ENABLE',  'Bands.VhfEnabled');
   Alias('WARC BAND ENABLE', 'Bands.WarcEnabled');

   (* The group goes LAST in this one -- NO POLL DURING PTT -- which no
     property path can produce.  The other four PTT settings derive exactly. *)
   Alias('NO POLL DURING PTT', 'Ptt.NoPollDuring');

   (* SWAP PADDLES, subject last again.  The setting belongs with the paddle;
     the command name puts the verb first. *)
   Alias('SWAP PADDLES', 'Paddle.Swap');

   (* CW IS THE LARGEST HISTORICALLY-FLAT FAMILY, and four of its five need an
     alias, which is more than a trickle and worth explaining rather than
     waving at.

     These names were coined before any grouping existed, so most carry no CW
     prefix at all (TUNE WITH DITS) and one buries it in the middle (KEYPAD CW
     MEMORIES, ALL CW MESSAGES CHAINABLE). No property path produces either
     shape: the derivation puts the group first, once.

     THIS IS NOT EVIDENCE THE RULE IS WRONG. The alternative is a property
     named AllCwMessagesChainable inside a group called Cw, which derives to
     CW ALL CW MESSAGES CHAINABLE -- a name nobody has ever typed -- or five
     one-property groups, which is the shape rejected for the band classes
     above. The names are the legacy; the model is not obliged to be shaped
     like them. *)
   Alias('ALL CW MESSAGES CHAINABLE',      'Cw.AllMessagesChainable');
   Alias('AUTO SEND CHARACTER COUNT',      'Cw.AutoSendCharacterCount');
   Alias('DIT DAH RATIO',                  'Cw.DitDahRatio');
   Alias('KEYPAD CW MEMORIES',             'Cw.KeypadMemories');
   Alias('LEADING ZEROS',                  'Cw.LeadingZeros');

   (* The QSL message's own interval; the derived name would put MESSAGE in
     front of a command an operator has typed for years. *)
   (* THE TWO COUNTRY-LIST OVERLAYS. No property path produces either: the
     derivation splits at a capital and these names run a digit and a letter
     together. *)
   Alias('R150S MODE', 'Contest.R150SMode');
   Alias('RFOBL MODE', 'Contest.RfoblMode');
   Alias('AUTO QSL INTERVAL', 'Message.AutoQslInterval');
   Alias('RATE DISPLAY', 'MainWindow.RateDisplay');
   Alias('HOUR DISPLAY', 'MainWindow.HourDisplay');
   Alias('USER INFO SHOWN', 'MainWindow.UserInfoShown');
   Alias('DUPE CHECK SOUND', 'Operating.DupeCheckSound');
   Alias('DEBUG LOG LEVEL', 'Log.DebugLevel');
   Alias('POSSIBLE CALL MODE', 'Scp.PossibleCallMode');
   Alias('EXTERNAL LOGGER', 'ExternalLogger.LoggerType');
   Alias('BAND',                       'Contest.Band');
   Alias('CONTEST',                    'Contest.ContestToken');
   Alias('INITIAL EXCHANGE CURSOR POS','Contest.InitialExchangeCursorPos');
   (* Issue 391. NEVER 'INITIAL EXCHANGE', which is retired (see the
     property). *)
   Alias('INITIAL EXCHANGE SOURCE',    'Contest.InitialExchangeSource');
   Alias('MODE',                      'Contest.Mode');
   Alias('MY CONTINENT',               'Contest.MyContinent');
   Alias('QSL MODE',                   'Contest.QslMode');
   Alias('SINGLE BAND SCORE',          'Contest.SingleBandScore');
   Alias('CW ENABLE',            'Cw.Enable');
   Alias('CW TONE',              'Cw.Tone');
   Alias('FARNSWORTH ENABLE',    'Cw.FarnsworthEnable');
   Alias('FARNSWORTH SPEED',     'Cw.FarnsworthSpeed');
   Alias('WEIGHT',               'Cw.Weight');
   Alias('CODE SPEED',           'Cw.CodeSpeed');
   Alias('STEREO PIN HIGH',      'Cw.StereoPinHigh');
   Alias('ALERT COLOR',          'MainWindow.AlertColor');
   Alias('MULT REPORT MINIMUM BANDS', 'Contest.MultReportMinimumBands');
   Alias('CATEGORY-ASSISTED',    'Contest.CategoryAssisted');
   Alias('CATEGORY-BAND',        'Contest.CategoryBand');
   Alias('CATEGORY-MODE',        'Contest.CategoryMode');
   Alias('CATEGORY-OPERATOR',    'Contest.CategoryOperator');
   Alias('CATEGORY-POWER',       'Contest.CategoryPower');
   Alias('CATEGORY-TRANSMITTER', 'Contest.CategoryTransmitter');
   Alias('CATEGORY-OVERLAY',     'Contest.CategoryOverlay');
   Alias('CATEGORY-STATION',     'Contest.CategoryStation');
   Alias('ROTATOR PORT',               'Rotator.Port');
   Alias('ROTATOR TYPE', 'Rotator.RotatorType');
   (* A CONTEST RULE THE STATION SETS, not one FCONTEST assigns -- nothing
     anywhere writes it per contest -- so it is station-scoped and joins
     Operating rather than the contest-scoped Contest group. *)
   Alias('TEN MINUTE RULE', 'Operating.TenMinuteRule');
   Alias('DISTANCE MODE', 'Log.DistanceMode');
   Alias('REMAINING MULT DISPLAY MODE', 'RemainingMults.DisplayMode');
   Alias('SEND COMPLETE FOUR LETTER CALL', 'Cw.SendCompleteFourLetterCall');
   Alias('TUNE WITH DITS',                 'Cw.TuneWithDits');

   (* AN ALPHABET LIMIT, not a naming accident: no identifier yields '&'. *)
   (* THE PLURAL NOUN, where every sibling names the thing and then the
     attribute. POSSIBLE CALL ENABLE would be the derived spelling and is
     not what any config file says. *)
   (* No DVK in the command at all. *)
   Alias('USE RECORDED SIGNS', 'Dvk.UseRecordedSigns');

   Alias('POSSIBLE CALLS', 'PossibleCall.Enable');

   (* THE WHOLE SO2R GROUP -- see TSo2rSettings for why every one of them
     needs a line here and why that is not evidence the rule is wrong. *)
   (* LOG WITH SINGLE ENTER and LOG FREQUENCY ENABLE are NOT here -- both
     derive, because both happen to lead with the group's own word. *)
   Alias('CONFIRM EDIT CHANGES',        'Log.ConfirmEditChanges');
   Alias('CHECK LOG FILE SIZE',         'Log.CheckFileSize');
   Alias('UPDATE RESTART FILE ENABLE',  'Log.UpdateRestartFile');
   Alias('COLUMN AUTOSIZE',             'Log.ColumnAutoSize');

   (* THE MAIN WINDOW FONT. FONT SIZE derives; the other two are flat
     names with the noun last. *)
   Alias('BOLD FONT', 'Font.Bold');
   Alias('MAIN FONT', 'Font.Face');

   (* STATIONS CALLSIGNS MASK and QZB RANDOM OFFSET ENABLE are NOT here --
     both derive exactly from their group and property names. *)
   Alias('COMPLETE CALLSIGN MASK',        'CallWindow.CompleteCallsignMask');
   Alias('MAIN CALLSIGN',                 'My.MainCallsign');
   Alias('SHOW DOMESTIC MULTIPLIER NAME', 'RemainingMults.ShowDomesticName');
   Alias('REVERSE INITIAL EX',            'InitialExchange.Reverse');

   Alias('ALWAYS CALL BLIND CQ',           'Cq.AlwaysCallBlind');
   Alias('AUTO CALL TERMINATE',            'Cq.AutoCallTerminate');
   Alias('AUTO RETURN TO CQ MODE',         'Cq.AutoReturnToMode');
   Alias('ESCAPE EXITS SEARCH AND POUNCE', 'Cq.EscapeExitsSearchAndPounce');
   Alias('AUTO-CQ DELAY TIME',             'Cq.AutoDelay');

   (* A HYPHEN, which no identifier yields. *)
   Alias('ALT-D BUFFER ENABLE', 'AltD.BufferEnable');
   Alias('ALT-D CQ ENABLE',     'AltD.CqEnable');

   (* CALL WINDOW SHOW ALL SPOTS is NOT here -- it derives. *)
   Alias('LEAVE CURSOR IN CALL WINDOW',  'CallWindow.LeaveCursor');
   Alias('SEND PARTIAL CALL ONLY',       'CallWindow.PartialCallOnly');
   Alias('SPACE BAR DUPE CHECK ENABLE',  'CallWindow.SpaceBarDupeCheck');
   (* Issue 180: the name NY4I's issue uses, not CALL WINDOW ENFORCE VALID
     CALLSIGN. *)
   Alias('ENFORCE VALID CALLSIGN',       'CallWindow.EnforceValidCallsign');

   Alias('TWO RADIO MODE',           'So2r.TwoRadioMode');
   Alias('QSY INACTIVE RADIO',       'So2r.QsyInactiveRadio');
   Alias('SKIP ACTIVE BAND',         'So2r.SkipActiveBand');
   Alias('SWAP PACKET SPOT RADIOS',  'So2r.SwapPacketSpotRadios');
   Alias('SWAP RADIO RELAY SENSE',   'So2r.SwapRelaySense');
   Alias('IN BAND LOCKOUT',          'So2r.InBandLockout');
   Alias('WAIT FOR STRENGTH',        'So2r.WaitForStrength');

   Alias('AUTO S&P ENABLE',             'AutoSap.Enable');
   Alias('AUTO S&P ENABLE SENSITIVITY', 'AutoSap.Sensitivity');

   (* THE CONTEST'S RULES.  Twelve of the twenty-one derive on their own --
     every member of Qso, Mult and Qtc, plus AUTO DUPE ENABLE CQ -- and
     these nine do not, because TR4W's contest vocabulary is flat where a
     property path is grouped.  See the header above TQsoSettings. *)
   Alias('AUTO DUPE ENABLE S AND P', 'AutoDupe.EnableSAndP');

   Alias('COUNT DOMESTIC COUNTRIES', 'Contest.CountDomesticCountries');
   Alias('DIGITAL MODE ENABLE',      'Contest.DigitalModeEnable');
   Alias('DOMESTIC FILENAME',        'Contest.DomesticFilename');
   Alias('INITIAL EXCHANGE FILENAME', 'Contest.InitialExchangeFilename');
   Alias('USE CALL HISTORY FILE',    'Contest.UseCallHistoryFile');
   Alias('CALL HISTORY FILENAME',    'Contest.CallHistoryFilename');
   (* THE FOLDER A BACKUP IS COPIED TO, and its former name. BACKUP LOG FILE
     NAME named a FILE; a value arriving under it is converted to the folder
     that file was in (see RegisterCommandValueSpelling below), so a .cfg, the
     legacy commands bucket, tr4wconvert and an older peer all still land.
     Alias first: it removes the derived LOG BACKUP DESTINATION. *)
   Alias('BACKUP DESTINATION',        'Log.BackupDestination');
   AlsoKnownAs('BACKUP LOG FILE NAME', 'Log.BackupDestination');
   (* THE DIGITAL PROGRAM, and its former name (issue 460 stage 5,
     2026-12-13).  MMTTY ENGINE was the MMTTY executable's path; it is now
     the program of whichever engine DIGITAL ENGINE selects, and a .cfg, the
     legacy bucket, tr4wconvert and an older peer naming MMTTY ENGINE still
     land on it.  The VALUE means the same thing (a path), so no spelling
     conversion is needed.  The primary name stays the derived DIGITAL
     PROGRAM PATH. *)
   AlsoKnownAs('MMTTY ENGINE',         'Digital.ProgramPath');
   (* THE ENGINE CHOICE keeps its command name though the property is
     SelectedEngine (renamed 2026-12-13 so the file restores it after
     FldigiHost and FldigiPort; see TDigitalSettings).  Alias removes the
     derived DIGITAL SELECTED ENGINE. *)
   Alias('DIGITAL ENGINE',           'Digital.SelectedEngine');
   Alias('EXCHANGE MEMORY ENABLE',   'Contest.ExchangeMemoryEnable');
   Alias('MULTIPLE BANDS',           'Contest.MultipleBands');
   Alias('MULTIPLE MODES',           'Contest.MultipleModes');
   Alias('SPRINT QSY RULE',          'Contest.SprintQsyRule');
   (* THE logstuff STATION SETTINGS. Sixteen of the twenty-five need a line
     here, and every one of them for a shape the derivation cannot make:
     the subject in the middle (AUTO DISPLAY DUPE QSO), the group second
     (BACKUP LOG FREQUENCY), a digit welded to the word before it (QUICK
     QSL KEY 1, BEEP EVERY 10 QSOS), a product name spelled as one word
     (PSTROTATOR), or a group that exists for scope rather than for
     naming (CONTEST). The other nine derive with no line at all. *)
   Alias('SHORT INTEGERS',        'Cw.ShortIntegers');
   Alias('START SENDING NOW KEY', 'Cw.StartSendingNowKey');

   Alias('RANDOM CQ MODE', 'Cq.RandomMode');

   Alias('INSERT MODE', 'CallWindow.InsertMode');

   Alias('LOOK FOR RST SENT',   'Log.LookForRstSent');
   Alias('BACKUP LOG FREQUENCY','Log.BackupFrequency');
   Alias('BEEP EVERY 10 QSOS',  'Log.BeepEvery10Qsos');
   Alias('NO LOG',              'Log.Disabled');

   Alias('PSTROTATOR IP ADDRESS', 'Rotator.IpAddress');
   Alias('PSTROTATOR UDP PORT',   'Rotator.UdpPort');

   Alias('AUTO DISPLAY DUPE QSO', 'DupeSheet.AutoDisplayQso');

   Alias('DE ENABLE',       'Message.DeEnable');
   Alias('QUICK QSL KEY 1', 'Message.QuickQslKey1');
   Alias('QUICK QSL KEY 2', 'Message.QuickQslKey2');

   Alias('QSO NUMBER BY BAND',         'Contest.QsoNumberByBand');
   Alias('INITIAL EXCHANGE OVERWRITE', 'Contest.InitialExchangeOverwrite');
   (* THE CUT NUMBERS. A digit cannot follow a space in a Pascal identifier,
     so 'SHORT 0' cannot derive from any property name; 'CW SHORT0' is what
     the rule produces and is not a command TR4W has ever had. *)
   Alias('SHORT 0', 'Cw.Short0');
   Alias('SHORT 1', 'Cw.Short1');
   Alias('SHORT 2', 'Cw.Short2');
   Alias('SHORT 9', 'Cw.Short9');

   (* THE MESSAGE TEMPLATES -- THIRTY NAMES FOR SEVENTEEN SETTINGS, and the
     longest block in this list by some way. It is worth saying why that is
     not the derivation rule failing.

     THE MODE IS IN THE MIDDLE OF EVERY ONE OF THEM: CQ *CW* EXCHANGE, QSL
     *SSB* MESSAGE, REPEAT S&P *CW* EXCHANGE. The derivation puts the group
     first and once, so no arrangement of properties and groups produces that
     shape -- and six of the names contain an ampersand, which no identifier
     yields at all. The alternative is seventeen one-property groups named
     after fragments of a sentence, which is the shape already rejected for
     the band classes.

     AND EIGHT OF THEM CARRY A SECOND, OLDER NAME. TR4W has always taken the
     mode-less spelling as meaning the CW one -- they were two CFGCA rows
     sharing a crAddress -- so a .cfg written years ago, or a multi-op peer
     running an older build, still says CQ EXCHANGE. AlsoKnownAs adds; Alias
     replaces. *)
   Alias('CALL OK NOW CW MESSAGE',      'Messages.CallOkNowCw');
   AlsoKnownAs('CALL OK NOW MESSAGE',   'Messages.CallOkNowCw');
   Alias('CALL OK NOW SSB MESSAGE',     'Messages.CallOkNowSsb');

   Alias('CQ CW EXCHANGE',              'Messages.CqExchangeCw');
   AlsoKnownAs('CQ EXCHANGE',           'Messages.CqExchangeCw');
   Alias('CQ CW EXCHANGE NAME KNOWN',   'Messages.CqExchangeCwNameKnown');
   AlsoKnownAs('CQ EXCHANGE NAME KNOWN', 'Messages.CqExchangeCwNameKnown');
   Alias('CQ SSB EXCHANGE',             'Messages.CqExchangeSsb');
   Alias('CQ SSB EXCHANGE NAME KNOWN',  'Messages.CqExchangeSsbNameKnown');

   Alias('QSL CW MESSAGE',              'Messages.QslCw');
   AlsoKnownAs('QSL MESSAGE',           'Messages.QslCw');
   Alias('QSL SSB MESSAGE',             'Messages.QslSsb');

   Alias('QSO BEFORE CW MESSAGE',       'Messages.QsoBeforeCw');
   AlsoKnownAs('QSO BEFORE MESSAGE',    'Messages.QsoBeforeCw');
   Alias('QSO BEFORE SSB MESSAGE',      'Messages.QsoBeforeSsb');

   (* THREE NAMES, ONE SETTING. These were three CFGCA rows whose crAddress
     was the same global, and QUICK QSL CW MESSAGE1 has no space before the
     digit while QUICK QSL MESSAGE 1 does. Both spellings are real. *)
   Alias('QUICK QSL CW MESSAGE',        'Messages.QuickQslCw1');
   AlsoKnownAs('QUICK QSL CW MESSAGE1', 'Messages.QuickQslCw1');
   AlsoKnownAs('QUICK QSL MESSAGE 1',   'Messages.QuickQslCw1');
   Alias('QUICK QSL MESSAGE 2',         'Messages.QuickQslCw2');
   Alias('QUICK QSL SSB MESSAGE',       'Messages.QuickQslSsb');

   Alias('REPEAT S&P CW EXCHANGE',      'Messages.RepeatSpExchangeCw');
   AlsoKnownAs('REPEAT S&P EXCHANGE',   'Messages.RepeatSpExchangeCw');
   Alias('REPEAT S&P SSB EXCHANGE',     'Messages.RepeatSpExchangeSsb');

   Alias('S&P CW EXCHANGE',             'Messages.SpExchangeCw');
   AlsoKnownAs('S&P EXCHANGE',          'Messages.SpExchangeCw');
   Alias('S&P SSB EXCHANGE',            'Messages.SpExchangeSsb');

   (* THE DIGITAL SET (issue 464): the mode word is DIG, as in CQ DIG MEMORY
     F1 and the Alt-P window's rows (uAltP builds these names with 'DIG'). *)
   Alias('CALL OK NOW DIG MESSAGE',     'Messages.CallOkNowDigital');
   Alias('CQ DIG EXCHANGE',             'Messages.CqExchangeDigital');
   Alias('CQ DIG EXCHANGE NAME KNOWN',  'Messages.CqExchangeDigitalNameKnown');
   Alias('QSL DIG MESSAGE',             'Messages.QslDigital');
   Alias('QSO BEFORE DIG MESSAGE',      'Messages.QsoBeforeDigital');
   Alias('QUICK QSL DIG MESSAGE',       'Messages.QuickQslDigital');
   Alias('REPEAT S&P DIG EXCHANGE',     'Messages.RepeatSpExchangeDigital');
   Alias('S&P DIG EXCHANGE',            'Messages.SpExchangeDigital');
end;

function TR4WSettings.PathForCommand(const aCommand: string): string;
begin
   Result := string(FCommands.Values[AnsiString(Trim(aCommand))]);
end;

function TR4WSettings.OwnsCommand(const aCommand: string): boolean;
begin
   Result := PathForCommand(aCommand) <> '';
end;

function TR4WSettings.CommandNames: TStringList;
var
   i: integer;
begin
   Result := TStringList.Create;
   for i := 0 to FCommands.Count - 1 do
      begin
      Result.Add(FCommands.Names[i]);
      end;
end;

function TR4WSettings.CommandIsContestScoped(const aCommand: string): boolean;
var
   path: string;
   owner: TObject;
   info: PPropInfo;
begin
   Result := False;
   path := PathForCommand(aCommand);
   if path = '' then
      begin
      Exit;
      end;
   if not ResolvePath(Self, path, owner, info) then
      begin
      Exit;
      end;

   (* The OWNER is the group -- ResolvePath walks down to the object that
     actually publishes the property, which is what carries the marker. *)
   Result := (owner is TSettingsGroup) and TSettingsGroup(owner).IsContestScoped;
end;

function TR4WSettings.CommandIsStationOnly(const aCommand: string): boolean;
var
   path: string;
   owner: TObject;
   info: PPropInfo;
begin
   (* The same resolution as CommandIsContestScoped, and deliberately the same
     shape: the marker is carried by the GROUP, so the question is answered by
     walking down to the object that publishes the property. *)
   Result := False;
   path := PathForCommand(aCommand);
   if path = '' then
      begin
      Exit;
      end;
   if not ResolvePath(Self, path, owner, info) then
      begin
      Exit;
      end;

   Result := (owner is TSettingsGroup) and TSettingsGroup(owner).IsStationOnly;
end;

function TR4WSettings.StationFactOfCommand(const aCommand: string;
                                          out aFact: TStationFact): boolean;
var
   path: string;
   fact: TStationFact;
begin
   Result := False;
   aFact := Low(TStationFact);
   path := PathForCommand(aCommand);
   if path = '' then
      begin
      Exit;
      end;
   for fact := Low(TStationFact) to High(TStationFact) do
      begin
      if UnicodeSameText(path, 'My.' + STATION_FACT_PROPERTY[fact]) then
         begin
         aFact := fact;
         Result := True;
         Exit;
         end;
      end;
end;

function TR4WSettings.CommandIsContestOverridable(const aCommand: string): boolean;
var
   fact: TStationFact;
begin
   Result := StationFactOfCommand(aCommand, fact);
end;

function TR4WSettings.TryOverrideForContest(const aCommand, aValue: string): boolean;
var
   fact: TStationFact;
   n: integer;
   code: integer;
   value: string;
begin
   Result := False;
   if not StationFactOfCommand(aCommand, fact) then
      begin
      Exit;
      end;

   (* THE STATION'S PROPERTY'S OWN RULES, so a value the station could not
     hold is not one the contest can hold either: its registered check, and
     for the one integer fact its subrange. A string fact is taken as given,
     untrimmed, exactly as AssignByCommand's string arm takes it. *)
   if not ValueIsAcceptable('My.' + STATION_FACT_PROPERTY[fact], Trim(aValue)) then
      begin
      Exit;
      end;

   value := aValue;
   if fact = sfItuZone then
      begin
      Val(Trim(aValue), n, code);
      if (code <> 0) or
         (n < Low(TMyItuZone)) or
         (n > High(TMyItuZone)) then
         begin
         Exit;
         end;
      value := IntToStr(n);
      end;

   FMy.SetContestOverride(fact, value);
   Result := True;
end;

function TR4WSettings.TryGetContestOverride(const aCommand: string;
                                            out aValue: string): boolean;
var
   fact: TStationFact;
begin
   aValue := '';
   Result := StationFactOfCommand(aCommand, fact) and
             FMy.HasContestOverride(fact);
   if Result then
      begin
      aValue := FMy.ContestOverride(fact);
      end;
end;

function TR4WSettings.ContestScopedPath(const aCommand: string): string;
var
   path: string;
   owner: TObject;
   info: PPropInfo;
begin
   Result := '';
   path := PathForCommand(aCommand);
   if path = '' then
      begin
      Exit;
      end;
   if not ResolvePath(Self, path, owner, info) then
      begin
      Exit;
      end;
   if (owner is TSettingsGroup) and TSettingsGroup(owner).IsContestScoped then
      begin
      Result := path;
      end;
end;

function TR4WSettings.CommandIsStated(const aCommand: string): boolean;
var
   path: string;
begin
   path := ContestScopedPath(aCommand);
   Result := (path <> '') and PathIsStated(path);
end;

function TR4WSettings.PathIsStated(const aPath: string): boolean;
begin
   (* EXPLICIT AT THE CROSSING: a property path is a Pascal identifier
     chain, ASCII by construction, and the list holds AnsiStrings. *)
   Result := FStated.IndexOf(AnsiString(aPath)) >= 0;
end;

procedure TR4WSettings.SetCommandStated(const aCommand: string; aStated: boolean);
var
   path: string;
   i: integer;
begin
   path := ContestScopedPath(aCommand);
   if path = '' then
      begin
      Exit;
      end;

   if aStated then
      begin
      FStated.Add(AnsiString(path));
      end
   else
      begin
      i := FStated.IndexOf(AnsiString(path));
      if i >= 0 then
         begin
         FStated.Delete(i);
         end;
      end;
end;

function TR4WSettings.TrySetByCommand(const aCommand, aValue: string): boolean;
begin
   Result := AssignByCommand(aCommand, aValue);
   if Result then
      begin
      SetCommandStated(aCommand, True);
      end;
end;

function TR4WSettings.TrySetUnstated(const aCommand, aValue: string): boolean;
begin
   Result := AssignByCommand(aCommand, aValue);
   if Result then
      begin
      (* THE VALUE NOW IN FORCE IS NOT A STATEMENT, so any earlier one no
        longer describes it. ApplyStoredCommands never reaches here for a
        stated setting -- it skips those -- so this only ever confirms. *)
      SetCommandStated(aCommand, False);
      end;
end;

function TR4WSettings.AssignByCommand(const aCommand, aValue: string): boolean;
var
   path: string;
   owner: TObject;
   info: PPropInfo;
   n: integer;
   code: integer;
   text: string;
   realValue: double;
begin
   Result := False;
   path := PathForCommand(aCommand);
   if path = '' then
      begin
      Exit;
      end;
   if not ResolvePath(Self, path, owner, info) then
      begin
      Exit;
      end;

   (* A FORMER SPELLING BECOMES THE CURRENT ONE FIRST, so the vocabulary,
     the check and the property all see what is stored from now on. See
     RegisterSettingValueSpelling. *)
   text := CurrentSpellingOf(path, CommandSpellingOf(aCommand, Trim(aValue)));

   (* ASKED BEFORE ANY ARM ASSIGNS, so a refusal leaves the property exactly
     as it was. See RegisterSettingValueCheck. *)
   if not ValueIsAcceptable(path, text) then
      begin
      Exit;
      end;

   (* A VALUE THIS CANNOT READ LEAVES THE PROPERTY ALONE, on every arm.  That
     is the rule the old parser had -- CheckCommand exits without assigning --
     and it matters more here than it did there, because the one-time import
     gets no second chance to ask. *)
   case info^.PropType^.Kind of
      tkInteger:
         begin
         Val(text, n, code);
         if code <> 0 then
            begin
            Exit;
            end;

         (* THE RANGE COMES FROM THE PROPERTY'S OWN TYPE, which is what
           replaced crMin and crMax.  A plain Integer property carries the
           full 32-bit range here, so this costs nothing where no bound was
           declared -- and a subrange property is guarded without this code
           knowing which setting it is looking at.

           REFUSED, NOT CLAMPED.  CheckCommand rejected an out-of-range value
           and left the setting alone, and a one-time import gets no second
           chance to ask: silently substituting a nearby number would put a
           value in the store the operator never typed. *)
         with GetTypeData(info^.PropType)^ do
            begin
            if (n < MinValue) or (n > MaxValue) then
               begin
               Exit;
               end;
            end;

         SetOrdProp(owner, info, n);
         Result := True;
         end;

      tkBool:
         begin
         (* EXACTLY WHAT CheckCommand ACCEPTED. Its ctBoolean arm is
           `if not (CustomCMD[1] in ['T','F']) then Exit`, so a leading T or F
           decided it and every other word -- 'ON', 'YES', '1' -- was refused.
           Case is folded, which is safe: the value was written as TRUE or
           FALSE by CFGCommandValueAsString. *)
         if text = '' then
            begin
            Exit;
            end;
         if UpCase(text[1]) = 'T' then
            begin
            SetOrdProp(owner, info, 1);
            end
         else if UpCase(text[1]) = 'F' then
            begin
            SetOrdProp(owner, info, 0);
            end
         else
            begin
            Exit;
            end;
         Result := True;
         end;

      tkChar, tkWChar, tkUChar:
         begin
         (* EXACTLY WHAT CheckCommand TOOK: its ctChar arm is a single
           statement, `PAnsiChar(crAddress)^ := CustomCMD[1]` -- the first
           character, with no validation of any kind. So an empty value is
           the only thing refused here, and it is refused rather than
           read past the end of the string as the old arm would.

           NOT TRIMMED, unlike every other arm. A key is one character and
           a space is a legal one; trimming would turn a configured space
           bar into a refusal.

           EXCEPT WHERE A REGISTERED CHECK OWNS THE VOCABULARY. That check
           has already been asked, with the TRIMMED text, and has accepted
           it -- so if the text is empty, empty is a value this setting
           declared legal, and it means #0, "no character". COMPUTER ID is
           the case: D7's editor could clear it, and #0 is what makes
           MainUnit ask for one before the network window opens. Every
           setting without a check keeps refusing empty, exactly as before;
           and a blank that is NOT empty (' ') cannot slip past a check that
           accepted '' as the letter ' '. *)
         if (text = '') and HasValueCheck(path) then
            begin
            SetOrdProp(owner, info, 0);
            Result := True;
            Exit;
            end;
         if aValue = '' then
            begin
            Exit;
            end;
         SetOrdProp(owner, info, Ord(aValue[1]));
         Result := True;
         end;

      (* A REAL. The old ctReal arm did exactly this -- Val, and refuse
        the line if it does not parse -- and its RANGE check is a
        registered value check now, because a double has no subrange to
        carry one. See RegisterSettingValueCheck. *)
      tkFloat:
         begin
            Val(text, realValue, code);
            if code <> 0 then
               begin
               Exit;
               end;
            SetFloatProp(owner, info, realValue);
            Result := True;
         end;

      tkEnumeration:
         begin
         (* THE REGISTERED VOCABULARY FIRST, BY POSITION. A config file says
           QSO POINTS where the enum member is Points, so GetEnumValue would
           answer -1 for a value the program has always accepted. Falling
           through to it still serves an enum whose members ARE spelled the
           way the file spells them. *)
         n := IndexOfRegisteredValue(path, text);
         if n < 0 then
            begin
            n := GetEnumValue(info^.PropType, AnsiString(text));
            end;
         if n < 0 then
            begin
            Exit;
            end;
         SetOrdProp(owner, info, n);
         Result := True;
         end;

      tkString, tkLString, tkAString, tkUString, tkWString:
         begin
         (* THE TEXT AS GIVEN, untrimmed, as this arm always took it --
           unless a registered spelling REPLACED it, when the current
           spelling is what is stored.

           SetUnicodeStrProp, NOT SetStrProp(AnsiString(..)) (issue 302):
           the AnsiString hop is lossless only while DefaultSystemCodePage
           is UTF-8, so a name outside the ANSI code page depended on how
           the program was started. The Unicode accessor converts only
           for a property that is not a UnicodeString, as the stream
           hooks already do. *)
         if text <> Trim(aValue) then
            begin
            SetUnicodeStrProp(owner, info, text);
            end
         else
            begin
            SetUnicodeStrProp(owner, info, aValue);
            end;
         Result := True;
         end;
   end;
end;

function TR4WSettings.TryGetByCommand(const aCommand: string;
                                      out aValue: string): boolean;
var
   path: string;
   owner: TObject;
   info: PPropInfo;
   spellings: TArray<string>;
   n: integer;
   pointFormat: TFormatSettings;
begin
   Result := False;
   aValue := '';
   path := PathForCommand(aCommand);
   if path = '' then
      begin
      Exit;
      end;
   if not ResolvePath(Self, path, owner, info) then
      begin
      Exit;
      end;

   case info^.PropType^.Kind of
      tkInteger:
         begin
         aValue := string(IntToStr(GetOrdProp(owner, info)));
         Result := True;
         end;

      (* A REAL -- issue 295. This arm was missing, so RADIUS OF EARTH and
        WEIGHT answered False: Preferences showed a blank box for a value the
        settings file held, and every other reader (a peer, the log's
        captured configuration) skipped them.

        THE SPELLING THE SETTER READS BACK, whatever the locale. The setter
        parses with Val, which takes '.' and nothing else, so the decimal
        separator is fixed here rather than taken from the operator's
        Windows settings: a comma-decimal locale would otherwise render
        "6371,5" and the next save would refuse its own value. FloatToStr's
        general format writes no thousands separator and drops a zero
        fraction ("6371", not "6371.0"). *)
      tkFloat:
         begin
         pointFormat := DefaultFormatSettings;
         pointFormat.DecimalSeparator := '.';
         aValue := string(FloatToStr(GetFloatProp(owner, info), pointFormat));
         Result := True;
         end;

      tkBool:
         begin
         // The spelling BA uses, so a rendered value is one CheckCommand and
         // a peer both still read.
         if GetOrdProp(owner, info) <> 0 then
            begin
            aValue := 'TRUE';
            end
         else
            begin
            aValue := 'FALSE';
            end;
         Result := True;
         end;
      tkChar, tkWChar, tkUChar:
         begin
         (* #0 IS "NO CHARACTER" AND READS AS '' -- the value that sets it
           back, and what the settings file carries. A one-character string
           holding a NUL would reach a config line, the log's captured
           configuration and the network as a control byte. *)
         if GetOrdProp(owner, info) = 0 then
            begin
            aValue := '';
            Result := True;
            Exit;
            end;
         aValue := Char(GetOrdProp(owner, info));
         Result := True;
         end;

      tkEnumeration:
         begin
         (* RENDERED FROM THE VOCABULARY, for the reason the setter reads from
           it: GetEnumName would write `Points` into a config file, which no
           TR4W has ever accepted back. *)
         spellings := RegisteredValuesFor(path);
         n := GetOrdProp(owner, info);
         if (spellings <> nil) and (n >= 0) and (n <= High(spellings)) then
            begin
            aValue := spellings[n];
            end
         else
            begin
            aValue := string(GetEnumName(info^.PropType, n));
            end;
         Result := True;
         end;
      tkString, tkLString, tkAString, tkUString, tkWString:
         begin
         (* GetUnicodeStrProp -- the reading half of AssignByCommand's
           SetUnicodeStrProp (issue 302); no AnsiString hop. *)
         aValue := GetUnicodeStrProp(owner, info);
         Result := True;
         end;
   end;
end;

class function TSettingsGroup.IsContestScoped: boolean;
begin
   Result := False;
end;

class function TSettingsGroup.IsStationOnly: boolean;
begin
   Result := False;
end;

class function TDisplaySettings.IsStationOnly: boolean;
begin
   (* StartupUILanguage has already chosen the catalogue by the time any .cfg
     is read, so a contest could not change the language even if it were
     allowed to -- it could only poison the station's stored value. *)
   Result := True;
end;

class function TBandSettings.IsContestScoped: boolean;
begin
   (* FCONTEST assigns all three the moment a contest loads. *)
   Result := True;
end;

(* DROP A CONTEST-SCOPED GROUP ON THE WAY OUT.

  fpjsonrtti raises this after building each property's JSON and takes the
  value back by reference; ObjectToJSON then skips a nil, so freeing it and
  nilling it removes the property cleanly rather than writing an empty
  object. Verified against fpjsonrtti.pp -- StreamProperty calls the event
  last, and ObjectToJSON guards with `If (PD<>Nil)`.

  THE GROUP IS STILL PUBLISHED, and must be: the RTTI walk that derives
  command names reads published properties, so un-publishing it would
  remove HF BAND ENABLE from the vocabulary as well as from the file. What
  changes is where the VALUE lives, not whether the command exists. *)
(* THE TYPE NAME IS THE MARK. See TSecretText. *)
function IsSecretProperty(const aInfo: PPropInfo): boolean;
begin
   Result := (aInfo <> nil) and
             UnicodeSameText(string(aInfo^.PropType^.Name), 'TSecretText');
end;

function IsCaseSensitiveProperty(const aInfo: PPropInfo): boolean;
begin
   Result := (aInfo <> nil) and
             (IsSecretProperty(aInfo) or
              UnicodeSameText(string(aInfo^.PropType^.Name),
                              'TCaseSensitiveText'));
end;

(* Resolve a command to its property so the two questions below can be asked
  of a NAME, which is what every caller actually holds. *)
function TR4WSettings.PropertyForCommand(const aCommand: string): PPropInfo;
var
   path: string;
   owner: TObject;
begin
   Result := nil;
   path := PathForCommand(aCommand);
   if path = '' then
      begin
      Exit;
      end;
   if not ResolvePath(Self, path, owner, Result) then
      begin
      Result := nil;
      end;
end;

function TR4WSettings.AllowedValuesForCommand(const aCommand: string): TArray<string>;
const
   (* A DROP-DOWN, NOT AN ESSAY. The allow-lists this replaces were four to
     fifteen values; a bound of 64 is well clear of them and still refuses to
     build a list for a range like 0..65535, which is a text box. *)
   MAX_OFFERED = 64;
var
   info: PPropInfo;
   lo, hi, i: integer;
begin
   (* A REGISTERED VOCABULARY WINS. It is the only thing that can describe a
     list that is not a range, and where one exists the subrange below would
     be a wider, wronger answer. *)
   Result := RegisteredValuesFor(PathForCommand(aCommand));
   if Result <> nil then
      begin
      Exit;
      end;

   info := PropertyForCommand(aCommand);
   if (info = nil) or (info^.PropType^.Kind <> tkInteger) then
      begin
      Exit;
      end;

   with GetTypeData(info^.PropType)^ do
      begin
      lo := MinValue;
      hi := MaxValue;
      end;

   if (hi <= lo) or (hi - lo + 1 > MAX_OFFERED) then
      begin
      Exit;
      end;

   SetLength(Result, hi - lo + 1);
   for i := lo to hi do
      begin
      Result[i - lo] := IntToStr(i);
      end;
end;

function TR4WSettings.CommandIsSecret(const aCommand: string): boolean;
begin
   Result := IsSecretProperty(PropertyForCommand(aCommand));
end;

function TR4WSettings.ValueForLog(const aCommand, aValue: string): string;
begin
   if CommandIsSecret(aCommand) then
      begin
      Result := '(secret, ' + IntToStr(Length(aValue)) + ' characters)';
      end
   else
      begin
      Result := aValue;
      end;
end;

function TR4WSettings.CommandIsBoolean(const aCommand: string): boolean;
var
   info: PPropInfo;
begin
   info := PropertyForCommand(aCommand);
   Result := (info <> nil) and (info^.PropType^.Kind = tkBool);
end;

function TR4WSettings.CommandIsInteger(const aCommand: string): boolean;
var
   info: PPropInfo;
begin
   info := PropertyForCommand(aCommand);
   (* tkInteger COVERS THE SUBRANGES TOO -- TBandMapItemHeight is an integer
     type, and its bounds are a separate question that
     AllowedValuesForCommand answers. An enumeration is NOT an integer here:
     it renders as a drop-down, which is the branch before this one. *)
   Result := (info <> nil) and (info^.PropType^.Kind in [tkInteger, tkInt64, tkQWord]);
end;

function TR4WSettings.CommandIsCaseSensitive(const aCommand: string): boolean;
begin
   Result := IsCaseSensitiveProperty(PropertyForCommand(aCommand));
end;

(*
  THE NAME A SECRET IS FILED UNDER, and it must not move.

  The group knows its own path and the property knows its name, so the two
  together give 'Hamscore.Password' -- the same string the reader will build,
  and the same one an operator sees in Credential Manager. A name derived any
  other way would risk differing between the save and the load, which on
  Windows means the password is written to one entry and looked for in
  another.
*)
function SecretNameFor(const aObject: TObject;
                       const aInfo: PPropInfo): string;
begin
   if aObject is TSettingsGroup then
      begin
      Result := TSettingsGroup(aObject).Path + '.' + string(aInfo^.Name);
      end
   else
      begin
      Result := string(aInfo^.Name);
      end;
end;

procedure TR4WSettings.SkipContestScoped(aSender: TObject; aObject: TObject;
                                         aInfo: PPropInfo; var aResult: TJSONData);
var
   child: TObject;
begin
   if (aResult = nil) or (aInfo^.PropType^.Kind <> tkClass) then
      begin
      Exit;
      end;

   child := GetObjectProp(aObject, aInfo);
   if (child is TSettingsGroup) and TSettingsGroup(child).IsContestScoped then
      begin
      FreeAndNil(aResult);
      end;
end;

procedure TR4WSettings.StreamPropertyHook(aSender: TObject; aObject: TObject;
                                          aInfo: PPropInfo; var aResult: TJSONData);
begin
   SkipContestScoped(aSender, aObject, aInfo, aResult);
   (* THE STATION HAS NO PARK, so the file says nothing about one (issue 512;
     see TMySettings.Park). *)
   if (aObject is TMySettings) and
      UnicodeSameText(string(aInfo^.Name), STATION_FACT_PROPERTY[sfPark]) then
      begin
      FreeAndNil(aResult);
      end;
   WriteUnsetCharAsEmpty(aObject, aInfo, aResult);
   WriteUnstatedDerivationAsEmpty(aObject, aInfo, aResult);
end;

(*
  A DERIVED ZONE OR COUNTRY IS NOT WRITTEN (NY4I, 2026-11-15, decision F).

  FCONTEST derives My.Zone and My.Country from the callsign through
  DeriveZone / DeriveCountry, which leave ZoneWasSet / CountryWasSet alone.
  But the FILE did not know the difference: the derived value was streamed,
  and the next load assigned it through the setter -- which latches the flag.
  From then on the derivation declined to override it: a zone derived once
  was the operator's zone forever.

  So an unstated one is written as "", which loads as "" and latches nothing.
  A stated one is written as it is. Mutated in place, as WriteUnsetCharAsEmpty
  does -- see ToJSON for why the value is never REPLACED inside the hook.
*)
procedure TR4WSettings.WriteUnstatedDerivationAsEmpty(aObject: TObject; aInfo: PPropInfo;
                                                      aResult: TJSONData);
var
   name: string;
begin
   if (aResult = nil) or (not (aResult is TJSONString)) or
      (not (aObject is TMySettings)) then
      begin
      Exit;
      end;
   name := string(aInfo^.Name);
   if UnicodeSameText(name, 'Zone') and (not TMySettings(aObject).ZoneWasSet) then
      begin
      aResult.AsString := '';
      end
   else if UnicodeSameText(name, 'Country') and (not TMySettings(aObject).CountryWasSet) then
      begin
      aResult.AsString := '';
      end;
end;

(*
  #0 IS "NO CHARACTER", AND THE FILE SAYS SO WITH "".

  fpjsonrtti streams a char property as a one-character string, so #0 --
  COMPUTER ID's "not chosen yet", which MainUnit relies on to prompt before
  the network window opens -- went into a hand-editable file as "\u0000": a
  NUL control character, meaningless to anyone reading it.

  IT READ BACK ONLY BY ACCIDENT. The de-streamer's char arm assigns nothing
  for an empty string, and "\u0000" arrives as one, so the property kept
  whatever it already held. On a fresh object that is the constructor's #0;
  on an object that had been loaded before it is the OLD LETTER, so a file
  saying "no id" left a stale one in force. ReadEmptyCharAsUnset makes the
  empty string mean #0 on purpose.

  MUTATED IN PLACE, NOT REPLACED. The result is a TJSONString the streamer
  has just built for this property and owns nothing else; setting its text
  is not the value-replacement ToJSON's secrets note warns against.
*)
procedure TR4WSettings.WriteUnsetCharAsEmpty(aObject: TObject; aInfo: PPropInfo;
                                             aResult: TJSONData);
begin
   if (aResult = nil) or (not (aResult is TJSONString)) then
      begin
      Exit;
      end;
   if not (aInfo^.PropType^.Kind in [tkChar, tkWChar, tkUChar]) then
      begin
      Exit;
      end;
   if GetOrdProp(aObject, aInfo) = 0 then
      begin
      aResult.AsString := '';
      end;
end;

(* The reader's half. "" -- and the "\u0000" every earlier build wrote --
  both mean #0, assigned deliberately rather than left to chance. Any other
  string is the de-streamer's own business: its first character, as before. *)
procedure TR4WSettings.ReadEmptyCharAsUnset(aSender: TObject; aObject: TObject;
                                            aInfo: PPropInfo; aValue: TJSONData;
                                            var aHandled: boolean);
begin
   aHandled := False;
   if not (aInfo^.PropType^.Kind in [tkChar, tkWChar, tkUChar]) then
      begin
      Exit;
      end;
   if (aValue = nil) or (aValue.JSONType <> jtString) then
      begin
      Exit;
      end;
   if (aValue.AsString = '') or (aValue.AsString = #0) then
      begin
      SetOrdProp(aObject, aInfo, 0);
      aHandled := True;
      end;
end;

function TR4WSettings.ToJSON: TJSONObject;
var
   streamer: TJSONStreamer;
begin
   streamer := TJSONStreamer.Create(nil);
   try
      (* NO @ -- this tree compiles in Delphi mode (forced by Indy), where a
        method is assigned to an event by name. The address-of form is the
        objfpc spelling and is a syntax error here. *)
      streamer.OnStreamProperty := StreamPropertyHook;
      // Stream nested settings and keep preset slots as a JSON array.
      streamer.Options := streamer.Options + SETTINGS_JSON_STREAM_OPTIONS;
      Result := streamer.ObjectToJSON(Self);
   finally
      streamer.Free;
   end;

   (* AND THE SECRETS ARE PROTECTED IN THE FINISHED DOCUMENT.

     NOT IN THE STREAMER'S HOOK, and the first version tried exactly that.
     Replacing a string property's value from inside OnStreamProperty
     produced a document whose own AsJSON recursed until the stack gave out
     -- both values were computed correctly and the hook ran to completion,
     so the fault surfaced nowhere near its cause. Adding a WriteLn made it
     disappear, which is the signature of a lifetime or aliasing problem
     rather than a logic one.

     It is not worth winning that fight. The document is plain data once it
     exists, and editing it is something anyone can read and a test can
     pin -- which is also why the load side has always done its work
     afterwards rather than during (see ClampToDeclaredRanges). *)
   (* THE STATION'S VALUE WHERE THE CONTEST HOLDS THE PROPERTY -- see
     KeepStationValue. Before the secrets pass; a secret is never kept. *)
   WriteKeptStationValues(Result);
   ProtectSecretsInDocument(Result);
end;

(*
  A SECRET THE OPERATOR NEVER SET IS NOT TAKEN TO THE VAULT AT ALL (issue
  392). On a Linux account with no keyring the first save of a true first
  start stopped the program for good, storing Server.Password -- which held
  only its built-in 'TR4WSERVER'. The rule, per secret:

    empty or the built-in value, and no entry of ours can exist
        -> no vault call, no reference. The next load leaves the property
           at its built-in value, which is what it was.
    empty, and an entry may exist (a reference was loaded, or this object
    stored it)
        -> StoreSecret(name, ''), exactly as before: the entry is removed,
           or KEPT with its reference when this session could not read it.
    anything else -- including the built-in value over an existing entry
        -> stored, as before. Putting the built-in value over the old entry
           is what keeps a password changed BACK to the default from coming
           back as the old one at the next start (the read-failed case would
           otherwise keep the old entry and its reference).
*)
function TR4WSettings.SecretNeedsNoVault(const aPath, aValue: string): boolean;
var
   defaultIndex: integer;
   isDefault: boolean;
begin
   if FSecretsInVault.IndexOf(AnsiString(aPath)) >= 0 then
      begin
      Result := False;
      Exit;
      end;
   defaultIndex := FSecretDefaults.IndexOfName(AnsiString(aPath));
   isDefault := (defaultIndex >= 0) and
                (aValue = string(FSecretDefaults.ValueFromIndex[defaultIndex]));
   Result := (aValue = '') or isDefault;
end;

(* Every secret's value on the object as the constructor left it. The same
  path spelling ProtectSecretsInDocument and UnprotectSecretsAfterLoad build:
  the published property names, dot-separated. *)
procedure TR4WSettings.CaptureSecretDefaults;

   procedure Walk(const aObj: TObject; const aPrefix: string);
   var
      props: PPropList;
      count, i: integer;
      info: PPropInfo;
      child: TObject;
      path: string;
   begin
      count := GetPropList(aObj.ClassInfo, props);
      if count = 0 then
         begin
         Exit;
         end;
      try
         for i := 0 to count - 1 do
            begin
            info := props^[i];
            path := aPrefix + string(info^.Name);
            if info^.PropType^.Kind = tkClass then
               begin
               child := GetObjectProp(aObj, info);
               if child <> nil then
                  begin
                  Walk(child, path + '.');
                  end;
               end
            else if IsSecretProperty(info) then
               begin
               FSecretDefaults.Add(AnsiString(path + '=' + GetUnicodeStrProp(aObj, info)));
               end;
            end;
      finally
         FreeMem(props);
      end;
   end;

begin
   Walk(Self, '');
end;

(*
  PUT EVERY SECRET IN THE VAULT AND LEAVE A REFERENCE BEHIND.

  THE VALUE MEMBER IS REMOVED AND `<Name>Ref` IS ADDED, so the file carries
  the SETTING'S NAME and never the password:

      "Password"    gone
      "PasswordRef" "Hamscore.Password"

  A SEPARATE MEMBER RATHER THAN A TAG INSIDE THE VALUE. An earlier version
  wrote scheme:reference, and NY4I rejected the shape: it reads like web
  basic authentication, and it cannot be told apart from a password that
  happens to contain a colon. A member name has no such ambiguity.

  IF THE VAULT REFUSES, THE VALUE IS NOT WRITTEN. The password is not put
  anywhere weaker and not left in the file in the clear -- it is kept for the
  session and asked for again, and the keychain reports why. The REFERENCE
  is still written when an entry of ours was already there (see
  SecretNeedsNoVault): the load reads the vault only for a referenced
  secret, so dropping it would orphan the stored value for good -- after one
  Linux keyring timeout every later save of the session is refused.
*)
procedure TR4WSettings.ProtectSecretsInDocument(const aDoc: TJSONObject);

   procedure Walk(const aObj: TObject; const aNode: TJSONObject;
                  const aPrefix: string);
   var
      props: PPropList;
      count, i, idx: integer;
      info: PPropInfo;
      child: TObject;
      childNode: TJSONData;
      name: string;
      secretName: string;
      plainValue: string;
      vaultIndex: integer;
   begin
      if aNode = nil then
         begin
         Exit;
         end;
      count := GetPropList(aObj.ClassInfo, props);
      if count = 0 then
         begin
         Exit;
         end;
      try
         for i := 0 to count - 1 do
            begin
            info := props^[i];
            name := string(info^.Name);
            (* UTF8Encode, EXPLICITLY. A JSON member name is a UTF8String and
              a property name is a native string; a property name is ASCII,
              but saying so once beats an implicit conversion the ratchet has
              to forgive. *)
            idx := aNode.IndexOfName(UTF8Encode(name));
            if idx < 0 then
               begin
               Continue;
               end;

            if info^.PropType^.Kind = tkClass then
               begin
               child := GetObjectProp(aObj, info);
               childNode := aNode.Items[idx];
               if (child <> nil) and (childNode is TJSONObject) then
                  begin
                  Walk(child, TJSONObject(childNode), aPrefix + name + '.');
                  end;
               end
            else if IsSecretProperty(info) then
               begin
               secretName := aPrefix + name;
               plainValue := GetUnicodeStrProp(aObj, info);

               (* THE VALUE LEAVES THE DOCUMENT EITHER WAY. Whether the vault
                 took it or refused, the password does not go in the file. *)
               aNode.Delete(idx);

               (* NOTHING TO STORE AND NOTHING OF OURS TO REMOVE: the vault
                 is not asked. See the rule above SecretNeedsNoVault. *)
               if SecretNeedsNoVault(secretName, plainValue) then
                  begin
                  Continue;
                  end;

               if StoreSecret(secretName, plainValue) then
                  begin
                  FSecretsInVault.Add(AnsiString(secretName));
                  aNode.Add(UTF8Encode(name + KEYCHAIN_REF_SUFFIX),
                            UTF8Encode(secretName));
                  end
               else if (plainValue <> '') and
                       (FSecretsInVault.IndexOf(AnsiString(secretName)) >= 0) then
                  begin
                  (* REFUSED, OVER AN ENTRY OF OURS: keep pointing at it. The
                    next start reads the older stored value, as it did before
                    the load keyed on the reference -- the same rule as
                    uKeychainJSON.AddProtectedPassword's aKeepReference. *)
                  aNode.Add(UTF8Encode(name + KEYCHAIN_REF_SUFFIX),
                            UTF8Encode(secretName));
                  end
               else if plainValue = '' then
                  begin
                  (* REMOVED, or the removal was refused and reported. Either
                    way no reference is written, so the next load will not
                    look for it; this session stops asking too. *)
                  vaultIndex := FSecretsInVault.IndexOf(AnsiString(secretName));
                  if vaultIndex >= 0 then
                     begin
                     FSecretsInVault.Delete(vaultIndex);
                     end;
                  end;
               end;
            end;
      finally
         FreeMem(props);
      end;
   end;

begin
   Walk(Self, aDoc, '');
end;

function TR4WSettings.KeepablePath(const aCommand: string): string;
var
   path: string;
   owner: TObject;
   info: PPropInfo;
   fact: TStationFact;
begin
   Result := '';
   path := PathForCommand(aCommand);
   if path = '' then
      begin
      Exit;
      end;
   if not ResolvePath(Self, path, owner, info) then
      begin
      Exit;
      end;
   if (owner is TSettingsGroup) and TSettingsGroup(owner).IsContestScoped then
      begin
      Exit;
      end;
   if StationFactOfCommand(aCommand, fact) or IsSecretProperty(info) then
      begin
      Exit;
      end;
   Result := path;
end;

function TR4WSettings.StreamedMember(const aOwner: TObject; const aInfo: PPropInfo): TJSONData;
var
   streamer: TJSONStreamer;
   doc: TJSONObject;
   idx: integer;
begin
   Result := nil;
   streamer := TJSONStreamer.Create(nil);
   try
      streamer.OnStreamProperty := StreamPropertyHook;
      streamer.Options := streamer.Options + SETTINGS_JSON_STREAM_OPTIONS;
      doc := streamer.ObjectToJSON(aOwner);
   finally
      streamer.Free;
   end;
   try
      idx := doc.IndexOfName(UTF8Encode(string(aInfo^.Name)));
      if idx >= 0 then
         begin
         Result := doc.Items[idx].Clone;
         end;
   finally
      doc.Free;
   end;
end;

procedure TR4WSettings.KeepStationValue(const aCommand: string; aForced: boolean);
var
   path: string;
   owner: TObject;
   info: PPropInfo;
   value: TJSONData;
   forcedIdx: integer;
begin
   path := KeepablePath(aCommand);
   if path = '' then
      begin
      Exit;
      end;
   if FKept = nil then
      begin
      FKept := TJSONObject.Create;
      FKeptForced := TStringList.Create;
      FKeptForced.Sorted := True;
      FKeptForced.Duplicates := dupIgnore;
      FKeptForced.CaseSensitive := True;
      end;

   if FKept.IndexOfName(UTF8Encode(path)) >= 0 then
      begin
      (* ONCE PER PROPERTY: the first keep holds the station's value; a later
        one would keep the contest's. A STATEMENT over a forced entry makes it
        a statement, so a station edit then leaves the contest's value live. *)
      if not aForced then
         begin
         forcedIdx := FKeptForced.IndexOf(AnsiString(path));
         if forcedIdx >= 0 then
            begin
            FKeptForced.Delete(forcedIdx);
            end;
         end;
      Exit;
      end;

   if not ResolvePath(Self, path, owner, info) then
      begin
      Exit;
      end;
   value := StreamedMember(owner, info);
   if value = nil then
      begin
      Exit;
      end;
   FKept.Add(UTF8Encode(path), value);
   if aForced then
      begin
      FKeptForced.Add(AnsiString(path));
      end;
end;

function TR4WSettings.StationValueIsKept(const aCommand: string): boolean;
var
   path: string;
begin
   path := PathForCommand(aCommand);
   Result := (FKept <> nil) and (path <> '') and
             (FKept.IndexOfName(UTF8Encode(path)) >= 0);
end;

procedure TR4WSettings.ForgetKeptStationValue(const aCommand: string);
var
   path: string;
   idx: integer;
begin
   path := PathForCommand(aCommand);
   if (FKept = nil) or (path = '') then
      begin
      Exit;
      end;
   idx := FKept.IndexOfName(UTF8Encode(path));
   if idx >= 0 then
      begin
      FKept.Delete(idx);
      end;
   idx := FKeptForced.IndexOf(AnsiString(path));
   if idx >= 0 then
      begin
      FKeptForced.Delete(idx);
      end;
end;

function TR4WSettings.TrySetStationValue(const aCommand, aValue: string): boolean;
var
   path: string;
   scratch: TR4WSettings;
   owner: TObject;
   info: PPropInfo;
   value: TJSONData;
begin
   if not StationValueIsKept(aCommand) then
      begin
      Result := TrySetByCommand(aCommand, aValue);
      Exit;
      end;

   (* A SCRATCH OBJECT, so the value is parsed, checked and streamed by the
     same code as every other assignment while no setter of the live object
     runs: it has no OnChanged, so no effect fires. Preferences, and the
     station half of uRadioConfigApply.ApplyToContestHeldSetting; only for a
     kept setting. *)
   Result := False;
   path := PathForCommand(aCommand);
   scratch := TR4WSettings.Create;
   try
      if not scratch.AssignByCommand(aCommand, aValue) then
         begin
         Exit;
         end;
      if not ResolvePath(scratch, path, owner, info) then
         begin
         Exit;
         end;
      value := scratch.StreamedMember(owner, info);
   finally
      scratch.Free;
   end;
   if value = nil then
      begin
      Exit;
      end;

   FKept.Elements[UTF8Encode(path)] := value;
   Result := True;

   (* A FORCED VALUE FOLLOWS THE STATION'S EDIT: nothing about this contest
     chose it, and the operator has just said what it should be. *)
   if FKeptForced.IndexOf(AnsiString(path)) >= 0 then
      begin
      AssignByCommand(aCommand, aValue);
      end;
end;

function TR4WSettings.TryGetStationValue(const aCommand: string; out aValue: string): boolean;
var
   path: string;
   scratch: TR4WSettings;
   owner: TObject;
   info: PPropInfo;
   one: TJSONObject;
   destreamer: TJSONDeStreamer;
begin
   if not StationValueIsKept(aCommand) then
      begin
      Result := TryGetByCommand(aCommand, aValue);
      Exit;
      end;

   Result := False;
   aValue := '';
   path := PathForCommand(aCommand);
   scratch := TR4WSettings.Create;
   try
      if not ResolvePath(scratch, path, owner, info) then
         begin
         Exit;
         end;
      one := TJSONObject.Create;
      destreamer := TJSONDeStreamer.Create(nil);
      try
         one.Add(UTF8Encode(string(info^.Name)),
                 FKept.Elements[UTF8Encode(path)].Clone);
         destreamer.OnRestoreProperty := scratch.ReadEmptyCharAsUnset;
         destreamer.JSONToObject(one, owner);
      finally
         destreamer.Free;
         one.Free;
      end;
      Result := scratch.TryGetByCommand(aCommand, aValue);
   finally
      scratch.Free;
   end;
end;

procedure TR4WSettings.RevertKeptStationValues;
var
   i: integer;
   path, member: string;
   owner: TObject;
   info: PPropInfo;
   one: TJSONObject;
   destreamer: TJSONDeStreamer;
begin
   if FKept = nil then
      begin
      Exit;
      end;
   for i := FKept.Count - 1 downto 0 do
      begin
      path := UTF8Decode(FKept.Names[i]);
      if FKeptForced.IndexOf(AnsiString(path)) >= 0 then
         begin
         Continue;
         end;
      if ResolvePath(Self, path, owner, info) then
         begin
         (* THE DE-STREAMER, on a one-member document, into the group that
           owns the property: the same read the startup load makes, so the
           setter runs and the value is back exactly as the file would put
           it. *)
         member := string(info^.Name);
         one := TJSONObject.Create;
         destreamer := TJSONDeStreamer.Create(nil);
         try
            one.Add(UTF8Encode(member), FKept.Items[i].Clone);
            destreamer.OnRestoreProperty := ReadEmptyCharAsUnset;
            destreamer.JSONToObject(one, owner);
         finally
            destreamer.Free;
            one.Free;
         end;
         end;
      FKept.Delete(i);
      end;
end;

procedure TR4WSettings.WriteKeptStationValues(const aDoc: TJSONObject);
var
   i, idx: integer;
   path, rest, head: string;
   dot: integer;
   node: TJSONObject;
   found: boolean;
begin
   if FKept = nil then
      begin
      Exit;
      end;
   for i := 0 to FKept.Count - 1 do
      begin
      path := UTF8Decode(FKept.Names[i]);
      node := aDoc;
      rest := path;
      found := True;
      dot := Pos('.', rest);
      while dot > 0 do
         begin
         head := Copy(rest, 1, dot - 1);
         rest := Copy(rest, dot + 1, MaxInt);
         idx := node.IndexOfName(UTF8Encode(head));
         if (idx < 0) or (not (node.Items[idx] is TJSONObject)) then
            begin
            found := False;
            Break;
            end;
         node := TJSONObject(node.Items[idx]);
         dot := Pos('.', rest);
         end;
      if not found then
         begin
         Continue;
         end;
      idx := node.IndexOfName(UTF8Encode(rest));
      if idx < 0 then
         begin
         Continue;
         end;
      (* REPLACED WHERE IT STANDS -- fpjson's Elements writer frees the old
        value and keeps the member's position, so a kept value equal to the
        live one writes a byte-identical file. The document is plain data by
        now; see ToJSON for why this is not done inside the streamer. *)
      node.Elements[UTF8Encode(rest)] := FKept.Items[i].Clone;
      end;
end;

procedure TR4WSettings.FromJSON(const aObj: TJSONObject);
var
   destreamer: TJSONDeStreamer;
begin
   if aObj = nil then
      begin
      Exit;
      end;

   (* A LOAD OF THE STATION'S SECTION PUTS THE STATION'S VALUES ON THE
     PROPERTIES, so nothing kept describes anything any more (see
     KeepStationValue). Startup loads before any contest states anything. *)
   FreeAndNil(FKept);
   FreeAndNil(FKeptForced);

   destreamer := TJSONDeStreamer.Create(nil);
   try
      (* A property the object does not carry is LEFT ALONE.  That is the
        whole of the forward-compatibility story -- see the unit header.

        IT IS ALSO WHAT MAKES A <Name>Ref MEMBER HARMLESS HERE: no property
        is called that, so the de-streamer skips it and the load pass below
        reads it. *)
      destreamer.OnRestoreProperty := ReadEmptyCharAsUnset;
      destreamer.JSONToObject(aObj, Self);
   finally
      destreamer.Free;
   end;
   (* THE STREAMER DOES NOT KNOW ABOUT SUBRANGES -- it writes whatever ordinal
     the file carried.  This is the one place an untrusted value reaches a
     property without passing TrySetByCommand, so it is the one place the
     ranges have to be re-imposed. *)
   ClampToDeclaredRanges;
   (* AND THE SECRETS COME OUT OF THE VAULT, for the same reason the ranges
     are re-imposed here: the de-streamer assigned what the file carried, and
     for a secret the file carries nothing. *)
   UnprotectSecretsAfterLoad(aObj);
   CarryFormerBackupFileName(aObj);
   CarryFormerMmttyEngine(aObj);
   CarryFormerFrequencyPollRate(aObj);
   (* THE ONE-SHOT FIXUP FOR THE HAMSCORE URL (issue 250): after the load, so
     it sees what the file carried, including UrlDefaultMigrated. *)
   FHamscore.MigrateOldDefaultUrl;
   (* AND THE SAME FOR THE SCORE POSTING URL (issue 253). *)
   FScore.MigrateOldDefaultUrl;
end;

(* Operating.FrequencyPollRate, A MEMBER NO PROPERTY CARRIES ANY MORE. Taken
  only when present and numeric; an absent member leaves an earlier capture
  alone, so a later reload of a section this build wrote cannot erase it. *)
procedure TR4WSettings.CarryFormerFrequencyPollRate(const aObj: TJSONObject);
var
   groupIndex, oldIndex: integer;
   groupNode: TJSONObject;
begin
   groupIndex := aObj.IndexOfName(UTF8Encode('Operating'));
   if (groupIndex < 0) or (not (aObj.Items[groupIndex] is TJSONObject)) then
      begin
      Exit;
      end;
   groupNode := TJSONObject(aObj.Items[groupIndex]);
   oldIndex := groupNode.IndexOfName(UTF8Encode('FrequencyPollRate'));
   if oldIndex < 0 then
      begin
      Exit;
      end;
   if groupNode.Items[oldIndex].JSONType <> jtNumber then
      begin
      Exit;
      end;
   FFormerFrequencyPollRate := groupNode.Items[oldIndex].AsInteger;
end;

(* Log.BackupFileName, A MEMBER NO PROPERTY CARRIES ANY MORE, becomes
  Log.BackupDestination by its old command's own conversion -- the folder of
  the file it named, or '' for a bare name. Only when the file has no
  BackupDestination of its own: a file this build wrote is never converted
  twice, and the next save drops the old member, because SaveSettings writes
  the section from the object. *)
procedure TR4WSettings.CarryFormerBackupFileName(const aObj: TJSONObject);
var
   logIndex, oldIndex: integer;
   logNode: TJSONObject;
begin
   logIndex := aObj.IndexOfName(UTF8Encode('Log'));
   if (logIndex < 0) or (not (aObj.Items[logIndex] is TJSONObject)) then
      begin
      Exit;
      end;
   logNode := TJSONObject(aObj.Items[logIndex]);
   oldIndex := logNode.IndexOfName(UTF8Encode('BackupFileName'));
   if (oldIndex < 0) or (logNode.IndexOfName(UTF8Encode('BackupDestination')) >= 0) then
      begin
      Exit;
      end;
   if logNode.Items[oldIndex].JSONType <> jtString then
      begin
      Exit;
      end;
   AssignByCommand('BACKUP LOG FILE NAME', UTF8Decode(logNode.Items[oldIndex].AsString));
end;

(* Mmtty.Engine, A MEMBER NO PROPERTY CARRIES ANY MORE (issue 460 stage 5),
  becomes Digital.ProgramPath -- the same value, a path.  Only when the
  de-streamed ProgramPath is EMPTY, so a file carrying both keeps its new
  value, and only a string.  Nothing writes the old member back: the section
  is saved from the object, which has no Mmtty group. *)
procedure TR4WSettings.CarryFormerMmttyEngine(const aObj: TJSONObject);
var
   groupIndex, oldIndex: integer;
   groupNode: TJSONObject;
begin
   if FDigital.ProgramPath <> '' then
      begin
      Exit;
      end;
   groupIndex := aObj.IndexOfName(UTF8Encode('Mmtty'));
   if (groupIndex < 0) or (not (aObj.Items[groupIndex] is TJSONObject)) then
      begin
      Exit;
      end;
   groupNode := TJSONObject(aObj.Items[groupIndex]);
   oldIndex := groupNode.IndexOfName(UTF8Encode('Engine'));
   if oldIndex < 0 then
      begin
      Exit;
      end;
   if groupNode.Items[oldIndex].JSONType <> jtString then
      begin
      Exit;
      end;
   FDigital.ProgramPath := UTF8Decode(groupNode.Items[oldIndex].AsString);
end;

procedure TR4WSettings.UnprotectSecretsAfterLoad(const aObj: TJSONObject);

   (* The member of aNode called aName, or nil -- aNode may itself be nil: a
     group the file does not carry. *)
   function MemberOf(const aNode: TJSONObject; const aName: string): TJSONData;
   var
      idx: integer;
   begin
      Result := nil;
      if aNode = nil then
         begin
         Exit;
         end;
      idx := aNode.IndexOfName(UTF8Encode(aName));
      if idx >= 0 then
         begin
         Result := aNode.Items[idx];
         end;
   end;

   procedure Walk(const aObj: TObject; const aNode: TJSONObject;
                  const aPrefix: string);
   var
      props: PPropList;
      count, i: integer;
      info: PPropInfo;
      child: TObject;
      childNode: TJSONData;
      plainMember: TJSONData;
      path: string;
      plain: string;
   begin
      count := GetPropList(aObj.ClassInfo, props);
      if count = 0 then
         begin
         Exit;
         end;
      try
         for i := 0 to count - 1 do
            begin
            info := props^[i];
            path := aPrefix + string(info^.Name);

            if info^.PropType^.Kind = tkClass then
               begin
               child := GetObjectProp(aObj, info);
               if child <> nil then
                  begin
                  childNode := MemberOf(aNode, string(info^.Name));
                  if childNode is TJSONObject then
                     begin
                     Walk(child, TJSONObject(childNode), path + '.');
                     end
                  else
                     begin
                     Walk(child, nil, path + '.');
                     end;
                  end;
               end
            else if IsSecretProperty(info) then
               begin
               (*
                 THE FILE DECIDES WHICH CASE THIS IS (issue 392), not what
                 the property holds.

                 A NON-EMPTY <Name> MEMBER IS A PLAINTEXT PASSWORD from
                 before any of this. The de-streamer has assigned it and it
                 is left exactly as it is; the next save puts it in the
                 vault and removes it from the file. That is the whole of
                 the upgrade path, and it needs no flag day.

                 A <Name>Ref MEMBER MEANS THE VAULT HOLDS IT, and that is the
                 only case that asks the vault. It used to be asked whenever the
                 property was EMPTY, which went wrong both ways:
                   * a secret never stored was read at every start, and the
                     store's "holds no such secret" was logged as a warning
                     each time (seen on every Mac start);
                   * Server.Password is built holding 'TR4WSERVER', so it was
                     never empty and a stored server password was NEVER read
                     back -- and the next save wrote the default over it.

                 NEITHER MEMBER: nothing was stored, and the property keeps
                 the value it has -- the built-in one on a fresh object. The
                 vault is not asked.
               *)
               plainMember := MemberOf(aNode, string(info^.Name));
               if (plainMember <> nil) and (plainMember.JSONType = jtString) and
                  (plainMember.AsString <> '') then
                  begin
                  Continue;
                  end;
               if MemberOf(aNode, string(info^.Name) + KEYCHAIN_REF_SUFFIX) = nil then
                  begin
                  Continue;
                  end;

               (* AN ENTRY OF OURS MAY BE THERE from here on, whether or not
                 it reads: a save that holds nothing must still remove it. *)
               FSecretsInVault.Add(AnsiString(path));

               (* A REFUSAL LEAVES THE SETTING EMPTY, deliberately. The store
                 says what went wrong -- a revoked credential, a file from
                 another machine -- and an empty password asks the operator
                 for it again, where a half-read one would be sent to a
                 server. *)
               if FetchSecret(path, plain) then
                  begin
                  SetUnicodeStrProp(aObj, info, plain);
                  end
               else
                  begin
                  SetUnicodeStrProp(aObj, info, '');
                  end;
               end;
            end;
      finally
         FreeMem(props);
      end;
   end;

begin
   Walk(Self, aObj, '');
end;

procedure FlattenLegacyCommands(const aCommands: TJSONObject;
                                const aInto: TStrings);

   procedure Walk(const aNode: TJSONObject);
   var
      i: integer;
      child: TJSONValue;
   begin
      for i := 0 to aNode.Count - 1 do
         begin
         child := aNode.Items[i];
         if child is TJSONObject then
            begin
            (* A CATEGORY, or the one sub-category the store writes
              (commands/cw/ptt). Recursing rather than looking one level down
              means a category added later needs no edit here. *)
            Walk(TJSONObject(child));
            end
         else if child <> nil then
            begin
            (* AnsiString on both sides of the crossing, stated rather than
              implied: a command name and the text of a config value are ASCII
              and UTF-8 bytes the store already holds as such. *)
            aInto.Values[AnsiString(aNode.Names[i])] :=
               AnsiString(child.AsString);
            end;
         end;
   end;

begin
   if (aCommands = nil) or (aInto = nil) then
      begin
      Exit;
      end;
   Walk(aCommands);
end;

procedure TR4WSettings.ImportLegacyCommands(const aCommands: TJSONObject);
var
   names: TStringList;
   legacy: TStringList;
   i: integer;
   key: string;
   keyA: AnsiString;
   value: string;
begin
   if aCommands = nil then
      begin
      Exit;
      end;

   (* WALKS THIS OBJECT, NOT A LIST OF SETTINGS TO LOOK FOR.  A property added
     later is imported with no edit here, which is the whole reason the command
     name is derived rather than declared.

     THE LEGACY SECTION STORES EVERY VALUE AS TEXT whatever its type, because it
     is a rendering of config-file lines -- so TrySetByCommand's parsing is
     exactly what is wanted, including its refusals.

     A KEY THAT IS ABSENT, OR A VALUE THAT WILL NOT PARSE, LEAVES THE PROPERTY
     AT ITS DEFAULT.  Not an error: a station that never set a value has no key
     for it, and this import gets no second chance to ask about one it cannot
     read.

     A CONTEST-SCOPED COMMAND IS NOT IMPORTED. Its value belongs in the
     contest database and ToJSON excludes it from settings\tr4w.json, so
     putting it on the property here would move it out of the one place that
     still carries it. ApplyStoredCommands goes on applying those, unchanged.

     THE BUCKET IS FLATTENED FIRST -- see FlattenLegacyCommands. This used
     FindPath on the raw object, which answers nil for every command in a file
     written in the current nested shape, so the import silently did nothing
     on exactly the stations that needed it. *)
   legacy := TStringList.Create;
   names := CommandNames;
   try
      FlattenLegacyCommands(aCommands, legacy);
      for i := 0 to names.Count - 1 do
         begin
         key := names[i];
         (* EXPLICIT AT THE CROSSING. TStringList's names and values are
           AnsiString here and a command name is ASCII by definition, so
           nothing can be lost -- saying so beats an implicit narrowing the
           ratchet has to forgive. *)
         keyA := AnsiString(key);
         if legacy.IndexOfName(keyA) < 0 then
            begin
            Continue;
            end;
         if CommandIsContestScoped(key) then
            begin
            Continue;
            end;
         value := string(legacy.Values[keyA]);
         (* A DISPLAY MASK IS NOT A PASSWORD. Ctrl-J rendered ctPassword rows
           as a fixed run of asterisks, and an older build could write that
           back, so an existing bucket can hold the mask itself -- NY4I's did,
           for HAMSCORE PASSWORD. Importing it would set the operator's
           password to eight asterisks and produce an authentication failure
           that looks like a server problem. The vault keeps the real one;
           leaving the property empty asks for it once. *)
         if CommandIsSecret(key) and
            (Trim(value) = StringOfChar('*', 8)) then
            begin
            Continue;
            end;
         TrySetByCommand(key, value);
         end;
   finally
      names.Free;
      legacy.Free;
   end;
end;

(* FREED WITH THE UNIT, not left to a caller.  A settings object outlives every
  consumer by definition, so there is no natural owner to hand it to, and a leak
  report at exit is noise that a real leak then has to be found inside. *)
const
   (* THE SPELLINGS A CONFIG FILE USES FOR RateDisplayType, in ORDINAL ORDER
     -- position is the value. This is the table logwind carried, as `string`
     rather than PAnsiChar.

     Here rather than beside the type, and that is a language constraint
     rather than a choice: the interface's type section carries a forward
     `TR4WSettings = class`, and FPC requires a forward class to be completed
     in the SAME type block. Opening a const block partway through ends it. *)
   RATE_DISPLAY_SPELLINGS: array[RateDisplayType] of string =
      ('QSOS', 'QSO POINTS', 'BAND QSOS');
   HOUR_DISPLAY_SPELLINGS: array[HourDisplayType] of string =
      ('THIS HOUR', 'LAST SIXTY MINUTES', 'BAND CHANGES',
       'BAND CHANGES ON THIS COMPUTER');
   TEN_MINUTE_RULE_SPELLINGS: array[TenMinuteRuleType] of string =
      ('NONE', 'TIME OF FIRST QSO');
   BAND_MAP_SPLIT_MODE_SPELLINGS: array[BandMapSplitModeType] of string =
      ('BY CUTOFF FREQ', 'ALWAYS PHONE');
   DISTANCE_MODE_SPELLINGS: array[DistanceDisplayType] of string =
      ('NONE', 'MILES', 'KM');
   MAC_APPEARANCE_SPELLINGS: array[TMacAppearance] of string =
      ('SYSTEM', 'LIGHT', 'DARK');
   REMAINING_MULT_DISPLAY_SPELLINGS:
      array[RemainingMultDisplayModeType] of string =
      ('NONE', 'ERASE', 'HILIGHT');
   DUPE_CHECK_SOUND_SPELLINGS: array[DupeCheckSoundType] of string =
      ('NONE', 'DUPE BEEP', 'MULT FANFARE');
   (* Was tLogLevelsSA in VC. UPPERCASE, as its comment there said. *)
   LOG_LEVEL_SPELLINGS: array[tLogLevels] of string =
      ('NONE', 'FATAL', 'ERROR', 'WARN', 'INFO', 'DEBUG', 'TRACE');
   POSSIBLE_CALL_MODE_SPELLINGS: array[PossibleCallActionType] of string =
      ('ALL', 'NAMES', 'LOG ONLY');
   USER_INFO_SPELLINGS: array[UserInfoType] of string =
      ('NONE', 'NAME', 'QTH', 'CHECK SECTION', 'SECTION', 'OLD CALL',
       'FOC NUMBER', 'GRID', 'CQ ZONE', 'ITU ZONE', 'USER 1', 'USER 2',
       'USER 3', 'USER 4', 'USER 5', 'CUSTOM');

const
   (* The values of NETWORK HTTP TRANSPORT. The meaning of each is the registry's
     (the HTTP_TRANSPORT_ constants in uHttpTransport); this unit only names the
     vocabulary, and does not link the HTTP layer. generic FIRST: it is the
     default. *)
   HTTP_TRANSPORT_SPELLINGS: array[0..2] of string =
      ('generic', 'auto', 'platform');

function LogLevelSpelling(const aLevel: tLogLevels): string;
begin
   Result := LOG_LEVEL_SPELLINGS[aLevel];
end;

initialization
   (* BACKUP LOG FILE NAME's value was a FILE; the property it reaches is a
     FOLDER. Here because this unit owns both names (BuildCommandMap). *)
   RegisterCommandValueSpelling('BACKUP LOG FILE NAME', @FolderOfFormerBackupFileName);

   (* SERVER TAILCAT ADDRESS's length bound (issue 293). Here because this
     unit owns the property and the bound; a setter cannot refuse a value. *)
   RegisterSettingValueCheck('Server.TailcatAddress',
                             @TailcatAddressLengthIsAllowed);

   (* MINITOUR DURATION: 0 or 5..60 (issue 484, uMinitour). The type is 0..60
     and cannot say "not 1..4"; the list is the offer AND the refusal. *)
   RegisterSettingAllowedValues('Contest.MinitourDuration',
                                MinitourDurationValues);

   (* THE VOCABULARY OF EVERY ENUMERATED SETTING THIS UNIT OWNS.

     Here rather than in uCFG, unlike the two integer allow-lists: those read
     const arrays that unit still owns, and this table moved with its type. An
     initialization section runs before any configuration is read, so the
     spellings are in force for the first line of the first file. *)
   RegisterSettingAllowedValues('MainWindow.RateDisplay',
                                RATE_DISPLAY_SPELLINGS);
   RegisterSettingAllowedValues('MainWindow.HourDisplay',
                                HOUR_DISPLAY_SPELLINGS);
   RegisterSettingAllowedValues('Operating.TenMinuteRule',
                                TEN_MINUTE_RULE_SPELLINGS);
   RegisterSettingAllowedValues('BandMap.SplitMode',
                                BAND_MAP_SPLIT_MODE_SPELLINGS);
   RegisterSettingAllowedValues('Log.DistanceMode',
                                DISTANCE_MODE_SPELLINGS);
   RegisterSettingAllowedValues('Display.MacAppearance',
                                MAC_APPEARANCE_SPELLINGS);
   RegisterSettingAllowedValues('RemainingMults.DisplayMode',
                                REMAINING_MULT_DISPLAY_SPELLINGS);
   RegisterSettingAllowedValues('Operating.DupeCheckSound',
                                DUPE_CHECK_SOUND_SPELLINGS);
   RegisterSettingAllowedValues('Log.DebugLevel', LOG_LEVEL_SPELLINGS);
   RegisterSettingAllowedValues('Network.HttpTransport', HTTP_TRANSPORT_SPELLINGS);
   RegisterSettingAllowedValues('Digital.SelectedEngine', DIGITAL_ENGINE_SPELLINGS);
   RegisterSettingAllowedValues('Scp.PossibleCallMode',
                                POSSIBLE_CALL_MODE_SPELLINGS);
   RegisterSettingAllowedValues('MainWindow.UserInfoShown',
                                USER_INFO_SPELLINGS);
   RegisterSettingAllowedValues('Contest.CategoryAssisted',
                                tCategoryAssistedSA);
   RegisterSettingAllowedValues('Contest.CategoryBand',
                                tCategoryBandSA);
   RegisterSettingAllowedValues('Contest.CategoryMode',
                                tCategoryModeSA);
   RegisterSettingAllowedValues('Contest.CategoryOperator',
                                tCategoryOperatorSA);
   RegisterSettingAllowedValues('Contest.CategoryPower',
                                tCategoryPowerSA);
   RegisterSettingAllowedValues('Contest.CategoryTransmitter',
                                tCategoryTransmitterSA);

finalization
   FreeSettings;

end.
