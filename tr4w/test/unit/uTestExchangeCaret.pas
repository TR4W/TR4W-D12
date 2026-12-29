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

(* THE CARET AFTER A REFUSED WORD (issue 22), and the CQ 160 exchange (issue 331).

  An entry refused for one word leaves that word in ExchangeErrorToken, and live
  entry puts the caret after it. An entry refused for something MISSING names no
  word, and the caret stays at the end. *)
unit uTestExchangeCaret;

{$I tr4w.inc}

interface

uses
   VC,
   uContestBase,
   uTR4WTestFramework;

type
   TExchangeCaretTests = class(TTestCase)
   public
      procedure RunAllTests; override;
   private
      (* aExch from aCall is refused with aMessage, the caret after aToken. *)
      procedure Refused(const aCall, aExch, aMessage, aToken: string);
      (* aExch from aCall is taken, with nothing to say and no word marked. *)
      procedure Taken(const aCall, aExch: string; out aRX: ContestExchange);
      (* aContest's class refuses aQTH, which its format took, and marks it. *)
      procedure CheckClassMarks(aContest: ContestType; const aStation: TStationContext;
                                const aCall, aCountry, aQTH: string);
      procedure Test_TheCaretGoesAfterTheWholeWord;
      procedure Test_NumberWords;
      procedure Test_ZoneWords;
      procedure Test_YearWords;
      procedure Test_ContinentWords;
      procedure Test_TheZoneAndStateOfCQWWRTTY;
      procedure Test_ADomesticQTHThatIsNotInTheFile;
      procedure Test_SweepstakesCheck;
      procedure Test_FieldDayPOTAAndAllJA;
      procedure Test_StatePartiesNameTheLocation;
      procedure Test_NumbersOfARRL10AndTheGagarinCup;
      procedure Test_EveryMarkedWordIsInTheEntry;
      procedure Test_CQ160TakesAZoneFromDX;
      procedure Test_CQ160ReceivedExchangeHoldsTheZone;
      procedure Test_CQ160ImportKeepsTheZone;
   end;

implementation

uses
   SysUtils,
   uADIF,
   uAppStrings,
   uTR4WStrings,
   uContestRegistry,
   uDomesticKey,
   uExchangeBuilder,
   uExchangeTokens,
   uTestRegisteredContests,
   uTestContestObjects,
   uTestExchangeParserStub,
   LogStuff,
   uCTYDAT,
   (* Enter, SetUpSession, RestoreSession, LoadCountryFile. LAST. *)
   uTestEngineEntry;

var
   (* The word a class marked through a stubbed session. *)
   GMarked: string;

function AcceptEverything(const aHelper: string; const aText: string;
                          var aExch: ContestExchange): boolean;
begin
   Result := True;
end;

procedure RecordMarkedWord(const aWord: string);
begin
   GMarked := aWord;
end;

const
   CQ160_RUNNINGS: array[0..1] of ContestType = (CQ160CW, CQ160SSB);
   CQ160_DOM_FILE = 's48p14dc.dom';

procedure TExchangeCaretTests.Refused(const aCall, aExch, aMessage, aToken: string);
var
   rx: ContestExchange;
   accepted: boolean;
   name: string;
begin
   name := aCall + ' "' + aExch + '"';
   accepted := Enter(aCall, aExch, rx);
   CheckFalse(accepted, name + ': refused');
   CheckEquals(aMessage, string(ExchangeErrorMessage), name + ': the message');
   CheckEquals(aToken, string(ExchangeErrorToken), name + ': the caret''s word');
end;

procedure TExchangeCaretTests.Taken(const aCall, aExch: string; out aRX: ContestExchange);
var
   accepted: boolean;
begin
   accepted := Enter(aCall, aExch, aRX);
   CheckTrue(accepted, aCall + ' "' + aExch + '" is taken: ' + string(ExchangeErrorMessage));
   CheckEquals('', string(ExchangeErrorToken), aCall + ' "' + aExch + '": no word marked');
end;

procedure TExchangeCaretTests.CheckClassMarks(aContest: ContestType;
                                              const aStation: TStationContext;
                                              const aCall, aCountry, aQTH: string);
var
   contestRules: TContestBase;
   session: TReceivedExchangeSession;
   exch: ContestExchange;
   message: string;
   name: string;
begin
   name := string(ContestTypeSA[aContest]) + ', ' + aQTH + ' from ' + aCall;
   session := Default(TReceivedExchangeSession);
   session.Parsers := StubExchangeParsers(@AcceptEverything);
   session.MarkRefusedWord := @RecordMarkedWord;
   exch := Default(ContestExchange);
   exch.Callsign := ShortString(aCall);
   exch.QTH.CountryID := ShortString(aCountry);
   exch.QTHString := ShortString(aQTH);
   GMarked := '';
   contestRules := Make(aContest, aStation);
   try
      CheckFalse(contestRules.ParseReceivedExchange('599 ' + aQTH, session, exch, message),
                 name + ' is refused');
      CheckTrue(message <> '', name + ': a reason');
      CheckEquals(aQTH, GMarked, name + ': the caret''s word');
   finally
      contestRules.Free;
   end;
end;

procedure TExchangeCaretTests.Test_TheCaretGoesAfterTheWholeWord;
begin
   BeginTest('Test_TheCaretGoesAfterTheWholeWord');
   CheckEquals(6, CaretAfterWord('599 99', '99'), 'the word 99, not the end of 599');
   CheckEquals(7, CaretAfterWord('599 XYZ 80', 'XYZ'), 'a word in the middle');
   CheckEquals(3, CaretAfterWord('699 14', '699'), 'the first word');
   CheckEquals(5, CaretAfterWord('45 45', '45'), 'of two equal words, the later');
   CheckEquals(7, CaretAfterWord('599 xyz', 'XYZ'), 'the case does not matter');
   CheckEquals(7, CaretAfterWord('ADA/ZZZ/OWY', 'ZZZ'), 'a slash ends a word');
   CheckEquals(7, CaretAfterWord('ADA,ZZZ,OWY', 'ZZZ'), 'and so does a comma');
   CheckEquals(9, CaretAfterWord('59A 80XYZ', 'XYZ'), 'a part of a word, when no word matches');
   CheckEquals(-1, CaretAfterWord('599 14', 'CT'), 'not there');
   CheckEquals(-1, CaretAfterWord('599 14', ''), 'no word: something is missing');
   CheckEquals(-1, CaretAfterWord('', '14'), 'nothing typed');
end;

procedure TExchangeCaretTests.Test_NumberWords;
begin
   BeginTest('Test_NumberWords');
   CheckEquals('007', NumberWordOfValue('599 007', 7), 'as typed');
   CheckEquals('7', NumberWordOfValue('007 7 CT', 7), 'the last of two');
   CheckEquals('', NumberWordOfValue('599 CT', 7), 'none');
   CheckEquals('', NumberWordOfValue('4294967303', 7), 'a number too large is no 7');
   CheckEquals('14', LastNumberWord('59 14 CT'), 'the last number');
   CheckEquals('', LastNumberWord('CT'), 'no number');
   CheckEquals('CT', FirstWordNotANumber('599 CT MA'), 'the first that is no number');
   CheckEquals('', FirstWordNotANumber('599 14'), 'all numbers');
end;

procedure TExchangeCaretTests.Test_ZoneWords;
var
   rx: ContestExchange;
begin
   BeginTest('Test_ZoneWords');
   SetUpSession(CQWWCW, [], '');
   try
      Taken('DL1ABC', '599 14', rx);
      Refused('DL1ABC', '599 99', TC_IMPROPERZONENUMBER, '99');
      Refused('DL1ABC', '599 45', TC_IMPROPERZONENUMBER, '45');
      Refused('DL1ABC', '45', TC_IMPROPERZONENUMBER, '45');
      Refused('DL1ABC', '599 123', TC_IMPROPERZONENUMBER, '123');
      Refused('DL1ABC', '599 XY', TC_IMPROPERZONENUMBER, 'XY');
      Refused('DL1ABC', '85 599', TC_IMPROPERZONENUMBER, '85');
      (* No report where the report goes: the caret goes to it. *)
      Refused('DL1ABC', '699 14', TC_IMPROPERZONENUMBER, '699');
      Refused('DL1ABC', '14 699', UnicodeFormat(SExchangeNotASignalReport, ['699']), '699');
      (* The zone is missing: the caret stays at the end. *)
      Refused('DL1ABC', '599', TC_IMPROPERZONENUMBER, '');
   finally
      RestoreSession;
   end;
end;

procedure TExchangeCaretTests.Test_YearWords;
var
   rx: ContestExchange;
begin
   BeginTest('Test_YearWords');
   SetUpSession(EUROPEANHFC, [], '');
   try
      Taken('DL1ABC', '599 87', rx);
      Refused('DL1ABC', '599 1987', SExchangeImproperLicenseYear, '1987');
      Refused('DL1ABC', '599 CT', SExchangeImproperLicenseYear, 'CT');
      Refused('DL1ABC', '87 699', UnicodeFormat(SExchangeNotASignalReport, ['699']), '699');
      Refused('DL1ABC', '599', SExchangeNoLicenseYear, '');
   finally
      RestoreSession;
   end;
end;

procedure TExchangeCaretTests.Test_ContinentWords;
var
   rx: ContestExchange;
begin
   BeginTest('Test_ContinentWords');
   SetUpSession(CQMM, [], '');
   try
      Taken('DL1ABC', '599 EU', rx);
      Refused('DL1ABC', '599 XX', TC_IMPROPERCONTINENT, 'XX');
      Refused('DL1ABC', 'XX', TC_IMPROPERCONTINENT, 'XX');
      Refused('DL1ABC', 'XX EU', TC_IMPROPERCONTINENT, 'XX');
      Refused('DL1ABC', '699 EU', UnicodeFormat(SExchangeNotASignalReport, ['699']), '699');
      Refused('DL1ABC', '599', TC_IMPROPERCONTINENT, '');
   finally
      RestoreSession;
   end;
end;

procedure TExchangeCaretTests.Test_TheZoneAndStateOfCQWWRTTY;
var
   rx: ContestExchange;
begin
   BeginTest('Test_TheZoneAndStateOfCQWWRTTY');
   SetUpSession(CQWWRTTY, DomesticCountriesKVE, 's48p14dc.dom');
   try
      Taken('W1AW', '599 5 CT', rx);
      Refused('W1AW', '599 45 CT', TC_IMPROPERZONENUMBER, '45');
      Refused('W1AW', '599 CT 45', TC_IMPROPERZONENUMBER, '45');
      Refused('W1AW', 'JOE CT', TC_INVALID, 'JOE');
      Refused('W1AW', '699 5 CT', TC_INVALID, '699');
      Refused('W1AW', '599 5 ZZ', 'Improper domestic QTH!! (ZZ not in s48p14dc.dom)', 'ZZ');
      Refused('W1AW', '599 CT', TC_NOTENOUGHINFOINEXCHANGE, '');
   finally
      RestoreSession;
   end;
end;

(* The one refusal of a domestic QTH (LOGSTUFF.RefuseDomesticQTH) marks the word
   for every parser that calls it. *)
procedure TExchangeCaretTests.Test_ADomesticQTHThatIsNotInTheFile;
begin
   BeginTest('Test_ADomesticQTHThatIsNotInTheFile');
   SetUpSession(ARRL10, DomesticCountriesKVE, 'arrl10.dom');
   try
      Refused('W1AW', '599 ZZZ', 'Improper domestic QTH!! (ZZZ not in arrl10.dom)', 'ZZZ');
   finally
      RestoreSession;
   end;
   SetUpSession(NAQSOCW, DomesticCountriesKVE, 'naqp.dom');
   try
      Refused('W1AW', 'JOE ZZZ',
              TC_IMPROPERDOMESITCQTHORMISSINGNAME + ' (ZZZ not in naqp.dom)', 'ZZZ');
   finally
      RestoreSession;
   end;
end;

procedure TExchangeCaretTests.Test_SweepstakesCheck;
begin
   BeginTest('Test_SweepstakesCheck');
   SetUpSession(ARRLSSCW, DomesticCountriesARRLSections, 'arrlsect.dom');
   try
      Refused('K1ABC', '99A 5 CT', UnicodeFormat(SExchangeCheckNotTwoDigits, ['5']), '5');
   finally
      RestoreSession;
   end;
end;

procedure TExchangeCaretTests.Test_FieldDayPOTAAndAllJA;

   procedure Marks(const aCall, aExch, aToken: string);
   var
      rx: ContestExchange;
      accepted: boolean;
   begin
      accepted := Enter(aCall, aExch, rx);
      CheckFalse(accepted, aCall + ' "' + aExch + '": refused');
      CheckEquals(aToken, string(ExchangeErrorToken), aCall + ' "' + aExch + '": the caret''s word');
   end;

begin
   BeginTest('Test_FieldDayPOTAAndAllJA');
   SetUpSession(ARRLFIELDDAY, DomesticCountriesARRLSections, 'arrlsect.dom');
   try
      Marks('DL1ABC', '2Z DX', '2Z');
      Marks('DL1ABC', '2A CT', 'CT');
      Marks('W1AW', '2A ZZZ', 'ZZZ');
      Marks('W1AW', '2Z CT', '2Z');
   finally
      RestoreSession;
   end;
   SetUpSession(POTA, [], '');
   try
      Refused('W1AW', '559 579', SPOTATwoReports, '579');
   finally
      RestoreSession;
   end;
   SetUpSession(ALLJA, [], 'allja.dom');
   try
      Refused('JA1ABC', '599 99H', SExchangeAllJAPrefecture, '99');
      Refused('JA1ABC', '599 12', SExchangeAllJAPower, '');
      Refused('JA1ABC', '48 A', SExchangeAllJAPower, 'A');
   finally
      RestoreSession;
   end;
end;

(* The classes' own refusals of a location: the format took the text, and the
   class says no. *)
procedure TExchangeCaretTests.Test_StatePartiesNameTheLocation;
const
   PARTIES: array[0..3] of ContestType = (SEVENQP, NEWENGLANDQSO, MICHQSOPARTY, IN7QPNE);
var
   i: integer;
   station: TStationContext;
begin
   BeginTest('Test_StatePartiesNameTheLocation');
   for i := Low(PARTIES) to High(PARTIES) do
      begin
      (* An entrant outside, and a station in no host area. *)
      CheckClassMarks(PARTIES[i], NoStation, 'W3ABC', 'K', 'PA');
      end;
   (* An entrant inside, and a DX station that sent no prefix. *)
   station := NoStation;
   station.InHostState := True;
   CheckClassMarks(FLORIDAQSOPARTY, station, 'DL1ABC', 'DL', 'ZZQ');
end;

procedure TExchangeCaretTests.Test_NumbersOfARRL10AndTheGagarinCup;
begin
   BeginTest('Test_NumbersOfARRL10AndTheGagarinCup');
   SetUpSession(ARRL10, DomesticCountriesKVE, 'arrl10.dom');
   try
      Refused('W1AW', '599 123', TC_IMPROPERDOMESITCQTH, '123');
      Refused('W1AW/MM', '599 007', SExchangeImproperITURegion, '007');
   finally
      RestoreSession;
   end;
   SetUpSession(GAGARINCUP, [], 'GC.dom');
   (* As FoundContest sets it for this contest: the format takes 95, and the class
      refuses it. *)
   CTY.ctyZoneMode := ITUZoneMode;
   try
      Refused('DL1ABC', '599 95', TC_IMPROPERZONENUMBER, '95');
   finally
      CTY.ctyZoneMode := CQZoneMode;
      RestoreSession;
   end;
end;

(* EVERY REGISTERED CONTEST: a word that is marked is in the entry, so the caret
   can be put after it, and an accepted entry with nothing to say marks none. *)
procedure TExchangeCaretTests.Test_EveryMarkedWordIsInTheEntry;
const
   CALLS: array[0..1] of string = ('W1AW', 'DL1ABC');
   TEXTS: array[0..9] of string = ('ZZZZZ', '599', '599 99', '699 14', '599 ZZ', '59A 80XYZ',
                                   '599 0', 'JOE ZZZ', 'ADA/ZZZ', '3Z ZZZ');
var
   contests: TContestIdentityList;
   k, c, t: integer;
   marked: integer;
   domFile: string;
   token: string;
   rx: ContestExchange;
   accepted: boolean;
begin
   BeginTest('Test_EveryMarkedWordIsInTheEntry');
   marked := 0;
   contests := ContestsToWalk;
   for k := 0 to High(contests) do
      begin
      domFile := '';
      if ContestUsesDomesticFile(contests[k]) and
         (contests[k].DomesticFileName <> '') then
         begin
         domFile := contests[k].DomesticFileName + '.dom';
         end;
      SetUpSession(HandleOf(contests[k]), DomesticCountriesKVEKH6KL, domFile);
      try
         for c := Low(CALLS) to High(CALLS) do
            begin
            for t := Low(TEXTS) to High(TEXTS) do
               begin
               accepted := Enter(CALLS[c], TEXTS[t], rx);
               token := string(ExchangeErrorToken);
               if token <> '' then
                  begin
                  Inc(marked);
                  (* A party's format may put a DX station's country where nothing was
                     typed; that word is not in the entry, and the caret stays at the
                     end, as for any missing location. *)
                  CheckTrue((CaretAfterWord(TEXTS[t], token) >= 0) or
                            (token = string(rx.QTH.CountryID)),
                            ContestWho(contests[k]) + ' "' + TEXTS[t] + '" from ' + CALLS[c] +
                            ': the marked word "' + token + '" is in the entry');
                  CheckFalse(accepted and (ExchangeErrorMessage = ''),
                             ContestWho(contests[k]) + ' "' + TEXTS[t] + '" from ' + CALLS[c] +
                             ': accepted, so no word is marked');
                  end;
               end;
            end;
      finally
         RestoreSession;
      end;
      end;
   CheckTrue(marked > Length(contests), 'words are marked often enough to test anything');
end;

(* ISSUE 331. The sponsor: "RS(T) and state for U.S., province for Canada, and CQ
   Zone for DX" -- a zone, never a country prefix. *)
procedure TExchangeCaretTests.Test_CQ160TakesAZoneFromDX;
var
   k: integer;
   rx: ContestExchange;
begin
   BeginTest('Test_CQ160TakesAZoneFromDX');
   for k := Low(CQ160_RUNNINGS) to High(CQ160_RUNNINGS) do
      begin
      SetUpSession(CQ160_RUNNINGS[k], DomesticCountriesKVE, CQ160_DOM_FILE);
      try
         Taken('DL1ABC', '599 14', rx);
         CheckEquals(14, integer(rx.Zone), 'the zone');
         CheckEquals('', string(rx.QTHString), 'and no QTH');
         Taken('DL1ABC', '14', rx);
         CheckEquals(14, integer(rx.Zone), 'a zone alone');
         Refused('DL1ABC', '599 DL', 'Improper domestic QTH!! (DL not in s48p14dc.dom)', 'DL');
         Refused('DL1ABC', '599 41', TC_IMPROPERZONENUMBER, '41');

         Taken('W1AW', '599 CT', rx);
         CheckEquals('Ct', string(rx.DomesticQTH), 'a state');
         Taken('VE3ABC', '599 ON', rx);
         CheckEquals('On', string(rx.DomesticQTH), 'a province');
         (* A US or Canadian station sends no zone. *)
         Refused('W1AW', '599 5', 'Improper domestic QTH!! (no QTH)', '');
      finally
         RestoreSession;
      end;
      end;
end;

(* The SSB running had no rule and gave the text as typed; the CW one dropped a DX
   station's zone. *)
procedure TExchangeCaretTests.Test_CQ160ReceivedExchangeHoldsTheZone;
var
   k: integer;
   qso: ContestExchange;
begin
   BeginTest('Test_CQ160ReceivedExchangeHoldsTheZone');
   for k := Low(CQ160_RUNNINGS) to High(CQ160_RUNNINGS) do
      begin
      qso := Default(ContestExchange);
      qso.ceContest := ContestHandleOf(CQ160_RUNNINGS[k]);
      qso.Mode := CW;
      qso.RSTReceived := 599;
      qso.Zone := 14;
      CheckEquals('599 14', BuildRxExchangeText(qso), 'a DX station''s zone');
      qso.QTHString := 'CT';
      CheckEquals('599 CT', BuildRxExchangeText(qso), 'a state');
      qso.QTHString := '';
      qso.Zone := DUMMYZONE;
      CheckEquals('599', BuildRxExchangeText(qso), 'neither: the report alone');
      end;
end;

procedure TExchangeCaretTests.Test_CQ160ImportKeepsTheZone;

   function ZoneOf(const aSRX: string; aContest: ContestType): integer;
   var
      temps: TADIFRecordTemps;
      exch: ContestExchange;
   begin
      temps := Default(TADIFRecordTemps);
      temps.SRX_String := aSRX;
      exch := Default(ContestExchange);
      exch.RSTReceived := 599;
      exch.Zone := 5;
      ContestIdentity(ContestHandleOf(aContest)).ApplyADIFImport(temps, NeutralADIFImportSession,
                                                                exch);
      Result := exch.Zone;
   end;

var
   k: integer;
begin
   BeginTest('Test_CQ160ImportKeepsTheZone');
   for k := Low(CQ160_RUNNINGS) to High(CQ160_RUNNINGS) do
      begin
      CheckEquals(14, ZoneOf('599 14', CQ160_RUNNINGS[k]), 'the zone of a DX station');
      CheckEquals(14, ZoneOf('14', CQ160_RUNNINGS[k]), 'without the report');
      CheckEquals(5, ZoneOf('599 77', CQ160_RUNNINGS[k]), 'no CQ zone: the record''s own stands');
      CheckEquals(5, ZoneOf('599', CQ160_RUNNINGS[k]), 'a report alone');
      CheckEquals(5, ZoneOf('599 CT', CQ160_RUNNINGS[k]), 'a state is no zone');
      end;
end;

procedure TExchangeCaretTests.RunAllTests;
var
   savedZoneMode: ZoneModeType;
begin
   CheckTrue(LoadCountryFile, 'cty.dat loads');
   savedZoneMode := CTY.ctyZoneMode;
   CTY.ctyZoneMode := CQZoneMode;
   try
      Test_TheCaretGoesAfterTheWholeWord;
      Test_NumberWords;
      Test_ZoneWords;
      Test_YearWords;
      Test_ContinentWords;
      Test_TheZoneAndStateOfCQWWRTTY;
      Test_ADomesticQTHThatIsNotInTheFile;
      Test_SweepstakesCheck;
      Test_FieldDayPOTAAndAllJA;
      Test_StatePartiesNameTheLocation;
      Test_NumbersOfARRL10AndTheGagarinCup;
      Test_EveryMarkedWordIsInTheEntry;
      Test_CQ160TakesAZoneFromDX;
      Test_CQ160ReceivedExchangeHoldsTheZone;
      Test_CQ160ImportKeepsTheZone;
   finally
      CTY.ctyZoneMode := savedZoneMode;
   end;
end;

end.
