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
unit LogCfg;
{$I ..\tr4w.inc}

{$IMPORTEDDATA OFF}
interface

uses
  uConfigValues,

  TF, uWarningBox,
  VC,
  utils_text,
  IdUDPClient,
  IdGlobal,
  LogStuff,
  (* Windows was here for lstrcatA, Sleep and INVALID_HANDLE_VALUE.
    utils_text.StrLCopy and SysUtils answer the first two; the third is
    written as THandle(-1), which is the value it always was and is what
    FileOpen and FileCreate return. Note these particular uses are LPT
    port BASE ADDRESSES rather than handles -- they borrowed the name for
    its 'not open' sentinel, and spelling it out makes that visible
    (2026-09-08). *)
  PostUnit,
  LogSCP,
  LogCW,
  LogWind,
  LogDupe,
  ZoneCont,
  LogGrid,
  LogDom,
  FCONTEST,
  LOGDVP,
  //Country9,
  LogEdit,
  //LOGDDX,
  LOGWAE,
  LogPack,
  LogK1EA, {DOS,}
//  Help,
  CfgCmd,
  {SlowTree,}Tree, {Crt,}
//  LOGMENU,
  LogNet,
  LogRadio,
  CFGDEF,
  SysUtils,
  Log4D
  ,
  uTR4WStrings;

type
  (* WHICH FILE A CONFIG PASS READS.

    cfgINI IS GONE -- 2026-09-19. NY4I: "calling ReadInConfigFile(cfgINI) that
    does nothing is pointless and should be removed." The legacy tr4w.ini is
    the CONVERTER'S input (tr4w\tools\tr4wconvert --ini <path>), not a startup
    source, and taking the member out is what makes that unrepresentable
    rather than merely unwired: there is no longer a value to pass in. *)
  TCFGType = (cfgCFG, cfgINPUT, cfgCommMes);

function LoadInSeparateConfigFile(FileName: ShortString;
  var FirstCommand: boolean;
  Call: CallString): boolean;

procedure LookForCommands(var ContestConfigFileTitle: Str20);
(* Is the assembled configuration usable?  False, with the reason shown, when
  something required is missing.

  IN THE INTERFACE since 2026-09-02: it used to be called only from inside
  ReadInConfigFile, halfway through assembling the configuration. uProgramMain
  asks it once every source has contributed -- including the log's own contest
  settings, which arrive after every file. *)
function ConfigurationOkay: boolean;

procedure ReadInConfigFile(ConfigFileName: TCFGType);
procedure TryRunPaddleAndFootSwitchThread;
procedure tSetupExchangeNumbers;

(* THE SESSION'S STARTING CW VALUES, from CW ENABLE, CODE SPEED and STEREO PIN
  HIGH. Assignments only, for start-up: ReadInConfigFile calls it, and
  uSettingsEffects.InstallSettingsEffects calls it as it starts pushing changes,
  because the contest log replays its stored settings in between (issue 487).
  A later change goes through LogCW.ApplySavedCWEnable and its two siblings. *)
procedure StartCWSessionFromSettings;

(* ONE LINE OF THE CONTEST .cfg -- a string since issue 302 (2026-11-12),
  handed over by TF.EnumerateTextLinesInFile, so a value longer than 255
  bytes reaches the settings object whole. *)
procedure EnmuCFGFile(var FileString: string);
procedure SetUpGlobalsAndInitialize;

(* WHAT ONE CONFIG FILE LOAD SET ASIDE (issue 444, 2026-12-08).

  A FUNCTION-KEY MEMORY LINE ('CQ CW MEMORY F1=', 'EX SSB MEMORY ALTF3
  CAPTION=') is not a setting: the memories live in the contest log, and Tools
  > Program messages > Import messages reads them out of an old .cfg.
  EnmuCFGFile counts such a line and skips it, quietly -- it used to raise
  the modal "Invalid statement" box once per line, 54 boxes for one D7 file.
  The recogniser is LogCW.IsMessageMemoryName, the import's own.

  A LINE NOT UNDERSTOOD is collected, not shown: ReadInConfigFile shows ONE
  box for the whole file after the read (through showwarning, which stays
  silent under /EXPORT and in the unit tests).

  BeginConfigLoadReport clears both; ReadInConfigFile calls it at its top.
  The two counts are public for the tests. *)
procedure BeginConfigLoadReport;
function ConfigLoadMemoryLineCount: integer;
function ConfigLoadUnknownLineCount: integer;
function ConfigLoadUnknownLine(aIndex: integer): string;

(* THE NOTICE FOR THE MEMORY LINES -- pure: '' for none, else
  SCfgMemoryLinesNotLoaded with the count and the file's name (no folder). *)
function ConfigMemoryLinesNoticeText(const aFileName: string; aCount: integer): string;

(* THE ONE BOX FOR THE LINES NOT UNDERSTOOD -- pure: '' for none, else the
  heading, the first CONFIG_UNKNOWN_LINES_SHOWN lines (each already spelt
  'Line N: text') and, when there are more, how many more. *)
function ConfigUnknownLinesReportText(const aFileName: string;
                                      const aLines: array of string): string;

(* THE MEMORY-LINE NOTICE, ONCE, FOR WHOEVER CAN SHOW IT. A .cfg is read
  before the main window exists, so the notice cannot be shown there (a
  notice written before the window is lost); startup must show it once the
  window is up, beside LooseCatalogueNotice (NOT WIRED YET, 2026-12-08:
  uProgramMain was being edited for issue 443), and this answers '' after
  the first call. Two loads in one start (the contest .cfg and the common
  messages file) each add their own sentence. *)
function TakeConfigLoadNotice: string;

const
  CONFIG_UNKNOWN_LINES_SHOWN = 5;

var
  LineNumberInConfigFile                : integer;
  CurrentConfigFile                     : TCFGType;

implementation

uses
   uBandFrequency, // DefaultFreqMemory, TFreqMemoryType
   SyncObjs,       // TCriticalSection -- the udp client's lock
   uPortAddress,   // TPortKind -- see the radio port kind accessors
   uSettingsModel, // Settings.My -- the station's own facts
  uAppPaths,     // ShippedDomFilePath -- shipped data
  uCFG,
  MainUnit,
  uRadioPolling,
   uHostResolve,   // ResolveHostForConnect -- a UDP destination named by host, issue 148
   uUDPBroadcaster,
   uUDPBroadcastConfig,
   uTR4WConfigFile,
   uRotatorControl,   // OpenRotatorPorts -- the library opens its own ports
   uRadioConfigApply, // RadioLibraryConnectAtStartup -- issue 286
   uContestFileKind,  // a .db chosen as the contest must not be line-parsed
   (* ContestIdentity(Contest).CQExchangeDefault and the station it is
      handed -- tSetupExchangeNumbers (M7a). *)
   uContestRegistry,
   uContestBase,      (* EXCHANGE_MESSAGE *)
   uAppStrings,       // the config-load notice and box (issue 444)
   {$IFNDEF WINDOWS}
   (* WinKeySettings -- the WinKeyer's port, for the issue 423 clash report.
     Gated with its only use so the Windows unit graph and name resolution
     are untouched. *)
   uWinKey,
   {$ENDIF}
   uContestFactory;
   (* uContestSession STOOD HERE for the session's kinds; the last one this
      unit read, the domestic kind's DoingDomesticMults, is the contest's
      answer since M11 S6 part 2 (LOGEDIT.DoingDomesticMults). *)

var
  logger: TLogLogger;

(* ~~RestoreCFGPasswordCase~~ -- DELETED 2026-09-19 WITH THE INI READ.

  It was the second pass over tr4w.ini: the first pass upper-cases a whole
  line before splitting it, so a password or any TCaseSensitiveText value
  arrived shouting, and this re-read the same file with UpperCase=False and
  put the operator's own capitalisation back onto the settings object.

  It ran for cfgINI AND NOTHING ELSE -- passwords were never in a contest
  .cfg -- so removing ReadInConfigFile(cfgINI) from startup left it with no
  caller at all. It is also the one thing the ini read still did that reached
  Settings directly, bypassing CheckCommand's aApplyJSONOwned guard; see the
  note at the removed call in uProgramMain for the measurement.

  THE CASE PROBLEM IT WORKED AROUND DOES NOT EXIST IN THE CONVERTER.
  tr4wconvert reads the ini through TIniFile, key by key, which never touches
  the value's case -- so the shape that needed a second pass is gone rather
  than unhandled. *)

procedure PushLogFiles(var LastPushedLogName: Str20);

{ This procedure will take the current active log file and create a
  backup file with the filename PLOG###.BAK.  ## is intially 01, and
  then increments each time.  The active log file is removed. }

//var
//  FileNumber                            : integer;
//  TempString                            : Str20;

begin
  {
    FileNumber := 0;

    repeat
      Str(FileNumber, TempString);
      while length(TempString) < 3 do
        TempString := '0' + TempString;

      TempString := 'PLOG' + TempString + '.BAK';

      if not FileExists(TempString) then
      begin
        RenameFile(LogFileName, TempString);

        LastPushedLogName := TempString;
        Exit;
      end;

      inc(FileNumber);

    until FileNumber > 1000;

    showmessage('Unable to create backup file!!');
    halt;
   }
end;

function ConfigurationOkay: boolean;
begin
{$IF MAKE_DEFAULT_VALUES = TRUE}
  Result := True;
  Exit;
{$IFEND}

  ConfigurationOkay := False;

  if Settings.My.Call = '' then
     begin
     showwarning(TC_NOCALLSIGNSPECIFIED);
     Exit;
     end;
{
  if Settings.Log.BackupFrequency > 0 then
    if FloppyFileSaveName = '' then
    begin
      showwarning(TC_NOFLOPPYFILESAVENAMESPECIFIED);
      Exit;
    end;
}
  ConfigurationOkay := True;
end;

procedure TryRunPaddleAndFootSwitchThread;
begin

(* THE CONTROL-PORT BRANCH IS GONE (2026-09-08), and it never ran.

  It tested `Radio1.tCATPortHandle <> THandle(-1)`. That handle was
  assigned in two places, both to THandle(-1), and nothing ever
  opened it -- so the paddle and foot switch could never come off the radio's
  control port, whatever `USE CONTROL PORT` was set to. The field is deleted;
  see logradio. *)

  (* AND THE LPT BRANCH IS GONE TOO (2026-09-13), which leaves this routine
    with nothing to do.

    Both arms opened a parallel port -- one for the foot switch, one for the
    paddle -- and started the polling thread that read their contacts off the
    LPT status lines.  With the parallel port removed there is no port to
    open and no contacts to read; a YCCC box reports its own paddle over
    OTRSP, on its own thread.

    THE ROUTINE IS KEPT AND EMPTY rather than deleted, because its CALLER is
    the startup sequence and the question "does anything still start the
    paddle thread" should have a visible answer here rather than being
    inferred from an absence. *)

end;

{$IFNDEF WINDOWS}
(* ISSUE 423: two consumers of one device node, logged.  See the call site.
  The rotators are not in this list: each opens its own port and a second open
  of the same node is reported by uRotatorControl.OpenPortFor. *)
procedure ReportPortClashesOffWindows;
const
   OWNERS: array[0..4] of string =
      ('radio 1 CAT', 'radio 2 CAT', 'radio 1 keyer', 'radio 2 keyer', 'WinKeyer');
var
   names: array[0..4] of string;
   first, second: Integer;
begin
   names[0] := '';
   names[1] := '';
   names[2] := '';
   names[3] := '';
   names[4] := '';
   if Radio1.CATPortKind = pkSerial then
      begin
      names[0] := EffectiveDeviceName(Radio1.tCATPortName, Radio1.tCATPortType);
      end;
   if Radio2.CATPortKind = pkSerial then
      begin
      names[1] := EffectiveDeviceName(Radio2.tCATPortName, Radio2.tCATPortType);
      end;
   if Radio1.KeyerPortKind = pkSerial then
      begin
      names[2] := EffectiveDeviceName(Radio1.tKeyerPortName, Radio1.tKeyerPort);
      end;
   if Radio2.KeyerPortKind = pkSerial then
      begin
      names[3] := EffectiveDeviceName(Radio2.tKeyerPortName, Radio2.tKeyerPort);
      end;
   if WinKeySettings.wksWinKey2Enable and
      (PortKindOf(WinKeySettings.wksWinKey2PortName,
                  WinKeySettings.wksWinKey2Port) = pkSerial) then
      begin
      names[4] := EffectiveDeviceName(WinKeySettings.wksWinKey2PortName,
                                      WinKeySettings.wksWinKey2Port);
      end;

   if FirstPortClash(names, ['', '', 'keyer', 'keyer', ''], first, second) then
      begin
      logger.Error('[Startup] %s and %s are both configured on %s. This system '
                   + 'does not stop two programs or two devices sharing a serial '
                   + 'port; the two will corrupt each other''s traffic. Give each '
                   + 'its own port.',
                   [OWNERS[first], OWNERS[second], names[first]]);
      end;
end;
{$ENDIF}

procedure CheckAndInitializeSerialPorts;
begin

  // THE ROTATOR LIBRARY OPENS ITS OWN PORTS. This opened ONE port -- the one
  // named by the legacy ActiveRotatorPort key -- at a baud rate chosen by asking
  // what type of rotator it was. A library rotator on any other port therefore
  // never turned, silently, and a second rotator could not work at all.
  // uRotatorControl now opens the port each LIVE rotator names, and the driver
  // states its own baud rate.
  //
  // ConfigureRotators has already run by this point (tr4w.lpr:974; this routine
  // is reached from :1091) and seeds itself from ActiveRotatorType/Port when the
  // library is empty, so a station that has never opened the Rotators page is
  // unaffected.
  OpenRotatorPorts;
 

  // A hand-edited config can point BOTH radios at the same serial port; the
  // second open would just fail and that radio would look dead ("bad cable").
  // Make the outcome deterministic and SAY it: RADIO ONE keeps the port,
  // RADIO TWO's CAT is disabled for this session, and the operator is told
  // which port collided.  (The radio dialog also warns at Apply time --
  // uCAT.WarnIfPortConflict -- so this only fires for configs edited by hand.)
  (* COMPARED BY DEVICE NAME, NOT BY ORDINAL, and that is not tidiness.

    An ordinal comparison is wrong in BOTH directions once a port can be named
    by a device node.  Two radios on /dev/ttyUSB0 and /dev/ttyUSB1 both have
    the ordinal NoPort, so it would declare a conflict that does not exist and
    silently disable the second radio.  And two radios genuinely on the same
    node would compare equal only by accident.

    EffectiveDeviceName is the same rule the open path uses, so what is
    compared here is exactly what would be opened. *)
  if (Radio1.CATPortKind = pkSerial) and
     (Radio2.CATPortKind = pkSerial) and
     (* UnicodeSameText, not SameText: SysUtils is compiled with String =
       AnsiString and this unit is UnicodeString, so the plain one narrows both
       arguments and the build counts that.  A device name is ASCII either
       way -- written down rather than left to the compiler. *)
     (* SameDeviceName: case-insensitive on Windows, as before; a Unix path
       is case-sensitive, as the OS is. *)
     SameDeviceName(EffectiveDeviceName(Radio1.tCATPortName, Radio1.tCATPortType),
                    EffectiveDeviceName(Radio2.tCATPortName, Radio2.tCATPortType)) then
     begin
     showwarning(SysUtils.Format(TC_PORT_CONFLICT_STARTUP,
        [EffectiveDeviceName(Radio1.tCATPortName, Radio1.tCATPortType)]));

     (* BOTH FIELDS, or the radio is not disabled.  Clearing the ordinal alone
       leaves the NAME set, and CATPortKind reads the name first -- so radio
       two would still be serial, still open the port, and the warning would
       have told the operator it had been turned off. *)
     Radio2.tCATPortType := NoPort;
     Radio2.tCATPortName := '';
     end;

  {$IFNDEF WINDOWS}
  (* EVERY OTHER CLAIM ON ONE DEVICE, OFF WINDOWS ONLY (issue 423).  On Windows
    the second open of a COM port fails, so a clash announces itself as a dead
    device.  A Unix open of /dev/ttyUSB0 has no such exclusivity: both opens
    succeed and the two readers steal each other's bytes, silently.  So it is
    found from the configuration and LOGGED with both owners.  Both radios'
    CPU keyer ports share the group 'keyer' -- one keying line for two radios
    is a supported arrangement, and LOGK1EA opens it once. *)
  ReportPortClashesOffWindows;
  {$ENDIF}

  (* THE ACTIVE PROFILE DECIDES (issue 286). Skipping leaves both slots
    configured and closed; Activate and Reset Radio Ports open them, and
    neither asks this flag. Only the radios: the rotators above and the keyer
    below are not the profile's start-up choice. *)
  if RadioLibraryConnectAtStartup then
     begin
     Radio1.CheckAndInitializePorts_ForThisRadio;
     Radio2.CheckAndInitializePorts_ForThisRadio;
     end
  else
     begin
     logger.Info('[Startup] radios not connected -- the active profile does not connect at startup');
     end;

end;

// Loads the UDP settings and hands them to the broadcaster as one coherent
// set.  Separate from SendUDPPayload only because the two answer different
// questions: this one is "what did the operator configure", that one is "how do
// the bytes leave".
procedure ConfigureUDPBroadcastFromLibrary;
var
   cfg: TUDPBroadcastConfig;
   settingsDir: string;
begin
   // The json path from uTR4WConfigFile, which owns that file; the ini path is
   // still derived here because no unit owns tr4w.ini in the same way.
   settingsDir := ExtractFilePath(CharBufferText(TR4W_INI_FILENAME));
   cfg := LoadUDPForStartup(TR4WConfigFileName, settingsDir + 'tr4w.ini');
   try
      UDPBroadcaster.Configure(cfg);   // takes a copy
   finally
      cfg.Free;
   end;
end;

var
   gUdpLock: TCriticalSection;   // created with the udp client, below

// The transport the broadcaster calls.  It lives here because `udp` does, and
// it is the ONLY place that knows both the socket and the broadcaster.
procedure SendUDPPayload(const aAddress: string; const aPort: integer;
                         const aPayload: AnsiString);
var
   dialAddress: string;
begin
   if udp = nil then
      begin
      Exit;
      end;
   (* ONE THREAD AT A TIME ON THE INDY CLIENT, which is not for sharing.
     The QSO dispatcher thread is the only sender in normal running; the other
     caller is the Test button of the UDP destination dialog (an operator
     asking a question, on the main thread), which therefore waits behind a
     send already in progress. *)
   (* THE DESTINATION'S NAME, through the platform resolver at EVERY send
     (uHostResolve, issue 148; Windows is unchanged, a literal address makes no
     lookup). DELIBERATELY NOT CACHED (NY4I): a stale address over UDP fails
     silently, and the operating system's resolvers already cache with real
     TTLs. BEFORE the lock, because the lookup touches no shared state and a
     slow one must not hold the Test button behind the dispatcher more than it
     has to. A name that will not resolve raises, with the host in the message,
     out of this transport: TUDPBroadcaster contains it per destination, logs it
     with the address and port, and goes on to the next. The lookup is inside
     the broadcaster's timed region, so its slow-send warning still means what it
     says. *)
   dialAddress := ResolveHostForConnect(aAddress);

   gUdpLock.Enter;
   try
      udp.BroadcastEnabled := True;
      udp.Send(dialAddress, aPort, aPayload);
   finally
      gUdpLock.Leave;
   end;
end;

procedure SetUpGlobalsAndInitialize;
var
  (* THE DOMESTIC FILE'S PATH, AS A STRING -- 2026-10-01.

    It was a character buffer because ResolveDataFileInPlace rewrote it in
    place. uAppPaths.ShippedDomFilePath returns the resolved path, so nothing
    here writes into a buffer any more and the path is text, as a path is. *)
  domPath                               : string;
begin

  { GetTickCount64 -- StartCPU is QWord, see MainUnit. }
  StartCPU := GetTickCount64;
  gUdpLock := TCriticalSection.Create;
  udp := TIdUDPClient.Create(nil); // ny4i Issue #99
  // The broadcaster owns WHETHER and WHERE; this unit owns the socket, so it
  // hands over the transport once the socket exists.  Keeping Indy out of
  // uUDPBroadcaster is what lets its enable and port rules be unit-tested
  // against a recording stub instead of a network trace.
  UDPBroadcaster.SetTransport(SendUDPPayload);
  ConfigureUDPBroadcastFromLibrary;

//  if TempDomesticQTHDataFileName <> nil then
//    TF.Format(DomQTHDataFileName, '%sDOM\%s.DOM', TR4W_PATH_NAME, TempDomesticQTHDataFileName);

  (* A .DOM BESIDE THE LOG OVERRIDES THE SHIPPED ONE, AND THAT IS A FEATURE.

     The shipped files -- target\dom\*.dom, installed by full.nsi's "Domestic
     multiplier files" section -- are program RESOURCES, in the same category as
     CTY.DAT and TRMASTER.DTA. They are not specific to a contest, an operator or
     a date. TR4W never writes the override; an operator places it deliberately.

     WHY IT EXISTS, from NY4I, 2026-09-02: "we have had to make changes over the
     years to a DOM. Contest operators are hesitant to upgrade especially right
     before a contest. So changing an entry in a single DOM file is less risk
     than installing the latest version with the new DOM file."

     That is the whole justification and it is an operational one, not a
     technical one. A section gets renamed a fortnight before a contest; the fix
     is one line in one file, and the alternative is asking somebody to install a
     new build of their logger days before they use it in anger. Nobody sensible
     does that.

     SO IT SURVIVES THE MOVE TO A SINGLE .db ARTIFACT. Whatever replaces this --
     a domestic table in the log, most likely, so the override travels with the
     contest instead of relying on a filename convention -- has to keep the
     property that MATTERS: correcting one entry must not require upgrading the
     program. A design that only lets the shipped file be replaced by a new
     install has thrown the feature away while appearing to keep it. *)
  if Settings.Contest.DomesticFilename <> '' then
     begin
     if fileexists(TR4W_DOM_FILENAME) then                       // 4.100.2
        begin
        domPath := CharBufferText(TR4W_DOM_FILENAME);
        end
      else
         begin
         (* uAppPaths.ShippedDomFilePath, NOT '%sdom\%s' -- 2026-09-20,
           and one composition for all three dom readers since 2026-10-01.

           The literal spelled the separator for Windows, leaving the
           resolver to undo it everywhere else -- and it can only manage
           that when every component of the result exists. Given a path
           already correct for this platform, the resolver is left with the
           one job it is for: matching the CASE of a shipped file. *)
        domPath := ShippedDomFilePath(string(Settings.Contest.DomesticFilename));
         end;
      (* THE RESOLVED PATH IS NOT WRITTEN BACK -- 2026-09-20.

        It used to be, and that is how an absolute path reached a contest
        .db: this setting is contest-scoped, so CaptureConfiguration stored
        whatever it held, and the next launch composed the line above around
        the previous launch's answer. See the property's own note in
        uSettingsModel; the setting holds the NAME and this local holds the
        only path, for as long as it takes to open the file.

        LoadInDomQTHFile IS HANDED domPath. It took a PAnsiChar until
        2026-09-15, and PAnsiChar of a property is the address of a
        TEMPORARY -- the compiler accepts it and the pointer dangles at the
        end of the statement. It takes a string now. *)
      if not DomQTHTable.LoadInDomQTHFile(domPath) then
         begin
         (* THE WINDOW SAYING WHY WAS ALREADY SHOWN (UnableToFindFileMessage);
           the log did not, so a run that simply vanished after OK left nothing
           to read -- seen by the GUI harness 2026-11-15, exit code 0 and no
           line.  The contest cannot be opened without its domestic file. *)
         logger.Error('[LogCfg] the domestic file %s could not be loaded -- ' +
                      'this contest cannot be opened without it, so the ' +
                      'program is exiting', [domPath]);
         halt;
         end;
     end;


  //wli  if DVPEnable then
  begin
    //         WriteLn('DVP Initialization in process...');
    DVPInit;
  end;

//  ActiveRadio := RadioOne;
//  InactiveRadio := RadioTwo; {KK1L: 6.73}

//  TotalQSOPoints := 0;

  (* A QSO COUNT WITH NO ENABLE WOULD DO NOTHING, so setting the count
    raises the flag. This is a derivation, not a second owner: the
    setting stays operator-settable and this only turns it on. *)
  if Settings.Operating.AutoTimeIncrement <> 0 then
     begin
     Settings.Operating.IncrementTimeEnable := True;
     end;

  (* The four Doing*Mults flags were derived here, once -- M11 S2 made them
    ContestSession's own answers, computed from the kinds (plan F9). *)

  //  NumberDifferentMults := 0;

  {KK1L: 6.68 This may need to change to something like...don't know. It works as is.  }
  {IF (DoingDomesticMults)AND                                                          }
  {   ((DomesticQTHDataFileName <> '') OR (ActiveDomesticMult = WYSIWYGDomestic)) THEN }

  if DoingDomesticMults then                              // Gav 4.44.8      Display remaining domestic Mults
     begin
     if RemainingMultDisplay = rmNoRemMultDisplay then
        begin
        RemainingMultDisplay := rmDomestic;
        end;
     inc(NumberDifferentMults);
     end;

  if DoingDXMults then
     begin
     inc(NumberDifferentMults);
     if RemainingMultDisplay = rmNoRemMultDisplay then
        begin
        RemainingMultDisplay := rmDX;
        end;
     end;

  if DoingZoneMults then
     begin
     inc(NumberDifferentMults);
     if RemainingMultDisplay = rmNoRemMultDisplay then
        begin
        RemainingMultDisplay := rmZone;
        end;
     end;

  if DoingPrefixMults then
     begin
     inc(NumberDifferentMults);
     if RemainingMultDisplay = rmNoRemMultDisplay then
        begin
        RemainingMultDisplay := rmPrefix;
        end;
     end;

  LoadSpecialHelloFile;

  //   !!! ����� �� ���� ������ ��� ���� ���
  //��������� ptt �  ����������
  {
    if DDXState <> Off then
    begin
      RadioOneKeyerOutputPort := NoPort;
      RadioTwoKeyerOutputPort := NoPort;
    end;
  }

  {Before restart.bin load}
  Move(DefaultFreqMemory, FreqMemory, SizeOf(TFreqMemoryType));

  Sheet.SheetInitAndLoad;
  LoadBandMap;
  DisplayContestTitle;

  if CurrentOperator[0] = #0 then  // ny4i Issue #97
     begin
     (* The operator defaults to the callsign being used. StrPLCopy fills a
       fixed AnsiChar array, so the text is encoded on the way in. *)
     SetCharBuffer(CurrentOperator, Settings.My.Call);
     end;

  CheckAndInitializeSerialPorts;
  InitializeKeyer;
//  ActiveKeyerPort := ActiveRadioPtr.tKeyerPort;
//  tActiveKeyerHandle := ActiveRadioPtr.tKeyerPortHandle;

  TryRunPaddleAndFootSwitchThread;
  MonitorTone := CWToneNow;

//  ActiveBand := ActiveRadioPtr.BandMemory;
//  ActiveMode := ActiveRadioPtr.ModeMemory;

  DisplayCodeSpeed;
  Str(Radio1.SpeedMemory, SpeedString); {KK1L: 6.73 Initialize SpeedString for ALT-D use.}
  // SetSpeed(CodeSpeed);  // ny4i Issue 153 Not necessary as SetUpToSendOnActiveRadio is called and sets the speed

  if Settings.Cw.AutoSendCharacterCount > 0 then
     begin
     AutoSendEnable := True;
     DisplayAutoSendCharacterCount;
     end;
{
  if ReadInLog then
  begin
    Settings.AutoDupe.EnableCq := False;

    if CWToneNow = 0 then
    begin
      FlushCWBufferAndClearPTT('LogCfg: config reload');
      CWEnabled := False;
    end;
  end;
}
//  K5KA.AltDString := '';
//  K5KA.State := KAIdle;
//  MarkTime(RITCommandTimeStamp);


end;

function LoadInSeparateConfigFile(FileName: ShortString; var FirstCommand: boolean; Call: CallString): boolean;

var
  ConfigRead                            : Text;
  FileString                            : ShortString;
  LineNumber                            : integer;

begin
 //n4af 4.36.3 ADDED FUNCTION
  LoadInSeparateConfigFile := False;
  LineNumber := 1;

  GetRidOfPrecedingSpaces(FileName);

   if OpenFileForRead_old(ConfigRead, FileName) then         // ADDED 4.36.3
 //if tf.topenFileForRead(h, FileName) then

      begin
      while not Eof(ConfigRead) do
         begin
         ReadLn(ConfigRead, FileString);

         if StringHas(UpperCase(FileString), 'MY CALL') and (Call <> '') then
            begin
            FirstCommand := False;
            Continue;
            end;

         if not ProcessConfigInstruction(FileString, FirstCommand) then
            begin
            //        WriteLn;
            //        WriteLn('INVALID STATEMENT IN ', FileName, '!!  Line ', LineNumber);
            //        WriteLn(FileString);
      // Issue #997: asm wsprintf-push -> TF.Format. Args pushed cdecl-reverse;
      // format is %s(FileName) / %u(LineNumber) / %s(FileString).
      showwarning(SysUtils.Format(AnsiString(LclText(TC_INVALIDSTATEMENTIN)), [FileName, LineNumber, FileString]));
      Exit;
            end;

         inc(LineNumber);
         end;

     Close(ConfigRead);
     LoadInSeparateConfigFile := True;
      end   
  
  else
     begin
     // Issue #997: asm wsprintf-push -> TF.Format.
     showwarning(SysUtils.Format(AnsiString(LclText(TC_UNABLETOFIND)), [FileName]));
     Exit;
     end;
 // n4af }
end;

(* ~~FileHasCommands~~ -- DELETED 2026-09-19 WITH THE INI READ.

  It answered "is this tr4w.ini worth opening" so an inert file was not
  announced at every start. Nothing opens tr4w.ini at startup any more, so
  the question has no asker: the converter reads the file because it was
  asked to, whatever is in it.

  AND NO DETECTOR REPLACES IT. An in-program "you still have an ini" check
  was written and withdrawn the same day -- NY4I: "it frankly kept getting
  in the way and causing confusion". Telling the operator to run the
  conversion once is SETUP's job. *)

(* WHICH FILE A CONFIG PASS READS, AS TEXT.

  This was CFGFilesArray: a typed constant holding the ADDRESSES of the four
  file-name buffers, read back as PAnsiChar -- through StrPas, through an
  implicit conversion into a string parameter, and twice as a raw pointer in
  an argument list. Each buffer is filled by SetCharBuffer, so CharBufferText
  is the read. *)
function CFGFileName(const aType: TCFGType): string;
begin
   Result := '';
   case aType of
      cfgCFG:
         begin
         Result := CharBufferText(TR4W_CFG_FILENAME);
         end;
      cfgINPUT:
         begin
         Result := CharBufferText(TR4W_INPUT_CFG_FILENAME);
         end;
      cfgCommMes:
         begin
         Result := CharBufferText(TR4W_DEFMESSAGES_FILENAME);
         end;
   end;
end;

(* WHAT ONE LOAD SET ASIDE -- see BeginConfigLoadReport in the interface.
  Main thread only: the config files are read at startup. *)
var
  GConfigMemoryLines: integer = 0;
  GConfigUnknownLines: array of string;
  GConfigLoadNotice: string = '';

procedure BeginConfigLoadReport;
begin
   GConfigMemoryLines := 0;
   SetLength(GConfigUnknownLines, 0);
end;

function ConfigLoadMemoryLineCount: integer;
begin
   Result := GConfigMemoryLines;
end;

function ConfigLoadUnknownLineCount: integer;
begin
   Result := Length(GConfigUnknownLines);
end;

function ConfigLoadUnknownLine(aIndex: integer): string;
begin
   Result := '';
   if (aIndex >= 0) and (aIndex < Length(GConfigUnknownLines)) then
      begin
      Result := GConfigUnknownLines[aIndex];
      end;
end;

procedure NoteConfigUnknownLine(aLineNumber: integer; const aText: string);
var
   n: integer;
begin
   n := Length(GConfigUnknownLines);
   SetLength(GConfigUnknownLines, n + 1);
   GConfigUnknownLines[n] := UnicodeFormat(SCfgInvalidStatementLine, [aLineNumber, aText]);
end;

function ConfigMemoryLinesNoticeText(const aFileName: string; aCount: integer): string;
begin
   Result := '';
   if aCount <= 0 then
      begin
      Exit;
      end;
   Result := UnicodeFormat(SCfgMemoryLinesNotLoaded, [aCount, ExtractFileName(aFileName)]);
end;

function ConfigUnknownLinesReportText(const aFileName: string;
                                      const aLines: array of string): string;
var
   i: integer;
begin
   Result := '';
   if Length(aLines) = 0 then
      begin
      Exit;
      end;
   Result := UnicodeFormat(SCfgInvalidStatements, [aFileName, Length(aLines)]);
   for i := 0 to High(aLines) do
      begin
      if i >= CONFIG_UNKNOWN_LINES_SHOWN then
         begin
         Break;
         end;
      Result := Result + #13 + aLines[i];
      end;
   if Length(aLines) > CONFIG_UNKNOWN_LINES_SHOWN then
      begin
      Result := Result + #13 + UnicodeFormat(SCfgInvalidStatementsMore,
                                             [Length(aLines) - CONFIG_UNKNOWN_LINES_SHOWN]);
      end;
end;

function TakeConfigLoadNotice: string;
begin
   Result := GConfigLoadNotice;
   GConfigLoadNotice := '';
end;

(* AFTER ONE FILE IS READ: one Info line and the pending notice for the memory
  lines, and ONE box -- every line in the log -- for the lines not understood. *)
procedure FinishConfigLoadReport(const aFileName: string);
var
   i: integer;
   notice: string;
begin
   if GConfigMemoryLines > 0 then
      begin
      logger.Info('[Config] %s: %d function-key memory lines skipped -- the ' +
                  'memories live in the contest log; Program messages > Import ' +
                  'messages reads them from this file',
                  [aFileName, GConfigMemoryLines]);
      notice := ConfigMemoryLinesNoticeText(aFileName, GConfigMemoryLines);
      if GConfigLoadNotice = '' then
         begin
         GConfigLoadNotice := notice;
         end
      else
         begin
         GConfigLoadNotice := GConfigLoadNotice + ' ' + notice;
         end;
      end;

   if Length(GConfigUnknownLines) > 0 then
      begin
      logger.Warn('[Config] %s: %d lines not understood and ignored',
                  [aFileName, Length(GConfigUnknownLines)]);
      for i := 0 to High(GConfigUnknownLines) do
         begin
         logger.Warn('[Config]   %s', [GConfigUnknownLines[i]]);
         end;
      (* ONE BOX FOR THE FILE. showwarning logs its text too, and shows
        nothing under /EXPORT or with no operator (the unit tests). *)
      showwarning(ConfigUnknownLinesReportText(aFileName, GConfigUnknownLines));
      end;
end;

procedure StartCWSessionFromSettings;
begin
   CWEnabled      := Settings.Cw.Enable;
   CodeSpeed      := Settings.Cw.CodeSpeed;
   StereoPinState := Settings.Cw.StereoPinHigh;
end;

procedure ReadInConfigFile(ConfigFileName: TCFGType);

{ This procedure will read in the config file which contains the
  initial values for several global variables.  This makes it easier to
  restart the program in case of a power failure. }

(* THE CASE-SENSITIVITY NOTE THAT STOOD HERE WENT WITH THE INI READ,
  2026-09-19.  It described the second pass over tr4w.ini that put an
  operator's own capitalisation back after EnumerateLinesInFile had
  upper-cased the whole line; see the note where RestoreCFGPasswordCase
  used to be.  The upper-casing itself is unchanged and still applies to
  the contest .cfg and the common-messages file, neither of which has
  ever carried a password or a case-sensitive value. *)
begin
  (* THE RESETS USED TO BE HERE, AND THAT IS WHAT MADE EVERY US CALLSIGN DX.

    ClearDomesticCountryList ran at the top of this routine, before ANY of the
    early exits below -- before the "this is a .db, not a text .cfg" exit, and
    before the file is known to exist at all. A contest opened as a DATABASE
    therefore had its domestic country list emptied by a read THAT NEVER
    HAPPENED, and nothing repopulated it.

    The New Contest dialog applies CONTEST before startup gets here
    (uNewContest:592), and that is what calls FoundContest and adds K, VE, KH6
    and KL. This routine then wiped them a fraction of a second later.

    NY4I, Linux Mint 2026-09-09, on a contest created by the dialog:

        [Config] ... is a log database, not a text .cfg
        [Domestic] The domestic country list is EMPTY

    NOT A LINUX BUG. It happens wherever a contest is a .db, which is the
    normal case since phase E2 -- Linux is simply where a fresh contest got
    created and looked at. A .cfg contest still works because the read really
    does follow and repopulates.

    A RESET BELONGS WITH THE THING IT PREPARES FOR. Both moved to immediately
    before the parse, so "clear and rebuild" is one operation rather than two
    separated by four early exits. *)
  LineNumberInConfigFile := 0;
  CurrentConfigFile := ConfigFileName;
  (* Per load, before any early exit (issue 444): a file not read sets
    nothing aside. *)
  BeginConfigLoadReport;
  (* A CONTEST FILE THAT IS A DATABASE IS NOT PARSED AS TEXT.

    The operator can now choose a .db in the New Contest dialog -- it is the
    PRIMARY filter there, because a .db is what a contest is. The chosen file
    still arrives in TR4W_CFG_FILENAME, which is correct and is not the bug:
    every other name is derived from that one by STEM, so a .db yields exactly
    the right TR4W_LOG_FILENAME and the right database. The one thing that must
    not happen is feeding those bytes to a line parser.

    SKIPPING THE READ IS THE CORRECT BEHAVIOUR, not damage control. Phase E2
    moved the contest's configuration INTO the log, and uProgramMain calls
    LogStoreApplyContestConfig a few statements after this one -- deliberately
    after, so it overrides. A contest opened as a .db is therefore fully
    configured without this read ever happening. NY4I's own criterion: "when
    done, the .cfg file should not be necessary."

    THE FILE IS ALREADY KNOWN TO BE ONE OF OURS. uProgramMain classified it
    when the name entered the program and stopped for anything else, so the
    only kinds that reach here are a TR4W database and a text config. Asking
    again is cheap and keeps this correct for any future caller that did not
    go through startup.

    cfgCFG ONLY: tr4w.ini and the common-messages file are text by definition
    and are not chosen by the operator. *)
  (* THE tr4w.ini EARLY EXIT THAT STOOD HERE IS GONE -- 2026-09-19.

    It asked FileHasCommands so an inert ini was not opened and not
    announced (NY4I, 2026-09-02: "We also need to stop trying to open
    tr4w.ini").  Startup no longer passes this routine an ini at all --
    cfgINI is not a member of TCFGType any more -- so there is nothing
    left to skip.  The file belongs to tr4wconvert. *)

  if (ConfigFileName = cfgCFG) and
     (ClassifyContestFile(CFGFileName(ConfigFileName)) = cfkTR4WDatabase) then
     begin
     logger.Info('[Config] %s is a log database, not a text .cfg -- the ' +
                 'contest configuration comes from the log itself',
                 [CFGFileName(ConfigFileName)]);
     Exit;
     end;

  (* CLEARED HERE, WHERE THE REBUILD IMMEDIATELY FOLLOWS -- see the note at the
    top of this routine for what happened when these ran before the exits.

    ClearDomesticCountryList: the file about to be parsed is the authority on
    which countries are domestic, so the old set goes first.

    ClearContestCFGCommands: the override tracker is per contest .cfg load, so
    switching contests re-decides which commands that contest claims rather
    than accumulating them across every contest opened this session. *)
  if ConfigFileName = cfgCFG then
     begin
     ClearDomesticCountryList;
     ClearContestCFGCommands;
     end;

  logger.Info('[Config] Loading %s', [CFGFileName(ConfigFileName)]);
  (* AS STRINGS (issue 302): EnumerateLinesInFile cut every line at 255
    bytes, so a long .cfg value was shortened before anything read it. *)
  EnumerateTextLinesInFile(CFGFileName(ConfigFileName), EnmuCFGFile, True);
  FinishConfigLoadReport(CFGFileName(ConfigFileName));

  // CW-state desync fix: the 'CW ENABLE' config command writes only Config.CWEnable,
  // but the actual transmit gate (SendCrypticCWString) and the Alt-K toggle
  // (SetCWState) key off CWEnabled, while the speed display ORs the two.  With
  // nothing syncing them, "CW ENABLE = FALSE" left CWEnabled at its True
  // default -- so the display showed "WPM" yet no CW was sent until two Alt-K
  // toggles reconciled both.  Mirror the configured value into the runtime gate
  // after every config read so the two can never start out of step.  Issue 487
  // deleted Config.CWEnable: CWEnabled is assigned in StartCWSessionFromSettings.

  (* AND THE SAME MIRROR FOR THE OTHERS, 2026-09-14. Weight, Farnsworth enable
    and Farnsworth speed were removed from it 2026-12-17: the keyer reads
    Settings.Cw directly, because a copy made only here never saw a change
    saved in Preferences (NY4I). The rest still have a live copy.

    Each of these is two things wearing one name: what the operator CONFIGURED
    and what the session is doing right now. The speed keys nudge WPM and
    Alt-K toggles the gate -- both write the GLOBAL and must not write the
    setting back, or one message's nudge becomes tomorrow's starting speed.

    So the settings are copied into the live globals here, once per config
    read, exactly as CW ENABLE has been since the desync fix above. Their CFGCA
    rows wrote the globals directly, which is why there was nowhere to keep the
    configured value. *)
  (* ISSUE 487: CW TONE has no copy any more (LogCW.CWToneNow reads it) and
    Config.CWEnable is gone. These three are the SESSION's starting values;
    a later CHANGE of the setting is pushed into them by uSettingsEffects
    (LogCW.ApplySavedCWEnable / ApplySavedCodeSpeed, SetStereoPinState). *)
  StartCWSessionFromSettings;

  (* THE CONFIGURATION IS NOT COMPLETE HERE, SO IT IS NOT CHECKED HERE.

    This halted the program if Settings.My.Call was empty after reading the contest .cfg
    -- halfway through assembling the configuration, with the common messages
    and the log's own settings still to come. That was harmless while the .cfg
    was the last word on a contest. It is not now: the log carries the contest's
    configuration, and a .cfg that no longer holds MY CALL is the intended end
    state, not an error.

    ConfigurationOkay is called from uProgramMain once every source has
    contributed. Same check, same halt, asked when the answer means something. *)
  // (moved) if ConfigFileName = cfgCFG then if not ConfigurationOkay then halt;
end;

procedure LookForCommands(var ContestConfigFileTitle: Str20);

var
  Result, ParameterCount                : integer;
  LastPushedLogName                     : Str20; {KK1L: 6.71}
  TempString                            : Str40;

begin
  PacketFile := False;
   for ParameterCount := 1 to ParamCount do
      begin


      if UpperCase(ParamStr(ParameterCount)) = 'BANDMAP' then
         begin
         FakeBandMap := True;
         end;

      if UpperCase(ParamStr(ParameterCount)) = 'DEBUG' then
         begin
         DebugFlag := True;
         logger.Level := Debug;
         end;

       if UpperCase(ParamStr(ParameterCount)) = 'TRACE' then
          begin
          DebugFlag := True;
          logger.Level := Trace;
          end;

      if UpperCase(ParamStr(ParameterCount)) = 'FOOTSWITCHDEBUG' then
         begin
         FootSwitchDebug := True;
         end;


      if UpperCase(ParamStr(ParameterCount)) = 'NETDEBUG' then
         begin
         NetDebug := True;
         end;

      if UpperCase(ParamStr(ParameterCount)) = 'PACKET' then
         begin
         FakePacket := True;
         end;

      if UpperCase(ParamStr(ParameterCount)) = 'PACKETFILE' then
         begin
         WriteLn('Opening ', ParamStr(ParameterCount + 1), ' as a packet file to process.');
         end;

      if UpperCase(ParamStr(ParameterCount)) = 'PACKETINPUTFILE' then
         begin
         Packet.PacketInputFileName := ParamStr(ParameterCount + 1);

         if StringIsAllNumbers(ParamStr(ParameterCount + 2)) then
            begin
            TempString := ParamStr(ParameterCount + 2);
            ValChecked(TempString, PacketInputFileDelay, Result);
            end;
         end;

      if UpperCase(ParamStr(ParameterCount)) = 'READ' then
         begin
         //      ReadInLog := True;
               ReadInLogFileName := ParamStr(ParameterCount + 1);
                   ////{WLI}            Inc (ParameterCount);
         end;

        {KK1L: 6.71 Added as a multiplier and dupe check}

      if UpperCase(ParamStr(ParameterCount)) = 'RESCORE' then
         begin
         PushLogFiles(LastPushedLogName);
         ReadInLogFileName := LastPushedLogName;
         WriteLn('Ready to rescore ', ReadInLogFileName, '!');
         end;

      // RADIODEBUG / SERIALDEBUG / TALKDEBUG were removed with the COM<n>IN.BIN /
      // COM<n>OUT.BIN writers they enabled.  Those predate Log4D; CAT tracing is
      // now DEBUG LOG LEVEL = TRACE, which logs both directions with timestamps.


      end;
end;

procedure tSetupExchangeNumbers;
var
  tCQExchange, tSPExchange              : ShortString;
begin


  (* THE CONTEST'S OWN DEFAULT -- M7a, 2026-10-02. Every contest that has a
    class states its default as TContestBase.CQExchangeDefault (the base
    offers ''); a classless contest is asked too, through the plain
    TContestBase that is its identity, and gets ''. The `case` that named the
    classless contests went with its last, the UA4W Championship's
    (2026-10-14). The repeat S&P exchange is its sibling,
    RepeatSPExchangeDefault (M7b, the EU Sprints' arm); the base offers ''
    there too. *)
  tSPExchange := UTF8Encode(ContestIdentity(Contest).RepeatSPExchangeDefault(CurrentStation));
  tCQExchange := UTF8Encode(ContestIdentity(Contest).CQExchangeDefault(CurrentStation));

{
  case Contest of
    CQWWRTTY:
      begin
        tCQExchange := UTF8Encode(' 599 ' + Settings.My.Zone + ' ' + Settings.My.Zone);
      end;

    CUPRFDIG:
      begin

      end;
  end;
  Settings.Messages.CqExchangeCw := tCQExchange;
  Settings.Messages.SpExchangeCw := tCQExchange;
  Settings.Messages.RepeatSpExchangeCw := tCQExchange;
  Settings.Messages.CqExchangeCwNameKnown := tCQExchange;
  Exit;
}

  if Settings.Messages.CqExchangeCw = '' then
     begin
     Settings.Messages.CqExchangeCw := tCQExchange;
     end;

  (* A contest that wrote no message still states what it sends (issue 577). *)
  if (Settings.Messages.CqExchangeCw = '') and (ContestClassFor(Contest) <> nil) then
     begin
     Settings.Messages.CqExchangeCw := EXCHANGE_MESSAGE;
     end;

  if Settings.Messages.SpExchangeCw = '' then
     begin
     Settings.Messages.SpExchangeCw := '_@_' + Settings.Messages.CqExchangeCw;
     end;

  if Settings.Messages.RepeatSpExchangeCw = '' then
     begin
     Settings.Messages.RepeatSpExchangeCw := tSPExchange;
     end;

  if Settings.Messages.CqExchangeCwNameKnown = '' then
     begin
     Settings.Messages.CqExchangeCwNameKnown := tCQExchange;
     end;
end;

procedure EnmuCFGFile(var FileString: string);
var
  (* STRINGS, NOT ShortStrings (issue 302): the name and the value of a line
    of any length. The spaces-and-tabs trim is the GetRidOf... pair's. *)
  ID                                    : string;
  CMD                                   : string;
 begin
  if FileString = '' then
     begin
     Exit;
     end;

  // Lines whose FIRST character (column 1, before any spaces are stripped) is a
  // comment/section marker are ignored:  ;  and  #  are comments,  [  is a
  // section header,  _  is an internal marker.  Kept in sync with the same test
  // in RestoreCFGPasswordCase so both passes treat comments identically.
  if (FileString[1] = ';') or (FileString[1] = '#') or
     (FileString[1] = '[') or (FileString[1] = '_') then
     begin
     Exit;
     end;

  FileString := TrimSpacesAndTabs(FileString);

  ID := TrimSpacesAndTabs(PrecedingString(FileString, '='));
  CMD := TrimSpacesAndTabs(PostcedingString(FileString, '='));

  if ID = '' then Exit;

  inc(LineNumberInConfigFile);

  // Issue #997: removed a no-op `if cfgINI then if line > 155 then asm nop end`
  // (a debugger breakpoint anchor; no runtime effect).

  if CurrentConfigFile = cfgCFG then
     begin
     if (LineNumberInConfigFile = 1) and (ID <> 'MY CALL') then
        begin
        showwarning(TC_THEFIRSTCOMMANDINCONFIGFILEMUSTBE);
        halt;
        end;
     end;

  (* A FUNCTION-KEY MEMORY LINE IS COUNTED AND SKIPPED (issue 444). The
    memories live in the contest log; Program messages > Import messages
    reads them from this file. BEFORE NoteCommandFromContestCFG, so a memory
    name is never recorded as the contest's command, and before CheckCommand,
    which no longer knows these names (its memory arm went 2026-09-14) and
    refused each one with a modal box. A name the settings object owns is
    never taken for one: the parser is lenient (it reads only the bank, the
    mode letter and the key), and a real setting must not vanish here. *)
  if IsMessageMemoryName(ID) and not CommandIsJSONOwned(ID) then
     begin
     inc(GConfigMemoryLines);
     Exit;
     end;

  if CMD = 'SPACE' then
     begin
     CMD[1] := ' ';
     end;
   if cmd = 'FM' then
      begin
      CMD := 'FM';
      end;
  // A MIGRATED SETTING NAMED IN THE CONTEST .cfg IS APPLIED HERE, AND WINS.
  //
  // csJSON makes CheckCommand inert for the config loader -- that is the point,
  // and it is why an ini line for a migrated setting is correctly ignored
  // (NY4I: "settings in the ini file that correspond to entries marked csJSON
  // should be ignored"). But the SAME early exit fires for the contest .cfg,
  // which is not the same thing at all: a station preference should not be read
  // from a stale ini, while a contest deliberately asking for LEADING ZEROS must
  // be obeyed. Six real contest configs set that one, both CQ-WPX among them.
  //
  // So for the CONTEST .cfg only, a csJSON row is applied as a trusted caller
  // and recorded. ApplyStoredCommands then skips it, so the station's stored
  // value cannot overwrite the contest's while that contest is loaded.
  //
  // Station defaults <- contest overrides, with the .cfg needing no storage of
  // its own: it only needs to be SEEN.
  (* EVERY command the CONTEST .cfg sets is recorded as the contest's, not only
    the csJSON ones -- phase E3.

    This note was added for a narrower job: stopping ApplyStoredCommands from
    overwriting a contest's csJSON setting with the station's stored value. So
    it only fired for csJSON rows, and "which commands did this contest set"
    was answered correctly for six of them and silently wrongly for everything
    else.

    That is not sufficient once the LOG has to carry the contest. Measured on
    michigan_qp: the .cfg sets MY STATE=WAYN, which is csOwned, so it was never
    noted, was stored as a STATION setting, and was not applied from the log --
    every QSO exported with a sent QTH of "DX" instead of "WAYN".

    The note is now made for every command in the contest file. It is a record
    of PROVENANCE and nothing else; what is done with the value is unchanged
    below. *)
  (* A STATION-ONLY SETTING IN A CONTEST .cfg IS LOGGED AND DROPPED.
    2026-09-19, NY4I.

    DISPLAY LANGUAGE is the case. It could not take effect from here even if
    it were applied -- StartupUILanguage has already chosen the catalogue
    before any .cfg is read -- but applying it WOULD put the contest's value on
    the property, and the next Preferences save would write that into the
    station's settings\tr4w.json for good.

    BEFORE NoteCommandFromContestCFG, deliberately: the value is not the
    contest's, so recording the provenance would be a lie that
    ApplyStoredCommands then acts on.

    ACCEPTED, NOT REFUSED. Falling through to CheckCommand's failure arm puts
    the line in the "not understood" box shown after the read (one box per
    file since issue 444), about a .cfg that is otherwise perfectly good. The same reasoning as
    uCFG.RETIRED_COMMANDS, and the same answer: say it in the log.

    THE MEMBERSHIP IS A PROPERTY OF THE SETTING, not a list here -- see
    TSettingsGroup.IsStationOnly. *)
  if (CurrentConfigFile = cfgCFG) and
     Settings.CommandIsStationOnly(string(ID)) then
     begin
     logger.Warn('[Config] %s is a station setting and cannot be set by a ' +
                 'contest .cfg -- the line is ignored.  Set it in Preferences.',
                 [ID]);
     Exit;
     end;

  if CurrentConfigFile = cfgCFG then
     begin
     NoteCommandFromContestCFG(string(ID));
     end;

  (* ApplyContestStatement, NOT CheckCommand: a station fact such as MY STATE
    or MY ZONE in a contest .cfg is THIS CONTEST'S override and is never
    written into the station's settings (design 7.12). Every other command is
    the CheckCommand(.., True) this always was. *)
  if (CurrentConfigFile = cfgCFG) and CommandIsJSONOwned(string(ID)) then
     begin
     (* ValueForLog: a credential in an old .cfg (SERVER PASSWORD) is never
       written to the log. *)
     if ApplyContestStatement(ID, CMD) then
        begin
        logger.Info('[Config] %s = %s from the contest .cfg -- overrides the stored value for this contest',
                    [ID, Settings.ValueForLog(ID, CMD)]);
        end
     else
        begin
        logger.Warn('[Config] %s = %s in the contest .cfg was REFUSED by CFGCA',
                    [ID, Settings.ValueForLog(ID, CMD)]);
        end;
     end
  else if not CheckCommand(ID, CMD) then
     begin
     // Commands removed in a prior version — log quietly, no dialog
     if (ID = 'HAMLIB RIGCTLD PORT') or
        (ID = 'HAMLIB RIGCTLD IP ADDRESS') or
        (ID = 'HAMLIB RIGCTLD RUN AT STARTUP') then
        begin
        logger.Warn('[LogCfg] Obsolete command ignored (removed): %s', [ID]);
        end
     else
        begin
        (* COLLECTED, NOT SHOWN (issue 444): one box per refused line meant
          54 boxes for one D7 file. ReadInConfigFile shows ONE box for the
          file after the read (FinishConfigLoadReport). The box text is
          built from strings, never pointers: the old per-line box once
          CRASHED here (EConvertError, a PAnsiChar handed to %s; found by
          the golden corpus 2026-09-12). *)
        NoteConfigUnknownLine(LineNumberInConfigFile, FileString);
        end;
     end;

  (* THE DUPLICATE-KEY DETECTOR THAT STOOD HERE IS GONE -- 2026-09-19.

    It flagged a hand-edited key that appeared twice in tr4w.ini,
    where the line loader takes the last occurrence and the Win32
    profile API takes the first, so a duplicate silently reverted on
    restart.  It was gated on CurrentConfigFile = cfgINI and on
    nothing else -- a contest .cfg may legitimately repeat a key --
    and startup no longer reads an ini, so it could never fire.

    The failure it guarded cannot happen through the converter
    either: tr4wconvert reads the ini through TIniFile, which is the
    first-wins side of the disagreement and the only reader. *)
end;

//begin
  //  RemainingMultDisplayMode := NoRemainingMults;
  //  RunningConfigFile := False;

initialization
  logger := TLogLogger.GetLogger('LogCfg');

end.
