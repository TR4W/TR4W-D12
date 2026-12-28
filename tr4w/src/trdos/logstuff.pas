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
unit LogStuff;
{$I ..\tr4w.inc}

{ This unit has a bunch of subroutines that are generic for the logging
  program.  They are stuck here because they can stand alone, or need
  very little VAR interfacing.  This is so they will be out of the way
  and be common to all programs.                                      }

{$IMPORTEDDATA OFF}
interface

uses {Dos, Printer,}
  (* TQsoMyFacts -- a logged QSO's own station, CalculateQSOPoints below
    (log schema 3). FIRST, so every unit after it wins any shared name. *)
  uQsoMyFacts,
  Tree,
  uConfigValues,   // Settings.Cw.SpeedIncrement
  utils_text,
  uCallSignRoutines,
  uCTYDAT,
  TF,
  VC,
  utils_file,
  //Country9,
  ZoneCont,
  LogSCP, {Crt,}
  LogWind,
  LogCW,
  LogDupe,
  LogGrid,
  //  Help,
  LogK1EA,
  LOGDVP,
  LogDom, {SlowTree,}
  LogNet,
  LogRadio,
  (* Messages declared nothing here. MAXWORD is the only Win32 name left and
    LCLType -- already in this clause -- has it, same value (2026-09-08). *)
  IdUDPClient, // ny4i 4.44.9
  IdGlobal, // ny4i 4.44.9
  SysUtils, // ny4i 4.44.9
  StrUtils, // 4.90.11
  uMults,
  (* LCLType, for MAXWORD -- the only thing this unit still wanted from the
    Windows unit.

    THE NOTE THAT STOOD HERE WAS STALE: it said the entry was for
    ListView_DeleteAllItems, because "the previous-dupe window is still a raw
    Win32 list view". That window was converted; there is no ListView_ call
    left in this unit, or anywhere in the program. *)
  LCLType,
  FileUtil,       // CopyFile -- was Windows.CopyFileA (LazUtils, not LazFileUtils)
  uTR4WStrings,
  (* THE CONTEST-BLIND WORD CUTTING, lifted at M5b so the contest classes cut
    an exchange exactly as this unit does -- ParseExchange, the Sweepstakes
    word and its record (SSExchangeType). SSPrec went with it, as
    uExchangeTokens.SweepstakesPrecedences. *)
  uExchangeTokens;

var
  MRC: Str10;
  MyCo: string[14];

const

  { Control Byte Constants for Multi-Multi communications }

  MultiTalkMessage = 1; { TR6.75 - Supported by K1EANetwork }
  MultiPacketReceivedSpot = 2; { No longer used.  Uses 4 all the time }
  MultiPacketMessageToSend = 3;
  MultiPacketReceivedMessage = 4;
  MultiQSOData = 5; { TR6.75 - Supported by CT Network }
  MultiBandMapMessage = 6; { TR6.76 - Supported by CT Network }
  MultiTimeMessage = 7; { TR6.75 - Reception only from CT Network }
  MultiInformationMessage = 8;
  MultiConfigurationMessage = 9; { Not supported on CT Network }

  DefaultTimeToLive = 30;
  LookForDupes = True;
  DoNotLookForDupes = not LookForDupes;

  ProcessedMultiMessageBufferLength = 256;

  (* ChampionshipRFPointsArray WAS HERE. It is uRFChampionshipPoints'
     RFChampionshipPoints now (M6), read by the Championship's two classes.
     The legacy ChampionshipRFMethod arm that also read it was deleted with
     the scoring case at M10 S3, and this unit no longer uses that one. *)

  ZeroZuluOffsetCQZoneArray: array[1..39] of Byte =
    (
    14,
    19,
    16,
    18,
    19,
    17,
    18,
    19,
    18,
    19,
    21,
    19,
    20,
    0,
    1,
    2,
    4,
    6,
    9,
    2,
    4,
    5,
    7,
    8,
    9,
    7,
    8,
    7,
    8,
    10,
    14,
    12,
    0,
    2,
    0,
    0,
    2,
    1,
    3

    );

  ZeroZuluOffsetITUZoneArray: array[1..66] of Byte =
    (
    14,
    16,
    17,
    18,
    19,
    16,
    18,
    19,
    19,
    17,

    19,
    19,
    21,
    19,
    21,
    20,
    23,
    1,
    2,
    4,

    4,
    5,
    6,
    7,
    8,
    9,
    1,
    2,
    3,
    4,

    5,
    6,
    7,
    8,
    9,
    1,
    1,
    3,
    3,
    4,

    5,
    5,
    6,
    8,
    9,
    0,
    1,
    2,
    6,
    8,

    9,
    0,
    3,
    7,
    9,
    12,
    2,
    8,
    10,
    11,

    13,
    13,
    13,
    10,
    10,
    22

    );

type

  FederalOkrugs =
    (
    UnKnownOkrug,
    DalneVostochnyiy,
    Privolzhskiy,
    SeveroZapadniy,
    Sibirskiy,
    Uralskiy,
    Centralniy,
    Yuzhniy
    );

  (* LIFTED TO uExchangeTokens AT M5b with the routine that fills it, so the
    Sweepstakes class reads an exchange the way this parser does. *)
  SSExchangeType = TSweepstakesFields;

  RememberRecord = record
    Frequency: LONGINT;
    Band: BandType;
    Mode: ModeType;
  end;

  RememberRadioType = array[RadioOne..RadioTwo] of RememberRecord;

  HelloRecPtr = ^HelloRec;

  HelloRec = record
    ID: string[6];
    Greeting: string[6];
    NextRecord: HelloRecPtr;
  end;

  EntryArray = array[1..10] of Str20;

  QuickQSLKeyType = (NoQuickQSLKey,
    QuickKey1,
    QuickKey2);

  ParameterOkayModeType = (
    NoParameterOkayMode,
    Standard,
    QSLButDoNotLog,
    QSLAndLog);

  EntryName = (Unknown,
    Number,
    Precedence,
    Call,
    Check,
    Section,
    NumberPrecedence,
    CheckSection,
    NumberPrecedenceCheckSection);

  KeyHistoryRecord = record
    Key: AnsiChar;   (* a function-key code, by ordinal (KeyStamp) *)
    Time: QWord {TimeRecord};   // GetTickCount64
  end;

  DirectionType = (DirectionDown, DirectionUp);

  TwoRadioAction = (CallPutUp,
    SpaceBarPressed,
    F1Pressed,
    F2Pressed,
    FootSwitchWasPressed,
    ReturnPressed,
    EscapePressed,
    ContactDone);

  DualingCQStates = (NoDualingCQs,
    DualGettingExchange,
    DualSendingCQ,
    DualSendingExchange,
    DualSendingQSL,
    SendingDupeMessage,
    WaitingForCallsignInput);

  (* DupeCheckSoundType MOVED to uSettingsModel, 2026-09-13, with its
    spelling table -- it describes a SETTING. *)

  ProcessedMultiMessageRecord = record
    Source: Byte;
    Serial: Byte;
    Check: integer;
  end;

  ProcessedMultiMessageBufferType = array[0..ProcessedMultiMessageBufferLength -
    1] of
    ProcessedMultiMessageRecord;

  ExchangeElementType = (eetUnknown, eetAlpha, eetNumber, eetMixed);

  ParserRecord = record
    prString: string[23];
    prType: ExchangeElementType;
    prInteger: integer;
  end;

  // PaserArrayStatusType = array[0..3] of Byte;

  ParserArrayType = record
    paCount: integer;
    paStatus: array[0..3] of ExchangeElementType;
    paElements: array[0..3] of ParserRecord;
  end;

const
  ParameterOkayModeTypeStringArray: array[ParameterOkayModeType] of string = (
    'NONE',
    'STANDARD',
    'QSL BUT DO NOT LOG',
    'QSL AND LOG'
    );

var
  ParserArray: ParserArrayType;

  SSEx: SSExchangeType;

  //  _showstarttime                        : boolean;
  //  _networktest                          : boolean;

  //  AskIfContestOver                      : boolean = True;
  AutoAltDWindowString: Str20;
  AutoAltDEnable: boolean;
  AutoQSLCount: Byte {= 0};

  BandMapInfoCall: CallString {= ''};
  BeSilent: boolean;

  CallAlreadySent: boolean;
  CallWindowString: CallString {string};
  tCallWindowStringIsDupe: boolean;
  CallWindowEmpty: boolean = True;
  CallsignIsPastedFromBandMap: boolean;
  CallsignIsTypedByOperator: boolean;

  CallsignICameBackTo: CallString;
  ColumnDupeSheetEnable: boolean = False;
  ControlBreakStatus: boolean;

  DebugFlag: boolean;
  DefaultRST: Word;
  DisplayRefresh: integer = 1;
  //  DoingRescore                     : boolean; {KK1L: 6.71}
  DualingCQState: DualingCQStates {= NoDualingCQs};
  DupeInfoCall: CallString;
  DupeInfoCallPrompt: CallString; {KK1L: 6.73}
  DupeSheetFileEnable: boolean;
  DVKPlaying: boolean;
  DVKStartTime: QWord {TimeRecord};   // GetTickCount64

  EscapeDeletedCallEntry: CallString;
  EscapeDeletedExchangeEntry: Str40;
  ExchangeHasBeenSent: boolean;
  { string, not PAnsiChar: its 22 assignments are all TC_ constants, which
    are resourcestrings now. Its one reader tested it against nil and now
    tests for empty -- see MainUnit. }
  ExchangeErrorMessage: string;
  (* WHERE RefuseDomesticQTH LOOKS FOR A PARTY'S IN-STATE FILE -- 2026-10-23.
    Empty, as the program leaves it: the shipped dom directory
    (uAppPaths.DataFilePath). A unit test points it at the tree's
    target/dom, because the test binary's own directory has no dom folder;
    nothing else writes it. *)
  DomesticQTHRefusalDomDir: string = '';
  ExchangeErrorToken: Str40;   // Issue #1010: the offending exchange token, so the caller can place the caret right after it
  ExchangeMemoryFileEnable: boolean;
  (* Str160: see TContestBase.ExchangeEntryMaxLength. *)
  ExchangeWindowString: Str160;
  (* THE EXTERNAL LOGGER'S THREE SETTINGS MOVED, 2026-09-10.

    They are Settings.ExternalLogger.Address / .Port / .Enabled in
    uSettingsModel -- published properties of a class, streamed by RTTI, which
    is what an FPC application would have done from the start.  The defaults
    these typed constants carried moved with them, into that class's
    constructor.

    THIS WAS THE SMALLEST COMPLETE CASE IN THE TREE, which is why it went
    first: three settings, no competing structured store, no contest .cfg
    writes them, no multi-op peer sync, and exactly two reading sites.  The UDP
    and WinKeyer groups look similar by reference count and are not -- both
    already have a structured store of their own, so moving them is a merge of
    two models rather than a migration of one.

    See docs\CFG_ARRAY_ELIMINATION.md. *)

  FakePacket: boolean;
  FakeBandMap: boolean;
  FirstHelloRecord: HelloRecPtr;
  //  FloppyFileSaveName                    : ShortString = 'LOGBACK.TRW';
  ForcedEntry: boolean;
  {KK1L: 6.70 switch used in JCTRL2 to add comments to LOGCFG}


  InactiveRigCallingCQ: boolean;
  InitialExchangePutUp: boolean;
  //  IntercomFileOpen                 : boolean;
  //  IntercomFileWrite                : Text;

  KeyHistory: KeyHistoryRecord;

  //   LastDeletedLogEntry             : Str160;
  tLastLogEntryIsDeleted: boolean;
  //  LastDeletedContestExchange       : ContestExchange;
  LastDisplayedBreakTime: integer = -1;
  LastHelloRecord: HelloRecPtr;
  LastMultiInfoMessageSum: array[BandType, ModeType] of Byte;
  //  LastQSOLogged                    : ContestExchange;


  LogFileRead: Text;

  LookingForCQExchange: boolean;

  //   ModemPortBaudRate               : integer;
  MultiInfoMessageTimeout: TimeRecord;
  MultiplierFileEnable: boolean;
  //  MultiMessageBuffer               : array[1..5] of Str80;
  MultiSerialNumber: integer;
  MultiUpdateMultDisplay: boolean = True;
  (* MultReportMinimumBands DELETED 2026-09-14 -- it is
    Settings.Contest.MultReportMinimumBands now. It had NO READER: the
    declaration and the CFGCA row were the whole of it, so the setting is
    carried rather than withdrawn, per NY4I's ruling on MY IOTA. *)

  NameCallsignPutUp: CallString;

  (* OldCWTone went with Config.CWTone (issue 487): the mute is
    LogCW.CWMonitorMuted and the tone is the setting. *)

  PacketAutoCR: boolean;
  PacketFile: boolean;
  PacketFileRead: file;
  PacketSpotDisable: boolean;
  PacketSpotEditEnable: boolean;
  ParameterOkayMode: ParameterOkayModeType = Standard;
  PartialCallFileEnable: boolean;
  //  PartialCallMultsEnable                : boolean = True;
  //W_L_I  PrinterEnabled: boolean;
  ProcessedMultiMessages: ProcessedMultiMessageBufferType;

  ProcessedMultiMessagesStart: integer;
  ProcessedMultiMessagesEnd: integer;


  QuickQSL: QuickQSLKeyType; { to indicate a quick QSL is desired }
  (* RadioServerTCPPort is GONE (2026-11-01): it moved to the settings
    object in September, nothing ever read it, and RADIO TCP SERVER PORT is
    now a retired name in uCFG.RETIRED_COMMANDS.  A radio's own network port
    lives in its radio definition (uRadioConfigStore). *)
  // Commander Interface (inbound for WSJT-X)

  RadioSetFreq: LONGINT;
  RandomNameEnable: boolean;
  ReadInCallsign: CallString;
  ReadInLogComputerID: AnsiChar;
  //  ReadInLog                        : boolean;
  ReadInLogBand: BandType;
  ReadInLogDateString: Str10;
  ReadInLogExchange: ShortString {Str40};
  ReadInLogFileName: Str40;
  ReadInLogFileOpen: boolean;
  ReadInLogFileRead: Text;
  ReadInLogMode: ModeType;
  ReadInLogRST: Str10;
  ReadinLogTimeString: Str10;

  ReceivedData: ContestExchange;
  Remember: RememberRadioType;
  RememberBand: BandType;
  RememberMode: ModeType;
  {
    RemoteTerminalBand                    : BandType;
    RemoteTerminalMode                    : ModeType;
    RemoteTerminalPort                    : PortType = NoPort;
  }

  SendQSOImmediately: boolean = True;
  SeventyThreeMessageSent: boolean;

  SendExchangeKeyWhenCWHasStopped: Char = NullKey;

  (* NO INITIALISER ANY MORE. The only field this one named, tAutoReset,
    is Settings.DupeSheet.AutoReset, and the constructor there carries the
    True. DupeSheetEnable was zeroed by the typed constant and is assigned
    by cfgdef before anything reads it, so it is unchanged. *)
  Sheet: DupeAndMultSheet;
  ShowQSOStatusCall: CallString;
  //  ShowSearchAndPounce                   : boolean;

  StationInformationCall: CallString;
  SwitchRadioKey: Char;

  (* TailEnding, TailEndKey and TailEndCallString were DELETED 2026-11-22
    (issue 60): the tail-end feature was withdrawn, and the one routine that
    set the flag, OperateContest, had no caller here or in D7. *)

  TotalDomesticContacts: integer;
  TotalDXContacts: integer;
  TotalIntermediateContacts: integer;


  (* THE FIFTEEN UDP BROADCAST GLOBALS ARE GONE (2026-09-12). Six per-stream
    enables, six ports, an address, an all-QSOs flag, and a UDPBroadcastPort
    that had said "no longer used" beside it for years.

    They were the config array's copy of settings that moved into
    settings\tr4w.json and TUDPBroadcaster in 87ad2fc3, and the two copies
    had drifted exactly as copies do: the contact, score and lookup streams
    asked the broadcaster, while the RadioInfo and rotor broadcasts still
    read these -- so moving a listener in Preferences moved four streams and
    left two aimed wherever a config file last pointed them.

    Ask UDPBroadcaster.Enabled(stream) and UDPBroadcaster.Send(stream, ...).
    There is no address to look up: a stream fans out to every destination
    subscribed to it, which is what makes two listeners expressible. *)

  // Issue #732 -- PSTRotator native UDP interface (separate from the N1MM
  // broadcast above).  Active when ActiveRotatorType = PSTRotator.  PstRotator
  // listens on its "UDP Control Port" (default 12000) at the configured host.


  WindowDupeCheckCall: CallString;

  (* WSJTXUDPPort and WSJTXMulticastGroup are gone (2026-09-12) --
    Settings.Wsjtx.BroadcastPort and .MulticastGroup. The second was a
    Str20 and is an ordinary string now. *)
  psw: integer = 0;
  tPreviousDupeQSOsShowed: boolean;
  //const  tr4w_StartSendingNowKey                    : ;
  udp: TIdUDPClient; // ny4i 4.44.9 Uses to broadcast info
  //procedure AgeReceivedStamp(Exchange: ContestExchange; var LogString: Str80);
  //procedure AgeReceivedHeader(var LogString: Str80; var Underline: Str80);
procedure BandChange(var ActiveBand: BandType; Direction: DirectionType;
                     Radio: RadioPtr = nil);

(* WHAT A TWO RADIO RULE MAY DO ABOUT THE OTHER RADIO'S BAND (NY4I,
  2026-11-28: a radio 2 that had been switched off, and two radio mode
  unticked, still took 20 m out of Alt-B). Skip the active band and in-band
  lockout both ask this.

  - obOff: two radio mode is off. No rule under it applies.
  - obNotConnected: the other radio is not there, so its band cannot be known.
    The caller lets the operator have every band, and says so.
  - obHeld: the other radio is connected and reports aBand. aBand is its own
    present reading, never BandMemory, which the log restores from the last
    run. *)
type
   TOtherRadioBand = (obOff, obNotConnected, obHeld);
function OtherRadioBandState(const aTwoRadioMode, aOtherLive: boolean): TOtherRadioBand;
(* Connected, usable, and has reported a frequency. *)
function RadioIsLive(aRadio: RadioPtr): boolean;
(* The state of the radio that is not aRadio; aBand is set for obHeld. *)
function OtherRadioBand(aRadio: RadioPtr; out aBand: BandType): TOtherRadioBand;
(* On the quick command line: the radio that is not aRadio is not connected. *)
procedure WarnOtherRadioNotConnected(aRadio: RadioPtr);

procedure CalculateQSOPoints(var RXData: ContestExchange); overload;
(* A LOGGED QSO, SCORED BY ITS OWN RECORDED STATION -- log schema 3, stage 3:
  the rescore, the ADIF import and Edit QSO hand in the row's my_* facts, and
  the contest's ScoreQSO scores by its grid. The one-argument form is live
  entry, the QSO being logged now. *)
procedure CalculateQSOPoints(var RXData: ContestExchange;
                             const aMyFacts: TQsoMyFacts); overload;
//procedure ChapterReceivedStamp(Exchange: ContestExchange; var LogString: Str80);
//procedure ChapterReceivedHeader(var LogString: Str80; var Underline: Str80);

procedure CreateAndSendCQMultiInfoMessage;
procedure CreateAndSendSAPMultiInfoMessage;

procedure DisplayGridSquareStatus(Call: CallString);
function DomStringParse(InputString: Str14): string; //Gav 4.44.8

function DVKRecentlyStarted(MaxElaspedSec100: LONGINT): boolean;
procedure DVKStamp;

function GetCorrectedCallFromExchangeString(var ExchangeString: OpenString
  {Str80}): Str80;
function GetMultiPortCommand: string;
function GetSentRSTFromExchangeString(var ExchangeString: OpenString {Str40}):
  smallInt {Word};

procedure IncrementQTCCount(Call: CallString);
(* IsValidPOTAPark and ResolvePOTAParkFromADIF went to the leaf uPOTAReference
  on 2026-10-13, when POTA gained its class -- see that unit. *)
function IsValidGUID(const guid: string): boolean;
function KeyRecentlyPressed(Key: AnsiChar; MaxElaspedSec100: LONGINT): boolean;
procedure KeyStamp(Key: AnsiChar);

procedure LoadSpecialHelloFile;
procedure EnumHelloDAT(var FileString: ShortString);

function LogFileLooksOkay: boolean;
procedure LogStringToRXData(LogString: Str80; var RXData: ContestExchange);
function LooksLikeACallSign(Call: Str40): boolean;

(* MarineOrAirMobileStation MOVED to uCallSignRoutines on 2026-09-29 -- it
   is a pure suffix test on a callsign, and the Virginia QSO Party class
   needed it without the TRDOS engine behind it (until 2026-11-20). Its two call sites here
   were legacy scoring arms, deleted at M10 S3. *)

{
procedure NewBandMapEntry(Call: CallString;
  Frequency: LONGINT;
  QSXFrequency: LONGINT;
  Mode: ModeType;
  Dupe: boolean;
  Mult: boolean;
  MinutesLeft: integer;
  SendToMulti: boolean;
  Source: CallString);
}
function NumberQTCsThisStation(Call: CallString): integer;
//procedure NameReceivedStamp(Exchange: ContestExchange; var LogString: Str80);
//procedure NameReceivedHeader(var LogString: Str80; var Underline: Str80);

procedure ParseFourFields(sExch: Str80; var s1, s2, s3, s4: Str20);
//procedure PrintLogHeader;
function ProcessClassAndDomesticOrDXQTHExchange(Exchange: string {Str80}; var
  RXData: ContestExchange): boolean;
function ProcessExchange(ExchangeString: Str160; var RData: ContestExchange):
  boolean;

(* THE EXCHANGE OF A LOGGED CONTACT, READ AGAIN BY THE CONTEST'S OWN PARSER
  (issue 580). The one ProcessExchange runs, with two differences: the band
  and the mode are aQso's, not the radio's, and nothing of the entry in
  progress moves -- not its error text, its caret or its queued counties.
  aQso holds the call, its country, the band and the mode. aPlaces is how many
  places the text names: more than one for a county line. What the exchange
  only implies (a park's state) is not filled in. *)
function ReadLoggedExchange(const aText: string; var aQso: ContestExchange;
                            out aPlaces: integer;
                            out aRefusal: string): boolean;
(* RST and zone (CQ WW, IARU...). In the interface for uTestZoneEntryRefusal
  (issue 267): a refused entry must leave RXData.Zone as it found it. *)
function ProcessRSTAndZoneExchange(Exchange: ShortString; var RXData:
  ContestExchange): boolean;
(* RS(T) and the received year of aKind (the European HF Championship and KVP:
  rykTwoDigitYear, 00..99) -- the zone parser's words with no zone rule, so
  it does not depend on the CTY zone mode; the digits and the range are the
  kind's (issue 298, stage 2). In the interface for uTestLicenceYearEntry and
  uTestLogReceivedYear. *)
function ProcessRSTAndLicenceYearExchange(Exchange: ShortString;
  aKind: TReceivedYearKind; var RXData: ContestExchange): boolean;
(* RS(T) and age (Radio Memory), and RS(T) and serial or French department
  (REF CW/SSB). In the interface for uTestRSTWordReading (issue 330): their
  report is ReadRSTWord's reading, the one ValidRST gives every other parser.
  The second reads the words ParseArray2 left in ParserArray. *)
function ProcessRSTAgeAndPossibleSK(Exchange: ShortString; var RXData:
  ContestExchange): boolean;
(* THE ALL JA: RS(T), prefecture number and power letter (H, M, L, P). In the
  interface for uTestPossibleDomesticQTHEntry (2026-11-24): a refused entry
  names its reason and leaves the QSO as it found it, and the prefecture
  range agrees with uContestAllJA.ALLJA_PREFECTURE_PATTERN. *)
function ValidAllJAPrefecture(Prefecture: Str20): boolean;
function ProcessRSTAllJAPrefectureAndPrecedenceExchange(Exchange: ShortString;
  var RXData: ContestExchange): boolean;
function ProcessRSTAndQSONumberOrFrenchDepartmentExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;
(* Serial and name (CW Open and others). In the interface for
  uTestQSONumberAndNameEntry: every refusal names its reason. *)
function ProcessQSONumberAndNameExchange(Exchange: ShortString; var
  RXData: ContestExchange): boolean;
(* RS(T), zone and a possible domestic QTH (CQ WW RTTY). In the interface for
  uTestZoneEntryRefusal (issue 274): a refused entry leaves the zone, the QTH
  and the domestic QTH as it found them. *)
function ProcessRSTZoneAndPossibleDomesticQTHExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;
(* RS(T), QSO number and a possible domestic QTH (RSGB IOTA, UK/EI, RSGB
  1.8 MHz, UBA DX, DARC 10 m). In the interface for
  uTestPossibleDomesticQTHEntry (issue 263): a word typed ahead of the number
  is the QTH only when the contest knows it. *)
function ProcessRSTQSONumberAndPossibleDomesticQTHExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;
(* RS(T), QSO number and a REQUIRED domestic QTH (NRAU Baltic, Ohio QP), and
  QSO number and a possible domestic QTH (CQIR). In the interface for
  uTestPossibleDomesticQTHEntry (issue 282): an unlisted QTH is refused with
  a message and leaves the QSO as it found it. *)
function ProcessRSTQSONumberAndDomesticQTHExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;
function ProcessQSONumberAndPossibleDomesticQTHExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;
(* Name, QTH and a possible Ten-Ten number (Ten-Ten); RS(T), QTH, name and a
  FISTS number or power (FISTS); RS(T) and a JA prefecture (JA Long
  Prefecture, through ParseRSTLongJAPrefecture).
  In the interface for uTestPossibleDomesticQTHEntry (issue 308): an unlisted
  domestic QTH is refused with a message and leaves the QSO as it found it --
  for the JA parser, in its one-word form only. *)
function ProcessNameQTHAndPossibleTenTenNumberExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;
function ProcessRSTQTHNameAndFistsNumberOrPowerExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;
function ProcessRSTAndJAPrefectureExchange(Exchange: ShortString; var
  RXData: ContestExchange): boolean;
(* RS(T) and a postcode (the RSGB RoPoCo, CW and SSB). In the interface for
  uTestPostalCodeEntry (issue 325): an RS(T) the mode does not take is refused
  with a message and leaves the QSO as it found it. *)
function ProcessRSTAndPostalCodeExchange(Exchange: Str80; var RXData:
  ContestExchange): boolean;
(* The parsers whose typed report was read inline until review H7
  (2026-11-16): RS(T) and continent (CQMM, the South American WW), RS(T) and
  or grid (the ARRL VHF contests, CQ VHF, Stew Perry), RS(T) and grid or RDA
  (the UA4W Championship), RS(T) and QTH (the DX half of a state party's
  exchange), RS(T), name and QTH, and POTA. In the interface for
  uTestRSTWordReading: their report is ReadRSTWord's reading. *)
function ProcessRSTAndContinentExchange(Exchange: ShortString; var
  RXData: ContestExchange): boolean;
function ProcessRSTAndOrGridSquareExchange(Exchange: ShortString; var
  RXData: ContestExchange): boolean;
function ProcessRSTAndGridSquareOrRDAExchange(Exchange: ShortString; var
  RXData: ContestExchange): boolean;
function ProcessRSTAndQTHExchange(Exchange: ShortString; var RXData:
  ContestExchange): boolean;
function ProcessRSTNameAndQTHExchange(Exchange: Str80; var RXData:
  ContestExchange): boolean;
(* General QSO's free-form reading: RS(T), name, state and grid in any order --
  see the implementation. In the interface for uTestRSTWordReading. *)
function ProcessFreeFormRSTNameAndQTHExchange(Exchange: Str80; var RXData:
  ContestExchange): boolean;
(* WHERE A PARK NUMBER TYPED ALONE IS: '1234' is a park of the operator's own
  country (NY4I, 2026-12-26). MY PARK says which; with none, the station's
  country does -- a VE station's '1234' is CA-1234. *)
function OwnParkPrefix: string;
function ProcessRSTAndPOTAPark(Exchange: ShortString; var RXData:
  ContestExchange): boolean;
function ParseArray2(ExchangeString: Str80): boolean;
(* ONE WORD READ AS THE MODE'S RS(T) -- see the implementation. In the
  interface since issue 330 (2026-11-15), when LOGSTUFF's second report check
  (SetRST, which had drifted from tree.ValidRST) was deleted for it. *)
function ReadRSTWord(const aWord: Str10; out aRST: smallInt): boolean;

function ProperSalutation(Call: CallString): string;


procedure ReviewBackCopyFiles;
(* aRotatorName: the rotator window's chosen rotator; '' turns by band. *)
procedure RotorControl(Heading: integer; const aRotatorName: string = '');

procedure BackupLogNow;
(* ONE QSO HAS JUST BEEN WRITTEN TO THE LOG: count it, and take the periodic
  backup when BACKUP LOG FREQUENCY of them have been logged since the last
  one. LogContact calls it once per record it writes. *)
procedure CountQsoTowardPeriodicBackup;
(* '$' and '%': the name is the one typed in the exchange window, else the
  name database's (uMessageText.NameToSend), 2026-12-03. *)
procedure SayHello(Call: CallString);
procedure SayName(Call: CallString);
(* THE NAME TYPED IN THE EXCHANGE WINDOW, as the contest parses it -- the QSO
  is not logged yet. '' when the window is empty or the parse finds no name.
  The one reader for '|', '$' and '%'. The parse's error report
  (ExchangeErrorMessage / ExchangeErrorToken) is put back as it was: sending
  a message is not the operator logging the exchange. *)
function ExchangeWindowName: Str80;
procedure SendMultiInfoMessage(Band: BandType; Mode: ModeType; Message: Str80);
procedure SendMultiCommand(Source: Byte; Destination: Byte; ControlByte: Byte;
  Message: string);

procedure SendSalutation(Call: CallString);
procedure ShowName(Call: CallString);

procedure ShowPreviousDupeQSOs(Call: CallString;
  Band: BandType;
  Mode: ModeType);
procedure SlowDown;
procedure SpeedUp;

procedure StuffInit;
procedure SendUDPRotorCommand(Heading: integer);
procedure SendUDPRotorStop;
(* N1MM's <freqband> for a band spelling ('40' -> '7'); '' for a band it has no
  value for.  Public so the message text can be pinned by a test. *)
function N1MMFreqBand(const aBand: string): AnsiString;
function N1MMRotorTurnMessage(aHeading: integer; const aBand, aRotorName: string): AnsiString;
function N1MMRotorStopMessage(const aBand, aRotorName: string): AnsiString;
procedure SendPSTRotorCommand(Heading: integer;
                              const IPAddress: string;
                              UDPPort: integer);   // Issue #732
procedure SendPSTRotorStop(const IPAddress: string; UDPPort: integer);
function ValidClass(sClass: Str10): boolean;

{ Header and Stamp routines - used when generating a log string }

//procedure BandModeDateTimeNumberCallNameSentStamp(Exchange: ContestExchange; var LogString: Str80);
//procedure BandModeDateTimeNumberCallNameSentHeader(var LogString: Str80; var Underline: Str80);
//procedure CheckReceivedHeader(var LogString: Str80; var Underline: Str80);
//procedure CheckReceivedStamp(Exchange: ContestExchange; var LogString: Str80);
//procedure ClassReceivedHeader(var LogString: Str80; var Underline: Str80);
//procedure ClassReceivedStamp(Exchange: ContestExchange; var LogString: Str80);

//procedure KidsReceivedHeader(var LogString: Str80; var Underline: Str80);
//procedure KidsReceivedStamp(Exchange: ContestExchange; var LogString: Str80);

//procedure MultiplierHeader(var LogString: Str80; var Underline: Str80);
//procedure MultiplierStamp(Exchange: ContestExchange; var LogString: Str80);
//procedure PowerReceivedHeader(var LogString: Str80; var Underline: Str80);
//procedure PowerReceivedStamp(Exchange: ContestExchange; var LogString: Str80);
//procedure PrecedenceReceivedHeader(var LogString: Str80; var Underline: Str80);
//procedure PrecedenceReceivedStamp(Exchange: ContestExchange; var LogString: Str80);
//procedure QSONumberReceivedHeader(var LogString: Str80; var Underline: Str80);
//procedure QSONumberReceivedStamp(Exchange: ContestExchange; var LogString: Str80);
//procedure QSOPointHeader(var LogString: Str80; var Underline: Str80);
//procedure QSOPointStamp(Exchange: ContestExchange; var LogString: Str80);
//procedure QTHReceivedHeader(var LogString: Str80; var Underline: Str80);
//procedure QTHReceivedStamp(Exchange: ContestExchange; var LogString: Str80);

//procedure PostalCodeReceivedHeader(var LogString: Str80; var Underline: Str80);
//procedure PostalCodeReceivedStamp(Exchange: ContestExchange; var LogString: Str80);

//procedure RandomCharsSentAndReceivedHeader(var LogString: Str80; var Underline: Str80);
//procedure RandomCharsSentAndReceivedStamp(Exchange: ContestExchange; var LogString: Str80);

//procedure RSTReceivedHeader(var LogString: Str80; var Underline: Str80);
//procedure RSTReceivedStamp(Exchange: ContestExchange; var LogString: Str80);
//procedure RSTSentHeader(var LogString: Str80; var Underline: Str80);
//procedure RSTSentStamp(Exchange: ContestExchange; var LogString: Str80);

//procedure TenTenNumReceivedHeader(var LogString: Str80; var Underline: Str80);
//procedure TenTenNumReceivedStamp(Exchange: ContestExchange; var LogString: Str80);

//procedure ZoneReceivedHeader(var LogString: Str80; var Underline: Str80);
//procedure ZoneReceivedStamp(Exchange: ContestExchange; var LogString: Str80);

//procedure WriteLogEntry(Entry: Str80);

//function GetFederalOkrug(OblastDigit, OblastChar: Char): FederalOkrugs;
(* ~~InSameFederalOkrug~~ IS uCallSignRoutines.InSameFederalOkrug since M7b --
   lifted so the CQ-M class and the legacy CQMQSOPointMethod arm (deleted at
   M10 S3) asked one function. *)

(* IS THIS BAND IN PLAY FOR THIS CONTEST?

  WARC BANDS ENABLE and VHF BANDS ENABLE, against the WARC/VHF classification
  in BandChangeArray. Exposed as a QUESTION rather than as the table, so no
  caller can get the classification subtly different.

  It answers for the BANDS AN OPERATOR MAY WORK, which is what the Search
  window's band list needs when there is nothing to search: without it that
  list offered 10G and 24G to a station working 20m and 15m (NY4I,
  2026-09-04). *)
function BandIsEnabledForContest(const aBand: BandType): boolean;
//function IsR150Country(OblastDigit, OblastChar: Char): boolean;

implementation

uses uNet,
   uMessageText,        (* NameToSend -- the name '$' and '%' key *)
   uQTCSeries,          (* QTCQuotaKey -- the per-pair QTC quota's key *)
   uUDPBroadcastConfig, (* TUDPStream / usRotor *)
   uUDPBroadcaster,     (* the one place that knows where a stream goes *)
   uQsoDispatcher,      (* the thread that sends it *)
   uSettingsModel,     // Settings.Bands -- HF / VHF / WARC enables
   (* The B4 list is an LCL grid on the main form -- TR4WPreviousDupesSet. *)
   uMainForm,
   (* Which store a log READ comes from -- step B4.  See uLogSource. *)
   uLogSource,
   (* LogStoreBackup -- the verified SQLite snapshot BackupLogNow publishes. *)
   uLogStore,
   (* The contest factory -- phase F. *)
   uContestBase,
   uContestFactory,
   (* ContestIdentity -- the contest a classless session parses and validates
     an exchange through (M5b). *)
   uContestRegistry,
   (* ContestSession -- the zone kind set-up resolved (M10 S9c). *)
   uContestSession,
  PostUnit,
  MainUnit, uAppLogger,
  uRotatorControl,   // RotorControl delegates here -- see its body
  uPOTAParks,
  (* IsValidPOTAPark and LooksLikeAState -- the POTA exchange shape's two
    recognisers, in a leaf since POTA gained its class (2026-10-13). *)
  uPOTAReference,
  uDXCCEntities,      (* ADIFDXCCOfCTYEntity -- OwnParkPrefix *)
  uReceivedParks,     (* SetReceivedParks, ReceivedParkList *)
  uPendingCounties,
  (* ExchangeModeAttribution -- which SETTING put this contest in
    domestic-QTH mode. See the rejections below. *)
  uContestReadiness,
  (* DomFileInDirHasAlias -- whether a party's in-state file knows a QTH,
    for RefuseDomesticQTH's reason. DataFilePath -- where that file is. *)
  uDomFileKeys,
  uAppPaths,
  (* SExchangeNotAGridOrReport -- the RST-and/or-grid parser's refusal of a
    word that is neither (Q115). *)
  uAppStrings,
  (* CWCutNumberDigits -- LookForCutNumbers' one table of cut numbers. *)
  uDomesticKey,
  (* BackupCopySubmit -- the periodic backup's copy to BACKUP DESTINATION,
    off this thread (issue #98 step 2). *)
  uBackupCopyService,
  (* TBackupCopyFailure -- a failed backup's short reason (issue 311). *)
  uBackupCopier,
  (* PeriodicBackupDue -- when the periodic backup is due (2026-10-31). *)
  uLogBackup,
  (* TLogBackupResult, and the worker that runs the periodic backup off this
    thread (issue 350). *)
  uLogBackupWorker,
  uPeriodicBackupService,
  (* WSJTXReadDBReport -- WSJT-X's signed dB report, typed ('-08'); and
    IsADIFGridSquare -- the one grid shape test. ReadWSJTXTypedExchange. *)
  uWSJTXReport,
  uADIF,
  Classes; // TStringList — used by ProcessRSTAndDomesticQTHExchange

(* THE BAND AND MODE AN EXCHANGE IS READ UNDER: the radio's as it is typed, the
  contact's own while Edit QSO reads a logged one (ReadLoggedExchange). Not
  done by setting ActiveMode for the time of the read: the radio's polling
  thread reads and writes that. *)
var
  LoggedExchangeIsRead: boolean = False;
  LoggedExchangeMode: ModeType;
  LoggedExchangeBand: BandType;

function ExchangeMode: ModeType;
begin
  Result := ActiveMode;
  if LoggedExchangeIsRead then
     begin
     Result := LoggedExchangeMode;
     end;
end;

function ExchangeBand: BandType;
begin
  Result := ActiveBand;
  if LoggedExchangeIsRead then
     begin
     Result := LoggedExchangeBand;
     end;
end;

(* THE CONTEST THAT PARSES AND VALIDATES AN EXCHANGE -- M5b, 2026-10-02.

  The active contest's object, which carries the station (a state party asks
  whether we are in its host state), else the contest's identity: a plain
  TContestBase for a contest with no class, whose answers are the shared
  ones. Never nil, so no caller keeps a fallback of its own -- the two that
  did (ValidClass's letter loop and the Field Day DX check, inventory D1 and
  D2) are deleted. *)
function ExchangeContest: TContestBase;
begin
  Result := ActiveContest(Contest);
  if Result = nil then
     begin
     Result := ContestIdentity(Contest);
     end;
end;

(* WHY THIS DOMESTIC QTH WAS REFUSED -- 2026-10-23. See
  uContestReadiness.TDomesticQTHRefusal for the three reasons; this decides
  which applies, from facts only the engine has.

  THE HOST-AREA REASON IS MEASURED, NOT ASSUMED. An out-of-state entrant in
  a QSO party has the host's COUNTY file loaded (FCONTEST), so 'CT' and a
  typo are refused alike by the table. The difference is whether the party's
  IN-STATE file -- the one a host station loads, holding the states,
  provinces and counties -- knows the text: then it is a real place this
  entrant may not work, and the reason is the host-area rule. Read from disk
  on the refusal path only (uDomFileKeys), never into the live table.

  aQTH is already upper-cased and trimmed by the caller. *)
function ClassifyDomesticQTHRefusal(aContest: TContestBase;
                                    const aQTH: string;
                                    out aListName: string;
                                    out aHostArea: string): TDomesticQTHRefusal;
var
  domDir: string;
begin
  aListName := '';
  aHostArea := '';

  if aQTH = '' then
     begin
     Result := dqrNoQTH;
     Exit;
     end;

  (* InHostState FROM CurrentStation -- the record ActiveContest stamps on
    the contest object, so it is the answer the party's own host-area rule
    reads (Station is not public). Refusal path only. *)
  if aContest.IsUSQSOParty                     and
     (aContest.InStateDomesticFileName <> '')   and
     (not CurrentStation.InHostState)           then
     begin
     domDir := DomesticQTHRefusalDomDir;
     if domDir = '' then
        begin
        domDir := DataFilePath('dom');
        end;
     if DomFileInDirHasAlias(domDir,
                             aContest.InStateDomesticFileName + string(DOM_EXTENSION),
                             aQTH) then
        begin
        aHostArea := aContest.QSOPartyArea;
        Result := dqrHostAreaOnly;
        Exit;
        end;
     end;

  (* THE LIST THIS SESSION LOADED -- the setting holds its name, never a
    path (TContestSettings.SetDomesticFilename). A contest whose domestic
    QTH is a rule rather than a file names none. *)
  if ContestUsesDomesticFile(aContest) then
     begin
     aListName := string(Settings.Contest.DomesticFilename);
     end;
  Result := dqrNotInList;
end;

(* THE ONE REFUSAL OF A DOMESTIC QTH -- 2026-10-23, every parser that
  refuses one calls it.

  NY4I: "Improper domestic QTH is the historical message TR sent but I am
  open to a clearer message as long as it is consistent in other places."
  So the historical text stays as the stem (aStem: TC_IMPROPERDOMESITCQTH,
  or ...ORMISSINGNAME where a name shares the exchange, or the Field Days'
  TC_INVALIDARRLSECTION) and ONE reason is appended, the same way at every
  site:

    SCREEN  stem + the brief reason -- ExchangeErrorMessage, which
            QuickDisplayError writes into a main-window element a few words
            wide: 'Improper domestic QTH!! (CT: work GA stations only)'.
    LOG     stem + the reason as a sentence + ExchangeModeAttribution's
            sentence (which setting put the contest in domestic-QTH mode).

  ExchangeModeAttribution'S BRIEF FORM ('(MY COUNTRY is empty)', 2026-09-20)
  STILL WINS THE SCREEN WHEN MY COUNTRY IS EMPTY. That is a configuration
  gap that can put the whole contest in the wrong mode -- NY4I's ARRL DX
  bench case -- so it is the first thing to fix, ahead of any QTH reason.
  A STATED country is no longer shown on screen ('(MY COUNTRY = K)' read as
  a reason in a QSO party, where no country chose anything); the log keeps
  it. *)
procedure RefuseDomesticQTH(const aCaller: string;
                            const aStem: string;
                            const aQTH: string;
                            const aExchange: string);
var
  contestRules: TContestBase;
  refusal: TDomesticQTHRefusal;
  qth: string;
  listName: string;
  hostArea: string;
  carriesDomesticQTH: boolean;
  country: string;
begin
  contestRules := ExchangeContest;
  qth := UpperCase(Trim(aQTH));
  refusal := ClassifyDomesticQTHRefusal(contestRules, qth, listName, hostArea);
  carriesDomesticQTH := contestRules.ExchangeCarriesDomesticQTH;
  country := string(Settings.My.Country);

  logger.Error('[%s] %s Exchange = (%s). %s %s',
               [aCaller, aStem, aExchange,
                DomesticQTHRefusalReason(refusal, qth, listName, hostArea, False),
                ExchangeModeAttribution(carriesDomesticQTH, country, False)]);

  if carriesDomesticQTH and (Trim(country) = '') then
     begin
     ExchangeErrorMessage := aStem +
        ExchangeModeAttribution(carriesDomesticQTH, country, True);
     end
  else if (refusal = dqrHostAreaOnly) and
          (ContestHostAreaRefusalText(contestRules) <> '') then
     begin
     (* THE CONTEST'S OWN WORDS FOR THE HOST-AREA RULE -- 2026-12-16,
       TContestBase.HostAreaRefusalText (Virginia: "work Virginia counties
       and cities only"). The same text the party base's own refusal gives,
       so an out-of-state entrant is told one thing whichever refuses. The
       log line above keeps the shared sentence. *)
     ExchangeErrorMessage := ContestHostAreaRefusalText(contestRules);
     end
  else
     begin
     ExchangeErrorMessage := aStem +
        DomesticQTHRefusalReason(refusal, qth, listName, hostArea, True);
     end;
end;

(* LOOK THE QSO'S QTH UP, OR REFUSE IT -- issue 282, 2026-11-12. NY4I: "If
  the operator entered an invalid code anywhere and we know it to be
  invalid, we should tell them." The pair every parser that judges a typed
  domestic QTH needs: FoundDomesticQTH on aResolved (the caller's COPY of the
  QSO, so a refusal writes nothing to the real one), and on a miss the one
  refusal, naming the word as typed -- read before the lookup, which clears
  what it cannot find. An empty QTH is refused as "no QTH" without asking the
  table (FoundDomesticQTH logs a blank as an error). Answers what
  FoundDomesticQTH answered, 'XXX' included. *)
function DomesticQTHFoundOrRefused(const aCaller: string;
                                   var aResolved: ContestExchange;
                                   const aExchange: string): boolean;
var
  typedQTH: string;
begin
  typedQTH := string(aResolved.QTHString);
  if typedQTH = '' then
     begin
     Result := False;
     end
  else
     begin
     Result := FoundDomesticQTH(aResolved);
     end;

  if not Result then
     begin
     RefuseDomesticQTH(aCaller, TC_IMPROPERDOMESITCQTH, typedQTH, aExchange);
     end;
end;

(* THE BAND TABLE, AT UNIT LEVEL.

  IT WAS A LOCAL CONST OF RadioCanWorkBand, which is why nothing outside that
  one routine could ask what it knows -- and the Search window needs exactly
  that.

  MOVED, NOT COPIED. A second table of which bands are WARC and which are VHF
  is the kind of duplicate that drifts in silence: the copy is only wrong the
  day somebody adds 60m to one of them. *)
(* THE COUNT IS COMPILER-ENFORCED, so it does not need "hardening".

  MAXBANDS is the array's own BOUND, which means the initialiser below cannot
  quietly disagree with it. Measured on FPC 3.2.2, both directions:

    too many initialisers -> Fatal: Syntax error, ")" expected but "," found
    too few               -> Error: Expected another 1 array elements

  So uncommenting the Band60 row below without bumping the 21 fails the build,
  at that line. It does not truncate and it does not drift.

  Written down because the shape -- a hand-looking count above a long literal
  list -- reads like the classic drift hazard, and the tempting "fix" of
  deriving MAXBANDS := High(BandChangeArray) only moves the same literal into
  the bound while losing the name. The genuinely unbounded form, `array of`,
  would make this a dynamic array and MAXBANDS a RUNTIME value, which the wrap
  arithmetic and the `attempts > MAXBANDS * 2` belt below would both still
  accept -- silently. That would be a step backwards. *)
const
  MAXBANDS = 21;
  BandChangeArray: array[1..MAXBANDS] of BandChangeType =
    (

    (bcBand: Band160; bcWARC: False; bcVHF: False),
    (bcBand: Band80; bcWARC: False; bcVHF: False),
//    (bcBand: Band60; bcWARC: True; bcVHF: False),
    (bcBand: Band40; bcWARC: False; bcVHF: False),
    (bcBand: Band30; bcWARC: True; bcVHF: False),
    (bcBand: Band20; bcWARC: False; bcVHF: False),
    (bcBand: Band17; bcWARC: True; bcVHF: False),
    (bcBand: Band15; bcWARC: False; bcVHF: False),
    (bcBand: Band12; bcWARC: True; bcVHF: False),
    (bcBand: Band10; bcWARC: False; bcVHF: False),
    (bcBand: Band6; bcWARC: False; bcVHF: True),
    (bcBand: Band2; bcWARC: False; bcVHF: True),
    (bcBand: Band222; bcWARC: False; bcVHF: True),
    (bcBand: Band432; bcWARC: False; bcVHF: True),
    (bcBand: Band902; bcWARC: False; bcVHF: True),
    (bcBand: Band1296; bcWARC: False; bcVHF: True),
    (bcBand: Band2304; bcWARC: False; bcVHF: True),
    (bcBand: Band3456; bcWARC: False; bcVHF: True),
    (bcBand: Band5760; bcWARC: False; bcVHF: True),
    (bcBand: Band10G; bcWARC: False; bcVHF: True),
    (bcBand: Band24G; bcWARC: False; bcVHF: True),
    (bcBand: BandLight; bcWARC: False; bcVHF: True)
    );

function BandIsEnabledForContest(const aBand: BandType): boolean;
var
   i: integer;
begin
   Result := False;

   for i := Low(BandChangeArray) to High(BandChangeArray) do
      begin
      if BandChangeArray[i].bcBand <> aBand then
         begin
         Continue;
         end;

      if BandChangeArray[i].bcWARC and (not Settings.Bands.WarcEnabled) then
         begin
         Exit;
         end;

      if BandChangeArray[i].bcVHF and (not Settings.Bands.VhfEnabled) then
         begin
         Exit;
         end;

      Result := True;
      Exit;
      end;
end;


// Can this radio transmit on the frequency TR4W would tune for `Band`?
//
// EffectiveBandFreq is the right thing to test: it is the frequency a band
// change would actually use -- the last one used on that band, or the built-in
// default for a band not yet visited.
//
// Answers True whenever it cannot know: no radio, no driver, or a band with no
// default frequency (the microwave rows are 0).  Coverage is a filter, and a
// filter that guesses would silently remove bands the operator can really work.
function RadioCanWorkBand(Radio: RadioPtr; Band: BandType): boolean;
var
  f: LongInt;
begin
  Result := True;
  if Radio = nil then
     begin
     Exit;
     end;
  if Radio^.tFactoryObject = nil then
     begin
     Exit;
     end;
  f := EffectiveBandFreq(Band, ActiveMode);
  if f <= 0 then
     begin
     Exit;
     end;
  Result := Radio^.tFactoryObject.CoversFrequency(f);
end;

function OtherRadioBandState(const aTwoRadioMode, aOtherLive: boolean): TOtherRadioBand;
begin
  if not aTwoRadioMode then
     begin
     Result := obOff;
     end
  else if not aOtherLive then
     begin
     Result := obNotConnected;
     end
  else
     begin
     Result := obHeld;
     end;
end;

function RadioIsLive(aRadio: RadioPtr): boolean;
begin
  Result := (aRadio <> nil) and (aRadio^.tFactoryObject <> nil) and
            aRadio^.tFactoryObject.IsConnected and
            aRadio^.tFactoryObject.IsOperational and
            (aRadio^.FilteredStatus.Freq <> 0);
end;

function OtherOfTheTwoRadios(aRadio: RadioPtr): RadioPtr;
begin
  if aRadio = @Radio1 then
     begin
     Result := @Radio2;
     end
  else
     begin
     Result := @Radio1;
     end;
end;

function OtherRadioBand(aRadio: RadioPtr; out aBand: BandType): TOtherRadioBand;
var
  other: RadioPtr;
begin
  aBand := NoBand;
  other := OtherOfTheTwoRadios(aRadio);
  (* The link is asked about only in two radio mode. *)
  Result := OtherRadioBandState(Settings.So2r.TwoRadioMode,
               Settings.So2r.TwoRadioMode and RadioIsLive(other));
  if Result = obHeld then
     begin
     aBand := other^.FilteredStatus.Band;
     end;
end;

procedure WarnOtherRadioNotConnected(aRadio: RadioPtr);
var
  number: integer;
begin
  number := 1;
  if OtherOfTheTwoRadios(aRadio) = @Radio2 then
     begin
     number := 2;
     end;
  QuickDisplay(UnicodeFormat(STwoRadioOtherNotConnected, [number]));
end;

procedure BandChange(var ActiveBand: BandType; Direction: DirectionType;
                     Radio: RadioPtr = nil);

label
  NextBand;

var
  TempInteger: integer;
  attempts: integer;
  startBand: BandType;
  otherState: TOtherRadioBand;
  otherBand: BandType;
begin
  if Radio = nil then
     begin
     Radio := ActiveRadioPtr;
     end;

  // The walk below is a `goto` loop with no bound: every filter (WARC, VHF,
  // Settings.So2r.SkipActiveBand, and now radio coverage) can send it round again, and if
  // between them they reject EVERY band it never returns.  That was survivable
  // while the filters were all operator settings; one driven by what the radio
  // reports deserves a belt.  Two full cycles is far more than any legitimate
  // walk needs.
  startBand := ActiveBand;
  attempts := 0;

  (* Asked once, before the walk. *)
  otherState := obOff;
  otherBand := NoBand;
  if Settings.So2r.SkipActiveBand then
     begin
     otherState := OtherRadioBand(Radio, otherBand);
     end;

  NextBand:

  Inc(attempts);
  if attempts > MAXBANDS * 2 then
     begin
     logger.Warn('[BandChange] No band available after %d attempts -- every band ' +
                 'is filtered out by the WARC/VHF settings or by the radio''s ' +
                 'reported coverage.  Staying put.', [attempts]);
     ActiveBand := startBand;
     Exit;
     end;

  for TempInteger := 1 to MAXBANDS do
    if BandChangeArray[TempInteger].bcBand = ActiveBand then
       begin
       Break;
       end;

  if ActiveBand = NoBand then
     begin
     TempInteger := MAXBANDS;
     end;

  if Direction = DirectionDown then
     begin
     TempInteger := TempInteger - 1;
     if TempInteger = 0 then
        begin
        TempInteger := MAXBANDS;
        end;
     end;

  if Direction = DirectionUp then
     begin

     TempInteger := TempInteger + 1;
     if TempInteger >= MAXBANDS + 1 then
        begin
        TempInteger := 1;
        end;

     end;

  ActiveBand := BandChangeArray[TempInteger].bcBand;

  // A band this radio cannot TRANSMIT on is not a band to change to.  Nothing
  // checked before: on an IC-7100 -- HF, 6 m, 2 m, 70 cm -- band-up from 2 m
  // landed on 222, TR4W sent 222.100 MHz, the radio ignored a frequency it
  // cannot tune, and only the display moved (NY4I bench, 2026-08-04).
  // CoversFrequency answers True for any radio that has not reported its
  // coverage, so this filters nothing it should not.
  if not RadioCanWorkBand(Radio, ActiveBand) then
     begin
     goto NextBand;
     end;

  (* A CONTEST IS NOT HELD ON WARC, so band stepping skips it -- unless the
    contest says it steps there: General QSO, a log (n4af 04.37.11;
    TContestBase.BandStepIncludesWARC, M9b). *)
  if (BandChangeArray[TempInteger].bcWARC) and
     (not ContestIdentity(Contest).BandStepIncludesWARC) then
     begin
     goto NextBand;
     end;
  if (not Settings.Bands.WarcEnabled) and (BandChangeArray[TempInteger].bcWARC) then
     begin
     goto NextBand; // n4af 04.40.7
     end;
  if (not Settings.Bands.VhfEnabled) and (BandChangeArray[TempInteger].bcVHF) then
     begin
     goto NextBand;
     end;

  if Settings.Bands.VhfEnabled then
    if (not Settings.Bands.HfEnabled) and (not BandChangeArray[TempInteger].bcVHF) then
       begin
       goto NextBand;
       end;

  if (otherState = obHeld) and (otherBand = ActiveBand) then
     begin
     goto NextBand;
     end;

  SendStationStatus(sstBandModeFreq);

  //{WLI}
  DisplayBandMode(ActiveBand, ActiveMode, True);

  if otherState = obNotConnected then
     begin
     WarnOtherRadioNotConnected(Radio);
     end;

  //?? ??? ???? ?????? ? ?????????
  {
      IF ((ActiveRadio = RadioOne) AND (Radio1Type <> NoInterfacedRadio)) OR
         ((ActiveRadio = RadioTwo) AND (Radio2Type <> NoInterfacedRadio)) THEN
             DisplayBandMode (ActiveBand, ActiveMode, True)
         ELSE
             DisplayBandMode (ActiveBand, ActiveMode, False);
  }

end;

(* THE QTC-PER-STATION TABLE IS A MODULE ARRAY (pointer audit 2.5, 2026-11-05).

   It was a POINTER made by New in two places -- LogCfg, when the QTC setting
   was on, and an EnsureQTCDataArray called from the counters -- because an
   access violation saving a QTC book (NY4I, 2026-09-01) showed that whether
   the table existed depended on a flag read at config-load time while whether
   it was used depended on a button in a window the CONTEST enables. Two gates
   for one feature. A static array exists whenever the program does and starts
   zeroed, so there is nothing to allocate, no nil to test and no second gate
   to disagree. NumberQTCStations counts the live rows and starts at 0. *)

function NumberQTCsThisStation(Call: CallString): integer;

var
  Station: integer;
begin
  NumberQTCsThisStation := 0;
  if NumberQTCStations = 0 then
     begin
     Exit;
     end;

  (* BY BASE CALL (2026-11-26): DL1AA/P and DL1AA are one station, and
    share one quota of ten (uQTCSeries.QTCQuotaKey). *)
  Call := CallString(QTCQuotaKey(string(Call)));
  for Station := 0 to NumberQTCStations - 1 do
    if QTCDataArray[Station].Call = Call then
       begin
       Result := QTCDataArray[Station].NumberQTCs;
       Exit;
       end;
end;

procedure IncrementQTCCount(Call: CallString);
var
  Station: integer;
begin
  inc(TotalNumberQTCsProcessed);

  (* The quota's key: the base call (NumberQTCsThisStation). *)
  Call := CallString(QTCQuotaKey(string(Call)));
  if NumberQTCStations = 0 then
     begin
     QTCDataArray[NumberQTCStations].Call := Call;
     QTCDataArray[NumberQTCStations].NumberQTCs := 1;
     inc(NumberQTCStations);
     Exit;
     end;

  for Station := 0 to NumberQTCStations - 1 do
    if QTCDataArray[Station].Call = Call then
       begin
       inc(QTCDataArray[Station].NumberQTCs);
       Exit;
       end;

  { THE TABLE IS array[0..499] AND THIS IS THE ONLY THING THAT WRITES PAST ITS
    END.  The bound check stood here as two commented-out `showint` calls --
    somebody saw it, reached for a debug print, and left it.  A 500th station is
    not reachable in any real contest, but the consequence if it ever were is a
    silent write over whatever follows the table, which is the worst outcome
    available.  Counted, reported once, and the QSO still logs. }
  if NumberQTCStations > High(QTCDataArrayType) then
     begin
     if logger <> nil then
        begin
        logger.Warn('[QTC] more than %d stations have sent QTCs; ' +
                    'the per-station count for %s is not being kept',
                    [Length(QTCDataArrayType), string(Call)]);
        end;
     Exit;
     end;

  QTCDataArray[NumberQTCStations].Call := Call;
  QTCDataArray[NumberQTCStations].NumberQTCs := 1;
  inc(NumberQTCStations);
end;

function ProperSalutation(Call: CallString): string;

var
  TempQTHData: QTHRecord;
  Hours, ZeroZuluOffset: Word;
  CurrentHelloRecord: HelloRecPtr;
  ID: CallString;

begin
  ctyLocateCall(Call, TempQTHData);

  if FirstHelloRecord <> nil then
     begin
     ID := TempQTHData.CountryID;
     CurrentHelloRecord := FirstHelloRecord;

     repeat
       if UpperCase(CurrentHelloRecord^.ID) = ID then
          begin
          ProperSalutation := CurrentHelloRecord^.Greeting;
          Exit;
          end;

       CurrentHelloRecord := CurrentHelloRecord^.NextRecord;
     until CurrentHelloRecord = nil;
     end;

  if CTY.ctyZoneMode = CQZoneMode then
     begin
     if (TempQTHData.Zone >= 1) and (TempQTHData.Zone <= 39) then
        begin
        ZeroZuluOffset := ZeroZuluOffsetCQZoneArray[TempQTHData.Zone];
        end;

     if TempQTHData.Zone = -1 then
        begin
        ZeroZuluOffset := 18;
        end;
     if TempQTHData.Zone = 40 then
        begin
        ProperSalutation := 'TU';
        Exit;
        end;

     end
  else
     begin
     if (TempQTHData.Zone >= 1) and (TempQTHData.Zone <= 66) then
        begin
        ZeroZuluOffset :=
          ZeroZuluOffsetITUZoneArray[TempQTHData.Zone]
        end
     else
        begin
        ProperSalutation := 'TU';
        Exit;
        end;

     end;

  Hours := GetIntegerTime div 100;
  Hours := (Hours + ZeroZuluOffset) mod 24;

  if (Hours >= 2) and (Hours <= 11) then
     begin
     ProperSalutation := 'GM';
     end;
  if (Hours >= 12) and (Hours <= 17) then
     begin
     ProperSalutation := 'GA';
     end;
  if (Hours >= 18) or (Hours <= 1) then
     begin
     ProperSalutation := 'GE';
     end;
end;

procedure EnumHelloDAT(var FileString: ShortString);
var
  Greeting, ID: Str20;
begin
  GetRidOfPrecedingSpaces(FileString);
  ID := RemoveFirstString(FileString);
  GetRidOfPrecedingSpaces(FileString);
  GetRidOfPostcedingSpaces(FileString);
  Greeting := FileString;

  if FirstHelloRecord = nil then
     begin
     FirstHelloRecord := New(HelloRecPtr);
     FirstHelloRecord^.ID := ID;
     FirstHelloRecord^.Greeting := Greeting;
     FirstHelloRecord^.NextRecord := nil;
     LastHelloRecord := FirstHelloRecord;
     end
  else
     begin
     LastHelloRecord^.NextRecord := New(HelloRecPtr);
     LastHelloRecord := LastHelloRecord^.NextRecord;
     LastHelloRecord^.ID := ID;
     LastHelloRecord^.Greeting := Greeting;
     LastHelloRecord^.NextRecord := nil;
     end;
end;

procedure LoadSpecialHelloFile;

begin
  if FirstHelloRecord <> nil then
     begin
     Exit;
     end;
  EnumerateLinesInFile('HELLO.DAT', EnumHelloDAT, True);
end;

(* THE NAME THAT WOULD BE KEYED FOR Call, '' when none is known -- the one
  answer behind '~', '$' and '%'. aCall comes back as its root call, which is
  what '$' and '%' go on to use. *)
function NameOnAirFor(var aCall: CallString): Str80;
begin
  aCall := RootCall(aCall);
  Result := NameToSend(ExchangeWindowName, CD.GetName(aCall));
end;

procedure SendSalutation(Call: CallString);
var
  rootOfCall: CallString;
begin
  if Call = '' then
     begin
     Exit;
     end;
  (* No name, no greeting: "GA" alone is not sent. *)
  rootOfCall := Call;   (* the greeting itself reads the full call *)
  if NameOnAirFor(rootOfCall) = '' then
     begin
     Exit;
     end;
  AddStringToBuffer(ProperSalutation(Call), CWToneNow);
end;

function ExchangeWindowName: Str80;

var
  TempString: Str160;
  TempReceivedData: ContestExchange;
  SavedErrorMessage: string;
  SavedErrorToken: Str40;

begin
  Result := '';
  TempString := ExchangeWindowString;
  GetRidOfPrecedingSpaces(TempString);
  GetRidOfPostcedingSpaces(TempString);
  if TempString = '' then
     begin
     Exit;
     end;
  SavedErrorMessage := ExchangeErrorMessage;
  SavedErrorToken := ExchangeErrorToken;
  TempReceivedData.Clear;
  ProcessExchange(TempString, TempReceivedData);
  ExchangeErrorMessage := SavedErrorMessage;
  ExchangeErrorToken := SavedErrorToken;
  Result := TempReceivedData.Name;
end;

procedure SayHello(Call: CallString);

var
  Salutation: Str20;
  Name: Str80;
  RandomNumber: integer;

begin
  Name := NameOnAirFor(Call);

  if Name <> '' then
     begin
     Salutation := ProperSalutation(Call);
     if Salutation = 'TU' then
        begin
        Salutation := 'HI';
        end;
     RandomNumber := Random(10);
     if RandomNumber >= 7 then
        begin
        Salutation := 'HI';
        end;
     AddStringToBuffer(Salutation + ' ' + Name + ' ', CWToneNow);
     ReceivedData.NameSent := True;
     end
  else
    //    ReceivedData.NameSent := False;
end;

procedure ShowName(Call: CallString);

var
  Name: CallString;
begin
  Call := RootCall(Call);

  NameCallsignPutUp := Call;
  Name := CD.GetName(Call);

  (* THE NAME ITSELF. A pointer to Name[1] stood here, read as a C string --
    which is why the FillChar above it existed: to leave a zero after the
    text. An empty name was a nil pointer, which the caption read as ''. *)
  TR4WMainForm.pnlName.Caption := Name;
end;

procedure SayName(Call: CallString);

var
  Name: Str80;

begin
  Name := NameOnAirFor(Call);

  if Name <> '' then
     begin
     AddStringToBuffer(Name + ' ', CWToneNow);
     ReceivedData.NameSent := True;
     end
  else
    //    RemoveWindow(NameSentWindow);
end;

function DVKRecentlyStarted(MaxElaspedSec100: LONGINT): boolean;

begin
  if not DVKPlaying then
     begin
     DVKRecentlyStarted := False;
     Exit;
     end;

  DVKRecentlyStarted := MaxElaspedSec100 >= ElaspedSec100(DVKStartTime);
end;

procedure DVKStamp;

begin
  //???? ?? ???? ??? ??? ???? ??????? ??? ????????
  {
    DVKPlaying := True;

    GetTime(DVKStartTime.Hour,
      DVKStartTime.Minute,
      DVKStartTime.Second,
      DVKStartTime.Sec100);
  }
end;

function KeyRecentlyPressed(Key: AnsiChar; MaxElaspedSec100: LONGINT): boolean;

begin
  KeyRecentlyPressed := False;
  if Key <> KeyHistory.Key then
     begin
     Exit;
     end;
  KeyRecentlyPressed := MaxElaspedSec100 >= ElaspedSec100(KeyHistory.Time);
end;

procedure KeyStamp(Key: AnsiChar);

begin
  KeyHistory.Key := Key;
  KeyHistory.Time := GetTickCount64;
  {  with KeyHistory do
    begin
      GetTime(Time.Hour, Time.Minute, Time.Second, Time.Sec100);
    end;
  }
end;

procedure ParseExchange(Exchange: ShortString {Str80} {WLI}; var FirstString,
  SecondString, ThirdString: Str10 {Str20});

begin
  (* LIFTED TO uExchangeTokens AT M5b (2026-10-02), line for line, so a contest
    class can split an exchange the way the engine does -- UK/EI's rule needs
    the second word. One copy; this name stays for its twenty callers here. *)
  SplitExchangeInThree(Exchange, FirstString, SecondString, ThirdString);
end;

function ProcessKidsExchange(ExchangeString: Str80; var RData: ContestExchange):
  boolean;

begin
  RData.Kids := ExchangeString;
  ProcessKidsExchange := True;
end;

(* HAS THE WORD THE SHAPE OF A FIELD DAY CLASS -- one or two digits and one
  letter, in either order ('3O', '12A', 'O3')? The SHAPE only: which letters a
  contest takes is its ValidateClass. aClass is the class as it is sent, the
  digits first; the word itself when it has another shape. Issue 513. *)
function HasFieldDayClassShape(const aWord: Str10; out aClass: Str10): boolean;
var
  digits: Str10;
  letter: AnsiChar;
  i: integer;
begin
  aClass := aWord;
  Result := False;
  if not (Length(aWord) in [2, 3]) then
     begin
     Exit;
     end;
  if aWord[1] in ['0'..'9'] then
     begin
     letter := aWord[Length(aWord)];
     digits := Copy(aWord, 1, Length(aWord) - 1);
     end
  else
     begin
     letter := aWord[1];
     digits := Copy(aWord, 2, Length(aWord) - 1);
     end;
  if not (letter in ['A'..'Z', 'a'..'z']) then
     begin
     Exit;
     end;
  for i := 1 to Length(digits) do
     begin
     if not (digits[i] in ['0'..'9']) then
        begin
        Exit;
        end;
     end;
  aClass := digits + letter;
  Result := True;
end;

(* WHICH OF A FIELD DAY EXCHANGE'S TWO WORDS IS THE SECTION -- issue 513, NY4I:
  "the exchange parser should be able to figure this out since the first string
  is a valid section." The swap asked only whether the second word began with a
  digit, so 'WPA O3' was refused for a section 'O3'.

  True: the FIRST word is the section and the second the class. In order:
    1. exactly one of the words is in the contest's file: it is the section;
    2. neither is, and exactly one has a class's shape: the other one is the
       section, so it is the one the refusal names;
    3. the rule that stood here: the second word begins with a digit. *)
function FieldDaySectionIsFirst(const aFirst, aSecond: Str10): boolean;
var
  firstIsSection, secondIsSection: boolean;
  firstIsClass, secondIsClass: boolean;
  ignored: Str10;
begin
  firstIsSection := (aFirst <> '') and DomesticTableKnowsQTH(string(aFirst));
  secondIsSection := (aSecond <> '') and DomesticTableKnowsQTH(string(aSecond));
  if firstIsSection <> secondIsSection then
     begin
     Result := firstIsSection;
     Exit;
     end;

  firstIsClass := HasFieldDayClassShape(aFirst, ignored);
  secondIsClass := HasFieldDayClassShape(aSecond, ignored);
  if (not firstIsSection)            and
     (aSecond <> '')                 and
     (firstIsClass <> secondIsClass) then
     begin
     Result := secondIsClass;
     Exit;
     end;

  Result := (aSecond <> '') and (aSecond[1] in ['0'..'9']);
end;

function ProcessClassAndDomesticOrDXQTHExchange(Exchange: string {Str80}; var
  RXData: ContestExchange): boolean;

{ If the call is a domestic call, there must be a space between the Class
  and the Domestic QTH, in either order (issue 513).  If it is a not a domestic
  call the exchange must just be the Class.  In both cases, the Class must
  be at least two characters in length. }
{KK1L: 6.68 This needed to change for the new FD rules which allow all of Region 2 to participate.}
{           Now DX can send a class. Let's still force a check for domesticity and require both a }
{           class and section. For others if the second string of the exchange is blank I will }
{           "let it slide" and assume the first string is class (likely "DX"). }

var
  TempString, TempString2: Str10 {Str20};
  isClassValid: boolean;
  dx: boolean;
  factoryError: string;
  resolvedQTH: string;

  // ParseExchange writes up to 10 characters through a `var Str10`, and
  // RXData.ceClass is a string[3] -- FOUR bytes.  The two calls below used to
  // pass Str10(RXData.ceClass), a variable typecast that Delphi accepts
  // silently and that lets ParseExchange write SEVEN BYTES PAST the field,
  // over ZERO_04, Precedence, ceRadio and Check.  Parsing into a correctly
  // sized local and assigning back truncates instead, which is the defined
  // Pascal behaviour and what the 3-character field was asking for.
  // (FPC rejects the cast outright: "Typecast has different size (4 -> 11)".)
  classTemp: Str10;
  typedClass: Str10;   (* the class word as typed: where the caret goes *)
  thirdWord: Str10;
begin
  ProcessClassAndDomesticOrDXQTHExchange := False;
  logger.debug('Entered ProcessClassAndDomesticOrDXQTHExchange with Exchange of (%s)', [Exchange]);
  if DomesticCountryCall(RXData.Callsign) then
     begin
     dx := false;
     FillChar(RXData.ceClass, SizeOf(RXData.ceClass), 0);
     // Both ZOT added to prevent errors with bad data in log from corrected entry ny4i
     FillChar(RXData.QTHString, SizeOf(RXData.QTHString), 0);
     (* THE CLASS AND THE SECTION IN EITHER ORDER, found by the section --
       FieldDaySectionIsFirst. *)
     ParseExchange(Exchange, TempString, TempString2, thirdWord);
     if FieldDaySectionIsFirst(TempString, TempString2) then
        begin
        RXData.QTHString := TempString;
        typedClass := TempString2;
        end
     else
        begin
        typedClass := TempString;
        RXData.QTHString := TempString2;
        end;
     (* A REVERSED CLASS ('O3') IS READ AS '3O', whatever its letter: the
       contest's ValidateClass judges the letter. *)
     HasFieldDayClassShape(typedClass, classTemp);
     RXData.ceClass := classTemp;   // truncates to 3; see classTemp's note
     // if I enter 999D wtx, then correct it to 99d wtx, then length is of class is still 4. Fix that.
     logger.debug('Calling FoundDomesticQTH from ProcessClassAndDomesticOrDXQTHExchange - QTHString = (%s)', [RXData.QTHString]);
     if not FoundDomesticQTH(RXData) then
        begin
        (* THE FIELD DAYS' REFUSAL, WITH ITS REASON -- 2026-10-23, the same
          routine as every other domestic-QTH refusal (RefuseDomesticQTH).
          NY4I's stem 'Invalid ARRL Section' is kept, now a constant
          (TC_INVALIDARRLSECTION) as D7's note asked, and the brief reason is
          appended: '(WSX not in arrlsect.dom)', '(no QTH)', or
          '(MY COUNTRY is empty)'. Field Day is not a QSO party, so the
          host-area reason never applies. RefuseDomesticQTH writes the message
          only; the caret token below is this site's. *)
        RefuseDomesticQTH('ProcessClassAndDomesticOrDXQTHExchange',
                          TC_INVALIDARRLSECTION,
                          string(RXData.QTHString),
                          string(Exchange));
        ExchangeErrorToken := RXData.QTHString;   // Issue #1010: caret goes after the bad section
        Exit; // This was before the above code that flips the values. // ny4i 4.45.3
        end;
     isClassValid := ValidClass(RXData.ceClass);
     if not isClassValid then
        begin
        ExchangeErrorToken := typedClass;   // Issue #1010: caret goes after the bad class, as typed
        end;
     Result := IsClassValid;
     end
  else
     begin
     dx := true;
     {ParseExchange (Exchange, RXData.Class, RXData.QTHString, TempString);} {pre 6.68 statement}
     FillChar(RXData.ceClass, SizeOf(RXData.ceClass), 0);
     // Both ZOT added to prevent errors with bad data in log from corrected entry ny4i
     FillChar(RXData.QTHString, SizeOf(RXData.QTHString), 0);

     classTemp := '';
     ParseExchange(Exchange, classTemp, TempString, TempString2);
     RXData.ceClass := classTemp;   // truncates to 3; see classTemp's note
     // It used to be that only IARu Region 2 send a class butr the current ARRL FD rules simpl;y
     // state the following:
     //  DX stations send operating class and the term DX (i.e. 2A DX).
     if true {RxData.QTH.Continent in [NorthAmerica, SouthAmerica] } then
       // If IARU Region 2 then we get class (most likely 1D if they are home).
        begin
        isClassValid := ValidClass(RxData.ceClass);
        Result := isClassValid;
        end
     else
        begin
        Result := length(RXData.ceClass) in [2, 3];
        // If it is non-Region 2 DX, just make sure it is two or three characters.
        if not Result then
           begin
           ExchangeErrorMessage := TC_NOTENOUGHINFOINEXCHANGE;
           end;
        end;
     if Result then // If class passes, check QTH is DX
        begin
        (* WHAT A DX STATION MAY SEND IS THE CONTEST'S RULE -- phase F.

           This was the last `if contest = ...` in this routine: Winter Field
           Day accepts 'MX' where ARRL Field Day does not. Both now answer for
           themselves, so the two contests differ in two separate files rather
           than in one branch here.

           The contest returns what to STORE as well as whether it is legal,
           because an EMPTY exchange resolves to 'DX' -- a DX station sending
           only a class means DX -- and that substitution is a decision, not
           formatting.

           EVERY CONTEST IS ASKED SINCE M5b (2026-10-02) -- ExchangeContest,
           which answers a classless contest with its identity. The
           `TempString = 'DX'` chain that stood below, a copy of the Field
           Days' rule for a contest with no class, is deleted (inventory D2):
           only the two Field Days run this exchange, and both have a
           class. *)
        Result := ExchangeContest.ValidateDXQTH(string(TempString),
                                                resolvedQTH,
                                                factoryError);
        (* VIA AnsiString: a UnicodeString assigned straight to a
           ShortString narrows, but an AnsiString to a ShortString does not
           -- CLAUDE.md states exactly that, and it is why the step is here
           rather than a cast. The values are 'DX', 'MX' or what the operator
           typed into a Str10, so nothing can be lost. *)
        RXData.QTHString := AnsiString(resolvedQTH);
        if not Result then
           begin
           ExchangeErrorMessage := factoryError;
           end;
        end;
     //if TempString <> '' then RXData.QTHString := TempString;
     end;

  // Result is set in one of two paths above...

  //  ProcessClassAndDomesticOrDXQTHExchange :=
   // ProcessClassAndDomesticOrDXQTHExchange := (length(RXData.ceClass) in [2, 3]) and ((RxData.ceClass = 'A') or (RxData.ceClass = 'B') or (RxData.ceClass = 'C') or (RxData.ceClass = 'D') or (RxData.ceClass = 'E') or (RxData.ceClass = 'F'));
  logger.debug('Leaving ProcessClassAndDomesticOrDXQTHExchange with ceClass = (%s) and QTHString = (%s)', [RXData.ceclass, RXData.QTHString]);
end;

(* A TYPED WORD IN THE RS(T)'S PLACE, READ AS EVERY REPORT IS -- review H7,
  2026-11-16. Twelve parsers read the report inline: the strength alone
  through a table of their own (CW 509 + 10n, Phone 50 + n -- or 5 + n in the
  continent and JA prefecture parsers, so a Phone '5' was a report of 10, D7
  the same) and anything longer with StrToIntDef, unchecked, so '699' and
  '1234' were stored. They ask ReadRSTWord (tree.ValidRST behind its
  one-to-three-digit guard), the reading issue 330 made the only one.

  True: aRST is the report. False: the word is no report, ExchangeErrorMessage
  names it (SExchangeNotASignalReport, NY4I on issue 282: "If the operator
  entered an invalid code anywhere and we know it to be invalid, we should
  tell them"), and aRST is left alone. The word is cut to ten characters for
  ReadRSTWord, which refuses anything over three; the message names it as
  typed. *)

(* THE TYPED REPORT OF THESE TWELVE PARSERS: ReadRSTWord, WITH NO EXCEPTION.
  NY4I, 2026-11-16: "a three digit rst would never be acceptable in a phone
  contest regardless of the bug in D7". D7 took any number here (StrToInt of
  the word, no range check: C:\TR4W LOGSTUFF.PAS 1495, 2173, 2303, 3679, 3740,
  3783, 3795, 3940, 3963, 4593, 8855; POTA 4943, 4949), so a '599' typed on
  SSB was stored. That was a defect, not a behaviour to keep: on Phone a
  three-digit word is refused with the 'is not a signal report' message. An
  earlier version of this routine accepted 100..599 and stored the default 59;
  it is gone. *)
function ReadTypedReportWord(const aWord: string; out aRST: smallInt): boolean;
begin
  Result := ReadRSTWord(Str10(aWord), aRST);
end;

function ReadReportWordOrRefuse(const aWord: string; var aRST: smallInt): boolean;
var
  report: smallInt;
begin
  Result := ReadTypedReportWord(aWord, report);
  if Result then
     begin
     aRST := report;
     end
  else
     begin
     ExchangeErrorMessage := UnicodeFormat(SExchangeNotASignalReport, [aWord]);
     end;
end;

(* THE FIRST WORD ParseArray2 CUT, READ AS THE MODE'S RS(T) -- issue 330,
  2026-11-15. These sites called LOGSTUFF.SetRST, a second report check that
  had drifted from tree.ValidRST: on CW a lone strength 5 gave 514 where
  ValidRST gives 559, the CW floor was 111 (100) and the Phone floor 11 (10),
  and it had no Digital arm, so every Digital entry was refused. It is
  deleted; the one reading is ReadRSTWord's (ValidRST's), handed the word as
  typed so its one-to-three-digit guard applies. The report is written only
  when the word is one, as SetRST did: a refusal leaves RSTReceived alone. *)
function ReadReportOfFirstElement(var RXData: ContestExchange): boolean;
var
  word: Str10;
  report: smallInt;
begin
  (* An assignment, which truncates a word longer than ten characters; such
    a word is no report, and ReadRSTWord refuses anything over three. *)
  word := ParserArray.paElements[0].prString;
  Result := ReadRSTWord(word, report);
  if Result then
     begin
     RXData.RSTReceived := report;
     end;
end;

function ProcessRSTAgeAndPossibleSK(Exchange: ShortString; var RXData:
  ContestExchange): boolean;
const
  exNNUU: array[0..3] of ExchangeElementType = (eetNumber, eetNumber,
    eetUnknown, eetUnknown);
  exNMNU: array[0..3] of ExchangeElementType = (eetNumber, eetMixed, eetNumber,
    eetUnknown);
  exNNMN: array[0..3] of ExchangeElementType = (eetNumber, eetNumber, eetMixed,
    eetNumber);
var
  parsed: ContestExchange;
begin
  Result := False;
  (* PARSED ON A COPY, WRITTEN ONLY WHEN ACCEPTED (review M7, 2026-11-16):
    forms 3 and 4 wrote the age, and form 4 the report, before their last
    two exits, so an entry refused there left them in the QSO. *)
  parsed := RXData;
  if ParseArray2(Exchange) then // 4.66.2
     begin
     case ParserArray.paCount of
       1:
         if ParserArray.paElements[0].prType = eetNumber then
            begin
            parsed.Age := ParserArray.paElements[0].prInteger;
            Result := True;
            end;

       2:
         if Cardinal(ParserArray.paStatus) = Cardinal(exNNUU) then
            begin
            if not ReadReportOfFirstElement(parsed) then
               begin
               Exit;
               end;
            parsed.Age := ParserArray.paElements[1].prInteger;
            Result := True;
            end;

       3:
         if Cardinal(ParserArray.paStatus) = Cardinal(exNMNU) then
            begin
            parsed.Age := ParserArray.paElements[0].prInteger;
            if not IsAGoodCall(ParserArray.paElements[1].prString) then
               begin
               Exit;
               end;
            if not (ParserArray.paElements[2].prInteger in [0..255]) then
               begin
               Exit;
               end;
            parsed.QTHString := ParserArray.paElements[1].prString + ' ' +
              IntToStr(ParserArray.paElements[2].prInteger);
            Result := True;
            end;

       4:
         if Cardinal(ParserArray.paStatus) = Cardinal(exNNMN) then
            begin
            if not ReadReportOfFirstElement(parsed) then
               begin
               Exit;
               end;
            parsed.Age := ParserArray.paElements[1].prInteger;
            if not IsAGoodCall(ParserArray.paElements[2].prString) then
               begin
               Exit;
               end;
            if not (ParserArray.paElements[3].prInteger in [0..255]) then
               begin
               Exit;
               end;
            parsed.QTHString := ParserArray.paElements[2].prString + ' ' +
              IntToStr(ParserArray.paElements[3].prInteger);
            Result := True;
            end;
     end;
     end;

  if Result then
     begin
     RXData := parsed;
     end;
end;

function ProcessRSTAndContinentExchange(Exchange: ShortString {Str80}; var
  RXData: ContestExchange): boolean;

{ Any digits found at the start of the exchange will be used to determine
  the RS(T).  If the first character is not a digit, the default RS(T)
  will be used and the whole exchange will be used as the QTH. }

var
  TempString: Str80;
  QTHFound: boolean;
  ContPrefix: Str20;
  wordContinent: ContinentType;
  typedText: ShortString;

begin
  QTHFound := False;
  RXData.QTH.Continent := UnknownContinent;

  ProcessRSTAndContinentExchange := False;
  GetRidOfPrecedingSpaces(Exchange);
  GetRidOfPostcedingSpaces(Exchange);
  typedText := Exchange;

  if not StringHas(Exchange, ' ') and not StringIsAllNumbers(Exchange) then
     begin
     RXData.RSTReceived := DefaultRST;

     ContPrefix := UpperCase(Copy(Exchange, 1, 2));
     RXData.QTH.Continent := GetContinentFromString(ContPrefix);
     RXData.QTHString := Exchange;

     Result := RXData.QTH.Continent <> UnknownContinent;

     if not Result then
        begin
        ExchangeErrorMessage := TC_IMPROPERCONTINENT;
        end;

     Exit;
     end;

  while Exchange <> '' do
     begin
     TempString := RemoveLastString(Exchange);

     if StringIsAllNumbers(TempString) and (RXData.RSTReceived = 0) then
        begin
        (* ReadRSTWord's reading (review H7): the Phone strength alone was
          5 + n here, so '5' was 10. *)
        if not ReadReportWordOrRefuse(string(TempString), RXData.RSTReceived) then
           begin
           Exit;
           end;
        end
     else if not StringIsAllNumbers(TempString) then
        begin
        (* THE CONTINENT IS IN THE WORD IN HAND (issue 335). It was read from
          the words still to the left, so '599 NA' looked at '599' and was
          refused; D7 has the same (LOGSTUFF.PAS 1497). A word that is no
          continent is refused, also beside one that is. Of two, the last one
          typed counts, as everywhere. *)
        wordContinent := GetContinentFromString(UpperCase(Copy(TempString, 1, 2)));
        if wordContinent = UnknownContinent then
           begin
           RXData.QTH.Continent := UnknownContinent;
           ExchangeErrorMessage := TC_IMPROPERCONTINENT;
           Exit;
           end;
        if not QTHFound then
           begin
           QTHFound := True;
           RXData.QTH.Continent := wordContinent;
           RXData.QTHString := TempString;
           end;
        end;
     end;

  if QTHFound then
     begin
     if RXData.RSTReceived = 0 then
        begin
        RXData.RSTReceived := DefaultRST;
        end;
     ProcessRSTAndContinentExchange := True;
     end
  else if typedText <> '' then
     begin
     ExchangeErrorMessage := TC_IMPROPERCONTINENT;   (* a report alone *)
     end;
end;

function ProcessNameQTHAndPossibleTenTenNumberExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;

(* PARSED ON A COPY, WRITTEN ONLY WHEN ACCEPTED -- issue 308, the sibling of
  issue 282: an unlisted QTH from a domestic station is refused through
  DomesticQTHFoundOrRefused, with its reason, and leaves the QSO as it was. *)
var
  TempString: ShortString {Str80};
  ThirdString, NumberString: Str10 {Str20};
  Result1: integer;
  typed: Str80;
  parsed: ContestExchange;
  //   tempstr20                       : Str20;
begin
  ProcessNameQTHAndPossibleTenTenNumberExchange := False;

  if Exchange = '' then
     begin
     Exit;
     end;

  typed := Exchange;
  parsed := RXData;
  TempString := Exchange;
  Exchange := '';

  parsed.TenTenNum := MAXWORD {-1};

  while TempString <> '' do
     begin
     NumberString := RemoveFirstString(TempString);

     if StringIsAllNumbers(NumberString) then
        begin
        ValChecked(NumberString, parsed.TenTenNum, Result1)
        end
     else
        begin
        Exchange := Exchange + NumberString + ' ';
        end;
     end;

  ParseExchange(Exchange, parsed.Name, parsed.QTHString, ThirdString);

  if not DomesticCountryCall(parsed.Callsign) then
     begin
     ProcessNameQTHAndPossibleTenTenNumberExchange := True
     end
  else
     begin
     ProcessNameQTHAndPossibleTenTenNumberExchange :=
        DomesticQTHFoundOrRefused('ProcessNameQTHAndPossibleTenTenNumberExchange',
                                  parsed, string(typed));
     end;

  if Result then
     begin
     RXData := parsed;
     end;
end;

function ProcessNameAndDomesticOrDXQTHExchange(Exchange: Str80; var RXData:
  ContestExchange): boolean;

{ Two entries with space, name is first. IF DX, then no QTH. }

var
  FirstString: Str10;
  SecondString: Str10;
  ThirdString: Str10;

begin
  ProcessNameAndDomesticOrDXQTHExchange := False;
  if Exchange = '' then
     begin
     Exit;
     end;
  // ParseExchange(Exchange, RXData.Name, RXData.QTHString, ThirdString);   // old parse
  ParseExchange(Exchange, FirstString, SecondString, ThirdString); //4.51.7
  // check for a corrected number
  if StringIsAllNumbers(ThirdString) then // n4af 4.51.7
     begin
     RXData.Name := FirstString;
     RXData.QTHString := ThirdString;
     end
  else
    {// check for a corrected name}if IsAlpha(ThirdString) then // 4.51.7
       begin
       RXData.Name := ThirdString;
       RXData.QTHString := SecondString;
       end
    else
       begin
       RXData.Name := FirstString;
       RXData.QTHString := SecondString;
       end;
  if not DomesticCountryCall(RXData.Callsign) then
     begin
     ProcessNameAndDomesticOrDXQTHExchange := True
     end
  else
     begin
     logger.debug('Calling FoundDomesticQTH from ProcessNameAndDomesticOrDXQTHExchange');
     ProcessNameAndDomesticOrDXQTHExchange := FoundDomesticQTH(RXData);

     (* THE STATE FIRST -- 'FL TOM' as well as 'TOM FL' (issue #169,
       TR4W#416, 2026-11-04). The name-first reading stays the rule: only
       when it found no QTH, the entry was two words and nothing more, and
       the FIRST word is a QTH and the second is letters only (a name, never
       a serial or a class -- the contest matrix caught 'CT 123' being
       taken as the name 123), are the two read the other way round. So a
       name that is also a QTH ("Del in DE") reads as it always did wherever
       both readings are a QTH ('DE CA' is Del in California), and an entry
       that was taken before is read exactly as before. A refusal is the
       name-first reading's, unchanged: the swap is tried only when it
       succeeds. *)
     if (not Result) and
        IsAlpha(SecondString) and
        (ThirdString = '') and
        DomesticTableKnowsQTH(string(FirstString)) then
        begin
        RXData.Name := SecondString;
        RXData.QTHString := FirstString;
        ProcessNameAndDomesticOrDXQTHExchange := FoundDomesticQTH(RXData);
        end;
     end;
  if Result = False then
     begin
     (* The one refusal, with its reason -- see RefuseDomesticQTH. *)
     RefuseDomesticQTH('ProcessNameAndDomesticOrDXQTHExchange',
                       TC_IMPROPERDOMESITCQTHORMISSINGNAME,
                       string(RXData.QTHString), string(Exchange));
     end;

end;

{ ---------------------------------------------------------------------------
  Shared county-line exchange helpers.

  Two exchange parsers accept more than one domestic QTH for a single QSO:
  ProcessRSTAndDomesticQTHExchange ("599 DAL/BAY") and
  ProcessQSONumberAndDomesticQTHExchange ("123 SLUI/MONT" -- the California
  and Pennsylvania QSO Party form).  Everything the two share about that
  lives here so they cannot drift apart: the tokenizer, the domestic-mults
  probe, and the "first county belongs to this QSO, the rest are queued" rule.

  What they do NOT share is what a numeric token means -- RS(T) for one, the
  received serial number for the other -- so numbers are handed back to the
  caller instead of being interpreted here.

  Issue #885 (county-line bridging), extended to the serial-number exchanges
  for CQP 2026.
  --------------------------------------------------------------------------- }

procedure SplitExchangeIntoNumbersAndDomesticQTHs(Exchange: ShortString;
  NumericTokens: TStringList; ValidQTHs: TStringList;
  UnknownTokens: TStringList);

{ Classify every token in Exchange as an all-numeric token, a valid domestic
  QTH, or neither -- returning each group in user-typed (left to right) order.

  A token that is NEITHER is handed back in UnknownTokens rather than dropped.
  It used to be discarded in silence, so "32 SLUI/MTY" -- a mistyped second
  county, and MTY is exactly the abbreviation people reach for when the file
  wants MONT -- logged one QSO for SLUI and lost the other leg with nothing
  said.  The operator cannot see a QSO that was never written.

  All '/' characters are mapped to spaces first, so a county-line exchange may
  be given either way: "SLUI/MONT" and "SLUI MONT" travel the same path. }

var
  TempString                            : Str80;
  ProbeRX                               : ContestExchange;
  i                                     : integer;

begin
  for i := 1 to Length(Exchange) do
     begin
     if Exchange[i] = '/' then
        begin
        Exchange[i] := ' ';
        end;
     end;

  { RemoveLastString returns the rightmost token, so the walk runs right to
    left; Insert(0, ...) rebuilds user-typed order in both lists. }

  while Exchange <> '' do
     begin
     TempString := RemoveLastString(Exchange);

     if TempString = '' then
        begin
        Continue;
        end;

     if StringIsAllNumbers(TempString) then
        begin
        NumericTokens.Insert(0, TempString);
        end
     else
        begin
        { Probe with a scratch ContestExchange so the walk can continue past
          the first match without disturbing the caller's record --
          FoundDomesticQTH writes DomMultQTH / DomesticQTH onto whatever
          record it is handed. }

        ProbeRX.Clear;
        ProbeRX.QTHString := TempString;

        if FoundDomesticQTH(ProbeRX) then
           begin
           ValidQTHs.Insert(0, TempString);
           end
        else
           begin
           UnknownTokens.Insert(0, TempString);
           end;
        end;
     end;
end;

procedure ReportIgnoredQTHTokens(const aCaller: string;
  UnknownTokens: TStringList);

{ Say what was thrown away.  Both parsers need this and they name themselves
  differently in the log, so the caller is passed in rather than the message
  being written out twice.

  DELIBERATELY NOT FATAL.  The valid counties in the exchange are real and the
  QSO should stand; refusing the whole entry would also change behaviour for
  the thirteen QSO parties on the RST parser, where a stray token has always
  been tolerated.  The operator is told and the QSO is logged, which is the
  difference between a warning and a silent loss.

  QuickDisplayError, not QuickDisplay: it beeps.  A message that only appears
  in a corner of the screen during a run rate is a message nobody reads. }

var
  i                                     : integer;
  IgnoredList                           : string;

begin
  if UnknownTokens.Count = 0 then
     begin
     Exit;
     end;

  IgnoredList := '';

  for i := 0 to UnknownTokens.Count - 1 do
     begin
     if IgnoredList <> '' then
        begin
        IgnoredList := IgnoredList + ' ';
        end;

     IgnoredList := IgnoredList + UnknownTokens[i];
     end;

  logger.Error('[%s] Ignored unrecognised QTH token(s): %s', [aCaller, IgnoredList]);
  QuickDisplayError(TC_IGNOREDUNKNOWNQTH + ' ' + IgnoredList);
end;

function ApplyFirstQTHAndQueueRest(ValidQTHs: TStringList;
  UnknownTokens: TStringList; const aCaller: string; const aExchange: string;
  var RXData: ContestExchange): boolean;

{ The first valid QTH in user-typed order belongs to the QSO being built: put
  it on RXData and re-run FoundDomesticQTH against the real record so that
  DomMultQTH / DomesticQTH carry the canonical name.  Every further QTH is
  queued for TryLogContact, which drains the queue immediately after writing
  this QSO and logs one more QSO per queued county -- all of them sharing the
  one transmitted serial number. }

(* Returns False, with ExchangeErrorMessage set and the failure logged, when
  the exchange named no recognisable domestic QTH at all -- through
  RefuseDomesticQTH since 2026-10-23, named for aCaller, so the reason names
  the first word that was not a QTH (UnknownTokens, in typed order), or says
  there was none. The callers logged the failure themselves before; the
  reason is the half they could not give. *)

var
  i                                     : integer;
  contestObject                         : TContestBase;
  countyCountError                      : string;
  refusedQTH                            : string;

begin
  Result := False;

  if ValidQTHs.Count = 0 then
     begin
     refusedQTH := '';
     if UnknownTokens.Count > 0 then
        begin
        refusedQTH := UnknownTokens[0];
        end;
     RefuseDomesticQTH(aCaller, TC_IMPROPERDOMESITCQTH, refusedQTH, aExchange);
     Exit;
     end;

  (* HOW MANY QTHs MAY THIS CONTEST'S EXCHANGE CLAIM?

     THE COUNT IS OURS AND THE LIMIT IS THE CONTEST'S. We have just tokenised
     the exchange, so the number is in hand; the rule about it belongs to the
     contest object, which is handed the NUMBER and never the list -- a
     contest that could see the QTHs would be one step from being handed the
     log to count them in.

     EVERYTHING EXCEPT A STATE QSO PARTY IS UNCHANGED, AND THAT SENTENCE USED
     TO BE WRONG. It read "a contest with no class, and any contest that has
     not established its limit, is unchanged ... this gate opens for everything
     TR4W accepted before" -- which was false the moment any contest acquired a
     class, because the inherited answer read ContestsArray's CountyLineAllowed
     boolean and a row without that field answered ZERO, refusing a second QTH.
     Arktika Spring hit it (fixed 2026-09-29).

     TContestBase.ValidateQTHCount now always passes, so ActiveContest being
     nil and ActiveContest being a non-QSO-party class give the SAME answer as
     each other and as TR4W before the factory existed. Only
     TContestStateQSOPartyBase overrides it, and only where a number was
     actually read out of a sponsor's rulebook. *)
  contestObject := ActiveContest(Contest);
  if contestObject <> nil then
     begin
     if not contestObject.ValidateQTHCount(ValidQTHs.Count,
                                           countyCountError) then
        begin
        ExchangeErrorMessage := countyCountError;
        logger.Error('[ApplyFirstQTHAndQueueRest] %s Counties = %d',
                     [countyCountError, ValidQTHs.Count]);
        Exit;
        end;
     end;

  RXData.QTHString := ValidQTHs[0];
  Result := FoundDomesticQTH(RXData);

  if not Result then
     begin
     RefuseDomesticQTH(aCaller, TC_IMPROPERDOMESITCQTH, ValidQTHs[0], aExchange);
     Exit;
     end;

  for i := 1 to ValidQTHs.Count - 1 do
     begin
     QueuePendingCounty(ValidQTHs[i]);
     end;
end;

function ProcessQSONumberAndDomesticQTHExchange(Exchange: Str80; var RXData:
  ContestExchange): boolean;

{ The QSO number and the domestic QTH may appear in either order.

  Multi-county handling: the operator can name more than one county in a
  single exchange when working a station that bridges a county line --

    "123 SLUI/MONT"   slash-separated
    "123 SLUI MONT"   space-separated
    "123SLUI/MONT"    number typed hard against the county, as always
    "SLUI/MONT 123"   either order

  The first valid county stays with THIS QSO; the rest are pushed onto
  uPendingCounties so TryLogContact writes one further QSO per county.

  A run of digits is split off as its own token, which reproduces the
  digit/letter split this function has always performed for "123SLUI".  That
  split is unambiguous for this exchange: no abbreviation in any domestic file
  used by the contests that select it (california_cty, pa_cty, va_cty,
  ukraine, grids) contains a digit -- re-verified against target/dom in this
  tree on 2026-08-31. }

var
  Normalized                            : ShortString;
  NumericTokens                         : TStringList;
  ValidQTHs                             : TStringList;
  UnknownTokens                         : TStringList;
  ConversionResult                      : integer;
  i                                     : integer;

begin
  Result := False;
  ClearPendingCounties;

  if Length(Exchange) = 0 then
     begin
     Exit;
     end;

  RXData.QTHString := '';

  { Insert a space at every digit <-> non-digit boundary so the QSO number is
    its own token even when typed hard against the county.  Separation on
    spaces and on '/' is handled by the splitter. }

  Normalized := '';

  for i := 1 to Length(Exchange) do
     begin
     if (i > 1)                                                                      and
        (Exchange[i] <> ' ')                                                         and
        (Exchange[i - 1] <> ' ')                                                     and
        (tCharIsNumbers(Char(Exchange[i])) <> tCharIsNumbers(Char(Exchange[i - 1]))) then
        begin
        Normalized := Normalized + ' ';
        end;

     Normalized := Normalized + Exchange[i];
     end;

  NumericTokens := TStringList.Create;
  ValidQTHs := TStringList.Create;
  UnknownTokens := TStringList.Create;

  try
     SplitExchangeIntoNumbersAndDomesticQTHs(Normalized, NumericTokens, ValidQTHs,
                                             UnknownTokens);

     { This exchange is "number and QTH": a bare QTH with no number has always
       been rejected here, and still is. }

     (* A MISSING OR BAD NUMBER IS SAID AS ONE -- 2026-10-23. Both said
       "Improper domestic QTH!!", which sent the operator to look at a
       county that was fine. *)
     if NumericTokens.Count = 0 then
        begin
        ExchangeErrorMessage := TC_NOQSONUMBERFOUND;
        logger.Error('[ProcessQSONumberAndDomesticQTHExchange] No QSO number in exchange (%s)', [Exchange]);
        Exit;
        end;

     ValChecked(NumericTokens[0], RXData.NumberReceived, ConversionResult);

     if ConversionResult <> 0 then
        begin
        ExchangeErrorMessage := TC_NOQSONUMBERFOUND;
        logger.Error('[ProcessQSONumberAndDomesticQTHExchange] Bad QSO number (%s)', [NumericTokens[0]]);
        Exit;
        end;

     (* A refusal is logged inside, with its reason. *)
     Result := ApplyFirstQTHAndQueueRest(ValidQTHs, UnknownTokens,
                                         'ProcessQSONumberAndDomesticQTHExchange',
                                         string(Exchange), RXData);

     if Result then
        begin
        { Only once the exchange stands.  A rejected exchange already reports
          itself above, and two complaints about one entry is noise. }

        ReportIgnoredQTHTokens('ProcessQSONumberAndDomesticQTHExchange', UnknownTokens);
        end;
  finally
     NumericTokens.Free;
     ValidQTHs.Free;
     UnknownTokens.Free;
     end;
end;

function ProcessQSONumberAndGridSquareExchange(Exchange: ShortString; var
  RXData: ContestExchange): boolean;
var
  TempString, NumberString: Str40;
  GridString: Str20;
  Result1: integer;

begin
  NumberString := '';
  GridString := '';

  Result := False;

  while (Exchange <> '') and ((NumberString = '') or (GridString = '')) do
     begin
     TempString := RemoveLastString(Exchange);

     if StringIsAllNumbers(TempString) then
        begin
        NumberString := TempString
        end
     else
        begin
        GridString := TempString;
        end;

     end;

  if GridString = '' then
     begin
     Exit;
     end;
  if NumberString = '' then
     begin
     NumberString := Copy(GridString, 1, length(GridString) - 4);
     if not StringIsAllNumbers(NumberString) then
        begin
        Exit;
        end;
     GridString := Copy(GridString, length(GridString) - 3, 4);
     end;

  if not GoodLookingGrid(GridString) then
     begin
     Exit;
     end;

  RXData.QTHString := GridString;

  ValChecked(NumberString, RXData.NumberReceived, Result1);

  if Result1 <> 0 then
     begin
     Exit;
     end;

  Result := FoundDomesticQTH(RXData);
end;

function ProcessQSONumberAndNameExchange(Exchange: ShortString {Str80}; var
  RXData: ContestExchange): boolean;

var
  TempString, NumberString, NameString: Str40;
  Result1: integer;

begin
  NumberString := '';
  NameString := '';

  ProcessQSONumberAndNameExchange := False;

  while (Exchange <> '') and ((NumberString = '') or (NameString = '')) do
     begin
     TempString := RemoveLastString(Exchange);

     if StringIsAllNumbers(TempString) then
        begin
        NumberString := TempString
        end
     else
        begin
        NameString := TempString;
        end;

     end;

  (* EVERY REFUSAL NAMES ITS REASON -- 2026-11-11. These exits said nothing,
    and ParametersOkay shows an error only when ExchangeErrorMessage is set,
    so in CW Open a name typed without its serial made Enter do nothing. The
    wording follows ProcessQSONumberAndDomesticQTHExchange; no token is
    named, since a missing field has no word to put the caret after. *)
  if (NumberString = '') and (NameString = '') then
     begin
     ExchangeErrorMessage := TC_NOTENOUGHINFOINEXCHANGE;
     Exit;
     end;

  if NumberString = '' then
     begin
     ExchangeErrorMessage := TC_NOQSONUMBERFOUND;
     Exit;
     end;

  if NameString = '' then
     begin
     ExchangeErrorMessage := SExchangeNoNameFound;
     Exit;
     end;

  RXData.Name := NameString;

  ValChecked(NumberString, RXData.NumberReceived, Result1);

  (* An all-digit word that does not fit the number (overflow) is a bad
    serial, said as the serial-and-QTH parser says it. *)
  if Result1 <> 0 then
     begin
     ExchangeErrorMessage := TC_NOQSONUMBERFOUND;
     Exit;
     end;

  ProcessQSONumberAndNameExchange := True;
end;

function ProcessQSONumberAndZoneExchange(Exchange: ShortString; var RXData:
  ContestExchange): boolean;
var
  string1, string2, string3: Str10;
begin

  Result := False;

  if StringIsAllNumbersOrSpaces(Exchange) then
     begin
     ParseExchange(Exchange, string1, string2, string3);
     if string2 <> '' then
        begin
        RXData.Zone := StrToIntDef(string1, 0);
        RXData.NumberReceived := StrToIntDef(string2, 0);
        Result := True;
        Exit;
        end;
     end;

  if length(Exchange) < 4 then
     begin
     ExchangeErrorMessage := TC_NOTENOUGHINFOINEXCHANGE;
     Exit;
     end;

  if not StringIsAllNumbers(Exchange) then
     begin
     Exit;
     end;

  RXData.Zone := Ord(Exchange[1]) - 48;
  RXData.NumberReceived := StrToIntDef(Copy(Exchange, 2, 4), 0);
  {
    if (Contest = UA4N) then
    begin
      if length(Exchange) > 4 then
      begin
        RXData.Zone := StrToIntDef(Copy(Exchange, 1, 2), 0);
        RXData.NumberReceived := StrToIntDef(Copy(Exchange, 3, 4), 0);
      end
      else
        Exit;
    end;
  }
  Result := True;
end;

function ProcessQSONumberAndGeoCoordinatesExchange(Exchange: ShortString
  {Str80}; var RXData: ContestExchange): boolean;

var
  TempString, NumberString, QTHString: Str20;
  Result1: integer;
  Lat, Long: integer;
begin

  NumberString := '';
  QTHString := '';

  Result := False;

  while (Exchange <> '') and ((NumberString = '') or (QTHString = '')) do
     begin
     TempString := RemoveLastString(Exchange);

     if StringIsAllNumbers(TempString) then
        begin
        NumberString := TempString
        end
     else
        begin
        //      if Contest = RUSSIAN160 then if LooksLikeRadio160Square(TempString) then QTHString := TempString;
        if LooksLikeAGeoCoordinates(TempString, Lat, Long) then
           begin
           QTHString := TempString;
           end;
        end;

     end;

  if (NumberString = '') or (QTHString = '') then
     begin
     Exit;
     end;

  RXData.QTHString := QTHString;

  ValChecked(NumberString, RXData.NumberReceived, Result1);

  Result := Result1 = 0;

end;

function ProcessQSONumberAndCoordinatesSumExchange(Exchange: ShortString; var
  RXData: ContestExchange): boolean;
var
  NumberString, QTHString: Str20;
  Result1, i: integer;

begin

  NumberString := '';
  QTHString := '';

  Result := False;

  NumberString := RemoveLastString(Exchange);
  QTHString := RemoveLastString(Exchange);
  if not StringIsAllNumbers(NumberString) then
     begin
     Exit;
     end;
  if not StringIsAllNumbers(QTHString) then
     begin
     if length(NumberString) < 3 then
        begin
        Exit;
        end;
     if (NumberString[1] = '1') or (NumberString[2] = '1') then
        begin
        i := 3
        end
     else
        begin
        i := 2;
        end;

     QTHString := Copy(NumberString, 1, i);
     NumberString := Copy(NumberString, i + 1, 10);
     if QTHString = '' then
        begin
        Exit;
        end;
     end;

  if length(QTHString) = 1 then
     begin
     Exit;
     end;
  if length(QTHString) > 3 then
     begin
     Exit;
     end;

  RXData.QTHString := QTHString;
  ValChecked(NumberString, RXData.NumberReceived, Result1);
  Result := Result1 = 0;
end;

{
function ProcessQSONumberAndCoordinatesSumExchange(Exchange: string; var RXData: ContestExchange): boolean;
var
  NumberString, QTHString          : Str20;
  Result1                          : integer;
begin

  NumberString := '';
  QTHString := '';

  Result := False;

  NumberString := RemoveLastString(Exchange);
  QTHString := RemoveLastString(Exchange);
  if not StringIsAllNumbers(NumberString) then Exit;
  if not StringIsAllNumbers(QTHString) then Exit;
  if length(QTHString) = 1 then Exit;
  if length(QTHString) > 3 then Exit;

  RXData.QTHString := QTHString;
  ValChecked(NumberString, RXData.NumberReceived, Result1);
  Result := Result1 = 0;
end;
}

(* RST AND/OR GRID: every word is a grid square or a signal report.

  A WORD THAT IS NEITHER REFUSES THE EXCHANGE -- Q115 (NY4I, 2026-10-18).
  This loop used to skip such a word, so '599 FN3' (a grid one character
  short) logged a QSO with no grid at all and said nothing. Every word is now
  read FIRST, before any field is written, and the leftmost word that is
  neither a grid (uGridShape.IsGoodLookingGrid, through Tree.GoodLookingGrid
  -- the Q37 rule: what may be logged is what may be measured) nor all digits
  is named in the message and is the caret's token (Issue #1010), as an
  improper section is.

  WHAT THE EXCHANGE MUST CARRY IS THE CONTEST'S, NOT THIS PARSER'S. It still
  accepts a signal report alone; a class that requires the grid says so in
  its own ParseReceivedExchange (TContestBase.RequireReceivedGrid) -- all five
  of today's callers do, because all five sponsors require it. *)
function ProcessRSTAndOrGridSquareExchange(Exchange: ShortString {Str80}; var
  RXData: ContestExchange): boolean;

var
  TestString: Str20;
  Words: ShortString;
  BadWord: Str20;
  probeRST: smallInt;

begin
  ProcessRSTAndOrGridSquareExchange := False;
  RXData.DomesticQTH := '';
  //RXData.RSTReceived := 0;  // This seems like it should not be here. If it is set, why would we zero it out?   // ny4i

  if length(Exchange) = 0 then
     begin
     Exit;
     end;

  (* Last word first, as the parse below cuts them, so the word kept is the
    LEFTMOST bad one -- the first an operator typed. *)
  BadWord := '';
  Words := Exchange;
  while Words <> '' do
     begin
     TestString := RemoveLastString(Words);
     (* A NUMBER MUST BE A REPORT (review H7, 2026-11-16): ReadRSTWord's
       reading, not "all digits" -- '699' and '1234' were stored as reports. *)
     if (not GoodLookingGrid(TestString)) and (not ReadTypedReportWord(string(TestString), probeRST)) then
        begin
        BadWord := TestString;
        end;
     end;

  if BadWord <> '' then
     begin
     ExchangeErrorMessage := SysUtils.Format(SExchangeNotAGridOrReport, [string(BadWord)]);
     ExchangeErrorToken := BadWord;
     Exit;
     end;

  while Exchange <> '' do
     begin
     TestString := RemoveLastString(Exchange);

     if GoodLookingGrid(TestString) then
        begin
        if RXData.DomesticQTH = '' then
           begin
           RXData.DomesticQTH := TestString;
           RXData.QTHString := TestString;
           ProcessRSTAndOrGridSquareExchange := True;
           end;
        end
     else if (RXData.RSTReceived = 0) and ReadTypedReportWord(string(TestString), probeRST) then
        begin
        (* Every word that is no grid is a report by now -- the pre-scan
          refused any other. *)
        RXData.RSTReceived := probeRST;
        ProcessRSTAndOrGridSquareExchange := True;
        end;
     end;

  {ua4wli}
  if (RXData.DomesticQTH <> '') and (RXData.RSTReceived = 0) then
     begin
     case ExchangeMode of
       Phone: RXData.RSTReceived := 59;
     else
       RXData.RSTReceived := 599;
     end;
     end;

end;

function ProcessGridSquareExchange(Exchange: ShortString {Str80}; var RXData:
  ContestExchange): boolean;
begin
  Result := False;
  RXData.DomesticQTH := '';

  if length(Exchange) = 0 then
     begin
     Exit;
     end;

  if GoodLookingGrid(Exchange) then
     begin
     if RXData.DomesticQTH = '' then
        begin
        RXData.DomesticQTH := Exchange;
        RXData.QTHString := Exchange;
        Result := True;
        end;
     end

end;

function ProcessGrid2Exchange(Exchange: ShortString {Str80}; var RXData:
  // 4.90.11
  ContestExchange): boolean;
begin
  Result := False;
  RXData.DomesticQTH := '';

  if length(Exchange) = 0 then
     begin
     Exit;
     end;

  if GoodLookingGrid2(Exchange) then
     begin
     if RXData.DomesticQTH = '' then
        begin
        RXData.DomesticQTH := LeftStr(Exchange, 2);
        RXData.QTHString := Exchange;
        Result := True;
        end;
     end

end;

function ProcessRSTAndGridSquareExchange(Exchange: ShortString {Str80}; var
  RXData: ContestExchange): boolean;

var
  TestString: Str20;

begin
  ProcessRSTAndGridSquareExchange := False;
  RXData.DomesticQTH := '';
  RXData.RSTReceived := 0;

  if length(Exchange) = 0 then
     begin
     Exit;
     end;

  while Exchange <> '' do
     begin
     TestString := RemoveLastString(Exchange);

     if GoodLookingGrid(TestString) then
        begin
        if RXData.QTHString = '' then
           begin
           RXData.QTHString := TestString;
           end;
        end
     else if (RXData.RSTReceived = 0) and StringIsAllNumbers(TestString) then
        begin
        (* ReadRSTWord's reading (review H7). *)
        if not ReadReportWordOrRefuse(string(TestString), RXData.RSTReceived) then
           begin
           Exit;
           end;
        end;
     end;

  if (RXData.DomesticQTH <> '') and (RXData.RSTReceived = 0) then
     begin
     case ExchangeMode of
       Phone: RXData.RSTReceived := 59;
     else
       RXData.RSTReceived := 599;
     end;
     end;

  ProcessRSTAndGridSquareExchange := FoundDomesticQTH(RXData);
end;

function ProcessNameAndPossibleGridSquareExchange(Exchange: ShortString {Str80};
  var RXData: ContestExchange): boolean;

var
  TestString: Str80;

begin
  ProcessNameAndPossibleGridSquareExchange := False;
  RXData.DomesticQTH := '';
  RXData.Name := '';

  if length(Exchange) = 0 then
     begin
     Exit;
     end;

  while Exchange <> '' do
     begin
     TestString := RemoveLastString(Exchange);

     if GoodLookingGrid(TestString) then
        begin
        if RXData.DomesticQTH = '' then
           begin
           RXData.DomesticQTH := TestString;
           RXData.QTHString := TestString;
           end;
        end
     else if RXData.Name = '' then
        begin
        RXData.Name := TestString;
        end;
     end;

  ProcessNameAndPossibleGridSquareExchange := RXData.Name <> '';
end;

function ProcessQSONumberAndDomesticOrDXQTHExchange(Exchange: Str80; var RXData:
  ContestExchange): boolean;

var
  Result1: integer;
  FirstString, SecondString, ThirdString: Str10 {Str20};

begin
  ProcessQSONumberAndDomesticOrDXQTHExchange := False;

  { The DX branch below never queues counties, so clear the queue here
    rather than only in the domestic branch -- otherwise a DX call worked
    right after a county-line entry would inherit the stale queue. }

  ClearPendingCounties;

  if length(Exchange) = 0 then
     begin
     Exit;
     end;

  if not DomesticCountryCall(RXData.Callsign) then
     begin
     ParseExchange(Exchange, FirstString, SecondString, ThirdString);
     getridofprecedingspaces(FirstString);
     getridofprecedingspaces(SecondString);
     getridofprecedingspaces(ThirdString);
     if StringIsAllNumbers(FirstString) then
        begin
        ValChecked(FirstString, RXData.NumberReceived, Result1);
        ProcessQSONumberAndDomesticOrDXQTHExchange := Result1 = 0;
        end
     else if StringIsAllNumbers(SecondString) then
        begin
        ValChecked(SecondString, RXData.NumberReceived, Result1);
        ProcessQSONumberAndDomesticOrDXQTHExchange := Result1 = 0;
        end;

     RXData.QTHString := RXData.QTH.CountryID;
     end
  else
     begin
     ProcessQSONumberAndDomesticOrDXQTHExchange :=
       ProcessQSONumberAndDomesticQTHExchange(Exchange, RXData);
     end;

end;

procedure ParseExchangeIntoFields(Exchange: ShortString {Str80};
  var Entries: EntryArray;
  var NumberEntries: integer);

begin
  NumberEntries := 0;

  while Exchange <> '' do
     begin
     inc(NumberEntries);
     Entries[NumberEntries] := RemoveFirstString(Exchange);
     if NumberEntries = 10 then
        begin
        Exit;
        end;
     end;
end;

procedure ParseFourFields(sExch: Str80; var s1, s2, s3, s4: Str20);

type
  pSTRING = ^string;

var
  CharIndex, iDstPtrIndex: integer;
  bInField: boolean;
  aps: array[0..3] of pShortString;
  ps: pShortString;
  c: AnsiChar;

begin

  s1 := '';
  s2 := '';
  s3 := '';
  s4 := '';

  aps[0] := @s1;
  aps[1] := @s2;
  aps[2] := @s3;
  aps[3] := @s4;

  CharIndex := 1;
  iDstPtrIndex := 0;
  bInField := False;

  while (CharIndex <= length(sExch)) and (iDstPtrIndex <= 3) do
     begin
     c := sExch[CharIndex];
     inc(CharIndex);
     if c <> ' ' then
        begin
        if not bInField then
           begin
           bInField := True;
           ps := aps[iDstPtrIndex];
           ps^ := ps^ + c;
           end
        else
           begin
           ps^ := ps^ + c;
           end;
        end
     else if bInField then
        begin
        bInField := False;
        inc(iDstPtrIndex);
        end
     end;

end;

function LooksLikeACallSign(Call: Str40): boolean;

type
  GOT = (gotNIL, gotLETTER, gotNUMBER);

var
  CharIndex, nChanges: integer;
  gotWhat: GOT;

begin
  LooksLikeACallSign := false;
  (* NO CALL HOLDS AN '@'. A park with its location, 'US-4562@US-OR', has a
    call's letters and digits and ends in a letter, so it was taken out of the
    exchange as the corrected call and the QSO refused (issue 400). *)
  if Pos('@', Call) > 0 then
     begin
     Exit;
     end;

  (* A WORD THE CONTEST SAYS IS NOT A CALL -- the PCC's 'N/X' (4.83.7) stood
    here as `if contest = PCC`. TContestPCC.MayBeACallsign says it since M5b;
    every other contest has no objection to any word.

    ContestIdentity, NOT the active contest: the rule is what the contest IS
    and needs no station, and LOGDVP calls this routine too -- the identity is
    the registry's thread-safe answer, where ActiveContest rebuilds the
    station on every call. *)
  if not ContestIdentity(Contest).MayBeACallsign(string(Call)) then
     begin
     Exit;
     end;

  {MMAA contest}
  if length(Call) > 3 then
     begin
     if Call[1] in ['S', 'N'] then
       if Call[2] = 'A' then
         if Call[3] = '/' then
           if Call[4] in ['M', 'Y', 'Q', 'C'] then
              begin
              Exit;
              end;
     end;

  gotWhat := gotNIL;
  nChanges := 0;

  for CharIndex := 1 to length(Call) do
     begin
     if (Call[CharIndex] >= 'A') and (Call[CharIndex] <= 'Z') then
        begin
        if gotWhat = gotNUMBER then
           begin
           inc(nChanges);
           end;
        gotWhat := gotLETTER;
        end
     else if (Call[CharIndex] >= '0') and (Call[CharIndex] <= '9') then
        begin
        { Calls don't end with numbers unless already have '/' }

        if CharIndex = length(Call) then
           begin
           Exit;
           end;

        { Calls don't start with two numbers }

        if (gotWhat = gotNUMBER) and (CharIndex = 2) then
           begin
           Exit;
           end;

        if gotWhat = gotLETTER then
           begin
           inc(nChanges);
           end;

        gotWhat := gotNUMBER;
        end
     else if Call[CharIndex] = '/' then
        begin
        // A '/' at the very start or very end of the token cannot belong
        // to a callsign (no prefix or no body to suffix).
        if (CharIndex = 1) or (CharIndex = length(Call)) then
           begin
           LooksLikeACallSign := False;
           Exit;
           end;
        // Otherwise: do NOT return True here just because we found a '/'.
        // The legacy code returned True at the first interior '/' which
        // misfires for state-QP multi-county exchanges like "PIN/HIL" --
        // both halves are all-letter county codes that resemble nothing
        // like a real callsign.  Real callsigns require a letter<->digit
        // transition in the prefix/body, which the end-of-function
        // `nChanges >= 2` check enforces.  Tokens like "PIN/HIL" have
        // nChanges = 0 and correctly fail that check.  See the
        // Callsign-Update-Enable / Howie / county-line discussion.
        end;
     end;

  LooksLikeACallSign := (nChanges >= 2) and (gotWhat = gotLETTER);

end;

function ProcessQSONumberNameChapterAndQTHExchange(Exchange: Str80; var RXData:
  ContestExchange): boolean;

{ Used for the QCWA contest.  The Chapter might be 2 or 3 integers, of AL
  for At Large.

  Valid formats:
      QSO# NAME CHAPTER QTH or NAME CHAPTER QTH QSO#

  }

var
  FirstString, SecondString, ThirdString, FourthString: Str20;
  Result1: integer;

begin
  ProcessQSONumberNameChapterAndQTHExchange := False;

  if length(Exchange) < 9 then
     begin
     Exit;
     end;

  ParseFourFields(Exchange, FirstString, SecondString, ThirdString,
    FourthString);

  if StringIsAllNumbers(FirstString) then
     begin
     if not (StringIsAllNumbers(ThirdString) or (UpperCase(ThirdString) = 'AL'))
       then
        begin
        Exit;
        end;

     ValChecked(FirstString, RXData.NumberReceived, Result1);

     RXData.Name := SecondString;
     RXData.Chapter := UpperCase(ThirdString);
     RXData.DomesticQTH := FourthString;
     end

  else { Number at end? }

     begin
     if not StringIsAllNumbers(FourthString) then
        begin
        Exit;
        end;
     if not (StringIsAllNumbers(SecondString) or (UpperCase(SecondString) = 'AL'))
       then
        begin
        Exit;
        end;

     ValChecked(FourthString, RXData.NumberReceived, Result1);

     RXData.Name := FirstString;
     RXData.Chapter := UpperCase(SecondString);
     RXData.DomesticQTH := ThirdString;
     end;

  ProcessQSONumberNameChapterAndQTHExchange := True;
end;

function ProcessQSONumberNameAndDomesticOrDXQTHExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;

{ $Id: proc-nas.pas 1.2 94/09/09 01:48:52 jzap Exp $ }

{ The exchange must be at least 6 characters in length, with each entry
  separated by a space.

  > The new parse routine will put the first four exchange fields into
  > separate strings.  Each is checked to see if it looks like a callsign.
  > If it does, it is used to update the call and is removed; the other
  > strings move up.  What's left constitute the first, second, and third
  > entries described below.

  If the first entry is the QSO number, the second
  entry must be the name and the last entry the QTH string.  If the second
  entry is the QSO number, the first entry must be the name and the last
  entry the QTH.  If the last entry is to be the QSO number (this is
  normal if the program already knew the name and QTH as an initial
  exchange), then the first entry is the name, the second the QTH.  The
  QTH string is ignored if the call is outside the 49 states or Canada.
  If the name is different than that in the name database, it will be
  changed.  }

var
  TempString: Str20;
  NumberEntries, Result1: integer;
  DX: boolean;
  EntryList: EntryArray;

begin
  ProcessQSONumberNameAndDomesticOrDXQTHExchange := False;

  if length(Exchange) < 4 then
     begin
     ExchangeErrorMessage := TC_NOTENOUGHINFOINEXCHANGE;
     Exit;
     end;

  DX := not DomesticCountryCall(RXData.Callsign);

  ParseExchangeIntoFields(Exchange, EntryList, NumberEntries);

  { If we have multiple number entries at the end of the exchange,
    filter out the previous ones }

  while (NumberEntries > 3) and
    StringIsAllNumbers(EntryList[NumberEntries]) and
    StringIsAllNumbers(EntryList[NumberEntries - 1]) do
     begin
     EntryList[NumberEntries - 1] := EntryList[NumberEntries];
     dec(NumberEntries);
     end;

  if NumberEntries <= 3 then { Use old method }
     begin
     if StringIsAllNumbers(EntryList[1]) then
        begin
        ValChecked(EntryList[1], RXData.NumberReceived, Result1);
        RXData.Name := EntryList[2];
        if NumberEntries >= 3 then
           begin
           RXData.QTHString := EntryList[3];
           end;
        end
     else if StringIsAllNumbers(EntryList[2]) then
        begin
        ValChecked(EntryList[2], RXData.NumberReceived, Result1);
        RXData.Name := EntryList[1];
        if NumberEntries >= 3 then
           begin
           RXData.QTHString := EntryList[3];
           end;
        end
     else if StringIsAllNumbers(EntryList[3]) then
        begin
        ValChecked(EntryList[3], RXData.NumberReceived, Result1);
        RXData.Name := EntryList[1];
        RXData.QTHString := EntryList[2];
        end
     else
        begin
        ExchangeErrorMessage := TC_NOQSONUMBERFOUND;
        Exit;
        end;
     end

  else
    { We have four or more entries, use new procedure }if (NumberEntries = 4)
      then
       begin
       if StringIsAllNumbers(EntryList[2]) then
          begin
          ValChecked(EntryList[2], RXData.NumberReceived, Result1);
          RXData.Name := EntryList[3];
          RXData.QTHString := EntryList[4];
          end
       else if StringIsAllNumbers(EntryList[3]) then
          begin
          ValChecked(EntryList[3], RXData.NumberReceived, Result1);
          RXData.Name := EntryList[4];
          RXData.QTHString := EntryList[2];
          end
       else if StringIsAllNumbers(EntryList[1]) and
         StringIsAllNumbers(EntryList[4]) then
          begin
          ValChecked(EntryList[4], RXData.NumberReceived, Result1);
          RXData.Name := EntryList[2];
          RXData.QTHString := EntryList[3];

          end
       else

         { Last chance - five or more entries }if
         StringIsAllNumbers(EntryList[NumberEntries - 2]) then
            begin
            ValChecked(EntryList[NumberEntries - 2], RXData.NumberReceived, Result1);
            RXData.Name := EntryList[NumberEntries - 1];
            RXData.QTHString := EntryList[NumberEntries];
            end
         else if (NumberEntries = 4) then // n4af 4.51.6 allow name correction
           if ((IsAlpha(EntryList[4])) and (StringIsAllNumbers(EntryList[1])))
             then
              begin
              ValChecked(EntryList[1], RXData.NumberReceived, Result1);
              RXData.Name := EntryList[4];
              RXData.QTHString := EntryList[3];
              end;
       end;
  if (RXData.Name = '') or ((RXData.QTHString = '') and not DX) then
     begin
     ExchangeErrorMessage := TC_MISSINGQTHANDORNAME;
     Exit;
     end;

  if length(RXData.Name) < length(RXData.QTHString) then
     begin
     if RXData.Name <> CD.GetName(RXData.Callsign) then
       if (length(RXData.Name) = 2) or (length(RXData.Name) = 3) then
          begin
          TempString := RXData.Name;
          RXData.Name := RXData.QTHString;
          RXData.QTHString := TempString;
          end;
     end;

  { The DX QTH gets put in by the GetDXQTH routine in LogDupe when the mult
    check was performmed.  Otherwise, FoundDomesticQTH will put the domestic
    QTH in there for us.  }

  if not DomesticCountryCall(RXData.Callsign) then
     begin
     ProcessQSONumberNameAndDomesticOrDXQTHExchange := True
     end
  else if FoundDomesticQTH(RXData) then
     begin
     ProcessQSONumberNameAndDomesticOrDXQTHExchange := True
     end
  else
     begin
     TempString := RXData.Name;
     RXData.Name := RXData.QTHString;
     RXData.QTHString := TempString;

     if FoundDomesticQTH(RXData) then
        begin
        ProcessQSONumberNameAndDomesticOrDXQTHExchange := True
        end
     else
        begin
        (* The QTH AS IT WAS FIRST READ -- the swap above has put it in
          Name. The one refusal, with its reason -- see RefuseDomesticQTH. *)
        RefuseDomesticQTH('ProcessQSONumberNameAndDomesticOrDXQTHExchange',
                          TC_IMPROPERDOMESITCQTHORMISSINGNAME,
                          string(RXData.Name), string(Exchange));
        end;

     end;
end;

procedure ProcessSSEntry(InputString: Str80);

begin
  (* LIFTED TO uExchangeTokens AT M5b (2026-10-02), line for line, so the
    Sweepstakes class reads a word the way this parser does when it decides
    whether a refused exchange was missing its precedence (NY4I, design 7.10).
    One copy of the rule; this unit's SSEx is the record it fills. *)
  ProcessSweepstakesEntry(InputString, SSEx);
end;

function ProcessQSONumberPrecedenceCheckDomesticQTHExchange(Exchange: ShortString
  {Str80};
  var RXData: ContestExchange): boolean;

{ A new improved version!  It tries to maintain compatability with the old
  version, but allows the following:

  If an entry has one, two, three or four digits and the letter A, B or Q
  at the end, then it is assumed to be a number and a precedence.  The last
  of any of these type of entries is used.

  If an entry has two numbers and then at least two letters after it, it is
  assumed to be a check and a section.  Again, the last of any of these type
  of entries is used.

  If an entry is at least four chars long and does not start or end with a
  number or if it has a / in it, then it is assumed to be a callsign.  The
  call will override the callsign window call if it is different.  Again,
  the last on of these is used.
}

var
  Entries: array[0..10] of Str20;
  NumberEntries: integer;
  Entry, Result1: integer;

begin
  ProcessQSONumberPrecedenceCheckDomesticQTHExchange := False;

  FillChar(SSEx, SizeOf(SSEx), 0);
  FillChar(Entries, SizeOf(Entries), 0);
  if length(Exchange) < 6 then
     begin
     Exit;
     end;
  NumberEntries := 0;

  while (Exchange <> '') and (NumberEntries <= 10) do
     begin
     Entries[NumberEntries] := RemoveFirstString(Exchange);
     inc(NumberEntries);
     end;

  for Entry := NumberEntries - 1 downto 0 do
     begin
     ProcessSSEntry(Entries[Entry]);

     if (SSEx.Number <> '') and
       (SSEx.Prec <> CHR(0)) and
       (SSEx.Check <> '') and
       (SSEx.Section <> '') then
        begin
        ValChecked(SSEx.Number, RXData.NumberReceived, Result1);
        if Result1 <> 0 then
           begin
           Exit;
           end;

        RXData.Precedence := SSEx.Prec;
        RXData.Check := StrToIntDef(SSEx.Check, 0);

        if (length(SSEx.Check) <> 2) or not StringIsAllNumbers(SSEx.Check) then
           begin
           Exit;
           end;

        RXData.QTHString := SSEx.Section;

        if FoundDomesticQTH(RXData) then
           begin
           ProcessQSONumberPrecedenceCheckDomesticQTHExchange := True;
           Exit;
           end;
        end;
     end;
end;

function LooksLikeRST(Ex: Str80; var RST: smallInt {Word} {RSTString}; Mode:
  ModeType):
  boolean;

begin
  LooksLikeRST := False;
  if Mode = DIGITAL then
     begin
     LooksLikeRST := true;
     RST := StrToIntDef(Ex, -86);
     Exit;
     end;
  if Mode = CW then
     begin
     if length(Ex) <> 3 then
        begin
        Exit;
        end;

     if (Ex[1] >= '1') and (Ex[1] <= '5') and
       (Ex[2] >= '1') and (Ex[2] <= '9') and
       (((Ex[3] >= '1') and (Ex[3] <= '9')) or (UpCase(Ex[3]) = 'A')) then
        begin
        LooksLikeRST := True;
        RST := StrToIntDef(Ex, 0);
        end;
     Exit;
     end
  else
     begin
     case length(Ex) of

       2:
         if (Ex[1] >= '1') and (Ex[1] <= '5') and
           (Ex[2] >= '1') and (Ex[2] <= '9') then
            begin
            LooksLikeRST := True;
            RST := StrToIntDef(Ex, 0);
            end;

       3:
         if UpperCase(Copy(Ex, length(Ex), 1)) = 'A' then
           if (ExchangeBand = Band6) or (ExchangeBand = Band2) then
             if (Ex[1] >= '1') and (Ex[1] <= '5') and
               (Ex[2] >= '1') and (Ex[2] <= '9') then
                begin
                LooksLikeRST := True;
                RST := StrToIntDef(Ex, 0);
                end;
     end;
     end;

end;

(* THE ALL JA'S PREFECTURE NUMBERS: 02..48 and Hokkaido's 101..114 -- the
  list uContestAllJA.ALLJA_PREFECTURE_PATTERN states for OUR prefecture
  (DXLog's ALLJA.txt, NY4I 2026-11-23), so a number we may not send is not
  one we may receive. It was 02..50 here (D7), so 49 and 50 were logged; a
  unit test holds the two lists equal. A one-digit word ('2') is still a
  prefecture: allja.dom aliases 2 to 02.

  NO 'p' PREFIX any more (2026-11-24). The parser used to write 'p' + the
  digits and this test stripped it, but allja.dom keys on the bare number,
  so 'p101' was never found and every one-word entry was refused. *)
function ValidAllJAPrefecture(Prefecture: Str20): boolean;

var
  PrefectureValue, Result1: integer;

begin
  ValChecked(Prefecture, PrefectureValue, Result1);

  if Result1 <> 0 then
     begin
     ValidAllJAPrefecture := False;
     Exit;
     end;

  ValidAllJAPrefecture := ((PrefectureValue >= 2) and (PrefectureValue <= 48)) or
    ((PrefectureValue >= 101) and (PrefectureValue <= 114));
end;

function ProcessRSTAllJAPrefectureAndPrecedenceExchange(Exchange: ShortString
  {Str80}; var RXData: ContestExchange): boolean;

(* RS(T) + prefecture number + power letter (H, M, L, P).

  PARSED ON A COPY (2026-11-24): Work is the QSO as it came in, and RXData is
  written only when the entry is accepted, so a refusal leaves the QSO as it
  found it. Every refusal names its reason in ExchangeErrorMessage: Enter on
  '101 H' used to do nothing at all, with no message (the 'p' prefix, see
  ValidAllJAPrefecture).

  THE POWER LETTER IS REQUIRED, and read from THIS entry (Power), never from
  the record: the old answer was RXData.Precedence <> '', and Precedence is an
  AnsiChar, so a #0 compared as a one-character string and the test was
  always True -- '599 12' logged with no power class. The accepted letter is
  stored in the record's Power field. *)

var
  ExchangeString: ShortString;
  Entries: array[0..10] of ShortString;
  NumberEntries: integer;
  Work: ContestExchange;
  Power: AnsiChar;
  PrefectureNumber, PrefectureCode: integer;

begin
  Exchange := UpperCase(Exchange);
  Work := RXData;
  Power := #0;

  Work.RSTReceived := DefaultRST;

  ProcessRSTAllJAPrefectureAndPrecedenceExchange := False;

  (* Get power out of the way *)

  if StringHas(Exchange, 'H') then
     begin
     Power := 'H';
     Delete(Exchange, pos('H', Exchange), 1);
     end
  else if StringHas(Exchange, 'M') then
     begin
     Power := 'M';
     Delete(Exchange, pos('M', Exchange), 1);
     end
  else if StringHas(Exchange, 'L') then
     begin
     Power := 'L';
     Delete(Exchange, pos('L', Exchange), 1);
     end
  else if StringHas(Exchange, 'P') then
     begin
     Power := 'P';
     Delete(Exchange, pos('P', Exchange), 1);
     end;

  (* The prefecture is judged from this entry alone: a QTH the record
    already held must not pass for one typed now. *)
  Work.QTHString := '';

  GetRidOfPostcedingSpaces(Exchange);

  NumberEntries := 0;

  ExchangeString := Exchange;

  while ExchangeString <> '' do
     begin
     Entries[NumberEntries] := RemoveFirstString(ExchangeString);
     GetRidOfPrecedingSpaces(Entries[NumberEntries]);
     inc(NumberEntries);
     end;

  if NumberEntries = 1 then { Everything as one entry }
     begin
     if ExchangeMode = CW then
        begin
        case length(Entries[0]) of
          2, 3:
            if ValidAllJAPrefecture(Entries[0]) then
               begin
               Work.QTHString := Entries[0];
               end;

          4:
            if Copy(Entries[0], 2, 1) = '1' then (* S + 3 dig Pref? *)
               begin
               if ValidAllJAPrefecture(Copy(Entries[0], 2, 3)) then
                  begin
                  Work.QTHString := Copy(Entries[0], 2, 3);
                  end;
               end;

          5:
            if ValidAllJAPrefecture(Copy(Entries[0], 4, 2)) then
               begin
               Work.QTHString := Copy(Entries[0], 4, 2);
               end;

          6:
            if ValidAllJAPrefecture(Copy(Entries[0], 4, 3)) then
               begin
               Work.QTHString := Copy(Entries[0], 4, 3);
               end;

        end;
        end
     else
        begin (* SSB *)
        case length(Entries[0]) of

          2:
            if ValidAllJAPrefecture(Entries[0]) then
               begin
               Work.QTHString := Entries[0];
               end;

          3:
            if ValidAllJAPrefecture(Entries[0]) then
               begin
               Work.QTHString := Entries[0];
               end
            else if ValidAllJAPrefecture(Copy(Entries[0], 2, 2)) then
               begin
               Work.QTHString := Copy(Entries[0], 2, 2);
               end;

          4:
            if Copy(Entries[0], 2, 1) = '1' then
               begin
               if ValidAllJAPrefecture(Copy(Entries[0], 2, 3)) then
                  begin
                  Work.QTHString := Copy(Entries[0], 2, 3);
                  end;
               end
            else if ValidAllJAPrefecture(Copy(Entries[0], 3, 2)) then
               begin
               Work.QTHString := Copy(Entries[0], 3, 2);
               end;

          5:
            if ValidAllJAPrefecture(Copy(Entries[0], 3, 3)) then
               begin
               Work.QTHString := Copy(Entries[0], 3, 3);
               end;

        end;

        end;
     end;

  (* Two entries to look at: the prefecture is the second word, or the only
    one of the two that is a prefecture. (D7's commented-out RS(T) reads of
    the other word are gone; see git history.) *)

  if NumberEntries = 2 then
     begin
     if ValidAllJAPrefecture(Entries[1]) then
        begin
        Work.QTHString := Entries[1];
        end
     else if ValidAllJAPrefecture(Entries[0]) and
             (not StringHasNumber(Entries[1])) then
        begin
        (* '48 A': a prefecture followed by a stray word that is no number
           (a letter that is not a power class). The prefecture is the
           first word and the refusal that follows is about the POWER class;
           reading only the second word blamed a good prefecture (NY4I,
           2026-11-24). *)
        Work.QTHString := Entries[0];
        end;
     end;

  if not ValidAllJAPrefecture(Work.QTHString) then
     begin
     logger.Info('[ProcessRSTAllJAPrefectureAndPrecedenceExchange] no prefecture in (%s)',
                 [string(Exchange)]);
     ExchangeErrorMessage := SExchangeAllJAPrefecture;
     Exit;
     end;
  if not DomesticQTHFoundOrRefused('ProcessRSTAllJAPrefectureAndPrecedenceExchange',
                                   Work, string(Exchange)) then
     begin
     Exit;
     end;
  if Power = #0 then
     begin
     logger.Info('[ProcessRSTAllJAPrefectureAndPrecedenceExchange] no power letter in (%s)',
                 [string(Exchange)]);
     ExchangeErrorMessage := SExchangeAllJAPower;
     Exit;
     end;

  (* THE RECEIVED PREFECTURE IS ITS OWN FIELD as well as the QTH (NY4I,
     2026-11-24: the Edit QSO form's Prefecture box stayed empty beside a
     QTH of 12). Its number is the resolved key, 02..48 or 101..114, so it
     fits the column's byte. *)
  ValChecked(string(Work.DomesticQTH), PrefectureNumber, PrefectureCode);
  if (PrefectureCode = 0) and (PrefectureNumber > 0) and (PrefectureNumber < MAXBYTE) then
     begin
     Work.Prefecture := PrefectureNumber;
     end;

  (* THE RECEIVED POWER CLASS IS THE POWER FIELD (rcvd_power), not the
     Sweepstakes precedence it rode in until 2026-11-24 (NY4I: a contest
     field gets its own field, never another's). A log saved before that
     day still holds the letter in Precedence; uContestAllJA.
     AllJAReceivedPowerClass reads either. *)
  Work.Power := Power;
  RXData := Work;
  ProcessRSTAllJAPrefectureAndPrecedenceExchange := True;
end;

function ProcessRSTAndAgeExchange(Exchange: Str80; var RXData: ContestExchange):
  boolean;

{ The exchange must be made of only digits and spaces.  If the exchange has
  a space, the RS(T) is assumed to be the first entry, and the age the
  second.  You can enter just the strength of the RS(T) or the full report.
  The age must be two digits.  You can omit the space if you like.  The
  last two digits will be used for the age and the digits before that for
  the RS(T) information.                        }

var
  ExchangeString: ShortString;
  Entries: array[0..10] of ShortString {Str20};
  NumberEntries: integer;
  TempInt: integer;
begin
  RXData.RSTReceived := DefaultRST;

  ProcessRSTAndAgeExchange := False;

  if not StringIsAllNumbersOrSpaces(Exchange) then
     begin
     Exit;
     end;

  NumberEntries := 0;

  ExchangeString := Exchange;

  while ExchangeString <> '' do
     begin
     Entries[NumberEntries] := RemoveFirstString(ExchangeString);
     GetRidOfPrecedingSpaces(Entries[NumberEntries]);
     inc(NumberEntries);
     end;

  if (NumberEntries = 1) and ((length(Entries[0]) = 1) or (length(Entries[0]) =
    // 4.99.3
    2)) then
     begin
     TempInt := StrToIntDef(Entries[0], 0);
     if TempInt > 255 then
        begin
        Exit;
        end;
     RXData.Age := Byte(TempInt);
     ProcessRSTAndAgeExchange := True;
     Exit;
     end;

  if NumberEntries = 2 then
     begin
     if LooksLikeRST(Entries[0], RXData.RSTReceived, ExchangeMode) then
        begin
        RXData.Age := StrToIntDef(Entries[1], 0)
        end
     else if LooksLikeRST(Entries[1], RXData.RSTReceived, ExchangeMode) then
        begin
        RXData.Age := StrToIntDef(Entries[0], 0)
        end
     else
        begin
        RXData.Age := StrToIntDef(Entries[1], 0);
        end;

     ProcessRSTAndAgeExchange := RXData.Age <> 0 {length(RXData.Age) = 2};
     Exit;
     end;

  if NumberEntries = 3 then
     begin
     if LooksLikeRST(Entries[1], RXData.RSTReceived, ExchangeMode) then
        begin
        RXData.Age := StrToIntDef(Entries[2], 0)
        end
     else if LooksLikeRST(Entries[2], RXData.RSTReceived, ExchangeMode) then
        begin
        RXData.Age := StrToIntDef(Entries[1], 0)
        end
     else
        begin
        RXData.Age := StrToIntDef(Entries[2], 0);
        end;

     ProcessRSTAndAgeExchange := RXData.Age <> 0 {length(RXData.Age) = 2};
     Exit;
     end;

  case length(Exchange) of
    2:
      begin
        RXData.Age := StrToIntDef(Exchange, 0);
        ProcessRSTAndAgeExchange := True;
      end;

    3:
      begin
        //        Delete(DefaultRST, 2, 1);
        //        Insert(Exchange[1], DefaultRST, 2);
        //        RXData.RSTReceived := DefaultRST;
        Delete(Exchange, 1, 1);
        RXData.Age := StrToIntDef(Exchange, 0);
        ProcessRSTAndAgeExchange := RXData.Age <> 0 {length(RXData.Age) = 2};
      end;

    4:
      begin
        if ExchangeMode <> Phone then
           begin
           Exit;
           end;
        //        RXData.RSTReceived := Copy(Exchange, 1, 2);
        RXData.Age := StrToIntDef(Copy(Exchange, 3, 2), 0);
        ProcessRSTAndAgeExchange := True;
      end;

    5:
      begin
        if ExchangeMode <> CW then
           begin
           Exit;
           end;
        //        RXData.RSTReceived := Copy(Exchange, 1, 3);
        RXData.Age := StrToIntDef(Copy(Exchange, 4, 2), 0);
        ProcessRSTAndAgeExchange := True;
      end;
  end; { of case Length (Exchange) }
end;

function ProcessRSTAndPrefectureExchange(Exchange: Str80; var RXData:
  ContestExchange): boolean;

var
  ExchangeString: Str80;
  Entries: array[0..3] of Str80;
  NumberEntries: integer;

begin
  RXData.RSTReceived := DefaultRST;

  ProcessRSTAndPrefectureExchange := False;

  if not StringIsAllNumbersOrSpaces(Exchange) then
     begin
     Exit;
     end;

  if length(RXData.QTH.CountryID) < 2 then
     begin
     Exit;
     end;
  if not ((RXData.QTH.CountryID[1] = 'J') and (RXData.QTH.CountryID[2] in ['A',
    'D'])) then
     begin
     Exit;
     end;

  NumberEntries := 0;

  ExchangeString := Exchange;

  while ExchangeString <> '' do
     begin
     Entries[NumberEntries] := RemoveFirstString(ExchangeString);
     GetRidOfPrecedingSpaces(Entries[NumberEntries]);
     inc(NumberEntries);
     end;

  if (NumberEntries = 1) then
     begin
     RXData.QTHString := {'p' +}Entries[0];
     ProcessRSTAndPrefectureExchange := FoundDomesticQTH(RXData);
     Exit;
     end;

  if NumberEntries = 2 then
     begin
     if LooksLikeRST(Entries[0], RXData.RSTReceived, ExchangeMode) then
        begin
        RXData.QTHString := Entries[1]
        end
     else if LooksLikeRST(Entries[1], RXData.RSTReceived, ExchangeMode) then
        begin
        RXData.QTHString := Entries[0]
        end
     else
        begin
        RXData.QTHString := Entries[1];
        end;

     ProcessRSTAndPrefectureExchange := FoundDomesticQTH(RXData);
     Exit;
     end;

  {
    if NumberEntries = 3 then
    begin
      if LooksLikeRST(Entries[1], RXData.RSTReceived, ExchangeMode) then
        RXData.QTHString := 'p' + Entries[2]
      else
        if LooksLikeRST(Entries[2], RXData.RSTReceived, ExchangeMode) then
          RXData.QTHString := 'p' + Entries[1]
        else
          RXData.QTHString := 'p' + Entries[2];

      ProcessRSTAndPrefectureExchange := FoundDomesticQTH(RXData);
      Exit;
    end;
  }
  case length(Exchange) of
    2:
      begin
        //        RXData.QTHString := 'p' + Exchange;
        //        ProcessRSTAndPrefectureExchange := FoundDomesticQTH(RXData);
      end;

    3:
      begin
        {
                Delete(DefaultRST, 2, 1);
                Insert(Exchange[1], DefaultRST, 2);
                RXData.RSTReceived := DefaultRST;
                Delete(Exchange, 1, 1);
                RXData.QTHString := 'p' + Exchange;
                ProcessRSTAndPrefectureExchange := FoundDomesticQTH(RXData);
        }
      end;

    4:
      begin
        {
                if ExchangeMode <> Phone then Exit;
                RXData.RSTReceived := Copy(Exchange, 1, 2);
                RXData.QTHString := 'p' + Copy(Exchange, 3, 2);
                ProcessRSTAndPrefectureExchange := FoundDomesticQTH(RXData);
        }
      end;

    5:
      begin
        {
                if ExchangeMode <> CW then Exit;
                RXData.RSTReceived := Copy(Exchange, 1, 3);
                RXData.QTHString := 'p' + Copy(Exchange, 4, 2);
                ProcessRSTAndPrefectureExchange := FoundDomesticQTH(RXData);
        }
      end;
  end; { of case Length (Exchange) }
end;


function ProcessAgeAndQSONumberExchange(Exchange: ShortString; var RXData:
  ContestExchange): boolean;
var
  firststring, secondstring, thirdstring: str10;

begin
  ParseExchange(exchange, FirstString, SecondString, ThirdString); //n4af 04.42.4
  Result := False;
  if (SecondString = '') and (ThirdString = '') then
     begin
     exit; // n4af 4.45.7
     end;
  if length(Exchange) < 3 then
     begin
     Exit;
     end;
  if not StringIsAllNumbers(FirstString) then
     begin
     Exit;
     end;
  RXData.Age := StrToIntDef(FirstString, 0);
  if ThirdString <> '' then
     begin
     RXData.DomesticQTH := SecondString;
     RXData.NumberReceived := StrToIntDef(ThirdString, 0)
     end
  else
     begin
     RXData.NumberReceived := StrToIntDef(SecondString, 0);
     RXData.DomesticQTH := '';
     end;
  { if (ActiveMode = CW) or (ActiveMode = Digital) then  // 4.1193
   begin
     RXData.RSTReceived := 599;
     RXData.RSTSent := 599;
   end
   else
   begin
     RXData.RSTReceived := 59;
     RXData.RSTSent := 59;
   end;  }
  Result := True;
end;

function ProcessRSTAndDomesticQTHExchange(Exchange: ShortString {Str80}; var
  RXData: ContestExchange): boolean;

{ Any digits found at the start of the exchange will be used to determine
  the RS(T).  If the first character is not a digit, the default RS(T)
  will be used and the whole exchange will be used as the QTH.

  Multi-county handling (Issue #885): the operator can give more than one
  county in a single exchange when working a station bridging county lines:
    "DAL/BAY"      -- slash-separated
    "DAL BAY"      -- space-separated
    "599 DAL/BAY"  -- with RST
    "DAL/BAY CIT"  -- mixed forms / three counties
  All '/'-characters are mapped to spaces before tokenizing so both formats
  travel the same code path.  Every valid domestic QTH found in user-typed
  order is collected; the first becomes RXData.QTHString for THIS QSO and
  the rest are pushed onto uPendingCounties so TryLogContact can drain the
  queue and write a separate QSO for each. }

var
  TempString    : Str80;
  i             : Integer;
  NumericTokens : TStringList;
  ValidQTHs     : TStringList;
  UnknownTokens : TStringList;

begin
  ProcessRSTAndDomesticQTHExchange := False;
  ClearPendingCounties;

  GetRidOfPrecedingSpaces(Exchange);
  GetRidOfPostcedingSpaces(Exchange);

  // Treat slash-separated counties as space-separated (e.g. "DAL/BAY" =>
  // "DAL BAY") so a single tokenizer handles both formats.
  for i := 1 to Length(Exchange) do
    if Exchange[i] = '/' then
       begin
       Exchange[i] := ' ';
       end;

  // Single-token, non-numeric branch: still a single QTH after slash mapping
  // (e.g. plain "DAL").  Behavior unchanged from prior code.
  (* THE TEST IS uExchangeTokens's SINCE M5b, so the IARU class -- whose rule
    applies exactly when this branch is taken -- asks the same question. On
    the already trimmed and slash-mapped text here it is the test that stood
    here, character for character. *)
  if IsSingleNonNumericToken(string(Exchange)) then
     begin
     RXData.RSTReceived := DefaultRST;
     RXData.QTHString := Exchange;
     if length(Exchange) < 9 then // n4af 4.43.12
        begin
        ProcessRSTAndDomesticQTHExchange := FoundDomesticQTH(RXData)
        end
     else
        begin
        Result := False;
        end;
     if Result = False then
        begin
        (* NAME WHY -- 2026-09-20 for the setting, 2026-10-23 for the QTH.

          "Improper domestic QTH" is a complete description of what was
          refused and says nothing about WHY. NY4I typed K for a kilowatt
          into ARRL DX SSB with MY COUNTRY empty (2026-09-20), and typed CT
          as an out-of-state entrant in the Georgia QSO Party (2026-10-23).
          RefuseDomesticQTH gives the one reason for every parser: the
          empty MY COUNTRY first, else what was wrong with the QTH. Its
          header holds the rule. *)
        RefuseDomesticQTH('ProcessRSTAndDomesticQTHExchange',
                          TC_IMPROPERDOMESITCQTH,
                          string(Exchange), string(Exchange));
        end;
     (* IARU's ZONE FROM THE CALL, for a member society's single-word exchange,
       stood here as `if Contest = IARU` (NY4I 2026JUL07). It is the IARU
       class's rule since M5b: TContestIARU.ParseReceivedExchange, under the
       same shape and the same single-word test. *)
     Exit;
     end;

  { Multi-token branch.  The tokenizing, the domestic-mults probe and the
    "first county belongs to this QSO, the rest are queued" rule are shared
    with ProcessQSONumberAndDomesticQTHExchange -- see the helpers above.
    Here a numeric token is the RS(T). }

  NumericTokens := TStringList.Create;
  ValidQTHs := TStringList.Create;
  UnknownTokens := TStringList.Create;

  try
     SplitExchangeIntoNumbersAndDomesticQTHs(Exchange, NumericTokens, ValidQTHs,
                                             UnknownTokens);

     { The RIGHTMOST numeric token is the RS(T).  That is what the previous
       right-to-left walk selected: it took the first number it met, and its
       "RSTReceived = 0" guard stopped any further number overwriting it.
       The guard is kept here for the same reason -- an RS(T) already on the
       record is left alone. }

     if (NumericTokens.Count > 0)  and
        (RXData.RSTReceived = 0)   then
        begin
        TempString := NumericTokens[NumericTokens.Count - 1];

        (* ReadRSTWord's reading (review H7): any number was stored. The
          finally below frees the lists. *)
        if not ReadReportWordOrRefuse(string(TempString), RXData.RSTReceived) then
           begin
           Exit;
           end;
        end;

     if RXData.RSTReceived = 0 then
        begin
        RXData.RSTReceived := DefaultRST;
        end;

     (* A refusal is logged inside, with its reason. *)
     Result := ApplyFirstQTHAndQueueRest(ValidQTHs, UnknownTokens,
                                         'ProcessRSTAndDomesticQTHExchange',
                                         string(Exchange), RXData);

     if Result then
        begin
        ReportIgnoredQTHTokens('ProcessRSTAndDomesticQTHExchange', UnknownTokens);
        end;
  finally
     NumericTokens.Free;
     ValidQTHs.Free;
     UnknownTokens.Free;
     end;
end;

function ProcessRSTAndJAPrefectureExchange(Exchange: ShortString {Str80}; var
  RXData: ContestExchange): boolean;

{ A single entry is assumed to be the exchange and not RST. Two entries assume }
{ the RS(T) is the first provided it is 3 characters or less                   }

var
  TempString: Str80;
  QTHFound: boolean;
  resolved: ContestExchange;

begin
  QTHFound := False;

  ProcessRSTAndJAPrefectureExchange := False;
  GetRidOfPrecedingSpaces(Exchange);
  GetRidOfPostcedingSpaces(Exchange);

  if not StringHas(Exchange, ' ') then
     begin
     (* ONE WORD: the prefecture alone -- issue 308, the sibling of issue
       282. Parsed on a copy and written only when the lookup accepts it; an
       unlisted prefecture is refused with its reason. *)
     resolved := RXData;
     resolved.RSTReceived := DefaultRST;
     resolved.QTHString := Exchange;
     ProcessRSTAndJAPrefectureExchange :=
        DomesticQTHFoundOrRefused('ProcessRSTAndJAPrefectureExchange',
                                  resolved, string(Exchange));
     if Result then
        begin
        RXData := resolved;
        end;
     Exit;
     end;

  while Exchange <> '' do
     begin
     TempString := RemoveLastString(Exchange);

     if StringIsAllNumbers(TempString) and (RXData.RSTReceived = 0) and
       (length(TempString) < 4) then
        begin
        (* ReadRSTWord's reading (review H7): the Phone strength alone was
          5 + n here, so '5' was 10 (D7 the same). *)
        if not ReadReportWordOrRefuse(string(TempString), RXData.RSTReceived) then
           begin
           Exit;
           end;
        end
     else if not QTHFound then
        begin
        RXData.QTHString := TempString;
        if FoundDomesticQTH(RXData) then
           begin
           QTHFound := True;
           end;
        end;
     end;

  if QTHFound then
     begin
     if RXData.RSTReceived = 0 then
        begin
        RXData.RSTReceived := DefaultRST;
        end;
     ProcessRSTAndJAPrefectureExchange := True;
     Exit;
     end;

end;

function ProcessRSTAndQTHExchange(Exchange: ShortString {Str80}; var RXData:
  ContestExchange): boolean;

var
  RSTString: Str20;

begin
  GetRidOfPrecedingSpaces(Exchange);
  GetRidOfPostcedingSpaces(Exchange);

  if Exchange = '' then
     begin
     ProcessRSTAndQTHExchange := False;
     Exit;
     end;

  ProcessRSTAndQTHExchange := True;

  (* THE REPORT IS ReadRSTWord's READING (review H7, 2026-11-16): any number
    in the first or the last place was stored. A word in that place that is
    no report refuses the entry, naming it, before anything is written. The
    word holds no blank -- it is cut at one -- and is never empty here. *)
  RSTString := PrecedingString(Exchange, ' ');

  if StringIsAllNumbersOrSpaces(RSTString) then
     begin
     if not ReadReportWordOrRefuse(string(RSTString), RXData.RSTReceived) then
        begin
        ProcessRSTAndQTHExchange := False;
        Exit;
        end;
     RXData.QTHString := PostcedingString(Exchange, ' ');
     end
  else
     begin
     RSTString := Exchange;

     while StringHas(RSTString, ' ') do
        begin
        RSTString := PostcedingString(RSTString, ' ');
        end;

     if StringIsAllNumbersOrSpaces(RSTString) then
        begin
        if not ReadReportWordOrRefuse(string(RSTString), RXData.RSTReceived) then
           begin
           ProcessRSTAndQTHExchange := False;
           Exit;
           end;
        RXData.QTHString := Copy(Exchange, 1, length(Exchange) - length(RSTString)
          - 1);
        end
     else
        begin
        RXData.RSTReceived := DefaultRST;
        RXData.QTHString := Exchange;
        end;
     end;
end;

function ProcessRSTAndDomesticOrDXQTHExchange(Exchange: ShortString {Str80}; var
  RXData: ContestExchange): boolean;
var
  // State-QP rover detection (KG1S/MON): the country lookup in
  // ParametersOkay treats /M as a Great Britain prefix indicator and
  // sets RXData.QTH.Country to G, which causes DomesticCountryCall
  // below to return False and routes the exchange to the DX parser
  // (which discards the county).  Detect the rover form here and
  // force the domestic-parser route so MON gets logged as the county.
  RoverSlashPos : Integer;
  RoverProbeRX  : ContestExchange;
begin
  ProcessRSTAndDomesticOrDXQTHExchange := False;

  // Rover-form override: if the call has a /COUNTY suffix and COUNTY
  // validates as a domestic QTH, treat as domestic regardless of
  // DomesticCountryCall's verdict on the slashed form.
  RoverSlashPos := Pos('/', string(RXData.Callsign));
  if RoverSlashPos > 0 then
     begin
     RoverProbeRX.Clear;
     RoverProbeRX.QTHString := UpperCase(
        Copy(string(RXData.Callsign), RoverSlashPos + 1,
             Length(string(RXData.Callsign)) - RoverSlashPos));
     if FoundDomesticQTH(RoverProbeRX) then
        begin
        ProcessRSTAndDomesticOrDXQTHExchange :=
          ProcessRSTAndDomesticQTHExchange(Exchange, RXData);
        Exit;
        end;
     end;

  if DomesticCountryCall(RXData.Callsign) then
     begin
     ProcessRSTAndDomesticOrDXQTHExchange :=
       ProcessRSTAndDomesticQTHExchange(Exchange, RXData);
     Exit;
     end;

  //  if not ValidRST(Exchange, RXData.RSTReceived, ActiveMode) then Exit;
  //  ProcessRSTAndDomesticOrDXQTHExchange := True;

  ProcessRSTAndDomesticOrDXQTHExchange := ProcessRSTAndQTHExchange(Exchange,
    RXData);
end;

(* WHAT WSJT-X SENDS, TYPED ON A DIGITAL QSO (2026-11-25, NY4I: the exchange
  window shows the grid and the report as WSJT-X gave it, '-08 FN41').

  ONLY ON DIGITAL, ONLY WHEN THE FIRST WORD IS WSJT-X'S: a signed dB report
  ('-08', '+03', '-8') or a grid of four characters or more. Anything else --
  '599 TOM FL' on a digital QSO included -- is the ordinary reading, below. The
  dB report is stored as the QSO's received RST AS ITS SIGNED VALUE (-8), the
  same value uADIF stores for RST_RCVD '-08' (StrToIntDef keeps the sign), so
  an edit and an export treat the two sources alike. A grid is the QTH; a word
  that is neither is the name; a plain number is the RS(T) as ValidRST reads
  it. No report in the entry is the session's default.

  aHandled is False when the entry is not that shape (nothing written); the
  result is the parse's own answer when it is. *)
function ReadWSJTXTypedExchange(const aWords: array of Str10; var RXData:
  ContestExchange; out aHandled: boolean): boolean;
var
   i: integer;
   db: integer;
   gotRST: boolean;
   rst: smallInt;
   parsed: ContestExchange;
begin
   Result := True;
   aHandled := False;
   if (ExchangeMode <> Digital) or (aWords[0] = '') then
      begin
      Exit;
      end;
   if not (WSJTXReadDBReport(string(aWords[0]), db) or
           ((Length(aWords[0]) >= 4) and IsADIFGridSquare(string(aWords[0])))) then
      begin
      Exit;
      end;

   aHandled := True;
   parsed := RXData;
   gotRST := False;
   for i := 0 to High(aWords) do
      begin
      if aWords[i] = '' then
         begin
         Continue;
         end;
      if (not gotRST) and WSJTXReadDBReport(string(aWords[i]), db) then
         begin
         parsed.RSTReceived := smallInt(db);
         gotRST := True;
         end
      else if (Length(aWords[i]) >= 4) and (parsed.QTHString = '') and
              IsADIFGridSquare(string(aWords[i])) then
         begin
         parsed.QTHString := aWords[i];
         end
      else if (not gotRST) and StringIsAllNumbers(string(aWords[i])) then
         begin
         if not ReadReportWordOrRefuse(string(aWords[i]), rst) then
            begin
            Result := False;
            Exit;
            end;
         parsed.RSTReceived := rst;
         gotRST := True;
         end
      else if parsed.Name = '' then
         begin
         parsed.Name := aWords[i];
         end
      else if parsed.QTHString = '' then
         begin
         parsed.QTHString := aWords[i];
         end;
      end;
   if not gotRST then
      begin
      parsed.RSTReceived := DefaultRST;
      end;
   RXData := parsed;
end;

function ProcessRSTNameAndQTHExchange(Exchange: Str80; var RXData:
  ContestExchange): boolean;

{ Each entry of the exchange must be separated by spaces.  The following
  formats work:

   Entry  #1   Entry  #2   Entry  #3
   ---------   ---------   ---------
                                         (RS(T) = default, no QTH or name)
   Name                                  (RS(T) = default, no QTH)
   Name        QTH                       (RS(T) = default)
   Name        QTH         RS(T)         (Enter whole RS(T))
   Name        RS(T)                     (No QTH)
   Name        RS(T)       QTH           (Enter whole RS(T))
   RS(T)                                 (Enter whole RS(T), no QTH or name)
   RS(T)       Name                      (Enter whole RS(T), no QTH)
   RS(T)       QTH         Name          (Enter whole RS(T))             }

var
  FirstString, SecondString, ThirdString: Str10 {Str20};
  wsjtxHandled: boolean;

begin
  ProcessRSTNameAndQTHExchange := True;

  if Exchange = '' then
     begin
     if RXData.RSTReceived = 0 then
        begin
        RXData.RSTReceived := DefaultRST;
        end;
     Exit;
     end;

  ParseExchange(Exchange, FirstString, SecondString, ThirdString);

  (* WSJT-X's '-08 FN41' on a digital QSO (see ReadWSJTXTypedExchange). *)
  ProcessRSTNameAndQTHExchange :=
     ReadWSJTXTypedExchange([FirstString, SecondString, ThirdString], RXData,
                            wsjtxHandled);
  if wsjtxHandled then
     begin
     Exit;
     end;
  ProcessRSTNameAndQTHExchange := True;

  (* THE REPORT IS ReadRSTWord's READING (review H7, 2026-11-16): the first or
    the third word, when all digits, was stored as typed. One that is no
    report refuses the entry, naming it, before anything is written. *)
  if StringIsAllNumbers(FirstString) then
     begin
     if not ReadReportWordOrRefuse(string(FirstString), RXData.RSTReceived) then
        begin
        ProcessRSTNameAndQTHExchange := False;
        Exit;
        end;
     if ThirdString <> '' then
        begin
        RXData.QTHString := ThirdString;
        RXData.Name := SecondString;
        end
     else
        begin
        RXData.Name := SecondString;
        end;
     Exit;
     end;

  if StringIsAllNumbers(SecondString) then
     begin
     RXData.Name := FirstString;
     RXData.RSTReceived := DefaultRST;
     RXData.QTHString := SecondString;
     Exit;
     end;

  if StringIsAllNumbers(ThirdString) then
     begin
     if not ReadReportWordOrRefuse(string(ThirdString), RXData.RSTReceived) then
        begin
        ProcessRSTNameAndQTHExchange := False;
        Exit;
        end;
     RXData.Name := FirstString;
     RXData.QTHString := SecondString;
     Exit;
     end;

  if ThirdString <> '' then
     begin
     {
        ProcessRSTNameAndQTHExchange := False;
        Exit;
    }
     SecondString := SecondString + ' ' + ThirdString;
     end;

  RXData.Name := FirstString;
  RXData.QTHString := SecondString;
  RXData.RSTReceived := DefaultRST;
end;

(* GENERAL QSO'S EXCHANGE IS FREE-FORM, AND EACH WORD IS READ BY WHAT IT LOOKS
  LIKE, NOT WHERE IT STANDS (NY4I, 2026-12-02, operating as W1AW/4: "Several
  times the exchange I was given would be a signal report, a name and a
  state ... if I entered just KS in the exchange field, it put that in
  name"). ProcessRSTNameAndQTHExchange read by position, so a lone state was
  the name; that routine is unchanged because the BWQP still uses it.

  Every word, in any order:
    - all digits, the first one: the received RS(T), as ReadRSTWord reads it
      for the mode in force (a 599 on Phone is refused, as everywhere; on CW a
      two-digit 59 or 45 is the session default, ValidRST's rule). A number
      that is no report refuses the entry, naming the word.
    - on a Digital QSO, a signed dB report ('-08', '+03'): the received report
      as its signed value, as ReadWSJTXTypedExchange stores it.
    - four characters or more that are a Maidenhead grid (IsADIFGridSquare,
      the shape the ADIF export writes GRIDSQUARE from): the grid.
    - a state or province OF THE WORKED CALL'S COUNTRY (NY4I, 2026-12-02):
      uADIF.IsStateOrProvinceOfCallsCountry, asked with the CTY entity the
      call looked up to (RXData.QTH.CountryID -- ParametersOkay locates the
      call, after any correction, before it parses) and the word upper-cased.
      A call of the USA, Alaska or Hawaii takes the 50 states and DC; a
      Canadian call its provinces and territories; any other country none, so
      'AL' from a DL call is the name Al. A province from a US call is a name
      word too. Case cannot tell them apart: the entry field forces capitals.
      When more than one word is a state code, the LAST is the state and the
      earlier ones are part of the name -- the exchange is sent
      name-then-QTH, so 'AL MI' is Al in Michigan.
    - anything else, and any later number, grid or state code: the name, the
      words joined in the order typed (ten characters at most: Name is a
      Str10).

  WHERE THEY ARE STORED -- there is no state or grid field in the record:
    - the grid is DomesticQTH, the slot the ADIF export writes GRIDSQUARE
      from (PostUnit's tail, and TContestBase.ADIFReceivedGridSquare reads it
      first), as General QSO's ADIF import stores it;
    - the QTH (QTHString, the log's QTH column) is the state, else the grid.
  The typed state reaches ADIF STATE through General QSO's
  ADIFWorkedStationState, when ADIF allows it for the record's DXCC.
  No report in the entry is the session's default. The entry is read on a
  copy and written only when accepted. *)
function ProcessFreeFormRSTNameAndQTHExchange(Exchange: Str80; var RXData:
  ContestExchange): boolean;
var
  remaining: ShortString;
  word: Str80;
  words: array of string;
  i: integer;
  count: integer;
  stateIndex: integer;
  gridIndex: integer;
  rstIndex: integer;
  db: integer;
  rst: smallInt;
  nameText: string;
  parsed: ContestExchange;
begin
  Result := True;

  if Exchange = '' then
     begin
     if RXData.RSTReceived = 0 then
        begin
        RXData.RSTReceived := DefaultRST;
        end;
     Exit;
     end;

  (* Cut the words. RemoveFirstString reads line breaks as blanks and skips
    runs of blanks. *)
  remaining := Exchange;
  count := 0;
  SetLength(words, 0);
  while True do
     begin
     word := RemoveFirstString(remaining);
     if word = '' then
        begin
        Break;
        end;
     SetLength(words, count + 1);
     words[count] := string(word);
     Inc(count);
     end;

  parsed := RXData;
  parsed.RSTReceived := DefaultRST;
  rstIndex := -1;
  gridIndex := -1;
  stateIndex := -1;

  for i := 0 to count - 1 do
     begin
     if (rstIndex < 0) and StringIsAllNumbers(words[i]) then
        begin
        if not ReadReportWordOrRefuse(words[i], rst) then
           begin
           Result := False;
           Exit;
           end;
        parsed.RSTReceived := rst;
        rstIndex := i;
        end
     else if (rstIndex < 0)                 and
             (ExchangeMode = Digital)         and
             WSJTXReadDBReport(words[i], db) then
        begin
        parsed.RSTReceived := smallInt(db);
        rstIndex := i;
        end
     else if (gridIndex < 0)              and
             (Length(words[i]) >= 4)      and
             IsADIFGridSquare(words[i])   then
        begin
        gridIndex := i;
        end
     else if IsStateOrProvinceOfCallsCountry(string(RXData.QTH.CountryID),
                                             UpperCase(words[i])) then
        begin
        stateIndex := i;
        end;
     end;

  (* The name is every word that is not the report, the grid or the (last)
    state, in the order typed. *)
  nameText := '';
  for i := 0 to count - 1 do
     begin
     if (i = rstIndex) or (i = gridIndex) or (i = stateIndex) then
        begin
        Continue;
        end;
     if nameText = '' then
        begin
        nameText := words[i];
        end
     else
        begin
        nameText := nameText + ' ' + words[i];
        end;
     end;
  parsed.Name := Str10(Trim(Copy(nameText, 1, 10)));

  parsed.DomesticQTH := '';
  if gridIndex >= 0 then
     begin
     parsed.DomesticQTH := Str10(words[gridIndex]);
     end;
  if stateIndex >= 0 then
     begin
     parsed.QTHString := Str10(UpperCase(words[stateIndex]));
     end
  else if gridIndex >= 0 then
     begin
     parsed.QTHString := Str10(words[gridIndex]);
     end
  else
     begin
     parsed.QTHString := '';
     end;

  RXData := parsed;
end;

procedure LookForCutNumbers(var Exchange: ShortString {Str80});

var
  TempString, NewExchange: ShortString {Str80};

begin
  NewExchange := '';

  while Exchange <> '' do
     begin
     TempString := RemoveFirstString(Exchange);

     if not StringIsAllNumbers(TempString) then
        begin
        (* THE ONE TABLE OF CUT NUMBERS (2026-12-16): T O A U E N, upper case
          only, as the case statement that stood here -- so a contest's word
          rule (uDomesticKey.IsCWCutNumberWord: the PCC's, Arktika Spring's)
          accepts exactly the words this reads as a number. *)
        TempString := ShortString(uDomesticKey.CWCutNumberDigits(string(TempString)));
        end;

     NewExchange := NewExchange + TempString + ' '
     end;

  GetRidOfPostcedingSpaces(NewExchange);
  Exchange := NewExchange;
end;

function ProcessRSTAndQSONumberExchange(Exchange: ShortString {Str80}; var
  RXData: ContestExchange): boolean;

{ Each entry of the exchange must be separated by spaces.  The following
  formats work:

   Entry  #1   Entry  #2
   ---------   ---------
   RS(T)       QSO Number
   QSO Number                (RS(T) = default)

  You can enter just the strength of the RS(T) if you like.

  Cut QSO numbers are changed to numeric. }

var
  code: integer;

begin
  ProcessRSTAndQSONumberExchange := False;
  (* SAC'S RUSSIAN-STATION RULE (4.123.10) stood here as
    `if (contest = SACCW) or (contest = SACSSB)`. It is the SAC classes' rule
    since M5b -- TContestSACCW / TContestSACSSB.ParseReceivedExchange, under
    this shape, with live entry abandoned through the session exactly as
    initializeqso did here. *)
  LookForCutNumbers(Exchange);

  if StringIsAllNumbers(Exchange) then
     begin
     ValChecked(Exchange, RXData.NumberReceived, code);
     if code <> 0 then
        begin
        Exit;
        end;
     RXData.RSTReceived := DefaultRST;
     ProcessRSTAndQSONumberExchange := True;
     end
  else if ValidRST(Exchange, RXData.RSTReceived, ExchangeMode) then
     begin
     Exchange := RemoveFirstString(Exchange);
     ValChecked(Exchange, RXData.NumberReceived, code);
     if code <> 0 then
        begin
        exit;
        end;
     ProcessRSTAndQSONumberExchange := True;
     end
  else
     begin
     ExchangeErrorMessage := TC_NOQSONUMBERFOUND;
     end;

end;

function LooksLikePower(TestString: Str20): boolean;

{ Returns true if entry is all numbers, or all numbers with a W at the end }

var
  CharPos: integer;

begin
  LooksLikePower := False;

  if TestString = '' then
     begin
     Exit;
     end;

  TestString := UpperCase(TestString);

  for CharPos := 1 to length(TestString) do
     begin
     if not (TestString[CharPos] in ['0'..'9', 'W', 'M', 'R']) then
        begin
        Exit;
        end;
     {
    if ((TestString[CharPos] < '0') or (TestString[CharPos] > '9')) and
      (TestString[CharPos] <> 'W') and (TestString[CharPos] <> 'M') and
      (TestString[CharPos] <> 'R') then Exit;
    }
     end;

  LooksLikePower := True;
end;

function ProcessRSTPossibleDomesticQTHAndPowerExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;

{ RST MaybeQTH and Power.  Power will either have numbers and a W in it, or
  four numbers (for ARCI member number) }

var
  FirstString, SecondString, ThirdString: {STRING}Str10;
  ThirdStringRST, SecondStringRST, FirstStringRST: ShortString;

begin
  ProcessRSTPossibleDomesticQTHAndPowerExchange := False;

  ParseExchange(Exchange, FirstString, SecondString, ThirdString);

  if StringIsAllNumbers(ThirdString) and (length(ThirdString) <= 3) then
     begin
     ThirdStringRST := ThirdString;
     if not ValidRST(ThirdStringRST, RXData.RSTReceived, ExchangeMode) then
        begin
        Exit;
        end;
     end
  else if StringIsAllNumbers(SecondString) and (length(SecondString) <= 3) then
     begin
     SecondStringRST := SecondString;
     if not ValidRST(SecondStringRST, RXData.RSTReceived, ExchangeMode) then
        begin
        Exit;
        end;
     end
  else if StringIsAllNumbers(FirstString) and (length(FirstString) <= 3) then
     begin
     FirstStringRST := FirstString;
     if not ValidRST(FirstStringRST, RXData.RSTReceived, ExchangeMode) then
        begin
        Exit;
        end;
     end
  else if ExchangeMode = CW then
     begin
     RXData.RSTReceived := 599
     end
  else
     begin
     RXData.RSTReceived := 59;
     end;

  if LooksLikePower(ThirdString) then
     begin
     RXData.Power := ThirdString
     end
  else if LooksLikePower(SecondString) then
     begin
     RXData.Power := SecondString
     end
  else if LooksLikePower(FirstString) then
     begin
     RXData.Power := FirstString;
     end;

  if (ThirdString <> '') and (not LooksLikePower(ThirdString)) then
     begin
     RXData.QTHString := ThirdString
     end
  else if (SecondString <> '') and (not LooksLikePower(SecondString)) then
     begin
     RXData.QTHString := SecondString
     end
  else if (FirstString <> '') and (not LooksLikePower(FirstString)) then
     begin
     RXData.QTHString := FirstString;
     end;

  if RXData.Power = '' then
     begin
     Exit;
     end;

  { RXData.DXQTH is only there if it is a DX call }

  if RXData.DXQTH = '' then
     begin
     ProcessRSTPossibleDomesticQTHAndPowerExchange := FoundDomesticQTH(RXData)
     end
  else
     begin
     ProcessRSTPossibleDomesticQTHAndPowerExchange := True;
     end;
end;

function ProcessQSONumberAndPreviousQSONumber(Exchange: Str80; var RXData:
  ContestExchange): boolean;
var
  l: integer;

begin
  Result := False;
  l := length(Exchange);
  if not (l in [4..6]) then
     begin
     ExchangeErrorMessage := TC_NOTENOUGHINFOINEXCHANGE;
     Exit;
     end;
  if not StringIsAllNumbers(Exchange) then
     begin
     Exit;
     end;
  temprxdata.NumberReceived := StrToIntDef(Exchange, 0);
  rxdata.NumberReceived := StrToIntDef(Exchange, 0);
  PrevNr := Copy(Exchange, 1, 3); // 4.53.2

  Result := True;
end;

function ProcessRSTQSONumberAndDomesticQTHExchange(Exchange: Str80; var RXData:
  ContestExchange): boolean;

(* Each entry of the exchange must be separated by spaces.  The following
  formats work:

   Entry  #1   Entry  #2   Entry  #3
   ---------   ---------   ---------
   QTH         QSO Number                 (RS(T) = default)
   QTH         RS(T)       QSO Number
   QSO Number  QTH                        (RS(T) = default)
   RS(T)       QTH         QSO Number
   RS(T)       QSO Number  QTH

  You can enter just the strength of the RS(T) if desired. D7's table also
  listed a QTH alone ("QSO number = 1"); it never worked -- the number
  parser refuses the empty number -- and is refused with that message now.

  A REFUSAL WRITES NOTHING AND SAYS WHY (issue 282, 2026-11-12 -- NY4I: "If
  the operator entered an invalid code anywhere and we know it to be
  invalid, we should tell them"). The orders are read as D7 read them, on a
  copy that is kept only when the whole exchange was read. Until then a QTH
  the contest does not list -- and a missing one, and a number the number
  parser could not read -- were refused with NO message, leaving the QTH,
  RS(T) and number in the QSO. The QTH goes through
  DomesticQTHFoundOrRefused; an unreadable number says TC_NOQSONUMBERFOUND,
  as ProcessRSTQSONumberAndPossibleDomesticQTHExchange does. What was
  accepted still is. *)

var
  NumberString, FirstString, SecondString, ThirdString: Str10;
  Resolved: ContestExchange;

begin
  ProcessRSTQSONumberAndDomesticQTHExchange := False;
  if Exchange = '' then
     begin
     Exit;
     end;

  ParseExchange(Exchange, FirstString, SecondString, ThirdString);

  Resolved := RXData;
  if not StringIsAllNumbers(FirstString) then
     begin
     Resolved.QTHString := FirstString;
     if ThirdString <> '' then
        begin
        NumberString := SecondString + ' ' + ThirdString
        end
     else
        begin
        NumberString := SecondString;
        end;
     end
  else if not StringIsAllNumbers(SecondString) then
     begin
     Resolved.QTHString := SecondString;
     if ThirdString <> '' then
        begin
        NumberString := FirstString + ' ' + ThirdString
        end
     else
        begin
        NumberString := FirstString;
        end;
     end
  else
     begin
     Resolved.QTHString := ThirdString;
     NumberString := FirstString + ' ' + SecondString;
     end;

  if not ProcessRSTAndQSONumberExchange(NumberString, Resolved) then
     begin
     ExchangeErrorMessage := TC_NOQSONUMBERFOUND;
     Exit;
     end;

  if not DomesticQTHFoundOrRefused('ProcessRSTQSONumberAndDomesticQTHExchange',
                                   Resolved, string(Exchange)) then
     begin
     Exit;
     end;

  RXData := Resolved;
  ProcessRSTQSONumberAndDomesticQTHExchange := True;
end;

function ProcessRSTQSONumberAndGridSquareExchange(Exchange: Str80; var RXData:
  ContestExchange): boolean;

{ Each entry of the exchange must be separated by spaces.  The following
  formats work:

   Entry  #1   Entry  #2   Entry  #3
   ---------   ---------   ---------
   Grid                                    (RS(T) = default, QSO number = 1)
   Grid        QSO Number                  (RS(T) = default)
   Grid        RS(T)       QSO Number
   QSO Number  Grid                        (RS(T) = default)
   RS(T)       Grid        QSO Number
   RS(T)       QSO Number  Grid

  You can enter just the strength of the RS(T) if desired.      }

var
  NumberString, FirstString, SecondString, ThirdString: Str10;

begin
  ProcessRSTQSONumberAndGridSquareExchange := False;
  if Exchange = '' then
     begin
     Exit;
     end;

  ParseExchange(Exchange, FirstString, SecondString, ThirdString);

  if not StringIsAllNumbers(FirstString) then
     begin
     RXData.QTHString := FirstString;

     if ThirdString <> '' then
        begin
        NumberString := SecondString + ' ' + ThirdString
        end
     else
        begin
        NumberString := SecondString;
        end;
     end
  else if not StringIsAllNumbers(SecondString) then
     begin
     RXData.QTHString := SecondString;
     if ThirdString <> '' then
        begin
        NumberString := FirstString + ' ' + ThirdString
        end
     else
        begin
        NumberString := FirstString;
        end;
     end
  else
     begin
     RXData.QTHString := ThirdString;
     NumberString := FirstString + ' ' + SecondString;
     end;

  if ProcessRSTAndQSONumberExchange(NumberString, RXData) then
    if GoodLookingGrid(RXData.QTHString) then
       begin
       ProcessRSTQSONumberAndGridSquareExchange := FoundDomesticQTH(RXData);
       end;
end;
// n4af 4.51.2

function ProcessRSTQSONumberAndPossibleDomesticQTHExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;

(* THE FORMATS THAT WORK -- each entry separated by spaces (issue 282,
  2026-11-12: the table is what the code accepts, not what D7's said):

   Entry  #1   Entry  #2   Entry  #3
   ---------   ---------   ---------
   QSO Number                             (RS(T) = default, No QTH)
   QTH         QSO Number                 (RS(T) = default)
   QTH         RS(T)       QSO Number
   QSO Number  QTH                        (RS(T) = default)
   RS(T)       QTH         QSO Number
   RS(T)       QSO Number                 (No QTH)
   RS(T)       QSO Number  QTH

  You can enter just the strength of the RS(T) if desired.

  A QTH ALONE IS NOT ONE OF THEM. D7's table listed it ("QSO number = 1")
  and a branch handed a lone word to ProcessRSTAndDomesticQTHExchange and
  answered True whatever it said -- but no word is all digits then, so the
  no-number check below refused it first and the branch never ran (the
  matrix's "CT" row: No QSO number found!!). Deleted with this table's line.

  A REFUSAL WRITES NOTHING AND SAYS WHY (issue 282, extending issue 263's
  ruling to the standard order; Q115, a format never drops a word). Every
  order is parsed on a copy, Resolved, and the copy is kept only when the
  whole exchange was read: an unknown QTH is refused through
  RefuseDomesticQTH, and a number the number parser cannot read says
  TC_NOQSONUMBERFOUND. *)

var
  NumberString, FirstString, SecondString, ThirdString: Str10;
  Resolved: ContestExchange;
begin

  ProcessRSTQSONumberAndPossibleDomesticQTHExchange := False;
  if Exchange = '' then
     begin
     Exit;
     end;

  ParseExchange(Exchange, FirstString, SecondString, ThirdString);
  (* UK/EI's RULE -- a UK or Irish station must send more than one word --
    stood here as `if Contest = UKEI`. It is TContestUKEI's since M5b, made
    before this shape is parsed, as it was here. *)
  if not stringisallnumbers(FirstString) then //   n4af 4.42.9
    if not stringisallnumbers(SecondString) then
      if not stringisallnumbers(ThirdString) then
         begin
         ExchangeErrorMessage := TC_NOQSONUMBERFOUND;
         exit;
         end;

  (* A WORD, THEN A NUMBER (n4af 4.42.7) -- issue 263, 2026-11-11.

    D7 set the answer from FoundDomesticQTH and then overwrote it with True,
    so any word was taken as the QTH: '5NN 12 EU5' in the RSGB IOTA logged
    QTH '5NN', no island, 2 points. The word is the QTH only when the contest
    knows it; otherwise the entry is refused through RefuseDomesticQTH and
    the QSO is left as it was found. The QTH is resolved on a copy, as in
    ProcessRSTZoneAndPossibleDomesticQTHExchange, so a refusal writes
    nothing; FoundDomesticQTH's every answer is kept ('XXX' included).

    WITH A THIRD WORD THE ORDER IS QTH, RS(T), QSO NUMBER (issue 282,
    2026-11-12). The third word was ignored, so 'EU5 599 12' logged number
    599 and the table's 'QTH RS(T) QSO Number' could not be entered. The
    second and third words are now read as the RS(T) and the number, and an
    exchange whose third word is no number is refused rather than dropping
    it. Two words keep their old reading: the number alone, RS(T) as the
    engine left it. *)
  if not StringIsAllNumbers(FirstString) and StringIsAllNumbers(SecondString)
    then
     begin
     Resolved := RXData;
     Resolved.QTHString := FirstString;
     if not DomesticQTHFoundOrRefused('ProcessRSTQSONumberAndPossibleDomesticQTHExchange',
                                      Resolved, string(Exchange)) then
        begin
        Exit;
        end;
     if ThirdString = '' then
        begin
        Resolved.NumberReceived := StrToIntDef(SecondString, 0);
        end
     else
        begin
        NumberString := SecondString + ' ' + ThirdString;
        if not ProcessRSTAndQSONumberExchange(NumberString, Resolved) then
           begin
           ExchangeErrorMessage := TC_NOQSONUMBERFOUND;
           Exit;
           end;
        end;
     RXData.QTHString := FirstString;
     RXData.DomesticQTH := Resolved.DomesticQTH;
     RXData.DomMultQTH := Resolved.DomMultQTH;
     RXData.NumberReceived := Resolved.NumberReceived;
     RXData.RSTReceived := Resolved.RSTReceived;
     Result := True;
     Exit;
     end;

  (* THE STANDARD ORDERS, NUMBER FIRST, ON THE COPY (issue 282). *)
  Resolved := RXData;
  if not StringIsAllNumbers(SecondString) then
     begin
     Resolved.QTHString := SecondString;
     if ThirdString <> '' then
        begin
        NumberString := FirstString + ' ' + ThirdString
        end
     else
        begin
        NumberString := FirstString;
        end;
     end
  else
     begin
     Resolved.QTHString := ThirdString;
     NumberString := FirstString + ' ' + SecondString;
     end;

  if not ProcessRSTAndQSONumberExchange(NumberString, Resolved) then
     begin
     (* The number parser names only an unreadable RS(T); a number it could
        not read after one left the message empty. *)
     ExchangeErrorMessage := TC_NOQSONUMBERFOUND;
     Exit;
     end;

  if Resolved.QTHString <> '' then
     begin
     if not DomesticQTHFoundOrRefused('ProcessRSTQSONumberAndPossibleDomesticQTHExchange',
                                      Resolved, string(Exchange)) then
        begin
        Exit;
        end;
     end;

  RXData := Resolved;
  ProcessRSTQSONumberAndPossibleDomesticQTHExchange := True;
end;
{KK1L: 6.73 For Michigan QSO Party NOT WORKING!!!!!!}

function ProcessQSONumberAndPossibleDomesticQTHExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;

{ Each entry of the exchange must be separated by spaces.  The following
  formats work:

   Entry  #1   Entry  #2   Entry  #3
   ---------   ---------   ---------
   QSO Number                             (No QTH)
   QTH                                    (QSO number = 1)
   QTH         QSO Number
   QSO Number  QTH                                            }

(* A QTH THE CONTEST DOES NOT LIST IS REFUSED WITH A MESSAGE AND WRITES
  NOTHING (issue 282, 2026-11-12; NY4I: "If the operator entered an invalid
  code anywhere and we know it to be invalid, we should tell them"). The
  words are read exactly as before, onto a copy kept only when the entry is
  accepted; the lookup goes through DomesticQTHFoundOrRefused. A number that
  cannot be read is still refused WITHOUT a message, as before: in this
  reading an RS(T) in front ('599 123 CT') leaves no number word, so "no
  number" would misname it. NumberString starts empty -- it was read
  unassigned when the first two words were both numbers. *)

var
  NumberString, FirstString, SecondString, ThirdString: Str10;
  Resolved: ContestExchange;

begin
  ProcessQSONumberAndPossibleDomesticQTHExchange := False;
  if Exchange = '' then
     begin
     Exit;
     end;

  ParseExchange(Exchange, FirstString, SecondString, ThirdString);

  Resolved := RXData;
  NumberString := '';
  if not StringIsAllNumbers(FirstString) then
     begin
     Resolved.QTHString := FirstString;
     NumberString := SecondString;
     end;
  if not StringIsAllNumbers(SecondString) then // 4,93.2
     begin
     Resolved.QTHString := SecondString;
     NumberString := FirstString;
     end;

  if not StringIsAllNumbers(NumberString) then
     begin
     Exit;
     end;

  if Resolved.QTHString <> '' then
     begin
     if not DomesticQTHFoundOrRefused('ProcessQSONumberAndPossibleDomesticQTHExchange',
                                      Resolved, string(Exchange)) then
        begin
        Exit;
        end;
     end;

  Resolved.NumberReceived := StrToIntDef(NumberString, 0);
  RXData := Resolved;
  ProcessQSONumberAndPossibleDomesticQTHExchange := True;
end;

function ProcessNZFieldDayExchange(Exchange: ShortString {Str80}; var RXData:
  ContestExchange): boolean;

{ Each entry of the exchange must be separated by spaces.  The RST is
  optional.  The following formats will work:

  If in New Zealand:

   Entry  #1   Entry  #2   Entry  #3
   ---------   ---------   ---------
   RST         QSO Number  Zone
   QSO Number  Zone

  You can enter just the strength of the RS(T) if desired.

  If not in New Zealand:

   Entry  #1   Entry  #2
   ---------   ---------
   RST         QSO Number
   QSO Number

    }

var
  FirstString, SecondString, ThirdString: Str10;

begin
  ProcessNZFieldDayExchange := False;
  if Exchange = '' then
     begin
     Exit;
     end;

  if RXData.QTH.CountryID = 'ZL' then
     begin
     ParseExchange(Exchange, FirstString, SecondString, ThirdString);

     if ThirdString <> '' then
        begin
        if length(ThirdString) > 2 then
           begin
           Exit;
           end;
        RXData.Zone := StrToIntDef(ThirdString, 0);
        end
     else
        begin
        if (SecondString = '') or (length(SecondString) > 2) then
           begin
           Exit;
           end;
        RXData.Zone := StrToIntDef(SecondString, 0);
        //      if length(RXData.Zone) = 1 then RXData.Zone := '0' + RXData.Zone;
        end;

     //    if length(RXData.Zone) = 1 then RXData.Zone := '0' + RXData.Zone;
     RemoveLastString(Exchange);

     //    if not StringIsAllNumbers(RXData.Zone) then Exit;
     end;

  if ProcessRSTAndQSONumberExchange(Exchange, RXData) then
     begin
     ProcessNZFieldDayExchange := True;
     end;

end;

function ProcessRSTQTHNameAndFistsNumberOrPowerExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;

(* 599 QTH NAME FISTS# or 599 QTH NAME POWER.  Assumed to be FISTS # unless
  the number has a W at the end of it.  RST is optional.  QTH is required
  even for DX.  Name can only be one word.  Spaces required for each entry. *)

var
  NumberEntries, Address, Result1: integer;
  DX: boolean;
  EntryList: EntryArray;
  resolved: ContestExchange;

begin
  ProcessRSTQTHNameAndFistsNumberOrPowerExchange := False;

  if length(Exchange) < 4 then
     begin
     ExchangeErrorMessage := TC_NOTENOUGHINFOINEXCHANGE;
     Exit;
     end;

  (* PARSED ON A COPY, WRITTEN ONLY WHEN ACCEPTED -- issue 308, the sibling
    of issue 282: every exit below that refuses leaves the QSO as it was. *)
  resolved := RXData;

  DX := not DomesticCountryCall(resolved.Callsign);

  ParseExchangeIntoFields(Exchange, EntryList, NumberEntries);

  if StringIsAllNumbers(EntryList[1]) then
     begin
     (* ReadRSTWord's reading (review H7): it was StrToIntDef, so '699' was
       stored and '5' was a report of 5. A word that is no report is named;
       the copy keeps the QSO as it was. *)
     if not ReadReportWordOrRefuse(string(EntryList[1]), resolved.RSTReceived) then
        begin
        Exit;
        end;

     (* Remove the RST from the entry list *)

     if NumberEntries > 1 then
        begin
        for Address := 1 to NumberEntries - 1 do
           begin
           EntryList[Address] := EntryList[Address + 1];
           end;
        end;
     dec(NumberEntries);
     end
  else
     begin
     resolved.RSTReceived := 599; (* Use default RST *)
     end;

  (* We have removed the RST if it was there.  Should have QTH, Name
    and power or member # *)

  if NumberEntries < 2 then
     begin
     Exit; (* Not enough data *)
     end;

  if (NumberEntries = 2) and DX then
     begin
     resolved.QTHString := resolved.QTH.CountryID;
     resolved.Name := EntryList[1];

     if NumberEntries > 1 then
        begin
        for Address := 1 to NumberEntries - 1 do
           begin
           EntryList[Address] := EntryList[Address + 1];
           end;
        end;
     dec(NumberEntries);
     end
  else
     begin
     resolved.QTHString := EntryList[1];
     resolved.Name := EntryList[2];

     for Address := 1 to NumberEntries - 2 do
        begin
        EntryList[Address] := EntryList[Address + 2];
        end;
     NumberEntries := NumberEntries - 2;
     end;

  (* We should now just have the power or member number left *)

  if NumberEntries <> 1 then
     begin
     Exit;
     end;

  if StringIsAllNumbers(EntryList[1]) then (* member number *)
     begin
     ValChecked(EntryList[1], resolved.NumberReceived, Result1)
     end
  else
     begin
     resolved.Power := EntryList[1];
     end;

  if DX then
     begin
     ProcessRSTQTHNameAndFistsNumberOrPowerExchange := True
     end
  else
     begin
     (* An unlisted QTH is refused WITH its reason (issue 308). *)
     ProcessRSTQTHNameAndFistsNumberOrPowerExchange :=
        DomesticQTHFoundOrRefused('ProcessRSTQTHNameAndFistsNumberOrPowerExchange',
                                  resolved, string(Exchange));
     end;

  if Result then
     begin
     RXData := resolved;
     end;
end;

function ProcessRSTQSONumberAndRandomCharactersExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;

{ Each entry of the exchange must be separated by spaces.  The following
  formats work:

   Entry  #1   Entry  #2   Entry  #3
   ---------   ---------   ---------
   Chars                                  (RS(T) = default, QSO number = 1)
   Chars       QSO Number                 (RS(T) = default)
   Chars       RS(T)       QSO Number
   QSO Number  Chars                      (RS(T) = default)
   RS(T)       Chars       QSO Number
   RS(T)       QSO Number  Chars

  You can enter just the strength of the RS(T) if desired.      }

var
  NumberString, FirstString, SecondString, ThirdString: Str10;

begin
  ProcessRSTQSONumberAndRandomCharactersExchange := False;
  if Exchange = '' then
     begin
     Exit;
     end;

  ParseExchange(Exchange, FirstString, SecondString, ThirdString);

  if not StringIsAllNumbers(FirstString) then
     begin
     RXData.RandomCharsReceived := FirstString;
     if ThirdString <> '' then
        begin
        NumberString := SecondString + ' ' + ThirdString
        end
     else
        begin
        NumberString := SecondString;
        end;
     end
  else if not StringIsAllNumbers(SecondString) then
     begin
     RXData.RandomCharsReceived := SecondString;
     if ThirdString <> '' then
        begin
        NumberString := FirstString + ' ' + ThirdString
        end
     else
        begin
        NumberString := FirstString;
        end;
     end
  else
     begin
     RXData.RandomCharsReceived := ThirdString;
     NumberString := FirstString + ' ' + SecondString;
     end;

  if ProcessRSTAndQSONumberExchange(NumberString, RXData) then
     begin
     ProcessRSTQSONumberAndRandomCharactersExchange :=
       (length(RXData.RandomCharsReceived) = 5) and
       (length(RXData.RandomCharsSent) = 5);
     end;

end;

(* ONE WORD READ AS THE MODE'S RS(T) (issue 325): one to three digits that
  ValidRST takes -- 1..9 (the strength alone), 10..59, and 100..599 on CW and
  RTTY; 1..9 and 10..59 on Phone. The word is checked BEFORE ValidRST sees it,
  because ValidRST reads only a leading run of digits (LeadingInt): '5NN'
  would be 559 and '57X' 57, and a ten-digit word would overflow the integer.
  aRST is DefaultRST going in, so a report ValidRST takes without writing
  (10..59 off Phone) leaves the session's default. ValidRST is asked on a copy:
  it removes the word from the string it is given. *)
function ReadRSTWord(const aWord: Str10; out aRST: smallInt): boolean;
var
  probe: ShortString;
begin
  aRST := DefaultRST;
  Result := False;
  if (length(aWord) >= 1)                  and
     (length(aWord) <= 3)                  and
     StringIsAllNumbers(string(aWord))     then
     begin
     probe := aWord;
     Result := ValidRST(probe, aRST, ExchangeMode);
     end;
end;

function ProcessRSTAndPostalCodeExchange(Exchange: Str80; var RXData:
  ContestExchange): boolean;

(* Legal entries HA1 1TA, RS(T) HA1 1TA or HA1 1TA RS(T)

  THE RS(T) IS BOUNDED (issue 325, 2026-11-15). The word in the RS(T)'s place
  -- the first word when it is all digits, else the third -- was read with
  StrToIntDef and never checked: '699 HA1 1TA' and '0 HA1 1TA' logged reports
  of 699 and 0, and a third word that was no number ('HA1 1TA CT') was taken
  as the default report (D7 had no range check either). It is
  now ReadRSTWord's: an RS(T) the mode does not take is refused with
  SExchangeNotASignalReport, and the entry is parsed on a copy that is written
  only when accepted (the rule of issues 263, 274 and 308). No word in the
  RS(T)'s place is the default report, as before. *)

var
  FirstString, SecondString, ThirdString: Str10;
  rstWord: Str10;
  parsed: ContestExchange;

begin
  Result := False;
  if Exchange = '' then
     begin
     Exit;
     end;

  ParseExchange(Exchange, FirstString, SecondString, ThirdString);

  parsed := RXData;
  if not StringIsAllNumbers(FirstString) then
     begin
     parsed.QTHString := FirstString + ' ' + SecondString;
     rstWord := ThirdString;
     end
  else
     begin
     parsed.QTHString := SecondString + ' ' + ThirdString;
     rstWord := FirstString;
     end;

  (* THE POSTCODE IS REQUIRED (review M6, 2026-11-16): every legal entry
    above carries it, but an all-digit first word alone ('5', '599') made
    the QTH the blank between two missing words, and the QSO was logged with
    no postcode. Asked before the report, so '699' alone says what is
    missing. The sponsor's rules are not in the tree (docs/ContestRules has
    none); the header's legal entries are the statement this follows. *)
  if Trim(string(parsed.QTHString)) = '' then
     begin
     ExchangeErrorMessage := SExchangeNoPostcode;
     Exit;
     end;

  if rstWord = '' then
     begin
     parsed.RSTReceived := DefaultRST;
     Result := True;
     end
  else
     begin
     Result := ReadRSTWord(rstWord, parsed.RSTReceived);
     end;

  if Result then
     begin
     RXData := parsed;
     ExchangeErrorMessage := '';
     end
  else
     begin
     ExchangeErrorMessage := UnicodeFormat(SExchangeNotASignalReport, [string(rstWord)]);
     end;
end;

function ProcessRSTAndQSONumberOrFrenchDepartmentExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;
begin
  Result := False;

  (* CUT THE WORDS HERE (issue 332). Nothing filled ParserArray before this
    parser, here or in D7, so every typed entry was refused. The exchange, from
    the Coupe du REF rules of 20 April 2026, section 6: French stations send
    RST and department (overseas ones their prefix), everybody else RST and a
    serial number. Either is the last word typed, with or without the report,
    so more than two words is refused: "JOE CT 1234" logged 1234 as a serial.
    ParseArray2 stops after four words, which this still refuses. *)
  ParseArray2(Exchange);   (* paCount is the answer, not its result *)
  if (ParserArray.paCount <= 0) or (ParserArray.paCount > 2) then
     begin
     Exit;
     end;

  if ParserArray.paCount = 2 then
     begin
     if (ParserArray.paElements[0].prType <> eetNumber) or not
       ReadReportOfFirstElement(RXData) then
        begin
        Exit;
        end;
     end;

  if FrenchID(RXData.QTH.CountryID) then
     begin
     RXData.QTHString := ParserArray.paElements[ParserArray.paCount - 1].prString;
     if length(RXData.QTHString) = 1 then
        begin
        RXData.QTHString := '0' + RXData.QTHString;
        end;
     if FoundDomesticQTH(RXData) then
        begin
        Result := True;
        end;
     end
  else
     begin
     if ParserArray.paElements[ParserArray.paCount - 1].prType = eetNumber then
        begin
        RXData.NumberReceived := ParserArray.paElements[ParserArray.paCount -
          1].prInteger;
        Result := True;
        end;
     end;
end;

function ProcessRSTAndQSONumberOrDomesticQTHExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;

begin
  (* THREE POINT-METHOD TESTS STOOD HERE AND ARE THE CONTESTS' OWN SINCE M5b
    (2026-10-02): RAC (a VE0 station sends a serial), the PCC (letters are a
    QTH, digits a serial) and Arktika Spring (digits and blanks are a serial).
    Each read ActiveQSOPointMethod, so an operator's QSO POINT METHOD line
    reached them; each is now an override of ParseReceivedExchange on the
    contest's class -- the Canada Day and Canada Winter contests, TContestPCC
    and TContestArktikaSpring -- under this shape. What is left is the shape
    itself: a domestic station's QTH, anybody else's serial. *)
  if DomesticCountryCall(RXData.Callsign) then
     begin
     ProcessRSTAndQSONumberOrDomesticQTHExchange :=
       ProcessRSTAndDomesticQTHExchange(Exchange, RXData)
     end
  else
     begin
     ProcessRSTAndQSONumberOrDomesticQTHExchange :=
       ProcessRSTAndQSONumberExchange(Exchange, RXData);
     end;
end;

(* A 'sent/received' REPORT WORD: digits on one side of one '/' or both,
  '559/549', '559/', '/549'. Only digits, so a corrected call with a
  portable suffix, 'K6RB/P', is not one. *)
function IsReportPairWord(const aWord: string): boolean;
var
  i, slashes: integer;
begin
  Result := False;
  if Length(aWord) < 2 then
     begin
     Exit;
     end;
  slashes := 0;
  for i := 1 to Length(aWord) do
     begin
     if aWord[i] = '/' then
        begin
        Inc(slashes);
        end
     else if (aWord[i] < '0') or (aWord[i] > '9') then
        begin
        Exit;
        end;
     end;
  Result := slashes = 1;
end;

function OwnParkPrefix: string;
begin
  Result := Trim(Settings.My.ResolvedPark);
  if Result = '' then
     begin
     Result := POTAPrefixOfDXCC(ADIFDXCCOfCTYEntity(string(Settings.My.Country)));
     end;
end;

function ProcessRSTAndPOTAPark(Exchange: ShortString; var RXData:
  ContestExchange): boolean;
// Parses a POTA exchange of the form:
//   RST PARK              e.g. "57 US-0663"
//   RST PARK PARK         e.g. "57 US-0663 US-1234"   (2fer)
//   RST PARK PARK PARK    e.g. "57 US-0663 US-1234 US-5678"  (3fer, etc.)
//   PARK                  e.g. "US-0663"              (no RST)
//
// We tokenize the raw exchange string ourselves rather than using ParseExchange,
// which is hard-limited to three tokens and truncates the third field to
// Str10 (10 chars).  That truncation makes it impossible to carry two park
// refs in one field (e.g. "US-0663 US-1234" = 15 chars).
//
// Delimiter rules:
//   - Tokens are separated by spaces and/or commas, so the operator can type
//     "57 US-0663 US-1234" or "57 US-0663, US-1234" interchangeably.
//
// Multi-park handling (issue 399):
//   - ONE CONTACT IS ONE LOG RECORD, however many parks are named. All of them
//     are kept in it, in the order typed, each once (uReceivedParks: the first
//     in RXData.QTHString, the whole list beside it). Until 2026-12-21 every
//     further park was queued and logged as a record of its own.
//
// RST handling (NY4I, 2026-12-22 -- see THE REPORTS in the loop):
//   - A report alone is RSTReceived; 'sent/received' ('559/549', '559/',
//     '/549') sets RSTSent too. Two plain reports are refused.
//   - Non-numeric, non-park tokens are silently ignored.
var
  S          : string;    // Working copy of the exchange for easy manipulation
  Token      : string;    // Current token being examined
  Normalized : string;    // Token after NormalizePOTAReference()
  SpacePos   : Integer;   // Index of the next space delimiter
  SentFound  : Boolean;   // A report sent has been read ('559/')
  RcvdFound  : Boolean;   // A report received has been read ('549', '/549')
  report     : smallInt;  // A numeric token's reading as a report (ReadRSTWord)
  slashAt    : integer;   // Where the '/' of a 'sent/received' pair is
  AllParks   : string;    // Comma-separated list of all parks
begin
  // POTA is free-form -- any exchange (including empty) is valid. Always True,
  // except for more parks than a record holds.
  Result             := True;
  RXData.RSTReceived := DefaultRST;
  RXData.RSTSent     := DefaultRST;
  RXData.QTHString   := '';
  RXData.RcvdParks   := '';
  RXData.DomesticQTH := '';
  RXData.Name        := '';
  RXData.ExchString  := '';

  if Length(Exchange) = 0 then
     begin
     // Empty exchange is acceptable in POTA (defaults apply).
     Result := True;
     Exit;
     end;

  // Normalise delimiters: replace commas with spaces so the main loop only
  // needs to handle space-separated tokens.
  S := Exchange;
  for SpacePos := 1 to Length(S) do
     if S[SpacePos] = ',' then
        begin
        S[SpacePos] := ' ';
        end;

  SentFound := False;
  RcvdFound := False;
  AllParks  := '';

  // Walk token by token until the string is exhausted.
  while S <> '' do
     begin
     // Skip any run of leading spaces left by the previous iteration.
     while (S <> '') and (S[1] = ' ') do
        begin
        Delete(S, 1, 1);
        end;
     if S = '' then
        begin
        Break;
        end;

     // Extract the next whitespace-delimited token.
     SpacePos := Pos(' ', S);
     if SpacePos > 0 then
        begin
        Token := Copy(S, 1, SpacePos - 1);
        Delete(S, 1, SpacePos);
        end
     else
        begin
        Token := S;
        S := '';
        end;

     if Token = '' then
        begin
        Continue;
        end;

     // Try to interpret the token as a park reference.
     // NormalizePOTAReference returns the original token unchanged when it is not
     // a park reference (e.g. an RST value like "57" or "599").
     // A park may carry its location, 'US-4562@US-CA' (issue 400).
     Normalized := NormalizePOTAReference(Token, OwnParkPrefix);

     (* THE REPORTS (NY4I, 2026-12-22). A report typed alone is the one
       RECEIVED, as in every other contest: until today POTA alone stored it
       as the one sent. 'sent/received' logs both, '559/' the one sent (the
       received stays the default), '/549' the one received. Two plain
       reports cannot say which is which: refused. A report is read for the
       mode (ReadTypedReportWord): on CW '57' is no report and falls through
       to the note below, as before. *)
     slashAt := Pos('/', Token);
     if IsReportPairWord(Token) then
        begin
        if slashAt > 1 then
           begin
           if SentFound or
              not ReadReportWordOrRefuse(Copy(Token, 1, slashAt - 1), RXData.RSTSent) then
              begin
              if SentFound then
                 begin
                 ExchangeErrorMessage := SPOTATwoReports;
                 end;
              Result := False;
              Exit;
              end;
           SentFound := True;
           end;
        if slashAt < Length(Token) then
           begin
           if RcvdFound or
              not ReadReportWordOrRefuse(Copy(Token, slashAt + 1, MaxInt), RXData.RSTReceived) then
              begin
              if RcvdFound then
                 begin
                 ExchangeErrorMessage := SPOTATwoReports;
                 end;
              Result := False;
              Exit;
              end;
           RcvdFound := True;
           end;
        Continue;
        end;

     if IsPOTAReference(Normalized) then
        begin
        // Stored together after the loop, by the one writer of the list.
        if AllParks = '' then
           begin
           AllParks := Normalized
           end
        else
           begin
           AllParks := AllParks + ',' + Normalized;
           end;
        end
     else if ReadTypedReportWord(Token, report) then
        begin
        // A report alone: the one RECEIVED (see THE REPORTS above).
        // ReadRSTWord's reading (review H7, 2026-11-16; it was StrToIntDef,
        // any number). A number that is NO report falls through to the
        // free-form note below: POTA always logs.
        if RcvdFound then
           begin
           ExchangeErrorMessage := SPOTATwoReports;
           Result := False;
           Exit;
           end;
        RXData.RSTReceived := report;
        RcvdFound := True;
        end
     else if LooksLikeAState(UpperCase(Token)) then
        begin
        // State abbreviation (US or Canadian province) — store in DomesticQTH.
        // First one wins; extras fall through to ExchString below.
        if RXData.DomesticQTH = '' then
           begin
           RXData.DomesticQTH := UpperCase(Token)
           end
        else
           begin
           if RXData.ExchString = '' then
              begin
              RXData.ExchString := UpperCase(Token)
              end
           else
              begin
              RXData.ExchString := RXData.ExchString + ' ' + UpperCase(Token);
              end;
           end;
        end
     else if LooksLikeASection(UpperCase(Token)) then
        begin
        // ARRL section — store in DomesticQTH if not already taken by a state.
        if RXData.DomesticQTH = '' then
           begin
           RXData.DomesticQTH := UpperCase(Token)
           end
        else
           begin
           if RXData.ExchString = '' then
              begin
              RXData.ExchString := UpperCase(Token)
              end
           else
              begin
              RXData.ExchString := RXData.ExchString + ' ' + UpperCase(Token);
              end;
           end;
        end
     else
        begin
        // Check the token against the TRMASTER.DTA name database.
        // If it matches a known operator name, store it in Name (first match
        // wins).  Unknown tokens go to ExchString as free-form notes.
        // Either way the QSO is always saved — POTA exchange is free-form.
        if NameInOperatorSet(Token) and (RXData.Name = '') then
           begin
           RXData.Name := Token
           end
        else
           begin
           if RXData.ExchString = '' then
              begin
              RXData.ExchString := Token
              end
           else
              begin
              RXData.ExchString := RXData.ExchString + ' ' + Token;
              end;
           end;
        end;
     end;

  if AllParks <> '' then
     begin
     if not SetReceivedParks(RXData, AllParks) then
        begin
        // More parks than the record holds. Refused, never cut.
        ExchangeErrorMessage := SReceivedParksTooMany;
        Result := False;
        Exit;
        end;
     (* What "Repeat Last Location (2nd Op)" puts back is not decided here
       (issue 505): it is read from the last LOGGED contact when the key is
       pressed (MainUnit.LocationToRepeat). *)
     end;
end;

(* THERE ARE 40 CQ ZONES: a zone above 40 is refused in CQ zone mode (NY4I,
  issue 267, 2026-11-10). ITU zone mode is not limited here. ONE answer for
  both zone parsers that apply the limit (issue 274). 0 is not refused: '00'
  was accepted before the limit and is still. The European HF Championship's
  and KVP's licence year never reaches it: it has its own parser,
  ProcessRSTAndLicenceYearExchange, with its own messages (2026-11-11). *)
function ZoneIsAboveTheCQZones(aZone: integer): boolean;
begin
  Result := (CTY.ctyZoneMode = CQZoneMode) and (aZone > 40);
end;

(* THE WORDS OF AN RS(T)-ZONE-QTH ENTRY, AS THE PARSER BELOW READS THEM (issue
  274, NY4I's rulings of 2026-11-11). *)

(* A WORD IN THE ZONE'S PLACE THAT CAN BE A ZONE: one or two characters, not
  letters -- D7's test (n4af 4.52.5), now asked of the zone word only. It
  was asked of the FIRST word, so it refused a three-digit RST in front of the
  zone. A non-numeric word that passes ('2A') still reads as zone 0, as it
  always did (NY4I: leave it). *)
function HasTheShapeOfAZone(const aWord: Str10): boolean;
begin
  Result := (aWord <> '')         and
            (length(aWord) <= 2)  and
            (not IsAlpha(aWord));
end;

(* A WORD WITH THE SHAPE OF THE MODE'S RS(T) THAT ValidRST TAKES: three digits
  on CW and RTTY (599), two on Phone (59). ValidRST is asked on copies, so a
  word that is then read as something else leaves no RS(T) behind; aRST is
  the report when True. The reading is ReadRSTWord's; this adds the shape. *)
function IsAnRSTWord(const aWord: Str10; out aRST: smallInt): boolean;
var
  shapeLength: integer;
begin
  aRST := 0;
  if ExchangeMode in [CW, Digital] then
     begin
     shapeLength := 3;
     end
  else
     begin
     shapeLength := 2;
     end;
  Result := False;
  if (length(aWord) = shapeLength) and StringIsAllNumbers(string(aWord)) then
     begin
     Result := ReadRSTWord(aWord, aRST);
     end;
end;

function ProcessRSTZoneAndPossibleDomesticQTHExchange(Exchange: Str80; var
  RXData: ContestExchange): boolean;

(* THE FORMATS, words separated by spaces:

     Zone                  Zone QTH              QTH Zone
     RS(T) Zone            RS(T) Zone QTH        RS(T) QTH Zone

  An RS(T) in front is taken in every mode -- 599 on CW and RTTY, 59 on Phone
  (NY4I, issue 274: "599 is VALID in RTTY and CW"); after it the rest reads as
  the forms without it. You can enter just the strength of the RS(T).

  WHETHER A ZONE IS NEEDED IS THE CONTEST CLASS'S ANSWER, never the mode
  (NY4I, issue 274): its received exchange fields (ReceivedExchangeFields,
  .Zone), asked of ExchangeContest as RefuseDomesticQTH asks it. CQ WW RTTY
  states a zone, so '59 CT' on Phone is the report and the QTH with the zone
  missing, and is refused -- while '14 CT' is zone 14 and the QTH, because 14
  can be a zone and the class needs one. A class that needs no zone reads a
  report-shaped first word as the RS(T) ('59 CT', '599 CT' accepted, the zone
  left alone) and takes a QTH alone. No registered contest runs this parser
  without a zone today; the unit test reaches that branch.

  THE ZONE, THE QTH AND THE DOMESTIC QTH ARE WRITTEN ONLY ONCE THE ENTRY IS
  ACCEPTED (issue 274, as ProcessRSTAndZoneExchange since issue 267): '599 CT'
  used to leave zone 87, 599 in a byte. The RS(T) is still written before a
  refusal, as in the sibling (NY4I: leave it).

  EVERY REFUSAL NAMES ITS REASON in ExchangeErrorMessage, which ParametersOkay
  shows (it was a bare QuickDisplay of 'Invalid Entry', or nothing):
  TC_IMPROPERZONENUMBER for a zone that cannot be one, TC_NOTENOUGHINFOINEXCHANGE
  for a missing zone, RefuseDomesticQTH for a QTH the domestic file does not
  know, TC_INVALID for anything else. *)

var
  FirstString, SecondString, ThirdString: Str10;
  RSTWord: ShortString;
  ZoneRequired: boolean;
  RSTFirst: boolean;
  FirstWordRST: smallInt;
  EnteredZone: integer;
  ZoneGiven: boolean;
  EnteredQTH: Str10;
  Resolved: ContestExchange;

   procedure Refuse(const aMessage: string);
   begin
      ExchangeErrorMessage := aMessage;
   end;

   (* THE WORDS AFTER AN RS(T), OR THE WHOLE ENTRY WITHOUT ONE: Zone, Zone QTH
      or QTH Zone. aMayBeRST: no RS(T) was taken in front, so the first word
      may still be the report, and DefaultRST is written where D7 wrote it.
      False is a refusal with its message set. *)
   function ReadZoneAndQTH(const aWord1, aWord2: Str10; aMayBeRST: boolean): boolean;
   var
      reportRST: smallInt;
   begin
      Result := False;

      (* QTH ZONE (n4af 4.52.2). The zone word is only tested as a number,
         as it was. *)
      if IsAlpha(aWord1) and StringIsAllNumbers(string(aWord2)) and (aWord2 <> '') then
         begin
         if aMayBeRST then
            begin
            RXData.RSTReceived := DefaultRST;
            end;
         EnteredQTH := aWord1;
         (* StrToIntDef, not StrToInt: ten digits overflow and raised. *)
         EnteredZone := StrToIntDef(aWord2, 0);
         ZoneGiven := True;
         Result := True;
         Exit;
         end;

      if (aWord2 <> '') and not IsAlpha(aWord2) then
         begin
         Refuse(TC_INVALID);
         Exit;
         end;

      (* ONE WORD, OR A WORD AND THE QTH. *)
      if aWord2 <> '' then
         begin
         EnteredQTH := aWord2;
         if aMayBeRST then
            begin
            (* D7 wrote the default here, before any refusal. *)
            RXData.RSTReceived := DefaultRST;
            end;
         end;

      if IsAlpha(aWord1) then
         begin
         if aWord2 <> '' then
            begin
            (* 'JOE CT': letters where the zone goes. *)
            Refuse(TC_INVALID);
            Exit;
            end;
         (* A QTH ALONE. *)
         EnteredQTH := aWord1;
         if ZoneRequired then
            begin
            Refuse(TC_NOTENOUGHINFOINEXCHANGE);
            Exit;
            end;
         Result := True;
         Exit;
         end;

      (* A CLASS THAT NEEDS NO ZONE: a report-shaped word is the RS(T). *)
      if aMayBeRST and (not ZoneRequired) and IsAnRSTWord(aWord1, reportRST) then
         begin
         RXData.RSTReceived := reportRST;
         Result := True;
         Exit;
         end;

      if HasTheShapeOfAZone(aWord1) and
         not ZoneIsAboveTheCQZones(StrToIntDef(aWord1, 0)) then
         begin
         if aMayBeRST and (aWord2 = '') then
            begin
            (* D7 wrote the default for a zone alone once it was accepted. *)
            RXData.RSTReceived := DefaultRST;
            end;
         EnteredZone := StrToIntDef(aWord1, 0);
         ZoneGiven := True;
         Result := True;
         Exit;
         end;

      (* NOT A ZONE THE CONTEST CAN HAVE, BUT A REPORT: the zone is missing
         ('59 CT' on Phone, '599 CT', a bare '599'). *)
      if aMayBeRST and IsAnRSTWord(aWord1, reportRST) then
         begin
         RXData.RSTReceived := reportRST;
         Refuse(TC_NOTENOUGHINFOINEXCHANGE);
         Exit;
         end;

      Refuse(TC_IMPROPERZONENUMBER);
   end;

begin
  ProcessRSTZoneAndPossibleDomesticQTHExchange := False;
  if Exchange = '' then
     begin
     Exit;
     end;

  ZoneRequired := ContestReceivedExchangeFields(ExchangeContest).Zone;
  EnteredZone := 0;
  ZoneGiven := False;
  EnteredQTH := '';

  ParseExchange(Exchange, FirstString, SecondString, ThirdString);

  (* AN RS(T) IN FRONT: three words, or two that are not letters ('599 14',
     '59 14', '5 14'). Anything else is read without one. *)
  RSTFirst := (ThirdString <> '') or
              ((SecondString <> '')        and
               (not IsAlpha(FirstString))  and
               (not IsAlpha(SecondString)));

  if RSTFirst then
     begin
     RSTWord := FirstString;
     FirstWordRST := 0;
     if not ValidRST(RSTWord, FirstWordRST, ExchangeMode) then
        begin
        Refuse(TC_INVALID);
        Exit;
        end;
     (* ValidRST leaves the report alone for a two-digit word on CW and
        RTTY ('59 14'), as it always did. *)
     if (FirstWordRST <> 0) then
        begin
        RXData.RSTReceived := FirstWordRST;
        end;
     if not ReadZoneAndQTH(SecondString, ThirdString, False) then
        begin
        Exit;
        end;
     end
  else
     begin
     if not ReadZoneAndQTH(FirstString, SecondString, True) then
        begin
        Exit;
        end;
     end;

  if ZoneGiven and ZoneIsAboveTheCQZones(EnteredZone) then
     begin
     Refuse(TC_IMPROPERZONENUMBER);
     Exit;
     end;

  if ZoneRequired and not ZoneGiven then
     begin
     Refuse(TC_NOTENOUGHINFOINEXCHANGE);
     Exit;
     end;

  (* THE DOMESTIC QTH IS RESOLVED ON A COPY, so a QTH the file does not know
    leaves the QSO as it was. FoundDomesticQTH itself, so its every answer is
    kept -- 'XXX' accepted with the domestic QTH left alone included. *)
  Resolved := RXData;
  Resolved.QTHString := EnteredQTH;
  if EnteredQTH <> '' then
     begin
     if not DomesticQTHFoundOrRefused('ProcessRSTZoneAndPossibleDomesticQTHExchange',
                                      Resolved, string(Exchange)) then
        begin
        Exit;
        end;
     end;

  if ZoneGiven then
     begin
     RXData.Zone := EnteredZone;
     end;
  RXData.QTHString := EnteredQTH;
  RXData.DomesticQTH := Resolved.DomesticQTH;
  RXData.DomMultQTH := Resolved.DomMultQTH;
  ExchangeErrorMessage := '';
  ProcessRSTZoneAndPossibleDomesticQTHExchange := True;
end;

function ProcessRSTAndPowerExchange(Exchange: ShortString {Str80}; var RXData:
  ContestExchange): boolean;

{ Each entry of the exchange must be separated by spaces.  The following
  formats work:

   Entry  #1   Entry  #2
   ---------   ---------
   RS(T)       Power
   Power                     (RS(T) = default)

  You can enter just the strength of the RS(T) if you like.       }

begin
  ProcessRSTAndPowerExchange := False;

  if StringHas(Exchange, ' ') then
     begin
     if not ValidRST(Exchange, RXData.RSTReceived, ExchangeMode) then
        begin
        Exit;
        end;
     GetRidOfPrecedingSpaces(Exchange);
     RXData.Power := Exchange;
     end
  else
     begin
     RXData.RSTReceived := DefaultRST;
     RXData.Power := Exchange;
     end;

  ProcessRSTAndPowerExchange := RXData.Power <> '';
end;

(* THE WORD SHAPES OF AN RS(T) AND A ONE- OR TWO-DIGIT NUMBER -- lifted out of
  ProcessRSTAndZoneExchange on 2026-11-11 so the zone parser and the licence
  year parser (the European HF Championship, KVP) read the same words, once.
  It knows nothing of zones or years: it reads the number and leaves the rule
  to its caller.

  Each entry of the exchange must be separated by spaces.  The following
  formats work:

   Entry  #1   Entry  #2
   ---------   ---------
   RS(T)       Number
   Number                     (RS(T) = default)
   Number      RST            (RST must be three characters, CW only)

  You can enter just the strength of the RS(T) if you like.

  aNumberLeads is True for the last form (the number, then a CW RST); the zone
  parser applies its 40-zone limit there too since issue 274 item 4. Writes
  RXData.RSTReceived, as the zone parser always did -- before a refusal too --
  and NOTHING ELSE of RXData; the caller writes the number only once it
  accepts the entry. Answers whether the words have the shape. SO BOTH CALLERS
  HAND IT A COPY of the QSO and write the copy back only on acceptance (the
  zone parser since issue 274, the year parser since review M7).

  aFewest..aMost IS THE NUMBER'S WORD LENGTH (issue 298, stage 2): 1..2 for a
  zone, a two-digit year or a count; 4..4 for a four-digit year, so '1987
  599' and '599 1987' read as they do for two digits. With 1..2 every test
  below is the one it always was: the lead form asked length < 3 of a word
  that cannot be empty when a second word follows it.

  aRefusedReport IS THE REPORT WORD OF THE LEAD FORM WHEN IT IS NO REPORT
  (issue 330): '' otherwise. The caller names it in its refusal
  (SExchangeNotASignalReport) instead of blaming the number. *)
function ReadRSTAndNumberOfDigits(Exchange: ShortString;
                                  var RXData: ContestExchange;
                                  aFewest, aMost: integer;
                                  out aNumber: integer;
                                  out aNumberLeads: boolean;
                                  out aRefusedReport: Str10): boolean;
var
  FirstString, SecondString, ThirdString: Str10;
  report: smallInt;
begin
  Result := False;
  aNumber := 0;
  aNumberLeads := False;
  aRefusedReport := '';
  if not StringIsAllNumbersOrSpaces(Exchange) then
     begin
     Exit;
     end;
  RXData.RSTReceived := DefaultRST;

  if StringHas(Exchange, ' ') then
     begin
     if ExchangeMode = CW then
        begin
        ParseExchange(Exchange, FirstString, SecondString, ThirdString);

        if (length(SecondString) = 3)      and
           (length(FirstString) >= aFewest) and
           (length(FirstString) <= aMost)   then
           begin
           (* THE REPORT IS CHECKED (issue 330, 2026-11-15): it was
             StrToIntDef after a length test only, so '14 699' stored a
             report of 699 (D7 did the same, with StrToInt). It is
             ReadRSTWord's reading now, the one every other RS(T) in the
             engine gets; a word it refuses ends the parse and is handed
             back in aRefusedReport for the caller's message. *)
           if not ReadRSTWord(SecondString, report) then
              begin
              aRefusedReport := SecondString;
              Exit;
              end;
           RXData.RSTReceived := report;
           aNumber := StrToIntDef(FirstString, 0);
           aNumberLeads := True;
           Result := True;
           Exit;
           end;
        end;

     if not ValidRST(Exchange, RXData.RSTReceived, ExchangeMode) then
        begin
        Exit;
        end;
     GetRidOfPrecedingSpaces(Exchange);
     end;

  (* THREE ZONE-KIND ARMS STOOD IN THE TWO-DIGIT CASE, AND NONE WAS A RULE ANY
    CONTEST RAN -- M11 S5, 2026-10-14: `ZoneMult = EUHFCYear` (0..99, which two
    digits always are), and two JAPrefectures arms reading a kind no contest
    stated. The year has its own parser since 2026-11-11. *)
  if (length(Exchange) >= aFewest) and (length(Exchange) <= aMost) then
     begin
     aNumber := StrToIntDef(Exchange, 0);
     Result := True;
     end;
end;

(* A ZONE'S WORDS: an RS(T) and a one- or two-digit number. See
  ReadRSTAndNumberOfDigits. *)
function ReadRSTAndOneOrTwoDigitNumber(Exchange: ShortString;
                                       var RXData: ContestExchange;
                                       out aNumber: integer;
                                       out aNumberLeads: boolean;
                                       out aRefusedReport: Str10): boolean;
begin
  Result := ReadRSTAndNumberOfDigits(Exchange, RXData, 1, 2, aNumber, aNumberLeads,
                                     aRefusedReport);
end;

function ProcessRSTAndZoneExchange(Exchange: ShortString {Str80}; var RXData:
  ContestExchange): boolean;
var
  number: integer;
  numberLeads: boolean;
  refusedReport: Str10;
  parsed: ContestExchange;
begin
  ExchangeErrorMessage := TC_IMPROPERZONENUMBER;
  Result := False;
  (* PARSED ON A COPY (issue 274 item 2): the word reader writes the RS(T),
    and a refused entry now leaves the QSO's RS(T) as it found it too. *)
  parsed := RXData;
  if not ReadRSTAndOneOrTwoDigitNumber(Exchange, parsed, number, numberLeads,
                                       refusedReport) then
     begin
     (* The CW zone-then-report form with no report in it ('14 699') names
       the report, not the zone (issue 330). *)
     if refusedReport <> '' then
        begin
        ExchangeErrorMessage := UnicodeFormat(SExchangeNotASignalReport, [string(refusedReport)]);
        end;
     logger.Error('[ProcessRSTAndZoneExchange] No zone read. Exchange = (%s)', [Exchange]);
     Exit;
     end;

  (* THERE ARE 40 CQ ZONES: above 40 is refused. This compared the first digit
    with '5', so 50..59 passed (D7 did the same; NY4I ruled it a bug, issue
    267, 2026-11-10). ITU zone mode is not limited. Asked of the CW
    zone-then-RST form ('85 599') too since issue 274 item 4: it had no range
    check at all. *)
  if ZoneIsAboveTheCQZones(number) then
     begin
     (* LOGGED, as a refused domestic QTH is (RefuseDomesticQTH): D7 refused
       an ITU zone here in silence, so N4AF's CROATIAN refusals left no trace
       in his log (D7 hand-off D12_HANDOFF_CROATIAN_ITU_ZONE.md, 2026-12-20). *)
     logger.Error('[ProcessRSTAndZoneExchange] Zone %d refused: above the 40 CQ zones (CQ zone mode). Exchange = (%s)',
                  [number, Exchange]);
     Exit;
     end;

  (* THE ZONE IS WRITTEN ONLY ONCE THE ENTRY IS ACCEPTED -- issue 267. It was
    written first, so an entry refused for a CQ zone above 40 still carried
    the zone it was refused for (D7 did the same). *)
  parsed.Zone := number;
  RXData := parsed;
  Result := True;
  ExchangeErrorMessage := '';
end;

(* THE YEAR OF THE OPERATOR'S FIRST LICENCE, AFTER AN OPTIONAL RS(T) -- the
  European HF Championship (rules 5 and 6: "RS report / CW: RST report +
  two-digit number of the Year of Operator's first ever official amateur radio
  license"; the multipliers "are different two-digit numbers") and KVP, which
  shares its multiplier. 2026-11-11.

  It reads the zone parser's words (ReadRSTAndOneOrTwoDigitNumber) and applies
  NO zone rule: every one- or two-digit number, 0..99, is a year, whatever the
  CTY zone mode. Until today the year went through ProcessRSTAndZoneExchange
  and passed only because FoundContest set ITU zone mode for these contests,
  so the 40-zone limit never ran. A refusal leaves the stored year alone and
  names a YEAR, not a zone (2026-11-11; a lone '599' said 'Improper zone
  number!!' in contests that have no zone): SExchangeNoLicenseYear for an
  entry with no year in it (LicenceYearEntryHasNoYear), else
  SExchangeImproperLicenseYear. The year is stored through
  uContestBase.StoreLicenceYear -- its own field since issue 298.

  ISSUE 298 STAGE 2 (2026-11-12): THE CONTEST'S KIND decides the digits and
  the range (ReadRSTAndNumberOfDigits, uContestBase.ReceivedYearRange): a
  two-digit year or a count reads exactly as above; a four-digit year reads
  four digits, 1900 to the QSO's own year. StoreLicenceYear writes the year's
  own field and nothing else (stage 4, 2026-11-22: the zone slot is left as
  it was; the multiplier sheet keys on the field). *)

(* AN ENTRY WITH NO YEAR IN IT: nothing typed, or one word with the shape of
  the mode's RS(T) (IsAnRSTWord -- '599' on CW and RTTY). On Phone a lone
  two-digit word is a year, so it never reaches here. *)
function LicenceYearEntryHasNoYear(const aExchange: ShortString): boolean;
var
  entry: string;
  report: smallInt;
begin
  entry := Trim(string(aExchange));
  if entry = '' then
     begin
     Result := True;
     Exit;
     end;
  Result := (Pos(' ', entry) = 0)        and
            (Length(entry) <= 10)        and
            IsAnRSTWord(Str10(entry), report);
end;

function ProcessRSTAndLicenceYearExchange(Exchange: ShortString;
  aKind: TReceivedYearKind; var RXData: ContestExchange): boolean;
var
  year: integer;
  yearLeads: boolean;
  refusedReport: Str10;
  fewest, most: integer;
  low, high: integer;
  parsed: ContestExchange;
begin
  Result := False;
  (* THE KIND SAYS HOW MANY DIGITS AND WHICH RANGE (issue 298, stage 2):
    uContestBase.ReceivedYearDigits / ReceivedYearRange, the ones Edit QSO and
    the ADIF import ask. A contest that states no kind has no year to parse. *)
  if not ReceivedYearDigits(aKind, fewest, most) then
     begin
     ExchangeErrorMessage := SExchangeImproperLicenseYear;
     Exit;
     end;
  (* PARSED ON A COPY (review M7, 2026-11-16), as the zone parser is since
    issue 274: the word reader writes the RS(T) -- the session default first,
    before any check -- so a refused '87 699' or '599 1850' left a report in
    the QSO. The copy is written back only once the year is accepted. *)
  parsed := RXData;
  if not ReadRSTAndNumberOfDigits(Exchange, parsed, fewest, most, year, yearLeads,
                                  refusedReport) then
     begin
     (* The CW year-then-report form with no report in it ('87 699') names
       the report, not the year (issue 330). *)
     if refusedReport <> '' then
        begin
        ExchangeErrorMessage := UnicodeFormat(SExchangeNotASignalReport, [string(refusedReport)]);
        end
     else if LicenceYearEntryHasNoYear(Exchange) then
        begin
        ExchangeErrorMessage := SExchangeNoLicenseYear;
        end
     else
        begin
        ExchangeErrorMessage := SExchangeImproperLicenseYear;
        end;
     Exit;
     end;

  (* THE RANGE: 00..99 for a two-digit year or a count, which its digits
    always are; 1900 to the QSO's own year for a four-digit one. *)
  if (not ReceivedYearRange(aKind, ReferenceYearOfQSO(parsed), low, high)) or
     (year < low) or (year > high) then
     begin
     ExchangeErrorMessage := SExchangeImproperLicenseYear;
     Exit;
     end;

  StoreLicenceYear(parsed, year);
  RXData := parsed;
  Result := True;
  ExchangeErrorMessage := '';
end;

(* BACK THE CONTEST LOG UP, NOW.

  IT USED TO COPY THE .TRW AND THAT STOPPED MEANING ANYTHING. This routine was
  SaveLogFileToFloppy and it did CopyFile(TR4W_LOG_FILENAME, ...) -- the binary
  log. QSO appends stopped writing that file when the log became SQLite, so on
  a new contest the copy failed for want of a source, and on a contest upgraded
  from an older version it SUCCEEDED and saved a stale file containing not one
  contact from the session in progress (Codex review, 2026-09-11).

  The second case is the dangerous one. A backup that reports success and holds
  the wrong bytes is worse than one that fails, because the failure is what
  makes somebody look.

  WHY THE WHOLE BODY MOVED TO uLogStore rather than the file name being
  swapped: a SQLite database in WAL mode cannot be backed up by copying its
  .db, because committed QSOs can still be in the -wal. LogStoreBackup takes a
  consistent snapshot through SQLite, verifies it by opening it separately, and
  only then publishes it over the previous one. None of that belongs in a TRDOS
  display routine; what belongs here is showing the operator what happened.

  THE NAME. Floppy disks are not a thing any more, and the config commands have
  said BACKUP LOG FILE NAME and BACKUP LOG FREQUENCY since 4.56.11 -- only the
  identifiers were still stuck in 1995.

  WHERE, SINCE ISSUE #98 STEP 2 (2026-10-25). ALWAYS LOCAL FIRST, to
  uAppPaths.BackupDir, as "<log> periodic.db" -- one per log, no longer the
  one 'logback.db' every contest overwrote beside the logs, where the Open
  dialog listed it as a contest. So there is no file name to set any more, and
  an empty one no longer switches the backup off: BACKUP LOG FREQUENCY = 0
  does that (CountQsoTowardPeriodicBackup asks it), and the Backup Log menu
  always backs up.

  THEN, IF BACKUP DESTINATION NAMES A FOLDER, the verified local file is
  queued for it (uBackupCopyService). That copy runs on its own thread; this
  one only queues.

  THE LOCAL SNAPSHOT RUNS ON THE BACKUP WORKER'S THREAD SINCE ISSUE 350
  (2026-11-21) -- the VACUUM INTO, the verification, the publish and the
  outbox copy -- whenever the log is in WAL; see BackupLogNow below.

  ONLY A SUCCESS RESTARTS THE PERIODIC COUNT (issue 351 (b), 2026-11-21;
  until then every call reset it, failure included). A failure leaves the
  count alone and tells the store (LogStoreNotePeriodicBackup), which
  throttles the retry by TIME (uLogBackup.PERIODIC_BACKUP_RETRY_SEC) -- so a
  missing folder or a full disk still does not run this synchronous
  snapshot, its beep and its error line on every QSO -- and says "Last log
  backup FAILED" on the status line after every QSO until one succeeds. *)

(* THE QSOs LOGGED SINCE THE LAST SUCCESSFUL BACKUP (2026-10-31; since the
  last SUCCESS from issue 351). Only CountQsoTowardPeriodicBackup adds to it
  and only a successful BackupLogNow resets it. A rescore, a reload or a
  delete does not touch it: it counts records WRITTEN, which none of those
  changes. It starts at 0 each session -- which is why the rule also asks how
  old the last successful backup FILE is (LogStoreSecondsSincePeriodicBackup):
  a short session after a long gap still backs up on its first QSO. *)
var
  QsosLoggedSinceBackup: integer = 0;
  (* ISSUE 350: the QSOs counted this session, and how many of them the last
    successful backup was ASKED FOR after. A worker backup's Tag is the
    first at its request, so a result rebases the count exactly -- even when
    a menu request coalesced behind a run and two results arrive. *)
  QsosCountedThisSession: integer = 0;
  QsosCoveredByBackup: integer = 0;

(* WHAT THE OPERATOR IS TOLD, AND WHAT THE STORE IS TOLD, ONCE A PERIODIC
  BACKUP HAS RUN -- one routine for both paths (the worker's result and the
  synchronous run), so the two cannot drift.

  THE REPORT IS THE ROUTINE'S OUTPUT, success or failure, and it names the
  file either way -- a periodic backup runs unattended and the only place an
  operator will ever see it is this line. WITH A DESTINATION, the line names
  the destination folder instead (BackupDoneText), and "Backup copied to ..."
  follows when the copy arrives.

  A FAILURE IS ONE SHORT SENTENCE: the folder and the reason (issue 311).
  The status line is one line across the window, centered, and the full
  report -- the backup file, the log file, SQLite's statement and its words
  -- ran past both ends of it, so the cause could not be read on screen. The
  sentence is the backup copy's (BackupCopyFailedText; NY4I, 2026-11-18: "We
  just need to know the backup failed and a simple reason"), so a local and
  a copied backup fail in the same words. The full report goes to tr4w.log.
  No dialog: a periodic backup fails on the QSO that made it due, and a
  dialog there would take the operator's next keystrokes. *)
procedure ShowPeriodicBackupOutcome(aSucceeded: boolean; const aReport: string;
   aFailure: TBackupCopyFailure; const aFolder: string;
   aQueued: boolean; const aDestination, aWhy: string);
var
   failing: string;
begin
   if aSucceeded then
      begin
      LogStoreNotePeriodicBackup(True);
      (* A destination already failing: say so, not "copying" (issue 311). *)
      BackupCopyFailingText(failing);
      QuickDisplay(AnsiString(BackupDoneText(aReport, aQueued, aDestination, aWhy, failing)));
      end
   else
      begin
      LogStoreNotePeriodicBackup(False);
      QuickDisplay(AnsiString(BackupCopyFailedText(aFolder, aFailure)));
      logger.Error('[Backup] %s', [aReport]);
      DoABeep(Warning);
      end;
end;

(* THE WORKER'S RESULT, ON THE MAIN THREAD (uPeriodicBackupService.Deliver).

  ONLY THE QSOs THE SNAPSHOT COULD HOLD ARE TAKEN OFF THE COUNT: Tag is
  QsosCountedThisSession when the backup was asked for, and QSOs logged
  while it ran stay counted -- they may not be in it. The synchronous path
  covers everything because no QSO can be logged during it. *)
procedure PeriodicBackupArrived(aResult: TLogBackupResult);
begin
   if aResult.Succeeded then
      begin
      if aResult.Tag > QsosCoveredByBackup then
         begin
         QsosCoveredByBackup := aResult.Tag;
         end;
      QsosLoggedSinceBackup := QsosCountedThisSession - QsosCoveredByBackup;
      if QsosLoggedSinceBackup < 0 then
         begin
         QsosLoggedSinceBackup := 0;
         end;
      end;
   ShowPeriodicBackupOutcome(aResult.Succeeded, aResult.Report,
                             aResult.Failure,
                             ExtractFileDir(aResult.Destination),
                             aResult.CopyQueued, aResult.CopyDestination,
                             aResult.CopyWhy);
end;

(* THE SYNCHRONOUS BACKUP -- the whole run on this thread, as before issue
  350. Kept for a log that is NOT in WAL (see LogStoreJournalIsWal) and for a
  log the store cannot open (its report says why). *)
procedure BackupLogNowInline;
var
   path, report, destination, why: string;
   queued: boolean;
   succeeded: boolean;
   failure: TBackupCopyFailure;
begin
   succeeded := LogStoreBackupPeriodic(BackupDir, path, report, failure);
   queued := False;
   destination := '';
   why := '';
   if succeeded then
      begin
      QsosLoggedSinceBackup := 0;
      QsosCoveredByBackup := QsosCountedThisSession;
      queued := BackupCopySubmit(path, destination, why);
      end;
   ShowPeriodicBackupOutcome(succeeded, report, failure, ExtractFileDir(path),
                             queued, destination, why);
end;

(* ISSUE 350 (2026-11-21): THE SNAPSHOT, ITS VERIFICATION, THE PUBLISH AND
  THE OUTBOX COPY RUN ON THE BACKUP WORKER'S THREAD (uLogBackupWorker), so
  the QSO that made the backup due is ready for the next one at once. This
  hands the job over and returns; the result arrives later through
  PeriodicBackupArrived.

  BOTH CALLERS COME HERE: CountQsoTowardPeriodicBackup (the Enter path) and
  the Backup Log menu. One path, so the two can never write the same
  "<log> periodic.db.new" at once; a menu request while a backup runs is
  remembered once and run after it (the worker's "again" flag).

  NOT the dated backups before Clear Log, a catch-up or a schema upgrade:
  those are LogStoreBackupBefore* / BackUpLogBeforeUpgrade and stay
  synchronous, because the destructive step must wait for them. *)
procedure BackupLogNow;
begin
   (* SYNCHRONOUS when the worker may not be used: a log that is not WAL, a
     log the store cannot open (the inline run reports why), or a run in
     which uProgramMain never enabled the worker -- every headless mode
     (/MATRIX logs QSOs through LogContact) and the unit-test program. *)
   if LogStoreEnsureOpen and LogStoreJournalIsWal and
      PeriodicBackupRequest(LogStoreFileName, BackupDir,
                            LogStorePeriodicBackupPath(BackupDir),
                            QsosCountedThisSession, PeriodicBackupArrived) then
      begin
      Exit;
      end;
   BackupLogNowInline;
end;

(* EVERY RECORD LogContact WRITES COUNTS -- an X-QSO, a dupe and a peer's QSO
  from the multi-op network included, because a backup protects what is
  written, not what scores. The rule is uLogBackup.PeriodicBackupDue; the
  reset is BackupLogNow's. *)
procedure CountQsoTowardPeriodicBackup;
begin
  (* OFF: ask nothing. BackupDir creates its folder, and the file time below
    is a stat per QSO; neither is wanted when there will be no backup. *)
  if Settings.Log.BackupFrequency <= 0 then
     begin
     Exit;
     end;
  (* The session total moves with the count PeriodicBackupDue adds to, so
    QsosLoggedSinceBackup = QsosCountedThisSession - QsosCoveredByBackup. *)
  inc(QsosCountedThisSession);
  (* COUNTED EVEN WHILE A BACKUP RUNS (PeriodicBackupDue adds the QSO), but
    NOT ASKED AGAIN: until its result arrives, the count and the published
    file's age both still say "due", and asking would only queue a second
    full run behind the first (issue 350). *)
  if PeriodicBackupDue(QsosLoggedSinceBackup, Settings.Log.BackupFrequency,
                       LogStoreSecondsSincePeriodicBackup(BackupDir),
                       LogStoreSecondsSincePeriodicBackupFailure) and
     (not PeriodicBackupInFlight) then
     begin
     BackupLogNow;
     end;
end;


procedure ReviewBackCopyFiles;

begin
  {WLI}

end;

function GetCorrectedCallFromExchangeString(var ExchangeString: OpenString
  {Str80}): Str80;

var
  PotentialCall, TempString: ShortString {Str40};

begin
  GetCorrectedCallFromExchangeString := '';

  TempString := ExchangeString;

  if Settings.CallWindow.CallsignUpdateEnable {and StringHas(TempString, ' ')} then
     begin
     while TempString <> '' do
        begin
        PotentialCall := RemoveLastString(TempString);

        if LooksLikeACallSign(PotentialCall) then
           begin
           GetCorrectedCallFromExchangeString := PotentialCall;

           { Delete all the stuff we have }

           Delete(ExchangeString, 1, length(TempString));

           { Remove the callsign }

           RemoveFirstString(ExchangeString);

           { Rebuild the exchange string without the callsign }

           ExchangeString := TempString + ' ' + ExchangeString;
           Exit;
           end;
        end;
     end;
end;

function ISentThisMultiMessage(MultMessage: string): boolean;

{ Works for both N6TR and K1EA network }

begin
  ISentThisMultiMessage := False;

  if NetDebug then
     begin
     //    SaveSetAndClearActiveWindow(DupeSheetWindow);

     WriteLn('ISentThisMultiMessage called with : ');

     WriteLn;
     WriteLn('The following messages are in the message list : ');
     end;

  if NetDebug then
     begin
     WriteLn('Entry not found.');
     //RestorePreviousWindow;
     end;
end;

function ValidCheckSum(Message: string): boolean;

{ Returns TRUE if the check sum looks valid for the message.  Works for
  both K1EA and N6TR network. }

var
  CharPointer: integer;
  CheckSum: Word;
  K1EACheckSum: Byte;
  TempString: string;

begin
  if length(Message) < 8 then
     begin
     ValidCheckSum := False;
     Exit;
     end;

  if 1 = 1 {K1EANetworkEnable} then { K1EA network }
     begin
     K1EACheckSum := 0;

     { We count up to all but the last character }

     for CharPointer := 1 to length(Message) - 1 do
        begin
        K1EACheckSum := K1EACheckSum + Ord(Message[CharPointer]);
        end;

     K1EACheckSum := K1EACheckSum or $80;

     ValidCheckSum := K1EACheckSum = Ord(Message[length(Message)]);

     {       ValidCheckSum := True;}

     if K1EACheckSum <> Ord(Message[length(Message)]) then
       if NetDebug then
          begin
          TempString := '*** NOT VALID CHECKSUM BUT USED ANYWAY ***';
          BlockWrite(NetDebugBinaryInput, TempString[1], length(TempString));
          end;
     end

  else { TR network }
     begin
     CheckSum := 0;

     for CharPointer := 1 to 5 do
        begin
        CheckSum := CheckSum + Ord(Message[CharPointer]);
        end;

     for CharPointer := 8 to length(Message) do
        begin
        CheckSum := CheckSum + Ord(Message[CharPointer]);
        end;

     ValidCheckSum := (Hi(CheckSum) = Ord(Message[6])) and
       (Lo(CheckSum) = Ord(Message[7]));
     end;
end;

function TimeToDie(var Message: string): boolean;

{ This function will decrement the hop count in the message.  If it has
  expired, it will return TRUE.  Will always return False if we are in
  the K1EANetworkMode }

var
  TimeToLive: Byte;
  CheckSum: Word;

begin
  {
    if K1EANetworkEnable then
    begin
      TimeToDie := False;
      Exit;
    end;
  }
  TimeToLive := Ord(Message[9]);
  dec(TimeToLive);

  if TimeToLive <= 0 then
     begin
     TimeToDie := True;
     Exit;
     end;

  TimeToDie := False;
  Message[9] := CHR(TimeToLive);

  CheckSum := Ord(Message[6]);
  CheckSum := Swap(CheckSum);
  CheckSum := CheckSum + Ord(Message[7]);
  dec(CheckSum);
  Message[6] := CHR(Hi(CheckSum));
  Message[7] := CHR(Lo(CheckSum));
end;

function ThisMessageIsForMe(Message: string): boolean;
var
  Destination: Byte;
  { This function will return TRUE if the message is addressed to us or is
    a broadcast message. }

begin
  if not 1 = 1 {K1EANetworkEnable} then { N6TR Network mode }
     begin
     Destination := Ord(Message[2]);

     ThisMessageIsForMe := (Destination = $FF) or
       (Destination = MultiBandAddressArray[ActiveBand]);
     end
  else
    { At this point, I am not aware of any commands on the K1EA network
      that would not be for me.  This might change as I get into it
      more }

     begin
     ThisMessageIsForMe := True;
     end;
end;

function Trim(const s: string; c: Char): string;
var
  First, Last: Integer;
begin
  First := 1;
  Last := Length(s);
  while (First <= Last) and (s[First] = c) do
     begin
     Inc(First);
     end;
  while (First < Last) and (s[Last] = c) do
     begin
     Dec(last);
     end;
  Result := Copy(s, First, Last - First + 1);
end;

function WeHaveProcessedThisMessage(Message: string): boolean;

{ This function will look at the message passed to it and see if we have
  seen this message before.  If we have, it will return TRUE.  If not, it
  will add it to the list of messages we have seen and return FALSE. }

var
  Source, Serial: Byte;
  ActiveMessage: integer;
  CheckSum: Word;

begin
  {
    if K1EANetworkEnable then // Do not expect repeat messages without retries
    begin
      WeHaveProcessedThisMessage := False;
      Exit;
    end

    else
    begin // N6TR Network Mode
      Source := ord(message[1]);
      Serial := ord(message[5]);

      CheckSum := ord(message[6]);
      CheckSum := Swap(CheckSum);
      CheckSum := CheckSum + ord(message[7]);

      CheckSum := CheckSum - ord(message[9]); // Make sure TTL isn't a factor
    end;
  }
  (* ZERO, BECAUSE THE BLOCK THAT USED TO FILL THESE IS COMMENTED OUT ABOVE.

    Source, Serial and CheckSum are read straight into the dedupe table below
    and compared against it, and nothing assigns them -- so this table was
    being filled and searched with whatever was on the stack.  FPC reports all
    three.

    THIS MAKES IT DETERMINISTIC, NOT CORRECT.  With the N6TR parse commented
    out every message now looks like (0, 0, 0), so the dedupe matches
    everything after the first rather than matching at random.  Both are wrong;
    only one is diagnosable.  The real fix is to restore the parse or delete
    the feature, and that is a multi-network decision -- see
    docs/UNINITIALISED_LOCALS_AUDIT.md finding 3. *)
  Source   := 0;
  Serial   := 0;
  CheckSum := 0;

     { See if we have a virgin list.  If so, add the entry }

  if ProcessedMultiMessagesStart = ProcessedMultiMessagesEnd then
     begin
     WeHaveProcessedThisMessage := False;
     ProcessedMultiMessages[ProcessedMultiMessagesStart].Source := Source;
     ProcessedMultiMessages[ProcessedMultiMessagesStart].Serial := Serial;
     ProcessedMultiMessages[ProcessedMultiMessagesStart].Check := CheckSum;
     inc(ProcessedMultiMessagesEnd); { Increments to one }
     Exit;
     end;

  { Start at the end of the list }

  ActiveMessage := ProcessedMultiMessagesEnd - 1;

  if ActiveMessage < 0 then
     begin
     ActiveMessage := ProcessedMultiMessageBufferLength - 1;
     end;

  repeat
    if (ProcessedMultiMessages[ActiveMessage].Source = Source) and
      (ProcessedMultiMessages[ActiveMessage].Serial = Serial) and
      (ProcessedMultiMessages[ActiveMessage].Check = CheckSum) then
       begin
       WeHaveProcessedThisMessage := True;
       Exit;
       end;

    if ActiveMessage = ProcessedMultiMessagesStart then { End of list }
       begin
       ActiveMessage := ProcessedMultiMessagesEnd;
       ProcessedMultiMessages[ActiveMessage].Source := Source;
       ProcessedMultiMessages[ActiveMessage].Serial := Serial;
       ProcessedMultiMessages[ActiveMessage].Check := CheckSum;

       inc(ProcessedMultiMessagesEnd);

       if ProcessedMultiMessagesEnd >= ProcessedMultiMessageBufferLength then
          begin
          ProcessedMultiMessagesEnd := 0;
          end;

       if ProcessedMultiMessagesEnd = ProcessedMultiMessagesStart then
          begin
          inc(ProcessedMultiMessagesStart);

          if ProcessedMultiMessagesStart >= ProcessedMultiMessageBufferLength then
             begin
             ProcessedMultiMessagesStart := 0;
             end;
          end;

       WeHaveProcessedThisMessage := False;
       Exit;
       end;

    dec(ActiveMessage);

    if ActiveMessage < 0 then
       begin
       ActiveMessage := ProcessedMultiMessageBufferLength - 1;
       end;

  until False;
end;

function ThisIsAMultiTalkMessage(MessageString: string): boolean;

begin
  {
    if K1EANetworkEnable then
      ThisIsAMultiTalkMessage := MessageString[1] = 'T'
    else
      ThisIsAMultiTalkMessage := ord(MessageString[3]) = MultiTalkMessage;
     }
end;

function GetMultiPortCommand: string;

{ This will retrieve a multi command string from the MultiReceiveCharBuffer.
  It works for either K1EA or N6TR network modes!! }

var
  TempString: string;

begin
  //WLI ????????
//  Result := TR4W_MULTIMESSAGE_STRING;
  Exit;

  GetMultiPortCommand := '';

  if TempString = '' then
     begin
     Exit;
     end;

  if NetDebug then
     begin
     BlockWrite(NetDebugBinaryInput, TempString[1], length(TempString));
     end;

  if not ValidCheckSum(TempString) then { Works for TR and CT }
     begin
     if NetDebug then
        begin
        TempString := '*** NOT VALID CHECKSUM ***';
        BlockWrite(NetDebugBinaryInput, TempString[1], length(TempString));
        end;

     Exit;
     end;

  { Okay, we have a valid message to deal with.  If it is one of ours,
    we will ignore it, unless it was MultiTalkMessage }

  if ISentThisMultiMessage(TempString) then { It is one of ours }
     begin
     if ThisMessageIsForMe(TempString) then
       if not WeHaveProcessedThisMessage(TempString) then
         if ThisIsAMultiTalkMessage(TempString) then
            begin
            GetMultiPortCommand := TempString; { Process my own message }
            end;

     Exit;
     end;

  { If this message has been hoping around too long, ignore it }

  if TimeToDie(TempString) then
     begin
     Exit;
     end;

  { Okay, we have a valid message, and it isn't ours, pass it on. }

  if not ThisMessageIsForMe(TempString) then
     begin
     Exit;
     end;

  { We have a message for me to act on (unless I have already seen it) }

  if WeHaveProcessedThisMessage(TempString) then
     begin
     if NetDebug then
        begin
        TempString := '*** PROCESSED BEFORE ***';
        BlockWrite(NetDebugBinaryInput, TempString[1], length(TempString));
        end;

     Exit;
     end;

  GetMultiPortCommand := TempString;
end;


procedure SendMultiCommand(Source: Byte; Destination: Byte; ControlByte: Byte;
  Message: string);

begin

end;

procedure StuffInit;
begin
  DVKStamp;
end;

procedure SpeedUp;
begin
  if CodeSpeed < (99 - Settings.Cw.SpeedIncrement) then {KK1L: 6.72}
     begin
     SetSpeed(CodeSpeed + Settings.Cw.SpeedIncrement); {KK1L: 6.72}
     DisplayCodeSpeed {(CodeSpeed, CWEnabled, DVPOn, ActiveMode)};
     end;
end;

procedure ShowPreviousDupeQSOs(Call: CallString;
  Band: BandType;
  Mode: ModeType);
label
  1;
  { This routine will display previous duplicate QSOs with the station
    indicated. }

var
  found: array of ContestExchange;
  count: integer;
begin
  if Call = '' then
     begin
     Exit;
     end;

  if not LogSourceOpen then
     begin
     Exit;
     end;

  count := 0;
  LogSourceRewind;
  1:
  if LogSourceNext( TempRXData ) then
     begin

     if ((Band = TempRXData.Band) or not Settings.Qso.ByBand) and
       ((Mode = TempRXData.Mode) or not Settings.Qso.ByMode) then

       if TempRXData.Callsign = Call then
          begin
          (* COLLECTED, THEN HANDED OVER ONCE.

            This used to add each QSO to a list view as it found it, through
            tPreviousDupeQSOsWndHandle -- a handle NOTHING EVER ASSIGNED. It
            was always 0, so every call on it was a no-op and this window has
            never shown anything; the only visible effect was the editable log
            being hidden to make room for it. See TR4WPreviousDupesSet. *)
          SetLength(found, count + 1);
          found[count] := TempRXData;
          Inc(count);
          end;
     goto 1;
     end;

  LogSourceClose;

  if count > 0 then
     begin
     TR4WPreviousDupesSet(found);
     TR4WPreviousDupesShow(True);
     end;
end;

procedure SlowDown;

begin
  {IF CodeSpeed > 4 THEN}
  if CodeSpeed > (Settings.Cw.SpeedIncrement + 1) then {KK1L: 6.72}
     begin
     {SetSpeed (CodeSpeed - 3);}
  //   CW_SPEED1 := CW_SPEED1 - Settings.Cw.SpeedIncrement;
     SetSpeed(CodeSpeed - Settings.Cw.SpeedIncrement); {KK1L: 6.72}
     DisplayCodeSpeed {(CodeSpeed, CWEnabled, DVPOn, ActiveMode)};
     end;
end;



procedure DisplayGridSquareStatus(Call: CallString);

var
  Range, Address: integer;
  Change: boolean;
  TempCall: CallString;

begin
  NumberGridSquaresInList := 0;

  (* THE CONTEST SAYS WHETHER ITS MULTIPLIER IS THE GRID SQUARE -- M11 S6
    part 1 (TContestBase.HasGridSquareMultiplier). It asked
    `ContestSession.DomesticMult = GridSquares`. *)
  if ContestHasGridSquareMultiplier(ActiveContest(Contest)) (* wli: and RoverCall(Call) *) then
     begin
     CreateGridSquareList(Call, ActiveBand);

     if NumberGridSquaresInList > 0 then
        begin
        if NumberGridSquaresInList > 1 then
           begin
           Range := NumberGridSquaresInList - 2;

           repeat
             Change := False;

             for Address := 0 to Range do
               if GridSquareList[Address] > GridSquareList[Address + 1] then
                  begin
                  TempCall := GridSquareList[Address];
                  GridSquareList[Address] := GridSquareList[Address + 1];
                  GridSquareList[Address + 1] := TempCall;
                  Change := True;
                  end;

             dec(Range);
           until (not Change) or (Range < 0);
           end;

        //      SaveSetAndClearActiveWindow(EditableLogWindow);

        for Address := 0 to NumberGridSquaresInList - 1 do
           begin
           //{WLI}                IF WhereX >= 76 THEN WriteLn;

           //{WLI}                IF WhereX > 1 THEN Write (' ');

           //{WLI}                Write (GridSquareList [Address]);

           //   FRM.POSSIBLECALLWINDOW.Items.Add(GridSquareList [Address]);
           end;

        //            //RestorePreviousWindow;

        GridSquareListShown := True;
        end;
     end;
end;

function LogFileLooksOkay: boolean;

{ Returns TRUE if the LOG.DAT file looks about right for the number of
  QSOs the program thinks we have }

begin
  Result := False;
  if not LogSourceOpen then
     begin
     Exit;
     end;
  (* A COUNT, NOT A FILE SIZE.  This asked GetFileSize whether the log held
    exactly riTotalRecordsInLog records, by reconstructing the byte length the
    file ought to have.  That is three assumptions about the store -- that it is
    a file, that its records are fixed width, and that its header is one record
    long -- to answer a question about HOW MANY.  Same test, asked directly, and
    it now means the same thing whichever store is behind it. *)
  if LogSourceRecordCount = tRestartInfo.riTotalRecordsInLog then
     begin
     Result := True;
     end;
  LogSourceClose;

  
end;


procedure CalculateQSOPoints(var RXData: ContestExchange);
begin
   CalculateQSOPoints(RXData, NotCapturedMyFacts);
end;

procedure CalculateQSOPoints(var RXData: ContestExchange;
                             const aMyFacts: TQsoMyFacts);
begin
   RXData.QSOPoints := 0;

   (* A CONTEST WITH A CLASS IS SCORED BY ITS ScoreQSO, AND NOTHING HERE RUNS
      -- M3, 2026-10-01 (docs/CONTEST_OWNERSHIP_DESIGN.md 7.7).

      ScoreQSO is the contest's one public scoring entry point, and it runs
      the order this routine used to: an off-band QSO scores 0 (UsesBand, NY4I
      2026-10-01), then the four QSO POINTS ... overrides, then the contest's
      own rule. Asking it here, FIRST, is what makes that order the class's
      rather than a convention every caller has to repeat. *)
   if ActiveContest(Contest) <> nil then
      begin
      ActiveContest(Contest).ScoreQSO(RXData, aMyFacts);
      Exit;
      end;

   (* THE CLASSLESS PATH: DUMMYCONTEST, THE ONE ContestType WITH NO CLASS.
      The four QSO POINTS ... overrides, then 0 -- what
      Test_DummyContestScoresOnlyTheOverrides pins for its identity's
      ScoreQSO. The same function ScoreQSO applies, fed the same settings, so
      the two paths cannot read them differently. No band check: a classless
      contest uses every band (ContestCreditsBand answers True for nil). The
      result is not needed: no match leaves the 0 set above.

      THE LEGACY `case ActiveQSOPointMethod of` THAT STOOD HERE IS DELETED
      (M10 S3, 2026-10-14; design 7.15, plan section 3). Every registered
      contest is scored by its class, and the arms no class took were reached
      only through QSO POINT METHOD, retired at M10 S2 -- so only DUMMYCONTEST
      still reached the case, reading a point method FoundContest never
      resets for it: a stale value from the previous contest (plan F6). The
      arms are in git history and in the D7 tree. *)
   ApplyQSOPointOverride(CurrentQSOPointOverrides, RXData);
end;

procedure SendMultiInfoMessage(Band: BandType; Mode: ModeType; Message: Str80);

var
  Sum: Byte;

begin
  Sum := CheckSum(Message);

  if Sum = LastMultiInfoMessageSum[Band, Mode] then
     begin
     Exit;
     end;

  LastMultiInfoMessageSum[Band, Mode] := Sum;

  Message := AddBand(Band) + AddMode(Mode) + Message;

  SendMultiCommand(MultiBandAddressArray[Band], $FF, MultiInformationMessage,
    Message);
end;

procedure RotorControl(Heading: integer; const aRotatorName: string);
begin
  // DELEGATED to the rotator factory.  What stood here was a
  // `case ActiveRotatorType of` picking a printf format per rotator, wrapped in
  // two special cases that said plainly it had outgrown its shape: PstRotator
  // returned EARLY because it is UDP and has no port, and AlfaSpid formatted
  // like the others and then reached back into the buffer to patch two bytes
  // and force the length to 13.
  //
  // Each protocol is now one driver, and every frame is pinned byte-for-byte by
  // unit tests that need no hardware.  This routine survives as the NAME the
  // rest of TR4W calls -- the strangler shape the radio and CW keyer factories
  // used -- so no caller had to move.
  //
  // THE ROTOR BROADCAST STAYS HERE.  It is not a rotator: it is a broadcast
  // of the heading for whatever else is listening, and it fires whether or not
  // any rotator is configured (ny4i 4.44.9).  Moving it into the factory would
  // tie a broadcast to owning hardware.
  (* ASKED OF THE BROADCASTER, NOT OF A GLOBAL -- see SendUDPRotorCommand
    itself for why the endpoint moved with it. *)
  if UDPBroadcaster.Enabled(usRotor) then
     begin
     SendUDPRotorCommand(Heading);
     end;

  // The BAND travels with the heading now, because a rotator may claim only
  // some bands -- NY4I's case where 20 m turns the Orion and 40 m the Yaesu.
  // With one rotator defined, which is nearly every station, its claim is blank
  // and it answers for everything.
  uRotatorControl.TurnRotator(Heading,
    string(BandStringsArrayWithOutSpaces[ActiveBand]), aRotatorName);
end;

function ParseArray2(ExchangeString: Str80): boolean;
var
  Element: integer;
  i: integer;
  Alpha: boolean;
  Number: boolean;
  PositionCounter: integer;
begin
  FillChar(ParserArray, SizeOf(ParserArray), 0);
  if ExchangeString = '' then
     begin
     Result := False;
     Exit;
     end;
  Element := 0;
  PositionCounter := 0;
  Alpha := False;
  Number := False;

  for i := 1 to length(ExchangeString) + 1 do
     begin
     if (ExchangeString[i] = ' ') or (i = length(ExchangeString) + 1) then
        begin
        if PositionCounter = 0 then
           begin
           Continue;
           end;

        ParserArray.paElements[Element].prString[0] := AnsiChar(PositionCounter);

        inc(ParserArray.paCount);

        if Alpha then
           begin
           ParserArray.paElements[Element].prType := eetAlpha;
           end;
        if Number then
           begin
           ParserArray.paElements[Element].prType := eetNumber;
           end;
        if Alpha and Number then
           begin
           ParserArray.paElements[Element].prType := eetMixed;
           end;

        if ParserArray.paElements[Element].prType = eetNumber then
           begin
           ParserArray.paElements[Element].prInteger :=
             StrToIntDef(ParserArray.paElements[Element].prString, 0);
           end;

        ParserArray.paStatus[Element] := ParserArray.paElements[Element].prType;

        inc(Element);
        PositionCounter := 0;
        Alpha := False;
        Number := False;

        if (Element = 4) or (i = length(ExchangeString) + 1) then
           begin
           Result := True;
           Exit;
           end
        else
           begin
           Continue;
           end;

        end;
     (* A word holds 23 characters; a longer one is cut rather than written
       past the end of the record (the entry takes up to 80). *)
     if PositionCounter < High(ParserArray.paElements[0].prString) then
        begin
        inc(PositionCounter);
        end;
     ParserArray.paElements[Element].prString[PositionCounter] :=
       ExchangeString[i];
     if ExchangeString[i] in ['0'..'9'] then
        begin
        Number := True
        end
     else
        begin
        Alpha := True;
        end;
     end;
end;

function ProcessRSTAndGridSquareOrRDAExchange(Exchange: ShortString {Str80}; var
  RXData: ContestExchange): boolean;
var
  TestString: Str20;
begin
  Result := False;
  //RXData.DomesticQTH := '';
  RXData.RSTReceived := 0;

  if length(Exchange) = 0 then
     begin
     Exit;
     end;

  while Exchange <> '' do
     begin
     TestString := RemoveLastString(Exchange);

     if (GoodLookingGrid(TestString) or GoodLookingRDA(TestString)) then
        begin
        if RXData.QTHString = '' then
           begin
           RXData.QTHString := TestString;
           end;
        end
     else if (RXData.RSTReceived = 0) and StringIsAllNumbers(TestString) then
        begin
        (* ReadRSTWord's reading (review H7). *)
        if not ReadReportWordOrRefuse(string(TestString), RXData.RSTReceived) then
           begin
           Exit;
           end;
        end;
     end;

  Result := RXData.QTHString <> '';

  (* The UA4W Championship's rule -- the QTH is the domestic QTH -- is its
    class's ParseReceivedExchange since 2026-10-14 (design Q28). *)

  (* `if Contest = ALRS_UA1DZ_CUP` worked out an oblast-based domestic QTH. It
    was DEAD BY DEFAULT and is deleted, not moved: the ALRS-UA1DZ Cup runs
    RSTDomesticQTHExchange in every station variant (its row, and the contest
    matrix), so this shape -- and the branch inside it -- was reached only
    by an operator stating EXCHANGE RECEIVED = RST AND GRID SQUARE OR RDA for
    it. The same rule as the dead export arms M4 deleted. *)
end;

(* THE ENGINE'S PARSERS, ONE NAMED METHOD PER FORMAT -- M11 S9d, 2026-10-15
  (docs/CONTEST_FACTORY_M11_PLAN.md S9d). See uContestBase.TExchangeParsers.

  THIS WAS ParseExchangeShape, the `case` over the exchange kind that M5b made
  of ProcessExchange's `case ActiveExchange of`. Each reached arm is a method
  here, its body unchanged, named for the kind it answered ('Parse' + the
  member, less 'Exchange'); the contest calls the one for its format by name
  (TContestBase.ParseReceivedExchangeFormat), and no enum selects it.

  FIVE ARMS NO REGISTERED CONTEST REACHED WENT WITH THE MACHINE:
  CheckAndChapterOrQTHExchange, QSONumberAndAgeExchange, RSTAndGrid3Exchange,
  RSTAndFOCNumberExchange (n4af; it called the power parser) and
  RSTQSONumberOrDomesticQTHExchange (n4af 4.53.2), and the four parsers only
  they called. Their members stay in VC for the deletion stage (S9e).

  THE TEXT ARRIVES AS A string AND IS PUT BACK INTO THE Str80 IT WAS TYPED AS
  (TypedExchange) -- a typed exchange, ANSI and at most 80 characters, so the
  explicit cast loses nothing; the machine did the same, once, at its head. *)
type
   TEngineExchangeParsers = class(TExchangeParsers)
   public
      function ParseAgeAndQSONumber(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseClassDomesticOrDXQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseGrid(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseGrid2(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseKidsDay(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseNZFieldDay(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseNameAndDomesticOrDXQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseNameAndPossibleGridSquare(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseNameQTHAndPossibleTenTenNumber(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseQSONumberAndCoordinatesSum(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseQSONumberAndGeoCoordinates(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseQSONumberAndGridSquare(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseQSONumberAndName(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseQSONumberAndPossibleDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseQSONumberAndPreviousQSONumber(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseQSONumberAndZone(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseQSONumberDomesticOrDXQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseQSONumberDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseQSONumberNameChapterAndQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseQSONumberNameDomesticOrDXQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseQSONumberPrecedenceCheckDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTALLJAPrefectureAndPrecedence(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTAge(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTAgeAndPossibleSK(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTAndContinent(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTAndGrid(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTAndGridSquareOrRDA(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTAndOrGrid(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTAndPOTAPark(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTAndPostalCode(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTAndQSONumberOrDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTAndQSONumberOrFrenchDepartment(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTDomesticOrDXQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTDomesticQTHOrQSONumber(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTLicenceYear(const aText: string; aKind: TReceivedYearKind;
                                   var aExch: ContestExchange): boolean; override;
      function ParseRSTLongJAPrefecture(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTNameAndQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseFreeFormRSTNameAndQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTPossibleDomesticQTHAndPower(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTPower(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTPrefecture(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTQSONumber(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTQSONumberAndDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTQSONumberAndGridSquare(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTQSONumberAndPossibleDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTQSONumberAndRandomCharacters(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTQTHNameAndFistsNumberOrPower(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTZone(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTZoneAndPossibleDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTZoneOrDomesticQTH(const aText: string; var aExch: ContestExchange): boolean; override;
      function ParseRSTZoneOrSociety(const aText: string; var aExch: ContestExchange): boolean; override;
   end;

var
   (* THE ONE INSTANCE ProcessExchange hands every contest. Created in this
     unit's initialization, freed in its finalization; it holds no state. *)
   EngineExchangeParsers: TEngineExchangeParsers;

function TypedExchange(const aText: string): Str80;
begin
   Result := ShortString(aText);
end;

function TEngineExchangeParsers.ParseAgeAndQSONumber(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessAgeAndQSONumberExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseClassDomesticOrDXQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   logger.debug('Calling ProcessClassAndDomesticOrDXQTHExchange from ParseClassDomesticOrDXQTH');
   Result := ProcessClassAndDomesticOrDXQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseGrid(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessGridSquareExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseGrid2(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessGrid2Exchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseKidsDay(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessKidsExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseNZFieldDay(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessNZFieldDayExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseNameAndDomesticOrDXQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessNameAndDomesticOrDXQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseNameAndPossibleGridSquare(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessNameAndPossibleGridSquareExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseNameQTHAndPossibleTenTenNumber(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessNameQTHAndPossibleTenTenNumberExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseQSONumberAndCoordinatesSum(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessQSONumberAndCoordinatesSumExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseQSONumberAndGeoCoordinates(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessQSONumberAndGeoCoordinatesExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseQSONumberAndGridSquare(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessQSONumberAndGridSquareExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseQSONumberAndName(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessQSONumberAndNameExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseQSONumberAndPossibleDomesticQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessQSONumberAndPossibleDomesticQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseQSONumberAndPreviousQSONumber(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessQSONumberAndPreviousQSONumber(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseQSONumberAndZone(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessQSONumberAndZoneExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseQSONumberDomesticOrDXQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessQSONumberAndDomesticOrDXQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseQSONumberDomesticQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessQSONumberAndDomesticQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseQSONumberNameChapterAndQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessQSONumberNameChapterAndQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseQSONumberNameDomesticOrDXQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessQSONumberNameAndDomesticOrDXQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseQSONumberPrecedenceCheckDomesticQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessQSONumberPrecedenceCheckDomesticQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTALLJAPrefectureAndPrecedence(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAllJAPrefectureAndPrecedenceExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTAge(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAndAgeExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTAgeAndPossibleSK(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAgeAndPossibleSK(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTAndContinent(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAndContinentExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTAndGrid(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAndGridSquareExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTAndGridSquareOrRDA(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAndGridSquareOrRDAExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTAndOrGrid(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAndOrGridSquareExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTAndPOTAPark(const aText: string; var aExch: ContestExchange): boolean;
begin
   (* Not through TypedExchange, which has 80 characters: ten parks do not fit. *)
   Result := ProcessRSTAndPOTAPark(ShortString(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTAndPostalCode(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAndPostalCodeExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTAndQSONumberOrDomesticQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAndQSONumberOrDomesticQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTAndQSONumberOrFrenchDepartment(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAndQSONumberOrFrenchDepartmentExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTDomesticOrDXQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   (* LABRE's 'a PY station sends a state' stood in this arm as
     `if Contest = LABRE`; it is TContestLABRE's rule since M5b. *)
   Result := ProcessRSTAndDomesticOrDXQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTDomesticQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAndDomesticQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTDomesticQTHOrQSONumber(const aText: string; var aExch: ContestExchange): boolean;
var
   ExchangeString: Str80;
begin
   ExchangeString := TypedExchange(aText);
   if DomesticCountryCall(aExch.Callsign) and
      (StringHasLetters(ExchangeString))  then //n4af 4.44.4 HADX
      begin
      Result := ProcessRSTAndDomesticQTHExchange(ExchangeString, aExch);
      end
   else
      begin
      Result := ProcessRSTAndQSONumberExchange(ExchangeString, aExch);
      end;
end;

function TEngineExchangeParsers.ParseRSTLongJAPrefecture(const aText: string; var aExch: ContestExchange): boolean;
var
   ExchangeString: Str80;
begin
   (* KK1L: 6.72 JA *)
   ExchangeString := TypedExchange(aText);
   ExchangeString := UpperCase(ExchangeString);
   Result := ProcessRSTAndJAPrefectureExchange(ExchangeString, aExch);
end;

function TEngineExchangeParsers.ParseRSTNameAndQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTNameAndQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseFreeFormRSTNameAndQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessFreeFormRSTNameAndQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTPossibleDomesticQTHAndPower(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTPossibleDomesticQTHAndPowerExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTPower(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAndPowerExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTPrefecture(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAndPrefectureExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTQSONumber(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAndQSONumberExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTQSONumberAndDomesticQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTQSONumberAndDomesticQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTQSONumberAndGridSquare(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTQSONumberAndGridSquareExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTQSONumberAndPossibleDomesticQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTQSONumberAndPossibleDomesticQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTQSONumberAndRandomCharacters(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTQSONumberAndRandomCharactersExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAndQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTQTHNameAndFistsNumberOrPower(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTQTHNameAndFistsNumberOrPowerExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTZone(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAndZoneExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTLicenceYear(const aText: string; aKind: TReceivedYearKind;
                                                    var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTAndLicenceYearExchange(TypedExchange(aText), aKind, aExch);
end;

function TEngineExchangeParsers.ParseRSTZoneAndPossibleDomesticQTH(const aText: string; var aExch: ContestExchange): boolean;
begin
   Result := ProcessRSTZoneAndPossibleDomesticQTHExchange(TypedExchange(aText), aExch);
end;

function TEngineExchangeParsers.ParseRSTZoneOrDomesticQTH(const aText: string; var aExch: ContestExchange): boolean;
var
   ExchangeString: Str80;
begin
   ExchangeString := TypedExchange(aText);
   if (DomesticCountryCall(aExch.Callsign) or (not
      (StringisAllNumbersorSpaces(exchangestring)))) then // 4.77.6
      begin
      Result := ProcessRSTAndDomesticQTHExchange(ExchangeString, aExch);
      end
   else
      begin
      Result := ProcessRSTAndZoneExchange(ExchangeString, aExch);
      end;
end;

function TEngineExchangeParsers.ParseRSTZoneOrSociety(const aText: string; var aExch: ContestExchange): boolean;
var
   ExchangeString: Str80;
begin
   ExchangeString := TypedExchange(aText);
   if StringIsAllNumbersOrSpaces(ExchangeString) then
      begin
      Result := ProcessRSTAndZoneExchange(ExchangeString, aExch);
      end
   else
      begin
      ExchangeString := UpperCase(ExchangeString);
      Result := ProcessRSTAndDomesticQTHExchange(ExchangeString, aExch);
      end;
end;

(* CTY.DAT's zone for a call -- the TReceivedExchangeSession service IARU's
  rule asks for. *)
function ParseSessionZoneOfCall(const aCall: string): Byte;
begin
  Result := ctyGetZone(aCall);
end;

(* The word a class's refusal is about, where live entry puts the caret --
  the TReceivedExchangeSession service RTC's serial-0 refusal asks for. The
  word is ASCII exchange text, cut from what was typed. *)
procedure ParseSessionMarkRefusedWord(const aWord: string);
begin
  ExchangeErrorToken := Str40(aWord);
end;

(* RefuseDomesticQTH for a contest class -- the TReceivedExchangeSession
  service Sweepstakes' unknown section asks for (issue 509). *)
procedure ParseSessionRefuseDomesticQTH(const aStem, aQTH, aExchange: string);
begin
  RefuseDomesticQTH('ParseReceivedExchange', aStem, aQTH, aExchange);
end;

(* THE CONTEST PARSES AND VALIDATES ITS RECEIVED EXCHANGE -- M5b, 2026-10-02.

  An empty exchange is refused here, contest-blind, unless the contest accepts
  a blank one (TContestBase.AcceptsBlankExchange, M11 S7 -- it was a test of
  the session's shape, RSTNameAndQTH or RSTAndPOTAPark). ONE contest is
  fetched for that and the parse.
  THIS CALLED ParseArray UNTIL ISSUE 399. It cut the text into a global record
  nothing read, whose arrays held four words of 32 characters with no check:
  an exchange of five words, or one long word, wrote past them. All it ever
  answered was whether the text was empty.
  Then the CONTEST is asked (TContestBase.ParseReceivedExchange), handed the
  session -- the engine's parsers above (M11 S9d; it was the session's
  exchange kind and one parser taking it) and the engine services -- as
  data. A refusal it names goes where every exchange error goes,
  ExchangeErrorMessage, which ParametersOkay shows exactly as it shows an
  improper county. *)
function ReadExchangeText(aContest: TContestBase; const aText: string;
                          aCallIsKnown: boolean; var RData: ContestExchange;
                          out aRefusal: string): boolean;
var
  session: TReceivedExchangeSession;
begin
  Result := False;
  aRefusal := '';
  if (aText = '') and (not aContest.AcceptsBlankExchange) then
     begin
     Exit;
     end;

  session.Parsers := EngineExchangeParsers;
  session.ExchangeFormatOf := nil;
  session.ZoneOfCall := @ParseSessionZoneOfCall;
  (* LOGDUPE's, shared with the station context so scoring asks the same
    table (Q107). *)
  session.IsDomesticQTH := @DomesticTableKnowsQTH;
  session.CallWindowHasCall := aCallIsKnown;
  session.MarkRefusedWord := @ParseSessionMarkRefusedWord;
  session.RefuseDomesticQTH := @ParseSessionRefuseDomesticQTH;
  (* LOGDUPE's, the lookup typed entry runs -- IN7QPNE's county line asks
    it which party a queued county belongs to (issue 85). *)
  session.ResolveDomesticQTH := @DomesticQTHAndKeyOf;
  (* CTY.DAT's: is the word a DX station sent a country's prefix (issue 481)? *)
  session.CountryOfPrefix := @ctyCountryOfPrefix;

  Result := aContest.ParseReceivedExchange(aText, session, RData, aRefusal);
end;

function ProcessExchange(ExchangeString: Str160; var RData: ContestExchange):
  boolean;
var
  refusal: string;
  contestRules: TContestBase;
begin
  contestRules := ExchangeContest;
  Result := ReadExchangeText(contestRules, string(ExchangeString),
                             CallWindowString <> '', RData, refusal);
  if Result then
     begin
     CompleteReceivedContact(contestRules, RData);
     end;
  if refusal <> '' then
     begin
     ExchangeErrorMessage := refusal;
     end;
end;

function ReadLoggedExchange(const aText: string; var aQso: ContestExchange;
                            out aPlaces: integer;
                            out aRefusal: string): boolean;
var
  entryMessage: string;
  entryToken: Str40;
  entryRST: Word;
  entryCounties: TArray<string>;
  i: integer;
begin
  aPlaces := 0;
  entryMessage := ExchangeErrorMessage;
  entryToken := ExchangeErrorToken;
  entryRST := DefaultRST;
  SetLength(entryCounties, PendingCountiesCount);
  for i := 0 to High(entryCounties) do
     begin
     entryCounties[i] := DequeuePendingCounty;
     end;
  try
     ExchangeErrorMessage := '';
     ExchangeErrorToken := '';
     LoggedExchangeIsRead := True;
     LoggedExchangeMode := aQso.Mode;
     LoggedExchangeBand := aQso.Band;
     (* A parser writes the default for a report the text does not hold. 0 is
       no report, so the caller can tell the two apart. *)
     DefaultRST := 0;
     try
        Result := ReadExchangeText(ExchangeContest, aText, True, aQso, aRefusal);
     finally
        LoggedExchangeIsRead := False;
     end;

     if Result then
        begin
        aRefusal := '';
        aPlaces := 1 + PendingCountiesCount;
        end
     else if aRefusal = '' then
        begin
        aRefusal := ExchangeErrorMessage;
        if aText = '' then
           begin
           aRefusal := TC_NOTENOUGHINFOINEXCHANGE;
           end
        else if aRefusal = '' then
           begin
           aRefusal := UnicodeFormat(SExchangeNotUnderstood, [aText]);
           end;
        end;
  finally
     ExchangeErrorMessage := entryMessage;
     ExchangeErrorToken := entryToken;
     DefaultRST := entryRST;
     ClearPendingCounties;
     for i := 0 to High(entryCounties) do
        begin
        QueuePendingCounty(entryCounties[i]);
        end;
  end;
end;


procedure LogStringToRXData(LogString: Str80; var RXData: ContestExchange);

var
  ExchangeString: ShortString {Str80};

begin
  ExchangeString := GetLogEntryExchangeString(LogString);

  if ExchangeInformation.RST then
     begin
     RemoveFirstString(ExchangeString);
     end;
  logger.debug('Calling ProcessExchange from LogStringToRXData - LogString = (%s)', [LogString]);
  ProcessExchange(ExchangeString, RXData);
end;

procedure CreateAndSendSAPMultiInfoMessage;

begin
  {
    if K1EANetworkEnable then Exit;

    TempString := MultiInfoMessage;

    if TempString = '' then Exit;

    if pos('$', TempString) > 0 then
    begin
      Index := pos('$', TempString);
      Delete(TempString, Index, 1);
      Insert('S&P', TempString, Index);
    end;

    if pos('%', MultiInfoMessage) > 0 then
    begin
      Index := pos('%', TempString);
      Delete(TempString, Index, 1);
      Str(Rate, NumberString);
      Insert(NumberString, TempString, Index);
    end;

    SendMultiInfoMessage(ActiveBand, ActiveMode, TempString);
  }
end;

procedure CreateAndSendCQMultiInfoMessage;

begin
end;

function DomStringParse(InputString: Str14): string;
//Gav 4.44.8     Formats DOM from Initial Exchange to be used for Mult Needed display. Most DOM pass through untouched

(* THE CONTEST'S RULE -- M11 S6 part 1, 2026-10-14. Five arms stood here,
  `if ContestSession.DomesticMult = ...` -- RDA, DOK, IOTA, grid square, grid
  field -- a drifted copy of LOGDOM.GetDomQTH's (plan F6). Each contest
  states its own now (TContestBase.DomesticMultiplierHint, the shared shapes
  in uDomesticKey); every other answers the text itself, as this did for
  every other session. The IOTA arm's scratch use of LOGWIND.ContinentString
  went with it -- nothing read that global -- and the DOK arm's unassigned
  local is transcribed into the two DOK classes, not fixed (F6).

  ONE ActiveContest per hint: its one caller (LOGEDIT's station
  information) asks once per call shown, and holds no contest object.

  THE MULTIPLIER KEY, NOT THE REMEMBERED TEXT -- issue 207, 2026-11-05. For a
  contest that looks its QTH up in its domestic file, the answer is the key
  LOGDUPE.DomesticMultiplierOfRememberedExchange maps the hint to, spelled as
  the multiplier list holds it ('Ut', 'WcF') -- the spelling the "needs" strip
  looks up. Where nothing maps, and for every contest with no domestic file,
  it is the hint, as before. Upper-casing for the header is display only and
  is ShowDomesticMultiplierStatus's. *)
var
  hint: string;
  key: string;
begin
  if DomesticMultiplierOfRememberedExchange(InputString, hint, key) then
     begin
     Result := key;
     end
  else
     begin
     Result := hint;
     end;
end;

function GetSentRSTFromExchangeString(var ExchangeString: OpenString {Str40}):
  smallInt {Word};

var
  PotentialRSTSent: Str80 {40};
  TempString: ShortString {Str40};
  //  RSTString                   : string[3] {Str20};

begin
  GetSentRSTFromExchangeString := 0;

  if not Settings.Log.LookForRstSent then
     begin
     Exit;
     end;

  TempString := ExchangeString;

  while TempString <> '' do
     begin
     PotentialRSTSent := RemoveLastString(TempString);

     if Copy(PotentialRSTSent, 1, 1) = 'S' then
        begin
        Delete(PotentialRSTSent, 1, 1);

        if StringIsAllNumbers(PotentialRSTSent) then
          if LooksLikeRST(PotentialRSTSent, Result, ActiveMode) then
             begin
             GetSentRSTFromExchangeString := Result;

             { Delete all the stuff we have }

             Delete(ExchangeString, 1, length(TempString));

             { Remove the callsign }

             RemoveFirstString(ExchangeString);

             { Rebuild the exchange string without the callsign }

             ExchangeString := TempString + ' ' + ExchangeString;
             Exit;
             end;

        end;
     end;
end;

function SpecAndExchangeMatch(Spec: Str40; Exchange: Str40): boolean;

begin
  SpecAndExchangeMatch := False;
end;

function FoundExchangeFromTemplate(Template: string; ExchangeString: Str40; var
  RData: ContestExchange): boolean;

var
  FormatSpec, Exchange: ShortString;
  TestSpec, TestExchange: Str40;

begin
  FoundExchangeFromTemplate := False;

  FormatSpec := PrecedingString(Template, '|');

  Exchange := ExchangeString;

  while (FormatSpec <> '') and (Exchange <> '') do
     begin
     TestSpec := RemoveFirstString(FormatSpec);
     TestExchange := RemoveFirstString(Exchange);

     if not SpecAndExchangeMatch(TestSpec, TestExchange) then
        begin
        Exit;
        end;
     end;

  { We have found that the format spec and the exchange match up }

end;

function ProcessTemplateExchange(ExchangeString: Str40; var RData:
  ContestExchange): boolean;

var
  Entry: integer;

begin
  ProcessTemplateExchange := False;

  if NumberExchangeTemplates = 0 then
     begin
     Exit;
     end;

  for Entry := 0 to NumberExchangeTemplates - 1 do
    if FoundExchangeFromTemplate(ExchangeTemplateList[Entry]^, ExchangeString,
      RData) then
       begin
       ProcessTemplateExchange := True;
       Exit;
       end;

end;

function GoodLookingRDA(rda: Str20): boolean;

{ Verifies that the grid square is legitimate }

var
  CharPosition: integer;

begin
  result := False;

  if not ((length(rda) = 4)) then
     begin
     Exit;
     end;

  strU(rda);

  for CharPosition := 1 to 4 do
     begin
     case CharPosition of
       1, 2:
         if not (rda[CharPosition] in ['A'..'Z']) then
            begin
            Exit;
            end;

       3, 4:
         if not (rda[CharPosition] in ['0'..'9']) then
            begin
            Exit;
            end;

     end;
     end;

  result := True;
end;

(* N1MM'S <freqband>, FROM THE BAND IN PLAY.  It used to be worked out from the
  radio's frequency, which left it BLANK with the radio off or not connected (a
  test bench, or a station running a rotator from the keyboard) and also for
  14.000-14.200 MHz, where the old range began at 14.201.  The band is already
  known, so it is read from there. *)
function N1MMFreqBand(const aBand: string): AnsiString;
begin
   if aBand = '160' then
      begin
      Result := '1.8';
      end
   else if aBand = '80' then
      begin
      Result := '3.5';
      end
   else if aBand = '40' then
      begin
      Result := '7';
      end
   else if aBand = '30' then
      begin
      Result := '10';
      end
   else if aBand = '20' then
      begin
      Result := '14';
      end
   else if aBand = '17' then
      begin
      Result := '18';
      end
   else if aBand = '15' then
      begin
      Result := '21';
      end
   else if aBand = '12' then
      begin
      Result := '24';
      end
   else if aBand = '10' then
      begin
      Result := '28';
      end
   else if aBand = '6' then
      begin
      Result := '50';
      end
   else
      begin
      Result := '';
      end;
end;

(* THE TURN, as N1MM's rotor listener reads it.  Every element closes: the old
  text ended <freqband> with another <freqband>, which no XML reader accepts. *)
(* A NAME GOES INTO XML: the characters that mean something there are escaped. *)
function XmlText(const aText: string): AnsiString;
begin
   Result := AnsiString(StringReplace(StringReplace(StringReplace(aText, '&', '&amp;',
      [rfReplaceAll]), '<', '&lt;', [rfReplaceAll]), '>', '&gt;', [rfReplaceAll]));
end;

function N1MMRotorTurnMessage(aHeading: integer; const aBand, aRotorName: string): AnsiString;
begin
   Result := '<N1MMRotor>' +
      '<rotor>' + XmlText(aRotorName) + '</rotor>' +
      '<goazi>' + AnsiString(IntToStr(aHeading)) + '</goazi>' +
      '<offset>0.0</offset>' +
      '<bidirectional>0</bidirectional>' +
      '<freqband>' + N1MMFreqBand(aBand) + '</freqband>' +
      '</N1MMRotor>';
end;

(* THE STOP, in N1MM's UDP_N1MMRotorStop shape. *)
function N1MMRotorStopMessage(const aBand, aRotorName: string): AnsiString;
begin
   Result := '<N1MMRotor>' +
      '<stop>' +
      '<rotor>' + XmlText(aRotorName) + '</rotor>' +
      '<freqband>' + N1MMFreqBand(aBand) + '</freqband>' +
      '</stop>' +
      '</N1MMRotor>';
end;

procedure SendUDPRotorCommand(Heading: integer); // ny4i 4.44.9
var
  sBuf: AnsiString;
begin
  sBuf := N1MMRotorTurnMessage(Heading,
    string(BandStringsArrayWithOutSpaces[ActiveBand]),
    uRotatorControl.RotatorBroadcastName(string(BandStringsArrayWithOutSpaces[ActiveBand])));
  (* EVERY DESTINATION SUBSCRIBED TO THE ROTOR STREAM. The two globals this
    replaces were the last readers of the legacy UDP settings, and they had
    already drifted from the rest of the program: the contact, score and
    lookup streams have gone through the broadcaster since 87ad2fc3, so an
    operator who moved their listener in Preferences moved four streams and
    not the other two. *)
  logger.Trace('[SendUDPRotorCommand] N1MM rotor -> %s',   // Issue #989
    [sBuf]);
  QsoDispatcher.PostUDP(usRotor, sBuf, 'rotor');

end; // SendUDPRotatorCommand

(* THE STOP BROADCAST, logged like the turn and the radio info.  A directed
  action must be heard by whatever listens, not only by a rotator TR4W owns. *)
procedure SendUDPRotorStop;
var
  sBuf: AnsiString;
begin
  sBuf := N1MMRotorStopMessage(string(BandStringsArrayWithOutSpaces[ActiveBand]),
    uRotatorControl.RotatorBroadcastName(string(BandStringsArrayWithOutSpaces[ActiveBand])));
  logger.Trace('[SendUDPRotorStop] N1MM rotor -> %s', [sBuf]);
  QsoDispatcher.PostUDP(usRotor, sBuf, 'rotor');
end;

procedure SendPSTRotorCommand(Heading: integer;
                              const IPAddress: string;
                              UDPPort: integer); // Issue #732
// Send an azimuth to PstRotator via its native UDP interface.  PstRotator
// listens on its "UDP Control Port", 12000 by default, at the address the
// CALLER nominates.  Reuses the shared 'udp' Indy client, same as the N1MM
// path above.  Command format per the PstRotator UDP spec:
//   <PST><AZIMUTH>nnn</AZIMUTH></PST>
var
  sBuf: AnsiString;
begin
  sBuf := '<PST><AZIMUTH>' + SysUtils.Format('%d', [Heading]) + '</AZIMUTH></PST>';
  // THE ENDPOINT IS A PARAMETER, not a global this looks up for itself. Reading
  // Settings.Rotator.IpAddress/Settings.Rotator.UdpPort here made the rotator library's own
  // per-definition address unreachable, and two PstRotator hosts inexpressible.
  // The caller nominates the rotator; the transport only sends.
  logger.Trace('[SendPSTRotorCommand] -> %s:%d %s',   // Issue #989
    [IPAddress, UDPPort, sBuf]);
  (* THE QSO DISPATCHER SENDS IT, not this thread: the 'udp' client is not for
    sharing across threads, and a host name here would resolve on the caller. *)
  QsoDispatcher.PostUDPDirect(IPAddress, UDPPort, sBuf, 'PstRotator');
end; // SendPSTRotorCommand

(* STOP A PSTROTATOR: <PST><STOP>1</STOP></PST> stops the rotor and switches
  PstRotator to manual mode (its UDP section).  Sent the same way as a turn,
  through the QSO dispatcher, and for the same reason. *)
procedure SendPSTRotorStop(const IPAddress: string; UDPPort: integer);
var
   sBuf: AnsiString;
begin
   sBuf := '<PST><STOP>1</STOP></PST>';
   logger.Trace('[SendPSTRotorStop] -> %s:%d %s', [IPAddress, UDPPort, sBuf]);
   QsoDispatcher.PostUDPDirect(IPAddress, UDPPort, sBuf, 'PstRotator');
end; // SendPSTRotorStop

function ValidClass(sClass: Str10): boolean; // ny4i 4.45.3
var
  factoryError: string;
begin
  (* THE CONTEST DECIDES WHAT ITS CLASS LOOKS LIKE -- phase F, and only the
     contest since M5b (2026-10-02).

     NY4I, 2026-09-02: "Shouldn't this class have a function called
     ValidExchange where we move the exchange rules? Basically, anywhere the
     main program goes through a case statement on the contest type."

     The letter loop that followed the class's answer named both Field Days
     (A-F for ARRL Field Day, I/O/H/M for Winter Field Day) and ran only for a
     contest with NO class -- and the two contests that run this exchange both
     have one (inventory D1). It is deleted: every contest is asked, a
     classless one through its identity, whose base answer accepts any class.
     That differs from the loop only for an operator who states the Field Day
     exchange for a classless contest, which the loop refused. *)
  Result := ExchangeContest.ValidateClass(string(sClass), factoryError);
  if not Result then
     begin
     ExchangeErrorMessage := factoryError;
     end;
end;

(* ---------------------------------------------------------------------------
  THE TWO VALIDATORS, HAND WRITTEN -- AND WHY THEY ARE NOT REGULAR EXPRESSIONS
  ANY MORE (2026-09-17).

  These were RX_GUID and RX_POTA_PARK run through FPC's TRegExpr. They are
  character tests now, because that engine is WRONG on aarch64-darwin and
  wrong in a way that reaches an operator:

      a counted quantifier on a SIMPLE atom -- a{2}, \d{4,5}, [A-Za-z]{2} --
      discards its bounds and behaves as +, so /^a{2}$/ matched 'a', 'aa'
      AND 'aaa'. On a GROUP, (ab){2}, the same construct is correct.

  Measured, not inferred: probes on i386-win32, x86_64-win64 and
  aarch64-darwin, all TRegExpr 0.987, same source. The two Windows targets
  pass every case; the Mac fails six. That split matches the engine's own
  EmitSimpleBraces / EmitComplexBraces fork, so it is an upstream defect and
  not something this tree can spell around -- the grouped rewrite was tried
  and rejects a legitimate five-digit park.

  WHAT IT COST US ON macOS: IsValidPOTAPark ACCEPTED 'U-1234', 'USA-1234' and
  'US-123', and IsValidGUID REJECTED a well-formed GUID. Four live callers
  each -- the POTA reference and SIG_Info on entry, logstuff, tree -- and the
  ADIF import path for the GUID.

  IsValidPOTAPark IS IN uPOTAReference SINCE 2026-10-13, with the two
  character tests only it used, and ResolvePOTAParkFromADIF beside it: POTA's
  class reads both, and a class reads no TRDOS unit. This note stays with
  IsValidGUID, the validator left here.

  FIDELITY IS THE RULE HERE, NOT TIDINESS. These accept exactly what the
  patterns accepted, including their looseness: every hyphen in a GUID is
  INDEPENDENTLY optional, and so is each brace, so '{6B29...' with no closing
  brace still validates. Tightening any of that would change what TR4W
  accepts on Windows, which this rewrite must not do. uTestRegexValidators
  pins both directions.

  RANGE COMPARISONS, NOT `in ['0'..'9']`: this unit's `string` is a
  UnicodeString, so its elements are WideChar, and a WideChar tested against
  an AnsiChar set is the silent size-mismatch this tree has paid for before.
  --------------------------------------------------------------------------- *)

function IsHexDigit(aCh: Char): boolean;
begin
   Result := ((aCh >= '0') and (aCh <= '9')) or
             ((aCh >= 'A') and (aCh <= 'F')) or
             ((aCh >= 'a') and (aCh <= 'f'));
end;

function IsValidGUID(const guid: string): boolean;
var
   idx:  integer;
   last: integer;

   (* Consumes exactly aCount hex digits, or reports failure without moving
     past what it could not take. *)
   function TakeHex(aCount: integer): boolean;
   var
      n: integer;
   begin
      Result := False;
      for n := 1 to aCount do
         begin
         if (idx > last) or (not IsHexDigit(guid[idx])) then
            begin
            Exit;
            end;
         Inc(idx);
         end;
      Result := True;
   end;

   (* Each separator is optional ON ITS OWN, which is what the four `-?` in
     the old pattern meant: fully hyphenated, bare, or mixed all validate. *)
   procedure TakeOptionalHyphen;
   begin
      if (idx <= last) and (guid[idx] = '-') then
         begin
         Inc(idx);
         end;
   end;

begin
   logger.debug('Checking if %s is a valid guid', [guid]);

   Result := False;
   idx    := 1;
   last   := Length(guid);

   if last = 0 then
      begin
      Exit;
      end;

   (* Braces optional and independent of each other -- see the note above. *)
   if guid[idx] = '{' then
      begin
      Inc(idx);
      end;
   if (last >= idx) and (guid[last] = '}') then
      begin
      Dec(last);
      end;

   if not TakeHex(8) then
      begin
      Exit;
      end;
   TakeOptionalHyphen;
   if not TakeHex(4) then
      begin
      Exit;
      end;
   TakeOptionalHyphen;
   if not TakeHex(4) then
      begin
      Exit;
      end;
   TakeOptionalHyphen;
   if not TakeHex(4) then
      begin
      Exit;
      end;
   TakeOptionalHyphen;
   if not TakeHex(12) then
      begin
      Exit;
      end;

   (* The pattern was anchored at both ends, so anything left over fails. *)
   Result := idx > last;

   if Result then
      begin
      logger.debug('%s is a valid GUID', [guid]);
      end;
end;

initialization
  (* `initialization`, not the old-style `begin`, since M11 S9d: the
    engine's parsers need a finalization to be freed in, and a unit with a
    bare `begin` block cannot have one. The two mean the same. *)
  (* Sheet WAS AN OLD-STYLE object HELD BY VALUE; it is a class now (Issue 89,
    audit 6.2). Its one field was zero-filled by the loader and is zeroed by
    Create; cfgdef assigns it before anything reads it. *)
  Sheet := DupeAndMultSheet.Create;
  CD.CellBuffer.MaximumMemoryToUse := 40000 * ua4wliscpconst {*4 - ua4wli};
  StuffInit;
  EngineExchangeParsers := TEngineExchangeParsers.Create;

finalization
  FreeAndNil(EngineExchangeParsers);
  FreeAndNil(Sheet);

end.

