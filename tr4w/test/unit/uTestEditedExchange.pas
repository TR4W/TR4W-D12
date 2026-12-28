unit uTestEditedExchange;
{$I ..\..\src\tr4w.inc}

(* THE EXCHANGE OF A LOGGED CONTACT, CORRECTED (issue 580). The contact is
  entered through the real engine, then its exchange text is changed as Edit
  QSO's box does it. What the contest's own parser reads moves; what the
  operator corrected by hand, and the entry in progress, does not. *)

interface

uses
   uTR4WTestFramework, VC;

type
   TEditedExchangeTests = class(TTestCase)
   private
      procedure LogContact(const aCall, aText: string; out aQso: ContestExchange);
   protected
      procedure Test_ACorrectedSectionMovesTheContact;
      procedure Test_EitherWordOrderIsRead;
      procedure Test_ARefusedTextChangesNothing;
      procedure Test_TheEntryInProgressIsNotTouched;
      procedure Test_AHandCorrectionSurvives;
      procedure Test_ANewValueWinsOverAHandCorrection;
      procedure Test_ARemovedWordTakesOnlyItsOwnValue;
      procedure Test_ReportsAsTheParserReadsThem;
      procedure Test_ACountyLineIsRefused;
      procedure Test_AnUntouchedImportIsNotChanged;
      procedure Test_TheExportsAgreeAfterACorrection;
      procedure Test_AValueNoLongerCopiedIsCleared;
      procedure Test_WhatTheTextGivesIsGray;
      procedure Test_NoStoredTextIsRebuiltOrLeftEmpty;
      procedure Test_AnotherContestsContactIsNotRead;
      procedure Test_POTAStateAndParks;
   public
      procedure RunAllTests; override;
   end;

implementation

uses
   SysUtils,
   LogStuff,            (* ExchangeErrorMessage *)
   PostUnit,            (* Contest, CabrilloReceivedQTH *)
   uADIF,               (* EmitADIFRecord *)
   uAppStrings,
   uCabrilloExchange,   (* TMyStationExchange, TCabrilloQSOContext *)
   uContestBase,
   uContestRegistry,
   uEditedExchange,
   uReceivedParks,
   uTestEngineEntry;    (* SetUpSession, Enter, RestoreSession *)

const
   FD_COUNTRIES: array[0..1] of string = ('K', 'VE');

(* Entered through the engine and stamped with the open contest, as logging does. *)
procedure TEditedExchangeTests.LogContact(const aCall, aText: string; out aQso: ContestExchange);
var
   ok: boolean;
begin
   ok := Enter(aCall, aText, aQso);
   CheckTrue(ok, aText + ' is entered: ' + ExchangeErrorMessage);
   aQso.ceContest := Contest;
end;

procedure TEditedExchangeTests.Test_ACorrectedSectionMovesTheContact;
var
   qso: ContestExchange;
   before: ContestExchange;
   refusal: string;
begin
   BeginTest('Test_ACorrectedSectionMovesTheContact');
   SetUpSession(ARRLFIELDDAY, FD_COUNTRIES, 'arrlsect.dom');
   try
      LogContact('K4XYZ', '2A WCF', qso);
      before := qso;
      CheckTrue(ApplyEditedExchange(qso, '2A WCF', '3A GA', refusal), 'read: ' + refusal);
      CheckEquals('3A', string(qso.ceClass), 'the class');
      CheckEquals('GA', UpperCase(string(qso.DomMultQTH)), 'the multiplier goes with the section');
      CheckEquals('3A GA', string(qso.ExchString), 'and the text is what ADIF exports');
      CheckEquals(string(before.Callsign), string(qso.Callsign), 'the call stays');
      CheckTrue(xfClass in ExchangeFieldsThatDiffer(before, qso), 'the class box is shown again');
      CheckFalse(xfName in ExchangeFieldsThatDiffer(before, qso), 'the name box is not');
   finally
      RestoreSession;
   end;
end;

procedure TEditedExchangeTests.Test_EitherWordOrderIsRead;
var
   qso: ContestExchange;
   refusal: string;
begin
   BeginTest('Test_EitherWordOrderIsRead');
   SetUpSession(ARRLFIELDDAY, FD_COUNTRIES, 'arrlsect.dom');
   try
      LogContact('K4XYZ', '2A WCF', qso);
      CheckTrue(ApplyEditedExchange(qso, '2A WCF', 'WCF 2A', refusal), 'read: ' + refusal);
      CheckEquals('2A', string(qso.ceClass), 'the class');
      CheckEquals('WCF', UpperCase(string(qso.DomMultQTH)), 'the section');
      CheckTrue(ApplyEditedExchange(qso, 'WCF 2A', 'GA 4A', refusal), 'section first: ' + refusal);
      CheckEquals('4A', string(qso.ceClass), 'the class');
      CheckEquals('GA', UpperCase(string(qso.DomMultQTH)), 'the section');
   finally
      RestoreSession;
   end;
end;

procedure TEditedExchangeTests.Test_ARefusedTextChangesNothing;
var
   qso: ContestExchange;
   before: ContestExchange;
   refusal: string;
begin
   BeginTest('Test_ARefusedTextChangesNothing');
   SetUpSession(ARRLFIELDDAY, FD_COUNTRIES, 'arrlsect.dom');
   try
      LogContact('K4XYZ', '2A WCF', qso);
      before := qso;
      CheckFalse(ApplyEditedExchange(qso, '2A WCF', '2A QQQ', refusal), 'QQQ is no section');
      CheckTrue(refusal <> '', 'and the operator is told why');
      CheckTrue(ExchangeFieldsThatDiffer(before, qso) = [], 'no value moved');
      CheckEquals('2A WCF', string(qso.ExchString), 'nor the text');
   finally
      RestoreSession;
   end;
end;

procedure TEditedExchangeTests.Test_TheEntryInProgressIsNotTouched;
var
   qso: ContestExchange;
   refusal: string;
begin
   BeginTest('Test_TheEntryInProgressIsNotTouched');
   SetUpSession(ARRLFIELDDAY, FD_COUNTRIES, 'arrlsect.dom');
   try
      LogContact('K4XYZ', '2A WCF', qso);
      ExchangeErrorMessage := 'about the entry';
      ExchangeErrorToken := 'ENTRY';
      ApplyEditedExchange(qso, '2A WCF', '2A QQQ', refusal);
      CheckEquals('about the entry', ExchangeErrorMessage, 'its message');
      CheckEquals('ENTRY', string(ExchangeErrorToken), 'and the word it points at');
   finally
      ExchangeErrorMessage := '';
      ExchangeErrorToken := '';
      RestoreSession;
   end;
end;

procedure TEditedExchangeTests.Test_AHandCorrectionSurvives;
var
   qso: ContestExchange;
   refusal: string;
begin
   BeginTest('Test_AHandCorrectionSurvives');
   SetUpSession(ARRLFIELDDAY, FD_COUNTRIES, 'arrlsect.dom');
   try
      LogContact('K4XYZ', '2A WCF', qso);
      qso.Name := 'TOM';
      qso.RSTReceived := 579;
      CheckTrue(ApplyEditedExchange(qso, '2A WCF', '3A WCF', refusal), 'read: ' + refusal);
      CheckEquals('TOM', string(qso.Name), 'a name the exchange never gave');
      CheckEquals(579, Integer(qso.RSTReceived), 'and a report it never gave');
      CheckEquals('WCF', UpperCase(string(qso.DomMultQTH)), 'the section did not change');
   finally
      RestoreSession;
   end;
end;

(* THE RULE (NY4I, 2026-12-27): a new value typed in the exchange always wins,
  the same field corrected by hand included. *)
procedure TEditedExchangeTests.Test_ANewValueWinsOverAHandCorrection;
var
   qso: ContestExchange;
   refusal: string;
begin
   BeginTest('Test_ANewValueWinsOverAHandCorrection');
   SetUpSession(ARRLFIELDDAY, FD_COUNTRIES, 'arrlsect.dom');
   try
      LogContact('K4XYZ', '2A WCF', qso);
      qso.ceClass := '3A';
      CheckTrue(ApplyEditedExchange(qso, '2A WCF', '2A GA', refusal), 'the section: ' + refusal);
      CheckEquals('3A', string(qso.ceClass), 'the word for the class did not change: 3A stays');
      CheckTrue(ApplyEditedExchange(qso, '2A GA', '4A GA', refusal), 'the class: ' + refusal);
      CheckEquals('4A', string(qso.ceClass), 'a new class wins over the 3A');
   finally
      RestoreSession;
   end;
end;

procedure TEditedExchangeTests.Test_ARemovedWordTakesOnlyItsOwnValue;
var
   qso: ContestExchange;
   refusal: string;
begin
   BeginTest('Test_ARemovedWordTakesOnlyItsOwnValue');
   SetUpSession(POTA, FD_COUNTRIES, '');
   try
      LogContact('K6RB', '579 FL', qso);
      qso.DomesticQTH := 'GA';
      qso.RSTReceived := 559;
      CheckTrue(ApplyEditedExchange(qso, '579 FL', 'US-0663', refusal), 'read: ' + refusal);
      CheckEquals('GA', string(qso.DomesticQTH), 'GA is not the FL that was taken out');
      CheckEquals(559, Integer(qso.RSTReceived), 'nor is 559 the 579');

      LogContact('K6RB', '579 FL', qso);
      CheckTrue(ApplyEditedExchange(qso, '579 FL', 'US-0663', refusal), 'read: ' + refusal);
      CheckTrue(string(qso.DomesticQTH) <> 'FL', 'the FL the exchange gave goes with it');
      CheckEquals(599, Integer(qso.RSTReceived), 'and the 579 becomes the usual report');
   finally
      RestoreSession;
   end;
end;

procedure TEditedExchangeTests.Test_ReportsAsTheParserReadsThem;
var
   qso: ContestExchange;
   refusal: string;
begin
   BeginTest('Test_ReportsAsTheParserReadsThem');
   SetUpSession(POTA, FD_COUNTRIES, '');
   try
      LogContact('K6RB', '559/549 US-0663', qso);
      CheckEquals(549, Integer(qso.RSTReceived), 'sent/received: the second is ours to correct');
      CheckTrue(xfReport in FieldsReadFromExchange(qso, '559/549 US-0663'), 'a pair gives it');
      LogContact('K6RB', '579,US-0663', qso);
      CheckTrue(xfReport in FieldsReadFromExchange(qso, '579,US-0663'), 'a comma ends the word');
      LogContact('K6RB', 'US-0663', qso);
      CheckFalse(xfReport in FieldsReadFromExchange(qso, 'US-0663'), 'no report was copied');

      qso.RSTReceived := 579;
      CheckTrue(ApplyEditedExchange(qso, 'US-0663', '599 US-0663', refusal), 'read: ' + refusal);
      CheckEquals(599, Integer(qso.RSTReceived), 'a 599 that is typed is a new value');
      CheckTrue(ApplyEditedExchange(qso, '599 US-0663', '559/549 US-0663', refusal), 'read: ' + refusal);
      CheckEquals(559, Integer(qso.RSTSent), 'the report sent');
      CheckEquals(549, Integer(qso.RSTReceived), 'and received');
      CheckTrue(ApplyEditedExchange(qso, '559/549 US-0663', 'US-0663', refusal), 'read: ' + refusal);
      CheckEquals(599, Integer(qso.RSTSent), 'the usual report sent again');
      CheckEquals(599, Integer(qso.RSTReceived), 'and received');
   finally
      RestoreSession;
   end;
end;

(* A county line is one contact for each county, and this is one contact. *)
procedure TEditedExchangeTests.Test_ACountyLineIsRefused;
var
   qso: ContestExchange;
   before: ContestExchange;
   refusal: string;
begin
   BeginTest('Test_ACountyLineIsRefused');
   SetUpSession(FLORIDAQSOPARTY, FD_COUNTRIES, 'florida_cty.dom');
   try
      LogContact('K4XYZ', '599 LEE', qso);
      before := qso;
      CheckFalse(ApplyEditedExchange(qso, '599 LEE', '599 LEE/BRO', refusal), 'two counties');
      CheckEquals(UnicodeFormat(SEditQSOExchangeNamesMore, ['599 LEE/BRO']), refusal, 'and it says why');
      CheckTrue(ExchangeFieldsThatDiffer(before, qso) = [], 'no value moved');
      CheckTrue(ApplyEditedExchange(qso, '599 LEE', '599 BRO', refusal), 'one county: ' + refusal);
      CheckEquals('BRO', UpperCase(string(qso.QTHString)), 'is a correction');
   finally
      RestoreSession;
   end;
end;

(* An import states its values in tags of their own. The text it shows, typed
  again, must not move one that disagrees with it. *)
procedure TEditedExchangeTests.Test_AnUntouchedImportIsNotChanged;
var
   qso: ContestExchange;
   before: ContestExchange;
   shown: string;
   refusal: string;
begin
   BeginTest('Test_AnUntouchedImportIsNotChanged');
   SetUpSession(ARRLFIELDDAY, FD_COUNTRIES, 'arrlsect.dom');
   try
      LogContact('K4XYZ', '2A WCF', qso);
      qso.ceClass := '3A';
      qso.Name := 'TOM';
      before := qso;
      shown := ExchangeTextFor(qso);
      CheckEquals('2A WCF', shown, 'the text of the file');
      CheckTrue(ApplyEditedExchange(qso, shown, shown, refusal), 'read: ' + refusal);
      CheckTrue(ExchangeFieldsThatDiffer(before, qso) = [], 'no value moved');
      CheckEquals(string(before.DomMultQTH), string(qso.DomMultQTH), 'nor the multiplier');
      CheckEquals(string(before.ExchString), string(qso.ExchString), 'nor the text');
   finally
      RestoreSession;
   end;
end;

(* The report that began issue 580: the state said IN and SRX_STRING said FL. *)
procedure TEditedExchangeTests.Test_TheExportsAgreeAfterACorrection;
var
   qso: ContestExchange;
   my: TMyStationExchange;
   line: TCabrilloQSOContext;
   refusal: string;
   adif: string;
begin
   BeginTest('Test_TheExportsAgreeAfterACorrection');
   SetUpSession(ARRLFIELDDAY, FD_COUNTRIES, 'arrlsect.dom');
   try
      LogContact('K4XYZ', '2A WCF', qso);
      CheckTrue(ApplyEditedExchange(qso, '2A WCF', '3A GA', refusal), 'read: ' + refusal);

      adif := ContestIdentity(qso.ceContest).EmitADIFContestFields(qso);
      CheckTrue(Pos('<ARRL_SECT:2>GA ', adif) > 0, 'ADIF section: ' + adif);
      CheckTrue(Pos('<CLASS:2>3A ', adif) > 0, 'ADIF class: ' + adif);
      CheckEquals('3A GA', ContestIdentity(qso.ceContest).FormatADIFReceivedExchange(qso, False),
                  'SRX_STRING');

      my := Default(TMyStationExchange);
      line := Default(TCabrilloQSOContext);
      line.HisQTH := CabrilloReceivedQTH(True, qso);
      CheckEquals('3A GA', DeleteRepeatedSpaces(Trim(UpperCase(
                     ContestIdentity(qso.ceContest).FormatCabrilloReceivedExchange(my, qso, line)))),
                  'the Cabrillo line says the same');
   finally
      RestoreSession;
   end;
end;

procedure TEditedExchangeTests.Test_AValueNoLongerCopiedIsCleared;
var
   qso: ContestExchange;
   refusal: string;
begin
   BeginTest('Test_AValueNoLongerCopiedIsCleared');
   SetUpSession(POTA, FD_COUNTRIES, '');
   try
      LogContact('K6RB', '579 US-0663 US-1234', qso);
      CheckEquals('US-0663,US-1234', ReceivedParkList(qso), 'two parks');
      CheckTrue(ApplyEditedExchange(qso, '579 US-0663 US-1234', 'PA', refusal), 'read: ' + refusal);
      CheckEquals('', ReceivedParkList(qso), 'the parks are gone');
      CheckEquals('PA', string(qso.DomesticQTH), 'the state is there');
      CheckTrue((qso.RSTReceived = 599) or (qso.RSTReceived = 59),
                'and the report is the usual one: ' + IntToStr(qso.RSTReceived));
   finally
      RestoreSession;
   end;
end;

procedure TEditedExchangeTests.Test_WhatTheTextGivesIsGray;
var
   qso: ContestExchange;
begin
   BeginTest('Test_WhatTheTextGivesIsGray');
   SetUpSession(ARRLFIELDDAY, FD_COUNTRIES, 'arrlsect.dom');
   try
      LogContact('K4XYZ', '2A WCF', qso);
      CheckTrue(xfClass in FieldsReadFromExchange(qso, '2A WCF'), 'the class is');
      CheckFalse(xfReport in FieldsReadFromExchange(qso, '2A WCF'), 'a report not copied is not');
      CheckFalse(xfName in FieldsReadFromExchange(qso, '2A WCF'), 'nor a name');
      qso.ceClass := '9A';
      CheckFalse(xfClass in FieldsReadFromExchange(qso, '2A WCF'),
                 'a class that disagrees with the text stays editable');
      CheckTrue(FieldsReadFromExchange(qso, '') = [], 'no text grays nothing');
      CheckTrue(FieldsReadFromExchange(qso, '2A QQQ') = [], 'nor one that cannot be read');
   finally
      RestoreSession;
   end;
end;

procedure TEditedExchangeTests.Test_NoStoredTextIsRebuiltOrLeftEmpty;
var
   qso: ContestExchange;
   shown: string;
begin
   BeginTest('Test_NoStoredTextIsRebuiltOrLeftEmpty');
   SetUpSession(ARRLFIELDDAY, FD_COUNTRIES, 'arrlsect.dom');
   try
      LogContact('K4XYZ', '2A WCF', qso);
      CheckEquals('2A WCF', ExchangeTextFor(qso), 'the stored text is shown as copied');
      qso.ExchString := '';
      shown := ExchangeTextFor(qso);
      (* Either is right; a text the parser reads otherwise is not. *)
      CheckTrue((shown = '') or (xfClass in FieldsReadFromExchange(qso, shown)),
                'rebuilt only if it reads back the same: "' + shown + '"');
   finally
      RestoreSession;
   end;
end;

procedure TEditedExchangeTests.Test_AnotherContestsContactIsNotRead;
var
   qso: ContestExchange;
begin
   BeginTest('Test_AnotherContestsContactIsNotRead');
   SetUpSession(ARRLFIELDDAY, FD_COUNTRIES, 'arrlsect.dom');
   try
      LogContact('K4XYZ', '2A WCF', qso);
      qso.ceContest := ContestHandleOf(ARRLFIELDDAY);
      CheckTrue(ExchangeCanBeEdited(qso), 'this contest''s');
      qso.ceContest := ContestHandleOf(POTA);
      CheckFalse(ExchangeCanBeEdited(qso), 'another''s');
   finally
      RestoreSession;
   end;
end;

(* The report that began it: a POTA contact logged with FL, corrected to IN. *)
procedure TEditedExchangeTests.Test_POTAStateAndParks;
var
   qso: ContestExchange;
   refusal: string;
begin
   BeginTest('Test_POTAStateAndParks');
   SetUpSession(POTA, FD_COUNTRIES, '');
   try
      LogContact('K6RB', '599 FL', qso);
      CheckTrue(xfState in FieldsReadFromExchange(qso, '599 FL'), 'the text gave the state');
      CheckTrue(ApplyEditedExchange(qso, '599 FL', '599 IN', refusal), 'read: ' + refusal);
      CheckEquals('IN', string(qso.DomesticQTH), 'the state');
      CheckEquals('599 IN', string(qso.ExchString), 'the exchange agrees with it');

      CheckTrue(ApplyEditedExchange(qso, '599 IN', '599 US-0663 US-1234', refusal), 'parks: ' + refusal);
      CheckEquals('US-0663,US-1234', ReceivedParkList(qso), 'both parks');
      CheckFalse(xfState in FieldsReadFromExchange(qso, '599 US-0663 US-1234'),
                 'parks alone leave the state editable');
   finally
      RestoreSession;
   end;
end;

procedure TEditedExchangeTests.RunAllTests;
begin
   Test_ACorrectedSectionMovesTheContact;
   Test_EitherWordOrderIsRead;
   Test_ARefusedTextChangesNothing;
   Test_TheEntryInProgressIsNotTouched;
   Test_AHandCorrectionSurvives;
   Test_ANewValueWinsOverAHandCorrection;
   Test_ARemovedWordTakesOnlyItsOwnValue;
   Test_ReportsAsTheParserReadsThem;
   Test_ACountyLineIsRefused;
   Test_AnUntouchedImportIsNotChanged;
   Test_TheExportsAgreeAfterACorrection;
   Test_AValueNoLongerCopiedIsCleared;
   Test_WhatTheTextGivesIsGray;
   Test_NoStoredTextIsRebuiltOrLeftEmpty;
   Test_AnotherContestsContactIsNotRead;
   Test_POTAStateAndParks;
end;

end.
