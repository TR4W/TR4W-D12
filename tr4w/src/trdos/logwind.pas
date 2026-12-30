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
unit LogWind;
{$I ..\tr4w.inc}

{$IMPORTEDDATA OFF}
interface
uses
  uConfigValues,   // Config -- migrated settings
  uBandFrequency,  // TFreqMemoryType, DefaultFreqMemory
  SysUtils,
utils_text,
  uWinKey,
  Controls,        { TCaption -- see DisplayContestTitle }
  uMults,
  uCTYDAT,
  uCallsigns,
  TF,
  DateUtils,   (* IncMinute / LocalTimeToUniversal / HourOf -- DisplayLocalTime *)
  (* Messages declared nothing this unit uses (2026-09-08). *)
  Version,
  VC,
  uInputQuery,
  LogNet,
  LogGrid,
  LogDom,
  LogRadio,
  LogK1EA, {SlowTree,}
  Tree, {Crt, Dos,}
  LogSCP,
  ZoneCont,
  (* WINDOWS IS GONE FROM THIS UNIT (2026-09-08), and the bill it left --
    written here the same day -- was paid item by item:

      SystemTimeToTzSpecificLocalTime + TIME_ZONE_INFORMATION
                        called "the one real piece of work in the list", and
                        it turned out not to be work at all: the code zeroed
                        StandardDate and DaylightDate and set only Bias, which
                        is Win32's documented no-DST case, so it was computing
                        `local = UTC - Bias` and nothing more. It is two lines
                        of IncMinute in DisplayLocalTime. There was never a
                        timezone database involved -- see the note there
      ReadFile / CloseHandle
                        SysUtils.FileRead / FileClose, same as logscp took
      SW_SHOW / SW_HIDE LCLType declares both

    lstrcatA was already gone -- see DisplayNextQSONumber -- and Messages had
    nothing to declare at all. *)
  LCLType,   // SW_SHOW / SW_HIDE
  utils_file,
  BeepUnit,
  uGradient
  ,
  uTR4WStrings;

const
  tBaseFrequencys                       : array[Band160..Band12] of integer =
    (1000, 3000,  7000, 14000, 21000, 28000, 10000, 18000, 24000);
//T1 : Cardinal = 1800000;
var
  TMult                                 : str10 = ' ';
  BufLine                               : integer = 0;
  ie_check                              : boolean = false;
  tBandMapCutoffFrequency               : integer;
  (* IE_Switch is gone (2026-09-12) -- Settings.Operating.IeSwitch. *)
  tBandMapPlaceHolder                   : CallString;
  tB4IndicatorPrevState                 : integer;
  tNewMultIndicatorPrevState            : integer;
  tQSOsWithThisStationPrevState         : integer;
  tCountryNamePrevState                 : Word;
  tBeamHeadingPrevState                 : GridString;
  tLocalTimePrevState                   : Word;
  Gate                                  : boolean = False;
  a                                     : cardinal = 0;
  b                                     : cardinal = 0;
  c                                     : cardinal = 0;
  e                                    : cardinal = 0;
  T2                                    : QWord = 0;   { see tDispalyOnAirTime }
  d2                                    : cardinal = 0;
  d3                                    : cardinal = 0;
 // d4                                    : cardinal = 0;
  Start                                 : boolean = False;
  Save                                  : cardinal = 0;
  d1                                    : cardinal = 0;
  BMp                                   : integer = 0;
  const
  PendingQTCArraySize                   = 600;

  Blink                                 = 128;

  NumberEditableLines                   = 5;
  MaximumReminderRecords                = 100;
  MaxExchangeTemplateEntries            = 20;

  QSOInformationWindowLX                = 55;
  QSOInformationWindowLY                = 4;
  QSOInformationWindowRX                = 80;
  QSOInformationWindowRY                = 7;

  RemainingMultsWindowLX                = 1;
  RemainingMultsWindowLY                = 8;
  RemainingMultsWindowRX                = 54;
  RemainingMultsWindowRY                = 13;

  BigRemainingMultsWindowLX             = 1;
  BigRemainingMultsWindowLY             = 8;
  BigRemainingMultsWindowRX             = 80;
  BigRemainingMultsWindowRY             = 13;

  MultiplierInformationWindowLX         = 55;
  MultiplierInformationWindowLY         = 8;
  MultiplierInformationWindowRX         = 80;
  MultiplierInformationWindowRY         = 12;

  EditableLogWindowLX                   = 1;
  EditableLogWindowLY                   = 14;
  EditableLogWindowRX                   = 80;
  EditableLogWindowRY                   = 18;

  BigWindowLX                           = 1;
  BigWindowLY                           = 2;
  BigWindowRX                           = 80;
  BigWindowRY                           = 18;

type

  (* TFreqMemoryType moved to uBandFrequency with DefaultFreqMemory. *)

  K5KAStateType = (KAIdle, KAMessageStarted, KASendingMessage);
  K5KAObject = record // Used for fancy stuff with AltD while sending
    AltDString: Str20; // Working string of AltD contents
    CQOrExchangeStarted: boolean; // Tells WindowEditor to do something
    ModeEnabled: boolean; // On/Off switch for this mode
    State: K5KAStateType;
  end;

  (* RotatorType MOVED to rotatorFactory/uRotatorRegistry, 2026-09-13 (NY4I):
    the rotator is a SUBSYSTEM and its type parameters support the factory
    objects, the way the radio's do. It was here only because this is where
    the DOS-era code kept its globals. *)

  RateBandArrayType = array[Band160..Band10] of Byte;

  SpecialCommandType = (NoSpecialCommand, SendF1Message, AutoAltDSpaceBar);

  //  OpModeType = (CQOpMode, SearchAndPounceOpMode);


  TenMinuteTimeRecord = record
    Band: BandType;
    Mode: ModeType;
    Time: QWord {TimeRecord};   // GetTickCount64
  end;

  (* UserInfoType MOVED to uSettingsModel, 2026-09-13, with its spelling
    table -- it describes a SETTING. *)

  TwoRadioStates = (TwoRadiosDisabled, Idle, CallReady, StationCalled, SendingExchange);


  (* RateDisplayType MOVED to uSettingsModel, 2026-09-13 -- it describes a
    SETTING, and it was here only because this is where the rate box is
    drawn. See Settings.MainWindow.Settings.MainWindow.RateDisplay. *)
  (* TenMinuteRuleType, BandMapSplitModeType and HourDisplayType MOVED to
    uSettingsModel, 2026-09-13, with their spelling tables. Each describes
    what a SETTING may be; they were here because this is where the things
    they control are drawn. *)

  K1EAStationInfoFieldType = (Pass, Run);

  K1EAMultiInfoRecord = record
    RunFreq, PassFreq: LONGINT;
  end;

  TotalScoreMessageRecord = record
    Score: LONGINT;
    MessageString: Str40;
  end;

  KeyerType = (NoKeyer, CPU, MM3);

//  PendingQTCArrayType = array[0..PendingQTCArraySize - 1] of PendingQTCDataType;
//  PendingQTCArrayPtr = ^PendingQTCArrayType;

  QTCDataType = record
    Call: CallString {EightBytes};
    NumberQTCs: Byte {integer};
  end;

  QTCDataArrayType = array[0..500 - 1] of QTCDataType;

  WindowType = (NoWindow,
    AlarmWindow,
    AltCallWindow, //KK1L: 6.73
    BandMapWindow,
    BandModeWindow,
    BeamHeadingWindow,
    BigWindow,
    CallWindow,
    ClockWindow,
    CodeSpeedWindow,
    ContestTitleWindow,
    DATEWINDOW,
    DupeInfoWindow,
    DupeSheetWindow,
    EditableLogWindow,
    ExchangeWindow,
    ExtraTimeWindow,
    FreeMemoryWindow,
    FrequencyOneWindow,
    FrequencyTwoWindow, //KK1L: 6.73
    FunctionKeyWindow,
    HourRateWindow,
    InsertWindow,
    MultiplierInformationWindow,
    NamePercentageWindow,
    NameSentWindow,
    POSSIBLECALLWINDOW,
    QSOInformationWindow,
    QSONumberWindow,
    QTCNumberWindow,
    UserInfoWindow,
    CountryNameWindow,
    QUICKCOMMANDWINDOW,
    QuickCommand2Window,
    RadioWindow,
    REMAININGMULTSWINDOW,
    RateWindow,
    RTTYWindow,
    RTTYInverseWindow,
    TotalScoreWindow,
    TotalWindow,
    WholeScreenWindow);

  LogEntryArray = array[1..NumberEditableLines] of string {[100]};

//  RemainingMultList = array[0..MaxNumberRemainingDomQTHs] of boolean;
//  RemainingMultListPointer = ^RemainingMultList;

  ColorRecord = record
    AlarmWindowBackground: tr4wColors;
    AlarmWindowColor: tr4wColors;
    AltCallWindowBackground: tr4wColors; {KK1L: 6.73}
    AltCallWindowColor: tr4wColors; {KK1L: 6.73}

    AutoSendArrowWindowBackground: tr4wColors;
    AutoSendArrowWindowColor: tr4wColors;

    BandMapWindowBackground: tr4wColors;
    BandMapWindowColor: tr4wColors;

    BandModeWindowBackground: tr4wColors;
    BandModeWindowColor: tr4wColors;
    BeamHeadingWindowBackground: tr4wColors;
    BeamHeadingWindowColor: tr4wColors;
    BigWindowBackground: tr4wColors;
    BigWindowColor: tr4wColors;

    CallWindowBackground: tr4wColors;
    CallWindowColor: tr4wColors;
    ClockWindowBackground: tr4wColors;
    ClockWindowColor: tr4wColors;
    CodeSpeedWindowBackground: tr4wColors;
    CodeSpeedWindowColor: tr4wColors;
    ContestTitleWindowBackground: tr4wColors;
    ContestTitleWindowColor: tr4wColors;
    CountryNameWindowBackground: tr4wColors;
    CountryNameWindowColor: tr4wColors;

    DateWindowBackground: tr4wColors;
    DateWindowColor: tr4wColors;
    DupeInfoWindowBackground: tr4wColors;
    DupeInfoWindowColor: tr4wColors;
    DupeSheetWindowBackground: tr4wColors;
    DupeSheetWindowColor: tr4wColors;

    EditableLogWindowBackground: tr4wColors;
    EditableLogWindowColor: tr4wColors;
    ExchangeWindowBackground: tr4wColors;
    ExchangeWindowColor: tr4wColors;
    ExchangeSAndPWindowBackground: tr4wColors;

    FreeMemoryWindowBackground: tr4wColors;
    FreeMemoryWindowColor: tr4wColors;

    FrequencyOneWindowBackground: tr4wColors;
    FrequencyTwoWindowBackground: tr4wColors; {KK1L: 6.73}

//    FrequencyOneWindowHighlight: tr4wColors; {KK1L: 6.73}
//    FrequencyTwoWindowHighlight: tr4wColors; {KK1L: 6.73}

    FrequencyOneWindowColor: tr4wColors;
    FrequencyTwoWindowColor: tr4wColors; {KK1L: 6.73}

    FunctionKeyWindowBackground: tr4wColors;
    FunctionKeyWindowColor: tr4wColors;

    InsertWindowBackground: tr4wColors;
    InsertWindowColor: tr4wColors;

    MultiplierInformationWindowBackground: tr4wColors;
    MultiplierInformationWindowColor: tr4wColors;

    NamePercentageWindowBackground: tr4wColors;
    NamePercentageWindowColor: tr4wColors;
    NameSentWindowBackground: tr4wColors;
    NameSentWindowColor: tr4wColors;

    PossibleCallWindowBackground: tr4wColors;
    PossibleCallWindowColor: tr4wColors;
    PossibleCallWindowDupeBackground: tr4wColors;
    PossibleCallWindowDupeColor: tr4wColors;

    QSOInformationWindowBackground: tr4wColors;
    QSOInformationWindowColor: tr4wColors;

    QSONumberWindowBackground: tr4wColors;
    QSONumberWindowColor: tr4wColors;

    QTCNumberWindowBackground: tr4wColors;
    QTCNumberWindowColor: tr4wColors;
    QuickCommandWindowBackground: tr4wColors;
    QuickCommandWindowColor: tr4wColors;

    RadioOneWindowBackground: tr4wColors; {KK1L: 6.73 Changed from RadioWindowBackground}
    RadioOneWindowColor: tr4wColors; {KK1L: 6.73 Changed from RadioWindowColor}
    RadioTwoWindowBackground: tr4wColors; {KK1L: 6.73}
    RadioTwoWindowColor: tr4wColors; {KK1L: 6.73}

    RateWindowBackground: tr4wColors;
    RateWindowColor: tr4wColors;

    RemainingMultsWindowSubdue: tr4wColors;
    RemainingMultsWindowBackground: tr4wColors;
    RemainingMultsWindowColor: tr4wColors;
    TotalScoreWindowBackground: tr4wColors;
    TotalScoreWindowColor: tr4wColors;
    TotalWindowBackground: tr4wColors;
    TotalWindowColor: tr4wColors;

    UserInfoWindowColor: tr4wColors;
    UserInfoWindowBackground: tr4wColors;

    WholeScreenColor: tr4wColors;
    WholeScreenBackground: tr4wColors;
  end;

  ReminderRecord = record
    Time: integer;
    DateString: string[10];
    DayString: string[10];
    RemMessage: Str80;
    Alarm: boolean;
  end;

  ReminderArray = array[0..MaximumReminderRecords - 1] of ReminderRecord;
  ReminderArrayPointer = ^ReminderArray;

  RateRecord = record
    TotalQSOs: integer {Byte};
    TotalPoints: integer {Byte};
    BandQSOs: RateBandArrayType;
  end;

  StringPointer = ^string;

  InitialExchangeCursorPosType = (AtEnd, AtStart);

  CallWindowPositionType = (NormalCallWindowPosition, UpOneCallWindowPosition);

const

(* ZoneMultTypeSA IS GONE -- M10 S2, 2026-10-14, with ZONE MULTIPLIER
    (uCFG.RETIRED_COMMANDS, NY4I's Q4). Nothing else read it. *)


  // RotatorTypeSA moved with its type -- see uRotatorRegistry.
  (* CallWindowPositionTypeSA IS GONE -- 2026-09-14. It spelled the values of
    CALL WINDOW POSITION for the config parser, and that command is WITHDRAWN:
    it is a name in uCFG.RETIRED_COMMANDS, accepted so an old file does not
    error and applied to nothing. Nothing else ever read the table. *)
  IECursorPosTypeStringArray            : array[InitialExchangeCursorPosType] of string = ('AT END', 'AT START');


  (* InitialExchangeTypeStringArray IS GONE -- M10 S2, 2026-10-14, with
    INITIAL EXCHANGE (uCFG.RETIRED_COMMANDS, NY4I's Q4). Nothing else read
    it. *)
var

  //  BMDrawCounter                    : integer;

  ActiveBackground                      : Byte;
  ActiveBand                            : BandType {= Band160};
  ActiveColor                           : Byte;
  (* ActiveExchange MOVED -- M10 S9f, 2026-10-14, the last of the six kind
    globals. It is uContestSession.ContestSession.Exchange, written only by
    FCONTEST's set-up path. *)
  (* ActiveInitialExchange MOVED -- M10 S9a, 2026-10-14. It is
    uContestSession.ContestSession.InitialExchange, written only by FCONTEST's
    set-up path; see that unit's header for why it is the SESSION's value and
    not the contest class's trait. *)
  ActiveMode                            : ModeType = Digital;

  //  ActiveModemPort: PortType;
  (* ActiveQSOPointMethod DELETED -- M10 S4, 2026-10-14, with QSOPointMethodType.
    It was written once, by FCONTEST.ApplyContestTraits, and read nowhere once
    LOGSTUFF's scoring case went at S3: every contest's class scores itself. *)
  (* ActiveRotatorPort DELETED 2026-09-13 -- it was a PortType ordinal whose
    only reader was the rotator library's legacy seed, and a rotator's port is
    an OS device name now: Settings.Rotator.Port. *)
  (* ActiveRotatorType MOVED to Settings.Rotator.RotatorType, as a TOKEN.
    Its only live reader was uRotatorControl's legacy seed, which wanted a
    string id anyway -- the other four references in this tree are all inside
    comments describing the code the factory replaced. *)
  //  ActiveRTTYPort                        : PortType;
  ActiveWindow                          : WindowType;
  (* ActiveZoneMult MOVED -- M10 S9c, 2026-10-14, to
    uContestSession.ContestSession.ZoneMult -- and is GONE since M11 S5
    part 2: the contest states its zone multiplier and whether it has one
    (TContestBase.ZoneMultiplierCount, HasZoneMultiplier). *)
  AlarmSet                              : boolean;
  AlarmMinute                           : integer;
  AlarmHour                             : integer;
  (* The character count moved to the settings model.

    AutoSendEnable STAYS A GLOBAL, and that is the point rather than an
    oversight: it is LIVE STATE, not a setting. The operator toggles it from
    the keyboard, and it is re-derived from the count whenever the count
    changes -- see uSettingsEffects. *)
  AutoSendEnable                        : boolean;
  (* AskForFrequencies and AutoTimeIncrementQSOs are gone (2026-09-12) --
    Settings.Operating owns both. *)
  AutoTimeQSOCount                      : Byte;

  BandMapBand                           : BandType {= Band160};
  BandMapMode                           : ModeType {= CW};
  BandMapBlinkingCall                   : CallString;
  BandMapCursorFrequency                : LONGINT;
  BandMapModeCutoffFrequency            : array[Band160..Band2] of LONGINT =
    (
    1840000,
    3700000,
    7100000,
    14100000,
    21150000,
    28300000,
    10150000,
    18110000,
    24930000,
    50100000,
    144200000
    );

  BandMapDecayValue                     : integer = 60; {KK1L: 6.65}
  BandMapDecayMultiplier                : integer = 1; {KK1L: 6.65}
  BandMapEntryInCallWindow              : boolean;
  // '2' since 2026-08-25: TSpotRecord.FSysTime became a TDateTime, which
  // changed SizeOf(TSpotRecord).  LoadBandMap rejects a file whose first byte
  // does not match, so an older band map is IGNORED rather than read as
  // garbage -- which is exactly what the version byte is for.
  BandMapFileVersion                    : AnsiChar = '2';
  {KK1L: 6.65 Expanded array to cover all cases to keep BM from going whacko when tuning out of band}
  BandMapWindowRY                       : integer;
  BandSave                              : BandType;

//  BandMemory                  : array[RadioType] of BandType;

  CalledFromCQMode                      : boolean = True; {KK1L: 6.73}
  CallLastTimeIWasHere                  : CallString; {KK1L: 6.73 Used in LOGSUBS2 to trigger band map info update}
  CallWindowPosition                    : CallWindowPositionType {= NormalCallWindowPosition};

  CommandUseInactiveRadio               : boolean; {KK1L: 6.73}
  (* ContactsPerPage is gone (2026-09-12) --
    Settings.Contest.ContactsPerPage. *)
  ContinentString                       : Str20;
  //  tr4w_contest                          : string;

  (* Settings.Contest.Name and Settings.Contest.Title DELETED 2026-09-13 -- a Str80 and a
    ShortString, two of the last CFGCA addressed.  They are
    Settings.Contest.Name and .Title now, both plain strings. *)
  ContinentQSOCount                     : array[BandType, ContinentType] of Word;
  ControlBMemory                        : CallString;
  //   CQMenu                          : Str80;
  (* CustomInitialExchangeString is gone (2026-09-12) --
    Settings.Contest.CustomInitialExchangeString. {KK1L: 6.67} *)
  (* CustomUserString is gone (2026-09-12) --
    Settings.Operating.CustomUserString. {KK1L: 6.68} *)
  CWEnabled                             : boolean  = True;
 // CWByCAT                               : boolean  = False;   // ny4i 4.44.5


  DisplayBandMapEnable                  : boolean = True; {KK1L: 6.73}
  DisplayedCodeSpeed                    : Byte;

//  DVPEnabled                            : boolean = True;
  (* DXMultLimit (KK1L 6.65) stood here until #88 round 3 (2026-10-26):
    written by the NEQP and 7QP arms, read by nothing, in D7 or here. *)

//  EditableLogDisplayed                  : boolean;
  EscapeFromEditBandMap                 : boolean;
  NeedToSynchBandMap                    : boolean = True; {KK1L: 6.69}
  //   EightBitRTTYPort                : boolean;
     //   ExchangeFunctionKeyMenu         : Str80;
  ExchangeTemplateList                  : array[0..MaxExchangeTemplateEntries - 1] of StringPointer;
  ExchangeWindowCursorPosition          : Byte;

  //   FirstDisplayableBandMapFrequency: LONGINT; {KK1L: 6.64}
  FirstDisplayedBandMapColumn           : integer; {KK1L: 6.64 allows tracking of bandmap display overflow}
  //  FirstDisplayedBandMapFrequency   : LONGINT; {KK1L: 6.64}

    {KK1L: 6.65 Made FoundCursor global. DisplayBandMap will set false if not within guardband}
  FoundCursor                           : boolean;

  FrequencyDisplayed                    : boolean;

  tFrequencyMemory                      : integer;

  FreqMemory                            : TFreqMemoryType;

  (* DefaultFreqMemory MOVED to uBandFrequency (2026-11-24): the ADIF
    writer reads the same table. *)

  (* FrequencyMemoryEnable is gone (2026-09-12) --
    Settings.Operating.FrequencyMemoryEnable. *)
  (* FreqPollRate is gone (2026-09-12) -- it became
    Settings.Operating.FrequencyPollRate, and is now per radio,
    TRadioDefinition.FrequencyPollRate (issue 235 step 3). {KK1L: 6.71a} *)
  GridSquareListShown                   : boolean;


  InactiveSwapRadio                     : boolean;  // n4af 4.41.3
  (* tHandLogMode and IncrementTimeEnable are gone (2026-09-12) --
    Settings.Operating owns both. *)
  InEditBandMap                         : boolean; {KK1L 6.65}
  InitialExchangeCursorPos              : InitialExchangeCursorPosType { = AtEnd};

  JustLoadingBandMapWithNoRadio         : boolean; {KK1L: 6.68}

  K1EAMultiInfo                         : array[Band160..Band10] of K1EAMultiInfoRecord;

  K5KA                                  : K5KAObject {= (AltDString: ''; State: KAIdle)};
//  K5KAAltDString                        : Str20;

  LastCQFrequency                       : LONGINT;
  LastSPFrequency                       : LONGINT;

  LastCQMode                            : ModeType {= CW};
  LastSPMode                            : ModeType {= CW};
  //  LastDisplayableBandMapFrequency  : LONGINT; {KK1L: 6.64}
  LastDisplayedBand                     : BandType = NoBand;
  //  LastDisplayedBandMapFrequency    : LONGINT; {KK1L: 6.64}
    //  LastDisplayedDate                     : Str20;
  LastDisplayedFMMode                   : boolean;
//  LastDisplayedFreq           : array[RadioType] of LONGINT; {KK1L: 6.73}
  LastDisplayedMode                     : ModeType {= NoMode};
  //  LastDisplayedTime                     : Str20;
  //  LastDisplayedHour                     : Str20;
  LastEditedBandMapEntry                : integer;
  LastFullTimeString                    : Str20;
  LastSecond100                         : Word {= 0}; {KK1L: 6.71a Will store the hundredths of seconds since UpdateTimeAndRateDisplays }
  {           was called. Used to support wicked fast radio checking               }
  LastHeadingShown                      : integer;
//  LastQTCTimeSent                  : Str20;
//  LogConfigFileName           : string {Str80};
//  LogFileName                           : string {40};

//  LogRestartFileName          : string;
  (* LogSubTitle is gone (2026-09-12) --
    Settings.Operating.LogSubTitle. {KK1L: 6.68} *)
  //  LogTempFileName                       : string {Str40};

  MaximumDisplayableRemainingMults      : Byte;
  MaxNumberOfZones                      : integer;
  MinutesSinceLastBMUpdate              : integer; {KK1L: 6.65}

  //  ModeMemory                        : array[RadioType] of ModeType;
  //  MonoColors                        : ColorRecord;
  //  MouseEnable                       : boolean;
  MultiInfoMessage                      : Str20;
//  MultiStatus                           : array[BandType, ModeType] of MultiMessage;

  MultiplierItemWidth                   : integer = 40; // 4.91.4
  MyContinent                           : ContinentType {= UnknownContinent};
  MyContinentIsSet                      : boolean;

//  MyZoneCustom                          : ZoneMultiplierString;

  //MyCounty                              : Str20 = '';

  NoMultMarineMobile                    : boolean; {KK1L: 6.68 Added for WRTC 2002 as flag to not count /MM or /AM as mults or countries}
  NumberBandMapEntries                  : integer; {KK1L: 6.64 needed a global version of NumberVisibleBMEntries}

  NumberBandQSOsThisMinute              : RateBandArrayType;

  NumberContactsThisMinute              : integer;
  NumberExchangeTemplates               : SHORTINT;
  NumberQSOPointsThisMinute             : integer;

  NextQTCToBeAdded                      : integer;
//  NextQTCToBeSent                  : integer;
  NumberQTCBooksSent                    : integer;
  NumberQTCStations                     : integer;

  NumberReminderRecords                 : Byte;
  NumberTotalScoreMessages              : Byte;

  OkayToPutUpBandMapCall                : boolean = True;
  OnDeckCall                            : CallString;
  OpMode                                : OpModeType;
  OpMode2                               : OpModeType;

  PacketAddLF                           : boolean;
  PacketMessMode                        : boolean;
  PacketReturnCount                     : integer = 2;
  PacketReturnPerMinute                 : integer;
  PacketSpotComment                     : Str20; {KK1L: 6.68 Need to change when added to LOGCFG.DAT read.}
//  PendingQTCArray                  : PendingQTCArrayPtr;
  //  PrefixInfoFileName               : String='';


  QTCDataArray                          : QTCDataArrayType;  (* per-station QTC counts; rows below NumberQTCStations are live *)

  RadioOnTheMove                        : array[RadioType] of boolean; {KK1L: 6.73 slowly changing over to arrayed radio varibles}
  RadioMovingInBandMode                 : array[RadioType] of boolean; {KK1L: 6.73}

//  RadioOneName                : string[10] = 'Rig 1';
//  RadioTwoName                : string[10] = 'Rig 2';

  Rate                                  : integer;
  RateMinuteArray                       : array[1..60] of RateRecord;
  //   ReminderPostedCount             : integer;
  Reminders                             : ReminderArrayPointer;

 S2SW                                   : boolean = False;


  SCPDupeBackground                     : tr4wColors = trCyan;
  SCPDupeColor                          : tr4wColors = trRed;

  ScreenHeight                          : integer;
  SearchAndPounceMode                   : boolean;
  SelectedColors                        : ColorRecord;
  SendAltDSpotsToPacket                 : boolean;
  SCount                                : integer = 0;
  SpecialCommand                        : SpecialCommandType {= NoSpecialCommand};
  SplitFreq                             : LONGINT;
  Spotcnt                               : integer = 0;
//  SpeedMemory                 : array[RadioType] of integer; {KK1L: 6.73}
  SpeedString                           : Str10; {KK1L: 6.73}


  StartingFrequencies                   : array[BandType] of LONGINT =
    (
    1800000,
    3500000,
    7000000,
    14000000,
    21000000,
    28000000,

    10000000,
    18000000,
    24000000,
    50000000,
    144000000,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
    );

  //  StoppingFrequencies                   : array[BandType] of LONGINT;
  //  SuperDupeSheet                        : boolean;
  SuperDupeSheetWindowRY                : integer;

  TenMinuteTime                         : TenMinuteTimeRecord = (Band: NoBand; Mode: NoMode);
  TimeSpentByBand                       : array[BandType] of integer;

  tThisHourBandChanges                  : integer;
  tThisHourPreviousBand                 : BandType {= NoBand};
  TotalThisHour                         : integer;
  TotalLastSixty                        : integer;

  TotalScoreMessages                    : array[0..10] of TotalScoreMessageRecord;
  //  TRFree                                : boolean;
  TwoRadioState                         : TwoRadioStates {= TwoRadiosDisabled};
  (* TuneDupeCheckEnable is gone (2026-09-12) --
    Settings.Operating.TuneAltDEnable. {KK1L: 6.73} *)


  //   VGADisplayEnable                : boolean;
  VisibleDupeSheetChanged               : boolean = True;
  //   VisibleDupesheetEnable          : boolean;
  VisibleDupeSheetRemoved               : boolean;

  (* WakeUpTimeOut is gone (2026-09-12) --
    Settings.Operating.WakeUpTimeOut. *)
  WakeUpCount                           : Byte;
//  WideFreqDisplay                  : boolean; {KK1L: 6.73}

  DisplayedFreq                         : Str10; {wli}

  (* TourDuration is gone (2026-09-12) --
    Settings.Contest.MinitourDuration. *)
  //   tUpdateWindow                   : boolean;

(* "DE <callsign>", DERIVED RATHER THAN CACHED.

  This was a Str160 global with exactly ONE writer -- the MY CALL
  hook in the config array -- and six readers, all of them CW sends.
  A second copy of a value that is already stored is a copy that can
  be stale, and this one could be: the hook fired only when
  CheckCommand applied the row, so a callsign arriving any other way
  left every one of those six sends keying the PREVIOUS call.

  Computing it on demand removes the question. It is a string
  concatenation on a path that is about to key CW for seconds. *)
function DEPlusMyCall: Str160;

procedure ActivateExchangeWindow;

procedure AddBandMapModeCutoffFrequency(Freq: LONGINT);



procedure AddBandMapPlaceHolder; {KK1L: 6.65}

//procedure AddQSOToPendingQTCList(Time: integer; Call: CallString; QSONumber: integer);

// THE BAND MAP IS ON WHEN ITS WINDOW IS OPEN.  Was a boolean global, and it
// was also the storage of the setting BAND MAP ENABLE -- two jobs, one
// variable.  WM_DESTROY set it False, so CLOSING THE WINDOW TURNED THE SETTING
// OFF and the next settings save persisted that.  NY4I's store held
// "BAND MAP ENABLE" : "FALSE" on 2026-08-22 and the band map was dead on every
// start, with spots arriving (FCount=49) and every one refused at the gate.
//
// The 4.01 manual says the setting "determines whether the bandmap is
// displayed", and warns you must restart "for it to be in the correct video
// mode to display the bandmap" -- a DOS artifact with no meaning here.  So the
// setting and the window were always the same fact, and this is the one that
// cannot go stale.  The command is retired to csRem in uCFG.pas (2026-08-22),
// following the CUSTOM CARET precedent.
function BandMapEnable: boolean;


procedure ClearAutoSendDisplay;
procedure DecrementQTCCount(Call: CallString; Count: integer);
procedure DisplayAutoSendCharacterCount;

procedure DisplayBandMap;
procedure DisplayLocalTime(Country: Word);
//procedure DisplayQuickMemoryMode;

// The frequency a band change to `Band` would actually tune: the last one used
// there, or the built-in default for a band not yet visited.  Exported because
// BandChange needs it to ask the radio whether it can transmit on that band --
// see LOGSTUFF.RadioCanWorkBand.
function EffectiveBandFreq(Band: BandType; Mode: ModeType): longint;

procedure DisplayBandMode(Band: BandType; Mode: ModeType; UpdateRadio: boolean);
procedure DisplayBeamHeading(Call: CallString; Grid: GridString);
procedure DispalyGrid(Grid: GridString);

procedure DisplayCodeSpeed {(WPM: integer;
SendingEnabled: boolean;
DVPEnabled: boolean;
Mode: ModeType)};

procedure DisplayContestTitle;
procedure DisplayCountryName(Call: CallString);
procedure DisplayQSOsWithThisStation(QSOs: integer);
//procedure DisplayCT1BOHData;
//procedure DisplayEditableLog(EditableLog: LogEntryArray);
//procedure DisplayFreeMemory;
//procedure DisplayFrequency(Freq: LONGINT; Radio: RadioType); {KK1L: 6.73 Added Radio}
procedure DisplayFrequency(RSR: RadioStatusRecord {Freq: LONGINT}; Radio: RadioType);
procedure DisplayInsertMode;
procedure DisplayNamePercentage({TotalNamesSent: integer; QSONumber: integer});
procedure DisplayNextQSONumber {(QSONumber: integer)};
//procedure DisplayPossibleCalls(Call: CallString);
//procedure DisplayPrefixInfo(Prefix: Str20);
procedure DisplayQTCNumber(QTCNumber: integer);
procedure DisplaySpotComment(const Comment: AnsiString);
procedure DisplayRadio(Radio: RadioType);
procedure DisplayRate(Rate: Cardinal);
procedure DisplayQSOsByOpMode;
procedure DisplayHour;

//procedure DisplayRemainingMults({RemainingMults: RemainingMultListPointer;}RemMultDisplay: RemainingMultiplierType);
//procedure DisplayAdditionalRemainingMults;
procedure DisplayTotalScore {(Score: LONGINT)};
procedure DisplayUserInfo(Call: CallString);

{KK1L: 6.64 Created procedure because I needed to get this info more than once}
procedure GetBandMapBandModeFromFrequency(Frequency: LONGINT;
  var Band: BandType;
  var Mode: ModeType);

(* THE ONE WAY BandMapBand AND BandMapMode CHANGE, so the log says who moved
  them and from what. aWho names the caller. Debug, and only on a change: the
  polling caller runs several times a second. *)
procedure SetBandMapBandMode(aBand: BandType; aMode: ModeType;
                             const aWho: string);

procedure IncrementTime(Count: integer);
procedure tCalculateRate();
procedure LoadBandMap;
procedure LookForOnDeckCall(var ExchangeString: OpenString {Str80});
(* THE THREE NEXT-ENTRY COMMANDS (issue 406): NEXTBANDMAP, _ACTIVE and
  _INACTIVE. See StepBandMap in the implementation. *)
procedure NextBandMapEntry ;
procedure NextBandMapEntryActive;
procedure NextBandMapEntryInactive;
(* The operator tuned this spot by hand: the next step starts after it (issue 494). *)
procedure NoteBandMapTune(const aSpot: TSpotRecord; const aRadio: RadioType;
                          const aInactiveRadio: boolean);
procedure BMFirst;


//function PopNextQTCToBeSent(var FullString: string; tQTCNR: integer): Str80;

//procedure PutUpCQMenu;
//procedure PutUpExchangeWindow;

procedure SetTextInQuickCommandWindow(Text: string);
procedure ClearQuickDisplayText;
procedure QuickDisplay(Prompt: string);

procedure QuickDisplayError(Prompt: string);
(* Prompt is no longer true: cleared if it is still the notice showing. *)
procedure QuickDisplayWithdraw(const Prompt: string);

function QuickEditInteger(Prompt: string; MaxInputLength: integer): LONGINT;
(* Kilohertz typed without the megahertz (25 or 025 for 14025), completed for
  aBand. Anything else is returned as it is. *)
function CompleteTypedFrequency(aFreq: LONGINT; aBand: BandType): LONGINT;
function QuickEditFreq(Prompt: string; MaxInputLength: integer): LONGINT;
function QuickEditReal(Prompt: string; MaxInputLength: integer): REAL;
function QuickEditResponse(Prompt: string; MaxInputLength: Byte): ShortString;

//procedure RemoveAndRestorePreviousWindow;
//procedure RemoveWindow(WindowName: WindowType);
//procedure ResetBandMapTimes; {KK1L: 6.70}
//procedure ResetBandMapDupes;
procedure ResetSavedWindowListAndPutUpCallWindow;
//procedure RestorePreviousWindow;

//procedure SaveActiveWindow;
procedure SaveBandMap;
procedure SetColor(Color: integer);
//procedure SaveAndSetActiveWindow(WindowName: WindowType);
//procedure SaveSetAndClearActiveWindow(WindowName: WindowType);
//procedure SetWindow(WindowName: WindowType);
//procedure SetActiveWindow(WindowName: WindowType); { Does not clear window }
{wli}

//function TotalNumberQTCsProcessed: integer;
var
  TotalNumberQTCsProcessed              : integer;
//function TotalPendingQTCs: integer;

procedure UpdateBlinkingBandMapCall;

procedure UpdateK1EAStationInfo(Field: K1EAStationInfoFieldType;
  StationIDChar: AnsiChar;
  MessageString: ShortString {Str20});

procedure UpdateTenMinuteDate(Band: BandType; Mode: ModeType);

procedure UpdateTimeAndRateDisplays(ShowTime: boolean; DoRadios: boolean);
procedure WindInit;

procedure DispalayLogGridLines;
procedure DispalayB4(nCmdShow: integer);
procedure DispalayDupe;
procedure DispalayNewMult(nCmndShow: integer);
procedure tDisplayAutoCQStatus;

procedure tDispalyPaddleAndFootSwitchStatus;
procedure tDisplayCQTotal;
procedure tDispalyOnAirTime;
procedure tDispalyMyComputerID;
procedure tDispalyTimeFromLastQSO;
function CQLabel(Callsign: CallString): boolean;
procedure tSetStartStopBandMode;
procedure DisplayCountryInformation(FileName: Str80; Call: CallString);
(* THE MINITOUR ROW (issue 484). DisplayTourDuration draws the current minute
  on the bar and readout and touches nothing else, so a setting change can call
  it. ShowTourDuration is the minute tick's: the same drawing, and at a tour's
  first minute the dupe (and mult) sheet clear, as D7 did. *)
procedure DisplayTourDuration;
procedure ShowTourDuration;
procedure DisplayAutoQSLInterval;

// Put a changed set of element colours on screen NOW.  See the implementation
// for why an InvalidateRect alone is not enough.
procedure RefreshMainWindowColors;
procedure UpadateMainWindow;
procedure UpadateAutoSend;
//function GetInitialExchangeFromString(CMD: pShortString): InitialExchangeType;
//procedure write_in_BM(s1, s2: string);

implementation

uses
   uRoverState,        // RovingCall -- DEPlusMyCall while roving (issues 133, 87)
   uQTCSeries,         (* QTCQuotaKey -- DecrementQTCCount's key *)
   uSettingsModel,     // Settings.BandMap -- the eight display filters
   uWindowTable,   { tr4w_WindowsArray, tWindowsExist -- moved out of VC/TF }
  uMainForm,   { the call field, named -- wh[] round 3 }
  uFunctionKeysForm,   (* TR4WFunctionKeysForm -- its keys' colors, issue 408 *)
   uMainLayout,        // StretchX -- the auto-send arrow follows the stretched call field
  //  OZCHR,
//  uStack,
  uNet,
  uStations,
  uSpots,
  uRemMults,
 // uReminder,
  uFunctionKeys,
  LogPack,
  uTelnet,
  uBandmap,
  MainUnit, uAppLogger,
  LogEdit,
  uTotal,
  LogCW,
  LogStuff,
  PostUnit,
  LogDupe,
  uBandMapView,
  uBandMapOrder,  // NextStepRow, TBandMapStepAnchor (issue 406)
  (* ContestIdentity -- what call entry shows, asked of the contest (M9b). *)
  uContestRegistry,
  (* TScoreParts and SScorePartHint -- the score's hint (issue 86). *)
  uContestBase,
  uAppStrings,
  (* mtCodeSpeedDisplay -- the readout a worker thread asks for (issue #108). *)
  uMainThreadWork,
  (* RefreshToggleKeyerMenuCaption -- Alt-K says what it toggles (issue 23). *)
  uMenu,
  (* ClockMinuteKey, ClockChangesSince -- the tick's minute and hour work (issue 413). *)
  uClockChange,
  (* NoteKeyingMayHaveChanged -- a mode change re-asks the CW method cell. *)
  uKeyerState,
  (* MinitourPosition, MinitourStarts -- the minitour row's rule (issue 484). *)
  uMinitour;

var
  (* The minute the last UpdateTimeAndRateDisplays call saw; NO_CLOCK_MINUTE
    before the first, so starting the program is not a change (issue 413). *)
  LastClockMinuteKey: Int64 = NO_CLOCK_MINUTE;


function DEPlusMyCall: Str160;
begin
   (* Encoded once, at the assignment to the ShortString result. *)
   (* The call on the air: NY4I/KOH while roving (issues 133 and 87). *)
   Result := UTF8Encode('DE ' + RovingCall(Settings.My.Call));
end;


type
  SavedWindow = record
    CursorX: integer;
    CursorY: integer;
    UpperLeftCorner: Word;
    LowerRightCorner: Word;
    Color: integer;
    Background: integer;
    SavedActiveWindow: WindowType;
  end;

var
  //Band                                  : BandType;
 // Continent                             : ContinentType;

  //DupeSheetWindowX                      : integer;
  //DupeSheetWindowY                      : integer;

  NumberMinutesProgramRunning           : integer;

//  Radio1InquireCount               : integer;
//  Radio2InquireCount               : integer;

//  Radio1PollCount                  : integer;
//  Radio2PollCount                  : integer;

  //SavedWindowList                       : array[0..12] of SavedWindow;

  StartBand, StopBand                   : BandType;
  StartMode, StopMode                   : ModeType;

(* AN ON-DECK CALL IS A WORD STARTING WITH '/' THAT IS NOT ALL DIGITS. A call
  always has a letter, so '/549' is no call: it is POTA's report received
  (NY4I, 2026-12-22: "the idea of the exchange being numbers is ok. That also
  allows on-deck calls to work for POTA too"). Until then every '/' word was
  taken as the on-deck call, '/549' included, and removed from the exchange
  before any contest read it. *)
function IsOnDeckCallWord(const aWord: ShortString): boolean;
var
  i: integer;
begin
  Result := False;
  if (Length(aWord) < 2) or (aWord[1] <> '/') then
     begin
     Exit;
     end;
  for i := 2 to Length(aWord) do
     begin
     if (aWord[i] < '0') or (aWord[i] > '9') then
        begin
        Result := True;
        Exit;
        end;
     end;
end;

procedure LookForOnDeckCall(var ExchangeString: OpenString {Str80});

var
  TempString, WordString                : Str40;

begin
  OnDeckCall := '';

  if pos(' /', ExchangeString) > 0 then
     begin
     TempString := '';

     while length(ExchangeString) > 0 do
        begin
        WordString := RemoveFirstString(ExchangeString);

        if not IsOnDeckCallWord(WordString) then
           begin
           TempString := TempString + WordString + ' '
           end
        else
           begin
           OnDeckCall := WordString;
           Delete(OnDeckCall, 1, 1);
           end;
        end;

     ExchangeString := TempString;
     Exit;
     end;

  { Added in 6.61 }

  if IsOnDeckCallWord(ShortString(GetFirstString(string(ExchangeString)))) then
     begin
     OnDeckCall := RemoveFirstString(ExchangeString);
     Delete(OnDeckCall, 1, 1);
     end;
end;

procedure DisplayFrequency(RSR: RadioStatusRecord {Freq: LONGINT}; Radio: RadioType); {KK1L: 6.73 Added Radio switch}

var
  TempFreq                              : REAL;
  TempString                            : string[40];
  ch                                    : AnsiChar;

begin
  ch := '.';
//  if (RSR.Freq = LastDisplayedFreq[RadioOne]) and (Radio = RadioOne) then    Exit; {KK1L: 6.73 Added Radio}
//  if (RSR.Freq = LastDisplayedFreq[RadioTwo]) and (Radio = RadioTwo) then    Exit; {KK1L: 6.73}

//  LastDisplayedFreq[Radio] := RSR.Freq;

  case Radio of {KK1L: 6.73}
    RadioOne:
      begin

        {            IF ActiveRadio = RadioOne THEN
                        SetColor (SelectedColors.FrequencyOneWindowHighlight)
                    ELSE
                        SetColor (SelectedColors.FrequencyOneWindowColor);
        }
      end;

    RadioTwo:
      begin

        {            IF ActiveRadio = RadioTwo THEN
                        SetColor (SelectedColors.FrequencyTwoWindowHighlight)
                    ELSE
                        SetColor (SelectedColors.FrequencyTwoWindowColor);
        }
      end;
  end;

  TempString := IntToStr(RSR.VFO[VFOA].Frequency);
  Insert(ch, TempString, length(TempString) - 2);
  //   RIF.R1VFOA . Caption := TempString + ' kHz';

  TempString := IntToStr(RSR.VFO[VFOB].Frequency);
  Insert(ch, TempString, length(TempString) - 2);
  //   RIF.R1VFOB . Caption := TempString + ' kHz';

  if RSR.Freq <> 0 then
     begin
     TempFreq := RSR.Freq div 100;
     RSR.Freq := Trunc(TempFreq);
     TempString := '.';
     DisplayedFreq := IntToStr(RSR.Freq);
     Insert(TempString, DisplayedFreq, length(DisplayedFreq) - 0);
       //   t.label10 . Caption := DisplayedFreq; // + ' kHz';
 //    length(IntToStr(RSR.Freq));
     FrequencyDisplayed := True;
     end
  else
    if FrequencyDisplayed then
       begin
       FrequencyDisplayed := False;
       end;

end;

procedure DispalyGrid(Grid: GridString);
begin
  Grid[5] := #0;
  // Grid is a GridString -- a ShortString -- so PAnsiChar(@Grid[1]) read past
  // its length into whatever followed.  See the radio-name fix (56a8ae97).
  TR4WMainForm.pnlLocator.Caption := string(Grid);
//windows.CopyMemory(@TempBuffer1,
{  asm
  mov eax,Grid
  mov dword ptr TempBuffer1,eax
  end;
  TempBuffer1[4] := #0;
  Windows.SetWindowTextA(LocatorWindowHandle, @TempBuffer1);
}
end;

procedure DisplayBeamHeading(Call: CallString; Grid: GridString);

var
  Heading, Distance{, Country}            : integer;
  HeadingString, DistanceString         : Str20;
  HisGrid                               : GridString;
  CountryID                             : DXMultiplierString; //string[CallstringLength] {20};
  Lat, Lon                              : REAL;
  TempString                            : Str40;

begin
  if Settings.My.ResolvedGrid <> '' then
     begin

     if Grid <> '' then
        begin
        HisGrid := Grid
        end
     else
        begin
        HisGrid := ctyGetGrid(Call, CountryID);
        end;

     if HisGrid = '' then Exit;

     if tBeamHeadingPrevState = HisGrid then Exit;
     tBeamHeadingPrevState := HisGrid;

     DispalyGrid(HisGrid);
     if Call = Settings.My.Call then
        begin
        GetLatLon(Settings.My.ResolvedGrid, Lat, Lon)
        end
     else
        begin
        GetLatLon(ctyGetGrid(Call, CountryID), Lat, Lon);
        end;

       //       SaveSetAndClearActiveWindow (BeamHeadingWindow);

     if HisGrid <> '' then
        begin
        Heading := round(GetBeamHeading(Settings.My.ResolvedGrid, HisGrid));

        LastHeadingShown := Heading;

        Str(Heading, HeadingString);

        FillChar(TempString, SizeOf(TempString), 0);
        TempString := CountryID + '   ' + HeadingString + '';

        if Settings.Log.DistanceMode <> NoDistanceDisplay then
           begin
           Distance := GetDisplayDistanceBetweenGrids(Settings.My.ResolvedGrid, HisGrid);

           if Settings.Log.DistanceMode = DistanceMiles then
              begin
              Distance := round(Distance / 1.609344);
              Str(Distance, DistanceString);
              DistanceString := DistanceString + 'm';
              end
           else
              begin
              Str(Distance, DistanceString);
              DistanceString := DistanceString + 'km';
              end;

           TempString := TempString + '   ' + DistanceString;
           end;

        TempString := TempString + '   ' + GetSunriseSunsetString(Lat, Lon);
        end
     else
        begin
        TempString := TC_UNKNOWNCOUNTRY;
        end;

       //        WHILE Length (TempString) < (BeamHeadingWindowRX - BeamHeadingWindowLX) DO
       //            TempString := ' ' + TempString;

     // TempString is a Str40 local; same ShortString hazard.
     TR4WMainForm.pnlBeamHeading.Caption := string(TempString);
       //        Showmessage (TempString);
       //        RestorePreviousWindow;
     end;
end;

procedure SetColor(Color: integer);

begin
  //    ActiveColor := Color;
  //    TextColor (Color);
end;



function EffectiveBandFreq(Band: BandType; Mode: ModeType): longint;
begin
  // FreqMemory holds the last-used frequency per band/mode and is 0 until a
  // band has been visited. Fall back to the built-in DefaultFreqMemory so a
  // band change to an un-visited band tunes to that band's default instead of
  // 0 Hz (which the radio rejects). Microwave rows with no default stay 0 and
  // are caught by the freq<=0 guard in SetRadioFreq.
  Result := FreqMemory[Band, Mode];
  if Result = 0 then
     begin
     Result := DefaultFreqMemory[Band, Mode];
     end;
end;

(* THE CODE SPEED CELL IS LIVE ONLY WHERE IT MEANS SOMETHING (NY4I,
  2026-12-14). In CW it shows the speed, in Phone and FM the voice keyer;
  in any other mode (Digital) nothing writes it, so the last CW speed stayed
  and looked live. It keeps that text and is greyed: the speed is parked,
  not gone. Enabled is the control's own disabled look.

  THE PROPERTY, NOT EnableElement: that accessor drops a write made before
  the form has a handle (ElementUsable), and DisplayCodeSpeed runs at
  startup, which would leave a Digital contest opening with a live-looking
  speed. The caption beside it is written the same way. Compared first, so
  a repeat costs a read. Main thread only, as DisplayCodeSpeed. *)
procedure ShowCodeSpeedLive(aMode: ModeType);
var
  live: boolean;
begin
  if TR4WMainForm = nil then
     begin
     Exit;
     end;

  live := aMode in [CW, Phone, FM];
  if TR4WMainForm.pnlCodeSpeed.Enabled <> live then
     begin
     TR4WMainForm.pnlCodeSpeed.Enabled := live;
     end;
end;

procedure DisplayBandMode(Band: BandType; Mode: ModeType; UpdateRadio: boolean);
var
  modeChanged: boolean;
begin

  if (Band = LastDisplayedBand) and
    (Mode = LastDisplayedMode)
    //    and (FMMode = LastDisplayedFMMode)
  then
     begin
     Exit;
     end;

  modeChanged := Mode <> LastDisplayedMode;
  LastDisplayedBand := Band;
  LastDisplayedMode := Mode;

  (* A MODE CHANGE REACHES BOTH KEYING CELLS (NY4I, 2026-12-14). Every
    path that changes the mode -- the mode key, the radio poller's
    RunBandModeDisplay job, a band change, the SO2R swap -- comes through
    here, and not all of them call DisplayCodeSpeed (which would also
    write SpeedMemory). The code speed cell greys outside CW/Phone/FM, and
    the CW method cell (uStateBridge.ApplyKeyer) greys outside CW; its
    doorbell is KeyerState, which only notifies -- display, not keying.
    Every caller passes ActiveMode, so ApplyKeyer reads the same mode. *)
  if modeChanged then
     begin
     ShowCodeSpeedLive(Mode);
     NoteKeyingMayHaveChanged;
     end;
  //  LastDisplayedFMMode := FMMode;

  UpdateTotals2;

  TR4WMainForm.pnlBandMode.Caption := SysUtils.Format(TWO_STRINGS,
                                        [BandStringsArray[Band], ModeStringArray[Mode]]);

  (* ALT-K FOLLOWS THE MODE (issue 23): 'Toggle CW' in CW, 'Toggle Voice
    Keyer' otherwise, because that is what LogCW.ToggleCW flips. *)
  RefreshToggleKeyerMenuCaption(Mode);

  (* THE EXCHANGE ABOUT TO BE SENT follows the mode: its RST does (issue
    355). Mode, not ActiveMode: the globals may not have moved yet. *)
  RefreshSentExchangeFor(Band, Mode);

  if Settings.Mult.ByBand then MultBand := ActiveBand else MultBand := AllBands;
  (* The multiplier sheet's mode key -- LOGDUPE's one statement of it, which
     applies the contest's multiplier mode (issue 122) as SetMultFlags does,
     so the remaining-multipliers display reads the slot the QSOs wrote. *)
  MultMode := MultiplierSheetMode(ActiveMode);

         { Update the band output port for this radio }

  ActiveRadioPtr.BandMemory {BandMemory[ActiveRadio]} := Band; {UA4WLI: 2.26}
  ActiveRadioPtr.ModeMemory {ModeMemory[ActiveRadio]} := Mode; {UA4WLI: 2.26}

  wkSetKeyerOutput(ActiveRadioPtr);

  if ActiveRadio = RadioOne then
     begin
     Radio1.UpdateBandOutputInfo(Band, Mode);
     if UpdateRadio then
        begin
        Radio1.SetRadioFreq(EffectiveBandFreq(Band, Mode), ActiveMode, 'A');
        end;
     end
  else
     begin
     Radio2.UpdateBandOutputInfo(Band, Mode);
     if UpdateRadio then
        begin
        Radio2.SetRadioFreq(EffectiveBandFreq(Band, Mode), ActiveMode, 'A');
        end;
     end;
  UpdateAllStationsList;
  SendStationStatus(sstBandModeFreq);
end;

(* THE TITLE BAR IS A CAPTION PROPERTY. Nothing more than that is needed, and
  anything more than that is a liability.

  This used to format into wsprintfBuffer and hand the bytes to
  SetWindowTextA(tr4whandle, ...) -- a raw Win32 write against a handle cached
  once at startup. That worked only for as long as the handle stayed valid, and
  it stopped the moment the form's window was recreated: the title simply went
  blank, with nothing to say why (NY4I, 2026-09-05).

  A caption assignment cannot fail that way. The LCL owns the window, so it
  reapplies the caption whenever it rebuilds one, and the string never becomes
  a pointer to anything. It also drops the @Settings.Contest.Title[1] ShortString pointer
  this was passing as a format argument. *)
procedure DisplayContestTitle;
begin
  (* CONVERTED EXPLICITLY, and the derivation is worth stating because the
    declaration looks like it needs no conversion at all.

      Controls.TCaption        = TTranslateString
      LCLType.TTranslateString = type String

    So TCaption IS "string" -- but that String is resolved where the LCL is
    COMPILED, and the LCL is not built with UnicodeStrings. It is an
    AnsiString there, while tr4w.inc puts our units on the other side of
    that switch. The compiler names the mismatch exactly: "Implicit string
    type conversion with potential data loss from UnicodeString to
    TTranslateString".

    A real conversion, not a reinterpret -- LCL captions are UTF-8, so
    nothing is lost. Stated once, here, rather than adding another row to a
    narrowing count of 1462 that nobody can audit. *)
  TR4WMainForm.Caption := TCaption(TR4W_CURRENTVERSION + ' - ' + string(Settings.Contest.Title)
                                   {$IF tDebugMode} + ' - DEBUG MODE'{$IFEND});
end;

procedure DisplayCodeSpeed {(WPM: integer; SendingEnabled: boolean; DVPEnabled: boolean; Mode: ModeType)};
var
  captionText                           : AnsiString;
begin
  (* THE MAIN WINDOW MAY NOT EXIST. This is a settings effect now -- Dvk.Enable
    raises the change and uSettingsEffects calls here -- and a setting can be
    applied before any window is created. The same guard, for the same reason,
    as DisplayInsertMode's.

    ActiveRadioPtr IS ASKED SEPARATELY, below, because it is nil at a
    different time: the radios are built after the window.

    MAIN THREAD ONLY (issue #108): it assigns a caption.  A worker thread
    that changed CodeSpeed requests uMainThreadWork's mtCodeSpeedDisplay,
    which runs this. *)
  if TR4WMainForm = nil then
     begin
     Exit;
     end;

  DisplayedCodeSpeed := CodeSpeed;
  ShowCodeSpeedLive(ActiveMode);
  if ActiveMode = CW then
     begin
     // CW-state desync fix: show the ACTUAL transmit gate (CWEnabled), not
     // Config.CWEnable OR CWEnabled.  The OR let a stale Config.CWEnable mask a disabled gate,
     // so the display read "WPM" while Enter sent nothing.  Config.CWEnable and
     // CWEnabled are now kept in step at config load (see ReadInConfigFile), so
     // this matches Config.CWEnable too -- but keying off the gate the sender checks
     // means the UI can never claim CW is on when it will not transmit.
     if CWEnabled then
        begin
        captionText := '%u WPM';
        end
     else
        begin
        captionText := '%u NO CW';
        end;
     TR4WMainForm.pnlCodeSpeed.Caption := SysUtils.Format(captionText, [CodeSpeed]);
     if ActiveRadioPtr <> nil then
        begin
        ActiveRadioPtr.SpeedMemory := CodeSpeed;
        end;
     end;

  if ActiveMode in [Phone, FM] then
     begin
     if Settings.Dvk.Enable then
        begin
        if DVPOn then
           begin
           captionText := 'DVK ON'
           end
        else
           begin
           captionText := 'DVK OFF';
           end;
        end
     else
        begin
        captionText := 'DVK Dis.';
        end;
     TR4WMainForm.pnlCodeSpeed.Caption := captionText;
     end;


    //        RestorePreviousWindow;
  //      end;

  {IF ActiveRadio = RadioOne THEN  }
  {    RadioOneSpeed := WPM        }
  {ELSE                            }
  {    RadioTwoSpeed := WPM;       }

  //  end;

  //end;
  //procedure DisplayFreeMemory;

  //begin
   {    SaveSetAndClearActiveWindow (FreeMemoryWindow);
       Write ('Mem =', MemAvail:7);
       RestorePreviousWindow;
  }
end;


procedure DisplayInsertMode;
var
  s: string;
begin
  (* THE MAIN WINDOW MAY NOT EXIST. This is a settings effect now -- the
    property setter raises the change and uSettingsEffects calls here -- and
    a setting can be applied before any window is created. Ask the thing
    that would fault; the same guard, for the same reason, as
    tDisplayBandMap's. *)
  if TR4WMainForm = nil then
     begin
     Exit;
     end;

  // Chosen here rather than in a lookup table: these are resourcestrings now,
  // and a typed constant would fold whichever English the compiler saw.
  if Settings.CallWindow.InsertMode then
     begin
     s := TC_INSERT;
     end
  else
     begin
     s := TC_OVERRIDE;
     end;
  TR4WMainForm.pnlInsert.Caption := s;
end;

procedure DisplayNamePercentage({TotalNamesSent: integer; QSONumber: integer});

//var
  //Percentage                            : REAL;
  //TNS                                   : integer;
begin
{
  if (TotalContacts > 0) and Settings.SayHi.Enable then
  begin
    TNS := TotalNamesSent ;
    Percentage := TNS / TotalContacts;
    Percentage := Percentage * 100;
      //    SaveSetAndClearActiveWindow(NamePercentageWindow);
      //    SetTR4WWindowText(NameSentWindowHandle, IntToStr(Trunc(Percentage))+' %');
      //    Write(' ', Percentage: 3: 1, '%');
      //    RestorePreviousWindow;
  end;
}
end;

procedure DisplayNextQSONumber;
const
  QSONumberStringArray                  : array[boolean] of string = ('%d', '*%d');
var
  (* AnsiString, because SysUtils.Format's ANSI overload returns one and a
    TCaption is one -- a UnicodeString local would narrow on the assignment
    below, which the build counts. *)
  capt                                  : AnsiString;
begin
  (* A setting's effect calls this (AUTO QSO NUMBER DECREMENT), and a setting can
    change before there is a window -- as DisplayInsertMode. *)
  if TR4WMainForm = nil then
     begin
     Exit;
     end;

  // Issue #954: show the next serial we will actually send (high-water mark of
  // numbers sent + 1), NOT a QSO count.  Count-based display reverted the number
  // whenever a QSO stopped counting (X-QSO, mid-log delete).  NextSerialToSend
  // also returns ServerSerialNumber in networked mode, matching the old value.
  capt := SysUtils.Format(
     AnsiString(QSONumberStringArray[Settings.Operating.AutoQsoNumberDecrement]),
     [NextSerialToSend]);
  if ServerSerialNumber <> 0 then
    if PreviousSerialNumberType = sntReserved then
       begin
       (* APPENDING TO A STRING, which is what the bounded StrPLCopy here was
         imitating. That call had to compute a write offset and a remaining
         length against a 4096-byte global, and its own comment said it was
         "safe by luck rather than by rule". There is no length to get wrong
         now. *)
       capt := capt + 'L';
       end;
  TR4WMainForm.pnlQSONumber.Caption := capt;

  (* THE EXCHANGE ABOUT TO BE SENT carries this serial (issue 355). *)
  RefreshSentExchange;
end;


procedure DisplayQTCNumber(QTCNumber: integer);
begin
  TR4WMainForm.pnlUserInfo.Caption := SysUtils.Format(AnsiString(LclText(TC_HAVEQTCS)), [QTCNumber]);
end;

(* THE CLICKED SPOT'S COMMENT, in the user-info panel (issue 247). That panel
  already holds "what we know about this call" (call-history fields, a QTC
  count) and is the element that was free of a modal and of the quick-command
  line other notices overwrite. What the call history put there stays, and the
  comment follows it. The panel is cleared by CallWindowChange, so the comment
  goes when the call is logged or edited. The hint carries the whole comment
  for when the panel is too narrow for it. An empty comment changes nothing. *)
procedure DisplaySpotComment(const Comment: AnsiString);
const
  Separator: AnsiString = ' | ';
begin
  if Comment = '' then
     begin
     Exit;
     end;
  if TR4WMainForm.pnlUserInfo.Caption = '' then
     begin
     TR4WMainForm.pnlUserInfo.Caption := Comment;
     end
  else
     begin
     TR4WMainForm.pnlUserInfo.Caption := TR4WMainForm.pnlUserInfo.Caption + Separator + Comment;
     end;
  TR4WMainForm.pnlUserInfo.Hint := Comment;
  TR4WMainForm.pnlUserInfo.ShowHint := True;
end;

procedure DisplayCountryName(Call: CallString);
var
  Country                               : Word;
begin

  Country := ctyGetCountry(Call);
  DisplayLocalTime(Country);
  if tCountryNamePrevState = Country then Exit;
  tCountryNamePrevState := Country;
  TR4WMainForm.pnlCountryName.Caption := LclText(ctyGetCountryName(Country));
end;

procedure DisplayQSOsWithThisStation(QSOs: integer);
var
  p                                     : string;
begin
//  if tQSOsWithThisStationPrevState = QSOs then Exit;
  tQSOsWithThisStationPrevState := QSOs;

  if QSOs <> 0 then
     begin
     p := IntToStr(QSOs)
     end
  else
     begin
     p := '';
     end;
  TR4WMainForm.pnlQSOsWithThisStation.Caption := LclText(p);
end;

procedure DisplayRadio(Radio: RadioType);
begin
  // RadioName IS A ShortString (Str20, logradio.pas:154), so it is NOT
  // null-terminated -- its length lives in byte 0.  PAnsiChar(@RadioName[1])
  // ignored that and read from byte 1 until it happened to find a #0, which
  // means it read STALE BYTES LEFT BY A LONGER PREVIOUS VALUE.
  //
  // Assigning 'K3S' over 'Radio 2' sets the length to 3 and copies 3 bytes; the
  // 'io 2' behind it is untouched.  The field then displayed "K3Sio 2", and
  // "K4Zio 1" for 'K4Z' over 'Radio 1'.  NY4I saw exactly that, 2026-08-18.
  //
  // Converting the ShortString directly uses the length byte, which is the
  // whole fix.  Not a port regression: D7 passes @Radio1.RadioName[1] the same
  // way (logwind.pas:1845) and has the same defect.
  TR4WMainForm.pnlRadioOne.Caption := string(Radio1.RadioName);
  TR4WMainForm.pnlRadioTwo.Caption := string(Radio2.RadioName);
end;

procedure DisplayQSOsByOpMode;
begin

  TR4WMainForm.pnlCQQSOCounter.Caption := SysUtils.Format(AnsiString(' CQ: %u'), [tRestartInfo.riQSOByOpMode[CQOpMode]]);

  TR4WMainForm.pnlSPQSOCounter.Caption := SysUtils.Format(AnsiString(' SP: %u'), [tRestartInfo.riQSOByOpMode[SearchAndPounceOpMode]]);
end;

procedure DisplayHour;
var
  TempInteger                           : integer;
  (* The caption, built in the case below and shown after it. A local where a
    4096-byte global used to stand: the three arms differ only in which text
    and which number they use. *)
  (* AnsiString, NOT string. SysUtils.Format's ANSI overload returns one and
    a TCaption is one, so this crosses nothing; declaring it UnicodeString
    would narrow on the assignment below and the build counts that. *)
  capt                                  : AnsiString;
begin
  if AlarmSet then Exit;
  case Settings.MainWindow.HourDisplay of
    ThisHour:
      begin
        TempInteger := TotalThisHour;
        capt := SysUtils.Format(AnsiString(LclText(TC_THISHR)), [TotalThisHour]);
      end;
    LastSixtyMins:
      begin
        TempInteger := TotalLastSixty;
        capt := SysUtils.Format(AnsiString(LclText(TC_LAST60)), [TotalLastSixty]);
      end;
    BandChanges, BandChangesThisComputer:
      begin
        TempInteger := tThisHourBandChanges;
        capt := SysUtils.Format(AnsiString(LclText(TC_BAND_CHANGES)), [tThisHourBandChanges]);
      end;
  end;
  TR4WMainForm.pnlHourRate.Caption := capt;
  SetProgressPosition(mpbLastHour, TempInteger);
end;

procedure DisplayRate(Rate: Cardinal);
//var  TempString                            : string;

begin
  if not AlarmSet then
     begin


   TR4WMainForm.pnlRate.Caption := SysUtils.Format(AnsiString(LclText(TC_RATE)), [Rate]);
   SetProgressPosition(mpbRate, Rate);
     end;
end;

procedure DisplayAutoQSLInterval;
begin
  SetTextInQuickCommandWindow(SysUtils.Format(AnsiString('AUTO QSL INTERVAL = %u'), [Settings.Message.AutoQslInterval]));
end;

(* THE SCORE'S HINT: ONE LINE PER PART OF THE SCORE -- issue 86 (NY4I,
  2026-11-15, option 1). The contest says what the parts are
  (TContestBase.DescribeScoreParts, through LogEdit.GatherScoreParts); this
  only words them. A contest scored as one has no parts, and no hint. *)
procedure ShowScorePartsHint;
var
  parts: TScoreParts;
  lines: string;
  i: integer;
  part: TScorePart;
begin
  lines := '';
  parts := TScoreParts.Create;
  try
     GatherScoreParts(parts);
     for i := 0 to parts.Count - 1 do
        begin
        part := parts.Part(i);
        if lines <> '' then
           begin
           lines := lines + LineEnding;
           end;
        lines := lines + SysUtils.Format(SScorePartHint,
                                         [part.Caption, part.QSOs, part.Points,
                                          part.Multipliers, part.Score]);
        end;
  finally
     parts.Free;
  end;
  TR4WMainForm.pnlTotalScore.Hint := LclText(lines);
  TR4WMainForm.pnlTotalScore.ShowHint := lines <> '';
end;

procedure DisplayTotalScore {(Score: LONGINT)};

var
  i                                     : integer;
  Score                                 : integer;
begin

  Score := TotalScore;
  // Issue #997: asm-push wsprintf -> Format (the TF.Format idiom already used
  // ~18x in this unit; LOGWIND deliberately avoids SysUtils -- see the BoolToStr
  // note below).  The old code relied on `Score := TotalScore` leaving the value
  // in EAX for the `push eax` -- a fragile Delphi-7 codegen assumption that 64-bit
  // would break.  TC_PTS = '%d Pts'.
  TR4WMainForm.pnlTotalScore.Caption := SysUtils.Format(AnsiString(LclText(TC_PTS)), [Score]);
  ShowScorePartsHint;


  if NumberTotalScoreMessages > 0 then
     begin
     for i := 0 to NumberTotalScoreMessages - 1 do
       if TotalScoreMessages[i].Score < Score then
         if TotalScoreMessages[i].Score >= 0 then
            begin
            //                  SaveSetAndClearActiveWindow (QuickCommandWindow);

//          if WindowsOSversion = 2 then
//            ShowTrayTips(TotalScoreMessages[i].MessageString)
//          else
         (* MessageString is a Str40 -- a length and no NUL. The pointer that stood
           here read on past the text to whatever zero byte followed it. *)
         QuickDisplay(string(TotalScoreMessages[i].MessageString));
            //          ShowAlarmWakeUpWindow(TotalScoreMessages[message].MessageString);
          DoABeep(Congrats);

          TotalScoreMessages[i].Score := -1;
            //                  RestorePreviousWindow;
            end;
     end;

end;

(* A NOTICE, AND ONLY A NOTICE.

  THIS PANEL NOW CARRIES ONE KIND OF MESSAGE.  It used to carry two on one
  caption: an EVENT announcement ("142 QSOs imported") and a CONDITION ("Auth
  failed - check credentials"), which is what made "set by one path, cleared by
  another" possible -- and on 2026-09-26 it happened, with a dead radio error
  sitting over a working link.  A condition goes to its OWNER'S OWN PANEL on the
  status strip now; see VC.TStatusOwner and uPanelUpdate.PostStatusText.

  WHAT WENT WITH THE SPLIT:

    * FlashQickDisplay -- six phases of EnableElement(mweQuickCommand, False).
      Enabled is a SEMANTIC property and greying is a side effect of it, so the
      flash was borrowing the paint of "you cannot use this".  It also NEVER
      WORKED (NY4I): phase 0 is applied synchronously and the restore waits on a
      timer, and the flasher's timer was armed from whatever thread called
      QuickDisplay -- so from a radio thread the panel simply stayed grey.
    * StartAppTimer(atQuickDisplayClear, ...) -- same trap, same reason.

  THE 30 s WIPE IS KEPT and is now a form-owned TTimer on the main thread.  A
  notice has no condition to be cleared by, so without a timer the last thing to
  happen sits there for an hour (NY4I). *)
procedure QuickDisplay(Prompt: string);
begin
  SetTextInQuickCommandWindow(Prompt);
  logger.Info('[QuickDisplay] (' + Prompt + ')');
end;

(* EVERY NOTICE GOES THROUGH ONE ROUTINE, including the four sites that call
  this one directly rather than QuickDisplay -- AUTO QSL INTERVAL, the imported
  QSO count, the auto-CQ repeat and LogCW's clear.  All four are notices by
  NY4I's own examples, and before this they set the caption and armed nothing,
  so they were the ones that could never be wiped.

  AND IT NO LONGER ASSIGNS THE CAPTION.  `TR4WMainForm.pnlQuickCommand.Caption
  := Text` stood here and was reached from ~120 call sites on whatever thread
  they ran on, which bypassed SetElementText's off-thread guard AND its report.
  ShowQuickCommandNotice defers an off-thread write and names the caller. *)
procedure SetTextInQuickCommandWindow(Text: string);
begin
  ShowQuickCommandNotice(Text);
end;

procedure ClearQuickDisplayText;
begin
  (* Clears the text and STOPS the timer -- an empty notice has nothing to
    wipe. *)
  ShowQuickCommandNotice('');
end;

procedure QuickDisplayError(Prompt: string);
begin
  QuickDisplay(Prompt);
  DoABeep(Warning);
end;

procedure QuickDisplayWithdraw(const Prompt: string);
begin
  WithdrawQuickCommandNotice(Prompt);
end;

function QuickEditResponse(Prompt: string; MaxInputLength: Byte): ShortString;
 // Window                                : Byte;
begin
  (* AND TWO DANGLING-POINTER CASTS GO WITH IT. PAnsiChar(LclText(...)) takes
    the address of a FUNCTION-RESULT TEMPORARY -- the trap recorded in
    CLAUDE.md and in the agent memory. It was doing it TWICE on this line, once
    for the format string and once for the argument. *)
  SetCharBuffer(IQPrompt, SysUtils.Format(TC_ENTER, [Prompt]));
  IQMaxInputLength := MaxInputLength;
  (* NOTHING READS A HANDLE HERE ANY MORE. `h := tr4whandle` stood here as the
    parent for the DialogBox on the line below it, and that line has been
    commented out since ShowInputQuery became an LCL form -- so the handle was
    fetched, stored, and never looked at. The local goes with it. *)
  ShowInputQuery;
  Result := IQresult;
end;

function QuickEditInteger(Prompt: string; MaxInputLength: integer): LONGINT;

{ This function will put up the prompt specified and get the numeric input
  that is put in.  Only integers will be processed and if the number of
  integers specified is entered, a return will not be waited for.  The
  characters are converted to an integer.  If an escape is hit, the
  response will be -1.                                                }

var
  InputString                           : Str80;
  InputValue                            : LONGINT;
  Result1                               : integer;
begin
  tInputDialogInteger := True;
  QuickEditInteger := -1;
  InputString := QuickEditResponse(Prompt, MaxInputLength);

  if InputString <> '' then
     begin
     ValChecked(InputString, InputValue, Result1);
     if Result1 = 0 then
        begin
        QuickEditInteger := InputValue;
        end;
     end;
end;

function CompleteTypedFrequency(aFreq: LONGINT; aBand: BandType): LONGINT;
const
   HZ_PER_KHZ = 1000;
   HZ_PER_MHZ = 1000 * HZ_PER_KHZ;
begin
   Result := aFreq;
   if (aFreq > HZ_PER_KHZ) and (aFreq < HZ_PER_MHZ) then
      begin
      (* The whole megahertz: 80 meters starts at 3500, and 525 is 3525. *)
      Result := aFreq + (StartingFrequencies[aBand] div HZ_PER_MHZ) * HZ_PER_MHZ;
      end;
end;

function QuickEditFreq(Prompt: string; MaxInputLength: integer): LONGINT;

{ This function will put up the prompt specified and get the numeric input
  that is put in.  Only integers will be processed and if the number of
  integers specified is entered, a return will not be waited for.  The
  characters are converted to an integer.  If an escape is hit, the
  response will be -1.                                                }

{KK1L: 6.73 Result will be negative if CTRL-Enter was used to enter the frequency}
{           and two radios are active. This is used to set the inactive radio.}

var
  InputString                           : Str80;
  KHzString, HertzString                : Str20;
  InputValue                            : LONGINT;
  Result1                               : integer;
//  Key                              : Char;
  CTRLStr{, TempStr}                      : Str80; {KK1L: 6.73}

begin
  QuickEditFreq := -1;

  {KK1L: 6.73 Changed to return a 'CTRL' at the end if CTRL-Enter was used and two radios are active.}

  InputString := QuickEditResponse(Prompt, MaxInputLength);
  if {(InputString = EscapeKey) or }(InputString = '') then
     begin
     Exit;
     end;

  CTRLStr := InputString; {KK1L: 6.73}
  Delete(CTRLStr, 1, (length(CTRLStr) - 4));

  if CTRLStr = 'CTRL' then
     begin
     Delete(InputString, (length(InputString) - 3), 4); {KK1L: 6.73}
     end;

  if StringHas(InputString, '.') then
     begin
     KHzString := PrecedingString(InputString, '.');
     HertzString := PostcedingString(InputString, '.');

     while length(HertzString) < 3 do
        begin
        HertzString := HertzString + '0';
        end;

     ValChecked(KHzString + HertzString, InputValue, Result1);
     end
  else
     begin
     InputString := InputString + '000';
     ValChecked(InputString, InputValue, Result1);
     end;

  if (CTRLStr = 'CTRL') and (Result1 = 0) then
     begin
     InputValue := InputValue * (-1) {KK1L: 6.73}
     end
  else
    if Result1 <> 0 then
       begin
       Exit;
       end;

  QuickEditFreq := CompleteTypedFrequency(InputValue, ActiveBand);
end;

function QuickEditReal(Prompt: string; MaxInputLength: integer): REAL;

{ This function will put up the prompt specified and get the numeric input
  that is put in.  Only integers will be processed and if the number of
  integers specified is entered, a return will not be waited for.  The
  characters are converted to an integer.  If an escape is hit, the
  response will be -1.                                                }

var
  InputString                           : Str80;
  Result1                               : integer;
  InputValue                            : REAL;
  //  Key                                   : Char;

begin
  QuickEditReal := -1;

  InputString := QuickEditResponse(Prompt, MaxInputLength);
  //wli  if InputString = EscapeKey then    Exit;

  if InputString <> '' then
     begin
     ValChecked(InputString, InputValue, Result1);

     if Result1 = 0 then
        begin
        QuickEditReal := InputValue;
        end;
     end;
end;

procedure ResetSavedWindowListAndPutUpCallWindow;

begin
  {    ExchangeWindowCursorPosition := 0;
      NumberSavedWindows := 0;
      SetActiveWindow (CallWindow);
      ClrScr;
 }
end;

procedure PutUpExchangeWindow;

begin
  //  SaveSetAndClearActiveWindow(ExchangeWindow);
  //  RestorePreviousWindow;
end;

procedure ActivateExchangeWindow;

{ This procedure will make the exchange window active with the cursor
  at position it was at before.                                    }

begin
  {    SaveAndSetActiveWindow (ExchangeWindow);
      GoToXY (ExchangeWindowCursorPosition, WhereY)
 }
end;
{  REMOVECANDIDATE
}

{
}

procedure UpdateTimeAndRateDisplays(ShowTime: boolean; DoRadios: boolean);

label
  IgnoreRadioOneFreq, IgnoreRadioTwoFreq;

var
  DateString, DayString                 : Str20;
  Hour, Minute{, Second, Hundredths}      : Word;
  AlarmInteger, RecordNumber, IntegerTime {, RateMinute}: integer;
  reading                               : SYSTEMTIME;
  readingQSOTime                        : TQSOTime;
  minuteKey                             : Int64;
  changes                               : TClockChanges;
//  TempBand                              : BandType;
begin

  if DoRadios then
     begin

     end;

  //-----------------------time------------------------------------

  (* ONE CLOCK READING PER CALL (issue 413). The date, HH:MM and full time are
    painted from it on every call, and the minute and hour work below runs when
    the reading is in a different minute or hour from the last call's --
    never "on the tick that reads second 0", which a 1000 ms timer not tied to
    the clock can miss (and two calls inside second 0 ran twice). *)
  reading := ShowUTCClock;
  minuteKey := ClockMinuteKey(reading.wYear, reading.wMonth, reading.wDay,
                              reading.wHour, reading.wMinute);
  changes := ClockChangesSince(LastClockMinuteKey, minuteKey);
  LastClockMinuteKey := minuteKey;

  if ShowTime then
     begin
     if tElapsedTimeFromLastQSO <> 0 then
        begin
        tDispalyTimeFromLastQSO;
        end;

     // D12: ElaspedTimeString + SetMainWindowText are both native string now,
     // so the PAnsiChar TempPchar intermediary is gone; '' is the empty signal.
     if Settings.Operating.TenMinuteRule <> NoTenMinuteRule then
        begin
        TR4WMainForm.pnlTenMinuts.Caption :=
           ElaspedTimeString(TenMinuteTime.Time)
        end
     else
        begin
        TR4WMainForm.pnlTenMinuts.Caption := '';
        end;
     end;

  if ccMinute in changes then { a new minute }
     begin
     (* Was on the tick that read second 1; it shows only the minute. *)
     ShowTourDuration;

     inc(MinutesSinceLastBMUpdate); {KK1L: 6.65}

       {if tDupesInteval > 0 then RefreshOZHRBandMap;}
    if ActiveBand in [Band160..Band10] then
       begin
       inc(TimeSpentByBand[ActiveBand]);
       end;

     AutoTimeQSOCount := 0;
       {KK1L: 6.65 Added this check to allow for > 63 minute BM decay}
     if MinutesSinceLastBMUpdate >= BandMapDecayMultiplier then
        begin
        MinutesSinceLastBMUpdate := 0;
        // The DisplayBandMap that stood here is redundant AND unconditional.
        // DecrementSpotsTimes bumps the repaint token itself now, so the
        // refresh timer picks the decay up -- and unlike a direct call, it
        // respects the "no window" and "not visible" tests, so a minimised
        // TR4W no longer repaints the band map once a minute for nobody.
        SpotsList.DecrementSpotsTimes;
        end;

     if ccHour in changes then
        begin
        TotalThisHour := 0;
        tThisHourBandChanges := 0;

        (* The hourly MP3 rotate went with the built-in recorder (2026-09-07). *)
        end;

     if NumberReminderRecords > 0 then
        begin
        (* From the tick's reading, not three more clock reads: a read that
          crossed into the next minute would check that minute's reminders now
          and skip this one's. *)
        IntegerTime := reading.wHour * 100 + reading.wMinute;
        DayString := UpperCase(DayStringOf(reading));
        SystemTimeToQSOTime(reading, readingQSOTime);
        DateString := UpperCase(tGetDateFormat(readingQSOTime));

        for RecordNumber := 0 to NumberReminderRecords - 1 do
          if Reminders^[RecordNumber].Time = IntegerTime then
            if (Reminders^[RecordNumber].DateString = DateString) or
              (Reminders^[RecordNumber].DayString = DayString) or
              (Reminders^[RecordNumber].DayString = 'ALL') then
               begin

               if Reminders^[RecordNumber].Alarm then
                  begin
                  DoABeep(WakeUp)
                  end
               else
                  begin
                  DoABeep(Congrats);
                  end;
   //            if WindowsOSversion = 2 then
   //              ShowTrayTips(Reminders^[RecordNumber].RemMessage)
   //            else
               (* A SHORTSTRING HAS NO NUL, so reading it as a C string ran
                 past the end.  ReminderRecord.RemMessage is a Str80 in a
                 record allocated by New (uCFG.pas:2636) with no FillChar, and
                 written by ReadLn -- which sets the length byte and leaves the
                 tail as heap garbage.  The scan continued into Alarm and the
                 next record, and any REMINDER line in a config file reached
                 it.

                 QuickDisplay takes a STRING.  The pointer, the cast and the
                 over-read were all in aid of converting a value that assigns
                 directly. *)
               QuickDisplay(Reminders^[RecordNumber].RemMessage);
               end;
        end;

     if AlarmSet then
        begin
        AlarmInteger := AlarmHour * 100 + AlarmMinute;

        if AlarmInteger = reading.wHour * 100 + reading.wMinute then
           begin
           //{WLI}                WakeUp;
     AlarmMinute := AlarmMinute + 4;

     if AlarmMinute > 59 then
        begin
        AlarmMinute := AlarmMinute - 60;
        AlarmHour := AlarmHour + 1;
        if AlarmHour > 23 then
           begin
           AlarmHour := AlarmHour - 24;
           end;
        end;
           end;

        (* A SECOND, IDENTICAL ALARM TEST STOOD HERE AND IS DELETED.

          It was a duplicate of the AlarmInteger test immediately above -- same
          body, same commented-out WakeUp, same four-minute advance of
          AlarmMinute/AlarmHour -- but it asked `(Hour = AlarmHour) and
          (Minute = AlarmMinute)`, and NOTHING IN THIS ROUTINE EVER ASSIGNS
          Hour OR Minute.  FPC reports both.

          So its condition was two stack values compared against the alarm, and
          its only live effect when that happened to match was to advance the
          alarm by another four minutes -- corrupting the schedule the test
          above maintains, at random.  The WakeUp that would have made it a
          feature is commented out in both copies.

          The AlarmInteger test above keeps the behaviour; this one only had
          the defect. *)
        end;

     if (NumberContactsThisMinute = 0) and
        (Settings.Operating.WakeUpTimeOut > 0) then
        begin
        inc(WakeUpCount);
        if (WakeUpCount >= Settings.Operating.WakeUpTimeOut) and
           not AlarmSet then
           begin
           DoABeep(WakeUp);
           end;
        end
     else
        begin
        WakeUpCount := 0;
        end;
     tCalculateRate();

 //            if PacketReturnCount = 0 then
 //            begin
 //              CPUKeyer.AddSerialPortCharacter(Packet.PacketSerialPort, CarriageReturn);
 //              QuickDisplay('Carriage return sent to packet port.  (per PACKET RETURN PER MINUTE)');
 //              PacketReturnCount := PacketReturnPerMinute;
 //            end;
 //          end;
     end;
end;

procedure tCalculateRate();
var
  RateMinute                            : integer;
  TempBand                              : BandType;
begin
//       Fix up the rate array. First, shuffle the minutes

  for RateMinute := 60 downto 2 do
     begin
     RateMinuteArray[RateMinute].TotalQSOs := RateMinuteArray[RateMinute - 1].TotalQSOs;
     RateMinuteArray[RateMinute].TotalPoints := RateMinuteArray[RateMinute - 1].TotalPoints;
     RateMinuteArray[RateMinute].BandQSOs := RateMinuteArray[RateMinute - 1].BandQSOs;
     end;

//       Put new values on top

  RateMinuteArray[1].TotalQSOs := NumberContactsThisMinute;
  RateMinuteArray[1].TotalPoints := NumberQSOPointsThisMinute;
  RateMinuteArray[1].BandQSOs := NumberBandQSOsThisMinute;

//       Compute rate = # QSOs or points in last 10 minutes

  Rate := 0;

  for RateMinute := 1 to 10 do
     begin
     case Settings.MainWindow.RateDisplay of
       QSOs: Rate := Rate + RateMinuteArray[RateMinute].TotalQSOs;
       Points: Rate := Rate + RateMinuteArray[RateMinute].TotalPoints;
       BandQSOs: if ActiveBand in [Band160..Band10] then Rate := Rate + RateMinuteArray[RateMinute].BandQSOs[ActiveBand] +  RateMinuteArray[RateMinute].BandQSOs[InactiveRadioPtr.BandMemory];  // n4af 4.76.4
     end;
     end;

//       Compute last sixty minute totals

  TotalLastSixty := 0;

  for RateMinute := 1 to 60 do
     begin
     case Settings.MainWindow.RateDisplay of
       QSOs: TotalLastSixty := TotalLastSixty + RateMinuteArray[RateMinute].TotalQSOs;
       Points: TotalLastSixty := TotalLastSixty + RateMinuteArray[RateMinute].TotalPoints;
       BandQSOs: if ActiveBand in [Band160..Band10] then TotalLastSixty := TotalLastSixty + RateMinuteArray[RateMinute].BandQSOs[ActiveBand];
     end;
     end;

  case Settings.MainWindow.RateDisplay of
    QSOs: TotalThisHour := TotalThisHour + NumberContactsThisMinute;
    Points: TotalThisHour := TotalThisHour + NumberQSOPointsThisMinute;
    BandQSOs: if ActiveBand in [Band160..Band10] then TotalThisHour := TotalThisHour + NumberBandQSOsThisMinute[ActiveBand];
  end;

//       Zero out minute totals

  NumberContactsThisMinute := 0;
  NumberQSOPointsThisMinute := 0;
  for TempBand := Band160 to Band10 do
     begin
     NumberBandQSOsThisMinute[TempBand] := 0;
     end;

//       Compute rate

  if NumberMinutesProgramRunning >= 10 then
     begin
     Rate := Rate * 6
     end
  else
     begin
     inc(NumberMinutesProgramRunning);

     if NumberMinutesProgramRunning > 0 then
        begin
        Rate := round(Rate * (60 / NumberMinutesProgramRunning))
        end
     else
        begin
        Rate := 0;
        end;
     end;
  DisplayHour;
  DisplayRate(Rate);
end;                          

procedure IncrementTime(Count: integer);

//var
 // LoopCount                             : integer;
 // Hours, Minutes, Seconds, Hundredths   : Word;
 // Year, Month, Day, DayOfWeek           : Word;

begin
  AutoTimeQSOCount := 0;
  IncSystemTime(UTC, 60 * 1000 * Count);
  UTC.wSecond := 0;
{
  GetTime(Hours, Minutes, Seconds, Hundredths);
  Minutes := Minutes + Count;

  if Minutes > 59 then
  begin
    Minutes := Minutes - 60;
    inc(Hours);

    if Hours > 23 then
    begin
      Hours := Hours - 24;
      GetDate(Year, Month, Day, DayOfWeek);
      inc(Day);
          //WLI            SetDate (Year, Month, Day);
    end;
  end;
}
  //WLI    SetTime (Hours, Minutes, 0, 0);
//  LastDisplayedTime := '';
//  LastDisplayedDate := '';
  (* Paint only, as SystemTimeChanging did (issue 413). In hand-log mode the
    one-second timer is not started (uProgramMain), so the minute work runs
    only where something else calls UpdateTimeAndRateDisplays. *)
  ShowUTCClock;
//  UpdateTimeAndRateDisplays(True, False);
end;

procedure ClearAutoSendDisplay;

begin
  //  SaveAndSetActiveWindow(WholeScreenWindow);
   //{WLI}    GoToXY (CallWindowLX, CallWindowLY - 1);
   //{WLI}    Write ('          ');
   //{WLI}    RestorePreviousWindow;
end;

procedure DisplayAutoSendCharacterCount;
var
  nCmdShow                              : integer;
begin

  if (Settings.Cw.AutoSendCharacterCount > 0) and AutoSendEnable and (ActiveMode = CW) and not SearchAndPounceMode then
     begin
     nCmdShow := SW_SHOW;
     (* THE CALL FIELD'S LEFT EDGE IS STRETCHED with the bottom band
       (uMainLayout.StretchX); the character offset inside it is not, because
       the field's font is not. *)
     SetElementLeft(mweAutoSendCount,
                    (Settings.Cw.AutoSendCharacterCount - 1) * ws2 * 3 +
                    StretchX(ws * 15, MainClientWidth, ws));
     end
  else
     begin
     nCmdShow := SW_HIDE;
     end;
  ShowElement(mweAutoSendCount, nCmdShow <> SW_HIDE);
  KeepSentExchangeRightOfArrow;
end;


procedure GetBandMapBandModeFromFrequency(Frequency: LONGINT;
  var Band: BandType;
  var Mode: ModeType);

{ Mode might be setup by someone else - in which case, don't mess with it }

//var
 // TempMode                              : ModeType;
  //TempStr                               : Str20;
begin
  CalculateBandMode(Frequency, Band, {Temp} Mode);
//  if not (Mode in [CW, Phone]) then
  begin
    if Band = NoBand then Exit;
    if Frequency >= BandMapModeCutoffFrequency[Band] then
       begin
       Mode := Phone
       end
    else
       begin
       Mode := CW;
       end;
  end;
end;

procedure SetBandMapBandMode(aBand: BandType; aMode: ModeType;
                             const aWho: string);
begin
  if (BandMapBand <> aBand) or (BandMapMode <> aMode) then
     begin
     logger.Debug('[BandMap] band/mode %d/%d -> %d/%d by %s (ActiveBand=%d ActiveMode=%d)',
       [Ord(BandMapBand), Ord(BandMapMode), Ord(aBand), Ord(aMode), aWho,
        Ord(ActiveBand), Ord(ActiveMode)]);
     end;
  BandMapBand := aBand;
  BandMapMode := aMode;
end;

procedure AddBandMapModeCutoffFrequency(Freq: LONGINT);

var
  TempBand                              : BandType;
  TempMode                              : ModeType;
begin
  CalculateBandMode(Freq, TempBand, TempMode);
  if TempBand in [Band160..Band2] then
     begin
     BandMapModeCutoffFrequency[TempBand] := Freq;
     end;
end;

procedure AddBandMapPlaceHolder;

{KK1L: 6.65 Created proc to add a dummy call to the BM. It is invoked by CTRL-INS.}
{           Its purpose is to put a unique ID in the BM with multiplier set when you}
{           tune across a station, catch a partial call, and don't want to wait.}

begin
  tGetSystemTime;

  { Was a wsprintfA write through @tBandMapPlaceHolder[1] with the length byte
    poked in by hand above it -- the ShortString-into-a-Win32-API pattern.
    Assigning a string sets the length and the characters together.
    '%.2u', not '%02u': Delphi zero-pads by precision, not by the width flag. }

  tBandMapPlaceHolder := CallString(SysUtils.Format('NEW %.2u%.2u',
                                    [UTC.wMinute, UTC.wSecond]));

  tCreateAndAddNewSpot(tBandMapPlaceHolder, False, ActiveRadioPtr);
  DisplayBandMap;
end;



procedure SaveBandMap;

{ Saves the band map data to BandMapFileName }

var
  i                                     : integer;
  Spot                                  : TSpotRecord;
  h                                     : TFileHandle;   (* utils_file's -- see TFileHandle *)
begin
  (* THROUGH THE CHECKED REPORT FILE (issue 313): the file is written beside the
    saved one and replaces it only when every byte went out, so a full disk
    cannot leave a truncated band map for LoadBandMap to read back as spots.
    There is no operator to tell at the point this runs (it is the window
    closing), so a failure is an Error in the log. *)
  if not OpenReportFile(h, CharBufferText(TR4W_BANDMAPBIN_FILENAME)) then
     begin
     logger.Error('[BandMap] %s was not saved: %s',
                  [CharBufferText(TR4W_BANDMAPBIN_FILENAME), ReportFileProblem(h)]);
     Exit;
     end;
  if SpotsList.Count > 0 then
     begin
     sWriteFile(h, BandMapFileVersion, SizeOf(BandMapFileVersion));
     sWriteFile(h, SpotsList.Count, SizeOf(SpotsList.Count));
     for i := 0 to SpotsList.Count - 1 do
        begin
        Spot := SpotsList.Get(i);
        sWriteFile(h, Spot, SizeOf(TSpotRecord));
        end;
     end;
  if not CloseReportFile(h, True) then
     begin
     logger.Error('[BandMap] %s was not saved: %s; the previous file is unchanged',
                  [CharBufferText(TR4W_BANDMAPBIN_FILENAME), ReportFileProblem(h)]);
     end;

end;

procedure LoadBandMap;
{ Loads band map data from BandMapFileName.  Please only call when the
  program has just started and there isn't any possibility of any band
  map information already being there. }
label
  1;
var
  TempChar                              : AnsiChar;
  i                                     : integer;
  c                                     : integer;
  Spot                                  : TSpotRecord;
  h                                     : TFileHandle;   (* utils_file's -- see TFileHandle *)
  (* SIGNED, and that is the point of the change. Windows.ReadFile reported
    the count through a Cardinal var parameter and failure through its
    boolean result; FileRead RETURNS the count and gives -1 on error. Left as
    a Cardinal, an error would have become 4294967295 and compared unequal to
    every size below -- which happens to reach the same `goto 1`, but only by
    luck, and the read of a whole spot would have added garbage. *)
  lpNumberOfBytesRead                   : Integer;
begin
  if not TF.tOpenFileForRead(h, CharBufferText(TR4W_BANDMAPBIN_FILENAME)) then Exit;
  lpNumberOfBytesRead := FileRead(h, TempChar, SizeOf(TempChar));
  if lpNumberOfBytesRead <> SizeOf(TempChar) then
     begin
     goto 1;
     end;
  if TempChar <> BandMapFileVersion then
     begin
     goto 1;
     end;
  lpNumberOfBytesRead := FileRead(h, c, SizeOf(SpotsList.Count));
  if lpNumberOfBytesRead <> SizeOf(SpotsList.Count) then
     begin
     (* The count itself is now checked. It was not: a truncated file gave a
       partly-filled `c` and the loop below then read that many spots. *)
     goto 1;
     end;
  if c > 0 then
     begin
     for i := 1 to c do
        begin
        if FileRead(h, Spot, SizeOf(TSpotRecord)) = SizeOf(TSpotRecord) then
           begin
           (* A FILE WRITTEN BEFORE issue 12 holds padding where FWorkedMult
             now is; the next multiplier re-ask sets it from the log. *)
           Spot.FWorkedMult := False;
           SpotsList.AddSpot(Spot, False);
           end;
        end;
     end;
  1: FileClose(h);

  (* AGED HERE, NOT AT THE NEXT MINUTE (issue 574). The file holds each spot as
    it was when the program closed, with the age it had then. Until the clock's
    minute tick ran, spots long past BAND MAP DECAY TIME were on the map, and
    then left it all together. *)
  c := SpotsList.Count;
  SpotsList.DecrementSpotsTimes;
  if c > 0 then
     begin
     logger.Info('[BandMap] %d saved spots loaded, %d of them past the decay time and dropped',
                 [c, c - SpotsList.Count]);
     end;
end;


procedure UpdateBlinkingBandMapCall;

begin
  if not BandMapEnable then Exit;

  DisplayBandMap;
end;


procedure UpdateTenMinuteDate(Band: BandType; Mode: ModeType);   //n4af 4.40.9

begin
  if (Band <> TenMinuteTime.Band) or (Mode <> TenMinuteTime.Mode) then
     begin
     TenMinuteTime.Band := Band;
     TenMinuteTime.Mode := Mode;
     { GetTickCount64, matching the field's own declaration and comment --
    MarkTime writes it that way, and this path was writing a 32-bit tick
    into the same QWord field. }
  TenMinuteTime.Time := GetTickCount64;
     end;
end;



procedure DecrementQTCCount(Call: CallString; Count: integer);

var
  Station                               : integer;
//  CompressedCall                   : EightBytes;

begin
//  BigCompressFormat(Call, CompressedCall);

  if (NumberQTCStations = 0) or (Count = 0) then Exit;

  (* The quota's key: the base call (LOGSTUFF.NumberQTCsThisStation). *)
  Call := CallString(QTCQuotaKey(string(Call)));
  for Station := 0 to NumberQTCStations - 1 do
    if QTCDataArray[Station].Call = Call then
       begin
       while (QTCDataArray[Station].NumberQTCs > 0) and (Count > 0) do
          begin
          dec(QTCDataArray[Station].NumberQTCs);
          dec(Count);
          end;
       end;

end;




procedure DisplayUserInfo(Call: CallString);

var
  data                                  : DataBaseEntryRecord;
  TempString, InfoString, Command       : Str40;
  CustomString                          : ShortString {str40};
  Zone                                  : integer;
  FoundCall                             : boolean;
  Heading                               : integer;
  //qe                                   : pChar;
  //pstr                                 : str80;

begin
  if Settings.MainWindow.UserInfoShown = NoUserInfo then Exit;
  if Call = '' then Exit;
  FoundCall := CD.GetEntry(Call, data);
  (* A CONTEST THAT REFUSES OUTSIDE SOURCES IS NOT SHOWN THE GRID EITHER: the
    Makrothen rules say to turn grid lookup off. Where the exchange is a QTH
    (the Vermont QSO Party) the QTH and the section are hidden too. The name
    and the rest are no part of either exchange. *)
  if not ContestIdentity(Contest).ExchangeMayBePrefilledFromOutside then
     begin
     data.Grid := '';
     if ContestIdentity(Contest).ExchangeCarriesDomesticQTH then
        begin
        data.QTH := '';
        data.Section := '';
        end;
     end;

  FillChar(InfoString, SizeOf(InfoString), 0);
//  InfoString := '';

  case Settings.MainWindow.UserInfoShown of
    NameInfo:
      if FoundCall then
         begin
         InfoString := data.mName;
         end;
    QTHInfo:
      if FoundCall then
         begin
         InfoString := data.QTH;
         end;
    CheckSectionInfo:
      if FoundCall then
         begin
         InfoString := data.Check + data.Section;
         end;
    SectionInfo:
      if FoundCall then
         begin
         InfoString := data.Section;
         end;
    OldCallInfo:
      if FoundCall then
         begin
         InfoString := data.OldCall;
         end;
    FocInfo:
      if FoundCall then
         begin
         InfoString := data.FOC;
         end;
    GridInfo:
      if FoundCall then
         begin
         InfoString := data.Grid;

         if (Settings.My.ResolvedGrid <> '') and LooksLikeAGrid(data.Grid) then
            begin
            //          SaveSetAndClearActiveWindow(BeamHeadingWindow);
        Heading := round(GetBeamHeading(Settings.My.ResolvedGrid, data.Grid));
            //          Write(data.Grid, ' at ', Heading, '?');
                                 //          RestorePreviousWindow;
            end;
         end;

    CQZoneInfo:
      if FoundCall and (data.CQZone <> '') then
         begin
         InfoString := data.CQZone
         end
      else
         begin
         Zone := ctyGetCQZone(Call);
         if Zone > 0 then
            begin
            Str(Zone, InfoString);
            end;
         end;

    ITUZoneInfo:
      if FoundCall and (data.ITUZone <> '') then
         begin
         InfoString := data.ITUZone
         end
      else
         begin
         Zone := ctyGetITUZone(Call);
         if Zone > 0 then
            begin
            Str(Zone, InfoString);
            end;
         end;

    User1Info:
      if FoundCall then
         begin
         InfoString := data.User1;
         end;
    User2Info:
      if FoundCall then
         begin
         InfoString := data.User2;
         end;
    User3Info:
      if FoundCall then
         begin
         InfoString := data.User3;
         end;
    User4Info:
      if FoundCall then
         begin
         InfoString := data.User4;
         end;
    User5Info:
      if FoundCall then
         begin
         InfoString := data.User5;
         end;

    CustomInfo:
      begin
        InfoString := '';
        CustomString := ShortString(Settings.Operating.CustomUserString);

        while CustomString <> '' do
           begin
           Command := RemoveFirstString(CustomString);

           if Command = 'CQZONE' then
             if FoundCall and (data.CQZone <> '') then
                begin
                InfoString := InfoString + data.CQZone + ' '
                end
             else
                begin
                Zone := ctyGetCQZone(Call);

                if Zone > 0 then
                   begin
                   Str(Zone, TempString);
                   InfoString := InfoString + TempString + ' ';
                   end;
                end;

           if Command = 'ITUZONE' then
             if FoundCall and (data.ITUZone <> '') then
                begin
                InfoString := InfoString + data.ITUZone + ' '
                end
             else
                begin
                Zone := ctyGetITUZone(Call);

                if Zone > 0 then
                   begin
                   Str(Zone, TempString);
                   InfoString := InfoString + TempString + ' ';
                   end;
                end;

           if Command = 'NAME' then
             if FoundCall and (data.mName <> '') then
                begin
                InfoString := InfoString + data.mName + ' ';
                end;

           if Command = 'QTH' then
             if FoundCall and (data.QTH <> '') then
                begin
                InfoString := InfoString + data.QTH + ' ';
                end;

           if Command = 'SECTION' then
             if FoundCall and (data.Section <> '') then
                begin
                InfoString := InfoString + data.Section + ' ';
                end;

             { If they entered USER # instead of USER#, make it work - 6.75 }

           if Command = 'USER' then
              begin
              Command := RemoveFirstString(CustomString);

              if (Command >= '1') and (Command <= '5') then
                 begin
                 case Command[1] of
                   '1':
                     if FoundCall and (data.User1 <> '') then
                        begin
                        InfoString := InfoString + data.User1 + ' ';
                        end;
                   '2':
                     if FoundCall and (data.User2 <> '') then
                        begin
                        InfoString := InfoString + data.User1 + ' ';
                        end;
                   '3':
                     if FoundCall and (data.User3 <> '') then
                        begin
                        InfoString := InfoString + data.User1 + ' ';
                        end;
                   '4':
                     if FoundCall and (data.User4 <> '') then
                        begin
                        InfoString := InfoString + data.User1 + ' ';
                        end;
                   '5':
                     if FoundCall and (data.User5 <> '') then
                        begin
                        InfoString := InfoString + data.User1 + ' ';
                        end;
                 end;
                 end
              else
                 begin
                 CustomString := Command + ' ' + CustomString; { put it back }
                 end;
              end;

           if Command = 'USER1' then
             if FoundCall and (data.User1 <> '') then
                begin
                InfoString := InfoString + data.User1 + ' ';
                end;

           if Command = 'USER2' then
             if FoundCall and (data.User2 <> '') then
                begin
                InfoString := InfoString + data.User2 + ' ';
                end;

           if Command = 'USER3' then
             if FoundCall and (data.User3 <> '') then
                begin
                InfoString := InfoString + data.User3 + ' ';
                end;

           if Command = 'USER4' then
             if FoundCall and (data.User4 <> '') then
                begin
                InfoString := InfoString + data.User4 + ' ';
                end;

           if Command = 'USER5' then
             if FoundCall and (data.User5 <> '') then
                begin
                InfoString := InfoString + data.User5 + ' ';
                end;

           if Command = 'GRID' then
             if FoundCall and (data.Grid <> '') then
                begin
                InfoString := InfoString + data.Grid + ' ';

                    //              if (Settings.My.ResolvedGrid <> '') and LooksLikeAGrid(data.Grid) then
                    //              begin
                    //                SaveSetAndClearActiveWindow(BeamHeadingWindow);
                    //                Heading := round(GetBeamHeading(Settings.My.ResolvedGrid, data.Grid));
                    //                Write(data.Grid, ' at ', Heading, '?');
                    //    SetTR4WWindowText(BeamHeadingWindowHandle, data.Grid+ ' at '+ inttostr(Heading)+ '*');
                    //                RestorePreviousWindow;
                    //              end;
                end;

           if Command = 'FOC' then
             if FoundCall and (data.FOC <> '') then
          //   begin
                begin
                InfoString := InfoString + data.FOC + ' ';
                end;
         {       pStr := InfoString;
               qe := @pStr;
               QuickDisplay(qe);
               end;       }
           if Command = 'CHECK' then
             if FoundCall and (data.Check <> '') then
                begin
                InfoString := InfoString + data.Check + ' ';
                end;

           if Command = 'OLDCALL' then
             if FoundCall and (data.OldCall <> '') then
                begin
                InfoString := InfoString + data.OldCall + ' ';
                end;

           if Command = 'TENTEN' then
             if FoundCall and (data.TENTEN <> '') then
                begin
                InfoString := InfoString + data.TENTEN + ' ';
                end;
           end;
      end;

  end;

  if InfoString <> '' then
     begin
     //         while length(InfoString) < 32 do
     //            InfoString := ' ' + InfoString + ' ';

   // InfoString is a Str40 local.  The ZeroMemory above was a WORKAROUND for
   // this very read -- zeroing the buffer so the PAnsiChar scan would find a
   // terminator -- and it is left in place as an initializer, no longer as the
   // thing that makes this line correct.
   TR4WMainForm.pnlUserInfo.Caption := string(InfoString);

     //         Write(InfoString);
     end
  else
     begin
     TR4WMainForm.pnlUserInfo.Caption := '';
     end;

  //  RestorePreviousWindow;
end;

function RTTYInverse(InputString: string): string;

var
  Address                               : integer;

begin
  if InputString = '' then
     begin
     RTTYInverse := '';
     Exit;
     end;

  for Address := 0 to length(InputString) do
     begin
     case InputString[Address] of
       'E': InputString[Address] := '3';
       'A': InputString[Address] := '-';
       'S': InputString[Address] := ' ';
       'I': InputString[Address] := '8';
       'U': InputString[Address] := '7';
       'D': InputString[Address] := '$';
       'R': InputString[Address] := '4';
       'J': InputString[Address] := '''';
       'N': InputString[Address] := ',';
       'F': InputString[Address] := '!';
       'C': InputString[Address] := ':';
       'K': InputString[Address] := '(';
       'T': InputString[Address] := '5';
       'Z': InputString[Address] := '"';
       'L': InputString[Address] := ')';
       'W': InputString[Address] := '2';
       'H': InputString[Address] := '#';
       'Y': InputString[Address] := '6';
       'P': InputString[Address] := '0';
       'Q': InputString[Address] := '1';
       'O': InputString[Address] := '9';
       'B': InputString[Address] := '?';
       'G': InputString[Address] := '@';
       'M': InputString[Address] := '.';
       'X': InputString[Address] := '/';
       'V': InputString[Address] := ';';

       '3': InputString[Address] := 'E';
       '-': InputString[Address] := 'A';
       ' ': InputString[Address] := 'S';
       '8': InputString[Address] := 'I';
       '7': InputString[Address] := 'U';
       '$': InputString[Address] := 'D';
       '4': InputString[Address] := 'R';
       '''': InputString[Address] := 'J';
       ',': InputString[Address] := 'N';
       '!': InputString[Address] := 'F';
       ':': InputString[Address] := 'C';
       '(': InputString[Address] := 'K';
       '5': InputString[Address] := 'T';
       '"': InputString[Address] := 'Z';
       //{WLI-dup}            '(': InputString [Address] := 'L';
       '2': InputString[Address] := 'W';
       '#': InputString[Address] := 'H';
       '6': InputString[Address] := 'Y';
       '0': InputString[Address] := 'P';
       '1': InputString[Address] := 'Q';
       '9': InputString[Address] := 'O';
       '?': InputString[Address] := 'B';
       '@': InputString[Address] := 'G';
       '.': InputString[Address] := 'M';
       '/': InputString[Address] := 'X';
       ';': InputString[Address] := 'V';
     end;
     end;

  RTTYInverse := InputString;
end;

procedure UpdateK1EAStationInfo(Field: K1EAStationInfoFieldType;
  StationIDChar: AnsiChar;
  MessageString: ShortString {Str20});

var
  Freq                                  : LONGINT;
  {Index,} Result                         : integer;
  //TempString                            : Str20;
  Band                                  : BandType;
  Mode                                  : ModeType;

begin
  GetRidOfPostcedingSpaces(MessageString);
  ValChecked(MessageString, Freq, Result);

  if Result <> 0 then
     begin
     //{WLI}        SendMorse ('ooops');
   Exit;
     end;

  Band := NoBand;

  CalculateBandMode(Freq, Band, Mode);

  if Band = NoBand then
     begin
     Exit;
     end;

  if Field = Pass then
     begin
     K1EAMultiInfo[Band].PassFreq := Freq;
     end;

  if Field = Run then
     begin
     K1EAMultiInfo[Band].RunFreq := Freq;
     end;
end;

procedure WindInit;

//var
 // Band                                  : BandType;
 // Mode                                  : ModeType;
begin
  {
  for Band := Band160 to AllBands do
    for Mode := CW to Both do
    begin
      if MultiStatus[Band, Mode] <> nil then
        Dispose(MultiStatus[Band, Mode]);
      MultiStatus[Band, Mode] := nil;
    end;
    }
  MarkTime(TenMinuteTime.Time);
end;

procedure DispalayDupe;
begin
//  DispalayB4(SW_HIDE);
  (* CallWindowString itself, not @CallWindowString[1] -- see the note in
    uTelnet: the pointer form read past the end of a ShortString. *)
  QuickDisplay(SysUtils.Format(AnsiString(LclText(TC_ISADUPE)),
                               [CallWindowString]));
  if Settings.Operating.DupeCheckSound <> DupeCheckNoSound then
     begin
     DoABeep(ThreeHarmonics);
     end;
//  EscapeDeletedCallEntry := CallWindowString;
  tCleareCallWindow('dupe');
end;

procedure DispalayB4(nCmdShow: integer);
begin
  if tB4IndicatorPrevState = nCmdShow then Exit;
  tB4IndicatorPrevState := nCmdShow;
  ShowElement(mweQSOB4Status, nCmdShow <> SW_HIDE);
end;

procedure DispalayLogGridLines;
begin
  (* GRIDLINES ONLY. This also re-sized the log (CheckEditableWindowHeight),
    and SHOW GRIDLINES applies live, so a toggle snapped a log the operator
    had made taller back to the layout height. CreateMainWindow sizes the log
    once; the window's height owns it after that (2026-11-21). *)
  TR4WEditableLogSetGridLines(Settings.MainWindow.ShowGridlines);
end;

procedure DispalayNewMult(nCmndShow: integer);
begin
  if nCmndShow = tNewMultIndicatorPrevState then Exit;
  tNewMultIndicatorPrevState := nCmndShow;
  ShowElement(mweNewMultStatus, nCmndShow <> SW_HIDE);
end;

procedure DisplayLocalTime(Country: Word);
   { Local time for the country under the cursor: HH:MM plus a weekday tag.

     Was a cdecl wsprintf call through TF.Format into wsprintfBuffer -- a 4096
     byte AnsiChar buffer global to TF and shared by every routine that formats
     anything -- with the day tag read from a PAnsiChar table over in MainUnit.
     It is a plain string now, the tag lives in VC.DayTagArray beside the other
     translated tables, and this routine no longer touches the shared buffer.

     The label and goto went with it: the unknown-country case just leaves the
     string empty and falls through to the same assignment. }
var
   localTime                             : TDateTime;
   s                                     : string;
begin
   if tLocalTimePrevState = Country then
      begin
      Exit;
      end;
   tLocalTimePrevState := Country;

   s := '';
   if Country <> UNKNOWN_COUNTRY then
      begin
      (* SUBTRACTION, NOT A TIMEZONE CALL -- AND THAT IS WHAT IT ALWAYS WAS.

        This was GetSystemTime into a SYSTEMTIME, a zeroed
        TIME_ZONE_INFORMATION with only Bias set, and
        SystemTimeToTzSpecificLocalTime. It looked like a timezone conversion
        and was not: StandardDate and DaylightDate were left ZEROED, which is
        Win32's documented "this zone has no DST transitions" case, so the API
        computed local = UTC - Bias and nothing else.

        IT COULD NOT HAVE DONE MORE. The only input is
        CTY.ctyTable[Country].UTCOffset -- one fixed Smallint per DXCC entity,
        read from CTY.DAT as hours * 60 (uctydat: `r.UTCOffset :=
        PCharToInt(@b) * 60`). There is no zone name and no rule set anywhere
        in the data, so there is nothing a timezone database could be asked.

        The sign is unchanged and is not a guess: Win32 defines Bias as
        UTC = local + Bias, CTY.DAT's field is positive west of Greenwich, and
        the old code assigned one to the other directly. So local = UTC - Bias
        is the same arithmetic, spelled out.

        The zeroed-LOCAL failure case is gone with the call that could fail:
        there is no call left to fail. An unknown country still leaves s empty,
        which is the branch above. *)
      localTime := IncMinute(LocalTimeToUniversal(Now),
                             -ctyGetCountryUTCOffset(Country));

      { SysUtils.Format QUALIFIED: TF exports Format too, as a set of cdecl
        wsprintf overloads taking PAnsiChar, and which one a bare call binds to
        depends on use-order.

        DayOfWeek is 1..7 with Sunday = 1; the table is indexed from 0 as
        SYSTEMTIME.wDayOfWeek was, so the -1 is load-bearing. }
      s := SysUtils.Format('%.2d:%.2d %s',
                           [HourOf(localTime), MinuteOf(localTime),
                            DayTagArray[DayOfWeek(localTime) - 1]]);
      end;

   TR4WMainForm.pnlLocalTime.Caption := s;
end;


function BandMapEnable: boolean;
begin
  Result := tWindowsExist(tw_BANDMAPWINDOW_INDEX);
end;

procedure DisplayBandMap;
begin
  // Diagnostic: trace every entry into DisplayBandMap so we can see who
  // is calling and what state the gates are in.  Useful for tracking
  // down "bandmap clears unexpectedly" symptoms (issue: bandmap-startup-clear).
  // Booleans rendered as 0/1 via Ord() to avoid pulling SysUtils.BoolToStr
  // through this unit's tangled uses chain.
  logger.Trace('[DisplayBandMap] enter: ' +
               'BandMapEnable=%d, BandMapWindowExists=%d, ' +
               'BandMapBand=%d, BandMapMode=%d, ' +
               'BandMapAllBands=%d, BandMapAllModes=%d, ' +
               'BandMapDupeDisplay=%d, BandMapDisplayCQ=%d, ' +
               'BandMapMultsOnly=%d, WARCBandsEnabled=%d, VHFBandsEnabled=%d, ' +
               'FCount=%d',
    [Ord(BandMapEnable),
     Ord(tWindowsExist(tw_BANDMAPWINDOW_INDEX)),
     Ord(BandMapBand), Ord(BandMapMode),
     Ord(Settings.BandMap.AllBands),
     Ord(Settings.BandMap.AllModes),
     Ord(Settings.BandMap.DupeDisplay),
     Ord(Settings.BandMap.DisplayCQ),
     Ord(Settings.BandMap.MultsOnly),
     Ord(Settings.Bands.WarcEnabled),
     Ord(Settings.Bands.VhfEnabled),
     SpotsList.Count]);
  if not BandMapEnable then
     begin
     logger.Trace('[DisplayBandMap] exit: BandMapEnable=False');
     Exit;
     end;
  if not tWindowsExist(tw_BANDMAPWINDOW_INDEX) then
     begin
     logger.Trace('[DisplayBandMap] exit: bandmap window does not exist');
     Exit;
     end;
  // ASK WHOEVER IS SHOWING IT.  This used to be SpotsList.Display -- the
  // model reaching into a list box.  The band map is a form now and owns its
  // own painting; what crosses the seam is a request, not a control.
  if Assigned(BandMapRefresh) then
     begin
     BandMapRefresh;
     end;
  end;

(* WHICH RADIO A NEXT-ENTRY COMMAND IS FOR (issue 406). *)
type
  TNextEntryChoice = (neAsConfigured, neActive, neInactive);

var
  (* The entry each radio was last stepped to. Per radio, so alternating the
    _ACTIVE and _INACTIVE commands keeps both places; keyed by the radio, so
    it survives an SO2R swap. Made and freed with the unit. *)
  GStepAnchors: array[RadioType] of TBandMapStepAnchor;

(* WHICH LIST A STEP IS IN. A named list (an _ACTIVE or _INACTIVE command, or
  the inactive radio) is always its radio's band and mode; the map's own list is
  limited to one band or mode only when ALL BANDS or ALL MODES is off. One
  definition, used by the step and by NoteBandMapTune, so they cannot disagree. *)
function StepListKey(const aNamedList: boolean; const aBand: BandType;
                     const aMode: ModeType): integer;
var
  keyBand: integer;
  keyMode: integer;
begin
  keyBand := STEP_ANY;
  if aNamedList or (not Settings.BandMap.AllBands) then
     begin
     keyBand := Ord(aBand);
     end;
  keyMode := STEP_ANY;
  if aNamedList or (not Settings.BandMap.AllModes) then
     begin
     keyMode := Ord(aMode);
     end;
  Result := BandMapListKey(keyBand, keyMode);
end;

(* A SPOT TUNED BY THE OPERATOR (issue 494). The next step starts after it,
  as it does after an entry the command tuned to. The row is not known here and
  is only used in beam order when the entry has since gone, so it is -1. *)
procedure NoteBandMapTune(const aSpot: TSpotRecord; const aRadio: RadioType;
                          const aInactiveRadio: boolean);
var
  band: BandType;
  mode: ModeType;
begin
  band := aSpot.FBand;
  mode := aSpot.FMode;
  if aInactiveRadio then
     begin
     mode := InactiveRadioPtr.ModeMemory;
     end;
  GStepAnchors[aRadio].Remember(aSpot.FFrequency, string(aSpot.FCall), -1,
                                StepListKey(aInactiveRadio, band, mode));
end;

(* STEP TO THE NEXT ENTRY AS THE BAND MAP SHOWS IT (issue 406).

  NEXTBANDMAP used to walk the stored spot list, which is in frequency order
  and unfiltered, so with the map in beam order -- or filtered -- it jumped
  about. It asks the spot store for the list the map's own filters and order
  produce (StepSpots) and uBandMapOrder.NextStepRow picks the row.

  Which radio and which list:
    NEXTBANDMAP           as ever, the inactive radio with QSY INACTIVE RADIO
                          in two radio mode, else the active radio. Inactive:
                          that radio's band and mode. Active: whatever the map
                          is showing.
    NEXTBANDMAP_ACTIVE    the active radio, its band and mode.
    NEXTBANDMAP_INACTIVE  the inactive radio, its band and mode.

  A named radio's band and mode hold even with ALL BANDS or ALL MODES on, and
  the map is switched to them. THE LIST IS BUILT FOR THAT BAND, not read back
  from the map: the radio polls also move the map's band and mode.

  The window need not be open. Main thread. *)
procedure StepBandMap(const aChoice: TNextEntryChoice);
var
  toInactive: boolean;
  namedList: boolean;
  radio: RadioType;
  band: BandType;
  mode: ModeType;
  indexes: array of integer;
  rows: array of TSpotRecord;
  frequencies: array of integer;
  calls: array of string;
  shownLimit: integer;
  count: integer;
  next: integer;
  i: integer;
  listKey: integer;
  Spot: TSpotRecord;
  choice: TSpotTuneRadio;
  refused: boolean;
begin
  TempSpot.FBand := NoBand;
  BMp := 0;
  if SpotsList.Count = 0 then
     begin
     Exit;
     end;

  toInactive := (aChoice = neInactive) or
                ((aChoice = neAsConfigured) and
                 Settings.So2r.QsyInactiveRadio and Settings.So2r.TwoRadioMode);
  namedList := toInactive or (aChoice = neActive);

  if toInactive then
     begin
     radio := InActiveRadio;
     band := InactiveRadioPtr.BandMemory;
     (* ITS OWN MODE (NY4I, 2026-11-29). The active radio's mode was used
       with the inactive radio's band. *)
     mode := InactiveRadioPtr.ModeMemory;
     end
  else
     begin
     radio := ActiveRadio;
     if namedList then
        begin
        band := ActiveBand;
        mode := ActiveMode;
        end
     else
        begin
        band := BandMapBand;
        mode := BandMapMode;
        end;
     end;

  (* NOTHING REPORTED YET: switching the map to these would blank it (the
    poller refuses them for the same reason). *)
  if (band = NoBand) or (mode = NoMode) then
     begin
     logger.Info('[NEXTBM] no band or mode to step: band=%d mode=%d inactive=%d',
                 [Ord(band), Ord(mode), Ord(toInactive)]);
     Exit;
     end;

  if namedList then
     begin
     SetBandMapBandMode(band, mode, 'next band map entry');
     SpotsList.RequestRepaint;
     end;

  shownLimit := 0;
  if Assigned(BandMapShownLimit) then
     begin
     shownLimit := BandMapShownLimit();
     end;

  SetLength(indexes, SpotsList.Count + 1);
  count := SpotsList.StepSpots(indexes, band, mode, namedList, shownLimit);

  (* COPIES, as the map's own snapshot takes: tuning can add a spot, which
    renumbers the store. *)
  SetLength(rows, count);
  SetLength(frequencies, count);
  SetLength(calls, count);
  for i := 0 to count - 1 do
     begin
     rows[i] := SpotsList.Get(indexes[i]);
     frequencies[i] := rows[i].FFrequency;
     calls[i] := string(rows[i].FCall);
     end;

  listKey := StepListKey(namedList, band, mode);

  next := NextStepRow(frequencies, calls, GStepAnchors[radio],
                      Settings.BandMap.SortByBeamHeading, listKey);
  if next < 0 then
     begin
     logger.Info('[NEXTBM] no entry to step to: band=%d mode=%d named=%d',
                 [Ord(band), Ord(mode), Ord(namedList)]);
     Exit;
     end;

  Spot := rows[next];
  (* REMEMBERED BEFORE THE TUNE: an entry the in-band lockout refuses must not
    be offered again on the next press. *)
  GStepAnchors[radio].Remember(Spot.FFrequency, calls[next], next, listKey);
  logger.Info('[NEXTBM] CALL = %s Freq = %d, row %d of %d, band=%d mode=%d inactive=%d',
              [string(Spot.FCall), Spot.FFrequency, next + 1, count, Ord(band),
               Ord(mode), Ord(toInactive)]);

  choice := strNamed;
  if aChoice = neAsConfigured then
     begin
     choice := strBySettings;
     end;
  TuneToSpot(Spot, radio, choice, refused);
  (* A refused tune changes nothing, the call being typed included. *)
  if toInactive and (not refused) then
     begin
     PutCallToCallWindow(OnDeckCall);
     end;
end;

procedure NextBandMapEntry;
begin
  StepBandMap(neAsConfigured);
end;

procedure NextBandMapEntryActive;
begin
  StepBandMap(neActive);
end;

procedure NextBandMapEntryInactive;
begin
  StepBandMap(neInactive);
end;

procedure InitStepAnchors;
var
  radio: RadioType;
begin
  for radio := Low(RadioType) to High(RadioType) do
     begin
     GStepAnchors[radio] := TBandMapStepAnchor.Create;
     end;
end;

procedure FreeStepAnchors;
var
  radio: RadioType;
begin
  for radio := Low(RadioType) to High(RadioType) do
     begin
     FreeAndNil(GStepAnchors[radio]);
     end;
end;

procedure BMFirst;
begin
   BMp := 0;
   if Assigned(BandMapSelectTop) then
      begin
      BandMapSelectTop;
      end;
end;


procedure tDisplayAutoCQStatus;
var
  ID                                    : Str10;
begin
  FillChar(ID, SizeOf(ID), 0);
  ID := KeyId(AutoCQMemory);
  SetTextInQuickCommandWindow(SysUtils.Format(AnsiString(LclText(TC_REPEATING)), [ID, Settings.Cq.AutoDelay]));
end;


procedure tDispalyOnAirTime;
var
d              : QWord;
//OperatingTime                        : integer;
 // PreviousQSOTime                       : TQSOTime;
 // Switch : boolean;

 begin
  if (CallWinKeyDown) and (not Begin_QSO) then              // 4.115.3   dont start timeer until first entry
     begin
     Begin_QSO := True;
     StartCPU := GetTickCount64;
     end;

if (T2 > 0)  then
   begin
   d := GetTickCount64;
    if (d div 1000) mod 2 = 0 then
       begin
       TR4WMainForm.pnlOnAirTimeCounter.Caption := MillisecondsToFormattedString(d - StartCPU, False);     //  4.115.3
       end;
   end
   else
      begin
      TR4WMainForm.pnlOnAirTimeCounter.Caption :=
         MillisecondsToFormattedString(0, False)
      end
end;


procedure tDispalyTimeFromLastQSO;      // n4af 4.35.5
{ Try keying on tElapsedTimeFromLastQSO.
Procedure modified by N4AF to also display total OFF TIME.
If it total elapsed drops, enter was pressed so
 save into var d2 contents of tElapsedTimeFromLastQSO on procedure exit to compare to value on entry.
set Constant T1 to length of break time
normally onairtime = elapse since firstTR4WMainForm.pnlOnAirTimeCounter.Caption := MillisecondsToFormattedString(Windows.GetTickCount-StartCPU, False);  qso. But when elapsed > break, we must save the elapsed time and
subtract break time from it.
Then when elapsed next drops below break length, add saved elapsed to current elapsed.
}
var
  d                                    : QWord;
  k                                    : QWord;
  //l                                    : Cardinal;
  //TimeDifference                       : Integer;
 //n4af 4.35.5
 begin
 // 4.115.2 remove commented code below
 begin
 T2 := tElapsedTimeFromLastQSO;  // T2 = initial elapsed
 Start := True;
 end;

  d := GetTickCount64 - T2;
 //d := a;
 k := GetTickCount64 - tElapsedTimeFromLastQSO;     // time from last qso

  if (k div 1000) mod 2 = 0 then         // if 5 seconds elapsed
     begin
     TR4WMainForm.pnlLastQSOTime.Caption := MillisecondsToFormattedString(k, False);     // display elapsed since last qso
     end;
     tDispalyOnAirTime;
end;

procedure tDispalyMyComputerID;
begin
  TR4WMainForm.pnlComputerID.Caption := CharBufferText([Settings.Computer.Id]);
end;

procedure tDispalyPaddleAndFootSwitchStatus;
var
  TempBool                              : LongBool;
begin

  if not DoingPaddle then TempBool := False else TempBool := True;
 // Windows.EnableWindow(wh[mwePaddle], TempBool); //n4af 4.36.7

  if not tDoingFootSwitchEnable then TempBool := False else TempBool := True;
  EnableElement(mweFootSwitch, TempBool);
end;

procedure tDisplayCQTotal;
begin
  TR4WMainForm.pnlCQTotal.Caption := SysUtils.Format(AnsiString(LclText(TC_CQTOTAL)), [tRestartInfo.riCQTotalCounter]);
end;

function CQLabel(Callsign: CallString): boolean;
begin
  Result := False;
  if length(Callsign) < 3 then Exit;
  if (Callsign[1] = 'C') and (Callsign[2] = 'Q') and (Callsign[3] = '/') then
     begin
     Result := True;
     end;
end;


procedure tSetStartStopBandMode;
begin
  if Settings.BandMap.AllBands then
     begin
     if Settings.Bands.VhfEnabled then
        begin
        StartBand := Band160;
        StopBand := Band2;
        end
     else
        begin
        StartBand := Band160;
        StopBand := Band12; // Band12 comes after Bands160-10
        end;
     end
  else
     begin
     StartBand := BandMapBand;
     StopBand := BandMapBand;
     end;

  if Settings.BandMap.AllModes then
     begin
     StartMode := CW;
     StopMode := Phone;
     end
  else
     begin
     StartMode := BandMapMode;
     StopMode := BandMapMode;
     end;

end;

procedure DisplayCountryInformation(FileName: Str80; Call: CallString);

{ This procedure will go search through the file specified and if it
  finds an entry with the country ID for the callsign indicated, it
  will display the data contained after that line, until the next blank
  line if found (up to five lines).  The information will be displayed
  in the editable log window. }

//var
  //FileRead                              : Text;
  //CountryID                             : Str20;
  //FileString                            : Str80;
  //WhereY                                : integer;
begin
end;


{ Lazily created, so the headless /EXPORT path -- which boots the contest,
  writes the files and halts before any GUI -- never constructs a timer it
  cannot run. }

(* D7's rule, in uMinitour: the tour's minute is the UTC minute mod the
  duration; the bar is that fraction full, and the first minute of a tour runs
  the marquee instead. The readout's text is TC_NEWTOUR ("New tour 4/10"). *)
procedure DisplayTourDuration;
var
  position                              : integer;
begin
  if not MinitourRowShown(Settings.Contest.MinitourDuration) then
     begin
     Exit;
     end;
  position := MinitourPosition(UTC.wMinute, Settings.Contest.MinitourDuration);
  ShowTourProgress(position, Settings.Contest.MinitourDuration,
                   MinitourStarts(position));
  SetTourDurationText(SysUtils.Format(AnsiString(LclText(TC_NEWTOUR)),
                                      [position, Settings.Contest.MinitourDuration]));
end;

procedure ShowTourDuration;
begin
  if not MinitourRowShown(Settings.Contest.MinitourDuration) then
     begin
     Exit;
     end;
  DisplayTourDuration;

  if MinitourStarts(MinitourPosition(UTC.wMinute, Settings.Contest.MinitourDuration)) then
     begin
     if Settings.DupeSheet.AutoReset then
        begin
        tClearDupesheet;
        end;
     if Settings.DupeSheet.AutoReset and Settings.Mult.SheetAutoReset then
        begin
        tClearMultsheet; // 4.52.11
        end;
     end;
end;

procedure UpadateMainWindow;
begin
  (* The form repaints itself; InvalidateRect on the cached handle was
    a Win32 call standing in for one property-level method. *)
  TR4WMainForm.Invalidate;
end;

procedure RefreshMainWindowColors;
var
  e: TMainWindowElement;
begin
  // TWO KINDS OF ELEMENT, and only one of them repaints from TWindows.
  //
  // An ordinary element reads tr4wColorsArray[TWindows[e].mweColor] while it is
  // PAINTING (MainUnit ~8470), so invalidating is all it needs.  A LIST VIEW
  // does not: CreateListView pushes the colours into the control with
  // ListView_SetTextBkColor and friends, and the control keeps its own copy.
  // Repainting one redraws it in the colours it was given at creation, which is
  // why changing a colour appeared to do nothing until the next start
  // (NY4I, 2026-08-22).
  //
  // RECORDED AT CREATION, not asked of Windows.  The first version of this
  // called GetClassNameA and compared against 'SysListView32' -- a magic Win32
  // class name and a new Win32 call, added on the day we agreed to stop adding
  // Win32 surface (NY4I, 2026-08-22: "it looks windows-like").  CreateListView
  // already knows which elements it made; having it say so costs nothing, works
  // on any widgetset, and cannot drift.
  (* THE FORM, NOT ITS HANDLE. This asked whether tr4whandle was 0 to mean
    "the main window does not exist yet" -- true, but indirect, and it goes on
    to call TR4WMainForm.Invalidate, which is what would actually fault. Ask
    the thing that would fault. *)
  if TR4WMainForm = nil then
     begin
     Exit;      // startup, before the main window exists
     end;

  (* THE LIST-VIEW COLOUR PASS IS GONE, because it could not run.

    ListViewElements was filled by exactly one statement -- Include(...) --
    inside MainUnit.CreateListView, and CreateListView had no caller. The
    set was therefore always empty and this loop always did nothing.

    The main window has no Win32 list view left: the log is a TLogGrid and
    the elements are TElementPanels, both of which paint from their own
    Color. The SERVER logs list view is a different routine entirely
    (CreateEditableLog) and is unaffected. *)

  // A THIRD KIND, for the same reason as the list views: the call and exchange
  // fields are LCL TEdits and paint from their own Color / Font.Color, so a
  // changed palette has to be handed to them too.  So do the forty-two
  // elements, which stopped being painted by DrawWindows on 2026-08-24.
  RefreshEntryFieldColors;
  RefreshMainWindowElementColors;

  (* The function keys are a window of their own; closed, it asks for its colors
    as it opens. *)
  if TR4WFunctionKeysForm <> nil then
     begin
     TR4WFunctionKeysForm.ApplyDrawnColors(nil);
     end;

  (* The form repaints itself; InvalidateRect on the cached handle was
    a Win32 call standing in for one property-level method. *)
  TR4WMainForm.Invalidate;
end;

procedure UpadateAutoSend;
begin
  AutoSendEnable := Settings.Cw.AutoSendCharacterCount > 0;
  DisplayAutoSendCharacterCount;
end;


initialization
  WindInit;
  (* THE CODE SPEED READOUT, DRAWN ON THE MAIN THREAD (issue #108).  A thread
    that changes CodeSpeed requests mtCodeSpeedDisplay instead of calling
    DisplayCodeSpeed, which assigns pnlCodeSpeed.Caption. *)
  RegisterMainThreadJob(mtCodeSpeedDisplay, @DisplayCodeSpeed);
  InitStepAnchors;

finalization
  FreeStepAnchors;
end.
