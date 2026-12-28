unit uTestRSTWordReading;
{$I ..\..\src\tr4w.inc}

(* ISSUE 330: ONE READING OF A TYPED REPORT.

   LOGSTUFF.SetRST was a second report check beside tree.ValidRST and had
   drifted from it: on CW a lone strength gave 509 + n (5 was 514; ValidRST
   gives 559), the CW floor was 111 (ValidRST: 100) and the Phone floor 11
   (10), and it had no Digital arm, so every Digital entry was refused. Its
   two callers -- the RS(T)-and-age parser (Radio Memory) and the RS(T)-and-
   serial-or-French-department parser (REF CW/SSB) -- read the report through
   LOGSTUFF.ReadRSTWord now, and SetRST is deleted.

   The CW zone-then-report form of ReadRSTAndNumberOfDigits ('14 599'; the
   zone parser and the licence-year parser) stored StrToIntDef of the report
   word after a length test only, so '14 699' logged a report of 699 (D7 did
   the same). It asks ReadRSTWord too, and a refusal names the report
   (SExchangeNotASignalReport), not the zone or the year.

   Driven directly, with ActiveMode, the session's DefaultRST and the CTY zone
   mode set and restored here; the report, the zone and the age are pre-set to
   sentinels, so "untouched" is visible. *)

interface

uses
   uTR4WTestFramework,
   VC;

type
   TRSTWordReadingTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      FSavedMode: ModeType;
      FSavedDefault: Word;
      FSavedZoneMode: ZoneModeType;
      procedure EnterMode(aMode: ModeType);
      procedure LeaveMode;
      procedure AgeAccepted(const aText: string; aMode: ModeType;
                            aExpectRST, aExpectAge: integer);
      procedure AgeRefused(const aText: string; aMode: ModeType);
      procedure Test_AgeParserReadsTheReportAsValidRSTDoes;
      procedure Test_AgeParserRefusesWhatValidRSTRefuses;
      procedure Test_AgeParserRefusalWritesNothing;
      procedure Test_FrenchDepartmentParserReadsItsOwnWords;
      procedure Test_ZoneThenReportFormChecksTheReport;
      procedure Test_YearThenReportFormChecksTheReport;
      procedure Test_ContinentParserReadsTheReportAsValidRSTDoes;
      procedure Test_ContinentParserReadsTheWordInHand;
      procedure Test_GridParsersReadTheReportAsValidRSTDoes;
      procedure Test_QTHParsersReadTheReportAsValidRSTDoes;
      procedure Test_POTAReadsTheReportAsValidRSTDoes;
      procedure Test_GeneralQSOReadsWSJTXReportAndGridOnDigital;
      procedure FreeForm(const aText: string; aRST: integer; const aName, aQTH, aDomesticQTH: string);
      procedure FreeFormFrom(const aCountryID: string; const aText: string; aRST: integer;
                             const aName, aQTH, aDomesticQTH: string);
      procedure Test_GeneralQSOFreeFormReadsEachWordByItsShape;
      procedure Test_GeneralQSOFreeFormStateIsTheCallsCountrys;
      procedure Test_GeneralQSOFreeFormRefusesWhatIsNoReport;
      procedure Test_GeneralQSOFreeFormGridReachesTheExport;
      procedure Test_GeneralQSOTypedStateIsTheADIFState;
   end;

implementation

uses
   SysUtils,
   uCTYDAT,
   uAppStrings,
   uTR4WStrings,
   LogWind,
   uContestBase,
   uContestRegistry,
   LOGSTUFF;

const
   SENTINEL_RST = 337;
   SENTINEL_AGE = 77;
   SENTINEL_ZONE = 7;

procedure TRSTWordReadingTests.EnterMode(aMode: ModeType);
begin
   FSavedMode := ActiveMode;
   FSavedDefault := DefaultRST;
   FSavedZoneMode := CTY.ctyZoneMode;
   ActiveMode := aMode;
   if aMode in [Phone, FM] then
      begin
      DefaultRST := 59;
      end
   else
      begin
      DefaultRST := 599;
      end;
   CTY.ctyZoneMode := CQZoneMode;
end;

procedure TRSTWordReadingTests.LeaveMode;
begin
   ActiveMode := FSavedMode;
   DefaultRST := FSavedDefault;
   CTY.ctyZoneMode := FSavedZoneMode;
end;

procedure TRSTWordReadingTests.AgeAccepted(const aText: string; aMode: ModeType;
   aExpectRST, aExpectAge: integer);
var
   rx: ContestExchange;
   accepted: boolean;
   what: string;
begin
   what := '"' + aText + '" mode ' + IntToStr(Ord(aMode));
   EnterMode(aMode);
   try
      rx := Default(ContestExchange);
      rx.RSTReceived := SENTINEL_RST;
      rx.Age := SENTINEL_AGE;
      accepted := ProcessRSTAgeAndPossibleSK(ShortString(aText), rx);
   finally
      LeaveMode;
      end;
   CheckTrue(accepted, what + ' is accepted');
   CheckEquals(aExpectRST, Integer(rx.RSTReceived), what + ' RS(T)');
   CheckEquals(aExpectAge, Integer(rx.Age), what + ' age');
end;

procedure TRSTWordReadingTests.AgeRefused(const aText: string; aMode: ModeType);
var
   rx: ContestExchange;
   accepted: boolean;
   what: string;
begin
   what := '"' + aText + '" mode ' + IntToStr(Ord(aMode));
   EnterMode(aMode);
   try
      rx := Default(ContestExchange);
      rx.RSTReceived := SENTINEL_RST;
      rx.Age := SENTINEL_AGE;
      accepted := ProcessRSTAgeAndPossibleSK(ShortString(aText), rx);
   finally
      LeaveMode;
      end;
   CheckFalse(accepted, what + ' is refused');
   CheckEquals(SENTINEL_RST, Integer(rx.RSTReceived), what + ' RS(T) untouched');
   CheckEquals(SENTINEL_AGE, Integer(rx.Age), what + ' age untouched');
end;

(* ValidRST's ranges, which SetRST had drifted from. Each line whose comment
   says "was" is a reading that moved with issue 330. *)
procedure TRSTWordReadingTests.Test_AgeParserReadsTheReportAsValidRSTDoes;
begin
   BeginTest('Test_AgeParserReadsTheReportAsValidRSTDoes');
   AgeAccepted('5 45', CW, 559, 45);           (* was 514 *)
   AgeAccepted('1 45', CW, 519, 45);           (* was 510 *)
   AgeAccepted('9 45', CW, 599, 45);           (* was 518 *)
   AgeAccepted('579 45', CW, 579, 45);
   AgeAccepted('100 45', CW, 100, 45);         (* was refused: SetRST's floor 111 *)
   AgeAccepted('599 45', CW, 599, 45);
   (* 10..59 off Phone: ValidRST takes it and does not write it, so the
      report is the session's default -- its rule for every parser. *)
   AgeAccepted('57 45', CW, 599, 45);          (* was refused *)
   AgeAccepted('5 45', Phone, 55, 45);
   AgeAccepted('10 45', Phone, 10, 45);        (* was refused: SetRST's floor 11 *)
   AgeAccepted('59 45', Phone, 59, 45);
   AgeAccepted('599 45', Digital, 599, 45);    (* was refused: no Digital arm *)
   AgeAccepted('579 45', Digital, 579, 45);    (* was refused *)
end;

procedure TRSTWordReadingTests.Test_AgeParserRefusesWhatValidRSTRefuses;
begin
   BeginTest('Test_AgeParserRefusesWhatValidRSTRefuses');
   AgeRefused('699 45', CW);
   AgeRefused('0 45', CW);
   AgeRefused('1234 45', CW);
   AgeRefused('599 45', Phone);
   AgeRefused('699 45', Digital);
end;

(* THE LATE EXITS OF FORMS 3 AND 4 (review M7, 2026-11-16). Form 3 (age,
   call, number) wrote the age before it tested the call and the number, and
   form 4 (report, age, call, number) wrote the report and the age; an entry
   refused there left them in the QSO. 300 is no number the forms take
   (0..255), so each entry reaches the last exit with its earlier fields read.
   AgeRefused asserts both sentinels. *)
procedure TRSTWordReadingTests.Test_AgeParserRefusalWritesNothing;
begin
   BeginTest('Test_AgeParserRefusalWritesNothing');
   AgeRefused('45 W1AW 300', CW);
   AgeRefused('599 45 W1AW 300', CW);
end;

(* THE REF PARSER CUTS ITS OWN WORDS (issue 332; until 2026-11-28 nothing
   did, and every typed entry was refused). ParserArray is emptied first, as
   a fresh session has it. A station that is not French: RS(T) and serial. *)
procedure TRSTWordReadingTests.Test_FrenchDepartmentParserReadsItsOwnWords;
var
   rx: ContestExchange;
   accepted: boolean;

   function Run(const aText: string; aMode: ModeType): boolean;
   begin
      EnterMode(aMode);
      try
         rx := Default(ContestExchange);
         rx.QTH.CountryID := 'K';
         rx.RSTReceived := SENTINEL_RST;
         ParseArray2('');
         Result := ProcessRSTAndQSONumberOrFrenchDepartmentExchange(Str80(aText), rx);
      finally
         (* An empty entry zeroes ParserArray, so no later suite inherits
            these words. *)
         ParseArray2('');
         LeaveMode;
         end;
   end;

begin
   BeginTest('Test_FrenchDepartmentParserReadsItsOwnWords');
   accepted := Run('5 123', CW);
   CheckTrue(accepted, '"5 123" CW is accepted');
   CheckEquals(559, Integer(rx.RSTReceived), '"5 123" CW: the strength alone is 559 (was 514)');
   CheckEquals(123, Integer(rx.NumberReceived), '"5 123" CW: the serial');

   accepted := Run('599 123', Digital);
   CheckTrue(accepted, '"599 123" Digital is accepted (was refused)');
   CheckEquals(599, Integer(rx.RSTReceived), '"599 123" Digital: the report');

   accepted := Run('699 123', CW);
   CheckFalse(accepted, '"699 123" CW is refused');
   CheckEquals(SENTINEL_RST, Integer(rx.RSTReceived), '"699 123" CW: the RS(T) untouched');

   (* A report and one word is the whole exchange.  The last word alone used
     to be read, so a call's other business was logged as a serial. *)
   accepted := Run('CT 99 A 123', CW);
   CheckFalse(accepted, '"CT 99 A 123" is refused');

   accepted := Run('JOE CT 1234', CW);
   CheckFalse(accepted, '"JOE CT 1234" is refused');
   CheckEquals(0, Integer(rx.NumberReceived), '"JOE CT 1234": no serial stored');

   accepted := Run('599 001 123', CW);
   CheckFalse(accepted, '"599 001 123" is refused');

   accepted := Run('599 001 123 456 789', CW);
   CheckFalse(accepted, 'five words are refused');

   (* A French station's entry is held to the same two words. *)
   EnterMode(CW);
   try
      rx := Default(ContestExchange);
      rx.QTH.CountryID := 'F';
      CheckFalse(ProcessRSTAndQSONumberOrFrenchDepartmentExchange(Str80('599 CT 75'), rx),
                 'French station: three words are refused');
      CheckEquals('', string(rx.QTHString), 'French station: no department stored');
   finally
      ParseArray2('');
      LeaveMode;
      end;
end;

(* THE CW ZONE-THEN-REPORT FORM ('14 599'). NY4I on issue 282: "If the
   operator entered an invalid code anywhere and we know it to be invalid, we
   should tell them." The report is checked as every other report is, and
   the refusal names it. *)
procedure TRSTWordReadingTests.Test_ZoneThenReportFormChecksTheReport;
var
   rx: ContestExchange;
   accepted: boolean;

   function Run(const aText: string): boolean;
   begin
      EnterMode(CW);
      try
         rx := Default(ContestExchange);
         rx.RSTReceived := SENTINEL_RST;
         rx.Zone := SENTINEL_ZONE;
         ExchangeErrorMessage := 'stale';
         Result := ProcessRSTAndZoneExchange(ShortString(aText), rx);
      finally
         LeaveMode;
         end;
   end;

begin
   BeginTest('Test_ZoneThenReportFormChecksTheReport');
   accepted := Run('14 699');
   CheckFalse(accepted, '"14 699" is refused (it stored a report of 699)');
   CheckEquals(SENTINEL_RST, Integer(rx.RSTReceived), '"14 699": the RS(T) untouched');
   CheckEquals(SENTINEL_ZONE, Integer(rx.Zone), '"14 699": the zone untouched');
   CheckEquals(UnicodeFormat(SExchangeNotASignalReport, ['699']), ExchangeErrorMessage,
               '"14 699": the message names the report');

   accepted := Run('14 600');
   CheckFalse(accepted, '"14 600" is refused');

   accepted := Run('14 579');
   CheckTrue(accepted, '"14 579" is accepted');
   CheckEquals(579, Integer(rx.RSTReceived), '"14 579": the RS(T)');
   CheckEquals(14, Integer(rx.Zone), '"14 579": the zone');

   accepted := Run('14 100');
   CheckTrue(accepted, '"14 100" is accepted: ValidRST takes 100..599 on CW');
   CheckEquals(100, Integer(rx.RSTReceived), '"14 100": the RS(T)');

   (* A zone above forty is still the zone's refusal, report or not. *)
   accepted := Run('85 599');
   CheckFalse(accepted, '"85 599" is refused');
   CheckEquals(TC_IMPROPERZONENUMBER, ExchangeErrorMessage, '"85 599": the zone message');
end;

(* The licence-year parser reads the same words: its year-then-report form. *)
procedure TRSTWordReadingTests.Test_YearThenReportFormChecksTheReport;
var
   rx: ContestExchange;
   accepted: boolean;

   function Run(const aText: string; aKind: TReceivedYearKind): boolean;
   begin
      EnterMode(CW);
      try
         rx := Default(ContestExchange);
         rx.RSTReceived := SENTINEL_RST;
         ExchangeErrorMessage := 'stale';
         Result := ProcessRSTAndLicenceYearExchange(ShortString(aText), aKind, rx);
      finally
         LeaveMode;
         end;
   end;

begin
   BeginTest('Test_YearThenReportFormChecksTheReport');
   (* EVERY REFUSAL LEAVES THE REPORT (review M7, 2026-11-16): the word
      reader wrote the default report before any check, and the year parser
      handed it the QSO itself, so a refused '87 699' left 599 behind. *)
   accepted := Run('87 699', rykTwoDigitYear);
   CheckFalse(accepted, '"87 699" is refused (it stored a report of 699)');
   CheckEquals(UnicodeFormat(SExchangeNotASignalReport, ['699']), ExchangeErrorMessage,
               '"87 699": the message names the report, not the year');
   CheckEquals(SENTINEL_RST, Integer(rx.RSTReceived), '"87 699": the RS(T) untouched');

   accepted := Run('1987 699', rykFourDigitYear);
   CheckFalse(accepted, '"1987 699" is refused');
   CheckEquals(UnicodeFormat(SExchangeNotASignalReport, ['699']), ExchangeErrorMessage,
               '"1987 699": the message names the report');
   CheckEquals(SENTINEL_RST, Integer(rx.RSTReceived), '"1987 699": the RS(T) untouched');

   (* Refused by the RANGE, after the words were read: the report was
      written by then. *)
   accepted := Run('599 1850', rykFourDigitYear);
   CheckFalse(accepted, '"599 1850" is refused: before 1900');
   CheckEquals(SExchangeImproperLicenseYear, ExchangeErrorMessage, '"599 1850": the year message');
   CheckEquals(SENTINEL_RST, Integer(rx.RSTReceived), '"599 1850": the RS(T) untouched');

   accepted := Run('87 579', rykTwoDigitYear);
   CheckTrue(accepted, '"87 579" is accepted');
   CheckEquals(579, Integer(rx.RSTReceived), '"87 579": the RS(T)');
end;

(* REVIEW H7, 2026-11-16: THE INLINE REPORT READS ARE ReadRSTWord's. Five
   parsers read a lone strength through their own table, and two of them --
   the continent parser (CQMM, the South American WW) and the JA prefecture
   parser -- wrote 5 + n on Phone, so '5' was a report of 10 (D7 the same,
   LOGSTUFF.PAS 1491 and 3736). ValidRST, every other parser's reading, gives
   55. *)
procedure TRSTWordReadingTests.Test_ContinentParserReadsTheReportAsValidRSTDoes;
var
   rx: ContestExchange;
   accepted: boolean;
begin
   BeginTest('Test_ContinentParserReadsTheReportAsValidRSTDoes');
   EnterMode(Phone);
   try
      rx := Default(ContestExchange);
      accepted := ProcessRSTAndContinentExchange('NA NA 5', rx);
   finally
      LeaveMode;
      end;
   CheckTrue(accepted, '"NA NA 5" Phone is accepted');
   CheckEquals(55, Integer(rx.RSTReceived), '"NA NA 5" Phone: the strength alone is 55 (was 10)');

   (* A word in the report's place that is no report is refused, naming it
      (it was stored as read: 699). *)
   EnterMode(CW);
   try
      rx := Default(ContestExchange);
      ExchangeErrorMessage := 'stale';
      accepted := ProcessRSTAndContinentExchange('NA NA 699', rx);
   finally
      LeaveMode;
      end;
   CheckFalse(accepted, '"NA NA 699" CW is refused');
   CheckEquals(UnicodeFormat(SExchangeNotASignalReport, ['699']), ExchangeErrorMessage,
               '"NA NA 699": the message names the report');
end;

(* ISSUE 335: '599 NA', the normal entry in CQMM and the South American WW, was
  refused: the continent was read from the words left of the one in hand. The
  three-character words are CQMM's (SAM, SAQ, SAY score 10), so the QTH must be
  the whole word. *)
procedure TRSTWordReadingTests.Test_ContinentParserReadsTheWordInHand;

   procedure Accepted(const aText: string; const aContinent: ContinentType;
                      const aQTH: string; const aRST: integer);
   var
      rx: ContestExchange;
   begin
      rx := Default(ContestExchange);
      CheckTrue(ProcessRSTAndContinentExchange(ShortString(aText), rx), aText + ': accepted');
      CheckEquals(Ord(aContinent), Ord(rx.QTH.Continent), aText + ': the continent');
      CheckEquals(aQTH, string(rx.QTHString), aText + ': the QTH');
      CheckEquals(aRST, Integer(rx.RSTReceived), aText + ': the RS(T)');
   end;

   procedure Refused(const aText: string);
   var
      rx: ContestExchange;
   begin
      rx := Default(ContestExchange);
      ExchangeErrorMessage := 'stale';
      CheckFalse(ProcessRSTAndContinentExchange(ShortString(aText), rx), aText + ': refused');
      CheckEquals(TC_IMPROPERCONTINENT, ExchangeErrorMessage, aText + ': the reason');
      CheckEquals(Ord(UnknownContinent), Ord(rx.QTH.Continent), aText + ': no continent kept');
   end;

begin
   BeginTest('Test_ContinentParserReadsTheWordInHand');
   EnterMode(CW);
   try
      Accepted('599 NA', NorthAmerica, 'NA', 599);
      Accepted('NA 599', NorthAmerica, 'NA', 599);
      Accepted('579 SA', SouthAmerica, 'SA', 579);
      Accepted('599 SAM', SouthAmerica, 'SAM', 599);
      Accepted('NA', NorthAmerica, 'NA', 599);
      Accepted('599 AF', Africa, 'AF', 599);
      Accepted('599 AS', Asia, 'AS', 599);
      Accepted('599 EU', Europe, 'EU', 599);
      Accepted('599 OC', Oceania, 'OC', 599);
      Accepted('599 NA EU', Europe, 'EU', 599);

      Refused('599 XX');
      Refused('599');
      Refused('XX NA 599');
      Refused('599 NA XX');
      Refused('XX');
   finally
      LeaveMode;
      end;
   EnterMode(Phone);
   try
      Accepted('59 NA', NorthAmerica, 'NA', 59);
      Accepted('5 NA', NorthAmerica, 'NA', 55);
   finally
      LeaveMode;
      end;
end;

(* The grid parsers (the ARRL VHF contests, CQ VHF, Stew Perry; WWL; the
   UA4W Championship) read the report the same way: a word that is neither a
   grid nor a report is refused, and a report reads as ValidRST reads it. *)
procedure TRSTWordReadingTests.Test_GridParsersReadTheReportAsValidRSTDoes;
var
   rx: ContestExchange;
   accepted: boolean;
begin
   BeginTest('Test_GridParsersReadTheReportAsValidRSTDoes');
   EnterMode(CW);
   try
      rx := Default(ContestExchange);
      ExchangeErrorMessage := 'stale';
      accepted := ProcessRSTAndOrGridSquareExchange('699 FN31', rx);
      CheckFalse(accepted, '"699 FN31" is refused (it stored a report of 699)');
      CheckEquals(SysUtils.Format(SExchangeNotAGridOrReport, ['699']), ExchangeErrorMessage,
                  '"699 FN31": the message names the word');

      rx := Default(ContestExchange);
      accepted := ProcessRSTAndOrGridSquareExchange('5 FN31', rx);
      CheckTrue(accepted, '"5 FN31" is accepted');
      CheckEquals(559, Integer(rx.RSTReceived), '"5 FN31": the strength alone is 559');

      rx := Default(ContestExchange);
      ExchangeErrorMessage := 'stale';
      accepted := ProcessRSTAndGridSquareOrRDAExchange('699 FN31', rx);
      CheckFalse(accepted, '"699 FN31" (grid or RDA) is refused');
      CheckEquals(UnicodeFormat(SExchangeNotASignalReport, ['699']), ExchangeErrorMessage,
                  '"699 FN31" (grid or RDA): the message names the report');
   finally
      LeaveMode;
      end;
end;

(* The name-and-QTH parser and the plain RS(T)-and-QTH parser (the DX half of
   every state party's exchange) stored any number as the report. *)
procedure TRSTWordReadingTests.Test_QTHParsersReadTheReportAsValidRSTDoes;
var
   rx: ContestExchange;
   accepted: boolean;
begin
   BeginTest('Test_QTHParsersReadTheReportAsValidRSTDoes');
   EnterMode(CW);
   try
      rx := Default(ContestExchange);
      rx.RSTReceived := SENTINEL_RST;
      ExchangeErrorMessage := 'stale';
      accepted := ProcessRSTAndQTHExchange('699 DL', rx);
      CheckFalse(accepted, '"699 DL" is refused (it stored a report of 699)');
      CheckEquals(UnicodeFormat(SExchangeNotASignalReport, ['699']), ExchangeErrorMessage,
                  '"699 DL": the message names the report');
      CheckEquals(SENTINEL_RST, Integer(rx.RSTReceived), '"699 DL": the RS(T) untouched');

      rx := Default(ContestExchange);
      accepted := ProcessRSTAndQTHExchange('DL 5', rx);
      CheckTrue(accepted, '"DL 5" is accepted');
      CheckEquals(559, Integer(rx.RSTReceived), '"DL 5": the strength alone is 559 (was 5)');
      CheckEquals('DL', string(rx.QTHString), '"DL 5": the QTH');

      rx := Default(ContestExchange);
      accepted := ProcessRSTAndQTHExchange('599', rx);
      CheckTrue(accepted, '"599" alone is accepted, as before');
      CheckEquals(599, Integer(rx.RSTReceived), '"599": the RS(T)');

      rx := Default(ContestExchange);
      ExchangeErrorMessage := 'stale';
      accepted := ProcessRSTNameAndQTHExchange('699 JOE', rx);
      CheckFalse(accepted, '"699 JOE" is refused');
      CheckEquals(UnicodeFormat(SExchangeNotASignalReport, ['699']), ExchangeErrorMessage,
                  '"699 JOE": the message names the report');

      rx := Default(ContestExchange);
      accepted := ProcessRSTNameAndQTHExchange('JOE CT 5', rx);
      CheckTrue(accepted, '"JOE CT 5" is accepted');
      CheckEquals(559, Integer(rx.RSTReceived), '"JOE CT 5": the strength alone is 559 (was 5)');
   finally
      LeaveMode;
      end;

   (* A THREE-DIGIT RST ON PHONE IS REFUSED (NY4I, 2026-11-16: "a three digit
      rst would never be acceptable in a phone contest regardless of the bug in
      D7"). D7 stored it; that was a defect. *)
   EnterMode(Phone);
   try
      rx := Default(ContestExchange);
      ExchangeErrorMessage := 'stale';
      accepted := ProcessRSTAndQTHExchange('599 DL', rx);
      CheckFalse(accepted, '"599 DL" Phone is refused');
      CheckEquals(UnicodeFormat(SExchangeNotASignalReport, ['599']), ExchangeErrorMessage,
                  '"599 DL" Phone: the message names the report');

      rx := Default(ContestExchange);
      ExchangeErrorMessage := 'stale';
      accepted := ProcessRSTAndContinentExchange('NA NA 599', rx);
      CheckFalse(accepted, '"NA NA 599" Phone is refused');
      CheckEquals(UnicodeFormat(SExchangeNotASignalReport, ['599']), ExchangeErrorMessage,
                  '"NA NA 599" Phone: the message names the report');

      rx := Default(ContestExchange);
      ExchangeErrorMessage := 'stale';
      accepted := ProcessRSTAndQTHExchange('699 DL', rx);
      CheckFalse(accepted, '"699 DL" Phone is refused: no report at all');
      CheckEquals(UnicodeFormat(SExchangeNotASignalReport, ['699']), ExchangeErrorMessage,
                  '"699 DL" Phone: the message names the report');
   finally
      LeaveMode;
      end;
end;

(* POTA IS FREE-FORM AND ALWAYS LOGS (its parser's own contract). A number
   that is a report is read as ValidRST reads it; a number that is NOT one
   ('699') is no longer stored as the report -- it is kept as a note, as any
   other word the parser does not know is. (Four digits or more are a park
   number to this parser, so the example has three.) *)
procedure TRSTWordReadingTests.Test_POTAReadsTheReportAsValidRSTDoes;
var
   rx: ContestExchange;
   accepted: boolean;
begin
   BeginTest('Test_POTAReadsTheReportAsValidRSTDoes');
   EnterMode(CW);
   try
      rx := Default(ContestExchange);
      accepted := ProcessRSTAndPOTAPark('5 699', rx);
      CheckTrue(accepted, '"5 699" is accepted: POTA always logs');
      (* A report alone is the one RECEIVED (NY4I, 2026-12-22). *)
      CheckEquals(559, Integer(rx.RSTReceived), '"5 699": the strength alone is 559, received');
      CheckEquals(599, Integer(rx.RSTSent), '"5 699": the report sent is the default');
      CheckEquals('699', string(rx.ExchString), '"5 699": 699 is kept as a note');
   finally
      LeaveMode;
      end;
end;

(* THE RST-NAME-QTH PARSER (General QSO's until 2026-12-02, the BWQP's
   since) ON A DIGITAL QSO READS WSJT-X'S '-08 FN41' (2026-11-25): the
   signed dB report is the received RST as its signed value (what uADIF stores
   for RST_RCVD '-08'), a grid of four characters or more is the QTH, and the
   name is taken only from a word that is neither. Phone and CW are as they
   were, and a conventional report on a digital QSO still reads as before. *)
procedure TRSTWordReadingTests.Test_GeneralQSOReadsWSJTXReportAndGridOnDigital;
var
   rx: ContestExchange;
   accepted: boolean;
begin
   BeginTest('Test_GeneralQSOReadsWSJTXReportAndGridOnDigital');
   EnterMode(Digital);
   try
      rx := Default(ContestExchange);
      accepted := ProcessRSTNameAndQTHExchange('-08 FN41', rx);
      CheckTrue(accepted, '"-08 FN41" accepted');
      CheckEquals(-8, Integer(rx.RSTReceived), '"-08 FN41": RST -8');
      CheckEquals('FN41', string(rx.QTHString), '"-08 FN41": QTH');
      CheckEquals('', string(rx.Name), '"-08 FN41": no name');

      rx := Default(ContestExchange);
      accepted := ProcessRSTNameAndQTHExchange('-18', rx);
      CheckTrue(accepted, '"-18" accepted');
      CheckEquals(-18, Integer(rx.RSTReceived), '"-18": RST -18');
      CheckEquals('', string(rx.QTHString), '"-18": no QTH');
      CheckEquals('', string(rx.Name), '"-18": no name');

      rx := Default(ContestExchange);
      accepted := ProcessRSTNameAndQTHExchange('+03 EM15', rx);
      CheckTrue(accepted, '"+03 EM15" accepted');
      CheckEquals(3, Integer(rx.RSTReceived), '"+03 EM15": RST 3');
      CheckEquals('EM15', string(rx.QTHString), '"+03 EM15": QTH');

      rx := Default(ContestExchange);
      accepted := ProcessRSTNameAndQTHExchange('FN41', rx);
      CheckTrue(accepted, '"FN41" accepted');
      CheckEquals('FN41', string(rx.QTHString), '"FN41": the grid is the QTH');
      CheckEquals('', string(rx.Name), '"FN41": not a name');
      CheckEquals(599, Integer(rx.RSTReceived), '"FN41": the default report');

      rx := Default(ContestExchange);
      accepted := ProcessRSTNameAndQTHExchange('599 TOM FL', rx);
      CheckTrue(accepted, '"599 TOM FL" digital accepted');
      CheckEquals(599, Integer(rx.RSTReceived), '"599 TOM FL": RST');
      CheckEquals('TOM', string(rx.Name), '"599 TOM FL": name');
      CheckEquals('FL', string(rx.QTHString), '"599 TOM FL": QTH');
   finally
      LeaveMode;
      end;

   EnterMode(Phone);
   try
      rx := Default(ContestExchange);
      accepted := ProcessRSTNameAndQTHExchange('59 TOM FL', rx);
      CheckTrue(accepted, '"59 TOM FL" phone accepted');
      CheckEquals(59, Integer(rx.RSTReceived), '"59 TOM FL": RST');
      CheckEquals('TOM', string(rx.Name), '"59 TOM FL": name');
      CheckEquals('FL', string(rx.QTHString), '"59 TOM FL": QTH');

      (* A leading '-' off digital is not a report: as it was. *)
      rx := Default(ContestExchange);
      accepted := ProcessRSTNameAndQTHExchange('-08 FN41', rx);
      CheckEquals('-08', string(rx.Name), 'phone "-08 FN41": the word is the name, as before');
   finally
      LeaveMode;
      end;

   EnterMode(CW);
   try
      rx := Default(ContestExchange);
      accepted := ProcessRSTNameAndQTHExchange('599 TOM FL', rx);
      CheckTrue(accepted, '"599 TOM FL" CW accepted');
      CheckEquals(599, Integer(rx.RSTReceived), '"599 TOM FL" CW: RST');
      CheckEquals('TOM', string(rx.Name), '"599 TOM FL" CW: name');
      CheckEquals('FL', string(rx.QTHString), '"599 TOM FL" CW: QTH');
   finally
      LeaveMode;
      end;
end;

(* ONE FREE-FORM ENTRY, ACCEPTED, AND WHAT EACH FIELD HOLDS AFTER IT. The
   record starts with a sentinel report and stale text in every field the
   parser writes, so a field it should clear is seen not to be left alone.
   FreeForm is a call of the USA (CTY entity 'K'); FreeFormFrom names the
   country the call looked up to, as ParametersOkay's locate leaves it. *)
procedure TRSTWordReadingTests.FreeForm(const aText: string; aRST: integer;
                                        const aName, aQTH, aDomesticQTH: string);
begin
   FreeFormFrom('K', aText, aRST, aName, aQTH, aDomesticQTH);
end;

procedure TRSTWordReadingTests.FreeFormFrom(const aCountryID: string; const aText: string;
                                            aRST: integer;
                                            const aName, aQTH, aDomesticQTH: string);
var
   rx: ContestExchange;
   accepted: boolean;
begin
   rx := Default(ContestExchange);
   rx.QTH.CountryID := DXMultiplierString(aCountryID);
   rx.RSTReceived := SENTINEL_RST;
   rx.Name := 'STALE';
   rx.QTHString := 'STALE';
   rx.DomesticQTH := 'STALE';
   accepted := ProcessFreeFormRSTNameAndQTHExchange(Str80(aText), rx);
   CheckTrue(accepted, '"' + aText + '" accepted');
   CheckEquals(aRST, Integer(rx.RSTReceived), '"' + aText + '": RST');
   CheckEquals(aName, string(rx.Name), '"' + aText + '": name');
   CheckEquals(aQTH, string(rx.QTHString), '"' + aText + '": QTH');
   CheckEquals(aDomesticQTH, string(rx.DomesticQTH), '"' + aText + '": DomesticQTH (the grid)');
end;

(* GENERAL QSO READS EACH WORD BY ITS SHAPE, IN ANY ORDER (NY4I, 2026-12-02:
   "if I entered just KS in the exchange field, it put that in name"). *)
procedure TRSTWordReadingTests.Test_GeneralQSOFreeFormReadsEachWordByItsShape;
begin
   BeginTest('Test_GeneralQSOFreeFormReadsEachWordByItsShape');
   EnterMode(Phone);
   try
      (* The two cases of the request. *)
      FreeForm('KS', 59, '', 'KS', '');
      FreeForm('59 BOB KS', 59, 'BOB', 'KS', '');
      (* Any order. *)
      FreeForm('BOB KS 59', 59, 'BOB', 'KS', '');
      FreeForm('KS BOB 59', 59, 'BOB', 'KS', '');
      FreeForm('KS 45 BOB', 45, 'BOB', 'KS', '');
      (* A province is a Canadian call's state; a lower-case state is
         upper-cased. *)
      FreeFormFrom('VE', '57 JEAN QC', 57, 'JEAN', 'QC', '');
      FreeForm('59 bob ks', 59, 'bob', 'KS', '');
      (* Name only, report only, nothing typed but a name of two words. *)
      FreeForm('BOB', 59, 'BOB', '', '');
      FreeForm('55', 55, '', '', '');
      FreeForm('MARY ANN TX', 59, 'MARY ANN', 'TX', '');
      (* A name that is also a state code: the LAST state code is the state. *)
      FreeForm('AL MI', 59, 'AL', 'MI', '');
      FreeForm('59 AL KY', 59, 'AL', 'KY', '');
      FreeForm('DE CA 59', 59, 'DE', 'CA', '');
      FreeForm('AL', 59, '', 'AL', '');
      (* The grid is always DomesticQTH, the slot the export's GRIDSQUARE is
         written from; the QTH is the state, else the grid. *)
      FreeForm('59 BOB EM17', 59, 'BOB', 'EM17', 'EM17');
      FreeForm('EM17 BOB', 59, 'BOB', 'EM17', 'EM17');
      FreeForm('59 BOB KS EM17', 59, 'BOB', 'KS', 'EM17');
      FreeForm('EM17KS TOM KS', 59, 'TOM', 'KS', 'EM17KS');
      (* No state and no grid: every other word is the name (it was name and
         QTH by position). *)
      FreeForm('59 TOM PARIS', 59, 'TOM PARIS', '', '');
      (* The name is a Str10: a long name is cut at ten characters. *)
      FreeForm('59 BOBBY JOE SMITH KS', 59, 'BOBBY JOE', 'KS', '');
      (* A second number is not a report: it is kept in the name text. *)
      FreeForm('59 BOB 73 KS', 59, 'BOB 73', 'KS', '');
      (* Off Digital a signed word is not a report: it is a name word. *)
      FreeForm('-08 KS', 59, '-08', 'KS', '');
   finally
      LeaveMode;
      end;

   EnterMode(CW);
   try
      FreeForm('599 BOB KS', 599, 'BOB', 'KS', '');
      FreeForm('KS 579 BOB', 579, 'BOB', 'KS', '');
      FreeForm('KS', 599, '', 'KS', '');
      (* A strength alone, as ValidRST reads it on CW. *)
      FreeForm('BOB KS 5', 559, 'BOB', 'KS', '');
      (* A Phone-shaped report on CW is ValidRST's 10..59 rule: the session's
         default report. *)
      FreeForm('59 BOB KS', 599, 'BOB', 'KS', '');
   finally
      LeaveMode;
      end;

   EnterMode(Digital);
   try
      (* WSJT-X's '-08 FN41', and a state after it. *)
      FreeForm('-08 FN41', -8, '', 'FN41', 'FN41');
      FreeForm('+03 BOB KS', 3, 'BOB', 'KS', '');
      FreeForm('-08 KS', -8, '', 'KS', '');
      FreeForm('599 TOM FL', 599, 'TOM', 'FL', '');
      FreeForm('FN41', 599, '', 'FN41', 'FN41');
   finally
      LeaveMode;
      end;
end;

(* A STATE IS A STATE ONLY OF THE WORKED CALL'S COUNTRY (NY4I, 2026-12-02: "AL"
   from a W call is Alabama, from a DL call the name Al). The USA, Alaska and
   Hawaii are one country of states; Canada has its provinces; every other
   country -- and a record whose call found none -- has no state words. *)
procedure TRSTWordReadingTests.Test_GeneralQSOFreeFormStateIsTheCallsCountrys;
begin
   BeginTest('Test_GeneralQSOFreeFormStateIsTheCallsCountrys');
   EnterMode(Phone);
   try
      (* The owner's three cases. *)
      FreeFormFrom('K', 'AL', 59, '', 'AL', '');
      FreeFormFrom('DL', 'AL', 59, 'AL', '', '');
      FreeFormFrom('K', 'AL TX', 59, 'AL', 'TX', '');
      FreeFormFrom('DL', 'AL TX', 59, 'AL TX', '', '');
      FreeFormFrom('DL', '59 AL DE', 59, 'AL DE', '', '');
      (* Alaska and Hawaii: any US state from any of the three entities. *)
      FreeFormFrom('KL', '59 BOB AK', 59, 'BOB', 'AK', '');
      FreeFormFrom('K', '59 BOB AK', 59, 'BOB', 'AK', '');
      FreeFormFrom('KH6', '59 BOB HI', 59, 'BOB', 'HI', '');
      FreeFormFrom('KH6', '59 BOB CA', 59, 'BOB', 'CA', '');
      (* Canada: its provinces, and no US state. *)
      FreeFormFrom('VE', '59 JEAN ON', 59, 'JEAN', 'ON', '');
      FreeFormFrom('VE', '59 JEAN TX', 59, 'JEAN TX', '', '');
      (* A province from a US call is a name word. *)
      FreeFormFrom('K', '59 JEAN ON', 59, 'JEAN ON', '', '');
      FreeFormFrom('K', 'BOB QC', 59, 'BOB QC', '', '');
      (* No country (a call CTY.DAT does not know): no state words. *)
      FreeFormFrom('', 'AL', 59, 'AL', '', '');
      (* A territory of the USA that is its own entity (Puerto Rico) has no
         state words either. *)
      FreeFormFrom('KP4', '59 BOB PR', 59, 'BOB PR', '', '');
      (* A grid is a grid whatever the country. *)
      FreeFormFrom('DL', '59 KLAUS JO62', 59, 'KLAUS', 'JO62', 'JO62');
   finally
      LeaveMode;
      end;
end;

(* A NUMBER THAT IS NO REPORT REFUSES THE ENTRY AND WRITES NOTHING. A
   three-digit report on Phone is refused (NY4I, 2026-11-16), as in every
   other parser. *)
procedure TRSTWordReadingTests.Test_GeneralQSOFreeFormRefusesWhatIsNoReport;
var
   rx: ContestExchange;
   accepted: boolean;
begin
   BeginTest('Test_GeneralQSOFreeFormRefusesWhatIsNoReport');
   EnterMode(Phone);
   try
      rx := Default(ContestExchange);
      rx.RSTReceived := SENTINEL_RST;
      rx.Name := 'STALE';
      ExchangeErrorMessage := 'stale';
      accepted := ProcessFreeFormRSTNameAndQTHExchange('599 BOB KS', rx);
      CheckFalse(accepted, 'Phone "599 BOB KS" is refused');
      CheckEquals(UnicodeFormat(SExchangeNotASignalReport, ['599']), ExchangeErrorMessage,
                  'Phone "599 BOB KS": the message names the report');
      CheckEquals(SENTINEL_RST, Integer(rx.RSTReceived), 'Phone "599 BOB KS": RS(T) untouched');
      CheckEquals('STALE', string(rx.Name), 'Phone "599 BOB KS": name untouched');
   finally
      LeaveMode;
      end;

   EnterMode(CW);
   try
      rx := Default(ContestExchange);
      ExchangeErrorMessage := 'stale';
      accepted := ProcessFreeFormRSTNameAndQTHExchange('BOB 699 KS', rx);
      CheckFalse(accepted, 'CW "BOB 699 KS" is refused');
      CheckEquals(UnicodeFormat(SExchangeNotASignalReport, ['699']), ExchangeErrorMessage,
                  'CW "BOB 699 KS": the message names the report');
      CheckEquals('', string(rx.QTHString), 'CW "BOB 699 KS": QTH untouched');
   finally
      LeaveMode;
      end;
end;

(* THE GRID IS WHERE THE EXPORT LOOKS (PostUnit's tail writes GRIDSQUARE from
   DomesticQTH; ADIFReceivedGridSquare, asked here, reads the same slot first
   and feeds the base's state-from-grid answer). The typed state's own export
   is Test_GeneralQSOTypedStateIsTheADIFState. *)
procedure TRSTWordReadingTests.Test_GeneralQSOFreeFormGridReachesTheExport;
var
   rx: ContestExchange;
begin
   BeginTest('Test_GeneralQSOFreeFormGridReachesTheExport');
   EnterMode(Phone);
   try
      rx := Default(ContestExchange);
      CheckTrue(ProcessFreeFormRSTNameAndQTHExchange('59 BOB KS EM17', rx), '"59 BOB KS EM17" accepted');
      CheckEquals('EM17', ContestIdentity(GENERALQSO).ADIFReceivedGridSquare(rx),
                  'state and grid: GRIDSQUARE is the grid');

      rx := Default(ContestExchange);
      CheckTrue(ProcessFreeFormRSTNameAndQTHExchange('BOB EM17', rx), '"BOB EM17" accepted');
      CheckEquals('EM17', ContestIdentity(GENERALQSO).ADIFReceivedGridSquare(rx),
                  'grid alone: GRIDSQUARE is the grid');

      rx := Default(ContestExchange);
      rx.QTH.CountryID := 'K';
      CheckTrue(ProcessFreeFormRSTNameAndQTHExchange('59 BOB KS', rx), '"59 BOB KS" accepted');
      CheckEquals('', ContestIdentity(GENERALQSO).ADIFReceivedGridSquare(rx),
                  'a state is no grid');
   finally
      LeaveMode;
      end;
end;

(* THE TYPED STATE IS ADIF STATE, ONLY WHEN ADIF ALLOWS IT FOR THE RECORD'S
   DXCC (NY4I, 2026-12-02), and the record's other QTHs keep the base's
   state-from-grid answer. Asked through the identity object, as
   uADIF.GetADIFStateForQSO asks it. *)
procedure TRSTWordReadingTests.Test_GeneralQSOTypedStateIsTheADIFState;

   function StateOf(const aCountryID, aQTH, aDomesticQTH: string): string;
   var
      rx: ContestExchange;
   begin
      rx := Default(ContestExchange);
      rx.QTH.CountryID := DXMultiplierString(aCountryID);
      rx.QTHString := Str10(aQTH);
      rx.DomesticQTH := Str10(aDomesticQTH);
      Result := ContestIdentity(GENERALQSO).ADIFWorkedStationState(rx);
   end;

var
   rx: ContestExchange;
begin
   BeginTest('Test_GeneralQSOTypedStateIsTheADIFState');
   (* The typed state, through the parser and the export's question. *)
   EnterMode(Phone);
   try
      rx := Default(ContestExchange);
      rx.QTH.CountryID := 'K';
      CheckTrue(ProcessFreeFormRSTNameAndQTHExchange('59 BOB KS', rx), '"59 BOB KS" accepted');
      CheckEquals('KS', ContestIdentity(GENERALQSO).ADIFWorkedStationState(rx),
                  'W call, KS: STATE KS');
   finally
      LeaveMode;
      end;

   (* The corpus's K5CM record: QTH OK, a K call. *)
   CheckEquals('OK', StateOf('K', 'OK', ''), 'stored QTH OK from a K call: STATE OK');
   CheckEquals('ON', StateOf('VE', 'ON', ''), 'VE call, ON: STATE ON');
   CheckEquals('AK', StateOf('KL', 'AK', ''), 'KL call, AK: STATE AK');
   (* Taken as the QTH by the parser, but not ADIF's for that DXCC: no STATE,
      never a value the export would have to move out as non-compliant. *)
   CheckEquals('', StateOf('K', 'AK', ''), 'K call, AK: no STATE (AK is DXCC 6)');
   CheckEquals('', StateOf('K', 'HI', ''), 'K call, HI: no STATE (HI is DXCC 110)');
   CheckEquals('', StateOf('KH6', 'CA', ''), 'KH6 call, CA: no STATE');
   CheckEquals('', StateOf('K', 'ON', ''), 'K call, ON: no STATE');
   CheckEquals('', StateOf('DL', 'AL', ''), 'DL call: no STATE');
   CheckEquals('', StateOf('', 'TX', ''), 'no country: no STATE');
   (* A QTH that is no state falls to the base (the state of a received
      grid; there is none here). *)
   CheckEquals('', StateOf('K', 'PARIS', ''), 'a word that is no state: no STATE');
end;

procedure TRSTWordReadingTests.RunAllTests;
begin
   Test_GeneralQSOReadsWSJTXReportAndGridOnDigital;
   Test_GeneralQSOFreeFormReadsEachWordByItsShape;
   Test_GeneralQSOFreeFormStateIsTheCallsCountrys;
   Test_GeneralQSOFreeFormRefusesWhatIsNoReport;
   Test_GeneralQSOFreeFormGridReachesTheExport;
   Test_GeneralQSOTypedStateIsTheADIFState;
   Test_AgeParserReadsTheReportAsValidRSTDoes;
   Test_AgeParserRefusesWhatValidRSTRefuses;
   Test_AgeParserRefusalWritesNothing;
   Test_FrenchDepartmentParserReadsItsOwnWords;
   Test_ZoneThenReportFormChecksTheReport;
   Test_YearThenReportFormChecksTheReport;
   Test_ContinentParserReadsTheReportAsValidRSTDoes;
   Test_ContinentParserReadsTheWordInHand;
   Test_GridParsersReadTheReportAsValidRSTDoes;
   Test_QTHParsersReadTheReportAsValidRSTDoes;
   Test_POTAReadsTheReportAsValidRSTDoes;
end;

end.
