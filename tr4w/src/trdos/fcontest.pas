{
 Copyright Larry Tyree, N6TR, 2011,2012,2013,2014,2015.

 This file is part of TR4W    (TRDOS)

 TR4W is free software: you can redistribute it and/or
 modify it under the terms of the GNU General Public License as
 published by the Free Software Foundation, either version 2 of the
 License, or (at your option) any later version.

 TR4W is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General
     Public License along with TR4W.  If not, see
 <http: www.gnu.org/licenses/>.
 }
unit FCONTEST;
{$I ..\tr4w.inc}

{ PLEASE NOTE!!  This file is included with the TR Logging Program as a
  reference document.  It is intended to show you the default values for
  the different contests supported by the program.

  Changing parameters in this file will have no effect on the operation
  of TR or POST.

  Most variable names are the same as their LOGCFG commands, but in
  some cases, they are slightly different. }

{$IMPORTEDDATA OFF}

interface

uses
  VC,
  TF,
  uAppPaths,      // ExistingDataFile / DownloadedDataFilePath -- where data lives
  utils_text,
  uCallSignRoutines,
  uRussiaOblasts,
  uCTYDAT,
  utils_file,
  PostUnit,
  LogDom,
  Tree,
  LogCW,
  LogWind,
  LogDupe,
  ZoneCont,
  (* TSessionDefaults -- ApplyContestSentState's parameter (M9a). *)
  uContestBase;

(* DOM_EXTENSION MOVED TO uDomFileKeys -- 2026-10-23, when LOGSTUFF's
  domestic-QTH refusal became its second user. *)
//  Help,
//  Country9;

var
  (* IS THE STATION IN THE OPEN QSO PARTY'S HOST STATE? -- M5b, 2026-10-02.

    Written once, by FoundContest's head, from the same FoundMyStateInDomFile
    answer that chooses the in-state or the out-of-state domestic file -- so
    the rule a party applies to a received exchange and the table that
    exchange was looked up in are one decision, not two. False for a contest
    that is not a state party. uContestFactory hands it to the contest as
    TStationContext.InHostState; nothing else reads it. *)
  StationInHostState: boolean = False;

(* THE STATE THE STATION SENDS IN THIS CONTEST -- design 7.11, M9a (2026-10-02).

  MY STATE, unless the contest's set-up stated what to send in its place: a
  contest that sends nothing there for a station outside its country (Canada
  Day and Winter, the Russian DX contests) or the grid instead (the Russian
  cups) -- TSessionDefaults.SentState.

  "MY STATE" HERE IS THE RESOLVED ONE -- design 7.12: the state the OPERATOR
  stated for this contest (New Contest, its .cfg, its log), else the
  station's. Two layers, deliberately not one: the operator's override says
  where the station IS for this contest, and the in-state test reads it too;
  the contest's SentState says what its RULES send, is never a statement, is
  never stored, and the in-state test must not see it (Canada Day's blank is
  not a location).

  EVERY READER OF THE SENT EXCHANGE ASKS THIS, never MY STATE: the exchange
  messages set-up builds, LogCfg's CQ exchange, the CW '&' macro, the Cabrillo
  and ADIF sent columns, score posting, the readiness check and the contests'
  own station snapshot (uContestFactory.CurrentStation).

  WHY IT IS NOT MY STATE. Until M9a the applier WROTE the contest's value into
  MY STATE -- the operator's own setting, stored in settings/tr4w.json -- so a
  later save carried the contest's blank or grid out of the contest and into
  the next one (design 7.11, Q39). MY STATE is now never written by set-up.

  FOR THE SESSION. FoundContest clears it at its head and the contest states
  it again, so a contest chosen next starts from MY STATE. A MY STATE statement
  later in the session no longer reaches the sent exchange of a contest that
  states one -- the contest's rule stands for the session it describes (design
  8.2m records why the log's reopen decided it). *)
function SentMyState: string;

(* THE PLACE SENT NOW -- the CW '&' (issues 133 and 87). While roving, the
  rover's places joined by '/' as a boundary station signs them (KOH/KON);
  otherwise SentMyState. SentMyState itself never follows the rover: the
  station context, the default messages and the exports ask it for the
  session's sent state, and a joined county-line text is no place a contest's
  in-area test knows. *)
function SentPlaceNow: string;

(* THIS STATION'S OWN DXCC PREFIX, AS IT IS SENT -- {MY_DXCC_PREFIX} in a
  message (NY4I, 2026-12-23, issue 481). MY COUNTRY, which is stated or
  follows MY CALL, without CTY.DAT's tail: DL, KP4, E5. *)
function MyDXCCPrefix: string;

(* WHAT THE APPLIER DOES WITH TSessionDefaults.SentState -- exported so a
  unit test can pin that set-up never writes MY STATE (design 7.11). *)
procedure ApplyContestSentState(aSession: TSessionDefaults);
procedure ClearContestSentState;

function FoundContest(CMD: ShortString): boolean;

(* THE ACTIVE CONTEST'S DIGITAL MESSAGES (issue 464): the Digital function-key
  defaults and the eight Digital OTHER messages. uLogStore calls it at the end
  of RestoreDigitalMessageBank. See the body. *)
procedure ApplyContestDigitalMessages;

(* THE INITIAL EXCHANGE THE SESSION RUNS -- issue 391 (INITIAL EXCHANGE
  SOURCE). THE ONE PLACE the operator's override is applied.

  WriteContestInitialExchange records what the CONTEST chose -- set-up's two
  writes go through it: the class's trait (ApplyContestTraits) and, where the
  station decides, what DescribeSession stated (ApplySessionDefaults) -- and
  then applies the override.

  ApplyInitialExchangeSource writes uContestSession.ContestSession's
  InitialExchange as uInitialExchangeSource.ResolveInitialExchangeKind of the
  contest's choice and Settings.Contest.InitialExchangeSource: the contest's
  kind for CONTEST DEFAULT, else the kind the setting names. It is also the
  setting's effect (uSettingsEffects), because the setting can arrive AFTER
  set-up -- the contest log replays its stored rows after CONTEST, and
  Preferences never re-runs FoundContest. Remembering the contest's choice
  apart from the kind in force is what lets CONTEST DEFAULT give it back.

  It changes only which lookup fills the initial exchange; every reader of
  the session's kind (LOGEDIT.InitialExchangeEntry, the zone trim, the matrix
  line) sees the overridden value. The contest's InitialExchangeFromCall, the
  initial exchange file and the memory of an earlier contact are not touched
  (NY4I, 2026-12-02). Main thread, as the rest of set-up. *)
procedure WriteContestInitialExchange(aKind: InitialExchangeType);
procedure ApplyInitialExchangeSource;

(* What the contest chose, before any override -- NoInitialExchange until a
  contest has been set up. For the tests and a log line. *)
function ContestChosenInitialExchange: InitialExchangeType;

(* DOES THIS CONTEST'S SET-UP STATE ANY DOMESTIC COUNTRY? -- 2026-10-23.

  The two places FoundContest adds them, and nothing else: the US QSO-party
  head (Add_KVEKH6KL, on IsUSQSOParty) and what the contest's DescribeSession
  stated (aSession.DomesticCountryCount, for the station it was handed). An
  operator's ADD DOMESTIC COUNTRY is not the contest's statement. False for
  CQ WW, whose empty list is therefore its answer and not a missing input --
  see ZoneCont.TDomesticCountryList.RecordContestSetUp. *)
function ContestSetUpStatesDomesticCountries(aContest: TContestBase;
                                             aSession: TSessionDefaults): boolean;

(* WHERE THE COUNTRY FILE IS, as a path: the copy TR4W downloaded, then -- when
  aUseContestDir -- a copy beside the contest, then the copy that shipped.
  aSource names the tier that answered, for the log.  ONE definition for
  SetUpFileNames and for the setup wizard, which runs before any contest is
  chosen and so has no contest directory to offer (aUseContestDir False). *)
function ResolveCountryFile(const aUseContestDir: boolean;
                            out aSource: string): string;
procedure SetUpFileNames;
procedure RecalculateMyCountryContinentAndZone;
procedure RecalculateMyCountryContinentAndZoneNew(Call: CallString);
procedure SetContestTitle;
procedure Add_KVEKH6KL;
procedure Add_KVE;
procedure AddRussianDomesticCountrys;
function FoundMyStateInDomFile: boolean;

procedure SetUpNameAndStateExchange;
procedure SetUpRSTQSONumberExchange(const aReport: string);
procedure SetUpRSTLocationExchange(const aReport, aLocation: string);
procedure SetUpRSTMyZoneExchange(const aZoneText: string;
                                 aSendsStateAfterZone: boolean;
                                 const aReport: string);

implementation

uses
   uSettingsModel,     // Settings.Bands -- HF / VHF / WARC enables
   (* ContestIdentity -- the contest object set-up reads. *)
   uContestRegistry,
   (* CurrentStation -- the station DescribeSession is handed (M7a). *)
   uContestFactory,
   (* ContestSession -- the one writer of the session's kinds (M10 S9a). *)
   uContestSession,
   (* ResolveInitialExchangeKind -- INITIAL EXCHANGE SOURCE (issue 391). *)
   uInitialExchangeSource,
   uDomFileKeys,       // FoundMyStateInDomFile's reading rule
   uRoverState,        // RoverState -- SentPlaceNow
   uOpenLogExchange,   (* Forget-, RecordOpenLogExchange (issue 535) *)
   SysUtils,      // ExtractFilePath/ExtractFileName -- see SetUpFileNames
   uConfigValues, LogGrid,
  LogStuff,
  MainUnit, uAppLogger,
  LogSCP; {KK1L: 6.71 attempt to get POST to compile. Moved here from INTERFACE section.}

function ResolveCountryFile(const aUseContestDir: boolean;
                            out aSource: string): string;
begin
  (* THE TIER RULE AND ITS REASONS are written at the call in SetUpFileNames
    (downloaded first, each tier accepted in either spelling of the name).
    SysUtils.FileExists explicitly: the unqualified name resolves to a legacy
    PAnsiChar-taking FileExists pulled in from the TRDOS units. *)
  Result  := ExistingDataFile(DownloadedDataFilePath('CTY.DAT'));
  aSource := 'downloaded';

  if aUseContestDir and (not SysUtils.FileExists(Result)) then
     begin
     Result  := ExistingDataFile(
                   ContestFileFolder(CharBufferText(TR4W_LOG_PATH_NAME), 'CTY.DAT') +
                   'CTY.DAT');
     aSource := 'contest directory';
     end;

  if not SysUtils.FileExists(Result) then
     begin
       // n4af issue  # 219  & 212
     Result  := ExistingDataFile(CharBufferText(TR4W_PATH_NAME) + 'CTY.DAT');
     aSource := 'shipped';
     end;
end;

procedure SetUpFileNames;
var
  i: integer;
  chosenPath: string;
  chosenDir:  string;
  chosenName: string;
  chosenStem: string;
  dotPos:     integer;
  candidate:  string;   (* the file a tier proposes -- see the CTY.DAT note *)
  source:     string;   (* which tier won, for the log line *)
begin

  (* PathDelim: this file is WRITTEN as well as read, so the separator has to
    be right when the name is built. Resolving it afterwards only helps a file
    that already exists -- see the note in uTelnet. *)
  (* WRITTEN FILES, SO uAppPaths.StationStateDir AND NOT TR4W_PATH_NAME
    (issue 165, 2026-11-20). TR4W_PATH_NAME is the read-only data tier; on a
    Windows install the program folder refuses (C:\Program Files) these move
    with every other writable file. Off Windows it is the per-user settings
    folder (macOS) or state folder (Linux), never the read-only bundle or
    AppImage mount (2026-11-23). *)
  SetCharBuffer(TR4W_POS_FILENAME,
                StationStateDir + 'settings' + PathDelim + 'tr4w.pos');
  ResolveDataFileInPlace(TR4W_POS_FILENAME);
  SetCharBuffer(TR4W_BANDMAPBIN_FILENAME,
                WrittenFilePath(wfStationState, 'bandmap.bin'));

  //  asm push offset TR4W_PATH_NAME  end;
  //  wsprintf(TR4W_IODRIVER_FILENAME, '%sTR4WIO.SYS');
  //  asm add esp,12  end;

  (* SPLIT THE CHOSEN CONTEST FILE INTO ITS DIRECTORY AND ITS STEM.

    THIS WAS A BACKWARD WALK LOOKING FOR A BACKSLASH, and it is the single
    defect behind "every US callsign is DX" on Linux (NY4I, 2026-09-09). The
    loop scanned back through the path stopping at '\' for the directory
    boundary and truncating at '.' for the extension. On Unix there is no
    backslash, so it NEVER STOPPED: it chewed backwards through the whole
    path, truncating at every dot it met, and the leftmost one won.

        chosen  /home/<user>/Desktop/TR4W/tr4w-5.0.2-x86_64-linux/ARRL-FD ... .db
        became  /home/<user>/Desktop/TR4W/tr4w-5

    Everything downstream followed it off a cliff. The log database opened as
    tr4w-5.db instead of the contest the operator picked, so the contest was
    never loaded, so CONTEST = ARRL-FD never reached FoundContest, so
    AddARRLSectionDomesticCountries never ran, so the domestic country list was
    empty -- and DomesticCountryCall answers "not domestic" for an empty list,
    which MEANS DX. A path separator produced a scoring failure five steps
    away, and the only visible symptom was an exchange prompt.

    ExtractFilePath and ExtractFileName are the platform's own answer and
    accept either separator on Windows, so the Windows behaviour is unchanged.

    THE FIRST DOT, NOT THE LAST, IS DELIBERATE. The old loop did not stop after
    stripping an extension, so a name with several dots was cut back to the
    first one. ChangeFileExt would cut back to the last, which is more
    sensible and would ALSO RENAME THE LOG of any existing contest whose file
    name contains more than one dot -- orphaning it. Matching the old rule
    keeps every log on disk findable; changing it is a migration, not a fix. *)
  chosenPath := CharBufferText(TR4W_CFG_FILENAME);
  chosenDir  := ExtractFilePath(chosenPath);
  chosenName := ExtractFileName(chosenPath);

  SetCharBuffer(TR4W_LOG_PATH_NAME, chosenDir);

  dotPos := Pos('.', chosenName);
  if dotPos > 0 then
     begin
     (* Only when there IS an extension, as before: a name without one left
       these three untouched and still does. *)
     chosenStem := chosenDir + Copy(chosenName, 1, dotPos - 1);
     SetCharBuffer(TR4W_LOG_FILENAME, chosenStem + '.TRW');
     (* In either spelling, and also where it was before the databases folder. *)
     chosenName := Copy(chosenName, 1, dotPos - 1) + '.DOM';
     SetCharBuffer(TR4W_DOM_FILENAME,
                   ExistingDataFile(ContestFileFolder(chosenDir, chosenName) + chosenName));
     end;

  (* SERVERLOG.TMP IS GONE (Phase 1, C6): it was where a downloaded server log was
    written before it replaced the .TRW. The download is held in memory now and
    merged, and nothing is written beside the log. *)
  SetCharBuffer(TR4W_REMAININGMULTS_FILENAME,
                LogOutputFilePath(wfReport,
                   CharBufferText(TR4W_LOG_PATH_NAME) + 'REMAININGMULTS.TXT'));

  (* THE COUNTRY FILE COMES FROM ONE OF THREE PLACES, IN THIS ORDER: the copy
    TR4W DOWNLOADED, a copy the operator put beside the contest, then the copy
    that SHIPPED.

    THE DOWNLOAD HAS TO COME FIRST.  On Windows the contest directory and the
    shipped directory ARE THE SAME DIRECTORY, so a downloaded file ranked below
    either of them could never be used at all -- the shipped cty.dat sitting in
    target\ would win over the update the operator had just asked for.

    It follows that an operator with BOTH a per-contest CTY.DAT and a
    downloaded one gets the downloaded one.  That is the less surprising of the
    two answers -- pressing Alt-O is an explicit request for the newest file --
    and the log line below says which copy was taken, so it is never a guess.

    ...AND EACH TIER ACCEPTS IT SPELLED cty.dat, WHICH IS HOW IT ARRIVES.  Two
    ways that name reaches the disk in lower case and only the first is ours to
    control: the repository tracks the shipped file as `cty.dat`, and the update
    an operator downloads from country-files.com is `cty.dat` too.  On Windows
    that has never mattered.  On Linux the program found nothing, fell through
    to its download path, and reported an OpenSSL failure -- an error naming the
    wrong subsystem entirely (NY4I, Linux Mint, 2026-09-09).  That tolerance was
    a single ResolveDataFileInPlace after the fact; it is ExistingDataFile per
    candidate now, because a tier has to be able to ANSWER in the case the file
    is actually spelled in or it will be skipped.

    SysUtils.FileExists explicitly: the unqualified name resolves to a legacy
    PAnsiChar-taking FileExists pulled in from the TRDOS units. *)
  candidate := ResolveCountryFile(True, source);

  SetCharBuffer(TR4W_CTY_FILENAME, candidate);

  (* SAY WHICH ONE, ONCE.  Two locations with a precedence between them is a
    thing an operator has to be able to see from the log rather than deduce --
    "my update did nothing" and "my update took" look identical otherwise. *)
  if logger <> nil then
     begin
     logger.Info('[FCONTEST] Country file: %s (%s)', [candidate, source]);
     end;

  (* THE SAME FOUR-TIER RULE FOR THE CALL-HISTORY FILE, and for the same
    reason: a downloaded TRMASTER.DTA is written to the writable data
    directory, so it has to be looked for there first.  MASTER.DTA is the old
    K1EA name and stays last -- it is what an operator may already have, never
    what TR4W creates.

    The call-history file arrives spelled as many ways as the country file, so
    each tier is resolved case-tolerantly, as above. *)
  candidate := ExistingDataFile(DownloadedDataFilePath('TRMASTER.DTA'));
  source    := 'downloaded';

  if not SysUtils.FileExists(candidate) then
     begin
     candidate := ExistingDataFile(
                     ContestFileFolder(CharBufferText(TR4W_LOG_PATH_NAME), 'TRMASTER.DTA') +
                     'TRMASTER.DTA');
     source    := 'contest directory';
     end;

  if not SysUtils.FileExists(candidate) then
     begin
     candidate := ExistingDataFile(CharBufferText(TR4W_PATH_NAME) + 'TRMASTER.DTA');
     source    := 'shipped';
     end;

  if not SysUtils.FileExists(candidate) then
     begin
     candidate := ExistingDataFile(CharBufferText(TR4W_PATH_NAME) + 'MASTER.DTA');
     source    := 'shipped (legacy MASTER.DTA)';
     end;

  SetCharBuffer(CD.ActiveFilename, candidate);

  if logger <> nil then
     begin
     (* THIS IS THE SUPER CHECK PARTIAL FILE (names, QTH, section for the
       lookup), NOT the contest's call history file -- that one is read by
       LogDupe.LoadCallHistoryFile and logs its own path and tier. It used to
       be labelled "Call history file" here, which named the wrong thing. *)
     if SysUtils.FileExists(candidate) then
        begin
        logger.Info('[FCONTEST] TRMASTER.DTA (Super Check Partial): %s (%s)',
                    [candidate, source]);
        end
     else
        begin
        logger.Warn('[FCONTEST] TRMASTER.DTA (Super Check Partial): NOT FOUND -- looked for %s (%s); '
                    + 'no names, QTH or section will be offered from it',
                    [candidate, source]);
        end;
     end;

{$IF MAKE_DEFAULT_VALUES = false}

  (* THE MP3 DEFAULT IS GONE with the field it filled.  Nothing read it:
    the recorder that did was deleted along with its lame_enc.dll binding. *)

{$IFEND}

  //   CD.ActiveFilename := TR4W_PATH_NAME + 'TRMASTER.DTA';
  //  CTYDATFilename := TR4W_PATH_NAME + 'CTY.DAT';
  //  BandMapFileName := TR4W_PATH_NAME + 'BANDMAP.BIN';

  { TR4W_LOG_PATH_NAME := TempFoldername;
    if TempFoldername = '' then
    begin
      TempFoldername := TR4W_PATH_NAME;
    end
    else
    begin
      if FileExists(TempFoldername + 'CTY.DAT') then CTYDATFilename := TempFoldername + 'CTY.DAT';
      if FileExists(TempFoldername + 'TRMASTER.DTA') then CD.ActiveFilename := TempFoldername + 'TRMASTER.DTA';
    end;
  }
  //  LogConfigFileName := TempFoldername + FileRoot + '.CFG';
  //  LogRestartFileName := TempFoldername + FileRoot + '.RST';

  SetCharBuffer(TR4W_INTERCOM_FILENAME,
                LogOutputFilePath(wfReport,
                   CharBufferText(TR4W_LOG_PATH_NAME) + 'INTERCOM.TXT'));
  SetCharBuffer(TR4W_DEFMESSAGES_FILENAME,
                CharBufferText(TR4W_PATH_NAME) + 'COMMONMESSAGES.INI');

end;

var
  (* The contest's sent state, and whether set-up stated one -- see
    SentMyState. *)
  GContestSentState: string = '';
  GContestSentStateStated: boolean = False;

function SentMyState: string;
begin
  if GContestSentStateStated then
     begin
     Result := GContestSentState;
     end
  else
     begin
     Result := Settings.My.ResolvedState;
     end;
end;

function SentPlaceNow: string;
begin
  if RoverState.Active then
     begin
     Result := RoverState.Joined('/');
     end
  else
     begin
     Result := SentMyState;
     end;
end;

function MyDXCCPrefix: string;
begin
  Result := CountryIDAsSent(string(Settings.My.Country));
end;

procedure ApplyContestSentState(aSession: TSessionDefaults);
begin
  if aSession.IsStated(svSentState) then
     begin
     GContestSentState := aSession.SentState;
     GContestSentStateStated := True;
     end;
end;

procedure ClearContestSentState;
begin
  GContestSentState := '';
  GContestSentStateStated := False;
end;

(* THE ZONE EXCHANGE'S MESSAGES, BUILT FROM A LOCAL -- design 7.12, and Q57.

  This used to write "zone state" INTO MY ZONE, build the messages from it,
  and put MY ZONE back. That was a contest writing a station setting (7.11),
  and the write latched ZoneWasSet, so MY ZONE stopped following MY CALL (Q57).
  It also cannot work once readers ask the RESOLVER: with a CQ zone stated
  for this contest, the station's MY ZONE is not what is sent, so the
  transient write would have been ignored and the state dropped.

  So the text is a local, made from the zone THIS CONTEST sends, and the
  messages are byte-for-byte what they were.

  THE ZONE IS HANDED IN -- issue 225 (2026-11-06). It was the resolved MY
  ZONE, a CQ zone when stated, so an ITU-zone contest (IARU, the Black Sea
  Cup, both OZCHR) sent "599 5" on the air while its log exported ITU zone
  8. The writer passes uContestFactory.SessionZoneTextSent for the
  contest being set up -- the export's own answer (PostUnit.
  ZoneSentForThisContest), which is the resolved MY ZONE for every contest
  that does not count ITU zones, so theirs are unchanged.

  WHETHER THE SENT STATE FOLLOWS THE ZONE IS THE CONTEST'S ANSWER -- M11 S7,
  2026-10-14 (TContestBase.SendsStateAfterZone, CQ WW RTTY's), handed in by
  FoundContest. It was a test of the session's exchange shape,
  RSTZoneAndPossibleDomesticQTH, which CQ WW RTTY alone runs.

  THE REPORT IS HANDED IN TOO, as it is to the other two: the contest states
  it (TContestBase.DefaultSignalReport).  This was a constant '599'. *)
procedure SetUpRSTMyZoneExchange(const aZoneText: string;
                                 aSendsStateAfterZone: boolean;
                                 const aReport: string);
var
  zoneText: string;
begin
  zoneText := aZoneText;

  if (SentMyState <> '') and aSendsStateAfterZone then
     begin
     zoneText := zoneText + ' ' + SentMyState;
     end;

  Settings.Messages.CqExchangeCw := UTF8Encode(' ' + aReport + ' ' + zoneText);
  SetContestDefaultCQMemoryString(CW, F3, UTF8Encode(' ' + aReport + ' ' + zoneText));
  SetContestDefaultEXMemoryString(CW, F3, UTF8Encode(aReport));
  SetContestDefaultEXMemoryString(CW, F4, UTF8Encode(zoneText));
  SetContestDefaultEXMemoryString(CW, F5, UTF8Encode('@ DE \ ' + aReport + ' ' + zoneText));
  SetContestDefaultEXMemoryString(CW, AltF3, 'RST?');
  SetContestDefaultEXMemoryString(CW, AltF4, 'NR?');
  Settings.Messages.RepeatSpExchangeCw :=
     UTF8Encode(' ' + aReport + ' ' + zoneText + ' ' + zoneText);
  Settings.Messages.SpExchangeCw := UTF8Encode(' ' + aReport + ' ' + zoneText);
end;

procedure SetUpNameAndStateExchange;
begin
  Settings.Messages.CqExchangeCw := UTF8Encode(' ' + Settings.My.ResolvedName + ' ' + SentMyState);
  Settings.Messages.RepeatSpExchangeCw := Settings.Messages.CqExchangeCw;
  Settings.Messages.SpExchangeCw := Settings.Messages.CqExchangeCw;
end;

(* THE RST AND ONE LOCATION: the state this contest sends, or what the contest
  names (TExchangeMessageWriters.WriteRSTLocation). *)
procedure SetUpRSTLocationExchange(const aReport, aLocation: string);
begin
  Settings.Messages.CqExchangeCw := UTF8Encode(' ' + aReport + ' ' + aLocation);
  Settings.Messages.RepeatSpExchangeCw := UTF8Encode(aReport + ' ' + aLocation);
  (* '~' and '%' are the greeting and the name; the report follows them. *)
  Settings.Messages.SpExchangeCw := UTF8Encode('~ %' + aReport + ' ' + aLocation);

  SetContestDefaultCQMemoryString(CW, F3, UTF8Encode(aReport + ' ' + aLocation));

  SetContestDefaultEXMemoryString(CW, F3, UTF8Encode(aReport));
  SetContestDefaultEXMemoryString(CW, F4, UTF8Encode(aLocation));
  SetContestDefaultEXMemoryString(CW, F5, UTF8Encode('@ DE \ ' + aReport + ' ' + aLocation));
  SetContestDefaultEXMemoryString(CW, AltF3, 'RST?');
  SetContestDefaultEXMemoryString(CW, AltF4, 'QTH?');
end;

procedure SetUpRSTQSONumberExchange(const aReport: string);
begin
  Settings.Messages.CqExchangeCw := UTF8Encode(' ' + aReport + ' #');
  Settings.Messages.RepeatSpExchangeCw := UTF8Encode(' ' + aReport + ' #');
  Settings.Messages.SpExchangeCw := UTF8Encode(' ' + aReport + ' #');
  SetContestDefaultCQMemoryString(CW, F3, UTF8Encode(aReport + ' #'));

  SetContestDefaultEXMemoryString(CW, F3, UTF8Encode(aReport));
  SetContestDefaultEXMemoryString(CW, F4, 'NR #');
  SetContestDefaultEXMemoryString(CW, F5, UTF8Encode('@ DE \ ' + aReport + ' #'));
  SetContestDefaultEXMemoryString(CW, AltF3, 'RST?');
  SetContestDefaultEXMemoryString(CW, AltF4, 'NR?');

{$IF LANG = 'RUS'}
  SetContestDefaultEXCaptionMemoryString(CW, F4, '????? ?????');
  SetContestDefaultEXCaptionMemoryString(CW, F5, '??? ???????? + ?????');
{$ELSE}
  SetContestDefaultEXCaptionMemoryString(CW, F4, 'NR');
  SetContestDefaultEXCaptionMemoryString(CW, F5, 'Cl+Ex');
{$IFEND}

  SetContestDefaultEXCaptionMemoryString(CW, F3, 'RST');
end;

(* THE EXCHANGE THE CONTEST STATES (issue 577). The messages hold {EXCHANGE};
  F4 holds what follows the report. The keys that ask for a repeat, the
  greeting and the doubled zone are those of the set each contest had. *)
procedure SetUpStatedExchange(aContest: TContestBase; const aReport: string);
var
  stated: TSentExchange;
  rest: string;
  whole: string;
  hasSerial: boolean;
  hasZone: boolean;
begin
  whole := Trim(EXCHANGE_MESSAGE);
  stated := StatedExchangeAtSetUp(aContest, SentMyState);
  try
     rest := Trim(stated.MessageText(''));
     hasSerial := stated.Has(sepSerial);
     hasZone := stated.Has(sepZone);
     if stated.Has(sepRST) then
        begin
        SetContestDefaultEXMemoryString(CW, F3, UTF8Encode(aReport));
        end
     else
        begin
        SetContestDefaultEXMemoryString(CW, F3, UTF8Encode(whole));
        end;
  finally
     stated.Free;
  end;

  Settings.Messages.CqExchangeCw := EXCHANGE_MESSAGE;
  Settings.Messages.RepeatSpExchangeCw := EXCHANGE_MESSAGE;
  if hasZone then
     begin
     Settings.Messages.RepeatSpExchangeCw := EXCHANGE_MESSAGE + ' ' + rest;
     end;
  if hasSerial or hasZone then
     begin
     Settings.Messages.SpExchangeCw := EXCHANGE_MESSAGE;
     end
  else
     begin
     (* '~' and '%' are the greeting and the name. *)
     Settings.Messages.SpExchangeCw := '~ %' + whole;
     end;

  if hasSerial then
     begin
     rest := 'NR ' + rest;
     end;
  SetContestDefaultCQMemoryString(CW, F3, UTF8Encode(whole));
  SetContestDefaultEXMemoryString(CW, F4, UTF8Encode(rest));
  SetContestDefaultEXMemoryString(CW, F5, UTF8Encode('@ DE \ ' + whole));
  SetContestDefaultEXMemoryString(CW, AltF3, 'RST?');
  if hasSerial or hasZone then
     begin
     SetContestDefaultEXMemoryString(CW, AltF4, 'NR?');
     end
  else
     begin
     SetContestDefaultEXMemoryString(CW, AltF4, 'QTH?');
     end;
end;

(* THE ENGINE'S DEFAULT EXCHANGE-MESSAGE WRITERS -- M11 S9e part 1,
  2026-10-15 (plan F30). See uContestBase.TExchangeMessageWriters: the
  contest calls one by name from WriteDefaultExchangeMessages, and
  FoundContest hands this object in at its foot. Each method is one arm of
  the `case` that stood there, unchanged -- including the two arms' own test
  of the state this contest sends. *)
type
  TEngineExchangeMessageWriters = class(TExchangeMessageWriters)
  private
    (* THE CONTEST BEING SET UP -- the object FoundContest asks for its set,
      handed in so the zone writers send the zone THIS contest sends
      (issue 225) without a second ActiveContest fetch. Not owned; nil is
      the classless DUMMYCONTEST, which writes nothing anyway. *)
    FContest: TContestBase;
    function Report: string;
  public
    constructor Create(aContest: TContestBase);
    procedure WriteNameAndState; override;
    procedure WriteRSTQSONumber; override;
    procedure WriteRSTStateOrQSONumber; override;
    procedure WriteRSTLocation(const aLocation: string); override;
    procedure WriteRSTZone(aStateAfterZone: boolean); override;
    procedure WriteRSTStateOrZone(aStateAfterZone: boolean); override;
    procedure WriteStatedExchange; override;
  end;

constructor TEngineExchangeMessageWriters.Create(aContest: TContestBase);
begin
  inherited Create;
  FContest := aContest;
end;

function TEngineExchangeMessageWriters.Report: string;
begin
  Result := ContestDefaultSignalReport(FContest);
end;

procedure TEngineExchangeMessageWriters.WriteNameAndState;
begin
  SetUpNameAndStateExchange;
end;

procedure TEngineExchangeMessageWriters.WriteRSTQSONumber;
begin
  SetUpRSTQSONumberExchange(Report);
end;

procedure TEngineExchangeMessageWriters.WriteRSTStateOrQSONumber;
begin
  if SentMyState = '' then
     begin
     SetUpRSTQSONumberExchange(Report);
     end
  else
     begin
     SetUpRSTLocationExchange(Report, SentMyState);
     end;
end;

procedure TEngineExchangeMessageWriters.WriteStatedExchange;
begin
  SetUpStatedExchange(FContest, Report);
end;

procedure TEngineExchangeMessageWriters.WriteRSTLocation(const aLocation: string);
begin
  SetUpRSTLocationExchange(Report, aLocation);
end;

procedure TEngineExchangeMessageWriters.WriteRSTZone(aStateAfterZone: boolean);
begin
  SetUpRSTMyZoneExchange(SessionZoneTextSent(FContest), aStateAfterZone,
                         Report);
end;

procedure TEngineExchangeMessageWriters.WriteRSTStateOrZone(aStateAfterZone: boolean);
begin
  if SentMyState = '' then
     begin
     SetUpRSTMyZoneExchange(SessionZoneTextSent(FContest), aStateAfterZone,
                            Report);
     end
  else
     begin
     SetUpRSTLocationExchange(Report, SentMyState);
     end;
end;

(* ADDS EACH COUNTRY OF A LIST, IN ORDER -- the one loop behind the named
  groups below and the applier. The groups themselves are uContestBase's
  constants, which a contest class names too (M7a): one list, two readers. *)
procedure AddDomesticCountryList(const aIDs: array of string);
var
  i: integer;
begin
  for i := Low(aIDs) to High(aIDs) do
     begin
     AddDomesticCountry(CallString(aIDs[i]));
     end;
end;

procedure AddARRLSectionDomesticCountries;
begin
  AddDomesticCountryList(DomesticCountriesARRLSections);
end;

(* THE ENGINE'S KEY CODE FOR A MEMORY A CONTEST NAMES -- see
  uContestBase.TSessionMemoryKey. Tree's constants, assigned exactly as the
  arms passed them. *)
function EngineMemoryKey(aKey: TSessionMemoryKey): AnsiChar;
begin
  case aKey of
    smkF1: Result := F1;
    smkF2: Result := F2;
    smkF3: Result := F3;
    smkF4: Result := F4;
    smkF5: Result := F5;
    smkF6: Result := F6;
    smkF7: Result := F7;
    smkF8: Result := F8;
    smkAltF1: Result := AltF1;
    smkAltF2: Result := AltF2;
    smkAltF3: Result := AltF3;
    smkAltF4: Result := AltF4;
    smkAltF5: Result := AltF5;
    smkAltF6: Result := AltF6;
    smkAltF7: Result := AltF7;
  else
    Result := F1;
  end;
end;

var
  (* What the contest chose for the initial exchange -- the trait, or what
    DescribeSession stated over it -- before INITIAL EXCHANGE SOURCE (issue
    391). Written only by WriteContestInitialExchange. *)
  GContestInitialExchange: InitialExchangeType = NoInitialExchange;

procedure ApplyInitialExchangeSource;
var
  inForce: InitialExchangeType;
begin
  inForce := ResolveInitialExchangeKind(GContestInitialExchange,
                                        Settings.Contest.InitialExchangeSource);
  ContestSession.WriteInitialExchange(inForce);
  if (inForce <> GContestInitialExchange) and (logger <> nil) then
     begin
     logger.Info('[FCONTEST] INITIAL EXCHANGE SOURCE = %s: the initial exchange is %s ' +
                 '(the contest chose %s)',
                 [Settings.Contest.InitialExchangeSource,
                  InitialExchangeSourceSpelling(inForce),
                  InitialExchangeSourceSpelling(GContestInitialExchange)]);
     end;
end;

procedure WriteContestInitialExchange(aKind: InitialExchangeType);
begin
  GContestInitialExchange := aKind;
  ApplyInitialExchangeSource;
end;

function ContestChosenInitialExchange: InitialExchangeType;
begin
  Result := GContestInitialExchange;
end;

(* THE ONE WRITER OF WHAT A CONTEST'S SET-UP STATES -- M7a, 2026-10-02.

  The contest filled aSession (TContestBase.DescribeSession) and wrote
  nothing; this writes each value it STATED, and nothing it did not -- so a
  contest that names no exchange leaves the head's exchange exactly as
  ApplyContestTraits and the operator's statements left it. A stated value
  overwrites unconditionally, which is what the contest's FoundContest arm
  did, so today's precedence is unchanged: it beats a statement made before
  the CONTEST line and loses to one made after it.

  aDomesticFileName is FoundContest's local, the name the foot of that
  routine writes to DOMESTIC FILENAME; an empty one writes nothing.

  THE ORDER: the engine's choices, the settings, the state sent, the domestic
  file, the domestic countries (in the contest's order), the shared
  RST-and-serial memories when asked for, the contest's own memories (in
  its order), the messages, then the operator name set when asked for. No
  value here reads another, and no arm wrote one value twice except a
  memory, whose order the list keeps. *)
procedure ApplySessionMemories(aSession: TSessionDefaults);
var
  i: integer;
  memory: TSessionMemory;
begin
  (* A key the operator edited is skipped by the SetContestDefault* writers;
    the list keeps its order, so a later entry for a key wins. *)
  for i := 0 to aSession.MemoryCount - 1 do
     begin
     memory := aSession.Memory(i);
     case memory.Bank of
       smbCQ:
         begin
         SetContestDefaultCQMemoryString(memory.Mode, EngineMemoryKey(memory.Key), UTF8Encode(memory.Text));
         end;
       smbExchange:
         begin
         SetContestDefaultEXMemoryString(memory.Mode, EngineMemoryKey(memory.Key), UTF8Encode(memory.Text));
         end;
       smbExchangeCaption:
         begin
         SetContestDefaultEXCaptionMemoryString(memory.Mode, EngineMemoryKey(memory.Key), UTF8Encode(memory.Text));
         end;
     end;
     end;
end;

(* THE CONTEST'S DIGITAL MESSAGES (issue 464, NY4I 2026-12-13): what
  TContestBase.DescribeDigitalMessages states, applied -- the Digital
  function-key memories through the same writers a contest's CW ones use
  (so a key the operator edited, edited=1 in the log, is never overwritten),
  and the eight Digital OTHER messages into Settings.Messages unless the
  operator stated that command. Called at the foot of FoundContest AND at the
  end of uLogStore.RestoreDigitalMessageBank: the restore clears the Digital
  row (ClearMemoryRow) and seeds it from CW, so a default written only by
  set-up would be wiped. Idempotent. *)
procedure ApplyDigitalMessagesOf(contest: TContestBase);
var
  session: TSessionDefaults;
begin
  if contest = nil then
     begin
     Exit;
     end;
  session := TSessionDefaults.Create;
  try
     contest.DescribeDigitalMessages(CurrentStation, session);
     ApplySessionMemories(session);
     (* SEVEN OF THE EIGHT ARE WRITTEN, EMPTY INCLUDED, so leaving a contest
       that stated them for one that does not leaves nothing of the first
       behind (an empty one sends the CW text: uOtherMessages). The
       name-known one is never stated by a contest and is left alone. *)
     if not Settings.CommandIsStated('CQ DIG EXCHANGE') then
        begin
        Settings.Messages.CqExchangeDigital := session.DigitalCQExchange;
        end;
     if not Settings.CommandIsStated('S&P DIG EXCHANGE') then
        begin
        Settings.Messages.SpExchangeDigital := session.DigitalSPExchange;
        end;
     if not Settings.CommandIsStated('REPEAT S&P DIG EXCHANGE') then
        begin
        Settings.Messages.RepeatSpExchangeDigital := session.DigitalRepeatSPExchange;
        end;
     if not Settings.CommandIsStated('QSL DIG MESSAGE') then
        begin
        Settings.Messages.QslDigital := session.DigitalQSL;
        end;
     if not Settings.CommandIsStated('QUICK QSL DIG MESSAGE') then
        begin
        Settings.Messages.QuickQslDigital := session.DigitalQuickQSL;
        end;
     if not Settings.CommandIsStated('QSO BEFORE DIG MESSAGE') then
        begin
        Settings.Messages.QsoBeforeDigital := session.DigitalQSOBefore;
        end;
     if not Settings.CommandIsStated('CALL OK NOW DIG MESSAGE') then
        begin
        Settings.Messages.CallOkNowDigital := session.DigitalCallOkNow;
        end;
  finally
     session.Free;
  end;
end;

(* ActiveContest can free and rebuild the contest object on every call, so
  FoundContest -- which holds its definition -- calls ApplyDigitalMessagesOf
  with it, and the log restore asks the active contest here. *)
procedure ApplyContestDigitalMessages;
begin
  ApplyDigitalMessagesOf(ActiveContest(Contest));
end;

procedure ApplySessionDefaults(aContest: TContestBase;
                               aSession: TSessionDefaults;
                               var aDomesticFileName: string);
var
  i: integer;
begin
  if aSession.IsStated(svExchange) then
     begin
     ContestSession.WriteExchange(aSession.Exchange);
     end;
  if aSession.IsStated(svBand) then
     begin
     ActiveBand := aSession.Band;
     end;
  if aSession.IsStated(svMode) then
     begin
     ActiveMode := aSession.Mode;
     end;
  if aSession.IsStated(svDomesticMultByBand) then
     begin
     DomesticMultByBand := aSession.DomesticMultByBand;
     end;
  if aSession.IsStated(svAllowDupeQSOs) then
     begin
     tAllowDupeQSOs := aSession.AllowDupeQSOs;
     end;
  if aSession.IsStated(svInitialExchange) then
     begin
     (* The contest's choice; INITIAL EXCHANGE SOURCE is applied over it
       there (issue 391). *)
     WriteContestInitialExchange(aSession.InitialExchange);
     end;
  if aSession.IsStated(svInitialExchangeCursorAtStart) then
     begin
     if aSession.InitialExchangeCursorAtStart then
        begin
        InitialExchangeCursorPos := AtStart;
        end
     else
        begin
        InitialExchangeCursorPos := AtEnd;
        end;
     end;
  if aSession.IsStated(svDXCCMultByBand) then
     begin
     DXCCMultByBand := aSession.DXCCMultByBand;
     end;

  if aSession.IsStated(svMultByBand) then
     begin
     Settings.Mult.ByBand := aSession.MultByBand;
     end;
  if aSession.IsStated(svQSOByMode) then
     begin
     Settings.Qso.ByMode := aSession.QSOByMode;
     end;
  if aSession.IsStated(svQSOByBand) then
     begin
     Settings.Qso.ByBand := aSession.QSOByBand;
     end;
  if aSession.IsStated(svWARCEnabled) then
     begin
     Settings.Bands.WarcEnabled := aSession.WARCEnabled;
     end;
  if aSession.IsStated(svHFEnabled) then
     begin
     Settings.Bands.HfEnabled := aSession.HFEnabled;
     end;
  if aSession.IsStated(svLiteralDomesticQTH) then
     begin
     Settings.Contest.LiteralDomesticQth := aSession.LiteralDomesticQTH;
     end;
  if aSession.IsStated(svDigitalModeEnable) then
     begin
     Settings.Contest.DigitalModeEnable := aSession.DigitalModeEnable;
     end;
  if aSession.IsStated(svExchangeMemoryEnable) then
     begin
     Settings.Contest.ExchangeMemoryEnable := aSession.ExchangeMemoryEnable;
     end;
  if aSession.IsStated(svSprintQSYRule) then
     begin
     Settings.Contest.SprintQsyRule := aSession.SprintQSYRule;
     end;
  if aSession.IsStated(svMultipleBands) then
     begin
     Settings.Contest.MultipleBands := aSession.MultipleBands;
     end;
  if aSession.IsStated(svMultipleModes) then
     begin
     Settings.Contest.MultipleModes := aSession.MultipleModes;
     end;
  if aSession.IsStated(svInitialExchangeOverwrite) then
     begin
     Settings.Contest.InitialExchangeOverwrite := aSession.InitialExchangeOverwrite;
     end;
  if aSession.IsStated(svQSONumberByBand) then
     begin
     Settings.Contest.QsoNumberByBand := aSession.QSONumberByBand;
     end;
  if aSession.IsStated(svMinitourDuration) then
     begin
     Settings.Contest.MinitourDuration := aSession.MinitourDuration;
     end;
  if aSession.IsStated(svContactsPerPage) then
     begin
     Settings.Contest.ContactsPerPage := aSession.ContactsPerPage;
     end;
  if aSession.IsStated(svQTCEnable) then
     begin
     Settings.Qtc.Enable := aSession.QTCEnable;
     end;
  if aSession.IsStated(svRfoblMode) then
     begin
     Settings.Contest.RfoblMode := aSession.RfoblMode;
     end;
  if aSession.IsStated(svR150SMode) then
     begin
     Settings.Contest.R150SMode := aSession.R150SMode;
     end;
  if aSession.IsStated(svAutoDupeEnableCQ) then
     begin
     Settings.AutoDupe.EnableCq := aSession.AutoDupeEnableCQ;
     end;
  if aSession.IsStated(svAutoDupeEnableSAndP) then
     begin
     Settings.AutoDupe.EnableSAndP := aSession.AutoDupeEnableSAndP;
     end;
  if aSession.IsStated(svContestName) then
     begin
     Settings.Contest.Name := aSession.ContestName;
     end;
  (* THE STATE SENT, HELD FOR THE SESSION -- never written into MY STATE
    (design 7.11, M9a). *)
  ApplyContestSentState(aSession);
  if aSession.IsStated(svDomesticFile) then
     begin
     aDomesticFileName := aSession.DomesticFile;
     end;

  for i := 0 to aSession.DomesticCountryCount - 1 do
     begin
     AddDomesticCountry(CallString(aSession.DomesticCountry(i)));
     end;

  if aSession.IsStated(svRSTQSONumberExchangeMemories) then
     begin
     SetUpRSTQSONumberExchange(ContestDefaultSignalReport(aContest));
     end;

  ApplySessionMemories(aSession);

  if aSession.IsStated(svCQExchangeCW) then
     begin
     Settings.Messages.CqExchangeCw := aSession.CQExchangeCW;
     end;
  if aSession.IsStated(svSPExchangeCW) then
     begin
     Settings.Messages.SpExchangeCw := aSession.SPExchangeCW;
     end;
  if aSession.IsStated(svRepeatSPExchangeCW) then
     begin
     Settings.Messages.RepeatSpExchangeCw := aSession.RepeatSPExchangeCW;
     end;
  if aSession.IsStated(svQSLCW) then
     begin
     Settings.Messages.QslCw := aSession.QSLCW;
     end;
  if aSession.IsStated(svQuickQSLCW1) then
     begin
     Settings.Messages.QuickQslCw1 := aSession.QuickQSLCW1;
     end;
  if aSession.IsStated(svQSOBeforeCW) then
     begin
     Settings.Messages.QsoBeforeCw := aSession.QSOBeforeCW;
     end;
  if aSession.IsStated(svCallOkNowCW) then
     begin
     Settings.Messages.CallOkNowCw := aSession.CallOkNowCW;
     end;

  (* LAST, AS POTA's ARM CALLED IT LAST: it reads TRMASTER.DTA from the file
    name set-up has already chosen. See TSessionDefaults.UseOperatorNameSet. *)
  if aSession.IsStated(svOperatorNameSet) then
     begin
     InitOperatorNameSet;
     end;
end;

(* WHAT A CONTEST'S SET-UP STARTS FROM, AND THE ONE PLACE IT IS WRITTEN -- M2,
  2026-10-01 (docs/CONTEST_OWNERSHIP_DESIGN.md section 4.2).

  THE PRECEDENCE, FOR EVERY VALUE HERE:
    1. what the OPERATOR STATED (TR4WSettings.CommandIsStated -- a .cfg line,
       the New Contest dialog, Preferences, Alt-P, a peer, the log's own
       statements);
    2. otherwise what the CONTEST says -- aContest, which is
       uContestRegistry.ContestIdentity: the registered class, or a plain
       TContestBase for the one contest that has none (DUMMYCONTEST).
  Never ContestsArray or ContestsBooleanArray directly: the class is the
  single source. Every class states its own values (M10 S5), and since
  M10 S6 the base's getters read no table -- they answer DUMMYCONTEST's
  neutral row.

  WHAT CHANGED, AND WHAT DID NOT. Before M2 the head copied the arrays and an
  operator's statement won only because it was APPLIED LATER -- a .cfg line
  after CONTEST re-ran its setter after this. That still happens. What is new
  is that a statement made BEFORE the CONTEST line is no longer overwritten
  here: it used to be, for every one of these values, which is "operator beats
  contest" holding by accident of line order. What a contest states in its
  DescribeSession (M7a; a classless contest's FoundContest arm until it has a
  class) still runs AFTER this and still overwrites what the arm always
  overwrote -- see ApplySessionDefaults.

  THE SIX Active* KINDS HAVE NO OPERATOR LAYER ANY MORE (M10 S2,
  2026-10-14). QSO POINT METHOD, EXCHANGE RECEIVED, INITIAL EXCHANGE and the
  four multiplier commands are in uCFG.RETIRED_COMMANDS (NY4I, Q4): the
  contest's class decides them, and what it states in DescribeSession still
  runs after this. So they are assigned unconditionally, and the replay that
  used to re-apply a stated token here is gone with the settings. The other
  values ARE their property, so a stated one is simply not assigned.
  ONE EXCEPTION SINCE ISSUE 391: the initial exchange has an operator layer
  again, under a NEW name, INITIAL EXCHANGE SOURCE (the retired INITIAL
  EXCHANGE stays ignored). It is applied over the contest's choice in
  ApplyInitialExchangeSource, not here, because it can arrive after set-up.
  The seventh, ActiveQSOPointMethod, is deleted with the point method
  (M10 S4): it was read nowhere once LOGSTUFF's scoring case went. *)
procedure ApplyContestTraits(aContest: TContestBase);
begin
  if not Settings.CommandIsStated('QSO BY MODE') then
     begin
     Settings.Qso.ByMode := aContest.QSOByMode;
     end;
  if not Settings.CommandIsStated('QSO BY BAND') then
     begin
     Settings.Qso.ByBand := aContest.QSOByBand;
     end;
  if not Settings.CommandIsStated('MULT BY MODE') then
     begin
     Settings.Mult.ByMode := aContest.MultByMode;
     end;
  if not Settings.CommandIsStated('MULT BY BAND') then
     begin
     Settings.Mult.ByBand := aContest.MultByBand;
     end;
  if not Settings.CommandIsStated('VHF BAND ENABLE') then
     begin
     Settings.Bands.VhfEnabled := aContest.VHFBandsEnabled;
     end;
  if not Settings.CommandIsStated('COUNT DOMESTIC COUNTRIES') then
     begin
     Settings.Contest.CountDomesticCountries := aContest.CountsDomesticCountries;
     end;

  (* CQ OR ITU ZONES, AS THE CONTEST STATES IT. This was a Boolean cast to
    ZoneModeType, which FPC evaluated to 255 for most contests -- no member
    at all, so CTY.DAT answered every zone 0. See TContestBase.GetZoneMode. *)
  CTY.ctyZoneMode := aContest.ZoneMode;

  ContestSession.WriteExchange(aContest.ExchangeKind);
  (* The contest's choice; INITIAL EXCHANGE SOURCE is applied over it there
    (issue 391). *)
  WriteContestInitialExchange(aContest.InitialExchangeKind);
  (* The domestic kind's write went with the kind (M11 S6 part 2): the
    contest answers HasDomesticMultiplier and its domestic rules itself. *)
end;

function FoundContest(CMD: ShortString): boolean;

var

  (* What this contest IS -- owned by uContestRegistry, never freed here. *)
  definition: TContestBase;

  (* What the contest wants its session to start from -- owned here. *)
  session: TSessionDefaults;

  (* The engine's message writers, handed to the contest at the foot --
     owned here (M11 S9e part 1). *)
  messages: TExchangeMessageWriters;

  (* The ACTIVE contest, fetched once at the foot for the message writers --
     asked for its set and handed to the writers for its zone (issue 225).
     Owned by uContestFactory, never freed here. *)
  activeObject: TContestBase;

  TempDomesticQTHDataFileName: string;
  // i,j                                   : integer;
  // k                                     : str10;
begin
  ForgetOpenLogExchange;

  CTY.ctyCountryMode := ARRLCountryMode;

  NoMultMarineMobile := False;
    {KK1L: 6.68 Added for WRTC 2002 as flag to not count /MM or /AM as mults or countries}

  (* A NEW SET-UP STARTS FROM MY STATE -- the previous contest's sent state
    is not this one's (design 7.11, M9a). *)
  ClearContestSentState;

  (* AN OPERATOR-STATED CQ MEMORY SURVIVES RE-SELECTING THE CONTEST -- Q9
    (NY4I, 2026-10-15). Every default CQ memory below is written through
    SetContestDefaultCQMemoryString, which leaves a memory the operator
    stated alone; a statement made under ANOTHER contest is forgotten here
    first, so it is not carried into this one. See LogCW. *)
  ForgetMemoryStatementsOfOtherContests(Contest);

  Settings.Contest.Name := CMD;

  //  Contest := GetContestFromString(CMD);
  if Contest <> NoContest then
     begin
     definition := ContestIdentity(Contest);
     (* A YEAR STATED AS MY ZONE BEFORE MY LICENSE YEAR EXISTED MOVES TO IT --
       issue 298. The contest's statements are all in by now (the .cfg, the
       New Contest queue, the log's own rows), and the contest is known. *)
     AdoptLegacyLicenseYear(definition.ReceivedYearKind);
     (* The Jock White Field Day's branch number, the same (issue 320). *)
     AdoptLegacyBranchNumber(definition);
     ApplyContestTraits(definition);

     RecalculateMyCountryContinentAndZoneNew(UTF8Encode(Settings.My.Call));

     StationInHostState := False;
     (* AND THE COUNTIES-ARE-MULTIPLIERS FLAG WITH IT (issue 196 item 3): only
       the out-of-state arm below sets it, and nothing cleared it, so a
       session that switched from an out-of-state party to an in-state one
       (or to any other contest) kept reading each '>' line's county as its
       own multiplier. *)
     MultipliersIsCounties := False;
     if definition.IsUSQSOParty then
        begin
        StationInHostState := FoundMyStateInDomFile;
        if StationInHostState then
           begin
           TempDomesticQTHDataFileName := definition.InStateDomesticFileName;
           Settings.Contest.Name := ContestId(Contest) + ' (in state)';
           end
        else
           begin
           (* THE OUT-OF-STATE FILE IS THE CONTEST'S DOMESTIC FILE -- the
             host's counties, the same file FoundMyStateInDomFile reads. It
             was built here as the in-state name plus '_cty', a second
             spelling of the same name; every party's row agrees with it
             since Colorado's was corrected, and
             Test_EveryQSOPartyNamesBothDomesticFiles holds them together. *)
           TempDomesticQTHDataFileName := definition.DomesticFileName;
           Settings.Contest.Name := ContestId(Contest) + ' (out of state)';
           MultipliersIsCounties := True;
           end;
        Add_KVEKH6KL;
        end
     else
        begin
        TempDomesticQTHDataFileName := definition.DomesticFileName;
        end;

     (* A STATED DOMESTIC FILENAME STANDS -- the same precedence as
       ApplyContestTraits. The foot of this routine writes the setting only
       when this local is not empty, so emptying it leaves the operator's
       file in place; an arm below that names a file still overwrites it, as
       an arm overwrites every value the head writes. *)
     if Settings.CommandIsStated('DOMESTIC FILENAME') then
        begin
        TempDomesticQTHDataFileName := '';
        end;

     (* THE CONTEST DESCRIBES ITS SESSION, AND THIS APPLIES IT -- M7a,
       2026-10-02 (docs/CONTEST_OWNERSHIP_DESIGN.md section 4.2).

       Every contest is asked -- a classless one's identity is a plain
       TContestBase, which states nothing -- and it is asked HERE, where the
       per-contest arms ran, so everything a contest states lands in the
       order it always did: after the head's traits and the operator's
       statements, before the closing exchange set-up below. Every arm is
       gone into its contest's DescribeSession; the `case` that held the
       classless contests' arms went with its last, the UA4W Championship's
       (2026-10-14). *)
     session := TSessionDefaults.Create;
     try
        definition.DescribeSession(CurrentStation, session);
        ApplySessionDefaults(definition, session, TempDomesticQTHDataFileName);
        (* THE DIGITAL SET (issue 464) rides here too, so a contest set up
          without a log restore has it; the restore applies it again. *)
        ApplyDigitalMessagesOf(definition);
        (* SO AN EMPTY LIST IS REPORTED ONLY WHERE IT IS WRONG -- a contest
          that states none (CQ WW) runs on an empty one by design. *)
        DomesticCountries.RecordContestSetUp(
           ContestSetUpStatesDomesticCountries(definition, session));
     finally
        session.Free;
        end;
     end;

  if TempDomesticQTHDataFileName <> '' then
     begin
     (* ASSIGNED, NOT APPENDED -- 2026-09-20.

       This was two Windows.lstrcatA calls that walked to the NUL and kept
       writing, and the port kept their APPEND faithfully: the contest's own
       file name was concatenated onto whatever the setting already held.

       THAT MADE FoundContest NON-IDEMPOTENT, and the tree already carries
       two scars from it. uLogStore excludes CONTEST from its skip-a-no-op
       rule and says why -- re-applying it produced `dom\iaruhq.domiaruhq.dom`
       and took the golden corpus from 20 passed to 10 passed / 14 failed --
       and the same shape reached an operator on 2026-09-20 with a mount
       point wrapped around a mount point. Both were treated by arranging
       for the routine not to run twice, which is a guard around a defect
       rather than the defect.

       NOTHING LEGITIMATE WAS APPENDING. The only value that could be here
       is one a contest .cfg set before its CONTEST line, and
       `fooS48P14DC.dom` is not a file anybody meant. A contest .cfg that
       names a domestic file AFTER its CONTEST line still wins, exactly as
       before, because that is a plain assignment through the property. *)
     Settings.Contest.DomesticFilename :=
        TempDomesticQTHDataFileName + string(DOM_EXTENSION);
     end;

  (* THE DEFAULT CW EXCHANGE MESSAGES ARE THE CONTEST'S CHOICE -- M11 S9e
    part 1, 2026-10-15 (plan F30). This was a `case` over the session's
    exchange shape; each arm is a method of TEngineExchangeMessageWriters
    now, and the contest calls the one for its set by name
    (TContestBase.WriteDefaultExchangeMessages), or none.

    ASKED OF THE ACTIVE CONTEST, whose Station is the entrant's, because the
    set moves with the station for eight contests (ARRL DX x2, ARRL 160, four
    host-state parties and NEQP) -- the same predicate as their parse format.
    Asked LAST, as the `case` ran: after the contest's DescribeSession has
    been applied, so SentMyState is the state this contest sends. nil (no
    class: DUMMYCONTEST) writes nothing. The JIDX's refusal of the zone
    messages and CQ WW RTTY's state after the zone are the classes' own
    choices since. *)
  activeObject := ActiveContest(Contest);
  messages := TEngineExchangeMessageWriters.Create(activeObject);
  try
     ContestSetUpDefaultExchangeMessages(activeObject, messages);
  finally
     messages.Free;
     end;

  FoundContest := Contest <> NoContest;

  SetContestTitle;

  (* The exchange just chosen, so a later change of the station can be compared
    with it (issue 535). *)
  RecordOpenLogExchange;

end;

function ContestSetUpStatesDomesticCountries(aContest: TContestBase;
                                             aSession: TSessionDefaults): boolean;
begin
  Result := aContest.IsUSQSOParty or (aSession.DomesticCountryCount > 0);
end;

procedure AddRussianDomesticCountrys;
begin
  AddDomesticCountryList(DomesticCountriesRussia);
end;

procedure Add_KVEKH6KL;
begin
  AddDomesticCountryList(DomesticCountriesKVEKH6KL);
end;

procedure Add_KVE;
begin
  AddDomesticCountryList(DomesticCountriesKVE);
end;

procedure RecalculateMyCountryContinentAndZone;
var
  TempQTH: VC.QTHRecord;
begin
  //  CTY.ctyLastCountryCall := '';
  FillChar(CTY.ctyLastLocatedCall, SizeOf(CTY.ctyLastLocatedCall), 0);
  //  CTY.ctyLastLocatedCall := '';
  ctyLocateCall(UTF8Encode(Settings.My.Call), TempQTH);
  (* DERIVED, not stated -- same reason as the routine below. *)
  Settings.My.DeriveCountry(string(TempQTH.CountryID));
  MyContinent := TempQTH.Continent;
  Settings.My.DeriveZone(IntToStr(TempQTH.Zone));
end;

procedure RecalculateMyCountryContinentAndZoneNew(Call: CallString);
var
  TempQTH: VC.QTHRecord;
begin
  FillChar(CTY.ctyLastLocatedCall, SizeOf(CTY.ctyLastLocatedCall), 0);

  (* THE OPERATOR'S OWN ANSWER WINS. Same rule as the zone below it: a
    stated country is looked up, an unstated one is derived from the
    callsign. *)
  if Settings.My.CountryWasSet then
     begin
     ctyLocateCall(ShortString(UTF8Encode(Settings.My.Country)), TempQTH)
     end
  else
     begin
     ctyLocateCall(Call, TempQTH);
     end;

  if not Settings.My.CountryWasSet then
     begin
     (* DERIVED, AND SAID TO BE. Assigning the property would set
       CountryWasSet, so this routine's own answer would read as the
       operator's on the next call -- and the FIRST call can run before the
       callsign has arrived. See TMySettings.DeriveCountry. *)
     Settings.My.DeriveCountry(string(TempQTH.CountryID));

     (* SAY SO, AND SAY FROM WHAT -- 2026-09-20.

       A VALUE THAT APPEARS BY MAGIC IS WORSE THAN ONE THAT IS ABSENT. MY
       COUNTRY decides the exchange for ARRL DX and ARRL 160, and until
       today nothing recorded that it had been derived, from which callsign,
       or that the derivation had come back empty. NY4I spent a bench
       session on exactly that gap.

       WARN WHEN IT COMES BACK EMPTY. That is not a country; it means the
       callsign was absent or CTY.DAT could not place it, and every contest
       that branches on MY COUNTRY is about to take its "not here" arm. *)
     if logger <> nil then
        begin
        if Settings.My.Country = '' then
           begin
           logger.Warn('[FCONTEST] MY COUNTRY could not be derived from ' +
                       'MY CALL = "%s" and is empty. A contest that chooses ' +
                       'its exchange by country will treat this station as ' +
                       'DX. Set MY COUNTRY in Preferences > Station.',
                       [Settings.My.Call]);
           end
        else
           begin
           logger.Info('[FCONTEST] MY COUNTRY = %s, derived from MY CALL = ' +
                       '%s through CTY.DAT. The operator has not stated one; ' +
                       'a value typed in Preferences > Station overrides it.',
                       [Settings.My.Country, Settings.My.Call]);
           end;
        end;

     if MRC = '' then
        begin
        MRC := UTF8Encode(Settings.My.Country);
        end;
     end;

  if not Settings.My.ZoneWasSet then
     begin
     Settings.My.DeriveZone(IntToStr(ctyGetZone(Call)));
     end;

  if not MyContinentIsSet then
     begin
     MyContinent := TempQTH.Continent;
     if MyCo = '' then
        begin
        MyCo := tContinentArray[MyContinent];
        end;
     ContinentString := tContinentArray[MyContinent];
     end;

end;

procedure SetContestTitle;
begin
  (* Plain assignment, which converts and bounds itself. This wrote into the
    ShortString's BODY and then patched its length byte by hand -- the idiom
    that cannot survive the callsign becoming a property, because there is no
    body to point at. *)
  Settings.Contest.Title := UTF8Encode(string(GetYearString) + ' '
                             + string(Settings.Contest.Name) + ' ' + Settings.My.Call);
end;

(* IS THIS STATION IN THE HOST STATE OF THE QSO PARTY BEING SET UP?

  It is when MY STATE is one of the keys of the party's county file -- the
  contest's DomesticFileName, the file every out-of-state station loads. An
  in-state station's "state" is its county.

  THIS HAD NEVER ANSWERED YES IN THIS TREE (inventory defect #1, fixed in
  M2, 2026-10-01). The path was 'DOM' + name + '.DOM' -- D7 wrote
  '%sDOM\%s.DOM' and the separator was lost in the port -- so the file was
  never found and every station was out of state: the out-of-state domestic
  file, exchange and multipliers for every operator of every party, the host
  state's own included. The path now comes from uAppPaths, which the two
  other dom readers use too, and the reading rule -- EnumDOM2's, which was a
  callback writing a unit-level flag -- is uDomFileKeys, where a test reaches
  it.

  The file name is asked of the contest (ContestIdentity), as set-up's head
  asks it, so the in-state test and the out-of-state file are one name. *)
function FoundMyStateInDomFile: boolean;
var
  countyFile: string;
begin
  Result := False;
  if Contest = NoContest then
     begin
     Exit;
     end;

  countyFile := ContestIdentity(Contest).DomesticFileName;
  if countyFile = '' then
     begin
     Exit;
     end;

  (* WHERE THE STATION IS FOR THIS CONTEST -- the resolved MY STATE (design
    7.12), so a laptop taken into the host state for one party is in it. *)
  Result := DomFileOnDiskDeclaresKey(
               ShippedDomFilePath(countyFile + string(DOM_EXTENSION)),
               Settings.My.ResolvedState);
end;

end.
