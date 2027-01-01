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

unit PostUnit;
{$I ..\tr4w.inc}

{$IMPORTEDDATA OFF}

interface

uses
  uContestBase,    (* TContestBase, TSentExchange -- StatedExchangeAtSetUp *)
  uCallSignRoutines,
  uCTYDAT,
  LogDom,
  uCallsigns,
  LogK1EA,
  utils_text,
  utils_file,
  sysutils,
  StrUtils,
  Classes,
  Tree,
  Version,
  VC,
  // Help,
  uMults,
  uADIF,
  LogEdit,
  TF, uWarningBox,
  LogWind,
  // Country9,
  LogDupe,
  LogStuff,
  LogGrid,
  ZoneCont,
  (* Messages declared nothing this unit uses (2026-09-08). *)
  LogCW, // 4.53.2
  LCLType,
  uCabrilloFormat,
  // tCabrilloFreqString / tCabrilloModeString + per-field formatters (extracted from this unit, see uCabrilloFormat.pas)
  uSuperCheckPartialFileUpload,
  uTR4WStrings, uQsoMyFacts;

(* Shared by the file exporter and live external delivery. Runs on the main
   thread: the contest owns interpretation, the destination owns encoding. *)
function EmitContestSpecificTailForExport(const rec: ContestExchange;
   const aMyFacts: TQsoMyFacts; const aSentExchange: AnsiString): string;

function ADIFContactForExternal(const rec: ContestExchange;
   const aMyFacts: TQsoMyFacts; const aSentExchange: AnsiString): string;

type
  RateSheetType = array [ 1 .. 3, 0 .. 23, BandType, CW .. Both ] of integer;
  RateSheetPointer = ^RateSheetType;

  ReportEntryArray        = array [ 0 .. 500 ] of Str20;
  ReportEntryArrayPointer = ^ReportEntryArray;

type
  MultCountryTotalRecordType = record
    FirstCall: CallString;
    TotalQSOs: integer;
  end;

type
  CountryMultiplierArray = array [ Band160 .. Band10, 0 .. MaxCountries - 1 ]
     of MultCountryTotalRecordType;

type

  PLEFTONBIStateType = record
    LastBand: BandType;
    LastMode: ModeType;
    LastDateString: Str20;
    LastTimeString: Str80;
    LastHourIndex: integer;
    DoingBreak: boolean;
    BandsThisMinute: array [ BandType ] of boolean;
  end;

type

  HourTotalsRecord = record
    HourName: string[ 2 ];
    QSOs: array [ BandType, ModeType ] of integer;
    QSOPoints: array [ BandType, ModeType ] of integer;
    Mults: array [ BandType, ModeType ] of integer;
    Minutes: array [ BandType, ModeType ] of integer;
  end;

  LogHourTotalArray        = array [ 0 .. 49 ] of HourTotalsRecord;

  (* WHERE THE SUMMARY SHEET'S RECORDS COME FROM: the next record into aQso,
     False at the end -- uLogSource.LogSourceNext's shape, which is what
     CalculateTotals hands TallySummaryTotals. A test hands its own. *)
  TSummaryRecordReader = function( out aQso: ContestExchange ): boolean;

type
  QTCEntryRecord = record
    Time: CallString;
    Call: CallString;
    Number: CallString;
  end;

  QTCEntryArrayType = array [ 0 .. 9 ] of QTCEntryRecord;
  QTCEntryArrayPtr  = ^QTCEntryArrayType;
  {
    type
    CabrilloStringType =
    (
    csRSTZone,
    csRSTQSONumber,
    csDummy
    );
  }
function GetMyExchangeForExport: string;

(* THE ADIF COUNTY A ROVER'S PLACE LIES IN, in the active contest --
  'HI,Hawaii' for KOH, 'GA,Appling' for APPL -- or '' when the place is no
  county the contest's ADIF export knows. my_county of a QSO sent while
  roving (issues 133 and 87): the SAME rule as the worked station's CNTY
  (ADIFCountyOfQSO, below), so the two cannot disagree. *)
function RoverPlaceADIFCounty( const aPlace: string ): string;

(* The worked station's CNTY by the same rule, asked of the record's own contest. The
  ADIF import turns it around (uCountyLegs, issue 541). *)
function RecordWorkedADIFCounty( const rec: ContestExchange ): string;

(* OUR STATION FOR A QSO SENT FROM ONE OF THE PARTY'S OWN UNITS (log schema
  13, NY4I 2026-11-20: "since I said I was in state", my_state is the host
  state). aPlace is the unit sent -- the rover's place, or an in-state
  station's MY STATE as sent (KIN, ALB, KOH). When the active contest names
  a host state for it (its own ADIFCountyState: NY, HI, a Prairies
  province), aFacts gets SentUnit = the unit, State = that state and County
  = the unit's ADIF county ('' where the party has none) and the answer is
  True. Otherwise aFacts is untouched: a two-letter state, DX, a contest
  that is no party. *)
function ApplyPartyUnitToMyFacts( const aPlace: string;
                                  var aFacts: TQsoMyFacts ): boolean;

function EDIContestName(const aSessionName: string; aContest: TContestHandle): string;
procedure ExportToEDI;
procedure ExportToEDIByBand( Band: BandType );
procedure ExportToADIF;
procedure ExportToCSV; // n4af 04.30.3
procedure ExportTo3830Scores;
procedure PrintQSOsByCountry;
function GenerateCountryMultiplierTotals: boolean;
procedure QSOsByCountryByBand;
procedure ContinentReport;
function CheckLog: boolean;
procedure CheckTimeOnByBand( LastHour: integer );
procedure FinishOutLastHour;
procedure PrintHourTotals;
function GenerateAllTotalsPerHour: boolean;
procedure ScoreByHour;
// function DetermineNumberOfQTCs: integer;
function CalculateTotals: boolean;
(* THE SUMMARY SHEET'S COUNTS -- RawQSOTotals, PostQSOTotals, QSOPointTotals,
   TimeSpentByBand and the contest dates -- zeroed, then tallied over every
   record aNext yields. CalculateTotals' body, over the log; exported for its
   pin (uTestContestTotals), which hands it records directly. *)
procedure TallySummaryTotals( aNext: TSummaryRecordReader );
(* DOES A GAP BETWEEN TWO QSOs COUNT AS OPERATING TIME? -- CalculateTotals'
   rule, exported for its pin (uTestContestUI). At most the contest's
   MinimumOffTimeMinutes counts; a longer gap is off time. *)
function GapIsOperatingTime( aGapSeconds: integer;
                             aMinimumOffTimeMinutes: integer ): boolean;
(* ONE LINE OF THE SUMMARY SHEET'S BAND TABLE (issue 177). The header's column
   names end on the same character as the numbers under them, so the table
   reads in the fixed-pitch preview; SUMMARY_TABLE_HEADER is laid out against
   this format and uTestContestTotals pins the two together. *)
const
  SUMMARY_TABLE_HEADER = '  BAND     Raw QSOs    Valid QSOs   Points';
function SummaryTableRow( const aBand, aMode: string;
                          aRaw, aValid, aPoints: integer ): AnsiString;
procedure SummarySheet;
procedure CreateCabrilloFile;
(* THE RECEIVED QTH A CABRILLO QSO LINE CARRIES -- the text as logged, or the
  domestic multiplier it resolved to. See the body. *)
function CabrilloReceivedQTH( aCountsDomesticMultiplier: boolean;
                              const aQso: ContestExchange ): string;
(* THE PROGRAM AND ITS SITE, as the 3830 report and the summary sheet credit
  them: 'TR4W v.<n> https://tr4w.net'. See the body. *)
function SoftwareCredit: string;
procedure CheckForNewContestDate( Date: TQSOTime );

procedure WriteADIFField( sFieldName: string; sFieldValue: string );
function DeleteRepeatedSpaces( const s: string ): string;

procedure WriteTitleBlockToSummarySheet;

procedure WriteScoreInformationToSummarySheet;

(* The export writers (issue 313): the new file is a .partial that replaces the
  old one only when every write worked, and the operator is told when it did not.
  Between Open and Close, write with utils_file's sWriteFile / sWriteFileFromString
  to tReportFileWrite. Close(False) abandons the file silently. *)
function OpenExportFileNamed( const aName: string ): boolean;
function CloseExportFile( aKeep: boolean ): boolean;

(* THE CABRILLO HEADER: aCallsign on its CALLSIGN line, aClaimedScore on its
  CLAIMED-SCORE line. CreateCabrilloFile reads the score once, so every file
  of a split export claims the same whole-log score (issues 133 and 87). *)
function tGenerateSummaryPortionOfCabrilloFile( const aCallsign: string;
                                                aClaimedScore: LONGINT ): boolean;
(* THE CABRILLO QSO LINES. aOnePlace False: every row, each line with its own
  call, as always. True: only the rows sent from aPlace (one activation --
  uCabrilloActivation), every line with aCall. *)
function tGenerateLogPortionOfCabrilloFile( aOnePlace: boolean;
                                            const aPlace, aCall: string ): boolean;
procedure tFirstCallInEachCountry;
procedure SetTransmittersIdentifiers;
procedure tFirstCallInEachZone;
procedure PrintFirstCountryMultiplierCallsigns;
function GenerateZoneMultiplierTotals: boolean;
procedure PrintFirstZoneMultiplierCallsigns;
procedure ZoneReport;
procedure BandChangeReport;
procedure MakeReportFileName( const ShortFileName: string );
procedure MakeNotesList;
function GoodLookingQSO: boolean;

(* THE EXCHANGE THE OPERATOR IS ABOUT TO SEND on aMode and aBand, stated by
  the active contest (issue 355); '' where it cannot be stated simply. *)
function SessionSentExchangeDisplayText(aMode: ModeType; aBand: BandType): string;

(* THE QTH TO PASS ON AFTER aQso -- the one rule, for the session and for both
  exports (TContestBase.PassesOnReceivedQTH). A contact that gave a QTH
  replaces aLast; a deleted one, a note, or a contact that gave none does not. *)
procedure NoteQTHReceived(const aQso: ContestExchange; var aLast: string);

(* THE QTH RECEIVED IN THE CONTACT BEFORE THE ONE WITH THESE IDS, among aRows in
  log order. A contact not among them is the next one, so the answer is then the
  newest QTH received. *)
function QTHReceivedBeforeIn(const aRows: array of ContestExchange;
                             aQSOID1, aQSOID2: Cardinal): string;

(* WHAT THE OPERATOR PASSES ON IN THE NEXT CONTACT, for the CW character '('.
  aPassesOn is False in every contest that passes nothing on. *)
function SessionQTHPassedOn(out aPassesOn: boolean): string;

(* THE SAME EXCHANGE AS A MESSAGE HOLDS IT -- what {EXCHANGE} stands for
  (issue 577): '5NN #' where the window shows '5NN 123'. *)
function SessionSentExchangeMessageText(aMode: ModeType; aBand: BandType): string;

(* THE SAME, NOT YET WRITTEN OUT, with the report it goes out with (5NN on CW).
  nil with no contest; else the caller frees it. *)
function SessionSentExchange(aMode: ModeType; aBand: BandType;
                             out aReport: string): TSentExchange;

(* WHAT aContest STATES A STATION SENDING aState SENDS, for set-up and for the
  notice that compares two set-ups. The caller frees it. *)
function StatedExchangeAtSetUp(aContest: TContestBase; const aState: string): TSentExchange;

(* WHAT {MY_STATE}, {MY_CLASS} AND THE REST KEY: our own value, by the word's
  name (uMessageText.MESSAGE_TOKEN_MY_...). {MY_STATE} is our state in
  every contest. {MY_CNTY} is our county in the QSO party of our own state, where
  MY STATE holds it, and '' anywhere else (issue 561). Both are the configured
  station's, also while roving: the place a rover sends now is {ROVERQTH} or '&',
  and is in {EXCHANGE}. *)
function StationWordText(const aWord: string): string;

(* WHAT WE SENT IN ONE QSO, as its contest states it (TContestBase.SentExchange,
  issue 577), from the station half every exporter hands the contest: the
  session's, overlaid by what the row recorded and by the place a rover sent
  from. Callers ask uExchangeBuilder, which knows an imported row too. *)
function SentExchangeOfQSO(const aQso: ContestExchange;
                           const aFacts: TQsoMyFacts;
                           aWithCall: boolean): string;
// function CorrectContestExchange: boolean;

var
  (* tShowFrequencyinLog is gone (2026-09-12) --
    Settings.Log.ShowFrequency. *)
  // Was false but Howie confirmed it should be true de NY4I 9 AUG 2020
  Radio1IDs: Str10;
  // Radio2ID                              : Char = #0;
  RateSheet: RateSheetPointer;

  TempRXData: ContestExchange;

  CABRILLO_RST_SEND: array [ 0 .. 3 ] of Char;
  CABRILLO_RST_RCVD: array [ 0 .. 3 ] of Char;
  CABRILLO_MYEX: string; // Issue #998: was array[0..63] of Char
  CABRILLO_HISEX: string; // Issue #998: was array[0..63] of Char

  ADIF_FREQ_STRING: array [ 0 .. 15 ] of Char;

  tReportsFilename: FileNameType;
  tReportFileWrite: TFileHandle;   (* utils_file's -- see TFileHandle *)
  (* SET WHEN AN EXPORT COULD NOT BE WRITTEN (issue 313), for the headless
    /EXPORT's exit code. Never cleared by the exporters. *)
  LastExportFailed: boolean = False;
  (* THE PATH THE PREVIEW WINDOW SHOWS -- a string, not a pointer into
    tReportsFilename. It was a PAnsiChar aimed at that buffer, so the two were
    the same bytes and whoever wrote the buffer next silently changed what the
    preview would open. *)
  PreviewFileNameAddress: string;
  PreviewFileIsCabrillo: boolean;

  CountryMultTotals: CountryMultiplierArray;  (* the reports' tally -- a module array, zeroed by each report's Generate; was a New/Dispose heap block *)
  TotalLogQSOs: Cardinal;
  ReportsFilename: ShortString;

  ReportFileWrite: Text;
  LOGDATFileWrite: ShortString;
  Precedence, Check, section, Power, NameInFile, QTH: Str40;
  Overlay: Str20;
  NameFileDirectory: Str40;
  NumberDates: integer;
  ContestDates: array [ 0 .. 10 ] of TQSOTime;

  QSOPointTotals: array [ BandType, CW .. Both ] of integer;
  RawQSOTotals: array [ BandType, CW .. Both ] of integer;
  PostQSOTotals: array [ BandType, CW .. Both ] of integer;
  (* THE QTCs THE SUMMARY SHEET REPORTS, BY DIRECTION (issue 182) -- one
    record per QTC, counted by TallySummaryTotals; a deleted one is not. *)
  SummaryQTCsSent: integer;
  SummaryQTCsReceived: integer;
  {
    PrefixTotals                          : array[BandType, CW..Both] of Word;
    ZoneTotals                            : array[BandType, CW..Both] of Word;
    DomesticTotals                        : array[BandType, CW..Both] of Word;
    DXTotals                              : array[BandType, CW..Both] of Word;
  }
  // Header                                : Str80;

  LogHourTotals: LogHourTotalArray;  (* Score by hour's tally -- zeroed by GenerateAllTotalsPerHour; was a New/Dispose heap block *)

  // NumberDates       : integer;
  NumberLogHours: integer;

  PhoneUsed: boolean;
  PLeftOnBiState: PLEFTONBIStateType;

  CallSignLength: integer;
  Contest: TContestHandle;   (* the active contest -- a registry handle since Q108 S2 *)

  NumberExchangeElementsToRecord: integer;
  ReverseExchangeNumber: boolean;

  PreviousName: Str20; { Used for Interent Sprint }

  QTCEnable: boolean;

  ReceivedCallCursorPosition: integer;
  ReceivedQSONumberLength: integer;
  RSTIsPartOfTheExchange: boolean;

  SentDataLength: integer;
  SniffForTransmitter: boolean;
  SentInformation: Str40;
  SentQSONumberLength: integer;

  SuppressRST: boolean;

  QTCList: QTCEntryArrayPtr;

const
  CabrilloVersion = '3.0';

  // NumberOperatorCategories              = 3;
  // NumberBandCategories                  = 13;
  // NumberPowerCategories                 = 3;
  // NumberModeCategories                  = 4;
  NumberOverlayCategories     = 6;
  NumberAssistedCategories    = 2;
  NumberStationCategories     = 11;
  NumberTimeCategories        = 4;
  NumberTransmitterCategories = 5;
  NumberCertificateCategories = 2;
  NumberSections              = 81;

  { OperatorCategory                      : array[0..NumberOperatorCategories - 1] of PChar = (
    'SINGLE-OP',
    'MULTI-OP',
    'CHECKLOG');
  }
  TimeCategory: array [ 0 .. NumberTimeCategories - 1 ] of string =
     ( '6-HOURS', '8-HOURS', '12-HOURS', '24-HOURS' );

  TransmitterCategory: array [ 0 .. NumberTransmitterCategories - 1 ]
     of string = ( 'ONE', 'TWO', 'LIMITED', 'UNLIMITED', 'SWL' );
  {
    AssistedCategory                      : array[0..NumberAssistedCategories - 1] of PChar = (
    'NON-ASSISTED',
    'ASSISTED'
    );
  }
  StationCategory: array [ 0 .. NumberStationCategories - 1 ] of string =
     ( 'DISTRIBUTED', 'FIXED', 'MOBILE', 'PORTABLE', 'ROVER', 'ROVER-LIMITED',
     'ROVER-UNLIMITED', 'EXPEDITION', 'HQ', 'SCHOOL', 'EXPLORER' );
  {
    BandCategory                          : array[0..NumberBandCategories - 1] of PChar = (
    'ALL',
    '160M',
    '80M',
    '40M',
    '20M',
    '15M',
    '10M',
    '6M',
    '2M',
    '222',
    '432',
    '902',
    '1.2G'
    );

    PowerCategory                         : array[0..NumberPowerCategories - 1] of PChar = (
    'HIGH',
    'LOW',
    'QRP');

    ModeCategory                          : array[0..NumberModeCategories - 1] of PChar = (
    'CW',
    'RTTY',
    'SSB',
    'MIXED');
  }
  OverlayCategory: array [ 0 .. NumberOverlayCategories - 1 ] of string =
     ( 'CLASSIC', // n4af 4.35.4
     'ROOKIE', 'TB-WIRES', 'YOUTH', 'NOVICE-TECH', 'YL' );

  Certificate: array [ 0 .. NumberCertificateCategories - 1 ] of string = (
     // N4AF 37.0.1
     'YES', 'NO' );

  // tCabrilloFreqString and tCabrilloModeString moved to uCabrilloFormat.pas
  // (see this unit's interface uses clause).  The arrays are still referenced
  // by LOGContactToUDP in logsubs2.pas, which now also `uses uCabrilloFormat`.
  {
    tARRLVESections                       : array[0..NumberSections - 1] of PChar = (
    'AB',
    'AK',
    'AL',
    'AR',
    'AZ',
    'BC',
    'CO',
    'CT',
    'DE',
    'DX',
    'EB',
    'EM',
    'ENY',
    'EP',
    'EW',
    'GA',
    'IA',
    'ID',
    'IL',
    'IN',
    'KS',
    'KY',
    'LA',
    'LAX',
    'MAR',
    'MB',
    'MDC',
    'ME',
    'MI',
    'MN',
    'MO',
    'MS',
    'MT',
    'NC',
    'ND',
    'NE',
    'NFL',
    'NH',
    'NL',
    'NLI',
    'NM',
    'NNJ',
    'NNY',
    'NTX',
    'NV',
    'NWT',
    'OH',
    'OK',
    'ON',
    'OR',
    'ORG',
    'PAC',
    'PR',
    'QC',
    'RI',
    'SB',
    'SC',
    'SCV',
    'SD',
    'SDG',
    'SF',
    'SFL',
    'SJV',
    'SK',
    'SNJ',
    'STX',
    'SV',
    'TN',
    'UT',
    'VA',
    'VI',
    'VT',
    'WCF',
    'WI',
    'WMA',
    'WNY',
    'WPA',
    'WTX',
    'WV',
    'WWA',
    'WY');
  }
implementation

uses
  Math,                    // Max, the serial width floor (issue 91)
  uAppPaths,               (* LogOutputFilePath -- exports\ and reports\ *)
  uQTCSeries,              (* QTCRecordCounts -- Cabrillo QTC lines, summary *)
  uEmbeddedTranslations,   // ActiveUILanguage -- see CabrilloLanguageTag
  uSettingsModel,          // Settings.My -- the station's own facts
  uCabrilloHeader,   // the Cabrillo header, from settings\tr4w.json not tr4w.ini
  uWSJTXReport,      // which modes carry a WSJT-X dB SNR (issue 261)
  // utils_text.StrPCopy for ANSI (PAnsiChar) buffers under D12
  uCbrSum,
  MainUnit, uAppLogger,
  (* Which store an export reads from -- step B3. *)
  uLogSource,
  (* LogExportFileName -- the .adi, .log and .csv names, from the log's. *)
  uLogDatabase,
  (* ReportedMultTotals -- the multiplier counts the reports print. *)
  uScoreTotals,
  (* LogRecordIsContact -- what GoodLookingQSO asks; the operator list asks it too. *)
  uOperatorList,
  (* TMyStationExchange and TCabrilloQSOContext -- what the exporter hands a
     contest when it asks for its exchange columns. *)
  (* CabrilloExchangeErrorMarker -- what a Cabrillo column carries when the
     contest states no layout; the export reports it (plan F26). *)
  uCabrilloExchange,
  (* ContestIdentity -- the contest's names (M1) and, since M4, its export:
     every contest is asked, a classless one answering as a plain
     TContestBase. *)
  uContestRegistry,
  (* CurrentStation -- the station a contest's Cabrillo header lines are for
     (M9a). *)
  uContestFactory,
  (* Render3830Summary -- the 3830scores report's table, laid out by the
     contest (design 8.2x). *)
  uScore3830Report,
  (* SentMyState -- the state SENT in this contest, design 7.11 (M9a). *)
  FCONTEST,
  uRoverState,     (* RoverState -- the place {EXCHANGE} sends while roving *)
  uMessageText,    (* MESSAGE_TOKEN_MY_... *)
  (* TCabrilloActivations -- one Cabrillo per activation (issues 133, 87). *)
  uCabrilloActivation,
  uCFG,
  (* ContestSession -- the session's exchange and DoingZoneMults. The ADIF
     CQZ/ITUZ choice and ZoneSentForThisContest asked its zone kind from M10
     S9c until M11 S5; they ask the contest now. *)
  uContestSession,
  uAppStrings,   (* SExportNotWritten *)
  uUnknownSubmodesForm,   (* AskAboutUnknownSubmodes (issue 582) *)
  uLogNote;   (* NoteText -- MakeNotesList *)
// mo.DomList (ADIF CNTY long-name lookup) is reachable via the
// interface-section 'uses uMults' clause above.

(* THE EXPORT FILES ARE WRITTEN THROUGH utils_file's OpenReportFile / CloseReportFile
  (issue 313): the new file is a .partial beside the target and replaces the old
  one only when every write succeeded. These two say so to the operator, once,
  and set LastExportFailed for the headless /EXPORT's exit code. A failed open
  and a failed close both come here. *)
var
   GExportName: string = '';   (* the file the open export is for -- the warning names it *)

(* aProblem is the report's own reason (ReportFileProblem / ReportTextProblem of
  ITS handle), so another file's failed write can neither be blamed on it nor
  hide its own. *)
procedure ReportExportNotWritten( const aProblem: string );
begin
   LastExportFailed := True;
   showwarning( UnicodeFormat( SExportNotWritten,
                [ GExportName, aProblem ] ) );
end;

(* OPEN A NAMED EXPORT FILE (a report or list that is not at tReportsFilename,
  e.g. the callsign lists); False has told the operator why. *)
function OpenExportFileNamed( const aName: string ): boolean;
begin
   GExportName := aName;
   Result := OpenReportFile( tReportFileWrite, aName );
   if not Result then
      begin
      ReportExportNotWritten( ReportFileProblem( tReportFileWrite ) );
      end;
end;

(* THE SAME FOR A REPORT WRITTEN WITH Write / WriteLn: aText is bound to the
  checked report file, so the report's own code is unchanged. Close it with
  CloseExportText -- not Close(aText) -- which also abandons it (aKeep False)
  on an early Exit. False from the open has told the operator why. *)
function OpenExportTextNamed( var aText: Text; const aName: string ): boolean;
begin
   GExportName := aName;
   Result := OpenReportText( aText, aName );
   if not Result then
      begin
      ReportExportNotWritten( ReportTextProblem( aText ) );
      end;
end;

(* FINISH A TEXT REPORT: aKeep False abandons it silently, True keeps it or
  tells the operator it was not written. The answer is whether it is in place,
  so a caller shows the preview only when it is. *)
function CloseExportText( var aText: Text; aKeep: boolean ): boolean;
begin
   Result := CloseReportText( aText, aKeep );
   if aKeep and ( not Result ) then
      begin
      ReportExportNotWritten( ReportTextProblem( aText ) );
      end;
end;

(* OPEN THE EXPORT'S FILE; False has told the operator why. *)
function OpenExportFile: boolean;
begin
   Result := OpenExportFileNamed( CharBufferText( tReportsFilename ) );
end;

(* FINISH THE EXPORT'S FILE. aKeep False abandons it (the export could not go
  on) and says nothing; True keeps it, or tells the operator it was not written.
  The answer is whether the file is in place. *)
function CloseExportFile( aKeep: boolean ): boolean;
begin
   Result := CloseReportFile( tReportFileWrite, aKeep );
   if aKeep and ( not Result ) then
      begin
      ReportExportNotWritten( ReportFileProblem( tReportFileWrite ) );
      end;
end;

(* THE ZONE THIS CONTEST'S EXCHANGE ACTUALLY CARRIES -- step C3.

  MY ZONE IS ONE SETTING DOING TWO JOBS. It holds the CQ zone, and every exchange
  arm that sends "my zone" sends it -- including the contests whose exchange is
  the ITU zone. MY ITU ZONE is a separate config command that, until now, NO
  EXPORT PATH READ: its only consumer was uGetScores.

  Measured against the D7 reference on iaru_hf_2026_ny4i: D7 sent 8, the ITU
  zone; this program sent the CQ zone. An IARU entrant therefore submitted the
  wrong zone on every QSO -- not a corpus artifact, a scoring error in a real
  contest.

  THE RULE IS THE CONTEST'S, NOT A LIST OF CONTEST NAMES. The contest states
  which zone list its zone multiplier counts (TContestBase.ZoneMultiplierZones,
  M11 S5), and that is the fact being asked for.

  IT ASKS THE CONTEST, AS THE ADIF CQZ/ITUZ BLOCK BELOW DOES -- ONE SOURCE,
  M11 S5, 2026-10-14. aContest is the active contest, holding the station:
  JIDX's answer depends on it. The history below is why the two readers
  must keep one source.

  IT ASKED THE SESSION, AS THE ADIF CQZ/ITUZ BLOCK BELOW DID -- M10 S9c,
  2026-10-14, closing plan F4. It read ContestsArray's ZnM until M10 S6 and
  the class's ZoneMultiplierType after it: two answers to one question, since
  the ADIF block asked the session. The session is what the contest RUNS (the sheet
  and the parsers ask it), and its zone kind is the class's trait unless the
  contest's DescribeSession states another. Only JIDX CW/SSB do, and only for
  a JA station: CQZones over a trait of NoZoneMults. Neither is ITUZones, so
  the test below answers the same for every contest and station and the move
  changes no output; the ITUZones sessions in the frozen matrix are exactly
  the seven classes whose trait is ITUZones. Keying off the exchange SHAPE instead would have been wrong
  in both directions: CROATIAN and GAGARIN-CUP use RSTZoneOrDomesticQTH -- the
  same arm as CQ-160 -- and both are ITUZones contests, while CQ-160 is not. The
  shape and the zone kind cut across each other.

  ORDER OF PREFERENCE, and the fallback matters as much as the override:

MY ITU ZONE, when the operator set it. Issue #930 added it precisely for
countries that span several ITU zones, where no lookup can be right.

CTY.DAT's ITU zone for our own callsign, when they did not. This is what
makes the fix work for the ordinary operator who never heard of the setting
-- and it is what makes the corpus reference reproduce.

the CQ zone, if neither is available, which is exactly today's behaviour. *)
function ZoneSentForThisContest(aContest: TContestBase): string;
   begin
   (* The three steps above are uContestFactory.SessionZoneTextSent since
     issue 225 (2026-11-06) -- the first two are SessionMyITUZone, the one
     answer scoring and the my_itu_zone capture share (issue 222) -- so the
     default CW exchange messages FoundContest writes send exactly what the
     export prints. *)
   Result := SessionZoneTextSent( aContest );
   end;

(* THE RECEIVED QTH A CABRILLO QSO LINE CARRIES -- lifted out of
  tGenerateLogPortionOfCabrilloFile (issue #109, 2026-10-26) so the rule can
  be tested.

  A contest with a domestic multiplier writes the multiplier the QTH
  resolved to (DomesticQTH -- NAQP's "ON" is "vE3", its "CT" is "Ct") unless
  the session says LITERAL DOMESTIC QTH, when it writes what was logged
  (QTHString). D7's PostUnit made exactly that choice on exactly that flag.

  THE FLAG IS THE SESSION'S SETTING, Settings.Contest.LiteralDomesticQth --
  NOT a class answer. The contests that want the logged text state it in
  DescribeSession, and
  FCONTEST.ApplySessionDefaults writes their statement into that setting; the
  operator may also state LITERAL DOMESTIC QTH himself, and a later line wins
  as for every session default. So the setting is the RESOLVED answer, and it
  is what the log window's QTH column (MainUnit) already reads: asking the
  class would ignore the operator and let the file and the window disagree.
  This read LOGDOM's old global until #109; nothing had written that since
  the setting replaced it (c6131d81, 2026-09-12), so every one of those
  contests exported the resolved multiplier.

  WWDIGI's own QTHString is TContestWWDigi's override since M4.

  NO CONTEST IS NAMED HERE (2026-11-20). Three arms forced the logged text
  by contest: `Settings.Contest.Name = 'LABRE'`, `Contest in [CUPRFCW,
  CUPRFSSB]` and `Settings.Contest.Name = 'EURASIA'`. LABRE states LITERAL
  DOMESTIC QTH in its DescribeSession now; the RF Cups always did, so theirs
  was a second statement; and EURASIA is the European VHF contest under
  another CONTEST NAME, which counts no domestic multiplier, so the branch
  below already wrote what was logged. Pinned by uTestCabrilloReceivedQTH. *)
function CabrilloReceivedQTH( aCountsDomesticMultiplier: boolean;
                              const aQso: ContestExchange ): string;
begin
   if aCountsDomesticMultiplier then
      begin
      if Settings.Contest.LiteralDomesticQth then
         begin
         Result := string( aQso.QTHString );
         end
      else
         begin
         Result := string( aQso.DomesticQTH );
         end;
      end
   else
      begin
      Result := string( aQso.QTHString );
      end;
end;

(* THE PROGRAM AND ITS SITE, ONCE (2026-11-20). The 3830 report's
  'SOFTWARE:' header and the summary sheet's 'SOFTWARE:' footer each spelled
  the version and the site themselves; this is the text both print, and the
  site is Version.TR4W_WEBSITE, the one spelling of it. Byte for byte what
  both wrote before. Pinned by uTestTR4WWebsite. *)
function SoftwareCredit: string;
begin
   Result := TR4W_CURRENTVERSION + ' ' + TR4W_WEBSITE;
end;


procedure WriteADIFField( sFieldName: string; sFieldValue: string );
  var
    sBuffer: string;
  begin
  if length( sFieldValue ) > 0 then
     begin
     sBuffer := sysutils.Format( '<%s:%u>%s ',
        [ sFieldName, length( sFieldValue ), sFieldValue ] );
     sWriteFileFromString( tReportFileWrite, sBuffer );
     end
  else
     begin
     DEBUGMSG( '[WriteADIFField] ' + sFieldName + ' value is blank - skipping' );
     end;
  end;

(* THE DUPLICATE OF uADIF.GetStateForContest THAT STOOD HERE IS DELETED.

   It was byte-for-byte the same 13-arm case, and this unit already uses uADIF,
   so the local copy did nothing but shadow the shared one and give the same
   list a second place to fall behind. CLAUDE.md: "If it is already duplicated,
   extract it to one callable function and repoint every copy."

   The call below now resolves to uADIF's, which derives the answer from
   ContestsArray's P index instead of naming contests. *)


(* THE ONE PLACE tReportsFilename GETS AN EXPORT'S NAME FROM THE LOG. The rule is
  uLogDatabase.LogExportFileName's; this only moves it through the buffers. *)
procedure NameReportsFileAfterLog(aKind: TLogExportKind);
begin
   SetCharBuffer( tReportsFilename, LogOutputFilePath( wfExport,
      LogExportFileName( CharBufferText( TR4W_LOG_FILENAME ), aKind ) ) );
end;

(* THE EXPORT'S ACTIVATIONS -- every Cabrillo row's place, in log order, and
  aPlainCall the log's own call (the declared call, else MY CALL). Defined
  beside the QSO-line writer, whose place rule it shares. *)
procedure CollectCabrilloActivations( aActivations: TCabrilloActivations;
                                      out aPlainCall: string ); forward;

(* ONE CABRILLO FILE AT aFileName: the header (aHeaderCall, aScore), then the
  QSO lines (all of them, or one activation's -- see
  tGenerateLogPortionOfCabrilloFile). True when the file is in place; False
  has told the operator, or the summary refused to start (a missing
  LOCATION). *)
function WriteOneCabrilloFile( const aFileName, aHeaderCall: string;
                               aScore: LONGINT; aOnePlace: boolean;
                               const aPlace, aLineCall: string ): boolean;
  begin
  Result := False;
  SetCharBuffer( tReportsFilename, aFileName );
  if not tGenerateSummaryPortionOfCabrilloFile( aHeaderCall, aScore ) then
     begin
     Exit;
     end;
  if not tGenerateLogPortionOfCabrilloFile( aOnePlace, aPlace, aLineCall ) then
     begin
     (* The file is abandoned, not left half written; an earlier good one stays
       (issue 313). *)
     CloseExportFile( False );
     Exit;
     end;
  (* NO PREVIEW, AND NO OFFER TO UPLOAD, A FILE THAT IS NOT THERE: CloseExportFile
    has told the operator. *)
  Result := CloseExportFile( True );
  end;

(* ONE CABRILLO PER ACTIVATION -- issues 133 and 87, rover step F.
  "<log>-<place>.log" (uLogDatabase.LogExportFileNameTagged, the scheme of a
  contest's second ADIF), each headed by the activation's call and the whole
  log's score, holding the rows sent from that place under that call. The
  first file is previewed; one message names them all. The upload to Super
  Check Partial is not offered for a split log: it takes one file, and
  which activation to send is not decided. Stops at the first file that could
  not be written (the operator has been told). *)
procedure WriteCabrilloPerActivation( aActivations: TCabrilloActivations;
                                      const aPlainCall: string;
                                      aScore: LONGINT );
  var
    i: integer;
    fileName, call, names: string;
    firstFile: string;
  begin
  names := '';
  firstFile := '';
  for i := 0 to aActivations.Count - 1 do
     begin
     fileName := LogOutputFilePath( wfExport,
                    LogExportFileNameTagged( CharBufferText( TR4W_LOG_FILENAME ),
                       lekCabrillo, aActivations.FileTag( i ) ) );
     call := aActivations.ActivationCall( i, aPlainCall );
     if not WriteOneCabrilloFile( fileName, call, aScore, True,
               aActivations.Place( i ), call ) then
        begin
        Exit;
        end;
     logger.Info( 'Cabrillo export: activation %s (%s) written to %s',
                  [ aActivations.Place( i ), call, fileName ] );
     if firstFile = '' then
        begin
        firstFile := fileName;
        end
     else
        begin
        names := names + ', ';
        end;
     names := names + ExtractFileName( fileName );
     end;

  (* Said once, after the files; silent in a headless run
    (MainUnit.ShowMessage), where the log has it. *)
  ShowMessage( sysutils.Format( TC_CABRILLOPERACTIVATION,
     [ aActivations.Count, names ] ) );
  SetCharBuffer( tReportsFilename, firstFile );
  PreviewFileNameAddress := firstFile;
  PreviewFileIsCabrillo  := true;
  FilePreview;
  end;

procedure CreateCabrilloFile;
  label
    1;
  var
    SetTransmittersId: boolean;
    scp: TSCPUpload;
    activations: TCabrilloActivations;
    plainCall: string;
    score: LONGINT;
  begin

  (* Asked before the log is read: an answer changes and rescores it. *)
  AskAboutUnknownSubmodes;
  SetTransmittersId := False;
  (* THE CABRILLO'S NAME IS THE LOG'S, NOT THE CALL'S (NY4I, 2026-10-26):
    <log name>.log beside <log name>.adi and the .db. LogExportFileName owns
    the rule for every export. *)
  NameReportsFileAfterLog( lekCabrillo );

  FillChar(Radio1IDs, SizeOf( Radio1IDs ), 0);

  (* THE TRANSMITTER-1 PROMPT IS HELD SHUT DELIBERATELY (2026-09-01).

     This read

        SetTransmittersId := CabrilloTagItemIndex( ctCategoryTransmitter ) = 1;

     and it could never be true, on either side of the port: the tag was marked
     ctrList FALSE, so the row was a free-text EDIT, and CB_GETCURSEL is not a
     message an edit handles -- DefWindowProc returned 0.  (The control id was
     written $CF with a decimal comment of 124 beside it; $CF is 207, which is
     Ord(ctCategoryTransmitter) + 200, so the code was right and the comment had
     been wrong for years.)

     CATEGORY-TRANSMITTER IS AN EDITABLE COMBO NOW, so that line WOULD start
     firing the first time an operator picks TWO -- and what it fires is
     SetTransmittersIdentifiers, which asks him to type "transmiter 1 computers
     IDs" into Radio1IDs.  Radio1IDs is declared, zeroed here, assigned there,
     AND READ BY NOTHING.  So the only effect of waking it today is a prompt
     that collects a value and discards it, which is a worse experience than
     the silence it replaces.

     WHAT IT WAS REACHING FOR IS REAL AND IS STILL OWED.  Cabrillo v3's QSO line
     ends with a transmitter id: a single 0 or 1 identifying RUN/MULT or
     RUN1/RUN2, used in the one- and two-transmitter categories (M/2, CQWW M/S)
     and NOT in single-op or M/M.  TR4W does emit that column -- T4, in
     tGenerateLogPortionOfCabrilloFile -- and it derives it from the wrong
     thing:

       * it emits t for EVERY multi-op entry, so an M/M log carries a column the
         specification says it should not have; and
       * it sets t from `TempRXData.ceComputerID = Settings.Computer.Id`, which is "was
         this QSO logged on the machine doing the export", not "which
         transmitter made it".  With three PCs on transmitter 1 and two on
         transmitter 2 that is simply the wrong split.

     Radio1IDs -- ten characters, "transmiter 1 computers IDs" -- is exactly the
     missing input: the set of computer ids belonging to transmitter 1, against
     which each QSO's ceComputerID would be tested.  Finishing that is a change
     to what a submitted log contains, so it is NY4I's to schedule; holding the
     prompt shut until then costs nothing and keeps the intent on the page. *)
  SetTransmittersId := False;

  (* IOTA ASKED CONTROL 120, AND 120 WAS NEVER A DROP-DOWN.

     The dialog gave its LABELS ids Ord(tag) + 100 and its FIELDS Ord(tag) +
     200, so 120 is the CATEGORY-SOAPBOX label -- a static.  CB_GETCURSEL to a
     static returns 0, so this test could not become true and IOTA has never
     set transmitter identifiers by this route.  Left disabled rather than
     repointed at a guess: the intended tag was probably CATEGORY-TRANSMITTER,
     which the line above already reads for every contest, and making IOTA
     behave differently is a change for NY4I to want, not a port to invent.

  if Contest = IOTA then
    if <the intended tag> = 1 then
       begin
       SetTransmittersId := true;
       end;
  *)

  if SetTransmittersId then
     begin
     SetTransmittersIdentifiers;
     end;

  (* THE WHOLE LOG'S SCORE, READ ONCE: every file of a split export claims it
    (NY4I, 2026-11-19: "the activations are ALL PART OF THE SAME SCORE"). *)
  score := ClaimedScore;
  activations := TCabrilloActivations.Create;
  try
    CollectCabrilloActivations( activations, plainCall );

    (* ONE FILE PER ACTIVATION, where the contest asks for it and the log
      roved from two places or more (issues 133 and 87). *)
    if activations.ShouldSplit(
          ContestIdentity( Contest ).SplitsCabrilloByActivation ) then
       begin
       WriteCabrilloPerActivation( activations, plainCall, score );
       Exit;
       end;

    // if FileExists(tReportsFilename) then if not OkayToDeleteExistingFile(tReportsFilename) then Exit;
    (* THE ONE FILE. Its CALLSIGN is MY CALL as set, never a roving call
      (NY4I, 2026-11-20); the QSO lines carry the places. *)
    if not WriteOneCabrilloFile( CharBufferText( tReportsFilename ),
              Settings.My.Call, score,
              False, '', '' ) then
       begin
       Exit;
       end;
  finally
    activations.Free;
  end;
  PreviewFileNameAddress := CharBufferText(tReportsFilename);
  PreviewFileIsCabrillo  := true;
  FilePreview;
  // Ask if user wants to upload the Cabrillo file to SCP
  If ( not tSilentExport ) and
     ( YesOrNo(
     TC_UPLOADCABRILLOTOSCP )
     = IDYES ) then
     begin
     scp := TSCPUpload.Create( true, logger );
     try
       if scp.SendFile( CharBufferText( tReportsFilename ) ) then
          begin
          logger.Info( '%s file uploaded to SCP', [ CharBufferText( tReportsFilename ) ] );
          (* MainUnit.ShowMessage, which is what the commented-out line above
            was reaching for. It carries the headless guard as well, so a
            /EXPORT run cannot stop here waiting for an OK. *)
          ShowMessage( 'Log file successfully uploaded to SuperCheckPartial' );
          end
       else
          begin
          logger.Error( 'Error sending %s to SCP', [ CharBufferText( tReportsFilename ) ] );
          logger.Error( scp.errorResult );
          ShowMessage( 'Error uploading log file to SuperCheckPartial' +
                       sLineBreak + scp.errorResult );
          end;
     finally
       scp.Free;
     end;
     end;

  end;

function CheckLog: boolean;
  begin
  Result := False;
  // if not CheckForTempFile then exit;

  if not CalculateTotals then
     begin
     Exit;
     end;
  // if not CheckLogForContacts then exit;

  Result := true;
  end;

procedure SummarySheet;
  begin
  if not CheckLog then
     begin
     Exit;
     end;
  MakeReportFileName( 'Summary.txt' );
  if not OpenExportFileNamed( string( ReportsFilename ) ) then
     begin
     Exit;
     end;
  WriteTitleBlockToSummarySheet;
  WriteScoreInformationToSummarySheet;
  if CloseExportFile( True ) then
     begin
     FilePreview;
     end;
  end;

procedure ExportTo3830Scores;
  (* 3830Scores.com quick-submission report: the header block here, then the
    summary table, which uScore3830Report renders from a tally gathered here.
    THE CONTEST SAYS WHAT THE TABLE SHOWS (design 8.2x, NY4I after CQ WW SSB
    2026): its rows are the bands it credits (UsesBand), its multiplier
    columns its Summary3830 -- CQ WW's Zones and Countries, the base's one
    'Mults' column for every contest that states none. Asked of the contest
    WITH its station (ActiveContest), so a layout may depend on the entrant;
    "no contest" answers through its identity.

    RawQSOTotals and the multiplier totals are indexed by the CW..Both subrange: FM is
    folded into Phone by LoadTotalCount before either is filled. *)
  var
    buf: string;
    Band: BandType;
    Mode: ModeType;
    tally: T3830Tally;
    layoutContest: TContestBase;
    operatorsStr, classStr, powerStr: string;
  begin
  if not CheckLog then
     begin
     Exit;
     end;
  MakeReportFileName( '3830Score.txt' );
  if not OpenExportFileNamed( string( ReportsFilename ) ) then
     begin
     Exit;
     end;

  buf := 'SOFTWARE: ' + SoftwareCredit + #13#10#13#10;
  buf := buf + '3830Scores summary'#13#10#13#10;

  // Metadata from the Cabrillo Summary fields the operator saved, read
  // silently -- no dialog popup.  Empty values emit blank lines so the operator
  // types them directly on 3830's form.
  //
  // FROM settings\tr4w.json VIA uCabrilloHeader, not from tr4w.ini.  These
  // three were still reading the ini directly after [REPORT] moved to the JSON
  // store on 2026-08-16 -- so on any station that had edited its Cabrillo
  // summary since, this report showed the PRE-MIGRATION values, or nothing at
  // all on a station with no tr4w.ini.  Silent, because a blank line here is
  // indistinguishable from a field the operator chose to leave empty.
  (* HeaderValue RETURNS THE STRING, so the buffer, the length test and the
    cast back are all gone.  An absent tag reads as '' from the store, which
    is what the else arm here was reproducing by hand.

    ONE BEHAVIOUR CHANGE, DELIBERATE: the old form truncated to 255 bytes
    because that was the stack buffer's size.  Nothing in a Cabrillo header
    is that long, and a silent truncation is not a property worth keeping. *)
  (* THE LOG'S OWN LIST, most contacts first -- not the field the entrant
    typed into the summary once (NY4I, CQ WW SSB 2026: the report said
    'NY4I' for a NY4I + KS4FLA multi-op). Same routine as the Cabrillo line.
    The log source is closed here: CheckLog's CalculateTotals closed it. *)
  operatorsStr := CabrilloTagText( ctOperators );
  (* CATEGORY-OPERATOR IS ONE SETTING TOO -- Q61. This read the header
    store's '_CATEGORY-OPERATOR', which nothing writes (its ctrSave is
    False), so the report's Class line showed whatever an older build left
    there, or nothing. uCbrSum.CabrilloTagText answers the setting, as for
    POWER. *)
  classStr     := CabrilloTagText( ctCategoryOperator );
  (* CATEGORY-POWER IS THE ONE SETTING SCORING READS, not a header-store copy
    -- M9b, design 7.6; uCbrSum.CabrilloTagText answers it. *)
  powerStr     := CabrilloTagText( ctCategoryPower );

  buf := buf + sysutils.Format( 'Call Used: %s'#13#10, [ string( Settings.My.Call ) ] );
  buf := buf + sysutils.Format( 'Operators: %s'#13#10, [ operatorsStr ] );
  buf := buf + sysutils.Format( 'Class:     %s'#13#10, [ classStr ] );
  buf := buf + sysutils.Format( 'Power:     %s'#13#10#13#10, [ powerStr ] );

  (* THE TALLY THE TABLE IS RENDERED FROM -- the summary's QSO totals,
    the multiplier sheet's per-band counts, the session's by-band and
    by-mode flags and the final score. *)
  for Band := Low( BandType ) to High( BandType ) do
     begin
     for Mode := CW to Both do
        begin
        tally.QSOs[ Band, Mode ] := RawQSOTotals[ Band, Mode ];
        end;
     end;
  tally.Mults      := ReportedMultTotals( Contest );
  tally.MultByBand := Settings.Mult.ByBand;
  tally.MultByMode := Settings.Mult.ByMode;
  tally.TotalScore := TotalScore;

  layoutContest := ActiveContest( Contest );
  if layoutContest = nil then
     begin
     layoutContest := ContestIdentity( Contest );
     end;
  buf := buf + Render3830Summary( layoutContest, tally );

  sWriteFileFromString( tReportFileWrite, buf );
  if CloseExportFile( True ) then
     begin
     FilePreview;
     end;
  end;

function ContestFriendlyParens: string;
  // Returns ' (<FriendlyName>)' for the current contest, or '' when the contest
  // has no FriendlyName defined.  Shared by the human-readable summary-sheet and
  // score-report headers so the friendly-name formatting lives in one place.
  (* ASKED OF THE CONTEST -- M1. Its FriendlyName is never empty: a contest
     with none answers with its enum spelling, which is a token and not a
     friendly name. So "has no friendly name" is "the friendly name IS the
     enum spelling"; no row states a friendly name equal to its own spelling
     (measured 2026-10-01), so this prints exactly what the empty-row test
     did. *)
  var
    sFriendly: string;
  begin
  sFriendly := ContestIdentity( Contest ).FriendlyName;
  if sFriendly <> ContestId( Contest ) then
     begin
     Result := ' (' + sFriendly + ')';
     end
  else
     begin
     Result := '';
     end;
  end;

procedure WriteTitleBlockToSummarySheet;
  var
    TempTag: CabrilloTags;
    TagValue: string;
  begin
  // Title block built as a plain string -- replaces the prior inline-asm
  // wsprintf argument pushing.  The contest's friendly name is shown in
  // parentheses after the contest name when one is defined (ContestFriendlyParens).
  sWriteFileFromString( tReportFileWrite,
     #13#10 + sysutils.Format( '%21s SUMMARY SHEET', [ string( Settings.Contest.Name ) ] )
     + #13#10#13#10 + '               CONTEST: ' + string( Settings.Contest.Name ) +
     ContestFriendlyParens + #13#10 + '            START DATE: ' +
     tGetDateFormat( ContestDates[ 0 ] ) + #13#10 +
     '         CALLSIGN USED: ' + string( Settings.My.Call ) + #13#10 +
     '               LOCATOR: ' + UpperCase( Settings.My.ResolvedGrid ) + #13#10#13#10 );

  // for i := 147 to 167 - 2 + 2 do
  for TempTag := Low( CabrilloTags ) to High( CabrilloTags ) do
     begin
     (* ASKED OF uCbrSum, NOT OF A WINDOW HANDLE.  This used to be
        GetDlgItemTextA( CreateCabrilloWindow, Ord( TempTag ) + 200, ... ) --
        this unit reaching into another unit's dialog by an id it computed
        itself, and returning empty whenever no dialog existed. *)
     TagValue := CabrilloTagText( TempTag );
     if TagValue = '' then
        begin
        Continue;
        end;

     (* %22s right-justifies in both wsprintf and SysUtils.Format, so the
        column is unchanged.  Copy from 2 drops the stored key's leading
        underscore, which the old code did by taking the address of the tag's
        second character. *)
     sWriteFileFromString( tReportFileWrite,
        sysutils.Format( '%22s: %s'#13#10,
           [ Copy( CabrilloTagsArray[ TempTag ].ctrTag, 2, MaxInt ),
             TagValue ] ) );
     end;

  // Footer built as a plain string -- replaces the prior inline-asm wsprintf
  // arg pushing.  The run/search counts had been read from raw byte offsets
  // [tRestartInfo+$4]/[+$8], which are riQSOByOpMode[CQOpMode] (run) and
  // riQSOByOpMode[SearchAndPounceOpMode] (search); see RestartInfo in LOGDUPE.
  sWriteFileFromString( tReportFileWrite, #13#10'        OPERATING TIME: ' +
     string( MillisecondsToFormattedString( TimeSpentByBand[ AllBands ] * 1000,
     False ) ) + #13#10'            CQ COUNTER: ' +
     IntToStr( tRestartInfo.riCQTotalCounter ) +
     #13#10'            RUN/SEARCH: ' + IntToStr( tRestartInfo.riQSOByOpMode
     [ CQOpMode ] ) + '/' + IntToStr( tRestartInfo.riQSOByOpMode
     [ SearchAndPounceOpMode ] ) + ' Qs' + #13#10'      UNIQUE CALLSIGNS: ' +
     IntToStr( CallsignsList.GetTotalWorkedStations ) + #13#10 +
     #13#10'            SOFTWARE: ' + AnsiString( SoftwareCredit ) + #13#10 );

  end;

procedure WriteScoreInformationToSummarySheet;
  var
    Band: BandType;
    Mode: ModeType;
    TempMode: ModeType;
    (* STRINGS: both hold a name from a spelling table that is a string array
      now, and both are only ever written into report text. *)
    BString: string;
    MString: string;
    SumInteger: integer;
    m: RemainingMultiplierType;
    TotalLine: boolean;
    totalMults: integer;
    mults: TScoreMultTotals;
    (* HOW THIS CONTEST'S SHEET COUNTS -- asked of the contest since M9a,
      where it was three tests of its name (Winter Field Day's multipliers,
      ARRL Field Day's claimed score). *)
    layout: TSummarySheetLayout;
  const
    (* Issue 177: the column names used to end two and three characters left
      of their numbers. Laid out against SummaryTableRow now. *)
    h = #13#10 + SUMMARY_TABLE_HEADER;
    mn: array [ RemainingMultiplierType ] of string = ( '', 'Mults',
       'Countries', 'Zones', 'Prefixes' );
    breakline =
       #13#10' __________________________________________________________________';
  begin
  layout     := ContestIdentity( Contest ).SummarySheet;
  mults      := ReportedMultTotals( Contest );
  TotalLine  := False;
  totalMults := -1; // To accomodate the totals line that will add one too many
  (* THE TEXT, NOT THE VARIABLE (issue 177, NY4I 2026-11-16: the sheet ended in
    random characters and no QSO table). sWriteFile takes an untyped buffer, so
    a string constant handed to it wrote the bytes of its POINTER. *)
  sWriteFileFromString( tReportFileWrite, h ); // QSO part of header

  for m := Low( RemainingMultiplierType ) to High( RemainingMultiplierType ) do
     begin
     if mults[ AllBands, Both, m ] = 0 then
        begin
        Continue;
        end;
     sWriteFileFromString( tReportFileWrite, sysutils.Format( '%10s',
        [ string( mn[ m ] ) ] ) );
     end;

  sWriteFileFromString( tReportFileWrite, breakline );

  for Band   := Band160 to AllBands do
     begin
     for Mode := CW to Phone do
       if RawQSOTotals[ Band, Mode ] > 0 then
          begin

          BString := BandStringsArray[ Band ];
          MString := ModeStringArray[ Mode ];

          TempMode := Mode;
          if Band = AllBands then
             begin
             if TotalLine then
                begin
                Continue;
                end;
             sWriteFileFromString( tReportFileWrite, breakline );
             sWriteFileFromString( tReportFileWrite, #13#10 );
             TempMode  := Both;
             TotalLine := true;
             BString   := 'Total'; // 4.97.8
             (* '' WHERE THIS WAS nil. MString is a string now; the total line
               has no mode, and an empty string prints as nothing exactly as a
               nil PChar did through %s. *)
             MString   := '';
             end;

          SumInteger := QSOPointTotals[ Band, TempMode ];
          // Issue #998: asm-push wsprintf -> SysUtils.Format + sWriteFileFromString.
          // The Format is SummaryTableRow's since issue 177, beside the header
          // it is aligned with.
          sWriteFileFromString( tReportFileWrite,
             #13#10 + SummaryTableRow( BString, MString,
                                       RawQSOTotals[ Band, TempMode ],
                                       PostQSOTotals[ Band, TempMode ],
                                       SumInteger ) );
          if layout.MultiplierPerBandModeRow then
             begin
             inc( totalMults );
             end;

          for m := Low( RemainingMultiplierType )
             to High( RemainingMultiplierType ) do
             begin
             if mults[ AllBands, Both, m ] = 0 then
                begin
                Continue;
                end;
             if layout.MultiplierPerBandModeRow then
               // or any contest where it is one mults if QSOs on this band/mode
                begin
                if TotalLine then
                   begin
                   sWriteFileFromString( tReportFileWrite,
                      sysutils.Format( '%10d', [ totalMults ] ) );
                   end
                else
                   begin
                   sWriteFileFromString( tReportFileWrite,
                      sysutils.Format( '%10d', [ 1 ] ) );
                   end;
                end
             else
                begin
                sWriteFileFromString( tReportFileWrite,
                   sysutils.Format( '%10d', [ mults[ Band, TempMode, m ] ] ) );
                end;
             end;
          end;
     end;
  // sWriteFile(tReportFileWrite, breakline, length(breakline));
  if QTCEnable then
     begin
     sWriteFileFromString( tReportFileWrite,
        sysutils.Format( #13#10#13#10'    There were %d QTC points.',
        [ TotalNumberQTCsProcessed ] ) );
     (* Issue 182: the sent and received counts, which the WAE entry form asks
        for (a DX station sends QTCs, a European one receives them). *)
     sWriteFileFromString( tReportFileWrite,
        sysutils.Format( #13#10'    QTCs sent: %d.  QTCs received: %d.',
        [ SummaryQTCsSent, SummaryQTCsReceived ] ) );
     end;
  if not layout.ClaimedScoreIsQSOPoints then
     begin
     sWriteFileFromString( tReportFileWrite,
        sysutils.Format( #13#10#13#10'    Claimed Score = %d points.',
        [ ClaimedScore ] ) ) // 4.108.9; ClaimedScore since issue 86
     end
  else
     begin
     sWriteFileFromString( tReportFileWrite,
        sysutils.Format( #13#10#13#10'     Claimed Score = %d points.',
        [ SumInteger ] ) ); // 4.108.9
     end;
  end;

function GapIsOperatingTime( aGapSeconds: integer;
                             aMinimumOffTimeMinutes: integer ): boolean;
begin
   Result := aGapSeconds <= aMinimumOffTimeMinutes * 60;
end;

(* %5s band and %4s mode, then raw (ending at column 19), valid (33) and points
  (42) -- where SUMMARY_TABLE_HEADER's three names end. *)
function SummaryTableRow( const aBand, aMode: string;
                          aRaw, aValid, aPoints: integer ): AnsiString;
begin
   Result := sysutils.Format( ' %5s%4s %8d  %12d %8d',
                              [ aBand, aMode, aRaw, aValid, aPoints ] );
end;

procedure ZeroSummaryTotals;
  var
    Band: BandType;
    Mode: ModeType;
  begin
  NumberDates := 0;
  SummaryQTCsSent := 0;
  SummaryQTCsReceived := 0;
  FillChar(TimeSpentByBand, SizeOf( TimeSpentByBand ), 0);
  for Band   := Band160 to AllBands do
     begin
     for Mode := CW to Both do
        begin
        PostQSOTotals[ Band, Mode ]  := 0;
        RawQSOTotals[ Band, Mode ]   := 0;
        QSOPointTotals[ Band, Mode ] := 0;
        end;
     end;
  end;

procedure TallySummaryTotals( aNext: TSummaryRecordReader );
  var
    PreviousBand: BandType;
    FirstRecord: boolean;
    TempMode: ModeType;
    TimeDifference: integer;
    PreviousQSOTime: TQSOTime;
    MinimumOffTime: integer;
  begin

  (* THE BREAK IS THE CONTEST'S (Q60, NY4I 2026-10-15). This was
     `Pos('CQ-WW', Settings.Contest.Name)` (n4af 4.35.3) -- the session's
     NAME, so a stated CONTEST NAME changed it. *)
  MinimumOffTime := ContestIdentity( Contest ).MinimumOffTimeMinutes;
  // OperatingTime := 0;
  ZeroSummaryTotals;
  FirstRecord  := true;
  PreviousBand := NoBand;
  FillChar( PreviousQSOTime, SizeOf( TQSOTime ), 0 );

  (* INTO TempRXData, as before: the record read is the unit's scratch
     record, and nothing here needs a second one. *)
  while aNext( TempRXData ) do
     begin
     (* A QTC IS COUNTED BY DIRECTION FIRST (issue 182): one record per QTC,
        sent or received, unless deleted. It is never a QSO, so the predicate
        below then skips it. *)
     if QTCRecordCounts( TempRXData ) then
        begin
        if TempRXData.ceRecordKind = rkQTCS then
           begin
           inc( SummaryQTCsSent );
           end
        else if TempRXData.ceRecordKind = rkQTCR then
           begin
           inc( SummaryQTCsReceived );
           end;
        end;

     (* WHICH RECORDS THE SUMMARY COUNTS IS THE ONE PREDICATE THE LOADER AND
        THE BONUS VIEW ASK -- uContestBase.QSOCountsTowardTotals: a QSO
        record, not deleted, with a band and a mode, and NOT AN X-QSO (Q51,
        NY4I: "x-qso never counts as worked"). This tested deleted and the
        record kind itself, then GoodLookingQSO (band and mode) for the valid
        column only, and never ceXQSO -- so a flagged X-QSO was counted in
        both columns (CONTEST_OWNERSHIP_DESIGN.md 8.2v). A record with no
        band or no mode is now left out of the raw column as well, as the
        loader leaves it out of every total. ceQSO_Skiped was tested here as a
        SECOND delete flag once; one flag now. AS STORED since log schema 10:
        the contest's rule (host-area included) was stamped on the row when
        it was logged or last rescored, and the summary reads it. *)
     if not StoredQSOCountsTowardTotals(TempRXData) then
        begin
        Continue;
        end;

     TempMode := TempRXData.Mode;
     if TempMode = FM then
        begin
        TempMode := Phone;
        end;

     inc( RawQSOTotals[ TempRXData.Band, TempMode ] );
     inc( RawQSOTotals[ TempRXData.Band, Both ] );
     inc( RawQSOTotals[ AllBands, TempMode ] );
     inc( RawQSOTotals[ AllBands, Both ] );

     if TempRXData.ceDupe = False then
        begin

        if not FirstRecord then
           begin
           TimeDifference := QSOTimeToSeconds( TempRXData.tSysTime ) -
              QSOTimeToSeconds( PreviousQSOTime );
           if GapIsOperatingTime( TimeDifference, MinimumOffTime ) then
             // OperatingTime := OperatingTime + TimeDifference;
              begin
              if PreviousBand = TempRXData.Band then
                 begin
                 inc( TimeSpentByBand[ TempRXData.Band ], TimeDifference );
                 end;
              inc( TimeSpentByBand[ AllBands ], TimeDifference );
              end;
           PreviousBand := TempRXData.Band;
           end;

        PreviousQSOTime := TempRXData.tSysTime;

        FirstRecord := False;
        CheckForNewContestDate( TempRXData.tSysTime );

        inc( PostQSOTotals[ TempRXData.Band, TempMode ] );
        inc( PostQSOTotals[ TempRXData.Band, Both ] );
        inc( PostQSOTotals[ AllBands, TempMode ] );
        inc( PostQSOTotals[ AllBands, Both ] );

        QSOPointTotals[ TempRXData.Band, TempMode ] :=
           QSOPointTotals[ TempRXData.Band, TempMode ] + TempRXData.QSOPoints;
        QSOPointTotals[ TempRXData.Band, Both ] :=
           QSOPointTotals[ TempRXData.Band, Both ] + TempRXData.QSOPoints;
        QSOPointTotals[ AllBands, TempMode ] :=
           QSOPointTotals[ AllBands, TempMode ] + TempRXData.QSOPoints;
        QSOPointTotals[ AllBands, Both ] := QSOPointTotals[ AllBands, Both ] +
           TempRXData.QSOPoints;
        end;
     end;
  // OperatingTime := OperatingTime div 60;
  end;

function CalculateTotals: boolean;

  (* Returns TRUE if successful *)
  begin
  CalculateTotals := False;

  (* THE SOURCE SEAM -- step B3.  See ExportToADIF above. *)
  if not LogSourceOpen then
     begin
     (* Zeroed even so, as the counts always were before the source opened. *)
     ZeroSummaryTotals;
     Exit;
     end;

  (* CLOSED WHATEVER HAPPENS: an exception out of the tally must not leave
     the sequential read open (peer review R3, 2026-11-04). *)
  try
    LogSourceRewind;
    TallySummaryTotals( @LogSourceNext );
  finally
    LogSourceClose;
  end;
  CalculateTotals := true;
  end;

procedure CheckForNewContestDate( Date: TQSOTime );

  var
    Index: integer;
    maxDates: integer;

  begin
  if NumberDates = 0 then
     begin
     ContestDates[ 0 ] := Date;
     inc( NumberDates );
     Exit;
     end;

  for Index := 0 to NumberDates - 1 do
    if ContestDates[ Index ].qtDay = Date.qtDay then
       begin
       Exit;
       end;

  ContestDates[ NumberDates ] := Date;
  inc( NumberDates );

  (* HOW MANY DATES THE CONTEST ALLOWS, ASKED OF IT -- M9b. Ten for a
    contest, none for General QSO, a log (4.72.1). 0 never warns. *)
  maxDates := ContestIdentity( Contest ).MaximumContestDates;
  if ( maxDates > 0 ) and ( NumberDates > maxDates ) then
     begin
     showwarning( TC_TOOMANYCONTESTDATES );
     // halt;
     end;

  end;

(* MakeCategoryString IS DELETED, not ported.  It had no caller, and it could
   not have worked if it had one: it read control ids 121..124, and the dialog
   numbered its LABELS Ord(tag) + 100 -- so 121..124 were past the last label
   (120, CATEGORY-SOAPBOX) and did not exist.  It returned three spaces.
   Preserved in git history, where a caller-less routine that reads absent
   controls belongs. *)

procedure ScoreByHour;
  begin

  if not CheckLog then
     begin
     Exit;
     end;
  MakeReportFileName( 'HourTotals.txt' );
  if GenerateAllTotalsPerHour then
     begin
     PrintHourTotals;
     end;

  end;

function GenerateAllTotalsPerHour: boolean;

  { This routine will fill up the global variable LogHourTotals with data. }
  var
    LineNumber, CurrentHourIndex: integer;
    TotalLogQSOs: LONGINT;
    LastHourProcessed: Word;
    TempMults: integer;
    (* The sheet as it stood when each QSO was logged -- issue #318. *)
    replay: TAdditionalDomesticMultiplierReplay;
    additionalDomesticMults: integer;
    (* The session's contest, fetched ONCE (ActiveContest rebuilds the
       station on every call): each stored flag counts its multiplier
       weight (TContestBase.MultiplierWeight, 2026-12-16). *)
    sessionContest: TContestBase;
  begin
  Result := False;
  LogHourTotals := Default( LogHourTotalArray );

  { Initialize the time on band status }

  with PLeftOnBiState do
     begin
     LastBand       := NoBand;
     LastMode       := NoMode;
     LastDateString := '';
     LastTimeString := '';
     LastHourIndex  := -1;
     DoingBreak     := False;
     end;
  FillChar(PLeftOnBiState.BandsThisMinute, SizeOf( PLeftOnBiState.BandsThisMinute ), 0);

  if not LogSourceOpen then
     begin
     Exit;
     end;

  { Initialize variables }

  CurrentHourIndex  := 0;
  LastHourProcessed := UNKNOWN_COUNTRY;
  NumberLogHours    := 0;
  TotalLogQSOs      := 0;
  LineNumber        := 0;

  (* THE goto LOOP THAT STOOD HERE is a while loop now, so the replay
     (issue #318) is freed by one finally on every way out. *)
  sessionContest := ActiveContest( Contest );
  replay := TAdditionalDomesticMultiplierReplay.Create;
  try
     LogSourceRewind;
     while LogSourceNext( TempRXData ) do
        begin
        (* EVERY RECORD READ, IN LOG ORDER, counted here or not -- the
           replay's sheet must see what the loader's did. *)
        additionalDomesticMults := replay.Feed( TempRXData );
        if GoodLookingQSO then
           begin
           if LastHourProcessed <> TempRXData.tSysTime.qtHour then
              begin
              if CurrentHourIndex = 49 then
                 begin
                 ShowMessage( TC_MORETHAN50DIFFERENTHOURSINTHISLOG );
                 Exit;
                 end;

              if LastHourProcessed <> UNKNOWN_COUNTRY then
                 begin
                 inc( CurrentHourIndex );
                 end;

              LogHourTotals[ CurrentHourIndex ].HourName :=
                 IntToStr( TempRXData.tSysTime.qtHour );
              LastHourProcessed := TempRXData.tSysTime.qtHour;
              end;

           inc( TotalLogQSOs );

           inc( LogHourTotals[ CurrentHourIndex ].QSOs[ TempRXData.Band,
              TempRXData.Mode ] );
           inc( LogHourTotals[ CurrentHourIndex ].QSOs[ AllBands,
              TempRXData.Mode ] );
           inc( LogHourTotals[ CurrentHourIndex ].QSOs[ TempRXData.Band, Both ] );
           inc( LogHourTotals[ CurrentHourIndex ].QSOs[ AllBands, Both ] );

           inc( LogHourTotals[ CurrentHourIndex ].QSOPoints[ TempRXData.Band,
              TempRXData.Mode ], TempRXData.QSOPoints );
           inc( LogHourTotals[ CurrentHourIndex ].QSOPoints[ AllBands,
              TempRXData.Mode ], TempRXData.QSOPoints );
           inc( LogHourTotals[ CurrentHourIndex ].QSOPoints[ TempRXData.Band,
              Both ], TempRXData.QSOPoints );
           inc( LogHourTotals[ CurrentHourIndex ].QSOPoints[ AllBands, Both ],
              TempRXData.QSOPoints );

           (* THE STORED FLAGS AND THE SECOND DOMESTIC KEY THAT HAS NONE
              (issue #318). *)
           TempMults := StoredMultiplierFlagCount( sessionContest, TempRXData ) +
                        additionalDomesticMults;

           if TempMults <> 0 then
              begin
              inc( LogHourTotals[ CurrentHourIndex ].Mults[ TempRXData.Band,
                 TempRXData.Mode ], TempMults );
              inc( LogHourTotals[ CurrentHourIndex ].Mults[ AllBands,
                 TempRXData.Mode ], TempMults );
              inc( LogHourTotals[ CurrentHourIndex ].Mults[ TempRXData.Band, Both ],
                 TempMults );
              inc( LogHourTotals[ CurrentHourIndex ].Mults[ AllBands, Both ],
                 TempMults );
              end;

           end;
        end;
  finally
     replay.Free;
  end;

  FinishOutLastHour;
  CheckTimeOnByBand( CurrentHourIndex );

  LogSourceClose;
  GenerateAllTotalsPerHour := true;
  end;

procedure PrintHourTotals;

  var
    // Destination                           : Char;
    FileWrite: Text;
    Band: BandType;
    // TempString, FileName                  : Str80;
    totalMults, LastHourPrinted, HourIndex, ThisHour, Result: integer;
    TotalQSOPoints, TotalContacts: LONGINT;
    Score: REAL;
    Day1QSOTotals, Day1MultTotals, Day2QSOTotals, Day2MultTotals
       : array [ Band160 .. Band10 ] of LONGINT;
    DoingDay1: boolean;
    TotalDay1QSOs, TotalDay1Mults, TotalDay2QSOs, TotalDay2Mults: LONGINT;
    TempBand: BandType;
    ShowScore: boolean;
  begin
  (* THE CONTEST SAYS WHETHER ITS HOURS CARRY A RUNNING SCORE -- M9a; this
    named the seven that do not (the Russian cups and championships). *)
  ShowScore := ContestIdentity( Contest ).ReportsRunningScore;
  if not OpenExportTextNamed( FileWrite, string( ReportsFilename ) ) then
     begin
     Exit;
     end;

  // if Header = '' then
  // Header := GetResponse('Enter contest name and callsign : ');

  WriteLnVarCenter( FileWrite, UTF8Encode( Settings.Contest.Name + ContestFriendlyParens
     + ' ' + Settings.My.Call ) );
  WriteLn( FileWrite );

  Write( FileWrite,
     'HR     160       80       40       20       15       10   HR TOT CUM TOTAL' );
  if ShowScore then
     begin
     WriteLn( FileWrite, '  SCORE' )
     end
  else
     begin
     WriteLn( FileWrite, '' );
     end;

  Write( FileWrite,
     '--   -------  -------  -------  -------  -------  ------- ------ ---------' );
  if ShowScore then
     begin
     WriteLn( FileWrite, '  -----' )
     end
  else
     begin
     WriteLn( FileWrite, '' );
     end;

  HourIndex := 0;

  (* The loop below opens with inc(LastHourPrinted), so it counted up from
    whatever was on the stack.  It is overwritten by `LastHourPrinted :=
    ThisHour` on the first pass while HourIndex is still 0, so the garbage did
    not reach the output -- but the `LastHourPrinted > 23` test one line
    earlier did read it.  FPC reports it. *)
  LastHourPrinted := 0;

  totalMults     := 0;
  TotalContacts  := 0;
  TotalQSOPoints := 0;

  DoingDay1 := true;

  for Band := Band160 to Band10 do
     begin
     Day1QSOTotals[ Band ]  := 0;
     Day1MultTotals[ Band ] := 0;
     Day2QSOTotals[ Band ]  := 0;
     Day2MultTotals[ Band ] := 0;
     end;

  while LogHourTotals[ HourIndex ].HourName <> '' do
     begin
     inc( LastHourPrinted );

     if ( HourIndex > 0 ) and ( LastHourPrinted > 23 ) then
        begin
        DoingDay1       := False;
        LastHourPrinted := 0;
        end;

     ValChecked( LogHourTotals[ HourIndex ].HourName, ThisHour, Result );

     if HourIndex = 0 then
        begin
        LastHourPrinted := ThisHour;
        end;

     while ThisHour <> LastHourPrinted do
        begin
        Write( FileWrite, LastHourPrinted:2 );
        for Band := Band160 to Band10 do
           begin
           Write( FileWrite, '     --- ' );
           end;
        Write( FileWrite, '    --- ' );
        Write( FileWrite, TotalContacts:6, '/', totalMults );

        if totalMults < 10 then
           begin
           Write( FileWrite, ' ' );
           end;
        if totalMults < 100 then
           begin
           Write( FileWrite, ' ' );
           end;

        if ShowScore then
           begin
           Score := TotalQSOPoints * totalMults / 1000000;
           WriteLn( FileWrite, Score:6:3, ' M' );
           end
        else
           begin
           WriteLn( FileWrite );
           end;

        inc( LastHourPrinted );
        if LastHourPrinted > 23 then
           begin
           LastHourPrinted := 0;
           end;
        end;

     TotalContacts := TotalContacts + LogHourTotals[ HourIndex ].QSOs
        [ AllBands, Both ];
     totalMults := totalMults + LogHourTotals[ HourIndex ].Mults
        [ AllBands, Both ];
     TotalQSOPoints := TotalQSOPoints + LogHourTotals[ HourIndex ].QSOPoints
        [ AllBands, Both ];

     if DoingDay1 then
        begin

        for TempBand := Band160 to Band10 do
           begin
           Day1QSOTotals[ TempBand ] := Day1QSOTotals[ TempBand ] + LogHourTotals
              [ HourIndex ].QSOs[ TempBand, Both ];
           Day1MultTotals[ TempBand ] := Day1MultTotals[ TempBand ] +
              LogHourTotals[ HourIndex ].Mults[ TempBand, Both ];
           end;
        end
     else
        begin
        for TempBand := Band160 to Band10 do
           begin
           Day2QSOTotals[ TempBand ] := Day2QSOTotals[ TempBand ] + LogHourTotals
              [ HourIndex ].QSOs[ TempBand, Both ];
           Day2MultTotals[ TempBand ] := Day2MultTotals[ TempBand ] +
              LogHourTotals[ HourIndex ].Mults[ TempBand, Both ];
           end;
        end;

     with LogHourTotals[ HourIndex ] do
        begin
        Write( FileWrite, ThisHour:2 );

        for Band := Band160 to Band10 do
           begin
           if QSOs[ Band, Both ] > 0 then
              begin
              Write( FileWrite, QSOs[ Band, Both ]:6, '/', Mults[ Band, Both ] );
              if Mults[ Band, Both ] < 10 then
                 begin
                 Write( FileWrite, ' ' );
                 end;
              end
           else
              begin
              Write( FileWrite, '     --- ' );
              end;
           end;

        Write( FileWrite, QSOs[ AllBands, Both ]:5, '/',
           Mults[ AllBands, Both ] );

        if Mults[ AllBands, Both ] < 10 then
           begin
           Write( FileWrite, ' ' );
           end;

        Write( FileWrite, TotalContacts:6, '/', totalMults );

        if totalMults < 10 then
           begin
           Write( FileWrite, ' ' );
           end;
        if totalMults < 100 then
           begin
           Write( FileWrite, ' ' );
           end;
        if ShowScore then
           begin
           Score := TotalQSOPoints * totalMults / 1000000;
           WriteLn( FileWrite, Score:6:3, ' M' );
           end
        else
           begin
           WriteLn( FileWrite );
           end;
        end;

     ValChecked( LogHourTotals[ HourIndex ].HourName, LastHourPrinted, Result );
     inc( HourIndex );
     end;

  TotalDay1QSOs := Day1QSOTotals[ Band160 ] + Day1QSOTotals[ Band80 ] +
     Day1QSOTotals[ Band40 ] + Day1QSOTotals[ Band20 ] + Day1QSOTotals[ Band15 ]
     + Day1QSOTotals[ Band10 ];

  TotalDay1Mults := Day1MultTotals[ Band160 ] + Day1MultTotals[ Band80 ] +
     Day1MultTotals[ Band40 ] + Day1MultTotals[ Band20 ] + Day1MultTotals
     [ Band15 ] + Day1MultTotals[ Band10 ];

  TotalDay2QSOs := Day2QSOTotals[ Band160 ] + Day2QSOTotals[ Band80 ] +
     Day2QSOTotals[ Band40 ] + Day2QSOTotals[ Band20 ] + Day2QSOTotals[ Band15 ]
     + Day2QSOTotals[ Band10 ];

  TotalDay2Mults := Day2MultTotals[ Band160 ] + Day2MultTotals[ Band80 ] +
     Day2MultTotals[ Band40 ] + Day2MultTotals[ Band20 ] + Day2MultTotals
     [ Band15 ] + Day2MultTotals[ Band10 ];

  Write( FileWrite, 'D1' );

  for Band := Band160 to Band10 do
     begin
     Write( FileWrite, Day1QSOTotals[ Band ]:5, '/', Day1MultTotals[ Band ] );
     if Day1MultTotals[ Band ] < 10 then
        begin
        Write( FileWrite, ' ' );
        end;
     if Day1MultTotals[ Band ] < 100 then
        begin
        Write( FileWrite, ' ' );
        end;
     end;

  WriteLn( FileWrite, '        ', TotalDay1QSOs:6, '/', TotalDay1Mults );

  if not DoingDay1 then
     begin
     Write( FileWrite, 'D2' );

     for Band := Band160 to Band10 do
        begin
        Write( FileWrite, Day2QSOTotals[ Band ]:5, '/', Day2MultTotals[ Band ] );
        if Day2MultTotals[ Band ] < 10 then
           begin
           Write( FileWrite, ' ' );
           end;
        if Day2MultTotals[ Band ] < 100 then
           begin
           Write( FileWrite, ' ' );
           end;
        end;

     WriteLn( FileWrite, '        ', TotalDay2QSOs:6, '/', TotalDay2Mults );
     end;

  Write( FileWrite, 'TO' );

  for Band := Band160 to Band10 do
    // if Band >= Band40 then
     begin
     Write( FileWrite, ( Day1QSOTotals[ Band ] + Day2QSOTotals[ Band ] ):5, '/',
        Day1MultTotals[ Band ] + Day2MultTotals[ Band ] );

     if Day1MultTotals[ Band ] + Day2MultTotals[ Band ] < 10 then
        begin
        Write( FileWrite, ' ' );
        end;
     if Day1MultTotals[ Band ] + Day2MultTotals[ Band ] < 100 then
        begin
        Write( FileWrite, ' ' );
        end;
     end;

  WriteLn( FileWrite, '        ', TotalDay1QSOs + TotalDay2QSOs:6, '/',
     TotalDay1Mults + TotalDay2Mults );

  Write( FileWrite, ' ' );
  (* NO PREVIEW OF A FILE THAT IS NOT THERE: CloseExportText has told the
    operator (issue 313). *)
  if CloseExportText( FileWrite, True ) then
     begin
     FilePreview;
     end;
  end;

procedure FinishOutLastHour;

  { This routine will look at the last QSO processed by the PLeftOnBiState
    machine to see if we should fill in the last few minutes of the contest
    with the band of the last QSO.  This is done if the interval is less
    than 10 minutes. }

  var
    LastMinuteString: Str20;
    Minute, LastMinute, Result: integer;

  begin
  with PLeftOnBiState do
     begin

     LastMinuteString := PostcedingString( LastTimeString, ':' );

     ValChecked( LastMinuteString, LastMinute, Result );

     if ( LastMinute >= 50 ) and ( LastMinute < 59 ) then
        begin
        for Minute := LastMinute + 1 to 59 do
           begin
           inc( LogHourTotals[ LastHourIndex ].Minutes[ LastBand, Both ] );
           inc( LogHourTotals[ LastHourIndex ].Minutes[ AllBands, Both ] );
           end;
        end;

     end;
  end;

procedure CheckTimeOnByBand( LastHour: integer );

  { This procedure will look through the LogHourTotals to make sure that the
    individual band on times add up to the hourly on time (as indicated in
    the All, Both cell).  If the total of the band times exceeds that of
    the All, Both number, the band will the longest on time during the
    hour will have its time adjusted to make the total come out correctly. }

  var
    Correction, HourTotal, BiggestBandTotal, HourIndex: integer;
    Band, BiggestBand: BandType;

  begin
  for HourIndex := 0 to LastHour do
     begin
     HourTotal        := 0;
     BiggestBand      := NoBand;
     BiggestBandTotal := 0;

     for Band := Band160 to BandLight do
        begin
        HourTotal := HourTotal + LogHourTotals[ HourIndex ].Minutes
           [ Band, Both ];

        if LogHourTotals[ HourIndex ].Minutes[ Band, Both ] > BiggestBandTotal
        then
           begin
           BiggestBandTotal := LogHourTotals[ HourIndex ].Minutes[ Band, Both ];
           BiggestBand      := Band;
           end;
        end;

     Correction := LogHourTotals[ HourIndex ].Minutes[ AllBands, Both ] -
        HourTotal;

     if Correction <> 0 then
        begin
        LogHourTotals[ HourIndex ].Minutes[ BiggestBand, Both ] :=
           LogHourTotals[ HourIndex ].Minutes[ BiggestBand, Both ] + Correction;
        end;

     end;
  end;

procedure ContinentReport;
  label
    1;
  type
    ContListType = ( USA, Canada, na, SA, eu, { UA, } af, ASI, Japan, OC, UK );
  const
    ContListNames: array [ ContListType ] of string[ 7 ] = ( '    USA',
       ' Canada', '     NA', '     SA', '   Euro' { , '     UA' } , 'African',
       '  Asian', '  Japan', '  Ocean', 'Unknown' );
  const
    MaxUnknownCalls = 10;

  var
    Band: BandType;
    ID, Call: CallString;
    CallAddress, AllBandTotal: integer;
    ContTotals: array [ BandType, ContListType ] of integer;
    ContestBands: array [ 0 .. Ord( Band12 ) ] of BandType;
    ContestBandCount, ColumnIndex: integer;
    HeaderLine, RuleLine: string;
    Cont, ListContinent: ContListType;
    TempQSOTotals: array [ BandType ] of integer;
    UnknownCalls: array [ BandType, 0 .. MaxUnknownCalls - 1 ] of CallString;
    FileWrite: Text;
  begin
  MakeReportFileName( 'Continent List.txt' );
  FillChar(TempQSOTotals, SizeOf( TempQSOTotals ), 0);
  FillChar(ContTotals, SizeOf( ContTotals ), 0);
  if not OpenExportTextNamed( FileWrite, string( ReportsFilename ) ) then
     begin
     Exit;
     end;

  if not LogSourceOpen then
     begin
     (* An abandoned report leaves no file, and an earlier good one stays. *)
     CloseExportText( FileWrite, False );
     Exit;
     end;

  TotalLogQSOs := 0;
  LogSourceRewind;
1:
  if LogSourceNext( TempRXData ) then
     begin
     // if CorrectContestExchange then
     if GoodLookingQSO then
        begin
        inc( TempQSOTotals[ TempRXData.Band ] );

        Call := StandardCallFormat( TempRXData.Callsign, true );

        ID := TempRXData.QTH.CountryID;
        // if ID = 'UA' then
        // ListContinent := UA
        // else
        if ID = 'K' then
           begin
           ListContinent := USA
           end
        else
          if ID = 'VE' then
             begin
             ListContinent := Canada
             end
          else
            if ID = 'JA' then
               begin
               ListContinent := Japan
               end
            else
               begin
               case TempRXData.QTH.Continent of
                 NorthAmerica:
                   ListContinent := na;
                 SouthAmerica:
                   ListContinent := SA;
                 Europe:
                   ListContinent := eu;
                 Africa:
                   ListContinent := af;
                 Asia:
                   ListContinent := ASI;
                 Oceania:
                   ListContinent := OC;
                 else
                   ListContinent := UK;
               end;
               end;

        inc( ContTotals[ TempRXData.Band, ListContinent ] );

        if ListContinent = UK then
          if ContTotals[ TempRXData.Band, UK ] <= MaxUnknownCalls then
             begin
             UnknownCalls[ TempRXData.Band, ContTotals[ TempRXData.Band, UK ] -
                1 ] := Call;
             end;

        end;
     goto 1;
     end;
  LogSourceClose;

  WriteLn( FileWrite );
  WriteLnVarCenter( FileWrite, Settings.Contest.Title );
  // WriteLn(FileWrite);
  WriteLnVarCenter( FileWrite, 'Continent List' );
  WriteLn( FileWrite );

  (* ONLY THE CONTEST'S OWN BANDS (NY4I, 2026-11-20: ARRL 10 listed 160 to 12).
    The header used to name nine bands while each row carried six values and
    then the total, so the total sat under the 30 column. One list of columns
    now feeds the header, every row and the total row. *)
  ContestBandCount := 0;
  for Band := Band160 to Band12 do
     begin
     if ContestIdentity( Contest ).UsesBand( Band ) then
        begin
        ContestBands[ ContestBandCount ] := Band;
        inc( ContestBandCount );
        end;
     end;

  HeaderLine := '                 ';
  RuleLine   := '                 ';
  for ColumnIndex := 0 to ContestBandCount - 1 do
     begin
     HeaderLine := HeaderLine + Format( '%6s',
        [ Trim( BandStringsArray[ ContestBands[ ColumnIndex ] ] ) ] );
     RuleLine := RuleLine + '   ---';
     end;
  WriteLn( FileWrite, HeaderLine + '    ALL' );
  WriteLn( FileWrite, RuleLine + '    ---' );

  for Cont := USA to UK do
     begin
     Write( FileWrite, '  ' + ContListNames[ Cont ] + ' calls =' );

     // if not DoingDupingFile then
     begin
     AllBandTotal := 0;

     for ColumnIndex := 0 to ContestBandCount - 1 do
        begin
        Write( FileWrite, ContTotals[ ContestBands[ ColumnIndex ], Cont ]:6 );
        AllBandTotal := ContTotals[ ContestBands[ ColumnIndex ], Cont ] + AllBandTotal;
        end;

     WriteLn( FileWrite, AllBandTotal:7 );
     end;
     // else
     // WriteLn(FileWrite, ContTotals[Band160, Cont]: 6);
     if Cont = OC then
        begin
        WriteLn( FileWrite, '' );
        end;
     end;

  WriteLn( FileWrite, '' );

  Write( FileWrite, '    Total calls =' );

  // if not DoingDupingFile then
  begin
  AllBandTotal := 0;
  for ColumnIndex := 0 to ContestBandCount - 1 do
     begin
     Write( FileWrite, TempQSOTotals[ ContestBands[ ColumnIndex ] ]:6 );
     AllBandTotal := TempQSOTotals[ ContestBands[ ColumnIndex ] ] + AllBandTotal;
     end;
  WriteLn( FileWrite, AllBandTotal:7 );
  end;
  // else
  // WriteLn(FileWrite, TempQSOTotals[Band160]: 6);

  WriteLn( FileWrite );

  for Band := Band160 to Band12 do
    if ContTotals[ Band, UK ] > 0 then
       begin
       // TempString := BandString[Band];
       // GetRidOfPrecedingSpaces(TempString);
       // if not DoingDupingFile then
       Write( FileWrite, 'Unknowns on ', BandStringsArray[ Band ], ' = ' );
       // else
       // Write(FileWrite, 'Unknowns = ');

       for CallAddress := 0 to ContTotals[ Band, UK ] - 1 do
         if CallAddress < MaxUnknownCalls then
            begin
            Write( FileWrite, UnknownCalls[ Band, CallAddress ], ' ' );
            end;

       WriteLn( FileWrite );
       end;

  if CloseExportText( FileWrite, True ) then
     begin
     FilePreview;
     end;
  end;

procedure QSOsByCountryByBand;
  begin

  // WriteLnCenter('SHOW TOTAL QSOs BY COUNTRY BY BAND');
  // WriteLn('This report will show the number of QSOs made in each country by band');

  // GenerateCountryMultiplierTotals;
  // if not CheckLog then exit;
  if GenerateCountryMultiplierTotals then
     begin
     PrintQSOsByCountry;
     end;
  // windows.FreeResource()

  end;

function GenerateCountryMultiplierTotals: boolean;

  { This procedure will go through the log file and determine how many QSOs
    were made with each country - and record the callsign of the first QSO
    for each country.  The results are saved in the structure
    CountryMultTotals. }
  label
    1;
  begin
  GenerateCountryMultiplierTotals := False;
  CountryMultTotals := Default( CountryMultiplierArray );
  if not LogSourceOpen then
     begin
     Exit;
     end;
  LogSourceRewind;
  TotalLogQSOs := 0;
1:
  if LogSourceNext( TempRXData ) then
     begin
     if GoodLookingQSO then
        begin
        inc( TotalLogQSOs );
        if TempRXData.QTH.Country <= MaxCountries - 1 then
          if TempRXData.QTH.Country > 0 then
             begin
             if CountryMultTotals[ TempRXData.Band, TempRXData.QTH.Country ]
                .TotalQSOs = 0 then
                begin
                CountryMultTotals[ TempRXData.Band, TempRXData.QTH.Country ]
                   .FirstCall := TempRXData.Callsign;
                end;

             if TempRXData.QTH.Country <> MAXWORD { >= 0 } then
                begin
                inc( CountryMultTotals[ TempRXData.Band, TempRXData.QTH.Country ]
                   .TotalQSOs );
                end;
             end;
        end;
     goto 1;
     end;
  LogSourceClose;
  GenerateCountryMultiplierTotals := true;
  end;

procedure PrintQSOsByCountry;

  var
    Count, CountryIndex: integer;
    FileWrite: Text;

    tCountryName: string;
    tCountryID: string;
    TotalCountryQSOs: LONGINT;
    TempBand: BandType;
  begin

  MakeReportFileName( 'qsosbycountry.txt' );
  if not OpenExportTextNamed( FileWrite, string( ReportsFilename ) ) then
     begin
     Exit;
     end;

  WriteLn( FileWrite );
  WriteLnVarCenter( FileWrite, Settings.Contest.Title );
  WriteLnVarCenter( FileWrite, 'QSOs MADE IN EACH COUNTRY' );
  WriteLn( FileWrite );
  WriteLn( FileWrite );
  WriteLn( FileWrite,
     '     Country               Prefix   160   80   40   20   15   10  Total  Percent' );
  WriteLn( FileWrite,
     '     -------               ------  ---- ---- ---- ---- ---- ----  -----  -------' );

  Count        := 0;
  CountryIndex := 0;

  // while ctyGetCountryID(CountryIndex) <> '' do
  while CountryIndex < CTY.ctyNumberCountries do
     begin

     if ( CountryMultTotals[ Band160, CountryIndex ].TotalQSOs > 0 ) or
        ( CountryMultTotals[ Band80, CountryIndex ].TotalQSOs > 0 ) or
        ( CountryMultTotals[ Band40, CountryIndex ].TotalQSOs > 0 ) or
        ( CountryMultTotals[ Band20, CountryIndex ].TotalQSOs > 0 ) or
        ( CountryMultTotals[ Band15, CountryIndex ].TotalQSOs > 0 ) or
        ( CountryMultTotals[ Band10, CountryIndex ].TotalQSOs > 0 ) then

        begin
        inc( Count );
        TotalCountryQSOs := 0;
        tCountryName     := ctyGetCountryName( CountryIndex );
        (* WAS @CTY.ctyTable[i].ID[1] read as a PAnsiChar. ID is a
          ShortString -- it carries a LENGTH, not a NUL -- so that pointer
          walked until it happened to meet a zero byte, which is the next
          field of the next record when the id is a full-width one.
          ctyGetCountryIdByIndex reads it through its length. *)
        tCountryID       := ctyGetCountryIdByIndex( CountryIndex );
        // Issue #998: asm-push wsprintf -> SysUtils.Format, written straight to the
        // text file. %4u=Count, %-23s=country name, %-5s=country ID.
        Write( FileWrite, sysutils.Format( '%4u %-23s %-5s',
           [ Count, tCountryName, tCountryID ] ) );

        for TempBand := Band160 to Band10 do
           begin
           if CountryMultTotals[ TempBand, CountryIndex ].TotalQSOs > 0 then
              begin
              Write( FileWrite, CountryMultTotals[ TempBand, CountryIndex ]
                 .TotalQSOs:5 )
              end
           else
              begin
              Write( FileWrite, '    -' );
              end;
           TotalCountryQSOs := TotalCountryQSOs + CountryMultTotals
              [ TempBand, CountryIndex ].TotalQSOs;
           end;

        Write( FileWrite, TotalCountryQSOs:7 );
        WriteLn( FileWrite, ( ( TotalCountryQSOs * 100 ) / TotalLogQSOs ):8:2 );

        end;
     inc( CountryIndex );
     end;

  // Write(FileWrite, ' ');
  if CloseExportText( FileWrite, True ) then
     begin
     FilePreview;
     end;

  end;

(* THE EDI FILE'S TName: the session's contest name, or the contest's
   Cabrillo name when the session's name is not 7-bit ASCII. Handed both
   rather than reading the globals, so a test can ask it.

   Design Q42 (2026-10-17) restored the OZCHR contests' session names in
   Cyrillic. That name is for the screen; an interchange header is kept to
   ASCII, as the Cabrillo CONTEST: line already is (it is CabrilloName, never
   the session's name). Every other contest's session name is ASCII, so this
   writes exactly what it wrote before for each of them. *)
function EDIContestName(const aSessionName: string; aContest: TContestHandle): string;
var
   i: integer;
begin
   Result := aSessionName;
   for i := 1 to Length( Result ) do
      begin
      if Ord( Result[ i ] ) > 127 then
         begin
         Result := ContestIdentity( aContest ).CabrilloName;
         Exit;
         end;
      end;
end;

procedure ExportToEDI;
  var
    Band: BandType;
  begin
  for Band := Band160 to BandLight do
     begin
     ExportToEDIByBand( Band );
     end;
  end;

procedure ExportToEDIByBand( Band: BandType );
  label
    1;
  var
    TempTag: CabrilloTags;
    AddressLine: string;
    exportKept: boolean;
  const
    EDI_ModeCodes: array [ ModeType ] of integer  = ( 2, 7, 1, 0, 0, 6 );
    EDI_NewArray: array [ boolean ] of string  = ( '', 'N' );
    EDI_DupeArray: array [ boolean ] of string = ( '', 'D' );
  begin
  if QSOTotals[ Band, Both ] = 0 then
     begin
     Exit;
     end;

  (* The folder is chosen after DeleteSlashes, which cleans the CALL's slash
    out of the name and leaves the path of the log. *)
  SetCharBuffer( tReportsFilename,
     ( CharBufferText( TR4W_LOG_PATH_NAME )
                 + Settings.My.Call + '_'
                 + string( BandStringsArrayWithOutSpaces[ Band ] ) + '.EDI' ) );

  DeleteSlashes( tReportsFilename );
  SetCharBuffer( tReportsFilename,
     LogOutputFilePath( wfExport, CharBufferText( tReportsFilename ) ) );
  if not OpenExportFile then
     begin
     Exit;
     end;

  if not LogSourceOpen then
     begin
     CloseExportFile( False );
     Exit;
     end;

  (* THE FOUR ADDRESS TAGS, JOINED.  Was lstrcatA into wsprintfBuffer after a
     ZeroMemory; a string says the same thing and cannot overrun the buffer,
     which the concatenation of four unbounded header fields could.  Empty tags
     are skipped, so only a value contributes its trailing space -- unchanged. *)
  AddressLine := '';
  for TempTag := ctAddress to ctAddressCountry do
     begin
     if CabrilloTagText( TempTag ) <> '' then
        begin
        AddressLine := AddressLine + CabrilloTagText( TempTag ) + ' ';
        end;
     end;

  // Issue #998: asm-push wsprintf -> SysUtils.Format. cdecl arg order is
  // Settings.Contest.Name, Settings.My.Call, grid, BandString, Name, Address, Section, QSOcount.
  sWriteFileFromString( tReportFileWrite,
     sysutils.Format( '[REG1TEST;1]'#13#10 + 'TName=%s'#13#10 + 'PCall=%s'#13#10
     + 'PWWLo=%s'#13#10 + 'PBand=%s'#13#10 + 'RName=%s'#13#10 + 'PAdr1=%s'#13#10
     + 'PSect=%s'#13#10 + '[QSORecords;%u]'#13#10,
     [ EDIContestName( string( Settings.Contest.Name ), Contest ),
     string(Settings.My.Call), Settings.My.ResolvedGrid,
     string( EDIFBANDSTRINGSARRAY[ Band ] ),
     CabrilloTagText( ctName ),
     AddressLine,
     CabrilloTagText( ctCategoryOperator ), QSOTotals[ Band, Both ] ] ) );

  LogSourceRewind;
1:
  if LogSourceNext( TempRXData ) then
     begin
     if GoodLookingQSO then
        begin
        if TempRXData.Band <> Band then
           begin
           goto 1;
           end;
        // Issue #998: asm-push wsprintf -> SysUtils.Format. cdecl arg order is
        // date (Year/Month/Day), time (Hour/Minute), callsign, mode code,
        // rst-sent, sent-qso#, rst-rcvd, rcvd-qso#, rcvd-WWL, qso-points,
        // new-WWL, new-DXCC, dupe.  %02d -> %.2d (always non-negative here).
        // The new/dupe flag arrays are nil when false -> string(nil) = '' (EDI
        // blank field).
        //
        // The two QSO-number fields were C '%03d' = zero-pad to WIDTH 3 with the
        // sign counted in the width (-1 -> "-01").  Delphi '%.3d' pads DIGITS
        // (-1 -> "-001"), which differs for negatives (the "no serial" sentinel
        // is -1).  We reproduce C semantics with '%.*d' and precision = 3 minus
        // the sign character, supplied as an argument before each value.
        sWriteFileFromString( tReportFileWrite,
           sysutils.Format( '%.2d%.2d%.2d;' + { date }
           '%.2d%.2d;' + { time }
           '%s;' + { callsign }
           '%d;' + { mode code }
           '%d;' + { rst sent }
           '%.*d;' + { sent qso number (C %03d) }
           '%d;' + { rst received }
           '%.*d;' + { received qso number (C %03d) }
           ';' + { Received Exchange }
           '%s;' + { Received WWL }
           '%d;' + { QSO points }
           ';' + { New-Exchange }
           '%s;' + { New-WWL }
           '%s;' + { New-DXCC }
           '%s' + { Duplicate-QSO }
           #13#10, [ TempRXData.tSysTime.qtYear, TempRXData.tSysTime.qtMonth,
           TempRXData.tSysTime.qtDay, TempRXData.tSysTime.qtHour,
           TempRXData.tSysTime.qtMinute,
           string(TempRXData.Callsign),
           EDI_ModeCodes[ TempRXData.Mode ], TempRXData.RSTSent,
           3 - Ord( TempRXData.NumberSent < 0 ), TempRXData.NumberSent,
           TempRXData.RSTReceived, 3 - Ord( TempRXData.NumberReceived < 0 ),
           TempRXData.NumberReceived,
           string(TempRXData.QTHString),
           TempRXData.QSOPoints, string( EDI_NewArray[ TempRXData.DomesticMult ]
           ), string( EDI_NewArray[ TempRXData.DXMult ] ),
           string( EDI_DupeArray[ TempRXData.ceDupe ] ) ] ) );

        end;
     goto 1;
     end;
  exportKept := CloseExportFile( True );
  LogSourceClose;

  if exportKept then
     begin
     PreviewFileNameAddress := CharBufferText(tReportsFilename);
     FilePreview;
     end;
  end;

(* THE MY-STATION HALF OF AN EXCHANGE, AS THIS SESSION SENDS IT -- what every
  exporter hands a contest (TMyStationExchange).

  ONE BUILDER, 2026-10-13. It was filled field by field in two places -- the
  Cabrillo writer and GetMyExchangeForExport -- and they had drifted: the
  Cabrillo copy never set MyPark. Nothing in Cabrillo reads it, so no file
  changes; the third reader, POTA's ADIF activation fields, is why it is one
  function now. *)
function CurrentMyStationExchange(aContest: TContestBase): TMyStationExchange; overload;
begin
   (* The state SENT in this contest, NOT MY STATE -- design 7.11 (M9a). A
     contest that sends nothing there, or the grid, says so for the session;
     the operator's MY STATE is untouched. *)
   Result.MyState      := SentMyState;
   Result.MyGrid       := Settings.My.ResolvedGrid;
   Result.MyName       := Settings.My.ResolvedName;
   Result.MyZone       := ZoneSentForThisContest(aContest);
   Result.MyFDClass    := Settings.My.ResolvedFdClass;
   Result.MySection    := Settings.My.ResolvedSection;
   Result.MyCheck      := Settings.My.ResolvedCheck;
   Result.MyPrec       := Settings.My.ResolvedPrec;
   Result.MyFOCNumber  := Settings.My.ResolvedFocNumber;
   Result.MyPostalCode := Settings.My.ResolvedPostalCode;
   Result.MyPark       := Settings.My.ResolvedPark;
   Result.MyPrefecture := Settings.My.ResolvedPrefecture;
   Result.MyPowerClass := Settings.My.ResolvedPowerClass;
   (* Only a number stated for THIS contest -- see SessionMemberNoSent. *)
   Result.MyMemberNo   := SessionMemberNoSent;
   Result.MyBranchNumber := Settings.My.ResolvedBranchNumber;
   (* Only a state stated for THIS log -- see TMyStationExchange. *)
   Result.MyStatedState := '';
   if Settings.My.ResolvedIsContests(sfState) then
      begin
      Result.MyStatedState := Settings.My.ResolvedState;
      end;
   Result.QTHReceivedBefore := '';
end;

procedure NoteQTHReceived(const aQso: ContestExchange; var aLast: string);
var
   received: string;
begin
   received := Trim(string(aQso.QTHString));
   if (received <> '') and LogRecordIsContact(aQso) then
      begin
      aLast := received;
      end;
end;

function QTHReceivedBeforeIn(const aRows: array of ContestExchange;
                             aQSOID1, aQSOID2: Cardinal): string;
var
   i: integer;
begin
   Result := '';
   for i := Low(aRows) to High(aRows) do
      begin
      if ((aQSOID1 <> 0) or (aQSOID2 <> 0)) and
         (aRows[i].ceQSOID1 = aQSOID1)      and
         (aRows[i].ceQSOID2 = aQSOID2)      then
         begin
         Exit;
         end;
      NoteQTHReceived(aRows[i], Result);
      end;
end;

(* What the newest contact of the open log gave us: read from the end, and no
  further back than the first contact that gave a QTH. The CW sender, the main
  window and every message preview ask this, so it must not read the whole log. *)
function NewestQTHReceived(aCount: Int64): string;
const
   ROWS_AT_A_TIME = 50;
var
   rows: array of ContestExchange;
   first: Int64;
   size: integer;
begin
   Result := '';
   first := aCount;
   while (Result = '') and (first > 0) do
      begin
      size := ROWS_AT_A_TIME;
      if first < size then
         begin
         size := first;
         end;
      first := first - size;
      rows := nil;
      SetLength(rows, size);
      SetLength(rows, LogSourceReadRange(first, rows));
      Result := QTHReceivedBeforeIn(rows, 0, 0);
      end;
end;

(* aMy with what the contact before aQso gave us, from the open log, and only in a
  contest that passes a QTH on. A logged contact (it has ids) is looked for from
  the start: an exporter, which walks the log anyway, carries the QTH with
  NoteQTHReceived instead. *)
function WithQTHReceivedBefore(aContest: TContestBase; const aMy: TMyStationExchange;
                               const aQso: ContestExchange): TMyStationExchange;
var
   rows: array of ContestExchange;
   count: Int64;
begin
   Result := aMy;
   if not aContest.PassesOnReceivedQTH then
      begin
      Exit;
      end;
   count := LogSourceRecordCount;   (* -1 when no log is open *)
   if count <= 0 then
      begin
      Exit;
      end;
   if (aQso.ceQSOID1 = 0) and (aQso.ceQSOID2 = 0) then
      begin
      Result.QTHReceivedBefore := NewestQTHReceived(count);
      Exit;
      end;
   rows := nil;
   SetLength(rows, count);
   SetLength(rows, LogSourceReadRange(0, rows));
   Result.QTHReceivedBefore := QTHReceivedBeforeIn(rows, aQso.ceQSOID1, aQso.ceQSOID2);
end;

function SessionQTHPassedOn(out aPassesOn: boolean): string;
var
   sessionContest: TContestBase;
begin
   Result := '';
   sessionContest := ActiveContest(Contest);
   aPassesOn := (sessionContest <> nil) and sessionContest.PassesOnReceivedQTH;
   if aPassesOn then
      begin
      Result := sessionContest.QTHPassedOn(
         WithQTHReceivedBefore(sessionContest, CurrentMyStationExchange(sessionContest),
                               Default(ContestExchange)));
      end;
end;

(* THE EXCHANGE THE OPERATOR IS ABOUT TO SEND, as the main window shows it
  (issue 355). The contest states it (TContestBase.SentExchangeDisplayText),
  from the SAME station half every exporter hands it -- the builder above --
  and a probe for the next contact:

    NumberSent  LOGEDIT.NextSerialToSend, the serial the next QSO is given
                (MainUnit.ParametersOkay);
    RSTSent     the report the next QSO is given on aMode. A COPY of
                ParametersOkay's rule (RS SENT on phone and FM, else RST
                SENT); if that rule changes, change this with it;
    Mode, Band  the active ones, handed in.

  DISPLAY ONLY: it reads the session and writes nothing. *)
function NextContactProbe(aMode: ModeType; aBand: BandType): ContestExchange;
begin
   Result := Default(ContestExchange);
   Result.Mode := aMode;
   Result.Band := aBand;
   Result.NumberSent := NextSerialToSend;
   if aMode in [Phone, FM] then
      begin
      Result.RSTSent := Settings.Log.RsSent;
      end
   else
      begin
      Result.RSTSent := Settings.Log.RstSent;
      end;
end;

function SessionSentExchangeDisplayText(aMode: ModeType; aBand: BandType): string;
var
   sessionContest: TContestBase;   (* NOT 'contest': Pascal is case-blind and that is the global Contest *)
   probe: ContestExchange;
begin
   Result := '';
   sessionContest := ActiveContest(Contest);
   if sessionContest = nil then
      begin
      Exit;
      end;
   probe := NextContactProbe(aMode, aBand);
   Result := sessionContest.SentExchangeDisplayText(string(Settings.My.Call),
                WithQTHReceivedBefore(sessionContest, CurrentMyStationExchange(sessionContest), probe),
                probe);
end;

function SessionSentExchange(aMode: ModeType; aBand: BandType;
                             out aReport: string): TSentExchange;
var
   sessionContest: TContestBase;
   station: TMyStationExchange;
   probe: ContestExchange;
begin
   Result := nil;
   aReport := '';
   sessionContest := ActiveContest(Contest);
   if sessionContest = nil then
      begin
      Exit;
      end;
   probe := NextContactProbe(aMode, aBand);
   station := WithQTHReceivedBefore(sessionContest, CurrentMyStationExchange(sessionContest), probe);
   if RoverState.Active then
      begin
      station := MyStationExchangeWithRoverPlace(station, SentPlaceNow);
      end;
   if aMode = CW then
      begin
      aReport := ContestDefaultSignalReport(sessionContest);
      end
   else
      begin
      aReport := IntToStr(probe.RSTSent);
      end;
   Result := sessionContest.SentExchange(string(Settings.My.Call), station, probe);
end;

function SessionSentExchangeMessageText(aMode: ModeType; aBand: BandType): string;
var
   sent: TSentExchange;
   report: string;
begin
   Result := '';
   sent := SessionSentExchange(aMode, aBand, report);
   if sent = nil then
      begin
      Exit;
      end;
   try
      Result := sent.MessageText(report);
   finally
      sent.Free;
   end;
end;

function StatedExchangeAtSetUp(aContest: TContestBase; const aState: string): TSentExchange;
var
   station: TMyStationExchange;
   probe: ContestExchange;
begin
   station := CurrentMyStationExchange(aContest);
   station.MyState := aState;
   probe := Default(ContestExchange);
   probe.Mode := CW;
   probe.RSTSent := 599;
   probe.NumberSent := 1;
   Result := aContest.SentExchange(string(Settings.My.Call), station, probe);
end;

(* OUR STATE AND OUR COUNTY, TAKEN APART as LogStoreCurrentMyFacts does for the
  row: in the host state of a QSO party MY STATE holds the party's own unit (PIN),
  and the state is the party's (FL). Anywhere else MY STATE is the state and no
  county is known. *)
procedure OurStateAndCounty(out aState, aCounty: string);
var
   facts: TQsoMyFacts;
begin
   aState := Settings.My.ResolvedState;
   aCounty := '';
   if not StationInHostState then
      begin
      Exit;
      end;
   facts := NotCapturedMyFacts;
   if ApplyPartyUnitToMyFacts(aState, facts) then
      begin
      aState := string(facts.State);
      aCounty := string(facts.SentUnit);
      end;
end;

function StationWordText(const aWord: string): string;
var
   station: TMyStationExchange;
   ourState: string;
   ourCounty: string;
begin
   Result := '';
   station := CurrentMyStationExchange(ActiveContest(Contest));
   if aWord = MESSAGE_TOKEN_MY_CALL then
      begin
      Result := string(Settings.My.Call);
      end
   else if aWord = MESSAGE_TOKEN_MY_STATE then
      begin
      OurStateAndCounty(ourState, ourCounty);
      Result := ourState;
      end
   else if aWord = MESSAGE_TOKEN_MY_CNTY then
      begin
      OurStateAndCounty(ourState, ourCounty);
      Result := ourCounty;
      end
   else if aWord = MESSAGE_TOKEN_MY_POWER then
      begin
      Result := station.MyPowerClass;
      end
   else if aWord = MESSAGE_TOKEN_MY_SECTION then
      begin
      Result := station.MySection;
      end
   else if aWord = MESSAGE_TOKEN_MY_CLASS then
      begin
      Result := station.MyFDClass;
      end
   else if aWord = MESSAGE_TOKEN_MY_NAME then
      begin
      Result := station.MyName;
      end
   else if aWord = MESSAGE_TOKEN_MY_GRID then
      begin
      Result := station.MyGrid;
      end
   else if aWord = MESSAGE_TOKEN_MY_ZONE then
      begin
      Result := station.MyZone;
      end
   else if aWord = MESSAGE_TOKEN_MY_CHECK then
      begin
      Result := station.MyCheck;
      end
   else if aWord = MESSAGE_TOKEN_MY_PRECEDENCE then
      begin
      Result := station.MyPrec;
      end
   else if aWord = MESSAGE_TOKEN_MY_PARK then
      begin
      Result := UnicodeStringReplace(station.MyPark, ',', ' ', [rfReplaceAll]);
      end;
   Result := UnicodeUpperCase(Trim(Result));
end;

(* THE SAME, FOR ONE LOGGED QSO -- FROM ITS RECORD (log schema 3, stage 4).

  A LOGGED QSO READS ITS RECORD (Q13): the exchange an export says we sent is
  built from where the station was for THAT QSO, not from today's settings.

  A ROW THAT RECORDED NO STATION (my_source NULL) IS THE SESSION'S, exactly as
  before (NY4I, ruling A) -- which is every corpus fixture, so no reference
  moves.

  A ROW THAT DID overlays the fields it records:
    MyGrid, MySection, MyPark   the row's
    MyZone                      the row's zone of the kind this contest sends
                                (ITU for an ITU-zone contest, else the CTY
                                zone mode's), '' when unknown -- and NOT
                                AT ALL where MY ZONE holds no station zone
                                (the European HF Championship's and KVP's
                                licence year, 2026-11-12):
                                uContestBase.SentZoneKindOfQSO -- where
                                the slot carries THE YEAR THE ROW SENT
                                (year_sent, issue 300)
    MyState                     the row's my_state, BUT ONLY WHEN THE SESSION
                                SENDS MY STATE ITSELF in that slot: a contest
                                whose set-up sends something else there (the
                                Cup of the RF sends the grid) keeps it -- my_state
                                is the place, not that slot
    MyName, MyFDClass, MyCheck, the row's (log schema 9, 2026-11-17 -- they
    MyPrec, MyPostalCode,       were the session's until then, and a
    MyFOCNumber                 precedence corrected after logging rewrote
                                every earlier QSO's sent line)

  A VALUE THAT HAS NOT CHANGED KEEPS THE SESSION'S TEXT. The record holds a
  zone as a number, so a stated '05' would come back '5'; asking "is it the
  same zone" first means a QSO whose station did not move writes exactly what
  it did. *)
function CurrentMyStationExchange(aContest: TContestBase;
                                  const aFacts: TQsoMyFacts;
                                  const aRoverQTH: string): TMyStationExchange; overload;
begin
   (* The rule is uContestBase.MyStationExchangeOfQSO, pinned there; this
     hands it the session's values and the two facts only the session knows:
     does it send MY STATE in the state slot, and which zone does the contest
     send. *)
   Result := MyStationExchangeOfQSO( CurrentMyStationExchange( aContest ), aFacts,
      SentMyState = Settings.My.ResolvedState,
      SentZoneKindOfQSO( aContest, CTY.ctyZoneMode ),
      (* THE YEAR THE ROW SENT, in a contest that sends one (issue 300). *)
      ContestReceivedYearKind( aContest ) );
   (* AND WHERE A ROVER SENT IT FROM (log schema 12): the record's
     ceRoverQTH, '' for every QSO not sent while roving. *)
   Result := MyStationExchangeWithRoverPlace( Result, aRoverQTH );
end;

function SentExchangeOfQSO(const aQso: ContestExchange;
                           const aFacts: TQsoMyFacts;
                           aWithCall: boolean): string;
var
   qsoContest: TContestBase;
   sent: TSentExchange;
begin
   (* The session's object when the QSO is of its contest: it holds the
     station, which decides what several contests send. *)
   qsoContest := LoggedQSOContest(aQso.ceContest);
   sent := qsoContest.SentExchange(ExportCallFor(aFacts),
                                   WithQTHReceivedBefore(qsoContest,
                                      CurrentMyStationExchange(qsoContest, aFacts,
                                                               string(aQso.ceRoverQTH)),
                                      aQso),
                                   aQso);
   try
      if aWithCall then
         begin
         Result := sent.Text;
         end
      else
         begin
         Result := sent.TextWithoutCall;
         end;
   finally
      sent.Free;
   end;
end;

(* OUR CALL FOR ONE LOGGED QSO is uLogSource.ExportCallFor (D5, log schema 3,
  stage 4): it moved there on 2026-10-23 so HamScore's one-QSO line asks the
  same routine as this writer. *)

(* THE EXCHANGE FAILURES OF ONE EXPORT RUN -- plan F25/F26/F27, NY4I
  2026-10-14: "we should report an error as the silent error is not good".

  Every QSO whose exchange could not be built is logged where it happens (an
  Error naming the contest and the QSO: TContestBase.TryFormatADIFSentExchange
  for the ADIF STX_STRING, FormatCabrilloSentExchange for a Cabrillo column).
  This is the OTHER half: the operator hears ONCE per export, not once per
  QSO, through showwarning -- which logs the text and, for a headless /EXPORT
  that has no one to dismiss a modal, stops there. An export run begins with
  BeginExchangeFailureReport and ends with ReportExchangeFailures. *)
var
  ExportExchangeFailures: integer;
  ExportExchangeFirstFailure: string;

procedure BeginExchangeFailureReport;
  begin
  ExportExchangeFailures := 0;
  ExportExchangeFirstFailure := '';
  end;

procedure NoteExchangeFailure( const aWhat: string );
  begin
  if ExportExchangeFailures = 0 then
     begin
     ExportExchangeFirstFailure := aWhat;
     end;
  inc( ExportExchangeFailures );
  end;

procedure ReportExchangeFailures( const aFileKind, aLeftOut: string );
  var
    msg: string;
  begin
  if ExportExchangeFailures = 0 then
     begin
     Exit;
     end;
  msg := sysutils.Format( '%s export: %d QSO(s) have no exchange of their own -- ' +
     '%s. First failure: %s. Each QSO is named in tr4w.log.',
     [ aFileKind, ExportExchangeFailures, aLeftOut, ExportExchangeFirstFailure ] );
  logger.Error( msg );
  showwarning( msg );
  end;

(* THE OBJECT THAT FORMATS THE EXCHANGE, WITH THE STATION when the contest has
  a class (F27). ContestIdentity has no station, so a contest whose layout
  moves with the entrant -- a Japanese JIDX entrant's ADIF STX_STRING (and a
  Dutch PACC entrant's, since Q22, 2026-10-16) and the Cabrillo columns of
  the other eight -- must be asked of the object
  ActiveContest holds. A classless contest has no ActiveContest, and the
  plain base ContestIdentity answers for it. aStation is that
  ActiveContest answer, nil or not. *)
function ExchangeContest( aStation: TContestBase ): TContestBase;
  begin
  if aStation <> nil then
     begin
     Result := aStation;
     end
  else
     begin
     Result := ContestIdentity( Contest );
     end;
  end;

(* THE STX_STRING FOR TempRXData, FOR THE CONTEST aContest -- the body of
  GetMyExchangeForExport, taking the active contest its caller already holds
  (M11 S5): the ADIF tail emitter asks it once per record beside the zone
  tag, and GetMyExchangeForExport fetches the contest for its other caller.

  THE EXCHANGE IS THE CONTEST'S -- M4, 2026-10-01. What is left here is the
  part that needs PostUnit's globals: filling the record, and deciding the
  QSO is a good one.

  F27 (2026-10-14): THE FORMAT IS ASKED OF aContest, the object that holds
  the station, through ExchangeContest. S9b had it asking ContestIdentity,
  which has no station, so a Japanese JIDX entrant exported the prefecture
  layout; S9c did the Cabrillo columns right.

  A STX_STRING THAT CANNOT BE BUILT IS '' -- LEFT OUT OF THE RECORD, AND
  REPORTED (NY4I 2026-10-14). It used to be the text 'Error generating my
  exchange', which a robot reads as an exchange: a made-up value is worse
  than a missing field. TryFormatADIFSentExchange has logged the contest,
  the QSO and the reason; this counts it for the once-per-export warning. *)
function MyExchangeForExport(aContest: TContestBase; const aMyFacts: TQsoMyFacts;
   const aSentExchange: AnsiString; const aRoverQTH, aQTHReceivedBefore: string): string;
  var
    my: TMyStationExchange;
    failure: string;
  begin
  (* AN IMPORTED QSO SENT WHAT ITS FILE SAYS (log schema 3, stage 4). Its
    exchange_sent IS that file's STX_STRING, verbatim (stage 2's D3 fix), and
    rebuilding it from parts would rewrite what the file states -- a file can
    name MY_STATE NE beside an STX_STRING that sent FL. A row logged HERE is
    not this case: its exchange_sent is the contest's CANONICAL form (the RTC
    and UDP spelling), not the ADIF one, so it is rebuilt -- from its record. *)
  if Length( RecordedSentExchange( aMyFacts, aSentExchange ) ) > 0 then
     begin
     Result := string( RecordedSentExchange( aMyFacts, aSentExchange ) );
     Exit;
     end;

  my := CurrentMyStationExchange(aContest, aMyFacts, aRoverQTH);
  my.QTHReceivedBefore := aQTHReceivedBefore;

  Result := '';
  if not GoodLookingQSO then
     begin
     (* Not an exchange failure: the QSO is deleted or has no band or mode.
       ExportToADIF never offers one; the external logger can. *)
     logger.Warn( 'STX_STRING left out: ' + string( TempRXData.Callsign ) +
        ' is not a good QSO (deleted, or no band or mode)' );
     Exit;
     end;

  if not ExchangeContest( aContest ).TryFormatADIFSentExchange( my,
     TempRXData, Result, failure ) then
     begin
     NoteExchangeFailure( failure );
     end;
  end;

// ---------------------------------------------------------------------------
// Tail emitter callback for uADIF.ExportADIFToString.
// Emits the contest-specific fields that uADIF.EmitADIFRecord skips because
// they need access to MainUnit/trdos globals (Settings.My.Call, MyFDClass, MySection,
// MyPark, mo.DomList, the active contest's zone list, etc.) or are gated on contest-specific
// reinterpretation of QTHString.  Called once per record.
// ---------------------------------------------------------------------------
(* THE ADIF COUNTY OF A QSO'S QTH -- 'HI,Hawaii', 'GA,Appling' -- or '' when
  the QTH is no county of aContest's (a state, a province, DX, a grid, a
  party with no ADIF county enumeration). The CNTY the export writes for the
  worked station, lifted out of it unchanged (issues 133 and 87) so our own
  my_county while roving is the same rule: the party says whose county
  (ADIFCountyState) and its name (ADIFCountyName over its county file's
  display name, CountyFileCountyName -- Hawaii's district-to-county
  crosswalk). aContest is the object that holds the station; nil answers ''.

  THE NAME IS THE PARTY'S COUNTY FILE'S, NOT THE SESSION'S MULTIPLIER LIST'S
  (2026-11-20). The list (mo.DomList's AltName) knew a county only where the
  session had loaded the county file -- an out-of-state entrant. An in-state
  session's file files every county under the host state ('Pin > Fl'), so an
  in-state station wrote no CNTY for an in-state county and no my_county for
  itself. Out of state the two answers are the same, key for key
  (uTestRoverState.Test_TheCountyFileNamesWhatTheListNamed). *)
function ADIFCountyOfQSO( aContest: TContestBase; const aQso: ContestExchange ): string;
  var
    stateCode: string;
    fileName: string;
    countyName: string;
  begin
  Result := '';
  if aContest = nil then
     begin
     Exit;
     end;
  stateCode := aContest.ADIFCountyState( aQso );
  if ( stateCode <> '' ) and aContest.WritesADIFCounty and
     ( aQso.QTHString <> '' ) and
     ( length( aQso.QTHString ) <> 2 ) then
     begin
     (* THE COUNTY NAME IS THE PARTY'S (ADIFCountyName, #118): the list's
       display name for a party whose multipliers are counties, the county a
       Hawaii district lies in, '' for none. *)
     if aContest.CountyFileCountyName( string( aQso.QTHString ), fileName ) then
        begin
        countyName := aContest.ADIFCountyName( aQso, fileName );
        if countyName <> '' then
           begin
           Result := stateCode + ',' + countyName;
           end;
        end;
     end;
  end;

function RoverPlaceADIFCounty( const aPlace: string ): string;
  var
    place: ContestExchange;
  begin
  Result := '';
  if Trim( aPlace ) = '' then
     begin
     Exit;
     end;
  place := Default( ContestExchange );
  place.QTHString := ShortString( UpperCase( Trim( aPlace ) ) );
  place.DomesticQTH := place.QTHString;
  Result := ADIFCountyOfQSO( ActiveContest( Contest ), place );
  end;

function ApplyPartyUnitToMyFacts( const aPlace: string;
                                  var aFacts: TQsoMyFacts ): boolean;
  var
    place: ContestExchange;
    unitText: string;
    hostState: string;
  begin
  Result := False;
  unitText := UpperCase( Trim( aPlace ) );
  if unitText = '' then
     begin
     Exit;
     end;
  (* As RoverPlaceADIFCounty builds it: the unit as its own resolved QTH. *)
  place := Default( ContestExchange );
  place.QTHString := ShortString( unitText );
  place.DomesticQTH := place.QTHString;
  if ActiveContest( Contest ) = nil then
     begin
     Exit;
     end;
  hostState := ActiveContest( Contest ).ADIFCountyState( place );
  if hostState = '' then
     begin
     Exit;
     end;
  aFacts.SentUnit := AnsiString( unitText );
  aFacts.State := AnsiString( hostState );
  aFacts.County := AnsiString( RoverPlaceADIFCounty( unitText ) );
  Result := True;
  end;

var
  (* The QTH received in the record before, while a file is written: the emitter
    is called record by record, in log order. WriteADIFDocument clears it. *)
  ADIFQTHReceivedBefore: string;

function EmitContestSpecificTailForExport( const rec: ContestExchange;
   const aMyFacts: TQsoMyFacts; const aSentExchange: AnsiString ): string;
  var
    (* What the contest is handed for its own MY fields (POTA's park). *)
    myStation: TMyStationExchange;
    stxString: string;
    countyText: string;
    qthForGrid: ShortString;
    (* THE ACTIVE CONTEST, FETCHED ONCE PER RECORD -- M11 S5. The zone sent
      (STX_STRING and the contest's exchange fields) and the CQZ/ITUZ tag ask
      it; ActiveContest rebuilds the station on every call. *)
    contestRules: TContestBase;
    zoneList: TZoneMultiplierZones;
  begin
  Result := '';
  contestRules := ActiveContest( Contest );

  // The legacy MY-exchange builder (GetMyExchangeForExport) and its
  // GoodLookingQSO guard read the global TempRXData, NOT `rec`.  ExportToADIF
  // reads every QSO into the `records` array first, which leaves TempRXData
  // pointing at the LAST record read (typically a deleted QSO at end of log).
  // Without re-syncing it here, GoodLookingQSO saw ceQSO_Deleted = True for
  // every record and STX_STRING came out as "Error generating my exchange"
  // (and serial-based exchanges would reuse the last QSO's serial).  Restore
  // the "TempRXData is the current record" invariant the legacy helpers rely
  // on before invoking them.
  TempRXData := rec;

  // APP_TR4W_CLAIMEDQSO (Issue #750) is emitted by uADIF.EmitADIFRecord
  // -- it's a ContestExchange-sourced field, not contest-specific, and
  // round-trip tests rely on it being present without a tail emitter.

  // ----- STX_STRING (always, from MY side) -----
  stxString := MyExchangeForExport( contestRules, aMyFacts, aSentExchange,
                                    string( rec.ceRoverQTH ), ADIFQTHReceivedBefore );
  NoteQTHReceived( rec, ADIFQTHReceivedBefore );
  Result    := Result + EmitADIFField( 'STX_STRING',
     Trim( DeleteRepeatedSpaces( stxString ) ) );

  // ----- SRX_STRING (Issue #898), and what a contest writes beside it -----
  // uADIF.EmitADIFRecord deliberately does NOT emit SRX_STRING because
  // its shape is contest-specific:
  // RST-implied   -> "RST + ExchString"  (ResolveSRXString normalizes)
  // no RST        -> ExchString as-is    (FD, SS, Winter FD, etc.)
  // The "is RST part of this contest's exchange?" knowledge lives in
  // ExchangeInformation.RST (trdos/logdupe.pas), which uADIF cannot
  // see without taking a trdos dependency.
  //
  // M5b (2026-10-02): the QSO's CONTEST writes it -- FormatADIFReceivedExchange,
  // whose base is exactly the RST-or-not choice that stood here. The Field
  // Days write a DX station's class and 'DX' (NY4I, design 7.10).
  //
  // 2026-10-13: the whole block is the contest's -- EmitADIFExchangeFields,
  // whose base is that SRX_STRING alone. POTA writes its activation before it
  // and a hunter's state or grid after it; those were two `ceContest = POTA`
  // tests here until POTA gained its class (design Q6).
  //
  // OUR STATION FROM THE RECORD when the row recorded one (log schema 3,
  // stages 2 and 4): POTA writes its MY_SIG_INFO, MY_POTA_REF, MY_DXCC and
  // MY_STATE from this park, and every contest's exchange fields from where
  // the station was for THIS QSO. A row that never recorded its station
  // keeps the session's (ruling A).
  myStation := CurrentMyStationExchange( contestRules, aMyFacts,
                                         string( rec.ceRoverQTH ) );
  Result := Result + ContestIdentity( rec.ceContest ).EmitADIFExchangeFields(
     myStation, rec, ExchangeInformation.RST );

  // ----- CNTY (state QP with FAltName loaded from <state>_cty.dom) -----
  // The party says whose county the QTH is (ADIFCountyState -- '' for a
  // state, a province or DX, so an out-of-state QSO writes no CNTY), and
  // whether ADIF has a county enumeration for it at all -- British
  // Columbia writes STATE:BC and no CNTY (Q76/Q89, 2026-10-16).
  (* ASKED OF THE OBJECT THAT HOLDS THE STATION, as STATE is: a county is a
    QTH the station's domestic table knows (issue #134), and only that object
    carries the table. *)
  (* ONE RULE FOR THE WORKED STATION'S CNTY AND OUR OWN my_county while
    roving: ADIFCountyOfQSO (issues 133 and 87). *)
  countyText := ADIFCountyOfQSO( ContestForRecord( rec, contestRules ), rec );
  if countyText <> '' then
     begin
     Result := Result + EmitADIFField( 'CNTY', countyText );
     end;

  // ----- Contest-specific primary-location field -----
  //
  // uADIF.EmitADIFRecord already emitted <QTH> when QTHString is non-empty
  // and the contest declares a QTH field.
  // A grid goes to GRIDSQUARE here.  Anything else is the CONTEST'S to
  // place (M4, 2026-10-01): EmitADIFContestFields, asked of every contest
  // through ContestIdentity -- the Field Days' ARRL_SECT/CLASS/STATE,
  // Sweepstakes' ARRL_SECT, IARU's APP_TR4W_HQ, the RSGB IOTA's IOTA, WAG's
  // DOK, the digital contests' GRIDSQUARE, ARRL 160's ARRL_SECT.  The base
  // writes nothing.
  //
  // NO CONTEST IS NAMED HERE ANY MORE.  ARRL 160 was until M7b (2026-10-02),
  // when its class was handed the domestic-country CTY lookup its scoring
  // needed (TStationContext.IsDomesticCountryCall); its arm is
  // TContestARRL160.EmitADIFContestFields.  POTA was until it gained its
  // class (2026-10-13, design Q6); its SIG / SIG_INFO / POTA_REF arm is
  // TContestPOTA.EmitADIFContestFields.
  // The no-op arm that named the NA Sprints, the SSB Sprint, CQ 160
  // and the NAQP runnings, and the comment that said they "suppress any
  // location field", were deleted: the arm and the else did the same nothing
  // (inventory D6).
  if rec.QTHString <> '' then
     begin
     qthForGrid := rec.DomesticQTH;
     (* An RDA district has a grid's shape and is not one -- the contest
       says so (TContestBase.DomesticQTHIsNeverAGrid, M11 S6 part 1), on
       the object fetched once for this record; it was
       `ContestSession.DomesticMult <> RDADistrict`. *)
     if LooksLikeAGrid( qthForGrid ) and
        ( not ContestDomesticQTHIsNeverAGrid( contestRules ) )
     then
        begin
        (* ONLY A WELL-FORMED LOCATOR (IsADIFGridSquare): LooksLikeAGrid is
          the entry window's test and passes shapes ADIF does not. *)
        if IsADIFGridSquare( string( rec.DomesticQTH ) ) then
           begin
           (* CAPITALS (NY4I, 2026-12-12), whatever was typed. *)
           Result := Result + EmitADIFField( 'GRIDSQUARE',
              UpperCase( string( rec.DomesticQTH ) ) );
           end;
        end
     else
        begin
        Result := Result
           + ContestIdentity( rec.ceContest ).EmitADIFContestFields( rec );
        end;
     end;

  // ----- CQZ / ITUZ (zone) -----
  (* The contest's zone list, not the CTY zone mode -- M11 S5; it was
    ContestSession.ZoneMult. The Croatian counted ITU zones over a CQ zone
    mode (plan F5, Q95) until NY4I's ruling of 2026-12-15 made its zone
    mode ITU too; a 9A station's QSO holds no zone (DUMMYZONE) and so writes
    no ITUZ. CW Open was the inverse until it lost its zone
    multiplier on its sponsor's rule (issue 277, 2026-11-11); it writes no
    zone tag now. *)
  zoneList := ContestZoneMultiplierZones( contestRules );
  if rec.Zone <> DUMMYZONE then
     begin
     if zoneList = zmzCQZones then
        begin
        (* A zone ADIF has: CQ 1..40, ITU 1..90. A zone of 0 -- unknown -- was
          written as <CQZ:2>00 and is now left out (ADIFZoneField). *)
        Result := Result + ADIFZoneField( 'CQZ', rec.Zone, 40 )
        end
     else
       if zoneList = zmzITUZones then
          begin
          Result := Result + ADIFZoneField( 'ITUZ', rec.Zone, 90 )
          end
       else
         if (not ContestHasZoneMultiplier( contestRules )) and ExchangeInformation.Zone then
            begin
            if CTY.ctyZoneMode = CQZoneMode then
               begin
               Result := Result + ADIFZoneField( 'CQZ', rec.Zone, 40 )
               end
            else
               begin
               Result := Result + ADIFZoneField( 'ITUZ', rec.Zone, 90 );
               end;
            end;
     end;

  // ----- STATION_CALLSIGN (when the operator is not the station) -----
  // ONLY FOR A ROW THAT NEVER RECORDED ITS STATION. A row that did gets it
  // from its own my_call, by the same rule, in uADIF.EmitADIFMyStationFields
  // (log schema 3, stage 2). For this one the call is the LOG'S -- the call
  // its entry declared -- not today's MY CALL (D5, stage 4): ExportCallFor.
  if ( aMyFacts.Source = mfsNotCaptured ) and
     ( rec.ceOperator <> '' ) and ( string( rec.ceOperator ) <> ExportCallFor( aMyFacts ) )
  then
     begin
     Result := Result + EmitADIFField( 'STATION_CALLSIGN', ExportCallFor( aMyFacts ) );
     end;
  end;

function ADIFContactForExternal(const rec: ContestExchange;
   const aMyFacts: TQsoMyFacts; const aSentExchange: AnsiString): string;
var
   savedTemp: ContestExchange;
begin
   savedTemp := TempRXData;
   try
      Result := uADIF.EmitADIFContact(rec, aMyFacts, aSentExchange,
         @EmitContestSpecificTailForExport, ActiveContest(Contest));
   finally
      TempRXData := savedTemp;
   end;
end;

(* ONE ADIF FILE, written to the export file that is OPEN (OpenExportFile or
  OpenExportFileNamed) and closed here: the banner, the header and every
  record. The arrays are parallel -- myFacts[i] and sentExchanges[i] are
  records[i]'s -- and are passed whole so they cannot be filtered apart.
  True when the file is in place; False has told the operator why.

  THE EXCHANGE-FAILURE REPORT IS PER FILE: it begins and ends here, so a
  second file of the same export counts and warns on its own. *)
function WriteADIFDocument( const records: TContestExchangeArray;
   const myFacts: TQsoMyFactsArray; const sentExchanges: TSentExchangeArray;
   const extras: TADIFRecordExtras;
   notRecorded: integer; dtReportTime: TDateTime ): boolean;
  var
    dataModeNote: string;
    adifStr: string;
  begin
  (* Banner lines (pre-header, kept for compatibility with older ADIF
    consumers that expect the "Created by TR4W..." comment). Written HERE,
    after the records are read, because the free-text header also says how
    many generic DATA-mode QSOs were exported as RTTY (NY4I, 2026-10-23) --
    counted over the array already in memory, so the log is walked once. The
    line is absent when there are none, and holds no '<' (ADI header text). *)
  sWriteFileFromString( tReportFileWrite, 'ADIF File'#13#10 );
  sWriteFileFromString( tReportFileWrite, 'Created by TR4W version ' +
     TR4W_CURRENTVERSION + '-D12' + ' on ' +
     FormatDateTime( 'mmm-dd-yyyy hh:mm:ss', dtReportTime ) + #13#10 );
  dataModeNote := uADIF.ADIFGenericDataModeNote(
     uADIF.CountGenericDataModeQSOs( records ) );
  if dataModeNote <> '' then
     begin
     (* AnsiString(...) is deliberate: the note is ASCII by construction (a
       count and fixed English), so the narrowing is bounded. *)
     sWriteFileFromString( tReportFileWrite, AnsiString( dataModeNote + #13#10 ) );
     end;

  (* RULING A'S LOG LINE, ONCE PER FILE: a row written before schema 3
    recorded no station, so what is written about ours comes from this
    session. *)
  if notRecorded > 0 then
     begin
     logger.Info( 'ADIF export: %d QSO(s) recorded no station of their own ' +
        '(logged before log schema 3); their station call and park are this ' +
        'session''s, and no other MY_ field is written for them', [ notRecorded ] );
     end;

  // Build the whole ADIF document (header + records + tail extras) and
  // write it as one block.  The per-record body lives in
  // uADIF.EmitADIFRecord; the contest-specific extras come from the
  // EmitContestSpecificTailForExport callback above.
  BeginExchangeFailureReport;
  ADIFQTHReceivedBefore := '';
  (* The active contest carries the station, which a contest's field list can
    depend on (ARRL DX: does the entrant count the DX multiplier). uADIF asks
    it only for QSOs of its own contest, and nil for a classless one. *)
  adifStr := uADIF.ExportADIFToString( records, myFacts, sentExchanges, extras,
     string( TR4W_CURRENTVERSION ), @EmitContestSpecificTailForExport,
     ActiveContest( Contest ) );
  sWriteFileFromString( tReportFileWrite, adifStr );

  Result := CloseExportFile( True );
  (* ONE WARNING FOR THE FILE, after it is complete (F25/F26). *)
  ReportExchangeFailures( 'ADIF',
     'STX_STRING was left out of those records, their other fields are written' );
  end;

(* THE MODES A CONTEST SENDS TO ITS OWN FILE, as the operator reads them
  ("FT8, FT4"), for the prompt and the Cabrillo notice. *)
function DistinctADIFModeNames( aContest: TContestBase ): string;
  var
    m: ExtendedModeType;
  begin
  Result := '';
  for m := Low( ExtendedModeType ) to High( ExtendedModeType ) do
     begin
     if m in aContest.DistinctAdditionalExportModes then
        begin
        if Result <> '' then
           begin
           Result := Result + ', ';
           end;
        Result := Result + string( ExtendedModeStringArray[ m ] );
        end;
     end;
  end;

(* THE NAME OF THE CONTEST'S SECOND ADIF FILE -- the log's, with the contest's
  tag. ONE PLACE: the ADIF writer and the Cabrillo's notice both name it. *)
function DistinctADIFFileName( aContest: TContestBase ): string;
  begin
  Result := LogOutputFilePath( wfExport,
     LogExportFileNameTagged( CharBufferText( TR4W_LOG_FILENAME ),
        lekADIF, aContest.DistinctAdditionalExportFileTag ) );
  end;

(* THE CONTEST'S SECOND ADIF FILE (issue 272): when the contest states one
  (DistinctAdditionalExportFormat = defADIF) and the log has QSOs for it, ask
  the operator and write "<log>-<tag>.adi" holding ONLY those QSOs. The first
  file keeps every QSO. A headless export (tSilentExport) does not ask: it
  writes the file, because the contest's Cabrillo leaves these QSOs out and
  the run would otherwise lose them. A file that cannot be written has told
  the operator; the first file is already in place and is not touched. *)
procedure WriteDistinctAdditionalADIF( const records: TContestExchangeArray;
   const myFacts: TQsoMyFactsArray; const sentExchanges: TSentExchangeArray;
   dtReportTime: TDateTime );
  var
    rules: TContestBase;
    pickedRecords: TContestExchangeArray;
    pickedFacts: TQsoMyFactsArray;
    pickedSent: TSentExchangeArray;
    pickedNotRecorded: integer;
    fileName: string;
  begin
  rules := ContestIdentity( Contest );
  if rules.DistinctAdditionalExportFormat <> defADIF then
     begin
     Exit;
     end;
  PickDistinctExportRecords( rules, records, myFacts, sentExchanges,
     pickedRecords, pickedFacts, pickedSent, pickedNotRecorded );
  if Length( pickedRecords ) = 0 then
     begin
     Exit;
     end;
  fileName := DistinctADIFFileName( rules );
  if fileName = CharBufferText( tReportsFilename ) then
     begin
     (* A contest that states no tag would overwrite the first file. Both
       names come from LogExportFileName(Tagged) on the one log name, so the
       plain comparison is exact. *)
     logger.Error( 'ADIF export: the contest states a second ADIF file but ' +
        'no file tag, so it would overwrite ' + fileName + '; not written' );
     Exit;
     end;
  if ( not tSilentExport ) and
     ( YesOrNo( sysutils.Format( TC_DISTINCTADIFPROMPT,
        [ DistinctADIFModeNames( rules ), Length( pickedRecords ),
        ExtractFileName( fileName ) ] ) ) <> IDYES ) then
     begin
     logger.Info( 'ADIF export: the second file %s was declined', [ fileName ] );
     Exit;
     end;
  if not OpenExportFileNamed( fileName ) then
     begin
     Exit;
     end;
  if WriteADIFDocument( pickedRecords, pickedFacts, pickedSent, nil,
        pickedNotRecorded, dtReportTime ) then
     begin
     logger.Info( 'ADIF export: %d %s QSO(s) written to %s',
        [ Length( pickedRecords ), DistinctADIFModeNames( rules ), fileName ] );
     end;
  end;

(* MergeLinkedADIFContacts' three questions: does the record's contest write
  ADIF counties (issue 338); does it have parks, so that an old log's row per
  park is one record (issue 399); and the worked station's county, by the CNTY
  rule the tail writes (ContestForRecord + ADIFCountyOfQSO). *)
function RecordWritesADIFCounty( const rec: ContestExchange ): boolean;
  begin
  Result := ContestIdentity( rec.ceContest ).WritesADIFCounty;
  end;

function RecordListsParks( const rec: ContestExchange ): boolean;
  begin
  Result := ContestIdentity( rec.ceContest ).OffersParkTools;
  end;

function RecordWorkedADIFCounty( const rec: ContestExchange ): string;
  begin
  Result := ADIFCountyOfQSO( ContestForRecord( rec, ActiveContest( Contest ) ), rec );
  end;

procedure ExportToADIF;
  var
    records: TContestExchangeArray;
    (* records[i]'s own station, and how many never recorded one. *)
    myFacts: TQsoMyFactsArray;
    (* records[i]'s exchange_sent -- an imported row's file STX_STRING. *)
    sentExchanges: TSentExchangeArray;
    rowSent: AnsiString;
    rowFacts: TQsoMyFacts;
    (* records[i]'s qso_set_id, and the merged contacts' linked-county tags
      (issue 338). *)
    setIds: TSentExchangeArray;
    extras: TADIFRecordExtras;
    loggedRecords: TContestExchangeArray;
    loggedFacts: TQsoMyFactsArray;
    loggedSent: TSentExchangeArray;
    i: integer;
    notRecorded: integer;
    dtReportTime: TDateTime;
    exportKept: boolean;
  begin
  (* Asked before the log is read: an answer changes and rescores it. *)
  AskAboutUnknownSubmodes;
  dtReportTime := Now;
  (* THE EXPORT'S FILE NAME: the log's name with .adi for its extension. *)
  NameReportsFileAfterLog(lekADIF);
  if not OpenExportFile then
     begin
     Exit;
     end;

  (* THE SOURCE SEAM. Reads the SQLite log, and the loop below does not know
     that -- which is the point: it read the .TRW through this same seam while
     step B3 was proving the two stores agree. See uLogSource for why the loop
     shape is preserved exactly. *)
  if not LogSourceOpen then
     begin
     CloseExportFile( False );
     Exit;
     end;

  // Read all "good" QSOs from the log into an in-memory array.
  SetLength( records, 0 );
  SetLength( myFacts, 0 );
  notRecorded := 0;
  LogSourceRewind;
  (* INTO TempRXData, not into a local: GoodLookingQSO reads that global. The
     same coupling the binary loop had, made visible rather than removed --
     removing it belongs to B4, and doing it here would put a second change
     inside the one comparison this step exists to make.

     AND EACH ROW'S OWN STATION BESIDE IT (log schema 3, stage 2), in step, for
     the MY_* tags. *)
  SetLength( sentExchanges, 0 );
  SetLength( setIds, 0 );
  while LogSourceNext( TempRXData, rowFacts, rowSent ) do
     begin
     if GoodLookingQSO then
        begin
        SetLength( records, length( records ) + 1 );
        records[ High( records ) ] := TempRXData;
        SetLength( myFacts, length( myFacts ) + 1 );
        myFacts[ High( myFacts ) ] := rowFacts;
        SetLength( sentExchanges, length( sentExchanges ) + 1 );
        sentExchanges[ High( sentExchanges ) ] := rowSent;
        SetLength( setIds, length( setIds ) + 1 );
        setIds[ High( setIds ) ] := LogSourceLastQsoSetId;
        end;
     end;

  (* THE CONTEST'S SECOND ADIF FILE takes its rows as logged (below): kept
    here, because the merge hands back new, shorter arrays. *)
  loggedRecords := records;
  loggedFacts := myFacts;
  loggedSent := sentExchanges;

  (* ONE ADIF RECORD PER CONTACT (issue 338): a county line's or a rover's
    linked rows are one record, carrying the first county in CNTY / MY_CNTY
    and the rest in USACA_COUNTIES / MY_USACA_COUNTIES and the APP_TR4W_
    lists. Cabrillo keeps one line per row. So are the rows a POTA log made
    before issue 399 holds for one contact, a row per park. *)
  MergeLinkedADIFContacts( records, myFacts, sentExchanges, setIds,
     @RecordWritesADIFCounty, @RecordListsParks, @RecordWorkedADIFCounty, extras );
  for i := 0 to High( myFacts ) do
     begin
     if myFacts[ i ].Source = mfsNotCaptured then
        begin
        Inc( notRecorded );
        end;
     end;

  exportKept := WriteADIFDocument( records, myFacts, sentExchanges, extras,
     notRecorded, dtReportTime );
  LogSourceClose;
  (* THE CONTEST'S SECOND ADIF FILE, when it states one (issue 272). Written
    after the first is closed and before the preview, which shows the file at
    tReportsFilename and nothing else. *)
  WriteDistinctAdditionalADIF( loggedRecords, loggedFacts, loggedSent, dtReportTime );
  (* NO PREVIEW OF A FILE THAT IS NOT THERE (issue 313): CloseExportFile has
    told the operator. *)
  if exportKept then
     begin
     PreviewFileNameAddress := CharBufferText(tReportsFilename);
     FilePreview;
     end;
  end;

procedure ExportToCSV; // n4af 04/18/14 new procedure added
  label
    1;
  var
    exportKept: boolean;
  begin

  (* THE EXPORT'S FILE NAME: the log's name with .csv for its extension. *)
  NameReportsFileAfterLog(lekCSV);
  if not OpenExportFile then
     begin
     Exit;
     end;

  if not LogSourceOpen then
     begin
     CloseExportFile( False );
     Exit;
     end;


  // nNumberOfBytesToWrite := TF.Format(wsprintfBuffer, TR4W_CURRENTVERSION + #13#10#13#10#13#10, @Settings.Contest.Title[1]);
  // NumberOfBytesToWrite := TF.Format(wsprintfBuffer, TR4W_CURRENTVERSION + #13#10#13#10#13#10, @Settings.Contest.Title[1]);

  // sWriteFile(tReportFileWrite, wsprintfBuffer, nNumberOfBytesToWrite);

  LogSourceRewind;
1:

  if LogSourceNext( TempRXData ) then
     begin
     if GoodLookingQSO then
        begin
        // Issue #998: asm-push wsprintf -> SysUtils.Format, written INSIDE the
        // GoodLookingQSO guard.  The old write sat outside the guard and re-emitted
        // the stale buffer for skipped/deleted/non-QSO records; now only good QSOs
        // are written.  cdecl arg order: callsign, band, mode, year, month, day,
        // hour, minute, second, rst-sent, rst-rcvd, contest name.  %02d -> %.2d.
        sWriteFileFromString( tReportFileWrite,
           sysutils.Format( '%s,%s,%s,%u%.2d%.2d,%.2d%.2d%.2d,%u,%u,%s'#13#10,
           [ string(TempRXData.Callsign),
           string( ADIFBANDSTRINGSARRAY[ TempRXData.Band ] ),
           string( ADIFModeString[ TempRXData.Mode ] ), TempRXData.tSysTime.qtYear
           + 2000, TempRXData.tSysTime.qtMonth, TempRXData.tSysTime.qtDay,
           TempRXData.tSysTime.qtHour, TempRXData.tSysTime.qtMinute,
           TempRXData.tSysTime.qtSecond, TempRXData.RSTSent,
           TempRXData.RSTReceived, ContestId( Contest ) ] ) );
        end;
     goto 1;
     end;

  exportKept := CloseExportFile( True );
  LogSourceClose;
  if exportKept then
     begin
     PreviewFileNameAddress := CharBufferText(tReportsFilename);
     FilePreview;
     end;
  end;

function CabrilloLanguageTag: string;
{ ' (language: es)' when a translation is loaded, empty otherwise.

  A Cabrillo file is read by contest robots and by humans checking a log,
  so when the operator ran a translated UI it is worth saying which
  catalogue produced it -- it explains any non-English text further down
  (NY4I, 2026-08-27). English adds nothing: an absent tag is the default
  build. }
begin
   Result := '';
   if ActiveUILanguage <> '' then
      begin
      Result := ' (language: ' + ActiveUILanguage + ')';
      end;
end;

function tGenerateSummaryPortionOfCabrilloFile( const aCallsign: string;
                                                aClaimedScore: LONGINT ): boolean;
  var
    T2: string;
    T3: String;
    TempTag: CabrilloTags;
    tagName: string;
    (* What the contest writes before a tag -- see CabrilloHeaderLinesBeforeTag. *)
    contestLines: string;

        // Fetch a Cabrillo summary tag's text into TempBuffer2, returning its length
        // (0 = empty) so every existing "= 0" / "[0] = #0" check keeps working.
        //
        // THE WINDOW-OR-STORE FORK MOVED TO uCbrSum.CabrilloTagText.  It used to
        // stand here, and here only, which is what made it a defect waiting to
        // happen: the interactive path read dialog controls by id and headless
        // /EXPORT read settings\tr4w.json, through two different pieces of code
        // that had already drifted once -- the ini arm honoured the buffer size
        // and the json arm did not.  One answer now, asked the same way by both.
        //
        // Why the fallback exists at all: /EXPORT never opens the window, and
        // reading a control off a zero HWND returned empty, so the LOCATION
        // guard below aborted every Winter Field Day and ARRL10 batch export in
        // silence and the header dropped NAME/CLUB/ADDRESS.
        //
        // Still a buffer here rather than a string, because every caller below
        // tests the length or TempBuffer2[0] and rewriting those is a separate
        // change from removing the HWND.
        function GetCabrilloTagText( Tag: CabrilloTags ): integer;
          begin
          SetCharBuffer( TempBuffer2, CabrilloTagText( Tag ) );
          Result := Length( CharBufferText( TempBuffer2 ) );
          end;

      begin
      Result := False;

      (* THE CONTEST SAYS WHETHER ITS HEADER NEEDS A LOCATION -- M9a; this
        named ARRL 10 and Winter Field Day. *)
      if ContestIdentity( Contest ).RequiresCabrilloLocation then
         begin
         if GetCabrilloTagText( ctLocation ) = 0 then
            begin
            showwarning( TC_LOCATIONFIELDEMPTY );
            CabrilloExportRefused := True;
            Exit;
            end;
         end;

      (* A SPONSOR WHOSE ROBOT REPLIES BY E-MAIL (Marconi Day's confirmation)
        NEEDS THE EMAIL TAG BEFORE THE FILE EXISTS (NY4I, 2026-12-12: the note
        came after the file was shown and the SCP question, with no chance to
        add it). With the summary window open the export is REFUSED here, as an
        empty LOCATION is: the window stays, the operator types the address and
        presses OK again, or cancels. A headless run has nobody to ask, so it
        logs the warning and writes the file without it. *)
      if ContestIdentity( Contest ).CabrilloUsesEmailTag and
         ( Trim( CabrilloTagText( ctEmail ) ) = '' ) then
         begin
         logger.Warn( 'Cabrillo export: the EMAIL tag is blank, and this ' +
            'contest''s robot sends its confirmation by e-mail' );
         if CabrilloSummaryIsOpen then
            begin
            showwarning( 'This contest''s robot sends its confirmation by ' +
               'e-mail. Enter your e-mail address in the Cabrillo summary ' +
               'window and press OK again, or Cancel.' );
            CabrilloExportRefused := True;
            Exit;
            end;
         end;

      if not OpenExportFile then
         begin
         Exit;
         end;
      (* THE CALL IS THE CALLER'S: MY CALL for the one file, an activation's
        call (AH7RF/KOH) for each file of a split export -- CreateCabrilloFile. *)
      T2 := aCallsign;
      (* The contest's Cabrillo name, asked of the contest -- M1; handed the
        session's title and name since M9a, which General QSO names instead
        (4.78.3, "ALLOW CUSTOM CONFIG Contest Title or Contest Name"). *)
      T3 := ContestIdentity( Contest ).CabrilloContestName(
               Settings.Contest.Title, Settings.Contest.Name );

      // Issue #998: asm-push wsprintf -> SysUtils.Format + sWriteFileFromString.
      // %s=CALLSIGN(T2), %s=CONTEST(T3), %d=CLAIMED-SCORE(ClaimedScore, issue 86;
      // read once by the caller since issue 133, so split files claim one score).
      sWriteFileFromString( tReportFileWrite,
         sysutils.Format( 'START-OF-LOG: 3.0'#13#10'CREATED-BY: ' +
         TR4W_CURRENTVERSION + '-D12' + CabrilloLanguageTag +
         #13#10'CALLSIGN: %s'#13#10'CONTEST: %s'#13#10'CLAIMED-SCORE: %d'#13#10,
         [ T2, T3, aClaimedScore ] ) );

      for TempTag := Low( CabrilloTags ) to High( CabrilloTags ) do
         begin
         (* OPERATORS IS WRITTEN FOR EVERY CONTEST, ERMAK ONES INCLUDED (issue
           326). D7 skipped the tag here because the ERMAK roster loop wrote
           its own OPERATORS lines; that loop was retired and the skip stayed,
           so a Russian station's Cabrillo had none. The loop itself, and the
           ERMAK switch that remained, were deleted with issue 74
           (2026-11-22). *)
         GetCabrilloTagText( TempTag );
         (* A SINGLE-OP LOG'S BLANK CATEGORY-TRANSMITTER takes the contest's own
           default -- Marconi Day's sponsor asks for ONE (the review, 2026-12-12).
           The base's is '', so no other contest changes. The operator's value
           always wins, and a multi-op log never gets it. *)
         if ( TempTag = ctCategoryTransmitter ) and
            ( TempBuffer2[ 0 ] = #0 ) and
            ( Settings.Contest.CategoryOperator <> coMULTIOP ) and
            ( ContestIdentity( Contest ).CabrilloDefaultTransmitter <> '' ) then
            begin
            SetCharBuffer( TempBuffer2,
               ContestIdentity( Contest ).CabrilloDefaultTransmitter );
            end;
         (* A BLANK TAG IS LEFT OUT, categories included (NY4I, 2026-12-11; it
           was "except a category" from 2026-10-29). OPERATORS is the one
           exception. See uCbrSum.CabrilloHeaderTagLine. *)
         if ( TempTag <> ctOperators ) and
            ( TempBuffer2[ 0 ] = #0 ) then
            begin
            Continue;
            end;

         (* THE TAG WITHOUT ITS LEADING '_'. This was @...ctrTag[ 1 ] -- ctrTag was
           a PAnsiChar constant, so [ 1 ] was its SECOND character, and the pointer
           dropped the '_' that marks each entry in CabrilloTagsArray. Copy from
           position 2 says the same thing without the address. *)
         tagName := Copy( CabrilloTagsArray[ TempTag ].ctrTag, 2, MaxInt );
         (* LINES THE CONTEST WRITES BEFORE THIS TAG -- M9a. Winter Field Day's
           ARRL-SECTION and X-EXCHANGE before LOCATION stood here as a test of
           its name. UTF8Encode, as the ARRL-SECTION line always was. *)
         contestLines := ContestIdentity( Contest ).CabrilloHeaderLinesBeforeTag(
                            tagName, CharBufferText( TempBuffer2 ), CurrentStation );
         if contestLines <> '' then
            begin
            sWriteFileFromString( tReportFileWrite, UTF8Encode( contestLines ) );
            end;
         (* OPERATORS: CabrilloTagText answers the log's own sorted list
           (uOperatorList), as the 3830 report and the summary sheet's copy do,
           and the specification caps the line at 75 characters, so a long list
           is continued on further OPERATORS lines. Asked as a string, not read
           back out of TempBuffer2: that buffer holds 255 characters, and a big
           multi-op list would be cut short with no warning. *)
         if TempTag = ctOperators then
            begin
            sWriteFileFromString( tReportFileWrite,
               AnsiString( CabrilloHeaderTagLine( ctOperators,
                                                  CabrilloTagText( ctOperators ) ) ) );
            end
         else
            begin
            (* 'TAG: value' (a blank tag never gets here) --
              the one rule, unit tested (uTestContestUI). Was
              Format('%s: %s'#13#10), Issue #998. *)
            sWriteFileFromString( tReportFileWrite,
               AnsiString( CabrilloHeaderTagLine( TempTag,
                                                  CharBufferText( TempBuffer2 ) ) ) );
            end;
         end;

      if Settings.My.ResolvedGrid <> '' then
         begin
         sWriteFileFromString( tReportFileWrite,
            UTF8Encode( 'GRID-LOCATOR: ' + UpperCase( Settings.My.ResolvedGrid ) + #13#10 ) );
         end;

      Result := true;
      end;

  (* THE EXCHANGE COLUMNS ARE THE CONTEST'S -- M4, 2026-10-01. Issue #998
    lifted the `case ActiveExchange of` out of this routine into
    uCabrilloExchange; M4 made it TContestBase's default, so this routine
    asks the contest (ContestIdentity) and no longer knows how any exchange
    is laid out. *)

(* THE ACTIVATION OF ONE CABRILLO ROW -- the place its sent column prints:
  the rover's place where the row has one (ceRoverQTH), else the state the
  row sent (its own my_state, else the session's), upper cased. The SAME
  CurrentMyStationExchange the column itself is built from, so a file's
  activation and its sent QTH cannot disagree (issues 133 and 87). *)
function CabrilloActivationPlaceOf( aContest: TContestBase;
                                    const aFacts: TQsoMyFacts;
                                    const aQso: ContestExchange ): string;
  begin
  Result := UpperCase( Trim( CurrentMyStationExchange( aContest, aFacts,
               string( aQso.ceRoverQTH ) ).MyState ) );
  end;

procedure CollectCabrilloActivations( aActivations: TCabrilloActivations;
                                      out aPlainCall: string );
  var
    facts: TQsoMyFacts;
    exportContest: TContestBase;
    stationContest: TContestBase;
  begin
  aPlainCall := Settings.My.Call;
  if not LogSourceOpen then
     begin
     Exit;
     end;
  try
    (* The log's own call: the declared call, else MY CALL -- never a call
      with a rover suffix stripped back off. *)
    aPlainCall := ExportCallFor( NotCapturedMyFacts );
    (* A LOG THAT NEVER ROVED IS NOT WALKED: nothing it could add changes
      the export (TCabrilloActivations.ShouldSplit
      needs a roving row), so the ordinary export costs one query. *)
    if not LogSourceHasRoverQSO then
       begin
       Exit;
       end;
    exportContest := ContestIdentity( Contest );
    stationContest := ActiveContest( Contest );
    LogSourceRewind;
    while LogSourceNext( TempRXData, facts ) do
       begin
       (* THE ROWS THAT BECOME QSO LINES -- the writer's own two tests. *)
       if GoodLookingQSO and
          ( not exportContest.GoesToDistinctAdditionalExport( TempRXData ) ) then
          begin
          aActivations.Add(
             CabrilloActivationPlaceOf( stationContest, facts, TempRXData ),
             Trim( string( TempRXData.ceRoverQTH ) ) <> '' );
          end;
       end;
  finally
    LogSourceClose;
  end;
  end;

    function tGenerateLogPortionOfCabrilloFile( aOnePlace: boolean;
                                                const aPlace, aCall: string ): boolean;
      label
        1;
      var
        HisCallsign: string;
        // STRINGS, not PChar.  Both were `pchar(sysutils.Format(...))`, which
        // takes the address of a TEMPORARY string whose reference count drops
        // to zero at the end of that statement -- a dangling pointer read a few
        // hundred lines later by FormatCabrilloExchange.  Delphi's allocator
        // happened not to reuse the block in between, so it worked by luck.
        // FPC's does reuse it, and the Cabrillo RST column came out holding
        // MyState -- '599 001' became 'FL  001' -- across six corpus sets.
        RSTSent: string;
        RSTReceived: string;
        Freq: string;
        ModeString: string;
        csQTHString: string;
        nrReceived: integer;
        nrSent: integer;
        // tempcategoryoperator                  : tcategoryoperator;

        T4: string; // 4.73.6
        sFirstPart: string; // Issue #998: replaces CABRILLO_FIRST_PART
        sPrefix: string; // Issue #998: QSO:/X-QSO: line prefix
        sFmt: string; // Issue #998: assembly format string
        sCall1: string; // Issue #998: QTC from-call (QTCR/QTCS swap)
        sCall2: string; // Issue #998: QTC to-call (QTCR/QTCS swap)
        myStationEx: TMyStationExchange;
        (* The row's own station (log schema 3, stage 4) -- its sent
          columns, and its call on the QSO: line. *)
        rowMyFacts: TQsoMyFacts;
        (* What this routine has decided about the QSO before it asks the
          contest for the two columns -- see TCabrilloQSOContext. *)
        qsoContext: TCabrilloQSOContext;
        exportContest: TContestBase;
        (* THE ACTIVE CONTEST, HOLDING THE STATION -- M11 S5: the zone sent
          (CurrentMyStationExchange) asks its zone list, which for JIDX
          depends on the entrant. Fetched once for the whole log, beside
          exportContest; nothing in the loop switches the contest, so the
          object ActiveContest returned stays the active one. *)
        stationContest: TContestBase;
        (* WHICH OBJECT FORMATS THE TWO COLUMNS -- stationContest when the
          contest has a class, else exportContest (ExchangeContest). *)
        columnsContest: TContestBase;
        cRandomCharsReceived: string;
        cKids: string;
        (* THE PREVIOUS GOOD QSO'S RECEIVED NUMBER, mod 1000 -- what Radio YOC
          sends back. It was computed here and never read, while the exchange
          arm kept its own copy (pnr) by writing back through a var
          parameter; the two were always equal, and since M4 this is the one
          the contest is handed. *)
        previousqsonr: integer;
        serialDigitsSent, serialDigitsReceived: integer;
        contacts: integer;
        (* QSOs the contest sends to its own ADIF file instead (issue 272). *)
        leftOutOfCabrillo: integer;
        qthReceivedBefore: string;
        slOperators: TStringList;
        (* OUR CALL ON THIS ROW'S LINE: the row's own, or the activation's. *)
        lineCall: string;

      begin
      (* A NAQP-ONLY TransmitterIDPos (83, or 92 for the three NAQP runnings)
        stood here, written and never read; it went at M4 with the only
        contest test it carried. *)
      qthReceivedBefore := '';
      contacts := 0;
      leftOutOfCabrillo := 0;
      BeginExchangeFailureReport;
      exportContest := ContestIdentity( Contest );
      stationContest := ActiveContest( Contest );
      Result   := False;

      logger.Info( 'In tGenerateLogPortionOfCabrilloFile' );

      if not LogSourceOpen then
         begin
         Exit;
         end;

      LogSourceRewind;

      try
        try
          slOperators            := TStringList.Create;
          slOperators.Duplicates := dupIgnore;
          // Issue #998 capstone: the My-station / his-zone / his-name locals that fed
          // the exchange `case` were removed here -- FormatCabrilloExchange now derives
          // them from the rx/my it is passed (PostUnit builds myStationEx at the call).

          previousqsonr := 0;
          (* ISSUE 91: ONE WIDTH PER COLUMN FOR THE WHOLE FILE, floored at 3
            so a small log still prints 001. Counted once; the contest only
            reads it from the context. *)
          LogSourceSerialDigitWidths( serialDigitsSent, serialDigitsReceived );
          qsoContext := Default( TCabrilloQSOContext );
          qsoContext.SerialWidthSent     := Max( 3, serialDigitsSent );
          qsoContext.SerialWidthReceived := Max( 3, serialDigitsReceived );
        1:
          if LogSourceNext( TempRXData, rowMyFacts ) then
             begin
             (* ONE ACTIVATION'S FILE HOLDS ONLY THE ROWS SENT FROM ITS PLACE
               (issues 133 and 87), skipped before anything counts them, as
               below; every line then carries the activation's call. *)
             if aOnePlace then
                begin
                if CabrilloActivationPlaceOf( stationContest, rowMyFacts,
                      TempRXData ) <> UpperCase( Trim( aPlace ) ) then
                   begin
                   goto 1;
                   end;
                lineCall := aCall;
                end
             else
                begin
                (* THE QSO'S OWN CALL -- D5: its my_call, else the log's
                  declared call, never today's MY CALL ahead of them. *)
                lineCall := CabrilloCallFor( rowMyFacts );
                end;
             (* A QSO THE CONTEST TAKES IN AN ADIF FILE OF ITS OWN IS NOT A
               CABRILLO LINE (issue 272: Vermont's FT QSOs). Left out before
               anything counts it, so the record numbers, the previous
               exchange and the previous QTH are those of the lines that ARE
               written. GoodLookingQSO is not changed: the ADIF and the
               operator list count the same records as ever. *)
             if GoodLookingQSO and
                exportContest.GoesToDistinctAdditionalExport( TempRXData ) then
                begin
                inc( leftOutOfCabrillo );
                goto 1;
                end;
             inc( contacts );
             // slOperators.Add(TempRXData.ceOperator);

             (* STRINGS, NOT POINTERS INTO THE RECORD. Every one of these was @X[ 1 ]
               on a ShortString -- Callsign, QTHString, DomesticQTH, Kids,
               RandomCharsReceived -- and was read back as a C string. A ShortString has
               a length and no NUL, so each read ran on past the value until it met a
               zero byte. string( X ) decodes the same bytes and stops at the length. *)
             HisCallsign := string( TempRXData.Callsign );

             if TempRXData.RSTSent < 25 then
                begin
                if Settings.Wsjtx.Enabled then
                   begin
                   (* The pure conversion, not the server object's method:
                     with WSJT-X off by default (2026-11-25) the setting can be
                     turned on in a session whose wsjtx was never created. *)
                   RSTSent := sysutils.Format( '%d',
                      [ WSJTXSnrToRST( TempRXData.RSTSent ) ] );
                   end
                else
                   begin
                   RSTSent := '599';
                   logger.Info
                      ( 'RSTSent was less than 25 but WSJT-X is not enabled' );
                   end;
                end
             else
                begin
                RSTSent := sysutils.Format( '%d', [ TempRXData.RSTSent ] );
                end;

             (* Which modes carry a dB SNR here, and the 25 limit, are
               uWSJTXReport's (issue 261). *)
             RSTReceived := sysutils.Format( '%d',
                [ WSJTXReceivedReportForExport( TempRXData.ExtMode,
                     TempRXData.RSTReceived, Settings.Wsjtx.Enabled ) ] );

             nrReceived := TempRXData.NumberReceived;
             nrSent     := TempRXData.NumberSent;
             if Settings.Log.ShowFrequency then
                begin
                if ( TempRXData.Frequency = 0 ) then
                  // Get base frequency from band
                   begin
                   Freq := tCabrilloFreqString[ TempRXData.Band ];
                   // https://wwrof.org/cabrillo/cabrillo-qso-data/
                   end
                else
                   begin
                   if ( TempRXData.Frequency > 0 ) and
                      ( TempRXData.Frequency < 30000000 ) then
                      begin
                      Freq := IntToStr( TempRXData.Frequency div 1000 );
                      end
                   else
                      begin // Per the Cabrillo spec, if above 30 Mhz, do not use actual frequency
                      Freq := tCabrilloFreqString[ TempRXData.Band ];
                      // https://wwrof.org/cabrillo/cabrillo-qso-data/
                      end;
                   end;
                end
             else
                begin
                Freq := tCabrilloFreqString[ TempRXData.Band ];
                end;

             (* THE MODE COLUMN IS THE CONTEST'S -- M9a. This was a copy of
               uCabrilloFormat.FormatCabrilloMode written inline (RY or DG for
               digital, the mode's own spelling otherwise) with a test of
               Winter Field Day's name for FM as PH; the base calls the helper
               and Winter Field Day passes its override. *)
             ModeString := ContestIdentity( Contest ).CabrilloModeString(
                              TempRXData.Mode, TempRXData.ExtMode );

             (* Whether the contest counts a domestic multiplier is its own
               answer (M11 S6 part 2), on the object this writer holds for
               the whole log. *)
             csQTHString := CabrilloReceivedQTH(
                ContestHasDomesticMultiplier( stationContest ), TempRXData );

             (* California's QTHString-or-'DX' is TContestCaliforniaQP's
               received column since M4. *)

             if GoodLookingQSO then
                begin

                { Make First part }
                // Issue #998: asm-push wsprintf -> SysUtils.Format; the CABRILLO_FIRST_PART
                // PChar buffer is replaced by the local sFirstPart string.  cdecl arg
                // order: freq, mode, year, month, day, hour, minute, Settings.My.Call.  %02d -> %.2d
                // (date/time fields are always non-negative).
                // Issue #750: X-QSO records use the 'X-QSO:' prefix instead of 'QSO:';
                // only the literal prefix differs (the 2-char-wider prefix shifts later
                // columns by 2 -- Cabrillo parsers tolerate X-QSO column alignment).
                (* AS STORED (log schema 10): the operator's flag or the
                   contest's rule stamped when the QSO was logged or last
                   rescored. The Cabrillo writer works no rule out. *)
                if StoredQSOIsXQSO(TempRXData) then
                   begin
                   sPrefix := 'X-QSO: '
                   end
                else
                   begin
                   sPrefix  := 'QSO: ';
                   end;
                sFirstPart :=
                   sysutils.Format
                   ( sPrefix + '%5s %s %d-%.2d-%.2d %.2d%.2d %-*s ',
                   [ string( Freq ), string( ModeString ),
                   TempRXData.tSysTime.qtYear + 2000, TempRXData.tSysTime.qtMonth,
                   TempRXData.tSysTime.qtDay, TempRXData.tSysTime.qtHour,
                   TempRXData.tSysTime.qtMinute,
                   (* 7 unless the contest's sponsor reads fixed columns. *)
                   exportContest.CabrilloCallWidth,
                   (* THE QSO'S OWN CALL, or its activation's -- lineCall. *)
                   lineCall ] );
                {
                ActiveExchange := RSTQSONumberExchange;
                nrReceived := StrToIntDef(TempRXData.ceClass, 0);
                FillChar(CABRILLO_RST_RCVD, SizeOf(CABRILLO_RST_RCVD), 0);
                Windows.lstrcat(CABRILLO_RST_RCVD, '599');
              }
                (* THE TWO EXCHANGE COLUMNS, ASKED OF THE CONTEST -- M4. This
                  routine fills the My-station record and the per-QSO inputs
                  it has decided; the contest arranges them. *)
                (* FROM WHERE THE STATION WAS FOR THIS QSO (stage 4). *)
                myStationEx := CurrentMyStationExchange( stationContest, rowMyFacts,
                                                         string( TempRXData.ceRoverQTH ) );
                myStationEx.QTHReceivedBefore     := qthReceivedBefore;
                qsoContext.RSTSent                := RSTSent;
                qsoContext.RSTReceived            := RSTReceived;
                qsoContext.HisQTH                 := csQTHString;
                qsoContext.PreviousNumberReceived := previousqsonr;
                qsoContext.ContestTitle           := Settings.Contest.Title;
                (* THE OBJECT THAT HOLDS THE STATION, when the contest has a
                  class: the nine contests whose columns move with the
                  entrant (JIDX, PACC, ARRL 160, ...) test it. exportContest
                  has none. A classless contest has no ActiveContest, and
                  exportContest is then the plain base. *)
                columnsContest := ExchangeContest( stationContest );
                CABRILLO_MYEX  := columnsContest.FormatCabrilloSentExchange(
                   myStationEx, TempRXData, qsoContext );
                CABRILLO_HISEX := columnsContest.FormatCabrilloReceivedExchange(
                   myStationEx, TempRXData, qsoContext );

                (* A COLUMN THE CONTEST HAS NO LAYOUT FOR (plan F26) STAYS
                  LOUD IN THE FILE -- the marker is deliberate (Issue #1043),
                  a robot rejects it -- and is counted here for the one
                  warning per export. FormatCabrilloSentExchange has logged
                  the contest and the QSO. *)
                if ( CABRILLO_MYEX = CabrilloExchangeErrorMarker ) or
                   ( CABRILLO_HISEX = CabrilloExchangeErrorMarker ) then
                   begin
                   NoteExchangeFailure( 'contest "' +
                      ContestId( Contest ) +
                      '" states no Cabrillo exchange layout (first at ' +
                      HisCallsign + ')' );
                   end;

                // Issue #998: StrUpper (ASCII a-z only) on the old PChar buffer -> UpperCase
                // on the string (also ASCII a-z; Cabrillo exchanges are ASCII so identical).
                CABRILLO_HISEX := UpperCase( CABRILLO_HISEX );

                if Settings.Contest.CategoryOperator = coMULTIOP then
                  if TempRXData.cecomputerid = Settings.Computer.Id then // 4.73.6

                     begin
                     T4 := '1'
                     end
                  else
                     begin
                     T4 := '0';
                     end;
                if Settings.Contest.CategoryOperator <> coMULTIOP then
                   begin
                   T4 := '';
                   end;
                // Issue #998: asm-push wsprintf -> SysUtils.Format. cdecl arg order is
                // first-part, my-exchange, his-callsign, his-exchange, multi-op flag.
                // A contest may use a narrower layout that consumes only the first 4
                // args (the multi-op flag is omitted); Delphi Format ignores the extra
                // trailing argument, so a single arg list serves every layout.
                (* WHICH LAYOUT IS THE CONTEST'S ANSWER -- phase F.
                   This was `if Contest = ARKTIKA_SPRING`, one contest's rule
                   written where its name had to be asked for. Every contest
                   answers now (M4); the base's answer is the one layout
                   constant, CabrilloQSOLineFormatDefault (4.100.3). *)
                sFmt := exportContest.CabrilloQSOLineFormat;
                sWriteFileFromString( tReportFileWrite,
                   sysutils.Format( sFmt, [ sFirstPart, CABRILLO_MYEX,
                   string( HisCallsign ), CABRILLO_HISEX, string( T4 ) ] ) );

                previousqsonr := nrReceived mod 1000;
                end;

             NoteQTHReceived( TempRXData, qthReceivedBefore );

             (* A DELETED QTC RECORD IS NOT A QTC: QTCRecordCounts, the
                loader's and the summary's predicate (it was written here). *)
             if QTCRecordCounts( TempRXData ) then
                begin

                cKids                := string( TempRXData.Kids );
                cRandomCharsReceived := string( TempRXData.RandomCharsReceived );
                // Issue #998: asm-push wsprintf -> SysUtils.Format + sWriteFileFromString
                // (last asm block in this unit).  QTC: freq mode date time <call1>
                // <randomchars> <call2> <sentNr> <kids> <rcvdNr>.  For rkQTCR the
                // from/to calls are Settings.My.Call/HisCallsign; for rkQTCS they swap.
                // %02d -> %.2d (date/time), %04u -> %.4u (sent number).
                if TempRXData.ceRecordKind = rkQTCR then
                   begin
                   sCall1 := lineCall;
                   sCall2 := string( HisCallsign );
                   end
                else
                   begin
                   sCall1 := string( HisCallsign );
                   sCall2 := lineCall;
                   end;
                sWriteFileFromString( tReportFileWrite,
                   sysutils.Format
                   ( 'QTC: %5s %s %d-%.2d-%.2d %.2d%.2d %-14s%-11s%-14s%.4u %-14s%u'#13#10,
                   [ string( Freq ), string( ModeString ),
                   TempRXData.tSysTime.qtYear + 2000, TempRXData.tSysTime.qtMonth,
                   TempRXData.tSysTime.qtDay, TempRXData.tSysTime.qtHour,
                   TempRXData.tSysTime.qtMinute, sCall1,
                   string( cRandomCharsReceived ), sCall2, nrSent,
                   string( cKids ), nrReceived ] ) );
                end;
             goto 1;
             end;
          (* NO TRAILING SPACE (issue 476): the Cabrillo template and the Marconi
            team's reference write END-OF-LOG: bare. D7 wrote a space, so every
            corpus reference carries one and each set pins the difference. *)
          sWriteFileFromString( tReportFileWrite, 'END-OF-LOG:' );

          LogSourceClose;
          Result := true;
          if leftOutOfCabrillo > 0 then
             begin
             (* Said once, after the file: the operator exporting only the
               Cabrillo must know those QSOs are in the ADIF. Silent in a
               headless run (MainUnit.ShowMessage), where the log has it. *)
             logger.Info( 'Cabrillo export: %d QSO(s) left out, the contest ' +
                'takes them as an ADIF file of their own', [ leftOutOfCabrillo ] );
             ShowMessage( sysutils.Format( TC_DISTINCTADIFNOTINCABRILLO,
                [ leftOutOfCabrillo, DistinctADIFModeNames( exportContest ),
                ExtractFileName( DistinctADIFFileName( exportContest ) ) ] ) );
             end;
          ReportExchangeFailures( 'Cabrillo',
             'the marker ' + CabrilloExchangeErrorMarker +
             ' is written in their exchange columns, which a robot rejects' );
        except
          on E: Exception do
             begin
             (* NOT A DEBUG LINE (2026-10-14). The export stops here with a
               truncated file and Result False; a debug message told nobody. *)
             logger.Error( 'Cabrillo QSO lines stopped after ' +
                IntToStr( contacts ) + ' record(s), at ' + HisCallsign + ': ' +
                E.ClassName + ': ' + E.Message );
             showwarning( 'The Cabrillo export stopped after ' +
                IntToStr( contacts ) + ' record(s) (' + E.Message +
                '). The file is incomplete. See tr4w.log.' );
             end;
        end;
      finally
        FreeANdNil( slOperators );
      end;
      end;

    procedure SetTransmittersIdentifiers;
      begin
      Radio1IDs := QuickEditResponse( 'transmiter 1 computers IDs', 10 );
      {
        TempString := QuickEditResponse('transmiter 1 ID', 1);
        if TempString <> '' then Radio1ID := TempString[1];
        if not (Radio1ID in ['A'..'Z']) then Radio1ID := #0;
      }
      // TempString := QuickEditResponse('radio 2 ID', 1);
      // if TempString <> '' then Radio2ID := TempString[1];
      end;

    procedure tFirstCallInEachCountry;
      begin
      if GenerateCountryMultiplierTotals then
         begin
         PrintFirstCountryMultiplierCallsigns;
         end;
      end;

    procedure PrintFirstCountryMultiplierCallsigns;

      var
        Lines, CountryIndex: integer;
        Prefix: string;
        FileWrite: Text;
      begin

      MakeReportFileName( 'firstcallineachcountry.txt' );
      if not OpenExportTextNamed( FileWrite, string( ReportsFilename ) ) then
         begin
         Exit;
         end;

      Lines := 0;

      CountryIndex := 0;

      while CountryIndex < CTY.ctyNumberCountries do
         begin

         if ( CountryMultTotals[ Band160, CountryIndex ].TotalQSOs > 0 ) or
            ( CountryMultTotals[ Band80, CountryIndex ].TotalQSOs > 0 ) or
            ( CountryMultTotals[ Band40, CountryIndex ].TotalQSOs > 0 ) or
            ( CountryMultTotals[ Band20, CountryIndex ].TotalQSOs > 0 ) or
            ( CountryMultTotals[ Band15, CountryIndex ].TotalQSOs > 0 ) or
            ( CountryMultTotals[ Band10, CountryIndex ].TotalQSOs > 0 ) then

            begin

            if ( ( Lines >= 55 ) or ( Lines = 0 ) ) then
               begin
               Write( FileWrite, ' ' );

               WriteLnVarCenter( FileWrite,
                  'COUNTRIES WORKED - WITH CALL OF FIRST STATION WORKED' );
               WriteLn( FileWrite );
               WriteLnVarCenter( FileWrite, Settings.Contest.Title );
               WriteLn( FileWrite );
               WriteLn( FileWrite,
                  'Prefix   160         80          40          20          15          10' );
               WriteLn( FileWrite,
                  '------ --------    --------    --------    --------    --------    --------' );
               Lines := 5;
               end;

            Prefix := CTY.ctyTable[ CountryIndex ].ID;
            // Issue #998: asm-push wsprintf -> SysUtils.Format. cdecl arg order is
            // %-6s=Prefix, then the FirstCall for bands 160/80/40/20/15/10.
         (* FirstCall IS A ShortString, SO IT GOES IN AS ITSELF.

           These twelve arguments each used to read

               string( PAnsiChar( @...FirstCall[ 1 ] ) )

           -- a pointer at a ShortString's FIRST CHARACTER, read as though it
           were NUL-terminated. A ShortString is not: its length lives in byte
           0 and nothing terminates the characters.

           IT WORKED, and only for three reasons that a reader of this line
           could not see, all of them far away:

             * the whole array is FillChar'd to zero at line 2016;
             * a slot's FirstCall is assigned ONCE, guarded on TotalQSOs = 0
               (line 2033), so a shorter call never sits in a longer one's tail;
             * CallstringLength is 13, so string[13] occupies 14 bytes and the
               record pads 2 zero bytes before its integer -- even a full-length
               callsign is followed by a NUL.

           Change any one of those and this silently prints trailing garbage
           into the report. Passing the ShortString itself cannot: Format takes
           it as vtString, which carries the length. *)
         WriteLn( FileWrite,
            sysutils.Format( '%-6s %-11s %-11s %-11s %-11s %-11s %-11s',
            [ Prefix,
            CountryMultTotals[ Band160, CountryIndex ].FirstCall,
            CountryMultTotals[ Band80,  CountryIndex ].FirstCall,
            CountryMultTotals[ Band40,  CountryIndex ].FirstCall,
            CountryMultTotals[ Band20,  CountryIndex ].FirstCall,
            CountryMultTotals[ Band15,  CountryIndex ].FirstCall,
            CountryMultTotals[ Band10,  CountryIndex ].FirstCall ] ) );
            inc( Lines );
            end;

         inc( CountryIndex );
         end;

      Write( FileWrite, ' ' );
      if CloseExportText( FileWrite, True ) then
         begin
         FilePreview;
         end;

      end;

    procedure tFirstCallInEachZone;
      begin
      MakeReportFileName( 'FirstCallInEachZone.txt' );
      if GenerateZoneMultiplierTotals then
         begin
         PrintFirstZoneMultiplierCallsigns;
         end;


      end;

    function GenerateZoneMultiplierTotals: boolean;

      { This procedure will go through the log file and determine how many QSOs
        were made with each zone - and record the callsign of the first QSO
        for each zone.  The results are saved in the structure
        CountryMultTotals. }

      label
        1;
      var
        LowestZone: integer;
        zoneRules: TContestBase;
        zoneKey: integer;
      begin
      GenerateZoneMultiplierTotals := False;
      CountryMultTotals := Default( CountryMultiplierArray );
      (* ZONE 0 IS A ZONE WHERE THE CONTEST NUMBERS FROM ZERO (issue 274 item
        5): the European HF Championship's and KVP's licence year 00. In
        every other contest 0 is "no zone" and is skipped, as it always was. *)
      zoneRules := ActiveContest( Contest );
      LowestZone := 1;
      if ContestNumbersZonesFromZero( zoneRules ) then
         begin
         LowestZone := 0;
         end;
      if not LogSourceOpen then
         begin
         Exit;
         end;
      // TotalLogQSOs := 0;
      LogSourceRewind;
    1:
      if LogSourceNext( TempRXData ) then
         begin
         if GoodLookingQSO then
            begin
            // inc(TotalLogQSOs);
            (* THE SHEET'S KEY (issue 298 stage 4): the received year in a
              year contest, the zone slot elsewhere -- the cell LOGDUPE marks. *)
            if ContestZoneMultiplierKey( zoneRules, TempRXData, zoneKey ) and
               ( zoneKey >= LowestZone ) and ( zoneKey <= 100 ) then
               begin
               if TempRXData.ZoneMult then
                  begin
                  if CountryMultTotals[ TempRXData.Band, zoneKey ].TotalQSOs = 0 then
                     begin
                     CountryMultTotals[ TempRXData.Band, zoneKey ].FirstCall
                        := TempRXData.Callsign;
                     end;
                  end;

               // if TempRXData.QTH.Country >= 0 then
               inc( CountryMultTotals[ TempRXData.Band, zoneKey ].TotalQSOs );
               end;
            end;
         goto 1;
         end;
      LogSourceClose;
      GenerateZoneMultiplierTotals := true;
      end;

    procedure PrintFirstZoneMultiplierCallsigns;

      var
        Lines, MaxNumberOfZones, ZoneIndex: integer;
        LowestZone: integer;
        TempString: Str80;
        FileWrite: Text;
        Band: BandType;
      begin

      if not OpenExportTextNamed( FileWrite, string( ReportsFilename ) ) then
         begin
         Exit;
         end;

      (* From zone 0 where the contest numbers its zones from zero (the
        licence year 00 -- issue 274 item 5), as GenerateZoneMultiplierTotals
        counts them. *)
      LowestZone := 1;
      if ContestNumbersZonesFromZero( ActiveContest( Contest ) ) then
         begin
         LowestZone := 0;
         end;

      Lines := 0;
      {
        WriteLnVarCenter(FileWrite, 'ZONES WORKED - WITH CALL OF FIRST STATION WORKED');
        WriteLn(FileWrite);
        WriteLnVarCenter(FileWrite, Settings.Contest.Title);
        WriteLn(FileWrite);
        WriteLn(FileWrite, 'Zone   160        80          40          20          15          10');
        WriteLn(FileWrite, '---- --------   --------    --------    --------    --------    --------');

        Lines := 5;
      }
      MaxNumberOfZones := 40;

      for Band        := Band160 to Band10 do
         begin
         for ZoneIndex := 41 to 100 do
           if CountryMultTotals[ Band, ZoneIndex ].TotalQSOs > 0 then
              begin
              MaxNumberOfZones := ZoneIndex;
              end;
         end;

      if ( MaxNumberOfZones > 40 ) then
        if MaxNumberOfZones <= 75 then
           begin
           MaxNumberOfZones := 75
           end
        else
           begin
           MaxNumberOfZones := 100;
           end;

      for ZoneIndex := LowestZone to MaxNumberOfZones do
         begin
         if ( ( Lines >= 55 ) or ( Lines = 0 ) ) then
            begin
            Write( FileWrite, ' ' );

            WriteLnVarCenter( FileWrite,
               'ZONES WORKED - WITH CALL OF FIRST STATION WORKED' );
            WriteLn( FileWrite );
            WriteLnVarCenter( FileWrite, Settings.Contest.Title );
            WriteLn( FileWrite );
            WriteLn( FileWrite,
               'Zone   160         80          40          20          15          10' );
            WriteLn( FileWrite,
               '---- --------    --------    --------    --------    --------    --------' );
            Lines := 5;
            end;
         // Issue #998: asm-push wsprintf -> SysUtils.Format. cdecl arg order is
         // %-4u=ZoneIndex, then the FirstCall for bands 160/80/40/20/15/10.
         (* The ShortString itself -- see the note in the COUNTRY report
           above for what the pointer form depended on. *)
         TempString := sysutils.Format
            ( '%-4u %-11s %-11s %-11s %-11s %-11s %-11s',
            [ ZoneIndex,
            CountryMultTotals[ Band160, ZoneIndex ].FirstCall,
            CountryMultTotals[ Band80,  ZoneIndex ].FirstCall,
            CountryMultTotals[ Band40,  ZoneIndex ].FirstCall,
            CountryMultTotals[ Band20,  ZoneIndex ].FirstCall,
            CountryMultTotals[ Band15,  ZoneIndex ].FirstCall,
            CountryMultTotals[ Band10,  ZoneIndex ].FirstCall ] );
         WriteLn( FileWrite, TempString );
         inc( Lines );
         end;

      // Write(FileWrite, ' ');
      if CloseExportText( FileWrite, True ) then
         begin
         FilePreview;
         end;
      end;

    procedure ZoneReport;
      label
        1;
      var
        FileWrite: Text;
        Location: QTHRecord;
        QSONumber, NumberBadZones: integer;
      begin
      {
        WriteLn('This procedure will list any contacts where the received zone differs from');
        WriteLn('the default zone for the indicated callsign.  You should be aware that some');
        WriteLn('of the more active stations have "special" default zones.  For example, the');
        WriteLn('program knows that N4AR is in zone 4, not zone 5.');
        WriteLn;
      }

      NumberBadZones := 0;
      MakeReportFileName( 'PossibleBadZone.txt' );
      if not LogSourceOpen then
         begin
         Exit;
         end;

      if not OpenExportTextNamed( FileWrite, string( ReportsFilename ) ) then
         begin
         LogSourceClose;
         Exit;
         end;

      QSONumber := 0;

      LogSourceRewind;
    1:
      if LogSourceNext( TempRXData ) then
         begin

         if GoodLookingQSO then

            begin
            inc( QSONumber );
            ctyLocateCall( TempRXData.Callsign, Location );
            if TempRXData.Zone <> Location.Zone then
               begin
               WriteLn( FileWrite, TempRXData.Callsign:10 );
               inc( NumberBadZones );
               end;

            end;

         goto 1;
         end;
      LogSourceClose;
      WriteLn( FileWrite, 'There were ', NumberBadZones,
         ' questionable zones found.' );
      WriteLn( FileWrite );
      if CloseExportText( FileWrite, True ) then
         begin
         FilePreview;
         end;
      end;
  {
    function CorrectContestExchange: boolean;
    begin

    RESULT := False;

    if (
    (TempRXData.ceQSO_Deleted = False) and
    (TempRXData.Band <> NoBand) and
    (TempRXData.Mode <> NoMode) and
    (TempRXData.ceQSO_Dupe = False) and
    (TempRXData.ceQSO_Deleted = False)
    ) then RESULT := True;
    end;
  }

    procedure BandChangeReport;
      label
        1;
      var
        LastBand: BandType;
        LastMode: ModeType;
        FirstQSO: boolean;
        QSONumber, NumberBandChanges, NumberTwoXmtrQSOs,
           LastBandChangeQSO: integer;
        sr: string;
      begin
      if not LogSourceOpen then
         begin
         Exit;
         end;
      MakeReportFileName( 'BandChange.txt' );
      if not OpenExportFileNamed( string( ReportsFilename ) ) then
         begin
         LogSourceClose;
         Exit;
         end;
      QSONumber         := 0;
      NumberBandChanges := 0;
      LastBandChangeQSO := -100;
      NumberTwoXmtrQSOs := 0;

      // Write(QSONumber);
      FirstQSO := true;

      LogSourceRewind;
    1:
      if LogSourceNext( TempRXData ) then
         begin

         if GoodLookingQSO then

            begin
            if FirstQSO then
               begin
               LastBand := TempRXData.Band;
               LastMode := TempRXData.Mode;
               FirstQSO := False;
               end;
            inc( QSONumber );

            if ( LastBand <> TempRXData.Band ) or ( LastMode <> TempRXData.Mode )
            then
               begin
               inc( NumberBandChanges );
               {
              Write(FileWrite, NumberBandChanges: 4, '. ',
              TempRXData.NumberSent: 5,
              '  Band change from ',
              BandString[LastBand], ModeString[LastMode], ' to ',
              BandString[TempRXData.Band], ModeString[TempRXData.Mode], ' at ',
              TempRXData.tSysTime.wHour: 2, ':', TempRXData.tSysTime.wMinute: 02,
              '.');
            }
               sr := '';
               if LastBandChangeQSO + 1 = QSONumber then
                  begin
                  sr := '  *';
                  inc( NumberTwoXmtrQSOs );
                  end;

               // Issue #998: asm-push wsprintf -> SysUtils.Format. cdecl arg order is
               // NumberBandChanges, fromBand, fromMode, toBand, toMode, Hour, Minute, sr
               // (%02d -> %.2d zero-pad).
               sWriteFileFromString( tReportFileWrite,
                  sysutils.Format
                  ( '%4d.  Band change from %s%s to %s%s at %.2d:%.2d.%s'#13#10,
                  [ NumberBandChanges, string( BandStringsArray[ LastBand ] ),
                  string( ModeStringArray[ LastMode ] ),
                  string( BandStringsArray[ TempRXData.Band ] ),
                  string( ModeStringArray[ TempRXData.Mode ] ),
                  TempRXData.tSysTime.qtHour, TempRXData.tSysTime.qtMinute,
                  string( sr ) ] ) );

               // WriteLn(FileWrite);
               LastBandChangeQSO := QSONumber;
               end;
            LastBand := TempRXData.Band;
            LastMode := TempRXData.Mode;
            end;
         goto 1;
         end;
      if NumberTwoXmtrQSOs > 0 then
         begin

         sWriteFileFromString( tReportFileWrite,
            sysutils.Format( #13#10'There were %d second radio QSOs made.',
            [ NumberTwoXmtrQSOs ] ) );
         end;

      LogSourceClose;
      if CloseExportFile( True ) then
         begin
         FilePreview;
         end;
      end;


    function GoodLookingQSO: boolean;
      begin
      (* THE RULE LIVES IN uOperatorList.LogRecordIsContact, so the operator
        list and the QSO lines of one file count the same records. *)
      Result := LogRecordIsContact( TempRXData );
      end;

    (* THE BUFFER IS BOTH A ShortString AND NUL-TERMINATED, and it has to stay
      that way -- ReportsFilename[0] carries the length for Pascal, while
      PreviewFileNameAddress hands the same bytes out as a PAnsiChar. The old
      code got that by writing THROUGH a pointer into the middle of a
      ShortString with lstrcpyA/lstrcatA and then patching the length byte.

      Built as a string and copied in once instead. The FillChar keeps the
      trailing NULs the PAnsiChar reader depends on, and the length is what
      Pascal actually measured rather than what lstrlenA counted. *)
    procedure MakeReportFileName( const ShortFileName: string );
      var
        full: AnsiString;
      begin
      (* CharBufferText, not AnsiString(...): the cast of a fixed AnsiChar
        array takes the PADDING too, so the path came back with whatever
        followed the NUL on the end of it. *)
      full := LogOutputFilePath(wfReport,
         CharBufferText(TR4W_LOG_PATH_NAME) + string(ShortFileName));
      if Length(full) > High(ReportsFilename) then
         begin
         SetLength(full, High(ReportsFilename));
         end;
      (* NO FillChar. It existed only so the callers reading
        @ReportsFilename[1] as a PAnsiChar found a NUL past the text; they
        pass string(ReportsFilename) now, which carries its own length. *)
      ReportsFilename        := AnsiString(full);
      PreviewFileNameAddress := full;
      end;

    procedure MakeNotesList;
      label
        1;
      var
        Minutes, Hour: integer;
      begin
      MakeReportFileName( 'Notes.txt' );
      if not LogSourceOpen then
         begin
         Exit;
         end;

      if not OpenExportFileNamed( string( ReportsFilename ) ) then
         begin
         LogSourceClose;
         Exit;
         end;

      LogSourceRewind;
    1:
      if LogSourceNext( TempRXData ) then
         begin
         if TempRXData.ceRecordKind = rkNote then
            begin
            Minutes := TempRXData.tSysTime.qtMinute;
            Hour    := TempRXData.tSysTime.qtHour;
            // Issue #998: asm-push wsprintf -> SysUtils.Format. cdecl arg order is
            // %s=date, %02u=Hour, %02u=Minutes, %s=Note (%02u -> %.2u zero-pad).
            // Issue 21: the band, mode, frequency and operator the note was
            // written at, between the time and the text (uLogNote.NoteContextText).
            sWriteFileFromString( tReportFileWrite,
               sysutils.Format( '%s %.2u:%.2u %s: %s'#13#10,
               [ tGetDateFormat( TempRXData.tSysTime ), Hour, Minutes,
               string( NoteContextText( TempRXData ) ),
               string( NoteText( TempRXData ) ) ] ) );
            end;

         goto 1;
         end;
      LogSourceClose;
      if CloseExportFile( True ) then
         begin
         FilePreview;
         end;
      end;

  (* ---------------------------------------------------------------------------- *)

    function GetMyExchangeForExport: string;
      begin
      (* The external logger's entry (one call per QSO it sends): it holds no
        contest, so the active one is fetched here. See MyExchangeForExport,
        which the ADIF export calls with the contest it already holds. *)
      (* A QSO BEING LOGGED NOW (the external logger's): the session's. *)
      (* NO ROVER PLACE: this has no record -- the session's sent state. *)
      Result := MyExchangeForExport( ActiveContest( Contest ), NotCapturedMyFacts, '', '', '' );
      end;
  (* ---------------------------------------------------------------------------- *)
    function DeleteRepeatedSpaces( const s: string ): string;
      var
        i, j, State: integer;
      begin
      SetLength( Result, length( s ) );
      j     := 0;
      State := 0;

      for i := 1 to length( s ) do
         begin

         if s[ i ] = ' ' then
            begin
            inc( State )
            end
         else
            begin
            State := 0;
            end;

         if State < 2 then
            begin
            Result[ i - j ] := s[ i ]
            end
         else
            begin
            inc( j );
            end;

         end;

      if j > 0 then
         begin
         SetLength( Result, length( s ) - j );
         end;
      end;

end.
